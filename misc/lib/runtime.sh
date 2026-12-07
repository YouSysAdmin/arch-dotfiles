# shellcheck shell=bash
# Short names for the repo's own scripts in misc/bin (sourced, not executed).
# They are linked into ~/.local/bin, so a script finds this file through its
# own real path:
#   source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/../lib/runtime.sh"
# The helpers themselves are in dotfiles.sh (df_*), which your scripts can use too.

source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/dotfiles.sh"

die() { df_die "$@"; }
ask() { df_confirm "$@"; }
user_dir() { df_user_dir "$@"; }
state_dir() { df_state_dir; }
config_dir() { df_config_dir; }
runtime_dir() { df_runtime_dir; }
theme_colors() { df_colors; }

# pid_is <pid> <name>: the process runs and is that program. The kernel cuts
# its name (comm) to 15 characters.
pid_is() {
  [[ $1 =~ ^[0-9]+$ ]] || return 1
  [[ $(cat "/proc/$1/comm" 2>/dev/null) == "${2:0:15}" ]]
}
