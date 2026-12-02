# arch-dotfiles

Arch Linux with Hyprland and a [Quickshell](https://quickshell.org) bar and panels, set up from one
repository: encrypted install, desktop, themes. Official repositories only, no AUR needed.

![Desktop: editor and terminal tiled, bar on top](docs/screenshots/desktop.webp)

More screenshots in [docs/GUIDE.md](docs/GUIDE.md).

## Install

**From the Arch ISO** (erases the disk you pick), once online:

```sh
curl -fsSL https://raw.githubusercontent.com/YouSysAdmin/arch-dotfiles/master/bootstrap/arch-install.sh -o arch-install.sh
less arch-install.sh   # read what you are about to run as root
bash arch-install.sh
```

It asks a few questions and changes nothing until you confirm the disk. Details and the manual
way: [INSTALL.md](INSTALL.md).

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
| SUPER+Space          | Launcher (apps and panels) |
| SUPER+W              | Close window               |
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
- **Ruby, Node.js, Go, Python, Rust:** `toolchain install <name>`, see [docs/GUIDE.md](docs/GUIDE.md#language-toolchains).

## When something goes wrong

- **No desktop:** Ctrl+Alt+F2 for a console.
- **Doesn't boot:** hold Space while booting and pick "Arch Linux (fallback)".
- **An update broke something (Btrfs):** Snapshots in the launcher, roll back to the one before it.
- **No bar:** `systemctl --user restart quickshell`.

## More

- [docs/GUIDE.md](docs/GUIDE.md) (panels, commands, language toolchains, shell, git, updating)
- [INSTALL.md](INSTALL.md) (installation)
- [docs/HARDWARE.md](docs/HARDWARE.md) (per-model extras)
- [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) (how it works inside).
