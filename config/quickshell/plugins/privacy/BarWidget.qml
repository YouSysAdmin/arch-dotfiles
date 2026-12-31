// A microphone, camera and screen icon, each only while an app uses it
// (PrivacyService.qml). Click: which apps.

import QtQuick
import qs
import qs.widgets

PanelIcon {
  id: root

  // Set by the bar.
  property var plugin: null
  property var settings: ({})
  property var bar: null

  readonly property var uses: plugin?.service?.uses ?? []

  owner: plugin
  // Also with the panel open: it hangs under the icon.
  visible: uses.length > 0 || panelOpen
  text: uses.length > 0 ? uses.map(u => u.icon).join(" ") : "󰒃"
  tint: Theme.orange

  onClicked: toggle()
}
