// Note icon. Click: quick notes (Main.qml), which open under it.

import QtQuick
import qs.widgets

PanelIcon {
  id: root

  // Set by the bar.
  property var plugin: null
  property var settings: ({})
  property var bar: null

  owner: plugin
  text: "󰠮"

  onClicked: toggle()
}
