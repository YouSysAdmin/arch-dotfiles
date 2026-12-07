// Clipboard history (`qs ipc call clipboard toggle`, SUPER+CTRL+V), from cliphist.
// Choosing an entry copies it back to the clipboard. Paste with SUPER+V.
// Shift+Del deletes the chosen entry. Ctrl+Shift+Del (twice) or "Clear clipboard
// history" (Enter twice) wipes the history and empties the clipboard itself.

import Quickshell
import Quickshell.Io
import QtQuick
import "ui"

Scope {
  id: root

  property var entries: []
  // Waiting for the second Ctrl+Shift+Del or Enter on "Clear".
  property bool confirmWipe: false

  Connections {
    target: Panels
    function onClipboardChanged() {
      root.confirmWipe = false;
      if (Panels.clipboard) load.running = true;
    }
  }

  readonly property var wipeItem: ({
    text: "Clear clipboard history",
    detail: root.confirmWipe ? "Enter again to clear" : "Ctrl+Shift+Del",
    icon: "󰆴",
    keywords: "wipe delete clear",
    key: "wipe",
    wipe: true,
  })
  readonly property var items: entries.length > 0 ? entries.concat([wipeItem]) : []

  // `cliphist list` prints "<id>\t<preview>", newest first. The whole line is
  // what `cliphist decode` and `cliphist delete` expect on stdin.
  Process {
    id: load
    command: ["cliphist", "list"]
    stdout: StdioCollector {
      onStreamFinished: {
        root.entries = text.split("\n").filter(l => l !== "").map(line => {
          const preview = line.slice(line.indexOf("\t") + 1);
          const binary = preview.startsWith("[[ binary data");
          return {
            text: binary ? preview.replace(/^\[\[ binary data /, "").replace(/ \]\]$/, "") : preview.replace(/\s+/g, " ").slice(0, 300),
            icon: binary ? "󰋩" : "󰅍",
            key: line,
            line: line,
          };
        });
      }
    }
  }

  function remove(item) {
    Quickshell.execDetached(["sh", "-c", 'printf "%s\\n" "$1" | cliphist delete', "sh", item.line]);
    root.entries = root.entries.filter(e => e.line !== item.line);
  }

  // The history and what's on the clipboard now (and the primary selection):
  // emptied first, so the watcher has nothing to store again.
  function wipe() {
    root.confirmWipe = false;
    root.entries = [];
    Quickshell.execDetached(["sh", "-c", "wl-copy --clear; wl-copy --primary --clear; cliphist wipe"]);
  }

  function askWipe() {
    if (root.confirmWipe) {
      Panels.clipboard = false;
      root.wipe();
    } else {
      root.confirmWipe = true;
    }
  }

  Picker {
    open: Panels.clipboard
    namespace: "clipboard"
    placeholder: "Search clipboard history"
    items: root.items
    hint: root.confirmWipe
      ? "Ctrl+Shift+Del again to clear the history and the clipboard"
      : "Enter copy    Shift+Del delete    Ctrl+Shift+Del clear all"
    onCloseRequested: Panels.clipboard = false
    onKeyPressed: (event, item) => {
      if (event.key !== Qt.Key_Delete || !(event.modifiers & Qt.ShiftModifier)) {
        // Any other key cancels a pending wipe. Not Enter (its second press on
        // "Clear") and not the modifiers alone (on the way to Ctrl+Shift+Del).
        const keep = [Qt.Key_Return, Qt.Key_Enter, Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R];
        if (!keep.includes(event.key)) root.confirmWipe = false;
        return;
      }
      event.accepted = true;
      if (event.modifiers & Qt.ControlModifier) root.askWipe();
      else if (item && !item.wipe) root.remove(item);
    }
    onActivated: item => {
      if (item.wipe) {
        root.askWipe();
        return;
      }
      Panels.clipboard = false;
      Quickshell.execDetached(["sh", "-c", 'printf "%s" "$1" | cliphist decode | wl-copy', "sh", item.line]);
    }
  }
}
