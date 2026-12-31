// Privacy plugin: which apps use the microphone, the camera or the screen
// (PrivacyService.qml). The bar's icons are there only meanwhile. Click them, or
// `qs ipc call privacy toggle`, for the apps. Esc or a click outside closes it.

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs
import qs.ui

Scope {
  id: root

  // Set by PluginHost.
  property var settings: ({})
  property string pluginDir: ""

  property bool open: false
  property real panelX: 0
  readonly property var service: privacy

  // For a plugin group (Plugins.qml).
  readonly property string title: "Privacy"
  readonly property string icon: "󰒃"
  readonly property string status: privacy.uses.length > 0 ? "on" : "off"

  PrivacyService {
    id: privacy
    settings: root.settings
    pluginDir: root.pluginDir
  }

  IpcHandler {
    target: "privacy"
    function toggle(): void { root.open = !root.open }
  }

  PopupPanel {
    open: root.open
    namespace: "privacy-panel"
    placement: "top"
    anchorX: root.panelX
    cardWidth: 320
    onCloseRequested: root.open = false

    ColumnLayout {
      spacing: 6

      Repeater {
        model: privacy.uses

        ColumnLayout {
          id: use
          required property var modelData
          Layout.fillWidth: true
          spacing: 0

          SectionHeader {
            icon: use.modelData.icon
            title: use.modelData.title
            checked: true
            showToggle: false
          }
          Repeater {
            model: use.modelData.apps

            Label {
              required property string modelData
              Layout.fillWidth: true
              Layout.leftMargin: 38
              Layout.rightMargin: 10
              Layout.bottomMargin: 4
              text: modelData
              elide: Text.ElideRight
            }
          }
        }
      }

      Label {
        visible: privacy.uses.length === 0
        Layout.margins: 10
        text: "No app uses them right now"
        color: Theme.fgDark
      }
    }
  }
}
