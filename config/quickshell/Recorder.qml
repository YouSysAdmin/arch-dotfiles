pragma Singleton

// Screenshots and screen recording for the capture panel and the bar's capture
// icon. The work is done by misc/bin/screenshot (grim, satty) and
// misc/bin/screenrecord (gpu-screen-recorder). A recording in progress is
// $XDG_RUNTIME_DIR/screenrecord.json ({ pid, start, file }, written by
// screenrecord, gone when it stops), checked every second.
//
// The panel's switches (audio, microphone, fps) go to
// ~/.local/state/screenrecord.json and win over the `screenrecord` table in
// hypr/settings.lua, also for ALT+PRINT.

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
  id: root

  function bin(name) { return Quickshell.env("HOME") + "/.local/bin/" + name; }

  // Recording now: since `start` (epoch ms), into `file`.
  property bool recording: false
  property real start: 0
  property string file: ""
  property real now: Date.now()
  readonly property string elapsed: {
    const s = Math.max(0, Math.floor((now - start) / 1000));
    const mm = String(Math.floor(s / 60) % 60).padStart(2, "0"), ss = String(s % 60).padStart(2, "0");
    return s >= 3600 ? `${Math.floor(s / 3600)}:${mm}:${ss}` : `${mm}:${ss}`;
  }

  FileView {
    id: stateFile
    path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/screenrecord.json"
    printErrors: false
    onLoaded: {
      try {
        const d = JSON.parse(text());
        root.start = Number(d.start) || Date.now();
        root.file = String(d.file || "");
        root.recording = true;
      } catch (e) {
        root.recording = false;
      }
    }
    onLoadFailed: root.recording = false
  }
  Timer {
    interval: 1000
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: {
      root.now = Date.now();
      stateFile.reload();
    }
  }

  // Switches: the panel's choice, else settings.lua.
  property var choices: ({})
  readonly property var defaults: Settings.get("screenrecord", {}) || {}
  function option(key, fallback) {
    if (choices[key] !== undefined) return choices[key];
    if (defaults[key] !== undefined) return defaults[key];
    return fallback;
  }
  readonly property bool audio: option("audio", true) === true
  readonly property bool microphone: option("microphone", false) === true
  readonly property int fps: Number(option("fps", 60)) || 60
  function setOption(key, value) {
    const c = Object.assign({}, choices);
    c[key] = value;
    choices = c;
    choicesFile.setText(JSON.stringify(c) + "\n");
  }
  FileView {
    id: choicesFile
    path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/screenrecord.json"
    printErrors: false
    onLoaded: {
      try {
        const d = JSON.parse(text());
        root.choices = d && typeof d === "object" ? d : {};
      } catch (e) {}
    }
  }

  // Runs a command once the panel is off the screen (it would be in the shot).
  property var pending: []
  function later(cmd) {
    Panels.capture = false;
    pending = cmd;
    delay.restart();
  }
  Timer {
    id: delay
    interval: 250
    onTriggered: Quickshell.execDetached(root.pending)
  }

  // region, output or window.
  function shot(mode) { later([bin("screenshot"), mode]); }
  // region or output; stops a recording in progress instead.
  function record(mode) {
    if (recording) stop();
    else later([bin("screenrecord"), mode]);
  }
  function stop() { Quickshell.execDetached([bin("screenrecord"), "stop"]); }
  function pickColor() { later(["hyprpicker", "-a"]); }
  function openFolder(kind) {
    Panels.capture = false;
    Quickshell.execDetached([bin(kind === "videos" ? "screenrecord" : "screenshot"), "folder"]);
  }
}
