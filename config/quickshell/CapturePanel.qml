// Capture panel under the bar's capture icon (click it, CTRL+PRINT, or
// `qs ipc call capture toggle`): screenshots (region, screen, window), screen
// recording (region or screen, with sound, microphone and frame rate), the
// color picker and the Screenshots / Screencasts folders. Keys 1-6 pick the
// tiles in order (digits work in every layout), Esc or a click outside closes.
// The work is in Recorder.qml.

import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "ui"

Scope {
  id: root

  readonly property bool open: Panels.capture

  component Label: Text {
    textFormat: Text.PlainText
    color: Theme.fg
    font.family: Theme.font
    font.pixelSize: 12
    verticalAlignment: Text.AlignVCenter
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
    case 1: Recorder.shot("region"); break;
    case 2: Recorder.shot("output"); break;
    case 3: Recorder.shot("window"); break;
    case 4: Recorder.record("region"); break;
    case 5: Recorder.record("output"); break;
    case 6: Recorder.pickColor(); break;
    }
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: win
      required property var modelData

      screen: modelData
      visible: root.open && Hyprland.focusedMonitor?.name === modelData.name
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"

      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: "capture-panel"

      onVisibleChanged: if (visible) keys.forceActiveFocus()

      Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
          if (event.key === Qt.Key_Escape) Panels.capture = false;
          else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_6) root.press(event.key - Qt.Key_0);
          else return;
          event.accepted = true;
        }
      }

      MouseArea {
        anchors.fill: parent
        onClicked: Panels.capture = false
      }

      Rectangle {
        y: Theme.barHeight + 6
        x: Math.max(8, Math.min((Panels.captureX > 0 ? Panels.captureX : win.width / 2) - width / 2, win.width - width - 8))
        width: 360
        height: content.implicitHeight + 32
        color: Theme.bg
        border.color: Recorder.recording ? Theme.red : Theme.accent
        border.width: 2

        MouseArea { anchors.fill: parent } // keep clicks inside from closing the panel

        ColumnLayout {
          id: content
          anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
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
              text: Recorder.recording ? "󰑊 REC " + Recorder.elapsed : "Ready"
              color: Recorder.recording ? Theme.red : Theme.fgDark
              font.pixelSize: 11
              font.bold: Recorder.recording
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
            visible: !Recorder.recording
            Layout.fillWidth: true
            spacing: 6
            Tile { icon: "󰑋"; text: "Region"; key: "4"; onClicked: root.press(4) }
            Tile { icon: "󰑋"; text: "Screen"; key: "5"; onClicked: root.press(5) }
          }
          Tile {
            visible: Recorder.recording
            danger: true
            icon: "󰓛"
            text: "Stop recording · " + Recorder.elapsed
            onClicked: Recorder.stop()
          }
          ColumnLayout {
            Layout.fillWidth: true
            enabled: !Recorder.recording
            opacity: enabled ? 1 : 0.5
            spacing: 6
            Segmented {
              Layout.leftMargin: 0
              Layout.rightMargin: 0
              options: [{ label: "30 fps", value: 30 }, { label: "60 fps", value: 60 }]
              current: Recorder.fps
              onChosen: value => Recorder.setOption("fps", value)
            }
            Switch {
              text: "System sound"
              checked: Recorder.audio
              onToggled: Recorder.setOption("audio", !Recorder.audio)
            }
            Switch {
              text: "Microphone"
              checked: Recorder.microphone
              onToggled: Recorder.setOption("microphone", !Recorder.microphone)
            }
          }

          Heading { text: "TOOLS" }
          Tile { icon: "󰈊"; text: "Color picker (copies the hex)"; key: "6"; onClicked: root.press(6) }
          RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Tile { icon: "󰉏"; text: "Screenshots"; onClicked: Recorder.openFolder("pictures") }
            Tile { icon: "󰨜"; text: "Screencasts"; onClicked: Recorder.openFolder("videos") }
          }
        }
      }
    }
  }
}
