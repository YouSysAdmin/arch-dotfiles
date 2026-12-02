#!/usr/bin/env bash
# Dark theme for GTK apps. These settings live in dconf (binary), so they are
# applied with gsettings instead of being linked as files.
#   color-scheme: read by libadwaita/GTK4 apps (Nautilus, ...) through
#                 xdg-desktop-portal-gtk. Changes apply live.
#   gtk-theme:    GTK3 apps (needs gnome-themes-extra for Adwaita-dark).

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

log "GTK: dark theme"
gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'
gsettings set org.gnome.desktop.interface gtk-theme 'Adwaita-dark'
gsettings set org.gnome.desktop.interface icon-theme 'Adwaita'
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
