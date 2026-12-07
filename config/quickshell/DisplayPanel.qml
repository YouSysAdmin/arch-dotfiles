// Display panel under the bar's monitor icon (click it, SUPER+CTRL+D, or
// `qs ipc call display toggle`). Esc or a click outside closes it.
// Night light on/off (Nightlight.qml). With more than one monitor connected:
// the arrangement (extend, mirror, only one side on; in extend, where each other
// monitor sits), remembered per set of monitors by hypr/monitors.lua
// (set_layout, state in $XDG_RUNTIME_DIR/hypr-layout.json). Then one monitor at
// a time (buttons pick which; first the one the panel opened on):
//   refresh rate   the rates it offers at its current resolution. For this session
//                  (set_refresh in hypr/monitors.lua)
//   scale          scales that divide its resolution evenly. Kept across reboots
//                  until "Default" goes back to monitors.scale in hypr/settings.lua
//                  (set_scale in hypr/monitors.lua)
//   colors         on wide-gamut monitors without a color profile: sRGB or the
//                  gamut from their EDID (set_color in hypr/monitors.lua)
//   VRR            on monitors that can do it: off, always, fullscreen only
//                  (set_vrr in hypr/monitors.lua; the choice comes back in
//                  hypr-layout.json)
//   HDR            on monitors that report it: on/off, and how SDR content looks
//                  meanwhile (white in nits, saturation). Remembered per model
//                  (set_hdr in hypr/monitors.lua)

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

  // { name, description, mode, rates, refresh, scales, scale, picked,
  //   hdr (supported), hdrOn, sdrNits, sdrSaturation, edid (colors from EDID) }
  property var monitors: []

  // Scale buttons: candidates kept when the logical size comes out whole
  // (Hyprland rejects others) and at least 960 px wide.
  readonly property var scaleCandidates: [1, 1.25, 1.5, 1.6, 1.75, 2, 2.5, 3]

  readonly property string scaleDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/hypr-monitors"

  // The monitor whose settings are shown (one at a time, so the panel stays
  // short with any number of them): the one the panel opened on, until
  // another is picked.
  property string selected: ""
  readonly property string current: monitors.some(m => m.name === selected) ? selected : (monitors[0]?.name ?? "")
  onOpenChanged: if (open) {
    selected = Hyprland.focusedMonitor?.name ?? "";
    refresh();
  }

  // The arrangement for the monitors connected now, written by hypr/monitors.lua.
  property var layout: ({ monitors: [] })
  readonly property var layoutMonitors: layout.monitors || []
  readonly property bool multi: layoutMonitors.length > 1
  readonly property bool hasInternal: layoutMonitors.some(m => m.internal)
  FileView {
    path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/hypr-layout.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try { root.layout = JSON.parse(text()); } catch (e) {}
      root.refresh();
    }
  }

  // A Lua string literal for a monitor id (a model name: outside data).
  function luaStr(s) {
    return '"' + String(s).replace(/\\/g, "\\\\").replace(/"/g, '\\"')
        .replace(/[\x00-\x1f\x7f]/g, c => "\\" + String(c.charCodeAt(0)).padStart(3, "0")) + '"';
  }
  function setLayout(mode, id, side) {
    const pos = {};
    for (const m of root.layoutMonitors) pos[m.id] = m.position;
    if (id !== undefined) pos[id] = side;
    const entries = Object.keys(pos).filter(k => pos[k]).map(k => `[${luaStr(k)}] = ${luaStr(pos[k])}`);
    root.dispatch(`set_layout(${luaStr(mode)}, { ${entries.join(", ")} })`);
  }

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
          hdr: m.hardwareDetails?.hdr === true,
          hdrOn: String(m.colorManagementPreset || "").startsWith("hdr"),
          edid: m.colorManagementPreset === "edid",
          sdrNits: Number(m.sdrMaxLuminance) || 200,
          sdrSaturation: Number(m.sdrSaturation) || 1,
        };
      });
    } catch (e) {}
    root.monitors = list;
  }

  // One change at a time: a click while one runs waits for its turn.
  property var queued: []
  Process {
    id: apply
    onExited: {
      if (root.queued.length > 0) {
        const lua = root.queued[0];
        root.queued = root.queued.slice(1);
        root.dispatch(lua);
      } else {
        root.refresh();
      }
    }
  }

  function dispatch(lua) {
    if (apply.running) { root.queued = root.queued.concat([lua]); return; }
    apply.command = ["hyprctl", "dispatch", `function() ${lua} end`];
    apply.running = true;
  }
  function num(x) {
    return isFinite(Number(x)) ? String(Number(x)) : "nil";
  }

  function hhmm(min) {
    return `${String(Math.floor(min / 60)).padStart(2, "0")}:${String(min % 60).padStart(2, "0")}`;
  }

  // Whole Hz, unless another rate rounds the same (29.97 and 30 Hz).
  function rateLabel(r, rates) {
    const twin = rates.some(x => x !== r && Math.round(x) === Math.round(r));
    return twin ? `${r.toFixed(2)} Hz` : `${Math.round(r)} Hz`;
  }

  function scaleLabel(s) {
    return (Math.round(s * 100) / 100) + "×";
  }

  // From hypr-layout.json: wide gamut (EDID) and no color profile.
  function wideChoice(name) {
    const m = root.layoutMonitors.find(x => x.name === name);
    return !!m && m.wide === true && m.icc !== true;
  }
  // VRR mode for the panel (from hypr-layout.json): 0, 1, 2, or -1 when the
  // monitor can't do it.
  function vrrOf(name) {
    const m = root.layoutMonitors.find(x => x.name === name);
    return m && typeof m.vrr === "number" ? m.vrr : -1;
  }
  // Output names come from Hyprland (outside data): always through luaStr().
  function setVrr(name, mode) {
    if ([0, 1, 2].includes(mode)) root.dispatch(`set_vrr(${luaStr(name)}, ${mode})`);
  }

  function setColor(name, wide) {
    root.dispatch(`set_color(${luaStr(name)}, ${!!wide})`);
  }

  function setHdr(name, on, nits, saturation) {
    const n = x => x === undefined ? "nil" : root.num(Math.round(x * 100) / 100);
    root.dispatch(`set_hdr(${luaStr(name)}, ${!!on}, ${n(nits)}, ${n(saturation)})`);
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
            spacing: 6

            SectionHeader {
              icon: "󰖔"
              title: "Night light"
              checked: Nightlight.active
              action: Nightlight.manualValid && Nightlight.schedule ? "Back to schedule" : ""
              onActionClicked: Nightlight.clear()
              onToggled: Nightlight.toggle()
            }
            Caption {
              Layout.topMargin: -4
              text: (Nightlight.schedule
                  ? `${root.hhmm(Nightlight.startMin)}–${root.hhmm(Nightlight.stopMin)}`
                  : "Not scheduled") + `  ·  ${Nightlight.temperature} K  ·  SUPER+CTRL+M`
            }
            Rectangle { Layout.fillWidth: true; Layout.topMargin: 4; implicitHeight: 1; color: Theme.muted }

            // Arrangement, with more than one monitor.
            ColumnLayout {
              visible: root.multi
              Layout.fillWidth: true
              spacing: 6

              SectionHeader {
                icon: "󰍺"
                title: "Arrangement"
                checked: true
                showToggle: false
              }
              Caption {
                Layout.topMargin: -4
                text: "Remembered for these monitors"
              }
              Segmented {
                options: [{ label: "Extend", value: "extend" }, { label: "Mirror", value: "mirror" }]
                    .concat(root.hasInternal ? [{ label: "External", value: "external" }, { label: "Laptop", value: "internal" }] : [])
                current: root.layout.mode
                onChosen: value => root.setLayout(value)
              }

              // In extend: where each other monitor sits, next to the main one.
              Repeater {
                model: root.layout.mode === "extend" ? root.layoutMonitors.filter(m => m.name !== root.layout.main) : []
                ColumnLayout {
                  id: other
                  required property var modelData
                  Layout.fillWidth: true
                  spacing: 4
                  Caption {
                    text: `${other.modelData.name} · ${other.modelData.id}`
                    elide: Text.ElideRight
                  }
                  Segmented {
                    options: [{ label: "Left", value: "left" }, { label: "Right", value: "right" },
                              { label: "Above", value: "above" }, { label: "Below", value: "below" }]
                    current: other.modelData.position
                    onChosen: value => root.setLayout("extend", other.modelData.id, value)
                  }
                }
              }

              Rectangle { Layout.fillWidth: true; Layout.topMargin: 4; implicitHeight: 1; color: Theme.muted }
            }

            // One monitor at a time: pick which.
            Segmented {
              visible: root.monitors.length > 1
              options: root.monitors.map(m => ({ label: m.name, value: m.name }))
              current: root.current
              onChosen: value => root.selected = value
            }

            Repeater {
              model: root.monitors.filter(m => m.name === root.current)

              ColumnLayout {
                id: mon
                required property var modelData
                Layout.fillWidth: true
                spacing: 6


                SectionHeader {
                  icon: mon.modelData.name.startsWith("eDP") ? "󰌢" : "󰍹"
                  title: mon.modelData.name
                  checked: true
                  showToggle: false
                  action: mon.modelData.picked ? "Default scale" : ""
                  onActionClicked: root.dispatch(`set_scale(${root.luaStr(mon.modelData.name)}, nil)`)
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
                  options: mon.modelData.rates.map(r => ({ label: root.rateLabel(r, mon.modelData.rates), value: r }))
                  current: mon.modelData.refresh
                  onChosen: value => root.dispatch(`set_refresh(${root.luaStr(mon.modelData.name)}, ${root.num(value)})`)
                }

                Caption {
                  text: "Scale"
                }
                Segmented {
                  options: mon.modelData.scales.map(s => ({ label: root.scaleLabel(s), value: s }))
                  current: mon.modelData.scale
                  onChosen: value => root.dispatch(`set_scale(${root.luaStr(mon.modelData.name)}, ${root.num(value)})`)
                }

                Caption {
                  visible: root.vrrOf(mon.modelData.name) >= 0
                  text: "Variable refresh rate"
                }
                Segmented {
                  visible: root.vrrOf(mon.modelData.name) >= 0
                  options: [{ label: "Off", value: 0 }, { label: "Fullscreen", value: 2 }, { label: "Always", value: 1 }]
                  current: root.vrrOf(mon.modelData.name)
                  onChosen: value => root.setVrr(mon.modelData.name, value)
                }

                Caption {
                  visible: root.wideChoice(mon.modelData.name) && !mon.modelData.hdrOn
                  text: "Colors"
                }
                Segmented {
                  visible: root.wideChoice(mon.modelData.name) && !mon.modelData.hdrOn
                  options: [{ label: "sRGB", value: false }, { label: "Wide (EDID)", value: true }]
                  current: mon.modelData.edid
                  onChosen: value => root.setColor(mon.modelData.name, value)
                }

                Caption {
                  visible: mon.modelData.hdr
                  text: "HDR"
                }
                Segmented {
                  visible: mon.modelData.hdr
                  options: [{ label: "Off", value: false }, { label: "On", value: true }]
                  current: mon.modelData.hdrOn
                  onChosen: value => root.setHdr(mon.modelData.name, value)
                }
                SliderRow {
                  visible: mon.modelData.hdr && mon.modelData.hdrOn
                  label: "SDR white"
                  value: mon.modelData.sdrNits
                  min: 80
                  max: 400
                  step: 10
                  decimals: 0
                  onChosen: v => root.setHdr(mon.modelData.name, true, v, undefined)
                }
                SliderRow {
                  visible: mon.modelData.hdr && mon.modelData.hdrOn
                  label: "SDR saturation"
                  value: mon.modelData.sdrSaturation
                  min: 0.5
                  max: 1.5
                  onChosen: v => root.setHdr(mon.modelData.name, true, undefined, v)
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
}
