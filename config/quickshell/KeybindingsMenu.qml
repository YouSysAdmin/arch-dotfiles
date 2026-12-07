// Searchable list of keybindings (`qs ipc call keybindings toggle`, SUPER+K),
// from `hyprctl binds`. Only bindings with a description are listed (see u.bind
// in hypr/lib.lua). Read-only: Enter just closes it.

import Quickshell
import QtQuick
import "ui"

Scope {
  id: root

  // Only bindings with a description, as "SUPER + CTRL + key".
  readonly property var binds: Binds.list
      .filter(b => b.description)
      .map(b => ({ text: b.description, detail: Binds.mods(b).concat([Binds.key(b)]).join(" + "), icon: "󰌌" }))

  Connections {
    target: Panels
    function onKeybindingsChanged() {
      if (Panels.keybindings) Binds.refresh();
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
