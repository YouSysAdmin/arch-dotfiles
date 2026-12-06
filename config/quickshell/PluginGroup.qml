// One bar icon for a group of plugins (Plugins.qml, "Groups"). With one plugin
// of the group available, that plugin's own BarWidget.qml shows as usual. With
// more, one icon (the first plugin's): bright while any of them is on, yellow
// when one is busy or warns, red on an error; a number when more than one is on.
//   left click: the panel opened last (tabs in it switch to the others)

import QtQuick
import QtQuick.Layouts

Item {
  id: root

  // Set by the bar.
  property string group: ""
  property var plugins: []   // the group's entries from Plugins.list
  property var bar: null

  readonly property var ids: Plugins.members(group)
  readonly property bool single: ids.length === 1
  readonly property var statuses: ids.map(id => Plugins.statusOf(id))
  readonly property int onCount: statuses.filter(s => s !== "off").length
  readonly property bool anyOpen: ids.some(id => Plugins.instances[id]?.open === true)
  readonly property string lead: ids.length > 0 ? ids[0] : ""

  visible: ids.length > 0
  implicitWidth: single ? (inner.item && inner.item.visible ? inner.item.implicitWidth : 0) : row.implicitWidth
  implicitHeight: Theme.barHeight

  // One plugin: its own widget.
  Loader {
    id: inner
    anchors.fill: parent
    active: root.single
    readonly property var entry: root.single ? root.plugins.find(p => p.id === root.lead && p.bar) ?? null : null
    source: entry ? "file://" + entry.dir + "/BarWidget.qml" : ""
    onLoaded: {
      const id = entry.id;
      item.plugin = Qt.binding(() => Plugins.instances[id] ?? null);
      item.settings = Qt.binding(() => inner.entry?.settings || {});
      item.bar = root.bar;
    }
  }

  // Several: one icon for all.
  RowLayout {
    id: row
    visible: !root.single
    anchors.centerIn: parent
    spacing: 2

    Text {
      textFormat: Text.PlainText
      text: String(Plugins.instances[root.lead]?.icon || "󰖂")
      color: root.anyOpen ? Theme.accent
        : root.statuses.includes("error") ? Theme.red
        : root.statuses.includes("warning") || root.statuses.includes("busy") ? Theme.yellow
        : root.onCount > 0 ? Theme.fg
        : Theme.fgDark
      font.family: Theme.font
      font.pixelSize: Theme.fontSize
    }

    Text {
      visible: root.onCount > 1
      textFormat: Text.PlainText
      text: String(root.onCount)
      color: Theme.fgDark
      font.family: Theme.font
      font.pixelSize: Math.round(Theme.fontSize * 0.75)
      Layout.alignment: Qt.AlignTop
      Layout.topMargin: Math.round(Theme.barHeight * 0.2)
    }
  }

  MouseArea {
    anchors.fill: parent
    anchors.margins: -4
    enabled: !root.single
    cursorShape: Qt.PointingHandCursor
    onClicked: {
      const open = root.ids.find(id => Plugins.instances[id]?.open === true);
      if (open) { Plugins.instances[open].open = false; return; }
      const last = Plugins.lastOpened[root.group];
      const id = root.ids.includes(last) ? last : root.lead;
      if (Plugins.instances[id]) Plugins.instances[id].open = true;
    }
  }
}
