# arch-dotfiles

Arch Linux with Hyprland and a [Quickshell](https://quickshell.org) bar and panels, set up from one
repository: encrypted install, desktop, themes. Official repositories only, no AUR needed.

![Desktop: editor and terminal tiled, bar on top](docs/assets/screenshots/desktop.webp)

**Documentation: [yousysadmin.github.io/arch-dotfiles](https://yousysadmin.github.io/arch-dotfiles/)**

## Install

**From the Arch ISO** (erases the disk you pick), once online:

```sh
curl -fsSL https://raw.githubusercontent.com/YouSysAdmin/arch-dotfiles/master/bootstrap/arch-install.sh -o arch-install.sh
less arch-install.sh   # read what you are about to run as root
bash arch-install.sh
```

It asks a few questions and changes nothing until you confirm the disk. Details and the manual
way: [Getting started](https://yousysadmin.github.io/arch-dotfiles/getting-started/).

**On an existing Arch install:**

```sh
git clone --recursive https://github.com/YouSysAdmin/arch-dotfiles ~/.dotfiles
~/.dotfiles/install
```

Reboot afterwards. Run `~/.dotfiles/install` again after pulling changes.

## Keys

**SUPER+K** lists every binding. The main ones:

| Keys                 | Action                     |
| -------------------- | -------------------------- |
| SUPER+Enter          | Terminal (current folder)  |
| SUPER+Shift+Enter    | Terminal (home)            |
| SUPER+Shift+F, +Alt  | Files (home / current folder) |
| SUPER+Space          | Launcher (apps and panels) |
| SUPER+W              | Close window (or the panel) |
| SUPER+1..0, +Shift   | Go to / move to workspace  |
| SUPER+Ctrl+S         | Settings                   |
| SUPER+Ctrl+T / Space | Theme / wallpaper          |
| SUPER+Escape         | Power menu                 |

## Make it yours

- **Settings panel** (SUPER+Ctrl+S) for the everyday things.
- **Everything else:** [`config/hypr/settings.lua`](config/hypr/settings.lua), commented. Your own
  changes go in `~/.config/hypr/settings-local.lua` (not in git):

  ```lua
  return {
    theme = "gruvbox",
    monitors = { scale = { ["eDP-*"] = 1.25 } },
  }
  ```

- **Shell:** your files in `~/.config/shell/`. **Git:** `~/.config/git/config.local`.
  Your own options for apps whose config comes from the repo go in a local file next to it,
  read last: `~/.config/ghostty/config.local`, `~/.config/mako/config.local`,
  `~/.config/mpv/local.conf`, `~/.config/uwsm/env.local` (session variables),
  `~/.config/fontconfig/fonts.local.conf`.
- **Reinstalling:** `settings-backup export` before, `settings-backup import <file>` after, see
  [Updating](https://yousysadmin.github.io/arch-dotfiles/getting-started/updating/#moving-to-a-new-install).
- **Ruby, Node.js, Go, Python, Rust:** `toolchain install <name>`, see [Language toolchains](https://yousysadmin.github.io/arch-dotfiles/tools/toolchains/).

## When something goes wrong

- **No desktop:** Ctrl+Alt+F2 for a console.
- **Doesn't boot:** hold Space while booting and pick "Arch Linux (fallback)".
- **An update broke something (Btrfs):** Snapshots in the launcher, roll back to the one before it.
- **No bar:** `dotfiles shell` (restarts it).
- **Something's off:** `dotfiles check` lists failed services, config errors and the like.

## More

The [documentation](https://yousysadmin.github.io/arch-dotfiles/): the [panels](https://yousysadmin.github.io/arch-dotfiles/desktop/), [customizing](https://yousysadmin.github.io/arch-dotfiles/customizing/),
[security](https://yousysadmin.github.io/arch-dotfiles/security/) (disk encryption, firewall, DNS over HTTPS), [shell and
tools](https://yousysadmin.github.io/arch-dotfiles/tools/), [plugins](https://yousysadmin.github.io/arch-dotfiles/plugins/), [hardware](https://yousysadmin.github.io/arch-dotfiles/hardware/) and [how it works
inside](https://yousysadmin.github.io/arch-dotfiles/development/). Its source is in [`docs/`](docs/).

## License

MIT, see [LICENSE](LICENSE). Parts borrowed from other MIT projects say so where they are used.
