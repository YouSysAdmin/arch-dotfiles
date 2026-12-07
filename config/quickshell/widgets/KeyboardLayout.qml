// Current keyboard layout (EN/UA). Click: switch.

import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import ".."

BarText {
  id: root

  property string layout: ""

  function short(name) {
    if (name.startsWith("Ukrainian")) return "UA";
    if (name.startsWith("English")) return "EN";
    return name.slice(0, 2).toUpperCase();
  }

  text: layout
  onClicked: Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"])

  // Initial value: the main keyboard's layout.
  Process {
    running: true
    command: ["hyprctl", "devices", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        let keyboards = [];
        try { keyboards = JSON.parse(text).keyboards || []; } catch (e) { return; }
        const kb = keyboards.find(k => k.main) ?? keyboards[0];
        if (kb) root.layout = root.short(kb.active_keymap);
      }
    }
  }

  // Later changes: activelayout event = "keyboard,Layout name".
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event.name === "activelayout") {
        root.layout = root.short(event.data.split(",").slice(1).join(","));
      }
    }
  }
}
