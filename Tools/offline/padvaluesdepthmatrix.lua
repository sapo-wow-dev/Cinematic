-- The gamepad's own values swap after a write that errored (Profiles/Profiles.lua:
-- ns.PadValuesBegin / End / Sync; the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-10-pad-values-depth.md):
--   python -I Tools/offline/run.py Tools/offline/padvaluesdepthmatrix.lua [forever] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/padvaluesdepthmatrix.lua forever --base <ref>
-- WoW Forever: the portrait, PRD and Frames follow you values differ by input (the
-- mouse's live, the gamepad's kept, or the other way round). A profile choice, a module
-- or the welcome window writes between a Begin and its End. Here that write errors or
-- not; a frame later the gamepad UI goes on (or off). Each cell: whose values were live
-- before (the other input's, settled) and after the switch. What's right: the switch's, whether or not an earlier write
-- errored. Checkup 2026-12-10: an error between Begin and End left the nesting count
-- up for the session, so every later switch kept the wrong input's values.
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local now, pad = 1000, false
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InputUtil = InputUtil or {}
	InputUtil.IsGamepadUIEnabled = function() return pad end
end)
local db = ns.db
db.offUntilPicked = nil -- (a profile picked: the values swap, as for a player set up)
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "pad-values-depth",
	fixed = { client = client },
	dims = {
		{ "write", { "fine", "errored" } },
		{ "switch", { "on", "off" } },
	},
	cell = function(c)
		-- (Start on the other input, settled.)
		now = now + 1
		pad = c.switch == "off"
		ns.PadValuesSync(true)
		local from = tostring(db.padValuesMode)
		-- (A write between Begin and End: a module's or a choice's.)
		now = now + 1
		pcall(function()
			local before = ns.PadValuesBegin()
			db.shoulderCamFrames = not db.shoulderCamFrames
			if c.write == "errored" then error("a write failed") end
			ns.PadValuesEnd(before)
		end)
		-- (A frame later: the gamepad UI switched.)
		now = now + 1
		pad = c.switch == "on"
		ns.PadValuesSync(true)
		return ("from %s's: %s's live"):format(from, tostring(db.padValuesMode))
	end,
	pins = {
		{ "switch=on", "from mouse's: pad's live" },
		{ "switch=off", "from pad's: mouse's live" },
	},
})
-- luacheck: pop
