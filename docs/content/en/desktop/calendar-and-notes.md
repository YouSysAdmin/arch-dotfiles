---
title: "Calendar, timer and notes"
description: "The clock's calendar with your events, a countdown and stopwatch, and quick notes."
weight: 50
---

## Calendar

The clock opens a calendar: arrows, [ ] or the wheel change the month, Home goes back to today.
Right click on the clock shows the full date. Week start and week numbers are in Settings →
Calendar. The calendar is a plugin that's on by default, Settings → Plugins turns it off (the clock
stays).

![Calendar with the agenda](/screenshots/calendar.webp)

### Events

Paste .ics links in Settings → Calendar → Links, one per line. For Google Calendar it's
the calendar's "Secret address in iCal format".

Beside the month is the agenda: today and the next 6 days (**Agenda days**), grouped by
day. Days with events get a dot per calendar. Click a day for that day alone (again, or Esc, for
the agenda). Click an event (or Enter, then Tab for the next) for its details: description, links
and a **Join call** button for Zoom, Meet, Teams and other video calls.

A notification comes 10 minutes before an event (**Reminder**). The calendar is
read-only, refreshed every 15 minutes and when you open it. The last copy is used offline.

## Timer

The timer icon next to the clock: a countdown (presets, or type `7m`, `1:30`, `1h30`) and a
stopwatch. `s` starts or pauses, `r` resets, right click on the icon too. A running one shows on
the icon and survives a shell restart. When a countdown ends you get a notification and a sound
(Settings → Timer). The presets, in minutes, are set in settings-local.lua:
`["plugin:timer"] = { presets = { 5, 15, 45 } }`. The timer is a plugin that's on by default:
Settings → Plugins turns it off.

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

### View

**View** (or Ctrl+E) shows the note formatted: headings, bold and italic, lists, links, code and
tables. **Write** (or Ctrl+E again) goes back to typing. The panel opens in the mode you left it in.
The file is never rewritten for the view: what you typed stays as you typed it. HTML in a note
shows as text, and links open in your browser or the file's app.

- **Task boxes:** `- [ ] buy milk` and `- [x] done` (also with `*`, `+` or `1.`, indented too) show
  as boxes. A click checks or unchecks one in the note itself.
- **Images:** an image on a line of its own, `![a cat](img/cat.png)`, shows in the view, as wide as
  the panel at most. The path can be relative to the notes folder (`img/cat.png`), absolute, or a
  `file://` link. Only png, jpg, jpeg, webp, gif and avif. Others, and images inside a sentence,
  show as links. Images from the web (`https://`) only load with **Remote images** on (Settings →
  Notes): loading one tells its server you opened the note.
- **Screenshots:** Ctrl+V while typing, with an image on the clipboard (a screenshot, a copied
  picture), saves it to `img/` in the notes folder (`img/20261207-153000.png`) and puts
  `![](img/20261207-153000.png)` on a line of its own. Text pastes as before.

How many, the folder, the size and remote images: Settings → Notes. The notes are a plugin that's on by
default, Settings → Plugins turns them off.
`qs ipc call notes open 3` opens the third.
