// Pending package updates (PackageUpdates.qml). Hidden when there are none.
// Click: update in a floating terminal. The count is refreshed when that
// window closes, and after updating any other way (pacman's database changed).

import QtQuick
import ".."

BarText {
  visible: PackageUpdates.count > 0
  text: `󰚰 ${PackageUpdates.count}`
  tint: Theme.yellow
  onClicked: PackageUpdates.update()
}
