// Timer icon, with the time while a countdown or stopwatch runs or is paused
// (Timers.qml). Click: timer panel. Right click: start/pause.

import QtQuick
import ".."

BarText {
  id: root
  text: !Timers.active ? "󰔛"
      : (Timers.running ? (Timers.isTimer ? "󰔛 " : "󱎫 ") : "󰏤 ") + Timers.barText
  open: Panels.timer
  tint: Timers.active ? Theme.accent : Theme.fg

  // Where the panel goes, also when it's opened over IPC.
  function place() { Panels.timerX = mapToItem(null, width / 2, 0).x; }
  Component.onCompleted: place()
  onXChanged: place()
  // x is within the bar's center row, which moves on its own as the clock and
  // the other widgets settle: measure again whenever the panel opens (a click
  // does it too, IPC doesn't go through here).
  Connections {
    target: Panels
    function onTimerChanged() { if (Panels.timer) root.place(); }
  }

  onClicked: mouse => {
    if (mouse.button === Qt.RightButton) {
      Timers.toggle();
    } else {
      place();
      Panels.timer = !Panels.timer;
    }
  }
}
