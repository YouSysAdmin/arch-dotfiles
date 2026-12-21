// Desks under the bar's desks icon (click it, or `qs ipc call desks toggle`):
// Empty first (closes every window), then the desks. Click one or Enter to
// switch to it (the open one: its workspaces left without windows come back),
// Up/Down to move, Esc or a click outside closes. Saving, renaming and the
// options are in Settings → Workspaces.

import Quickshell
import QtQuick
import QtQuick.Layouts
import "ui"

Scope {
  id: root

  readonly property bool open: Panels.desks
  // Empty, then the desks. Empty is "open" while no desk is.
  readonly property var entries: [{ name: "", empty: true }].concat(Desks.list)
  property int current: 0
  onOpenChanged: if (open) {
    Desks.refresh();
    current = Math.max(0, entries.findIndex(d => d.name === Desks.current));
  }

  function choose(i) {
    const d = entries[i];
    if (!d) return;
    Panels.desks = false;
    if (d.empty) Desks.empty();
    else Desks.open(d.name);
  }
  function settings() {
    Panels.desks = false;
    Panels.settingsPage = "workspaces";
    Panels.settings = true;
  }

  PopupPanel {
    open: root.open
    namespace: "desks-panel"
    placement: "top"
    anchorX: Panels.desksX
    cardWidth: 340
    onCloseRequested: Panels.desks = false
    onKeyPressed: event => {
      const n = root.entries.length;
      if (event.key === Qt.Key_Down && n > 0) root.current = (root.current + 1) % n;
      else if (event.key === Qt.Key_Up && n > 0) root.current = (root.current - 1 + n) % n;
      else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.choose(root.current);
      else return;
      event.accepted = true;
    }

    ColumnLayout {
      spacing: 2

      RowLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: 6
        Label {
          Layout.fillWidth: true
          text: "󰕰  Desks"
          color: Theme.fgBright
          font.pixelSize: 13
          font.bold: true
        }
        TextAction {
          text: "Settings"
          onClicked: root.settings()
        }
      }

      Repeater {
        model: root.entries

        Rectangle {
          id: row
          required property var modelData
          required property int index
          readonly property bool selected: index === root.current
          readonly property bool isOpen: modelData.name === Desks.current
          Layout.fillWidth: true
          implicitHeight: 44
          color: selected || rowArea.containsMouse ? Theme.selection : "transparent"

          MouseArea {
            id: rowArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: root.current = row.index
            onClicked: root.choose(row.index)
          }

          RowLayout {
            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
            spacing: 10

            Label {
              text: row.isOpen ? "󰄬" : row.modelData.empty ? "󰝤" : "󰕰"
              color: row.isOpen ? Theme.accent : Theme.fgDark
              font.pixelSize: 16
            }
            ColumnLayout {
              Layout.fillWidth: true
              spacing: 0
              Label {
                Layout.fillWidth: true
                text: row.modelData.empty ? "Empty" : row.modelData.name
                color: row.isOpen ? Theme.accent : Theme.fgBright
                font.bold: row.isOpen
                elide: Text.ElideRight
              }
              Label {
                Layout.fillWidth: true
                text: row.modelData.empty ? "Close every window, no desk open"
                    : (row.modelData.workspaces.length > 1 ? "workspaces " : "workspace ") + row.modelData.workspaces.join(", ") + " · " + row.modelData.windows.join(", ")
                color: Theme.fgDark
                font.pixelSize: 10
                elide: Text.ElideRight
              }
            }
          }
        }
      }

      Label {
        visible: Desks.list.length === 0
        Layout.fillWidth: true
        Layout.topMargin: 4
        Layout.bottomMargin: 4
        text: "No desks yet. Arrange your windows, then save them in Settings → Workspaces."
        color: Theme.muted
        font.pixelSize: 11
        wrapMode: Text.WordWrap
      }
    }
  }
}
