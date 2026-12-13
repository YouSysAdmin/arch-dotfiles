---
title: "Development"
description: "How it fits together: the repository, the install steps, settings, the shell and the system parts."
weight: 60
icon: code
---

For working on the repo. Everything in it is in English, the repo is public.

## Principles

- **No hardcoding.** Anything a user might tune goes into `config/hypr/settings.lua`, usually with
  an entry in `settings-schema.lua` so the panel shows it. Machine-specific values go only in
  hardware profiles.
- **UI in one place:** Quickshell. No fuzzel, rofi or other menu tools.
- **One palette.** Colors come from the theme. Never write hex colors into other configs.
- **External data is untrusted.** Plain text in QML, argv after `--` for programs.
- **No hardcoded user directories:** `user-dir PICTURES`, not `~/Pictures`.
- **Official repositories only** in the package lists.

## Repository layout

```
install                 entry point: syncs the dotbot submodule, runs install.conf.yaml
install.conf.yaml       dotbot config: clean, link, then the bin/install-*.sh steps
bootstrap/              arch-install.sh: the installer run from the Arch ISO
dotbot/                 submodule
bin/                    setup steps (install-*.sh), first-login.sh, lib.sh helpers
config/hypr/            Hyprland (Lua): hyprland.lua requires the modules, settings.lua,
                        settings-schema.lua, theme.lua, themes/, hardware/, hyprlock, hypridle,
                        lib.lua (shared helpers: bind, xdg, read, atomic write, json, shq, ...)
config/quickshell/      the shell: Bar.qml, panels, widgets/, ui/ (shared pieces), plugins/
config/systemd/user/    quickshell.service, swayosd.service (OSD, theme.lua restarts it on a theme change),
                        cliphist.service (replaces cliphist's own: misc/bin/clipboard-history),
                        hyprsunset.service.d/ (starts neutral, Quickshell drives the night light)
config/uwsm/            session environment (env, env-hyprland)
config/git/             git config, global ignore, commit template
config/mpv/             mpv (hardware decoding, yt-dlp at most 1080p, safe playlist handling)
misc/applications/      desktop entries linked into ~/.local/share/applications (play-audio:
                        audio files play in one background mpv, driven over its IPC socket
                        $XDG_RUNTIME_DIR/play-audio.sock; defaults in system/base/etc/xdg/mimeapps.list;
                        playlists: <Music>/Playlists/*.m3u, names and links checked by play-audio.
                        dk: the editor in the launcher and Open With, run in the terminal)
config/fontconfig/      includes the font rules generated from settings.lua
config/{mako,ghostty,gtk-3.0,gtk-4.0}/
home/                   zsh files linked into ~ (zshenv, zprofile, zshrc)
shell/                  default zsh modules -> ~/.local/share/shell
misc/bin/               helper scripts -> ~/.local/bin (dotfiles, nmtui, screenshot, toolchain,
                        run-as-float, update-system, user-dir, wallpaper, settings-backup, ...)
misc/lib/dotfiles.sh    helpers for scripts, public (df_*), linked to ~/.local/lib/dotfiles.sh.
                        Its df_* names are an interface: keep them working when changing it
misc/lib/runtime.sh     short names over dotfiles.sh for misc/bin (die, ask, user_dir, XDG
                        dirs, theme_colors), plus pid_is
misc/plymouth/          default boot logo
wallpapers/             default wallpapers -> <Pictures>/Wallpapers
packages/               package lists: base.txt + one per hardware or feature profile
system/                 files copied into /: base/ + one per hardware or feature profile
kernel-params/          kernel parameters: base + one per hardware profile
docs/                   this site (Hugo): content/en/, config/, assets/screenshots/ (WebP)
```

