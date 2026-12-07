// Theme picker: a strip of cards, each drawn in its own theme's colors.
// Opened with `qs ipc call themes toggle` (SUPER+CTRL+T).
//   Left/Right, scroll   preview (the theme applies live)
//   Enter, click         keep it and close
//   Esc, click outside   go back to the theme from before and close
// Themes are the files in hypr/themes/. Hyprland lists them in the settings JSON.
// The choice is written to ~/.local/state/hypr-theme/selected (it overrides
// `theme` in hypr/settings.lua on this computer), then Hyprland reloads and
// every tool follows.

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts

Scope {
  id: root

  readonly property bool open: Panels.themes
  readonly property var themes: Settings.get("themes", {})
  readonly property string current: Settings.get("theme", "")

  readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/hypr-theme"

  // Frozen while the picker is open, so previews don't reshuffle the strip:
  // the theme from before first, then by name.
  property var ids: []
  property string original: ""          // theme when the picker opened
  property bool originalSelected: false // whether it came from the picker's file
  property bool ready: false            // ignore index changes while positioning
  // The theme asked for last. `current` changes only once the reload has
  // rewritten the settings, so Esc or Enter during a preview compares to this.
  property string requested: ""

  onOpenChanged: {
    if (open) {
      original = current;
      requested = current;
      ids = Object.keys(themes).sort((a, b) =>
          (b === current) - (a === current) || themes[a].name.localeCompare(themes[b].name));
      readSelected.running = true;
    } else {
      ready = false;
      preview.stop();
    }
  }

  Process {
    id: readSelected
    command: ["test", "-s", root.stateDir + "/selected"]
    onExited: code => root.originalSelected = code === 0
  }

  // One apply at a time. A request made while one runs waits, and only the
  // latest waiting request is kept (otherwise Esc during a preview got lost).
  property var queued: null

  Process {
    id: apply
    onExited: {
      if (root.queued) {
        const q = root.queued;
        root.queued = null;
        root.set(q.id, q.viaFile);
      }
    }
  }

  // Write the picker's choice (or remove it, falling back to settings) and reload.
  function set(id, viaFile) {
    root.requested = id;
    if (apply.running) {
      root.queued = { id: id, viaFile: viaFile };
      return;
    }
    if (viaFile) {
      apply.command = ["sh", "-c", 'mkdir -p "$1" && printf "%s\\n" "$2" > "$1/selected" && hyprctl reload', "sh", root.stateDir, id];
    } else {
      apply.command = ["sh", "-c", 'rm -f "$1/selected" && hyprctl reload', "sh", root.stateDir];
    }
    apply.running = true;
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
    preview.stop();
    Panels.themes = false;
    if (id && id !== root.requested) root.set(id, true);
  }

  // Esc / click outside: back to the theme from before.
  function revert() {
    preview.stop();
    Panels.themes = false;
    if (root.requested !== root.original) root.set(root.original, root.originalSelected);
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      required property var modelData

      screen: modelData
      visible: root.open && Hyprland.focusedMonitor?.name === modelData.name
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: Qt.alpha(Theme.bgDarker, 0.7)

      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: "theme-picker"

      onVisibleChanged: if (visible) {
        list.currentIndex = 0;
        list.positionViewAtIndex(0, ListView.Center);
        list.forceActiveFocus();
        root.ready = true;
      }

      MouseArea {
        anchors.fill: parent
        onClicked: root.revert()
      }

      Rectangle {
        anchors.centerIn: parent
        width: parent.width * 0.9
        height: 260
        color: Theme.bg
        border.color: Theme.accent
        border.width: 2

        MouseArea { anchors.fill: parent } // keep clicks on the panel from closing it

        ListView {
          id: list

          readonly property int itemWidth: 280

          anchors { fill: parent; margins: 20; bottomMargin: 44 }
          orientation: ListView.Horizontal
          spacing: 16
          clip: true
          model: root.ids
          focus: true
          keyNavigationEnabled: true
          highlightRangeMode: ListView.StrictlyEnforceRange
          preferredHighlightBegin: (width - itemWidth) / 2
          preferredHighlightEnd: (width + itemWidth) / 2
          highlightMoveDuration: 150

          onCurrentIndexChanged: root.previewAt(currentIndex)

          Keys.onReturnPressed: root.keep(root.ids[currentIndex])
          Keys.onEnterPressed: root.keep(root.ids[currentIndex])
          Keys.onEscapePressed: root.revert()
          Keys.onPressed: event => {
            if (event.key === Qt.Key_H) decrementCurrentIndex();
            else if (event.key === Qt.Key_L) incrementCurrentIndex();
          }

          property real wheelAccum: 0
          WheelHandler {
            onWheel: event => {
              const d = event.angleDelta.x !== 0 ? -event.angleDelta.x : event.angleDelta.y;
              list.wheelAccum += d;
              while (list.wheelAccum >= 120) { list.decrementCurrentIndex(); list.wheelAccum -= 120; }
              while (list.wheelAccum <= -120) { list.incrementCurrentIndex(); list.wheelAccum += 120; }
            }
          }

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
}
