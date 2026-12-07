# shellcheck shell=bash
# Helpers for your own scripts: run things the way the desktop does (a floating
# terminal, an app in its own unit, a notification, a panel), and read its
# settings, theme colors and folders. Source it:
#
#   source ~/.local/lib/dotfiles.sh
#   df_float --size 60%x70% -- htop
#   df_notify "Backup done" "$(du -sh "$dest" | cut -f1)"
#
# Everything here starts with df_ (internal helpers with df__), so it doesn't
# clash with your own names. Sourcing only defines functions and sets no shell
# options. The same functions run from a terminal as commands: run-as-float.
# Documented in docs/content/en/customizing/scripting.md.

_df_lib=$(dirname "$(realpath "${BASH_SOURCE[0]}")")
_df_repo=$(realpath "$_df_lib/../..")

# df_die <message>: print it (prefixed with the script's name) and exit 1.
df_die() { printf '%s: %s\n' "${0##*/}" "$*" >&2; exit 1; }

# df_confirm <question>: y/N from the terminal. True for yes.
df_confirm() {
  local line
  read -r -p "$1 [y/N] " line </dev/tty || line=""
  [[ $line == [yY]* ]]
}

# Folders. df_user_dir NAME: an XDG user directory (PICTURES, DOCUMENTS,
# DOWNLOAD, VIDEOS, ...) from user-dirs.dirs, the English default when unset.
df_user_dir() { "$_df_repo/misc/bin/user-dir" "$1"; }
df_state_dir() { printf '%s\n' "${XDG_STATE_HOME:-$HOME/.local/state}"; }
df_config_dir() { printf '%s\n' "${XDG_CONFIG_HOME:-$HOME/.config}"; }
# The session's runtime directory. Never /tmp: other users can write there.
df_runtime_dir() {
  if [[ -n ${XDG_RUNTIME_DIR:-} ]]; then
    printf '%s\n' "$XDG_RUNTIME_DIR"
  elif [[ -d /run/user/$UID ]]; then
    printf '%s\n' "/run/user/$UID"
  else
    df_die "no runtime directory (XDG_RUNTIME_DIR is unset and /run/user/$UID is missing)"
  fi
}

# df_setting <key> [default]: a value from the settings the bar gets (the
# `shell` part of hypr/settings.lua plus terminal and editor), e.g.
# `df_setting terminal`, `df_setting bar_height`. Needs a running session.
df_setting() {
  local key=$1 default=${2:-} file value
  [[ $key =~ ^[A-Za-z0-9_]+(\.[A-Za-z0-9_]+)*$ ]] || df_die "df_setting: bad key '$key'"
  file="$(df_runtime_dir)/hypr-settings.json"
  value=$(jq -r ".shell.$key // empty | if type == \"array\" or type == \"object\" then tojson else . end" \
    "$file" 2>/dev/null) || value=""
  printf '%s\n' "${value:-$default}"
}

# df_colors: BG, BG_LIGHT, FG, FG_DARK, FG_BRIGHT, ACCENT and RED (#rrggbb) as
# shell variables, from the theme in use (the default theme before the first
# login). False when no theme can be read.
df_colors() {
  local hypr=$_df_repo/config/hypr id k v generated
  # `local default_theme = "<id>"`, or the defaults' `theme = "<id>"`.
  id=$(sed -n -e 's/^local default_theme = "\([A-Za-z0-9_-]*\)".*/\1/p' \
    -e 's/^  theme = "\([A-Za-z0-9_-]*\)".*/\1/p' "$hypr/settings.lua" 2>/dev/null | head -1)
  if [[ -n $id && -r $hypr/themes/$id.lua ]]; then
    while read -r k v; do
      # Only these names: a theme key like `path` must not set PATH.
      case $k in bg | bg_light | fg | fg_dark | fg_bright | accent | red) printf -v "${k^^}" '%s' "$v" ;; esac
    done < <(sed -n 's/^ *\([a-z_]\+\) = "\(#[0-9a-fA-F]\{6\}\)".*/\1 \2/p' "$hypr/themes/$id.lua")
  fi
  generated="$(df_state_dir)/hypr-theme/colors.sh"
  # shellcheck source=/dev/null
  [[ -r $generated ]] && source "$generated"
  [[ -n ${BG:-} ]]
}

# df_notify <title> [body]: a desktop notification from this script.
# DF_URGENCY=low|normal|critical and DF_ICON=<name> change it.
df_notify() {
  notify-send -a "${0##*/}" -u "${DF_URGENCY:-normal}" ${DF_ICON:+-i "$DF_ICON"} -- "$1" "${2:-}"
}

# df_run <command> [args...]: start an app the way the key bindings do (its own
# systemd unit through uwsm, so it outlives the script). Doesn't wait.
df_run() {
  [[ $# -gt 0 ]] || df_die "df_run: no command"
  setsid -f uwsm-app -- "$@" >/dev/null 2>&1
}

# df_panel <name> [function]: open or close a bar panel (`qs ipc show` lists
# them: network, audio, calendar, ...). The function defaults to toggle.
df_panel() {
  [[ ${1:-} =~ ^[a-z0-9_-]+$ && ${2:-toggle} =~ ^[A-Za-z0-9_]+$ ]] || df_die "df_panel: bad panel '${1:-}'"
  qs ipc call "$1" "${2:-toggle}" >/dev/null
}

# A Lua string literal (for hyprctl dispatch).
df__lua_str() {
  local s=$1
  s=${s//\\/\\\\}
  s=${s//\"/\\\"}
  s=${s//$'\n'/\\n}
  printf '"%s"' "$s"
}

# "W H": the free area (logical pixels, without reserved space such as the bar)
# of the monitor that shows workspace $1, else of the focused one.
df__free_area() {
  local ws=${1:-} mon=""
  if [[ -n $ws ]]; then
    mon=$(hyprctl workspaces -j 2>/dev/null | jq -r --arg ws "$ws" \
      'first(.[] | select((.id | tostring) == $ws or .name == $ws or "name:" + .name == $ws) | .monitor) // empty')
  fi
  hyprctl monitors -j 2>/dev/null | jq -r --arg mon "$mon" '
    (if $mon != "" then map(select(.name == $mon)) else map(select(.focused)) end) | first // empty
    | (if (.transform % 2) == 1 then [.height, .width] else [.width, .height] end) as $wh
    | [($wh[0] / .scale - .reserved[0] - .reserved[2]), ($wh[1] / .scale - .reserved[1] - .reserved[3])]
    | map(floor) | "\(.[0]) \(.[1])"'
}

# df_float [options] [--] <command> [args...]: run a command in a floating
# terminal window (apps.terminal) and wait until the window closes. Returns the
# command's exit status (129 when the window was closed before it ended).
#   --size WxH       pixels (800x500) or percent of the monitor's free area,
#                    without the bar (60%x70%)
#   --name NAME      window class TUI.float.NAME for your own window rules
#                    (default: the command's name)
#   --fullscreen     fullscreen (over the bar) instead of a size
#   --workspace WS   open it on that workspace (a number, name:NAME or
#                    special:NAME) and go there. Default: the current one
#   --silent         with --workspace: stay where you are
#   --hold           keep the window open after the command ends (Enter closes it)
#   --no-wait        return at once
# Without Hyprland (a tty) the command just runs here.
df_float() {
  local size="" name="" workspace="" silent=0 fullscreen=0 hold=0 wait=1
  while [[ $# -gt 0 ]]; do
    case $1 in
      --size | --name | --workspace)
        [[ $# -ge 2 ]] || df_die "df_float: $1 needs a value"
        printf -v "${1#--}" '%s' "$2"
        shift 2
        ;;
      --size=* | --name=* | --workspace=*)
        local opt=${1%%=*}
        printf -v "${opt#--}" '%s' "${1#*=}"
        shift
        ;;
      --silent) silent=1; shift ;;
      --fullscreen) fullscreen=1; shift ;;
      --hold) hold=1; shift ;;
      --no-wait) wait=0; shift ;;
      --) shift; break ;;
      -*) df_die "df_float: unknown option $1" ;;
      *) break ;;
    esac
  done
  [[ $# -gt 0 ]] || df_die "usage: df_float [--size WxH | --fullscreen] [--name NAME] [--workspace WS [--silent]] [--hold] [--no-wait] [--] command [args...]"
  ((fullscreen)) && [[ -n $size ]] && df_die "df_float: --fullscreen or --size, not both"
  if [[ -n $workspace ]]; then
    [[ $workspace =~ ^([1-9][0-9]{0,2}|(name|special):[A-Za-z0-9_-]+)$ ]] \
      || df_die "df_float: --workspace is a number, name:NAME or special:NAME"
  fi
  [[ -z $name ]] && name=$(basename -- "$1")
  [[ $name =~ ^[A-Za-z0-9_-]+$ ]] || name=app
  local rule_size=""
  if [[ -n $size ]]; then
    if [[ $size =~ ^([0-9]{2,5})x([0-9]{2,5})$ ]]; then
      rule_size="${BASH_REMATCH[1]} ${BASH_REMATCH[2]}"
    elif [[ $size =~ ^([0-9]{1,3})%x([0-9]{1,3})%$ ]]; then
      local w=$((10#${BASH_REMATCH[1]})) h=$((10#${BASH_REMATCH[2]}))
      ((w >= 1 && w <= 100 && h >= 1 && h <= 100)) || df_die "df_float: --size percent is 1..100"
      # Of the monitor's free area: without the bar and other reserved space.
      rule_size=$(df__free_area "$workspace" | awk -v w="$w" -v h="$h" \
        'NF == 2 { printf "%d %d", $1 * w / 100, $2 * h / 100 }')
      [[ -n $rule_size ]] || printf -v rule_size 'monitor_w*%d.%02d monitor_h*%d.%02d' \
        $((w / 100)) $((w % 100)) $((h / 100)) $((h % 100))
    else
      df_die "df_float: --size is WxH or W%xH% (800x500, 60%x70%)"
    fi
  fi

  # No Hyprland: run it here.
  if [[ -z ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
    "$@"
    return
  fi

  # In the terminal: the command, its exit status to a file when waiting, and
  # with --hold a prompt before the window closes.
  local fifo="" cmd=("$@")
  if ((wait)); then
    fifo=$(mktemp -u "$(df_runtime_dir)/df-float.XXXXXX")
    mkfifo -m 600 "$fifo" || df_die "df_float: can't create $fifo"
  fi
  if ((wait || hold)); then
    cmd=(bash -c '"${@:3}"; s=$?; [[ -n $1 ]] && echo "$s" > "$1"
      if [[ $2 == 1 ]]; then printf "\n[exit %s] Press Enter to close" "$s"; read -r _; fi' \
      bash "${fifo:+$fifo.status}" "$hold" "$@")
  fi

  # The terminal's own option for the window class, then the command.
  local term argv
  term=$(df_setting terminal ghostty)
  read -ra argv <<<"$term"
  case ${argv[0]##*/} in
    ghostty) argv+=("--class=TUI.float.$name" -e "${cmd[@]}") ;;
    kitty) argv+=(--class "TUI.float.$name" -- "${cmd[@]}") ;;
    foot) argv+=("--app-id=TUI.float.$name" -- "${cmd[@]}") ;;
    alacritty) argv+=(--class "TUI.float.$name" -e "${cmd[@]}") ;;
    wezterm) argv+=(start --class "TUI.float.$name" -- "${cmd[@]}") ;;
    *) argv+=(-e "${cmd[@]}") ;;   # floats through the rules below all the same
  esac

  # Through Hyprland, so the window gets its rules at once (floating, centered,
  # the size). Waiting: a wrapper runs the terminal and writes to a FIFO when
  # it exits (also when the window is just closed).
  local line rules
  printf -v line '%q ' "${argv[@]}"
  if ((wait)); then
    printf -v line '%q ' bash -c '"${@:2}"; s=$(cat "$1.status" 2>/dev/null) || s=129; echo "${s:-129}" > "$1"' \
      bash "$fifo" "${argv[@]}"
  fi
  rules="float = true, center = true"
  [[ -n $rule_size ]] && rules+=", size = \"$rule_size\""
  ((fullscreen)) && rules+=", fullscreen = true"
  # Validated above: digits, name: or special: and a plain name.
  if [[ -n $workspace ]]; then
    ((silent)) && rules+=", workspace = \"$workspace silent\"" || rules+=", workspace = \"$workspace\""
  fi
  if ! hyprctl dispatch "hl.dsp.exec_cmd($(df__lua_str "uwsm-app -- $line"), { $rules })" >/dev/null; then
    [[ -n $fifo ]] && rm -f "$fifo" "$fifo.status"
    df_die "df_float: hyprctl dispatch failed"
  fi
  if [[ -n $fifo ]]; then
    local status=1
    read -r status <"$fifo" || true
    rm -f "$fifo" "$fifo.status"
    return "${status:-1}"
  fi
}
