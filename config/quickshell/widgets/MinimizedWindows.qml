// Minimized windows (Minimized.qml): an icon with their count, shown only
// while there are some. Click: the list under it (MinimizedPanel.qml). Right
// click: bring back the last one.

import QtQuick
import ".."

BarText {
  id: root
  visible: Minimized.count > 0
  text: "󰖰 " + Minimized.count
  open: Panels.minimized

  // Where the panel goes, also when it's opened by key or IPC.
  function place() { Panels.minimizedX = mapToItem(null, width / 2, 0).x; }
  Component.onCompleted: place()
  onXChanged: place()
  onWidthChanged: place()

  onClicked: mouse => {
    if (mouse.button === Qt.RightButton) {
      Minimized.restoreLast();
    } else {
      place();
      Panels.minimized = !Panels.minimized;
    }
  }
}
