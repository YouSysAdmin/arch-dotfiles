// Capture icon: screenshots and screen recording (Main.qml, under it). While
// recording: a red dot and the time; a click stops it. Right click: a screenshot
// of a region.

import QtQuick
import qs
import qs.widgets

PanelIcon {
  id: root

  // Set by the bar.
  property var plugin: null
  property var settings: ({})
  property var bar: null

  readonly property var recorder: plugin?.service ?? null
  readonly property bool recording: recorder?.recording ?? false

  owner: plugin
  text: recording ? "󰑊 " + recorder.elapsed : "󰄀"
  // Recording stays red, also with the panel open.
  open: panelOpen && !recording
  tint: recording ? Theme.red : Theme.fg

  onClicked: mouse => {
    if (recording) recorder.stop();
    else if (mouse.button === Qt.RightButton) recorder?.shot("region");
    else toggle();
  }
}
