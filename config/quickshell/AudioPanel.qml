// Audio panel under the bar's volume icon (click it, SUPER+CTRL+A, or
// `qs ipc call audio toggle`). Esc or a click outside closes it.
//   Output / Input   volume, mute, which device is the default
//   Apps             volume per playing app
// Uses Quickshell.Services.Pipewire.
//
// Repeaters get plain { id, name } rows, never PwNode objects: PipeWire deletes
// nodes abruptly and a delegate holding a dead node crashes the shell. Each
// delegate looks its node up instead.

import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts
import "ui"

Scope {
  id: root

  readonly property bool open: Panels.audio
  readonly property var nodes: Pipewire.nodes ? Pipewire.nodes.values : []

  readonly property var sinks: nodes.filter(n => n && n.isSink && !n.isStream && !n.name.startsWith("v4l2_"))
  // Real audio inputs only: cameras show up as (video) sources too.
  readonly property var sources: nodes.filter(n => n && !n.isSink && !n.isStream
      && (n.audio || String(n.type).includes("Audio"))
      && !n.name.startsWith("v4l2_") && !n.name.startsWith("libcamera"))
  readonly property var streams: nodes.filter(n => n && n.isStream && n.isSink)

  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var source: Pipewire.defaultAudioSource

  PwObjectTracker {
    objects: root.open ? root.sinks.concat(root.sources).concat(root.streams) : []
  }
  PwObjectTracker { objects: [root.sink, root.source].filter(n => n) }

  function rows(list) {
    return list.map(n => ({ id: n.id, name: n.name }));
  }

  function find(row) {
    for (const n of root.nodes) {
      if (n && n.id === row.id && n.name === row.name) return n;
    }
    return null;
  }

  function deviceLabel(n) {
    return n ? (n.description || n.nickname || n.name) : "";
  }

  function streamLabel(n) {
    if (!n) return "";
    const p = n.properties || {};
    return p["application.name"] || n.description || p["media.name"] || n.name;
  }

  function percent(n) {
    return n && n.audio ? Math.round(n.audio.volume * 100) : 0;
  }

  // Volume row: mute button, slider, percentage.
  component VolumeRow: RowLayout {
    id: vrow
    property var node: null
    property string icon: ""
    property string mutedIcon: ""
    readonly property bool muted: vrow.node?.audio?.muted ?? false

    Layout.fillWidth: true
    Layout.leftMargin: 10
    Layout.rightMargin: 10
    Layout.topMargin: 2
    Layout.bottomMargin: 4
    spacing: 10

    Text {
      textFormat: Text.PlainText
      text: vrow.muted ? vrow.mutedIcon : vrow.icon
      color: vrow.muted ? Theme.fgDark : Theme.accent
      font.family: Theme.font
      font.pixelSize: 16
      Layout.preferredWidth: 18
      MouseArea {
        anchors.fill: parent
        anchors.margins: -4
        cursorShape: Qt.PointingHandCursor
        onClicked: if (vrow.node?.audio) vrow.node.audio.muted = !vrow.node.audio.muted
      }
    }

    Slider {
      Layout.fillWidth: true
      value: vrow.node?.audio?.volume ?? 0
      dim: vrow.muted
      onMoved: v => { if (vrow.node?.audio) vrow.node.audio.volume = v; }
    }

    Text {
      textFormat: Text.PlainText
      text: root.percent(vrow.node) + "%"
      color: Theme.fgDark
      font.family: Theme.font
      font.pixelSize: 12
      horizontalAlignment: Text.AlignRight
      Layout.preferredWidth: 36
    }
  }

  // Default device picker, shown when there is more than one device.
  component DeviceList: ColumnLayout {
    id: dlist
    property var devices: []
    property var current: null
    property string icon: ""
    signal chosen(var node)

    Layout.fillWidth: true
    spacing: 0
    visible: dlist.devices.length > 1

    Repeater {
      model: root.rows(dlist.devices)

      PanelRow {
        required property var modelData
        readonly property var node: root.find(modelData)
        icon: dlist.icon
        text: root.deviceLabel(node)
        active: node !== null && node === dlist.current
        detail: active ? "Default" : ""
        onClicked: if (node) dlist.chosen(node)
      }
    }
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      required property var modelData

      screen: modelData
      visible: root.open && Hyprland.focusedMonitor?.name === modelData.name
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"

      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: "audio-panel"

      onVisibleChanged: if (visible) keys.forceActiveFocus()

      Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Panels.audio = false
      }

      MouseArea {
        anchors.fill: parent
        onClicked: Panels.audio = false
      }

      Rectangle {
        anchors { top: parent.top; right: parent.right; topMargin: Theme.barHeight + 6; rightMargin: 8 }
        width: 400
        height: Math.min(content.implicitHeight + 24, parent.height - Theme.barHeight - 40)
        color: Theme.bg
        border.color: Theme.accent
        border.width: 2

        MouseArea { anchors.fill: parent } // keep clicks inside from closing the panel

        Flickable {
          anchors { fill: parent; margins: 12 }
          contentHeight: content.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds

          ColumnLayout {
            id: content
            width: parent.width
            spacing: 2

            // ---- Output ----
            SectionHeader {
              icon: "󰓃"
              title: "Output"
              showToggle: false
              action: root.deviceLabel(root.sink)
            }
            VolumeRow {
              node: root.sink
              icon: "󰕾"
              mutedIcon: "󰝟"
            }
            DeviceList {
              devices: root.sinks
              current: root.sink
              icon: "󰓃"
              onChosen: node => Pipewire.preferredDefaultAudioSink = node
            }

            Rectangle { Layout.fillWidth: true; Layout.topMargin: 6; implicitHeight: 1; color: Theme.muted }

            // ---- Input ----
            SectionHeader {
              icon: "󰍬"
              title: "Input"
              showToggle: false
              action: root.deviceLabel(root.source)
            }
            VolumeRow {
              visible: root.source !== null
              node: root.source
              icon: "󰍬"
              mutedIcon: "󰍭"
            }
            DeviceList {
              devices: root.sources
              current: root.source
              icon: "󰍬"
              onChosen: node => Pipewire.preferredDefaultAudioSource = node
            }

            // ---- Apps ----
            Rectangle { visible: root.streams.length > 0; Layout.fillWidth: true; Layout.topMargin: 6; implicitHeight: 1; color: Theme.muted }

            SectionHeader {
              visible: root.streams.length > 0
              icon: "󰎆"
              title: "Apps"
              showToggle: false
            }

            Repeater {
              model: root.rows(root.streams)

              ColumnLayout {
                id: app
                required property var modelData
                readonly property var node: root.find(modelData)
                Layout.fillWidth: true
                spacing: 0

                Text {
                  textFormat: Text.PlainText
                  text: root.streamLabel(app.node)
                  color: Theme.fg
                  font.family: Theme.font
                  font.pixelSize: 12
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                  Layout.leftMargin: 38
                  Layout.rightMargin: 10
                }
                VolumeRow {
                  node: app.node
                  icon: "󰕾"
                  mutedIcon: "󰝟"
                }
              }
            }

            // ---- Footer ----
            Rectangle { Layout.fillWidth: true; Layout.topMargin: 6; implicitHeight: 1; color: Theme.muted }

            PanelRow {
              icon: "󰒓"
              text: "Advanced audio settings (wiremix)"
              dim: true
              onClicked: {
                Panels.audio = false;
                Quickshell.execDetached(["uwsm-app", "--", "tui-float", "wiremix"]);
              }
            }
          }
        }
      }
    }
  }
}
