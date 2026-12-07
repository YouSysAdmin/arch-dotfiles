// Plain text in the theme's font: 12 px, Theme.fg. Set color and font.pixelSize
// where they differ. Always plain text (outside strings are never parsed as HTML).

import QtQuick
import ".."

Text {
  textFormat: Text.PlainText
  color: Theme.fg
  font.family: Theme.font
  font.pixelSize: 12
  verticalAlignment: Text.AlignVCenter
}
