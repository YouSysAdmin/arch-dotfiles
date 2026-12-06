// App launcher (`qs ipc call launcher toggle`, SUPER+SPACE).
// Lists desktop entries, most launched first (counts kept in
// ~/.local/state/launcher-history.json), the shell's panels and system actions
// (update, lock, power, do not disturb, ...). Items with a keybinding show it,
// from `hyprctl binds` by the binding's description. System actions aren't
// counted, so Shutdown never climbs to the top; Log out, Reboot and Shutdown
// ask for a second Enter. Entries matching launcher-hidden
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

  // System actions: run `cmd` (argv) or `ipc` (qs ipc call <target> <fn>).
  // `confirm`: shown in place of the detail after the first Enter; the second runs it.
  readonly property var system: [
    { text: "Update system", detail: PackageUpdates.count > 0 ? `${PackageUpdates.count} updates waiting` : "Packages (pacman, AUR)", icon: "󰚰", action: "update", keywords: "upgrade pacman yay packages updates" },
    { text: "Lock", detail: "Lock the screen", icon: "󰌾", cmd: ["loginctl", "lock-session"], bind: "Lock screen", keywords: "lock screen hyprlock" },
    { text: "Suspend", detail: "Sleep", icon: "󰤄", cmd: ["systemctl", "suspend"], keywords: "sleep suspend power" },
    { text: "Log out", detail: "End the session", icon: "󰍃", cmd: ["uwsm", "stop"], confirm: "Enter again to log out", keywords: "logout log out exit session power" },
    { text: "Reboot", detail: "Restart the computer", icon: "󰜉", cmd: ["systemctl", "reboot"], confirm: "Enter again to reboot", keywords: "restart reboot power" },
    { text: "Shutdown", detail: "Turn the computer off", icon: "󰐥", cmd: ["systemctl", "poweroff"], confirm: "Enter again to shut down", keywords: "shutdown power off poweroff turn off" },
    { text: "Power menu", detail: "Lock, suspend, log out, reboot, shut down", icon: "󰐥", ipc: ["power", "toggle"], bind: "Power menu", keywords: "power session" },
    { text: "Do not disturb", detail: Notifications.dnd ? "On: turn off" : "Off: turn on", icon: Notifications.dnd ? "󰂛" : "󰂚", ipc: ["notifications", "toggleDnd"], bind: "Toggle do not disturb", keywords: "dnd notifications silence quiet focus" },
    { text: "Night light", detail: Nightlight.active ? "On: turn off" : "Off: turn on", icon: "󰖔", ipc: ["nightlight", "toggle"], bind: "Night light on/off", keywords: "night light warm sunset blue" },
    { text: "Notifications", detail: "Notification center", icon: "󰂚", ipc: ["notifications", "toggle"], bind: "Notification center", keywords: "notification center history" },
    { text: "Screenshot", detail: "Select a region", icon: "󰹑", shot: "region", bind: "Screenshot region", keywords: "screenshot region capture print" },
    { text: "Screenshot screen", detail: "The whole screen", icon: "󰍹", shot: "output", bind: "Screenshot screen", keywords: "screenshot screen capture print" },
    { text: "Clipboard history", detail: "Copied text and images", icon: "󰅌", ipc: ["clipboard", "toggle"], bind: "Clipboard history", keywords: "clipboard copy paste history" },
    { text: "Keybindings", detail: "All keyboard shortcuts", icon: "󰌌", ipc: ["keybindings", "toggle"], bind: "Keybindings", keywords: "keys shortcuts bindings help" },
    { text: "Audio", detail: "Outputs, inputs, per-app volume", icon: "󰕾", ipc: ["audio", "toggle"], bind: "Audio panel", keywords: "sound volume speaker microphone" },
    { text: "Bluetooth", detail: "Devices, headphones", icon: "󰂯", ipc: ["bluetooth", "toggle"], bind: "Bluetooth panel", keywords: "bluetooth headphones devices pair" },
    { text: "Network", detail: "Wi-Fi, VPN", icon: "󰖩", ipc: ["network", "toggle"], bind: "Network panel", keywords: "wifi wi-fi network vpn internet" },
  ].map(i => Object.assign({ system: true }, i))

  // Keybinding per description (hyprctl binds), read when the launcher opens.
  property var bindKeys: ({})
  function keysOf(b) {
    const mods = [];
    if (b.modmask & 64) mods.push("SUPER");
    if (b.modmask & 4) mods.push("CTRL");
    if (b.modmask & 8) mods.push("ALT");
    if (b.modmask & 1) mods.push("SHIFT");
    const key = b.key || "";
    return key && !key.startsWith("XF86") ? mods.concat([key.length === 1 ? key.toUpperCase() : key]).join("+") : "";
  }
  Process {
    running: Panels.launcher
    command: ["hyprctl", "binds", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        const m = {};
        try {
          for (const b of JSON.parse(text)) {
            const k = root.keysOf(b);
            if (b.description && k && !m[b.description]) m[b.description] = k;
          }
        } catch (e) {}
        root.bindKeys = m;
      }
    }
  }

  // The item waiting for its second Enter (entry id).
  property string confirming: ""
  Connections {
    target: Panels
    function onLauncherChanged() { root.confirming = ""; }
  }

  // Playlists in <Music>/Playlists (misc/bin/play-audio), read when the
  // launcher opens. Names are checked by play-audio before they're listed.
  readonly property string playAudio: Quickshell.env("HOME") + "/.local/bin/play-audio"
  readonly property string musicPlaylist: Settings.get("music_playlist", "Links")
  property var playlists: []
  Process {
    id: playlistList
    running: Panels.launcher
    command: [root.playAudio, "--playlists"]
    stdout: StdioCollector {
      onStreamFinished: root.playlists = text.split("\n").filter(n => /^[A-Za-z0-9_][A-Za-z0-9 _.-]{0,63}$/.test(n))
    }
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
    { text: "Camera bubble", detail: "The webcam on top of everything, for streams. Again to close", icon: "󰖠", action: "camera", keywords: "webcam camera bubble face stream record obs" },
    { text: "Play music", detail: "Your Music folder, shuffled, in the background", icon: "󰎆", action: "music", keywords: "music audio play shuffle mpv songs" },
    { text: "Stop music", detail: "Quit the background player", icon: "󰓛", action: "music-stop", keywords: "music audio stop quit mpv" },
    { text: "Add link to playlist", detail: `The clipboard's link, to ${root.musicPlaylist}`, icon: "󰐒", action: "music-save", keywords: "music playlist add link youtube url clipboard save" },
    ...root.playlists.map(name => ({ text: "Play: " + name, detail: "Playlist, in the background", icon: "󰲸", action: "playlist", playlist: name, keywords: "music playlist play " + name })),
    { text: "Settings", detail: "Keyboard, touchpad, appearance, fonts, bar", icon: "󰒓", panel: "settings", bind: "Settings", keywords: "preferences config options" },
    { text: "Timer", detail: "Countdown and stopwatch", icon: "󰔛", panel: "timer", keywords: "stopwatch countdown pomodoro alarm" },
    { text: "Capture", detail: "Screenshots, screen recording, color picker", icon: "󰄀", panel: "capture", bind: "Capture panel", keywords: "screenshot screen record recording video screencast color picker grim" },
    { text: "Notes", detail: "Quick notes", icon: "󰠮", panel: "notes", bind: "Quick notes", keywords: "scratchpad tot memo text" },
    { text: "Display", detail: "Night light, refresh rate and scale", icon: "󰍹", panel: "display", bind: "Display panel (refresh rate, scale)", keywords: "monitor screen resolution hz night light sunset" },
    { text: "Theme", detail: "Color theme", icon: "󰏘", panel: "themes", bind: "Theme picker", keywords: "colors palette dark light" },
    { text: "Wallpaper", detail: "Desktop background", icon: "󰸉", panel: "wallpaper", bind: "Wallpaper picker", keywords: "background image" },
    ...root.system,
    ...(root.hasSnapshots ? [{ text: "Snapshots", detail: "Btrfs snapshots of /, roll back", icon: "󰁯", panel: "snapshots", keywords: "snapper btrfs backup restore rollback undo update" }] : []),
  ]

  readonly property var apps: {
    const c = root.counts;
    const shellItems = root.panels.map(p => {
      const id = "shell:" + (p.panel || p.action || p.text) + (p.playlist ? ":" + p.playlist : "");
      const keys = p.bind ? root.bindKeys[p.bind] : "";
      const detail = root.confirming === id ? p.confirm : [p.detail, keys].filter(x => x).join("  ·  ");
      return Object.assign({ image: "", entry: { id: id } }, p, { detail: detail });
    });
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
    // Minimized windows first: picking one brings it back.
    const minimized = Minimized.windows.map(w => ({
      text: w.title,
      detail: "Minimized · " + w.name,
      image: root.iconUrl(w.icon),
      icon: "󰖰",
      keywords: "minimized window restore " + w.cls,
      action: "restore",
      address: w.address,
      entry: { id: "minimized:" + w.address },
    }));
    return minimized.concat(list);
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
    property string mode: "play"   // play, audio (sound only) or save (to the playlist)
    command: ["sh", "-c", "wl-paste --no-newline --type text 2>/dev/null | head -c 4096"]
    stdout: StdioCollector {
      onStreamFinished: {
        const url = root.playableUrl(text);
        if (url === "") {
          Quickshell.execDetached(["notify-send", "-a", "Media", clipboard.mode === "save" ? "Nothing to add" : "Nothing to play", "Copy an http(s) link first."]);
          return;
        }
        if (clipboard.mode === "save") {
          Quickshell.execDetached([root.playAudio, "--save", url, root.musicPlaylist]);
          return;
        }
        const mode = clipboard.mode === "audio" ? ["--no-video", "--force-window=no"] : ["--force-window=immediate"];
        Quickshell.execDetached(["uwsm-app", "--", "mpv"].concat(mode, ["--", url]));
      }
    }
  }

  function launch(app) {
    if (app.action === "restore") {
      Minimized.restore(app.address);
      return;
    }
    const e = app.entry;
    if (!app.system) {
      const next = Object.assign({}, root.counts);
      next[e.id] = (next[e.id] || 0) + 1;
      root.counts = next;
      history.setText(JSON.stringify(next) + "\n");
    }

    if (app.action === "update") {
      PackageUpdates.update();
      return;
    }
    if (app.cmd) {
      Quickshell.execDetached(app.cmd);
      return;
    }
    if (app.ipc) {
      Quickshell.execDetached(["qs", "ipc", "call"].concat(app.ipc));
      return;
    }
    // After the launcher has closed, so the region selection gets the screen.
    if (app.shot) {
      Quickshell.execDetached(["sh", "-c", 'sleep 0.3; exec "$0" "$1"', Quickshell.env("HOME") + "/.local/bin/screenshot", app.shot]);
      return;
    }

    if (app.action === "camera") {
      const dev = String(Settings.get("camera_device", "") || "");
      Quickshell.execDetached(["uwsm-app", "--", Quickshell.env("HOME") + "/.local/bin/camera-bubble",
        "--mirror", Settings.get("camera_mirror", true) === false ? "no" : "yes",
        "--size", String(Math.round(Number(Settings.get("camera_size", 240)) || 240)),
        "--shape", Settings.get("camera_shape", "square") === "circle" ? "circle" : "square",
        "--resolution", /^[0-9]{2,5}x[0-9]{2,5}$/.test(String(Settings.get("camera_resolution", ""))) ? String(Settings.get("camera_resolution", "")) : "auto"]
        .concat(/^\/dev\/video[0-9]+$/.test(dev) ? ["--device", dev] : []));
      return;
    }
    if (app.action === "music" || app.action === "music-stop") {
      Quickshell.execDetached([root.playAudio].concat(app.action === "music-stop" ? ["--stop"] : []));
      return;
    }
    if (app.action === "playlist") {
      Quickshell.execDetached([root.playAudio, "--playlist", app.playlist]);
      return;
    }
    if (app.action === "music-save") {
      clipboard.mode = "save";
      clipboard.running = true;
      return;
    }
    if (app.action === "play" || app.action === "audio") {
      clipboard.mode = app.action;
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
      if (item.confirm && root.confirming !== item.entry.id) {
        root.confirming = item.entry.id;
        return;
      }
      Panels.launcher = false;
      root.launch(item);
    }
  }
}
