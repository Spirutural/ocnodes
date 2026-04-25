-- Low-level modem helpers shared by server.lua and client.lua.

local component = require("component")
local event     = require("event")
local proto     = require("ocnet.proto")

local M = {}

-- Open the ocnodes port on every modem component this machine has.
function M.open_all()
  for addr in component.list("modem") do
    pcall(component.invoke, addr, "open", proto.PORT)
  end
end

function M.close_all()
  for addr in component.list("modem") do
    pcall(component.invoke, addr, "close", proto.PORT)
  end
end

-- Pick a modem component to send through. If `prefer` is given, use it.
-- Otherwise pick the first modem we find (typically the only wireless one).
function M.choose_modem(prefer)
  if prefer and component.list("modem")[prefer] then return prefer end
  for addr in component.list("modem") do
    return addr
  end
  return nil
end

function M.send(local_modem, target_addr, ...)
  return component.invoke(local_modem, "send", target_addr, proto.PORT, ...)
end

-- Wait for response chunks tagged with `request_id`, reassemble, return.
-- Returns (output_string, exit_code) on success, (nil, "timeout"|err) on failure.
function M.wait_for(request_id, timeout)
  timeout = timeout or proto.TIMEOUT_DEFAULT
  local deadline = os.time() + timeout
  local chunks = {}
  local exit_code = nil

  while true do
    local remaining = deadline - os.time()
    if remaining <= 0 then return nil, "timeout" end

    local name, _local_modem, _sender, port, _dist,
          msg_type, ev_id, seq, is_final, payload, exit
      = event.pull(remaining, "modem_message")

    if not name then return nil, "timeout" end
    if port == proto.PORT and msg_type == "out" and ev_id == request_id then
      chunks[seq] = payload or ""
      if is_final then
        exit_code = exit
        break
      end
    end
  end

  -- Reassemble in seq order. seq starts at 1.
  local hi = 0
  for k in pairs(chunks) do if k > hi then hi = k end end
  local parts = {}
  for i = 1, hi do parts[i] = chunks[i] or "" end
  return table.concat(parts), exit_code
end

return M
