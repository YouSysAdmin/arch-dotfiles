// Countdown timer and stopwatch under the bar's timer icon (click it, or
// `qs ipc call timer panel`). The state lives in Timers.qml, so it keeps
// running with the panel closed. Presets (shell.timer_presets) or a duration
// of your own (7, 7m, 1:30, 90s, 1h30). s starts or pauses, r resets, Esc or a
// click outside closes.

import Quickshell
import QtQuick
import QtQuick.Layouts
import "ui"

Scope {
  id: root

  readonly property bool open: Panels.timer

  PopupPanel {
    id: panel
    open: root.open
    namespace: "timer-panel"
    placement: "top"
    anchorX: Panels.timerX
    cardWidth: 340
    padding: 16
    onCloseRequested: Panels.timer = false
    onKeyPressed: event => {
      if (event.key === Qt.Key_S) Timers.toggle();
      else if (event.key === Qt.Key_R) Timers.reset();
      else return;
      event.accepted = true;
    }

    ColumnLayout {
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
        horizontalAlignment: Text.AlignHCenter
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
              panel.focusKeys();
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
        IconButton {
          visible: Timers.isTimer
          icon: "󰍴"
          enabled: Timers.active
          opacity: enabled ? 1 : 0.35
          onClicked: Timers.adjust(-60000)
        }
        IconButton {
          icon: Timers.running ? "󰏤" : "󰐊"
          border.width: 1
          border.color: Theme.muted
          enabled: Timers.running || Timers.active || !Timers.isTimer || Timers.state.durationMs > 0
          opacity: enabled ? 1 : 0.35
          onClicked: Timers.toggle()
        }
        IconButton {
          icon: "󰑓"
          enabled: Timers.active
          opacity: enabled ? 1 : 0.35
          onClicked: Timers.reset()
        }
        IconButton {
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
