pragma Singleton

// Which overlay panels are open. Toggled from the bar and over IPC
// (`qs ipc call <name> toggle`, see shell.qml).

import Quickshell
import QtQuick

Singleton {
  // SUPER+C/X/V/A over a panel: copy, cut, paste or selectAll on the focused
  // field of the open panel (ui/PopupPanel.qml).
  signal edit(string action)
  // Flip an on/off field of the settings panel without opening it, saved the
  // same way (SettingsPanel.qml).
  signal toggleSetting(string section, string key)

  property bool network: false
  property bool bluetooth: false
  property bool power: false
  property bool launcher: false
  property bool clipboard: false
  property bool keybindings: false
  property bool audio: false
  property bool battery: false
  property bool display: false
  property bool settings: false
  // The settings page to open on next (set before `settings`), then cleared.
  property string settingsPage: ""
  property bool minimized: false
  property bool desks: false
  // Desks panel: the bar icon's x on screen.
  property real desksX: 0
  property bool notifications: false
  // Notification center: the bell's x on screen.
  property real notificationsX: 0
  // Minimized windows panel: the bar icon's x on screen.
  property real minimizedX: 0
  property bool themes: false
  property bool wallpaper: false

  // Tray menu: the item whose menu is open, and the icon's x on screen.
  property var trayItem: null
  property real trayX: 0
}
