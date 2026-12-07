// Monitor icon, with a moon while the night light is on. Click: display panel
// (night light, refresh rate and scale per monitor).

import QtQuick
import ".."

BarText {
  id: root
  text: "󰍹"
  // The moon's glyph sits low in the font: drawn on its own, a bit higher, so
  // it lines up with the monitor's screen rather than its stand.
  rightPadding: Nightlight.active ? moon.implicitWidth + Math.round(root.font.pixelSize / 4) : 0
  open: Panels.display
  onClicked: Panels.display = !Panels.display

  Text {
    id: moon
    visible: Nightlight.active
    textFormat: Text.PlainText
    anchors { right: parent.right; verticalCenter: parent.verticalCenter; verticalCenterOffset: -Math.round(root.font.pixelSize / 7) }
    text: "󰖔"
    color: root.color
    font: root.font
  }
}
