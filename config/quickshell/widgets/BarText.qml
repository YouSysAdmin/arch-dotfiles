// Bar text/icon with click and scroll handling. A widget with a panel sets
// `open` while it's showing (accent color, the same on every widget) and its
// own state color as `tint`.

import QtQuick
import ".."

Text {
  textFormat: Text.PlainText
  id: root

  signal clicked(var mouse)
  // Once per wheel notch: up or down.
  signal scrolled(bool up)

  property bool open: false
  property color tint: Theme.fg
  color: open ? Theme.accent : tint
  font.family: Theme.font
  font.pixelSize: Theme.fontSize
  verticalAlignment: Text.AlignVCenter

  WheelSteps { id: steps; onStep: up => root.scrolled(up) }

  MouseArea {
    anchors.fill: parent
    anchors.margins: -4
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    cursorShape: Qt.PointingHandCursor
    onClicked: mouse => root.clicked(mouse)
    onWheel: wheel => steps.add(wheel.angleDelta.y)
  }
}
