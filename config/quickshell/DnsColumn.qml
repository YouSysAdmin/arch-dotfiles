// DNS column of the network panel (ConnectionsPanel.qml): DNS over HTTPS on or
// off, the provider (presets or an https:// address of your own) and a test
// lookup. State and actions are in Dns.qml; switching asks for the password.

import QtQuick
import QtQuick.Layouts
import "ui"

ColumnLayout {
  id: root

  // The provider picked here ("": none, the one in use shows). Applied right
  // away while DoH is on.
  property string picked: ""
  readonly property string choice: picked || Dns.state.provider || "cloudflare"
  property string customUrl: Dns.state.url || ""
  readonly property bool on: Dns.state.enabled === true

  function pick(id) {
    picked = id === Dns.state.provider ? "" : id;
    if (on && id !== "custom" && id !== Dns.state.provider) Dns.enable(id, "");
  }

  // In use now, or it failed and the old one stays. A custom address that
  // failed stays open to be corrected.
  Connections {
    target: Dns
    function onStateChanged() { if (Dns.state.provider === root.picked) root.picked = ""; }
    function onErrorChanged() { if (Dns.error !== "" && root.on && root.picked !== "custom") root.picked = ""; }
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
      active: Dns.state.provider === modelData.id && root.on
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

    InputField {
      id: urlInput
      Layout.fillWidth: true
      implicitHeight: 28
      fontSize: 11
      selectionColor: Theme.selection
      text: root.customUrl
      placeholder: "https://dns.nextdns.io/<id>"
      onEdited: root.customUrl = text
      onAccepted: Dns.enable("custom", text.trim())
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
