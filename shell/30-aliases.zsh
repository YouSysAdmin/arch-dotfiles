# Aliases.

# Shell / coreutils
alias '$'=''               # swallow the leading "$ " when pasting snippets
alias edit='$EDITOR'
alias mkdir='mkdir -pv'

# Python
alias python=python3
alias activate='source ./.venv/bin/activate'
alias mkvenv='python3 -m venv ./.venv && source ./.venv/bin/activate && pip install --upgrade pip'

# Git: delete local branches already merged into the current one (keeps main/master/dev).
alias git-remove-merged='git branch --merged | grep -Ev "^\*|^\s*(main|master|dev)$" | xargs -r git branch -d'

# Public IP address
alias myip='curl -s https://ifconfig.me/ip; echo'

# eza instead of ls
if (( $+commands[eza] )); then
  alias ls='eza -lh --group-directories-first --icons=auto --hyperlink=auto'
  alias lsa='ls -a'
  alias lt='eza --tree --level=2 --long --icons=auto --git'
  alias lta='lt -a'
fi

# bat instead of cat (plain output when piped)
if (( $+commands[bat] )); then
  alias cat='bat --paging=never --style=plain'
fi

# Open files, directories and links in their default app (mimeapps.list), detached
# from the terminal: `open photo.jpg`, `open .`, `open https://...`.
open() {
  (( $# )) || set -- .
  local f
  for f in "$@"; do
    xdg-open "$f" >/dev/null 2>&1 &!
  done
}

