// A small square button with a glyph.
//   IconButton { icon: "󰅁"; onClicked: ... }

import QtQuick
import ".."

Rectangle {
  id: root

  property string icon: ""
  signal clicked()

  implicitWidth: 28
  implicitHeight: 28
  color: area.containsMouse ? Theme.selection : "transparent"

  Label {
    anchors.centerIn: parent
    text: root.icon
    color: Theme.fgDark
    font.pixelSize: 13
    horizontalAlignment: Text.AlignHCenter
  }
  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
