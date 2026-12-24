// Timer plugin: countdown and stopwatch under the bar's timer icon (click it, or
// `qs ipc call timer panel`). The state lives in TimerService.qml, so it keeps
// running with the panel closed. Presets (the `presets` setting) or a duration
// of your own (7, 7m, 1:30, 90s, 1h30). s starts or pauses, r resets, Esc or a
// click outside closes.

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
  readonly property var service: timers

  // For a plugin group (Plugins.qml).
  readonly property string title: "Timer"
  readonly property string icon: "󰔛"
  readonly property string status: timers.active ? "on" : "off"

  // In the app launcher.
  readonly property var launcherItems: [
    { id: "timer", text: "Timer", detail: "Countdown and stopwatch", icon: root.icon, keywords: "stopwatch countdown pomodoro alarm", run: () => root.open = true },
  ]

  TimerService {
    id: timers
    settings: root.settings
    fast: root.open
  }

  // `qs ipc call timer start 25m` (7, 7m, 1:30, 90s, 1h30), `... toggle`, `... reset`,
  // `... stopwatch`, `... panel` (opens the timer panel).
  IpcHandler {
    target: "timer"
    function panel(): void { root.open = !root.open }
    function start(duration: string): void { timers.start(timers.parse(duration)) }
    function stopwatch(): void { timers.reset(); timers.setMode("stopwatch"); timers.toggle() }
    function toggle(): void { timers.toggle() }
    function reset(): void { timers.reset() }
  }

  PopupPanel {
    id: panel
    open: root.open
    namespace: "timer-panel"
    placement: "top"
    anchorX: root.panelX
    cardWidth: 340
    padding: 16
    onCloseRequested: root.open = false
    onKeyPressed: event => {
      if (event.key === Qt.Key_S) timers.toggle();
      else if (event.key === Qt.Key_R) timers.reset();
      else return;
      event.accepted = true;
    }

    ColumnLayout {
      spacing: 12

      // Timer and stopwatch. The mode is locked while one is running or paused.
      Segmented {
        Layout.leftMargin: 0
        Layout.rightMargin: 0
        enabled: !timers.active
        opacity: enabled ? 1 : 0.5
        options: [{ label: "󰔛 Timer", value: "timer" }, { label: "󱎫 Stopwatch", value: "stopwatch" }]
        current: timers.state.mode
        onChosen: value => timers.setMode(value)
      }

      Label {
        Layout.alignment: Qt.AlignHCenter
        text: timers.panelText
        color: timers.active || timers.state.durationMs > 0 ? Theme.fgBright : Theme.fgDark
        opacity: timers.active && !timers.running ? 0.6 : 1
        font.pixelSize: 36
        horizontalAlignment: Text.AlignHCenter
        font.bold: true
        font.features: { "tnum": 1 }
      }

      // Presets and a duration of your own: 7, 7m, 1:30, 90s, 1h30.
      RowLayout {
        visible: timers.isTimer
        Layout.fillWidth: true
        spacing: 6

        Repeater {
          model: timers.presets
          Button {
            required property var modelData
            text: timers.presetLabel(modelData)
            onClicked: timers.start(modelData * 60000)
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
                const ms = timers.parse(text);
                if (ms > 0) { timers.start(ms); done(); }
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
          visible: timers.isTimer
          icon: "󰍴"
          enabled: timers.active
          opacity: enabled ? 1 : 0.35
          onClicked: timers.adjust(-60000)
        }
        IconButton {
          icon: timers.running ? "󰏤" : "󰐊"
          border.width: 1
          border.color: Theme.muted
          enabled: timers.running || timers.active || !timers.isTimer || timers.state.durationMs > 0
          opacity: enabled ? 1 : 0.35
          onClicked: timers.toggle()
        }
        IconButton {
          icon: "󰑓"
          enabled: timers.active
          opacity: enabled ? 1 : 0.35
          onClicked: timers.reset()
        }
        IconButton {
          visible: timers.isTimer
          icon: "󰐕"
          enabled: timers.active
          opacity: enabled ? 1 : 0.35
          onClicked: timers.adjust(60000)
        }
      }
    }
  }
}
