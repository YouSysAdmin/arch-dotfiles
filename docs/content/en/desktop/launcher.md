---
title: "Launcher"
description: "Apps, panels, system actions and links to play, from SUPER+Space."
weight: 10
---

The launcher (SUPER+Space) lists apps, most used first, and the shell's own panels. Items with a
key show it on the right.

![Launcher](/screenshots/launcher.webp)

## System actions

Update system, Lock, Suspend, Log out, Reboot, Shutdown (these three ask for a second Enter), do
not disturb, night light, [keep awake](/desktop/display/#keep-awake), the [kill switch](/security/firewall/#kill-switch), screenshots, clipboard history, keybindings and the panels.

## Windows and app actions

Typing also finds the open windows, by title or app: Enter goes to that window, on whatever
workspace it is. And what apps offer besides opening them, like Firefox's "New Private Window". Both
come after an app that matches as well, and neither shows before you type.

## Calculator

Type a calculation and the answer comes first in the list. Enter copies it.

- `2+2*3`, `sqrt(2)`, `15% of 80`, `2^10`, `sin(30 deg)`
- units: `10 cm to in`, `90 km/h to m/s`, `20 C to F`, `1 GiB to MB`. Upper or lower case doesn't
  matter, except for data: `Mb` is megabits, `MB` and `mb` megabytes
- number bases: `0xff`, `255 to hex`, `255 to bin`

The right side of the line shows how it was read: `1,5` is one and a half, `1,500` is fifteen hundred.
Currencies aren't converted, since the rates would have to come from the network. It needs
`libqalculate`, which the installer brings.

## Links and music

- **Play link** plays the URL in the clipboard with mpv (YouTube and anything else yt-dlp knows).
  **Play link as audio** plays only the sound.
- **Play music** plays your Music folder shuffled, **Stop music** quits.
- **Play: &lt;name&gt;** for each playlist, and **Add link to playlist**.

See [Media](/desktop/media/).

## Clipboard history

SUPER+Ctrl+V lists what you copied (text and images, from cliphist), newest first. Enter copies
an entry back, then paste with SUPER+V.

- **Shift+Del** deletes the chosen entry. What's on the clipboard now stays.
- **Ctrl+Shift+Del** twice, or Enter twice on "Clear clipboard history" at the end of the list,
  deletes the whole history and empties the clipboard and the primary selection too.

Settings → Clipboard (`clipboard_*` in settings.lua):

- **Entries kept**: 100 by default. Older ones go at the next copy.
- **Empty**: never, at logout (a shutdown ends the session too), or at shutdown (kept over a
  logout). A crash or power loss that skips it empties at the next login.
- **Empty after**: minutes since the last copy, 0 turns it off.

Emptying always takes the clipboard itself too, not only the history.

## Switching windows

Alt+Tab goes through the windows of every workspace, last used first. A quick press brings back the
previous window. Hold Alt and a list with a picture of each window comes up: Tab, Shift+Tab or the
arrows move through it, letting go of Alt goes to the chosen window, a click picks one, and Esc
stays where you were. Minimized windows and the scratchpad aren't in it.

## Minimized windows

SUPER+M hides the active window, and an icon with their count shows after the workspaces. Click it
for the list (click or Enter brings one back to the workspace you're on, the cross or Delete
closes it, "Restore all"), right click or SUPER+Alt+M brings the last one back. They're in the
launcher too, at the top.

## Hiding apps

Add them to `~/.config/quickshell/launcher-hidden.local`, one per line. Use the desktop entry ID
(the `.desktop` file name without `.desktop`, see `ls /usr/share/applications`) or the name shown
in the launcher. `*` matches anything and case doesn't matter. The launcher picks up changes right
away.

```
avahi-discover     # by ID
Steam              # by name
*Qt*               # anything with Qt in the ID or name
```

The repo's own list (test tools that come with Qt and uwsm) is
`config/quickshell/launcher-hidden`. To hide an app from every menu, not only this launcher, copy
its `.desktop` file to `~/.local/share/applications/` and add `NoDisplay=true` to it.
