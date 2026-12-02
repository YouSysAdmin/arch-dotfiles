// Monitor icon. Click: display panel (refresh rate and scale per monitor).

import QtQuick
import ".."

BarText {
  text: "󰍹"
  color: Panels.display ? Theme.accent : Theme.fg
  onClicked: Panels.display = !Panels.display
}
