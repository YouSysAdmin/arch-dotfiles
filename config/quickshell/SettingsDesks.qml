// The saved desks (misc/bin/desk, through Desks.qml) on the Workspaces page of
// the settings panel: open, save again, rename, delete, and save a new one. Not
// settings.lua values.

import Quickshell
import QtQuick
import QtQuick.Layouts
import "ui"

ColumnLayout {
  id: root

  // Before the title, in search results.
  property string prefix: ""
  // The desk being renamed, and the one asked to delete (a second click deletes it).
  property string renaming: ""
  property string deleting: ""
  Connections {
    target: Panels
    function onSettingsChanged() {
      root.renaming = "";
      root.deleting = "";
    }
  }

  Layout.fillWidth: true
  spacing: 2

  GroupTitle { text: root.prefix + "Your desks" }

  Repeater {
    // By name: the list is read again while a name is being typed.
    model: ScriptModel { values: Desks.list.map(d => d.name) }

    RowLayout {
      id: deskRow
      required property string modelData
      readonly property var desk: Desks.list.find(d => d.name === modelData) ?? ({ workspaces: [], windows: [] })
      readonly property bool isOpen: modelData === Desks.current
      readonly property bool renaming: root.renaming === modelData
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
          text: (deskRow.isOpen ? "󰄬 " : "") + deskRow.modelData
          color: deskRow.isOpen ? Theme.accent : Theme.fg
          font.family: Theme.font
          font.pixelSize: 13
          elide: Text.ElideRight
        }
        Text {
          textFormat: Text.PlainText
          Layout.fillWidth: true
          text: (deskRow.desk.workspaces.length > 1 ? "workspaces " : "workspace ")
              + deskRow.desk.workspaces.join(", ") + " · " + deskRow.desk.windows.join(", ")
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
          text = deskRow.modelData;
          focusInput();
        }
        onAccepted: {
          const name = text.trim();
          if (name !== "" && name !== deskRow.modelData) Desks.rename(deskRow.modelData, name);
          root.renaming = "";
        }
        onEscaped: root.renaming = ""
      }

      TextAction {
        visible: !deskRow.renaming
        text: deskRow.isOpen ? "Reopen" : "Open"
        onClicked: {
          Panels.settings = false;
          Desks.open(deskRow.modelData);
        }
      }
      TextAction {
        visible: !deskRow.renaming
        text: "Save windows"
        onClicked: Desks.capture(deskRow.modelData)
      }
      TextAction {
        visible: !deskRow.renaming
        text: "Rename"
        onClicked: {
          root.deleting = "";
          root.renaming = deskRow.modelData;
        }
      }
      TextAction {
        visible: !deskRow.renaming
        text: root.deleting === deskRow.modelData ? "Sure?" : "Delete"
        hover: Theme.red
        onClicked: {
          if (root.deleting === deskRow.modelData) {
            Desks.remove(deskRow.modelData);
            root.deleting = "";
          } else {
            root.deleting = deskRow.modelData;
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
