-- The dev copy's account saved settings (CinematicDev.lua) on a client, the
-- settings a recording is played with (memory sim-with-saved-settings):
--   local SavedFile = dofile("Tools/sim/saved.lua")
--   SavedFile("retail") -- the path, or nil when this PC has none
-- One lookup for every bench tool (garbage.lua, frametime.lua, calibrate.lua,
-- simturn.lua, simgarbage.lua). Each had its own, and frametime.lua and
-- simturn.lua looked in _forever_ for every client: a retail minute played
-- Forever's settings (2026-12-03, as garbage.lua had: jumpWatchOn = false,
-- and the game's 17.7 KB/s "loop JumpWatch.lua:238" row ran 0 on the bench).
local WOW = "C:\\Program Files (x86)\\World of Warcraft"
local FOLDERS = { forever = "_forever_", retail = "_retail_", classic_era = "_classic_era_" }

return function(client)
	local folder = FOLDERS[client or "forever"]
	if not folder then return nil end
	local list = io.popen(('dir /b /s "%s\\%s\\WTF\\Account\\CinematicDev.lua" 2>nul'):format(WOW, folder))
	local found
	for line in (list and list:lines() or function() end) do
		line = line:gsub("\r", "")
		if line:find("\\Account\\[^\\]+\\SavedVariables\\CinematicDev%.lua$") then found = line end
	end
	if list then list:close() end
	return found
end
