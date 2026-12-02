# How it fits together

For working on the repo. The user side is in [README.md](../README.md) and [GUIDE.md](GUIDE.md).

## Repository layout

```
install                 entry point: syncs the dotbot submodule, runs install.conf.yaml
install.conf.yaml       dotbot config: clean, link, then the bin/install-*.sh steps
INSTALL.md              the base Arch install these dotfiles expect
bootstrap/              arch-install.sh: the installer run from the Arch ISO
dotbot/                 submodule
bin/                    setup steps (install-*.sh), first-login.sh, lib.sh helpers
config/hypr/            Hyprland (Lua): hyprland.lua requires the modules, settings.lua,
                        settings-schema.lua, theme.lua, themes/, hardware/, hyprlock, hypridle
config/quickshell/      the shell: Bar.qml, panels, widgets/, ui/ (shared pieces), plugins/
config/systemd/user/    quickshell.service
config/uwsm/            session environment (env, env-hyprland)
config/git/             git config, global ignore, commit template
config/mpv/             mpv (hardware decoding, yt-dlp at most 1080p, safe playlist handling)
config/fontconfig/      includes the font rules generated from settings.lua
config/{mako,ghostty,gtk-3.0,gtk-4.0}/
home/                   zsh files linked into ~ (zshenv, zprofile, zshrc)
shell/                  default zsh modules -> ~/.local/share/shell
misc/bin/               helper scripts -> ~/.local/bin (nmtui, screenshot, toolchain,
                        tui-float, update-system, user-dir, wallpaper)
misc/plymouth/          default boot logo
wallpapers/             default wallpapers -> <Pictures>/Wallpapers
packages/               package lists: base.txt + one per hardware or feature profile
system/                 files copied into /: base/ + one per hardware or feature profile
kernel-params/          kernel parameters: base + one per hardware profile
docs/                   this file, GUIDE.md (user guide), HARDWARE.md, screenshots/ (WebP)
```

## Install steps

`./install` wraps dotbot, so its flags work:

```sh
./install --only link         # just (re)create symlinks
./install --only link clean   # and remove dead ones
./install --except shell      # symlinks only, skip the install-*.sh steps
bin/install-system.sh         # any step on its own
```

1. **clean:** removes dead symlinks into the repo under `~`, `~/.config` (recursive),
   `~/.local/bin` and `<Pictures>/Wallpapers`. Only links that point into the repo.
2. **link:** each top-level entry of `config/<tool>/` into `~/.config/<tool>/` (`glob: true`, so
   `~/.config/<tool>` stays a real directory where tools can write state). A new top-level file
   under `config/<tool>/` therefore needs `./install --only link`. Also `home/` -> `~`,
   `shell/*` -> `~/.local/share/shell`, `misc/bin/*` -> `~/.local/bin`,
   `wallpapers/*` -> `<Pictures>/Wallpapers`.

`<Pictures>` and the other user directories come from `~/.config/user-dirs.dirs` through
`misc/bin/user-dir` (like `xdg-user-dir`, but with the English default when unset), never as a
hardcoded `~/Pictures`: `./install` exports `XDG_PICTURES_DIR` for dotbot, the wallpaper and
screenshot scripts and the wallpaper picker call `user-dir`, and `theme.lua` writes mpv's
screenshot directory.
3. **steps** (`bin/`):
   - `install-packages.sh`: `packages/base.txt` plus the detected profiles' lists. Besides the
     hardware profiles (DMI) there are feature profiles from the system's setup
     (`feature_profiles` in `bin/lib.sh`): `btrfs` when `/` is on Btrfs.
   - `install-system.sh`: sets up locales, copies `system/base` and `system/<profile>` into `/`
     (keeping each file's mode), adds `kernel-params/base` and `kernel-params/<profile>` to the
     default systemd-boot entry only, hides the boot menu (`timeout 0`), enables tty1 autologin
     when `/` is on dm-crypt and, on Btrfs, makes sure `/.snapshots` exists (mode 750).
   - `install-plymouth.sh`: writes the Plymouth theme from the current colors and logo, rebuilds
     the initramfs only when it or the mkinitcpio config changed.
   - `install-services.sh`: system services (NetworkManager, bluetooth, power-profiles-daemon,
     timesyncd, fstrim, tailscaled, snapper-cleanup on Btrfs, per-profile ones) and the user services (quickshell, hypridle,
     hyprpolkitagent, mako, cliphist, ssh-agent). `--user` does only the latter.
   - `install-editor.sh`: [duck-editor](https://github.com/YouSysAdmin/duck-editor) into
     `~/.local/bin` from its latest release, SHA256-checked.
   - `install-local.sh`: creates the per-machine files if missing (`settings-local.lua`, which must
     exist before Hyprland starts, `launcher-hidden.local`, git's `config.local` and `ignore.local`) and builds the global
     git ignore file. With tty1 autologin and no keyring yet, it creates a passwordless default
     gnome-keyring (nothing types a login password to unlock it, and the disk is encrypted anyway).
   - `install-theme.sh`: GTK settings through gsettings (dark theme, fonts).

### Running in the installer's chroot

`bootstrap/arch-install.sh` runs `install-packages`, `-system`, `-plymouth` and `-services` as
root inside `arch-chroot`, and the links as the user. So the steps must work there:

- `sudo` is a function in `bin/lib.sh` that runs the command directly as root.
- The user they set things up for is `$DOTFILES_USER` (falls back to `$SUDO_USER`, `$USER`).
- `in_chroot` guards anything that needs a running systemd, udev or user session.
- What can't run there goes to `bin/first-login.sh`, which `home/zprofile` runs once at the first
  login on tty1 while `~/.local/state/dotfiles/first-login` exists.

### Testing the installer

`bootstrap/test-vm.sh` runs it in QEMU (UEFI, KVM, needs `qemu-desktop` and `edk2-ovmf`):

```sh
bootstrap/test-vm.sh install ~/Downloads/archlinux-<date>-x86_64.iso [btrfs|lvm]   # Btrfs by default
bootstrap/test-vm.sh boot    # a window, disk and user password: test
bootstrap/test-vm.sh clean
```

`install` boots the ISO with archiso's `script=` parameter and answers the wizard from a script.
The output goes to `~/.cache/arch-dotfiles-vm/serial.log`. The installer comes from the checkout,
the dotfiles it installs from `REPO`/`BRANCH` (GitHub master by default), so push fixes to the
install steps before testing them. In the `boot` window, Ctrl+Alt+G grabs the keyboard so SUPER
shortcuts reach the VM instead of the host.

## Settings

`config/hypr/settings.lua` holds the defaults and merges, later winning:

1. the defaults in the file
2. the hardware profile (`config/hypr/hardware/<profile>.lua`, its `settings`)
3. the settings panel's changes, `~/.local/state/hypr/settings-ui.lua` (read with `dofile`, only
   fields from the schema with the right type, and the panel reloads Hyprland after writing it)
4. `~/.config/hypr/settings-local.lua`, loaded with `require` so Hyprland watches it. That only
   works for files that exist when the config loads, hence `install-local.sh`.

Lists (`{ "a", "b" }`) replace instead of merging item by item.

`config/hypr/settings-schema.lua` describes what the settings panel shows: per field a type
(`bool`, `number` with min/max/step, `choice` with options, `string`), label and note. Values stay
in settings.lua. A schema key missing there shows as an error at the top of the panel.
`options_from = "laptop_rates"` fills the options from the built-in panel's refresh rates.

After merging, settings.lua writes `$XDG_RUNTIME_DIR/hypr-settings.json` for Quickshell (the
`shell` section, colors, themes, plugins, the settings panel's schema and values). `Settings.qml`
follows that file, so the bar picks up changes right away.

Every config reload starts a fresh Lua state: nothing survives in globals. Runtime state lives in
files (`$XDG_RUNTIME_DIR` per session, `~/.local/state` persistent). Validate before reloading:

```sh
Hyprland --verify-config && hyprctl reload && hyprctl configerrors
```

## Themes and colors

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
`mpv.conf`, `imv.conf` (imv has no includes, so `~/.config/imv/config` links to it), `fonts.conf`
(fontconfig), `fonts.sh`, `colors.sh`, `mode`. When one changes, it
reloads the running tool. Never write hex colors into other configs.

## Quickshell

Everything on screen besides Hyprland, mako and hyprlock. Runs as `quickshell.service` and
restarts on crashes. Logs: `qs log`. Edited QML reloads by itself, except after `sed -i` (it
replaces the file): restart the service then.

- **Panels** open over IPC:
  `qs ipc call launcher|clipboard|keybindings|network|bluetooth|audio|battery|display|settings|asus|media|power|wallpaper|themes|snapshots toggle`.
- **Do not disturb:** `Notifications.qml` keeps mako's `do-not-disturb` mode in sync (read back
  from `makoctl mode`, rechecked every 30 s). `qs ipc call notifications toggleDnd` (SUPER+Ctrl+,)
  toggles it, and the `dnd` bar widget shows it while on.
  Which are open is in `Panels.qml`.
- **Bar layout** comes from `shell.bar` (left / center / right lists of widget names, see
  settings.lua). `Bar.qml` maps names to the files in `widgets/`.
- **Shared pieces** in `ui/`: `Picker` (searchable list), `PanelRow`, `SectionHeader`, `Toggle`,
  `Slider`, `Segmented`, `Button`.
- **Launcher:** desktop entries, most launched first (`~/.local/state/launcher-history.json`),
  plus the shell's own panels and "Play link". Hidden apps: `config/quickshell/launcher-hidden` plus the user's
  `~/.config/quickshell/launcher-hidden.local` (created by `install-local.sh`).
- **Wallpapers:** `misc/bin/wallpaper <image>` runs swaybg and keeps the choice as a symlink at
  `~/.local/state/wallpaper` (path not resolved, so the picker finds linked defaults). On first run
  it uses the image named in `wallpapers/.default` (else the first one). The picker reads `$WALLPAPER_DIR` (default
  `~/Pictures/Wallpapers`). Keep the repo's defaults few and compressed (WebP, at most 2560x1600):
  every image stays in the git history.
- **Media:** `Media.qml` picks the MPRIS player the bar and the media panel show. "Play link"
  in the launcher hands the clipboard's URL to mpv (`config/mpv/mpv.conf`: VA-API on the iGPU,
  yt-dlp at most 1080p, `load-unsafe-playlists=no`, but not `access-references=no`, which breaks
  YouTube's separate audio and video streams).
- **Tray menus** are drawn in QML (one menu opener per submenu level).
  `qs ipc call tray menu <n>` opens the n-th icon's menu.
- **External data is untrusted.** Every `Text` uses `textFormat: Text.PlainText` (SSIDs, device
  names, clipboard entries and media titles could otherwise be parsed as HTML and load images).
  Outside strings go to programs as separate arguments after `--`, never through `sh -c`, and are
  validated first. "Play link" accepts one http(s) URL without whitespace, at most 2 KB. Album art
  loads only from `file://` and `https://`.

### Plugins

A plugin is a directory with either or both of:

- `Main.qml`, created once: services, panels, IPC handlers. Gets `settings` and `pluginDir`.
- `BarWidget.qml`, created on every bar. Gets `plugin` (its Main object, or null), `settings` and
  `bar`.

`import qs` gives the shell's singletons (`Theme`, `Settings`, `Panels`, `Media`), `import qs.ui`
the shared pieces. Plugins load only when listed in `shell.plugins`:

```lua
shell = {
  plugins = {
    { path = "tailscale", settings = { refresh_seconds = 30 } },  -- config/quickshell/plugins/tailscale
    { path = "~/src/my-plugin" },
  },
},
```

A relative path is resolved against `~/.config/quickshell/plugins`. Where the bar shows plugin
widgets: `"plugins"` or `"plugin:<id>"` in `shell.bar`. A plugin that fails to load is reported in
`qs log` and doesn't take the shell down.

**tailscale** (optional: not in the package lists or the default plugins, enable it per machine): bar mark (left click panel, right click on/off, middle click refresh), panel with login,
profiles, exit node, the tailnet's machines (searchable, click copies the IPv4, right click the
DNS name). The install makes the user Tailscale's operator so the panel works without sudo. Revoke
with `sudo tailscale set --operator=`.

**proton** (optional, needs `proton-vpn-cli`):
`backend.py` is one long-running Python process on Proton's libraries
(`python-proton-vpn-api-core`): connector state feed, server list (picked the way the CLI picks:
fastest by score, Secure Core and Tor excluded unless asked), settings. `ProtonService.qml` talks
to it in NDJSON over stdin/stdout (`{"cmd": ...}` in, `{"event": "state" | "countries" |
"servers" | "error"}` out) and restarts it if it stops. The Refresh action restarts it too, which
picks up connections made with the CLI. Sign-in is `protonvpn signin` in a floating terminal, so
passwords and 2FA never pass through the shell. The session (client type `cli`) is shared through
the keyring. Files: the last connect target in `~/.local/state/quickshell-proton/last.json`, the
connect-at-login marker and connection start time in `$XDG_RUNTIME_DIR`.

## Shell

zsh without a framework. `home/zshrc` sets up history, completion, keys and the prompt, loads fzf,
zsh-autosuggestions and zsh-syntax-highlighting, then sources, in name order, `shell/*` (linked to
`~/.local/share/shell`) and `~/.config/shell/*`. A user file with a default's name replaces it, and an
empty one turns it off.

- `10-env.zsh`: PATH, editor, pager, ssh-agent socket, `GPG_TTY`.
- `15-toolchains.zsh`: rbenv, nodenv, goenv, pyenv, cargo, krew/kubecolor, each only when
  installed. `misc/bin/toolchain` installs or updates them (upstream clones with
  `git pull --ff-only`, or pacman for pyenv and rustup).
- `20-functions.zsh`, `30-aliases.zsh`, `40-ctrl-z.zsh`.

`ssh-agent` is a systemd user socket. To use gpg-agent for SSH instead, disable
`ssh-agent.socket` and set `SSH_AUTH_SOCK=$(gpgconf --list-dirs agent-ssh-socket)` in a file in
`~/.config/shell/`.

## Default apps

The dotfiles' default apps (Nautilus for folders, Firefox for links and PDFs, imv for images) are
in `system/base/etc/xdg/mimeapps.list`, installed as `/etc/xdg/mimeapps.list`: the lowest
priority. `~/.config/mimeapps.list` belongs to the user and stays out of the repo. Apps write
their associations there, and it wins over the defaults.

## Git

`config/git/config` holds the defaults and includes `~/.config/git/config.local` at its end, so
the user's values (and aliases with the same name) win. Git takes a single global ignore file, so
`~/.config/git/ignore` is generated by `bin/install-local.sh` from `ignore.default` (in the repo,
linked) and the user's `ignore.local`. Per-project ignores belong in `.git/info/exclude`.

## Boot

- `kernel-params/base` (`quiet splash ...`) and the profile's parameters go into the default
  systemd-boot entry only. The fallback entry stays untouched: its initramfs is built without
  autodetect and without Plymouth (`system/base/etc/mkinitcpio.d/linux.preset`), the way back when
  something breaks.
- **Plymouth** (`bin/install-plymouth.sh`): a script theme in the current colors with the disk
  password prompt. The theme is baked into the initramfs, so run the script again after changing
  the desktop theme or the logo. The logo is `~/.config/plymouth/logo.png`, else
  `~/.config/plymouth/logo.txt`, else `misc/plymouth/logo.txt`. All text there must be ASCII: the
  label plugin decodes with `mbrtowc()` and the initramfs has no UTF-8 locale. systemd's question
  ("Please enter passphrase...") is shown only with more than one encrypted disk.
- Don't test Plymouth on a running session: it grabs the display.

## Passwordless sudo

The settings panel's "System" section shows the machine's state, not settings.lua values.
"Passwordless sudo" reads it with `sudo -k -n true` (`-k`: a cached password doesn't count) and
switches it with `/usr/local/bin/sudo-nopasswd on|off` (`system/base`): on through `pkexec`, which
asks for the password (the panel hides meanwhile so the polkit agent gets the keyboard), off through
`sudo -n`. The script edits only the caller's own `/etc/sudoers.d/10-<user>` rule from the installer,
switching `ALL` and `NOPASSWD: ALL`, refuses a file with other rules in it, and checks the new file
with `visudo` before moving it in place.

## Snapshots (Btrfs)

On Btrfs the `btrfs` feature profile installs snapper and snap-pac (`packages/btrfs.txt`) and
`system/btrfs/`:

- `/etc/snapper/configs/root` (+ `SNAPPER_CONFIGS="root"` in `/etc/conf.d/snapper`): snapshots in
  `@snapshots` at `/.snapshots`, no hourly timeline, cleanup by count (`NUMBER_LIMIT`,
  `NUMBER_LIMIT_IMPORTANT`, no qgroups) by `snapper-cleanup.timer`. `ALLOW_GROUPS="wheel"` lets the
  panel list, create and delete through snapperd without sudo. Tune the limits there and re-run
  `bin/install-system.sh`.
- `/etc/snap-pac.ini`: pre/post pairs around every pacman transaction. Kernel, systemd,
  mkinitcpio and NVIDIA updates are marked important.
- `/usr/local/bin/snapshot-rollback <n>` (root): `snapper rollback` switches the default
  subvolume, which `rootflags=subvol=@` ignores, so this script does it by name. It takes an
  important snapshot of the current `/` (the undo), makes a writable copy of snapshot n, and, when
  the copy's kernel differs from the one on the ESP (which isn't in the snapshots), installs that
  kernel to `/boot` and runs `mkinitcpio -P` chrooted into the copy (restoring `/boot` on failure).
  Then `@` becomes `@.old` (the previous `@.old` is deleted) and the copy becomes `@`. It applies
  at the next boot, and a second rollback before that reboot is refused (subvolume ids, not names).
  It refuses when `/.snapshots` isn't its own subvolume mount, since the snapshots would then leave
  with the old root. `/home`, `/var/log` and the pacman cache are untouched.
- `SnapshotsPanel.qml` (from the launcher and the settings panel, which show it only where
  `snapshot-rollback` is installed): list, new (manual snapshots have no cleanup algorithm, so they
  stay until deleted), delete, roll back. The rollback goes through `pkexec` with the password (no
  polkit rule), so the panel closes first to let the polkit agent take the keyboard, and the result
  comes as a notification.

## Gotchas

- **Never run `udevadm trigger` for drm on a live session.** It re-probes the GPUs and froze the
  laptop, and the hard reboot truncated files being written. After a hard reboot, look for empty
  files: `find . -size 0 -not -path './.git/*'`.
- `pacman -Rns` can take dependencies other tools need (it once removed python-gobject, which
  broke powerprofilesctl). Real runtime needs belong in `packages/*.txt`.
- The repo's quickshell build can lag behind a Qt update and warn about it in `qs log`.
