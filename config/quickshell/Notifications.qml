pragma Singleton

// Notifications for the bar's bell and the notification center
// (NotificationsPanel.qml). mako stays the daemon: this reads what it shows
// (`makoctl list -j`) and what it keeps (`makoctl history -j`, max-history in
// config/mako/config), and acts through makoctl (dismiss, invoke, modes).
//
// mako keeps no times and no read state, so this does: when each one was
// first seen, which were read (the center was opened since), cleared or
// dismissed, in $XDG_RUNTIME_DIR/notification-center.json (gone at logout,
// like mako's history). dbus-monitor triggers a reload as soon as one comes or
// goes, or mako restarts. A slow timer is the fallback.
//
// Do not disturb is mako's "do-not-disturb" mode (config/mako/config hides
// all but critical notifications in it). They still land here.
//
// Titles and bodies are outside data: markup is stripped and they're shown as
// plain text only. Ids go to makoctl as numbers in separate argv entries.

import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick

Singleton {
  id: root

  property bool dnd: false

  // Shown in the center, newest first:
  // [{ id, app, cls, icon, summary, body, urgency, active, hasDefault, actions: [{ id, label }], time }]
  property var items: []
  readonly property int count: items.length
  // Not seen yet: newer than when the center was last open.
  readonly property int unread: items.filter(n => n.id > readUpTo).length
  // Per app, ordered by each app's newest: [{ app, icon, items }].
  readonly property var groups: {
    const out = [], byApp = {};
    for (const n of items) {
      if (!byApp[n.app]) {
        byApp[n.app] = { app: n.app, icon: n.icon, items: [] };
        out.push(byApp[n.app]);
      }
      byApp[n.app].items.push(n);
    }
    return out;
  }

  // Kept state (see the top).
  property int readUpTo: 0
  property int clearedUpTo: 0
  property var hidden: ({})
  property var times: ({})
  property int maxId: 0
  property bool stateLoaded: false
  property bool seenOnce: false

  function toggleDnd() { modeProc.exec(["makoctl", "mode", "-t", "do-not-disturb"]); }

  // Opened: clicking its row. Runs the notification's default action while
  // it's still up, otherwise brings its app's window forward.
  function open(n) {
    if (n.active && n.hasDefault) {
      run(["makoctl", "invoke", "-n", String(n.id), "default"]);
    } else {
      const want = [n.cls, n.app].filter(s => s).map(s => s.toLowerCase());
      const win = Hyprland.toplevels.values.find(t => {
        const cls = String(t.lastIpcObject?.class || t.wayland?.appId || "").toLowerCase();
        return cls !== "" && want.includes(cls);
      });
      const a = win ? Minimized.hex(win.address) : "";
      if (a !== "") {
        if (win.workspace?.name === Minimized.workspace) Minimized.restore(a);
        else Hyprland.dispatch(`hl.dsp.focus({ window = "address:${a}" })`);
      }
    }
    hide([n]);
  }
  // One of its buttons (only while it's up: mako forgets actions afterwards).
  function invoke(n, action) {
    if (!n.active || !/^[A-Za-z0-9._:-]{1,64}$/.test(action)) return;
    run(["makoctl", "invoke", "-n", String(n.id), action]);
    hide([n]);
  }
  function dismiss(n) { hide([n]); }
  function dismissApp(app) { hide(items.filter(n => n.app === app)); }
  function clearAll() {
    if (items.some(n => n.active)) run(["makoctl", "dismiss", "--all"]);
    clearedUpTo = maxId;
    hidden = {};
    items = [];
    save();
  }
  // The center was open: everything there now counts as seen.
  function markRead() {
    if (readUpTo === maxId) return;
    readUpTo = maxId;
    save();
  }

  function hide(list) {
    const h = Object.assign({}, hidden);
    for (const n of list) {
      h[n.id] = true;
      if (n.active) run(["makoctl", "dismiss", "-n", String(n.id)]);
    }
    hidden = h;
    items = items.filter(n => !h[n.id]);
    save();
  }

  // One makoctl at a time, in order: a dismiss that overtook the invoke before
  // it would leave no notification to invoke.
  property var queue: []
  function run(argv) {
    queue = queue.concat([argv]);
    next();
  }
  function next() {
    if (acting.running || queue.length === 0) return;
    acting.command = queue[0];
    queue = queue.slice(1);
    acting.running = true;
  }
  Process {
    id: acting
    onRunningChanged: if (!running) root.next()
  }

  // Pango markup and entities out, length capped.
  function plain(s) {
    return String(s ?? "")
      .replace(/<[^>]*>/g, "")
      .replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"")
      .replace(/&apos;|&#39;/g, "'").replace(/&amp;/g, "&")
      .trim().slice(0, 2000);
  }

  // makoctl -j: an array of objects (mako 1.9+).
  function parse(text) {
    try {
      const d = JSON.parse(text);
      return Array.isArray(d) ? d : [];
    } catch (e) {
      return [];
    }
  }

  function normalize(n, active) {
    const id = Number(n.id);
    if (!Number.isInteger(id) || id <= 0) return null;
    const cls = String(n.desktop_entry || "");
    const entry = cls ? DesktopEntries.heuristicLookup(cls)
        : n.app_name ? DesktopEntries.heuristicLookup(String(n.app_name)) : null;
    const actions = n.actions && typeof n.actions === "object" ? n.actions : {};
    return {
      id: id,
      app: plain(n.app_name || entry?.name || cls || "Notification").slice(0, 80) || "Notification",
      cls: cls,
      // An image file (often a temporary one, gone by now) only without the app's own icon.
      icon: /^(\/|file:)/.test(String(n.app_icon || "")) && entry?.icon ? String(entry.icon)
          : String(n.app_icon || entry?.icon || ""),
      summary: plain(n.summary),
      body: plain(n.body),
      urgency: String(n.urgency || "normal"),
      active: active,
      hasDefault: Object.prototype.hasOwnProperty.call(actions, "default"),
      actions: Object.keys(actions).filter(k => k !== "default").slice(0, 4)
        .map(k => ({ id: k, label: plain(actions[k] || k).slice(0, 40) || k })),
      time: 0,
    };
  }

  function build(activeText, historyText) {
    const all = [], seen = {};
    for (const [list, active] of [[parse(activeText), true], [parse(historyText), false]]) {
      for (const raw of list) {
        const n = normalize(raw, active);
        if (n && !seen[n.id]) {
          seen[n.id] = true;
          all.push(n);
        }
      }
    }
    const max = all.reduce((m, n) => Math.max(m, n.id), 0);
    // mako restarted: its ids start over.
    if (max < maxId) {
      readUpTo = 0;
      clearedUpTo = 0;
      hidden = {};
      times = {};
    }
    maxId = max;

    // First sight of each: now, except what was already there when the shell
    // started without a record of it (time unknown).
    const t = {}, h = {};
    for (const n of all) {
      t[n.id] = times[n.id] ?? (seenOnce ? Date.now() : 0);
      n.time = t[n.id];
      if (hidden[n.id]) h[n.id] = true;
    }
    if (!seenOnce && readUpTo === 0 && Object.keys(times).length === 0) readUpTo = max;
    seenOnce = true;
    times = t;
    hidden = h;
    items = all.filter(n => n.id > clearedUpTo && !h[n.id]).sort((a, b) => b.id - a.id);
    save();
  }

  property string saved: ""
  function save() {
    const text = JSON.stringify({ readUpTo, clearedUpTo, maxId, hidden, times }) + "\n";
    if (text === saved) return;
    saved = text;
    stateFile.setText(text);
  }

  FileView {
    id: stateFile
    path: Util.runtime("notification-center.json")
    printErrors: false
    onLoaded: {
      try {
        const d = JSON.parse(text());
        root.readUpTo = Number(d.readUpTo) || 0;
        root.clearedUpTo = Number(d.clearedUpTo) || 0;
        root.maxId = Number(d.maxId) || 0;
        root.hidden = d.hidden && typeof d.hidden === "object" ? d.hidden : {};
        root.times = d.times && typeof d.times === "object" ? d.times : {};
      } catch (e) {}
      root.stateLoaded = true;
      root.refresh();
    }
    onLoadFailed: {
      root.stateLoaded = true;
      root.refresh();
    }
  }

  // list -> history -> mode, one after the other.
  property bool again: false
  function refresh() {
    if (!stateLoaded) return;
    if (listProc.running || historyProc.running) {
      again = true;
      return;
    }
    listProc.running = true;
  }
  property string activeText: "[]"
  Process {
    id: listProc
    command: ["makoctl", "list", "-j"]
    stdout: StdioCollector { onStreamFinished: root.activeText = text }
    onExited: historyProc.running = true
  }
  Process {
    id: historyProc
    command: ["makoctl", "history", "-j"]
    stdout: StdioCollector { onStreamFinished: root.build(root.activeText, text) }
    onExited: {
      modeProc.exec(["makoctl", "mode"]);
      if (root.again) {
        root.again = false;
        root.refresh();
      }
    }
  }
  // `makoctl mode` and `makoctl mode -t` both print the active modes, one per line.
  Process {
    id: modeProc
    // A toggle asked while a read runs waits for it (a click isn't lost).
    property var pending: null
    function exec(argv) {
      if (running) {
        if (argv.length > 2 || pending === null) pending = argv;
        return;
      }
      command = argv;
      running = true;
    }
    onExited: if (pending !== null) {
      const argv = pending;
      pending = null;
      exec(argv);
    }
    stdout: StdioCollector {
      onStreamFinished: root.dnd = text.split("\n").some(l => l.trim() === "do-not-disturb")
    }
  }

  // A notification sent, closed or acted on: reload shortly after.
  Process {
    id: watch
    running: true
    command: ["dbus-monitor", "--session",
      "type='method_call',interface='org.freedesktop.Notifications',member='Notify'",
      "type='signal',interface='org.freedesktop.Notifications'",
      "type='signal',sender='org.freedesktop.DBus',member='NameOwnerChanged',arg0='org.freedesktop.Notifications'"]
    stdout: SplitParser {
      onRead: line => {
        if (/member=(Notify|NotificationClosed|ActionInvoked|NameOwnerChanged)\b/.test(line)) settle.restart();
      }
    }
    onExited: rewatch.start()
  }
  Timer {
    id: rewatch
    interval: 5000
    onTriggered: {
      watch.running = true;
      root.refresh();
    }
  }
  Timer {
    id: settle
    interval: 300
    onTriggered: root.refresh()
  }

  // Fallback, and for a mode changed with makoctl elsewhere (no signal says so).
  Timer {
    interval: 300000
    running: true
    repeat: true
    onTriggered: root.refresh()
  }
}
