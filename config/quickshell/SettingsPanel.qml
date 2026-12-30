// Settings panel (SUPER+CTRL+S, `qs ipc call settings toggle`): a form for the
// fields listed in hypr/settings-schema.lua, in pages (the sidebar) of groups.
// Plugins are turned on and off on the Plugins page, and one that describes its
// settings (<plugin>/settings.lua) has a page after it.
// Typing searches every page. Up/Down or Ctrl+1..9 switch pages, Esc or a
// click outside closes it. A dot marks pages with values changed here.
//
// Changes go to ~/.local/state/hypr/settings-ui.lua (a Lua table that
// hypr/settings.lua merges between the hardware profile and
// settings-local.lua), then Hyprland reloads its config. Fields set in
// settings-local.lua win and show as locked. "Reset" drops the panel's value.

import Quickshell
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
  // And plugins' panels: `settingsLink` in their Main.qml, { page, label }.
  function pluginLinks(page) {
    return Plugins.list.filter(p => {
      const plugin = Plugins.instances[p.id];
      return plugin?.settingsLink?.page === page && plugin.available !== false;
    }).map(p => ({ label: Plugins.instances[p.id].settingsLink.label, plugin: p.id }));
  }
  readonly property var errors: data?.errors ?? []
  property string query: ""

  // The panel's values, { section: { key: value } }. Taken from the settings
  // file on open, then edited here, so quick changes don't wait for a reload.
  property var values: ({})

  SettingsSystemState { id: machine }

  onOpenChanged: if (open) {
    Desks.refresh();
    machine.refresh();
    root.query = "";
    loadValues();
    if (Panels.settingsPage !== "" && pages.some(p => p.id === Panels.settingsPage)) root.page = Panels.settingsPage;
    Panels.settingsPage = "";
  }

  function loadValues() {
    // Still writing the last change: the settings file doesn't have it yet.
    // (No changes yet arrive as [], and an array would lose named keys when copied.)
    if (!writer.running) root.values = Object.assign({}, JSON.parse(JSON.stringify(data?.ui ?? {})));
  }

  // The launcher's "Toggle Killswitch".
  Connections {
    target: Panels
    function onToggleSetting(section, key) {
      const field = root.sections.filter(sec => sec.id === section)
          .reduce((all, sec) => all.concat(sec.fields), []).find(f => f.key === key && f.type === "bool");
      if (!field) return;
      if (field.locked) {
        Quickshell.execDetached(["notify-send", "-a", "Settings", "-i", "preferences-system", "--",
          "Not changed", `${section}.${key} is set in settings-local.lua`]);
        return;
      }
      if (!root.open) root.loadValues();
      root.set(section, key, !(root.values[section]?.[key] ?? field.base), field.base);
    }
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

  // Plugin ids aren't all identifiers ("my-plugin", "plugin:x").
  function luaKey(key) { return /^[A-Za-z_][A-Za-z0-9_]*$/.test(key) ? key : `[${luaValue(key)}]`; }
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
      lines.push(`  ${luaKey(section)} = {`);
      for (const key of Object.keys(values[section]).sort()) {
        lines.push(`    ${luaKey(key)} = ${luaValue(values[section][key])},`);
      }
      lines.push("  },");
    }
    lines.push("}");
    return lines.join("\n") + "\n";
  }

  // One write at a time. Of the changes made meanwhile the last one has them
  // all, and is written right after.
  function save() {
    writer.run(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1.tmp" && mv "$1.tmp" "$1" && hyprctl reload >/dev/null',
                "sh", root.data.file, root.lua(root.values)]);
  }
  Command { id: writer }

  // Groups and fields by key: the lists show keys and look the rest up, so a
  // reload (after every change) updates the rows in place. New rows would drop
  // what's being typed or dragged in them.
  function groupKey(sec) { return [sec.page, sec.id, sec.title].join("/"); }
  readonly property var groupKeys: (query === "" ? groupsOf(pageInfo.id)
      : sections.filter(sec => sec.fields.some(f => matches(sec, f)))).map(groupKey)
  // Also matched while searching: what isn't a settings.lua field.
  function matchesWords(words) { return words.some(w => w.includes(root.query.trim().toLowerCase())); }
  readonly property bool showSystem: query === "" ? pageInfo.id === "system"
      : matchesWords(["system", "sudo", "password", "passwordless", "autologin", "login", "kernel", "log", "sleep", "hibernate", "suspend", "debug"])
  readonly property bool showDesks: Desks.enabled && (query === "" ? pageInfo.id === "workspaces"
      : matchesWords(["desks", "desk", "save", "layout", "workspaces"]))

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

      TextAction {
        id: reset
        visible: row.field.changed && !row.locked
        text: "Reset"
        onClicked: {
          // What's being typed is saved first, or it would come back after.
          reset.forceActiveFocus();
          root.set(row.section.id, row.field.key, undefined, row.field.base);
        }
      }

      Item {
        visible: row.field.type !== "bar" && row.field.type !== "text"
        // A switch is small: its note gets the rest of the row.
        Layout.preferredWidth: row.field.type === "bool" ? 40 : 420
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
            Connections {
              target: row
              // Reset or a change from elsewhere, not under the user's hand.
              function onValueChanged() { if (!slider.active) num.current = row.value; }
            }

            Slider {
              id: slider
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
          InputField {
            id: input
            // Last read from the settings or saved to them.
            property string known: ""
            implicitHeight: 28
            fontSize: 12
            selectionColor: Theme.selection
            placeholder: focused ? "" : "empty"

            function show() {
              if (!focused || text === known) text = row.value ?? "";
              known = row.value ?? "";
            }
            function commit() {
              if (text === known) return;
              known = text;
              root.set(row.section.id, row.field.key, text, row.field.base);
            }
            Component.onCompleted: show()
            // Saved on Enter, when the field loses focus, or when the page goes away.
            onAccepted: commit()
            onFocusedChanged: if (!focused) commit()
            Component.onDestruction: commit()
            onEscaped: Panels.settings = false
            Connections {
              target: row
              function onValueChanged() { input.show(); }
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
      names: (row.field.options || []).concat(Plugins.all.filter(p => p.bar).map(p => "plugin:" + p.id))
      installed: names.concat((root.sections.find(sec => sec.id === "plugins")?.fields ?? []).map(f => "plugin:" + f.key))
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

  // A group: its title, then its fields (the matching ones while searching).
  component FieldGroup: ColumnLayout {
    id: grp
    required property string key
    readonly property var section: root.sections.find(sec => root.groupKey(sec) === key) ?? ({ fields: [] })
    Layout.fillWidth: true
    spacing: 2

    GroupTitle {
      text: (root.query === "" ? "" : root.pageTitle(grp.section.page) + " · ") + (grp.section.title ?? "")
    }
    Repeater {
      model: ScriptModel {
        values: grp.section.fields.filter(f => root.matches(grp.section, f)).map(f => f.key)
      }
      Field {
        required property string modelData
        section: grp.section
        field: grp.section.fields.find(f => f.key === modelData) ?? ({})
      }
    }
  }

  PopupPanel {
    open: root.open && !machine.authorizing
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
      // A field being typed in saves when it loses focus.
      Connections {
        target: root
        function onOpenChanged() { if (!root.open) search.forceActiveFocus(); }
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

        Flickable {
          id: pageList
          anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; topMargin: 8; bottomMargin: 8 }
          contentHeight: pageColumn.implicitHeight
          // The current page stays in view, also when it's picked with the keys or
          // opened directly. By index: rows have no place yet on opening.
          readonly property int current: root.pages.findIndex(p => p.id === root.pageInfo.id)
          function reveal() {
            const row = 34 + pageColumn.spacing, y = current * row;
            if (height > 0 && contentHeight > 0) contentY = Math.max(0, y + row - height, Math.min(contentY, y));
          }
          onCurrentChanged: reveal()
          onHeightChanged: reveal()
          onContentHeightChanged: reveal()
          clip: true
          boundsBehavior: Flickable.StopAtBounds

          Column {
            id: pageColumn
            width: pageList.width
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

        // Shows that the list goes on.
        Rectangle {
          visible: pageList.contentHeight > pageList.height
          anchors.right: parent.right
          width: 2
          y: pageList.y + pageList.visibleArea.yPosition * pageList.height
          height: pageList.visibleArea.heightRatio * pageList.height
          color: Theme.muted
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
                .concat(root.pluginLinks(root.pageInfo.id))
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
                  if (modelData.plugin) Plugins.instances[modelData.plugin].open = true;
                  else Panels[modelData.panel] = true;
                }
              }
            }
          }

          // System: the machine's state rather than settings.lua values.
          SettingsSystem {
            visible: root.showSystem
            system: machine
            prefix: root.query === "" ? "" : "System · "
          }

          // Groups: the page's, or every matching one while searching.
          Repeater {
            model: ScriptModel { values: root.groupKeys }
            FieldGroup {
              required property string modelData
              key: modelData
            }
          }

          // Desks: the saved desks, after the Workspaces page's groups.
          SettingsDesks {
            visible: root.showDesks
            prefix: root.query === "" ? "" : "Desks · "
          }

          Text {
            textFormat: Text.PlainText
            visible: root.query !== "" && root.groupKeys.length === 0 && !root.showSystem && !root.showDesks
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
