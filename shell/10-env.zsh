# Environment and PATH. Loaded first so later modules see EDITOR, PAGER and PATH.
# Toolchains (rbenv, nodenv, goenv, pyenv, cargo, krew) are in 15-toolchains.zsh.

# No duplicate entries in PATH.
typeset -gU path

path=(
  $HOME/.local/bin
  /usr/local/bin
  $path
)

# Terminals here support 24-bit color.
export COLORTERM=truecolor

# duck-editor (bin/install-editor.sh), vim as a fallback.
if (( $+commands[dk] )); then
  export EDITOR=dk VISUAL=dk
else
  export EDITOR=vim VISUAL=vim
fi
export PAGER=less

# less: case-insensitive search, keep colors, don't clear the screen, quit if
# the output fits on one screen.
export LESS='-F -g -i -M -R -S -w -X -z-4'

# bat uses the terminal's own palette (the theme's, in ghostty).
export BAT_THEME=ansi

# ssh-agent from systemd (ssh-agent.socket, enabled by bin/install-services.sh).
# Add `AddKeysToAgent yes` to ~/.ssh/config to load keys on first use.
if [[ -z $SSH_AUTH_SOCK && -S $XDG_RUNTIME_DIR/ssh-agent.socket ]]; then
  export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/ssh-agent.socket"
fi

# gpg-agent starts on demand (socket-activated). pinentry needs to know the
# terminal to ask for a passphrase there (git commit -S, gpg over ssh, tty).
export GPG_TTY=$TTY
