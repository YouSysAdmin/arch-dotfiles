// Note icon. Click: quick notes (NotesPanel.qml), which opens under it.

import QtQuick
import ".."

BarText {
  id: root
  text: "󰠮"
  open: Panels.notes

  // Where the panel goes, also when it's opened by key or IPC.
  function place() { Panels.notesX = mapToItem(null, width / 2, 0).x; }
  Component.onCompleted: place()
  onXChanged: place()
  onWidthChanged: place()

  onClicked: {
    place();
    Panels.notes = !Panels.notes;
  }
}
