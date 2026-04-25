-- Manual launcher for the ocnoded daemon (foreground).
-- For boot-time autostart, use:  rc enable ocnoded; rc start ocnoded

local server = require("ocnet.server")

if server.is_running() then
  io.write("ocnoded is already running.\n")
  return
end

if not server.start() then
  io.write("Failed to start ocnoded.\n")
  os.exit(1)
end

io.write("ocnoded listening on port 22 across every modem on this machine.\n")
io.write("Stop with `rc stop ocnoded` (if managed via rc) or reboot.\n")
