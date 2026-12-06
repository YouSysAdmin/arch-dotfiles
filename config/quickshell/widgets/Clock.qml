// Clock: "Sunday 14:55" (formats in hypr/settings.lua, shell.clock_*).
// Click: calendar (CalendarPanel.qml). Right click: toggle the full date.

import Quickshell
import QtQuick
import ".."

BarText {
  id: root

  property bool showDate: false

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }

  text: Qt.locale(Settings.get("clock_locale", "en_US")).toString(clock.date,
      showDate ? Settings.get("clock_format_long", "dddd, d MMMM yyyy  HH:mm") : Settings.get("clock_format", "dddd HH:mm"))
  open: Panels.calendar
  tint: Theme.fgBright
  onClicked: mouse => {
    if (mouse.button === Qt.RightButton) showDate = !showDate;
    else Panels.calendar = !Panels.calendar;
  }
}
