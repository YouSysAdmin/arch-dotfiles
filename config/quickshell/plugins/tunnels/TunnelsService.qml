// Tunnels state and actions for the plugin's panel and bar widget.
//
// Tunnels are NetworkManager profiles, WireGuard and VPN (OpenVPN, ...):
// up/down/autoconnect/remove with nmcli, as the user (NetworkManager's polkit
// rules allow it for the active session). Other WireGuard interfaces
// (wg-quick, ...) are shown, not controlled. The snapshot comes from
// ./tunnel-status, read again when NetworkManager reports a change or a file
// comes to the import folder. It's polled only for traffic: every
// `refresh_seconds` while a tunnel is up, every 2 s with the panel open.
// A VPN that asks for a password gets it in a terminal (`nmcli --ask`): the
// shell has no NetworkManager secret agent.
//
// Config files to import are looked for in `import_dir` (default: your
// Downloads folder, misc/bin/user-dir). Names, addresses and paths are outside
// data: shown as plain text, passed to nmcli as separate argv entries.

import Quickshell
import Quickshell.Io
import Qt.labs.folderlistmodel
import QtQuick
import qs
import qs.ui

Item {
  id: root

  property var settings: ({})
  property string pluginDir: ""
  property bool panelOpen: false

  readonly property int refreshSeconds: Math.max(2, Number(settings.refresh_seconds) || 10)
  // Seconds without anything received before a keepalive tunnel counts as stalled.
  readonly property int staleSeconds: Math.max(30, Number(settings.stale_seconds) || 180)
  readonly property bool notify: settings.notify !== false

  property bool loaded: false
  property bool nmcli: true
  property var tunnels: []
  property var unmanaged: []
  property var imports: []
  property bool refreshing: false
  property string busy: ""       // uuid or path being worked on
  property string lastError: ""
  // The profile whose last start failed for want of a password.
  property string needsSecrets: ""

  readonly property var activeTunnels: tunnels.filter(t => t.state === "activated")
  readonly property bool anyActive: activeTunnels.length > 0 || unmanaged.length > 0
  readonly property bool anyStalled: activeTunnels.some(t => stalled(t))
  // Shown in the bar only when there's something to show: tunnels, or a
  // config waiting to be imported.
  readonly property bool present: tunnels.length > 0 || unmanaged.length > 0 || imports.length > 0

  // Per device: { rx, tx, at, rxRate, txRate, rxChanged }.
  property var rates: ({})
  property real now: Date.now()

  function stalled(t) {
    const r = rates[t.device];
    return t.state === "activated" && t.keepalive && !!r && (now - r.rxChanged) / 1000 > staleSeconds;
  }
  function rate(device) { return rates[device] || { rxRate: 0, txRate: 0 }; }

  function bytes(n) {
    n = Number(n) || 0;
    const units = ["B", "KB", "MB", "GB", "TB"];
    let i = 0;
    while (n >= 1024 && i < units.length - 1) { n /= 1024; i++; }
    return (i === 0 ? Math.round(n) : n.toFixed(n < 10 ? 1 : 0)) + " " + units[i];
  }

  // ---- Snapshot ----
  readonly property string importDir: String(settings.import_dir || "")
  readonly property string importFolder: importDir || downloads.path
  // Asked while one runs (an action just finished): again after it.
  function refresh() {
    refreshing = true;
    status.run([root.pluginDir + "/tunnel-status", importFolder]);
  }
  Command {
    id: status
    onDone: out => {
      if (!status.pending) root.refreshing = false;
      let d;
      try { d = JSON.parse(out); } catch (e) { return; }
      root.apply(d);
    }
  }
  function apply(d) {
    const t = Array.isArray(d.tunnels) ? d.tunnels : [];
    const u = Array.isArray(d.unmanaged) ? d.unmanaged : [];
    const at = Date.now();
    const next = {};
    for (const x of t.filter(x => x.device).concat(u)) {
      const prev = rates[x.device];
      const dt = prev ? (at - prev.at) / 1000 : 0;
      next[x.device] = {
        rx: x.rx, tx: x.tx, at: at,
        rxRate: prev && dt > 0 ? Math.max(0, (x.rx - prev.rx) / dt) : 0,
        txRate: prev && dt > 0 ? Math.max(0, (x.tx - prev.tx) / dt) : 0,
        rxChanged: !prev || x.rx !== prev.rx ? at : prev.rxChanged,
      };
    }
    // Notify about tunnels that went up or down on their own (not by us).
    if (loaded && notify) {
      for (const x of t) {
        const before = tunnels.find(o => o.uuid === x.uuid);
        if (!before || before.state === x.state || at - (acted[x.uuid] || 0) < 15000) continue;
        if (x.state === "activated") note(`${x.name} connected`, "");
        else if (before.state === "activated" && x.state === "") note(`${x.name} disconnected`, "");
      }
    }
    rates = next;
    now = at;
    nmcli = d.nmcli !== false;
    tunnels = t;
    unmanaged = u;
    imports = Array.isArray(d.imports) ? d.imports : [];
    loaded = true;
  }

  // Downloads, unless import_dir says otherwise.
  Process {
    id: downloads
    property string path: ""
    running: true
    command: [Util.bin("user-dir"), "DOWNLOAD"]
    stdout: StdioCollector { onStreamFinished: downloads.path = text.trim() }
    onRunningChanged: if (!running) root.refresh()
  }

  Connections {
    target: NetworkState
    function onChanged() { root.refresh(); }
  }
  // Files to import (they show the bar's icon). The same ones tunnel-status looks for.
  FolderListModel {
    folder: root.importFolder !== "" ? Util.fileUrl(root.importFolder) : ""
    nameFilters: ["*.conf", "*.ovpn"]
    showDirs: false
    onCountChanged: if (root.loaded) root.refresh()
  }
  Timer {
    interval: (root.panelOpen ? 2 : root.refreshSeconds) * 1000
    running: root.panelOpen || root.unmanaged.length > 0 || root.tunnels.some(t => t.state !== "")
    repeat: true
    onTriggered: root.refresh()
  }
  onPanelOpenChanged: if (panelOpen) refresh()

  // ---- Actions: one nmcli at a time ----
  function validUuid(u) { return /^[0-9a-f-]{36}$/i.test(String(u || "")); }

  function up(t) { run(t.uuid, ["nmcli", "connection", "up", "uuid", t.uuid], `${t.name} connected`); }
  function down(t) { run(t.uuid, ["nmcli", "connection", "down", "uuid", t.uuid], `${t.name} disconnected`); }
  function toggle(t) {
    if (t.state === "activated" || t.state === "activating") down(t);
    else {
      up(t);
      remember(t.uuid);
    }
  }
  function setAutoconnect(t, on) {
    run(t.uuid, ["nmcli", "connection", "modify", "uuid", t.uuid, "connection.autoconnect", on ? "yes" : "no"], "");
  }
  function remove(t) {
    run(t.uuid, ["nmcli", "connection", "delete", "uuid", t.uuid], `${t.name} removed`);
  }
  // The config file stays where it is. WireGuard ones come up right away,
  // OpenVPN ones wait for a click.
  function importConfig(item) {
    const path = String(item.path || "");
    const kind = item.kind === "openvpn" ? "openvpn" : "wireguard";
    if (!item.valid || !path.startsWith("/") || path.length > 4096) return;
    if (!path.endsWith(kind === "openvpn" ? ".ovpn" : ".conf")) return;
    run(path, ["nmcli", "connection", "import", "type", kind, "file", path], `${item.name} imported`);
  }

  // The password prompt in a floating terminal; the uuid goes as its own argv entry.
  function askSecrets(t) {
    if (!t || !validUuid(t.uuid) || secrets.running) return;
    needsSecrets = "";
    lastError = "";
    secrets.command = ["uwsm-app", "--", "tui-float", "sh", "-c",
      'nmcli --ask connection up uuid "$1" || { printf "\\nPress Enter to close"; read -r _; }', "sh", t.uuid];
    secrets.running = true;
  }
  Process {
    id: secrets
    onRunningChanged: if (!running) root.refresh()
  }

  // Bar's right click: everything down, or the last one used up.
  function toggleAll() {
    if (activeTunnels.length > 0) {
      for (const t of activeTunnels) down(t);
      return;
    }
    const t = tunnels.find(x => x.uuid === lastUsed) || tunnels[0];
    if (t) toggle(t);
  }

  property var queue: []
  // When each tunnel was last acted on here (its own notification covers it).
  property var acted: ({})
  function run(key, argv, done) {
    if (argv[0] === "nmcli" && argv.includes("uuid") && !validUuid(argv[argv.indexOf("uuid") + 1])) return;
    if (needsSecrets === key) needsSecrets = "";
    const a = Object.assign({}, acted);
    a[key] = Date.now();
    acted = a;
    queue = queue.concat([{ key: key, argv: argv, done: done }]);
    next();
  }
  function next() {
    if (action.running || queue.length === 0) return;
    const job = queue[0];
    queue = queue.slice(1);
    busy = job.key;
    lastError = "";
    action.done = job.done;
    action.key = job.key;
    action.since = Math.floor(Date.now() / 1000);
    action.command = job.argv;
    action.running = true;
  }
  Process {
    id: action
    property string done: ""
    property string key: ""
    property int since: 0
    stderr: StdioCollector { id: actionErr }
    onExited: code => {
      if (code !== 0) {
        // nmcli ends with a "Hint:" line: the "Error:" one says what happened.
        const lines = actionErr.text.trim().split("\n");
        const msg = (lines.find(l => l.startsWith("Error:")) || lines.pop() || "").replace(/^Error:\s*/, "") || "nmcli failed";
        if (/secrets/i.test(msg)) {
          root.needsSecrets = key;
          const name = root.tunnels.find(t => t.uuid === key)?.name || "The tunnel";
          root.lastError = `${name} needs a password: "Enter the password" under it asks in a terminal.`;
          root.note("Tunnels", root.lastError);
        } else {
          root.lastError = msg.slice(0, 300);
          const t = root.tunnels.find(x => x.uuid === key);
          // nmcli says little ("Unknown reason", a timeout): the OpenVPN log says more.
          if (t && t.kind === "openvpn" && !why.running) {
            why.name = t.name;
            why.command = [root.pluginDir + "/tunnel-status", "--why", String(since)];
            why.running = true;
          } else {
            root.note("Tunnels", root.lastError);
          }
        }
      } else if (done && root.notify) {
        root.note(done, "");
      }
      root.busy = "";
      root.refresh();
      root.next();
    }
  }

  // Why an OpenVPN start failed (tunnel-status --why), in place of nmcli's message.
  Process {
    id: why
    property string name: ""
    stdout: StdioCollector { id: whyOut }
    onExited: {
      const reason = whyOut.text.trim();
      if (reason !== "") root.lastError = `${name}: ${reason}`;
      root.note("Tunnels", root.lastError);
    }
  }

  function note(title, body) {
    Quickshell.execDetached(["notify-send", "-a", "Tunnels", "-i", "network-vpn", "-t", "3000", "--", title, body]);
  }
  function copy(value, what) {
    if (!value) return;
    Util.copy(value);
    note(`Copied ${what}`, value);
  }

  // The last tunnel brought up here (the bar's right click brings it back).
  property string lastUsed: ""
  function remember(uuid) {
    lastUsed = uuid;
    memory.setText(JSON.stringify({ lastUsed: uuid }) + "\n");
  }
  FileView {
    id: memory
    path: Util.state("tunnels-plugin.json")
    printErrors: false
    onLoaded: {
      try { root.lastUsed = String(JSON.parse(text()).lastUsed || ""); } catch (e) {}
    }
  }
}
