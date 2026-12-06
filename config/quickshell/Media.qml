pragma Singleton

// Media players over MPRIS (mpv with mpv-mpris, browsers, Spotify, ...): which
// one the bar widget and the media panel show. That is the one picked in the
// panel while it exists, else the one playing, else the first.

import Quickshell
import Quickshell.Services.Mpris
import QtQuick

Singleton {
  id: root

  readonly property var players: Mpris.players.values
  property string picked: ""   // dbusName chosen in the media panel

  readonly property var player: {
    const list = root.players || [];
    if (list.length === 0) return null;
    return list.find(p => p.dbusName === root.picked) || list.find(p => p.isPlaying) || list[0];
  }

  // Album art only from local files or HTTPS: the URL comes from the player
  // (and from there often from a web page), so no other schemes.
  function artUrl(p) {
    const url = String(p?.trackArtUrl || "");
    return url.length < 4096 && /^(file|https):\/\//.test(url) ? url : "";
  }

  function title(p) {
    return p?.trackTitle || p?.identity || "";
  }
}
