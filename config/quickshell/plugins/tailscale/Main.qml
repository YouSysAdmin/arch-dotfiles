// Tailscale plugin

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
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

  IpcHandler {
    target: "tailscale"
    function toggle(): void { root.open = !root.open }
  }

  onOpenChanged: if (open) ts.refresh()

  function copy(value, what) {
    if (!value) return;
    ts.copyToClipboard(value);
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

  Variants {
    model: Quickshell.screens

    PanelWindow {
      required property var modelData

      screen: modelData
      visible: root.open && Hyprland.focusedMonitor?.name === modelData.name
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"

      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: "tailscale-panel"

      onVisibleChanged: if (visible) {
        root.query = "";
        search.text = "";
        if (ts.active && ts.peers.length > 0) search.forceActiveFocus();
        else keys.forceActiveFocus();
      }

      Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: root.open = false
      }

      MouseArea {
        anchors.fill: parent
        onClicked: root.open = false
      }

      Rectangle {
        anchors { top: parent.top; right: parent.right; topMargin: Theme.barHeight + 6; rightMargin: 8 }
        width: 400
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
            Rectangle {
              visible: ts.accounts.length > 1 || ts.accountsAccessDenied
              Layout.fillWidth: true; Layout.topMargin: 6; implicitHeight: 1; color: Theme.muted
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
            Rectangle {
              visible: ts.active && ts.exitNodes.length > 0
              Layout.fillWidth: true; Layout.topMargin: 6; implicitHeight: 1; color: Theme.muted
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
                detail: String(modelData.id || "") === ts.settingExitNodeId ? "…" : active ? "In use" : ""
                onClicked: ts.setExitNode(modelData)
              }
            }

            // ---- Machines ----
            Rectangle {
              visible: ts.active && ts.peers.length > 0
              Layout.fillWidth: true; Layout.topMargin: 6; implicitHeight: 1; color: Theme.muted
            }
            SectionHeader {
              visible: ts.active && ts.peers.length > 0
              icon: "󰒍"
              title: `Machines (${ts.peers.length} online)`
              showToggle: false
            }

            // Search field.
            Rectangle {
              visible: ts.active && ts.peers.length > 0
              Layout.fillWidth: true
              Layout.leftMargin: 10
              Layout.rightMargin: 10
              Layout.bottomMargin: 4
              implicitHeight: 30
              color: Theme.bgLight
              border.width: 1
              border.color: search.activeFocus ? Theme.accent : Theme.muted

              Text {
                textFormat: Text.PlainText
                id: searchIcon
                anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                text: "󰍉"
                color: search.activeFocus ? Theme.accent : Theme.fgDark
                font.family: Theme.font
                font.pixelSize: 14
              }

              TextInput {
                id: search
                anchors { left: searchIcon.right; leftMargin: 8; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                color: Theme.fgBright
                font.family: Theme.font
                font.pixelSize: 13
                clip: true
                onTextChanged: root.query = text
                Keys.onEscapePressed: {
                  if (text !== "") text = "";
                  else root.open = false;
                }
                Keys.onReturnPressed: if (root.filteredPeers.length > 0) root.copy(root.peerIp(root.filteredPeers[0]), "IP")
                Keys.onEnterPressed: if (root.filteredPeers.length > 0) root.copy(root.peerIp(root.filteredPeers[0]), "IP")

                Text {
                  textFormat: Text.PlainText
                  visible: search.text === ""
                  anchors.verticalCenter: parent.verticalCenter
                  text: "Search machines (name, IP)"
                  color: Theme.fgDark
                  font: search.font
                }
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.IBeamCursor
                onClicked: search.forceActiveFocus()
              }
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
            Rectangle {
              visible: ts.loginName !== "" || ts.tailnet !== ""
              Layout.fillWidth: true; Layout.topMargin: 6; implicitHeight: 1; color: Theme.muted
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
    }
  }
}
