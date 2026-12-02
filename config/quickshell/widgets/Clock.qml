// Clock: "Sunday 14:55" (formats in hypr/settings.lua, shell.clock_*). Click: toggle full date.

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
  color: Theme.fgBright
  onClicked: showDate = !showDate
}
