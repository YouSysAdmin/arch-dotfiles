// Now playing (MPRIS): play state and title, shown while a player exists.
// Click: media panel. Middle click: play/pause. Scroll: next/previous track.

import QtQuick
import qs.widgets

BarText {
  id: root

  // Set by the bar.
  property var plugin: null
  property var settings: ({})
  property var bar: null

  readonly property var player: plugin?.service.player ?? null
  readonly property string title: player ? plugin.service.title(player) : ""

  visible: title !== ""
  text: (player?.isPlaying ? "󰏤 " : "󰐊 ") + title
  elide: Text.ElideRight
  readonly property real maxWidth: 320   // Bar.qml caps the slot at this
  open: plugin?.open ?? false

  onClicked: mouse => {
    if (mouse.button === Qt.MiddleButton) player?.togglePlaying();
    else if (plugin) plugin.open = !plugin.open;
  }
  onScrolled: up => {
    if (!up && player?.canGoNext) player.next();
    else if (up && player?.canGoPrevious) player.previous();
  }
}
