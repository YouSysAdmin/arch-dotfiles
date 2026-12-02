-- Shared helpers for the config modules.

local M = {}

-- Launch an app as its own systemd unit via uwsm: every app gets its own scope,
-- inherits the session environment and doesn't die together with Hyprland.
function M.launch(cmd)
  return "uwsm-app -- " .. cmd
end

-- Dispatcher for keybindings: launch an app via uwsm.
function M.run(cmd)
  return hl.dsp.exec_cmd(M.launch(cmd))
end

-- Keybinding with a description (shown by SUPER+K and `hyprctl binds`).
-- A string dispatcher is run as a shell command.
function M.bind(keys, description, dispatcher, opts)
  opts = opts or {}
  opts.description = description
  if type(dispatcher) == "string" then
    dispatcher = hl.dsp.exec_cmd(dispatcher)
  end
  return hl.bind(keys, dispatcher, opts)
end

-- Window rule: M.window("class-regex", { float = true }) or
-- M.window({ class = "...", title = "..." }, { ... })
function M.window(match, rules)
  rules.match = type(match) == "string" and { class = match } or match
  return hl.window_rule(rules)
end

return M
