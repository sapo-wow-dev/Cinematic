-- Follow while moving's hold on the game's camera follow, let go when it must be (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-24-move-follow-stop.md):
--   python -I Tools/offline/run.py Tools/offline/movefollowstopmatrix.lua [forever|retail] < /dev/null
-- B143: its event frame asked neither /cine panic nor, at PLAYER_REGEN_DISABLED (InCombatLockdown is still false
-- there), the fight: a step after a panic took the hold again, and it stayed on as a fight began.
-- Each cell: on = held before; then the event, with the game as it is at that moment; the outcome is whether we hold it.
local client = arg and arg[1] or "forever"
local lock, paused = false, false
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	InCombatLockdown = function() return lock end
end)
-- luacheck: pop
ns.FollowMovingState = function() return "works" end
ns.FollowAnywhereOn = function() return true end
ns.OnTaxi = function() return false end
ns.IsSuspended = function() return paused end
ns.activeCam = nil
local set
for _, each in ipairs(ns.cvarSets) do
	if tostring(each.label):lower():find("follow while moving", 1, true) then set = each end
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "move-follow-stop",
	fixed = { client = client },
	dims = {
		{ "paused", { "no", "yes" } },
		{ "event", { "start", "stop", "fight", "fightstep", "fightend" } },
	},
	cell = function(c)
		if not set then return "no set" end
		-- (Before: held, nothing going on.)
		lock, paused = false, false
		wow.Fire("PLAYER_REGEN_ENABLED")
		if not set.active then return "not held to begin with" end
		if c.paused == "yes" then paused = true ns.ApplyCVarSet(set, false) end -- (as /cine panic lets every set go)
		if c.event == "start" then wow.Fire("PLAYER_STARTED_MOVING")
		elseif c.event == "stop" then wow.Fire("PLAYER_STOPPED_MOVING")
		else
			wow.Fire("PLAYER_REGEN_DISABLED")
			if c.event ~= "fight" then lock = true wow.Fire("PLAYER_STARTED_MOVING") end
			if c.event == "fightend" then lock = false wow.Fire("PLAYER_REGEN_ENABLED") end
		end
		return set.active and "held" or "let go"
	end,
	pins = {
		{ "", "held" },
		-- (A fight lets nothing go since 1414ee9f: it works in fights. Pins changed at the release of
		-- v2.1.74, OK'd by the user 2026-12-25.)
		{ "paused=yes", "let go" },
	},
})
