// Minimized windows under the bar's icon (click it, or
// `qs ipc call minimized toggle`): click one or Enter to bring it back to this
// workspace, the cross or Delete to close it, Up/Down to move, Esc or a click
// outside closes. The list is in Minimized.qml.

import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "ui"

Scope {
  id: root

  readonly property bool open: Panels.minimized
  property int current: 0
  onOpenChanged: if (open) {
    current = 0;
    Hyprland.refreshToplevels();
  }
  // The last one brought back or closed: nothing left to show. Set once, not
  // bound: a binding could follow the count before the handler below reads it.
  property int lastCount: 0
  Component.onCompleted: lastCount = Minimized.count
  Connections {
    target: Minimized
    function onCountChanged() {
      if (Minimized.count === 0 && root.lastCount > 0) Panels.minimized = false;
      root.lastCount = Minimized.count;
      root.current = Math.min(root.current, Math.max(0, Minimized.count - 1));
    }
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: Theme.fg
    font.family: Theme.font
    font.pixelSize: 12
    verticalAlignment: Text.AlignVCenter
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
      color: "transparent"

      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: "minimized-panel"

      onVisibleChanged: if (visible) keys.forceActiveFocus()

      Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
          const n = Minimized.count;
          if (event.key === Qt.Key_Escape) Panels.minimized = false;
          else if (event.key === Qt.Key_Down && n > 0) root.current = (root.current + 1) % n;
          else if (event.key === Qt.Key_Up && n > 0) root.current = (root.current - 1 + n) % n;
          else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && n > 0) {
            Minimized.restore(Minimized.windows[Math.min(root.current, n - 1)].address);
            if (n === 1) Panels.minimized = false;
          } else if (event.key === Qt.Key_Delete && n > 0) {
            Minimized.close(Minimized.windows[Math.min(root.current, n - 1)].address);
          } else return;
          event.accepted = true;
        }
      }

      MouseArea {
        anchors.fill: parent
        onClicked: Panels.minimized = false
      }

      Rectangle {
        y: Theme.barHeight + 6
        x: Math.max(8, Math.min((Panels.minimizedX > 0 ? Panels.minimizedX : win.width / 2) - width / 2, win.width - width - 8))
        width: 380
        height: content.implicitHeight + 24
        color: Theme.bg
        border.color: Theme.accent
        border.width: 2

        MouseArea { anchors.fill: parent } // keep clicks inside from closing the panel

        ColumnLayout {
          id: content
          anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
          spacing: 2

          RowLayout {
            Layout.fillWidth: true
            Layout.bottomMargin: 6
            Label {
              Layout.fillWidth: true
              text: "󰖰  Minimized"
              color: Theme.fgBright
              font.pixelSize: 13
              font.bold: true
            }
            Label {
              visible: Minimized.count > 1
              text: "Restore all"
              color: allArea.containsMouse ? Theme.accent : Theme.fgDark
              font.pixelSize: 11
              MouseArea {
                id: allArea
                anchors { fill: parent; margins: -4 }
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Minimized.restoreAll()
              }
            }
          }

          Repeater {
            model: Minimized.windows

            Rectangle {
              id: row
              required property var modelData
              required property int index
              readonly property bool selected: index === root.current
              Layout.fillWidth: true
              implicitHeight: 44
              color: selected || rowArea.containsMouse ? Theme.selection : "transparent"

              MouseArea {
                id: rowArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: root.current = row.index
                onClicked: {
                  if (Minimized.count === 1) Panels.minimized = false;
                  Minimized.restore(row.modelData.address);
                }
              }

              RowLayout {
                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                spacing: 10

                Item {
                  implicitWidth: 24
                  implicitHeight: 24
                  Image {
                    id: appIcon
                    anchors.fill: parent
                    source: Minimized.iconUrl(row.modelData.icon)
                    sourceSize: Qt.size(48, 48)
                    visible: status === Image.Ready
                    asynchronous: true
                  }
                  Label {
                    anchors.centerIn: parent
                    visible: !appIcon.visible
                    text: "󰖯"
                    color: Theme.accent
                    font.pixelSize: 18
                  }
                }
                ColumnLayout {
                  Layout.fillWidth: true
                  spacing: 0
                  Label {
                    Layout.fillWidth: true
                    text: row.modelData.title
                    color: Theme.fgBright
                    elide: Text.ElideRight
                  }
                  Label {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: row.modelData.name
                    color: Theme.fgDark
                    font.pixelSize: 10
                    elide: Text.ElideRight
                  }
                }
                Label {
                  text: "󰅖"
                  color: closeArea.containsMouse ? Theme.red : Theme.fgDark
                  font.pixelSize: 14
                  MouseArea {
                    id: closeArea
                    anchors { fill: parent; margins: -6 }
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Minimized.close(row.modelData.address)
                  }
                }
              }
            }
          }

          Label {
            visible: Minimized.count === 0
            Layout.fillWidth: true
            Layout.topMargin: 4
            Layout.bottomMargin: 4
            text: "Nothing minimized. SUPER+M hides the active window."
            color: Theme.muted
            font.pixelSize: 11
          }
        }
      }
    }
  }
}
