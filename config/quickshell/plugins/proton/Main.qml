// Proton VPN plugin: status, quick connect, countries -> cities -> servers,
// and Proton's connection settings.
//
// IPC (target "proton"): toggle, toggleConnection, connectFastest,
// connectCountry <CC>, disconnect, status.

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
  readonly property var service: vpn

  // For a plugin group (Plugins.qml).
  readonly property string title: "Proton VPN"
  readonly property string icon: vpn.connected ? "󰕥" : "󰒙"
  readonly property bool available: vpn.started && vpn.available
  readonly property string status: vpn.state === "error" ? "error"
    : vpn.busy === "connect" || vpn.busy === "disconnect" || vpn.state === "connecting" || vpn.state === "disconnecting" ? "busy"
    : vpn.connected ? "on" : "off"

  ProtonService {
    id: vpn
    settings: root.settings
    pluginDir: root.pluginDir
  }

  // In the app launcher.
  readonly property var launcherItems: available
    ? [{ text: "Proton VPN", detail: "Quick connect, kill switch, servers by country", icon: root.icon, keywords: "vpn protonvpn country", run: () => root.open = true }] : []

  IpcHandler {
    target: "proton"
    function toggle(): void { root.open = !root.open }
    function toggleConnection(): void { vpn.toggleConnection() }
    function connectFastest(): void { vpn.connectFastest() }
    function connectCountry(code: string): void {
      const cc = String(code || "").toUpperCase();
      if (/^[A-Z]{2}$/.test(cc)) vpn.connectTo({ type: "country", country: cc });
    }
    function disconnect(): void { vpn.disconnect() }
    function status(): string {
      if (vpn.connected && vpn.server) return `Connected: ${vpn.serverLabel(vpn.server)} ${vpn.vpnIp}`.trim();
      return vpn.statusText;
    }
  }

  // Panel state: which country is open, whether its server list is shown.
  property string query: ""
  property string expanded: ""
  property bool showServers: false
  property bool showSettings: false
  readonly property bool hasSettings: vpn.loggedIn && vpn.vpnSettings.protocol !== undefined
  property bool showProtocols: false

  onOpenChanged: if (open) {
    expanded = "";
    showServers = false;
    showProtocols = false;
    // Signed in with `protonvpn signin` outside the panel: the backend reads
    // the session at start, so a fresh one picks it up.
    if (vpn.started && vpn.available && !vpn.loggedIn && vpn.busy === "") vpn.restart();
  }

  readonly property var filteredCountries: {
    const q = root.query.trim().toLowerCase();
    if (!q) return vpn.countries;
    return vpn.countries.filter(c => c.name.toLowerCase().includes(q) || c.code.toLowerCase() === q
      || c.cities.some(ci => ci.name.toLowerCase().includes(q)));
  }

  function toggleCountry(code) {
    if (root.expanded === code) { root.expanded = ""; return; }
    root.expanded = code;
    root.showServers = false;
  }

  function loadText(load, locked) {
    if (locked) return "󰌾";
    return load >= 0 && load <= 100 ? `${load}%` : "";
  }

  function featureIcons(features) {
    const icons = { "p2p": "󰁥", "secure-core": "󰒘", "tor": "󰒃", "streaming": "󰕧" };
    return (features || []).map(f => icons[f] || "").filter(x => x).join(" ");
  }

  function targetLabel(t) {
    if (!t) return "";
    const country = c => (vpn.countries.find(x => x.code === c) || { name: c }).name;
    const feature = t.feature === "p2p" ? " · P2P" : t.feature === "secure-core" ? " · Secure Core" : "";
    if (t.type === "server") return t.name;
    if (t.type === "city") return `${t.city}, ${country(t.country)}${feature}`;
    if (t.type === "country") return `${country(t.country)}${feature}`;
    return `Fastest${feature}`;
  }

  // Ticks the "connected for" time while the panel is open.
  property double now: Date.now()
  Timer {
    interval: 1000
    repeat: true
    running: root.open && vpn.connected
    triggeredOnStart: true
    onTriggered: root.now = Date.now()
  }
  function elapsed() {
    if (!vpn.since) return "";
    const s = Math.max(0, Math.floor((root.now - vpn.since) / 1000));
    const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, sec = s % 60;
    const pad = n => String(n).padStart(2, "0");
    return h > 0 ? `${h}:${pad(m)}:${pad(sec)}` : `${m}:${pad(sec)}`;
  }

  function copy(value, what) {
    if (!value) return;
    Util.copy(value);
    Quickshell.execDetached(["notify-send", "-a", "Proton VPN", "-t", "2000", "--", `Copied ${what}`, String(value)]);
  }

  PopupPanel {
    open: root.open
    namespace: "proton-panel"
    cardWidth: 400
    scrollable: true
    onCloseRequested: root.open = false
    onShown: item => {
      root.query = "";
      item.reset();
    }

    ColumnLayout {
      spacing: 2

      // On opening: an empty search, with the keyboard in it when there are countries.
      function reset() {
        search.text = "";
        if (vpn.loggedIn && vpn.countries.length > 0) search.focusInput();
      }

      PluginTabs { owner: root }

      // ---- Header: on/off and status ----
      SectionHeader {
        icon: vpn.connected ? "󰕥" : "󰒙"
        title: "Proton VPN"
        checked: vpn.active || vpn.busy === "connect"
        showToggle: vpn.available && vpn.loggedIn
        action: vpn.started ? "Refresh" : "…"
        onActionClicked: vpn.restart()
        onToggled: vpn.toggleConnection()
      }

      PanelRow {
        icon: vpn.connected ? "󰄬" : vpn.state === "error" ? "󰅙" : "󰅖"
        text: vpn.connected && vpn.server ? vpn.server.name : vpn.statusText
        detail: vpn.vpnIp
        active: vpn.connected
        dim: !vpn.connected
        clickable: vpn.vpnIp !== ""
        onClicked: root.copy(vpn.vpnIp, "VPN IP")
      }

      // Where, how, how long.
      PanelRow {
        visible: vpn.connected && vpn.server !== null
        icon: "󰍎"
        text: {
          const s = vpn.server;
          if (!s) return "";
          const place = [s.city, s.countryName].filter(x => x).join(", ");
          return s.entryCountry && s.entryCountry !== s.country ? `${place} via ${s.entryCountry}` : place;
        }
        detail: vpn.server && vpn.server.load >= 0 ? `${vpn.server.load}% load` : ""
        dim: true
        clickable: false
      }
      PanelRow {
        visible: vpn.connected
        icon: "󰖟"
        text: vpn.protocol
        detail: root.elapsed()
        dim: true
        clickable: false
      }
      PanelRow {
        visible: vpn.connected && vpn.forwardedPort > 0
        icon: "󰈀"
        text: "Forwarded port"
        detail: String(vpn.forwardedPort)
        onClicked: root.copy(vpn.forwardedPort, "port")
      }
      PanelRow {
        visible: vpn.reconnectNeeded
        icon: "󰑓"
        text: "Reconnect to apply the new settings"
        active: true
        onClicked: vpn.reconnect()
      }

      // Not usable yet: missing libraries, signed out.
      PanelRow {
        visible: vpn.started && !vpn.available
        icon: "󰏗"
        text: "Install proton-vpn-cli"
        detail: "sudo pacman -S proton-vpn-cli"
        clickable: false
      }
      PanelRow {
        visible: vpn.available && !vpn.loggedIn
        icon: "󰍂"
        text: vpn.busy === "signin" ? "Signing in…" : "Sign in to Proton VPN"
        detail: "opens a terminal"
        active: true
        onClicked: vpn.signIn()
      }

      Text {
        textFormat: Text.PlainText
        visible: text !== ""
        text: vpn.lastError || vpn.initError || (vpn.state === "error" ? vpn.stateError : "")
        color: Theme.red
        wrapMode: Text.WordWrap
        font.family: Theme.font
        font.pixelSize: 12
        Layout.fillWidth: true
        Layout.leftMargin: 38
        Layout.rightMargin: 10
      }

      // ---- Quick connect ----
      RowLayout {
        visible: vpn.loggedIn
        Layout.fillWidth: true
        Layout.leftMargin: 10
        Layout.rightMargin: 10
        Layout.topMargin: 6
        spacing: 6

        Button {
          text: "Fastest"
          primary: !vpn.active
          onClicked: vpn.connectFastest()
        }
        Button {
          visible: vpn.paid
          text: "P2P"
          onClicked: vpn.connectTo({ type: "fastest", feature: "p2p" })
        }
        Button {
          visible: vpn.paid
          text: "Secure Core"
          onClicked: vpn.connectTo({ type: "fastest", feature: "secure-core" })
        }
      }
      PanelRow {
        visible: vpn.loggedIn && vpn.paid && vpn.lastTarget !== null && !vpn.active
        icon: "󰑏"
        text: "Last: " + root.targetLabel(vpn.lastTarget)
        onClicked: vpn.reconnect()
      }

      // ---- Protection: kill switch and NetShield up front, the rest under "More" ----
      Divider {
        visible: root.hasSettings
        topMargin: 6
      }
      SectionHeader {
        visible: root.hasSettings
        icon: "󰒃"
        title: "Protection"
        showToggle: false
        action: root.showSettings ? "Less" : "More"
        onActionClicked: root.showSettings = !root.showSettings
      }

      ColumnLayout {
        visible: root.hasSettings
        Layout.fillWidth: true
        spacing: 2

        SettingLabel { text: "Kill switch: no internet outside the VPN"; Layout.topMargin: 0 }
        Segmented {
          Layout.leftMargin: 10
          options: [{ label: "Off", value: 0 }, { label: "While connected", value: 1 }, { label: "Always", value: 2 }]
          current: vpn.vpnSettings.killswitch
          onChosen: value => vpn.setOption("killswitch", value)
        }
        Text {
          textFormat: Text.PlainText
          visible: vpn.vpnSettings.killswitch === 2
          text: "Blocks the internet even while disconnected, until turned off."
          color: Theme.yellow
          wrapMode: Text.WordWrap
          font.family: Theme.font
          font.pixelSize: 11
          Layout.fillWidth: true
          Layout.leftMargin: 10
          Layout.rightMargin: 10
        }

        Text {
          textFormat: Text.PlainText
          visible: NetworkState.killswitch
          text: vpn.vpnSettings.killswitch > 0
            ? "The firewall's kill switch is on too. One is enough: turn this one off, or that one in Settings → Firewall."
            : "The firewall's kill switch is on (Settings → Firewall), so this one can stay off."
          color: vpn.vpnSettings.killswitch > 0 ? Theme.yellow : Theme.fgDark
          wrapMode: Text.WordWrap
          font.family: Theme.font
          font.pixelSize: 11
          Layout.fillWidth: true
          Layout.leftMargin: 10
          Layout.rightMargin: 10
        }

        SettingLabel { text: "NetShield: block at DNS"; visible: vpn.paid }
        Segmented {
          visible: vpn.paid
          Layout.leftMargin: 10
          options: [{ label: "Off", value: 0 }, { label: "Malware", value: 1 }, { label: "+ Ads, trackers", value: 2 }]
          current: vpn.vpnSettings.netshield
          onChosen: value => vpn.setOption("netshield", value)
        }
      }

      ColumnLayout {
        visible: root.hasSettings && root.showSettings
        Layout.fillWidth: true
        Layout.topMargin: 4
        spacing: 2

        PanelRow {
          icon: "󰖟"
          text: "Protocol"
          detail: ((vpn.protocols.find(p => p.key === vpn.vpnSettings.protocol) || {}).label || vpn.vpnSettings.protocol || "") + (root.showProtocols ? "  󰅃" : "  󰅀")
          onClicked: root.showProtocols = !root.showProtocols
        }
        Repeater {
          model: root.showProtocols ? vpn.protocols : []
          PanelRow {
            required property var modelData
            Layout.leftMargin: 18
            icon: modelData.key === vpn.vpnSettings.protocol ? "󰄬" : ""
            text: modelData.label
            active: modelData.key === vpn.vpnSettings.protocol
            onClicked: { vpn.setOption("protocol", modelData.key); root.showProtocols = false; }
          }
        }

        SettingToggle { visible: vpn.paid; text: "Port forwarding"; hint: "for torrents, P2P servers"; key: "portForwarding" }
        SettingToggle { visible: vpn.paid; text: "VPN Accelerator"; hint: "faster on long distances"; key: "vpnAccelerator" }
        SettingToggle { visible: vpn.paid; text: "Moderate NAT"; hint: "for games, calls"; key: "moderateNat" }
        SettingToggle { text: "IPv6"; hint: "through the VPN"; key: "ipv6" }
      }

      // ---- Countries ----
      Divider {
        visible: vpn.loggedIn && vpn.countries.length > 0
        topMargin: 6
      }
      SectionHeader {
        visible: vpn.loggedIn && vpn.countries.length > 0
        icon: "󰇧"
        title: `Countries (${vpn.countries.length})`
        showToggle: false
      }

      InputField {
        id: search
        visible: vpn.loggedIn && vpn.countries.length > 0
        Layout.fillWidth: true
        Layout.leftMargin: 10
        Layout.rightMargin: 10
        Layout.bottomMargin: 4
        icon: "󰍉"
        placeholder: "Search countries and cities"
        onTextChanged: {
          root.query = text;
          root.expanded = root.filteredCountries.length === 1 ? root.filteredCountries[0].code : "";
        }
        onEscaped: {
          if (text !== "") text = "";
          else root.open = false;
        }
        // Enter connects to the first match.
        onAccepted: {
          const c = root.filteredCountries[0];
          if (!c || c.locked) return;
          const q = root.query.trim().toLowerCase();
          const city = c.cities.find(ci => q && ci.name.toLowerCase().includes(q) && !c.name.toLowerCase().includes(q));
          vpn.connectTo(city ? { type: "city", country: c.code, city: city.name } : { type: "country", country: c.code });
        }
      }

      PanelRow {
        visible: vpn.loggedIn && vpn.countries.length > 0 && root.filteredCountries.length === 0
        icon: "󰍉"
        text: "No countries match"
        dim: true
        clickable: false
      }

      Repeater {
        model: vpn.loggedIn ? root.filteredCountries : []

        ColumnLayout {
          id: country
          required property var modelData
          readonly property bool isOpen: root.expanded === modelData.code
          readonly property bool here: vpn.active && vpn.server !== null && vpn.server.country === modelData.code
          Layout.fillWidth: true
          spacing: 2

          PanelRow {
            icon: country.isOpen ? "󰅀" : "󰅂"
            text: country.modelData.name
            detail: [root.featureIcons([country.modelData.p2p ? "p2p" : "", country.modelData.secureCore ? "secure-core" : ""]),
                     root.loadText(country.modelData.load, country.modelData.locked)].filter(x => x).join("  ")
            active: country.here
            dim: country.modelData.locked
            onClicked: root.toggleCountry(country.modelData.code)
          }

          // Open country: fastest, features, cities, then every server.
          ColumnLayout {
            visible: country.isOpen
            Layout.fillWidth: true
            Layout.leftMargin: 18
            spacing: 2

            PanelRow {
              icon: "󱐋"
              text: "Fastest in " + country.modelData.name
              dim: country.modelData.locked
              clickable: !country.modelData.locked
              onClicked: vpn.connectTo({ type: "country", country: country.modelData.code })
            }
            PanelRow {
              visible: country.modelData.p2p && vpn.paid
              icon: "󰁥"
              text: "Fastest P2P"
              onClicked: vpn.connectTo({ type: "country", country: country.modelData.code, feature: "p2p" })
            }
            PanelRow {
              visible: country.modelData.secureCore && vpn.paid
              icon: "󰒘"
              text: "Secure Core"
              onClicked: vpn.connectTo({ type: "country", country: country.modelData.code, feature: "secure-core" })
            }
            Repeater {
              model: country.isOpen && country.modelData.cities.length > 1 ? country.modelData.cities : []
              PanelRow {
                required property var modelData
                icon: "󰄚"
                text: modelData.name
                detail: root.loadText(modelData.load, modelData.locked)
                active: vpn.active && vpn.server !== null && vpn.server.city === modelData.name
                dim: modelData.locked
                clickable: !modelData.locked
                onClicked: vpn.connectTo({ type: "city", country: country.modelData.code, city: modelData.name })
              }
            }
            PanelRow {
              visible: vpn.paid
              icon: root.showServers ? "󰅀" : "󰅂"
              text: `Servers (${country.modelData.servers})`
              dim: true
              onClicked: {
                root.showServers = !root.showServers;
                if (root.showServers) vpn.loadServers(country.modelData.code);
              }
            }
            Repeater {
              model: country.isOpen && root.showServers && vpn.serversCountry === country.modelData.code ? vpn.servers : []
              PanelRow {
                required property var modelData
                icon: modelData.features.includes("secure-core") ? "󰒘" : "󰒋"
                text: modelData.features.includes("secure-core")
                  ? `${modelData.name} (via ${modelData.entryCountry})` : `${modelData.name}  ${modelData.city}`
                detail: [root.featureIcons(modelData.features.filter(f => f !== "secure-core")),
                         modelData.enabled ? root.loadText(modelData.load, modelData.locked) : "󰣽"].filter(x => x).join("  ")
                active: vpn.active && vpn.server !== null && vpn.server.name === modelData.name
                dim: !modelData.enabled || modelData.locked
                clickable: modelData.enabled && !modelData.locked
                onClicked: vpn.connectTo({ type: "server", name: modelData.name })
              }
            }
          }
        }
      }

      // ---- Account ----
      Divider {
        visible: vpn.loggedIn
        topMargin: 6
      }
      PanelRow {
        visible: vpn.loggedIn
        icon: "󰀄"
        text: vpn.account + (vpn.paid ? "" : "  ·  Free plan")
        detail: vpn.busy === "signout" ? "…" : "Sign out"
        dim: true
        onClicked: vpn.signOut()
      }
    }
  }

  // Caption over a setting's buttons.
  component SettingLabel: Label {
    color: Theme.fgDark
    Layout.leftMargin: 10
    Layout.topMargin: 6
    Layout.bottomMargin: 2
  }

  component SettingToggle: RowLayout {
    id: toggleRow
    property string text: ""
    property string hint: ""
    property string key: ""
    Layout.fillWidth: true
    Layout.leftMargin: 10
    Layout.rightMargin: 10
    implicitHeight: 32
    spacing: 8

    Text {
      textFormat: Text.PlainText
      text: toggleRow.text
      color: Theme.fg
      font.family: Theme.font
      font.pixelSize: 13
    }
    Text {
      textFormat: Text.PlainText
      text: toggleRow.hint
      color: Theme.fgDark
      font.family: Theme.font
      font.pixelSize: 11
      elide: Text.ElideRight
      Layout.fillWidth: true
    }
    Toggle {
      checked: vpn.vpnSettings[toggleRow.key] === true
      onToggled: vpn.setOption(toggleRow.key, !checked)
    }
  }
}
