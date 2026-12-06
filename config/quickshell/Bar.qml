import Quickshell
import QtQuick
import QtQuick.Layouts
import "widgets"

// The bar. Which widgets it shows, and where, comes from `shell.bar` in
// hypr/settings.lua: lists of widget names for the left, center and right.
// In the center list the clock stays centered, with what comes before it on
// its left and what comes after on its right. Names: see `widgets` below, plus
// "plugins" (the bar widgets of the plugins not listed on their own) or
// "plugin:<id>" (one plugin's). Names in `disabled` never show (and disabled
// plugins aren't loaded at all, see Plugins.qml).

PanelWindow {
  id: bar

  anchors {
    top: true
    left: true
    right: true
  }
  implicitHeight: Theme.barHeight
  color: Theme.bg

  readonly property var layout: Settings.get("bar", {
    left: ["workspaces", "minimized"],
    center: ["media", "clock", "timer", "updates"],
    right: ["capture", "notes", "plugins", "tray", "keyboard", "network", "bluetooth", "volume", "display", "battery", "notifications"],
  })

  readonly property var widgets: ({
    workspaces: workspaces,
    minimized: minimized,
    clock: clock,
    media: media,
    updates: updates,
    notifications: notifications,
    // Old name: it was only the do not disturb indicator.
    dnd: notifications,
    capture: capture,
    notes: notes,
    timer: timer,
    tray: tray,
    keyboard: keyboard,
    network: network,
    bluetooth: bluetooth,
    volume: volume,
    display: display,
    battery: battery,
  })

  Component { id: workspaces; Workspaces {} }
  Component { id: minimized; MinimizedWindows {} }
  Component { id: clock; Clock {} }
  Component { id: media; Media {} }
  Component { id: updates; Updates {} }
  Component { id: notifications; NotificationCenter {} }
  Component { id: capture; Capture {} }
  Component { id: notes; Notes {} }
  Component { id: timer; Countdown {} }
  Component { id: tray; Tray { bar: bar } }
  Component { id: keyboard; KeyboardLayout {} }
  Component { id: network; Network {} }
  Component { id: bluetooth; Bluetooth {} }
  Component { id: volume; Volume {} }
  Component { id: display; Display {} }
  Component { id: battery; Battery {} }
  Component { id: pluginGroup; PluginGroup {} }

  // Names listed one by one, placed or hidden (left out of "plugins").
  readonly property var placed: list(layout.left).concat(list(layout.center), list(layout.right), list(layout.hidden)).map(String)
  readonly property var disabled: list(layout.disabled).map(String)

  // Names -> entries: { widget }, { plugin } (plugins with a BarWidget.qml) or
  // { group, plugins } (grouped plugins, one entry where the first one is).
  function entries(names) {
    const out = [];
    const grouped = {};
    const add = p => {
      if (!p.group) { out.push({ plugin: p }); return; }
      if (grouped[p.group]) return;
      grouped[p.group] = true;
      out.push({ group: p.group, plugins: Plugins.list.filter(q => q.group === p.group) });
    };
    for (const name of names || []) {
      if (bar.disabled.includes(name)) continue;
      if (name === "plugins") {
        for (const p of Plugins.list.filter(p => p.bar && !bar.placed.includes("plugin:" + p.id))) add(p);
      } else if (String(name).startsWith("plugin:")) {
        const p = Plugins.list.find(p => p.bar && p.id === name.slice(7));
        if (p) add(p);
      } else if (bar.widgets[name]) {
        out.push({ widget: name });
      } else {
        console.warn(`bar: unknown widget "${name}" in shell.bar (hypr/settings.lua)`);
      }
    }
    return out;
  }

  // An empty list comes through JSON as {}: treat anything not array-like as empty.
  function list(x) { return x && typeof x !== "string" && typeof x.length === "number" ? Array.from(x) : []; }
  readonly property var centerList: list(layout.center)
  readonly property int clockAt: centerList.indexOf("clock")

  // A row of widgets.
  component Section: RowLayout {
    id: section
    property var names: []
    spacing: 0

    Repeater {
      model: bar.entries(section.names)

      Loader {
        id: slot
        required property var modelData
        required property int index
        // Hidden widgets (no battery, no player, ...) take no space. The Loader
        // itself stays visible: hiding it would hide the widget too, and
        // item.visible would then never turn true again.
        readonly property bool shown: item !== null && item.visible
        Layout.alignment: Qt.AlignVCenter
        // The widget's own width (it changes with its text), capped by its
        // maxWidth if it has one. Not item.width: the Loader sets that to its
        // own size, so it would stay at the first value.
        readonly property real slotWidth: shown ? Math.min(item.implicitWidth, item.maxWidth ?? Infinity) : 0
        Layout.preferredWidth: slotWidth
        Layout.minimumWidth: slotWidth
        Layout.maximumWidth: slotWidth
        Layout.preferredHeight: shown ? item.implicitHeight : 0
        Layout.leftMargin: shown && index > 0 ? Theme.spacing : 0
        sourceComponent: modelData.widget ? bar.widgets[modelData.widget] : modelData.group ? pluginGroup : undefined
        // Set once, not bound: an empty `source` next to sourceComponent would unload it.
        Component.onCompleted: if (modelData.plugin) source = "file://" + modelData.plugin.dir + "/BarWidget.qml"

        // Plugin bar widgets get `plugin` (its Main.qml, or null), `settings` and `bar`.
        onLoaded: if (modelData.group) {
          item.group = modelData.group;
          item.plugins = modelData.plugins;
          item.bar = bar;
        } else if (modelData.plugin) {
          const id = modelData.plugin.id;
          item.plugin = Qt.binding(() => Plugins.instances[id] ?? null);
          item.settings = Qt.binding(() => slot.modelData.plugin.settings || {});
          item.bar = bar;
        }
        onStatusChanged: if (status === Loader.Error && modelData.plugin) console.warn(`plugin ${modelData.plugin.id}: BarWidget.qml failed to load`)
      }
    }
  }

  Section {
    anchors.left: parent.left
    anchors.leftMargin: 8
    anchors.verticalCenter: parent.verticalCenter
    names: bar.list(bar.layout.left)
  }

  // Center: with a clock, the clock sits in the middle and the rest hangs off
  // its sides. Without one, the whole row is centered.
  Section {
    id: middle
    anchors.centerIn: parent
    names: bar.clockAt >= 0 ? ["clock"] : bar.centerList
  }
  Section {
    visible: bar.clockAt > 0
    anchors.right: middle.left
    anchors.rightMargin: Theme.spacing
    anchors.verticalCenter: parent.verticalCenter
    names: bar.clockAt > 0 ? bar.centerList.slice(0, bar.clockAt) : []
  }
  Section {
    visible: bar.clockAt >= 0 && bar.clockAt < bar.centerList.length - 1
    anchors.left: middle.right
    anchors.leftMargin: Theme.spacing
    anchors.verticalCenter: parent.verticalCenter
    names: bar.clockAt >= 0 ? bar.centerList.slice(bar.clockAt + 1) : []
  }

  Section {
    anchors.right: parent.right
    anchors.rightMargin: 12
    anchors.verticalCenter: parent.verticalCenter
    names: bar.list(bar.layout.right)
  }
}
