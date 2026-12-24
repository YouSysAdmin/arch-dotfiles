import QtQuick
import Quickshell
import Quickshell.Io
import qs.ui
import "Model.js" as Model

Item {
  id: root

  property var settings: ({})

  property bool installed: false
  property bool running: false
  property bool needsLogin: false
  property bool refreshing: false
  property string backendState: "Unknown"
  property string statusText: "Checking…"
  property string selfIp: ""
  property string tailnet: ""
  property string loginName: ""
  property var health: []
  property string authUrl: ""
  property var peers: []
  property var exitNodes: []
  property string settingExitNodeId: ""
  property var accounts: []
  property string selectedAccountId: ""
  property string switchingAccountId: ""
  property bool accountsAccessDenied: false
  property string actionStatus: ""
  // Shown in the panel. An action's error stays until the next action, the
  // others only as long as they're true.
  readonly property string lastError: actionError || pollError
    || (accountsAccessDenied ? "Authorize Tailscale operator to show connections" : "")
  property string actionError: ""
  property string pollError: ""

  // Optimistic off state so the UI reacts the instant you click, rather than
  // waiting for the next status refresh. _desired is -1 while we just follow
  // the real state, or 0/1 while a toggle is still catching up.
  property int _desired: -1
  readonly property bool active: _desired === -1 ? running : (_desired === 1)

  readonly property int refreshIntervalSec: {
    var n = parseInt(String(settings && settings.refresh_seconds != null ? settings.refresh_seconds : 30), 10)
    if (!isFinite(n)) n = 30
    if (n < 5) n = 5
    if (n > 3600) n = 3600
    return n
  }

  property bool _prevRunning: false
  property string _loginOutput: ""
  property string _loginError: ""
  property bool _loginInProgress: false
  property bool _loginUrlOpened: false
  property string _preLoginAuthUrl: ""
  property double _lastAccountsRefreshMs: 0
  property double _statusStartedMs: 0
  readonly property string userName: Quickshell.env("USER") || Quickshell.env("LOGNAME")

  function filterIPv4(ips) { return Model.filterIPv4(ips) }
  function cleanDnsName(name) { return Model.cleanDnsName(name) }
  function displayHostName(hostName, dnsName) { return Model.displayHostName(hostName, dnsName) }
  function osIcon(os) { return Model.osIcon(os) }

  function refresh() {
    if (installed) {
      refreshStatus()
      return
    }
    if (!whichProcess.running) {
      refreshing = true
      whichProcess.command = ["which", "tailscale"]
      whichProcess.running = true
    }
  }

  function refreshStatus() {
    if (!installed) return
    var launched = false
    if (!statusProcess.running) {
      refreshing = true
      statusProcess.command = ["tailscale", "status", "--json"]
      _statusStartedMs = Date.now()
      statusProcess.running = true
      launched = true
    }
    // The profile list is cheap but not free. Poll it on first load and then
    // at most once a minute, plus right after a switch or authorization.
    var now = Date.now()
    var shouldRefreshAccounts = accounts.length === 0 || now - _lastAccountsRefreshMs > 60000
    if (shouldRefreshAccounts && !accountsProcess.running) {
      _lastAccountsRefreshMs = now
      accountsProcess.command = ["tailscale", "switch", "--list", "--json"]
      accountsProcess.running = true
      launched = true
    }
    // Arm on the launch that needs watching and leave it alone after that.
    // Restarting it every refresh pushes the deadline out ahead of a hung
    // process forever once the refresh interval is shorter than the timeout.
    // It checks each process's own start time (see below).
    if (launched && !pollWatchdog.running) pollWatchdog.start()
  }

  function resetUnavailable(message) {
    running = false
    _desired = -1
    backendState = "Unavailable"
    statusText = message
    selfIp = ""
    tailnet = ""
    loginName = ""
    health = []
    authUrl = ""
    peers = []
    exitNodes = []
    settingExitNodeId = ""
    accounts = []
    selectedAccountId = ""
    switchingAccountId = ""
    accountsAccessDenied = false
  }

  function parseStatus(raw) {
    var parsed = Model.parseStatus(raw)
    if (!parsed.ok) {
      resetUnavailable(parsed.message || "Status error")
      pollError = parsed.error || "Failed to parse tailscale status"
      return
    }
    if (parsed.unavailable) {
      resetUnavailable(parsed.message || "Disconnected")
      pollError = ""
      return
    }

    backendState = parsed.backendState
    running = parsed.running
    // Reality caught up to the pending toggle: stop overriding.
    if (_desired !== -1 && running === (_desired === 1)) _desired = -1
    needsLogin = parsed.needsLogin
    authUrl = parsed.authUrl
    if (needsLogin && _loginInProgress && !_loginUrlOpened && authUrl !== "" && authUrl !== _preLoginAuthUrl) openAuthUrlFrom(authUrl, false)
    selfIp = parsed.selfIp
    tailnet = parsed.tailnet
    loginName = parsed.loginName
    health = parsed.health
    peers = parsed.running ? parsed.peers : []
    exitNodes = parsed.running ? parsed.exitNodes : []

    statusText = Model.statusLabel(backendState, needsLogin, running)
    if (running) {
      _loginInProgress = false
      _loginUrlOpened = false
      _preLoginAuthUrl = ""
      loginTimeoutTimer.stop()
    }
    pollError = needsLogin ? "This device needs Tailscale login" : ""

    // The tunnel dropped without us asking: tell the user once.
    if (_prevRunning && !running && !userInitiated()) {
      notify("Tailscale disconnected", "The tailnet tunnel is down and traffic is no longer encrypted.")
    }
    _prevRunning = running
  }

  function userInitiated() {
    return downCommand.running || loginProcess.running || _desired === 0
  }

  function notify(summary, body) {
    Quickshell.execDetached(["notify-send", "--app-name=Tailscale", "--urgency=critical", "--", summary, body || ""])
  }

  function toggleTailscale() {
    if (!installed) return
    if (active) down()
    else loginOrUp()
  }

  function down() {
    // No progress status here. The greyed icon and hero line already convey
    // the optimistic off. Only surface a message if the command fails.
    _desired = 0
    if (!downCommand.running) downCommand.run()
  }

  function loginOrUp() {
    if (!installed || loginProcess.running) return
    _desired = -1
    var plan = Model.loginPlan(needsLogin, authUrl)
    if (plan.authUrl !== "") {
      _loginUrlOpened = false
      openAuthUrlFrom(plan.authUrl, true)
      return
    }
    _loginOutput = ""
    _loginError = ""
    if (needsLogin) actionStatus = "Starting Tailscale login…"
    else _desired = 1
    _loginInProgress = needsLogin
    _loginUrlOpened = false
    _preLoginAuthUrl = authUrl
    loginProcess.command = plan.command
    loginProcess.running = true
    if (needsLogin) loginTimeoutTimer.restart()
  }

  function setExitNode(peer) {
    if (!installed || !running || !peer || exitNodeCommand.running) return
    var isActive = peer.ExitNode === true
    var target = isActive ? "" : peerAddress(peer)
    if (!isActive && target === "") return
    actionError = ""
    actionStatus = isActive ? "Clearing exit node…" : "Setting exit node…"
    settingExitNodeId = String(peer.id || "")
    exitNodeCommand.run(["tailscale", "set", "--exit-node=" + target])
  }

  function peerAddress(peer) {
    if (!peer) return ""
    if (peer.DNSName) return cleanDnsName(peer.DNSName)
    if (peer.HostName) return String(peer.HostName)
    var ips = filterIPv4(peer.TailscaleIPs || [])
    return ips.length > 0 ? ips[0] : ""
  }

  function switchAccount(id) {
    var accountId = String(id || "")
    if (!installed || accountId === "" || accountId === selectedAccountId || switchCommand.running) return
    actionError = ""
    actionStatus = "Switching connection…"
    switchingAccountId = accountId
    switchCommand.run(["tailscale", "switch", accountId])
  }

  // Tailscale has no read-only operator role: this makes `userName` the
  // daemon operator, i.e. full sudo-less control (up/down/set/profiles),
  // and the grant persists until revoked. Panel copy and README say so.

  function authorizeTailscaleOperator() {
    if (!installed || operatorCommand.running || userName === "") return
    actionError = ""
    actionStatus = "Authorizing Tailscale operator…"
    operatorCommand.run(["pkexec", "tailscale", "set", "--operator=" + userName])
  }

  function accountLabel(account) { return Model.accountLabel(account) }

  function parseAccounts(raw) {
    var parsed = Model.parseAccounts(raw)
    accounts = parsed.accounts
    selectedAccountId = parsed.selectedAccountId
    accountsAccessDenied = false
  }

  // An action ended: its error (`failure` when it printed none) or `done` for
  // a moment, then a fresh status.
  function actionDone(result, failure, done) {
    actionError = result.code === 0 ? "" : Model.elideError(result.err || result.out || failure)
    actionStatus = actionError || done || ""
    if (actionStatus !== "") actionStatusTimer.restart()
    delayedRefresh.restart()
    return result.code === 0
  }

  function openAuthUrlFrom(text, allowFallback) {
    if (_loginUrlOpened) return true
    var match = String(text || "").match(/https?:\/\/\S+/)
    var url = match && match[0] ? match[0] : (allowFallback === true ? String(authUrl || "").trim() : "")
    // Outside data: a plain http(s) URL only, no spaces, sane length.
    if (url !== "" && /^https?:\/\/\S+$/.test(url) && url.length <= 2048) {
      // Turning on ended up needing browser auth: stop pretending we're up.
      _desired = -1
      _loginUrlOpened = true
      _loginInProgress = false
      loginTimeoutTimer.stop()
      Quickshell.execDetached(["xdg-open", url])
      return true
    }
    return false
  }

  function handleLoginOutput(data, isError) {
    var text = String(data || "")
    if (isError) _loginError += text + "\n"
    else _loginOutput += text + "\n"
    if (_loginInProgress && !_loginUrlOpened) openAuthUrlFrom(text, false)
  }

  Component.onCompleted: refresh()

  Timer {
    id: refreshTimer
    interval: root.refreshIntervalSec * 1000
    repeat: true
    running: true
    onTriggered: root.refresh()
  }

  Timer {
    // After a fresh boot the startup poll usually lands before tailscaled has
    // connected, which would leave the icon stale until the next periodic
    // refresh. Poll quickly until the service shows up, or give up after
    // ~30 seconds.
    id: startupRamp
    property int ticks: 0
    interval: 2000
    repeat: true
    running: true
    onTriggered: {
      ticks += 1
      if (root.running || ticks >= 15) startupRamp.running = false
      else root.refresh()
    }
  }

  Timer {
    id: delayedRefresh
    interval: 600
    repeat: false
    onTriggered: root.refresh()
  }

  Timer {
    // Every poll is skipped while its own process is still running, so one
    // that never exits (tailscale can hang on a network that is coming and
    // going) would silently stop the panel refreshing at all. Reap anything
    // still running well inside the refresh interval so the next tick starts
    // clean.
    // Only a process started a full interval ago is reaped: one launched a
    // moment before the timer fires is healthy. Re-arms while one still runs.
    id: pollWatchdog
    interval: 15000
    repeat: false
    onTriggered: {
      var now = Date.now()
      if (statusProcess.running && now - root._statusStartedMs >= interval) statusProcess.running = false
      if (accountsProcess.running && now - root._lastAccountsRefreshMs >= interval) accountsProcess.running = false
      if (statusProcess.running || accountsProcess.running) restart()
    }
  }

  Timer {
    id: actionStatusTimer
    interval: 2200
    repeat: false
    onTriggered: root.actionStatus = ""
  }

  Timer {
    id: loginTimeoutTimer
    interval: 10000
    repeat: false
    onTriggered: {
      if (!root._loginInProgress || root._loginUrlOpened) return
      if (!root.openAuthUrlFrom(root.authUrl, true)) {
        root._loginInProgress = false
        root.actionStatus = "Tailscale login link not available yet"
        actionStatusTimer.restart()
      }
    }
  }

  Process {
    id: whichProcess
    running: false
    command: []
    onExited: function(exitCode) {
      root.installed = exitCode === 0
      if (root.installed) root.refreshStatus()
      else {
        root.refreshing = false
        root.resetUnavailable("Not installed")
      }
    }
  }

  Process {
    id: statusProcess
    running: false
    command: []
    stdout: StdioCollector { id: statusStdout; waitForEnd: true }
    stderr: StdioCollector { id: statusStderr; waitForEnd: true }
    onExited: function(exitCode) {
      root.refreshing = false
      if (exitCode === 0) root.parseStatus(String(statusStdout.text || ""))
      else {
        root.resetUnavailable("Disconnected")
        root.pollError = Model.elideError(String(statusStderr.text || ""))
      }
    }
  }

  Command {
    id: downCommand
    command: ["tailscale", "down"]
    onDone: function(out, err, code) {
      if (!root.actionDone({ out: out, err: err, code: code }, "Tailscale command failed")) root._desired = -1
    }
  }

  Command {
    id: exitNodeCommand
    onDone: function(out, err, code) {
      root.actionDone({ out: out, err: err, code: code }, "Exit node selection failed")
      root.settingExitNodeId = ""
    }
  }

  Command {
    id: switchCommand
    onDone: function(out, err, code) {
      if (root.actionDone({ out: out, err: err, code: code }, "Connection switch failed")) root._lastAccountsRefreshMs = 0
      root.switchingAccountId = ""
    }
  }

  Command {
    id: operatorCommand
    onDone: function(out, err, code) {
      if (!root.actionDone({ out: out, err: err, code: code }, "Tailscale authorization failed", "Tailscale operator authorized")) return
      root.accountsAccessDenied = false
      root._lastAccountsRefreshMs = 0
    }
  }

  Process {
    id: loginProcess
    running: false
    command: []
    stdout: SplitParser { onRead: function(data) { root.handleLoginOutput(data, false) } }
    stderr: SplitParser { onRead: function(data) { root.handleLoginOutput(data, true) } }
    onExited: function(exitCode) {
      var combined = (root._loginOutput + "\n" + root._loginError).trim()
      // Done with 0: logged in, the link it printed is used up.
      if (exitCode !== 0 && root.openAuthUrlFrom(combined, true)) {
        delayedRefresh.restart()
        return
      }
      if (exitCode !== 0) root._desired = -1
      root._loginInProgress = false
      root.actionDone({ code: exitCode, out: combined, err: "" }, "tailscale up failed")
    }
  }

  Process {
    id: accountsProcess
    running: false
    command: []
    stdout: StdioCollector { id: accountsStdout; waitForEnd: true }
    stderr: StdioCollector { id: accountsStderr; waitForEnd: true }
    onExited: function(exitCode) {
      var stderr = String(accountsStderr.text || "")
      if (exitCode === 0) {
        root.parseAccounts(String(accountsStdout.text || ""))
      } else {
        root.accounts = []
        root.selectedAccountId = ""
        if (/profiles access denied/i.test(stderr)) {
          root.accountsAccessDenied = true
        }
      }
    }
  }
}
