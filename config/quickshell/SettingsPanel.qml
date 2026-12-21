// Settings panel (SUPER+CTRL+S, `qs ipc call settings toggle`): a form for the
// fields listed in hypr/settings-schema.lua, in pages (the sidebar) of groups.
// Typing searches every page. Up/Down or Ctrl+1..9 switch pages, Esc or a
// click outside closes it. A dot marks pages with values changed here.
//
// Changes go to ~/.local/state/hypr/settings-ui.lua (a Lua table that
// hypr/settings.lua merges between the hardware profile and
// settings-local.lua), then Hyprland reloads its config. Fields set in
// settings-local.lua win and show as locked. "Reset" drops the panel's value.

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "ui"

Scope {
  id: root

  readonly property bool open: Panels.settings
  readonly property var data: Settings.get("settings_panel", null)
  readonly property var sections: data?.sections ?? []
  readonly property var pages: data?.pages ?? []
  // The page on screen (kept between openings).
  property string page: "appearance"
  readonly property var pageInfo: pages.find(p => p.id === page) ?? pages[0] ?? ({ id: "", title: "", icon: "" })
  function groupsOf(id) { return sections.filter(sec => sec.page === id); }
  function pageModified(id) { return groupsOf(id).some(sec => sec.fields.some(f => f.changed)); }
  function pageTitle(id) { return (pages.find(p => p.id === id) ?? {}).title ?? ""; }
  function step(delta) {
    const i = pages.findIndex(p => p.id === root.pageInfo.id);
    const next = pages[Math.max(0, Math.min(pages.length - 1, i + delta))];
    if (next) root.page = next.id;
  }
  // Panels a page links to.
  readonly property var pagePanels: ({
    appearance: [{ label: "󰏘  Theme", panel: "themes" }, { label: "󰸉  Wallpaper", panel: "wallpaper" }],
    display: [{ label: "󰍹  Display panel", panel: "display" }],
    power: [{ label: "󰁹  Battery panel", panel: "battery" }],
  })
  readonly property var errors: data?.errors ?? []
  property string query: ""

  // The panel's values, { section: { key: value } }. Taken from the settings
  // file on open, then edited here, so quick changes don't wait for a reload.
  property var values: ({})

  // Snapshots button: only where / is on Btrfs with snapper (system/btrfs).
  property bool hasSnapshots: false
  Process {
    id: checkSnapshots
    command: ["test", "-x", "/usr/local/bin/snapshot-rollback"]
    onExited: code => root.hasSnapshots = code === 0
  }

  // Passwordless sudo: not a settings.lua value but the system's state, read
  // with `sudo -k -n true` (-k: a cached password doesn't count). Turning it on
  // asks for the password through pkexec, so the panel hides meanwhile to let
  // the polkit agent's window take the keyboard. Turning it off needs none.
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
  function setSudoNoPasswd(on) {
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

  // Workspaces page, its desks: the desk being renamed, and the one asked to
  // delete (a second click deletes it).
  property string deskRenaming: ""
  property string deskDeleting: ""

  onOpenChanged: if (open) {
    root.deskRenaming = "";
    root.deskDeleting = "";
    Desks.refresh();
    checkSnapshots.running = true;
    checkSudo.run();
    root.sudoError = "";
    checkAutologin.run();
    root.autologinError = "";
    checkSleepLog.run();
    root.query = "";
    root.values = JSON.parse(JSON.stringify(data?.ui ?? {}));
    if (Panels.settingsPage !== "" && pages.some(p => p.id === Panels.settingsPage)) root.page = Panels.settingsPage;
    Panels.settingsPage = "";
  }

  // value === undefined, or the default (`base`), resets the field.
  function set(section, key, value, base) {
    const v = JSON.parse(JSON.stringify(root.values));
    if (value === undefined || JSON.stringify(value) === JSON.stringify(base)) {
      if (v[section]) {
        delete v[section][key];
        if (Object.keys(v[section]).length === 0) delete v[section];
      }
    } else {
      v[section] = v[section] || {};
      v[section][key] = value;
    }
    root.values = v;
    save();
  }

  function luaValue(value) {
    if (typeof value === "string") {
      return '"' + value.replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\n/g, "\\n") + '"';
    }
    if (Array.isArray(value)) return "{ " + value.map(luaValue).join(", ") + " }";
    if (value !== null && typeof value === "object") {
      // Plain identifier keys only (the schema's own field names).
      return "{ " + Object.keys(value).filter(k => /^[A-Za-z_][A-Za-z0-9_]*$/.test(k))
          .map(k => `${k} = ${luaValue(value[k])}`).join(", ") + " }";
    }
    return String(value);
  }

  function lua(values) {
    const lines = ["-- Written by the settings panel (Quickshell). Edit by hand in", "-- ~/.config/hypr/settings-local.lua instead, which wins over this file.", "return {"];
    for (const section of Object.keys(values).sort()) {
      lines.push(`  ${section} = {`);
      for (const key of Object.keys(values[section]).sort()) {
        lines.push(`    ${key} = ${luaValue(values[section][key])},`);
      }
      lines.push("  },");
    }
    lines.push("}");
    return lines.join("\n") + "\n";
  }

  // One write at a time. A change made meanwhile is written right after.
  property bool dirty: false
  function save() {
    if (writer.running) { root.dirty = true; return; }
    root.dirty = false;
    writer.command = ["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1.tmp" && mv "$1.tmp" "$1" && hyprctl reload >/dev/null',
                      "sh", root.data.file, root.lua(root.values)];
    writer.running = true;
  }
  Process {
    id: writer
    onExited: if (root.dirty) root.save()
  }

  function matches(section, field) {
    const q = root.query.trim().toLowerCase();
    if (q === "") return true;
    const words = q.split(/\s+/);
    const hay = [root.pageTitle(section.page), section.title, field.label, field.key, field.note || ""].join(" ").toLowerCase();
    return words.every(w => hay.includes(w));
  }

  function decimals(step) {
    const s = String(step);
    return s.includes(".") ? s.split(".")[1].length : 0;
  }

  function show(value, field) {
    const option = (field?.options || []).find(o => typeof o === "object" && o.value === value);
    if (option) return option.label;
    if (typeof value === "boolean") return value ? "on" : "off";
    if (value !== null && typeof value === "object") return "the default layout";
    if (value === "") return "empty";
    return String(value);
  }

  // One field: label and note on the left, the control on the right (the bar
  // layout editor goes under them, full width).
  component Field: ColumnLayout {
    id: row
    required property var section
    required property var field
    readonly property bool locked: field.locked
    readonly property var value: field.value

    Layout.fillWidth: true
    Layout.leftMargin: 10
    Layout.rightMargin: 10
    Layout.topMargin: 4
    Layout.bottomMargin: 4
    spacing: 8

    RowLayout {
      Layout.fillWidth: true
      spacing: 16

      // Takes what the control leaves (a preferred width of 0, so the wrapped
      // texts' full length doesn't push the control out). Label and note wrap.
      ColumnLayout {
        Layout.fillWidth: true
        Layout.preferredWidth: 0
        spacing: 1

        Text {
          textFormat: Text.PlainText
          Layout.fillWidth: true
          text: row.field.label
          color: row.locked ? Theme.fgDark : Theme.fg
          font.family: Theme.font
          font.pixelSize: 13
          wrapMode: Text.Wrap
        }
        Text {
          textFormat: Text.PlainText
          Layout.fillWidth: true
          visible: text !== ""
          text: row.locked ? "Set in settings-local.lua"
              : row.field.changed ? `${row.field.note ? row.field.note + " · " : ""}default: ${root.show(row.field.base, row.field)}`
              : (row.field.note || "")
          color: row.locked ? Theme.yellow : Theme.fgDark
          font.family: Theme.font
          font.pixelSize: 11
          wrapMode: Text.Wrap
        }
      }

      Text {
        textFormat: Text.PlainText
        visible: row.field.changed && !row.locked
        text: "Reset"
        color: resetArea.containsMouse ? Theme.accent : Theme.fgDark
        font.family: Theme.font
        font.pixelSize: 11
        MouseArea {
          id: resetArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: root.set(row.section.id, row.field.key, undefined, row.field.base)
        }
      }

      Item {
        visible: row.field.type !== "bar" && row.field.type !== "text"
        Layout.preferredWidth: 420
        implicitHeight: control.implicitHeight
        opacity: row.locked ? 0.45 : 1
        enabled: !row.locked

        Loader {
          id: control
          anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
          sourceComponent: row.field.type === "bar" || row.field.type === "text" ? null
              : row.field.type === "bool" ? boolControl
              : row.field.type === "number" ? numberControl
              : row.field.type === "choice" ? choiceControl : stringControl
        }

        Component {
          id: boolControl
          Item {
            implicitHeight: 22
            Toggle {
              anchors { right: parent.right; verticalCenter: parent.verticalCenter }
              checked: row.value === true
              onToggled: root.set(row.section.id, row.field.key, !row.value, row.field.base)
            }
          }
        }

        Component {
          id: numberControl
          RowLayout {
            id: num
            spacing: 10
            property real current: row.value
            readonly property real min: row.field.min
            readonly property real max: row.field.max
            readonly property real step: row.field.step || 1

            function snap(v) {
              const s = Math.round((min + v * (max - min)) / step) * step;
              return Number(Math.max(min, Math.min(max, s)).toFixed(root.decimals(step)));
            }
            function commit() {
              if (num.current !== row.value) root.set(row.section.id, row.field.key, num.current, row.field.base);
            }

            Slider {
              Layout.fillWidth: true
              value: (num.current - num.min) / (num.max - num.min)
              onMoved: v => num.current = num.snap(v)
              onReleased: num.commit()
            }
            Text {
              textFormat: Text.PlainText
              Layout.preferredWidth: 44
              horizontalAlignment: Text.AlignRight
              text: num.current.toFixed(root.decimals(num.step))
              color: Theme.fgBright
              font.family: Theme.font
              font.pixelSize: 12
            }
          }
        }

        Component {
          id: choiceControl
          Segmented {
            Layout.leftMargin: 0
            Layout.rightMargin: 0
            options: row.field.options.map(o => typeof o === "object" ? o : ({ label: o, value: o }))
            current: row.value
            onChosen: value => root.set(row.section.id, row.field.key, value, row.field.base)
          }
        }

        Component {
          id: stringControl
          Rectangle {
            implicitHeight: 28
            color: Theme.bgLight
            border.color: input.activeFocus ? Theme.accent : Theme.muted
            border.width: 1

            TextInput {
              id: input
              anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
              verticalAlignment: TextInput.AlignVCenter
              text: row.value
              color: Theme.fgBright
              selectionColor: Theme.selection
              font.family: Theme.font
              font.pixelSize: 12
              clip: true
              function commit() {
                if (text !== row.value) root.set(row.section.id, row.field.key, text, row.field.base);
              }
              Keys.onReturnPressed: commit()
              Keys.onEnterPressed: commit()
              Keys.onEscapePressed: Panels.settings = false
            }
            Text {
              textFormat: Text.PlainText
              visible: input.text === "" && !input.activeFocus
              anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
              text: "empty"
              color: Theme.fgDark
              font.family: Theme.font
              font.pixelSize: 12
            }
          }
        }
      }
    }

    BarLayoutEditor {
      visible: row.field.type === "bar"
      Layout.fillWidth: true
      Layout.leftMargin: 4
      opacity: row.locked ? 0.45 : 1
      enabled: !row.locked
      value: row.field.type === "bar" ? row.value : ({})
      names: (row.field.options || []).concat(Plugins.all.map(p => "plugin:" + p.id))
      onEdited: v => root.set(row.section.id, row.field.key, v, row.field.base)
    }

    // Multi-line text (one entry per line), full width. Saved when the field
    // loses focus, on Ctrl+Enter, or when the page goes away.
    Rectangle {
      visible: row.field.type === "text"
      Layout.fillWidth: true
      Layout.preferredHeight: visible ? Math.min(180, Math.max(76, area.implicitHeight + 12)) : 0
      color: Theme.bgLight
      border.color: area.activeFocus ? Theme.accent : Theme.muted
      border.width: 1
      opacity: row.locked ? 0.45 : 1
      enabled: !row.locked

      Flickable {
        id: flick
        anchors { fill: parent; margins: 6 }
        contentHeight: area.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        TextEdit {
          id: area
          width: flick.width
          textFormat: TextEdit.PlainText
          wrapMode: TextEdit.WrapAnywhere
          color: Theme.fgBright
          selectionColor: Theme.selection
          selectByMouse: true
          font.family: Theme.font
          font.pixelSize: 12
          Component.onCompleted: if (row.field.type === "text") text = row.value ?? ""
          // Keep the cursor in view while typing.
          onCursorRectangleChanged: {
            if (cursorRectangle.y < flick.contentY) flick.contentY = cursorRectangle.y;
            else if (cursorRectangle.y + cursorRectangle.height > flick.contentY + flick.height)
              flick.contentY = cursorRectangle.y + cursorRectangle.height - flick.height;
          }
          function commit() {
            if (row.field.type !== "text") return;
            // One entry per line: no blank lines, no spaces around them.
            const clean = text.split("\n").map(l => l.trim()).filter(l => l !== "").join("\n");
            if (clean !== (row.value ?? "")) root.set(row.section.id, row.field.key, clean, row.field.base);
          }
          onActiveFocusChanged: if (!activeFocus) commit()
          Component.onDestruction: commit()
          Keys.onEscapePressed: Panels.settings = false
          Keys.onPressed: event => {
            if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && (event.modifiers & Qt.ControlModifier)) {
              commit();
              event.accepted = true;
            }
          }
          Connections {
            target: row
            // Reset or a change from elsewhere: show it, unless it's being typed in.
            function onValueChanged() { if (!area.activeFocus && row.field.type === "text") area.text = row.value ?? ""; }
          }
        }
      }
      Text {
        textFormat: Text.PlainText
        visible: area.text === "" && !area.activeFocus
        anchors { left: parent.left; top: parent.top; margins: 6 }
        text: "empty"
        color: Theme.fgDark
        font.family: Theme.font
        font.pixelSize: 12
      }
    }
  }

  // A group: its title, then its fields.
  component FieldGroup: ColumnLayout {
    id: grp
    required property var section
    property var fields: section.fields
    Layout.fillWidth: true
    spacing: 2

    Text {
      textFormat: Text.PlainText
      Layout.leftMargin: 10
      Layout.topMargin: 8
      Layout.bottomMargin: 2
      text: grp.section.title
      color: Theme.accent
      font.family: Theme.font
      font.pixelSize: 12
      font.bold: true
    }
    Repeater {
      model: grp.fields
      Field {
        required property var modelData
        section: grp.section
        field: modelData
      }
    }
  }

  PopupPanel {
    open: root.open && !root.authorizing
    namespace: "settings-panel"
    dim: 0.6
    placement: "center"
    cardWidth: 980
    padding: 0
    maxHeight: Infinity
    onCloseRequested: Panels.settings = false
    onShown: item => item.reset()

    Item {
      implicitHeight: Math.min(680, (QsWindow.window?.height ?? 0) * 0.88)

      // On opening: an empty search with the keyboard in it, the page from the top.
      function reset() {
        search.text = "";
        search.forceActiveFocus();
        flick.contentY = 0;
      }

      // Sidebar: search, then the pages.
      Rectangle {
        id: sidebar
        anchors { top: parent.top; bottom: parent.bottom; left: parent.left; margins: 2 }
        width: 230
        color: Theme.bgDarker

        Item {
          id: header
          anchors { top: parent.top; left: parent.left; right: parent.right }
          height: 52

          Text {
            textFormat: Text.PlainText
            id: searchIcon
            anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
            text: "󰍉"
            color: Theme.accent
            font.family: Theme.font
            font.pixelSize: 16
          }
          TextInput {
            id: search
            anchors { left: searchIcon.right; right: parent.right; leftMargin: 10; rightMargin: 12; verticalCenter: parent.verticalCenter }
            color: Theme.fgBright
            selectionColor: Theme.selection
            font.family: Theme.font
            font.pixelSize: 13
            clip: true
            onTextChanged: { root.query = text; flick.contentY = 0; }
            Keys.onPressed: event => {
              if (event.key === Qt.Key_Escape) {
                if (text !== "") text = ""; else Panels.settings = false;
              } else if (event.key === Qt.Key_Up && root.query === "") {
                root.step(-1); flick.contentY = 0;
              } else if (event.key === Qt.Key_Down && root.query === "") {
                root.step(1); flick.contentY = 0;
              } else if ((event.modifiers & Qt.ControlModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                const p = root.pages[event.key - Qt.Key_1];
                if (p) { text = ""; root.page = p.id; flick.contentY = 0; }
              } else {
                return;
              }
              event.accepted = true;
            }
          }
          Text {
            textFormat: Text.PlainText
            visible: search.text === ""
            anchors { left: search.left; verticalCenter: parent.verticalCenter }
            text: "Search settings"
            color: Theme.fgDark
            font.family: Theme.font
            font.pixelSize: 13
          }
          Rectangle {
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
            height: 1
            color: Theme.muted
          }
        }

        Column {
          anchors { top: header.bottom; left: parent.left; right: parent.right; topMargin: 8 }
          spacing: 2

          Repeater {
            model: root.pages
            Rectangle {
              id: pageRow
              required property var modelData
              required property int index
              readonly property bool current: root.query === "" && root.pageInfo.id === modelData.id
              readonly property int hits: root.query === "" ? 0
                  : root.groupsOf(modelData.id).reduce((n, sec) => n + sec.fields.filter(f => root.matches(sec, f)).length, 0)
              width: parent.width
              height: 34
              color: current ? Theme.selection : rowArea.containsMouse ? Qt.alpha(Theme.selection, 0.5) : "transparent"
              opacity: root.query !== "" && hits === 0 ? 0.4 : 1

              Rectangle {
                visible: pageRow.current
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                width: 3
                color: Theme.accent
              }
              Text {
                textFormat: Text.PlainText
                id: pageIcon
                anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                width: 20
                text: pageRow.modelData.icon
                color: pageRow.current ? Theme.accent : Theme.fgDark
                font.family: Theme.font
                font.pixelSize: 15
              }
              Text {
                textFormat: Text.PlainText
                anchors { left: pageIcon.right; leftMargin: 10; right: mark.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                text: pageRow.modelData.title
                color: pageRow.current ? Theme.fgBright : Theme.fg
                font.family: Theme.font
                font.pixelSize: 13
                font.bold: pageRow.current
                elide: Text.ElideRight
              }
              // Search: matches on this page. Otherwise: changed values.
              Text {
                textFormat: Text.PlainText
                id: mark
                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                text: root.query !== "" ? (pageRow.hits > 0 ? String(pageRow.hits) : "")
                    : root.pageModified(pageRow.modelData.id) ? "●" : ""
                color: root.query !== "" ? Theme.fgDark : Theme.accent
                font.family: Theme.font
                font.pixelSize: root.query !== "" ? 11 : 8
              }
              MouseArea {
                id: rowArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  search.text = "";
                  root.page = pageRow.modelData.id;
                  flick.contentY = 0;
                  search.forceActiveFocus();
                }
              }
            }
          }
        }
      }

      // The page, or search results from every page.
      Flickable {
        id: flick
        anchors { top: parent.top; bottom: parent.bottom; left: sidebar.right; right: parent.right; margins: 14 }
        contentHeight: body.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
          id: body
          width: flick.width
          spacing: 2

          // Page title.
          RowLayout {
            visible: root.query === ""
            Layout.fillWidth: true
            Layout.leftMargin: 10
            Layout.topMargin: 4
            Layout.bottomMargin: 4
            spacing: 10
            Text {
              textFormat: Text.PlainText
              text: root.pageInfo.icon
              color: Theme.accent
              font.family: Theme.font
              font.pixelSize: 20
            }
            Text {
              textFormat: Text.PlainText
              Layout.fillWidth: true
              text: root.pageInfo.title
              color: Theme.fgBright
              font.family: Theme.font
              font.pixelSize: 18
              font.bold: true
            }
          }
          Text {
            textFormat: Text.PlainText
            visible: root.query !== ""
            Layout.leftMargin: 10
            Layout.topMargin: 4
            text: "Results for “" + root.query.trim() + "”"
            color: Theme.fgBright
            font.family: Theme.font
            font.pixelSize: 15
            font.bold: true
          }

          Repeater {
            model: root.errors
            Text {
              textFormat: Text.PlainText
              required property var modelData
              Layout.fillWidth: true
              Layout.leftMargin: 10
              text: modelData
              color: Theme.red
              font.family: Theme.font
              font.pixelSize: 12
              wrapMode: Text.WordWrap
            }
          }

          // The page's other panels.
          RowLayout {
            readonly property var links: (root.pagePanels[root.pageInfo.id] || [])
                .concat(root.pageInfo.id === "system" && root.hasSnapshots ? [{ label: "󰁯  Snapshots", panel: "snapshots" }] : [])
            visible: root.query === "" && links.length > 0
            Layout.fillWidth: true
            Layout.leftMargin: 10
            Layout.rightMargin: 10
            Layout.topMargin: 4
            spacing: 6
            Repeater {
              model: parent.links
              Button {
                required property var modelData
                Layout.fillWidth: true
                text: modelData.label
                onClicked: {
                  Panels.settings = false;
                  if (modelData.panel === "wallpaper") Quickshell.execDetached(["qs", "ipc", "call", "wallpaper", "toggle"]);
                  else Panels[modelData.panel] = true;
                }
              }
            }
          }

          // System: the machine's state rather than settings.lua values.
          ColumnLayout {
            readonly property bool shown: root.query === "" ? root.pageInfo.id === "system"
                : ["system", "sudo", "password", "passwordless", "autologin", "login", "kernel", "log", "sleep", "hibernate", "suspend", "debug"].some(w => w.includes(root.query.trim().toLowerCase()))
            visible: shown
            Layout.fillWidth: true
            spacing: 2

            Text {
              textFormat: Text.PlainText
              Layout.leftMargin: 10
              Layout.topMargin: 8
              Layout.bottomMargin: 2
              text: root.query === "" ? "Security" : "System · Security"
              color: Theme.accent
              font.family: Theme.font
              font.pixelSize: 12
              font.bold: true
            }

            RowLayout {
              Layout.fillWidth: true
              Layout.leftMargin: 10
              Layout.rightMargin: 10
              Layout.topMargin: 4
              Layout.bottomMargin: 4
              spacing: 16

              ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                  textFormat: Text.PlainText
                  Layout.fillWidth: true
                  text: "Passwordless sudo"
                  color: Theme.fg
                  font.family: Theme.font
                  font.pixelSize: 13
                }
                Text {
                  textFormat: Text.PlainText
                  Layout.fillWidth: true
                  text: root.sudoError || "sudo without the password prompt. Turning it on asks for it once"
                  color: root.sudoError ? Theme.red : Theme.fgDark
                  font.family: Theme.font
                  font.pixelSize: 11
                  wrapMode: Text.WordWrap
                }
              }

              Toggle {
                checked: root.sudoNoPasswd
                onToggled: if (!setSudo.running) root.setSudoNoPasswd(!root.sudoNoPasswd)
              }
            }

            RowLayout {
              Layout.fillWidth: true
              Layout.leftMargin: 10
              Layout.rightMargin: 10
              Layout.topMargin: 4
              Layout.bottomMargin: 4
              spacing: 16

              ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                  textFormat: Text.PlainText
                  Layout.fillWidth: true
                  text: "Autologin"
                  color: Theme.fg
                  font.family: Theme.font
                  font.pixelSize: 13
                }
                Text {
                  textFormat: Text.PlainText
                  Layout.fillWidth: true
                  text: root.autologinError || "Straight to the desktop at boot, without the login password (~/.autologin)"
                  color: root.autologinError ? Theme.red : Theme.fgDark
                  font.family: Theme.font
                  font.pixelSize: 11
                  wrapMode: Text.WordWrap
                }
              }

              Toggle {
                checked: root.autologin
                onToggled: if (!setAutologin.running) root.toggleAutologin()
              }
            }

            Text {
              textFormat: Text.PlainText
              Layout.leftMargin: 10
              Layout.topMargin: 8
              Layout.bottomMargin: 2
              text: root.query === "" ? "Troubleshooting" : "System · Troubleshooting"
              color: Theme.accent
              font.family: Theme.font
              font.pixelSize: 12
              font.bold: true
            }

            RowLayout {
              Layout.fillWidth: true
              Layout.leftMargin: 10
              Layout.rightMargin: 10
              Layout.topMargin: 4
              Layout.bottomMargin: 4
              spacing: 16

              ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                  textFormat: Text.PlainText
                  Layout.fillWidth: true
                  text: "Kernel log while sleeping"
                  color: Theme.fg
                  font.family: Theme.font
                  font.pixelSize: 13
                }
                Text {
                  textFormat: Text.PlainText
                  Layout.fillWidth: true
                  text: "Suspend and hibernate show the kernel's messages on a text console (tty2), so a hang leaves its last lines on screen (~/.sleep-log)"
                  color: Theme.fgDark
                  font.family: Theme.font
                  font.pixelSize: 11
                  wrapMode: Text.WordWrap
                }
              }

              Toggle {
                checked: root.sleepLog
                onToggled: if (!setSleepLog.running) setSleepLog.run(root.sleepLog ? ["rm", "-f", root.sleepLogFile] : ["touch", root.sleepLogFile])
              }
            }
          }

          // Groups: the page's, or every matching one while searching.
          Repeater {
            model: root.query === "" ? root.groupsOf(root.pageInfo.id)
                : root.sections.filter(sec => sec.fields.some(f => root.matches(sec, f)))
                    .map(sec => Object.assign({}, sec, {
                      title: root.pageTitle(sec.page) + " · " + sec.title,
                      fields: sec.fields.filter(f => root.matches(sec, f)),
                    }))
            FieldGroup {
              required property var modelData
              section: modelData
            }
          }

          // Desks: the saved desks (misc/bin/desk), not settings.lua values. After
          // the Workspaces page's groups, shown while desks are on.
          ColumnLayout {
            visible: Desks.enabled && (root.query === "" ? root.pageInfo.id === "workspaces"
                : ["desks", "desk", "save", "layout", "workspaces"].some(w => w.includes(root.query.trim().toLowerCase())))
            Layout.fillWidth: true
            spacing: 2

            Text {
              textFormat: Text.PlainText
              Layout.leftMargin: 10
              Layout.topMargin: 8
              Layout.bottomMargin: 2
              text: root.query === "" ? "Your desks" : "Desks · Your desks"
              color: Theme.accent
              font.family: Theme.font
              font.pixelSize: 12
              font.bold: true
            }

            Repeater {
              model: Desks.list

              RowLayout {
                id: deskRow
                required property var modelData
                readonly property bool isOpen: modelData.name === Desks.current
                readonly property bool renaming: root.deskRenaming === modelData.name
                Layout.fillWidth: true
                Layout.leftMargin: 10
                Layout.rightMargin: 10
                Layout.topMargin: 4
                Layout.bottomMargin: 4
                spacing: 12

                ColumnLayout {
                  Layout.fillWidth: true
                  spacing: 1
                  visible: !deskRow.renaming
                  Text {
                    textFormat: Text.PlainText
                    Layout.fillWidth: true
                    text: (deskRow.isOpen ? "󰄬 " : "") + deskRow.modelData.name
                    color: deskRow.isOpen ? Theme.accent : Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 13
                    elide: Text.ElideRight
                  }
                  Text {
                    textFormat: Text.PlainText
                    Layout.fillWidth: true
                    text: (deskRow.modelData.workspaces.length > 1 ? "workspaces " : "workspace ")
                        + deskRow.modelData.workspaces.join(", ") + " · " + deskRow.modelData.windows.join(", ")
                    color: Theme.fgDark
                    font.family: Theme.font
                    font.pixelSize: 11
                    elide: Text.ElideRight
                  }
                }
                InputField {
                  id: renameField
                  visible: deskRow.renaming
                  Layout.fillWidth: true
                  placeholder: "New name, then Enter"
                  maximumLength: 40
                  onVisibleChanged: if (visible) {
                    text = deskRow.modelData.name;
                    focusInput();
                  }
                  onAccepted: {
                    const name = text.trim();
                    if (name !== "" && name !== deskRow.modelData.name) Desks.rename(deskRow.modelData.name, name);
                    root.deskRenaming = "";
                  }
                  onEscaped: root.deskRenaming = ""
                }

                TextAction {
                  visible: !deskRow.renaming
                  text: deskRow.isOpen ? "Reopen" : "Open"
                  onClicked: {
                    Panels.settings = false;
                    Desks.open(deskRow.modelData.name);
                  }
                }
                TextAction {
                  visible: !deskRow.renaming
                  text: "Save windows"
                  onClicked: Desks.capture(deskRow.modelData.name)
                }
                TextAction {
                  visible: !deskRow.renaming
                  text: "Rename"
                  onClicked: {
                    root.deskDeleting = "";
                    root.deskRenaming = deskRow.modelData.name;
                  }
                }
                TextAction {
                  visible: !deskRow.renaming
                  text: root.deskDeleting === deskRow.modelData.name ? "Sure?" : "Delete"
                  hover: Theme.red
                  onClicked: {
                    if (root.deskDeleting === deskRow.modelData.name) {
                      Desks.remove(deskRow.modelData.name);
                      root.deskDeleting = "";
                    } else {
                      root.deskDeleting = deskRow.modelData.name;
                    }
                  }
                }
              }
            }

            Text {
              textFormat: Text.PlainText
              visible: Desks.list.length === 0
              Layout.fillWidth: true
              Layout.leftMargin: 10
              Layout.rightMargin: 10
              Layout.topMargin: 4
              text: "None yet. Arrange windows on your workspaces for a task, then save them here. The bar's desk icon switches between desks."
              color: Theme.fgDark
              font.family: Theme.font
              font.pixelSize: 11
              wrapMode: Text.WordWrap
            }

            RowLayout {
              Layout.fillWidth: true
              Layout.leftMargin: 10
              Layout.rightMargin: 10
              Layout.topMargin: 8
              Layout.bottomMargin: 4
              spacing: 8

              InputField {
                id: newDesk
                Layout.fillWidth: true
                icon: "󰕰"
                placeholder: "Save the windows open now as…"
                maximumLength: 40
                onAccepted: saveNew.clicked()
              }
              Button {
                id: saveNew
                Layout.fillWidth: false
                implicitWidth: 80
                text: "Save"
                primary: newDesk.text.trim() !== ""
                onClicked: {
                  const name = newDesk.text.trim();
                  if (name === "") return;
                  Desks.capture(name);
                  newDesk.text = "";
                }
              }
            }
            Text {
              textFormat: Text.PlainText
              Layout.fillWidth: true
              Layout.leftMargin: 10
              Layout.rightMargin: 10
              text: "Tiled windows on the workspaces. Floating and minimized ones stay out. A name that exists is replaced."
              color: Theme.fgDark
              font.family: Theme.font
              font.pixelSize: 11
              wrapMode: Text.WordWrap
            }
          }

          Text {
            textFormat: Text.PlainText
            visible: root.query !== "" && !root.sections.some(sec => sec.fields.some(f => root.matches(sec, f)))
            Layout.leftMargin: 10
            Layout.topMargin: 8
            text: "Nothing matches."
            color: Theme.fgDark
            font.family: Theme.font
            font.pixelSize: 12
          }

          Item { implicitHeight: 8 }
        }
      }
    }
  }
}
