// Now playing (MPRIS): play state and title, shown while a player exists.
// Click: media panel. Middle click: play/pause. Scroll: next/previous track.

import QtQuick
import ".."

BarText {
  readonly property var player: Media.player

  visible: player !== null && Media.title(player) !== ""
  text: (player?.isPlaying ? "󰏤 " : "󰐊 ") + Media.title(player)
  elide: Text.ElideRight
  readonly property real maxWidth: 320   // Bar.qml caps the slot at this
  color: Panels.media ? Theme.accent : Theme.fg

  onClicked: mouse => {
    if (mouse.button === Qt.MiddleButton) player?.togglePlaying();
    else Panels.media = !Panels.media;
  }
  onScrolled: delta => {
    if (delta < 0 && player?.canGoNext) player.next();
    else if (delta > 0 && player?.canGoPrevious) player.previous();
  }
}
