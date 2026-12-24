// A one-line text field for panels, with a placeholder and an optional icon
// (a glyph on the left, accent while the field has focus).
//   InputField { placeholder: "Password, then Enter"; secret: true; onAccepted: ... }
//   InputField { icon: "󰍉"; placeholder: "Search"; onTextChanged: ... }

import QtQuick
import ".."

Rectangle {
  id: root

  property alias text: input.text
  property string placeholder: ""
  property bool secret: false
  property string icon: ""
  property int fontSize: 13
  property alias validator: input.validator
  property alias maximumLength: input.maximumLength
  property alias selectionColor: input.selectionColor
  readonly property bool focused: input.activeFocus
  signal accepted()
  signal escaped()
  // Changed by typing (not by setting `text`).
  signal edited()

  function focusInput() { input.forceActiveFocus(); }

  implicitHeight: 30
  color: Theme.bgLight
  border.color: input.activeFocus ? Theme.accent : Theme.muted
  border.width: 1

  // A click anywhere in it (the icon too) puts the cursor in the field.
  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.IBeamCursor
    onClicked: input.forceActiveFocus()
  }

  Text {
    id: iconText
    textFormat: Text.PlainText
    visible: root.icon !== ""
    anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
    text: root.icon
    color: input.activeFocus ? Theme.accent : Theme.fgDark
    font.family: Theme.font
    font.pixelSize: 14
  }

  TextInput {
    id: input
    anchors {
      top: parent.top; bottom: parent.bottom; right: parent.right; rightMargin: 8
      left: root.icon !== "" ? iconText.right : parent.left; leftMargin: 8
    }
    verticalAlignment: TextInput.AlignVCenter
    echoMode: root.secret ? TextInput.Password : TextInput.Normal
    color: Theme.fgBright
    font.family: Theme.font
    font.pixelSize: root.fontSize
    clip: true
    onTextEdited: root.edited()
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
