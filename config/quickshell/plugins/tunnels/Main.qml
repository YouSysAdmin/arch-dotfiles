// Tunnels plugin: NetworkManager's WireGuard and VPN (OpenVPN, ...) profiles
// in a panel under the bar. Click a tunnel to bring it up or down; under it
// its address, server and traffic, a copy button, autoconnect and remove.
// WireGuard interfaces NetworkManager doesn't own (wg-quick, ...) are listed,
// not controlled. WireGuard .conf and OpenVPN .ovpn files in your Downloads
// folder can be imported with one click.
//
// IPC (target "tunnels"): toggle (panel), toggleAll (all down, or the last
// one used up).
//
// Settings (shell.plugins entry): refresh_seconds (10), stale_seconds (180:
// no data received for this long on a keepalive tunnel marks it), notify
// (true), import_dir (default: Downloads).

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
  readonly property var service: tn

  // For a plugin group (Plugins.qml).
  readonly property string title: "Tunnels"
  readonly property string icon: "󰖂"
  readonly property bool available: tn.present
  readonly property string status: tn.anyStalled ? "warning" : tn.anyActive ? "on" : "off"

  TunnelsService {
    id: tn
    settings: root.settings
    pluginDir: root.pluginDir
    panelOpen: root.open
  }

  IpcHandler {
    target: "tunnels"
    function toggle(): void { root.open = !root.open }
    function toggleAll(): void { tn.toggleAll() }
  }

  // Remove asks once more: the uuid waiting for a second click.
  property string confirmRemove: ""
  onOpenChanged: confirmRemove = ""

  component Label: Text {
    textFormat: Text.PlainText
    color: Theme.fg
    font.family: Theme.font
    font.pixelSize: 12
  }
  component Link: Label {
    id: link
    property color hover: Theme.accent
    signal clicked()
    color: linkArea.containsMouse ? hover : Theme.fgDark
    font.pixelSize: 11
    MouseArea {
      id: linkArea
      anchors { fill: parent; margins: -4 }
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: link.clicked()
    }
  }
  component Divider: Rectangle {
    Layout.fillWidth: true
    Layout.topMargin: 6
    implicitHeight: 1
    color: Theme.muted
  }

  function kindLabel(kind) {
    return kind === "wireguard" ? "WireGuard" : kind === "openvpn" ? "OpenVPN" : String(kind || "VPN");
  }

  // OpenVPN: its certificate expired, or expires within 30 days.
  function certNote(t) {
    if (!t.certEnd) return "";
    const days = (t.certEnd * 1000 - Date.now()) / 86400000;
    return days < 0 ? "certificate expired" : days <= 30 ? `certificate expires in ${Math.ceil(days)} d` : "";
  }

  function tunnelDetail(t) {
    if (tn.busy === t.uuid) return "…";
    if (t.state === "activating") return "connecting…";
    if (t.state === "deactivating") return "disconnecting…";
    if (t.state !== "activated") return certNote(t) || kindLabel(t.kind);
    if (tn.stalled(t)) return "no reply";
    const r = tn.rate(t.device);
    return `↓ ${tn.bytes(r.rxRate)}/s  ↑ ${tn.bytes(r.txRate)}/s`;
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
      WlrLayershell.namespace: "tunnels-panel"

      onVisibleChanged: if (visible) keys.forceActiveFocus()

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

            SectionHeader {
              icon: "󰖂"
              title: "Tunnels"
              checked: tn.activeTunnels.length > 0
              showToggle: tn.tunnels.length > 0
              action: tn.refreshing ? "…" : "Refresh"
              onActionClicked: tn.refresh()
              onToggled: tn.toggleAll()
            }

            Label {
              Layout.fillWidth: true
              Layout.leftMargin: 10
              Layout.rightMargin: 10
              Layout.bottomMargin: 4
              wrapMode: Text.Wrap
              font.pixelSize: 11
              text: !tn.nmcli ? "nmcli isn't available: tunnels are NetworkManager profiles"
                  : tn.lastError !== "" ? tn.lastError
                  : !tn.loaded ? "Loading…"
                  : tn.tunnels.length === 0 ? "No tunnels yet. Import a config file below."
                  : tn.activeTunnels.length === 0 ? "All tunnels are down"
                  : tn.anyStalled ? "Up, but nothing came back from a peer for a while"
                  : tn.activeTunnels.length === 1 ? `${tn.activeTunnels[0].name} is up`
                  : `${tn.activeTunnels.length} tunnels are up`
              color: tn.lastError !== "" || !tn.nmcli ? Theme.red
                  : tn.anyStalled ? Theme.yellow
                  : tn.activeTunnels.length > 0 ? Theme.green : Theme.fgDark
            }

            // ---- Tunnels ----
            Repeater {
              model: tn.tunnels

              ColumnLayout {
                id: tunnel
                required property var modelData
                readonly property var t: modelData
                readonly property bool up: t.state === "activated"
                readonly property var peer: (t.peers || [])[0] || null
                Layout.fillWidth: true
                spacing: 0

                PanelRow {
                  icon: tunnel.up ? (tn.stalled(tunnel.t) ? "󰀦" : "󰌾") : "󰿆"
                  text: tunnel.t.name
                  detail: root.tunnelDetail(tunnel.t)
                  active: tunnel.up
                  clickable: tn.busy !== tunnel.t.uuid
                  onClicked: tn.toggle(tunnel.t)
                }

                // Address, peer, traffic.
                Label {
                  visible: text !== ""
                  Layout.fillWidth: true
                  Layout.leftMargin: 38
                  Layout.rightMargin: 10
                  wrapMode: Text.Wrap
                  font.pixelSize: 11
                  color: Theme.fgDark
                  text: [
                    tunnel.up ? root.certNote(tunnel.t) : "",
                    (tunnel.t.addresses || []).join(", "),
                    tunnel.peer && tunnel.peer.endpoint ? "via " + tunnel.peer.endpoint : "",
                    tunnel.t.full ? "all traffic" : tunnel.peer ? (tunnel.peer.allowed || []).slice(0, 3).join(", ") : "",
                    tunnel.up ? `↓ ${tn.bytes(tunnel.t.rx)}  ↑ ${tn.bytes(tunnel.t.tx)}` : "",
                  ].filter(s => s).join("  ·  ")
                }

                Flow {
                  Layout.fillWidth: true
                  Layout.leftMargin: 38
                  Layout.topMargin: 3
                  Layout.bottomMargin: 6
                  spacing: 14
                  Link {
                    visible: tn.needsSecrets === tunnel.t.uuid
                    text: "Enter the password"
                    color: Theme.accent
                    onClicked: tn.askSecrets(tunnel.t)
                  }
                  Link {
                    visible: (tunnel.t.addresses || []).length > 0
                    text: "Copy address"
                    onClicked: tn.copy(String(tunnel.t.addresses[0]).split("/")[0], "address")
                  }
                  Link {
                    text: tunnel.t.autoconnect ? "Autoconnect: on" : "Autoconnect: off"
                    color: tunnel.t.autoconnect ? Theme.accent : Theme.fgDark
                    onClicked: tn.setAutoconnect(tunnel.t, !tunnel.t.autoconnect)
                  }
                  Link {
                    text: root.confirmRemove === tunnel.t.uuid ? "Click again to remove" : "Remove"
                    hover: Theme.red
                    color: root.confirmRemove === tunnel.t.uuid ? Theme.red : Theme.fgDark
                    onClicked: {
                      if (root.confirmRemove === tunnel.t.uuid) {
                        root.confirmRemove = "";
                        tn.remove(tunnel.t);
                      } else {
                        root.confirmRemove = tunnel.t.uuid;
                      }
                    }
                  }
                }
              }
            }

            // ---- Not NetworkManager's ----
            Divider { visible: tn.unmanaged.length > 0 }
            SectionHeader {
              visible: tn.unmanaged.length > 0
              icon: "󰛳"
              title: "Other interfaces"
              showToggle: false
            }
            Repeater {
              model: tn.unmanaged
              PanelRow {
                required property var modelData
                icon: "󰌾"
                text: modelData.device
                detail: (modelData.addresses || []).join(", ")
                active: true
                clickable: false
              }
            }
            Label {
              visible: tn.unmanaged.length > 0
              Layout.fillWidth: true
              Layout.leftMargin: 10
              Layout.rightMargin: 10
              wrapMode: Text.Wrap
              font.pixelSize: 11
              color: Theme.fgDark
              text: "Not NetworkManager's (wg-quick or another tool): shown here, switched there."
            }

            // ---- Import ----
            Divider {}
            SectionHeader {
              icon: "󰋺"
              title: "Import"
              showToggle: false
            }
            Repeater {
              model: tn.imports
              PanelRow {
                required property var modelData
                icon: "󰈔"
                text: modelData.file
                detail: tn.busy === modelData.path ? "…"
                  : !modelData.valid ? "name too long for an interface"
                  : modelData.kind === "wireguard" ? "import and connect" : "import"
                dim: !modelData.valid
                clickable: modelData.valid && tn.busy === ""
                onClicked: tn.importConfig(modelData)
              }
            }
            Label {
              Layout.fillWidth: true
              Layout.leftMargin: 10
              Layout.rightMargin: 10
              Layout.bottomMargin: 4
              wrapMode: Text.Wrap
              font.pixelSize: 11
              color: Theme.fgDark
              text: tn.imports.length > 0
                  ? "The tunnel is named after the file (WireGuard: at most 15 characters). The file stays where it is."
                  : `Put a WireGuard .conf or OpenVPN .ovpn file in ${tn.importDir || "your Downloads folder"} to import it here.`
            }
          }
        }
      }
    }
  }
}
