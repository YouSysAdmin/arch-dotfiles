---
title: "Themes and wallpapers"
description: "One theme colors the whole desktop. Your own themes, folder colors, wallpapers and the boot screen."
weight: 20
---

## Themes

SUPER+Ctrl+T. The whole desktop changes: the bar and panels, terminals, GTK apps, notifications,
the lock screen. Moving through the list previews each one. Enter or a click keeps it, closing the
picker any other way brings the old one back.

- **One color:** `colors = { accent = "#..." }` in settings-local.lua.
- **A theme of your own** is a file in `~/.config/hypr/themes/` next to the repo's (copy one, give
  it another name): the picker shows it right away, and `settings-backup` keeps it. The format is
  in [Development → Themes and colors](/development/themes/).

![Theme picker](/screenshots/themes.webp)

## GTK apps and icons

GTK apps (file dialogs, ...) follow the theme's colors (GTK4 apps after a restart), and so does
Luciole, the file manager, and Hyprland's own dialogs (what to share, the password prompt) right
away. Folder
icons (Papirus) follow the accent. Another folder color: `appearance.folder_color` (settings panel,
Appearance), e.g. `"teal"`. `folder-icons --colors` lists them, and `"blue"` is plain Papirus.

## Wallpapers

SUPER+Ctrl+Space. Images in `Pictures/Wallpapers`: drop yours there. In a terminal:
`wallpaper <image>`.

![Wallpaper picker](/screenshots/wallpaper.webp)

## Boot screen

The boot screen (disk password) uses the theme's colors as they were at install. After changing
theme, run `dotfiles boot-screen` to match. Your own logo: `~/.config/plymouth/logo.png`.
