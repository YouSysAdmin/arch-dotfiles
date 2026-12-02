pragma Singleton

// Plugins listed in hypr/settings.lua (shell.plugins), as resolved by Hyprland:
// [{ id, dir, main, bar, settings }]. PluginHost.qml creates each plugin's
// Main.qml once and registers it here. The bar gives every BarWidget.qml its
// plugin's Main through `instances`.

import Quickshell
import QtQuick

Singleton {
  id: root

  readonly property var list: {
    const value = Settings.get("plugins", []);
    return Array.isArray(value) ? value : [];
  }

  // id -> the plugin's Main.qml object
  property var instances: ({})

  function register(id, object) {
    const next = Object.assign({}, root.instances);
    if (object) next[id] = object;
    else delete next[id];
    root.instances = next;
  }
}
