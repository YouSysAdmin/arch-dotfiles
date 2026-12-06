---
title: "Customizing"
description: "Settings, themes, and the files where your own changes go."
weight: 30
icon: sliders
---

Three layers, later winning:

1. **The defaults**, in [`config/hypr/settings.lua`](https://github.com/YouSysAdmin/arch-dotfiles/blob/master/config/hypr/settings.lua),
   with a comment on every value. The hardware profile adds its own on top.
2. **The settings panel** (SUPER+Ctrl+S) for the everyday things. See [Settings](/customizing/settings/).
3. **`~/.config/hypr/settings-local.lua`**, for everything else on this machine. It's not in git,
   so updates never touch it:

   ```lua
   return {
     theme = "gruvbox",
     monitors = { scale = { ["eDP-*"] = 1.25 } },
   }
   ```

## Your own files

Your own options for apps whose config comes from the repo go in a local file next to it, read
last so it wins. They're not in the repo, and `settings-backup` takes them along.

| What                 | File                                          | Applies                         |
| -------------------- | --------------------------------------------- | ------------------------------- |
| Desktop settings     | `~/.config/hypr/settings-local.lua`           | on save                         |
| Ghostty              | `~/.config/ghostty/config.local`              | Ctrl+Shift+,                    |
| mako (notifications) | `~/.config/mako/config.local`                 | `makoctl reload`                |
| mpv                  | `~/.config/mpv/local.conf`                    | next start                      |
| Session variables    | `~/.config/uwsm/env.local`                    | `export NAME=value`, next login |
| Fonts (fontconfig)   | `~/.config/fontconfig/fonts.local.conf`       | a `<fontconfig>` file           |
| Shell                | `~/.config/shell/*.zsh`                       | new terminals, see [Shell](/tools/shell/) |
| Git                  | `~/.config/git/config.local`, `ignore.local`  | see [Git](/tools/git/)          |
| Launcher             | `~/.config/quickshell/launcher-hidden.local`  | see [Launcher](/desktop/launcher/#hiding-apps) |
| Default apps         | `~/.config/mimeapps.list`                     | see [Default apps](/customizing/default-apps/) |
| Themes, plugins      | `~/.config/hypr/themes/`, `~/.config/quickshell/plugins/` | right away          |

Ghostty's and mako's font is the monospace font from Settings → Fonts, and their colors follow the
theme. A font only for the terminal: in Ghostty's file, `font-family = ""` first (the option adds
fallbacks), then `font-family = "Iosevka"`.
