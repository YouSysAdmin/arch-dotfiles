# shellcheck shell=bash disable=SC2034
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

# A system battery, so a laptop (not a mouse's or a headset's: those have scope
# Device). hypr/settings.lua checks the same way.
has_battery() {
  local dir
  for dir in /sys/class/power_supply/*/; do
    [[ $(cat "$dir/type" 2>/dev/null) == Battery ]] || continue
    [[ $(cat "$dir/scope" 2>/dev/null) == Device ]] || return 0
  done
  return 1
}

# Whether / is on an encrypted (dm-crypt) device.
root_encrypted() {
  local src
  src=$(findmnt -nvo SOURCE /) # -v: without a Btrfs [/subvol] suffix
  grep -qx crypt < <(lsblk -s -no TYPE "$src" 2>/dev/null)
}

# ---- systemd-boot: kernel parameters on the default entry ----
# Only the default entry is edited: the fallback one stays a way back.

# The default entry (loader.conf's `default`) as a path. False when there is none.
default_boot_entry() {
  local conf=/boot/loader/loader.conf default entry
  [[ -r $conf ]] || sudo test -r "$conf" || return 1
  default=$(sudo awk '$1 == "default" { print $2 }' "$conf" 2>/dev/null)
  [[ -n $default ]] || return 1
  entry="/boot/loader/entries/${default%.conf}.conf"
  sudo test -f "$entry" || return 1
  echo "$entry"
}

# A string as a literal in an extended regex (sed -E, grep -E).
_ere_quote() { sed 's/[][\.*^$+?(){}|]/\\&/g' <<<"$1"; }
# The delimiter for sed's s command around a parameter: one no parameter has.
_sed_sep=$'\001'

# has_kernel_param <entry> <param>: the entry's options have this exact word.
has_kernel_param() {
  sudo grep -qE "^options .*(^| )$(_ere_quote "$2")( |$)" "$1"
}

# add_kernel_param <entry> <param>: appended to the options line, once.
add_kernel_param() {
  local p=$2
  has_kernel_param "$1" "$p" && return 0
  p=${p//\\/\\\\}; p=${p//&/\\&}
  sudo sed -i "s$_sed_sep^options .*$_sed_sep& $p$_sed_sep" "$1"
}

# remove_kernel_param <entry> <prefix>: every option starting with prefix goes,
# e.g. "rd.luks.options=fido2-device=auto" also takes ",token-timeout=1s" with it.
remove_kernel_param() {
  sudo sed -i -E "/^options /s$_sed_sep $(_ere_quote "$2")[^ ]*$_sed_sep${_sed_sep}g" "$1"
}
