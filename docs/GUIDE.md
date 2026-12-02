# Using it

The everyday side: what's on screen, the commands that come with it and where your own changes go.
Installing is in [INSTALL.md](../INSTALL.md), how it works inside in
[DEVELOPMENT.md](DEVELOPMENT.md).

## Panels

Everything opens from the launcher (SUPER+Space, which also lists the panels) or a key. SUPER+K
shows every binding.

| Keys            | Panel                                                  |
| --------------- | ------------------------------------------------------ |
| SUPER+Space     | Launcher: apps (most used first), panels, "Play link"  |
| SUPER+Ctrl+S    | Settings                                               |
| SUPER+Ctrl+T    | Themes                                                 |
| SUPER+Ctrl+Space| Wallpapers                                             |
| SUPER+Ctrl+V    | Clipboard history                                      |
| SUPER+Ctrl+N    | Network (Wi-Fi, VPN, public IP)                        |
| SUPER+Ctrl+B    | Bluetooth                                              |
| SUPER+Ctrl+A    | Audio (outputs, inputs, per-app volume)                |
| SUPER+Ctrl+D    | Display (refresh rate, scale)                          |
| SUPER+Escape    | Power menu                                             |
| SUPER+Shift+Space | Hide / show the bar                                  |

Bar widgets open their panel on click. The battery and media panels are there too. **Play link**
in the launcher plays the URL in the clipboard with mpv (YouTube and anything else yt-dlp knows).
**Play link as audio** plays only the sound.

**Hiding apps from the launcher:** add them to `~/.config/quickshell/launcher-hidden.local`, one
per line. Use the desktop entry ID (the `.desktop` file name without `.desktop`, see
`ls /usr/share/applications`) or the name shown in the launcher. `*` matches anything and case
doesn't matter. The launcher picks up changes right away.

```
avahi-discover     # by ID
Steam              # by name
*Qt*               # anything with Qt in the ID or name
```

The repo's own list (test tools that come with Qt and uwsm) is `config/quickshell/launcher-hidden`.
To hide an app from every menu, not only this launcher, copy its `.desktop` file to
`~/.local/share/applications/` and add `NoDisplay=true` to it.

<p>
  <img src="screenshots/launcher.webp" alt="Launcher" width="49%">
  <img src="screenshots/keybindings.webp" alt="Keybindings (SUPER+K)" width="49%">
</p>

Panels opened from the bar drop down under their icon:

<img src="screenshots/audio.webp" alt="Audio panel" width="400">

## Notifications and screenshots

| Keys               | Action                         |
| ------------------ | ------------------------------ |
| SUPER+,            | Dismiss notification           |
| SUPER+Shift+,      | Dismiss all                    |
| SUPER+Alt+,        | Bring back the last one        |
| SUPER+Ctrl+,       | Do not disturb on/off          |
| Print              | Screenshot of a region         |
| Shift+Print        | Screenshot of the screen       |
| SUPER+Print        | Color picker (copies the hex)  |

While do not disturb is on, a crossed-out bell shows in the bar (click it to turn it off), and only
critical notifications appear.

Screenshots open in satty: Enter copies, Ctrl+S saves to `Screenshots` in your Pictures folder.

SUPER+C / V / X / A copy, paste, cut and select all the same way in terminals and other apps.

## Commands

These are in `~/.local/bin`:

| Command                   | What it does                                                  |
| ------------------------- | ------------------------------------------------------------- |
| `toolchain`               | Install / update language version managers, see below         |
| `update-system`           | `yay -Syu` when yay is installed, else `sudo pacman -Syu` (the bar's update icon runs it) |
| `wallpaper <image>`       | Set the wallpaper (the picker does the same)                  |
| `screenshot [region\|output]` | What Print does                                           |
| `terminal-here <cmd>`     | Run a terminal in the focused terminal's directory (SUPER+Enter) |
| `tui-float <cmd>`         | Run a terminal app in a floating window (`tui-float btop`)    |
| `user-dir PICTURES`       | Your Pictures, Downloads, ... folder (from `user-dirs.dirs`)  |
| `dk`                      | The default editor ([duck-editor](https://github.com/YouSysAdmin/duck-editor)) |

### Language toolchains

Ruby, Node.js, Go, Python and Rust versions are managed per user, not by pacman. `toolchain`
installs the version managers, and the shell picks them up in new terminals:

```sh
toolchain list                    # what's available and what's installed
toolchain install nodenv pyenv    # one or more
toolchain update                  # update every installed one (or name them)
```

| Name     | Language | Where it goes                                          |
| -------- | -------- | ------------------------------------------------------ |
| `rbenv`  | Ruby     | `~/.rbenv` + ruby-build (also installs build deps)     |
| `nodenv` | Node.js  | `~/.nodenv` + node-build                               |
| `goenv`  | Go       | `~/.goenv`                                             |
| `pyenv`  | Python   | Arch package (plus build deps), versions in `~/.pyenv` |
| `rustup` | Rust     | Arch package, then the stable toolchain                |

Then install a version the usual way, in a new terminal:

```sh
nodenv install 22.11.0 && nodenv global 22.11.0
pyenv install 3.12 && pyenv global 3.12
rbenv install 3.3.6 && rbenv global 3.3.6
goenv install 1.23.4 && goenv global 1.23.4
```

`cargo install` binaries (`~/.cargo/bin`) and krew plugins (`~/.krew/bin`) are on PATH when those
directories exist. With kubecolor installed, `kubectl` and `k` use it.

## Shell

zsh with history search, completion, autosuggestions and syntax highlighting. Ctrl+Z suspends the
running program, Ctrl+Z again brings it back.

Aliases and functions you get:

| Name                  | What it does                                              |
| --------------------- | --------------------------------------------------------- |
| `ls`, `lsa`, `lt`, `lta` | eza: long list, with hidden files, tree (2 levels)     |
| `cat`                 | bat without paging                                        |
| `open <file\|dir\|url>` | Open in the default app, detached (`open .`)            |
| `edit <file>`         | `$EDITOR`                                                 |
| `mkvenv`, `activate`  | Create / activate `./.venv`                               |
| `readenv [file]`      | Export the variables from `.env` into the shell           |
| `myip`                | Public IP address                                         |
| `killzombies`         | Kill the parents of zombie processes (asks first)         |
| `git-remove-merged`   | Delete local branches already merged (keeps main/master/dev) |

**Your own shell files** go in `~/.config/shell/` and load after the defaults, in name order:
`~/.config/shell/50-work.zsh` for your aliases, exports, PATH. A file with the same name as a
default (`shell/30-aliases.zsh` in the repo) replaces it, and an empty one turns it off.

SSH keys: an ssh-agent runs with the session. Add `AddKeysToAgent yes` to `~/.ssh/config` and
the key is loaded on first use.

## Git

Your name, email and anything else go in `~/.config/git/config.local` (included last, so it wins
over the defaults). Global ignores: `~/.config/git/ignore.local`, then `~/.dotfiles/install`.

Aliases: `st`, `co`, `cob`, `br`, `ci`, `cp`, `dc` (staged diff), `wd` (word diff), `lg` / `ls` /
`ll` (logs), `undo` (drop the last commit, keep the changes), `amend`, `squash N`, `wipe`
(throw away all changes, recoverable from the reflog), `cleanup` (back to the default branch,
prune, delete merged branches), `la` (list aliases).

## Settings

The settings panel (SUPER+Ctrl+S) covers the everyday things: keyboard, touchpad, gaps,
fonts, refresh rate, bar. Everything is in [`config/hypr/settings.lua`](../config/hypr/settings.lua)
with comments. Change it for your machine in `~/.config/hypr/settings-local.lua`. Saving applies
it right away, and a value set there shows as locked in the panel.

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

Lists like `bar.right` replace the default list as a whole.

![Settings panel](screenshots/settings.webp)

## Themes and wallpapers

- **Themes** (SUPER+Ctrl+T): the whole desktop changes, terminals included. To change one
  color, `colors = { accent = "#..." }` in settings-local.lua. A theme of your own is a file in
  `config/hypr/themes/` (copy one), then `~/.dotfiles/install --only link`.
- **Wallpapers** (SUPER+Ctrl+Space): images in `Pictures/Wallpapers`. Drop yours there.
- The boot screen (disk password) uses the theme's colors as they were at install. After changing
  theme, run `~/.dotfiles/bin/install-plymouth.sh` to match. Your own logo:
  `~/.config/plymouth/logo.png`.

<p>
  <img src="screenshots/themes.webp" alt="Theme picker" width="49%">
  <img src="screenshots/wallpaper.webp" alt="Wallpaper picker" width="49%">
</p>

## Default apps

Folders open in Nautilus, links and PDFs in Firefox, images in imv. To change one, use the app's
"set as default" or `xdg-mime default <app>.desktop <type>`. That goes in your
`~/.config/mimeapps.list` and wins over the defaults.

## Plugins

Optional bar widgets, enabled in settings-local.lua. **Tailscale** (status in the bar, panel with
login, exit nodes and the tailnet's machines):

```sh
sudo pacman -S tailscale && ~/.dotfiles/install
```

```lua
return {
  shell = { plugins = { { path = "tailscale" } } },
}
```

**Proton VPN** (shield in the bar: left click panel, right click connect to the fastest server or
disconnect, middle click refresh. The panel has quick connect, countries -> cities -> servers with
load, kill switch, NetShield, protocol and other Proton settings):

```sh
sudo pacman -S proton-vpn-cli
```

```lua
return {
  shell = {
    plugins = {
      { path = "proton", settings = {
        connect_on_startup = "off", -- or "fastest", "last": once per login session
        show_country = true,        -- country code next to the shield while connected
        notifications = true,
      } },
    },
  },
}
```

Sign in from the panel (it opens `protonvpn signin` in a terminal). Key bindings or scripts can use
`qs ipc call proton toggle | toggleConnection | connectFastest | connectCountry CH | disconnect |
status`.

## Updating

```sh
update-system                         # packages
cd ~/.dotfiles && git pull && ./install   # the dotfiles
```

## Snapshots (Btrfs installs)

Every pacman transaction takes a snapshot before and after. The Snapshots panel (launcher or
settings) lists them, makes new ones and rolls back: pick the snapshot from before the bad update,
roll back (asks for the password), reboot. Your home folder isn't touched, and the system as it
was before the rollback stays as a snapshot, so you can go back.

<img src="screenshots/snapshots.webp" alt="Snapshots panel" width="720">
