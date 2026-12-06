// Monitor icon, with a moon while the night light is on. Click: display panel
// (night light, refresh rate and scale per monitor).

import QtQuick
import ".."

BarText {
  text: Nightlight.active ? "󰍹 󰖔" : "󰍹"
  open: Panels.display
  onClicked: Panels.display = !Panels.display
}
