pragma Singleton

// Keep awake: while it's on, nothing happens by itself when idle (hypridle's dim,
// lock, screen off, suspend: `idle` in hypr/settings.lua). Locking or suspending
// by hand still works. Switched from the launcher, the display panel or
// `qs ipc call awake toggle`. A crossed-out sleep sign next to the bar's
// monitor icon shows it's on.
//
// It's a systemd idle inhibitor, which hypridle respects. Not Quickshell's
// IdleInhibitor: that needs a window on screen, and the bar can be hidden. `cat`
// holds it and ends with its stdin, so it can't outlive the shell. It's kept over
// a reload of the shell, and off again after a restart or a new login.

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
  id: root

  // What really runs, not only what was asked for.
  readonly property bool active: inhibitor.running

  function set(on) { state.wanted = on; }
  function toggle() { set(!state.wanted); }

  PersistentProperties {
    id: state
    reloadableId: "keep-awake"
    property bool wanted: false
  }

  Process {
    id: inhibitor
    running: state.wanted
    stdinEnabled: true
    command: ["systemd-inhibit", "--what=idle", "--mode=block", "--who=Quickshell", "--why=Keep awake is on", "cat"]
    // Ended by itself (0 is a normal exit, switching it off is a signal): it failed.
    onExited: (code, status) => {
      if (status !== 0 || !state.wanted) return;
      console.warn(`keep awake: systemd-inhibit exited with ${code}`);
      state.wanted = false;
    }
  }
}
