// Network status via nmcli. Click: network and Bluetooth panel.

import Quickshell
import Quickshell.Io
import QtQuick
import ".."

BarText {
  id: root

  property string kind: "none"   // wifi | ethernet | none
  property int signal: 0

  text: kind === "ethernet" ? "󰀂"
      : kind === "wifi" ? (signal > 75 ? "󰤨" : signal > 50 ? "󰤥" : signal > 25 ? "󰤢" : "󰤟")
      : "󰤮"
  open: Panels.network
  tint: kind === "none" ? Theme.fgDark : Theme.fg
  onClicked: Panels.network = !Panels.network

  // A change during a poll polls again after it (else it'd wait up to 30 s).
  property bool again: false
  function refresh() {
    if (poll.running) again = true;
    else poll.running = true;
  }

  // Active connection and Wi-Fi signal strength.
  Process {
    id: poll
    onExited: if (root.again) { root.again = false; poll.running = true; }
    command: ["sh", "-c", "nmcli -t -f TYPE,STATE,CONNECTION device; echo ---; nmcli -t -f IN-USE,SIGNAL device wifi list --rescan no"]
    stdout: StdioCollector {
      onStreamFinished: {
        const [devices, wifi] = text.split("---\n");
        let kind = "none";
        for (const line of devices.trim().split("\n")) {
          const [type, state] = line.split(":");
          if (state !== "connected") continue;
          if (type === "ethernet") { kind = "ethernet"; break; }
          if (type === "wifi") kind = "wifi";
        }
        const active = (wifi || "").split("\n").find(l => l.startsWith("*"));
        root.signal = active ? parseInt(active.split(":")[1]) : 0;
        root.kind = kind;
      }
    }
  }

  // Refresh on NetworkManager changes and every 30 s (signal strength).
  // Started again when it ends (NetworkManager restarted, ...).
  Process {
    id: monitor
    running: true
    command: ["nmcli", "monitor"]
    stdout: SplitParser { onRead: root.refresh() }
    onExited: rewatch.start()
  }
  Timer { id: rewatch; interval: 3000; onTriggered: monitor.running = true }
  Timer {
    interval: 30000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }
}
