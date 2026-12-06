// Volume via PipeWire. Scroll: change, click: audio panel, right click: mute.

import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import ".."

BarText {
  id: root

  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var audio: sink?.audio
  readonly property int percent: Math.round((audio?.volume ?? 0) * 100)
  readonly property bool muted: audio?.muted ?? true

  // Without a tracker the PipeWire node properties don't update.
  PwObjectTracker { objects: root.sink ? [root.sink] : [] }

  text: muted ? "󰝟" : percent > 66 ? "󰕾" : percent > 33 ? "󰖀" : "󰕿"
  // As wide as the widest icon, so the icons next to it don't shift with the volume.
  Text { id: loud; visible: false; textFormat: Text.PlainText; font: root.font; text: "󰕾" }
  Text { id: mute; visible: false; textFormat: Text.PlainText; font: root.font; text: "󰝟" }
  rightPadding: Math.max(0, loud.contentWidth - contentWidth, mute.contentWidth - contentWidth)
  open: Panels.audio
  tint: muted ? Theme.fgDark : Theme.fg

  onClicked: mouse => {
    if (mouse.button === Qt.RightButton) {
      if (audio) audio.muted = !audio.muted;
    } else {
      Panels.audio = !Panels.audio;
    }
  }
  onScrolled: delta => {
    if (audio) audio.volume = Math.max(0, Math.min(1, audio.volume + (delta > 0 ? 0.05 : -0.05)));
  }
}
