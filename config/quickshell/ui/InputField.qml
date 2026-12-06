// A one-line text field for panels, with a placeholder.
//   InputField { placeholder: "Password, then Enter"; secret: true; onAccepted: ... }

import QtQuick
import ".."

Rectangle {
  id: root

  property alias text: input.text
  property string placeholder: ""
  property bool secret: false
  signal accepted()
  signal escaped()

  function focusInput() { input.forceActiveFocus(); }

  implicitHeight: 30
  color: Theme.bgLight
  border.color: input.activeFocus ? Theme.accent : Theme.muted
  border.width: 1

  TextInput {
    id: input
    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
    verticalAlignment: TextInput.AlignVCenter
    echoMode: root.secret ? TextInput.Password : TextInput.Normal
    color: Theme.fgBright
    font.family: Theme.font
    font.pixelSize: 13
    clip: true
    Keys.onReturnPressed: root.accepted()
    Keys.onEnterPressed: root.accepted()
    Keys.onEscapePressed: root.escaped()

    Text {
      textFormat: Text.PlainText
      visible: input.text === ""
      anchors.verticalCenter: parent.verticalCenter
      text: root.placeholder
      color: Theme.fgDark
      font: input.font
    }
  }
}
