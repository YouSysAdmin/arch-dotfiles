pragma Singleton

// Which overlay panels are open. Toggled from the bar and over IPC
// (`qs ipc call <name> toggle`, see shell.qml).

import Quickshell
import QtQuick

Singleton {
  // SUPER+C/X/V/A over a panel: copy, cut, paste or selectAll on the focused
  // field of the open panel (ui/PopupPanel.qml).
  signal edit(string action)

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
  property bool asus: false
  property bool media: false
  property bool calendar: false
  property bool notes: false
  property bool timer: false
  property bool capture: false
  property bool minimized: false
  property bool desks: false
  // Desks panel: the bar icon's x on screen.
  property real desksX: 0
  property bool notifications: false
  // Notification center: the bell's x on screen.
  property real notificationsX: 0
  // Minimized windows panel: the bar icon's x on screen.
  property real minimizedX: 0
  // Capture panel: the capture icon's x on screen.
  property real captureX: 0
  // Timer panel: the timer icon's x on screen.
  property real timerX: 0
  // Notes panel: the note icon's x on screen.
  property real notesX: 0
  property bool themes: false
  property bool wallpaper: false
  property bool snapshots: false

  // Tray menu: the item whose menu is open, and the icon's x on screen.
  property var trayItem: null
  property real trayX: 0
}
