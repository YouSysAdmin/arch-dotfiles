// Who uses the microphone, the camera and the screen now. PipeWire's links tell
// about the microphone, screen sharing (through the portal) and cameras used
// through PipeWire. Programs that open /dev/video* themselves come from
// camera-users. All of it is events, nothing polls.
//
// Only running links count: apps keep paused ones, or open one to look at the
// device. Recording the system's sound isn't the microphone (the source is an
// output's monitor). What takes the screen past PipeWire (screenshots,
// gpu-screen-recorder, wlr-screencopy) isn't seen here.
//
// App names are outside data: shown as plain text only. `uses` has plain values,
// never PwNode objects, see AudioPanel.qml.

import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick
import qs

Scope {
  id: root

  property var settings: ({})
  property string pluginDir: ""

  readonly property var kinds: [
    { id: "microphone", title: "Microphone", icon: "󰍬" },
    { id: "camera", title: "Camera", icon: "󰖠" },
    { id: "screen", title: "Screen", icon: "󱒃" },
  ]
  // The kinds in use: [{ id, title, icon, apps: [name] }].
  readonly property var uses: kinds
    .map(k => Object.assign({ apps: apps(k.id) }, k))
    .filter(k => k.apps.length > 0)

  readonly property var ignored: String(settings.ignore || "").split("\n")
    .map(l => l.trim()).filter(l => l !== "")
    .map(p => new RegExp("^" + p.replace(/[.+?^${}()|[\]\\]/g, "\\$&").replace(/\*/g, ".*") + "$", "i"))

  function apps(kind) {
    const names = streams.filter(s => s.kind === kind).map(s => s.app);
    if (kind === "camera") names.push(...cameraUsers.map(n => root.appName(n)));
    return names.filter((n, i) => names.indexOf(n) === i && !root.ignored.some(re => re.test(n))).sort();
  }

  // "firefox" -> "Firefox", from its desktop entry if there is one.
  function appName(name) {
    return DesktopEntries.heuristicLookup(name)?.name || name;
  }

  readonly property var groups: Pipewire.linkGroups.values.filter(g => g && g.source && g.target)
  // The states and properties are only there for tracked objects.
  PwObjectTracker {
    objects: [].concat(root.groups, root.groups.map(g => g.source), root.groups.map(g => g.target))
  }

  // [{ kind, app }]
  readonly property var streams: {
    const out = [];
    for (const g of groups) {
      if (g.state !== PwLinkState.Active) continue;
      const from = g.source.properties || {}, to = g.target.properties || {};
      const source = String(from["media.class"] || "");
      const target = String(to["media.class"] || "");
      let kind = "";
      if (target === "Stream/Input/Audio" && /^Audio\/(Source|Duplex)/.test(source)) kind = "microphone";
      else if (target === "Stream/Input/Video") {
        const camera = from["media.role"] === "Camera" || /^(v4l2_|libcamera)/.test(g.source.name);
        kind = camera ? "camera" : "screen";
      }
      if (kind === "") continue;
      const name = to["application.name"] || to["application.process.binary"] || g.target.description || g.target.name;
      out.push({ kind: kind, app: root.appName(String(name || "Unknown app")) });
    }
    return out;
  }

  property var cameraUsers: []
  Process {
    running: root.pluginDir !== ""
    stdinEnabled: true
    command: [root.pluginDir + "/camera-users"]
    stdout: SplitParser {
      onRead: line => {
        try { root.cameraUsers = Array.from(JSON.parse(line)).map(String); } catch (e) {}
      }
    }
    onExited: code => {
      root.cameraUsers = [];
      console.warn(`privacy: camera-users exited with ${code}, cameras opened directly don't show`);
    }
  }
}
