// Text button. `primary` fills it with the accent color.

import QtQuick
import QtQuick.Layouts
import ".."

Rectangle {
  id: root

  property string text: ""
  property bool primary: false
  signal clicked()

  Layout.fillWidth: true
  implicitHeight: 30
  color: primary ? Theme.accent : area.containsMouse ? Theme.selection : Theme.bgLight
  border.width: 1
  border.color: primary ? Theme.accent : Theme.muted

  Text {
    textFormat: Text.PlainText
    anchors.centerIn: parent
    text: root.text
    color: root.primary ? Theme.bg : Theme.fg
    font.family: Theme.font
    font.pixelSize: 12
    font.bold: root.primary
  }

  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
