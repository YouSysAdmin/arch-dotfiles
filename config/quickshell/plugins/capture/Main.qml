// Capture plugin: the panel under the bar's capture icon (click it, CTRL+PRINT, or
// `qs ipc call capture toggle`): screenshots (region, screen, window), screen
// recording (region or screen, with sound, microphone and frame rate), the
// color picker and the Screenshots / Screencasts folders. Keys 1-6 pick the
// tiles in order (digits work in every layout), Esc or a click outside closes.
// The work is in RecorderService.qml.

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
  readonly property var service: recorder

  // For a plugin group (Plugins.qml).
  readonly property string title: "Capture"
  readonly property string icon: "󰄀"
  readonly property string status: recorder.recording ? "on" : "off"

  // In the app launcher.
  readonly property var launcherItems: [
    { id: "capture", text: "Capture", detail: "Screenshots, screen recording, color picker", icon: root.icon, bind: "Capture panel", keywords: "screenshot screen record recording video screencast color picker grim", run: () => root.open = true },
  ]
  // A button on the settings panel's Screen capture page. The recording settings
  // there are the shell's: ALT+PRINT uses them without this plugin too.
  readonly property var settingsLink: ({ page: "capture", label: "󰄀  Capture panel" })

  RecorderService {
    id: recorder
    onClosePanel: root.open = false
  }

  // `qs ipc call capture toggle` (CTRL+PRINT).
  IpcHandler {
    target: "capture"
    function toggle(): void { root.open = !root.open }
  }

  component Heading: Label {
    Layout.fillWidth: true
    Layout.topMargin: 4
    color: Theme.fgDark
    font.pixelSize: 10
    font.bold: true
  }

  // A tile: icon, name and its key.
  component Tile: Rectangle {
    id: tile
    property string icon: ""
    property string text: ""
    property string key: ""
    property bool danger: false
    signal clicked()

    Layout.fillWidth: true
    implicitHeight: 34
    color: danger ? Theme.red : area.containsMouse ? Theme.selection : Theme.bgLight
    border.width: 1
    border.color: danger ? Theme.red : area.containsMouse ? Theme.accent : Theme.muted

    RowLayout {
      anchors { verticalCenter: parent.verticalCenter; left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 14 }
      spacing: 8
      Label {
        text: tile.icon
        color: tile.danger ? Theme.bg : Theme.accent
        font.pixelSize: 14
      }
      Label {
        Layout.fillWidth: true
        text: tile.text
        color: tile.danger ? Theme.bg : Theme.fg
        font.bold: tile.danger
        elide: Text.ElideRight
      }
    }
    // Its key, in the corner.
    Label {
      visible: tile.key !== ""
      anchors { top: parent.top; right: parent.right; topMargin: 2; rightMargin: 4 }
      text: tile.key
      color: tile.danger ? Theme.bg : Theme.muted
      font.pixelSize: 9
    }
    MouseArea {
      id: area
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: tile.clicked()
    }
  }

  // A switch with its label.
  component Switch: RowLayout {
    id: sw
    property string text: ""
    property bool checked: false
    signal toggled()
    Layout.fillWidth: true
    Label {
      Layout.fillWidth: true
      text: sw.text
    }
    Toggle {
      checked: sw.checked
      onToggled: sw.toggled()
    }
  }

  function press(n) {
    switch (n) {
    case 1: recorder.shot("region"); break;
    case 2: recorder.shot("output"); break;
    case 3: recorder.shot("window"); break;
    case 4: recorder.record("region"); break;
    case 5: recorder.record("output"); break;
    case 6: recorder.pickColor(); break;
    }
  }

  PopupPanel {
    open: root.open
    namespace: "capture-panel"
    placement: "top"
    anchorX: root.panelX
    cardWidth: 360
    padding: 16
    borderColor: recorder.recording ? Theme.red : Theme.accent
    onCloseRequested: root.open = false
    onKeyPressed: event => {
      if (event.key >= Qt.Key_1 && event.key <= Qt.Key_6) root.press(event.key - Qt.Key_0);
      else return;
      event.accepted = true;
    }

    ColumnLayout {
      spacing: 8

      RowLayout {
        Layout.fillWidth: true
        Label {
          Layout.fillWidth: true
          text: "󰄀  Capture"
          color: Theme.fgBright
          font.pixelSize: 13
          font.bold: true
        }
        Label {
          text: recorder.recording ? "󰑊 REC " + recorder.elapsed : "Ready"
          color: recorder.recording ? Theme.red : Theme.fgDark
          font.pixelSize: 11
          font.bold: recorder.recording
        }
      }

      Heading { text: "SCREENSHOT" }
      RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Tile { icon: "󰩭"; text: "Region"; key: "1"; onClicked: root.press(1) }
        Tile { icon: "󰍹"; text: "Screen"; key: "2"; onClicked: root.press(2) }
        Tile { icon: "󰖯"; text: "Window"; key: "3"; onClicked: root.press(3) }
      }

      Heading { text: "SCREEN RECORDING" }
      RowLayout {
        visible: !recorder.recording
        Layout.fillWidth: true
        spacing: 6
        Tile { icon: "󰑋"; text: "Region"; key: "4"; onClicked: root.press(4) }
        Tile { icon: "󰑋"; text: "Screen"; key: "5"; onClicked: root.press(5) }
      }
      Tile {
        visible: recorder.recording
        danger: true
        icon: "󰓛"
        text: "Stop recording · " + recorder.elapsed
        onClicked: recorder.stop()
      }
      ColumnLayout {
        Layout.fillWidth: true
        enabled: !recorder.recording
        opacity: enabled ? 1 : 0.5
        spacing: 6
        Segmented {
          Layout.leftMargin: 0
          Layout.rightMargin: 0
          options: [{ label: "30 fps", value: 30 }, { label: "60 fps", value: 60 }]
          current: recorder.fps
          onChosen: value => recorder.setOption("fps", value)
        }
        Switch {
          text: "System sound"
          checked: recorder.audio
          onToggled: recorder.setOption("audio", !recorder.audio)
        }
        Switch {
          text: "Microphone"
          checked: recorder.microphone
          onToggled: recorder.setOption("microphone", !recorder.microphone)
        }
      }

      Heading { text: "TOOLS" }
      Tile { icon: "󰈊"; text: "Color picker (copies the hex)"; key: "6"; onClicked: root.press(6) }
      RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Tile { icon: "󰉏"; text: "Screenshots"; onClicked: recorder.openFolder("pictures") }
        Tile { icon: "󰨜"; text: "Screencasts"; onClicked: recorder.openFolder("videos") }
      }
    }
  }
}
