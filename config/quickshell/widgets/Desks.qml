// Desks (Desks.qml): an icon, dim while the open desk has no window on its
// workspaces (a click on it in the list brings them back), an hourglass while
// one opens. Click: the desks under it (DesksPanel.qml).
// Right click: Settings → Desks.

import Quickshell.Hyprland
import QtQuick
import ".."

BarText {
  id: root
  readonly property string name: Desks.current
  readonly property var ids: Desks.list.find(d => d.name === name)?.workspaces ?? []
  readonly property bool empty: !Hyprland.workspaces.values.some(ws => ids.includes(ws.id) && ws.toplevels.values.length > 0)
  text: Desks.busy !== "" ? "󰔟" : "󰕰"
  open: Panels.desks
  tint: Desks.busy !== "" ? Theme.yellow : name !== "" && empty ? Theme.fgDark : Theme.fg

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
