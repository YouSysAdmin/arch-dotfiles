#!/usr/bin/env bash
# Install packages from packages/base.txt plus the detected hardware and
# feature profiles (bin/lib.sh).
# Everything comes from the official repos. No AUR helper needed.

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

files=("$DOTFILES/packages/base.txt")
for profile in $(hardware_profiles) $(feature_profiles); do
  log "Profile: $profile"
  [[ -f $DOTFILES/packages/$profile.txt ]] && files+=("$DOTFILES/packages/$profile.txt")
done

if [[ -z $(hardware_profiles) ]]; then
  while read -r vendor device; do
    if [[ $vendor == 0x10de ]] && ! nvidia_open_supports "$device"; then
      warn "NVIDIA GPU $device is too old for nvidia-open: it stays on nouveau (the last driver for it is in the AUR)"
    fi
  done < <(gpu_ids)
fi

# One name per line, comments and surrounding spaces dropped.
mapfile -t pkgs < <(sed 's/#.*//' "${files[@]}" | awk 'NF { print $1 }')

# Up to three tries: on a flaky connection a download can fail, and what was
# fetched stays in the cache, so each try only gets what is missing.
log "Installing packages"
for try in 1 2 3; do
  sudo pacman -S --needed --noconfirm "${pkgs[@]}" && exit 0
  ((try < 3)) && log "pacman failed (try $try of 3), retrying in 10 s" && sleep 10
done
exit 1
