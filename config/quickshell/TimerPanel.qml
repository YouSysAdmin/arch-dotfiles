// Countdown timer and stopwatch under the bar's timer icon (click it, or
// `qs ipc call timer panel`). The state lives in Timers.qml, so it keeps
// running with the panel closed. Presets (shell.timer_presets) or a duration
// of your own (7, 7m, 1:30, 90s, 1h30). s starts or pauses, r resets, Esc or a
// click outside closes.

import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "ui"

Scope {
  id: root

  readonly property bool open: Panels.timer

  component Label: Text {
    textFormat: Text.PlainText
    color: Theme.fg
    font.family: Theme.font
    font.pixelSize: 13
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
  }

  // Round-ish icon button.
  component Arrow: Rectangle {
    id: arrow
    property string icon: ""
    signal clicked()
    implicitWidth: 28
    implicitHeight: 28
    color: arrowArea.containsMouse ? Theme.selection : "transparent"
    Label {
      anchors.centerIn: parent
      text: arrow.icon
      color: Theme.fgDark
    }
    MouseArea {
      id: arrowArea
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: arrow.clicked()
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
      WlrLayershell.namespace: "timer-panel"

      onVisibleChanged: if (visible) keys.forceActiveFocus()

      Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
          if (event.key === Qt.Key_Escape) Panels.timer = false;
          else if (event.key === Qt.Key_S) Timers.toggle();
          else if (event.key === Qt.Key_R) Timers.reset();
          else return;
          event.accepted = true;
        }
      }

      MouseArea {
        anchors.fill: parent
        onClicked: Panels.timer = false
      }

      Rectangle {
        y: Theme.barHeight + 6
        x: Math.max(8, Math.min((Panels.timerX > 0 ? Panels.timerX : win.width / 2) - width / 2, win.width - width - 8))
        width: 340
        height: content.implicitHeight + 32
        color: Theme.bg
        border.color: Theme.accent
        border.width: 2

        MouseArea { anchors.fill: parent } // keep clicks inside from closing the panel

        ColumnLayout {
          id: content
          anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
          spacing: 12

          // Timer and stopwatch. The mode is locked while one is running or paused.
          Segmented {
            Layout.leftMargin: 0
            Layout.rightMargin: 0
            enabled: !Timers.active
            opacity: enabled ? 1 : 0.5
            options: [{ label: "󰔛 Timer", value: "timer" }, { label: "󱎫 Stopwatch", value: "stopwatch" }]
            current: Timers.state.mode
            onChosen: value => Timers.setMode(value)
          }

          Label {
            Layout.alignment: Qt.AlignHCenter
            text: Timers.panelText
            color: Timers.active || Timers.state.durationMs > 0 ? Theme.fgBright : Theme.fgDark
            opacity: Timers.active && !Timers.running ? 0.6 : 1
            font.pixelSize: 36
            font.bold: true
            font.features: { "tnum": 1 }
          }

          // Presets and a duration of your own: 7, 7m, 1:30, 90s, 1h30.
          RowLayout {
            visible: Timers.isTimer
            Layout.fillWidth: true
            spacing: 6

            Repeater {
              model: Timers.presets
              Button {
                required property var modelData
                text: Timers.presetLabel(modelData)
                onClicked: Timers.start(modelData * 60000)
              }
            }

            Rectangle {
              Layout.preferredWidth: 90
              implicitHeight: 30
              color: Theme.bgLight
              border.width: 1
              border.color: custom.activeFocus ? Theme.accent : Theme.muted

              TextInput {
                id: custom
                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.fg
                selectionColor: Theme.selection
                font.family: Theme.font
                font.pixelSize: 12
                maximumLength: 12
                clip: true

                function done() {
                  text = "";
                  keys.forceActiveFocus();
                }
                Keys.onPressed: event => {
                  if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    const ms = Timers.parse(text);
                    if (ms > 0) { Timers.start(ms); done(); }
                    event.accepted = true;
                  } else if (event.key === Qt.Key_Escape) {
                    done();
                    event.accepted = true;
                  }
                }
              }
              Text {
                textFormat: Text.PlainText
                anchors { fill: parent; leftMargin: 8 }
                verticalAlignment: Text.AlignVCenter
                visible: custom.text === "" && !custom.activeFocus
                text: "7m, 1:30"
                color: Theme.fgDark
                font.family: Theme.font
                font.pixelSize: 12
              }
            }
          }

          // −1 min, start/pause, reset, +1 min.
          RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 10
            Arrow {
              visible: Timers.isTimer
              icon: "󰍴"
              enabled: Timers.active
              opacity: enabled ? 1 : 0.35
              onClicked: Timers.adjust(-60000)
            }
            Arrow {
              icon: Timers.running ? "󰏤" : "󰐊"
              border.width: 1
              border.color: Theme.muted
              enabled: Timers.running || Timers.active || !Timers.isTimer || Timers.state.durationMs > 0
              opacity: enabled ? 1 : 0.35
              onClicked: Timers.toggle()
            }
            Arrow {
              icon: "󰑓"
              enabled: Timers.active
              opacity: enabled ? 1 : 0.35
              onClicked: Timers.reset()
            }
            Arrow {
              visible: Timers.isTimer
              icon: "󰐕"
              enabled: Timers.active
              opacity: enabled ? 1 : 0.35
              onClicked: Timers.adjust(60000)
            }
          }
        }
      }
    }
  }
}
