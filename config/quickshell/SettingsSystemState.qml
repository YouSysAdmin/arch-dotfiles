// The machine's state behind the System page of the settings panel
// (SettingsSystem.qml shows it): passwordless sudo, autologin, the kernel log
// while sleeping. Not settings.lua values: read again each time the panel opens.

import Quickshell
import Quickshell.Io
import QtQuick
import "ui"

Scope {
  id: root

  function refresh() {
    sudoError = "";
    autologinError = "";
    checkSudo.run();
    checkAutologin.run();
    checkSleepLog.run();
  }

  // Passwordless sudo: not a settings.lua value but the system's state, read
  // with `sudo -k -n true` (-k: a cached password doesn't count). Turning it on
  // asks for the password through pkexec, so the panel hides (`authorizing`)
  // meanwhile to let the polkit agent's window take the keyboard. Turning it
  // off needs none.
  property bool sudoNoPasswd: false
  property bool authorizing: false
  property string sudoError: ""
  Command {
    id: checkSudo
    command: ["sudo", "-k", "-n", "true"]
    onDone: (out, err, code) => root.sudoNoPasswd = code === 0
  }
  Process {
    id: setSudo
    stderr: StdioCollector { id: setSudoErr }
    onExited: code => {
      root.authorizing = false;
      // 126/127: the password dialog was dismissed.
      root.sudoError = code === 0 || code === 126 || code === 127 ? "" : setSudoErr.text.trim();
      checkSudo.run();
    }
  }
  function toggleSudo() {
    if (setSudo.running) return;
    const on = !root.sudoNoPasswd;
    root.sudoError = "";
    if (on) {
      root.authorizing = true;
      setSudo.command = ["pkexec", "/usr/local/bin/sudo-nopasswd", "on"];
    } else {
      setSudo.command = ["sudo", "-n", "/usr/local/bin/sudo-nopasswd", "off"];
    }
    setSudo.running = true;
  }

  // Autologin on tty1: on while ~/.autologin exists. getty looks for the file at
  // every start (bin/install-system.sh), so creating or removing it is enough.
  readonly property string autologinFile: Quickshell.env("HOME") + "/.autologin"
  property bool autologin: false
  property string autologinError: ""
  Command {
    id: checkAutologin
    command: ["test", "-e", root.autologinFile]
    onDone: (out, err, code) => root.autologin = code === 0
  }
  Command {
    id: setAutologin
    onDone: (out, err, code) => {
      root.autologinError = code === 0 ? "" : err.trim();
      checkAutologin.run();
    }
  }
  function toggleAutologin() {
    if (setAutologin.running) return;
    root.autologinError = "";
    setAutologin.run(root.autologin ? ["rm", "-f", root.autologinFile] : ["touch", root.autologinFile]);
  }

  // Kernel log while sleeping: on while ~/.sleep-log exists. The sleep hook
  // (system/base/usr/lib/systemd/system-sleep/sleep-log) looks for it each time.
  readonly property string sleepLogFile: Quickshell.env("HOME") + "/.sleep-log"
  property bool sleepLog: false
  Command {
    id: checkSleepLog
    command: ["test", "-e", root.sleepLogFile]
    onDone: (out, err, code) => root.sleepLog = code === 0
  }
  Command {
    id: setSleepLog
    onDone: () => checkSleepLog.run()
  }
  function toggleSleepLog() {
    if (setSleepLog.running) return;
    setSleepLog.run(root.sleepLog ? ["rm", "-f", root.sleepLogFile] : ["touch", root.sleepLogFile]);
  }
}
