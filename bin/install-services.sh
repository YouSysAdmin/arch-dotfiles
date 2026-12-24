#!/usr/bin/env bash
# Enable system services and the user services started by the uwsm session.
#
#   bin/install-services.sh          both
#   bin/install-services.sh --user   only the user services (bin/first-login.sh)
#
# In arch-chroot (bootstrap/arch-install.sh) services are only enabled, not
# started, and the user services wait for the first login: there is no user
# session to talk to yet.

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

user_services() {
  # These units are WantedBy=graphical-session.target, which uwsm brings up.
  log "User services"
  # One by one: a missing unit is reported and the rest still get enabled.
  local unit
  for unit in quickshell.service swayosd.service hypridle.service hyprpolkitagent.service \
      mako.service cliphist.service hyprsunset.service; do
    systemctl --user enable "$unit" || warn "couldn't enable $unit"
  done
  systemctl --user enable --now ssh-agent.socket
  # Pick up app.slice.d/10-oomd.conf (systemd-oomd watches app.slice).
  in_chroot || systemctl --user daemon-reload
  # ~/.config/user-dirs.dirs and the directories in it (Downloads, Pictures, ...).
  xdg-user-dirs-update
}

if [[ ${1:-} == --user ]]; then
  user_services
  exit 0
fi

now=(--now)
in_chroot && now=()

log "System services"
sudo systemctl enable "${now[@]}" \
  NetworkManager.service \
  NetworkManager-dispatcher.service \
  bluetooth.service \
  power-profiles-daemon.service \
  systemd-timesyncd.service \
  fstrim.timer \
  firewall.service \
  systemd-oomd.service

# Keep systemd-boot itself updated after systemd upgrades.
if sudo bootctl is-installed >/dev/null 2>&1; then
  sudo systemctl enable systemd-boot-update.service
fi

if has_profile laptop-asus-hybrid || has_profile gpu-nvidia; then
  log "NVIDIA: preserve video memory across suspend"
  sudo systemctl enable nvidia-suspend.service nvidia-resume.service nvidia-hibernate.service
fi
if has_profile laptop-asus-hybrid; then
  log "GPU mode switching (gpu-mode.service)"
  sudo systemctl enable "${now[@]}" gpu-mode.service
fi

# Snapper: daily cleanup of old snapshots (limits in /etc/snapper/configs/root).
if has_profile btrfs; then
  log "Snapper cleanup timer"
  sudo systemctl enable "${now[@]}" snapper-cleanup.timer
fi

# Tailscale (bar plugin): the daemon, and this user as its operator so the
# panel can run `tailscale up/down/set` without sudo. Revoke with
# `sudo tailscale set --operator=`.
# (In chroot the daemon isn't running, so bin/first-login.sh sets the operator.)
if command -v tailscale >/dev/null; then
  log "Tailscale daemon, operator: $DOTFILES_USER"
  sudo systemctl enable "${now[@]}" tailscaled.service
  in_chroot || sudo tailscale set --operator="$DOTFILES_USER" || true
fi

if in_chroot; then
  log "User services: at the first login (bin/first-login.sh)"
else
  user_services
fi
