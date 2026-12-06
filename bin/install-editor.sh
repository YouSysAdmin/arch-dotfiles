#!/usr/bin/env bash
# Install duck-editor (`dk`, https://github.com/YouSysAdmin/duck-editor) into
# ~/.local/bin from the latest GitHub release, checking its SHA256.
# Does nothing if dk is already installed: it updates itself with `dk update`.

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

if command -v dk >/dev/null || [[ -x $HOME/.local/bin/dk ]]; then
  log "duck-editor already installed (update with: dk update)"
  exit 0
fi

case "$(uname -m)" in
  x86_64) arch=amd64 ;;
  aarch64) arch=arm64 ;;
  *) echo "duck-editor: unsupported architecture $(uname -m)" >&2; exit 1 ;;
esac

asset="dk-linux-$arch.tar.gz"
base="https://github.com/YouSysAdmin/duck-editor/releases/latest/download"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

log "Installing duck-editor ($asset)"
curl -fsSL -o "$tmp/$asset" "$base/$asset"
curl -fsSL -o "$tmp/SHA256SUMS" "$base/SHA256SUMS"
(cd "$tmp" && grep " $asset\$" SHA256SUMS | sha256sum -c --quiet -)

mkdir -p "$tmp/x" "$HOME/.local/bin"
tar -xzf "$tmp/$asset" -C "$tmp/x"
install -m 0755 "$(find "$tmp/x" -type f -name dk | head -1)" "$HOME/.local/bin/dk"
log "Installed $HOME/.local/bin/dk"
