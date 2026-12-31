// Low battery notifications for headphones, mice, keyboards and whatever else
// UPower knows the charge of, no window. (The laptop's own: PowerWatch.qml.)
//
// One notification per device at `power.device_warning` percent (settings.lua),
// and the next only after it was charged: a reconnect or a shell reload doesn't
// repeat it. Device names are outside data. They go in the title, since mako reads
// markup in the body.

import Quickshell
import Quickshell.Services.UPower
import QtQuick

Scope {
  id: root

  readonly property int warning: {
    const n = Number(Settings.get("power", {})?.device_warning ?? 20);
    return isFinite(n) ? Math.max(0, Math.min(100, Math.round(n))) : 20;
  }

  // Names already warned about, as JSON: an array doesn't survive a reload.
  PersistentProperties {
    id: state
    reloadableId: "device-battery"
    property string warned: "[]"
  }

  function check(dev) {
    // powerSupply: it feeds this computer (its battery, a UPS, the charger).
    if (!dev || !dev.ready || dev.powerSupply || dev.type === UPowerDeviceType.LinePower) return;
    const percent = Math.round(dev.percentage * 100);
    // 0: not known yet.
    if (percent <= 0) return;
    // By name, not by path: one mouse can be there twice (Bluetooth and HID).
    const name = String(dev.model || "").trim() || UPowerDeviceType.toString(dev.type);
    const charging = dev.state === UPowerDeviceState.Charging || dev.state === UPowerDeviceState.FullyCharged;
    const warned = JSON.parse(state.warned);
    const was = warned.includes(name);
    // Well above it, since many report steps of ten and go back and forth.
    if (was && (charging || percent >= warning + 10)) {
      state.warned = JSON.stringify(warned.filter(n => n !== name));
    } else if (!was && !charging && warning > 0 && percent <= warning) {
      state.warned = JSON.stringify(warned.concat([name]));
      Quickshell.execDetached(["notify-send", "-a", "Battery", "-i", "battery-low", "--",
        `${name}: battery low`, `${percent}% left.`]);
    }
  }

  Instantiator {
    model: UPower.devices

    QtObject {
      id: entry
      required property var modelData
      // Everything the check looks at.
      readonly property string seen: [modelData?.ready, modelData?.percentage, modelData?.state, modelData?.model, root.warning].join()
      onSeenChanged: settle.restart()
      // A device that just connected fills in its values one by one.
      readonly property Timer settle: Timer {
        interval: 3000
        running: true
        onTriggered: root.check(entry.modelData)
      }
    }
  }
}
