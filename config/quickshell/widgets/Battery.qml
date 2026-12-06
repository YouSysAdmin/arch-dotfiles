// Battery via UPower. The percentage shows up at 20% and below. Click: battery panel.

import Quickshell
import Quickshell.Services.UPower
import QtQuick
import ".."

BarText {
  id: root

  readonly property var dev: UPower.displayDevice
  readonly property int percent: Math.round((dev?.percentage ?? 0) * 100)
  readonly property bool charging: dev?.state === UPowerDeviceState.Charging
      || dev?.state === UPowerDeviceState.FullyCharged
      || dev?.state === UPowerDeviceState.PendingCharge

  readonly property var levels: ["󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"]
  readonly property var chargingLevels: ["󰢜", "󰂆", "󰂇", "󰂈", "󰢝", "󰂉", "󰢞", "󰂊", "󰂋", "󰂅"]
  readonly property string icon: (charging ? chargingLevels : levels)[Math.min(9, Math.floor(percent / 10))]

  visible: dev?.isLaptopBattery ?? false
  text: !charging && percent <= 20 ? `${icon} ${percent}%` : icon
  open: Panels.battery
  tint: !charging && percent <= 10 ? Theme.red : !charging && percent <= 20 ? Theme.yellow : Theme.fg
  onClicked: Panels.battery = !Panels.battery
}
