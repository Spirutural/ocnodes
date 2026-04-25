-- Bootstrap installer for ocnodes.
--
-- Three workflows:
--
--   1) Online install (machine with internet card):
--        wget https://raw.githubusercontent.com/Spirutural/ocnodes/main/install.lua
--        install.lua https://raw.githubusercontent.com/Spirutural/ocnodes/main
--
--   2) Build a floppy from a machine with internet, for nodes that don't have one:
--        install.lua https://raw.githubusercontent.com/Spirutural/ocnodes/main --to /mnt/<floppy>
--      Then take the floppy to a node:
--        /mnt/<floppy>/install.lua /mnt/<floppy>
--
--   3) Local install (e.g. from a floppy already in this machine):
--        install.lua /mnt/<floppy>
--
-- The `base` argument is either an http(s) URL or a directory path that
-- contains the repo layout (bin/, lib/, etc/, install.lua at the top).

local fs = require("filesystem")

----------------------------------------------------------------------
-- Arg parsing (don't depend on shell.parse since this can run before
-- a full OpenOS env on a fresh disk)
----------------------------------------------------------------------

local args = {...}
local positional = {}
local to_dir = nil
local i = 1
while i <= #args do
  local a = args[i]
  if a == "--to" then
    to_dir = args[i + 1]
    if not to_dir or to_dir == "" then
      io.write("--to requires a directory argument\n")
      os.exit(1)
    end
    i = i + 2
  else
    positional[#positional + 1] = a
    i = i + 1
  end
end

local base = positional[1]
if not base or base == "" then
  io.write([[
Usage:
  install.lua <base>                    install to system paths (/home, /etc)
  install.lua <base> --to <dir>         copy repo into <dir> in mirror layout
                                        (use this to build a floppy)

<base> is either an https URL or a local directory path.
Examples:
  install.lua https://raw.githubusercontent.com/Spirutural/ocnodes/main
  install.lua https://raw.githubusercontent.com/Spirutural/ocnodes/main --to /mnt/abcd
  install.lua /mnt/abcd
]])
  os.exit(1)
end

local is_url = base:match("^https?://") ~= nil
base = base:gsub("/+$", "")

----------------------------------------------------------------------
-- Manifest: {repo_relative_path, default_install_destination}
----------------------------------------------------------------------

local files = {
  {"install.lua",             "/home/install.lua"},
  {"bin/ocnoded.lua",         "/home/bin/ocnoded.lua"},
  {"bin/ocsh.lua",            "/home/bin/ocsh.lua"},
  {"lib/ocnet/proto.lua",     "/home/lib/ocnet/proto.lua"},
  {"lib/ocnet/transport.lua", "/home/lib/ocnet/transport.lua"},
  {"lib/ocnet/aliases.lua",   "/home/lib/ocnet/aliases.lua"},
  {"lib/ocnet/server.lua",    "/home/lib/ocnet/server.lua"},
  {"lib/ocnet/client.lua",    "/home/lib/ocnet/client.lua"},
  {"etc/rc.d/ocnoded.lua",    "/etc/rc.d/ocnoded.lua"},
}

----------------------------------------------------------------------
-- Fetch (URL or local path) — internet card is only required for URLs
----------------------------------------------------------------------

local function fetch_url(url)
  local internet = require("internet")  -- lazy: only on URL fetch
  local handle, err = internet.request(url)
  if not handle then return nil, err end
  local parts = {}
  for chunk in handle do parts[#parts + 1] = chunk end
  return table.concat(parts)
end

local function fetch_local(path)
  local f, err = io.open(path, "rb")
  if not f then return nil, err end
  local content = f:read("*a") or ""
  f:close()
  return content
end

local function fetch(rel)
  local uri = base .. "/" .. rel
  if is_url then return fetch_url(uri) end
  return fetch_local(uri)
end

----------------------------------------------------------------------
-- Write
----------------------------------------------------------------------

local function ensure_parent(path)
  local parent = path:match("^(.*)/[^/]+$")
  if parent and parent ~= "" and not fs.exists(parent) then
    local ok, err = fs.makeDirectory(parent)
    if not ok then error("mkdir " .. parent .. ": " .. tostring(err)) end
  end
end

for _, pair in ipairs(files) do
  local rel, default_dest = pair[1], pair[2]
  io.write("fetching " .. rel .. " ... ")
  io.flush()
  local body, err = fetch(rel)
  if not body then
    io.write("FAIL (" .. tostring(err) .. ")\n")
    os.exit(1)
  end
  local dest = to_dir
    and (to_dir:gsub("/+$", "") .. "/" .. rel)
    or default_dest
  ensure_parent(dest)
  local f, ferr = io.open(dest, "w")
  if not f then
    io.write("FAIL (cannot write " .. dest .. ": " .. tostring(ferr) .. ")\n")
    os.exit(1)
  end
  f:write(body)
  f:close()
  io.write("ok (" .. #body .. " bytes) -> " .. dest .. "\n")
end

----------------------------------------------------------------------
-- Post-install
----------------------------------------------------------------------

if to_dir then
  io.write("\nFloppy/local mirror ready at " .. to_dir .. "\n")
  io.write("Eject and insert into a node, then run:\n")
  io.write("  " .. to_dir .. "/install.lua " .. to_dir .. "\n")
else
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
  install.lua <base>
]])
end
