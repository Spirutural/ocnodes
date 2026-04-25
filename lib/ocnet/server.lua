-- The ocnoded request handler — listens on the modem(s) for "req" packets,
-- runs the command, and chunks the output back to the sender.
--
-- This is just the engine. The runnable forms are bin/ocnoded.lua (foreground)
-- and /etc/rc.d/ocnoded.lua (managed service).

local component = require("component")
local event     = require("event")
local fs        = require("filesystem")
local proto     = require("ocnet.proto")
local transport = require("ocnet.transport")

local M = {}

local listener_id = nil

local function tmp_path(id) return "/tmp/.ocnoded_" .. id end

local function run_and_reply(local_modem, sender, request_id, cmd)
  local out_path = tmp_path(request_id)
  local ok = os.execute(cmd .. " > " .. out_path .. " 2>&1")
  local exit_code = ok and 0 or 1

  local content = ""
  local f = io.open(out_path, "r")
  if f then
    content = f:read("*a") or ""
    f:close()
    pcall(fs.remove, out_path)
  end

  local total = #content
  if total == 0 then
    component.invoke(local_modem, "send", sender, proto.PORT,
      "out", request_id, 1, true, "", exit_code)
    return
  end

  local seq = 0
  for i = 1, total, proto.MAX_CHUNK do
    seq = seq + 1
    local chunk = content:sub(i, i + proto.MAX_CHUNK - 1)
    local is_final = (i + proto.MAX_CHUNK - 1) >= total
    component.invoke(local_modem, "send", sender, proto.PORT,
      "out", request_id, seq, is_final, chunk, is_final and exit_code or nil)
  end
end

local function handler(_eventName, local_modem, sender, port, _distance,
                       msg_type, request_id, payload)
  if port ~= proto.PORT then return end
  if msg_type ~= "req" then return end
  if type(request_id) ~= "string" or type(payload) ~= "string" then return end

  local ok, err = pcall(run_and_reply, local_modem, sender, request_id, payload)
  if not ok then
    pcall(component.invoke, local_modem, "send", sender, proto.PORT,
      "out", request_id, 1, true, "ocnoded crash: " .. tostring(err), 1)
  end
end

function M.start()
  transport.open_all()
  if listener_id then return false end
  listener_id = event.listen("modem_message", handler)
  return listener_id ~= nil
end

function M.stop()
  if listener_id then
    event.cancel(listener_id)
    listener_id = nil
  end
  transport.close_all()
end

function M.is_running()
  return listener_id ~= nil
end

return M
