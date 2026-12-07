// A small text link: dim, `hover` colored under the mouse. Setting `color`
// replaces both (e.g. an accent link that stays accent).
//   TextAction { text: "Clear all"; hover: Theme.red; onClicked: ... }

import QtQuick
import ".."

Label {
  id: root

  property color hover: Theme.accent
  signal clicked()

  color: area.containsMouse ? hover : Theme.fgDark
  font.pixelSize: 11

  MouseArea {
    id: area
    anchors { fill: parent; margins: -4 }
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
