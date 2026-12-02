// Minimal Quickshell shell: just a bar.
// Docs: https://quickshell.org/docs/
// Runs as a systemd user service: `systemctl --user restart quickshell`. Logs: `qs log`

import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
  id: root

  property bool barVisible: true

  // `qs ipc call bar toggle` (SUPER+SHIFT+SPACE)
  IpcHandler {
    target: "bar"
    function toggle(): void { root.barVisible = !root.barVisible }
  }

  // `qs ipc call notifications toggleDnd` (SUPER+CTRL+comma)
  IpcHandler {
    target: "notifications"
    function toggleDnd(): void { Notifications.toggleDnd() }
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
    function toggle(): void { Panels.media = !Panels.media }
  }
  IpcHandler {
    target: "asus"
    function toggle(): void { Panels.asus = !Panels.asus }
  }
  IpcHandler {
    target: "settings"
    function toggle(): void { Panels.settings = !Panels.settings }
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
  DisplayPanel {}
  SettingsPanel {}
  AsusPanel {}
  MediaPanel {}
  ThemePicker {}
  SnapshotsPanel {}
  TrayMenu {}
  PowerMenu {}

  // Wallpaper picker (`qs ipc call wallpaper toggle`).
  WallpaperPicker {}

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
