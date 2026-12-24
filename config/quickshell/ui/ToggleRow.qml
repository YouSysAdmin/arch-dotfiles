// A setting with a switch: title and note on the left. An `error` takes the
// note's place.

import QtQuick
import QtQuick.Layouts
import ".."

RowLayout {
  id: root

  property string title: ""
  property string note: ""
  property string error: ""
  property bool checked: false
  signal toggled()

  Layout.fillWidth: true
  Layout.leftMargin: 10
  Layout.rightMargin: 10
  Layout.topMargin: 4
  Layout.bottomMargin: 4
  spacing: 16

  ColumnLayout {
    Layout.fillWidth: true
    spacing: 1
    Label {
      Layout.fillWidth: true
      text: root.title
      font.pixelSize: 13
    }
    Label {
      Layout.fillWidth: true
      text: root.error || root.note
      color: root.error ? Theme.red : Theme.fgDark
      font.pixelSize: 11
      wrapMode: Text.WordWrap
    }
  }
  Toggle {
    checked: root.checked
    onToggled: root.toggled()
  }
}
