pragma Singleton

// Minimized windows: SUPER+M moves the active window to the hidden workspace
// special:minimized (bindings.lua); this lists them for the bar's icon, its
// panel (MinimizedPanel.qml) and the launcher, and brings them back to the
// workspace you're on. `qs ipc call minimized restoreLast` (SUPER+ALT+M),
// `... restoreAll`, `... toggle`.
//
// Window titles are outside data: shown as plain text only. Addresses are
// checked (hex only) before they go into a dispatcher.

import Quickshell
import Quickshell.Hyprland
import QtQuick

Singleton {
  id: root

  readonly property string workspace: "special:minimized"

  // When each window was minimized (this session), for the order: newest first.
  property var since: ({})

  // [{ address, title, cls, name, icon, focus }] as Hyprland lists them.
  readonly property var found: {
    return Hyprland.toplevels.values
      .filter(t => t.workspace?.name === root.workspace)
      .map(t => {
        const ipc = t.lastIpcObject || {};
        const cls = String(ipc.class || t.wayland?.appId || "");
        const entry = cls ? DesktopEntries.heuristicLookup(cls) : null;
        return {
          address: root.hex(t.address),
          title: String(t.title || ipc.title || cls || "Window"),
          cls: cls,
          name: entry?.name || cls,
          icon: entry?.icon || "",
          focus: Number(ipc.focusHistoryID ?? 1e9),
        };
      })
      .filter(w => w.address !== "");
  }
  // The same, newest first.
  readonly property var windows: found.slice().sort((a, b) =>
      (since[b.address] || 0) - (since[a.address] || 0) || a.focus - b.focus)
  readonly property int count: windows.length

  // Note the time a window shows up here; forget the ones that left.
  onFoundChanged: {
    const next = {};
    for (const w of found) next[w.address] = since[w.address] || Date.now();
    since = next;
  }

  // "0x5633c71c29d0", from an address with or without 0x; "" if it isn't hex.
  function hex(address) {
    const a = String(address || "").replace(/^0x/, "");
    return /^[0-9a-f]+$/i.test(a) ? "0x" + a.toLowerCase() : "";
  }

  // To the focused workspace, focused.
  function restore(address) {
    const a = hex(address);
    const ws = Hyprland.focusedWorkspace?.id;
    if (a === "" || ws === undefined || ws === null) return;
    Hyprland.dispatch(`hl.dsp.window.move({ workspace = "${Number(ws)}", follow = true, window = "address:${a}" })`);
  }
  function restoreLast() {
    if (count > 0) restore(windows[0].address);
    else Quickshell.execDetached(["notify-send", "-a", "Windows", "-t", "1500", "--", "No minimized windows"]);
  }
  // Oldest first, so the newest ends up focused.
  function restoreAll() {
    for (const w of windows.slice().reverse()) restore(w.address);
    Panels.minimized = false;
  }

  // Asks it to close (it may want to save). Still here a second later: it's
  // waiting for an answer, so bring it back.
  function close(address) {
    const a = hex(address);
    if (a === "") return;
    Hyprland.dispatch(`hl.dsp.window.close({ window = "address:${a}" })`);
    pendingClose = a;
    closeCheck.restart();
  }
  property string pendingClose: ""
  Timer {
    id: closeCheck
    interval: 1000
    onTriggered: {
      if (root.windows.some(w => w.address === root.pendingClose)) {
        Panels.minimized = false;
        root.restore(root.pendingClose);
      }
    }
  }

  function iconUrl(icon) {
    if (!icon) return "";
    if (icon.startsWith("/")) return "file://" + icon;
    return Quickshell.iconPath(icon, true);
  }
}
