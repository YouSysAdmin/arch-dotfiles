pragma Singleton

// Settings from hypr/settings.lua (`shell` section, plus the terminal and colors).
// Hyprland writes them to $XDG_RUNTIME_DIR/hypr-settings.json on every config
// load. This follows the file, so edits show up right away. Callers pass their
// own defaults for when the file isn't there yet.
//
// Every config reload writes the whole file, mostly with the same values. Each
// top-level key is an object of its own that changes only with its value, so a
// binding on get("bar") isn't evaluated again (and the bar not built again)
// because something else changed. Keys come sorted from lib.lua's json(), so
// equal values are equal text.

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
  id: root

  // key -> { json, value } object. Replaced only when a key is new.
  property var sections: ({})
  readonly property var colors: get("colors", {})

  // Not an inline `component`: this singleton is loaded in the middle of the
  // others, and the type isn't known yet then ("Section is not a type").
  Component {
    id: section
    QtObject {
      property string json: ""
      property var value: undefined
    }
  }

  function get(key, fallback) {
    const value = root.sections[key]?.value;
    return value === undefined || value === null ? fallback : value;
  }

  function apply(shell) {
    let next = root.sections;
    for (const key in shell) {
      if (next[key]) continue;
      if (next === root.sections) next = Object.assign({}, next);
      next[key] = section.createObject(root);
    }
    for (const key in next) {
      const json = JSON.stringify(shell[key]) ?? "";
      if (json === next[key].json) continue;
      next[key].json = json;
      next[key].value = shell[key];
    }
    if (next !== root.sections) root.sections = next;
  }

  FileView {
    path: Util.runtime("hypr-settings.json")
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      let shell;
      try { shell = JSON.parse(text()).shell || {}; } catch (e) { return; }
      root.apply(shell);
    }
  }
}
