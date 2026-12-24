// Notification center's bell (Notifications.qml): the number of unread ones
// next to it, crossed out in do not disturb. Click: the center
// (NotificationsPanel.qml). Right click: do not disturb on/off.

import QtQuick
import ".."

PanelIcon {
  panel: "notifications"
  text: (Notifications.dnd ? "󰂛" : Notifications.unread > 0 ? "󰂚" : "󰂜")
      + (Notifications.unread > 0 ? " " + Notifications.unread : "")
  tint: Notifications.dnd ? Theme.yellow : Notifications.unread > 0 ? Theme.fgBright : Theme.fg

  onClicked: mouse => {
    if (mouse.button === Qt.RightButton) {
      Notifications.toggleDnd();
    } else {
      toggle();
    }
  }
}
