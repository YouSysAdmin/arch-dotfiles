// Snapshots plugin: Btrfs snapshots of / (snapper), from the launcher, the
// settings panel or `qs ipc call snapshots toggle`. Esc or a click outside closes it.
//   Up/Down   choose        N   new snapshot      Del   delete (asks first)
//   R         roll back to the chosen one (asks first, then pkexec snapshot-rollback)
//
// Listing, creating and deleting go through snapperd (wheel is allowed in
// /etc/snapper/configs/root). The rollback needs root and takes effect at the
// next boot. Without snapper (e.g. / on ext4) the panel says so.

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

  // Only where / is on Btrfs with snapper (system/btrfs).
  property bool available: false
  Process {
    running: true
    command: ["test", "-x", "/usr/local/bin/snapshot-rollback"]
    onExited: code => root.available = code === 0
  }

  // In the app launcher.
  readonly property string title: "Snapshots"
  readonly property string icon: "󰁯"
  readonly property var launcherItems: available
    ? [{ id: "snapshots", text: "Snapshots", detail: "Btrfs snapshots of /, roll back", icon: root.icon, keywords: "snapper btrfs backup restore rollback undo update", run: () => root.open = true }] : []
  // A button on the settings panel's System page.
  readonly property var settingsLink: ({ page: "system", label: "󰁯  Snapshots" })

  IpcHandler {
    target: "snapshots"
    function toggle(): void { root.open = !root.open }
  }

  // Newest first: { number, type, pre, date, description, important, cleanup }
  property var snapshots: []
  property int selected: 0
  property string error: ""
  property bool answered: false   // snapper answered for config "root"
  property bool loading: false
  property bool creating: false      // description input shown
  // Waiting for a yes: "rollback" or "delete" ("": nothing asked), and the
  // snapshot it's about. Kept apart from `current`, which moves with the list.
  property string confirm: ""
  property var asked: null
  function ask(what) {
    if (!root.current) return;
    root.asked = root.current;
    root.confirm = what;
  }
  readonly property var current: snapshots[selected] ?? null

  onOpenChanged: if (open) {
    root.error = "";
    root.creating = false;
    root.confirm = "";
    root.selected = 0;
    reload();
  }

  function reload() {
    root.loading = true;
    list.run();
  }

  Command {
    id: list
    command: ["snapper", "--jsonout", "-c", "root", "list"]
    // Also when snapper isn't installed (code -1).
    onDone: (out, err, code) => {
      root.loading = list.pending;
      if (code !== 0) {
        root.answered = false;
        root.snapshots = [];
        root.error = err.trim();
        return;
      }
      // Stay on the same snapshot when others came or went. The top one is just
      // the newest.
      const number = root.selected > 0 ? root.current?.number : undefined;
      try {
        const all = JSON.parse(out).root ?? [];
        root.snapshots = all.filter(s => s.number > 0).reverse().map(s => ({
          number: s.number,
          type: s.type ?? "single",
          pre: s["pre-number"] ?? 0,
          date: String(s.date ?? "").replace(/:\d\d$/, ""),
          description: String(s.description ?? ""),
          important: (s.userdata?.important ?? "") === "yes",
          cleanup: String(s.cleanup ?? ""),
        }));
        root.answered = true;
      } catch (e) {
        root.snapshots = [];
      }
      const i = root.snapshots.findIndex(s => s.number === number);
      root.selected = i >= 0 ? i : Math.min(root.selected, Math.max(0, root.snapshots.length - 1));
    }
  }

  // create / delete (snapperd), one after the other. The output is only needed
  // for errors.
  Command {
    id: change
    queue: true
    onDone: (out, err, code) => {
      if (code !== 0) root.error = err.trim() || "snapper failed";
      root.reload();
    }
  }

  function create(description) {
    root.creating = false;
    root.error = "";
    // No cleanup algorithm: kept until deleted here.
    change.run(["snapper", "-c", "root", "create", "-t", "single",
                "-d", description.trim() || "manual snapshot", "--userdata", "important=yes"]);
  }

  function remove() {
    if (!root.asked) return;
    root.confirm = "";
    root.error = "";
    change.run(["snapper", "-c", "root", "delete", String(root.asked.number)]);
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
    if (!root.asked) return;
    rollback.number = root.asked.number;
    rollback.reboot = reboot;
    rollback.command = ["pkexec", "/usr/local/bin/snapshot-rollback", String(root.asked.number)];
    root.confirm = "";
    root.open = false;
    rollback.running = true;
  }

  function label(s) {
    if (s.type === "pre") return "before";
    if (s.type === "post") return "after";
    return s.cleanup === "" ? "manual" : "";
  }

  PopupPanel {
    id: panel
    open: root.open
    namespace: "snapshots-panel"
    dim: 0.6
    placement: "center"
    cardWidth: 720
    onCloseRequested: root.open = false
    onShown: item => item.reset()
    onKeyPressed: event => {
      const n = root.snapshots.length;
      if (event.key === Qt.Key_Escape) {
        if (root.confirm === "") return;
        root.confirm = "";
      } else if (event.key === Qt.Key_Delete) {
        // Held down it would confirm itself.
        if (event.isAutoRepeat) {}
        else if (root.confirm === "") root.ask("delete");
        else if (root.confirm === "delete") root.remove();
      } else if (root.confirm !== "") {
        return;
      } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
        if (n) root.selected = Math.min(n - 1, root.selected + 1);
      } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
        if (n) root.selected = Math.max(0, root.selected - 1);
      } else if (event.key === Qt.Key_N) {
        if (root.answered) panel.item.startCreating();
      } else if (event.key === Qt.Key_R) {
        root.ask("rollback");
      } else {
        return;
      }
      event.accepted = true;
    }

    ColumnLayout {
      id: content
      spacing: 6

      function reset() { listView.positionViewAtBeginning(); }
      // The description field for a new snapshot, with the keyboard in it.
      function startCreating() {
        root.creating = true;
        description.text = "";
        description.focusInput();
      }

      SectionHeader {
        icon: "󰁯"
        title: "Snapshots of /"
        checked: true
        showToggle: false
        action: root.answered && !root.creating ? "New snapshot" : ""
        onActionClicked: content.startCreating()
      }

      // New snapshot: description, Enter creates.
      InputField {
        id: description
        visible: root.creating
        Layout.fillWidth: true
        Layout.leftMargin: 10
        Layout.rightMargin: 10
        fontSize: 12
        selectionColor: Theme.selection
        maximumLength: 120
        placeholder: "Description, Enter to create (kept until you delete it)"
        onAccepted: { root.create(text); panel.focusKeys(); }
        onEscaped: { root.creating = false; panel.focusKeys(); }
      }

      Text {
        textFormat: Text.PlainText
        visible: !root.loading && (root.error !== "" || !root.answered || root.snapshots.length === 0)
        Layout.fillWidth: true
        Layout.leftMargin: 10
        Layout.rightMargin: 10
        wrapMode: Text.WordWrap
        text: !root.answered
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
            onClicked: { root.selected = row.index; root.confirm = ""; panel.focusKeys(); }
          }
        }
      }

      Divider {}

      // Rollback and delete ask first.
      Text {
        textFormat: Text.PlainText
        visible: root.confirm !== ""
        Layout.fillWidth: true
        Layout.leftMargin: 10
        Layout.rightMargin: 10
        wrapMode: Text.WordWrap
        text: root.confirm === "rollback"
            ? `Roll / back to #${root.asked.number} (${root.asked.date})? It takes effect after a reboot. `
              + "The current state is kept as a snapshot, so this can be undone. /home and logs are not touched."
            : root.confirm === "delete"
            ? `Delete #${root.asked.number} (${root.asked.date})? This can't be undone. Del again deletes it.`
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
          visible: root.confirm === "rollback"
          text: "Roll back and reboot"
          primary: true
          onClicked: root.rollbackTo(true)
        }
        Button {
          visible: root.confirm === "rollback"
          text: "Roll back, reboot later"
          onClicked: root.rollbackTo(false)
        }
        Button {
          visible: root.confirm === "delete"
          text: "Delete #" + (root.asked?.number ?? "")
          primary: true
          onClicked: root.remove()
        }
        Button {
          visible: root.confirm !== ""
          text: "Cancel"
          onClicked: root.confirm = ""
        }

        Button {
          visible: root.confirm === "" && root.current !== null
          text: "Roll back to #" + (root.current?.number ?? "") + "…"
          onClicked: root.ask("rollback")
        }
        Button {
          visible: root.confirm === "" && root.current !== null
          text: "Delete #" + (root.current?.number ?? "") + "…"
          onClicked: root.ask("delete")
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
