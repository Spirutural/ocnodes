-- ocsh: tiny manual client for testing ocnodes from the central machine.
-- Usage:
--   ocsh <alias> <command...>          run command on remote, print output
--   ocsh -t <secs> <alias> <command>   override timeout (default 30s)
--   ocsh --list                         list aliases
--   ocsh --aliases                      same

local shell = require("shell")
local args, opts = shell.parse(...)

local function usage()
  io.write([[
Usage: ocsh [-t <secs>] <alias> <command...>
       ocsh --list

Aliases come from /home/.ocnodes (alias / via / address columns).
]])
end

if opts.h or opts.help then usage(); return end

local client = require("ocnet.client")

if opts.list or opts.aliases then
  for _, a in ipairs(client.aliases()) do io.write(a .. "\n") end
  return
end

if #args < 2 then
  usage()
  os.exit(1)
end

local alias = args[1]
local cmd_parts = {}
for i = 2, #args do cmd_parts[#cmd_parts + 1] = args[i] end
local cmd = table.concat(cmd_parts, " ")

local timeout = tonumber(opts.t) or 30

local out, exit_or_err = client.exec(alias, cmd, timeout)
if out == nil then
  io.stderr:write("ocsh: " .. tostring(exit_or_err) .. "\n")
  os.exit(1)
end
io.write(out)
if exit_or_err ~= nil and exit_or_err ~= 0 then
  io.stderr:write("[exit " .. tostring(exit_or_err) .. "]\n")
  os.exit(exit_or_err)
end
