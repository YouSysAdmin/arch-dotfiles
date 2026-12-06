// Clipboard history (`qs ipc call clipboard toggle`, SUPER+CTRL+V), from cliphist.
// Choosing an entry copies it back to the clipboard. Paste with SUPER+V.

import Quickshell
import Quickshell.Io
import QtQuick
import "ui"

Scope {
  id: root

  property var entries: []

  Connections {
    target: Panels
    function onClipboardChanged() {
      if (Panels.clipboard) load.running = true;
    }
  }

  // `cliphist list` prints "<id>\t<preview>", newest first. The whole line is
  // what `cliphist decode` expects on stdin.
  Process {
    id: load
    command: ["cliphist", "list"]
    stdout: StdioCollector {
      onStreamFinished: {
        const items = text.split("\n").filter(l => l !== "").map(line => {
          const preview = line.slice(line.indexOf("\t") + 1);
          const binary = preview.startsWith("[[ binary data");
          return {
            text: binary ? preview.replace(/^\[\[ binary data /, "").replace(/ \]\]$/, "") : preview.replace(/\s+/g, " ").slice(0, 300),
            icon: binary ? "󰋩" : "󰅍",
            line: line,
          };
        });
        if (items.length > 0) {
          items.push({ text: "Clear clipboard history", icon: "󰆴", keywords: "wipe delete", wipe: true });
        }
        root.entries = items;
      }
    }
  }

  Picker {
    open: Panels.clipboard
    namespace: "clipboard"
    placeholder: "Search clipboard history"
    items: root.entries
    onCloseRequested: Panels.clipboard = false
    onActivated: item => {
      Panels.clipboard = false;
      if (item.wipe) Quickshell.execDetached(["cliphist", "wipe"]);
      else Quickshell.execDetached(["sh", "-c", 'printf "%s" "$1" | cliphist decode | wl-copy', "sh", item.line]);
    }
  }
}
