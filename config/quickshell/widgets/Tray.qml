// System tray. Left click: activate (or the menu for menu-only items such as
// Steam), right click: menu, middle click: secondary action. Menus are drawn
// by TrayMenu.qml in the shell's own style.

import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick
import ".."

Row {
  id: root

  required property var bar
  spacing: 8
  // No icons: hidden, so the bar doesn't keep a gap for it.
  visible: items.count > 0

  Repeater {
    id: items
    model: SystemTray.items

    IconImage {
      id: icon
      required property SystemTrayItem modelData

      implicitSize: 16
      source: modelData.icon

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
          const item = icon.modelData;
          if (mouse.button === Qt.MiddleButton) {
            item.secondaryActivate();
          } else if (mouse.button === Qt.RightButton || item.onlyMenu) {
            if (!item.hasMenu) return;
            if (Panels.trayItem === item) {
              Panels.trayItem = null;
            } else {
              Panels.trayX = icon.mapToItem(null, icon.width / 2, 0).x;
              Panels.trayItem = item;
            }
          } else {
            item.activate();
          }
        }
      }
    }
  }
}
