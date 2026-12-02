pragma Singleton

// Do not disturb: mako's "do-not-disturb" mode (config/mako/config hides
// everything but critical notifications in it). Toggled from the bar widget
// and over IPC (`qs ipc call notifications toggleDnd`, SUPER+CTRL+comma).
// The state is read back from makoctl, so a change made with makoctl directly
// shows up at the next check.

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
  id: root

  property bool dnd: false

  function toggleDnd() { run(["makoctl", "mode", "-t", "do-not-disturb"]) }
  function refresh() { run(["makoctl", "mode"]) }

  function run(command) {
    if (mako.running) return;
    mako.command = command;
    mako.running = true;
  }

  // `makoctl mode` and `makoctl mode -t` both print the active modes, one per line.
  Process {
    id: mako
    stdout: StdioCollector {
      onStreamFinished: root.dnd = text.split("\n").some(l => l.trim() === "do-not-disturb")
    }
  }

  // mako restarts in its default mode, and makoctl can change it from outside.
  Timer {
    interval: 30000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }
}
