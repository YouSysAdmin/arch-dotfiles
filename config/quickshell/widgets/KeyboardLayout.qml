// Current keyboard layout (KeyboardState.qml). Click: switch.

import Quickshell
import ".."

BarText {
  text: KeyboardState.layout
  onClicked: Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"])
}
