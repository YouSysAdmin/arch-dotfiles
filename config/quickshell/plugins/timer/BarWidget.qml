// Timer icon, with the time while a countdown or stopwatch runs or is paused
// (TimerService.qml). Click: timer panel. Right click: start/pause.

import QtQuick
import qs
import qs.widgets

PanelIcon {
  id: root

  // Set by the bar.
  property var plugin: null
  property var settings: ({})
  property var bar: null

  readonly property var timers: plugin?.service ?? null
  readonly property bool active: timers?.active ?? false

  owner: plugin
  text: !active ? "󰔛"
      : (timers.running ? (timers.isTimer ? "󰔛 " : "󱎫 ") : "󰏤 ") + timers.barText
  tint: active ? Theme.accent : Theme.fg

  onClicked: mouse => {
    if (mouse.button === Qt.RightButton) timers?.toggle();
    else toggle();
  }
}
