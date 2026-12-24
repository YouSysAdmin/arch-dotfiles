// Minimized windows (Minimized.qml): an icon with their count, shown only
// while there are some. Click: the list under it (MinimizedPanel.qml). Right
// click: bring back the last one.

import QtQuick
import ".."

PanelIcon {
  id: root
  panel: "minimized"
  visible: Minimized.count > 0
  text: "󰖰 " + Minimized.count

  onClicked: mouse => {
    if (mouse.button === Qt.RightButton) {
      Minimized.restoreLast();
    } else {
      toggle();
    }
  }
}
