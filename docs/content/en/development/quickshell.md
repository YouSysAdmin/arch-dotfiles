---
title: "Quickshell"
description: "The shell's pieces: panels, services and the rules they follow."
weight: 50
---

Everything on screen besides Hyprland, mako and hyprlock. Runs as `quickshell.service` and
restarts on crashes. Logs: `qs log`. Edited QML reloads by itself, except after `sed -i` (it
replaces the file): restart the service then.

- **Panels** open over IPC:
  `qs ipc call launcher|clipboard|keybindings|network|bluetooth|audio|battery|display|settings|asus|media|calendar|notes|notifications|power|wallpaper|themes|snapshots toggle`.

- **Settings:** `Settings.get(key, fallback)` gives the top-level keys of `hypr-settings.json`. Each
  key changes only when its own value did, so a Hyprland reload doesn't rebuild the bar or the
  plugins. That compares JSON text and needs the sorted keys of `lib.json`.

- **Shared by the monitors:** the bar and its widgets exist once per screen, so what they show comes
  from singletons. `NetworkState.qml` runs the one `nmcli monitor` (its `changed` signal is for
  others too, like the tunnels plugin), `KeyboardState.qml` follows the layout.

- **Bar icons with a panel** are a `widgets/PanelIcon.qml` with `panel: "<name in Panels.qml>"`: it
  measures where the panel goes when it opens, on the focused monitor. Scrolling goes through
  `widgets/WheelSteps.qml`, which turns a touchpad's small deltas into whole notches.

- **Battery watch:** `PowerWatch.qml` (no window) follows UPower's `onBattery` and the display
  device's percentage (plus a 30 s check) and acts on settings.lua `power`: notifications through
  notify-send (the critical one's id from `-p`, dismissed with `makoctl dismiss -n` when plugged
  in), profiles through Quickshell's PowerProfiles. It remembers the profile before its first
  switch and the one it set; plugging in restores only while the profile is still its own. Its
  per-discharge flags are `PersistentProperties`, so a shell reload doesn't notify again. Where
  `asusctl profile get` answers, asusd switches on plugging in and out itself: `on_battery` /
  `on_ac` go to it (`asusctl profile set -b / -a`) and PowerWatch doesn't switch on those events,
  so the two don't race. Schema
  fields with `requires = "battery"` (and pages left empty) are dropped by settings.lua on machines
  without a system battery.

- **Wi-Fi connecting:** `misc/bin/wifi-connect` (the panel runs it, the password goes in on stdin
  and on to nmcli through `passwd-file`, so it never shows in `ps`). It uses the saved profile for
  the SSID, or adds one (`wpa-psk`, or `sae` for WPA3 alone) and deletes it again on failure. With
  a wrong password NetworkManager asks for secrets again and nmcli waits out its timeout, so the
  script watches `nmcli device monitor`. Every activation passes through "need auth" once, even
  with the password saved, so a second one means a wrong password. SIGTERM cancels (the panel sends it), and its exit codes tell the
  panel what to show.

- **Bluetooth pairing:** BlueZ keeps a device's key only while the adapter is pairable, and
  it's pairable only while an agent is registered. Nothing runs one all the time, so
  `misc/bin/bt-pair` runs `bluetoothctl --agent NoInputNoOutput` for the pairing's length and
  calls `org.bluez.Device1.Pair` over `busctl` (it waits until it's done). The panel then trusts
  and connects the device. Without a kept key, a headset plays music but refuses calls (HFP) and
  can't reconnect, so a device that's trusted but not paired shows "Not paired: click to pair".

- **Bluetooth audio:** `BtAudio.qml` reads the BlueZ cards from `pactl -f json list cards`
  (matched to devices by `api.bluez5.address`), sorts their profiles by priority into music
  (`a2dp-sink*`) and calls (`headset-head-unit*`), and switches with `pactl set-card-profile`. It
  watches `pactl subscribe` only while the Bluetooth panel is open.

- **Notifications:** mako stays the daemon. `Notifications.qml` reads `makoctl list -j` (on
  screen) and `makoctl history -j` (`max-history` in config/mako/config), reloading when
  `dbus-monitor` sees `Notify`/`NotificationClosed` or a mako restart (`NameOwnerChanged`) on the
  session bus. A 5 min timer is the fallback, also for a mode set with `makoctl` elsewhere. The
  `makoctl` calls run one at a time, so a dismiss can't overtake the action before it.
  mako has no times or read state, so first-seen times, the read mark, cleared and dismissed ids
  live in `$XDG_RUNTIME_DIR/notification-center.json` (reset when mako's ids start over).
  `NotificationsPanel.qml` is the center (`qs ipc call notifications toggle|clearAll`, SUPER+N),
  the `notifications` bar widget its bell (`dnd` is an old alias). Do not disturb is mako's
  `do-not-disturb` mode, read back from `makoctl mode`; `qs ipc call notifications toggleDnd`
  (SUPER+Ctrl+,) toggles it. Idea after github.com/wicky14/notification-center (MIT).
  Which are open is in `Panels.qml`.

- **Bar layout** comes from `shell.bar` (left / center / right lists of widget names, see
  settings.lua). `Bar.qml` maps names to the files in `widgets/`. `"plugins"` expands to the
  plugins not listed on their own; `hidden` matters only for plugins (keeps one out of
  `"plugins"`), and names in `disabled` never show. Disabled plugins are dropped from
  `Plugins.list` (`Plugins.all` keeps them for the settings panel), so their Main.qml isn't created.

- **Shared pieces** in `ui/`: `Picker` (searchable list, `keyPressed(event, item)` comes before
  its own keys, `hint` is a line under the list, an item's `key` keeps the selection on it), `PanelRow`, `SectionHeader`, `Toggle`,
  `Slider`, `SliderRow`, `Segmented`, `Button`, `InputField`, `Divider`, `Label`, `Caption`,
  `TextAction` (a text link). `Command` runs a program and reports its output in `done`. A
  `run()` while it runs isn't dropped: it runs again once the current one exits. Use it instead of
  a bare `Process` that is started from more than one place.

- **Panel windows:** `ui/PopupPanel` is the window around every panel: one per screen, shown on
  the focused monitor, a card under the bar (`placement` "right" or "top", `anchorX` for a bar
  icon's x), in the middle ("center") or a fifth down ("upper"), with `dim` for a dimmed screen
  (overlay layer). Esc and a click outside emit `closeRequested`. Other keys go to `keyPressed`
  (set `event.accepted` for the handled ones). The content is a component, built once per screen the
  first time the panel opens there and kept after that. `item` is null before, and nothing costly
  should load in it while the panel is closed. Its ids aren't reachable from outside: `onShown: item => item.reset()` calls a function on
  it, `focusKeys()` takes the keyboard back off a text field, and the content sizes itself to the
  screen with `QsWindow.window`. TrayMenu (right-click outside closes it too) and PowerMenu (no
  card) keep their own windows.

- **Singletons for helpers:** `Util` (`state()`, `runtime()`, `bin()` paths, `fileUrl()` for a path as an encoded URL, `iconUrl()`,
  `copy()` to the clipboard, `validUrl()` for outside URLs, `list()`), `Binds` (`hyprctl binds`
  with the modifiers decoded).

- **Running commands:** `ui/Command` runs one process at a time and gives its output and exit code to
  `onDone`. A `run()` meanwhile follows when it ends, the latest one wins. With `queue: true` each
  one gets its turn, for changes that don't replace each other.

- **Lists:** models are keys (`ScriptModel` of SSIDs, field names, desk names) and the row looks the
  rest up, so a poll or a reload doesn't rebuild a row that's being typed in. `ui/PointerMoves` tells
  a real mouse move from a row that appeared under a resting pointer: only a move selects.
  `ui/ListRow` has it built in, `ui/CardStrip` is the strip of the theme and wallpaper pickers.

- **Launcher:** desktop entries, most launched first (`~/.local/state/launcher-history.json`),
  plus the shell's own panels and "Play link". Hidden apps: `config/quickshell/launcher-hidden` plus the user's
  `~/.config/quickshell/launcher-hidden.local` (created by `install-local.sh`).

- **Settings backup:** `misc/bin/settings-backup` keeps its list of files (`files`, `dirs`) at
  the top, as `state/...` / `config/...` paths mapped to `$XDG_STATE_HOME` / `$XDG_CONFIG_HOME`.
  **A new piece of state the user chooses (or a new per-machine file) goes on that list**;
  generated files, caches and history don't. Import accepts only those paths (any file
  name without control characters, no `..`, no links, checked before unpacking), saves the current files first, then runs `install-local.sh`
  (git's ignore), `hyprctl reload`, restarts the shell and `wallpaper`.

- **Wallpapers:** `misc/bin/wallpaper <image>` runs swaybg and keeps the choice as a symlink at
  `~/.local/state/wallpaper` (path not resolved, so the picker finds linked defaults). On first run
  it uses the image named in `wallpapers/.default` (else the first one). The picker reads `$WALLPAPER_DIR` (default
  `~/Pictures/Wallpapers`). Keep the repo's defaults few and compressed (WebP, at most 2560x1600):
  every image stays in the git history.

- **Calendar:** `CalendarPanel.qml`, opened by the clock. Month grid built in JS (six weeks from
  `shell.calendar_week_start`), ISO week numbers from each row's Thursday, names from
  `shell.clock_locale`. Beside it `listDays`: the agenda (days with events among the next
  `shell.calendar_agenda_days`) or the clicked day (`daySelected`); `detail` replaces the list with
  one event.

- **Calendar events:** `Events.qml` (singleton, loaded from shell.qml for its reminders) runs
  `misc/bin/calendar-events --from --to -- <links>` (python-icalendar plus
  python-recurring-ical-events for RRULE/EXDATE/time zones) and keeps `{ calendars, events }`.
  Links are checked (http/https/webcal, no whitespace, at most 2048 chars) or must be absolute
  paths; downloads are capped (20 MB, 20 s) and cached in `~/.cache/calendar-events/` (0700, files
  0600: descriptions hold call passcodes) as the offline copy. At start `Events.qml` runs the
  script with `--offline` first (cache only, well under a second), then the network fetch. Titles, places and descriptions are shown as plain text only (Google's HTML
  descriptions are reduced to text in the script). Each event also gets `links` (https only, from
  URL, CONFERENCE, X-GOOGLE-CONFERENCE, location and description, google.com/url redirects
  unwrapped) and `meeting`, the first video call link among them. The panel checks a link again
  before opening it (`xdg-open` through `uwsm-app`, as one argv entry).

- **Timer:** `TimerPanel.qml` under `widgets/Countdown.qml` (not Timer.qml: that name would shadow
  QtQuick's Timer). `Timers.qml` (singleton) holds the countdown/stopwatch as timestamps
  (`TimerModel.js`, from github.com/ACooperDev/Timer, MIT) in
  `~/.local/state/quickshell-timer.json`; it ticks only while running (every 100 ms while the
  calendar is open). The end fires `notify-send` and `pw-play -- <timer_sound>`
  (sound-theme-freedesktop). IPC target `timer`: `start <duration>`, `toggle`, `reset`, `stopwatch`.

- **Capture:** `CapturePanel.qml` under `widgets/Capture.qml` (`Panels.captureX`); the work is in
  `Recorder.qml` (singleton), which runs `misc/bin/screenshot` and `misc/bin/screenrecord` once the
  panel is off the screen (250 ms). screenrecord runs gpu-screen-recorder (h264 on VA-API here,
  aac audio, one track mixing `default_output` and `default_input`), writes
  `$XDG_RUNTIME_DIR/screenrecord.json` (`{ pid, start, file }`) while recording and removes it at
  the end. Recorder.qml watches it, also while it doesn't exist. Stopping is SIGINT to that pid (only
  if its comm is gpu-screen-recorder). The panel's switches go to `~/.local/state/screenrecord.json`
  and win over `settings.screenrecord` (exported as `shell.screenrecord`).

- **Minimized windows:** SUPER+M moves the active window to `special:minimized` (bindings.lua,
  `follow = false`). `Minimized.qml` (singleton) lists `Hyprland.toplevels` on that workspace,
  newest first (minimize times kept in memory, else `focusHistoryID`), with names and icons from
  `DesktopEntries.heuristicLookup(class)`; `widgets/MinimizedWindows.qml` (bar, shown with a count)
  and `MinimizedPanel.qml` (`Panels.minimizedX`) show them, the launcher puts them first. Restore is
  `hl.dsp.window.move({ workspace = <focused id>, follow = true, window = "address:0x..." })`
  (address checked as hex); close is `hl.dsp.window.close`, and a window still there a second later
  (asking to save) is brought back. IPC target `minimized`: `toggle`, `restoreLast`, `restoreAll`.
- **Desks:** the work is in `misc/bin/desk` (Python, one call at a time through a lock in
  `$XDG_RUNTIME_DIR`). `Desks.qml` (singleton) runs `desk list` whenever
  `~/.local/state/desks.json` changes, and reads `$XDG_RUNTIME_DIR/desks-busy` (what an opening
  desk waits for) through a watch, which also sees it being created and removed. `widgets/DeskIcon.qml` (first in `widgets/Workspaces.qml`) and `DesksPanel.qml`
  (`Panels.desksX`) switch, Settings → Workspaces lists them (`SettingsDesks.qml`,
  after the page's groups). Options: `desks` in settings.lua, passed
  through `hypr-settings.json`. `desks.enabled` false (`Desks.enabled`) hides the icon, the
  panel and the launcher entry, and `desk login` opens nothing. `hypr/autostart.lua` runs
  `desk login`. IPC target `desks`: `toggle`, `open <name>`.

- **Quick notes:** `NotesPanel.qml`, one `FileView` per note (`watchChanges`, so edits elsewhere
  show up unless that note has unsaved typing), saved 700 ms after typing stops and on close.
  The folder is `shell.notes_path`, resolved in settings.lua from `notes_dir` or
  `user-dir DOCUMENTS`. The panel sits under the note icon (`Panels.notesX`, set by
  `widgets/Notes.qml`). The open note, Full and View are kept in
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
  `notes_remote_images`. Ctrl+V with an image (and no text) on the clipboard runs `wl-paste` into
  `<note folder>/img/<date>-<time>.<ext>`, paths as `$1`.. of `sh -c`.

- **Monitor arrangement:** `hypr/monitors.lua` builds every monitor's rule (mode, scale, ICC
  profile from `monitors.icc` matched by output name or description, plus
  position / `disabled` / `mirror` from the arrangement) on load and on `monitor.added` /
  `monitor.removed`. That event also fires when a rule turns a monitor off, and an unplugged one is
  still listed at that point: it's skipped only when its connector's sysfs `status` isn't
  `connected`. Rules set `disabled = false` explicitly, or an earlier `disabled` sticks. An
  arrangement is keyed by the sorted models (`description`, plus the port for identical twins) and
  kept in `~/.local/state/hypr-monitors/layouts.lua`; the main monitor is the built-in panel (eDP,
  LVDS, DSI), else the first port. The current one goes to `$XDG_RUNTIME_DIR/hypr-layout.json` for
  the display panel, which calls `set_layout(mode, { [id] = side })`. Monitor ids are outside data:
  the panel passes them as Lua string literals with every quote, backslash and control character
  escaped. Test with `hyprctl output create headless NAME` / `hyprctl output remove NAME`.
  Colors, HDR and VRR: `set_color(output, wide)`, `set_hdr(output, on, nits, saturation)` and
  `set_vrr(output, 0|1|2)` keep choices per model in `~/.local/state/hypr-monitors/display.lua`.
  `color_for()` turns them into rule fields, in this order: HDR (only when `hardware_details.hdr`
  is true) gives `cm = monitors.hdr_mode` ("hdredid" or "hdr"), `bitdepth = 10`,
  `sdr_max_luminance` (SDR white, from `sdr_luminance`: Hyprland's 80 nits looks dim),
  `sdrsaturation` and no `icc` (it overrides `cm`); else an ICC profile wins; else wide gives `cm
  = "edid"`, offered when the EDID primaries (bytes 25-34) span at least 1.15× sRGB's area in CIE
  xy (junk primaries are ignored); else, once anything was chosen, `cm = "srgb"`, `bitdepth = 8`
  explicitly, since fields of an earlier rule stick. Unlike `icc`, `cm` applies at runtime without
  a reload. VRR (only when `hardware_details.vrr_capable`) goes into the rule as `vrr`, else the
  global `misc.vrr` from `monitors.vrr` applies. Hyprland applies a rule's `vrr` only together
  with a change it compares (mode, bit depth, ...), and two rules in one call count as one:
  `set_vrr` applies the rule with the other bit depth, then the real one from an `hl.timer` 100 ms
  later, with `bitdepth` explicit (it sticks too). `hypr-layout.json` carries `wide`, `icc` and
  `vrr` (-1: not capable) per monitor for the panel, which shows one monitor at a time and reads
  the live state from `hyprctl monitors -j` (`hardwareDetails.hdr`, `colorManagementPreset`,
  `sdrMaxLuminance`, `sdrSaturation`).

- **Night light:** `Nightlight.qml` (singleton, loaded from shell.qml) works out on/off from
  `shell.nightlight` (settings.lua's `nightlight`) and a manual choice kept in
  `~/.local/state/quickshell-nightlight.json` (`{ on, until }`, until the next start/stop, or without a schedule until one is turned on). It
  drives hyprsunset.service over IPC (`hyprctl hyprsunset temperature N` / `identity`) on every
  change and once a minute: hyprsunset can't report identity, and after a restart it starts neutral
  (`--identity`, set by `config/systemd/user/hyprsunset.service.d/identity.conf`). There's no
  hyprsunset.conf on purpose: hyprsunset applies a profile with a time by itself, every day.

- **Media:** `Media.qml` picks the MPRIS player the bar and the media panel show. "Play link"
  in the launcher hands the clipboard's URL to mpv (`config/mpv/mpv.conf`: VA-API on the iGPU,
  yt-dlp at most 1080p, `load-unsafe-playlists=no`, but not `access-references=no`, which breaks
  YouTube's separate audio and video streams).

- **Tray menus** are drawn in QML (one menu opener per submenu level).
  `qs ipc call tray menu <n>` opens the n-th icon's menu.

- **External data is untrusted.** Every `Text` uses `textFormat: Text.PlainText` (SSIDs, device
  names, clipboard entries and media titles could otherwise be parsed as HTML and load images).
  The notes view alone renders Markdown, and only what `NoteMarkdown.js` made safe (see Quick notes).
  Outside strings go to programs as separate arguments after `--`, never through `sh -c`, and are
  validated first. "Play link" accepts one http(s) URL without whitespace, at most 2 KB. Album art
  loads only from `file://` and `https://`.
