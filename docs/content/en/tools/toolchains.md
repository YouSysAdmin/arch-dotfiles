---
title: "Language toolchains"
description: "Ruby, Node.js, Go, Python and Rust versions, managed per user rather than by pacman."
weight: 40
---

Ruby, Node.js, Go, Python and Rust versions are managed per user, not by pacman. `toolchain`
installs the version managers, and the shell picks them up in new terminals:

```sh
toolchain list                    # what's available and what's installed
toolchain install nodenv pyenv    # one or more
toolchain update                  # update every installed one (or name them)
```

| Name     | Language | Where it goes                                          |
| -------- | -------- | ------------------------------------------------------ |
| `rbenv`  | Ruby     | `~/.rbenv` + ruby-build (also installs build deps)     |
| `nodenv` | Node.js  | `~/.nodenv` + node-build                               |
| `goenv`  | Go       | `~/.goenv`                                             |
| `pyenv`  | Python   | Arch package (plus build deps), versions in `~/.pyenv` |
| `rustup` | Rust     | Arch package, then the stable toolchain                |

Then install a version the usual way, in a new terminal:

```sh
nodenv install 22.11.0 && nodenv global 22.11.0
pyenv install 3.12 && pyenv global 3.12
rbenv install 3.3.6 && rbenv global 3.3.6
goenv install 1.23.4 && goenv global 1.23.4
```

`cargo install` binaries (`~/.cargo/bin`) and krew plugins (`~/.krew/bin`) are on PATH when those
directories exist. With kubecolor installed, `kubectl` and `k` use it.
