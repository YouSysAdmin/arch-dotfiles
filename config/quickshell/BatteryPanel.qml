// Battery panel under the bar's battery icon (click it, or
// `qs ipc call battery toggle`). Esc or a click outside closes it.
//   status         charge, time left, power draw, capacity, health (UPower)
//   power profile  power-profiles-daemon
//   charge limit   ASUS laptops only (asusctl battery limit / oneshot)
//   graphics       Integrated / Hybrid (NVIDIA off / on), only where the hardware profile
//                  installed /usr/local/bin/gpu-mode and the firmware has dgpu_disable.
//                  The switch happens at the next reboot (gpu-mode.service), so it asks first.

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts
import "ui"

Scope {
  id: root

  readonly property bool open: Panels.battery
  readonly property var dev: UPower.displayDevice
  readonly property int percent: Math.round((dev?.percentage ?? 0) * 100)
  readonly property int state: dev?.state ?? UPowerDeviceState.Unknown

  // 0 = unknown or no asusctl.
  property int chargeLimit: 0

  // Health = full capacity now vs. by design. UPower's display device is an
  // aggregate without it, so read the battery itself from sysfs.
  property int health: 0

  // GPU mode: "" when not available on this machine.
  property string gpuMode: ""
  property string gpuPending: ""
  property string gpuConfirm: ""   // mode waiting for "Reboot now" / "Later"

  onOpenChanged: if (open) {
    readLimit.running = true;
    readHealth.running = true;
    readGpu.running = true;
  } else {
    gpuConfirm = "";
  }

  Process {
    id: readGpu
    command: ["/usr/local/bin/gpu-mode", "status"]
    stdout: StdioCollector {
      onStreamFinished: {
        const current = (text.match(/^current=(\w+)/m) || [])[1] || "";
        root.gpuMode = current;
        root.gpuPending = (text.match(/^pending=(\w+)/m) || [])[1] || "";
      }
    }
    onExited: code => { if (code !== 0) root.gpuMode = ""; }
  }

  // Record the switch (pkexec, allowed without a password by the polkit rule),
  // then reboot if asked to.
  Process {
    id: requestGpu
    property bool reboot: false
    onExited: code => {
      if (code === 0 && reboot) Quickshell.execDetached(["systemctl", "reboot"]);
      readGpu.running = true;
    }
  }

  function gpuRequest(mode, reboot) {
    root.gpuConfirm = "";
    requestGpu.reboot = reboot;
    requestGpu.command = ["pkexec", "/usr/local/bin/gpu-mode", "request", mode];
    requestGpu.running = true;
  }

  function gpuLabel(mode) {
    return mode === "integrated" ? "Integrated" : "Hybrid";
  }

  Process {
    id: readHealth
    command: ["sh", "-c", "for b in /sys/class/power_supply/BAT*; do cat $b/energy_full $b/energy_full_design 2>/dev/null || cat $b/charge_full $b/charge_full_design; break; done"]
    stdout: StdioCollector {
      onStreamFinished: {
        const [full, design] = text.trim().split("\n").map(Number);
        root.health = full > 0 && design > 0 ? Math.round(full / design * 100) : 0;
      }
    }
  }

  Process {
    id: readLimit
    command: ["asusctl", "battery", "info"]
    stdout: StdioCollector {
      onStreamFinished: {
        const m = text.match(/(\d+)%/);
        root.chargeLimit = m ? parseInt(m[1]) : 0;
      }
    }
    onExited: code => { if (code !== 0) root.chargeLimit = 0; }
  }

  Process {
    id: setLimit
    onExited: readLimit.running = true
  }

  function limit(value) {
    setLimit.command = ["asusctl", "battery", "limit", String(value)];
    setLimit.running = true;
  }

  function duration(seconds) {
    if (!seconds || seconds <= 0) return "";
    const h = Math.floor(seconds / 3600);
    const m = Math.round((seconds % 3600) / 60);
    return h > 0 ? `${h}h ${m}m` : `${m}m`;
  }

  readonly property string status: {
    switch (root.state) {
    case UPowerDeviceState.Charging: {
      const t = duration(dev?.timeToFull);
      return t ? `Charging, ${t} until full` : "Charging";
    }
    case UPowerDeviceState.Discharging: {
      const t = duration(dev?.timeToEmpty);
      return t ? `On battery, ${t} left` : "On battery";
    }
    case UPowerDeviceState.FullyCharged:
      return "Fully charged";
    case UPowerDeviceState.PendingCharge:
      return root.chargeLimit > 0 && root.chargeLimit < 100 ? `Plugged in, held at the ${root.chargeLimit}% limit` : "Plugged in, not charging";
    default:
      return UPower.onBattery ? "On battery" : "Plugged in";
    }
  }

  readonly property string icon: {
    const charging = root.state === UPowerDeviceState.Charging || root.state === UPowerDeviceState.FullyCharged
        || root.state === UPowerDeviceState.PendingCharge;
    const levels = charging ? ["󰢜", "󰂆", "󰂇", "󰂈", "󰢝", "󰂉", "󰢞", "󰂊", "󰂋", "󰂅"]
                            : ["󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"];
    return levels[Math.min(9, Math.floor(root.percent / 10))];
  }

  // Label/value line in the details block.
  component Detail: RowLayout {
    property string label: ""
    property string value: ""
    visible: value !== ""
    Layout.fillWidth: true
    Layout.leftMargin: 10
    Layout.rightMargin: 10

    Text {
      textFormat: Text.PlainText
      text: parent.label
      color: Theme.fgDark
      font.family: Theme.font
      font.pixelSize: 12
      Layout.fillWidth: true
    }
    Text {
      textFormat: Text.PlainText
      text: parent.value
      color: Theme.fg
      font.family: Theme.font
      font.pixelSize: 12
    }
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      required property var modelData

      screen: modelData
      visible: root.open && Hyprland.focusedMonitor?.name === modelData.name
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"

      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: "battery-panel"

      onVisibleChanged: if (visible) keys.forceActiveFocus()

      Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Panels.battery = false
      }

      MouseArea {
        anchors.fill: parent
        onClicked: Panels.battery = false
      }

      Rectangle {
        anchors { top: parent.top; right: parent.right; topMargin: Theme.barHeight + 6; rightMargin: 8 }
        width: 360
        height: content.implicitHeight + 24
        color: Theme.bg
        border.color: Theme.accent
        border.width: 2

        MouseArea { anchors.fill: parent } // keep clicks inside from closing the panel

        ColumnLayout {
          id: content
          anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
          spacing: 6

          // ---- Status ----
          RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 10
            Layout.rightMargin: 10
            spacing: 14

            Text {
              textFormat: Text.PlainText
              text: root.icon
              color: root.percent <= 10 && UPower.onBattery ? Theme.red
                   : root.percent <= 20 && UPower.onBattery ? Theme.yellow : Theme.accent
              font.family: Theme.font
              font.pixelSize: 34
            }

            ColumnLayout {
              spacing: 2
              Text {
                textFormat: Text.PlainText
                text: root.percent + "%"
                color: Theme.fgBright
                font.family: Theme.font
                font.pixelSize: 22
                font.bold: true
              }
              Text {
                textFormat: Text.PlainText
                text: root.status
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 12
              }
            }
          }

          Detail {
            label: "Power draw"
            value: (root.dev?.changeRate ?? 0) > 0.05 ? `${root.dev.changeRate.toFixed(1)} W` : ""
          }
          Detail {
            label: "Capacity"
            value: (root.dev?.energyCapacity ?? 0) > 0 ? `${root.dev.energy.toFixed(1)} / ${root.dev.energyCapacity.toFixed(1)} Wh` : ""
          }
          Detail {
            label: "Health"
            value: root.health > 0 ? `${root.health}%` : ""
          }

          // ---- Power profile ----
          Rectangle { Layout.fillWidth: true; Layout.topMargin: 4; implicitHeight: 1; color: Theme.muted }

          SectionHeader {
            icon: "󰓅"
            title: "Power profile"
            showToggle: false
            action: "Automatic…"
            onActionClicked: {
              Panels.battery = false;
              Panels.settingsPage = "power";
              Panels.settings = true;
            }
          }
          Segmented {
            options: [
              { label: "Power saver", value: PowerProfile.PowerSaver },
              { label: "Balanced", value: PowerProfile.Balanced },
              { label: "Performance", value: PowerProfile.Performance },
            ]
            current: PowerProfiles.profile
            onChosen: value => PowerProfiles.profile = value
          }
          // What PowerWatch.qml switches on its own (settings.lua `power`).
          Text {
            readonly property var cfg: Settings.get("power", {})
            readonly property var names: ({ "power-saver": "Power saver", balanced: "Balanced", performance: "Performance" })
            visible: text !== ""
            Layout.fillWidth: true
            Layout.leftMargin: 10
            Layout.rightMargin: 10
            Layout.topMargin: 4
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            text: [
              Number(cfg.saver_below) > 0 ? `Power saver below ${Number(cfg.saver_below)}% on battery` : "",
              names[cfg.on_battery] ? `${names[cfg.on_battery]} when unplugged` : "",
              names[cfg.on_ac] ? `${names[cfg.on_ac]} when plugged in` : "",
            ].filter(s => s).join(" · ")
            color: Theme.fgDark
            font.family: Theme.font
            font.pixelSize: 11
          }

          // ---- Charge limit (ASUS) ----
          Rectangle { visible: root.chargeLimit > 0; Layout.fillWidth: true; Layout.topMargin: 4; implicitHeight: 1; color: Theme.muted }

          SectionHeader {
            visible: root.chargeLimit > 0
            icon: "󰂄"
            title: "Charge limit"
            showToggle: false
            action: root.chargeLimit < 100 ? "Charge to 100% once" : ""
            onActionClicked: Quickshell.execDetached(["asusctl", "battery", "oneshot"])
          }
          Segmented {
            visible: root.chargeLimit > 0
            options: [
              { label: "60%", value: 60 },
              { label: "80%", value: 80 },
              { label: "100%", value: 100 },
            ]
            current: root.chargeLimit
            onChosen: value => root.limit(value)
          }

          // ---- Graphics (GPU mode) ----
          Rectangle { visible: root.gpuMode !== ""; Layout.fillWidth: true; Layout.topMargin: 4; implicitHeight: 1; color: Theme.muted }

          SectionHeader {
            visible: root.gpuMode !== ""
            icon: "󰢮"
            title: "Graphics"
            showToggle: false
            action: root.gpuPending !== "" && root.gpuConfirm === "" ? "Cancel switch" : ""
            onActionClicked: root.gpuRequest("cancel", false)
          }
          Segmented {
            visible: root.gpuMode !== ""
            options: [
              { label: "Integrated", value: "integrated" },
              { label: "Hybrid", value: "hybrid" },
            ]
            // Show where it is heading: the pending or about-to-be-confirmed mode.
            current: root.gpuConfirm || root.gpuPending || root.gpuMode
            onChosen: value => {
              if (value === root.gpuMode) {
                root.gpuConfirm = "";
                if (root.gpuPending !== "") root.gpuRequest("cancel", false);
              } else if (value !== root.gpuPending) {
                root.gpuConfirm = value;
              }
            }
          }

          Text {
            textFormat: Text.PlainText
            visible: root.gpuMode !== "" && (root.gpuConfirm !== "" || root.gpuPending !== "")
            Layout.fillWidth: true
            Layout.leftMargin: 10
            Layout.rightMargin: 10
            wrapMode: Text.WordWrap
            text: root.gpuConfirm !== ""
                ? `${root.gpuLabel(root.gpuConfirm)} mode (NVIDIA ${root.gpuConfirm === "integrated" ? "off" : "on"}) takes effect after a reboot.`
                : `Switches to ${root.gpuLabel(root.gpuPending)} at the next reboot.`
            color: root.gpuConfirm !== "" ? Theme.fg : Theme.yellow
            font.family: Theme.font
            font.pixelSize: 12
          }

          RowLayout {
            visible: root.gpuConfirm !== ""
            Layout.fillWidth: true
            Layout.leftMargin: 10
            Layout.rightMargin: 10
            spacing: 6

            Button {
              text: "Reboot now"
              primary: true
              onClicked: root.gpuRequest(root.gpuConfirm, true)
            }
            Button {
              text: "Later"
              onClicked: root.gpuRequest(root.gpuConfirm, false)
            }
            Button {
              text: "Cancel"
              onClicked: root.gpuConfirm = ""
            }
          }

          Item { implicitHeight: 2 }
        }
      }
    }
  }
}
