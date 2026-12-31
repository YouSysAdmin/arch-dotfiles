// Monitor icon, with a moon while the night light is on and a crossed-out
// sleep sign while the screen is kept awake (KeepAwake.qml). Click: display panel (both of them,
// refresh rate and scale per monitor).

import QtQuick
import ".."

BarText {
  id: root
  text: "󰍹"
  readonly property int gap: Math.round(root.font.pixelSize / 4)
  rightPadding: Nightlight.active || KeepAwake.active ? states.implicitWidth + gap : 0
  open: Panels.display
  onClicked: Panels.display = !Panels.display

  Row {
    id: states
    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
    spacing: root.gap

    // The moon's glyph sits low in the font: a bit higher, so it lines up with
    // the monitor's screen rather than its stand.
    Text {
      visible: Nightlight.active
      textFormat: Text.PlainText
      anchors { verticalCenter: parent.verticalCenter; verticalCenterOffset: -Math.round(root.font.pixelSize / 7) }
      text: "󰖔"
      color: root.color
      font: root.font
    }
    Text {
      visible: KeepAwake.active
      textFormat: Text.PlainText
      anchors.verticalCenter: parent.verticalCenter
      text: "󰒳"
      color: root.color
      font: root.font
    }
  }
}
