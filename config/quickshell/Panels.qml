pragma Singleton

// Which overlay panels are open. Toggled from the bar and over IPC
// (`qs ipc call <name> toggle`, see shell.qml).

import Quickshell
import QtQuick

Singleton {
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
  property bool asus: false
  property bool media: false
  property bool themes: false
  property bool snapshots: false

  // Tray menu: the item whose menu is open, and the icon's x on screen.
  property var trayItem: null
  property real trayX: 0
}
