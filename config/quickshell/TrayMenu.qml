// Tray icon menus, drawn in the shell's own style instead of as platform (Qt)
// menus. Opened from widgets/Tray.qml through Panels.trayItem. Drops down under
// the icon. Submenus open inside it with a back row. Esc or a click outside
// closes it.
//
// Each submenu level keeps its own live QsMenuOpener: a child entry belongs to
// its parent opener's model, so reusing one opener would empty the submenu.

import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts

Scope {
  id: root

  readonly property var item: Panels.trayItem
  property var stack: [] // [{ title, opener }] for open submenus

  readonly property var rows: stack.length > 0 ? stack[stack.length - 1].opener.children : opener.children
  // Taken once when the menu opens: a live binding to the tray item's title
  // loops (its D-Bus properties notify while being read).
  property string itemTitle: ""
  readonly property string heading: stack.length > 0 ? stack[stack.length - 1].title : itemTitle

  // A level change rebuilds the rows under a cursor that hasn't moved. Ignore
  // clicks for a moment so a double click doesn't trigger the new row.
  property bool settling: false
  Timer { id: settle; interval: 250; onTriggered: root.settling = false }

  QsMenuOpener {
    id: opener
    menu: root.item ? root.item.menu : null
  }

  Component {
    id: openerComponent
    QsMenuOpener {}
  }

  function enter(entry) {
    const sub = openerComponent.createObject(root, { menu: entry });
    root.stack = root.stack.concat([{ title: String(entry.text || ""), opener: sub }]);
    root.settling = true;
    settle.restart();
  }

  function back() {
    if (root.stack.length === 0) return;
    const last = root.stack[root.stack.length - 1];
    root.stack = root.stack.slice(0, -1);
    last.opener.destroy();
    root.settling = true;
    settle.restart();
  }

  function close() {
    Panels.trayItem = null;
  }

  // `qs ipc call tray menu 0` opens the menu of the first tray item (counted
  // from the left), near the right edge of the bar.
  IpcHandler {
    target: "tray"
    function menu(index: int): void {
      const items = SystemTray.items.values;
      if (index < 0 || index >= items.length || !items[index].hasMenu) return;
      Panels.trayX = 1e6; // clamped to the right edge
      Panels.trayItem = items[index];
    }
  }

  onItemChanged: {
    for (const level of root.stack) level.opener.destroy();
    root.stack = [];
    root.itemTitle = root.item ? String(root.item.title || root.item.id || "") : "";
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: win
      required property var modelData

      screen: modelData
      visible: root.item !== null && Hyprland.focusedMonitor?.name === modelData.name
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"

      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: "tray-menu"

      onVisibleChanged: if (visible) keys.forceActiveFocus()

      Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: root.stack.length > 0 ? root.back() : root.close()
      }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: root.close()
      }

      Rectangle {
        id: card
        width: 260
        height: Math.min(menu.implicitHeight + 12, win.height - Theme.barHeight - 40)
        x: Math.max(8, Math.min(Panels.trayX - width / 2, win.width - width - 8))
        y: Theme.barHeight + 6
        color: Theme.bg
        border.color: Theme.accent
        border.width: 2

        MouseArea { anchors.fill: parent } // keep clicks inside from closing the menu

        Flickable {
          anchors { fill: parent; margins: 6 }
          contentHeight: menu.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds

          ColumnLayout {
            id: menu
            width: parent.width
            spacing: 0

            // Title, or a back row inside a submenu.
            Rectangle {
              Layout.fillWidth: true
              visible: root.heading !== ""
              implicitHeight: 30
              color: root.stack.length > 0 && backArea.containsMouse ? Theme.selection : "transparent"

              RowLayout {
                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                spacing: 8
                Text {
                  textFormat: Text.PlainText
                  visible: root.stack.length > 0
                  text: "󰁍"
                  color: Theme.accent
                  font.family: Theme.font
                  font.pixelSize: 14
                }
                Text {
                  textFormat: Text.PlainText
                  Layout.fillWidth: true
                  text: root.heading
                  color: Theme.fgBright
                  font.family: Theme.font
                  font.pixelSize: 13
                  font.bold: true
                  elide: Text.ElideRight
                }
              }

              MouseArea {
                id: backArea
                anchors.fill: parent
                enabled: root.stack.length > 0
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.back()
              }
            }

            Rectangle {
              visible: root.heading !== ""
              Layout.fillWidth: true
              Layout.bottomMargin: 4
              implicitHeight: 1
              color: Theme.muted
            }

            Repeater {
              model: root.rows

              Item {
                id: row
                required property var modelData
                required property int index
                readonly property var entry: modelData
                // Many apps repeat their name as a leading separator.
                readonly property bool hidden: entry.isSeparator && index === 0

                Layout.fillWidth: true
                visible: !hidden
                implicitHeight: hidden ? 0 : entry.isSeparator ? 9 : 30

                Rectangle {
                  visible: row.entry.isSeparator
                  anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 8; rightMargin: 8 }
                  height: 1
                  color: Theme.muted
                }

                Rectangle {
                  visible: !row.entry.isSeparator
                  anchors.fill: parent
                  color: area.containsMouse && row.entry.enabled ? Theme.selection : "transparent"

                  RowLayout {
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    spacing: 8

                    // Check mark for checkbox/radio entries.
                    Text {
                      textFormat: Text.PlainText
                      visible: row.entry.buttonType !== QsMenuButtonType.None
                      text: row.entry.checkState === Qt.Checked ? "󰄬" : ""
                      color: Theme.accent
                      font.family: Theme.font
                      font.pixelSize: 13
                      Layout.preferredWidth: 14
                    }

                    Image {
                      visible: String(row.entry.icon || "") !== "" && status === Image.Ready
                      source: row.entry.icon || ""
                      sourceSize: Qt.size(32, 32)
                      Layout.preferredWidth: 16
                      Layout.preferredHeight: 16
                    }

                    Text {
                      textFormat: Text.PlainText
                      Layout.fillWidth: true
                      text: String(row.entry.text || "").replace(/_(?!_)/g, "") // drop mnemonic underscores
                      color: row.entry.enabled ? Theme.fg : Theme.fgDark
                      font.family: Theme.font
                      font.pixelSize: 13
                      elide: Text.ElideRight
                    }

                    Text {
                      textFormat: Text.PlainText
                      visible: row.entry.hasChildren
                      text: "󰅂"
                      color: Theme.fgDark
                      font.family: Theme.font
                      font.pixelSize: 13
                    }
                  }

                  MouseArea {
                    id: area
                    anchors.fill: parent
                    enabled: row.entry.enabled
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      if (root.settling) return;
                      if (row.entry.hasChildren) {
                        root.enter(row.entry);
                      } else {
                        row.entry.triggered();
                        root.close();
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
