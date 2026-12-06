// Tabs over a plugin's panel for the other plugins of its group (Plugins.qml,
// "Groups"): click one to switch panels. Hidden when the plugin has no group
// or is alone in it. Each tab has a dot with that plugin's status: filled
// while on (green, yellow when busy or warning, red on an error), a ring while off.
//   PluginTabs { owner: root }   // root: the plugin's Main.qml

import QtQuick
import QtQuick.Layouts
import ".."

RowLayout {
  id: root

  property var owner: null

  readonly property string self: owner ? Plugins.idOf(owner) : ""
  readonly property var ids: Plugins.members(Plugins.groupOf(self))

  visible: ids.length > 1
  Layout.fillWidth: true
  Layout.leftMargin: 10
  Layout.rightMargin: 10
  Layout.bottomMargin: 6
  spacing: 6

  function dotColor(status) {
    return status === "error" ? Theme.red
      : status === "warning" || status === "busy" ? Theme.yellow
      : Theme.green;
  }

  Repeater {
    model: root.ids

    Rectangle {
      id: tab
      required property string modelData
      readonly property bool selected: modelData === root.self

      Layout.fillWidth: true
      implicitHeight: 28
      color: selected ? Theme.accent : area.containsMouse ? Theme.selection : Theme.bgLight
      border.width: 1
      border.color: selected ? Theme.accent : Theme.muted

      Row {
        anchors.centerIn: parent
        spacing: 6

        Rectangle {
          readonly property string status: Plugins.statusOf(tab.modelData)
          readonly property bool off: status === "off"
          anchors.verticalCenter: parent.verticalCenter
          width: 8
          height: 8
          radius: 4
          // Off: a ring in the text's color. On: filled, edged on the accent.
          color: off ? "transparent" : root.dotColor(status)
          border.width: off || tab.selected ? 1.5 : 0
          border.color: off ? (tab.selected ? Theme.bg : Theme.fgDark) : Theme.bg
        }

        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: Plugins.titleOf(tab.modelData)
          color: tab.selected ? Theme.bg : Theme.fg
          font.family: Theme.font
          font.pixelSize: 12
          font.bold: tab.selected
        }
      }

      MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: tab.selected ? Qt.ArrowCursor : Qt.PointingHandCursor
        onClicked: Plugins.switchTo(root.self, tab.modelData)
      }
    }
  }
}
