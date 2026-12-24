// Network status (NetworkState.qml). Click: network and Bluetooth panel.

import QtQuick
import ".."

BarText {
  readonly property string kind: NetworkState.kind
  readonly property int signal: NetworkState.signal

  text: kind === "ethernet" ? "󰀂"
      : kind === "wifi" ? (signal > 75 ? "󰤨" : signal > 50 ? "󰤥" : signal > 25 ? "󰤢" : "󰤟")
      : "󰤮"
  open: Panels.network
  tint: kind === "none" ? Theme.fgDark : Theme.fg
  onClicked: Panels.network = !Panels.network
}
