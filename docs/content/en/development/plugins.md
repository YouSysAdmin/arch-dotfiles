---
title: "Writing plugins"
description: "How a Quickshell plugin is built and loaded, and how the bundled ones work."
weight: 60
---

A plugin is a directory with either or both of:

- `Main.qml`, created once: services, panels, IPC handlers. Gets `settings` and `pluginDir`.
- `BarWidget.qml`, created on every bar. Gets `plugin` (its Main object, or null), `settings` and
  `bar`.

`import qs` gives the shell's singletons (`Theme`, `Settings`, `Panels`), `import qs.ui`
the shared pieces. A plugin loads when it's turned on in Settings → Plugins, or listed in
`shell.plugins`:

```lua
shell = {
  plugins = {
    { path = "tailscale", settings = { refresh_seconds = 30 } },  -- config/quickshell/plugins/tailscale
    { path = "~/src/my-plugin" },
  },
},
```

A relative path is resolved against `~/.config/quickshell/plugins`: a real folder with one link
per repo plugin, so a user's own plugin can sit next to them (inside the shell's config, where
`import qs` works). `~/.config/hypr/themes` is linked the same way for own themes. `./install`
removes the older whole-folder links first, or dotbot would write the new links into the repo
through them. Where the bar shows plugin
widgets: `"plugins"` or `"plugin:<id>"` in `shell.bar`; `"plugin:<id>"` in `shell.bar.disabled`
turns the plugin off without removing it from the list. A plugin that fails to load is reported in
`qs log` and doesn't take the shell down.

## Settings of a plugin

A `settings.lua` next to `Main.qml` gives the plugin a page in the settings panel:

```lua
return {
  title = "My plugin",
  icon = "󰐱",
  description = "One line for the Plugins page",
  group = "vpn",  -- optional, only if the panel has PluginTabs, see Groups below
  defaults = { interval = 30, mode = "auto" },
  groups = {
    { title = "Checks", fields = {
      { key = "interval", type = "number", label = "Every", note = "seconds", min = 5, max = 120, step = 5 },
      { key = "mode", type = "choice", label = "Mode", options = {
        { value = "auto", label = "Automatic" }, { value = "manual", label = "Manual" } } },
    } },
  },
}
```

The field types are those of `settings-schema.lua`: `bool`, `number` (with `min`, `max`, `step`),
`choice` (with `options`), `string` and `text`. Every field needs a value in `defaults`. The file is
data: it runs without `require`, `os` or any other global. A mistake in it shows at the top of the
settings panel and only that field is left out.

The plugin's `settings` are the defaults, then the panel's values, then settings-local.lua's:
`["plugin:<id>"] = { ... }` at the top level, or `settings` of its `shell.plugins` entry. A value set
there shows as locked in the panel. The panel keeps them in
`settings-ui.lua` under `["plugin:<id>"]`, and which plugins are on under `plugins`. A change is
passed to the running plugin, which isn't created again, so bind to `settings` instead of reading
it once. A list in `settings` can be a Qt list, which `Array.isArray()` says no to: copy it with
`Array.from()`.

## In the launcher

`launcherItems` in `Main.qml` adds items to the app launcher. `run` is called after the launcher
closes. With `confirm` (a text), it takes a second Enter. `id` keeps the launch count when the text
changes, and `bind` (the description of a key binding) shows that key:

```qml
readonly property var launcherItems: [
  { text: "My plugin", detail: "What it opens", icon: "󰐱", keywords: "other words", run: () => root.open = true },
]
```

## A link on a settings page

`settingsLink` in `Main.qml` puts a button for the plugin's panel (its `open`) on one of the settings
panel's pages, unless the plugin says `available: false`:

```qml
readonly property var settingsLink: ({ page: "system", label: "󰁯  Snapshots" })
```

## A bar icon with a panel

`PanelIcon` (`import qs.widgets`) colors the icon while the panel is open and notes its place. Give
it `owner: root.plugin`, with `property bool open` and `property real panelX` in `Main.qml`, and set
the panel's `anchorX: root.panelX`.

## The bundled plugins

**asus** and **snapshots** (on by default, no bar icon): panels opened from the launcher. They check
at startup for asusctl and for `/usr/local/bin/snapshot-rollback`, and stay out of the launcher
without it. Snapshots is also linked from Settings → System, see [Snapshots](/development/snapshots/).

**calendar** (on by default): opened by the clock (`Plugins.instances.calendar`). Month grid built in JS (six weeks from
`week_start`), ISO week numbers from each row's Thursday, names from
`shell.clock_locale`. Beside it `listDays`: the agenda (days with events among the next
`agenda_days`) or the clicked day (`daySelected`); `detail` replaces the list with
one event.

Its events: `EventsService.qml` runs
`misc/bin/calendar-events --from --to -- <links>` (python-icalendar plus
python-recurring-ical-events for RRULE/EXDATE/time zones) and keeps `{ calendars, events }`.
Links are checked (http/https/webcal, no whitespace, at most 2048 chars) or must be absolute
paths; downloads are capped (20 MB, 20 s) and cached in `~/.cache/calendar-events/` (0700, files
0600: descriptions hold call passcodes) as the offline copy. At start it runs the
script with `--offline` first (cache only, well under a second), then the network fetch. Titles, places and descriptions are shown as plain text only (Google's HTML
descriptions are reduced to text in the script). Each event also gets `links` (https only, from
URL, CONFERENCE, X-GOOGLE-CONFERENCE, location and description, google.com/url redirects
unwrapped) and `meeting`, the first video call link among them. The panel checks a link again
before opening it (`xdg-open` through `uwsm-app`, as one argv entry).

**capture** (on by default): the panel and its bar icon. `RecorderService.qml` runs
`misc/bin/screenshot` and `misc/bin/screenrecord` once the panel is off the screen (250 ms).
screenrecord runs gpu-screen-recorder (h264 on VA-API here, aac audio, one track mixing
`default_output` and `default_input`), writes `$XDG_RUNTIME_DIR/screenrecord.json` (`{ pid, start,
file }`) while recording and removes it at the end. RecorderService.qml watches it, also while it
doesn't exist. Stopping is SIGINT to that pid (only if its comm is gpu-screen-recorder). The panel's
switches go to `~/.local/state/screenrecord.json` and win over `settings.screenrecord` (exported as
`shell.screenrecord`). That table and its settings page stay in the shell, since ALT+PRINT uses them
without the plugin.

**media** (on by default): `MediaService.qml` picks the MPRIS player the bar and the panel show: the one
picked in the panel, else the one playing, else the first.

**notes** (on by default): one `FileView` per note (`watchChanges`, so edits elsewhere
show up unless that note has unsaved typing), saved 700 ms after typing stops and on close.
The folder is the `dir` setting or `Notes` in `Settings.get("documents_dir")` (`user-dir
DOCUMENTS`, from settings.lua). The open note, Full and View are kept in
`~/.local/state/quickshell-notes.json`. The view (Ctrl+E) is rendered from the editor's text by
`NoteMarkdown.js` (plain JS, testable without Qt), and the file is only written as typed.
`render()` splits the note into segments: Markdown, fenced code (shown as plain text) and images
alone on a line (an `Image`, `sourceSize.width` = the view's width in device pixels, no
`fillMode`, so Qt never scales one up while decoding). In the Markdown it puts a backslash before
every `<` and `![` (closing a code span around them), so md4c sees no HTML and loads no image.
Task items become links to `task:<line>`, which toggle that line in the source. Links (`[text](url)`
and bare URLs) become `<a>` tags that `render()` writes itself, with the theme's color as an
inline style: the Markdown importer colors links from the application palette and ignores
`linkColor`. These tags are the only raw HTML that gets through. Links go through
`linkTarget()` and `Util.validUrl` to `xdg-open` as one argv entry. Images: png, jpg, webp, gif,
avif, local (`file://`, absolute, relative to the note's folder), `https://` only with
`remote_images`. Ctrl+V with an image (and no text) on the clipboard runs `wl-paste` into
`<note folder>/img/<date>-<time>.<ext>`, paths as `$1`.. of `sh -c`.

**privacy** (on by default): `PrivacyService.qml` reads PipeWire's link groups. A link counts while its
state is active (known only for tracked groups, hence the `PwObjectTracker`), sorted by the
`media.class` of both ends: an `Audio/Source` into a stream is the microphone, a video stream is the
camera when the source has the role `Camera`, else the screen. Programs that open `/dev/video*`
themselves come from `camera-users` (Python): inotify on the capture devices, then a look through
`/proc/*/fd`, reported after 2 seconds. It leaves PipeWire's own processes out and ends with its stdin.

**timer** (on by default through `plugins` in settings.lua): `TimerService.qml` holds the countdown or
stopwatch as timestamps (`TimerModel.js`, from github.com/ACooperDev/Timer, MIT) in
`~/.local/state/quickshell-timer.json`. It ticks only while running, every 100 ms while the panel is
open. The end fires `notify-send` and `pw-play -- <sound>` (sound-theme-freedesktop). IPC target
`timer`: `start <duration>`, `toggle`, `reset`, `stopwatch`, `panel`.

The calendar, capture, media, notes and the timer used to be part of the shell: `moved_widgets` and `moved_settings` in
settings.lua read their old bar names (`capture`, `media`, `notes`, `timer`) and settings (`shell.calendar_*`, `shell.notes_*`,
`shell.timer_*`).

**tailscale** (optional: not in the package lists or the default plugins, turn it on per machine): bar mark (left click panel, right click on/off, middle click refresh), panel with login,
profiles, exit node, the tailnet's machines (searchable, click copies the IPv4, right click the
DNS name). The install makes the user Tailscale's operator so the panel works without sudo. Revoke
with `sudo tailscale set --operator=`.

**tunnels** (optional, NetworkManager only): `tunnel-status` (Python, as the user) prints one JSON
snapshot: NetworkManager's WireGuard and VPN profiles (`nmcli -t -e yes`; WireGuard peers and
addresses per profile, a VPN's service type and `remote` from `vpn.data`; rx/tx from sysfs, for a
VPN on its `GENERAL.IP-IFACE`), WireGuard interfaces NetworkManager doesn't own
(`DEVTYPE=wireguard` in sysfs, shown read-only) and importable `.conf` / `.ovpn` files in
`import_dir`. Profiles named `ProtonVPN …` that live only in memory (under `/run`) are Proton's
and left out, with their interface. `TunnelsService.qml` runs it when
NetworkManager reports a change or a file comes to `import_dir`, and polls it only while a tunnel is
up or the panel is open. It computes rates from the byte
deltas and calls nmcli for up/down/autoconnect/delete/import (one at a time; NetworkManager's
polkit allows that for the active session, no root). The shell has no NetworkManager secret
agent: when `nmcli connection up` fails for want of secrets, the panel offers `nmcli --ask` in a
floating terminal. Handshake times need root, so a keepalive WireGuard tunnel whose rx counter
hasn't moved for `stale_seconds` counts as stalled. For OpenVPN it also reads the first `ca` /
`cert` expiry (`openssl x509 -enddate`) as `certEnd`, kept in `$XDG_RUNTIME_DIR/tunnels-certs.json`
until the file changes. When an OpenVPN start fails,
`tunnel-status --why <epoch>` reads the `nm-openvpn` journal lines since then and maps them to a
reason. The last tunnel brought up is kept in
`~/.local/state/tunnels-plugin.json`.

**Groups.** The same `group` in the plugins' settings.lua (changed in settings-local.lua by
`plugin_groups` or `group` on a `shell.plugins` entry) makes the bar
show one `PluginGroup.qml` for those plugins, where the first of them would be (settings.lua puts
the plugins in the bar's order), and
`ui/PluginTabs.qml` (put in a panel with `PluginTabs { owner: root }`) switches panels by
closing one plugin's `open` and setting the other's. A plugin's Main.qml tells the group about
itself with `title`, `icon`, `available` (false: left out) and `status` (`off`, `on`, `busy`,
`warning`, `error`); `Plugins.qml` has the helpers (`members`, `statusOf`, `switchTo`), and
PluginHost notes which panel opened last. With one member available, its own BarWidget.qml is
loaded inside PluginGroup.

**proton** (optional, needs `proton-vpn-cli`):
`backend.py` is one long-running Python process on Proton's libraries
(`python-proton-vpn-api-core`): connector state feed, server list (picked the way the CLI picks:
fastest by score, Secure Core and Tor excluded unless asked), settings. `ProtonService.qml` talks
to it in NDJSON over stdin/stdout (`{"cmd": ...}` in, `{"event": "state" | "countries" |
"servers" | "error"}` out) and restarts it if it stops. The Refresh action restarts it too, which
picks up connections made with the CLI. A disconnect or a sign-out cancels a connect still running. Sign-in is `protonvpn signin` in a floating terminal, so
passwords and 2FA never pass through the shell. The session (client type `cli`) is shared through
the keyring. Files: the last connect target in `~/.local/state/quickshell-proton/last.json`, the
connect-at-login marker and connection start time in `$XDG_RUNTIME_DIR`.
