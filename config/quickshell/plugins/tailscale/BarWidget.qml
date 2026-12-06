// Tailscale icon in the bar. Hidden when the tailscale CLI isn't installed.
//   left click: panel
//   right click: turn Tailscale on/off
//   middle click: refresh

import QtQuick
import qs

Item {
  id: root

  // Set by the bar.
  property var plugin: null
  property var settings: ({})
  property var bar: null

  readonly property var ts: plugin ? plugin.service : null

  visible: ts !== null && ts.installed
  implicitWidth: icon.implicitWidth
  implicitHeight: Theme.barHeight

  TailscaleIcon {
    id: icon
    anchors.centerIn: parent
    // The height of the font's icons next to it.
    iconSize: Math.round(Theme.fontSize * 0.85)
    color: root.plugin && root.plugin.open ? Theme.accent : root.ts && root.ts.active ? Theme.fg : Theme.fgDark
    crossed: root.ts !== null && root.ts.installed && !root.ts.active && !root.ts.needsLogin
    warning: root.ts !== null && (root.ts.needsLogin || root.ts.health.length > 0)
  }

  MouseArea {
    anchors.fill: parent
    anchors.margins: -4
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    cursorShape: Qt.PointingHandCursor
    onClicked: mouse => {
      if (!root.plugin) return;
      if (mouse.button === Qt.RightButton) root.ts.toggleTailscale();
      else if (mouse.button === Qt.MiddleButton) root.ts.refresh();
      else root.plugin.open = !root.plugin.open;
    }
  }
}
