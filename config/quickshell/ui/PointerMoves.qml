// Tells a real move of the mouse from rows that appear or scroll under a
// resting pointer (they get hover events too). A list selects the row under the
// mouse only when moved() says so, so opening it, typing or scrolling never
// takes the selection from the keyboard.
//   PointerMoves { id: moves }                 // moves.reset() when the list opens,
//                                                // moves.scrolled() on the wheel
//   MouseArea {
//     id: area
//     onEntered: if (moves.moved(area)) select(index)
//     onPositionChanged: if (moves.moved(area)) select(index)
//   }

import QtQuick

QtObject {
  property bool known: false
  property point last: Qt.point(0, 0)
  // The wheel moves the rows under the pointer on purpose: those count.
  property bool wheel: false

  // The next event only tells where the pointer rests.
  function reset() {
    known = false;
    wheel = false;
  }
  function scrolled() { wheel = true; }

  function moved(area) {
    const p = area.mapToItem(null, area.mouseX, area.mouseY);
    const real = wheel || (known && (p.x !== last.x || p.y !== last.y));
    last = Qt.point(p.x, p.y);
    known = true;
    return real;
  }
}
