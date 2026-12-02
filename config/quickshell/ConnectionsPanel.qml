// Network panel and Bluetooth panel, dropping down under the bar's icons. One
// file, created twice in shell.qml with `mode`: "network" (addresses, Wi-Fi,
// network icon, SUPER+CTRL+N, `qs ipc call network toggle`) or "bluetooth"
// (Bluetooth icon, SUPER+CTRL+B, `qs ipc call bluetooth toggle`). Esc or a click
// outside closes it.
//
// Wi-Fi goes through nmcli. Bluetooth state comes from Quickshell.Bluetooth and
// actions go through bluetoothctl.

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Bluetooth
import QtQuick
import QtQuick.Layouts
import "ui"

Scope {
  id: root

  property string mode: "network"
  readonly property bool isNetwork: mode === "network"
  readonly property bool open: isNetwork ? Panels.network : Panels.bluetooth

  function close() {
    if (isNetwork) Panels.network = false;
    else Panels.bluetooth = false;
  }

  onOpenChanged: {
    if (open && isNetwork) {
      refresh();
      rescan.running = true;
      fetchPublicIp();
    } else if (!open) {
      passwordFor = "";
      failed = "";
      if (!isNetwork && adapter && adapter.discovering) adapter.discovering = false;
    }
  }

  //////////////////////////////////////////////////////////////////////////////
  // Wi-Fi (nmcli)

  property bool wifiEnabled: false
  property string wifiDevice: ""
  property string ethernet: ""      // name of the connected wired connection
  property var networks: []         // { ssid, signal, secure, active, saved }
  property string busy: ""          // SSID being connected / disconnected
  property string failed: ""        // SSID whose last attempt failed
  property string passwordFor: ""   // SSID with the password field open
  property var addresses: []        // { device, ip } of connected Wi-Fi/Ethernet devices
  property string publicIp: ""      // "" while unknown, an ellipsis while fetching
  readonly property string publicIpUrl: Settings.get("public_ip_url", "https://checkip.amazonaws.com")

  // nmcli -t output: fields separated by ':', with ':' and '\' escaped by '\'.
  function splitTerse(line) {
    const fields = [];
    let cur = "";
    for (let i = 0; i < line.length; i++) {
      const c = line[i];
      if (c === "\\" && i + 1 < line.length) cur += line[++i];
      else if (c === ":") { fields.push(cur); cur = ""; }
      else cur += c;
    }
    fields.push(cur);
    return fields;
  }

  function lines(text) {
    return (text || "").split("\n").filter(l => l !== "");
  }

  function refresh() {
    if (!poll.running) poll.running = true;
  }

  Process {
    id: poll
    command: ["sh", "-c", "nmcli radio wifi; echo ---; nmcli -t -f TYPE,STATE,CONNECTION,DEVICE device; echo ---; nmcli -t -f NAME,TYPE connection show; echo ---; nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID device wifi list --rescan no; echo ---; ip -4 -o addr show scope global"]
    stdout: StdioCollector {
      onStreamFinished: root.parse(text)
    }
  }

  function parse(text) {
    const parts = text.split("---\n");
    root.wifiEnabled = (parts[0] || "").trim() === "enabled";

    let eth = "", wdev = "";
    const connected = [];
    for (const l of lines(parts[1])) {
      const f = splitTerse(l);
      if (f[0] === "ethernet" && f[1] === "connected") eth = f[2];
      if (f[0] === "wifi") wdev = f[3];
      if ((f[0] === "ethernet" || f[0] === "wifi") && f[1] === "connected") connected.push(f[3]);
    }
    root.ethernet = eth;
    root.wifiDevice = wdev;

    // "2: wlo1    inet 192.168.1.5/24 brd ..." for the devices above only
    // (not VPN tunnels or container bridges).
    const addrs = [];
    for (const l of lines(parts[4])) {
      const f = l.trim().split(/\s+/);
      if (connected.includes(f[1]) && f[2] === "inet") addrs.push({ device: f[1], ip: f[3].split("/")[0] });
    }
    const changed = JSON.stringify(addrs) !== JSON.stringify(root.addresses);
    root.addresses = addrs;
    // Another network can mean another public address.
    if (changed && root.open) fetchPublicIp();

    const saved = {};
    for (const l of lines(parts[2])) {
      const f = splitTerse(l);
      if (f[1] === "802-11-wireless") saved[f[0]] = true;
    }

    // One entry per SSID: strongest signal, active if any of its APs is.
    const bySsid = {};
    const list = [];
    for (const l of lines(parts[3])) {
      const f = splitTerse(l);
      const ssid = f[3];
      if (!ssid) continue;
      const signal = parseInt(f[1]) || 0;
      const active = f[0] === "*";
      const known = bySsid[ssid];
      if (known) {
        known.active = known.active || active;
        known.signal = Math.max(known.signal, signal);
        continue;
      }
      const net = { ssid: ssid, signal: signal, secure: f[2] !== "" && f[2] !== "--", active: active, saved: !!saved[ssid] };
      bySsid[ssid] = net;
      list.push(net);
    }
    list.sort((a, b) => (b.active - a.active) || (b.signal - a.signal));
    root.networks = list;
  }

  function fetchPublicIp() {
    if (root.publicIpUrl === "" || publicIpProc.running) return;
    root.publicIp = "…";
    publicIpProc.running = true;
  }

  Process {
    id: publicIpProc
    command: ["curl", "-fsS", "--max-time", "5", root.publicIpUrl]
    stdout: StdioCollector {
      id: publicIpOut
    }
    onExited: code => {
      const ip = publicIpOut.text.trim();
      // Only something that looks like an IPv4/IPv6 address, not an error page.
      root.publicIp = code === 0 && /^[0-9a-fA-F.:]{3,45}$/.test(ip) ? ip : "";
    }
  }

  function copy(text) {
    Quickshell.execDetached(["wl-copy", text]);
  }

  // Rescan every 10 s while open. NetworkManager changes refresh the list.
  Process {
    id: rescan
    command: ["nmcli", "device", "wifi", "rescan"]
    onExited: root.refresh()
  }
  Timer {
    interval: 10000
    running: root.open && root.wifiEnabled
    repeat: true
    onTriggered: rescan.running = true
  }
  Process {
    running: root.open
    command: ["nmcli", "monitor"]
    stdout: SplitParser { onRead: root.refresh() }
  }

  // One network action at a time.
  Process {
    id: action
    property string ssid: ""
    property bool forgetOnFail: false
    onExited: code => {
      if (code !== 0) {
        root.failed = ssid;
        // A failed first connection still leaves a profile behind.
        if (forgetOnFail) Quickshell.execDetached(["nmcli", "connection", "delete", "id", ssid]);
      }
      root.busy = "";
      root.refresh();
    }
  }

  function run(ssid, cmd, forgetOnFail) {
    if (action.running) return;
    root.busy = ssid;
    root.failed = "";
    action.ssid = ssid;
    action.forgetOnFail = !!forgetOnFail;
    action.command = cmd;
    action.running = true;
  }

  function activate(net) {
    if (net.active) run(net.ssid, ["nmcli", "device", "disconnect", root.wifiDevice]);
    else if (net.saved || !net.secure) run(net.ssid, ["nmcli", "device", "wifi", "connect", net.ssid], !net.saved);
    else root.passwordFor = root.passwordFor === net.ssid ? "" : net.ssid;
  }

  function connectWithPassword(ssid, password) {
    root.passwordFor = "";
    run(ssid, ["nmcli", "device", "wifi", "connect", ssid, "password", password], true);
  }

  function signalIcon(s) {
    return s > 75 ? "󰤨" : s > 50 ? "󰤥" : s > 25 ? "󰤢" : "󰤟";
  }

  //////////////////////////////////////////////////////////////////////////////
  // Bluetooth (state: Quickshell.Bluetooth, actions: bluetoothctl)

  readonly property var adapter: Bluetooth.defaultAdapter
  readonly property bool btEnabled: adapter?.enabled ?? false
  readonly property var btDevices: Bluetooth.devices ? Bluetooth.devices.values : []
  readonly property var paired: btDevices
      .filter(d => d.paired || d.bonded || d.trusted)
      .sort((a, b) => (b.connected - a.connected) || a.name.localeCompare(b.name))
  // New devices that advertise a real name (not just their address).
  readonly property var discovered: btDevices
      .filter(d => !(d.paired || d.bonded || d.trusted) && d.name && d.name !== d.address.replace(/:/g, "-"))

  function bt(args) {
    Quickshell.execDetached(["bluetoothctl"].concat(args));
  }

  function btActivate(dev) {
    bt([dev.connected ? "disconnect" : "connect", dev.address]);
  }

  function btPair(dev) {
    const a = dev.address;
    Quickshell.execDetached(["sh", "-c", `bluetoothctl pair ${a} && bluetoothctl trust ${a} && bluetoothctl connect ${a}`]);
  }

  //////////////////////////////////////////////////////////////////////////////
  // Window

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: win
      required property var modelData

      screen: modelData
      visible: root.open && Hyprland.focusedMonitor?.name === modelData.name
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"

      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: root.mode + "-panel"

      onVisibleChanged: if (visible) keys.forceActiveFocus()

      Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: root.close()
      }

      MouseArea {
        anchors.fill: parent
        onClicked: root.close()
      }

      Rectangle {
        anchors { top: parent.top; right: parent.right; topMargin: Theme.barHeight + 6; rightMargin: 8 }
        width: 380
        height: Math.min(content.implicitHeight + 24, parent.height - Theme.barHeight - 40)
        color: Theme.bg
        border.color: Theme.accent
        border.width: 2

        MouseArea { anchors.fill: parent } // keep clicks inside from closing the panel

        Flickable {
          anchors { fill: parent; margins: 12 }
          contentHeight: content.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds

          ColumnLayout {
            id: content
            width: parent.width
            spacing: 2

            ColumnLayout {
            visible: root.isNetwork
            Layout.fillWidth: true
            spacing: 2

            // ---- Addresses (click one to copy it) ----
            SectionHeader {
              visible: root.addresses.length > 0 || root.publicIp !== ""
              icon: "󰩟"
              title: "Addresses"
              checked: true
              showToggle: false
            }

            Repeater {
              model: root.addresses

              PanelRow {
                required property var modelData
                icon: "󰛳"
                text: modelData.ip
                detail: modelData.device
                onClicked: root.copy(modelData.ip)
              }
            }

            PanelRow {
              visible: root.publicIp !== ""
              icon: "󰖟"
              text: root.publicIp
              detail: "Public"
              clickable: root.publicIp !== "…"
              onClicked: root.copy(root.publicIp)
            }

            Rectangle {
              visible: root.addresses.length > 0 || root.publicIp !== ""
              Layout.fillWidth: true; Layout.topMargin: 8; implicitHeight: 1; color: Theme.muted
            }

            // ---- Network ----
            SectionHeader {
              icon: root.wifiEnabled ? "󰖩" : "󰖪"
              title: "Wi-Fi"
              checked: root.wifiEnabled
              action: root.wifiEnabled ? (rescan.running ? "Scanning…" : "Rescan") : ""
              onActionClicked: rescan.running = true
              // rfkill, not just `nmcli radio`: systemd-rfkill saves the
              // block across reboots for Wi-Fi and Bluetooth alike.
              onToggled: Quickshell.execDetached(root.wifiEnabled
                ? ["rfkill", "block", "wlan"]
                : ["sh", "-c", "rfkill unblock wlan; nmcli radio wifi on"])
            }

            PanelRow {
              visible: root.ethernet !== ""
              icon: "󰈀"
              text: root.ethernet
              detail: "Wired"
              active: true
              clickable: false
            }

            Repeater {
              model: root.wifiEnabled ? root.networks : []

              ColumnLayout {
                id: netItem
                required property var modelData
                Layout.fillWidth: true
                spacing: 0

                PanelRow {
                  icon: root.signalIcon(netItem.modelData.signal)
                  text: netItem.modelData.ssid
                  active: netItem.modelData.active
                  detail: root.busy === netItem.modelData.ssid ? "…"
                      : root.failed === netItem.modelData.ssid ? "Failed"
                      : netItem.modelData.active ? "Connected"
                      : (netItem.modelData.saved ? "Saved " : "") + (netItem.modelData.secure ? "󰌾" : "")
                  onClicked: root.activate(netItem.modelData)
                }

                // Password field for a new secured network.
                Rectangle {
                  visible: root.passwordFor === netItem.modelData.ssid
                  Layout.fillWidth: true
                  Layout.leftMargin: 38
                  Layout.rightMargin: 10
                  Layout.bottomMargin: 6
                  implicitHeight: 30
                  color: Theme.bgLight
                  border.color: password.activeFocus ? Theme.accent : Theme.muted
                  border.width: 1

                  onVisibleChanged: if (visible) { password.text = ""; password.forceActiveFocus(); }

                  TextInput {
                    id: password
                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: TextInput.Password
                    color: Theme.fgBright
                    font.family: Theme.font
                    font.pixelSize: 13
                    clip: true
                    Keys.onReturnPressed: if (text !== "") root.connectWithPassword(netItem.modelData.ssid, text)
                    Keys.onEnterPressed: if (text !== "") root.connectWithPassword(netItem.modelData.ssid, text)
                    Keys.onEscapePressed: root.passwordFor = ""

                    Text {
                      textFormat: Text.PlainText
                      visible: password.text === ""
                      anchors.verticalCenter: parent.verticalCenter
                      text: "Password, then Enter"
                      color: Theme.fgDark
                      font: password.font
                    }
                  }
                }
              }
            }

            PanelRow {
              visible: root.wifiEnabled && root.networks.length === 0
              icon: "󰤮"
              text: rescan.running ? "Scanning…" : "No networks found"
              dim: true
              clickable: false
            }

            }

            // ---- Bluetooth ----
            ColumnLayout {
            visible: !root.isNetwork
            Layout.fillWidth: true
            spacing: 2

            PanelRow {
              visible: root.adapter === null
              icon: "󰂲"
              text: "No Bluetooth adapter."
              dim: true
              clickable: false
            }

            SectionHeader {
              visible: root.adapter !== null
              icon: root.btEnabled ? "󰂯" : "󰂲"
              title: "Bluetooth"
              checked: root.btEnabled
              action: root.btEnabled ? (root.adapter?.discovering ? "Stop scan" : "Scan") : ""
              onActionClicked: root.adapter.discovering = !root.adapter.discovering
              // `bluetoothctl power off` doesn't survive a reboot (bluetoothd
              // powers adapters on at start). An rfkill block does.
              onToggled: Quickshell.execDetached(root.btEnabled
                ? ["rfkill", "block", "bluetooth"]
                : ["sh", "-c", "rfkill unblock bluetooth; sleep 1; bluetoothctl power on"])
            }

            Repeater {
              model: root.btEnabled ? root.paired : []

              PanelRow {
                required property var modelData
                icon: modelData.connected ? "󰂱" : "󰂯"
                text: modelData.name
                active: modelData.connected
                detail: modelData.connected
                    ? (modelData.batteryAvailable ? `󰥉 ${Math.round(modelData.battery * 100)}%  ` : "") + "Connected"
                    : ""
                onClicked: root.btActivate(modelData)
              }
            }

            PanelRow {
              visible: root.btEnabled && root.paired.length === 0 && !(root.adapter?.discovering ?? false)
              icon: "󰂲"
              text: "No paired devices. Scan to add one."
              dim: true
              clickable: false
            }

            Repeater {
              model: root.btEnabled && (root.adapter?.discovering ?? false) ? root.discovered : []

              PanelRow {
                required property var modelData
                icon: "󰂰"
                text: modelData.name
                detail: modelData.pairing ? "Pairing…" : "Pair"
                onClicked: root.btPair(modelData)
              }
            }

            }

            // ---- Footer ----
            Rectangle { visible: root.isNetwork; Layout.fillWidth: true; Layout.topMargin: 8; implicitHeight: 1; color: Theme.muted }

            PanelRow {
              visible: root.isNetwork
              icon: "󰒓"
              text: "Network settings (nmtui)"
              dim: true
              onClicked: {
                root.close();
                Quickshell.execDetached(["uwsm-app", "--", "tui-float", "nmtui"]);
              }
            }
          }
        }
      }
    }
  }
}
