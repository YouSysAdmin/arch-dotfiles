// ASUS laptop settings through asusctl (asusd): `qs ipc call asus toggle`, or
// "ASUS" in the launcher (listed only when asusctl is installed). Esc or a
// click outside closes it.
//   Profiles        platform profile used on AC and on battery
//   Keyboard        backlight level and lighting effect (effects the keyboard
//                   supports, from /etc/asusd/aura_*.ron. Colors from the theme)
//   Firmware        asus-armoury attributes this model has (`asusctl armoury list`):
//                   switches and sliders. The GPU switches (dgpu_disable,
//                   gpu_mux_mode) are left to the battery panel's Graphics and
//                   gpu-mode.service, which switch them safely at shutdown.
// The battery charge limit stays in the battery panel.

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "ui"

Scope {
  id: root

  readonly property bool open: Panels.asus

  property var profiles: []        // e.g. ["Quiet", "Balanced", "Performance"]
  property string acProfile: ""
  property string batteryProfile: ""
  property string ledLevel: ""     // off, low, med, high
  property var effects: []         // aura modes the keyboard supports
  property string effect: ""
  property string ledColor: ""     // "rrggbb" of the current effect, "" if it has none
  property var attributes: []      // { name, kind: "bool"|"range", value, min, max, def }

  // Firmware attributes: labels, notes, and ones the panel leaves alone.
  readonly property var attributeInfo: ({
    boot_sound: { label: "Boot sound" },
    panel_overdrive: { label: "Panel overdrive", note: "faster pixel response" },
    ppt_pl1_spl: { label: "CPU sustained power", unit: "W" },
    ppt_pl2_sppt: { label: "CPU boost power", unit: "W" },
    ppt_pl3_fppt: { label: "CPU short boost power", unit: "W" },
    ppt_apu_sppt: { label: "APU boost power", unit: "W" },
    ppt_platform_sppt: { label: "Platform boost power", unit: "W" },
    nv_dynamic_boost: { label: "NVIDIA dynamic boost", unit: "W", note: "only while the dGPU is on" },
    nv_temp_target: { label: "NVIDIA temperature target", unit: "°C", note: "only while the dGPU is on" },
    mcu_powersave: { label: "MCU power saving", note: "lower draw when off or asleep" },
  })
  readonly property var skipped: ["dgpu_disable", "gpu_mux_mode", "egpu_enable", "charge_mode"]

  readonly property var effectLabels: ({
    Static: "Static", Breathe: "Breathe", RainbowCycle: "Rainbow", RainbowWave: "Wave", Pulse: "Pulse",
  })

  onOpenChanged: if (open) refresh()

  function refresh() {
    if (!read.running) read.running = true;
  }

  // Everything in one go, sections split by "---".
  Process {
    id: read
    command: ["sh", "-c", [
      "asusctl profile list 2>/dev/null", "echo ---",
      "asusctl profile get 2>/dev/null", "echo ---",
      "asusctl leds get 2>/dev/null", "echo ---",
      "cat /etc/asusd/aura_*.ron 2>/dev/null", "echo ---",
      "asusctl armoury list 2>/dev/null",
    ].join("; ")]
    stdout: StdioCollector {
      onStreamFinished: root.parse(text)
    }
  }

  function parse(text) {
    const p = text.split("---\n");
    root.profiles = (p[0] || "").split("\n").map(s => s.trim()).filter(s => /^\w+$/.test(s));
    root.acProfile = ((p[1] || "").match(/AC profile (\w+)/) || [])[1] || "";
    root.batteryProfile = ((p[1] || "").match(/Battery profile (\w+)/) || [])[1] || "";
    root.ledLevel = (((p[2] || "").match(/brightness: (\w+)/) || [])[1] || "").toLowerCase();

    const aura = p[3] || "";
    root.effect = (aura.match(/current_mode: (\w+)/) || [])[1] || "";
    root.effects = Object.keys(root.effectLabels).filter(m => new RegExp(`^\\s+${m}: \\(`, "m").test(aura));
    // colour1 of the current mode's block.
    const block = aura.split(new RegExp(`^\\s+${root.effect}: \\(`, "m"))[1] || "";
    const rgb = block.match(/colour1: \(\s*r: (\d+),\s*g: (\d+),\s*b: (\d+)/);
    root.ledColor = rgb ? rgb.slice(1, 4).map(n => (+n).toString(16).padStart(2, "0")).join("") : "";

    const attrs = [];
    const re = /^(\w+):\n\s+current: (.*)\n(?:\s+default: (\d+)\n)?/gm;
    let m;
    while ((m = re.exec((p[4] || "") + "\n")) !== null) {
      const name = m[1], cur = m[2].trim();
      if (root.skipped.includes(name)) continue;
      const range = cur.match(/^(\d+)\.\.\[(\d+)\]\.\.(\d+)$/);
      const list = cur.match(/^\[(.*)\]$/);
      if (range) {
        attrs.push({ name: name, kind: "range", min: +range[1], value: +range[2], max: +range[3], def: m[3] !== undefined ? +m[3] : null });
      } else if (list && /^\(?[01]\)?,\(?[01]\)?$/.test(list[1])) {
        attrs.push({ name: name, kind: "bool", value: list[1].includes("(1)") });
      }
    }
    root.attributes = attrs;
  }

  // One change at a time, then read everything back.
  Process {
    id: change
    onExited: root.refresh()
  }
  function run(args) {
    if (change.running) return;
    change.command = ["asusctl"].concat(args);
    change.running = true;
  }

  function hex(color) {
    return String(color).replace("#", "").slice(-6);
  }

  readonly property var colorEffects: ["Static", "Breathe", "Pulse"]

  // color: "rrggbb". By default the current color, else the theme accent's
  // hue at full saturation (LEDs wash out pastel colors).
  function setEffect(mode, color) {
    const accent = color || root.ledColor || root.hex(Qt.hsva(Math.max(0, Theme.accent.hsvHue), 1, 1, 1));
    const second = root.hex(Theme.bg);
    const args = {
      Static: ["aura", "effect", "static", "-c", accent],
      Breathe: ["aura", "effect", "breathe", "--colour", accent, "--colour2", second, "--speed", "med"],
      RainbowCycle: ["aura", "effect", "rainbow-cycle", "--speed", "med"],
      RainbowWave: ["aura", "effect", "rainbow-wave", "--direction", "right", "--speed", "med"],
      Pulse: ["aura", "effect", "pulse", "-c", accent],
    }[mode];
    if (args) run(args);
  }

  function info(name) {
    return root.attributeInfo[name] || { label: name.replace(/_/g, " ").replace(/^./, c => c.toUpperCase()) };
  }

  // Caption over a row of buttons.
  component Caption: Text {
    textFormat: Text.PlainText
    Layout.fillWidth: true
    Layout.leftMargin: 10
    Layout.topMargin: 2
    color: Theme.fgDark
    font.family: Theme.font
    font.pixelSize: 11
  }

  // Firmware attribute: label (and note) left, switch or slider right.
  component Attribute: RowLayout {
    id: attr
    required property var modelData
    readonly property var meta: root.info(modelData.name)
    property real current: modelData.value

    Layout.fillWidth: true
    Layout.leftMargin: 10
    Layout.rightMargin: 10
    Layout.topMargin: 3
    Layout.bottomMargin: 3
    spacing: 16

    ColumnLayout {
      Layout.fillWidth: true
      Layout.preferredWidth: 1   // take the space left, not the text's width
      spacing: 1
      Text {
        textFormat: Text.PlainText
        Layout.fillWidth: true
        elide: Text.ElideRight
        text: attr.meta.label
        color: Theme.fg
        font.family: Theme.font
        font.pixelSize: 13
      }
      Text {
        textFormat: Text.PlainText
        Layout.fillWidth: true
        elide: Text.ElideRight
        visible: text !== ""
        text: [attr.meta.note || "", attr.modelData.kind === "range" && attr.modelData.def !== null && attr.current !== attr.modelData.def
               ? `default: ${attr.modelData.def}${attr.meta.unit ? " " + attr.meta.unit : ""}` : ""].filter(s => s).join(" · ")
        color: Theme.fgDark
        font.family: Theme.font
        font.pixelSize: 11
      }
    }

    Text {
      textFormat: Text.PlainText
      visible: attr.modelData.kind === "range" && attr.modelData.def !== null && attr.modelData.value !== attr.modelData.def
      text: "Reset"
      color: resetArea.containsMouse ? Theme.accent : Theme.fgDark
      font.family: Theme.font
      font.pixelSize: 11
      MouseArea {
        id: resetArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.run(["armoury", "set", attr.modelData.name, String(attr.modelData.def)])
      }
    }

    Item {
      Layout.preferredWidth: 300
      implicitHeight: 22

      Toggle {
        visible: attr.modelData.kind === "bool"
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        checked: attr.modelData.value === true
        onToggled: root.run(["armoury", "set", attr.modelData.name, attr.modelData.value ? "0" : "1"])
      }

      RowLayout {
        visible: attr.modelData.kind === "range"
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
        spacing: 10

        function commit() {
          if (attr.current !== attr.modelData.value) root.run(["armoury", "set", attr.modelData.name, String(attr.current)]);
        }
        Timer { id: settle; interval: 600; onTriggered: parent.commit() }

        Slider {
          Layout.fillWidth: true
          value: attr.modelData.max > attr.modelData.min ? (attr.current - attr.modelData.min) / (attr.modelData.max - attr.modelData.min) : 0
          onMoved: v => { attr.current = Math.round(attr.modelData.min + v * (attr.modelData.max - attr.modelData.min)); settle.restart(); }
          onReleased: { settle.stop(); parent.commit(); }
        }
        Text {
          textFormat: Text.PlainText
          Layout.preferredWidth: 56
          horizontalAlignment: Text.AlignRight
          text: attr.current + (attr.meta.unit ? " " + attr.meta.unit : "")
          color: Theme.fgBright
          font.family: Theme.font
          font.pixelSize: 12
        }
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
      color: Qt.alpha(Theme.bgDarker, 0.6)

      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: "asus-panel"

      onVisibleChanged: if (visible) keys.forceActiveFocus()

      Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Panels.asus = false
      }

      MouseArea {
        anchors.fill: parent
        onClicked: Panels.asus = false
      }

      Rectangle {
        anchors.centerIn: parent
        width: Math.min(640, parent.width - 40)
        height: Math.min(content.implicitHeight + 24, parent.height * 0.85)
        color: Theme.bg
        border.color: Theme.accent
        border.width: 2

        MouseArea { anchors.fill: parent } // clicks inside don't close

        Flickable {
          anchors { fill: parent; margins: 12 }
          contentHeight: content.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds

          ColumnLayout {
            id: content
            width: parent.width
            spacing: 6

            // ---- Profiles ----
            SectionHeader {
              visible: root.profiles.length > 0
              icon: "󰓅"
              title: "Performance profile"
              checked: true
              showToggle: false
            }
            Caption { visible: root.profiles.length > 0; text: "On AC power" }
            Segmented {
              visible: root.profiles.length > 0
              options: root.profiles.map(p => ({ label: p, value: p }))
              current: root.acProfile
              onChosen: value => root.run(["profile", "set", "-a", value])
            }
            Caption { visible: root.profiles.length > 0; text: "On battery" }
            Segmented {
              visible: root.profiles.length > 0
              options: root.profiles.map(p => ({ label: p, value: p }))
              current: root.batteryProfile
              onChosen: value => root.run(["profile", "set", "-b", value])
            }

            // ---- Keyboard ----
            Rectangle { visible: root.ledLevel !== ""; Layout.fillWidth: true; Layout.topMargin: 4; implicitHeight: 1; color: Theme.muted }
            SectionHeader {
              visible: root.ledLevel !== ""
              icon: "󰌌"
              title: "Keyboard backlight"
              checked: true
              showToggle: false
            }
            Segmented {
              visible: root.ledLevel !== ""
              options: [
                { label: "Off", value: "off" },
                { label: "Low", value: "low" },
                { label: "Medium", value: "med" },
                { label: "High", value: "high" },
              ]
              current: root.ledLevel
              onChosen: value => root.run(["leds", "set", value])
            }
            Caption { visible: root.effects.length > 0; text: "Effect" }
            Segmented {
              visible: root.effects.length > 0
              options: root.effects.map(m => ({ label: root.effectLabels[m], value: m }))
              current: root.effect
              onChosen: value => root.setEffect(value)
            }

            // Color for Static / Breathe / Pulse. Keyboard LEDs wash out pastel
            // colors (a theme's red turns pink), so these are full-strength:
            // the theme accent's hue at full saturation, then plain colors, or any hex.
            Caption { visible: root.colorEffects.includes(root.effect); text: "Color" }
            RowLayout {
              visible: root.colorEffects.includes(root.effect)
              Layout.fillWidth: true
              Layout.leftMargin: 10
              Layout.rightMargin: 10
              spacing: 6

              Repeater {
                model: [Qt.hsva(Theme.accent.hsvHue < 0 ? 0 : Theme.accent.hsvHue, 1, 1, 1), "#ff0000", "#ff5000", "#ffc000", "#00ff00", "#00ffff", "#0000ff", "#ff00ff", "#ffffff"]
                Rectangle {
                  required property var modelData
                  readonly property string hex: root.hex(modelData)
                  implicitWidth: 28
                  implicitHeight: 28
                  color: modelData
                  border.width: hex === root.ledColor ? 3 : 1
                  border.color: hex === root.ledColor ? Theme.fgBright : Theme.muted
                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setEffect(root.effect, parent.hex)
                  }
                }
              }

              Item { Layout.fillWidth: true }

              Text {
                textFormat: Text.PlainText
                text: "#"
                color: Theme.fgDark
                font.family: Theme.font
                font.pixelSize: 13
              }
              Rectangle {
                implicitWidth: 90
                implicitHeight: 28
                color: Theme.bgLight
                border.color: hexInput.activeFocus ? Theme.accent : Theme.muted
                border.width: 1
                TextInput {
                  id: hexInput
                  anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                  verticalAlignment: TextInput.AlignVCenter
                  text: root.ledColor
                  maximumLength: 6
                  validator: RegularExpressionValidator { regularExpression: /[0-9a-fA-F]{0,6}/ }
                  color: Theme.fgBright
                  font.family: Theme.font
                  font.pixelSize: 13
                  function apply() { if (text.length === 6) root.setEffect(root.effect, text.toLowerCase()); }
                  Keys.onReturnPressed: apply()
                  Keys.onEnterPressed: apply()
                  Keys.onEscapePressed: Panels.asus = false
                }
              }
              Rectangle {
                implicitWidth: 28
                implicitHeight: 28
                color: "#" + (root.ledColor || "000000")
                border.width: 1
                border.color: Theme.muted
              }
            }

            // ---- Firmware ----
            Rectangle { visible: root.attributes.length > 0; Layout.fillWidth: true; Layout.topMargin: 4; implicitHeight: 1; color: Theme.muted }
            SectionHeader {
              visible: root.attributes.length > 0
              icon: "󰻠"
              title: "Firmware"
              checked: true
              showToggle: false
            }
            Repeater {
              model: root.attributes
              Attribute {}
            }

            Item { implicitHeight: 2 }
          }
        }
      }
    }
  }
}
