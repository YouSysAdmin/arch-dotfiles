pragma Singleton

// Plugins listed in hypr/settings.lua (shell.plugins), as resolved by Hyprland:
// [{ id, dir, main, bar, settings }], minus the ones in the bar's `disabled`
// list (not loaded at all): plugin:<id>, or "plugins" for every plugin not
// listed on its own. PluginHost.qml creates each plugin's
// Main.qml once and registers it here. The bar gives every BarWidget.qml its
// plugin's Main through `instances`.

import Quickshell
import QtQuick

Singleton {
  id: root

  // Every listed plugin, also disabled ones (for the settings panel).
  readonly property var all: {
    const value = Settings.get("plugins", []);
    return Array.isArray(value) ? value : [];
  }
  function names(x) { return x && typeof x !== "string" && typeof x.length === "number" ? Array.from(x).map(String) : []; }
  readonly property var bar: Settings.get("bar", {})
  readonly property var disabled: names(bar.disabled)
  // Listed one by one (not covered by "plugins").
  readonly property var placed: names(bar.left).concat(names(bar.center), names(bar.right), names(bar.hidden))
  function isDisabled(p) {
    const name = "plugin:" + p.id;
    return disabled.includes(name) || (disabled.includes("plugins") && !placed.includes(name));
  }
  readonly property var list: all.filter(p => !isDisabled(p))

  // id -> the plugin's Main.qml object
  property var instances: ({})

  function register(id, object) {
    const next = Object.assign({}, root.instances);
    if (object) next[id] = object;
    else delete next[id];
    root.instances = next;
  }

  // ---- Groups: plugins with the same `group` in shell.plugins share one bar
  // icon (BarGroup.qml) and switch with tabs in their panels (ui/PluginTabs.qml).
  // A plugin's Main.qml can tell the group about itself:
  //   title (tab label), icon (a glyph), available (false: left out, e.g. not
  //   installed), status: "off" | "on" | "busy" | "warning" | "error".

  function idOf(object) {
    for (const id in root.instances) if (root.instances[id] === object) return id;
    return "";
  }
  function groupOf(id) { return list.find(p => p.id === id)?.group ?? ""; }
  // The group's plugins that are loaded and available, in settings order.
  function members(group) {
    if (!group) return [];
    return list.filter(p => p.group === group && root.instances[p.id]
      && root.instances[p.id].available !== false).map(p => p.id);
  }
  function titleOf(id) { return String(root.instances[id]?.title || id); }
  function statusOf(id) { return String(root.instances[id]?.status || "off"); }

  // Group -> the plugin whose panel was opened last (PluginHost notes it).
  property var lastOpened: ({})
  function opened(id) {
    const group = groupOf(id);
    if (!group || lastOpened[group] === id) return;
    const next = Object.assign({}, lastOpened);
    next[group] = id;
    lastOpened = next;
  }

  // Close this plugin's panel and open that one's.
  function switchTo(from, to) {
    if (from === to || !root.instances[to]) return;
    if (root.instances[from]) root.instances[from].open = false;
    root.instances[to].open = true;
  }
}
