-- High-level client API: ocnet.exec(alias, cmd, timeout) -> output, exit_code
--
-- Lives on the central machine (or any machine that needs to drive remotes).
-- Reads the alias config from /home/.ocnodes, picks the right local modem
-- based on the "via" column, sends a "req" packet, waits for "out" chunks
-- tagged with the request id, returns the reassembled output and exit code.

local component = require("component")
local proto     = require("ocnet.proto")
local transport = require("ocnet.transport")
local aliases   = require("ocnet.aliases")

local M = {}

local function resolve_alias(alias)
  local entries = aliases.load()
  return entries[alias]
end

-- Run a command on the named remote node.
-- Returns (output_string, exit_code) on success.
-- Returns (nil, error_string) on failure (unknown alias / no modem / timeout).
function M.exec(alias, cmd, timeout)
  if type(alias) ~= "string" or alias == "" then return nil, "alias required" end
  if type(cmd) ~= "string" or cmd == "" then return nil, "command required" end

  local entry = resolve_alias(alias)
  if not entry then return nil, "unknown alias: " .. alias end

  local local_modem
  if entry.via == "linked" then
    local_modem = entry.local_modem
    if not component.list("modem")[local_modem] then
      return nil, "linked-card modem not present locally: " .. tostring(local_modem)
    end
  else
    local_modem = transport.choose_modem()
    if not local_modem then return nil, "no modem available on this machine" end
  end

  -- Make sure we can receive replies on whichever modem we send through.
  pcall(component.invoke, local_modem, "open", proto.PORT)

  local request_id = proto.new_id()
  local ok = transport.send(local_modem, entry.address, "req", request_id, cmd)
  if not ok then return nil, "modem send failed (out of range or unbound linked card?)" end

  return transport.wait_for(request_id, timeout or proto.TIMEOUT_DEFAULT)
end

-- Convenience: list defined aliases.
function M.aliases()
  return aliases.list()
end

return M
