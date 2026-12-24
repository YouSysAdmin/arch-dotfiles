pragma Singleton

// Night light: one warm color temperature (hyprsunset) from `start` to `stop`
// (nightlight in hypr/settings.lua). Switching it by hand (SUPER+CTRL+M, the
// display panel, `qs ipc call nightlight toggle`) holds until the next start or
// stop, or until switched again or the schedule turned on when it's off. That
// choice is kept in ~/.local/state/quickshell-nightlight.json.
//
// hyprsunset can't say whether it's neutral, so this is the source of truth:
// it sends the state on every change and once a minute (also covering a
// restarted hyprsunset, which starts neutral: --identity in
// systemd/user/hyprsunset.service.d/identity.conf).

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
  id: root

  readonly property var cfg: Settings.get("nightlight", ({}))
  readonly property bool schedule: cfg.schedule ?? true
  readonly property int temperature: Math.round(Math.max(1000, Math.min(6500, Number(cfg.temperature) || 4000)))
  readonly property int startMin: minutes(cfg.start, 21 * 60)
  readonly property int stopMin: minutes(cfg.stop, 7 * 60)

  // Manual choice: { on, until } (until: epoch ms, 0 = until switched again).
  property var manual: null

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }

  readonly property bool scheduled: {
    const d = clock.date;
    const t = d.getHours() * 60 + d.getMinutes();
    if (startMin === stopMin) return false;
    // Boolean(): while the settings file is rewritten the values are briefly unset.
    return Boolean(startMin < stopMin ? t >= startMin && t < stopMin : t >= startMin || t < stopMin);
  }
  readonly property bool manualValid: manual !== null && (manual.until === 0 || clock.date.getTime() < manual.until)
  readonly property bool active: Boolean(manualValid ? manual.on : schedule && scheduled)

  // "21:00" -> 1260; anything else -> fallback.
  function minutes(text, fallback) {
    const m = /^(\d{1,2}):(\d{2})$/.exec(String(text ?? "").trim());
    if (!m || +m[1] > 23 || +m[2] > 59) return fallback;
    return +m[1] * 60 + +m[2];
  }

  // The next start or stop after now, as epoch ms.
  function nextSwitch() {
    const now = new Date();
    let best = 0;
    for (const min of [startMin, stopMin]) {
      const d = new Date(now.getFullYear(), now.getMonth(), now.getDate(), Math.floor(min / 60), min % 60);
      if (d <= now) d.setDate(d.getDate() + 1);
      if (!best || d.getTime() < best) best = d.getTime();
    }
    return best;
  }

  function set(on) {
    manual = { on: on, until: scheduling ? nextSwitch() : 0 };
    file.setText(JSON.stringify(manual) + "\n");
  }
  function toggle() { set(!active); }
  // Back to the schedule.
  function clear() {
    manual = null;
    file.setText("{}\n");
  }

  function apply() {
    Quickshell.execDetached(active
        ? ["hyprctl", "hyprsunset", "temperature", String(temperature)]
        : ["hyprctl", "hyprsunset", "identity"]);
  }
  // A choice made without a schedule has no end: it goes once there is one again.
  readonly property bool scheduling: schedule && startMin !== stopMin
  // Not before the settings are read: `schedule` is only the default then.
  // Later, so all that depends on cfg has its new value.
  onCfgChanged: Qt.callLater(dropEndless)
  function dropEndless() {
    if (cfg.schedule !== undefined && scheduling && manual !== null && manual.until === 0) clear();
  }

  onActiveChanged: apply()
  onTemperatureChanged: if (active) apply()

  Timer {
    interval: 60000
    repeat: true
    running: true
    onTriggered: root.apply()
  }

  FileView {
    id: file
    path: Util.state("quickshell-nightlight.json")
    printErrors: false
    onLoaded: {
      let raw = null;
      try { raw = JSON.parse(text()); } catch (e) {}
      root.manual = raw && typeof raw.on === "boolean" ? { on: raw.on, until: Number(raw.until) || 0 } : null;
      Qt.callLater(root.dropEndless);
      root.apply();
    }
    onLoadFailed: root.apply()
  }
}
