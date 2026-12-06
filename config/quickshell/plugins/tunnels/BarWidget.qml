// Tunnels icon in the bar, shown when there are tunnels (NetworkManager
// WireGuard or VPN profiles, other WireGuard interfaces) or a file to import.
// Dim while all are down, yellow when an up WireGuard tunnel gets nothing back
// from its peer.
//   left click: panel
//   right click: all down, or the last one used up
//   middle click: refresh

import QtQuick
import qs

Item {
  id: root

  // Set by the bar.
  property var plugin: null
  property var settings: ({})
  property var bar: null

  readonly property var tn: plugin ? plugin.service : null

  visible: tn !== null && tn.present
  implicitWidth: icon.implicitWidth
  implicitHeight: Theme.barHeight

  Text {
    id: icon
    anchors.centerIn: parent
    textFormat: Text.PlainText
    text: "󰖂"
    color: root.plugin && root.plugin.open ? Theme.accent
        : !root.tn || !root.tn.anyActive ? Theme.fgDark
        : root.tn.anyStalled ? Theme.yellow
        : Theme.fg
    font.family: Theme.font
    font.pixelSize: Theme.fontSize
  }

  MouseArea {
    anchors.fill: parent
    anchors.margins: -4
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    cursorShape: Qt.PointingHandCursor
    onClicked: mouse => {
      if (!root.plugin) return;
      if (mouse.button === Qt.RightButton) root.tn.toggleAll();
      else if (mouse.button === Qt.MiddleButton) root.tn.refresh();
      else root.plugin.open = !root.plugin.open;
    }
  }
}
