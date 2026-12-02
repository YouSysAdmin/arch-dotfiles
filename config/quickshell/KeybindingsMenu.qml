// Searchable list of keybindings (`qs ipc call keybindings toggle`, SUPER+K),
// from `hyprctl binds`. Only bindings with a description are listed (see u.bind
// in hypr/lib.lua). Read-only: Enter just closes it.

import Quickshell
import Quickshell.Io
import QtQuick
import "ui"

Scope {
  id: root

  property var binds: []

  Connections {
    target: Panels
    function onKeybindingsChanged() {
      if (Panels.keybindings) load.running = true;
    }
  }

  // modmask bits: SHIFT=1, CTRL=4, ALT=8, SUPER=64. Digits and symbols are bound
  // by keycode (code:N) so they work in both layouts.
  function keys(b) {
    const mods = [];
    if (b.modmask & 64) mods.push("SUPER");
    if (b.modmask & 4) mods.push("CTRL");
    if (b.modmask & 8) mods.push("ALT");
    if (b.modmask & 1) mods.push("SHIFT");
    let key = b.key;
    if (!key) {
      const c = b.keycode;
      key = c >= 10 && c <= 18 ? String(c - 9) : c === 19 ? "0" : c === 20 ? "-" : c === 21 ? "=" : `code:${c}`;
    }
    return mods.concat([key]).join(" + ");
  }

  Process {
    id: load
    command: ["hyprctl", "binds", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          root.binds = JSON.parse(text)
            .filter(b => b.description)
            .map(b => ({ text: b.description, detail: root.keys(b), icon: "󰌌" }));
        } catch (e) {
          root.binds = [];
        }
      }
    }
  }

  Picker {
    open: Panels.keybindings
    namespace: "keybindings"
    placeholder: "Search keybindings"
    boxWidth: 760
    items: root.binds
    onCloseRequested: Panels.keybindings = false
    onActivated: Panels.keybindings = false
  }
}
