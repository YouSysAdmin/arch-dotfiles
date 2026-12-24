#!/usr/bin/env bash
# Arch Linux installer for these dotfiles (see docs/content/en/getting-started/installer.md), run as root from
# the Arch ISO with the network up. It asks a few questions, shows a summary,
# and only then ERASES THE CHOSEN DISK and installs:
#   GPT with an ESP and a LUKS2 partition (opened as cryptroot) holding LVM +
#   ext4 or Btrfs subvolumes, sd-encrypt, systemd-boot with a fallback entry,
#   a user in wheel, and then the dotfiles: cloned into ~/.dotfiles, packages,
#   system files, boot splash and services installed in the chroot. What needs
#   a running session finishes at the first login (bin/first-login.sh).
#
#   curl -fsSL https://raw.githubusercontent.com/YouSysAdmin/arch-dotfiles/master/bootstrap/arch-install.sh -o arch-install.sh
#   less arch-install.sh     # read it first
#   bash arch-install.sh
#
# Every answer can be preset in the environment (DISK=/dev/nvme0n1 LAYOUT=btrfs
# ... bash arch-install.sh). The wizard then offers it as the default.
# DOTFILES=no installs the base system only.

set -euo pipefail

DISK="${DISK:-}"
LAYOUT="${LAYOUT:-btrfs}"               # btrfs (subvolumes, snapshots) or lvm (LVM + ext4)
HOST_NAME="${HOST_NAME:-archlinux}"
USERNAME="${USERNAME:-}"
TIMEZONE="${TIMEZONE:-UTC}"
LOCALE="${LOCALE:-en_US.UTF-8}"
KEYMAP="${KEYMAP:-us}"
ESP_SIZE="${ESP_SIZE:-1G}"
ROOT_SIZE="${ROOT_SIZE:-100G}"          # lvm only, Btrfs subvolumes share the space
DOTFILES="${DOTFILES:-yes}"
REPO="${REPO:-https://github.com/YouSysAdmin/arch-dotfiles}"
BRANCH="${BRANCH:-master}"

LOG=/tmp/arch-install.log

# Enough to boot and get online, plus what the dotfiles need to start (git,
# python for dotbot, zsh as the shell). The rest comes from packages/.
PACKAGES=(base linux linux-firmware networkmanager sudo vim git python zsh)

###############################################################################
# Helpers

die() {
  printf '\033[1;31merror:\033[0m %s\n' "$*" >&2
  exit 1
}

step() {
  printf '\n\033[1;34m==>\033[0m \033[1m%s\033[0m\n' "$*"
}

note() {
  printf '    %s\n' "$*"
}

# ask VAR "Question" REGEX "hint": asks until the answer matches REGEX,
# offering the variable's current value (editable) as the default.
ask() {
  local var=$1 question=$2 regex=$3 hint=${4:-} value
  while true; do
    read -r -e -p "$question: " -i "${!var}" value
    # Empty keeps the suggestion (also when stdin isn't a terminal, where
    # read ignores -i).
    [[ -z $value ]] && value=${!var}
    if [[ $value =~ $regex ]]; then
      printf -v "$var" '%s' "$value"
      return
    fi
    echo "  ${hint:-Not a valid answer.}" >&2
  done
}

# ask_check VAR "Question" check_function "hint": like ask, validated by a function.
ask_check() {
  local var=$1 question=$2 check=$3 hint=${4:-} value
  while true; do
    read -r -e -p "$question: " -i "${!var}" value
    [[ -z $value ]] && value=${!var}
    if [[ -n $value ]] && "$check" "$value"; then
      printf -v "$var" '%s' "$value"
      return
    fi
    echo "  ${hint:-Not a valid answer.}" >&2
  done
}

# Prompts go to stderr so the value is the only thing on stdout. Never logged.
ask_secret() {
  local a b
  while true; do
    read -rsp "$1: " a
    echo >&2
    read -rsp "$1 (again): " b
    echo >&2
    [[ -n $a && $a == "$b" ]] && break
    echo "  Empty or does not match, try again." >&2
  done
  printf '%s' "$a"
}

valid_timezone() { [[ $1 != *..* && -f /usr/share/zoneinfo/$1 ]]; }
valid_locale() { grep -qx "$1 UTF-8" /usr/share/i18n/SUPPORTED 2>/dev/null; }
valid_keymap() { grep -qx -- "$1" < <(localectl list-keymaps 2>/dev/null); }

###############################################################################
# Checks

preflight() {
  [[ $EUID -eq 0 ]] || die "run as root (from the Arch ISO)"
  [[ -d /sys/firmware/efi/efivars ]] || die "not booted in UEFI mode"
  [[ -d /run/archiso ]] || echo "Warning: this doesn't look like the Arch ISO." >&2
  curl -fsI --max-time 10 https://archlinux.org >/dev/null \
    || die "no network. Wi-Fi: iwctl station wlan0 connect <network>"
  timedatectl set-ntp true >/dev/null 2>&1 || true
}

# Whole writable disks, without the one the ISO booted from and without zram
# (swap in memory, which lsblk also calls a disk).
list_disks() {
  local boot
  boot=$(lsblk -no PKNAME "$(findmnt -no SOURCE /run/archiso/bootmnt 2>/dev/null)" 2>/dev/null || true)
  lsblk -dnpo NAME,TYPE,RO | awk '$2 == "disk" && $3 == 0 { print $1 }' | while read -r d; do
    [[ $d == /dev/zram* ]] && continue
    [[ -n $boot && $d == /dev/$boot ]] && continue
    echo "$d"
  done
}

###############################################################################
# Questions

wizard() {
  echo
  echo "Arch Linux + dotfiles installer. Nothing is changed until you confirm."
  echo "Edit the suggested answers or press Enter to keep them."

  step "Disk"
  local disks=() d i=1
  mapfile -t disks < <(list_disks)
  ((${#disks[@]})) || die "no disks found"
  for d in "${disks[@]}"; do
    printf '  %d) %s\n' "$i" "$(lsblk -dno NAME,SIZE,MODEL "$d" | sed 's/  */ /g')"
    i=$((i + 1))
  done
  local pick=""
  if [[ -n $DISK ]]; then
    for i in "${!disks[@]}"; do [[ ${disks[$i]} == "$DISK" ]] && pick=$((i + 1)); done
  fi
  [[ -n $pick ]] || pick=1
  ask pick "Install to disk number" "^[0-9]+$" "Type a number from the list."
  ((pick >= 1 && pick <= ${#disks[@]})) || die "no disk number $pick"
  DISK=${disks[$((pick - 1))]}
  lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS "$DISK" | sed 's/^/    /'

  step "Layout"
  note "btrfs: Btrfs subvolumes sharing the space, snapshots before every update"
  note "       you can roll back to (recommended)"
  note "lvm:   LVM with ext4 root and home volumes (simple, fixed sizes, no snapshots)"
  ask LAYOUT "Layout (btrfs/lvm)" "^(lvm|btrfs)$" "Type btrfs or lvm."
  if [[ $LAYOUT == lvm ]]; then
    ask ROOT_SIZE "Root volume size (home gets the rest)" "^[0-9]+[GT]$" "Like 100G or 1T."
  fi

  step "System"
  ask HOST_NAME "Hostname" "^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$" "Letters, digits and dashes."
  ask_check TIMEZONE "Timezone (e.g. Europe/Kyiv, America/New_York)" valid_timezone "Not in /usr/share/zoneinfo."
  ask_check LOCALE "Locale" valid_locale "Not a UTF-8 locale from /usr/share/i18n/SUPPORTED."
  ask_check KEYMAP "Console keymap" valid_keymap "Not a known keymap (localectl list-keymaps)."

  step "User"
  ask USERNAME "Username" "^[a-z_][a-z0-9_-]{0,31}$" "Lowercase letters, digits, - and _, starting with a letter."

  step "Dotfiles"
  note "Cloned into ~/.dotfiles and installed (packages, configs, services)."
  ask DOTFILES "Install the dotfiles (yes/no)" "^(yes|no)$" "Type yes or no."
  if [[ $DOTFILES == yes ]]; then
    ask REPO "Repository (https)" "^https://[A-Za-z0-9._~:/@%+-]+$" "An https:// git URL."
    ask BRANCH "Branch or tag" "^[A-Za-z0-9._/-]+$" "Letters, digits, . _ / -"
  fi

  step "Passwords"
  note "The disk password is asked at every boot; the user password for sudo."
  LUKS_PASS=$(ask_secret "Disk (LUKS) password")
  USER_PASS=$(ask_secret "Password for $USERNAME")

  summary
}

summary() {
  step "Summary"
  cat <<EOF
    Disk        $DISK ($(lsblk -dno SIZE "$DISK")), ALL DATA ON IT WILL BE ERASED
    Layout      $LAYOUT$([[ $LAYOUT == lvm ]] && echo ", root $ROOT_SIZE")
    Hostname    $HOST_NAME
    Timezone    $TIMEZONE
    Locale      $LOCALE, keymap $KEYMAP
    User        $USERNAME (sudo through /etc/sudoers.d/10-$USERNAME)
    Dotfiles    $([[ $DOTFILES == yes ]] && echo "$REPO ($BRANCH)" || echo "no")
EOF
  echo
  local answer
  read -r -p "Type the disk name ($DISK) to erase it and install: " answer
  [[ $answer == "$DISK" ]] || die "aborted, nothing was changed"
}

###############################################################################
# Base system

install_base() {
  # nvme0n1 and mmcblk0 get a "p" before the partition number, sda does not.
  local part=$DISK
  [[ $DISK =~ [0-9]$ ]] && part=${DISK}p
  local esp=${part}1 luks=${part}2

  local ucode=amd-ucode
  grep -q GenuineIntel /proc/cpuinfo && ucode=intel-ucode

  local hooks root_args
  if [[ $LAYOUT == lvm ]]; then
    PACKAGES+=(lvm2)
    hooks="base systemd autodetect microcode modconf kms keyboard sd-vconsole block sd-encrypt lvm2 filesystems fsck"
    root_args="root=/dev/vg0/root"
  else
    PACKAGES+=(btrfs-progs)
    hooks="base systemd autodetect microcode modconf kms keyboard sd-vconsole block sd-encrypt filesystems"
    root_args="root=/dev/mapper/cryptroot rootflags=subvol=@"
  fi

  # Discards (TRIM) only on SSDs.
  local open_args=()
  [[ $(lsblk -dno ROTA "$DISK") == 0 ]] && open_args=(--allow-discards --persistent)

  step "Partitioning $DISK"
  wipefs -af "$DISK"
  sgdisk --zap-all "$DISK"
  sgdisk -n "1:0:+$ESP_SIZE" -t 1:ef00 -c 1:EFI \
    -n 2:0:0 -t 2:8309 -c 2:cryptroot "$DISK"
  udevadm settle
  mkfs.fat -F 32 -n EFI "$esp"

  step "Encrypting (LUKS2)"
  # The password goes through stdin, never on a command line.
  printf '%s' "$LUKS_PASS" | cryptsetup luksFormat --batch-mode --key-file - "$luks"
  printf '%s' "$LUKS_PASS" | cryptsetup open "${open_args[@]}" --key-file - "$luks" cryptroot
  local luks_uuid
  luks_uuid=$(blkid -s UUID -o value "$luks")

  if [[ $LAYOUT == lvm ]]; then
    step "LVM + ext4"
    pvcreate /dev/mapper/cryptroot
    vgcreate vg0 /dev/mapper/cryptroot
    lvcreate -L "$ROOT_SIZE" vg0 -n root
    lvcreate -l 100%FREE vg0 -n home
    # e2scrub needs 256 MiB free in the volume group for its snapshot.
    lvreduce --yes -L -256M vg0/home
    mkfs.ext4 /dev/vg0/root
    mkfs.ext4 /dev/vg0/home
    mount /dev/vg0/root /mnt
    mount --mkdir /dev/vg0/home /mnt/home
  else
    step "Btrfs"
    mkfs.btrfs -L arch /dev/mapper/cryptroot
    mount /dev/mapper/cryptroot /mnt
    local sub
    for sub in @ @home @log @pkg @snapshots; do
      btrfs subvolume create "/mnt/$sub"
    done
    umount /mnt
    local opts=noatime,compress=zstd
    mount -o "$opts,subvol=@" /dev/mapper/cryptroot /mnt
    mount --mkdir -o "$opts,subvol=@home" /dev/mapper/cryptroot /mnt/home
    mount --mkdir -o "$opts,subvol=@log" /dev/mapper/cryptroot /mnt/var/log
    mount --mkdir -o "$opts,subvol=@pkg" /dev/mapper/cryptroot /mnt/var/cache/pacman/pkg
    mount --mkdir -o "$opts,subvol=@snapshots" /dev/mapper/cryptroot /mnt/.snapshots
  fi
  mount --mkdir -o fmask=0077,dmask=0077 "$esp" /mnt/boot

  step "Installing the base system"
  # Up to three tries on a flaky connection. Downloads stay in the target's
  # cache, so a retry only fetches what is missing.
  local try
  for try in 1 2 3; do
    pacstrap -K /mnt "${PACKAGES[@]}" "$ucode" && break
    ((try < 3)) || die "pacstrap failed three times (network?)"
    note "pacstrap failed (try $try of 3), retrying in 10 s"
    sleep 10
  done
  genfstab -U /mnt >>/mnt/etc/fstab

  step "Configuring"
  ln -sf "/usr/share/zoneinfo/$TIMEZONE" /mnt/etc/localtime
  arch-chroot /mnt hwclock --systohc
  sed -i "s/^#\s*\($LOCALE UTF-8\)/\1/" /mnt/etc/locale.gen
  arch-chroot /mnt locale-gen
  echo "LANG=$LOCALE" >/mnt/etc/locale.conf
  echo "KEYMAP=$KEYMAP" >/mnt/etc/vconsole.conf
  echo "$HOST_NAME" >/mnt/etc/hostname

  # wheel: polkit's admin group on Arch. sudo goes to this user only, through
  # its own drop-in, checked by visudo before it is put in place.
  arch-chroot /mnt useradd -m -G wheel -s /usr/bin/zsh "$USERNAME"
  printf '%s:%s\n' "$USERNAME" "$USER_PASS" | arch-chroot /mnt chpasswd
  local rule="/mnt/etc/sudoers.d/10-$USERNAME"
  printf '%s ALL=(ALL:ALL) ALL\n' "$USERNAME" >"$rule.tmp"
  chmod 440 "$rule.tmp"
  arch-chroot /mnt visudo -cqf "/etc/sudoers.d/10-$USERNAME.tmp" || die "sudoers rule failed visudo's check"
  mv "$rule.tmp" "$rule"

  step "Initramfs (default and fallback)"
  sed -i "s/^HOOKS=.*/HOOKS=($hooks)/" /mnt/etc/mkinitcpio.conf
  # Recent mkinitcpio only builds the default image. The fallback entry needs one.
  cat >/mnt/etc/mkinitcpio.d/linux.preset <<'EOF'
ALL_kver="/boot/vmlinuz-linux"
PRESETS=('default' 'fallback')
default_image="/boot/initramfs-linux.img"
fallback_image="/boot/initramfs-linux-fallback.img"
fallback_options="-S autodetect"
EOF
  arch-chroot /mnt mkinitcpio -P

  step "systemd-boot"
  arch-chroot /mnt bootctl install
  cat >/mnt/boot/loader/loader.conf <<EOF
default  arch.conf
timeout  3
console-mode max
editor   no
EOF
  local options="rd.luks.name=$luks_uuid=cryptroot $root_args rw"
  cat >/mnt/boot/loader/entries/arch.conf <<EOF
title   Arch Linux
linux   /vmlinuz-linux
initrd  /initramfs-linux.img
options $options
EOF
  cat >/mnt/boot/loader/entries/arch-fallback.conf <<EOF
title   Arch Linux (fallback)
linux   /vmlinuz-linux
initrd  /initramfs-linux-fallback.img
options $options
EOF

  arch-chroot /mnt systemctl enable NetworkManager
}

###############################################################################
# Wi-Fi: networks joined in the ISO with iwctl become NetworkManager profiles,
# so the new system is online after the reboot. Files are root-only (0600).

kf_escape() {
  # GKeyFile string escapes: backslash first, then a leading space.
  local v=${1//\\/\\\\}
  [[ $v == " "* ]] && v="\\s${v:1}"
  printf '%s' "$v"
}

copy_wifi() {
  local f name ssid secret key out
  for f in /var/lib/iwd/*.psk; do
    [[ -f $f ]] || continue
    name=$(basename "$f" .psk)
    if [[ $name == =* ]]; then
      # iwd hex-encodes SSIDs that aren't plain text.
      ssid=$(printf '%b' "$(sed 's/../\\x&/g' <<<"${name#=}")")
    else
      ssid=$name
    fi
    [[ -n $ssid && ! $ssid =~ [[:cntrl:]] ]] || continue
    secret=$(sed -n 's/^Passphrase=//p' "$f" | head -n 1)
    key=psk
    [[ -n $secret ]] || secret=$(sed -n 's/^PreSharedKey=//p' "$f" | head -n 1)
    [[ -n $secret && ! $secret =~ [[:cntrl:]] ]] || continue

    out="/mnt/etc/NetworkManager/system-connections/wifi-$(cat /proc/sys/kernel/random/uuid).nmconnection"
    install -d -m 700 /mnt/etc/NetworkManager/system-connections
    (
      umask 077
      printf '%s\n' \
        "[connection]" \
        "id=$(kf_escape "$ssid")" \
        "uuid=$(cat /proc/sys/kernel/random/uuid)" \
        "type=wifi" \
        "" "[wifi]" "mode=infrastructure" "ssid=$(kf_escape "$ssid")" \
        "" "[wifi-security]" "key-mgmt=wpa-psk" "$key=$(kf_escape "$secret")" \
        "" "[ipv4]" "method=auto" "" "[ipv6]" "method=auto" >"$out"
    )
    note "Wi-Fi network copied to NetworkManager: $ssid"
  done
  secret=""
}

###############################################################################
# Dotfiles: clone as the user, system steps as root in the chroot, links as
# the user. Failing here leaves a working base system and says how to finish.

install_dotfiles() {
  local home="/home/$USERNAME" dir="/home/$USERNAME/.dotfiles"

  step "Dotfiles: cloning $REPO ($BRANCH)"
  arch-chroot /mnt runuser -u "$USERNAME" -- \
    git clone --recursive --branch "$BRANCH" -- "$REPO" "$dir"

  step "Dotfiles: packages, system files, boot splash, services"
  # Arguments, not interpolation: the paths reach bash as $1.
  arch-chroot /mnt env DOTFILES_USER="$USERNAME" bash -c \
    'cd "$1" && bin/install-packages.sh && bin/install-system.sh && bin/install-plymouth.sh && bin/install-services.sh' \
    _ "$dir"

  step "Dotfiles: links and per-machine files"
  arch-chroot /mnt runuser -u "$USERNAME" -- env HOME="$home" USER="$USERNAME" bash -c \
    'cd "$1" && ./install --only link && bin/install-local.sh && { bin/install-editor.sh || true; }' \
    _ "$dir"

  # bin/first-login.sh finishes the rest at the first login (home/zprofile).
  arch-chroot /mnt runuser -u "$USERNAME" -- \
    install -D -m 644 /dev/null "$home/.local/state/dotfiles/first-login"
}

###############################################################################

finish() {
  unset LUKS_PASS USER_PASS
  step "Unmounting"
  cp "$LOG" /mnt/var/log/arch-install.log 2>/dev/null && chmod 600 /mnt/var/log/arch-install.log
  sync
  umount -R /mnt
  # LVM's volume group sits on cryptroot and keeps it busy until deactivated.
  [[ $LAYOUT == lvm ]] && vgchange -an vg0 >/dev/null
  cryptsetup close cryptroot

  echo
  echo "Done. The log is in /var/log/arch-install.log on the new system."
  echo "Remove the USB drive and reboot. At boot: the disk password, then the desktop"
  [[ $DOTFILES == yes ]] && echo "(the first login finishes the setup once)."
  local answer
  read -r -p "Reboot now? [y/N] " answer
  [[ $answer == [yY]* ]] && reboot
  return 0
}

main() {
  preflight
  wizard

  # From here on, output also goes to the log (passwords are never printed).
  exec > >(tee -a "$LOG") 2>&1

  install_base
  copy_wifi

  if [[ $DOTFILES == yes ]]; then
    # In a subshell with set -e of its own: `if ! install_dotfiles` would turn
    # set -e off inside it, and a failed step wouldn't stop the next ones.
    local rc=0
    set +e
    (set -e; install_dotfiles)
    rc=$?
    set -e
    if ((rc != 0)); then
      echo
      echo "The dotfiles step failed (see /var/log/arch-install.log after the reboot). The base"
      echo "system works: after the reboot,"
      echo "log in as $USERNAME, get online and run:"
      echo "  git clone --recursive $REPO ~/.dotfiles && ~/.dotfiles/install"
    fi
  fi

  finish
}

# Last line on purpose: a partial download runs nothing.
main "$@"
