# Ctrl+Z toggle: Ctrl+Z suspends the foreground job, Ctrl+Z again on the prompt
# brings it back (no need to type `fg`).

_ctrl_z_resume() {
  zle push-input
  BUFFER=fg
  zle accept-line
}
zle -N _ctrl_z_resume
bindkey '^Z' _ctrl_z_resume
