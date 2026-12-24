// A panel over the screen on the focused monitor: a card (Theme.bg, accent
// border) that Esc or a click outside closes. The content is a component,
// built once per screen (Variants makes one window each), the first time the
// panel opens there, and kept after that.
//   PopupPanel {
//     id: panel
//     open: Panels.battery
//     namespace: "battery-panel"
//     cardWidth: 360
//     onCloseRequested: Panels.battery = false
//     onKeyPressed: event => { ... event.accepted = true; }   // keys of its own
//     onShown: item => item.reset()                            // the content on screen
//
//     ColumnLayout { ... }
//   }
//
// Ids inside the content aren't reachable from outside it: give the content's
// root item functions and call them through `item` (or `onShown`), or let the
// content read the panel's own state. `item` is null until the first opening. A
// closed panel's content stays alive: don't load or compute anything costly in
// it while `open` is false. The content can size itself to the screen
// with QsWindow.window.width / height.

import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import ".."

Scope {
  id: root

  property bool open: false
  property string namespace: "panel"
  // Dims the screen around the card (alpha of Theme.bgDarker, 0 = none). A dimmed
  // panel goes on the overlay layer, over fullscreen windows.
  property real dim: 0
  property int layer: dim > 0 ? WlrLayer.Overlay : WlrLayer.Top
  // "right": under the bar at the right edge. "top": under the bar, centered.
  // "center": in the middle of the screen. "upper": centered, a fifth down.
  property string placement: "right"
  // Under the bar: a bar icon's x on screen to center the card under (0 = none).
  property real anchorX: 0
  // At most the screen less 40 px. 0: as wide as the content (its implicitWidth)
  // plus the padding.
  property int cardWidth: 0
  // The card's height cap. 0: the screen under the bar, or 85% of it when
  // centered. Infinity: none.
  property real maxHeight: 0
  // The content scrolls in the card. Otherwise it gets the card's size.
  property bool scrollable: false
  property color borderColor: Theme.accent
  property int padding: 12
  default property Component content

  // The content in the window shown last.
  property Item item: null

  signal closeRequested()
  // Keys while the panel itself has the keyboard (a field in the content
  // handles its own). Set event.accepted for the ones handled: Esc closes
  // when it isn't.
  signal keyPressed(var event)
  // The panel came up on a screen (after the keyboard went to it).
  signal shown(var item)
  // SUPER+V over the panel, given the focused field: return true when it was
  // pasted here (e.g. an image), false for the field's own paste.
  property var pasteHandler: null

  // SUPER+C/X/V/A (Panels.edit, from hypr/bindings.lua): Hyprland would send
  // the keys to the window under the panel, so the focused field gets the
  // action here.
  readonly property var editActions: ["copy", "cut", "paste", "selectAll"]
  Connections {
    target: Panels
    enabled: root.open
    function onEdit(action) {
      if (!root.editActions.includes(action)) return;
      for (const w of variants.instances) w.edit(action);
    }
  }

  // The keyboard back to the panel itself (e.g. off a text field).
  function focusKeys() {
    for (const w of variants.instances) w.focusKeys();
  }

  Variants {
    id: variants
    model: Quickshell.screens

    PanelWindow {
      id: win
      required property var modelData

      property bool built: false
      readonly property Item body: root.scrollable ? scrollLoader.item : fixedLoader.item
      function focusKeys() { keys.forceActiveFocus(); }
      function edit(action) {
        const field = visible ? keys.Window.activeFocusItem : null;
        if (!field || typeof field[action] !== "function") return;
        if (action === "paste" && root.pasteHandler && root.pasteHandler(field)) return;
        field[action]();
      }

      screen: modelData
      visible: root.open && Hyprland.focusedMonitor?.name === modelData.name
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: root.dim > 0 ? Qt.alpha(Theme.bgDarker, root.dim) : "transparent"

      WlrLayershell.layer: root.layer
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: root.namespace

      onVisibleChanged: if (visible) {
        built = true;
        keys.forceActiveFocus();
        root.item = body;
        root.shown(body);
      }

      Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
          root.keyPressed(event);
          if (!event.accepted && event.key === Qt.Key_Escape) {
            root.closeRequested();
            event.accepted = true;
          }
        }
      }

      MouseArea {
        anchors.fill: parent
        onClicked: root.closeRequested()
      }

      Rectangle {
        id: card

        readonly property bool underBar: root.placement === "right" || root.placement === "top"
        readonly property real cap: root.maxHeight > 0 ? root.maxHeight
            : underBar ? win.height - Theme.barHeight - 40 : win.height * 0.85

        width: root.cardWidth > 0 ? Math.min(root.cardWidth, win.width - 40)
            : (win.body?.implicitWidth ?? 0) + 2 * root.padding
        height: Math.min((win.body?.implicitHeight ?? 0) + 2 * root.padding, cap)
        // Centered as anchors center: a half pixel goes left / up.
        x: underBar && root.anchorX > 0 ? Math.max(8, Math.min(root.anchorX - width / 2, win.width - width - 8))
            : root.placement === "right" ? win.width - width - 8
            : Math.floor((win.width - width) / 2)
        y: underBar ? Theme.barHeight + 6
            : root.placement === "upper" ? Math.round(win.height * 0.2)
            : Math.floor((win.height - height) / 2)
        color: Theme.bg
        border.color: root.borderColor
        border.width: 2

        MouseArea { anchors.fill: parent } // keep clicks inside from closing the panel

        Loader {
          id: fixedLoader
          active: win.built && !root.scrollable
          anchors { fill: parent; margins: root.padding }
          sourceComponent: root.content
        }

        Flickable {
          visible: root.scrollable
          anchors { fill: parent; margins: root.padding }
          contentHeight: scrollLoader.item?.implicitHeight ?? 0
          clip: true
          boundsBehavior: Flickable.StopAtBounds

          Loader {
            id: scrollLoader
            active: win.built && root.scrollable
            width: parent.width
            sourceComponent: root.content
          }
        }
      }
    }
  }
}
