---
title: "Shell"
description: "zsh with history search and completion, a git-aware prompt, aliases and your own files."
weight: 20
---

zsh with history search, completion, autosuggestions and syntax highlighting. Ctrl+Z suspends the
running program, Ctrl+Z again brings it back.

## Prompt

In a git repository the prompt shows the branch and its state: `!` changed files not staged yet,
`+` staged, `?` untracked files, `↑2` commits not pushed, `↓1` commits to pull (after a fetch).
In a huge repository, `PROMPT_GIT_STATUS=0` (in `~/.config/shell/` or in that shell) leaves only
the branch.

## Aliases and functions

| Name                     | What it does                                                 |
| ------------------------ | ------------------------------------------------------------ |
| `ls`, `lsa`, `lt`, `lta` | eza: long list, with hidden files, tree (2 levels)           |
| `cat`                    | bat without paging                                           |
| `open <file\|dir\|url>`  | Open in the default app, detached (`open .`)                 |
| `edit <file>`            | `$EDITOR`                                                    |
| `mkvenv`, `activate`     | Create / activate `./.venv`                                  |
| `readenv [file]`         | Export the variables from `.env` into the shell              |
| `myip`                   | Public IP address                                            |
| `killzombies`            | Kill the parents of zombie processes (asks first)            |
| `git-remove-merged`      | Delete local branches already merged (keeps main/master/dev) |

## Your own shell files

They go in `~/.config/shell/` and load after the defaults, in name order:
`~/.config/shell/50-work.zsh` for your aliases, exports, PATH. A file with the same name as a
default (`shell/30-aliases.zsh` in the repo) replaces it, and an empty one turns it off.

## Terminal

Ghostty. Ctrl+Shift+K clears the screen, and pressed again the scrollback too (Ctrl+L, from zsh,
clears only the screen). Your own options: `~/.config/ghostty/config.local`, see
[Customizing](/customizing/#your-own-files).

## SSH keys

An ssh-agent runs with the session. Add `AddKeysToAgent yes` to `~/.ssh/config` and the key is
loaded on first use.
