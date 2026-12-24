// Theme picker: a strip of cards, each drawn in its own theme's colors.
// Opened with `qs ipc call themes toggle` (SUPER+CTRL+T).
//   Left/Right, scroll   preview (the theme applies live)
//   Enter, click         keep it and close
//   Esc, click outside   go back to the theme from before and close (so does
//                        closing it any other way)
// Themes are the files in hypr/themes/. Hyprland lists them in the settings JSON.
// The choice is written to ~/.local/state/hypr-theme/selected (it overrides
// `theme` in hypr/settings.lua on this computer), then Hyprland reloads and
// every tool follows.

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "ui"

Scope {
  id: root

  readonly property bool open: Panels.themes
  readonly property var themes: Settings.get("themes", {})
  readonly property string current: Settings.get("theme", "")

  readonly property string stateDir: Util.state("hypr-theme")

  // Frozen while the picker is open, so previews don't reshuffle the strip:
  // the theme from before first, then by name.
  property var ids: []
  property string original: ""          // theme when the picker opened
  property bool originalSelected: false // whether it came from the picker's file
  property bool ready: false            // ignore index changes while positioning
  // The theme asked for last. `current` changes only once the reload has
  // rewritten the settings, so Esc or Enter during a preview compares to this.
  property string requested: ""

  property bool kept: false             // closed by choosing one

  // Closed any other way than by choosing (Esc, a click outside, SUPER+W, the
  // toggle key): back to the theme from before.
  onOpenChanged: {
    if (open) {
      kept = false;
      if (apply.running) {
        // The last choice is still being applied: `current` and the file lag.
        original = requested;
        originalSelected = requestedViaFile;
      } else {
        original = current;
        requested = current;
        readSelected.running = true;
      }
      ids = Object.keys(themes).sort((a, b) =>
          (b === original) - (a === original) || themes[a].name.localeCompare(themes[b].name));
    } else {
      ready = false;
      preview.stop();
      if (!kept && requested !== original) set(original, originalSelected);
    }
  }

  Process {
    id: readSelected
    command: ["test", "-s", root.stateDir + "/selected"]
    onExited: code => root.originalSelected = code === 0
  }

  // One at a time. Of the requests made while one runs only the latest follows.
  Command { id: apply }

  // Write the picker's choice (or remove it, falling back to settings) and reload.
  property bool requestedViaFile: false
  function set(id, viaFile) {
    root.requested = id;
    root.requestedViaFile = viaFile;
    apply.run(viaFile
        ? ["sh", "-c", 'mkdir -p "$1" && printf "%s\\n" "$2" > "$1/selected" && hyprctl reload', "sh", root.stateDir, id]
        : ["sh", "-c", 'rm -f "$1/selected" && hyprctl reload', "sh", root.stateDir]);
  }

  // Live preview, debounced so scrolling through doesn't reload on every step.
  Timer {
    id: preview
    interval: 350
    property string id: ""
    onTriggered: if (id && id !== root.requested) root.set(id, true)
  }

  function previewAt(index) {
    if (!root.ready || index < 0 || index >= root.ids.length) return;
    preview.id = root.ids[index];
    preview.restart();
  }

  // Enter / click: keep what is shown.
  function keep(id) {
    kept = true;
    Panels.themes = false;
    if (id && id !== root.requested) root.set(id, true);
  }

  PopupPanel {
    open: root.open
    namespace: "theme-picker"
    dim: 0.7
    placement: "center"
    padding: 0
    onCloseRequested: Panels.themes = false
    onShown: item => {
      item.reset();
      root.ready = true;
    }

    Item {
      implicitWidth: (QsWindow.window?.width ?? 0) * 0.9
      implicitHeight: 260

      // On opening: the keyboard in the strip, on the theme in use (the first).
      function reset() { list.start(0); }

      CardStrip {
        id: list
        anchors { fill: parent; margins: 20; bottomMargin: 44 }
        model: root.ids
        onCurrentIndexChanged: root.previewAt(currentIndex)
        onAccepted: root.keep(root.ids[currentIndex])
        onEscaped: Panels.themes = false

        delegate: Item {
          id: cell
          required property string modelData
          required property int index
          readonly property var theme: root.themes[modelData]
          readonly property var c: theme.colors
          readonly property bool selected: ListView.isCurrentItem

          width: list.itemWidth
          height: list.height
          scale: selected ? 1.0 : 0.9
          opacity: selected ? 1.0 : 0.65
          Behavior on scale { NumberAnimation { duration: 150 } }
          Behavior on opacity { NumberAnimation { duration: 150 } }

          // The card itself is a little preview of the theme.
          Rectangle {
            anchors.fill: parent
            color: cell.c.bg
            border.width: cell.selected ? 3 : 1
            border.color: cell.selected ? cell.c.accent : cell.c.muted

            ColumnLayout {
              anchors { fill: parent; margins: 16 }
              spacing: 8

              RowLayout {
                Layout.fillWidth: true
                Text {
                  textFormat: Text.PlainText
                  Layout.fillWidth: true
                  text: cell.theme.name
                  color: cell.c.fg_bright
                  font.family: Theme.font
                  font.pixelSize: 16
                  font.bold: true
                  elide: Text.ElideRight
                }
                Text {
                  textFormat: Text.PlainText
                  visible: cell.modelData === root.current
                  text: "󰄬"
                  color: cell.c.accent
                  font.family: Theme.font
                  font.pixelSize: 16
                }
              }

              Text {
                textFormat: Text.PlainText
                text: cell.theme.mode === "light" ? "Light" : "Dark"
                color: cell.c.fg_dark
                font.family: Theme.font
                font.pixelSize: 12
              }

              // Mock selection and text lines.
              Rectangle {
                Layout.fillWidth: true
                implicitHeight: 26
                color: cell.c.selection
                Text {
                  textFormat: Text.PlainText
                  anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                  text: "Selected line"
                  color: cell.c.fg
                  font.family: Theme.font
                  font.pixelSize: 12
                }
              }

              Item { Layout.fillHeight: true }

              RowLayout {
                Layout.fillWidth: true
                spacing: 4
                Repeater {
                  model: ["accent", "red", "orange", "yellow", "green", "cyan", "blue", "magenta"]
                  Rectangle {
                    required property string modelData
                    Layout.fillWidth: true
                    implicitHeight: 18
                    color: cell.c[modelData]
                  }
                }
              }
            }
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              if (cell.selected) root.keep(cell.modelData);
              else list.currentIndex = cell.index;
            }
          }
        }
      }

      Text {
        textFormat: Text.PlainText
        anchors { bottom: parent.bottom; bottomMargin: 14; horizontalCenter: parent.horizontalCenter }
        text: "←/→ preview    Enter keep    Esc back to the previous theme"
        color: Theme.fgDark
        font.family: Theme.font
        font.pixelSize: 12
      }
    }
  }
}
