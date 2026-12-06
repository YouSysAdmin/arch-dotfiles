// Bluetooth status via BlueZ. Hidden when there is no adapter.
// Icon: off / on / connected (with the device count when more than one).
// Click: network and Bluetooth panel.

import Quickshell
import Quickshell.Bluetooth
import QtQuick
import ".."

BarText {
  id: root

  readonly property var adapter: Bluetooth.defaultAdapter
  readonly property bool enabled: adapter?.enabled ?? false
  readonly property int connected: (Bluetooth.devices?.values ?? []).filter(d => d.connected).length

  visible: adapter !== null
  text: !enabled ? "󰂲" : connected > 1 ? `󰂱 ${connected}` : connected === 1 ? "󰂱" : "󰂯"
  open: Panels.bluetooth
  tint: !enabled ? Theme.fgDark : connected > 0 ? Theme.accent : Theme.fg
  onClicked: Panels.bluetooth = !Panels.bluetooth
}
