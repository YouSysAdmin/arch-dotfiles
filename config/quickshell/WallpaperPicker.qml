// Wallpaper picker: a horizontal strip of previews over a dimmed screen.
// Opened with `qs ipc call wallpaper toggle` (SUPER+CTRL+SPACE).
//   Left/Right, scroll   choose          Enter, click   set wallpaper
//   R                    random          Esc            close
// Images come from $WALLPAPER_DIR (default: Wallpapers in the Pictures directory
// from user-dirs.dirs, see misc/bin/user-dir). The choice is
// applied and remembered by misc/bin/wallpaper.

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import Qt.labs.folderlistmodel

Scope {
  id: root

  property bool open: false
  property string current: ""

  readonly property string home: Quickshell.env("HOME")
  property string picturesDir: home + "/Pictures"   // until user-dir answers
  readonly property string dir: Quickshell.env("WALLPAPER_DIR") || picturesDir + "/Wallpapers"

  Process {
    running: true
    command: ["user-dir", "PICTURES"]
    stdout: StdioCollector {
      onStreamFinished: if (text.trim().startsWith("/")) root.picturesDir = text.trim()
    }
  }
  readonly property string stateLink: (Quickshell.env("XDG_STATE_HOME") || home + "/.local/state") + "/wallpaper"

  function toggle() {
    open = !open;
    if (open) currentProc.running = true;
  }

  function apply(path) {
    if (!path) return;
    // Through uwsm-app so swaybg lives in its own scope, not in the shell's service.
    Quickshell.execDetached(["uwsm-app", "--", "wallpaper", path]);
    current = path;
    open = false;
  }

  IpcHandler {
    target: "wallpaper"
    function toggle(): void { root.toggle() }
  }

  // Path of the current wallpaper, to start the strip on it.
  Process {
    id: currentProc
    command: ["readlink", root.stateLink]
    stdout: StdioCollector {
      // readlink finishes after the picker is already shown: move to it then.
      onStreamFinished: {
        root.current = text.trim();
        root.currentLoaded();
      }
    }
  }

  FolderListModel {
    id: files
    folder: "file://" + root.dir
    nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.JPG", "*.JPEG", "*.PNG", "*.WEBP"]
    showDirs: false
    sortField: FolderListModel.Name
  }

  signal currentLoaded()

  // By path, else by file name: the current one may be recorded through
  // another path (e.g. the repo file a default wallpaper links to).
  function indexOf(path) {
    for (let i = 0; i < files.count; i++) {
      if (files.get(i, "filePath") === path) return i;
    }
    const name = path.split("/").pop();
    for (let i = 0; i < files.count; i++) {
      if (files.get(i, "fileName") === name) return i;
    }
    return 0;
  }

  function isCurrent(filePath) {
    return filePath === root.current
        || (root.current !== "" && filePath.split("/").pop() === root.current.split("/").pop());
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: win
      required property var modelData

      screen: modelData
      visible: root.open && Hyprland.focusedMonitor?.name === modelData.name
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: Qt.alpha(Theme.bgDarker, 0.7)

      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: "wallpaper-picker"

      onVisibleChanged: if (visible) {
        list.currentIndex = root.indexOf(root.current);
        list.positionViewAtIndex(list.currentIndex, ListView.Center);
        list.forceActiveFocus();
      }

      Connections {
        target: root
        function onCurrentLoaded() {
          if (!win.visible) return;
          list.currentIndex = root.indexOf(root.current);
          list.positionViewAtIndex(list.currentIndex, ListView.Center);
        }
      }

      // Click outside the strip closes the picker.
      MouseArea {
        anchors.fill: parent
        onClicked: root.open = false
      }

      Rectangle {
        anchors.centerIn: parent
        width: parent.width * 0.9
        height: 360
        color: Theme.bg
        border.color: Theme.accent
        border.width: 2

        MouseArea { anchors.fill: parent } // keep clicks on the panel from closing it

        ListView {
          id: list

          readonly property int itemWidth: 440

          anchors { fill: parent; margins: 20; bottomMargin: 44 }
          orientation: ListView.Horizontal
          spacing: 16
          clip: true
          model: files
          focus: true
          keyNavigationEnabled: true
          highlightRangeMode: ListView.StrictlyEnforceRange
          preferredHighlightBegin: (width - itemWidth) / 2
          preferredHighlightEnd: (width + itemWidth) / 2
          highlightMoveDuration: 150

          Keys.onReturnPressed: root.apply(files.get(currentIndex, "filePath"))
          Keys.onEnterPressed: root.apply(files.get(currentIndex, "filePath"))
          Keys.onEscapePressed: root.open = false
          Keys.onPressed: event => {
            if (event.key === Qt.Key_R && files.count > 0) {
              root.apply(files.get(Math.floor(Math.random() * files.count), "filePath"));
            } else if (event.key === Qt.Key_H) {
              decrementCurrentIndex();
            } else if (event.key === Qt.Key_L) {
              incrementCurrentIndex();
            }
          }

          // Mouse wheel / touchpad: one step per notch, touchpad deltas add up.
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
            required property int index
            required property string filePath
            readonly property bool selected: ListView.isCurrentItem

            width: list.itemWidth
            height: list.height
            scale: selected ? 1.0 : 0.9
            opacity: selected ? 1.0 : 0.6
            Behavior on scale { NumberAnimation { duration: 150 } }
            Behavior on opacity { NumberAnimation { duration: 150 } }

            Rectangle {
              anchors.fill: parent
              color: Theme.bgLight
              border.width: 3
              border.color: cell.selected ? Theme.accent : "transparent"

              Image {
                anchors { fill: parent; margins: 3 }
                source: "file://" + cell.filePath
                sourceSize.width: list.itemWidth
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
              }

              // Mark the wallpaper that is set now.
              Rectangle {
                visible: root.isCurrent(cell.filePath)
                anchors { right: parent.right; bottom: parent.bottom; margins: 10 }
                width: 26; height: 26; radius: 13
                color: Theme.accent
                Text {
                  textFormat: Text.PlainText
                  anchors.centerIn: parent
                  text: "󰄬"
                  color: Theme.bg
                  font.family: Theme.font
                  font.pixelSize: 15
                }
              }
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (cell.selected) root.apply(cell.filePath);
                else list.currentIndex = cell.index;
              }
            }
          }
        }

        Text {
          textFormat: Text.PlainText
          visible: files.count === 0
          anchors.centerIn: parent
          text: `No wallpapers yet: put images in ${root.dir}`
          color: Theme.fg
          font.family: Theme.font
          font.pixelSize: 14
        }

        Text {
          textFormat: Text.PlainText
          anchors { bottom: parent.bottom; bottomMargin: 14; horizontalCenter: parent.horizontalCenter }
          text: "←/→ choose    Enter set    R random    Esc close"
          color: Theme.fgDark
          font.family: Theme.font
          font.pixelSize: 12
        }
      }
    }
  }
}
