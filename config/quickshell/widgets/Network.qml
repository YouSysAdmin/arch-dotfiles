// Network status (NetworkState.qml), with a burning wall while the kill switch is on:
// red when it stops the internet, no VPN being up. Click: network and Bluetooth panel.

import QtQuick
import ".."

BarText {
  readonly property string kind: NetworkState.kind
  readonly property int signal: NetworkState.signal

  text: (NetworkState.killswitch ? "󱨑 " : "") + (kind === "ethernet" ? "󰀂"
      : kind === "wifi" ? (signal > 75 ? "󰤨" : signal > 50 ? "󰤥" : signal > 25 ? "󰤢" : "󰤟")
      : "󰤮")
  open: Panels.network
  tint: NetworkState.blocked ? Theme.red : kind === "none" ? Theme.fgDark : Theme.fg
  onClicked: Panels.network = !Panels.network
}
