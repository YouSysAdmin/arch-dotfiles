// Battery via UPower. Next to the icon: the percent when low (20% and below, on
// battery), the percent, time left (until full while charging), both or nothing
// (shell.battery_label). Click: battery panel.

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

  readonly property string label: Settings.get("battery_label", "low")
  // UPower reports 0 while it's still estimating.
  readonly property real seconds: (dev?.state === UPowerDeviceState.Charging ? dev?.timeToFull
      : dev?.state === UPowerDeviceState.Discharging ? dev?.timeToEmpty : 0) ?? 0
  readonly property string time: {
    if (seconds <= 0) return "";
    const total = Math.round(seconds / 60);
    const h = Math.floor(total / 60);
    const m = total % 60;
    return h > 0 ? `${h}h ${m}m` : `${m}m`;
  }
  readonly property var parts: [
    label === "percent" || label === "both" || (label === "low" && !charging && percent <= 20) ? `${percent}%` : "",
    label === "time" || label === "both" ? time : "",
  ].filter(p => p)

  visible: dev?.isLaptopBattery ?? false
  text: [icon].concat(parts).join(" ")
  open: Panels.battery
  tint: !charging && percent <= 10 ? Theme.red : !charging && percent <= 20 ? Theme.yellow : Theme.fg
  onClicked: Panels.battery = !Panels.battery
}
