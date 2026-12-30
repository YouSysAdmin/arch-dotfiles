pragma Singleton

// Network status via nmcli, for the bar's icon on every monitor: what's
// connected and the Wi-Fi signal. One `nmcli monitor` for the whole shell:
// `changed` tells when NetworkManager reports something (devices,
// connections), also used by the tunnels plugin.

import Quickshell
import Quickshell.Io
import QtQuick
import "ui"

Singleton {
  id: root

  property string kind: "none"   // wifi | ethernet | none
  property int signal: 0
  // The firewall's kill switch, as loaded (not as set), and whether it stops
  // the internet now: the way out isn't a tunnel.
  property bool killswitch: false
  property bool blocked: false

  signal changed()

  function refresh() { poll.run(); }

  // Active connection and Wi-Fi signal strength.
  Command {
    id: poll
    command: ["sh", "-c", "nmcli -t -f TYPE,STATE device; echo ---; nmcli -t -f IN-USE,SIGNAL device wifi list --rescan no; echo ---; "
      // Asks the routing table only, nothing is sent.
      + "if [ -e /run/dotfiles-killswitch.loaded ]; then dev=$(ip -o route get 1.1.1.1 2>/dev/null | sed -n 's/.* dev \\([^ ]*\\).*/\\1/p'); "
      + "if [ -n \"$dev\" ] && { [ -e \"/sys/class/net/$dev/tun_flags\" ] || grep -qs '^DEVTYPE=wireguard' \"/sys/class/net/$dev/uevent\"; }; then echo tunnel; else echo blocked; fi; fi"]
    onDone: out => {
      const [devices, wifi, guard] = out.split("---\n");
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
      root.killswitch = (guard || "").trim() !== "";
      root.blocked = (guard || "").trim() === "blocked";
    }
  }
  Component.onCompleted: refresh()

  // Several lines come for one change: one reload after them.
  // Started again when it ends (NetworkManager restarted, ...).
  Process {
    id: monitor
    running: true
    command: ["nmcli", "monitor"]
    stdout: SplitParser { onRead: settle.restart() }
    onRunningChanged: if (!running) rewatch.start()
  }
  Timer {
    id: rewatch
    interval: 3000
    onTriggered: {
      monitor.running = true;
      settle.restart();
    }
  }
  Timer {
    id: settle
    interval: 200
    onTriggered: {
      root.refresh();
      root.changed();
    }
  }

  // Nothing signals the Wi-Fi strength.
  Timer {
    interval: 30000
    running: root.kind === "wifi"
    repeat: true
    onTriggered: root.refresh()
  }
}
