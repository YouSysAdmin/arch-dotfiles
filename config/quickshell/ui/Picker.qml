// Searchable list over a dimmed screen. Shared by the launcher, clipboard and
// keybindings menus.
//   type to filter    Up/Down, Ctrl+J/K, Tab   move    Enter, click   choose    Esc   close
//
// Items: { text, detail, icon (glyph), image (url, preferred over icon), keywords,
// key (keeps the selection on it when items change, default: entry.id, then text) }.
// `searchItems` are more of them, found only by typing: after `items` in a tie.
// `answers` are shown first while something is typed, whatever it is.
// keyPressed(event, item) comes first for every key in the search field: set
// event.accepted to take it (e.g. Shift+Del to delete the chosen item). `hint`
// shows under the list.
// Matching is fuzzy. Ties keep the order of `items`, so callers decide what
// comes first (e.g. most used apps).

import Quickshell
import QtQuick
import QtQuick.Layouts
import ".."

Scope {
  id: picker

  property bool open: false
  property string placeholder: "Search…"
  property string namespace: "picker"
  property var items: []
  property var searchItems: []
  property var answers: []
  property int maxRows: 10
  property int rowHeight: 40
  property int boxWidth: 640
  property string hint: ""
  signal activated(var item)
  signal keyPressed(var event, var item)
  signal closeRequested()

  property string query: ""
  readonly property var results: query.trim() ? answers.concat(filter(items.concat(searchItems), query)) : items

  onOpenChanged: if (open) query = ""

  // Prefix of the name > word start > substring > subsequence. The name counts
  // more than keywords and the detail line.
  function score(item, q) {
    const fields = [item.text || "", item.keywords || "", item.detail || ""];
    let best = 0;
    for (let f = 0; f < fields.length; f++) {
      const s = fields[f].toLowerCase();
      if (!s) continue;
      const weight = f === 0 ? 3 : 1;
      const at = s.indexOf(q);
      if (at === 0) best = Math.max(best, 100 * weight);
      else if (at > 0) best = Math.max(best, (" -_./".includes(s[at - 1]) ? 80 : 50) * weight);
      else if (f === 0) {
        // Letters in order anywhere in the name ("ff" -> Firefox). Not for
        // keywords/detail, where it matches almost anything.
        let i = 0;
        for (let k = 0; k < s.length && i < q.length; k++) if (s[k] === q[i]) i++;
        if (i === q.length) best = Math.max(best, 10 * weight);
      }
    }
    return best;
  }

  function filter(list, q) {
    q = q.trim().toLowerCase();
    if (!q) return list;
    const scored = [];
    for (let i = 0; i < list.length; i++) {
      const s = score(list[i], q);
      if (s > 0) scored.push({ item: list[i], s: s, i: i });
    }
    scored.sort((a, b) => (b.s - a.s) || (a.i - b.i));
    return scored.map(x => x.item);
  }

  PopupPanel {
    open: picker.open
    namespace: picker.namespace
    dim: 0.6
    placement: "upper"
    cardWidth: picker.boxWidth
    padding: 0
    maxHeight: Infinity
    onCloseRequested: picker.closeRequested()
    onShown: item => item.reset()

    Item {
      implicitHeight: search.height + listArea.height + 1 + (hintText.visible ? hintText.height : 0)

      // On opening: an empty search with the keyboard in it, the first item chosen.
      function reset() {
        input.text = "";
        list.toTop();
        input.forceActiveFocus();
      }

      PointerMoves { id: moves }

      // Search field
      Item {
        id: search
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: 52

        Text {
          textFormat: Text.PlainText
          id: searchIcon
          anchors { left: parent.left; leftMargin: 18; verticalCenter: parent.verticalCenter }
          text: "󰍉"
          color: Theme.accent
          font.family: Theme.font
          font.pixelSize: 18
        }

        TextInput {
          id: input
          anchors { left: searchIcon.right; leftMargin: 12; right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
          color: Theme.fgBright
          font.family: Theme.font
          font.pixelSize: 16
          clip: true
          onTextChanged: {
            picker.query = text;
            list.toTop();
          }

          Keys.onPressed: event => {
            event.accepted = false;
            picker.keyPressed(event, picker.results[list.currentIndex]);
            if (event.accepted) return;
            moves.reset();
            const ctrl = event.modifiers & Qt.ControlModifier;
            if (event.key === Qt.Key_Escape) picker.closeRequested();
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
              list.activate(list.currentIndex);
            }
            else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab || (ctrl && event.key === Qt.Key_J)) list.select(list.currentIndex + 1);
            else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab || (ctrl && event.key === Qt.Key_K)) list.select(list.currentIndex - 1);
            else if (event.key === Qt.Key_PageDown) list.select(list.currentIndex + picker.maxRows);
            else if (event.key === Qt.Key_PageUp) list.select(list.currentIndex - picker.maxRows);
            else return;
            event.accepted = true;
          }

          Text {
            textFormat: Text.PlainText
            visible: input.text === ""
            anchors.verticalCenter: parent.verticalCenter
            text: picker.placeholder
            color: Theme.fgDark
            font: input.font
          }
        }
      }

      Rectangle {
        id: divider
        anchors { top: search.bottom; left: parent.left; right: parent.right; leftMargin: 2; rightMargin: 2 }
        height: 1
        color: Theme.muted
      }

      Item {
        id: listArea
        anchors { top: divider.bottom; left: parent.left; right: parent.right }
        height: Math.max(1, Math.min(picker.results.length, picker.maxRows)) * picker.rowHeight + 12

        Text {
          textFormat: Text.PlainText
          visible: picker.results.length === 0
          anchors.centerIn: parent
          text: "Nothing found"
          color: Theme.fgDark
          font.family: Theme.font
          font.pixelSize: 13
        }

        ListView {
          id: list
          anchors { fill: parent; margins: 6 }
          clip: true
          model: picker.results
          boundsBehavior: Flickable.StopAtBounds
          highlightMoveDuration: 0

          // When the items change under the selection (a detail updates, a
          // launcher item asks to confirm), stay on the same item: Enter must
          // never land on another one. Until something is chosen (just opened,
          // or after typing) it stays at the top, whatever arrives there.
          // Set by hand, not from currentIndex: a new model puts that back to 0
          // before onModelChanged runs.
          property string selectedKey: ""
          // An item that went away (deleted): the one now in its place.
          property int selectedIndex: 0
          function keyOf(item) { return item ? String(item.key ?? item.entry?.id ?? item.text ?? "") : ""; }
          function toTop() {
            moves.reset();
            selectedKey = "";
            selectedIndex = 0;
            currentIndex = 0;
          }
          function select(i) {
            selectedIndex = Math.max(0, Math.min(picker.results.length - 1, i));
            selectedKey = keyOf(picker.results[selectedIndex]);
            currentIndex = selectedIndex;
          }
          function activate(i) {
            const item = picker.results[i];
            if (!item) return;
            select(i);
            picker.activated(item);
          }
          onModelChanged: {
            if (selectedKey === "") { currentIndex = 0; return; }
            // Keys can repeat: the same place first.
            if (keyOf(picker.results[selectedIndex]) === selectedKey) { currentIndex = selectedIndex; return; }
            const i = picker.results.findIndex(r => keyOf(r) === selectedKey);
            select(i >= 0 ? i : selectedIndex);
          }

          WheelHandler {
            blocking: false
            onWheel: moves.scrolled()
          }

          delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property bool current: ListView.isCurrentItem

            width: list.width
            height: picker.rowHeight
            color: current ? Theme.selection : "transparent"

            RowLayout {
              anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
              spacing: 12

              Item {
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24

                Image {
                  id: image
                  anchors.fill: parent
                  visible: status === Image.Ready
                  source: row.modelData.image || ""
                  sourceSize: Qt.size(48, 48)
                  asynchronous: true
                  fillMode: Image.PreserveAspectFit
                }

                Text {
                  textFormat: Text.PlainText
                  anchors.centerIn: parent
                  visible: !image.visible
                  text: row.modelData.icon || ""
                  color: row.current ? Theme.accent : Theme.fg
                  font.family: Theme.font
                  font.pixelSize: 17
                }
              }

              Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                text: row.modelData.text || ""
                color: row.current ? Theme.fgBright : Theme.fg
                font.family: Theme.font
                font.pixelSize: 14
                elide: Text.ElideRight
                maximumLineCount: 1
              }

              Text {
                textFormat: Text.PlainText
                visible: text !== ""
                Layout.maximumWidth: picker.boxWidth * 0.45
                text: row.modelData.detail || ""
                color: row.current ? Theme.accent : Theme.fgDark
                font.family: Theme.font
                font.pixelSize: 12
                elide: Text.ElideRight
              }
            }

            MouseArea {
              id: rowArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onEntered: if (moves.moved(rowArea)) list.select(row.index)
              onPositionChanged: if (moves.moved(rowArea)) list.select(row.index)
              onClicked: list.activate(row.index)
            }
          }
        }
      }

      Text {
        id: hintText
        textFormat: Text.PlainText
        visible: picker.hint !== ""
        anchors { top: listArea.bottom; left: parent.left; right: parent.right }
        height: 28
        leftPadding: 18
        rightPadding: 18
        verticalAlignment: Text.AlignVCenter
        text: picker.hint
        color: Theme.fgDark
        font.family: Theme.font
        font.pixelSize: 12
        elide: Text.ElideRight
      }
    }
  }
}
