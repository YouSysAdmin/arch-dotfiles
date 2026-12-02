// Settings panel (SUPER+CTRL+S, `qs ipc call settings toggle`): a form for the
// fields listed in hypr/settings-schema.lua. Esc or a click outside closes it.
//
// Changes go to ~/.local/state/hypr/settings-ui.lua (a Lua table that
// hypr/settings.lua merges between the hardware profile and
// settings-local.lua), then Hyprland reloads its config. Fields set in
// settings-local.lua win and show as locked. "Reset" drops the panel's value.

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "ui"

Scope {
  id: root

  readonly property bool open: Panels.settings
  readonly property var data: Settings.get("settings_panel", null)
  readonly property var sections: data?.sections ?? []
  readonly property var errors: data?.errors ?? []
  property string query: ""

  // The panel's values, { section: { key: value } }. Taken from the settings
  // file on open, then edited here, so quick changes don't wait for a reload.
  property var values: ({})

  // Snapshots button: only where / is on Btrfs with snapper (system/btrfs).
  property bool hasSnapshots: false
  Process {
    id: checkSnapshots
    command: ["test", "-x", "/usr/local/bin/snapshot-rollback"]
    onExited: code => root.hasSnapshots = code === 0
  }

  // Passwordless sudo: not a settings.lua value but the system's state, read
  // with `sudo -k -n true` (-k: a cached password doesn't count). Turning it on
  // asks for the password through pkexec, so the panel hides meanwhile to let
  // the polkit agent's window take the keyboard. Turning it off needs none.
  property bool sudoNoPasswd: false
  property bool authorizing: false
  property string sudoError: ""
  Process {
    id: checkSudo
    command: ["sudo", "-k", "-n", "true"]
    onExited: code => root.sudoNoPasswd = code === 0
  }
  Process {
    id: setSudo
    stderr: StdioCollector { id: setSudoErr }
    onExited: code => {
      root.authorizing = false;
      // 126/127: the password dialog was dismissed.
      root.sudoError = code === 0 || code === 126 || code === 127 ? "" : setSudoErr.text.trim();
      checkSudo.running = true;
    }
  }
  function setSudoNoPasswd(on) {
    root.sudoError = "";
    if (on) {
      root.authorizing = true;
      setSudo.command = ["pkexec", "/usr/local/bin/sudo-nopasswd", "on"];
    } else {
      setSudo.command = ["sudo", "-n", "/usr/local/bin/sudo-nopasswd", "off"];
    }
    setSudo.running = true;
  }

  onOpenChanged: if (open) {
    checkSnapshots.running = true;
    checkSudo.running = true;
    root.sudoError = "";
    root.query = "";
    root.values = JSON.parse(JSON.stringify(data?.ui ?? {}));
  }

  // value === undefined, or the default (`base`), resets the field.
  function set(section, key, value, base) {
    const v = JSON.parse(JSON.stringify(root.values));
    if (value === undefined || value === base) {
      if (v[section]) {
        delete v[section][key];
        if (Object.keys(v[section]).length === 0) delete v[section];
      }
    } else {
      v[section] = v[section] || {};
      v[section][key] = value;
    }
    root.values = v;
    save();
  }

  function luaValue(value) {
    if (typeof value === "string") {
      return '"' + value.replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\n/g, "\\n") + '"';
    }
    return String(value);
  }

  function lua(values) {
    const lines = ["-- Written by the settings panel (Quickshell). Edit by hand in", "-- ~/.config/hypr/settings-local.lua instead, which wins over this file.", "return {"];
    for (const section of Object.keys(values).sort()) {
      lines.push(`  ${section} = {`);
      for (const key of Object.keys(values[section]).sort()) {
        lines.push(`    ${key} = ${luaValue(values[section][key])},`);
      }
      lines.push("  },");
    }
    lines.push("}");
    return lines.join("\n") + "\n";
  }

  // One write at a time. A change made meanwhile is written right after.
  property bool dirty: false
  function save() {
    if (writer.running) { root.dirty = true; return; }
    root.dirty = false;
    writer.command = ["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1.tmp" && mv "$1.tmp" "$1" && hyprctl reload >/dev/null',
                      "sh", root.data.file, root.lua(root.values)];
    writer.running = true;
  }
  Process {
    id: writer
    onExited: if (root.dirty) root.save()
  }

  function matches(section, field) {
    const q = root.query.trim().toLowerCase();
    if (q === "") return true;
    return [section.title, field.label, field.key, field.note || ""].some(s => s.toLowerCase().includes(q));
  }

  function decimals(step) {
    const s = String(step);
    return s.includes(".") ? s.split(".")[1].length : 0;
  }

  function show(value, field) {
    const option = (field?.options || []).find(o => typeof o === "object" && o.value === value);
    if (option) return option.label;
    if (typeof value === "boolean") return value ? "on" : "off";
    if (value === "") return "empty";
    return String(value);
  }

  // One field: label and note on the left, the control on the right.
  component Field: RowLayout {
    id: row
    required property var section
    required property var field
    readonly property bool locked: field.locked
    readonly property var value: field.value

    Layout.fillWidth: true
    Layout.leftMargin: 10
    Layout.rightMargin: 10
    Layout.topMargin: 4
    Layout.bottomMargin: 4
    spacing: 16

    ColumnLayout {
      Layout.fillWidth: true
      spacing: 1

      Text {
        textFormat: Text.PlainText
        Layout.fillWidth: true
        text: row.field.label
        color: row.locked ? Theme.fgDark : Theme.fg
        font.family: Theme.font
        font.pixelSize: 13
        elide: Text.ElideRight
      }
      Text {
        textFormat: Text.PlainText
        Layout.fillWidth: true
        visible: text !== ""
        text: row.locked ? "Set in settings-local.lua"
            : row.field.changed ? `${row.field.note ? row.field.note + " · " : ""}default: ${root.show(row.field.base, row.field)}`
            : (row.field.note || "")
        color: row.locked ? Theme.yellow : Theme.fgDark
        font.family: Theme.font
        font.pixelSize: 11
        elide: Text.ElideRight
      }
    }

    Text {
      textFormat: Text.PlainText
      visible: row.field.changed && !row.locked
      text: "Reset"
      color: resetArea.containsMouse ? Theme.accent : Theme.fgDark
      font.family: Theme.font
      font.pixelSize: 11
      MouseArea {
        id: resetArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.set(row.section.id, row.field.key, undefined, row.field.base)
      }
    }

    Item {
      Layout.preferredWidth: 420
      implicitHeight: control.implicitHeight
      opacity: row.locked ? 0.45 : 1
      enabled: !row.locked

      Loader {
        id: control
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
        sourceComponent: row.field.type === "bool" ? boolControl
            : row.field.type === "number" ? numberControl
            : row.field.type === "choice" ? choiceControl : stringControl
      }

      Component {
        id: boolControl
        Item {
          implicitHeight: 22
          Toggle {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            checked: row.value === true
            onToggled: root.set(row.section.id, row.field.key, !row.value, row.field.base)
          }
        }
      }

      Component {
        id: numberControl
        RowLayout {
          id: num
          spacing: 10
          property real current: row.value
          readonly property real min: row.field.min
          readonly property real max: row.field.max
          readonly property real step: row.field.step || 1

          function snap(v) {
            const s = Math.round((min + v * (max - min)) / step) * step;
            return Number(Math.max(min, Math.min(max, s)).toFixed(root.decimals(step)));
          }
          function commit() {
            if (num.current !== row.value) root.set(row.section.id, row.field.key, num.current, row.field.base);
          }

          // Scrolling sends no release: write once it stops.
          Timer { id: settle; interval: 500; onTriggered: num.commit() }

          Slider {
            Layout.fillWidth: true
            value: (num.current - num.min) / (num.max - num.min)
            onMoved: v => { num.current = num.snap(v); settle.restart(); }
            onReleased: { settle.stop(); num.commit(); }
          }
          Text {
            textFormat: Text.PlainText
            Layout.preferredWidth: 44
            horizontalAlignment: Text.AlignRight
            text: num.current.toFixed(root.decimals(num.step))
            color: Theme.fgBright
            font.family: Theme.font
            font.pixelSize: 12
          }
        }
      }

      Component {
        id: choiceControl
        Segmented {
          Layout.leftMargin: 0
          Layout.rightMargin: 0
          options: row.field.options.map(o => typeof o === "object" ? o : ({ label: o, value: o }))
          current: row.value
          onChosen: value => root.set(row.section.id, row.field.key, value, row.field.base)
        }
      }

      Component {
        id: stringControl
        Rectangle {
          implicitHeight: 28
          color: Theme.bgLight
          border.color: input.activeFocus ? Theme.accent : Theme.muted
          border.width: 1

          TextInput {
            id: input
            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
            verticalAlignment: TextInput.AlignVCenter
            text: row.value
            color: Theme.fgBright
            selectionColor: Theme.selection
            font.family: Theme.font
            font.pixelSize: 12
            clip: true
            function commit() {
              if (text !== row.value) root.set(row.section.id, row.field.key, text, row.field.base);
            }
            Keys.onReturnPressed: commit()
            Keys.onEnterPressed: commit()
            Keys.onEscapePressed: Panels.settings = false
          }
          Text {
            textFormat: Text.PlainText
            visible: input.text === "" && !input.activeFocus
            anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
            text: "empty"
            color: Theme.fgDark
            font.family: Theme.font
            font.pixelSize: 12
          }
        }
      }
    }
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: win
      required property var modelData

      screen: modelData
      visible: root.open && !root.authorizing && Hyprland.focusedMonitor?.name === modelData.name
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: Qt.alpha(Theme.bgDarker, 0.6)

      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: "settings-panel"

      onVisibleChanged: if (visible) {
        search.text = "";
        search.forceActiveFocus();
        flick.contentY = 0;
      }

      MouseArea {
        anchors.fill: parent
        onClicked: Panels.settings = false
      }

      Rectangle {
        anchors.centerIn: parent
        width: Math.min(900, parent.width - 40)
        height: Math.min(header.height + body.implicitHeight + 24, parent.height * 0.85)
        color: Theme.bg
        border.color: Theme.accent
        border.width: 2

        MouseArea { anchors.fill: parent } // clicks inside don't close

        // Search
        Item {
          id: header
          anchors { top: parent.top; left: parent.left; right: parent.right }
          height: 52

          Text {
            textFormat: Text.PlainText
            id: searchIcon
            anchors { left: parent.left; leftMargin: 18; verticalCenter: parent.verticalCenter }
            text: "󰒓"
            color: Theme.accent
            font.family: Theme.font
            font.pixelSize: 18
          }
          TextInput {
            id: search
            anchors { left: searchIcon.right; right: parent.right; leftMargin: 12; rightMargin: 18; verticalCenter: parent.verticalCenter }
            color: Theme.fgBright
            selectionColor: Theme.selection
            font.family: Theme.font
            font.pixelSize: 15
            clip: true
            onTextChanged: root.query = text
            Keys.onEscapePressed: Panels.settings = false
          }
          Text {
            textFormat: Text.PlainText
            visible: search.text === ""
            anchors { left: search.left; verticalCenter: parent.verticalCenter }
            text: "Search settings"
            color: Theme.fgDark
            font.family: Theme.font
            font.pixelSize: 15
          }
          Rectangle {
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right; leftMargin: 2; rightMargin: 2 }
            height: 1
            color: Theme.muted
          }
        }

        Flickable {
          id: flick
          anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12 }
          contentHeight: body.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds

          ColumnLayout {
            id: body
            width: flick.width
            spacing: 2

            // The other settings panels.
            RowLayout {
              Layout.fillWidth: true
              Layout.leftMargin: 10
              Layout.rightMargin: 10
              Layout.topMargin: 4
              Layout.bottomMargin: 4
              visible: root.query === ""
              spacing: 6

              Repeater {
                model: [
                  { label: "󰏘  Theme", panel: "themes" },
                  { label: "󰸉  Wallpaper", panel: "wallpaper" },
                  { label: "󰍹  Display", panel: "display" },
                ].concat(root.hasSnapshots ? [{ label: "󰁯  Snapshots", panel: "snapshots" }] : [])
                Button {
                  required property var modelData
                  Layout.fillWidth: true
                  text: modelData.label
                  onClicked: {
                    Panels.settings = false;
                    if (modelData.panel === "wallpaper") Quickshell.execDetached(["qs", "ipc", "call", "wallpaper", "toggle"]);
                    else Panels[modelData.panel] = true;
                  }
                }
              }
            }

            // System: state of the machine rather than settings.lua values.
            ColumnLayout {
              readonly property bool shown: root.query.trim() === ""
                  || ["system", "sudo", "password", "passwordless"].some(w => w.includes(root.query.trim().toLowerCase()))
              visible: shown
              Layout.fillWidth: true
              spacing: 2

              SectionHeader {
                icon: "󰒃"
                title: "System"
                checked: true
                showToggle: false
              }

              RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 10
                Layout.rightMargin: 10
                Layout.topMargin: 4
                Layout.bottomMargin: 4
                spacing: 16

                ColumnLayout {
                  Layout.fillWidth: true
                  spacing: 1
                  Text {
                    textFormat: Text.PlainText
                    Layout.fillWidth: true
                    text: "Passwordless sudo"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 13
                  }
                  Text {
                    textFormat: Text.PlainText
                    Layout.fillWidth: true
                    text: root.sudoError || "sudo without the password prompt; turning it on asks for it once"
                    color: root.sudoError ? Theme.red : Theme.fgDark
                    font.family: Theme.font
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                  }
                }

                Toggle {
                  checked: root.sudoNoPasswd
                  onToggled: if (!setSudo.running) root.setSudoNoPasswd(!root.sudoNoPasswd)
                }
              }

              Item { implicitHeight: 6 }
            }

            Repeater {
              model: root.errors
              Text {
                textFormat: Text.PlainText
                required property var modelData
                Layout.fillWidth: true
                Layout.leftMargin: 10
                text: modelData
                color: Theme.red
                font.family: Theme.font
                font.pixelSize: 12
                wrapMode: Text.WordWrap
              }
            }

            Repeater {
              model: root.sections

              ColumnLayout {
                id: sec
                required property var modelData
                readonly property var shown: modelData.fields.filter(f => root.matches(modelData, f))
                visible: shown.length > 0
                Layout.fillWidth: true
                spacing: 2

                SectionHeader {
                  icon: sec.modelData.icon
                  title: sec.modelData.title
                  checked: true
                  showToggle: false
                }

                Repeater {
                  model: sec.shown
                  Field {
                    required property var modelData
                    section: sec.modelData
                    field: modelData
                  }
                }

                Item { implicitHeight: 6 }
              }
            }

            Text {
              textFormat: Text.PlainText
              visible: root.sections.length > 0 && !root.sections.some(s => s.fields.some(f => root.matches(s, f)))
              Layout.leftMargin: 10
              text: "Nothing matches."
              color: Theme.fgDark
              font.family: Theme.font
              font.pixelSize: 12
            }
          }
        }
      }
    }
  }
}
