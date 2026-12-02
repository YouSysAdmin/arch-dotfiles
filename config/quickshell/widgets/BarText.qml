// Bar text/icon with click and scroll handling.

import QtQuick
import ".."

Text {
  textFormat: Text.PlainText
  id: root

  signal clicked(var mouse)
  signal scrolled(int delta)

  color: Theme.fg
  font.family: Theme.font
  font.pixelSize: Theme.fontSize
  verticalAlignment: Text.AlignVCenter

  MouseArea {
    anchors.fill: parent
    anchors.margins: -4
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    cursorShape: Qt.PointingHandCursor
    onClicked: mouse => root.clicked(mouse)
    onWheel: wheel => root.scrolled(wheel.angleDelta.y)
  }
}
