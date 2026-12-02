// Pending package updates: repo (checkupdates) + AUR (yay -Qua, if installed).
// Hidden when there are none. Click: update in a floating terminal. The count
// is refreshed when that window closes.

import Quickshell
import Quickshell.Io
import QtQuick
import ".."

BarText {
  id: root

  property int count: 0

  visible: count > 0
  text: `󰚰 ${count}`
  color: Theme.yellow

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

  Process {
    id: update
    command: ["uwsm-app", "--", "ghostty", "--class=TUI.float.update", "-e", "update-system"]
    onExited: root.refresh()
  }

  onClicked: if (!update.running) update.running = true

  Timer {
    interval: Settings.get("update_check_minutes", 30) * 60 * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }
}
