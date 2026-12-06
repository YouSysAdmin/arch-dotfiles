// Row of mutually exclusive buttons. options: [{ label, value }].

import QtQuick
import QtQuick.Layouts
import ".."

RowLayout {
  id: root

  property var options: []
  property var current
  signal chosen(var value)

  Layout.fillWidth: true
  Layout.leftMargin: 10
  Layout.rightMargin: 10
  spacing: 6

  Repeater {
    model: root.options

    Rectangle {
      id: button
      required property var modelData
      readonly property bool selected: modelData.value === root.current

      Layout.fillWidth: true
      implicitHeight: 30
      color: selected ? Theme.accent : area.containsMouse ? Theme.selection : Theme.bgLight
      border.width: 1
      border.color: selected ? Theme.accent : Theme.muted

      Text {
        textFormat: Text.PlainText
        anchors.centerIn: parent
        text: button.modelData.label
        color: button.selected ? Theme.bg : Theme.fg
        font.family: Theme.font
        font.pixelSize: 12
        font.bold: button.selected
      }

      MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.chosen(button.modelData.value)
      }
    }
  }
}
