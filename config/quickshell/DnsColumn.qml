// DNS column of the network panel (ConnectionsPanel.qml): DNS over HTTPS on or
// off, the provider (presets or an https:// address of your own) and a test
// lookup. State and actions are in Dns.qml; switching asks for the password.

import QtQuick
import QtQuick.Layouts
import "ui"

ColumnLayout {
  id: root

  // The provider picked here; applied right away while DoH is on.
  property string choice: Dns.state.provider || "cloudflare"
  property string customUrl: Dns.state.url || ""
  readonly property bool on: Dns.state.enabled === true

  function pick(id) {
    choice = id;
    if (on && id !== "custom" && id !== Dns.state.provider) Dns.enable(id, "");
  }

  spacing: 2

  SectionHeader {
    icon: "󰖟"
    title: "DNS over HTTPS"
    checked: root.on
    onToggled: root.on ? Dns.disable() : Dns.enable(root.choice, root.customUrl)
  }

  Text {
    textFormat: Text.PlainText
    Layout.fillWidth: true
    Layout.leftMargin: 10
    Layout.rightMargin: 10
    Layout.bottomMargin: 6
    wrapMode: Text.Wrap
    text: Dns.busy ? "Applying…"
        : Dns.error !== "" ? Dns.error
        : !root.on ? "Off: DNS comes from the network, unencrypted"
        : Dns.state.paused ? "Paused for a Wi-Fi login page, back once you're online"
        : !Dns.state.running ? "dnscrypt-proxy isn't running"
        : Dns.testing ? "Testing…"
        : Dns.test && !Dns.test.ok ? "No answer: " + Dns.test.error
        : Dns.test ? `On · lookups in ${Dns.test.ms} ms`
        : "On"
    color: Dns.error !== "" || (root.on && Dns.test && !Dns.test.ok) ? Theme.red
        : Dns.state.paused ? Theme.yellow
        : root.on ? Theme.green : Theme.fgDark
    font.family: Theme.font
    font.pixelSize: 11
  }

  // Tailscale's own resolvers win while it's up.
  Text {
    textFormat: Text.PlainText
    visible: root.on && Dns.tailscaleResolvers.length > 0
    Layout.fillWidth: true
    Layout.leftMargin: 10
    Layout.rightMargin: 10
    Layout.bottomMargin: 6
    wrapMode: Text.Wrap
    text: `While Tailscale is up it sends lookups to ${Dns.tailscaleResolvers.join(", ")} itself ("Override DNS servers" in its admin console), so the provider here applies only without it.`
    color: Theme.yellow
    font.family: Theme.font
    font.pixelSize: 11
  }

  Repeater {
    model: (Dns.state.presets || []).concat([{ id: "custom", label: "Custom", note: "your own https:// address" }])

    PanelRow {
      required property var modelData
      icon: root.choice === modelData.id ? "󰄴" : "󰄰"
      text: modelData.label
      detail: modelData.note
      active: root.choice === modelData.id && root.on
      clickable: !Dns.busy
      onClicked: root.pick(modelData.id)
    }
  }

  // Custom: the address, applied with Enter or the button.
  RowLayout {
    visible: root.choice === "custom"
    Layout.fillWidth: true
    Layout.leftMargin: 10
    Layout.rightMargin: 10
    Layout.topMargin: 4
    spacing: 6

    Rectangle {
      Layout.fillWidth: true
      implicitHeight: 28
      color: Theme.bgLight
      border.width: 1
      border.color: urlInput.activeFocus ? Theme.accent : Theme.muted

      TextInput {
        id: urlInput
        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
        verticalAlignment: TextInput.AlignVCenter
        text: root.customUrl
        color: Theme.fgBright
        selectionColor: Theme.selection
        font.family: Theme.font
        font.pixelSize: 11
        clip: true
        onTextEdited: root.customUrl = text
        Keys.onReturnPressed: Dns.enable("custom", text.trim())
        Keys.onEnterPressed: Dns.enable("custom", text.trim())
      }
      Text {
        textFormat: Text.PlainText
        visible: urlInput.text === ""
        anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
        text: "https://dns.nextdns.io/<id>"
        color: Theme.fgDark
        font.family: Theme.font
        font.pixelSize: 11
      }
    }
    Button {
      Layout.fillWidth: false
      implicitWidth: 56
      text: "Use"
      onClicked: Dns.enable("custom", urlInput.text.trim())
    }
  }

  Button {
    visible: root.on && !Dns.state.paused
    Layout.leftMargin: 10
    Layout.rightMargin: 10
    Layout.topMargin: 8
    text: Dns.testing ? "Testing…" : "Test a lookup"
    onClicked: Dns.runTest()
  }
}
