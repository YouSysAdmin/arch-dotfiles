// One bar icon for a group of plugins (Plugins.qml, "Groups"). With one plugin
// of the group available, that plugin's own BarWidget.qml shows as usual. With
// more, one icon (of the first plugin that's on, else the first's): bright while
// any of them is on, yellow when one is busy, red on an error, a yellow dot when
// one warns (a warning doesn't hide whether something is on); a number when more
// than one is on.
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
  // Whose icon stands for the group.
  readonly property string shown: ids.find((id, i) => statuses[i] !== "off") ?? lead

  visible: ids.length > 0
  implicitWidth: single ? (inner.item && inner.item.visible ? inner.item.implicitWidth : 0) : row.implicitWidth
  implicitHeight: Theme.barHeight

  // One plugin: its own widget.
  Loader {
    id: inner
    anchors.fill: parent
    active: root.single
    readonly property var entry: root.single ? root.plugins.find(p => p.id === root.lead && p.bar) ?? null : null
    source: entry ? Util.fileUrl(entry.dir + "/BarWidget.qml") : ""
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
      text: String(Plugins.instances[root.shown]?.icon || "󰖂")
      color: root.anyOpen ? Theme.accent
        : root.statuses.includes("error") ? Theme.red
        : root.statuses.includes("busy") ? Theme.yellow
        : root.onCount > 0 ? Theme.fg
        : Theme.fgDark
      font.family: Theme.font
      font.pixelSize: Theme.fontSize

      Rectangle {
        visible: root.statuses.includes("warning")
        width: Math.max(4, Math.round(Theme.fontSize * 0.35))
        height: width
        radius: width / 2
        color: Theme.yellow
        border.width: 1
        border.color: Theme.bg
        anchors { right: parent.right; top: parent.top; rightMargin: -2; topMargin: Math.round(parent.height * 0.1) }
      }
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
