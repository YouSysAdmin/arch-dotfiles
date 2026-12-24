---
title: "Settings"
description: "How settings.lua merges the defaults, the hardware profile, the panel's changes and settings-local.lua."
weight: 30
---

`config/hypr/settings.lua` holds the defaults and merges, later winning:

1. the defaults in the file
2. the hardware profile (`config/hypr/hardware/<profile>.lua`, its `settings`)
3. the settings panel's changes, `~/.local/state/hypr/settings-ui.lua` (read with `dofile`, only
   fields from the schema with the right type, and the panel reloads Hyprland after writing it)
4. `~/.config/hypr/settings-local.lua`, loaded with `require` so Hyprland watches it. That only
   works for files that exist when the config loads, hence `install-local.sh`.

Lists (`{ "a", "b" }`) replace instead of merging item by item.

`config/hypr/settings-schema.lua` describes what the settings panel shows: `pages` (the sidebar,
in order) and groups, each with the `page` it lands on, a `title` and the settings.lua table (`id`)
its fields belong to, so moving a group between pages changes nothing else. Per field a type
(`bool`, `number` with min/max/step, `choice` with options, `string`, `text` (multi-line, one entry per line), `bar` for the bar layout
editor `ui/BarLayoutEditor.qml`), label and note. Values stay in settings.lua. A `bar` value is
taken from settings-ui.lua only with all three areas (plus optional `hidden` and `disabled`) and
known widget names (or `plugin:<id>`), each once;
an empty area stays empty (merge replaces a list with `{}`, and Bar.qml reads `{}` as no widgets). A schema key missing there shows as an error at the top of the panel.
`options_from = "laptop_rates"` fills the options from the built-in panel's refresh rates.

After merging, settings.lua writes `$XDG_RUNTIME_DIR/hypr-settings.json` for Quickshell (the
`shell` section, colors, themes, plugins, the settings panel's schema and values). `Settings.qml`
follows that file, so the bar picks up changes right away. `lib.json` sorts the keys, so unchanged
settings give the same text on every reload and the shell has nothing to redo.

Every config reload starts a fresh Lua state: nothing survives in globals. Runtime state lives in
files (`$XDG_RUNTIME_DIR` per session, `~/.local/state` persistent). Validate before reloading:

```sh
Hyprland --verify-config && hyprctl reload && hyprctl configerrors
```
