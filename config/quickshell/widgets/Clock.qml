// Clock: "Sunday 14:55" (formats in hypr/settings.lua, shell.clock_*).
// Click: the calendar plugin's panel. Right click, or any without that plugin:
// toggle the full date.

import Quickshell
import QtQuick
import ".."

BarText {
  id: root

  property bool showDate: false
  readonly property var calendar: Plugins.instances.calendar ?? null

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }

  text: Qt.locale(Settings.get("clock_locale", "en_US")).toString(clock.date,
      showDate ? Settings.get("clock_format_long", "dddd, d MMMM yyyy  HH:mm") : Settings.get("clock_format", "dddd HH:mm"))
  open: calendar?.open ?? false
  tint: Theme.fgBright
  onClicked: mouse => {
    if (mouse.button === Qt.RightButton || !calendar) showDate = !showDate;
    else calendar.open = !calendar.open;
  }
}
