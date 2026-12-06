// Panel section title with an optional text action and an on/off switch.

import QtQuick
import QtQuick.Layouts
import ".."

RowLayout {
  id: root

  property string icon: ""
  property string title: ""
  property bool checked: false
  property bool showToggle: true
  property string action: ""      // e.g. "Rescan". Empty hides it
  signal toggled()
  signal actionClicked()

  Layout.fillWidth: true
  Layout.topMargin: 6
  Layout.bottomMargin: 4
  Layout.leftMargin: 10
  Layout.rightMargin: 10
  spacing: 10

  Text {
    textFormat: Text.PlainText
    text: root.icon
    color: root.checked ? Theme.accent : Theme.fgDark
    font.family: Theme.font
    font.pixelSize: 16
    Layout.preferredWidth: 18
  }

  Text {
    textFormat: Text.PlainText
    text: root.title
    color: Theme.fgBright
    font.family: Theme.font
    font.pixelSize: 14
    font.bold: true
    Layout.fillWidth: true
  }

  Text {
    textFormat: Text.PlainText
    visible: root.action !== ""
    text: root.action
    color: actionArea.containsMouse ? Theme.accent : Theme.fgDark
    font.family: Theme.font
    font.pixelSize: 12
    MouseArea {
      id: actionArea
      anchors.fill: parent
      anchors.margins: -4
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: root.actionClicked()
    }
  }

  Toggle {
    visible: root.showToggle
    checked: root.checked
    onToggled: root.toggled()
  }
}
