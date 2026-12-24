// System page of the settings panel: switches for the machine's state
// (SettingsSystemState.qml).

import QtQuick
import QtQuick.Layouts
import "ui"

ColumnLayout {
  id: root

  required property SettingsSystemState system
  // Before the titles, in search results.
  property string prefix: ""

  Layout.fillWidth: true
  spacing: 2

  GroupTitle { text: root.prefix + "Security" }
  ToggleRow {
    title: "Passwordless sudo"
    note: "sudo without the password prompt. Turning it on asks for it once"
    error: root.system.sudoError
    checked: root.system.sudoNoPasswd
    onToggled: root.system.toggleSudo()
  }
  ToggleRow {
    title: "Autologin"
    note: "Straight to the desktop at boot, without the login password (~/.autologin)"
    error: root.system.autologinError
    checked: root.system.autologin
    onToggled: root.system.toggleAutologin()
  }

  GroupTitle { text: root.prefix + "Troubleshooting" }
  ToggleRow {
    title: "Kernel log while sleeping"
    note: "Suspend and hibernate show the kernel's messages on a text console (tty2), so a hang leaves its last lines on screen (~/.sleep-log)"
    checked: root.system.sleepLog
    onToggled: root.system.toggleSleepLog()
  }
}
