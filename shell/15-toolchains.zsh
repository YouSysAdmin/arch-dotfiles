# Language version managers and toolchains. Each block runs only when the tool
# is installed in its usual place, so this costs nothing where they aren't.
# Install them with `toolchain install <name>` (misc/bin/toolchain).
# (After 10-env: these go in front of ~/.local/bin in PATH.)

# Ruby: rbenv (~/.rbenv)
if [[ -d $HOME/.rbenv ]]; then
  path=($HOME/.rbenv/bin $path)
  eval "$(rbenv init - --no-rehash zsh)"
fi

# Node.js: nodenv (~/.nodenv)
if [[ -d $HOME/.nodenv ]]; then
  path=($HOME/.nodenv/bin $path)
  eval "$(nodenv init - --no-rehash zsh)"
fi

# Go: goenv (~/.goenv)
if [[ -d $HOME/.goenv ]]; then
  export GOENV_ROOT=$HOME/.goenv
  path=($GOENV_ROOT/bin $path)
  eval "$(goenv init - zsh)"
fi

# Python: pyenv (the Arch package, or a clone in ~/.pyenv)
if (( $+commands[pyenv] )) || [[ -x $HOME/.pyenv/bin/pyenv ]]; then
  export PYENV_ROOT=$HOME/.pyenv
  [[ -d $PYENV_ROOT/bin ]] && path=($PYENV_ROOT/bin $path)
  eval "$(pyenv init - --no-rehash zsh)"
fi

# Rust: rustup's environment when installed by rustup-init. With the Arch
# rustup package only the binaries `cargo install` puts in ~/.cargo/bin.
if [[ -f $HOME/.cargo/env ]]; then
  source "$HOME/.cargo/env"
elif [[ -d $HOME/.cargo/bin ]]; then
  path=($HOME/.cargo/bin $path)
fi

# Kubernetes: krew plugins, and kubecolor in place of kubectl when installed.
if [[ -d $HOME/.krew ]]; then
  path=($HOME/.krew/bin $path)
fi
if (( $+commands[kubecolor] )); then
  alias kubectl=kubecolor k=kubecolor
  compdef kubecolor=kubectl 2>/dev/null
fi
(( $+commands[kubectl-ctx] )) && alias kc=kubectl-ctx
(( $+commands[kubectl-ns] )) && alias kn=kubectl-ns
