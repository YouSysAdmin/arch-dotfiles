// System tray. Left click: activate (or the menu for menu-only items such as
// Steam), right click: menu, middle click: secondary action. Menus are drawn
// by TrayMenu.qml in the shell's own style.
//
// Some apps send only a small bitmap, blurry on a scaled screen. `tray_icons` in
// the settings replaces it, and Slack's is replaced here by the font's glyph.

import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick
import ".."

Row {
  id: root

  spacing: 8
  // No icons: hidden, so the bar doesn't keep a gap for it.
  visible: items.count > 0

  readonly property var custom: Settings.get("tray_icons", {})

  // What to show instead of the app's own icon: { glyph, dot } or { image }, null
  // for nothing. `dot` is the color of a mark on the glyph.
  function replacement(id, tooltip) {
    // Electron adds a counter to the app's name: Slack_status_icon_1.
    const app = id.replace(/_status_icon_\d+$/, "");
    const own = custom[id] ?? custom[app];
    if (typeof own === "string") {
      if (/^[^\x00-\x7f]{1,2}$/.test(own)) return { glyph: own };
      const image = Util.iconUrl(own.replace(/^~(?=\/)/, Util.home));
      return image !== "" ? { image } : null;
    }
    return app === "Slack" ? slack(tooltip) : null;
  }

  // Slack shows unread messages only by another bitmap. The tooltip says the same,
  // in Slack's language: with an unknown text its own icon stays.
  function slack(tooltip) {
    if (tooltip === "No unread messages") return { glyph: "󰒱" };
    if (tooltip === "You have unread messages") return { glyph: "󰒱", dot: Theme.yellow };
    if (/^You have \S+ notifications?$/.test(tooltip)) return { glyph: "󰒱", dot: Theme.red };
    return null;
  }

  Repeater {
    id: items
    model: SystemTray.items

    Item {
      id: icon
      required property SystemTrayItem modelData
      readonly property var own: root.replacement(String(modelData.id || ""), String(modelData.tooltipTitle || ""))
      readonly property string glyph: own?.glyph ?? ""
      readonly property string image: own?.image ?? ""
      property string broken: "" // a replacement image that didn't load

      implicitWidth: glyph !== "" ? glyphText.implicitWidth : 16
      implicitHeight: 16

      IconImage {
        visible: icon.glyph === ""
        anchors.centerIn: parent
        implicitSize: 16
        source: icon.image !== "" && icon.image !== icon.broken ? icon.image : icon.modelData.icon
        onStatusChanged: if (status === Image.Error && icon.image !== "" && icon.broken !== icon.image) icon.broken = icon.image
      }

      Text {
        id: glyphText
        visible: icon.glyph !== ""
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: icon.glyph
        color: Theme.fg
        font.family: Theme.font
        font.pixelSize: Theme.fontSize

        Rectangle {
          visible: icon.own?.dot !== undefined
          width: Math.max(7, Math.round(Theme.fontSize * 0.55))
          height: width
          radius: width / 2
          color: icon.own?.dot ?? "transparent"
          border.width: 1
          border.color: Theme.bg
          anchors { right: parent.right; top: parent.top; rightMargin: -3; topMargin: 0 }
        }
      }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
          const item = icon.modelData;
          if (mouse.button === Qt.MiddleButton) {
            item.secondaryActivate();
          } else if (mouse.button === Qt.RightButton || item.onlyMenu) {
            if (!item.hasMenu) return;
            if (Panels.trayItem === item) {
              Panels.trayItem = null;
            } else {
              Panels.trayX = icon.mapToItem(null, icon.width / 2, 0).x;
              Panels.trayItem = item;
            }
          } else {
            item.activate();
          }
        }
      }
    }
  }
}
