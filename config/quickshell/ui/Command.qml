// Runs a command, collects its stdout and stderr, and reports them in `done`.
// run() while it's still running isn't lost: it runs once more after the
// current run exits, with `command` as it is then (the latest one wins).
//   Command {
//     id: read
//     command: ["asusctl", "profile", "get"]
//     onDone: (out, err, code) => root.parse(out)
//   }
//   read.run()                       // or read.run(["asusctl", ...]) to change it first

import QtQuick
import Quickshell.Io

QtObject {
  id: root

  property var command: []
  // Our own flag, not proc.running: a Process reports running only once it has
  // started, so two run() calls in one go would both start (the second one
  // replacing the first's command).
  property bool busy: false
  readonly property bool running: busy
  // A run was asked for while this one runs: it follows when this one exits.
  property bool pending: false
  signal done(string out, string err, int code)

  function run(argv) {
    if (argv !== undefined) root.command = argv;
    if (root.busy) {
      root.pending = true;
      return;
    }
    start();
  }
  function refresh() { run(); }
  // Sends a signal to the running command (15: SIGTERM). A pending run is dropped.
  function kill(sig) {
    root.pending = false;
    if (proc.running) proc.signal(sig === undefined ? 15 : sig);
  }

  property bool exited: false
  function start() {
    root.exited = false;
    root.busy = true;
    root.pending = false;
    proc.command = root.command;
    proc.running = true;
  }

  function startPending() {
    if (root.pending && !root.busy) start();
  }

  readonly property Process proc: Process {
    stdout: StdioCollector { id: out }
    stderr: StdioCollector { id: err }
    onExited: code => {
      root.exited = true;
      // `pending` is still set here, so a handler can tell this run was overtaken.
      root.done(out.text, err.text, code);
    }
    // Also when it couldn't start at all (no such program): there is no exit
    // then, so `done` comes with code -1.
    onRunningChanged: if (!running) Qt.callLater(root.finished)
  }
  function finished() {
    if (proc.running || !root.busy) return;
    if (!root.exited) root.done("", "", -1);
    root.busy = false;
    if (root.pending) root.startPending();
  }
}
