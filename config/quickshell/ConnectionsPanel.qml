// Network panel and Bluetooth panel, dropping down under the bar's icons. One
// file, created twice in shell.qml with `mode`: "network" (addresses, Wi-Fi,
// network icon, SUPER+CTRL+N, `qs ipc call network toggle`) or "bluetooth"
// (Bluetooth icon, SUPER+CTRL+B, `qs ipc call bluetooth toggle`). Esc or a click
// outside closes it.
//
// Wi-Fi goes through nmcli, connecting through misc/bin/wifi-connect (the
// password over stdin, a wrong one caught early, cancel, hidden networks).
// Bluetooth state comes from Quickshell.Bluetooth and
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
      Dns.refresh();
      if (Dns.state.enabled) Dns.runTest();
    } else if (!open) {
      passwordFor = "";
      failed = "";
      hiddenOpen = false;
      if (!isNetwork && adapter && adapter.discovering) adapter.discovering = false;
    }
  }

  //////////////////////////////////////////////////////////////////////////////
  // Wi-Fi (nmcli)

  property bool wifiEnabled: false
  property string wifiDevice: ""
  property string ethernet: ""      // name of the connected wired connection
  property var networks: []         // { ssid, signal, security, secure, enterprise, active, saved }
  property string busy: ""          // SSID being connected / disconnected
  property string failed: ""        // SSID whose last attempt failed
  property string failReason: ""    // what went wrong, shown on its row
  property string passwordFor: ""   // SSID with the password field open
  property bool hiddenOpen: false   // the fields for a hidden network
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
      const net = { ssid: ssid, signal: signal, security: f[2], secure: f[2] !== "" && f[2] !== "--",
                    enterprise: /802\.1X/.test(f[2]), active: active, saved: !!saved[ssid] };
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
    Quickshell.execDetached(["wl-copy", "--", text]);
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

  // One network action at a time. Connecting goes through wifi-connect (see its
  // header for the exit codes). The password is written to its stdin.
  Process {
    id: action
    property string ssid: ""
    property string password: ""
    property bool connecting: false
    stdinEnabled: true
    stderr: StdioCollector { id: actionErr }
    onStarted: {
      if (password !== "") write(password + "\n");
      password = "";
    }
    onExited: code => {
      const ssid = action.ssid;
      root.busy = "";
      if (code === 0 && action.connecting) root.hiddenOpen = false;
      if (code !== 0 && action.connecting) {
        const reasons = { 10: "Wrong password", 11: "Timed out", 13: "Not supported here: Network settings",
                          14: "8 to 63 characters" };
        if (code !== 12) {
          root.failed = ssid;
          root.failReason = reasons[code] || "Failed";
          if (!reasons[code]) console.warn(`wifi: connecting to ${ssid} failed: ${actionErr.text.trim()}`);
        }
        // Ask again: the saved one or the one typed was wrong.
        if (code === 10 || code === 14) root.passwordFor = ssid;
      } else if (code !== 0) {
        root.failed = ssid;
        root.failReason = "Failed";
      }
      root.refresh();
    }
  }

  function run(ssid, cmd, password) {
    if (action.running) return;
    root.busy = ssid;
    root.failed = "";
    root.failReason = "";
    action.ssid = ssid;
    action.password = password || "";
    action.connecting = cmd[0] !== "nmcli";
    action.command = cmd;
    action.running = true;
  }

  function connect(ssid, security, password, hidden) {
    const cmd = [Quickshell.env("HOME") + "/.local/bin/wifi-connect", "--security", security || ""];
    if (hidden) cmd.push("--hidden");
    if (password) cmd.push("--password-stdin");
    run(ssid, cmd.concat(["--", ssid]), password);
  }

  // A click on the network being connected cancels (wifi-connect undoes it).
  function cancel() {
    if (action.running && action.connecting) action.signal(15);
  }

  function openSettings() {
    root.close();
    Quickshell.execDetached(["uwsm-app", "--", "tui-float", "nmtui"]);
  }

  function activate(net) {
    if (root.busy === net.ssid) cancel();
    else if (net.active) run(net.ssid, ["nmcli", "device", "disconnect", root.wifiDevice]);
    else if (net.enterprise && !net.saved) openSettings();
    else if (net.saved || !net.secure) connect(net.ssid, net.security, "", false);
    else root.passwordFor = root.passwordFor === net.ssid ? "" : net.ssid;
  }

  function connectWithPassword(net, password) {
    root.passwordFor = "";
    connect(net.ssid, net.security, password, false);
  }

  function signalIcon(s) {
    return s > 75 ? "󰤨" : s > 50 ? "󰤥" : s > 25 ? "󰤢" : "󰤟";
  }

  //////////////////////////////////////////////////////////////////////////////
  // Bluetooth (state: Quickshell.Bluetooth, actions: bluetoothctl)

  readonly property var adapter: Bluetooth.defaultAdapter
  readonly property bool btEnabled: adapter?.enabled ?? false
  readonly property var btDevices: Bluetooth.devices ? Bluetooth.devices.values : []
  // Repeaters get plain rows, not the device objects (a device that goes away
  // while its delegate lives can crash the shell). Actions look it up by address.
  function btRow(d) {
    return { address: d.address, name: d.name, path: String(d.dbusPath || ""),
             connected: d.connected, pairing: d.pairing, paired: d.paired, bonded: d.bonded,
             battery: d.batteryAvailable ? Math.round(d.battery * 100) : -1 };
  }
  function btDevice(address) {
    return root.btDevices.find(d => d.address === address) ?? null;
  }
  readonly property var paired: btDevices
      .filter(d => d.paired || d.bonded || d.trusted)
      .sort((a, b) => (b.connected - a.connected) || a.name.localeCompare(b.name))
      .map(btRow)
  // New devices that advertise a real name (not just their address).
  readonly property var discovered: btDevices
      .filter(d => !(d.paired || d.bonded || d.trusted) && d.name && d.name !== d.address.replace(/:/g, "-"))
      .map(btRow)

  function bt(args) {
    Quickshell.execDetached(["bluetoothctl"].concat(args));
  }

  function btActivate(row) {
    bt([row.connected ? "disconnect" : "connect", row.address]);
  }

  // Pairing with misc/bin/bt-pair (an agent for the pairing's length, so BlueZ
  // keeps the key, then BlueZ's Pair call), then trust and connect. Without a
  // kept key a headset plays music but refuses calls (HFP) and can't reconnect
  // until it's paired anew. Not Quickshell's pair(): it has no agent, and it
  // refuses a device that's already connected.
  property string pairingAddress: ""
  function btPair(row) {
    const path = row.path;
    if (pairProc.running || !/^\/org\/bluez\/hci[0-9]+\/dev(_[0-9A-F]{2}){6}$/.test(path)) return;
    root.pairingAddress = row.address;
    pairProc.command = [Quickshell.env("HOME") + "/.local/bin/bt-pair", path];
    pairProc.running = true;
  }
  Process {
    id: pairProc
    stderr: StdioCollector { id: pairErr }
    onExited: code => {
      const address = root.pairingAddress;
      root.pairingAddress = "";
      const dev = root.btDevice(address);
      if (code !== 0 && !/AlreadyExists/.test(pairErr.text)) {
        console.warn(`bluetooth: pairing ${address} failed: ${pairErr.text.trim()}`);
        Quickshell.execDetached(["notify-send", "-a", "Bluetooth", "-i", "bluetooth", "--",
          `Couldn't pair with ${dev?.name || address}`, "Put it in pairing mode and try again."]);
        return;
      }
      if (!dev) return;
      dev.trusted = true;
      if (!dev.connected) dev.connect();
    }
  }
  // Trusted but never paired (see btPair): clicking it pairs instead.
  function unpaired(dev) { return !dev.paired && !dev.bonded; }

  // Headsets: mode and codec (BtAudio.qml), watched while this panel is open.
  Binding { target: BtAudio; property: "watching"; value: root.open && !root.isNetwork }

  //////////////////////////////////////////////////////////////////////////////
  // Window

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: win
      required property var modelData

      screen: modelData
      // Hidden while polkit asks for the password (DNS), so its window gets the keyboard.
      visible: root.open && !(root.isNetwork && Dns.authorizing) && Hyprland.focusedMonitor?.name === modelData.name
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
        // The network panel gets the DNS column on its right.
        readonly property bool dns: root.isNetwork && Dns.available
        width: 380 + (dns ? 340 : 0)
        height: Math.min(Math.max(content.implicitHeight, dns ? dnsColumn.implicitHeight : 0) + 24,
                         parent.height - Theme.barHeight - 40)
        color: Theme.bg
        border.color: Theme.accent
        border.width: 2

        MouseArea { anchors.fill: parent } // keep clicks inside from closing the panel

        Rectangle {
          visible: parent.dns
          x: 380
          anchors { top: parent.top; bottom: parent.bottom; margins: 12 }
          width: 1
          color: Theme.muted
        }
        DnsColumn {
          id: dnsColumn
          visible: parent.dns
          anchors { top: parent.top; right: parent.right; margins: 12 }
          width: 340 - 24
        }

        Flickable {
          anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 12 }
          width: 380 - 24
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
                  detail: root.busy === netItem.modelData.ssid ? (action.connecting ? "Connecting… click to cancel" : "…")
                      : root.failed === netItem.modelData.ssid ? root.failReason
                      : netItem.modelData.active ? "Connected"
                      : (netItem.modelData.saved ? "Saved " : "")
                        + (netItem.modelData.enterprise && !netItem.modelData.saved ? "802.1X: Network settings " : "")
                        + (netItem.modelData.secure ? "󰌾" : "")
                  onClicked: root.activate(netItem.modelData)
                }

                // Password field for a new secured network (or a wrong saved password).
                InputField {
                  id: password
                  visible: root.passwordFor === netItem.modelData.ssid
                  Layout.fillWidth: true
                  Layout.leftMargin: 38
                  Layout.rightMargin: 10
                  Layout.bottomMargin: 6
                  secret: true
                  placeholder: "Password, then Enter"
                  onVisibleChanged: if (visible) { text = ""; focusInput(); }
                  onAccepted: if (text !== "") root.connectWithPassword(netItem.modelData, text)
                  onEscaped: root.passwordFor = ""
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

            // ---- A hidden network: its name, and a password unless it's open ----
            PanelRow {
              id: hiddenRow
              visible: root.wifiEnabled
              icon: "󰤫"
              text: "Hidden network…"
              dim: !root.hiddenOpen
              readonly property string ssid: hiddenSsid.text
              detail: root.busy !== "" && root.busy === ssid ? "Connecting… click to cancel"
                  : root.failed !== "" && root.failed === ssid ? root.failReason : ""
              onClicked: {
                if (root.busy !== "" && root.busy === ssid) root.cancel();
                else root.hiddenOpen = !root.hiddenOpen;
              }
            }
            ColumnLayout {
              visible: root.wifiEnabled && root.hiddenOpen
              Layout.fillWidth: true
              Layout.leftMargin: 38
              Layout.rightMargin: 10
              Layout.bottomMargin: 6
              spacing: 4
              onVisibleChanged: if (visible) { hiddenSsid.text = ""; hiddenPassword.text = ""; hiddenSsid.focusInput(); }

              function connect() {
                const ssid = hiddenSsid.text;
                // wifi-connect checks the 32-byte limit.
                if (ssid === "") return;
                root.connect(ssid, "", hiddenPassword.text, true);
              }
              InputField {
                id: hiddenSsid
                Layout.fillWidth: true
                placeholder: "Network name"
                onAccepted: hiddenPassword.focusInput()
                onEscaped: root.hiddenOpen = false
              }
              InputField {
                id: hiddenPassword
                Layout.fillWidth: true
                secret: true
                placeholder: "Password (empty if open), then Enter"
                onAccepted: parent.connect()
                onEscaped: root.hiddenOpen = false
              }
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

              ColumnLayout {
                id: device
                required property var modelData
                // Its PipeWire card while it's connected as audio: mode and codec.
                readonly property var audio: modelData.connected ? BtAudio.forDevice(modelData.address) : null
                readonly property var codecs: !audio ? [] : audio.mode === "calls" ? audio.calls : audio.music
                Layout.fillWidth: true
                spacing: 4

                PanelRow {
                  icon: device.modelData.connected ? "󰂱" : "󰂯"
                  text: device.modelData.name
                  active: device.modelData.connected
                  detail: device.modelData.pairing || root.pairingAddress === device.modelData.address ? "Pairing…"
                      : device.modelData.connected
                      ? (device.modelData.battery >= 0 ? `󰥉 ${device.modelData.battery}%  ` : "")
                        + (device.audio && device.audio.codec ? device.audio.codec : "Connected")
                        + (root.unpaired(device.modelData) ? "  · not paired: click to pair" : "")
                      : root.unpaired(device.modelData) ? "Not paired: click to pair" : ""
                  onClicked: root.unpaired(device.modelData) ? root.btPair(device.modelData) : root.btActivate(device.modelData)
                }

                // Music (A2DP) or calls (HSP/HFP: the microphone works, the sound is mono and narrow).
                Segmented {
                  visible: device.audio !== null && device.audio.music.length > 0 && device.audio.calls.length > 0
                  Layout.leftMargin: 38
                  options: [{ label: "󰝚  Music", value: "music" }, { label: "󰋎  Calls", value: "calls" }]
                  current: device.audio ? device.audio.mode : ""
                  onChosen: value => BtAudio.setMode(device.audio, value)
                }
                // Codecs for that mode, best first.
                Segmented {
                  visible: device.codecs.length > 1
                  Layout.leftMargin: 38
                  options: device.codecs.map(c => ({ label: c.codec || c.profile, value: c.profile }))
                  current: device.audio ? device.audio.profile : ""
                  onChosen: value => BtAudio.setProfile(device.audio, value)
                }
                Text {
                  textFormat: Text.PlainText
                  visible: device.audio !== null && device.audio.calls.length > 0
                  Layout.fillWidth: true
                  Layout.leftMargin: 38
                  Layout.rightMargin: 10
                  Layout.bottomMargin: 4
                  wrapMode: Text.Wrap
                  text: device.audio && device.audio.mode === "calls"
                      ? "Microphone on, sound in call quality. Music brings full quality back."
                      : "Calls turns the headset's microphone on. Apps that open it switch on their own."
                  color: Theme.fgDark
                  font.family: Theme.font
                  font.pixelSize: 11
                }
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
                detail: modelData.pairing || root.pairingAddress === modelData.address ? "Pairing…" : "Pair"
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
              onClicked: root.openSettings()
            }
          }
        }
      }
    }
  }
}
