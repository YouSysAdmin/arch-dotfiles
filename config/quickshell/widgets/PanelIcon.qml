// A bar widget with a panel under it: keeps the panel's place, colors the icon
// while the panel is open. `panel` is its name in Panels.qml, which has the open
// state (Panels.<panel>) and the icon's x on screen (Panels.<panel>X). In a
// plugin's BarWidget.qml it's `owner: root.plugin` instead: the plugin's Main.qml
// with `property bool open` and `property real panelX`.

import Quickshell
import Quickshell.Hyprland
import QtQuick
import ".."

BarText {
  id: root

  property string panel: ""
  property var owner: null
  readonly property bool panelOpen: owner ? owner.open === true : panel !== "" && Panels[panel]
  open: panelOpen

  // There is one x and a bar per monitor. The panel opens on the focused one.
  readonly property bool onFocused: {
    const name = Hyprland.focusedMonitor?.name;
    return name === undefined || name === QsWindow.window?.screen?.name;
  }

  function place() {
    const x = mapToItem(null, (width - rightPadding) / 2, 0).x;
    if (owner) owner.panelX = x;
    else if (panel !== "") Panels[panel + "X"] = x;
  }
  // Measured when the panel opens, by click, key or IPC. Not before:
  // the icon moves with its neighbours, and nothing here signals that.
  onPanelOpenChanged: if (panelOpen && onFocused) place()

  function toggle() {
    if (owner) owner.open = !owner.open;
    else if (panel !== "") Panels[panel] = !Panels[panel];
  }
}
