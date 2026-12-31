---
title: "Displays"
description: "Monitor arrangement, refresh rate and scale, wide colors, HDR, VRR and night light."
weight: 40
---

The display panel (SUPER+Ctrl+D, or the monitor icon) shows one monitor at a time: buttons at the
top pick which, and it opens on the one you're on. Everything chosen there is remembered per
monitor model.

![Display panel](/screenshots/display.webp)

## More than one monitor

The panel shows **Arrangement**: Extend (and where each other monitor sits: left, right, above or
below the laptop), Mirror, External only or Laptop only. It's remembered for that set of monitors,
by model, and applied again whenever you plug them in. Unplugging the external screen always turns
the laptop panel back on.

## Refresh rate, scale and VRR

Per monitor: refresh rate, scale, and where the monitor can do it, **Variable refresh rate** (Off,
Fullscreen: only for fullscreen games and video, Always). VRR for monitors not set there: `vrr`
(Settings → Display → Monitors). Some monitors offer it only on some inputs (often not over USB-C).

## Colors

Many monitors show more colors than sRGB (P3, "HDR" models). Hyprland treats every monitor as
sRGB, so on those, ordinary content looks oversaturated. For such monitors (judged by the
primaries in their EDID) the panel offers **Colors: sRGB / Wide (EDID)**: Wide maps colors to what
the monitor reports. If a monitor's EDID is wrong, colors look off: go back to sRGB. Default for
monitors not set in the panel: `color` (Settings → Display → Monitors).

### Color profiles

A monitor with a color profile uses that instead. A calibrated ICC profile for your screen goes in
`settings-local.lua`, by output or by model as `hyprctl monitors` names it:

```lua
return {
  monitors = { icc = { ["eDP-1"] = "~/.local/share/icc/my.icm" } },
}
```

Supported laptops bring their panel's factory profile (see [Hardware](/hardware/)). Settings →
Display → Color profiles turns them off.

## HDR

Monitors that support it get an **HDR** switch. In HDR the monitor's own brightness setting no
longer counts: **SDR white** (in nits) and **SDR saturation** set how everything that isn't HDR
(the desktop, most apps) looks. Hyprland's own 80 nits looks dim, so it starts at 200. Raise it if
the screen still looks darker than in SDR.

HDR content needs an app that sends it: mpv does (its config already uses `vo=gpu-next`), games
through Steam with launch options `PROTON_ENABLE_WAYLAND=1 PROTON_ENABLE_HDR=1 %command%`, or
`gamescope --hdr-enabled`. Browsers mostly don't yet. A monitor in HDR mode doesn't use its color
profile. Range and starting values: `hdr_mode`, `sdr_luminance`, `sdr_saturation` (Settings →
Display → Monitors).

## Night light

A warmer screen from 21:00 to 07:00 (`nightlight` in the settings panel or settings-local.lua:
`schedule`, `start`, `stop`, `temperature`). SUPER+Ctrl+M or the display panel switches it by hand
until the next start or stop, and "Back to schedule" undoes that. A moon next to the monitor icon
shows it's on. From a script: `qs ipc call nightlight toggle|on|off|auto`.

## Keep awake

For a presentation, a long read or a download: while it's on, the screen doesn't dim, lock or turn
off and the computer doesn't suspend when idle. Locking or suspending by hand still works. Switch it
in the launcher ("Keep awake") or the display panel. A crossed-out sleep sign next to the
monitor icon shows it's on. It stays on until you switch it off, log out or restart the shell. From a script:
`qs ipc call awake toggle|on|off`.
