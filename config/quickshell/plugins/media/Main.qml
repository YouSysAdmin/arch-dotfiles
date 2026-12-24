// Media plugin: the panel under the bar's now-playing text, left of the clock (click it, or
// `qs ipc call media toggle`): album art, title, a seek bar and the controls of
// an MPRIS player, with a switch between players when several are running.
// Esc or a click outside closes it.
//
// Everything shown here comes from the players (often from web pages): text is
// plain, and album art is only loaded from file:// or https:// (MediaService.qml, artUrl).

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs
import qs.ui

Scope {
  id: root

  // Set by PluginHost.
  property var settings: ({})
  property string pluginDir: ""

  property bool open: false
  readonly property var service: media

  // For a plugin group (Plugins.qml).
  readonly property string title: "Media"
  readonly property string icon: "󰝚"
  readonly property bool available: player !== null
  readonly property string status: player?.isPlaying ? "on" : "off"

  MediaService { id: media }

  IpcHandler {
    target: "media"
    // Without a player there's nothing to show, and it would open by itself
    // once one starts.
    function toggle(): void { root.open = root.player !== null && !root.open }
  }

  readonly property var player: media.player
  readonly property bool canSeek: (player?.canSeek ?? false) && (player?.positionSupported ?? false)
      && (player?.lengthSupported ?? false) && (player?.length ?? 0) > 0

  // MPRIS doesn't push the position while playing: ask for it every second.
  Timer {
    interval: 1000
    repeat: true
    running: root.open && (root.player?.isPlaying ?? false)
    onTriggered: root.player?.positionChanged()
  }

  // Close when the last player goes away.
  onPlayerChanged: if (!player) root.open = false

  function time(seconds) {
    if (!(seconds >= 0) || !isFinite(seconds)) return "";
    const s = Math.floor(seconds % 60), m = Math.floor(seconds / 60) % 60, h = Math.floor(seconds / 3600);
    const ss = String(s).padStart(2, "0");
    return h > 0 ? `${h}:${String(m).padStart(2, "0")}:${ss}` : `${m}:${ss}`;
  }

  // Round control button with an icon.
  component Control: Rectangle {
    id: ctl
    property string icon: ""
    property bool big: false
    signal clicked()

    implicitWidth: big ? 46 : 36
    implicitHeight: implicitWidth
    radius: width / 2
    color: big ? Theme.accent : area.containsMouse && enabled ? Theme.selection : "transparent"
    opacity: enabled ? 1 : 0.35

    Text {
      textFormat: Text.PlainText
      anchors.centerIn: parent
      text: ctl.icon
      color: ctl.big ? Theme.bg : Theme.fg
      font.family: Theme.font
      font.pixelSize: ctl.big ? 22 : 18
    }
    MouseArea {
      id: area
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: ctl.clicked()
    }
  }

  PopupPanel {
    open: root.open && root.player !== null
    namespace: "media-panel"
    placement: "top"
    cardWidth: 400
    onCloseRequested: root.open = false
    onShown: root.player?.positionChanged()
    onKeyPressed: event => {
      if (event.key !== Qt.Key_Space) return;
      root.player?.togglePlaying();
      event.accepted = true;
    }

    ColumnLayout {
      spacing: 10

      // Several players: pick which one this panel and the bar show.
      Segmented {
        visible: media.players.length > 1
        Layout.leftMargin: 0
        Layout.rightMargin: 0
        // Players with the same name (two mpv windows) go by their track instead.
        options: media.players.map(p => {
          const name = p.identity || p.dbusName;
          const twin = media.players.filter(q => (q.identity || q.dbusName) === name).length > 1;
          const t = media.title(p);
          const label = twin && t ? (t.length > 18 ? t.slice(0, 17) + "…" : t) : name;
          return { label: label, value: p.dbusName };
        })
        current: root.player?.dbusName ?? ""
        onChosen: value => media.picked = value
      }

      RowLayout {
        Layout.fillWidth: true
        spacing: 12

        Rectangle {
          implicitWidth: 96
          implicitHeight: 96
          color: Theme.bgLight

          Image {
            id: art
            anchors.fill: parent
            // It can be a remote one: not on every track while the panel is closed.
            source: root.open ? media.artUrl(root.player) : ""
            sourceSize: Qt.size(192, 192)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
          }
          Text {
            textFormat: Text.PlainText
            visible: art.status !== Image.Ready
            anchors.centerIn: parent
            text: "󰝚"
            color: Theme.fgDark
            font.family: Theme.font
            font.pixelSize: 36
          }
        }

        ColumnLayout {
          Layout.fillWidth: true
          spacing: 3

          Text {
            textFormat: Text.PlainText
            Layout.fillWidth: true
            text: media.title(root.player)
            color: Theme.fgBright
            font.family: Theme.font
            font.pixelSize: 14
            font.bold: true
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
          }
          Text {
            textFormat: Text.PlainText
            Layout.fillWidth: true
            visible: text !== ""
            text: root.player?.trackArtist ?? ""
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: 12
            elide: Text.ElideRight
          }
          Text {
            textFormat: Text.PlainText
            Layout.fillWidth: true
            visible: text !== ""
            text: root.player?.trackAlbum ?? ""
            color: Theme.fgDark
            font.family: Theme.font
            font.pixelSize: 12
            elide: Text.ElideRight
          }
          Text {
            textFormat: Text.PlainText
            Layout.fillWidth: true
            text: root.player?.identity ?? ""
            color: Theme.fgDark
            font.family: Theme.font
            font.pixelSize: 11
            elide: Text.ElideRight
          }
        }
      }

      // Seek bar.
      ColumnLayout {
        visible: root.canSeek
        Layout.fillWidth: true
        spacing: 2

        Slider {
          Layout.fillWidth: true
          value: root.canSeek ? root.player.position / root.player.length : 0
          onMoved: v => { if (root.canSeek) root.player.position = v * root.player.length; }
        }
        RowLayout {
          Layout.fillWidth: true
          Text {
            textFormat: Text.PlainText
            text: root.time(root.player?.position ?? 0)
            color: Theme.fgDark
            font.family: Theme.font
            font.pixelSize: 11
          }
          Item { Layout.fillWidth: true }
          Text {
            textFormat: Text.PlainText
            text: root.time(root.player?.length ?? 0)
            color: Theme.fgDark
            font.family: Theme.font
            font.pixelSize: 11
          }
        }
      }

      // Controls.
      RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: 14

        Control {
          icon: "󰒮"
          enabled: root.player?.canGoPrevious ?? false
          onClicked: root.player.previous()
        }
        Control {
          big: true
          icon: root.player?.isPlaying ? "󰏤" : "󰐊"
          enabled: root.player?.canTogglePlaying ?? false
          onClicked: root.player.togglePlaying()
        }
        Control {
          icon: "󰒭"
          enabled: root.player?.canGoNext ?? false
          onClicked: root.player.next()
        }
        Control {
          icon: "󰓛"
          enabled: root.player?.canControl ?? false
          onClicked: root.player.stop()
        }
        Control {
          icon: "󰖯"
          visible: root.player?.canRaise ?? false
          onClicked: { root.player.raise(); root.open = false; }
        }
      }
    }
  }
}
