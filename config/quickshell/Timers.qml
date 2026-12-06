pragma Singleton

// Countdown timer and stopwatch, shown on the bar's clock and run from the
// calendar panel (CalendarPanel.qml). The state is timestamps (TimerModel.js),
// kept in ~/.local/state/quickshell-timer.json, so it survives a shell restart.
// When a countdown ends: a notification and shell.timer_sound (empty: silent).

import Quickshell
import Quickshell.Io
import QtQuick
import "TimerModel.js" as TimerModel

Singleton {
  id: root

  property var state: TimerModel.emptyState("timer")
  property real now: Date.now()
  // Tenths of a second while the calendar panel shows the stopwatch.
  readonly property bool fast: Panels.calendar

  readonly property bool running: state.running
  readonly property bool isTimer: state.mode === "timer"
  readonly property bool active: TimerModel.isActive(state)
  readonly property real shownMs: TimerModel.displayMs(state, now)

  // Presets in minutes from settings, cleaned up: positive, at most a day, six at most.
  readonly property var presets: {
    const raw = Settings.get("timer_presets", [1, 5, 10, 25]);
    const out = [];
    for (const v of Array.isArray(raw) ? raw : []) {
      const m = Number(v);
      if (isFinite(m) && m > 0 && m <= 1440 && !out.includes(m) && out.length < 6) out.push(m);
    }
    return out;
  }

  // "4:32" for the bar: a countdown rounds up, so it reads 0:01 until it ends.
  readonly property string barText: TimerModel.formatDuration(shownMs, isTimer)
  readonly property string panelText: isTimer
      ? TimerModel.formatDuration(active ? shownMs : state.durationMs, true)
      : TimerModel.formatTenths(shownMs)

  function set(next) {
    state = next;
    now = Date.now();
    file.setText(JSON.stringify(next) + "\n");
  }

  function start(ms) { if (ms > 0) set(TimerModel.startTimer(ms, Date.now())); }
  function parse(text) { return TimerModel.parseDuration(text); }
  function presetLabel(minutes) { return TimerModel.presetLabel(minutes); }

  function setMode(mode) {
    if (active || state.mode === mode) return;
    set(TimerModel.emptyState(mode));
  }
  // Start, pause or resume. A finished countdown starts again from its length.
  function toggle() {
    const t = Date.now();
    if (state.running) set(TimerModel.pause(state, t));
    else if (active) set(TimerModel.resume(state, t));
    else if (!isTimer) set(TimerModel.startStopwatch(t));
    else if (state.durationMs > 0) set(TimerModel.startTimer(state.durationMs, t));
  }
  function reset() {
    const next = TimerModel.emptyState(state.mode);
    next.durationMs = isTimer ? state.durationMs : 0;
    set(next);
  }
  function adjust(deltaMs) { if (active) set(TimerModel.adjustTimer(state, deltaMs, Date.now())); }

  function finish(late) {
    const length = TimerModel.describeDuration(state.durationMs);
    reset();
    Quickshell.execDetached(["notify-send", "-a", "Timer", "-u", "critical", "--",
      "Timer finished", late ? length + " timer ended while the shell was down" : length + " is up"]);
    const sound = Settings.get("timer_sound", "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga");
    if (typeof sound === "string" && sound.startsWith("/") && !/[\r\n]/.test(sound))
      Quickshell.execDetached(["pw-play", "--", sound]);
  }

  Timer {
    interval: root.fast && root.running && !root.isTimer ? 100 : 1000
    repeat: true
    running: root.running
    onTriggered: {
      root.now = Date.now();
      if (TimerModel.isFinished(root.state, root.now)) root.finish(false);
    }
  }

  FileView {
    id: file
    path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/quickshell-timer.json"
    printErrors: false
    onLoaded: {
      let raw = null;
      try { raw = JSON.parse(text()); } catch (e) {}
      root.state = TimerModel.normalizeState(raw);
      root.now = Date.now();
      if (TimerModel.isFinished(root.state, root.now)) root.finish(true);
    }
  }
}
