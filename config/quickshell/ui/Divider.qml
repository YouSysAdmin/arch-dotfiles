// Thin line between panel sections.
//   Divider { visible: ...; topMargin: 6 }

import QtQuick
import QtQuick.Layouts
import ".."

Rectangle {
  property int topMargin: 4

  Layout.fillWidth: true
  Layout.topMargin: topMargin
  implicitHeight: 1
  color: Theme.muted
}
