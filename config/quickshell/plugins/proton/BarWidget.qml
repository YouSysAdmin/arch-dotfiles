// Proton VPN shield in the bar. Hidden when Proton's libraries aren't installed.
//   left click: panel
//   right click: connect to the fastest server, or disconnect
//   middle click: restart the backend (picks up changes made elsewhere)

import QtQuick
import QtQuick.Layouts
import qs

Item {
  id: root

  // Set by the bar.
  property var plugin: null
  property var settings: ({})
  property var bar: null

  readonly property var vpn: plugin ? plugin.service : null
  readonly property bool showCountry: settings.show_country !== false
  readonly property bool busy: vpn !== null && (vpn.busy === "connect" || vpn.busy === "disconnect"
    || vpn.state === "connecting" || vpn.state === "disconnecting")

  visible: vpn !== null && vpn.started && vpn.available
  implicitWidth: row.implicitWidth
  implicitHeight: Theme.barHeight

  RowLayout {
    id: row
    anchors.centerIn: parent
    spacing: 4

    Text {
      id: icon
      textFormat: Text.PlainText
      text: root.vpn && root.vpn.connected ? "󰕥" : "󰒙"
      color: root.plugin && root.plugin.open ? Theme.accent
        : !root.vpn ? Theme.fgDark
        : root.vpn.state === "error" ? Theme.red
        : root.busy ? Theme.yellow
        : root.vpn.connected ? Theme.accent
        : Theme.fgDark
      font.family: Theme.font
      font.pixelSize: Theme.fontSize

      SequentialAnimation on opacity {
        running: root.busy
        loops: Animation.Infinite
        onRunningChanged: if (!running) icon.opacity = 1
        NumberAnimation { to: 0.35; duration: 500 }
        NumberAnimation { to: 1; duration: 500 }
      }
    }

    Text {
      textFormat: Text.PlainText
      visible: root.showCountry && root.vpn !== null && root.vpn.connected && text !== ""
      text: root.vpn && root.vpn.server ? root.vpn.server.country : ""
      color: Theme.fg
      font.family: Theme.font
      font.pixelSize: Theme.fontSize
    }
  }

  MouseArea {
    anchors.fill: parent
    anchors.margins: -4
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    cursorShape: Qt.PointingHandCursor
    onClicked: mouse => {
      if (!root.plugin) return;
      if (mouse.button === Qt.RightButton) root.vpn.toggleConnection();
      else if (mouse.button === Qt.MiddleButton) root.vpn.restart();
      else root.plugin.open = !root.plugin.open;
    }
  }
}
