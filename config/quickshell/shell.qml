// Minimal Quickshell shell: just a bar.
// Docs: https://quickshell.org/docs/
// Runs as a systemd user service: `systemctl --user restart quickshell`. Logs: `qs log`

import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
  id: root

  property bool barVisible: true
  // Loads the night light at startup (singletons load on first use).
  readonly property bool nightlight: Nightlight.active
  // Loads the calendar events at startup, for their reminders.
  readonly property int calendarEvents: Events.events.length

  // `qs ipc call bar toggle` (SUPER+SHIFT+SPACE)
  IpcHandler {
    target: "bar"
    function toggle(): void { root.barVisible = !root.barVisible }
  }

  // `qs ipc call notifications toggle` (SUPER+N), `... toggleDnd` (SUPER+CTRL+comma),
  // `... clearAll`.
  IpcHandler {
    target: "notifications"
    function toggle(): void { Panels.notifications = !Panels.notifications }
    function toggleDnd(): void { Notifications.toggleDnd() }
    function clearAll(): void { Notifications.clearAll() }
  }

  // Overlay panels, toggled from the bar or over IPC (qs ipc call <target> toggle).
  IpcHandler {
    target: "launcher"
    function toggle(): void { Panels.launcher = !Panels.launcher }
  }
  IpcHandler {
    target: "clipboard"
    function toggle(): void { Panels.clipboard = !Panels.clipboard }
  }
  IpcHandler {
    target: "keybindings"
    function toggle(): void { Panels.keybindings = !Panels.keybindings }
  }
  IpcHandler {
    target: "network"
    function toggle(): void { Panels.network = !Panels.network }
  }
  IpcHandler {
    target: "bluetooth"
    function toggle(): void { Panels.bluetooth = !Panels.bluetooth }
  }
  IpcHandler {
    target: "audio"
    function toggle(): void { Panels.audio = !Panels.audio }
  }
  IpcHandler {
    target: "battery"
    function toggle(): void { Panels.battery = !Panels.battery }
  }
  IpcHandler {
    target: "media"
    // Without a player there's nothing to show, and it would open by itself
    // once one starts.
    function toggle(): void { Panels.media = Media.player !== null && !Panels.media }
  }
  IpcHandler {
    target: "calendar"
    function toggle(): void { Panels.calendar = !Panels.calendar }
  }
  // `qs ipc call timer start 25m` (7, 7m, 1:30, 90s, 1h30), `... toggle`, `... reset`,
  // `... panel` (opens the timer panel).
  IpcHandler {
    target: "timer"
    function panel(): void { Panels.timer = !Panels.timer }
    function start(duration: string): void { Timers.start(Timers.parse(duration)) }
    function stopwatch(): void { Timers.reset(); Timers.setMode("stopwatch"); Timers.toggle() }
    function toggle(): void { Timers.toggle() }
    function reset(): void { Timers.reset() }
  }
  // `qs ipc call notes toggle` (SUPER+SHIFT+S), `... open 3` (opens note 3).
  IpcHandler {
    target: "notes"
    function toggle(): void { Panels.notes = !Panels.notes }
    function open(n: int): void { notesPanel.show(n - 1) }
  }
  // `qs ipc call nightlight toggle` (SUPER+CTRL+M), `... on`, `... off`, `... auto` (back to the schedule).
  IpcHandler {
    target: "nightlight"
    function toggle(): void { Nightlight.toggle() }
    function on(): void { Nightlight.set(true) }
    function off(): void { Nightlight.set(false) }
    function auto(): void { Nightlight.clear() }
  }
  // `qs ipc call minimized restoreLast` (SUPER+ALT+M), `... restoreAll`, `... toggle`.
  IpcHandler {
    target: "minimized"
    function toggle(): void { Panels.minimized = !Panels.minimized }
    function restoreLast(): void { Minimized.restoreLast() }
    function restoreAll(): void { Minimized.restoreAll() }
  }
  // `qs ipc call desks toggle`, `... open Work` (switches to that desk).
  IpcHandler {
    target: "desks"
    function toggle(): void { Panels.desks = Desks.enabled && !Panels.desks }
    function open(name: string): void { if (Desks.enabled) Desks.open(name) }
  }
  // `qs ipc call capture toggle` (CTRL+PRINT).
  IpcHandler {
    target: "capture"
    function toggle(): void { Panels.capture = !Panels.capture }
  }
  IpcHandler {
    target: "asus"
    function toggle(): void { Panels.asus = !Panels.asus }
  }
  IpcHandler {
    target: "settings"
    function toggle(): void { Panels.settings = !Panels.settings }
    // `qs ipc call settings open firewall`: the panel on that page.
    function open(page: string): void {
      Panels.settingsPage = page;
      Panels.settings = true;
    }
  }
  IpcHandler {
    target: "display"
    function toggle(): void { Panels.display = !Panels.display }
  }
  IpcHandler {
    target: "themes"
    function toggle(): void { Panels.themes = !Panels.themes }
  }
  IpcHandler {
    target: "wallpaper"
    function toggle(): void { Panels.wallpaper = !Panels.wallpaper }
  }
  IpcHandler {
    target: "snapshots"
    function toggle(): void { Panels.snapshots = !Panels.snapshots }
  }
  IpcHandler {
    target: "power"
    function toggle(): void { Panels.power = !Panels.power }
  }

  // Plugins (Main.qml of each enabled plugin).
  PluginHost {}

  Launcher {}
  ClipboardMenu {}
  KeybindingsMenu {}
  ConnectionsPanel { mode: "network" }
  ConnectionsPanel { mode: "bluetooth" }
  AudioPanel {}
  BatteryPanel {}
  // Low battery notifications, power profile by power source (no window).
  PowerWatch {}
  FirewallSync {}
  DisplayPanel {}
  SettingsPanel {}
  AsusPanel {}
  MediaPanel {}
  CalendarPanel {}
  TimerPanel {}
  CapturePanel {}
  MinimizedPanel {}
  DesksPanel {}
  NotificationsPanel {}
  NotesPanel { id: notesPanel }
  ThemePicker {}
  SnapshotsPanel {}
  TrayMenu {}
  PowerMenu {}
  WallpaperPicker {}

  // `qs ipc call panels closeAll`: every panel, picker and plugin panel shut.
  // SUPER+W / SUPER+Q call it while one of them has the keyboard, so the window
  // under the panel stays (hypr/bindings.lua).
  // `qs ipc call panels edit copy|cut|paste|selectAll`: SUPER+C/X/V/A over a
  // panel, done on its focused field (ui/PopupPanel.qml).
  IpcHandler {
    target: "panels"
    function edit(action: string): void { Panels.edit(action) }
    function closeAll(): void {
      for (const key in Panels) {
        if (typeof Panels[key] === "boolean") Panels[key] = false;
      }
      Panels.trayItem = null;
      for (const id in Plugins.instances) {
        const plugin = Plugins.instances[id];
        if (plugin && typeof plugin.open === "boolean") plugin.open = false;
      }
    }
  }

  // One bar per monitor.
  Variants {
    model: Quickshell.screens

    Bar {
      required property var modelData
      screen: modelData
      visible: root.barVisible
    }
  }
}
