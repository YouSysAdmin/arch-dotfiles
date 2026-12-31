---
title: "Privacy"
description: "Shows when an app uses the microphone, the camera or the screen."
weight: 40
---

While an app listens to the microphone, uses the camera or gets your screen, an orange icon for each
shows after the clock. Click it for the apps' names. With nothing in use there's no icon. The plugin is on
by default, Settings → Plugins turns it off.

- **Microphone:** apps recording from an input. Recording the system's sound doesn't count.
- **Camera:** through PipeWire or directly. An app shows about 2 seconds after it opens the camera
  directly, since many only check which cameras there are. The [camera bubble](/desktop/media/#camera-bubble)
  shows as mpv.
- **Screen:** sharing and recording through the desktop portal: browsers, video calls, OBS.
  Screenshots and the shell's own [recording](/desktop/notifications/#capture-panel) (the red dot)
  aren't in it, nor is any program that copies the screen without the portal.

An app that should not show, like a sound effects filter that's always on the microphone: Settings →
Privacy → Ignore, one name per line, as the panel shows it. `*` matches anything.

From a script: `qs ipc call privacy toggle` opens the panel.
