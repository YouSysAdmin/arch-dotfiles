#!/usr/bin/env bash
# GTK theme, light or dark as the current theme says (hypr/theme.lua writes
# `mode`; Hyprland also switches these itself when it changes). These settings
# live in dconf (binary), so they are applied with gsettings instead of being
# linked as files.
#   color-scheme: read by libadwaita/GTK4 apps through
#                 xdg-desktop-portal-gtk. Changes apply live.
#   gtk-theme:    GTK3 apps: adw-gtk3-palette, libadwaita's look (adw-gtk-theme)
#                 in the theme's colors (hypr/theme.lua), plain adw-gtk3 until
#                 Hyprland has written it.
#   icon-theme:   Papirus, then misc/bin/folder-icons (folders in the theme's color,
#                 once Hyprland has written icons.conf).

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

mode=$(grep -v "^#" "${XDG_STATE_HOME:-$HOME/.local/state}/hypr-theme/mode" 2>/dev/null || echo dark)
log "GTK: $mode theme"
if [[ $mode == light ]]; then
  gsettings set org.gnome.desktop.interface color-scheme 'prefer-light'
  gtk=adw-gtk3
  gsettings set org.gnome.desktop.interface icon-theme 'Papirus'
else
  gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'
  gtk=adw-gtk3-dark
  gsettings set org.gnome.desktop.interface icon-theme 'Papirus-Dark'
fi
[[ -e ${XDG_DATA_HOME:-$HOME/.local/share}/themes/adw-gtk3-palette/gtk-3.0/gtk.css ]] && gtk=adw-gtk3-palette
gsettings set org.gnome.desktop.interface gtk-theme "$gtk"
"$DOTFILES/misc/bin/folder-icons" >/dev/null 2>&1 || true
gsettings set org.gnome.desktop.interface cursor-theme 'Adwaita'
gsettings set org.gnome.desktop.interface cursor-size 24

# Fonts from `fonts` in hypr/settings.lua (written by hypr/theme.lua, Hyprland
# also applies changes itself while it runs).
fonts="${XDG_STATE_HOME:-$HOME/.local/state}/hypr-theme/fonts.sh"
if [[ -r $fonts ]]; then
  log "GTK: fonts"
  source "$fonts"
  gsettings set org.gnome.desktop.interface font-name "$FONT_SANS $FONT_UI_SIZE"
  gsettings set org.gnome.desktop.interface document-font-name "$FONT_SANS $FONT_UI_SIZE"
  gsettings set org.gnome.desktop.interface monospace-font-name "$FONT_MONO $FONT_UI_SIZE"
  gsettings set org.gnome.desktop.interface font-antialiasing "$FONT_ANTIALIAS"
  gsettings set org.gnome.desktop.interface font-rgba-order "$FONT_RGBA"
  gsettings set org.gnome.desktop.interface font-hinting "$FONT_HINTING"
fi
