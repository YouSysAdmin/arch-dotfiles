// Battery watch, no window: low battery notifications and power profile
// switches by power source and charge (settings.lua `power`). Driven by
// UPower's change signals, with a 30 s check as a fallback.
//
//   battery_warning / battery_critical   one notification per discharge each;
//                                         the critical one goes when plugged in
//   critical_action                       with the critical one: "none", "sound",
//                                         or "suspend" / "hibernate" / "poweroff" a
//                                         minute later unless plugged in by then
//                                         (hibernate falls back to suspend)
//   saver_below                           Power saver at this charge on battery
//   on_battery / on_ac                    a profile per power source; "" leaves
//                                         it (on_ac "": the one before our switch)
//
// A profile you pick yourself after one of our switches is left alone: plugging
// in only switches back while the profile is still the one we set (on_ac, when
// set, applies on every plug-in).
//
// ASUS laptops: asusd switches the profile itself on plugging in and out (its
// AC and battery profiles), so there on_battery / on_ac are handed to it
// (`asusctl profile set -b / -a`; "" keeps asusd's own) and nothing here
// switches on plugging in or out, or they'd race. Power saver below
// saver_below still comes from here.

import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick

Scope {
  id: root

  readonly property var cfg: Settings.get("power", {})
  function pct(v, fallback) {
    const n = Number(v);
    return isFinite(n) ? Math.max(0, Math.min(100, Math.round(n))) : fallback;
  }
  readonly property int warning: pct(cfg.battery_warning, 20)
  readonly property int critical: pct(cfg.battery_critical, 10)
  readonly property string criticalAction: ["sound", "suspend", "hibernate", "poweroff"].includes(cfg.critical_action)
    ? cfg.critical_action : "none"
  readonly property int saverBelow: pct(cfg.saver_below, 20)
  readonly property string batteryProfile: String(cfg.on_battery || "")
  readonly property string acProfile: String(cfg.on_ac || "")

  // ---- asusd: does it switch profiles itself? Then it gets ours. ----
  property bool asusd: false
  // Checks wait for this: asusd or not decides who switches on plugging in.
  property bool asusKnown: false
  Timer { interval: 5000; running: true; onTriggered: { root.asusKnown = true; root.check(); } }
  property string asusAc: ""
  property string asusBattery: ""
  function asusName(name) {
    return name === "power-saver" ? "Quiet" : name === "balanced" ? "Balanced"
      : name === "performance" ? "Performance" : "";
  }
  Process {
    id: asusGet
    running: true
    command: ["asusctl", "profile", "get"]
    stdout: StdioCollector {
      onStreamFinished: {
        const ac = /^AC profile (\w+)/m.exec(text), bat = /^Battery profile (\w+)/m.exec(text);
        root.asusd = !!ac && !!bat;
        root.asusAc = ac ? ac[1] : "";
        root.asusBattery = bat ? bat[1] : "";
        if (!root.asusKnown) {
          root.asusKnown = true;
          root.check();
        }
        // `asusctl profile set -a/-b` also makes that profile the active one,
        // whatever the power source: put back the one for the source now.
        // (powerprofilesctl, not PowerProfiles.profile: Quickshell may not have
        // seen the change yet, and skips setting the value it thinks is there.)
        if (root.asusChanged) {
          root.asusChanged = false;
          const now = { Quiet: "power-saver", Balanced: "balanced",
                        Performance: "performance" }[root.discharging ? root.asusBattery : root.asusAc];
          if (now) restoreActive.restartWith(now);
        }
        root.handOver();
      }
    }
  }
  // One asusctl call at a time; re-read afterwards.
  property var asusQueue: []
  property bool asusChanged: false
  // The hand-over asked for last. After the re-read it isn't asked again
  // (asusctl failed, or asusd reports other names): set, get, set, ... would
  // loop. A settings change (fresh) asks again.
  property string asusTried: ""
  function handOver(fresh) {
    if (!asusd) return;
    const jobs = [];
    const b = asusName(batteryProfile), a = asusName(acProfile);
    if (b !== "" && b !== asusBattery) jobs.push(["asusctl", "profile", "set", "-b", b]);
    if (a !== "" && a !== asusAc) jobs.push(["asusctl", "profile", "set", "-a", a]);
    const key = JSON.stringify(jobs);
    if (jobs.length > 0 && !fresh && key === asusTried) {
      console.warn("PowerWatch: asusd didn't take", key);
      return;
    }
    asusTried = key;
    asusQueue = jobs;
    nextAsus();
  }
  function nextAsus() {
    if (asusSet.running || asusGet.running) return;
    if (asusQueue.length === 0) return;
    asusChanged = true;
    asusSet.command = asusQueue[0];
    asusQueue = asusQueue.slice(1);
    asusSet.running = true;
  }
  Timer {
    id: restoreActive
    property string profile: ""
    function restartWith(p) { profile = p; restart(); }
    // asusd applies its own switch about a second after asusctl returns.
    interval: 2500
    onTriggered: Quickshell.execDetached(["powerprofilesctl", "set", profile])
  }
  Process {
    id: asusSet
    onExited: code => {
      if (code !== 0) root.asusQueue = [];
      if (root.asusQueue.length > 0) root.nextAsus();
      else asusGet.running = true;
    }
  }
  onBatteryProfileChanged: handOver(true)
  onAcProfileChanged: handOver(true)

  readonly property var dev: UPower.displayDevice
  readonly property bool hasBattery: dev?.isLaptopBattery ?? false
  readonly property bool discharging: UPower.onBattery
  readonly property int percent: Math.round((dev?.percentage ?? 0) * 100)

  function profileOf(name) {
    return name === "power-saver" ? PowerProfile.PowerSaver
      : name === "balanced" ? PowerProfile.Balanced
      : name === "performance" && PowerProfiles.hasPerformanceProfile ? PowerProfile.Performance
      : -1;
  }

  // Survives shell reloads, so a reload doesn't notify again.
  PersistentProperties {
    id: state
    reloadableId: "power-watch"
    property bool known: false        // `wasDischarging` is real
    property bool wasDischarging: false
    property bool warned: false
    property bool criticalSent: false
    property bool saverDone: false
    property int before: -1           // profile before our first switch
    property int ours: -1             // the profile we set last
    property string criticalId: ""    // to dismiss it when plugged in
  }

  function setProfile(p) {
    if (p < 0) return;
    if (state.before < 0) state.before = PowerProfiles.profile;
    state.ours = p;
    PowerProfiles.profile = p;
  }

  function check() {
    if (!hasBattery || !dev.ready || !asusKnown) return;
    // Unplugged or plugged in since the last check (or the first check).
    const switched = !state.known || state.wasDischarging !== discharging;
    state.known = true;
    state.wasDischarging = discharging;

    if (!discharging) {
      if (switched) pluggedIn();
      return;
    }
    if (switched) {
      state.warned = state.criticalSent = state.saverDone = false;
      if (!asusd) setProfile(profileOf(batteryProfile));
    }
    let saver = false;
    if (saverBelow > 0 && percent <= saverBelow && !state.saverDone) {
      state.saverDone = true;
      if (PowerProfiles.profile !== PowerProfile.PowerSaver) {
        setProfile(PowerProfile.PowerSaver);
        saver = true;
      }
    }
    const saverNote = saver ? " Power saver is on until you plug in." : "";
    if (critical > 0 && percent <= critical && !state.criticalSent) {
      state.criticalSent = state.warned = true;
      const act = { suspend: " Suspending in a minute.", hibernate: " Hibernating in a minute.",
                    poweroff: " Powering off in a minute." }[criticalAction] ?? "";
      notifyCritical(act + saverNote);
      if (criticalAction === "sound") Quickshell.execDetached(["pw-play", "--", "/usr/share/sounds/freedesktop/stereo/dialog-warning.oga"]);
      if (act !== "") criticalTimer.restart();
    } else if (warning > 0 && percent <= warning && !state.warned) {
      state.warned = true;
      note("normal", "Battery low", `${percent}% left${timeLeft()}.${saverNote}`, "battery-low");
    } else if (saver) {
      note("low", "Power saver on", `Battery at ${percent}%. Plugging in switches back.`, "battery-low");
    }
  }

  function pluggedIn() {
    state.warned = state.criticalSent = state.saverDone = false;
    criticalTimer.stop();
    if (state.criticalId !== "") {
      Quickshell.execDetached(["makoctl", "dismiss", "-n", state.criticalId]);
      state.criticalId = "";
    }
    // asusd: its AC profile, set by asusd itself. on_ac: that profile.
    // Otherwise back to the one before our switch, but only while the profile
    // is still ours: a choice made since then stays.
    if (!asusd && acProfile !== "") {
      const p = profileOf(acProfile);
      if (p >= 0) PowerProfiles.profile = p;
    } else if (!asusd && state.ours >= 0 && PowerProfiles.profile === state.ours && state.before >= 0) {
      PowerProfiles.profile = state.before;
    }
    state.before = state.ours = -1;
  }

  function timeLeft() {
    const s = dev?.timeToEmpty ?? 0;
    if (s <= 0) return "";
    const m = Math.round(s / 60);
    return m >= 60 ? `, about ${Math.floor(m / 60)} h ${m % 60} min` : `, about ${m} min`;
  }

  function note(urgency, title, body, icon) {
    Quickshell.execDetached(["notify-send", "-a", "Battery", "-u", urgency, "-i", icon, "--", title, body]);
  }
  // -p prints the id, to dismiss it when plugged in.
  function notifyCritical(extra) {
    critProc.command = ["notify-send", "-p", "-a", "Battery", "-u", "critical", "-i", "battery-caution",
      "--", "Battery critical", `${percent}% left${timeLeft()}. Plug in now.${extra}`];
    critProc.running = true;
  }
  // The critical action, a minute after the warning. Plugging in stops it, and
  // it checks again first (a missed plug-in signal, a setting changed meanwhile).
  Timer {
    id: criticalTimer
    interval: 60000
    onTriggered: {
      if (!root.discharging || root.percent > root.critical) return;
      const cmd = {
        suspend: ["systemctl", "suspend"],
        // No swapfile for the image (or not allowed): suspend instead.
        hibernate: ["sh", "-c", "systemctl hibernate || systemctl suspend"],
        poweroff: ["systemctl", "poweroff"],
      }[root.criticalAction];
      if (cmd) Quickshell.execDetached(cmd);
    }
  }
  Process {
    id: critProc
    stdout: StdioCollector { onStreamFinished: state.criticalId = /^\d+$/.test(text.trim()) ? text.trim() : "" }
  }

  Connections {
    target: UPower
    function onOnBatteryChanged() { root.check(); }
  }
  Connections {
    target: root.dev
    function onPercentageChanged() { root.check(); }
    function onReadyChanged() { root.check(); }
  }
  Timer {
    interval: 30000
    running: root.hasBattery
    repeat: true
    onTriggered: root.check()
  }
  Component.onCompleted: check()
}
