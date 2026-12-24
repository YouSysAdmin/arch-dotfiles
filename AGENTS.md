# AGENTS.md

Arch Linux dotfiles: Hyprland configured in Lua, a desktop shell in Quickshell (QML), install
scripts in Bash and dotbot, system files, and a Hugo documentation site. The repo is public and
everything in it is in English.

The details live in `docs/content/en/development/`. Read the page for the area before changing it:
`_index.md` (layout, principles), `settings.md`, `quickshell.md`, `plugins.md`, `themes.md`,
`install-steps.md`, `security.md`, `snapshots.md`, `boot.md`, `gotchas.md`.

## This checkout is live

`~/.config`, `~/.local/bin` and others are symlinks into this repo. Saving a file here changes the
running desktop: Quickshell reloads edited QML, Hyprland reloads edited Lua.

- For anything larger than a small edit, work in a clone elsewhere, verify it there, then bring the
  result over in one step.
- Links are per top-level entry. A new file in `config/<tool>/`, `misc/bin/`, `shell/` or
  `config/hypr/themes/` does nothing until `./install --only link`.
- Files in `system/` and `kernel-params/` are copied, not linked. `dotfiles system` (root) installs
  them.
- Never run `udevadm trigger` for drm, and don't restart the session, suspend, or change the VPN,
  DNS, firewall or disk setup to test something. Ask.

## Where things go

| Change                                          | Place                                                                                             |
| ----------------------------------------------- | ------------------------------------------------------------------------------------------------- |
| Something a user might tune                     | `config/hypr/settings.lua`, plus `settings-schema.lua` to show it in the panel                    |
| Something true for one laptop model             | `config/hypr/hardware/`, `system/<profile>/`, `packages/<profile>.txt`, `kernel-params/<profile>` |
| A driver for a kind of GPU                      | `packages/gpu-*.txt`, `system/gpu-nvidia/` (not used next to a hardware profile)                  |
| A color or font                                 | the theme (`config/hypr/themes/`) or `fonts`. `theme.lua` generates files for other tools         |
| A menu, panel or bar widget                     | `config/quickshell/`, built from `ui/`                                                            |
| A helper program                                | `misc/bin/`, with `misc/lib/runtime.sh`                                                           |
| New state the user chose, or a per-machine file | also the list at the top of `misc/bin/settings-backup`                                            |
| A package                                       | `packages/base.txt`, official repositories only                                                   |
| A new or changed command, panel or setting      | also its page in `docs/`                                                                          |

Hardware profiles are matched by DMI name in two places that must agree: `bin/lib.sh` and
`config/hypr/hardware.lua`. DoH provider ids too: `system/base/usr/local/bin/doh` and
`50-doh.rules`. The `df_*` functions in `misc/lib/dotfiles.sh` are a public interface.

## Rules that prevent real bugs

**All code**

- Outside data (SSIDs, window titles, calendar events, file names, device names) is untrusted. Pass
  it as separate arguments after `--`, never inside a shell string. One bad item must not lose the
  rest: skip it.
- Never write empty or failed results over saved user data. Clear "unsaved" only once the write
  succeeded.
- File names have spaces, Cyrillic, `#` and `%`. What an export accepts, its import must accept.
- User folders come from `user-dir NAME`, never `~/Pictures`.

**Bash**

- With `pipefail`, `cmd | grep -q` can fail although it matched. Use `grep -q ... < <(cmd)`.
- Steps in `bin/` can be run again safely and also run as root in the installer's chroot
  (`in_chroot`, `DOTFILES_USER`).

**Lua**

- Every reload starts a fresh Lua state. State goes to a file through `lib.write` (atomic).
- `cond and a or b` breaks when `a` can be `false` or `nil`.
- `pairs()` has no stable order. Sort whatever is written to a file.

**QML**

- A new JS array as a `model` recreates every delegate: typed text, focus and `currentIndex` are
  lost. Key the updates, or keep that state outside the delegate.
- Assigning to a property breaks its binding for good. Keep a pending choice in its own property.
- `Text` shows outside data with `textFormat: Text.PlainText`.
- Use `ui/Command` rather than a bare `Process` when it is started from more than one place.
- A closed panel does no work: no timers, processes or network. Tie them to it being open, and
  prefer events (`nmcli monitor`, file watches) over polling.
- State shared by monitors belongs in a singleton, since widgets and panels exist once per screen.
- No inline `component X: ...` in a `pragma Singleton` file. It loads alone, but the whole shell fails
  with "X is not a type". Use `Component { QtObject { ... } }`.
- Destructive actions ask first and ignore key auto-repeat. A pointer that didn't move must not
  change a selection.

## Checking

```sh
shellcheck -x <script>                       # also the files in system/**/bin
luac -p config/hypr/*.lua
/usr/lib/qt6/bin/qmllint <file.qml>          # compare with the warnings from before
python3 -I -c 'import ast,sys; ast.parse(open(sys.argv[1]).read())' <script>
Hyprland --verify-config && hyprctl configerrors
qs log                                       # must end in "Configuration Loaded" after an edit
git diff --check
```

A failed QML reload keeps the old shell running, so the desktop looks fine while the new code doesn't
load at all: always read `qs log`. There is no test suite. Test logic in isolation, in a temporary directory with its own `HOME` and
XDG variables, and say what was only read, not run. `bootstrap/test-vm.sh` tests the installer.

## Style

- Match the code around it. Comments say why, not what.
- In prose (docs, comments, UI text, messages) don't join sentences with a semicolon. Split them.
- Prefer a small fix at the cause over a new layer. No dependencies without a reason.

## Git

- Never commit or push unless the user says so. Each commit and each push needs its own yes.
- One subject line, no body, no co-author line. The scope goes in square brackets:
  `fix[quickshell]: ...`, `feat[hypr]: ...`, `docs: ...`.
- No secrets, tokens, calendar links or personal data. Per-machine values go in the untracked
  `*.local` files and `settings-local.lua`.
