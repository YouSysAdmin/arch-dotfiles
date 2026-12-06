// Calendar under the bar's clock (click it, or `qs ipc call calendar toggle`):
// today's date, the year's progress and a month grid with ISO week numbers,
// and beside it the events (Events.qml, from the .ics links in
// shell.calendar_urls): the agenda of the next shell.calendar_agenda_days days,
// or one day once it's clicked (click it again for the agenda). Days with
// events get a dot per calendar. An event shows its details: time, place,
// description, links, a Join button for video calls.
// Keys: Left/Right, [ ] or the wheel change the month, Home or t goes back to
// today, Enter shows the first event, Tab / Shift+Tab the next / previous one.
// Esc steps back (details, then the day, then closes); so does a click outside.
// Settings: shell.calendar_* in hypr/settings.lua, names from shell.clock_locale.

import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts

Scope {
  id: root

  readonly property bool open: Panels.calendar
  readonly property var locale: Qt.locale(Settings.get("clock_locale", "en_US"))
  // 1 = Monday, 0 = Sunday, 6 = Saturday.
  readonly property int weekStart: Settings.get("calendar_week_start", 1)
  readonly property bool weekNumbers: Settings.get("calendar_week_numbers", true)

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }
  readonly property date today: clock.date

  // The month on screen: its year and month (0-11).
  property int year: today.getFullYear()
  property int month: today.getMonth()

  function showToday() {
    year = today.getFullYear();
    month = today.getMonth();
  }
  function shift(months) {
    const d = new Date(year, month + months, 1);
    year = d.getFullYear();
    month = d.getMonth();
  }
  // The list beside the month: the agenda (today and the next
  // shell.calendar_agenda_days - 1 days) until a day is clicked, then that day
  // alone. Clicking it again, Esc or "Agenda" goes back to the agenda.
  property date selected: today
  property bool daySelected: false
  readonly property int agendaDays: Math.max(1, Math.min(31, Number(Settings.get("calendar_agenda_days", 7)) || 7))
  // The event whose details are shown instead of the day's list (null: none).
  property var detail: null
  onOpenChanged: if (open) {
    showToday();
    selected = today;
    daySelected = false;
    detail = null;
    Events.refreshIfOld();
  }
  function stepEvent(delta) {
    const list = dayEvents, n = list.length;
    const i = detail ? list.findIndex(e => e.uid === detail.uid && e.start === detail.start) : (delta > 0 ? -1 : n);
    detail = list[((i + delta) % n + n) % n];
  }
  function select(d) {
    detail = null;
    if (daySelected && sameDay(d, selected)) {
      daySelected = false;
      return;
    }
    selected = d;
    daySelected = true;
    if (d.getMonth() !== month || d.getFullYear() !== year) {
      year = d.getFullYear();
      month = d.getMonth();
    }
  }
  // [{ date, events }]: the selected day (even empty), or the agenda's days with events.
  readonly property var listDays: {
    if (daySelected) return [{ date: selected, events: Events.onDay(selected) }];
    const out = [];
    for (let i = 0; i < agendaDays; i++) {
      const d = new Date(today.getFullYear(), today.getMonth(), today.getDate() + i);
      const events = Events.onDay(d);
      if (events.length > 0) out.push({ date: d, events: events });
    }
    return out;
  }
  // Every listed event in order, for Enter and Tab.
  readonly property var dayEvents: listDays.reduce((all, day) => all.concat(day.events), [])

  // "Today · 5 December", "Tomorrow · 6 December", "Monday, 7 December".
  function dayTitle(d) {
    const date = locale.toString(d, "d MMMM");
    const diff = Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()) - new Date(today.getFullYear(), today.getMonth(), today.getDate())) / 86400000);
    return diff === 0 ? `Today · ${date}` : diff === 1 ? `Tomorrow · ${date}` : locale.toString(d, "dddd, d MMMM");
  }
  function calName(cal) { return Events.calendars[cal]?.name ?? ""; }

  // Calendars with events per visible day: { "y-m-d": [cal, ...] }.
  readonly property var marks: {
    const out = {};
    if (days.length === 0) return out;
    const from = days[0].date.getTime(), to = days[41].date.getTime() + 86400000;
    for (const e of Events.events) {
      if (e.end <= from && e.start < from || e.start >= to) continue;
      // Each day the event touches (an all-day end is exclusive).
      const d = new Date(Math.max(e.start, from));
      const last = Math.min(e.end > e.start ? e.end - 1 : e.start, to - 1);
      for (let day = new Date(d.getFullYear(), d.getMonth(), d.getDate()); day.getTime() <= last; day.setDate(day.getDate() + 1)) {
        const k = Events.iso(day);
        out[k] = out[k] || [];
        if (!out[k].includes(e.cal)) out[k].push(e.cal);
      }
    }
    return out;
  }

  function timeRange(e) {
    if (e.allDay) return "All day";
    const fmt = t => Qt.formatTime(new Date(t), "HH:mm");
    return e.end > e.start ? `${fmt(e.start)}–${fmt(e.end)}` : fmt(e.start);
  }

  // Links from the feed are outside data: https only, one argv entry, no shell.
  function safeUrl(url) {
    return typeof url === "string" && url.length <= 2048 && /^https:\/\/[^\s]+$/.test(url);
  }
  function openUrl(url) {
    if (!safeUrl(url)) return;
    Quickshell.execDetached(["uwsm-app", "--", "xdg-open", url]);
    Panels.calendar = false;
  }
  function copy(text) {
    Quickshell.execDetached(["wl-copy", "--", text]);
  }
  // "Monday, 1 December · 10:00–11:00", or a range of days for multi-day ones.
  function when(e) {
    const day = t => root.locale.toString(new Date(t), "dddd, d MMMM");
    if (e.allDay) {
      const last = e.end - 86400000;
      return last > e.start ? `${day(e.start)} – ${day(last)}` : `${day(e.start)} · All day`;
    }
    if (!sameDay(new Date(e.start), new Date(e.end)) && e.end > e.start)
      return `${day(e.start)} ${Qt.formatTime(new Date(e.start), "HH:mm")} – ${day(e.end)} ${Qt.formatTime(new Date(e.end), "HH:mm")}`;
    return `${day(e.start)} · ${timeRange(e)}`;
  }

  function sameDay(a, b) {
    return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
  }

  // ISO 8601 week number of a date.
  function isoWeek(d) {
    const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
    const day = t.getUTCDay() || 7;
    t.setUTCDate(t.getUTCDate() + 4 - day);
    const jan1 = new Date(Date.UTC(t.getUTCFullYear(), 0, 1));
    return Math.ceil(((t - jan1) / 86400000 + 1) / 7);
  }

  // Six weeks of days, starting on weekStart on or before the 1st.
  readonly property var days: {
    const first = new Date(year, month, 1);
    const offset = (first.getDay() - weekStart + 7) % 7;
    const out = [];
    for (let i = 0; i < 42; i++) {
      const d = new Date(year, month, 1 - offset + i);
      out.push({ date: d, day: d.getDate(), inMonth: d.getMonth() === month,
                 weekend: d.getDay() === 0 || d.getDay() === 6, today: sameDay(d, today) });
    }
    return out;
  }

  // Week numbers per row, from the row's Thursday (ISO weeks run Monday to Sunday).
  readonly property var weeks: {
    const out = [];
    for (let r = 0; r < 6; r++) {
      const row = days.slice(r * 7, r * 7 + 7).map(x => x.date);
      out.push(isoWeek(row.find(d => d.getDay() === 4) || row[0]));
    }
    return out;
  }

  readonly property real yearProgress: {
    const start = new Date(today.getFullYear(), 0, 1);
    const end = new Date(today.getFullYear() + 1, 0, 1);
    return (today - start) / (end - start);
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: Theme.fg
    font.family: Theme.font
    font.pixelSize: 13
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
  }

  // Month navigation arrow.
  component Arrow: Rectangle {
    id: arrow
    property string icon: ""
    signal clicked()
    implicitWidth: 28
    implicitHeight: 28
    color: arrowArea.containsMouse ? Theme.selection : "transparent"
    Label {
      anchors.centerIn: parent
      text: arrow.icon
      color: Theme.fgDark
    }
    MouseArea {
      id: arrowArea
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: arrow.clicked()
    }
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      required property var modelData

      screen: modelData
      visible: root.open && Hyprland.focusedMonitor?.name === modelData.name
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"

      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: "calendar-panel"

      onVisibleChanged: if (visible) keys.forceActiveFocus()

      Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
          if (event.key === Qt.Key_Escape && root.detail) root.detail = null;
          else if (event.key === Qt.Key_Escape && root.daySelected) root.daySelected = false;
          // Enter opens the day's first event, Tab / Shift+Tab step through them.
          else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !root.detail && root.dayEvents.length > 0)
            root.detail = root.dayEvents[0];
          else if ((event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) && root.dayEvents.length > 0)
            root.stepEvent(event.key === Qt.Key_Backtab ? -1 : 1);
          else if (event.key === Qt.Key_Escape) Panels.calendar = false;
          else if (event.key === Qt.Key_Left || event.key === Qt.Key_BracketLeft) root.shift(-1);
          else if (event.key === Qt.Key_Right || event.key === Qt.Key_BracketRight) root.shift(1);
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_BraceLeft) root.shift(-12);
          else if (event.key === Qt.Key_Down || event.key === Qt.Key_BraceRight) root.shift(12);
          else if (event.key === Qt.Key_Home || event.key === Qt.Key_T) root.showToday();
          else return;
          event.accepted = true;
        }
      }

      MouseArea {
        anchors.fill: parent
        onClicked: Panels.calendar = false
      }

      Rectangle {
        anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: Theme.barHeight + 6 }
        width: content.implicitWidth + 36
        height: content.implicitHeight + 32
        color: Theme.bg
        border.color: Theme.accent
        border.width: 2

        // Keep clicks inside from closing the panel; the wheel changes the month.
        MouseArea {
          anchors.fill: parent
          onWheel: wheel => root.shift(wheel.angleDelta.y > 0 ? -1 : 1)
        }

        RowLayout {
          id: content
          anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 16 }
          spacing: 18

          ColumnLayout {
            id: monthColumn
            Layout.alignment: Qt.AlignTop
            spacing: 12

            // Today: "Saturday" over "5 December".
            ColumnLayout {
              Layout.alignment: Qt.AlignHCenter
              spacing: 0
              Label {
                Layout.alignment: Qt.AlignHCenter
                text: root.locale.toString(root.today, "dddd")
                color: Theme.fgDark
              }
              Label {
                Layout.alignment: Qt.AlignHCenter
                text: root.locale.toString(root.today, "d MMMM")
                color: Theme.fgBright
                font.pixelSize: 30
                font.bold: true
              }
            }

            // The year so far.
            RowLayout {
              Layout.fillWidth: true
              spacing: 10
              Label {
                text: root.today.getFullYear()
                color: Theme.fgDark
                font.pixelSize: 11
              }
              Rectangle {
                Layout.fillWidth: true
                implicitHeight: 4
                color: Theme.bgLight
                Rectangle {
                  width: parent.width * root.yearProgress
                  height: parent.height
                  color: Theme.accent
                }
              }
              Label {
                text: Math.floor(root.yearProgress * 100) + "%"
                color: Theme.fgDark
                font.pixelSize: 11
              }
            }

            // Month grid: weekday names, then six weeks.
            GridLayout {
              id: grid
              columns: root.weekNumbers ? 8 : 7
              columnSpacing: 2
              rowSpacing: 2

              Repeater {
                model: (root.weekNumbers ? [""] : []).concat(
                    [0, 1, 2, 3, 4, 5, 6].map(i => root.locale.dayName((root.weekStart + i) % 7, Locale.ShortFormat)))
                Label {
                  required property var modelData
                  required property int index
                  Layout.preferredWidth: root.weekNumbers && index === 0 ? 28 : 38
                  Layout.preferredHeight: 26
                  text: modelData
                  color: Theme.fgDark
                  font.pixelSize: 11
                  font.bold: true
                }
              }

              Repeater {
                model: 42 + (root.weekNumbers ? 6 : 0)
                Rectangle {
                  required property int index
                  readonly property int cols: root.weekNumbers ? 8 : 7
                  readonly property bool weekCell: root.weekNumbers && index % 8 === 0
                  readonly property var day: weekCell ? null
                      : root.days[Math.floor(index / cols) * 7 + (index % cols) - (root.weekNumbers ? 1 : 0)]

                  id: cell
                  readonly property bool isSelected: !weekCell && root.daySelected && root.sameDay(day.date, root.selected)
                  readonly property var cals: weekCell ? [] : (root.marks[Events.iso(day.date)] || [])

                  Layout.preferredWidth: weekCell ? 28 : 38
                  Layout.preferredHeight: 30
                  color: isSelected && !day.today ? Theme.selection : "transparent"
                  border.width: day?.today ? 2 : 0
                  border.color: Theme.accent

                  // A dot per calendar with events that day (at most three).
                  Row {
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 3 }
                    spacing: 2
                    Repeater {
                      model: cell.cals.slice(0, 3)
                      Rectangle {
                        required property int modelData
                        width: 4
                        height: 4
                        radius: 2
                        color: Events.color(modelData)
                        opacity: cell.day && cell.day.inMonth ? 1 : 0.5
                      }
                    }
                  }
                  MouseArea {
                    anchors.fill: parent
                    enabled: !cell.weekCell
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.select(cell.day.date)
                  }

                  Label {
                    anchors.fill: parent
                    text: parent.weekCell ? root.weeks[Math.floor(parent.index / 8)] : (parent.day?.day ?? "")
                    font.pixelSize: parent.weekCell ? 11 : 13
                    font.bold: parent.day?.today ?? false
                    color: parent.weekCell ? Theme.muted
                        : !parent.day.inMonth ? Theme.muted
                        : parent.day.today ? Theme.fgBright
                        : parent.day.weekend ? Theme.yellow
                        : Theme.fg
                  }
                }
              }
            }

            // Month and year with arrows. Clicking the title goes back to today.
            RowLayout {
              Layout.fillWidth: true
              Arrow { icon: "󰅁"; onClicked: root.shift(-1) }
              Label {
                Layout.fillWidth: true
                text: root.locale.toString(new Date(root.year, root.month, 1), "MMMM yyyy")
                color: root.year === root.today.getFullYear() && root.month === root.today.getMonth()
                    ? Theme.fgBright : Theme.accent
                font.bold: true
                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.showToday()
                }
              }
              Arrow { icon: "󰅂"; onClicked: root.shift(1) }
            }
          }

          // Beside the month: the agenda or the clicked day, or one event's details.
          Rectangle {
            visible: Events.enabled
            Layout.fillHeight: true
            implicitWidth: 1
            color: Theme.muted
          }

          ColumnLayout {
            id: side
            visible: Events.enabled
            Layout.preferredWidth: 340
            Layout.preferredHeight: monthColumn.implicitHeight
            Layout.alignment: Qt.AlignTop
            spacing: 8

            // The list.
            ColumnLayout {
              visible: !root.detail
              Layout.fillWidth: true
              Layout.fillHeight: true
              spacing: 8

              RowLayout {
                Layout.fillWidth: true
                Label {
                  Layout.fillWidth: true
                  horizontalAlignment: Text.AlignLeft
                  text: root.daySelected ? root.locale.toString(root.selected, "dddd, d MMMM") : "Agenda"
                  color: Theme.fgBright
                  font.pixelSize: 13
                  font.bold: true
                  elide: Text.ElideRight
                }
                Label {
                  visible: root.daySelected
                  text: "󰃭 Agenda"
                  color: backArea.containsMouse ? Theme.accent : Theme.fgDark
                  font.pixelSize: 11
                  MouseArea {
                    id: backArea
                    anchors { fill: parent; margins: -4 }
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.daySelected = false; root.detail = null; }
                  }
                }
              }

              Flickable {
                id: listFlick
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: listColumn.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                  id: listColumn
                  width: listFlick.width
                  spacing: 6

                  Repeater {
                    model: root.listDays
                    ColumnLayout {
                      id: dayBlock
                      required property var modelData
                      required property int index
                      Layout.fillWidth: true
                      Layout.topMargin: index > 0 ? 6 : 0
                      spacing: 6

                      Label {
                        visible: !root.daySelected
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignLeft
                        text: root.dayTitle(dayBlock.modelData.date).toUpperCase()
                        color: root.sameDay(dayBlock.modelData.date, root.today) ? Theme.accent : Theme.fgDark
                        font.pixelSize: 10
                        font.bold: true
                      }

                      Repeater {
                        model: dayBlock.modelData.events
                        Item {
                          id: ev
                          required property var modelData
                          readonly property bool past: !modelData.allDay && modelData.end < Date.now()
                          Layout.fillWidth: true
                          implicitHeight: evRow.implicitHeight

                          // Click for the details.
                          Rectangle {
                            anchors { fill: parent; margins: -2 }
                            color: Theme.selection
                            visible: evArea.containsMouse
                          }
                          MouseArea {
                            id: evArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.detail = ev.modelData
                          }

                          RowLayout {
                            id: evRow
                            anchors { left: parent.left; right: parent.right }
                            spacing: 8
                            opacity: ev.past ? 0.5 : 1

                            Rectangle {
                              Layout.fillHeight: true
                              implicitWidth: 3
                              color: Events.color(ev.modelData.cal)
                            }
                            Label {
                              Layout.preferredWidth: 52
                              Layout.alignment: Qt.AlignTop
                              horizontalAlignment: Text.AlignLeft
                              text: ev.modelData.allDay ? "All day" : Qt.formatTime(new Date(ev.modelData.start), "HH:mm")
                              color: Theme.fgDark
                              font.pixelSize: 12
                            }
                            ColumnLayout {
                              Layout.fillWidth: true
                              spacing: 1
                              Label {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignLeft
                                text: ev.modelData.title
                                color: Theme.fgBright
                                font.pixelSize: 12
                                elide: Text.ElideRight
                              }
                              // "11:00–11:45 · place · calendar"
                              Label {
                                Layout.fillWidth: true
                                visible: text !== ""
                                horizontalAlignment: Text.AlignLeft
                                // A place that's only a link (the call) is left to the details.
                                text: [ev.modelData.allDay ? "" : root.timeRange(ev.modelData),
                                       /^https?:\/\/\S+$/.test(ev.modelData.location) ? "" : ev.modelData.location,
                                       Events.calendars.length > 1 ? root.calName(ev.modelData.cal) : ""]
                                    .filter(x => x).join(" · ")
                                color: Theme.fgDark
                                font.pixelSize: 10
                                elide: Text.ElideRight
                              }
                            }
                            // A video call: the icon says there's a Join button inside.
                            Label {
                              visible: !!ev.modelData.meeting
                              Layout.alignment: Qt.AlignTop
                              text: "󰕧"
                              color: Theme.accent
                              font.pixelSize: 13
                            }
                          }
                        }
                      }
                    }
                  }

                  Label {
                    visible: root.dayEvents.length === 0
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignLeft
                    text: Events.loadedAt === 0 && Events.events.length === 0 ? "Loading…"
                        : root.daySelected ? "No events" : `No events in the next ${root.agendaDays} days`
                    color: Theme.muted
                    font.pixelSize: 11
                  }
                }

                // The wheel scrolls the list, not the month behind it.
                MouseArea {
                  parent: listFlick
                  anchors.fill: parent
                  acceptedButtons: Qt.NoButton
                  onWheel: wheel => {
                    const max = Math.max(0, listFlick.contentHeight - listFlick.height);
                    listFlick.contentY = Math.max(0, Math.min(max, listFlick.contentY - wheel.angleDelta.y / 2));
                    wheel.accepted = true;
                  }
                }
              }

              // Calendars that didn't load, or show an offline copy.
              Repeater {
                model: Events.calendars.filter(c => c.error !== "").concat(Events.error ? [{ name: "", error: Events.error, ok: false }] : [])
                Label {
                  required property var modelData
                  Layout.fillWidth: true
                  horizontalAlignment: Text.AlignLeft
                  text: (modelData.name ? modelData.name + ": " : "") + modelData.error
                  color: modelData.ok ? Theme.yellow : Theme.red
                  font.pixelSize: 10
                  elide: Text.ElideRight
                }
              }
            }

            // One event's details, in place of the day's list.
            ColumnLayout {
              id: details
              visible: root.detail !== null
              readonly property var e: root.detail ?? ({})
              readonly property var links: (e.links || []).filter(u => root.safeUrl(u) && u !== e.meeting)
              Layout.fillWidth: true
              Layout.fillHeight: true
              spacing: 8

              RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                spacing: 8
                Arrow { icon: "󰅁"; onClicked: root.detail = null }
                Rectangle {
                  implicitHeight: detailTitle.implicitHeight
                  implicitWidth: 3
                  color: Events.color(details.e.cal ?? 0)
                }
                Label {
                  id: detailTitle
                  Layout.fillWidth: true
                  horizontalAlignment: Text.AlignLeft
                  text: details.e.title ?? ""
                  color: Theme.fgBright
                  font.pixelSize: 14
                  font.bold: true
                  wrapMode: Text.Wrap
                  maximumLineCount: 3
                  elide: Text.ElideRight
                }
              }
              Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignLeft
                text: root.detail ? root.when(root.detail) : ""
                color: Theme.fg
                font.pixelSize: 12
                wrapMode: Text.Wrap
              }
              Label {
                Layout.fillWidth: true
                visible: text !== ""
                horizontalAlignment: Text.AlignLeft
                text: details.e.location ? "󰍎 " + details.e.location : ""
                color: Theme.fgDark
                font.pixelSize: 12
                wrapMode: Text.WrapAnywhere
              }

              // Join the call, or copy its link.
              RowLayout {
                visible: root.safeUrl(details.e.meeting)
                Layout.fillWidth: true
                spacing: 6
                Rectangle {
                  Layout.fillWidth: true
                  implicitHeight: 30
                  color: joinArea.containsMouse ? Theme.fgBright : Theme.accent
                  Label {
                    anchors.centerIn: parent
                    text: "󰕧 Join call"
                    color: Theme.bg
                    font.pixelSize: 12
                    font.bold: true
                  }
                  MouseArea {
                    id: joinArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openUrl(details.e.meeting)
                  }
                }
                Rectangle {
                  implicitWidth: copyLabel.implicitWidth + 20
                  implicitHeight: 30
                  color: copyArea.containsMouse ? Theme.selection : "transparent"
                  border.width: 1
                  border.color: Theme.muted
                  Label {
                    id: copyLabel
                    anchors.centerIn: parent
                    text: copied.running ? "Copied" : "󰆏 Copy link"
                    font.pixelSize: 12
                  }
                  MouseArea {
                    id: copyArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.copy(details.e.meeting); copied.restart(); }
                  }
                  Timer { id: copied; interval: 1200 }
                }
              }

              // The description: selectable, so codes and numbers can be copied.
              Flickable {
                id: descFlick
                visible: (details.e.description ?? "") !== ""
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: desc.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                TextEdit {
                  id: desc
                  width: descFlick.width
                  readOnly: true
                  selectByMouse: true
                  textFormat: TextEdit.PlainText
                  wrapMode: TextEdit.Wrap
                  text: details.e.description ?? ""
                  color: Theme.fg
                  selectionColor: Theme.selection
                  font.family: Theme.font
                  font.pixelSize: 12
                }
                // The wheel scrolls the description, not the month behind it.
                MouseArea {
                  parent: descFlick
                  anchors.fill: parent
                  acceptedButtons: Qt.NoButton
                  onWheel: wheel => {
                    const max = Math.max(0, descFlick.contentHeight - descFlick.height);
                    descFlick.contentY = Math.max(0, Math.min(max, descFlick.contentY - wheel.angleDelta.y / 2));
                    wheel.accepted = true;
                  }
                }
              }

              // Other links in the event: click opens, right click copies.
              Repeater {
                model: details.links
                Label {
                  required property string modelData
                  Layout.fillWidth: true
                  horizontalAlignment: Text.AlignLeft
                  text: "󰌹 " + modelData
                  color: linkArea.containsMouse ? Theme.accent : Theme.blue
                  font.pixelSize: 11
                  elide: Text.ElideMiddle
                  MouseArea {
                    id: linkArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => mouse.button === Qt.RightButton ? root.copy(parent.modelData) : root.openUrl(parent.modelData)
                  }
                }
              }
              // Without a description, keep the rest at the top.
              Item {
                visible: !descFlick.visible
                Layout.fillHeight: true
              }
            }
          }
        }
      }
    }
  }
}
