-- Alias config parser. The config lives at /home/.ocnodes on the central
-- machine and looks like:
--
--   # alias    via                                   address
--   crop_alpha wireless                              c1d2e3f4-...
--   crop_beta  linked:9a8b-overworld-end-pair-card   7e6d5c4b-...
--   sorter     wireless                              1122-...
--
-- `via wireless` dispatches through the central machine's default modem.
-- `via linked:<local_modem_addr>` dispatches through that specific local
--   modem (typically a linked card whose pair sits in a relay in another
--   dimension). The address column is always the *target node's* modem
--   address — the relay routes transparently.

local fs = require("filesystem")

local M = {}

M.path = "/home/.ocnodes"

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

function M.load(path)
  path = path or M.path
  local result = {}
  if not fs.exists(path) then return result end

  for line in io.lines(path) do
    local stripped = trim(line:gsub("#.*$", ""))
    if stripped ~= "" then
      local fields = {}
      for w in stripped:gmatch("%S+") do fields[#fields + 1] = w end
      if #fields >= 3 then
        local alias, via, address = fields[1], fields[2], fields[3]
        local entry = { alias = alias, address = address }
        if via == "wireless" or via == "default" then
          entry.via = "wireless"
        elseif via:sub(1, 7) == "linked:" then
          entry.via = "linked"
          entry.local_modem = via:sub(8)
        else
          -- Unknown qualifier. Treat as wireless and let the modem layer error.
          entry.via = "wireless"
        end
        result[alias] = entry
      end
    end
  end
  return result
end

function M.list(path)
  local t = M.load(path)
  local out = {}
  for k in pairs(t) do out[#out + 1] = k end
  table.sort(out)
  return out
end

return M
