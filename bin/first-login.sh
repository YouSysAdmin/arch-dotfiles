#!/usr/bin/env bash
# One-time setup after bootstrap/arch-install.sh: the steps that need a running
# user session, which the installer's chroot doesn't have. home/zprofile runs
# this at the first login on tty1, before starting Hyprland, while the marker
# file exists. It removes the marker when done.
#
# Run it by hand any time. It only does what is safe to repeat.

set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

marker="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/first-login"

log "First login: finishing the setup"

"$DOTFILES/bin/install-services.sh" --user || log "user services failed; run bin/install-services.sh --user later"
"$DOTFILES/bin/install-theme.sh" || log "GTK settings failed; run bin/install-theme.sh later"

# The Tailscale bar plugin needs this user as the daemon's operator. That
# takes sudo, so ask, and let it be skipped.
if command -v tailscale >/dev/null && ! grep -q "\"OperatorUser\": \"$USER\"" < <(tailscale debug prefs 2>/dev/null); then
  echo
  echo "Tailscale: allow $USER to control it from the bar (sudo password; Ctrl+C skips)."
  sudo tailscale set --operator="$USER" || log "skipped; later: sudo tailscale set --operator=$USER"
fi

rm -f "$marker"
log "Done. Starting the desktop."
