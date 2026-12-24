---
title: "Settings"
description: "The settings panel, the bar layout and settings-local.lua."
weight: 10
---

## The settings panel

SUPER+Ctrl+S. The everyday things, in pages: appearance, fonts, bar, clock, display, lock screen,
keyboard, touchpad, apps, battery, firewall, system and plugins. Typing searches all of them. Up/Down or Ctrl+1..9 switch pages, and a dot marks the pages where you
changed something. Saving applies a change right away.

![Settings panel](/screenshots/settings.webp)

## The bar

**Bar → Widgets** arranges the bar: click a widget, then move it earlier or later, to the left /
center / right, hide it (off the bar, its panel and keys keep working) or disable it (off entirely:
a plugin isn't loaded at all, e.g. when the app already has its own tray icon). Plugins shown
through "plugins (others)" are listed dimmed right after it and can be moved one by one.

**Tray icons.** Some apps send only a small picture, which looks blurry on a scaled screen. Replace
it in settings-local.lua with a Nerd Font glyph (drawn in the theme's color) or an image file:

```lua
shell = { tray_icons = { ["some-app"] = "~/Pictures/some-app.svg", Slack = "" } },
```

The new icon stays the same whatever the app shows. `""` keeps the app's own icon. Slack already has
a glyph, with a yellow dot for unread messages and a red one for notifications, while
its interface is in English. The ids of the running apps:

```sh
busctl --user get-property org.kde.StatusNotifierWatcher /StatusNotifierWatcher \
  org.kde.StatusNotifierWatcher RegisteredStatusNotifierItems   # e.g. ":1.558/StatusNotifierItem"
busctl --user get-property :1.558 /StatusNotifierItem org.kde.StatusNotifierItem Id
```

## settings-local.lua

Everything is in [`config/hypr/settings.lua`](https://github.com/YouSysAdmin/arch-dotfiles/blob/master/config/hypr/settings.lua)
with comments. Change it for your machine in `~/.config/hypr/settings-local.lua`. A value set there
shows as locked in the panel.

```lua
return {
  apps = { browser = "chromium" },
  keyboard = { layouts = "us,de" },
  shell = {
    bar = { right = { "tray", "network", "volume", "battery" } },
    clock_format = "HH:mm",
  },
}
```

Tables merge key by key, but lists like `bar.right` replace the default list as a whole.

## Keyboard

- **Layouts** (`keyboard` in the settings panel or settings-local.lua): Caps Lock switches them,
  and each window remembers its own (`layout_per_window`), also across settings changes. New
  windows start with the first layout, or with one picked by window class (`hyprctl clients`
  shows it): `keyboard = { window_layouts = { ["org.telegram.desktop"] = "ua" } }`. The lock
  screen always starts with the first layout, and the one from before comes back after unlocking.
- **Main modifier:** every shortcut is written with SUPER (the Windows key, Cmd on a Mac with
  Asahi). Settings → Keyboard → Main modifier switches them all to ALT (SUPER and ALT trade
  places), e.g. in a VM or a remote session where the host takes SUPER.

## Lock screen and idle

- **Lock screen** (SUPER+Ctrl+L): `lock` in the settings panel or settings-local.lua. Background
  `screenshot` (blurred screen, the default), `wallpaper`, `color` or `image` (with
  `image = "~/Pictures/lock.png"`), plus blur, brightness and a `date` clock format:
  `lock = { background = "wallpaper", blur_passes = 0, clock_format = "%a %d %b  %H:%M" }`.
  Applies at the next lock.
- **When idle** (Settings → Lock screen, or `idle` in settings-local.lua), in minutes from the
  last input, 0 for never: dim the screen to `dim_to` % and turn the keyboard light off (2.5),
  lock (5), screens off (5.5), suspend (off by default):
  `idle = { lock = 10, screen_off = 11, suspend = 30 }`. Applies right away.
