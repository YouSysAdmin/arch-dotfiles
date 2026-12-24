// Proton VPN state for the panel and the bar. Runs backend.py once (NDJSON
// over its stdin/stdout) and restarts it if it stops.

import QtQuick
import Quickshell
import Quickshell.Io

Item {
  id: root

  property var settings: ({})
  property string pluginDir: ""

  // From the backend's "state" event.
  property bool started: false      // first state arrived
  property bool available: false    // Proton's libraries loaded
  property string initError: ""
  property bool loggedIn: false
  property string account: ""
  property int tier: 0
  property string state: "disconnected"   // connecting | connected | disconnecting | error
  property string stateError: ""
  property var server: null         // { name, country, countryName, city, entryCountry, load, features }
  property string protocol: ""
  property string vpnIp: ""
  property int forwardedPort: 0
  property double since: 0          // ms since epoch, 0 when not connected
  property bool reconnectNeeded: false
  property var vpnSettings: ({})    // protocol, killswitch, netshield, portForwarding, ...
  property var protocols: []        // [{ key, label }]
  property var lastTarget: null

  property var countries: []        // [{ code, name, servers, load, locked, p2p, secureCore, tor, cities }]
  property string serversCountry: ""
  property var servers: []          // servers of serversCountry

  property string busy: ""          // the action in flight: connect | disconnect | setting | signin
  property string lastError: ""

  readonly property bool connected: state === "connected"
  readonly property bool active: state === "connected" || state === "connecting"
  readonly property bool paid: tier > 0
  readonly property bool notifications: settings.notifications !== false
  readonly property string connectOnStartup: ["fastest", "last"].includes(settings.connect_on_startup)
    ? settings.connect_on_startup : "off"

  readonly property string statusText: {
    if (!started) return "Starting…";
    if (!available) return "Proton VPN is unavailable";
    if (!loggedIn) return "Signed out";
    if (busy === "connect" && state !== "connected") return "Connecting…";
    if (busy === "disconnect") return "Disconnecting…";
    switch (state) {
    case "connected": return "Connected";
    case "connecting": return "Connecting…";
    case "disconnecting": return "Disconnecting…";
    case "error": return "Connection failed";
    }
    return "Disconnected";
  }

  function send(message) {
    if (!backend.running) return false;
    backend.write(JSON.stringify(message) + "\n");
    return true;
  }

  function connectTo(target) {
    root.lastError = "";
    root.busy = "connect";
    if (!send({ cmd: "connect", target: target })) root.busy = "";
  }
  function connectFastest() { connectTo({ type: "fastest" }) }
  function reconnect() {
    root.busy = "connect";
    if (!send({ cmd: "reconnect" })) root.busy = "";
  }
  function disconnect() {
    root.lastError = "";
    root.busy = "disconnect";
    if (!send({ cmd: "disconnect" })) root.busy = "";
  }
  function toggleConnection() {
    if (!loggedIn) { signIn(); return; }
    if (active || busy === "connect") disconnect();
    else connectFastest();
  }
  function setOption(key, value) {
    root.lastError = "";
    send({ cmd: "set", key: key, value: value });
  }
  function loadServers(code) {
    if (root.serversCountry !== code) root.servers = [];
    root.serversCountry = code;
    send({ cmd: "servers", country: code });
  }
  function signOut() {
    root.busy = "signout";
    if (!send({ cmd: "logout" })) root.busy = "";
  }

  // Sign-in happens in Proton's own CLI (username, password, 2FA, security
  // key), in a floating terminal. The backend restarts afterwards to pick up
  // the session from the keyring.
  function signIn() {
    if (signin.running) return;
    root.busy = "signin";
    signin.running = true;
  }

  // A fresh backend: also picks up connections made outside the panel
  // (e.g. `protonvpn connect` in a terminal).
  property bool restarting: false
  function restart() {
    root.lastError = "";
    restartTimer.stop();
    restartTimer.interval = 2000;
    if (backend.running) {
      root.restarting = true;
      backend.running = false;
    } else {
      backend.running = true;
    }
  }

  function notify(summary, body, urgency) {
    if (!root.notifications) return;
    Quickshell.execDetached(["notify-send", "--app-name=Proton VPN", "--urgency=" + (urgency || "normal"),
                             "--", summary, body || ""]);
  }

  function serverLabel(s) {
    if (!s) return "";
    const place = [s.city, s.countryName].filter(x => x).join(", ");
    const via = s.entryCountry && s.entryCountry !== s.country ? ` via ${s.entryCountry}` : "";
    return place ? `${s.name} · ${place}${via}` : s.name;
  }

  // Connect/disconnect notifications. A drop nobody asked for is critical.
  property string _prevState: ""
  property string _prevServer: ""
  function onStateArrived(prev) {
    const now = root.state;
    const name = root.server ? root.server.name : "";
    if (now === "connected" && (prev !== "connected" || name !== root._prevServer))
      notify("Proton VPN connected", serverLabel(root.server));
    else if (prev === "connected" && now === "disconnected")
      notify("Proton VPN disconnected", root.busy === "disconnect" || root.busy === "signout"
        ? "" : "The tunnel went down unexpectedly", root.busy === "disconnect" ? "normal" : "critical");
    else if (now === "error" && prev !== "error")
      notify("Proton VPN", root.stateError || "The connection failed", "critical");
    root._prevServer = name;
  }

  function handle(line) {
    let msg;
    try { msg = JSON.parse(line); } catch (e) { return; }
    if (!msg || typeof msg !== "object") return;

    if (msg.event === "state") {
      const prev = root.started ? root.state : "";
      const wasLoggedIn = root.loggedIn;
      root.available = msg.available === true;
      root.initError = String(msg.initError || "");
      root.loggedIn = msg.loggedIn === true;
      root.account = String(msg.account || "");
      root.tier = Number(msg.tier) || 0;
      root.state = String(msg.state || "disconnected");
      root.stateError = String(msg.stateError || "");
      root.server = msg.server && typeof msg.server === "object" ? msg.server : null;
      root.protocol = String(msg.protocol || "");
      root.vpnIp = String(msg.vpnIp || "");
      root.forwardedPort = Number(msg.forwardedPort) || 0;
      root.since = Number(msg.since) || 0;
      root.reconnectNeeded = msg.reconnectNeeded === true;
      root.vpnSettings = msg.settings && typeof msg.settings === "object" ? msg.settings : ({});
      root.protocols = Array.isArray(msg.protocols) ? msg.protocols : [];
      root.lastTarget = msg.lastTarget && typeof msg.lastTarget === "object" ? msg.lastTarget : null;
      if (prev !== "") root.onStateArrived(prev);
      // Settle the pending action once the connector got there.
      if (root.busy === "connect" && (root.state === "connected" || root.state === "error")) root.busy = "";
      if (root.busy === "disconnect" && root.state === "disconnected") root.busy = "";
      if (root.busy === "signout" && !root.loggedIn) root.busy = "";
      if (!root.started || (!wasLoggedIn && root.loggedIn)) {
        root.started = true;
        if (root.loggedIn && root.connectOnStartup !== "off")
          send({ cmd: "autoconnect", mode: root.connectOnStartup });
      }
    } else if (msg.event === "countries") {
      root.countries = Array.isArray(msg.countries) ? msg.countries : [];
      if (root.serversCountry !== "") send({ cmd: "servers", country: root.serversCountry });
    } else if (msg.event === "servers") {
      if (msg.country === root.serversCountry) root.servers = Array.isArray(msg.servers) ? msg.servers : [];
    } else if (msg.event === "error") {
      root.lastError = String(msg.message || "Error");
      root.busy = "";
    }
  }

  Process {
    id: backend
    running: root.pluginDir !== ""
    command: ["python3", "-I", "-u", root.pluginDir + "/backend.py"]
    stdinEnabled: true
    stdout: SplitParser {
      splitMarker: "\n"
      onRead: data => root.handle(data)
    }
    stderr: SplitParser {
      splitMarker: "\n"
      onRead: data => console.warn("proton:", data)
    }
    onRunningChanged: {
      if (running) {
        root.backendStarted = Date.now();
        return;
      }
      root.busy = "";
      // Asked for, not a crash: right away, and the backoff stays as it is.
      if (root.restarting) {
        root.restarting = false;
        backend.running = true;
        return;
      }
      // One that ran a minute resets the backoff, a crash at start doubles it.
      restartTimer.interval = Date.now() - root.backendStarted > 60000 ? 2000
          : Math.min(restartTimer.interval * 2, 60000);
      restartTimer.start();
    }
  }

  // Restart a crashed backend: 2 s, then longer while it keeps dying right
  // away, up to a minute.
  property double backendStarted: 0
  Timer {
    id: restartTimer
    interval: 2000
    onTriggered: backend.running = true
  }

  Process {
    id: signin
    command: ["uwsm-app", "--", "tui-float", "sh", "-c",
              "protonvpn signin; printf '\\nPress Enter to close'; read -r _"]
    onRunningChanged: if (!running) {
      root.busy = "";
      root.restart();
    }
  }
}
