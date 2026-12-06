#!/usr/bin/env bash
# Test bootstrap/arch-install.sh in a QEMU virtual machine (UEFI, KVM).
#
#   bootstrap/test-vm.sh install <arch.iso> [btrfs|lvm]
#       New 30 GB disk, boots the ISO and runs the installer unattended with
#       preset answers (disk and user passwords: "test"). Its output goes to
#       the serial log. The VM powers off at the end.
#   bootstrap/test-vm.sh boot
#       Boots the installed disk in a window: type the disk password ("test")
#       and watch the first login.
#   bootstrap/test-vm.sh clean
#       Deletes the VM's disk and firmware variables.
#
# Needs qemu-desktop and edk2-ovmf (sudo pacman -S qemu-desktop edk2-ovmf).
# The installer comes from this checkout. The dotfiles it installs are cloned
# from REPO/BRANCH (the pushed state, by default GitHub master).
# Everything lives in ~/.cache/arch-dotfiles-vm.

set -euo pipefail

DIR="${XDG_CACHE_HOME:-$HOME/.cache}/arch-dotfiles-vm"
DISK_IMG="$DIR/disk.qcow2"
VARS="$DIR/OVMF_VARS.4m.fd"
SERIAL="$DIR/serial.log"
OVMF_CODE=/usr/share/edk2/x64/OVMF_CODE.4m.fd
OVMF_VARS=/usr/share/edk2/x64/OVMF_VARS.4m.fd
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PORT="${PORT:-8737}"

die() { echo "test-vm: $*" >&2; exit 1; }

[[ -r $OVMF_CODE ]] || die "OVMF not found: sudo pacman -S edk2-ovmf"
command -v qemu-system-x86_64 >/dev/null || die "QEMU not found: sudo pacman -S qemu-desktop"

common=(
  -enable-kvm -machine q35 -cpu host -smp 4 -m 4096
  -drive "if=pflash,format=raw,readonly=on,file=$OVMF_CODE"
  -drive "if=pflash,format=raw,file=$VARS"
  -drive "file=$DISK_IMG,if=virtio,format=qcow2"
  -nic user,model=virtio-net-pci
)

install_vm() {
  local iso=$1 layout=${2:-btrfs}
  [[ -r $iso ]] || die "no ISO: $iso"
  [[ $layout == lvm || $layout == btrfs ]] || die "layout: lvm or btrfs"

  mkdir -p "$DIR"
  rm -f "$DISK_IMG" "$SERIAL"
  qemu-img create -q -f qcow2 "$DISK_IMG" 30G
  cp "$OVMF_VARS" "$VARS"

  # The ISO's kernel and initramfs, booted directly so the kernel command
  # line can carry archiso's script= parameter.
  local boot="$DIR/iso-boot"
  rm -rf "$boot"
  mkdir -p "$boot"
  bsdtar -xf "$iso" -C "$boot" loader/entries/01-archiso-linux.conf \
    arch/boot/x86_64/vmlinuz-linux arch/boot/x86_64/initramfs-linux.img
  local options
  options=$(sed -n 's/^options *//p' "$boot/loader/entries/01-archiso-linux.conf")

  # Served to the VM only (localhost, a directory with just these files).
  local www="$DIR/www"
  rm -rf "$www"
  mkdir -p "$www"
  cp "$REPO_DIR/bootstrap/arch-install.sh" "$www/"

  # Answers in the wizard's order. Empty lines keep the preset defaults.
  local answers
  answers=(
    ""                  # disk number (DISK preset)
    ""                  # layout (LAYOUT preset)
  )
  [[ $layout == lvm ]] && answers+=("")  # root size
  answers+=(
    "" "" "" ""         # hostname, timezone, locale, keymap
    ""                  # username
    "" "" ""            # dotfiles yes, repo, branch
    test test           # disk password, again
    test test           # user password, again
    /dev/vda            # confirm the disk
    n                   # reboot now?
  )

  {
    echo '#!/usr/bin/env bash'
    echo '# Run by archiso on tty1 (script= boot parameter). Output to the serial log.'
    echo 'exec > >(tee /dev/ttyS0) 2>&1'
    echo 'until systemctl is-active --quiet pacman-init.service; do sleep 1; done'
    echo "curl -fsSL http://10.0.2.2:$PORT/arch-install.sh -o /root/arch-install.sh"
    printf 'export DISK=/dev/vda LAYOUT=%q ROOT_SIZE=12G HOST_NAME=vmtest USERNAME=tester TIMEZONE=Europe/Kyiv\n' "$layout"
    printf 'export REPO=%q BRANCH=%q\n' "${REPO:-https://github.com/YouSysAdmin/arch-dotfiles}" "${BRANCH:-master}"
    printf 'printf "%%s\\n" %s | bash /root/arch-install.sh\n' "$(printf '%q ' "${answers[@]}")"
    echo 'echo "=== INSTALLER EXIT: $?"'
    echo 'sleep 2; poweroff'
  } >"$www/run.sh"

  python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$www" >/dev/null 2>&1 &
  HTTP_PID=$!
  trap 'kill "${HTTP_PID:-}" 2>/dev/null || true' EXIT

  echo "Installing ($layout); serial log: $SERIAL"
  qemu-system-x86_64 "${common[@]}" \
    -cdrom "$iso" \
    -kernel "$boot/arch/boot/x86_64/vmlinuz-linux" \
    -initrd "$boot/arch/boot/x86_64/initramfs-linux.img" \
    -append "$options script=http://10.0.2.2:$PORT/run.sh" \
    -serial "file:$SERIAL" -display none -vga std

  grep -a "=== INSTALLER EXIT" "$SERIAL" || die "the installer didn't finish (see $SERIAL)"
}

boot_vm() {
  [[ -f $DISK_IMG ]] || die "nothing installed yet: test-vm.sh install <iso>"
  qemu-system-x86_64 "${common[@]}" \
    -device virtio-vga-gl -display gtk,gl=on \
    -device virtio-keyboard -device virtio-tablet
}

case ${1:-} in
  install) shift; install_vm "$@" ;;
  boot) boot_vm ;;
  clean) rm -rf "$DIR"; echo "removed $DIR" ;;
  *) sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
