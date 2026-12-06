// Clickable panel row: icon, label, detail text on the right.

import QtQuick
import QtQuick.Layouts
import ".."

Rectangle {
  id: row

  property string icon: ""
  property string text: ""
  property string detail: ""
  property bool active: false   // highlighted, e.g. connected
  property bool dim: false
  property bool clickable: true
  signal clicked()

  Layout.fillWidth: true
  implicitHeight: 34
  color: clickable && area.containsMouse ? Theme.selection : "transparent"

  RowLayout {
    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
    spacing: 10

    Text {
      textFormat: Text.PlainText
      text: row.icon
      color: row.active ? Theme.accent : row.dim ? Theme.fgDark : Theme.fg
      font.family: Theme.font
      font.pixelSize: 15
      Layout.preferredWidth: 18
    }

    Text {
      textFormat: Text.PlainText
      text: row.text
      color: row.active ? Theme.fgBright : row.dim ? Theme.fgDark : Theme.fg
      font.family: Theme.font
      font.pixelSize: 13
      font.bold: row.active
      elide: Text.ElideRight
      Layout.fillWidth: true
    }

    Text {
      textFormat: Text.PlainText
      visible: text !== ""
      text: row.detail
      color: row.active ? Theme.accent : Theme.fgDark
      font.family: Theme.font
      font.pixelSize: 12
    }
  }

  MouseArea {
    id: area
    anchors.fill: parent
    enabled: row.clickable
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: row.clicked()
  }
}
