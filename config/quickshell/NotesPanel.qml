// Quick notes under the bar's note icon (click it, SUPER+SHIFT+S, or
// `qs ipc call notes toggle` / `open <n>`). After Tot on macOS: a row of colored
// dots, one plain-text note each, in shell.notes_path (default
// <Documents>/Notes/1.md .. N.md, N = shell.notes_count). Type right away; it
// saves a moment after you stop. Ctrl+1..9 or a dot switches notes, Esc or a
// click outside closes. Files edited elsewhere are picked up when they change.
// Edit opens the note's file in apps.editor ($EDITOR when empty) in the terminal.
// Full (or F11) spreads the panel over the screen, and it stays that way next time.

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQml
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Scope {
  id: root

  readonly property bool open: Panels.notes
  readonly property int count: Math.max(1, Math.min(9, Math.round(Settings.get("notes_count", 7))))
  readonly property string dir: Settings.get("notes_path", "")
  readonly property int panelWidth: Settings.get("notes_width", 440)
  readonly property int panelHeight: Settings.get("notes_height", 340)

  // Note texts by index, as last loaded or typed.
  property var contents: []
  // Notes typed into but not written yet.
  property var dirty: ({})
  property int current: 0
  // Over the whole screen instead of a card under the bar.
  property bool full: false

  readonly property var palette: [Theme.red, Theme.orange, Theme.yellow, Theme.green, Theme.cyan, Theme.blue, Theme.magenta]
  function dotColor(i) { return palette[i % palette.length]; }

  function path(i) { return root.dir + "/" + (i + 1) + ".md"; }
  function textOf(i) { return root.contents[i] ?? ""; }
  function setContent(i, text) {
    const c = root.contents.slice();
    c[i] = text;
    root.contents = c;
  }

  // Where the dot row and the last note are remembered.
  FileView {
    id: stateFile
    path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/quickshell-notes.json"
    printErrors: false
    onLoaded: {
      try {
        const saved = JSON.parse(text());
        root.current = Math.max(0, Math.min(root.count - 1, saved.current | 0));
        root.full = saved.full === true;
      } catch (e) {}
    }
  }

  function show(i) {
    if (i < 0 || i >= count) return;
    saveNow();
    current = i;
    remember();
    Panels.notes = true;
  }
  function remember() {
    stateFile.setText(JSON.stringify({ current: current, full: full }) + "\n");
  }
  function toggleFull() {
    full = !full;
    remember();
  }

  // The folder has to exist before the first write.
  Process {
    id: mkdir
    command: ["mkdir", "-p", "--", root.dir]
    running: root.dir !== ""
  }

  Instantiator {
    id: files
    model: root.dir !== "" ? root.count : 0

    delegate: FileView {
      required property int index
      path: root.path(index)
      watchChanges: true
      printErrors: false
      onFileChanged: reload()
      onLoaded: {
        // Keep what's being typed over what's on disk.
        if (root.dirty[index]) return;
        if (text() !== root.textOf(index)) root.setContent(index, text());
      }
      // No file (yet, or deleted): an empty note.
      onLoadFailed: if (!root.dirty[index] && root.textOf(index) !== "") root.setContent(index, "")
    }
  }

  function saveNow() {
    for (const key of Object.keys(root.dirty)) {
      const i = +key;
      const f = files.objectAt(i);
      if (f && root.dir !== "") f.setText(root.textOf(i));
    }
    root.dirty = {};
  }

  // The note's file in the editor, in a terminal: argv, not a shell line.
  function edit() {
    saveNow();
    const editor = (Settings.get("editor", "") || Quickshell.env("EDITOR") || "vi").trim().split(/\s+/);
    Quickshell.execDetached(["uwsm-app", "--", Settings.get("terminal", "ghostty"), "-e"].concat(editor, [path(current)]));
    Panels.notes = false;
  }

  Timer {
    id: saveTimer
    interval: 700
    onTriggered: root.saveNow()
  }

  onOpenChanged: if (!open) saveNow()

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: win
      required property var modelData

      screen: modelData
      visible: root.open && Hyprland.focusedMonitor?.name === modelData.name
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"

      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: "notes-panel"

      function load() {
        editor.text = root.textOf(root.current);
        editor.cursorPosition = editor.length;
        editor.forceActiveFocus();
      }
      onVisibleChanged: if (visible) load()

      Connections {
        target: root
        function onCurrentChanged() { if (win.visible) win.load(); }
        // A change on disk to the note on screen (not while typing in it).
        function onContentsChanged() {
          if (win.visible && !root.dirty[root.current] && editor.text !== root.textOf(root.current)) {
            const pos = editor.cursorPosition;
            editor.text = root.textOf(root.current);
            editor.cursorPosition = Math.min(pos, editor.length);
          }
        }
      }

      MouseArea {
        anchors.fill: parent
        onClicked: Panels.notes = false
      }

      Rectangle {
        id: card
        y: Theme.barHeight + 6
        x: root.full ? 8 : Math.max(8, Math.min((Panels.notesX > 0 ? Panels.notesX : win.width) - width / 2, win.width - width - 8))
        width: root.full ? win.width - 16 : root.panelWidth
        height: root.full ? win.height - Theme.barHeight - 14 : root.panelHeight
        color: Theme.bg
        border.color: root.dotColor(root.current)
        border.width: 2

        MouseArea { anchors.fill: parent } // keep clicks inside from closing the panel

        ColumnLayout {
          anchors { fill: parent; margins: 12 }
          spacing: 8

          // One dot per note: bright when it has text, a ring around the open one.
          RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 6

            Repeater {
              model: root.count

              Rectangle {
                id: dot
                required property int index
                readonly property bool filled: root.textOf(index).trim() !== ""
                implicitWidth: 22
                implicitHeight: 22
                radius: 11
                color: "transparent"
                border.width: index === root.current ? 2 : 0
                border.color: root.dotColor(index)

                Rectangle {
                  anchors.centerIn: parent
                  width: 12
                  height: 12
                  radius: 6
                  color: root.dotColor(dot.index)
                  opacity: dot.filled || dot.index === root.current ? 1 : 0.3
                }
                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.show(dot.index)
                }
              }
            }
          }

          ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            // Full screen: a column of readable width in the middle.
            Layout.maximumWidth: root.full ? 960 : -1
            Layout.alignment: Qt.AlignHCenter
            clip: true

            TextArea {
              id: editor
              textFormat: TextEdit.PlainText
              wrapMode: TextEdit.Wrap
              color: Theme.fg
              selectionColor: Theme.selection
              selectedTextColor: Theme.fgBright
              placeholderText: "Note " + (root.current + 1)
              placeholderTextColor: Theme.fgDark
              font.family: Theme.font
              font.pixelSize: root.full ? 15 : 13
              background: null
              padding: 2

              onTextChanged: {
                if (!activeFocus || text === root.textOf(root.current)) return;
                const d = Object.assign({}, root.dirty);
                d[root.current] = true;
                root.dirty = d;
                root.setContent(root.current, text);
                saveTimer.restart();
              }

              Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) {
                  Panels.notes = false;
                  event.accepted = true;
                } else if (event.key === Qt.Key_F11) {
                  root.toggleFull();
                  event.accepted = true;
                } else if ((event.modifiers & Qt.ControlModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                  root.show(event.key - Qt.Key_1);
                  event.accepted = true;
                }
              }
            }
          }

          // Words, characters, copy all.
          RowLayout {
            Layout.fillWidth: true

            Text {
              textFormat: Text.PlainText
              Layout.fillWidth: true
              readonly property string t: root.textOf(root.current)
              text: `${t.trim() === "" ? 0 : t.trim().split(/\s+/).length} words · ${t.length} chars`
              color: Theme.fgDark
              font.family: Theme.font
              font.pixelSize: 11
            }
            Text {
              textFormat: Text.PlainText
              Layout.rightMargin: 10
              text: root.full ? "󰊔 Small" : "󰊓 Full"
              color: fullArea.containsMouse ? Theme.accent : Theme.fgDark
              font.family: Theme.font
              font.pixelSize: 11
              MouseArea {
                id: fullArea
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  root.toggleFull();
                  editor.forceActiveFocus();
                }
              }
            }
            Text {
              textFormat: Text.PlainText
              Layout.rightMargin: 10
              text: "󰏫 Edit"
              color: editArea.containsMouse ? Theme.accent : Theme.fgDark
              font.family: Theme.font
              font.pixelSize: 11
              MouseArea {
                id: editArea
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.edit()
              }
            }
            Text {
              textFormat: Text.PlainText
              text: copied.running ? "Copied" : "󰆏 Copy"
              color: copyArea.containsMouse ? Theme.accent : Theme.fgDark
              font.family: Theme.font
              font.pixelSize: 11
              MouseArea {
                id: copyArea
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  const pos = editor.cursorPosition;
                  editor.selectAll();
                  editor.copy();
                  editor.deselect();
                  editor.cursorPosition = pos;
                  editor.forceActiveFocus();
                  copied.restart();
                }
              }
              Timer { id: copied; interval: 1200 }
            }
          }
        }
      }
    }
  }
}
