---
title: "Scripting"
description: "Your own scripts with the desktop's helpers: floating terminals, notifications, settings, theme colors."
weight: 40
---

Your scripts can do things the way the desktop does them: open a floating terminal, start an
app, send a notification, open a bar panel, read a setting or the theme's colors. Two ways:

- **Commands** in `~/.local/bin`, for a terminal, a key binding or any script.
- **Functions** in `~/.local/lib/dotfiles.sh`, for bash scripts.

## run-as-float

Runs a command in a floating terminal window (your `apps.terminal`), centered, and waits until
the window closes. It returns the command's exit status, or 129 when the window was closed first.

```sh
run-as-float btop
run-as-float --size 60%x70% -- journalctl -b -p warning
run-as-float --size 900x500 --hold -- sudo pacman -Syu
run-as-float --workspace 3 --silent -- htop
run-as-float --fullscreen dk
```

| Option           | What it does                                                                 |
|------------------|------------------------------------------------------------------------------|
| `--size WxH`     | Size in pixels (`900x500`) or in percent of the screen under the bar (`60%x70%`) |
| `--fullscreen`   | Fullscreen, over the bar, instead of a size (`--size 100%x100%` fills the screen under the bar) |
| `--name NAME`    | Window class `TUI.float.NAME` for your own window rules (default: the command's name) |
| `--workspace WS` | Open it on that workspace (`3`, `name:mail`, `special:scratch`) and go there. Default: the current one |
| `--silent`       | With `--workspace`: stay on the workspace you are on                        |
| `--hold`         | Keep the window open after the command ends, Enter closes it                 |
| `--no-wait`      | Return at once                                                               |

`--size` is usually enough. For a rule of your own, the window class lets you match one app in
`~/.config/hypr/local.lua` (Lua run after the rest of the config, so its rules win). Create the
file, then reload once (`hyprctl reload`): Hyprland only watches files that existed when it loaded.
For example:

```lua
require("hypr.lib").window({ tag = "floating-window", class = "TUI\\.float\\.btop" }, { size = "1200 800" })
```

Ghostty, kitty, foot, Alacritty and WezTerm get the class. Another terminal still floats, without
it. `tui-float` is the old name and still works.

## dotfiles.sh

Source it at the top of a bash script:

```bash
#!/usr/bin/env bash
set -euo pipefail
source ~/.local/lib/dotfiles.sh

dest="$(df_user_dir DOCUMENTS)/backup"
df_float --size 70%x60% --hold -- rsync -a --info=progress2 ~/Projects/ "$dest/"
df_notify "Backup done" "$dest"
```

| Function                      | What it does                                                          |
|-------------------------------|-----------------------------------------------------------------------|
| `df_float [options] -- cmd`   | The same as `run-as-float`                                            |
| `df_run cmd [args]`           | Start an app the way key bindings do (its own unit, outlives the script) |
| `df_notify title [body]`      | A notification. `DF_URGENCY=low\|normal\|critical` and `DF_ICON=name` change it |
| `df_panel name [function]`    | Open or close a bar panel (`network`, `audio`, `calendar`, ... `qs ipc show` lists them) |
| `df_setting key [default]`    | A setting the bar gets: `terminal`, `editor`, `clock_format`, ... |
| `df_colors`                   | Sets `BG`, `BG_LIGHT`, `FG`, `FG_DARK`, `FG_BRIGHT`, `ACCENT`, `RED` from the current theme |
| `df_user_dir NAME`            | Your `PICTURES`, `DOCUMENTS`, `DOWNLOAD`, `VIDEOS`, ... folder        |
| `df_state_dir`, `df_config_dir`, `df_runtime_dir` | The XDG folders                                   |
| `df_confirm question`         | Asks y/N in the terminal, true for yes                                |
| `df_die message`              | Prints the message with the script's name and exits 1                 |

Sourcing only defines these functions. It sets no shell options and runs nothing. The names all
start with `df_`, so they don't clash with yours.
