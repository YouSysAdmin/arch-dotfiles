// Workspaces: the desk icon (DeskIcon.qml, while desks are on), then the first
// shell.workspaces_shown (hypr/settings.lua) always shown, others only when
// they exist.

import Quickshell
import Quickshell.Hyprland
import QtQuick
import ".."

Row {
  id: root
  spacing: 2

  readonly property var monitor: Hyprland.monitorFor(root.QsWindow.window?.screen)
  readonly property int activeId: monitor?.activeWorkspace?.id ?? -1

  readonly property var ids: {
    const ids = [];
    for (let i = 1; i <= Settings.get("workspaces_shown", 5); i++) ids.push(i);
    for (const ws of Hyprland.workspaces.values) {
      if (ws.id > 0 && !ids.includes(ws.id)) ids.push(ws.id);
    }
    return ids.sort((a, b) => a - b);
  }

  function occupied(id) {
    return Hyprland.workspaces.values.some(ws => ws.id === id && ws.toplevels.values.length > 0);
  }

  DeskIcon {}

  Repeater {
    model: root.ids

    Item {
      required property int modelData
      readonly property bool active: modelData === root.activeId

      width: 22
      height: Theme.barHeight

      Text {
        textFormat: Text.PlainText
        anchors.centerIn: parent
        text: parent.modelData === 10 ? "0" : parent.modelData
        font.family: Theme.font
        font.pixelSize: Theme.fontSize
        font.bold: parent.active
        color: parent.active ? Theme.accent : root.occupied(parent.modelData) ? Theme.fg : Theme.fgDark
      }

      // Underline the active workspace.
      Rectangle {
        visible: parent.active
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: 14
        height: 2
        color: Theme.accent
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Hyprland.dispatch(`hl.dsp.focus({ workspace = ${parent.modelData} })`)
      }
    }
  }

  // Scroll over the workspaces: neighbouring workspace.
  WheelSteps {
    id: steps
    onStep: up => Hyprland.dispatch(`hl.dsp.focus({ workspace = "${up ? "e-1" : "e+1"}" })`)
  }
  WheelHandler {
    onWheel: event => steps.add(event.angleDelta.y)
  }
}
