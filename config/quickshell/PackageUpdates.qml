pragma Singleton

// Pending package updates for the bar's updates widget: repo (checkupdates) +
// AUR (yay -Qua, if installed). One check for every bar: checkupdates keeps
// its temporary database in one place per user, so two at once fail.

import Quickshell
import Quickshell.Io
import QtQuick
import "ui"

Singleton {
  id: root

  property int count: 0

  // Asked while a check runs (the update just ended): checked again after it.
  function refresh() { check.run() }

  // checkupdates uses a temporary copy of the sync database, so it never
  // touches the system one. Exit code 2 just means "no updates", 1 that the
  // check failed (offline, ...): no output then, and the last count stays.
  Command {
    id: check
    command: ["sh", "-c", "repo=$(checkupdates 2>/dev/null); [ $? -eq 1 ] && exit 1; { printf '%s\\n' \"$repo\"; command -v yay >/dev/null && yay -Qua 2>/dev/null; } | grep -c ."]
    onDone: out => {
      const n = parseInt(out);
      if (!isNaN(n)) root.count = n;
    }
  }

  // Update in a floating terminal; count again when it closes.
  function update() { if (!updater.running) updater.running = true }
  Process {
    id: updater
    command: ["uwsm-app", "--", "tui-float", "update-system"]
    onExited: root.refresh()
  }

  // Updated some other way (pacman/yay in a terminal): pacman's local database
  // changes, so count again. Polled once a minute (a stat, cheap), and only
  // after the transaction ends (no db.lck), so the count isn't taken halfway.
  property string dbStamp: ""
  Command {
    id: dbState
    command: ["sh", "-c", "[ -e /var/lib/pacman/db.lck ] && exit 1; stat -c %Y /var/lib/pacman/local"]
    onDone: (out, err, code) => {
      const stamp = out.trim();
      if (code !== 0 || !stamp) return;
      if (root.dbStamp && stamp !== root.dbStamp) root.refresh();
      root.dbStamp = stamp;
    }
  }
  Timer {
    interval: 60 * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: dbState.run()
  }

  Timer {
    interval: Settings.get("update_check_minutes", 30) * 60 * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }
}
