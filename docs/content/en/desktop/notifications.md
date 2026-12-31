---
title: "Notifications and screen capture"
description: "The notification center, do not disturb, screenshots, recording and the color picker."
weight: 20
---

| Keys               | Action                          |
| ------------------ | ------------------------------- |
| SUPER+N            | Notification center             |
| SUPER+,            | Dismiss notification            |
| SUPER+Shift+,      | Dismiss all                     |
| SUPER+Alt+,        | Bring back the last one         |
| SUPER+Ctrl+,       | Do not disturb on/off           |
| Print              | Screenshot of a region          |
| Shift+Print        | Screenshot of the screen        |
| Ctrl+Print         | Capture panel                   |
| Alt+Print          | Record a region (again: stop)   |
| Alt+Shift+Print    | Record the screen (again: stop) |
| SUPER+Print        | Color picker (copies the hex)   |

## Notification center

The bell at the right end of the bar opens it: everything that came in this session, grouped by
app, newest first, with the number of unread ones next to the bell. Click a notification to open
it (its action while it's still on screen, otherwise its app's window), the cross to dismiss it, a
group's cross for all of that app's, or Clear all. Up/Down, Enter, Delete and Shift+Delete work
too. Closing the center marks them read.

**Do not disturb** (the switch in the center, a right click on the bell, or SUPER+Ctrl+,) hides
all but critical notifications. The bell is crossed out and yellow while it's on, and the hidden
ones still land in the center.

## Screenshots

Screenshots open in satty: Enter copies, Ctrl+S saves to `Screenshots` in your Pictures folder.
For a region the screen stands still while you choose, so an open menu or a tooltip can be taken
too. Drag a box, or click a window to take all of it. Esc cancels.

In a terminal: `screenshot [region|output|window]`.

## Capture panel

The camera icon in the bar, or Ctrl+Print: screenshots of a region, the screen or the active
window, screen recording of a region or the screen, the color picker and both folders. Keys 1-6
pick the tiles.

Recordings (gpu-screen-recorder, encoded on the GPU) go to `Screencasts` in your Videos folder as
mp4. The panel's switches set the frame rate, system sound and microphone (defaults, quality and
codec: Settings → Screen capture). While recording, the icon turns into a red dot with the time:
click it to stop. A notification opens the file. In a terminal: `screenrecord [region|output|stop]`.

![Capture panel](/screenshots/capture.webp)
