pragma Singleton

// DNS over HTTPS for the network panel's DNS column: the state from
// `/usr/local/bin/doh status`, changes through `sudo -n doh on|off` (works with
// passwordless sudo) or else `pkexec doh ...`: no password for off and the
// presets (polkit rule 50-doh.rules), a password for a custom address, so the
// network panel hides meanwhile (`authorizing`) and the polkit agent gets the
// keyboard. `doh test` times a lookup through the local resolver. The helper
// comes from system/base; without it the column stays hidden.

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
  id: root

  readonly property string helper: "/usr/local/bin/doh"
  property bool available: false
  // { enabled, paused, running, provider, url, presets: [{ id, label, note }] }
  property var state: ({ enabled: false, paused: false, running: false, provider: "cloudflare", url: "", presets: [] })
  property bool busy: false
  // polkit is asking for the password (custom address): the panel hides.
  property bool authorizing: false
  property bool escalated: false
  property string error: ""
  // The last test: { ok, ms, error }, or null.
  property var test: null
  property bool testing: false

  function refresh() {
    if (available && !statusProc.running) statusProc.running = true;
    if (available && !tailscaleProc.running) tailscaleProc.running = true;
  }

  // Tailscale with "Override local DNS" sends lookups to its own resolvers,
  // past dnscrypt-proxy: their addresses, or [] when it doesn't.
  property var tailscaleResolvers: []
  Process {
    id: tailscaleProc
    // Its DNS settings stay "on" after `tailscale down`: only while it runs.
    command: ["sh", "-c", "command -v tailscale >/dev/null && tailscale status --json 2>/dev/null | grep -q '\"BackendState\": *\"Running\"' && exec tailscale dns status --json 2>/dev/null"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const d = JSON.parse(text);
          root.tailscaleResolvers = d.TailscaleDNS ? (d.Resolvers || []).map(r => String(r.Addr || "")).filter(a => a) : [];
        } catch (e) {
          root.tailscaleResolvers = [];
        }
      }
    }
  }
  function runTest() {
    if (!available || testProc.running || !root.state.enabled) return;
    root.testing = true;
    testProc.running = true;
  }

  // provider: a preset id, or "custom" with an https:// url.
  function enable(provider, url) {
    if (busy) return;
    const args = [helper, "on", provider];
    if (provider === "custom") {
      if (!validUrl(url)) { error = "Not a DoH address: https://host/path"; return; }
      args.push(url);
    }
    run(args);
  }
  function disable() {
    if (!busy) run([helper, "off"]);
  }
  function validUrl(url) {
    return typeof url === "string" && url.length <= 256
        && /^https:\/\/[A-Za-z0-9.-]+(:[0-9]{1,5})?\/[A-Za-z0-9._~\/%+=:@-]*$/.test(url);
  }
  property var args: []
  function run(a) {
    error = "";
    test = null;
    busy = true;
    args = a;
    escalated = false;
    authorizing = false;
    action.command = ["sudo", "-n"].concat(a);
    action.running = true;
  }

  Process {
    running: true
    command: ["test", "-x", root.helper]
    onExited: code => {
      root.available = code === 0;
      if (root.available) root.refresh();
    }
  }

  Process {
    id: statusProc
    command: [root.helper, "status"]
    stdout: StdioCollector {
      onStreamFinished: {
        try { root.state = JSON.parse(text); } catch (e) {}
      }
    }
  }

  Process {
    id: testProc
    command: [root.helper, "test"]
    stdout: StdioCollector {
      onStreamFinished: {
        try { root.test = JSON.parse(text); } catch (e) { root.test = { ok: false, ms: 0, error: "no answer" }; }
        root.testing = false;
      }
    }
  }

  Process {
    id: action
    stderr: StdioCollector { id: actionErr }
    onExited: code => {
      // No passwordless sudo: ask through polkit.
      if (code !== 0 && !root.escalated && /password is required|a terminal is required/.test(actionErr.text)) {
        root.escalated = true;
        root.authorizing = root.args.includes("custom");
        action.command = ["pkexec"].concat(root.args);
        action.running = true;
        return;
      }
      root.busy = false;
      root.authorizing = false;
      // 126/127: the password dialog was dismissed.
      if (code === 126 || code === 127) root.error = "Cancelled";
      else if (code !== 0) root.error = actionErr.text.trim().replace(/^doh: /, "") || `Failed (${code})`;
      root.refresh();
      if (code === 0) testDelay.restart();
    }
  }
  // Give NetworkManager a moment to point resolv.conf at it.
  Timer {
    id: testDelay
    interval: 1500
    onTriggered: { root.refresh(); root.runTest(); }
  }
}
