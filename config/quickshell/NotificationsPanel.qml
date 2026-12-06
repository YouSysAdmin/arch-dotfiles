// Notification center under the bar's bell (click it, SUPER+N, or
// `qs ipc call notifications toggle`): what came in this session, grouped by
// app, newest first. Click one (or Enter) to open it: its default action while
// it's still on screen, else its app's window. The cross (or Delete) dismisses
// one, the group's cross a whole app, "Clear all" (or Shift+Delete) all of
// them. A group shows its newest three until you expand it. Up/Down move, Esc or a click outside closes. Closing marks them read.
// The data is in Notifications.qml.

import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "ui"

Scope {
  id: root

  readonly property bool open: Panels.notifications
  property int current: -1
  property real now: Date.now()
  // Read up to here when it opened: newer ones get a dot.
  property int readBefore: 0

  onOpenChanged: {
    if (open) {
      readBefore = Notifications.readUpTo;
      current = -1;
      expanded = {};
      now = Date.now();
      Notifications.refresh();
      Hyprland.refreshToplevels();
    } else {
      Notifications.markRead();
    }
  }
  Connections {
    target: Notifications
    function onCountChanged() { root.current = Math.min(root.current, root.flat.length - 1); }
  }
  Timer {
    interval: 30000
    running: root.open
    repeat: true
    onTriggered: root.now = Date.now()
  }

  // "now", "5 min ago", "14:05", "Yesterday 14:05", "3 Dec 14:05"; "" if unknown.
  function when(t) {
    if (!t) return "";
    const s = Math.max(0, (now - t) / 1000);
    if (s < 60) return "now";
    if (s < 3600) return Math.floor(s / 60) + " min ago";
    const d = new Date(t), today = new Date(now);
    const day = x => new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime();
    const days = Math.round((day(today) - day(d)) / 86400000);
    const hm = Qt.formatTime(d, "HH:mm");
    return days === 0 ? hm : days === 1 ? "Yesterday " + hm : Qt.formatDate(d, "d MMM") + " " + hm;
  }

  function iconUrl(icon) {
    if (!icon) return "";
    if (icon.startsWith("file://")) return icon;
    if (icon.startsWith("/")) return "file://" + icon;
    return Quickshell.iconPath(icon, true);
  }

  // Groups show their newest few until expanded (by app name, while open).
  readonly property int fold: 3
  property var expanded: ({})
  function shown(g) { return expanded[g.app] ? g.items : g.items.slice(0, fold); }
  function expand(app) {
    const e = Object.assign({}, expanded);
    e[app] = !e[app];
    expanded = e;
  }
  // What's on screen, in order (keyboard moves).
  readonly property var flat: Notifications.groups.reduce((all, g) => all.concat(shown(g)), [])
  function selected() { return flat[current] ?? null; }

  component Label: Text {
    textFormat: Text.PlainText
    color: Theme.fg
    font.family: Theme.font
    font.pixelSize: 12
    verticalAlignment: Text.AlignVCenter
  }

  // A small text button: "Clear all", a notification's action, ...
  component Link: Label {
    id: link
    property color hover: Theme.accent
    signal clicked()
    color: linkArea.containsMouse ? hover : Theme.fgDark
    font.pixelSize: 11
    MouseArea {
      id: linkArea
      anchors { fill: parent; margins: -4 }
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: link.clicked()
    }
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
      WlrLayershell.namespace: "notifications-panel"

      onVisibleChanged: if (visible) keys.forceActiveFocus()

      Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
          const n = root.flat.length;
          const shift = event.modifiers & Qt.ShiftModifier;
          if (event.key === Qt.Key_Escape) Panels.notifications = false;
          else if (event.key === Qt.Key_Down && n > 0) root.current = (root.current + 1) % n;
          else if (event.key === Qt.Key_Up && n > 0) root.current = root.current <= 0 ? n - 1 : root.current - 1;
          else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && root.selected()) {
            Notifications.open(root.selected());
            Panels.notifications = false;
          } else if (event.key === Qt.Key_Delete && shift) Notifications.clearAll();
          else if (event.key === Qt.Key_Delete && root.selected()) Notifications.dismiss(root.selected());
          else return;
          event.accepted = true;
        }
      }

      MouseArea {
        anchors.fill: parent
        onClicked: Panels.notifications = false
      }

      Rectangle {
        y: Theme.barHeight + 6
        x: Math.max(8, Math.min((Panels.notificationsX > 0 ? Panels.notificationsX : win.width - width / 2) - width / 2, win.width - width - 8))
        width: 400
        height: content.implicitHeight + 24
        color: Theme.bg
        border.color: Theme.accent
        border.width: 2

        MouseArea { anchors.fill: parent } // keep clicks inside from closing the panel

        ColumnLayout {
          id: content
          anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
          spacing: 6

          RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Label {
              Layout.fillWidth: true
              text: "󰂚  Notifications"
              color: Theme.fgBright
              font.pixelSize: 13
              font.bold: true
            }
            Link {
              visible: Notifications.count > 0
              text: "Clear all"
              hover: Theme.red
              onClicked: Notifications.clearAll()
            }
          }

          // Do not disturb.
          RowLayout {
            Layout.fillWidth: true
            Layout.bottomMargin: 4
            Label {
              Layout.fillWidth: true
              text: Notifications.dnd ? "󰂛  Do not disturb: only critical ones pop up" : "Do not disturb"
              color: Notifications.dnd ? Theme.yellow : Theme.fgDark
              font.pixelSize: 11
              elide: Text.ElideRight
            }
            Toggle {
              checked: Notifications.dnd
              onToggled: Notifications.toggleDnd()
            }
          }

          Label {
            visible: Notifications.count === 0
            Layout.fillWidth: true
            Layout.topMargin: 6
            Layout.bottomMargin: 6
            horizontalAlignment: Text.AlignHCenter
            text: "No notifications"
            color: Theme.muted
          }

          Flickable {
            id: flick
            visible: Notifications.count > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(list.implicitHeight, win.height * 0.7)
            contentHeight: list.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            function show(item) {
              const y = item.mapToItem(list, 0, 0).y;
              if (y < contentY) contentY = y;
              else if (y + item.height > contentY + height) contentY = y + item.height - height;
            }

            ColumnLayout {
              id: list
              width: flick.width
              spacing: 8

              Repeater {
                model: Notifications.groups

                ColumnLayout {
                  id: group
                  required property var modelData
                  // Where this group starts in Notifications.ordered.
                  readonly property int first: {
                    let i = 0;
                    for (const g of Notifications.groups) {
                      if (g.app === modelData.app) return i;
                      i += root.shown(g).length;
                    }
                    return i;
                  }
                  readonly property int more: modelData.items.length - root.fold
                  Layout.fillWidth: true
                  spacing: 2

                  RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 8
                    Layout.rightMargin: 8
                    Label {
                      Layout.fillWidth: true
                      text: group.modelData.app.toUpperCase() + (group.modelData.items.length > 1 ? "  ·  " + group.modelData.items.length : "")
                      color: Theme.fgDark
                      font.pixelSize: 10
                      font.bold: true
                      elide: Text.ElideRight
                    }
                    Link {
                      visible: group.modelData.items.length > 1
                      text: "󰅖"
                      hover: Theme.red
                      onClicked: Notifications.dismissApp(group.modelData.app)
                    }
                  }

                  Repeater {
                    model: root.shown(group.modelData)

                    Rectangle {
                      id: row
                      required property var modelData
                      required property int index
                      readonly property var n: modelData
                      readonly property bool selected: group.first + index === root.current
                      readonly property bool fresh: n.id > root.readBefore
                      Layout.fillWidth: true
                      implicitHeight: body.implicitHeight + 16
                      color: selected || rowArea.containsMouse ? Theme.selection : Theme.bgLight
                      border.width: n.urgency === "critical" ? 1 : 0
                      border.color: Theme.red

                      onSelectedChanged: if (selected) flick.show(row)

                      MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.current = group.first + row.index
                        onClicked: {
                          Notifications.open(row.n);
                          Panels.notifications = false;
                        }
                      }

                      // Unread mark.
                      Rectangle {
                        visible: row.fresh
                        width: 3
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                        color: row.n.urgency === "critical" ? Theme.red : Theme.accent
                      }

                      RowLayout {
                        id: body
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                        spacing: 10

                        Item {
                          Layout.alignment: Qt.AlignTop
                          implicitWidth: 24
                          implicitHeight: 24
                          Image {
                            id: appIcon
                            anchors.fill: parent
                            source: root.iconUrl(row.n.icon)
                            sourceSize: Qt.size(48, 48)
                            visible: status === Image.Ready
                            asynchronous: true
                          }
                          Label {
                            anchors.centerIn: parent
                            visible: !appIcon.visible
                            text: row.n.urgency === "critical" ? "󰀦" : "󰂚"
                            color: row.n.urgency === "critical" ? Theme.red : Theme.accent
                            font.pixelSize: 18
                          }
                        }

                        ColumnLayout {
                          Layout.fillWidth: true
                          spacing: 2
                          RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Label {
                              Layout.fillWidth: true
                              text: row.n.summary || row.n.app
                              color: Theme.fgBright
                              font.bold: true
                              elide: Text.ElideRight
                            }
                            Label {
                              visible: text !== ""
                              text: root.when(row.n.time)
                              color: Theme.fgDark
                              font.pixelSize: 10
                            }
                          }
                          Label {
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: row.n.body
                            color: Theme.fg
                            font.pixelSize: 11
                            wrapMode: Text.Wrap
                            maximumLineCount: 4
                            elide: Text.ElideRight
                          }
                          // Its buttons, while it's still up.
                          Flow {
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            visible: row.n.active && row.n.actions.length > 0
                            spacing: 14
                            Repeater {
                              model: row.n.actions
                              Link {
                                required property var modelData
                                text: modelData.label
                                color: Theme.accent
                                onClicked: {
                                  Notifications.invoke(row.n, modelData.id);
                                  Panels.notifications = false;
                                }
                              }
                            }
                          }
                        }

                        Link {
                          Layout.alignment: Qt.AlignTop
                          text: "󰅖"
                          hover: Theme.red
                          font.pixelSize: 13
                          onClicked: Notifications.dismiss(row.n)
                        }
                      }
                    }
                  }

                  Link {
                    visible: group.more > 0
                    Layout.leftMargin: 8
                    Layout.topMargin: 2
                    text: root.expanded[group.modelData.app] ? "Show less" : `${group.more} more`
                    onClicked: root.expand(group.modelData.app)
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
