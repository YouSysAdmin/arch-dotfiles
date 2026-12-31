---
title: "Themes and colors"
description: "Theme files, and the files theme.lua generates for tools that can't read Lua."
weight: 40
---

A theme is a file in `config/hypr/themes/`:

```lua
return {
  name = "My Theme",
  mode = "dark",                    -- "light" switches GTK apps to light
  terminal_theme = "Gruvbox Dark",  -- a ghostty theme, leave it out to generate the 16 colors
  colors = {
    accent = "#rrggbb", bg = "#rrggbb", bg_dark = "#rrggbb", bg_darker = "#rrggbb", bg_light = "#rrggbb",
    selection = "#rrggbb", muted = "#rrggbb", fg = "#rrggbb", fg_dark = "#rrggbb", fg_bright = "#rrggbb",
    red = "#rrggbb", orange = "#rrggbb", yellow = "#rrggbb", green = "#rrggbb", cyan = "#rrggbb", blue = "#rrggbb", magenta = "#rrggbb",
  },
}
```

A new theme file needs `./install --only link`. The picker's choice is stored in
`~/.local/state/hypr-theme/selected` and overrides `theme` in settings. `colors` in settings goes on
top of the theme.

`config/hypr/theme.lua` turns the palette and fonts into files for tools that can't read Lua, in
`~/.local/state/hypr-theme/`: `mako.conf`, `hyprlock.conf`, `swayosd.css`, `ghostty.conf`,
`hypridle.conf` (the listeners from `settings.idle`, sourced by `config/hypr/hypridle.conf`; a
change restarts hypridle, also on the session's first load, since it may have started before the
file existed), `mpv.conf`, `imv.conf` (imv has no includes, so `~/.config/imv/config` links to it), `fonts.conf`
(fontconfig), `fonts.sh` (a change runs `misc/bin/gtk-fonts`), `colors.sh`, `mode` (a change switches GTK's color-scheme), `icons.conf` (base Papirus or Papirus-Dark, the
accent, `appearance.folder_color`; a change runs `misc/bin/folder-icons`, which builds
`~/.local/share/icons/Papirus-Accent`: an icon theme inheriting the base whose folder icons link to
one of Papirus's own colors, the closest to the accent by default, then flips GTK's icon theme away
and back so running apps redraw), `gtk3.css` (the GTK3 theme `adw-gtk3-palette`: it imports
adw-gtk3 or adw-gtk3-dark and sets libadwaita's named colors from the palette;
`~/.local/share/themes/adw-gtk3-palette/gtk-3.0/gtk.css` links to it. GTK3 reads
`~/.config/gtk-3.0/gtk.css` only at start but reloads its theme when the name changes, so a change
flips `gtk-theme` away and back), `gtk4.css` (the same colors as CSS variables for libadwaita;
`~/.config/gtk-4.0/gtk.css` links to it, read when an app starts). `hyprlock.conf` also carries `settings.lock` as
`$lock_path`, `$lock_blur`, `$lock_brightness`, `$lock_font` (`fonts.mono`), `$lock_layout` (the label, from
`keyboard.layouts`) and `$lock_clock` (`$TIME`, or a
`cmd[update:1000] date +'...'` label when `clock_format` is set; the format is limited to safe
characters, and `#` in paths is escaped as `##`). When one changes, it
reloads the running tool. Luciole watches only its own folder, so `theme.lua` writes its
`colors.toml` (its palette roles from the theme's colors) and `config.toml` (`corner_radius_scale`
from `appearance.rounding`) straight into `~/.config/luciole/`. Luciole reloads both itself, and
what you change in its Settings goes to `settings.toml`, which wins. `~/.config/hypr/hyprtoolkit.conf`
(the screen share picker and the polkit prompt) is a real file for the same reason: hyprtoolkit
doesn't notice a link's target changing. One without our header is left alone. Never write hex colors into
other configs.
