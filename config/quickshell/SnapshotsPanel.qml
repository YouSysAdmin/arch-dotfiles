// Btrfs snapshots of / (snapper), from the settings panel or
// `qs ipc call snapshots toggle`. Esc or a click outside closes it.
//   Up/Down   choose        N   new snapshot      Del   delete
//   R         roll back to the chosen one (asks first, then pkexec snapshot-rollback)
//
// Listing, creating and deleting go through snapperd (wheel is allowed in
// /etc/snapper/configs/root). The rollback needs root and takes effect at the
// next boot. Without snapper (e.g. / on ext4) the panel says so.

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "ui"

Scope {
  id: root

  readonly property bool open: Panels.snapshots

  // Newest first: { number, type, pre, date, description, important, cleanup }
  property var snapshots: []
  property int selected: 0
  property string error: ""
  property bool available: false   // snapper answered for config "root"
  property bool loading: false
  property bool creating: false      // description input shown
  property bool confirm: false       // rollback confirmation shown
  readonly property var current: snapshots[selected] ?? null

  onOpenChanged: if (open) {
    root.error = "";
    root.creating = false;
    root.confirm = false;
    reload();
  }

  function reload() {
    root.loading = true;
    list.running = true;
  }

  Process {
    id: list
    command: ["snapper", "--jsonout", "-c", "root", "list"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const all = JSON.parse(text).root ?? [];
          root.snapshots = all.filter(s => s.number > 0).reverse().map(s => ({
            number: s.number,
            type: s.type ?? "single",
            pre: s["pre-number"] ?? 0,
            date: String(s.date ?? "").replace(/:\d\d$/, ""),
            description: String(s.description ?? ""),
            important: (s.userdata?.important ?? "") === "yes",
            cleanup: String(s.cleanup ?? ""),
          }));
          root.selected = Math.min(root.selected, Math.max(0, root.snapshots.length - 1));
          root.available = true;
        } catch (e) {
          root.snapshots = [];
        }
      }
    }
    stderr: StdioCollector { id: listErr }
    // Also when snapper isn't installed and the process never starts.
    onRunningChanged: if (!running) root.loading = false
    onExited: code => {
      if (code !== 0) {
        root.available = false;
        root.snapshots = [];
        root.error = listErr.text.trim();
      }
    }
  }

  // create / delete (snapperd). The output is only needed for errors.
  Process {
    id: change
    stderr: StdioCollector { id: changeErr }
    onExited: code => {
      root.error = code === 0 ? "" : (changeErr.text.trim() || "snapper failed");
      root.reload();
    }
  }

  function create(description) {
    root.creating = false;
    // No cleanup algorithm: kept until deleted here.
    change.command = ["snapper", "-c", "root", "create", "-t", "single",
                      "-d", description.trim() || "manual snapshot", "--userdata", "important=yes"];
    change.running = true;
  }

  function remove() {
    if (!root.current) return;
    change.command = ["snapper", "-c", "root", "delete", String(root.current.number)];
    change.running = true;
  }

  // The rollback asks for the password (polkit agent), so the panel closes
  // first and the result comes as a notification.
  Process {
    id: rollback
    property int number: 0
    property bool reboot: false
    stdout: StdioCollector { id: rollbackOut }
    stderr: StdioCollector { id: rollbackErr }
    onExited: code => {
      if (code === 0) {
        if (reboot) {
          Quickshell.execDetached(["systemctl", "reboot"]);
        } else {
          Quickshell.execDetached(["notify-send", "-a", "Snapshots", "--",
                                   `Rolled back to snapshot #${number}`, "Takes effect after a reboot."]);
        }
      } else if (code !== 126 && code !== 127) { // 126/127: password dialog dismissed
        Quickshell.execDetached(["notify-send", "-a", "Snapshots", "-u", "critical", "--",
                                 "Rollback failed", (rollbackErr.text.trim() || rollbackOut.text.trim()).slice(-400)]);
      }
    }
  }

  function rollbackTo(reboot) {
    if (!root.current) return;
    rollback.number = root.current.number;
    rollback.reboot = reboot;
    rollback.command = ["pkexec", "/usr/local/bin/snapshot-rollback", String(root.current.number)];
    root.confirm = false;
    Panels.snapshots = false;
    rollback.running = true;
  }

  function label(s) {
    if (s.type === "pre") return "before";
    if (s.type === "post") return "after";
    return s.cleanup === "" ? "manual" : "";
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      required property var modelData

      screen: modelData
      visible: root.open && Hyprland.focusedMonitor?.name === modelData.name
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: Qt.alpha(Theme.bgDarker, 0.6)

      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: "snapshots-panel"

      onVisibleChanged: if (visible) {
        keys.forceActiveFocus();
        listView.positionViewAtBeginning();
      }

      MouseArea {
        anchors.fill: parent
        onClicked: Panels.snapshots = false
      }

      Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
          const n = root.snapshots.length;
          if (event.key === Qt.Key_Escape) {
            if (root.confirm) root.confirm = false;
            else Panels.snapshots = false;
          } else if (root.confirm) {
            return;
          } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
            if (n) root.selected = Math.min(n - 1, root.selected + 1);
          } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
            if (n) root.selected = Math.max(0, root.selected - 1);
          } else if (event.key === Qt.Key_N) {
            if (root.available) { root.creating = true; description.text = ""; description.forceActiveFocus(); }
          } else if (event.key === Qt.Key_Delete) {
            root.remove();
          } else if (event.key === Qt.Key_R) {
            if (root.current) root.confirm = true;
          } else {
            return;
          }
          event.accepted = true;
        }
      }

      Rectangle {
        anchors.centerIn: parent
        width: Math.min(720, parent.width - 40)
        height: Math.min(content.implicitHeight + 24, parent.height * 0.85)
        color: Theme.bg
        border.color: Theme.accent
        border.width: 2

        MouseArea { anchors.fill: parent } // clicks inside don't close

        ColumnLayout {
          id: content
          anchors { fill: parent; margins: 12 }
          spacing: 6

          SectionHeader {
            icon: "󰁯"
            title: "Snapshots of /"
            checked: true
            showToggle: false
            action: root.available && !root.creating ? "New snapshot" : ""
            onActionClicked: { root.creating = true; description.text = ""; description.forceActiveFocus(); }
          }

          // New snapshot: description, Enter creates.
          Rectangle {
            visible: root.creating
            Layout.fillWidth: true
            Layout.leftMargin: 10
            Layout.rightMargin: 10
            implicitHeight: 30
            color: Theme.bgLight
            border.color: description.activeFocus ? Theme.accent : Theme.muted
            border.width: 1

            TextInput {
              id: description
              anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
              verticalAlignment: TextInput.AlignVCenter
              color: Theme.fgBright
              selectionColor: Theme.selection
              font.family: Theme.font
              font.pixelSize: 12
              maximumLength: 120
              clip: true
              Keys.onReturnPressed: { root.create(text); keys.forceActiveFocus(); }
              Keys.onEnterPressed: { root.create(text); keys.forceActiveFocus(); }
              Keys.onEscapePressed: { root.creating = false; keys.forceActiveFocus(); }
            }
            Text {
              textFormat: Text.PlainText
              visible: description.text === ""
              anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
              text: "Description, Enter to create (kept until you delete it)"
              color: Theme.fgDark
              font.family: Theme.font
              font.pixelSize: 12
            }
          }

          Text {
            textFormat: Text.PlainText
            visible: !root.loading && (root.error !== "" || !root.available || root.snapshots.length === 0)
            Layout.fillWidth: true
            Layout.leftMargin: 10
            Layout.rightMargin: 10
            wrapMode: Text.WordWrap
            text: !root.available
                ? "Snapshots need / on Btrfs with snapper set up (bin/install-packages.sh, bin/install-system.sh)." + (root.error ? "\n" + root.error : "")
                : root.error !== "" ? root.error : "No snapshots yet."
            color: root.error !== "" ? Theme.red : Theme.fgDark
            font.family: Theme.font
            font.pixelSize: 12
          }

          ListView {
            id: listView
            visible: root.snapshots.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 420)
            clip: true
            model: root.snapshots
            currentIndex: root.selected
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 0

            delegate: Rectangle {
              id: row
              required property var modelData
              required property int index
              width: ListView.view.width
              implicitHeight: 30
              color: index === root.selected ? Theme.selection : area.containsMouse ? Theme.bgLight : "transparent"

              RowLayout {
                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                spacing: 12

                Text {
                  textFormat: Text.PlainText
                  text: "#" + row.modelData.number
                  color: row.modelData.important ? Theme.accent : Theme.fg
                  font.family: Theme.font
                  font.pixelSize: 12
                  Layout.preferredWidth: 44
                }
                Text {
                  textFormat: Text.PlainText
                  text: row.modelData.date
                  color: Theme.fgDark
                  font.family: Theme.font
                  font.pixelSize: 12
                  Layout.preferredWidth: 130
                }
                Text {
                  textFormat: Text.PlainText
                  text: root.label(row.modelData)
                  color: row.modelData.type === "pre" ? Theme.yellow : row.modelData.type === "post" ? Theme.green : Theme.magenta
                  font.family: Theme.font
                  font.pixelSize: 12
                  Layout.preferredWidth: 52
                }
                Text {
                  textFormat: Text.PlainText
                  text: row.modelData.description
                  color: index === root.selected ? Theme.fgBright : Theme.fg
                  font.family: Theme.font
                  font.pixelSize: 12
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                }
              }

              MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                onClicked: { root.selected = row.index; root.confirm = false; keys.forceActiveFocus(); }
              }
            }
          }

          Rectangle { Layout.fillWidth: true; Layout.topMargin: 4; implicitHeight: 1; color: Theme.muted }

          // Rollback confirmation.
          Text {
            textFormat: Text.PlainText
            visible: root.confirm && root.current !== null
            Layout.fillWidth: true
            Layout.leftMargin: 10
            Layout.rightMargin: 10
            wrapMode: Text.WordWrap
            text: root.current
                ? `Roll / back to #${root.current.number} (${root.current.date})? It takes effect after a reboot. `
                  + "The current state is kept as a snapshot, so this can be undone. /home and logs are not touched."
                : ""
            color: Theme.yellow
            font.family: Theme.font
            font.pixelSize: 12
          }

          RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 10
            Layout.rightMargin: 10
            spacing: 6

            Button {
              visible: root.confirm
              text: "Roll back and reboot"
              primary: true
              onClicked: root.rollbackTo(true)
            }
            Button {
              visible: root.confirm
              text: "Roll back, reboot later"
              onClicked: root.rollbackTo(false)
            }
            Button {
              visible: root.confirm
              text: "Cancel"
              onClicked: root.confirm = false
            }

            Button {
              visible: !root.confirm && root.current !== null
              text: "Roll back to #" + (root.current?.number ?? "") + "…"
              onClicked: root.confirm = true
            }
            Button {
              visible: !root.confirm && root.current !== null
              text: "Delete #" + (root.current?.number ?? "")
              onClicked: root.remove()
            }
          }

          Text {
            textFormat: Text.PlainText
            Layout.fillWidth: true
            Layout.leftMargin: 10
            Layout.rightMargin: 10
            text: "↑↓ choose   N new   Del delete   R roll back   Esc close"
            color: Theme.fgDark
            font.family: Theme.font
            font.pixelSize: 11
          }
        }
      }
    }
  }
}
