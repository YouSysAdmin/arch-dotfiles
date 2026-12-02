// Display panel under the bar's monitor icon (click it, SUPER+CTRL+D, or
// `qs ipc call display toggle`). Esc or a click outside closes it.
// For every monitor:
//   refresh rate   the rates it offers at its current resolution. For this session
//                  (set_refresh in hypr/monitors.lua)
//   scale          scales that divide its resolution evenly. Kept across reboots
//                  until "Default" goes back to monitors.scale in hypr/settings.lua
//                  (set_scale in hypr/monitors.lua)

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "ui"

Scope {
  id: root

  readonly property bool open: Panels.display

  // { name, description, mode, rates, refresh, scales, scale, picked }
  property var monitors: []

  // Scale buttons: candidates kept when the logical size comes out whole
  // (Hyprland rejects others) and at least 960 px wide.
  readonly property var scaleCandidates: [1, 1.25, 1.5, 1.6, 1.75, 2, 2.5, 3]

  readonly property string scaleDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/hypr-monitors"

  onOpenChanged: if (open) refresh()

  function refresh() {
    if (!read.running) read.running = true;
  }

  // Monitors, then the scales picked in this panel ("name=scale" lines).
  Process {
    id: read
    command: ["sh", "-c", 'hyprctl monitors -j; echo; echo ---; for f in "$1"/scale-*; do [ -f "$f" ] && echo "${f##*/scale-}=$(cat "$f")"; done', "sh", root.scaleDir]
    stdout: StdioCollector {
      onStreamFinished: root.parse(text)
    }
  }

  function parse(text) {
    const parts = text.split("\n---\n");
    const picked = {};
    for (const line of (parts[1] || "").split("\n")) {
      const i = line.indexOf("=");
      if (i > 0) picked[line.slice(0, i)] = parseFloat(line.slice(i + 1));
    }
    let list = [];
    try {
      list = JSON.parse(parts[0]).filter(m => !m.disabled).map(m => {
        const prefix = `${m.width}x${m.height}@`;
        const rates = [...new Set(m.availableModes
            .filter(mode => mode.startsWith(prefix))
            .map(mode => parseFloat(mode.slice(prefix.length))))].sort((a, b) => a - b);
        const whole = x => Math.abs(x - Math.round(x)) < 0.01;
        const scales = root.scaleCandidates.filter(s => whole(m.width / s) && whole(m.height / s) && m.width / s >= 960);
        if (!scales.some(s => Math.abs(s - m.scale) < 0.01)) scales.push(m.scale);
        scales.sort((a, b) => a - b);
        const nearest = (values, x) => values.reduce((best, v) => Math.abs(v - x) < Math.abs(best - x) ? v : best, values[0] || 0);
        return {
          name: m.name,
          description: [m.make, m.model].filter(s => s && s !== "Unknown").join(" ") || m.description,
          mode: `${m.width}×${m.height}`,
          rates: rates,
          refresh: nearest(rates, m.refreshRate),   // so its button lights up
          scales: scales,
          scale: nearest(scales, m.scale),
          picked: picked[m.name] !== undefined,
        };
      });
    } catch (e) {}
    root.monitors = list;
  }

  Process {
    id: apply
    onExited: root.refresh()
  }

  function dispatch(lua) {
    if (apply.running) return;
    apply.command = ["hyprctl", "dispatch", `function() ${lua} end`];
    apply.running = true;
  }

  function scaleLabel(s) {
    return (Math.round(s * 100) / 100) + "×";
  }

  // Small caption above a row of buttons.
  component Caption: Text {
    textFormat: Text.PlainText
    Layout.fillWidth: true
    Layout.leftMargin: 10
    Layout.topMargin: 2
    color: Theme.fgDark
    font.family: Theme.font
    font.pixelSize: 11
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
      WlrLayershell.namespace: "display-panel"

      onVisibleChanged: if (visible) keys.forceActiveFocus()

      Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Panels.display = false
      }

      MouseArea {
        anchors.fill: parent
        onClicked: Panels.display = false
      }

      Rectangle {
        anchors { top: parent.top; right: parent.right; topMargin: Theme.barHeight + 6; rightMargin: 8 }
        width: 360
        height: content.implicitHeight + 24
        color: Theme.bg
        border.color: Theme.accent
        border.width: 2

        MouseArea { anchors.fill: parent } // keep clicks inside from closing the panel

        ColumnLayout {
          id: content
          anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
          spacing: 6

          Repeater {
            model: root.monitors

            ColumnLayout {
              id: mon
              required property var modelData
              required property int index
              Layout.fillWidth: true
              spacing: 6

              Rectangle { visible: mon.index > 0; Layout.fillWidth: true; Layout.topMargin: 4; implicitHeight: 1; color: Theme.muted }

              SectionHeader {
                icon: mon.modelData.name.startsWith("eDP") ? "󰌢" : "󰍹"
                title: mon.modelData.name
                checked: true
                showToggle: false
                action: mon.modelData.picked ? "Default scale" : ""
                onActionClicked: root.dispatch(`set_scale("${mon.modelData.name}", nil)`)
              }

              Caption {
                Layout.topMargin: -4
                text: `${mon.modelData.description}  ·  ${mon.modelData.mode}`
                elide: Text.ElideRight
              }

              Caption {
                visible: mon.modelData.rates.length > 1
                text: "Refresh rate"
              }
              Segmented {
                visible: mon.modelData.rates.length > 1
                options: mon.modelData.rates.map(r => ({ label: `${Math.round(r)} Hz`, value: r }))
                current: mon.modelData.refresh
                onChosen: value => root.dispatch(`set_refresh("${mon.modelData.name}", ${value})`)
              }

              Caption {
                text: "Scale"
              }
              Segmented {
                options: mon.modelData.scales.map(s => ({ label: root.scaleLabel(s), value: s }))
                current: mon.modelData.scale
                onChosen: value => root.dispatch(`set_scale("${mon.modelData.name}", ${value})`)
              }
            }
          }

          Text {
            textFormat: Text.PlainText
            visible: root.monitors.length === 0
            Layout.leftMargin: 10
            text: "No monitors found."
            color: Theme.fgDark
            font.family: Theme.font
            font.pixelSize: 12
          }

          Item { implicitHeight: 2 }
        }
      }
    }
  }
}
