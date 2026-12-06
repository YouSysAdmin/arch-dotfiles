// Network status via nmcli. Click: network and Bluetooth panel.

import Quickshell
import Quickshell.Io
import QtQuick
import ".."

BarText {
  id: root

  property string kind: "none"   // wifi | ethernet | none
  property int signal: 0
  property string name: ""

  text: kind === "ethernet" ? "󰀂"
      : kind === "wifi" ? (signal > 75 ? "󰤨" : signal > 50 ? "󰤥" : signal > 25 ? "󰤢" : "󰤟")
      : "󰤮"
  open: Panels.network
  tint: kind === "none" ? Theme.fgDark : Theme.fg
  onClicked: Panels.network = !Panels.network

  function refresh() { if (!poll.running) poll.running = true }

  // Active connection and Wi-Fi signal strength.
  Process {
    id: poll
    command: ["sh", "-c", "nmcli -t -f TYPE,STATE,CONNECTION device; echo ---; nmcli -t -f IN-USE,SIGNAL device wifi list --rescan no"]
    stdout: StdioCollector {
      onStreamFinished: {
        const [devices, wifi] = text.split("---\n");
        let kind = "none", name = "";
        for (const line of devices.trim().split("\n")) {
          const [type, state, conn] = line.split(":");
          if (state !== "connected") continue;
          if (type === "ethernet") { kind = "ethernet"; name = conn; break; }
          if (type === "wifi") { kind = "wifi"; name = conn; }
        }
        const active = (wifi || "").split("\n").find(l => l.startsWith("*"));
        root.signal = active ? parseInt(active.split(":")[1]) : 0;
        root.kind = kind;
        root.name = name;
      }
    }
  }

  // Refresh on NetworkManager changes and every 30 s (signal strength).
  Process {
    running: true
    command: ["nmcli", "monitor"]
    stdout: SplitParser { onRead: root.refresh() }
  }
  Timer {
    interval: 30000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }
}
