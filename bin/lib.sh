# Shared helpers for bin/install-*.sh (sourced, not executed).

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m==>\033[0m %s\n' "$*" >&2; }

# The steps also run as root inside arch-chroot (bootstrap/arch-install.sh):
# there `sudo` is unnecessary, nothing is running (no systemd, udev or user
# session), and the user they set things up for comes from DOTFILES_USER.
sudo() {
  if (( EUID == 0 )); then "$@"; else command sudo "$@"; fi
}

in_chroot() {
  systemd-detect-virt --chroot --quiet 2>/dev/null
}

DOTFILES_USER="${DOTFILES_USER:-${SUDO_USER:-$USER}}"

# Hardware profiles for this machine, detected from DMI. Each profile may have
# packages/<profile>.txt and system/<profile>/.
hardware_profiles() {
  local product
  product=$(cat /sys/class/dmi/id/product_name 2>/dev/null || true)
  case "$product" in
    *G614J*) echo laptop-asus-hybrid ;; # ASUS ROG Strix G16 (2023), Intel + NVIDIA
  esac
}

# Profiles from the system's setup rather than its hardware, used the same way
# (packages/<profile>.txt, system/<profile>/): btrfs when / is on Btrfs
# (snapper snapshots).
feature_profiles() {
  if [[ $(findmnt -no FSTYPE / 2>/dev/null) == btrfs ]]; then echo btrfs; fi
}

has_profile() {
  [[ " $(hardware_profiles) $(feature_profiles) " == *" $1 "* ]]
}
