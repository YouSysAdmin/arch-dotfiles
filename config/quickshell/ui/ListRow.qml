// A row of a panel's list that both the keyboard and the mouse select. What's
// inside goes in a row. `pointer` is the list's PointerMoves.
//   ListRow { selected: index === root.current; pointer: moves; onPicked: root.current = index; onClicked: ... }

import QtQuick
import QtQuick.Layouts
import ".."

Rectangle {
  id: root

  property bool selected: false
  required property PointerMoves pointer
  default property alias content: inner.data
  // The mouse moved onto it.
  signal picked()
  signal clicked()

  Layout.fillWidth: true
  implicitHeight: 44
  color: selected || area.containsMouse ? Theme.selection : "transparent"

  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onEntered: if (root.pointer.moved(area)) root.picked()
    onPositionChanged: if (root.pointer.moved(area)) root.picked()
    onClicked: root.clicked()
  }

  RowLayout {
    id: inner
    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
    spacing: 10
  }
}
