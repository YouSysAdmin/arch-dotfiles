// Timer icon, with the time while a countdown or stopwatch runs or is paused
// (Timers.qml). Click: timer panel. Right click: start/pause.

import QtQuick
import ".."

PanelIcon {
  id: root
  panel: "timer"
  text: !Timers.active ? "󰔛"
      : (Timers.running ? (Timers.isTimer ? "󰔛 " : "󱎫 ") : "󰏤 ") + Timers.barText
  tint: Timers.active ? Theme.accent : Theme.fg

  onClicked: mouse => {
    if (mouse.button === Qt.RightButton) {
      Timers.toggle();
    } else {
      toggle();
    }
  }
}
