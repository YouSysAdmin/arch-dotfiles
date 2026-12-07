// Label, slider over [min, max] in steps of `step`, and the value. `chosen`
// comes when the slider is let go or scrolling stops. The value shown follows the drag.

import QtQuick
import QtQuick.Layouts
import ".."

RowLayout {
  id: root

  property string label: ""
  property real value: 1
  property real min: 0
  property real max: 1
  property real step: 0.05
  property int decimals: 2
  signal chosen(real value)

  property real dragging: NaN
  readonly property real shown: isNaN(dragging) ? value : dragging

  Layout.fillWidth: true
  Layout.leftMargin: 10
  Layout.rightMargin: 10
  spacing: 10

  Text {
    textFormat: Text.PlainText
    Layout.preferredWidth: 90
    text: root.label
    color: Theme.fgDark
    font.family: Theme.font
    font.pixelSize: 11
  }
  Slider {
    Layout.fillWidth: true
    value: root.max > root.min ? (root.shown - root.min) / (root.max - root.min) : 0
    onMoved: v => root.dragging = Math.round((root.min + v * (root.max - root.min)) / root.step) * root.step
    onReleased: {
      if (!isNaN(root.dragging)) root.chosen(Number(root.dragging.toFixed(root.decimals)));
      root.dragging = NaN;
    }
  }
  Text {
    textFormat: Text.PlainText
    Layout.preferredWidth: 34
    horizontalAlignment: Text.AlignRight
    text: root.shown.toFixed(root.decimals)
    color: Theme.fg
    font.family: Theme.font
    font.pixelSize: 11
  }
}
