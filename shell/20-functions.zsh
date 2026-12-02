# Shell functions.

# Ask y/N. Usage:  confirm && do_thing
#                  confirm "Proceed? [y/N]" && do_thing
confirm() {
  local response
  read -r "response?${1:-Are you sure? [y/N]} "
  [[ $response == [yY]([eE][sS])# ]]
}

# Kill the parents of zombie processes, after confirmation.
killzombies() {
  local pids
  pids=$(ps -A -o stat=,ppid= | awk '$1 ~ /^[zZ]/ && !seen[$2]++ { print $2 }')
  if [[ -z $pids ]]; then
    echo "No zombie processes found."
    return
  fi
  echo "Parents of zombie processes: ${pids//$'\n'/ }"
  confirm "Kill them? [y/N]" && kill ${=pids}
}

# Export variables from a .env file into the current shell.
#   readenv           # ./.env
#   readenv path/env  # another file
# Lines are KEY=VALUE. Comments and blank lines are skipped. Quotes are kept as
# part of the value.
readenv() {
  local file=${1:-.env} line key value
  [[ -f $file ]] || { echo "readenv: $file not found" >&2; return 1; }
  while IFS= read -r line || [[ -n $line ]]; do
    [[ $line == [[:space:]]#(\#*|) ]] && continue
    key=${${line%%=*}//[[:space:]]/}
    value=${line#*=}
    value=${value##[[:space:]]#}
    value=${value%%[[:space:]]#}
    export "$key=$value"
  done < "$file"
}
