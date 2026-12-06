// Capture icon: screenshots and screen recording (CapturePanel.qml, under it).
// While recording: a red dot and the time; a click stops it. Right click: a
// screenshot of a region.

import QtQuick
import ".."

BarText {
  id: root
  text: Recorder.recording ? "󰑊 " + Recorder.elapsed : "󰄀"
  // Recording stays red, also with the panel open.
  open: Panels.capture && !Recorder.recording
  tint: Recorder.recording ? Theme.red : Theme.fg

  // Where the panel goes, also when it's opened by key or IPC.
  function place() { Panels.captureX = mapToItem(null, width / 2, 0).x; }
  Component.onCompleted: place()
  onXChanged: place()
  onWidthChanged: place()

  onClicked: mouse => {
    if (Recorder.recording) {
      Recorder.stop();
    } else if (mouse.button === Qt.RightButton) {
      Recorder.shot("region");
    } else {
      place();
      Panels.capture = !Panels.capture;
    }
  }
}
