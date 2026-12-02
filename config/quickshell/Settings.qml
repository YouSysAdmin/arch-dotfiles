pragma Singleton

// Settings from hypr/settings.lua (`shell` section, plus the terminal and colors).
// Hyprland writes them to $XDG_RUNTIME_DIR/hypr-settings.json on every config
// load. This follows the file, so edits show up right away. Callers pass their
// own defaults for when the file isn't there yet.

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
  id: root

  property var shell: ({})
  readonly property var colors: shell.colors || ({})

  function get(key, fallback) {
    const value = root.shell[key];
    return value === undefined || value === null ? fallback : value;
  }

  FileView {
    path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/hypr-settings.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try { root.shell = JSON.parse(text()).shell || {}; } catch (e) {}
    }
  }
}
