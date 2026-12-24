// A horizontal strip of cards with the current one in the middle, for the theme
// and wallpaper pickers. Left/Right, H/L and the wheel step through it. Enter
// emits `accepted`, Esc `escaped`, other keys come as `keyPressed`.

import QtQuick

ListView {
  id: root

  property int itemWidth: 280
  signal accepted()
  signal escaped()
  signal keyPressed(var event)

  orientation: ListView.Horizontal
  spacing: 16
  clip: true
  focus: true
  keyNavigationEnabled: true
  highlightRangeMode: ListView.StrictlyEnforceRange
  preferredHighlightBegin: (width - itemWidth) / 2
  preferredHighlightEnd: (width + itemWidth) / 2
  highlightMoveDuration: 150

  // The keyboard in the strip, on card i.
  function start(i) {
    show(i);
    forceActiveFocus();
  }
  function show(i) {
    currentIndex = i;
    positionViewAtIndex(i, ListView.Center);
  }

  Keys.onReturnPressed: accepted()
  Keys.onEnterPressed: accepted()
  Keys.onEscapePressed: escaped()
  Keys.onPressed: event => {
    if (event.key === Qt.Key_H) decrementCurrentIndex();
    else if (event.key === Qt.Key_L) incrementCurrentIndex();
    else keyPressed(event);
  }

  // Mouse wheel / touchpad: one step per notch, touchpad deltas add up.
  property real wheelAccum: 0
  WheelHandler {
    onWheel: event => {
      const d = event.angleDelta.x !== 0 ? -event.angleDelta.x : event.angleDelta.y;
      root.wheelAccum += d;
      while (root.wheelAccum >= 120) { root.decrementCurrentIndex(); root.wheelAccum -= 120; }
      while (root.wheelAccum <= -120) { root.incrementCurrentIndex(); root.wheelAccum += 120; }
    }
  }
}
