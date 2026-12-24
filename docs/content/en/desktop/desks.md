---
title: "Desks"
description: "Named desktops for tasks: their workspaces and windows, saved, switched and opened again at login."
weight: 15
---

A desk is a set of workspaces with their windows: terminals in their folders
running what they ran, apps, and how the windows sit next to each other. Save
one per task (coding, writing, a project) and switch between them from the bar.

Desks are on by default. Settings → Workspaces → Desks turns them off: the
desk icon, its panel and the launcher entry go away, and nothing opens at
login. Saved desks stay, for when you turn them on again.

## Saving a desk

Arrange the windows for a task, then Settings → Workspaces (right click on
the desk icon in the bar): type a name next to "Save the windows open now as…"
and press Enter. "Save windows" on a desk in the list replaces it with what's
open now.

What goes in:

- tiled windows on the normal workspaces. Floating and minimized windows, and
  scratchpads, stay out
- a terminal as its folder and what runs in it (`nvim`, `btop`, a dev server).
  A plain shell comes back as a shell in that folder
- an app through its desktop entry, found from the window class, or else its
  command line
- the columns and how wide and tall the windows are, per workspace, and the
  monitor of each workspace

## Switching

The desk icon before the workspace numbers shows the desk that's open. Click it
and pick another one. Switching closes the windows open now, then opens the
desk's one by one. While it opens, the icon shows what it waits for.

A window that doesn't close (a terminal still running something, an unsaved
file) stops the switch: nothing more closes and nothing opens, and a
notification says which. Close or save it and switch again.

Options in Settings → Workspaces, next to how many workspaces the bar always
shows:

- **At login**: Last opens the desk that was open when you logged out
- **Close the windows open now**: off, a desk opens next to them
- **Save the desk you leave**: its windows as they are, before they close. With
  no windows open, the desk keeps what was saved
- **Wait for a window**: how long an app gets to show up

## From a terminal

```bash
desk list                # JSON: the desks and the open one
desk capture Work        # save the windows open now as Work
desk open Work           # switch, --keep: without closing anything
desk empty               # close every window, no desk open
desk rename Work Code
desk delete Code
qs ipc call desks open Work
```

Desks are kept in `~/.local/state/desks.json` (and in `settings-backup`).
