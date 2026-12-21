pragma Singleton

// Desks: named desktops (misc/bin/desk). The list and the open desk come from
// `desk list`, read again whenever ~/.local/state/desks.json changes. While a
// desk opens, $XDG_RUNTIME_DIR/desks-busy holds what it's waiting for.
// Everything that changes desks runs `desk` detached: it notifies itself.
// `qs ipc call desks toggle` (the panel), `... open <name>`.
//
// Desk names are the user's own text: shown as plain text only, and passed to
// `desk` as one argument (never through a shell).

import Quickshell
import Quickshell.Io
import QtQuick
import "ui"

Singleton {
  id: root

  // desks.enabled in hypr/settings.lua. Off: no icon, panel or launcher entry.
  readonly property bool enabled: Settings.get("desks", {}).enabled !== false
  // [{ name, icon, workspaces: [ids], windows: [labels] }]
  property var list: []
  property string current: ""
  // What an opening desk waits for ("" while none opens).
  property string busy: ""

  function open(name) { run(["open", name]); }
  function capture(name) { run(["capture", name]); }
  function rename(from, to) { run(["rename", from, to]); }
  function remove(name) { run(["delete", name]); }
  function empty() { run(["empty"]); }

  function run(args) {
    Quickshell.execDetached([Util.bin("desk")].concat(args));
    root.watch();
  }
  // Seconds left to look for the busy file. A watch doesn't see a file that
  // doesn't exist yet, so after a start (here, or a desks.json change from
  // `desk` run elsewhere) it's read every second for a while.
  property int polls: 0
  function watch() { root.polls = 10; }
  // desks.json is replaced whole (written aside, then renamed), which a watch
  // can miss: read the list again when an opening ends, while looking for the
  // busy file, and when a panel opens.
  function refresh() { lister.run(); }
  onBusyChanged: lister.run()

  Command {
    id: lister
    command: [Util.bin("desk"), "list"]
    onDone: (out, err, code) => {
      if (code !== 0) return;
      try {
        const data = JSON.parse(out);
        root.list = Array.isArray(data.desks) ? data.desks : [];
        root.current = String(data.current || "");
      } catch (e) {}
    }
  }

  FileView {
    path: Util.state("desks.json")
    watchChanges: true
    printErrors: false
    onFileChanged: { lister.run(); root.watch(); }
    onLoaded: lister.run()
    onLoadFailed: lister.run()
  }
  FileView {
    id: busyFile
    path: Util.runtime("desks-busy")
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.busy = text().trim()
    onLoadFailed: root.busy = ""
  }
  Timer {
    interval: 1000
    repeat: true
    running: root.busy !== "" || root.polls > 0
    onTriggered: {
      if (root.polls > 0) root.polls--;
      busyFile.reload();
      lister.run();
    }
  }
}
