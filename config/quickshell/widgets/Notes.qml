// Note icon. Click: quick notes (NotesPanel.qml), which opens under it.

import QtQuick
import ".."

PanelIcon {
  panel: "notes"
  text: "󰠮"

  onClicked: toggle()
}
