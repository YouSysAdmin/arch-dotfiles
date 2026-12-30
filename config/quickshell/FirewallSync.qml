// The firewall's settings (settings.lua `firewall`, Settings → Firewall) handed
// to /usr/local/bin/firewall whenever they change, and once at start: `pkexec
// firewall apply` with the settings on stdin. The polkit rule 50-firewall.rules
// lets wheel users do that without a password, and the helper checks every
// value. No window: what's loaded and what was blocked is `dotfiles firewall`.

import Quickshell
import Quickshell.Io
import QtQuick

Scope {
  id: root

  readonly property string helper: "/usr/local/bin/firewall"
  readonly property var cfg: Settings.get("firewall", null)
  readonly property string spec: cfg ? JSON.stringify(cfg) : ""
  property bool available: false
  property string applied: ""

  Process {
    running: true
    command: ["test", "-x", root.helper]
    onExited: code => {
      root.available = code === 0;
      if (root.available) debounce.restart();
    }
  }

  // Settings arrive in bursts while the panel is used: apply once they settle.
  onSpecChanged: if (available) debounce.restart()
  Timer {
    id: debounce
    interval: 1000
    onTriggered: root.apply()
  }

  function apply() {
    if (spec === "" || spec === applied) return;
    if (proc.running) {
      debounce.restart();
      return;
    }
    proc.sent = spec;
    proc.running = true;
  }

  Process {
    id: proc
    property string sent: ""
    command: ["pkexec", root.helper, "apply"]
    stdinEnabled: true
    stdout: StdioCollector { id: out }
    stderr: StdioCollector { id: err }
    // One line of JSON (the helper reads a single line).
    onStarted: write(sent + "\n")
    onExited: code => {
      if (code === 0) {
        root.applied = sent;
        NetworkState.refresh();
        // A helper from before the kill switch ignores it without an error.
        if (JSON.parse(sent).killswitch === true && !out.text.includes("killswitch on")) {
          Quickshell.execDetached(["notify-send", "-a", "Firewall", "-i", "security-low", "-u", "critical", "--",
            "The kill switch is not on", "The installed firewall helper is too old. Run: dotfiles system"]);
        }
      } else {
        const msg = err.text.trim().replace(/^firewall: /, "") || (code === 126 || code === 127 ? "Not allowed" : `Failed (${code})`);
        console.warn(`firewall: ${msg}`);
        Quickshell.execDetached(["notify-send", "-a", "Firewall", "-i", "security-medium", "--",
          "Firewall settings not applied", msg]);
      }
      if (root.spec !== root.applied && code === 0) debounce.restart();
    }
  }
}
