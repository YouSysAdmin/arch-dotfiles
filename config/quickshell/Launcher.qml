// App launcher (`qs ipc call launcher toggle`, SUPER+SPACE).
// Lists desktop entries, most launched first (counts kept in
// ~/.local/state/launcher-history.json). Entries matching launcher-hidden
// (next to this file, from the repo) or launcher-hidden.local (yours, created
// by bin/install-local.sh) are left out. Apps start through uwsm-app and
// gtk-launch, so each gets its own systemd scope. Terminal apps open in ghostty.

import Quickshell
import Quickshell.Io
import QtQuick
import "ui"

Scope {
  id: root

  property var counts: ({})

  FileView {
    id: history
    path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/launcher-history.json"
    printErrors: false
    onLoaded: {
      try { root.counts = JSON.parse(text()) || {}; } catch (e) { root.counts = {}; }
    }
  }

  // launcher-hidden (repo) and launcher-hidden.local (yours): one ID or name
  // per line, `*` wildcards, `#` comments.
  property var hiddenRepo: []
  property var hiddenLocal: []
  readonly property var hidden: hiddenRepo.concat(hiddenLocal)

  function patterns(text) {
    return text.split("\n")
      .map(l => l.replace(/#.*/, "").trim())
      .filter(l => l !== "")
      .map(p => new RegExp("^" + p.replace(/[.+?^${}()|[\]\\]/g, "\\$&").replace(/\*/g, ".*") + "$", "i"));
  }

  readonly property string configDir: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/quickshell"

  FileView {
    path: root.configDir + "/launcher-hidden"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.hiddenRepo = root.patterns(text())
    onLoadFailed: root.hiddenRepo = []
  }

  FileView {
    path: root.configDir + "/launcher-hidden.local"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.hiddenLocal = root.patterns(text())
    onLoadFailed: root.hiddenLocal = []
  }

  function isHidden(e) {
    return root.hidden.some(re => re.test(e.id) || re.test(e.name));
  }

  function iconUrl(icon) {
    if (!icon) return "";
    if (icon.startsWith("/")) return "file://" + icon;
    return Quickshell.iconPath(icon, true);
  }

  // ASUS settings only where asusctl is installed.
  property bool hasAsusctl: false
  Process {
    running: true
    command: ["sh", "-c", "command -v asusctl"]
    onExited: code => root.hasAsusctl = code === 0
  }

  // Snapshots only where / is on Btrfs with snapper (system/btrfs).
  property bool hasSnapshots: false
  Process {
    running: true
    command: ["test", "-x", "/usr/local/bin/snapshot-rollback"]
    onExited: code => root.hasSnapshots = code === 0
  }

  // The shell's own panels, found by name like apps.
  readonly property var panels: [
    ...(root.hasAsusctl ? [{ text: "ASUS", detail: "Profiles, keyboard lighting, firmware options", icon: "󰌢", panel: "asus", keywords: "asusctl rog armoury aura keyboard backlight fan power" }] : []),
    { text: "Play link", detail: "Video or stream from the clipboard (mpv)", icon: "󰐊", action: "play", keywords: "youtube url mpv video stream clipboard" },
    { text: "Play link as audio", detail: "Sound only, from the clipboard (mpv)", icon: "󰝚", action: "audio", keywords: "youtube url mpv music audio stream clipboard" },
    { text: "Settings", detail: "Keyboard, touchpad, appearance, fonts, bar", icon: "󰒓", panel: "settings", keywords: "preferences config options" },
    { text: "Display", detail: "Refresh rate and scale", icon: "󰍹", panel: "display", keywords: "monitor screen resolution hz" },
    { text: "Theme", detail: "Color theme", icon: "󰏘", panel: "themes", keywords: "colors palette dark light" },
    { text: "Wallpaper", detail: "Desktop background", icon: "󰸉", panel: "wallpaper", keywords: "background image" },
    ...(root.hasSnapshots ? [{ text: "Snapshots", detail: "Btrfs snapshots of /, roll back", icon: "󰁯", panel: "snapshots", keywords: "snapper btrfs backup restore rollback undo update" }] : []),
  ]

  readonly property var apps: {
    const c = root.counts;
    const shellItems = root.panels.map(p => Object.assign({ image: "", entry: { id: "shell:" + (p.panel || p.action) } }, p));
    const list = shellItems.concat((DesktopEntries.applications.values || [])
      .filter(e => !e.noDisplay && !root.isHidden(e))
      .map(e => ({
        text: e.name,
        detail: e.genericName || "",
        image: root.iconUrl(e.icon),
        icon: "󰣆",
        keywords: (e.keywords || []).join(" ") + " " + e.id + " " + (e.comment || ""),
        entry: e,
      })));
    list.sort((a, b) => ((c[b.entry.id] || 0) - (c[a.entry.id] || 0)) || a.text.localeCompare(b.text));
    return list;
  }

  // "Play link": the clipboard's text (at most 4 KB), played by mpv only if it is
  // a single http(s) URL. It goes to mpv as its own argument after "--", so it
  // can neither run through a shell nor pass for an mpv option.
  function playableUrl(text) {
    const url = text.trim();
    if (url.length === 0 || url.length > 2048) return "";
    if (/[\s\x00-\x1f\x7f]/.test(url)) return "";
    return /^https?:\/\/[^\/\s?#]+/i.test(url) ? url : "";
  }

  Process {
    id: clipboard
    property bool audio: false
    command: ["sh", "-c", "wl-paste --no-newline --type text 2>/dev/null | head -c 4096"]
    stdout: StdioCollector {
      onStreamFinished: {
        const url = root.playableUrl(text);
        if (url === "") {
          Quickshell.execDetached(["notify-send", "-a", "Media", "Nothing to play", "Copy an http(s) link first."]);
          return;
        }
        const mode = clipboard.audio ? ["--no-video", "--force-window=no"] : ["--force-window=immediate"];
        Quickshell.execDetached(["uwsm-app", "--", "mpv"].concat(mode, ["--", url]));
      }
    }
  }

  function launch(app) {
    const e = app.entry;
    const next = Object.assign({}, root.counts);
    next[e.id] = (next[e.id] || 0) + 1;
    root.counts = next;
    history.setText(JSON.stringify(next) + "\n");

    if (app.action === "play" || app.action === "audio") {
      clipboard.audio = app.action === "audio";
      clipboard.running = true;
    } else if (app.panel === "wallpaper") {
      Quickshell.execDetached(["qs", "ipc", "call", "wallpaper", "toggle"]);
    } else if (app.panel) {
      Panels[app.panel] = true;
    } else if (e.runInTerminal) {
      // Drop the %f/%u field codes a launcher would otherwise fill in.
      const cmd = (e.command || []).filter(w => !/^%[a-zA-Z]$/.test(w));
      Quickshell.execDetached(["uwsm-app", "--", Settings.get("terminal", "ghostty"), "-e"].concat(cmd));
    } else {
      Quickshell.execDetached(["uwsm-app", "--", "gtk-launch", "--", e.id + ".desktop"]);
    }
  }

  Picker {
    open: Panels.launcher
    namespace: "launcher"
    placeholder: "Search apps"
    items: root.apps
    onCloseRequested: Panels.launcher = false
    onActivated: item => {
      Panels.launcher = false;
      root.launch(item);
    }
  }
}
