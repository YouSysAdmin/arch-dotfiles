// A bar widget with a panel under it: keeps the panel's place, colors the icon
// while the panel is open. `panel` is its name in Panels.qml, which has the open
// state (Panels.<panel>) and the icon's x on screen (Panels.<panel>X).

import Quickshell
import Quickshell.Hyprland
import QtQuick
import ".."

BarText {
  id: root

  required property string panel
  readonly property bool panelOpen: Panels[panel]
  open: panelOpen

  // There is one x and a bar per monitor. The panel opens on the focused one.
  readonly property bool onFocused: {
    const name = Hyprland.focusedMonitor?.name;
    return name === undefined || name === QsWindow.window?.screen?.name;
  }

  function place() { Panels[panel + "X"] = mapToItem(null, (width - rightPadding) / 2, 0).x; }
  // Measured when the panel opens, by click, key or IPC. Not before:
  // the icon moves with its neighbours, and nothing here signals that.
  onPanelOpenChanged: if (panelOpen && onFocused) place()

  function toggle() { Panels[panel] = !Panels[panel]; }
}
