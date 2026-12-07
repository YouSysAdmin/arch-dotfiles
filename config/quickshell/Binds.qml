pragma Singleton

// Hyprland's keybindings (`hyprctl binds -j`), read on refresh(): the
// keybindings menu lists them and the launcher shows an item's keys.
//   Binds.list            bindings as hyprctl gives them ({ modmask, key, keycode, description, ... })
//   Binds.mods(b)         ["SUPER", "CTRL", "ALT", "SHIFT"], the ones held
//   Binds.key(b)          the key. Digits and symbols are bound by keycode
//                         (code:N) so they work in both layouts: named here.

import Quickshell
import QtQuick
import "ui"

Singleton {
  id: root

  property var list: []

  function refresh() { load.run(); }

  // modmask bits: SHIFT=1, CTRL=4, ALT=8, SUPER=64.
  function mods(b) {
    const out = [];
    if (b.modmask & 64) out.push("SUPER");
    if (b.modmask & 4) out.push("CTRL");
    if (b.modmask & 8) out.push("ALT");
    if (b.modmask & 1) out.push("SHIFT");
    return out;
  }

  function key(b) {
    if (b.key) return b.key;
    const c = b.keycode;
    return c >= 10 && c <= 18 ? String(c - 9) : c === 19 ? "0" : c === 20 ? "-" : c === 21 ? "=" : `code:${c}`;
  }

  Command {
    id: load
    command: ["hyprctl", "binds", "-j"]
    onDone: out => {
      try {
        const l = JSON.parse(out);
        root.list = Array.isArray(l) ? l : [];
      } catch (e) {
        root.list = [];
      }
    }
  }
}
