-- Shoulder Cam's ticks for flight paths and death, "Stays on during" (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-11-25-cameras-shoulder-allow-tab.md):
--   python -I Tools/offline/run.py Tools/offline/shoulderallowmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/shoulderallowmatrix.lua forever --base <ref>
-- On a flight path or dead, its camera ticked or not. Each cell: whether Shoulder Cam pauses for it (its
-- pause reason). (Their tab's switch went when the page became one, 2026-12-25: shoulderpagekeep.lua.)
local client = arg and arg[1] or "forever"
local taxi, dead = false, false
local function Install()
	local No = function() return false end
	for _, name in ipairs({ "UnitAffectingCombat", "InCombatLockdown", "UnitIsAFK", "IsMounted",
		"UnitIsDeadOrGhost", "IsFlying", "IsSwimming", "UnitInVehicle", "UnitCastingInfo", "UnitChannelInfo",
		"IsMouselooking", "IsMouseButtonDown", "UnitExists", "IsResting", "IsFalling", "IsStealthed",
		"issecretvalue", "IsIndoors" }) do
		_G[name] = No
	end
	-- luacheck: push ignore 121
	UnitOnTaxi = function() return taxi end
	UnitIsDead = function() return dead end
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
db.enabled, db.shoulderCam, db.shoulderCamAlways, db.shoulderPauseMoved = true, true, true, true
db.cameraModes = true
local KEY = { flight = "shoulderCamAllowFlight", dead = "shoulderCamAllowDeath" }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "shoulder-allow-tab",
	fixed = { client = client },
	dims = {
		{ "what", { "flight", "dead" } },
		{ "allow", { "yes", "no" } },
	},
	cell = function(c)
		taxi, dead = c.what == "flight", c.what == "dead"
		db.shoulderCamAllowFlight, db.shoulderCamAllowDeath = false, false
		db[KEY[c.what]] = c.allow == "yes"
		local why = ns.GetShoulderCamDebug().paused
		return why == c.what and "paused" or "allowed"
	end,
	pins = {
		{ "", "paused" },
		{ "allow=yes", "allowed" },
	},
})
