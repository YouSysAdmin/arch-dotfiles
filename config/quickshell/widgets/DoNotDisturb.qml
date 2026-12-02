// Do not disturb indicator: shown only while it's on. Click turns it off.

import QtQuick
import ".."

BarText {
  visible: Notifications.dnd
  text: "󰂛"
  color: Theme.yellow
  onClicked: Notifications.toggleDnd()
}
