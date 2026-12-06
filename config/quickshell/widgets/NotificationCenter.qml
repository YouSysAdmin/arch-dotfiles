// Notification center's bell (Notifications.qml): the number of unread ones
// next to it, crossed out in do not disturb. Click: the center
// (NotificationsPanel.qml). Right click: do not disturb on/off.

import QtQuick
import ".."

BarText {
  text: (Notifications.dnd ? "󰂛" : Notifications.unread > 0 ? "󰂚" : "󰂜")
      + (Notifications.unread > 0 ? " " + Notifications.unread : "")
  open: Panels.notifications
  tint: Notifications.dnd ? Theme.yellow : Notifications.unread > 0 ? Theme.fgBright : Theme.fg

  // Where the panel goes, also when it's opened by key or IPC.
  function place() { Panels.notificationsX = mapToItem(null, width / 2, 0).x; }
  Component.onCompleted: place()
  onXChanged: place()
  onWidthChanged: place()

  onClicked: mouse => {
    if (mouse.button === Qt.RightButton) {
      Notifications.toggleDnd();
    } else {
      place();
      Panels.notifications = !Panels.notifications;
    }
  }
}
