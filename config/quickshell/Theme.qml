pragma Singleton

// Colors, font and sizes for the shell, from hypr/settings.lua (see Settings.qml).
// The literals are fallbacks (Retro Stripes, the default theme) for before Hyprland has written them.

import Quickshell
import QtQuick

Singleton {
  readonly property var c: Settings.colors

  readonly property color accent: c.accent || "#e85237"

  readonly property color bg: c.bg || "#111110"
  readonly property color bgLight: c.bg_light || "#1d1c19"
  readonly property color bgDarker: c.bg_darker || "#080808"
  readonly property color selection: c.selection || "#3a2a1c"
  readonly property color muted: c.muted || "#7d7258"

  readonly property color fg: c.fg || "#e8dec6"
  readonly property color fgDark: c.fg_dark || "#7d7258"
  readonly property color fgBright: c.fg_bright || "#f6eddb"

  readonly property color red: c.red || "#da4e44"
  readonly property color orange: c.orange || "#d18f3f"
  readonly property color yellow: c.yellow || "#b1a055"
  readonly property color green: c.green || "#718a70"
  readonly property color cyan: c.cyan || "#47888f"
  readonly property color blue: c.blue || "#468798"
  readonly property color magenta: c.magenta || "#b8655a"

  readonly property string font: Settings.get("font", "JetBrainsMono Nerd Font")
  readonly property int fontSize: Settings.get("font_size", 12)
  readonly property int barHeight: Settings.get("bar_height", 26)
  readonly property int spacing: 14
}
