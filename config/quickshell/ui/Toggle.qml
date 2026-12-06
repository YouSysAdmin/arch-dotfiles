// On/off switch.

import QtQuick
import ".."

Rectangle {
  id: root

  property bool checked: false
  signal toggled()

  implicitWidth: 34
  implicitHeight: 18
  radius: height / 2
  color: checked ? Theme.accent : Theme.muted

  Rectangle {
    width: parent.height - 4
    height: width
    radius: width / 2
    y: 2
    x: root.checked ? parent.width - width - 2 : 2
    color: Theme.bg
    Behavior on x { NumberAnimation { duration: 120 } }
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: root.toggled()
  }
}
