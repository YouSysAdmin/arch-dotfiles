// The ALT+TAB list: every window with a picture of it, last used first. Choosing
// happens in Hyprland (config/hypr/switcher.lua), which sends the windows and the
// chosen one as an event on every step. This only draws them, and a click picks
// one. It never takes the keyboard.
//
// A quick ALT+TAB is over before the list comes up, so it doesn't flash.
// Window titles are outside data: plain text only.

import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "ui"

Scope {
  id: root

  property var addresses: []
  // The ones too small to capture: trying to would end the shell.
  property var unpictured: []
  property int current: 0
  property bool shown: false
  readonly property bool choosing: addresses.length > 0

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event.name === "configreloaded") root.update(0, []);
      if (event.name !== "custom") return;
      const m = /^switcher:(\d+):([0-9a-fx,!]*)$/i.exec(event.data);
      if (!m) return;
      const list = m[2].split(",").filter(a => a !== "");
      // Not when it's over: the cards are still there and would try to capture.
      if (list.length > 0) root.unpictured = list.filter(a => a.endsWith("!")).map(a => Minimized.hex(a.slice(0, -1)));
      root.update(Number(m[1]) - 1, list.map(a => Minimized.hex(a.replace("!", ""))));
    }
  }

  function update(index, list) {
    // The same windows: keep the array, so the cards stay.
    if (list.join() !== addresses.join()) addresses = list;
    current = index;
    if (!choosing) {
      delay.stop();
      shown = false;
    } else if (!shown) {
      // The second step: they're looking for something.
      if (delay.running) shown = true;
      else delay.start();
    }
  }
  Timer {
    id: delay
    interval: 150
    onTriggered: root.shown = root.choosing
  }

  function pick(address) {
    Hyprland.dispatch(`function() pick_window("${Minimized.hex(address)}") end`);
  }

  readonly property int gap: 10
  readonly property int cardWidth: 240
  readonly property int cardHeight: 190

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: win
      required property var modelData

      readonly property int columns: Math.max(1, Math.min(root.addresses.length,
          Math.floor((width * 0.9 - root.gap) / (root.cardWidth + root.gap))))
      readonly property int rows: Math.ceil(root.addresses.length / columns)

      screen: modelData
      visible: root.shown && Hyprland.focusedMonitor?.name === modelData.name
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      // The mouse reaches the windows around the box.
      mask: Region { item: box }

      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      WlrLayershell.namespace: "window-switcher"

      Rectangle {
        id: box
        anchors.centerIn: parent
        width: win.columns * grid.cellWidth + root.gap
        height: Math.min(win.rows * grid.cellHeight + root.gap, win.height * 0.85)
        color: Theme.bg
        border.color: Theme.accent
        border.width: 2

        GridView {
          id: grid
          anchors { fill: parent; leftMargin: root.gap; topMargin: root.gap }
          cellWidth: root.cardWidth + root.gap
          cellHeight: root.cardHeight + root.gap
          clip: true
          interactive: false
          // Pictures only while the list is up.
          model: ScriptModel { values: win.visible ? root.addresses : [] }
          currentIndex: root.current
          highlightMoveDuration: 0

          delegate: Item {
            id: cell
            required property string modelData
            required property int index
            readonly property var toplevel: Hyprland.toplevels.values.find(t => Minimized.hex(t.address) === modelData) ?? null
            readonly property string cls: String(toplevel?.lastIpcObject?.class || toplevel?.wayland?.appId || "")
            readonly property var entry: cls ? DesktopEntries.heuristicLookup(cls) : null
            width: grid.cellWidth
            height: grid.cellHeight

            Rectangle {
              width: root.cardWidth
              height: root.cardHeight
              color: cell.index === root.current ? Theme.selection : Theme.bgLight
              border.color: cell.index === root.current ? Theme.accent : "transparent"
              border.width: 2

              Item {
                id: picture
                anchors { left: parent.left; right: parent.right; top: parent.top; bottom: caption.top; margins: 10 }

                ScreencopyView {
                  id: copy
                  anchors.centerIn: parent
                  captureSource: root.unpictured.includes(cell.modelData) ? null : cell.toplevel?.wayland ?? null
                  constraintSize: Qt.size(picture.width, picture.height)
                }
                // Until there's a picture, or when there can't be one.
                Image {
                  anchors.centerIn: parent
                  width: 64
                  height: 64
                  visible: !copy.hasContent
                  source: Util.iconUrl(cell.entry?.icon || "")
                  sourceSize: Qt.size(128, 128)
                  asynchronous: true
                }
              }

              Row {
                id: caption
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10 }
                height: 18
                spacing: 8

                Image {
                  id: icon
                  width: 18
                  height: 18
                  source: Util.iconUrl(cell.entry?.icon || "")
                  sourceSize: Qt.size(36, 36)
                  visible: status === Image.Ready
                  asynchronous: true
                }
                Label {
                  width: parent.width - (icon.visible ? icon.width + parent.spacing : 0)
                      - (place.visible ? place.width + parent.spacing : 0)
                  anchors.verticalCenter: parent.verticalCenter
                  text: cell.toplevel?.title || cell.entry?.name || cell.cls || "Window"
                  color: cell.index === root.current ? Theme.fgBright : Theme.fg
                  elide: Text.ElideRight
                }
                // The workspace, when it's another one.
                Label {
                  id: place
                  anchors.verticalCenter: parent.verticalCenter
                  visible: text !== "" && cell.toplevel?.workspace !== Hyprland.focusedWorkspace
                  text: cell.toplevel?.workspace?.name ?? ""
                  color: Theme.fgDark
                }
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.pick(cell.modelData)
              }
            }
          }
        }
      }
    }
  }
}
