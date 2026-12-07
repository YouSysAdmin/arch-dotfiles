// Pure functions for the nino.tailscale plugin.
// Every parser in here takes raw CLI output and returns plain objects,
// so the logic is unit-testable with node and free of QML dependencies.

function filterIPv4(ips) {
  var result = []
  if (!ips || typeof ips.length !== "number") return result
  for (var i = 0; i < ips.length; i++) {
    var ip = String(ips[i] || "")
    if (/^100\./.test(ip)) result.push(ip)
  }
  return result
}

function filterIPv6(ips) {
  var result = []
  if (!ips || typeof ips.length !== "number") return result
  for (var i = 0; i < ips.length; i++) {
    var ip = String(ips[i] || "")
    if (/^fd7a:115c:a1e0:/i.test(ip)) result.push(ip)
  }
  return result
}

function cleanDnsName(name) {
  var value = String(name || "")
  return value.charAt(value.length - 1) === "." ? value.slice(0, -1) : value
}

function shortDnsName(name) {
  var clean = cleanDnsName(name)
  if (clean === "") return ""
  return clean.split(".")[0] || clean
}

function displayHostName(hostName, dnsName) {
  var host = String(hostName || "")
  if (host !== "" && host.toLowerCase() !== "localhost") return host
  return shortDnsName(dnsName) || host || "Unknown"
}

function osIcon(os) {
  var value = String(os || "").toLowerCase()
  if (value === "linux") return "󰌽"
  if (value === "macos" || value === "ios") return "󰀵"
  if (value === "windows") return "󰍲"
  if (value === "android") return "󰀲"
  return "󰟀"
}

// `tailscale up` prints a one-time auth URL when the profile needs a login.
// When we already know the URL from status there is nothing to run: open it
// directly instead of spawning a process that would just block on stdin.
function loginPlan(needsLogin, authUrl) {
  var url = String(authUrl || "").trim()
  if (needsLogin === true && /^https?:\/\//.test(url)) {
    return { authUrl: url, command: [] }
  }
  return { authUrl: "", command: ["tailscale", "up"] }
}

function peerFromStatus(id, peer) {
  return {
    id: id,
    HostName: displayHostName(peer.HostName, peer.DNSName),
    DisplayName: displayHostName(peer.HostName, peer.DNSName),
    DNSName: cleanDnsName(peer.DNSName),
    TailscaleIPs: filterIPv4(peer.TailscaleIPs || []),
    TailscaleIPv6: filterIPv6(peer.TailscaleIPs || []),
    Online: peer.Online === true,
    OS: String(peer.OS || ""),
    ExitNodeOption: peer.ExitNodeOption === true,
    ExitNode: peer.ExitNode === true,
    Location: peerLocation(peer.Location)
  }
}

function peerLocation(location) {
  if (!location) return ""
  var city = String(location.City || "").trim()
  var country = String(location.Country || "").trim()
  if (city !== "" && country !== "") return city + ", " + country
  return city || country
}

// Parse `tailscale status --json`. Returns
// { ok, unavailable, message, backendState, running, needsLogin, authUrl,
//   selfIp, tailnet, loginName, health, peers, exitNodes }.
function parseStatus(raw) {
  var text = String(raw || "").trim()
  if (text === "") return { ok: true, unavailable: true, message: "Disconnected" }

  try {
    var data = JSON.parse(text)
    var backendState = String(data.BackendState || "Unknown")
    var self = data.Self || {}
    var selfIps = filterIPv4(self.TailscaleIPs || data.TailscaleIPs || [])
    var peers = []
    var exitNodes = []
    var rawPeers = data.Peer || {}

    for (var id in rawPeers) {
      var peer = rawPeers[id] || {}
      var normalized = peerFromStatus(id, peer)
      if (normalized.Online) {
        peers.push(normalized)
        if (normalized.ExitNodeOption) exitNodes.push(normalized)
      }
    }

    peers.sort(function(a, b) {
      return String(a.HostName).localeCompare(String(b.HostName))
    })
    exitNodes.sort(function(a, b) {
      return String(a.HostName).localeCompare(String(b.HostName))
    })

    var user = ""
    var users = data.User || {}
    for (var userId in users) {
      if (String(self.UserID || "") === userId) {
        user = String(users[userId].LoginName || users[userId].DisplayName || "")
        break
      }
    }
    if (user === "") {
      for (var anyUserId in users) {
        user = String(users[anyUserId].LoginName || users[anyUserId].DisplayName || "")
        if (user !== "") break
      }
    }

    var health = []
    var rawHealth = data.Health || []
    for (var h = 0; h < rawHealth.length; h++) {
      var warning = String(rawHealth[h] || "").trim()
      if (warning !== "") health.push(warning)
    }

    return {
      ok: true,
      unavailable: false,
      backendState: backendState,
      running: backendState === "Running",
      needsLogin: backendState === "NeedsLogin",
      authUrl: String(data.AuthURL || ""),
      selfIp: selfIps.length > 0 ? selfIps[0] : "",
      tailnet: String((data.CurrentTailnet && data.CurrentTailnet.Name) || ""),
      loginName: user,
      health: health,
      peers: peers,
      exitNodes: exitNodes
    }
  } catch (e) {
    return { ok: false, unavailable: true, message: "Status error", error: "Failed to parse tailscale status" }
  }
}

// Human one-liner for a BackendState, used in the hero meta line.
function statusLabel(backendState, needsLogin, running) {
  if (needsLogin) return "Needs login"
  if (running) return "Connected"
  var state = String(backendState || "Unknown")
  if (state === "Stopped") return "Disconnected"
  if (state === "Starting") return "Starting…"
  if (state === "Stopping") return "Stopping…"
  return state
}

// Trim long CLI errors before they hit the panel. Keep the first line so the
// actionable part of tailscale's output survives the cut.
function elideError(text) {
  var value = String(text || "").replace(/\s+/g, " ").trim()
  if (value.length > 140) return value.substring(0, 137) + "…"
  return value
}

function accountLabel(account) {
  if (!account) return "Unknown account"
  if (account.nickname) return String(account.nickname)
  if (account.tailnet) return String(account.tailnet)
  if (account.account) return String(account.account)
  return String(account.id || "Unknown account")
}

// Parse `tailscale switch --list --json`. The command is alpha, so accept
// both lower- and upper-case field spellings. The list may also be missing
// entirely when the daemon is old or profiles are denied.
function parseAccounts(raw) {
  var text = String(raw || "").trim()
  if (text === "") return { accounts: [], selectedAccountId: "", selectedAccountLabel: "" }

  try {
    var parsed = JSON.parse(text)
    var next = []
    var selected = null
    if (parsed && typeof parsed.length === "number") {
      for (var i = 0; i < parsed.length; i++) {
        var rawAccount = parsed[i] || {}
        var account = {
          id: String(rawAccount.id || rawAccount.ID || ""),
          nickname: String(rawAccount.nickname || rawAccount.Nickname || rawAccount.name || rawAccount.Name || ""),
          tailnet: String(rawAccount.tailnet || rawAccount.Tailnet || ""),
          account: String(rawAccount.account || rawAccount.Account || rawAccount.loginName || rawAccount.LoginName || rawAccount.user || rawAccount.User || ""),
          selected: rawAccount.selected === true || rawAccount.Selected === true
        }
        next.push(account)
        if (account.selected === true) selected = account
      }
    }
    return {
      accounts: next,
      selectedAccountId: selected ? String(selected.id || "") : "",
      selectedAccountLabel: selected ? accountLabel(selected) : ""
    }
  } catch (e) {
    return { accounts: [], selectedAccountId: "", selectedAccountLabel: "" }
  }
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    filterIPv4: filterIPv4,
    filterIPv6: filterIPv6,
    cleanDnsName: cleanDnsName,
    shortDnsName: shortDnsName,
    displayHostName: displayHostName,
    osIcon: osIcon,
    loginPlan: loginPlan,
    peerFromStatus: peerFromStatus,
    peerLocation: peerLocation,
    parseStatus: parseStatus,
    statusLabel: statusLabel,
    elideError: elideError,
    accountLabel: accountLabel,
    parseAccounts: parseAccounts
  }
}
