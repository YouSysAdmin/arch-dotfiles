// The open desk (Desks.qml): its icon and name, an hourglass with what it
// waits for while one opens. Click: the desks under it (DesksPanel.qml).
// Right click: Settings → Desks.

import QtQuick
import ".."

BarText {
  id: root
  readonly property string name: Desks.current
  text: Desks.busy !== "" ? "󰔟 " + Desks.busy
      : name !== "" ? "󰕰 " + name
      : "󰕰"
  open: Panels.desks
  tint: Desks.busy !== "" ? Theme.yellow : Theme.fg
  readonly property real maxWidth: 220
  elide: Text.ElideRight

  function place() { Panels.desksX = mapToItem(null, width / 2, 0).x; }
  Component.onCompleted: place()
  onXChanged: place()
  onWidthChanged: place()

  onClicked: mouse => {
    if (mouse.button === Qt.RightButton) {
      Panels.settingsPage = "desks";
      Panels.settings = true;
    } else {
      place();
      Panels.desks = !Panels.desks;
    }
  }
}
