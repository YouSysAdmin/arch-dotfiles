---
title: "Calendar, timer and notes"
description: "The clock's calendar with your events, a countdown and stopwatch, and quick notes."
weight: 50
---

## Calendar

The clock opens a calendar: arrows, [ ] or the wheel change the month, Home goes back to today.
Right click on the clock shows the full date. Week start and week numbers are in Settings → Clock
and calendar.

![Calendar with the agenda](/screenshots/calendar.webp)

### Events

Paste .ics links in Settings → Clock and calendar → Links, one per line. For Google Calendar it's
the calendar's "Secret address in iCal format".

Beside the month is the agenda: today and the next 6 days (`calendar_agenda_days`), grouped by
day. Days with events get a dot per calendar. Click a day for that day alone (again, or Esc, for
the agenda). Click an event (or Enter, then Tab for the next) for its details: description, links
and a **Join call** button for Zoom, Meet, Teams and other video calls.

A notification comes 10 minutes before an event (`calendar_remind_minutes`). The calendar is
read-only, refreshed every 15 minutes and when you open it. The last copy is used offline.

## Timer

The timer icon next to the clock: a countdown (presets, or type `7m`, `1:30`, `1h30`) and a
stopwatch. `s` starts or pauses, `r` resets, right click on the icon too. A running one shows on
the icon and survives a shell restart. When a countdown ends you get a notification and a sound
(`timer_presets`, `timer_sound`).

![Timer panel with a countdown running](/screenshots/timer.webp)

From a script or a key: `qs ipc call timer start 25m`, `... toggle`, `... reset`,
`... stopwatch`, `... panel`.

## Quick notes

The note icon, or SUPER+Shift+S, after Tot on macOS: a row of colored dots, one note each. Type
right away, it saves by itself. Ctrl+1..9 or a dot switches notes, Esc closes.

![Quick notes](/screenshots/notes.webp)

The notes are plain files, `Documents/Notes/1.md` .. `7.md`, so any editor or sync tool works on
them. **Edit** opens the note in your terminal editor (`apps.editor`, else `$EDITOR`), **Copy**
copies it. **Full** (or F11) spreads the notes over the screen, and they open that way until you
go back with **Small**.

How many, the folder and the size: `notes_*` in the Bar settings. `qs ipc call notes open 3`
opens the third.
