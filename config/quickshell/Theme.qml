pragma Singleton

// Colors, font and sizes for the shell, from hypr/settings.lua (see Settings.qml).
// The literals are fallbacks (Tokyo Night) for before Hyprland has written them.

import Quickshell
import QtQuick

Singleton {
  readonly property var c: Settings.colors

  readonly property color accent: c.accent || "#7aa2f7"

  readonly property color bg: c.bg || "#1a1b26"
  readonly property color bgLight: c.bg_light || "#24283b"
  readonly property color bgDarker: c.bg_darker || "#0e0e14"
  readonly property color selection: c.selection || "#292e42"
  readonly property color muted: c.muted || "#414868"

  readonly property color fg: c.fg || "#a9b1d6"
  readonly property color fgDark: c.fg_dark || "#565f89"
  readonly property color fgBright: c.fg_bright || "#c0caf5"

  readonly property color red: c.red || "#f7768e"
  readonly property color yellow: c.yellow || "#e0af68"
  readonly property color green: c.green || "#9ece6a"
  readonly property color blue: c.blue || "#7aa2f7"
  readonly property color magenta: c.magenta || "#bb9af7"

  readonly property string font: Settings.get("font", "JetBrainsMono Nerd Font")
  readonly property int fontSize: Settings.get("font_size", 12)
  readonly property int barHeight: Settings.get("bar_height", 26)
  readonly property int spacing: 14
}
