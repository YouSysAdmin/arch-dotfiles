// App launcher (`qs ipc call launcher toggle`, SUPER+SPACE).
// Lists desktop entries, most launched first (counts kept in
// ~/.local/state/launcher-history.json), the shell's panels and system actions
// (update, lock, power, do not disturb, ...). Items with a keybinding show it,
// from `hyprctl binds` by the binding's description. System actions aren't
// counted, so Shutdown never climbs to the top; Log out, Reboot and Shutdown
// ask for a second Enter. Open windows and the apps' own actions ("New Private
// Window") show up only when typing. A calculation (Calc.js, qalc) gets its
// answer on top, Enter copies it. Entries matching launcher-hidden
// (next to this file, from the repo) or launcher-hidden.local (yours, created
// by bin/install-local.sh) are left out. Apps start through uwsm-app and
// gtk-launch, so each gets its own systemd scope. Terminal apps open in ghostty.

import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "ui"
import "Calc.js" as Calc

Scope {
  id: root

  property var counts: ({})

  FileView {
    id: history
    path: Util.state("launcher-history.json")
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

  readonly property string configDir: Util.configDir + "/quickshell"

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

  readonly property bool killswitch: Settings.get("firewall", null)?.killswitch === true

  // System actions: run `cmd` (argv), open `panel` or do `action`.
  // `confirm`: shown in place of the detail after the first Enter; the second runs it.
  readonly property var system: [
    { text: "Update system", detail: PackageUpdates.count > 0 ? `${PackageUpdates.count} updates waiting` : "Packages (pacman, AUR)", icon: "󰚰", action: "update", keywords: "upgrade pacman yay packages updates" },
    { text: "Lock", detail: "Lock the screen", icon: "󰌾", cmd: ["loginctl", "lock-session"], bind: "Lock screen", keywords: "lock screen hyprlock" },
    { text: "Suspend", detail: "Sleep", icon: "󰤄", cmd: ["systemctl", "suspend"], keywords: "sleep suspend power" },
    { text: "Log out", detail: "End the session", icon: "󰍃", cmd: ["uwsm", "stop"], confirm: "Enter again to log out", keywords: "logout log out exit session power" },
    { text: "Reboot", detail: "Restart the computer", icon: "󰜉", cmd: ["systemctl", "reboot"], confirm: "Enter again to reboot", keywords: "restart reboot power" },
    { text: "Shutdown", detail: "Turn the computer off", icon: "󰐥", cmd: ["systemctl", "poweroff"], confirm: "Enter again to shut down", keywords: "shutdown power off poweroff turn off" },
    { text: "Desks", detail: Desks.current !== "" ? `Open: ${Desks.current}` : "Switch between saved desktops", icon: "󰕰", panel: "desks", keywords: "desk desks layout workspace session switch" },
    { text: "Power menu", detail: "Lock, suspend, hibernate, log out, reboot, shut down", icon: "󰐥", panel: "power", bind: "Power menu", keywords: "power session" },
    { text: "Do not disturb", detail: Notifications.dnd ? "On: turn off" : "Off: turn on", icon: Notifications.dnd ? "󰂛" : "󰂚", action: "dnd", bind: "Toggle do not disturb", keywords: "dnd notifications silence quiet focus" },
    { text: "Night light", detail: Nightlight.active ? "On: turn off" : "Off: turn on", icon: "󰖔", action: "nightlight", bind: "Night light on/off", keywords: "night light warm sunset blue" },
    { text: "Keep awake", detail: (KeepAwake.active ? "On: turn off" : "Off: turn on") + " (no lock or suspend when idle)", icon: "󰒳", action: "awake", keywords: "caffeine coffee idle inhibit sleep lock screen presentation" },
    { text: "Toggle Killswitch", detail: (root.killswitch ? "On: turn off" : "Off: turn on") + " (no internet outside a VPN)", icon: "󱨑", action: "killswitch", keywords: "kill switch vpn firewall leak internet" },
    { text: "Notifications", detail: "Notification center", icon: "󰂚", panel: "notifications", bind: "Notification center", keywords: "notification center history" },
    { text: "Screenshot", detail: "Select a region", icon: "󰹑", shot: "region", bind: "Screenshot region", keywords: "screenshot region capture print" },
    { text: "Screenshot screen", detail: "The whole screen", icon: "󰍹", shot: "output", bind: "Screenshot screen", keywords: "screenshot screen capture print" },
    { text: "Clipboard history", detail: "Copied text and images", icon: "󰅌", panel: "clipboard", bind: "Clipboard history", keywords: "clipboard copy paste history" },
    { text: "Keybindings", detail: "All keyboard shortcuts", icon: "󰌌", panel: "keybindings", bind: "Keybindings", keywords: "keys shortcuts bindings help" },
    { text: "Audio", detail: "Outputs, inputs, per-app volume", icon: "󰕾", panel: "audio", bind: "Audio panel", keywords: "sound volume speaker microphone" },
    { text: "Bluetooth", detail: "Devices, headphones", icon: "󰂯", panel: "bluetooth", bind: "Bluetooth panel", keywords: "bluetooth headphones devices pair" },
    { text: "Network", detail: "Wi-Fi, VPN", icon: "󰖩", panel: "network", bind: "Network panel", keywords: "wifi wi-fi network vpn internet" },
  ].map(i => Object.assign({ system: true }, i))

  // Keybinding per description (hyprctl binds, Binds.qml), read when the launcher opens.
  readonly property var bindKeys: {
    const m = {};
    for (const b of Binds.list) {
      const k = root.keysOf(b);
      if (b.description && k && !m[b.description]) m[b.description] = k;
    }
    return m;
  }
  function keysOf(b) {
    const key = b.key || "";
    return key && !key.startsWith("XF86") ? Binds.mods(b).concat([key.length === 1 ? key.toUpperCase() : key]).join("+") : "";
  }

  // The item waiting for its second Enter (entry id).
  property string confirming: ""
  Connections {
    target: Panels
    function onLauncherChanged() {
      root.confirming = "";
      if (Panels.launcher) {
        Binds.refresh();
        Hyprland.refreshToplevels();
      }
    }
  }

  // Playlists in <Music>/Playlists (misc/bin/play-audio), read when the
  // launcher opens. Names are checked by play-audio before they're listed.
  readonly property string playAudio: Util.bin("play-audio")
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

  // The shell's own panels, found by name like apps.
  readonly property var panels: [
    { text: "Play link", detail: "Video or stream from the clipboard (mpv)", icon: "󰐊", action: "play", keywords: "youtube url mpv video stream clipboard" },
    { text: "Play link as audio", detail: "Sound only, from the clipboard (mpv)", icon: "󰝚", action: "audio", keywords: "youtube url mpv music audio stream clipboard" },
    { text: "Camera bubble", detail: "The webcam on top of everything, for streams. Again to close", icon: "󰖠", action: "camera", keywords: "webcam camera bubble face stream record obs" },
    { text: "Play music", detail: "Your Music folder, shuffled, in the background", icon: "󰎆", action: "music", keywords: "music audio play shuffle mpv songs" },
    { text: "Stop music", detail: "Quit the background player", icon: "󰓛", action: "music-stop", keywords: "music audio stop quit mpv" },
    { text: "Add link to playlist", detail: `The clipboard's link, to ${root.musicPlaylist}`, icon: "󰐒", action: "music-save", keywords: "music playlist add link youtube url clipboard save" },
    ...root.playlists.map(name => ({ text: "Play: " + name, detail: "Playlist, in the background", icon: "󰲸", action: "playlist", playlist: name, keywords: "music playlist play " + name })),
    { text: "Settings", detail: "Keyboard, touchpad, appearance, fonts, bar", icon: "󰒓", panel: "settings", bind: "Settings", keywords: "preferences config options" },
    { text: "Display", detail: "Night light, refresh rate and scale", icon: "󰍹", panel: "display", bind: "Display panel (refresh rate, scale)", keywords: "monitor screen resolution hz night light sunset" },
    { text: "Theme", detail: "Color theme", icon: "󰏘", panel: "themes", bind: "Theme picker", keywords: "colors palette dark light" },
    { text: "Wallpaper", detail: "Desktop background", icon: "󰸉", panel: "wallpaper", bind: "Wallpaper picker", keywords: "background image" },
    ...root.system.filter(p => p.panel !== "desks" || Desks.enabled),
  ]

  // Plugins' items: `launcherItems` in their Main.qml, [{ text, detail, icon,
  // keywords, confirm, id, bind, run }]. `run` is called once the launcher has
  // closed, `id` keeps the launch count when the text changes, `bind` is the
  // description of a key binding to show.
  readonly property var pluginItems: {
    const out = [];
    for (const p of Plugins.list) {
      const items = Plugins.instances[p.id]?.launcherItems;
      if (!items || typeof items.length !== "number") continue;
      for (const i of Array.from(items)) {
        if (i && typeof i.run === "function" && i.text) out.push(Object.assign({ detail: "", icon: "󰐱", keywords: "" }, i, { plugin: p.id }));
      }
    }
    return out;
  }

  // The desktop entries as items. On their own, so a changed count or window
  // title doesn't look every icon up again.
  readonly property var desktopItems: (DesktopEntries.applications.values || [])
    .filter(e => !e.noDisplay && !root.isHidden(e))
    .map(e => ({
      text: e.name,
      detail: e.genericName || "",
      image: Util.iconUrl(e.icon),
      icon: "󰣆",
      keywords: (e.keywords || []).join(" ") + " " + e.id + " " + (e.comment || ""),
      entry: e,
    }))

  // Actions from the desktop entries ("New Private Window"), found by typing.
  readonly property var actionItems: [].concat(...root.desktopItems.map(d => Array.from(d.entry.actions || [])
    .filter(a => a.name && (a.command || []).length > 0)
    .map(a => ({
      text: a.name,
      detail: d.text,
      image: Util.iconUrl(a.icon) || d.image,
      icon: "󰣆",
      keywords: d.text + " " + a.name,
      key: "action:" + d.entry.id + ":" + a.id,
      entry: d.entry,
      desktopAction: a,
    }))))

  // Open windows, to go to one by its title or app. Minimized ones are in `apps`.
  readonly property var windowItems: {
    if (!Panels.launcher) return [];
    return Hyprland.toplevels.values
      .filter(t => t.workspace && t.workspace.name !== Minimized.workspace && Minimized.hex(t.address) !== "")
      .map(t => {
        const cls = String(t.lastIpcObject?.class || t.wayland?.appId || "");
        const entry = cls ? DesktopEntries.heuristicLookup(cls) : null;
        const name = entry?.name || cls;
        return {
          text: String(t.title || name || "Window"),
          detail: ["Window", name, t.workspace.name.replace(/^special:/, "")].filter(x => x).join(" · "),
          image: Util.iconUrl(entry?.icon || ""),
          icon: "󰖯",
          keywords: name + " " + cls + " window",
          key: "window:" + t.address,
          action: "focus",
          address: t.address,
        };
      });
  }

  // Calculator. qalc keeps its own settings and history: in the runtime
  // directory, away from the user's. Exchange rates are left out, they'd need the
  // network. It exits with an error for what it can't make sense of.
  readonly property string expression: Panels.launcher ? Calc.expression(picker.query) : ""
  property var calculated: ({ expression: "", answer: "" })
  onExpressionChanged: if (expression !== "") qalc.run(["env",
      "XDG_CONFIG_HOME=" + Util.runtime("launcher-qalc"), "XDG_STATE_HOME=" + Util.runtime("launcher-qalc"),
      "qalc", "-t", "-nocurrencies", "-m", "500", "-set", "precision 14", "-set", "exp 15", "--", expression])
  Command {
    id: qalc
    onDone: (out, err, code) => {
      const e = command[command.length - 1];
      root.calculated = { expression: e, answer: code === 0 ? Calc.answer(out, e) : "" };
    }
  }
  readonly property var answers: expression === "" || calculated.expression !== expression || calculated.answer === "" ? [] : [{
    text: calculated.answer,
    detail: expression + "  ·  Enter copies",
    icon: "󰃬",
    key: "calculator",
    action: "copy",
  }]

  // Only while it's open: titles of minimized windows can change all the time.
  readonly property var apps: {
    if (!Panels.launcher) return [];
    const c = root.counts;
    const shellItems = root.panels.concat(root.pluginItems).map(p => {
      // The launch counts are kept by it. System actions go by their text: the
      // Audio panel isn't the "audio" action (play a link).
      const name = p.plugin ? p.id || "plugin:" + p.plugin + ":" + p.text : p.system && p.action !== "update" ? p.text : p.panel || p.action || p.text;
      const id = "shell:" + name + (p.playlist ? ":" + p.playlist : "");
      const keys = p.bind ? root.bindKeys[p.bind] : "";
      const detail = root.confirming === id ? p.confirm : [p.detail, keys].filter(x => x).join("  ·  ");
      return Object.assign({ image: "", entry: { id: id } }, p, { detail: detail });
    });
    const list = shellItems.concat(root.desktopItems);
    list.sort((a, b) => ((c[b.entry.id] || 0) - (c[a.entry.id] || 0)) || a.text.localeCompare(b.text));
    // Minimized windows first: picking one brings it back.
    const minimized = Minimized.windows.map(w => ({
      text: w.title,
      detail: "Minimized · " + w.name,
      image: Util.iconUrl(w.icon),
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
    return Util.validUrl(url, ["http", "https"]) ? url : "";
  }

  Command {
    id: clipboard
    property string mode: "play"   // play, audio (sound only) or save (to the playlist)
    command: ["sh", "-c", "wl-paste --no-newline --type text 2>/dev/null | head -c 4096"]
    onDone: out => {
      const url = root.playableUrl(out);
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

  function launch(app) {
    if (app.action === "restore") {
      Minimized.restore(app.address);
      return;
    }
    if (app.action === "copy") {
      Util.copy(app.text);
      return;
    }
    if (app.action === "focus") {
      const a = Minimized.hex(app.address);
      if (a !== "") Hyprland.dispatch(`hl.dsp.focus({ window = "address:${a}" })`);
      return;
    }
    const e = app.entry;
    if (!app.system) {
      const next = Object.assign({}, root.counts);
      next[e.id] = (next[e.id] || 0) + 1;
      root.counts = next;
      history.setText(JSON.stringify(next) + "\n");
    }

    if (app.plugin) {
      app.run();
      return;
    }
    if (app.action === "update") {
      PackageUpdates.update();
      return;
    }
    if (app.cmd) {
      Quickshell.execDetached(app.cmd);
      return;
    }
    if (app.action === "dnd") {
      Notifications.toggleDnd();
      return;
    }
    if (app.action === "nightlight") {
      Nightlight.toggle();
      return;
    }
    if (app.action === "awake") {
      KeepAwake.toggle();
      return;
    }
    if (app.action === "killswitch") {
      Panels.toggleSetting("firewall", "killswitch");
      return;
    }
    // After the launcher has closed, so the region selection gets the screen.
    if (app.shot) {
      Quickshell.execDetached(["sh", "-c", 'sleep 0.3; exec "$0" "$1"', Util.bin("screenshot"), app.shot]);
      return;
    }

    if (app.action === "camera") {
      const dev = String(Settings.get("camera_device", "") || "");
      Quickshell.execDetached(["uwsm-app", "--", Util.bin("camera-bubble"),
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
      clipboard.run();
      return;
    }
    if (app.action === "play" || app.action === "audio") {
      clipboard.mode = app.action;
      clipboard.run();
    } else if (app.panel) {
      Panels[app.panel] = true;
    } else if (e.runInTerminal || app.desktopAction) {
      // Drop the %f/%u field codes a launcher would otherwise fill in.
      const cmd = Array.from((app.desktopAction || e).command || []).filter(w => !/^%[a-zA-Z]$/.test(w));
      const terminal = e.runInTerminal ? [Settings.get("terminal", "ghostty"), "-e"] : [];
      Quickshell.execDetached(["uwsm-app", "--"].concat(terminal, cmd));
    } else {
      Quickshell.execDetached(["uwsm-app", "--", "gtk-launch", "--", e.id + ".desktop"]);
    }
  }

  Picker {
    id: picker
    open: Panels.launcher
    namespace: "launcher"
    placeholder: "Search apps or calculate"
    items: root.apps
    answers: root.answers
    searchItems: root.windowItems.concat(root.actionItems)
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
