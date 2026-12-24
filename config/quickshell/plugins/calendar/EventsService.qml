// Calendar events for the calendar panel, from the `urls` setting (links to
// .ics feeds, e.g. Google Calendar's secret iCal address, or local .ics paths,
// one per line). misc/bin/calendar-events fetches and
// expands them, every `refresh_minutes` and when the calendar
// opens. At start the cached copy shows first, before the network answers.
// A notification comes `remind_minutes` before an event
// starts (0: none).
//
// Event titles and places are outside data: shown as plain text only.

import Quickshell
import Quickshell.Io
import QtQuick
import qs

Scope {
  id: root

  property var settings: ({})

  // As text first: `settings` is a new object on every change of any plugin, and
  // `sources` must change (and load everything again) only with the links.
  readonly property string urls: String(settings.urls ?? "")
  readonly property var sources: urls.split(/\s+/).filter(s => s !== "")
  readonly property int refreshMinutes: Math.max(5, Number(settings.refresh_minutes) || 15)
  readonly property int remindMinutes: Math.max(0, Number(settings.remind_minutes ?? 10) || 0)
  readonly property bool enabled: sources.length > 0

  // [{ name, ok, error }] and [{ cal, title, location, start, end, allDay, uid }].
  property var calendars: []
  property var events: []
  property string error: ""
  property real loadedAt: 0

  // Colors per calendar, in order.
  readonly property var palette: [Theme.blue, Theme.green, Theme.magenta, Theme.orange, Theme.cyan, Theme.yellow, Theme.red]
  function color(cal) { return palette[cal % palette.length]; }

  // Events touching a day (local), all-day ones first.
  function onDay(date) {
    const from = new Date(date.getFullYear(), date.getMonth(), date.getDate()).getTime();
    const to = new Date(date.getFullYear(), date.getMonth(), date.getDate() + 1).getTime();
    return events.filter(e => e.start < to && (e.end > from || (e.end === e.start && e.start >= from)));
  }

  function iso(d) {
    return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
  }

  function command(offline) {
    const now = new Date();
    return [Util.bin("calendar-events"),
      "--from", iso(new Date(now.getFullYear(), now.getMonth() - 2, 1)),
      "--to", iso(new Date(now.getFullYear() + 1, now.getMonth() + 1, 1))]
      .concat(offline ? ["--offline"] : [], ["--"], sources);
  }
  // The cached copy first (no network, shows at once), then the network.
  property bool cacheFirst: true
  property bool again: false
  function refresh() {
    // Not `enabled`: when the links change it may still have its old value here.
    if (sources.length === 0) {
      calendars = [];
      events = [];
      return;
    }
    // Asked while a load runs (new links, ...): again once it ends.
    if (fetcher.running || cached.running) { again = true; return; }
    again = false;
    if (cacheFirst) {
      cacheFirst = false;
      cached.command = command(true);
      cached.running = true;
      return;
    }
    fetcher.command = command(false);
    fetcher.running = true;
  }
  function apply(text, fromCache) {
    try {
      const data = JSON.parse(text);
      const events = (data.events || []).filter(e => typeof e.start === "number" && typeof e.end === "number");
      // Nothing cached for these links, or the network answered first: skip it.
      if (fromCache && (events.length === 0 || root.loadedAt > 0)) return;
      root.calendars = data.calendars || [];
      root.events = events;
      root.error = data.error || "";
      if (!fromCache) root.loadedAt = Date.now();
    } catch (e) {
      if (!fromCache) root.error = "calendar-events gave no usable output";
    }
  }
  // On opening the calendar: only if the last load is more than a minute old.
  function refreshIfOld() {
    if (Date.now() - loadedAt > 60000) refresh();
  }
  // New links: their cache (if any) first again.
  onSourcesChanged: { cacheFirst = true; loadedAt = 0; refresh(); }
  Component.onCompleted: refresh()

  Process {
    id: cached
    stdout: StdioCollector { onStreamFinished: root.apply(text, true) }
    onExited: root.refresh()
  }
  Process {
    id: fetcher
    stdout: StdioCollector { onStreamFinished: root.apply(text, false) }
    onExited: if (root.again) root.refresh()
  }

  Timer {
    interval: root.refreshMinutes * 60000
    repeat: true
    running: root.enabled
    onTriggered: root.refresh()
  }

  // Reminders: once per event start, checked every 30 s.
  property var reminded: ({})
  Timer {
    interval: 30000
    repeat: true
    running: root.enabled && root.remindMinutes > 0
    onTriggered: {
      const now = Date.now();
      const ahead = root.remindMinutes * 60000;
      // Keys of events that started over an hour ago go (it ran all session).
      for (const k of Object.keys(root.reminded)) {
        if (root.reminded[k] < now - 3600000) delete root.reminded[k];
      }
      for (const e of root.events) {
        if (e.allDay || e.start <= now || e.start - now > ahead) continue;
        const key = `${e.uid}@${e.start}`;
        if (root.reminded[key]) continue;
        root.reminded[key] = e.start;
        const mins = Math.max(1, Math.round((e.start - now) / 60000));
        const when = Qt.formatTime(new Date(e.start), "HH:mm");
        Quickshell.execDetached(["notify-send", "-a", "Calendar", "--",
          e.title, `${when}, in ${mins} min${e.location ? " · " + e.location : ""}`]);
      }
    }
  }
}
