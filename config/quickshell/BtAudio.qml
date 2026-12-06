pragma Singleton

// Bluetooth audio for the Bluetooth panel (ConnectionsPanel.qml): per connected
// headset, its mode (music: A2DP, calls: HSP/HFP with the microphone) and codec,
// from the PipeWire card BlueZ makes for it (`pactl -f json list cards`), set
// with `pactl set-card-profile`. While the panel is open, `pactl subscribe`
// reloads on card changes, so WirePlumber's own switch to the headset profile
// (when an app opens the microphone) shows up too.
//
// Card and profile names come from PipeWire: checked before they go to pactl
// (separate argv entries); descriptions are shown as plain text only.

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
  id: root

  // Set by the panel while it's open: watch for changes.
  property bool watching: false

  // "58:18:62:B7:0B:15" -> { card, profile, mode ("music" | "calls" | "off"),
  //   codec, music: [{ profile, codec }], calls: [...] } (best first)
  property var cards: ({})
  function forDevice(address) { return cards[String(address || "").toUpperCase()] ?? null; }

  // "High Fidelity Playback (A2DP Sink, codec LDAC)" -> "LDAC"
  function codecOf(description) {
    const m = /codec ([^),]+)\)/.exec(String(description || ""));
    const c = m ? m[1].trim() : "";
    return c === "MSBC" ? "mSBC" : c;
  }

  function parse(text) {
    let list;
    try { list = JSON.parse(text); } catch (e) { return; }
    const out = {};
    for (const c of Array.isArray(list) ? list : []) {
      const name = String(c.name || "");
      if (!name.startsWith("bluez_card.")) continue;
      const address = String(c.properties?.["api.bluez5.address"] || "").toUpperCase();
      if (!/^([0-9A-F]{2}:){5}[0-9A-F]{2}$/.test(address)) continue;
      const profiles = Object.entries(c.profiles || {})
        .filter(([, p]) => p.available !== false)
        .sort(([, a], [, b]) => (b.priority || 0) - (a.priority || 0))
        .map(([id, p]) => ({ profile: id, codec: codecOf(p.description) }));
      const active = String(c.active_profile || "");
      out[address] = {
        card: name,
        profile: active,
        mode: active.startsWith("a2dp") ? "music" : active.startsWith("headset") ? "calls" : "off",
        codec: codecOf(c.profiles?.[active]?.description),
        music: profiles.filter(p => p.profile.startsWith("a2dp")),
        calls: profiles.filter(p => p.profile.startsWith("headset")),
      };
    }
    cards = out;
  }

  function refresh() {
    if (!lister.running) lister.running = true;
  }
  Process {
    id: lister
    command: ["pactl", "-f", "json", "list", "cards"]
    stdout: StdioCollector { onStreamFinished: root.parse(text) }
  }

  function setProfile(entry, profile) {
    if (!entry || !/^bluez_card\.[0-9A-Za-z_]+$/.test(entry.card)) return;
    if (!entry.music.concat(entry.calls).some(p => p.profile === profile)) return;
    Quickshell.execDetached(["pactl", "set-card-profile", entry.card, profile]);
    settle.restart();
  }
  // Music or calls, with the best codec the headset offers for it.
  function setMode(entry, mode) {
    const list = mode === "calls" ? entry?.calls : entry?.music;
    if (list && list.length > 0 && entry.mode !== mode) setProfile(entry, list[0].profile);
  }

  onWatchingChanged: if (watching) refresh()
  Process {
    running: root.watching
    command: ["pactl", "subscribe"]
    stdout: SplitParser {
      onRead: line => { if (line.includes(" on card ")) settle.restart(); }
    }
  }
  Timer {
    id: settle
    interval: 250
    onTriggered: root.refresh()
  }
}
