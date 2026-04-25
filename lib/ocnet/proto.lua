-- Wire-protocol constants for ocnodes.
-- Messages travel as native multi-value modem packets:
--
--   request  : "req",  request_id, command
--   response : "out",  request_id, seq, is_final, payload, exit_code_or_nil
--
-- request_id is a 16-char hex string, generated client-side. seq starts at 1
-- and counts response chunks. is_final=true marks the last chunk; exit_code
-- is only carried on that final chunk.

local computer = require("computer")

local M = {}

M.PORT = 22

-- Vanilla OC modem default packet cap is ~8KB. Leave headroom for the header
-- values and metadata. Bump this if you have Computronics advanced cards.
M.MAX_CHUNK = 6000

M.TIMEOUT_DEFAULT = 30  -- seconds for client.exec()

-- Seed PRNG once per module load. computer.uptime() resolution is sub-tick,
-- combined with epoch seconds it's plenty for non-overlapping request ids.
math.randomseed(math.floor((os.time() + computer.uptime()) * 1e6))

local hex = "0123456789abcdef"

function M.new_id()
  local out = {}
  for i = 1, 16 do
    local n = math.random(1, 16)
    out[i] = hex:sub(n, n)
  end
  return table.concat(out)
end

return M
