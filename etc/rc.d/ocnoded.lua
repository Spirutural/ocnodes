-- OpenOS rc service for the ocnoded daemon.
-- Enable with:  rc enable ocnoded
-- Start with:   rc start ocnoded

local server = require("ocnet.server")

function start()
  if server.is_running() then
    print("ocnoded already running")
    return
  end
  if server.start() then
    print("ocnoded started on port 22")
  else
    print("ocnoded failed to start")
  end
end

function stop()
  server.stop()
  print("ocnoded stopped")
end

function status()
  print(server.is_running() and "running" or "stopped")
end

function restart()
  stop()
  start()
end
