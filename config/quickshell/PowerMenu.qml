// Power menu: big buttons over a dimmed screen.
// Opened with `qs ipc call power toggle` (SUPER+ESCAPE, power button).
//   Left/Right, Tab   choose      Enter, click   run
//   1-6               run directly                Esc   close
// Hibernate shows only when logind can (a swapfile big enough, see
// bin/install-system.sh), asked each time the menu opens.

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import "ui"

Scope {
  id: root

  property bool canHibernate: false
  readonly property var items: [
    { icon: "󰌾", label: "Lock", cmd: ["loginctl", "lock-session"] },
    { icon: "󰤄", label: "Suspend", cmd: ["systemctl", "suspend"] },
  ].concat(canHibernate ? [
    { icon: "󰋊", label: "Hibernate", cmd: ["systemctl", "hibernate"] },
  ] : []).concat([
    { icon: "󰍃", label: "Log out", cmd: ["uwsm", "stop"] },
    { icon: "󰜉", label: "Reboot", cmd: ["systemctl", "reboot"] },
    { icon: "󰐥", label: "Shutdown", cmd: ["systemctl", "poweroff"] },
  ])
  property int selected: 0

  Process {
    id: hibernateCheck
    running: true
    command: ["busctl", "call", "org.freedesktop.login1", "/org/freedesktop/login1",
      "org.freedesktop.login1.Manager", "CanHibernate"]
    stdout: StdioCollector { onStreamFinished: root.canHibernate = text.trim() === 's "yes"' }
  }
  Connections {
    target: Panels
    function onPowerChanged() { if (Panels.power) hibernateCheck.running = true; }
  }

  function run(i) {
    if (i < 0 || i >= items.length) return;
    Panels.power = false;
    Quickshell.execDetached(items[i].cmd);
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      required property var modelData

      screen: modelData
      visible: Panels.power && Hyprland.focusedMonitor?.name === modelData.name
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: Qt.alpha(Theme.bgDarker, 0.85)

      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: "power-menu"

      onVisibleChanged: if (visible) {
        root.selected = 0;
        moves.reset();
        keys.forceActiveFocus();
      }

      PointerMoves { id: moves }

      MouseArea {
        anchors.fill: parent
        onClicked: Panels.power = false
      }

      Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
          const n = root.items.length;
          if (event.key === Qt.Key_Escape) Panels.power = false;
          else if (event.key === Qt.Key_Right || event.key === Qt.Key_L || event.key === Qt.Key_Tab) root.selected = (root.selected + 1) % n;
          else if (event.key === Qt.Key_Left || event.key === Qt.Key_H || event.key === Qt.Key_Backtab) root.selected = (root.selected + n - 1) % n;
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.run(root.selected);
          else if (event.key >= Qt.Key_1 && event.key < Qt.Key_1 + n) root.run(event.key - Qt.Key_1);
          else return;
          event.accepted = true;
        }
      }

      Row {
        anchors.centerIn: parent
        spacing: 24

        Repeater {
          model: root.items

          Rectangle {
            id: button
            required property var modelData
            required property int index
            readonly property bool current: root.selected === index

            width: 150
            height: 150
            color: current ? Theme.selection : Theme.bg
            border.width: 2
            border.color: current ? Theme.accent : Theme.muted

            Column {
              anchors.centerIn: parent
              spacing: 12

              Text {
                textFormat: Text.PlainText
                anchors.horizontalCenter: parent.horizontalCenter
                text: button.modelData.icon
                color: button.current ? Theme.accent : Theme.fg
                font.family: Theme.font
                font.pixelSize: 48
              }
              Text {
                textFormat: Text.PlainText
                anchors.horizontalCenter: parent.horizontalCenter
                text: button.modelData.label
                color: button.current ? Theme.fgBright : Theme.fg
                font.family: Theme.font
                font.pixelSize: 14
              }
            }

            Text {
              textFormat: Text.PlainText
              anchors { top: parent.top; right: parent.right; margins: 8 }
              text: button.index + 1
              color: Theme.fgDark
              font.family: Theme.font
              font.pixelSize: 11
            }

            MouseArea {
              id: area
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              // Not a pointer that only rests there as the menu opens.
              onEntered: if (moves.moved(area)) root.selected = button.index
              onPositionChanged: if (moves.moved(area)) root.selected = button.index
              onClicked: root.run(button.index)
            }
          }
        }
      }
    }
  }
}
