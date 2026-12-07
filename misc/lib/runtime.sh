# shellcheck shell=bash
# Shared helpers for the scripts in misc/bin (sourced, not executed). They are
# linked into ~/.local/bin, so a script finds this file through its own real path:
#   source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/../lib/runtime.sh"
# Nothing runs when it's sourced: only functions are defined.

_runtime_lib=$(dirname "${BASH_SOURCE[0]}")

# Print an error, prefixed with the script's name, and exit.
die() { printf '%s: %s\n' "${0##*/}" "$*" >&2; exit 1; }

# ask <question>: y/N from the terminal. True for yes.
ask() {
  local line
  read -r -p "$1 [y/N] " line </dev/tty || line=""
  [[ $line == [yY]* ]]
}

# user_dir NAME: an XDG user directory (PICTURES, DOCUMENTS, ...), see misc/bin/user-dir.
user_dir() { "$_runtime_lib/../bin/user-dir" "$1"; }

# XDG base directories, with their usual defaults.
state_dir() { printf '%s\n' "${XDG_STATE_HOME:-$HOME/.local/state}"; }
config_dir() { printf '%s\n' "${XDG_CONFIG_HOME:-$HOME/.config}"; }
# The session's runtime directory. Never /tmp: other users can write there.
runtime_dir() {
  if [[ -n ${XDG_RUNTIME_DIR:-} ]]; then
    printf '%s\n' "$XDG_RUNTIME_DIR"
  elif [[ -d /run/user/$UID ]]; then
    printf '%s\n' "/run/user/$UID"
  else
    die "no runtime directory (XDG_RUNTIME_DIR is unset and /run/user/$UID is missing)"
  fi
}

# pid_is <pid> <name>: the process runs and is that program. The kernel cuts
# its name (comm) to 15 characters.
pid_is() {
  [[ $1 =~ ^[0-9]+$ ]] || return 1
  [[ $(cat "/proc/$1/comm" 2>/dev/null) == "${2:0:15}" ]]
}

# theme_colors: BG, BG_LIGHT, FG, FG_DARK, FG_BRIGHT, ACCENT and RED (the
# names colors.sh has) as shell variables. They come from the
# default theme in the repo (hypr/settings.lua), then from colors.sh,
# which hypr/theme.lua writes for the theme in use. False when the default
# theme can't be read.
theme_colors() {
  local repo hypr id k v generated
  repo=$(realpath "$_runtime_lib/../..")
  hypr=$repo/config/hypr
  # `local default_theme = "<id>"`, or the defaults' `theme = "<id>"`.
  id=$(sed -n -e 's/^local default_theme = "\([A-Za-z0-9_-]*\)".*/\1/p' \
    -e 's/^  theme = "\([A-Za-z0-9_-]*\)".*/\1/p' "$hypr/settings.lua" 2>/dev/null | head -1)
  [[ -n $id && -r $hypr/themes/$id.lua ]] || return 1
  while read -r k v; do
    # Only these names: a theme key like `path` must not set PATH.
    case $k in bg | bg_light | fg | fg_dark | fg_bright | accent | red) printf -v "${k^^}" '%s' "$v" ;; esac
  done < <(sed -n 's/^ *\([a-z_]\+\) = "\(#[0-9a-fA-F]\{6\}\)".*/\1 \2/p' "$hypr/themes/$id.lua")
  [[ -n ${BG:-} ]] || return 1
  generated="$(state_dir)/hypr-theme/colors.sh"
  # shellcheck source=/dev/null
  [[ -r $generated ]] && source "$generated"
  return 0
}
