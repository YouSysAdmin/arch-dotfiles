pragma Singleton

// Pending package updates for the bar's updates widget: repo (checkupdates) +
// AUR (yay -Qua, if installed). One check for every bar: checkupdates keeps
// its temporary database in one place per user, so two at once fail.

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
  id: root

  property int count: 0

  function refresh() { if (!check.running) check.running = true }

  // checkupdates uses a temporary copy of the sync database, so it never
  // touches the system one. Exit code 2 just means "no updates".
  Process {
    id: check
    command: ["sh", "-c", "{ checkupdates 2>/dev/null; command -v yay >/dev/null && yay -Qua 2>/dev/null; } | grep -c ."]
    stdout: StdioCollector {
      onStreamFinished: root.count = parseInt(text) || 0
    }
  }

  // Update in a floating terminal; count again when it closes.
  function update() { if (!updater.running) updater.running = true }
  Process {
    id: updater
    command: ["uwsm-app", "--", "ghostty", "--class=TUI.float.update", "-e", "update-system"]
    onExited: root.refresh()
  }

  Timer {
    interval: Settings.get("update_check_minutes", 30) * 60 * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }
}
