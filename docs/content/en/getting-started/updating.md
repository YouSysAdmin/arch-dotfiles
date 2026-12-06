---
title: "Updating"
description: "Keep packages and the dotfiles current, and take your settings to a new install."
weight: 40
---

## Updating

```sh
update-system      # packages: yay -Syu when yay is installed, else sudo pacman -Syu
dotfiles update    # the dotfiles: git pull, then ./install
```

The bar shows an icon when updates are waiting, and a click runs `update-system`. "Update system"
in the launcher does the same.

`dotfiles check` lists what needs attention afterwards: failed services, config errors, `.pacnew`
files, orphan packages and `/etc` files that differ from the repo.

## Moving to a new install

`settings-backup` takes what makes the desktop yours into one archive: the settings panel's
changes, theme, wallpaper, monitor layouts and scales, the capture panel's switches, night light,
and your own files (`settings-local.lua`, `launcher-hidden.local`, the
[apps' local files](/customizing/#your-own-files), `mimeapps.list`, `~/.config/shell/*`, git's
`config.local` and `ignore.local`, `user-dirs.dirs`, the boot screen's logo), your own scripts in
`~/.local/bin` (plain files up to 1 MB), themes and plugins.

```sh
settings-backup export        # -> Documents/settings-backup-<date>.tar.gz
# reinstall, run ~/.dotfiles/install, copy the archive back, then:
settings-backup import ~/Documents/settings-backup-<date>.tar.gz
```

Import lists what it adds or replaces and asks first, keeps a copy of the files it replaces in
`~/.local/state/settings-backup/`, and reloads Hyprland and the bar. `settings-backup list` shows
what would go in.

Not included: your files themselves (Documents, Pictures, notes). Back those up as usual, and
restore Pictures before the import if your wallpaper is one of your own pictures (an image outside
the repo goes into the archive too, and is put back if it's missing).

{{< callout type="warning" title="Keep the archive private" >}}
It holds your calendar links and git identity, so it's readable by you only.
{{< /callout >}}
