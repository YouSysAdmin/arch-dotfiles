// Capture icon: screenshots and screen recording (CapturePanel.qml, under it).
// While recording: a red dot and the time; a click stops it. Right click: a
// screenshot of a region.

import QtQuick
import ".."

PanelIcon {
  id: root
  panel: "capture"
  text: Recorder.recording ? "󰑊 " + Recorder.elapsed : "󰄀"
  // Recording stays red, also with the panel open.
  open: Panels.capture && !Recorder.recording
  tint: Recorder.recording ? Theme.red : Theme.fg

  onClicked: mouse => {
    if (Recorder.recording) {
      Recorder.stop();
    } else if (mouse.button === Qt.RightButton) {
      Recorder.shot("region");
    } else {
      toggle();
    }
  }
}
