-- Bootstrap installer for ocnodes.
-- Run on each OpenOS computer (central + every node):
--   wget https://raw.githubusercontent.com/Spirutural/ocnodes/main/install.lua
--   install.lua https://raw.githubusercontent.com/Spirutural/ocnodes/main

local shell    = require("shell")
local fs       = require("filesystem")
local internet = require("internet")

local args = {...}
local base = args[1]
if not base or base == "" then
  io.write("Usage: install.lua <base-url>\n")
  io.write("Example: install.lua https://raw.githubusercontent.com/Spirutural/ocnodes/main\n")
  os.exit(1)
end
base = base:gsub("/+$", "")

-- {repo_relative_path, install_destination}
local files = {
  {"install.lua",            "/home/install.lua"},
  {"bin/ocnoded.lua",        "/home/bin/ocnoded.lua"},
  {"bin/ocsh.lua",           "/home/bin/ocsh.lua"},
  {"lib/ocnet/proto.lua",    "/home/lib/ocnet/proto.lua"},
  {"lib/ocnet/transport.lua","/home/lib/ocnet/transport.lua"},
  {"lib/ocnet/aliases.lua",  "/home/lib/ocnet/aliases.lua"},
  {"lib/ocnet/server.lua",   "/home/lib/ocnet/server.lua"},
  {"lib/ocnet/client.lua",   "/home/lib/ocnet/client.lua"},
  {"etc/rc.d/ocnoded.lua",   "/etc/rc.d/ocnoded.lua"},
}

local function fetch(url)
  local handle, err = internet.request(url)
  if not handle then return nil, err end
  local parts = {}
  for chunk in handle do parts[#parts + 1] = chunk end
  return table.concat(parts)
end

local function ensure_parent(path)
  local parent = path:match("^(.*)/[^/]+$")
  if parent and parent ~= "" and not fs.exists(parent) then
    local ok, err = fs.makeDirectory(parent)
    if not ok then error("mkdir " .. parent .. ": " .. tostring(err)) end
  end
end

for _, pair in ipairs(files) do
  local rel, dest = pair[1], pair[2]
  io.write("fetching " .. rel .. " ... ")
  io.flush()
  local body, err = fetch(base .. "/" .. rel)
  if not body then
    io.write("FAIL (" .. tostring(err) .. ")\n")
    os.exit(1)
  end
  ensure_parent(dest)
  local f = io.open(dest, "w")
  if not f then
    io.write("FAIL (cannot write " .. dest .. ")\n")
    os.exit(1)
  end
  f:write(body)
  f:close()
  io.write("ok (" .. #body .. " bytes) -> " .. dest .. "\n")
end

-- Remember the install root for any future "re-run install.lua" workflows.
local rf = io.open("/home/.ocnodes.installroot", "w")
if rf then rf:write(base); rf:close() end

io.write([[

Installed.

Next on a NODE machine:
  rc enable ocnoded            # start at boot
  rc start ocnoded             # start now (or run /home/bin/ocnoded.lua manually)

Next on the CENTRAL machine:
  Edit /home/.ocnodes with your aliases (see README), then:
    ocsh <alias> "ls /"        # quick test

Update later by re-running:
  install.lua <base-url>
]])
