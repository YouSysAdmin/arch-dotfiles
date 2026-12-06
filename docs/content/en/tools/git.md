---
title: "Git"
description: "Your identity, global ignores and the aliases that come with it."
weight: 30
---

Your name, email and anything else go in `~/.config/git/config.local`. It's included last, so it
wins over the defaults:

```ini
[user]
  name = Your Name
  email = you@example.org
```

Global ignores: add them to `~/.config/git/ignore.local`, then run `~/.dotfiles/install`.

## Aliases

| Alias               | What it does                                              |
| ------------------- | --------------------------------------------------------- |
| `st`, `co`, `cob`, `br`, `ci`, `cp` | status, checkout, checkout -b, branch, commit, cherry-pick |
| `dc`                | staged diff                                               |
| `wd`                | word diff                                                 |
| `lg`, `ls`, `ll`    | logs                                                      |
| `undo`              | drop the last commit, keep the changes                    |
| `amend`             | fold all changes into the last commit                      |
| `squash N`          | squash the last N commits                                 |
| `wipe`              | throw away all changes, recoverable from the reflog       |
| `cleanup`           | back to the default branch, prune, delete merged branches |
| `la`                | list aliases                                              |
