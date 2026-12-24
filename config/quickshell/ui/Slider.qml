// Horizontal slider, value 0..1. Drag or click to set, scroll to step by 5%.

import QtQuick
import ".."

Item {
  id: root

  property real value: 0
  property bool dim: false
  signal moved(real value)
  signal released()           // end of a drag or click, or half a second after scrolling

  // Being dragged or scrolled, `released` still to come.
  readonly property bool active: area.pressed || settle.running

  implicitHeight: 18

  function set(v) {
    root.moved(Math.max(0, Math.min(1, v)));
  }

  Rectangle {
    id: track
    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
    height: 4
    radius: 2
    color: Theme.muted

    Rectangle {
      width: Math.max(0, Math.min(1, root.value)) * parent.width
      height: parent.height
      radius: parent.radius
      color: root.dim ? Theme.fgDark : Theme.accent
    }
  }

  Rectangle {
    x: Math.max(0, Math.min(1, root.value)) * (root.width - width)
    anchors.verticalCenter: parent.verticalCenter
    width: 12
    height: 12
    radius: 6
    color: root.dim ? Theme.fgDark : Theme.fgBright
  }

  MouseArea {
    id: area
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onPressed: mouse => root.set(mouse.x / width)
    onPositionChanged: mouse => { if (pressed) root.set(mouse.x / width); }
    onReleased: { settle.stop(); root.released(); }
    onWheel: wheel => {
      root.set(root.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05));
      settle.restart();
    }
  }

  Timer { id: settle; interval: 500; onTriggered: root.released() }
}
