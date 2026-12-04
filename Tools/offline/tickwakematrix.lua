-- What wakes the sleeping update tick and the camera speed watch (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-03-tick-wakes.md):
--   python -I Tools/offline/run.py Tools/offline/tickwakematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/tickwakematrix.lua forever --base <ref>
--   tick-wake: the tick asleep (its rest sleep), then the Toggle CineMode
--     key's snooze, its end, CineMode turned on or off by its key. Seen:
--     the tick awake at once (the key acts this frame, not at its next look).
--   speed-watch: a camera speed held and let go (or none held), then the
--     watch's own frames run 3 s. Seen: the watch asleep after.
local client = arg and arg[1] or "forever"
local now = 1000
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	IsMouselooking = function() return false end
end)
-- luacheck: pop
local Matrix = dofile("Tools/offline/matrix.lua")
wow.Fire("PLAYER_ENTERING_WORLD", true, false)

local ACTIONS = {
	snooze = function() ns.Snooze(5) end,
	unsnooze = function() ns.Unsnooze() end,
	["cine-on"] = function() ns.SetEnabled(true) end,
	["cine-off"] = function() ns.SetEnabled(false) end,
}
Matrix.Run({
	name = "tick-wake",
	fixed = { client = client },
	dims = { { "action", { "snooze", "unsnooze", "cine-on", "cine-off" } } },
	cell = function(c)
		ns.SetEnabled(true)
		if ns.idleTick.sleep.on then ns.idleTick.Resume("test") end
		ns.idleTick.Sleep(5, false)
		if not ns.TickAsleep() then return "never asleep" end
		ACTIONS[c.action]()
		return ns.TickAsleep() and "asleep" or "awake"
	end,
	pins = { { "", "awake" } },
})

-- (The watch's own frame: the one whose OnUpdate goes as it sleeps. Run
-- alone for a while, as the game would.)
local watchFrame
do
	ns.WakeSpeedWatch("find")
	local had = {}
	for _, frame in ipairs(wow.frames) do
		if frame._scripts and frame._scripts.OnUpdate then had[frame] = true end
	end
	ns.SpeedWatchSleep()
	for frame in pairs(had) do
		if not frame._scripts.OnUpdate then watchFrame = frame end
	end
end
local function RunFrames(seconds)
	for _ = 1, math.floor(seconds / 0.1) do
		now = now + 0.1
		local run = watchFrame and watchFrame._scripts.OnUpdate
		if run then pcall(run, watchFrame, 0.1) end
	end
end
Matrix.Run({
	name = "speed-watch",
	fixed = { client = client },
	dims = { { "held", { "none", "released" } } },
	cell = function(c)
		if not (ns.WakeSpeedWatch and ns.SpeedWatchAsleep) then return "no watch" end
		ns.WakeSpeedWatch("test")
		if c.held == "released" then
			ns.HoldSpeed("test", "cameraYawMoveSpeed")
			ns.ReleaseSpeed("test", "cameraYawMoveSpeed")
		end
		RunFrames(3)
		return ns.SpeedWatchAsleep() and "asleep" or "awake"
	end,
	-- (Nothing held, no camera moving: it sleeps.)
	pins = { { "", "asleep" } },
})
