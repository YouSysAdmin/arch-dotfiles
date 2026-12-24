// Tailscale plugin

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs
import qs.ui

Scope {
  id: root

  // Set by PluginHost.
  property var settings: ({})
  property string pluginDir: ""

  property bool open: false
  readonly property var service: ts

  // For a plugin group (Plugins.qml).
  readonly property string title: "Tailscale"
  readonly property string icon: "󰖂"
  readonly property bool available: ts.installed
  // (Stopped, it still has health messages, "Tailscale is stopped" among them.)
  readonly property string status: ts.needsLogin ? "warning" : !ts.active ? "off"
    : ts.health.length > 0 ? "warning" : "on"

  TailscaleService {
    id: ts
    settings: root.settings
  }

  // In the app launcher.
  readonly property var launcherItems: available
    ? [{ text: "Tailscale", detail: "Status, exit nodes and the tailnet's machines", icon: root.icon, keywords: "vpn tailnet mesh wireguard", run: () => root.open = true }] : []

  IpcHandler {
    target: "tailscale"
    function toggle(): void { root.open = !root.open }
  }

  onOpenChanged: if (open) ts.refresh()

  function copy(value, what) {
    if (!value) return;
    Util.copy(value);
    Quickshell.execDetached(["notify-send", "-a", "Tailscale", "-t", "2000", "--", `Copied ${what}`, value]);
  }

  readonly property var activeExitNode: ts.exitNodes.find(n => n.ExitNode === true) || null

  // Machines search: name, DNS name, IPs and OS, case-insensitive.
  property string query: ""
  readonly property var filteredPeers: {
    const q = root.query.trim().toLowerCase();
    if (!q) return ts.peers;
    return ts.peers.filter(p => [p.HostName, p.DNSName, p.OS].concat(p.TailscaleIPs || [])
        .some(v => String(v || "").toLowerCase().includes(q)));
  }

  function peerIp(peer) {
    return (ts.filterIPv4(peer.TailscaleIPs || []))[0] || "";
  }

  PopupPanel {
    open: root.open
    namespace: "tailscale-panel"
    cardWidth: 400
    scrollable: true
    onCloseRequested: root.open = false
    onShown: item => {
      root.query = "";
      item.reset();
    }

    ColumnLayout {
      spacing: 2

      // On opening: an empty search, with the keyboard in it when there are machines.
      function reset() {
        search.text = "";
        if (ts.active && ts.peers.length > 0) search.focusInput();
      }

      PluginTabs { owner: root }

      // ---- Header: switch and status ----
      SectionHeader {
        icon: "󰖂"
        title: "Tailscale"
        checked: ts.active
        showToggle: ts.installed && !ts.needsLogin
        action: ts.installed ? (ts.refreshing ? "…" : "Refresh") : ""
        onActionClicked: ts.refresh()
        onToggled: ts.toggleTailscale()
      }

      PanelRow {
        icon: ts.active ? "󰄬" : "󰅖"
        text: ts.installed ? ts.statusText : "The tailscale CLI isn't installed"
        detail: ts.selfIp
        dim: !ts.active
        clickable: ts.selfIp !== ""
        onClicked: root.copy(ts.selfIp, "IP")
      }

      PanelRow {
        visible: ts.needsLogin
        icon: "󰍂"
        text: "Log in to Tailscale"
        detail: "opens the browser"
        active: true
        onClicked: ts.loginOrUp()
      }

      Text {
        textFormat: Text.PlainText
        visible: text !== ""
        text: ts.actionStatus || ts.lastError
        color: ts.lastError !== "" && ts.actionStatus === "" ? Theme.red : Theme.yellow
        wrapMode: Text.WordWrap
        font.family: Theme.font
        font.pixelSize: 12
        Layout.fillWidth: true
        Layout.leftMargin: 38
        Layout.rightMargin: 10
      }

      // ---- Connections (profiles) ----
      Divider {
        visible: ts.accounts.length > 1 || ts.accountsAccessDenied
        topMargin: 6
      }
      SectionHeader {
        visible: ts.accounts.length > 1 || ts.accountsAccessDenied
        icon: "󰀉"
        title: "Connections"
        showToggle: false
      }
      Repeater {
        model: ts.accounts.length > 1 ? ts.accounts : []
        PanelRow {
          required property var modelData
          icon: "󰀄"
          text: ts.accountLabel(modelData)
          active: String(modelData.id) === ts.selectedAccountId
          detail: String(modelData.id) === ts.switchingAccountId ? "…" : active ? "Current" : ""
          onClicked: ts.switchAccount(modelData.id)
        }
      }
      PanelRow {
        visible: ts.accountsAccessDenied
        icon: "󰌾"
        text: "Authorize this user to manage Tailscale"
        detail: "pkexec"
        onClicked: ts.authorizeTailscaleOperator()
      }

      // ---- Exit node ----
      Divider {
        visible: ts.active && ts.exitNodes.length > 0
        topMargin: 6
      }
      SectionHeader {
        visible: ts.active && ts.exitNodes.length > 0
        icon: "󰖟"
        title: "Exit node"
        showToggle: false
      }
      PanelRow {
        visible: ts.active && ts.exitNodes.length > 0
        icon: "󰅖"
        text: "None"
        active: root.activeExitNode === null
        onClicked: if (root.activeExitNode) ts.setExitNode(root.activeExitNode)
      }
      Repeater {
        model: ts.active ? ts.exitNodes : []
        PanelRow {
          required property var modelData
          icon: ts.osIcon(modelData.OS)
          text: ts.displayHostName(modelData.HostName, modelData.DNSName)
          active: modelData.ExitNode === true
          detail: String(modelData.id || "") === ts.settingExitNodeId ? "…" : !active ? "" : modelData.Online ? "In use" : "In use, offline"
          onClicked: ts.setExitNode(modelData)
        }
      }

      // ---- Machines ----
      Divider {
        visible: ts.active && ts.peers.length > 0
        topMargin: 6
      }
      SectionHeader {
        visible: ts.active && ts.peers.length > 0
        icon: "󰒍"
        title: `Machines (${ts.peers.length} online)`
        showToggle: false
      }

      // Search field.
      InputField {
        id: search
        visible: ts.active && ts.peers.length > 0
        Layout.fillWidth: true
        Layout.leftMargin: 10
        Layout.rightMargin: 10
        Layout.bottomMargin: 4
        icon: "󰍉"
        placeholder: "Search machines (name, IP)"
        onTextChanged: root.query = text
        onEscaped: {
          if (text !== "") text = "";
          else root.open = false;
        }
        onAccepted: if (root.filteredPeers.length > 0) root.copy(root.peerIp(root.filteredPeers[0]), "IP")
      }

      PanelRow {
        visible: ts.active && ts.peers.length > 0 && root.filteredPeers.length === 0
        icon: "󰍉"
        text: "No machines match"
        dim: true
        clickable: false
      }

      Repeater {
        model: ts.active ? root.filteredPeers : []
        PanelRow {
          id: peerRow
          required property var modelData
          readonly property string ip: root.peerIp(modelData)
          icon: ts.osIcon(modelData.OS)
          text: ts.displayHostName(modelData.HostName, modelData.DNSName)
          detail: ip
          onClicked: root.copy(ip, "IP")

          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            onClicked: root.copy(ts.cleanDnsName(peerRow.modelData.DNSName), "DNS name")
          }
        }
      }

      // ---- Footer ----
      Divider {
        visible: ts.loginName !== "" || ts.tailnet !== ""
        topMargin: 6
      }
      PanelRow {
        visible: ts.loginName !== "" || ts.tailnet !== ""
        icon: "󰀄"
        text: [ts.loginName, ts.tailnet].filter(s => s).join("  ·  ")
        dim: true
        clickable: false
      }
    }
  }
}
