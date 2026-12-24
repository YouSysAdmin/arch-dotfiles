// Bar layout editor for the settings panel (field type "bar"): the widgets in
// the left, center and right areas, the hidden ones (off the bar, the rest of
// the feature keeps working) and the disabled ones (off entirely: a plugin
// isn't loaded). Click a widget to pick it, then move it within its area, to
// another area, out of the bar, or turn it off.
//
// "plugins" stands for every plugin not placed, hidden or disabled on its own;
// those are shown right after it (dimmed) and can be picked and moved too.
// value: { left: [...], center: [...], right: [...], hidden: [...], disabled: [...] };
// names: every widget name. installed: those plus the plugins that are off, which
// aren't shown but keep their place.

import QtQuick
import QtQuick.Layouts
import ".."

ColumnLayout {
  id: root

  property var value: ({})
  property var names: []
  property var installed: names
  signal edited(var value)

  readonly property var areas: [
    { id: "left", label: "Left" },
    { id: "center", label: "Center" },
    { id: "right", label: "Right" },
    { id: "hidden", label: "Hidden" },
    { id: "disabled", label: "Disabled" },
  ]
  // Areas a widget can be ordered in.
  readonly property var placed: ["left", "center", "right"]
  property string picked: ""

  // Lists from a Repeater's model arrive as Qt sequences, not JS arrays: copy
  // anything array-like (Util.list takes only real arrays). A string is no list.
  function list(x) {
    return x && typeof x !== "string" && typeof x.length === "number" ? Array.from(x).map(String) : [];
  }
  // What's stored. Only known names: a plugin that's no longer installed drops out.
  readonly property var stored: {
    const known = list(installed);
    const out = {};
    for (const a of ["left", "center", "right", "hidden", "disabled"]) out[a] = list(value[a]).filter(n => known.includes(n));
    return out;
  }
  // Plugins the "plugins" entry shows (not listed anywhere on their own).
  readonly property var covered: {
    const s = stored, used = s.left.concat(s.center, s.right, s.hidden, s.disabled);
    if (!used.includes("plugins")) return [];
    return list(names).filter(n => n.startsWith("plugin:") && !used.includes(n));
  }
  // What each area shows: the stored lists, covered plugins after "plugins",
  // and in Hidden also every other name not listed.
  readonly property var lists: {
    const shown = list(names), s = {}, out = {};
    for (const a in stored) s[a] = stored[a].filter(n => shown.includes(n));
    for (const a of ["left", "center", "right", "disabled"]) {
      const i = s[a].indexOf("plugins");
      out[a] = i < 0 ? s[a].slice() : s[a].slice(0, i + 1).concat(covered, s[a].slice(i + 1));
    }
    const used = s.left.concat(s.center, s.right, s.disabled, covered);
    out.hidden = s.hidden.concat(list(names).filter(n => !used.includes(n) && !s.hidden.includes(n)));
    return out;
  }
  readonly property string pickedArea: picked === "" ? ""
      : areas.map(a => a.id).find(a => lists[a].includes(picked)) || ""
  readonly property bool pickedCovered: covered.includes(picked)

  function copy() {
    const s = stored, out = {};
    for (const a of ["left", "center", "right", "hidden", "disabled"]) out[a] = s[a].slice();
    return out;
  }
  function emit(next) {
    // Hidden: only plugins need to be listed (to keep "plugins" from showing them).
    next.hidden = next.hidden.filter(n => n.startsWith("plugin:"));
    root.edited(next);
  }
  // Earlier (-1) or later (+1) within its area.
  function shift(delta) {
    const a = pickedArea;
    if (!placed.includes(a) || pickedCovered) return;
    const next = copy();
    const l = next[a], i = l.indexOf(picked), shown = list(names);
    let j = i + delta;
    while (j >= 0 && j < l.length && !shown.includes(l[j])) j += delta;
    if (j < 0 || j >= l.length) return;
    l[i] = l[j];
    l[j] = picked;
    emit(next);
  }
  // To the end of another area ("hidden" takes it off the bar, "disabled" turns it off).
  function moveTo(area) {
    if (picked === "" || area === pickedArea) return;
    const next = copy();
    for (const a of ["left", "center", "right", "hidden", "disabled"]) next[a] = next[a].filter(n => n !== picked);
    next[area].push(picked);
    emit(next);
  }

  function label(name) {
    return name === "plugins" ? "plugins (others)" : name.startsWith("plugin:") ? name.slice(7) : name;
  }

  spacing: 6

  Repeater {
    model: root.areas

    RowLayout {
      id: area
      required property var modelData
      Layout.fillWidth: true
      spacing: 8

      Text {
        textFormat: Text.PlainText
        Layout.preferredWidth: 56
        Layout.alignment: Qt.AlignTop
        Layout.topMargin: 5
        text: area.modelData.label
        color: Theme.fgDark
        font.family: Theme.font
        font.pixelSize: 11
      }

      Flow {
        // Take the row's remaining width and wrap, rather than its own one-line width.
        Layout.fillWidth: true
        Layout.preferredWidth: 0
        spacing: 4

        Repeater {
          model: root.lists[area.modelData.id]

          Rectangle {
            id: chip
            required property string modelData
            readonly property bool isPicked: root.picked === modelData
            implicitWidth: chipText.implicitWidth + 16
            implicitHeight: 24
            color: isPicked ? Theme.accent : chipArea.containsMouse ? Theme.selection : Theme.bgLight
            border.width: 1
            border.color: isPicked ? Theme.accent : Theme.muted
            opacity: (!root.placed.includes(area.modelData.id) || root.covered.includes(modelData)) && !isPicked ? 0.6 : 1

            Text {
              id: chipText
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: root.label(chip.modelData)
              font.strikeout: area.modelData.id === "disabled"
              color: chip.isPicked ? Theme.bg : Theme.fg
              font.family: Theme.font
              font.pixelSize: 11
            }
            MouseArea {
              id: chipArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.picked = chip.isPicked ? "" : chip.modelData
            }
          }
        }

        Text {
          textFormat: Text.PlainText
          visible: root.lists[area.modelData.id].length === 0
          height: 24
          verticalAlignment: Text.AlignVCenter
          text: "none"
          color: Theme.muted
          font.family: Theme.font
          font.pixelSize: 11
        }
      }
    }
  }

  // Moves for the picked widget.
  RowLayout {
    Layout.fillWidth: true
    Layout.leftMargin: 64
    spacing: 4
    enabled: root.picked !== ""
    opacity: enabled ? 1 : 0.4

    component Move: Rectangle {
      id: move
      property string text: ""
      property bool active: true
      signal clicked()
      implicitWidth: moveText.implicitWidth + 16
      implicitHeight: 24
      color: moveArea.containsMouse && active ? Theme.selection : "transparent"
      border.width: 1
      border.color: Theme.muted
      opacity: active ? 1 : 0.35
      Text {
        id: moveText
        textFormat: Text.PlainText
        anchors.centerIn: parent
        text: move.text
        color: Theme.fg
        font.family: Theme.font
        font.pixelSize: 11
      }
      MouseArea {
        id: moveArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: if (move.active) move.clicked()
      }
    }

    readonly property var inArea: root.placed.includes(root.pickedArea) && !root.pickedCovered ? root.lists[root.pickedArea].filter(n => !root.covered.includes(n)) : []
    Move { text: "󰁍 Earlier"; active: parent.inArea.indexOf(root.picked) > 0; onClicked: root.shift(-1) }
    Move { text: "Later 󰁔"; active: parent.inArea.indexOf(root.picked) >= 0 && parent.inArea.indexOf(root.picked) < parent.inArea.length - 1; onClicked: root.shift(1) }
    Item { Layout.preferredWidth: 8 }
    Repeater {
      model: root.areas
      Move {
        required property var modelData
        text: modelData.id === "hidden" ? "Hide" : modelData.id === "disabled" ? "Disable" : "To " + modelData.label.toLowerCase()
        active: root.pickedArea !== modelData.id
        onClicked: root.moveTo(modelData.id)
      }
    }
    Item { Layout.fillWidth: true }
  }
}
