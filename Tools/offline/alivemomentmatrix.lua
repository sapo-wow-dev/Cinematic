-- A scene of yours started by the moment "You come back to life" (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-11-alive-moment-login.md):
--   python -I Tools/offline/run.py Tools/offline/alivemomentmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/alivemomentmatrix.lua forever --base <ref>
-- What came before (a fresh login alive, a death, a load while dead or a
-- ghost, or a death and coming back while your triggers were off), then the
-- game's "back" event (PLAYER_ALIVE: as you're brought back, and as you
-- release to a ghost; PLAYER_UNGHOST: back at your corpse or a spirit
-- healer) with the dead read then, for one scene or two with the moment.
-- Each cell: how many of the scenes started ("fired" in the Triggers log).
-- The rule: only coming back after a death seen starts them. WoW Forever
-- sends PLAYER_ALIVE at every fresh login, alive (rule
-- forever.events.player-alive-at-login): no scene then.
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
local now = 100
GetTime = function() return now end -- luacheck: ignore 121
local deadNow = false
UnitIsDeadOrGhost = function() return deadNow end -- luacheck: ignore 121
db.enabled, db.cameraModes, db.cameraScenes, db.cameraTriggers = true, true, true, true
local fired = 0
local logAdd = ns.TriggerLogAdd
ns.TriggerLogAdd = function(what, ...)
	if what == "fired" then fired = fired + 1 end
	if logAdd then return logAdd(what, ...) end
end
local ids = {}
local function Clear()
	for _, id in ipairs(ids) do ns.RemoveCustomTrigger(id) end
	ids = {}
	ns.SyncCustomTriggers()
end
local function Add(count)
	for n = 1, count do
		ids[#ids + 1] = assert(ns.AddCustomTrigger("moment:alive", "time:5", "cozy", "alive " .. n), "no trigger added")
	end
	ns.SyncCustomTriggers()
end
local function Triggers(on)
	db.cameraTriggers = on
	ns.CameraRowsChanged()
	ns.SyncCustomTriggers()
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "alive-moment",
	fixed = { client = client },
	dims = {
		{ "before", { "login", "died", "loadDead", "diedOff" } },
		{ "back", { "PLAYER_ALIVE", "PLAYER_UNGHOST" } },
		{ "read", { "alive", "dead" } },
		{ "scenes", { "1", "2" } },
	},
	cell = function(c)
		Clear()
		now = now + 100
		deadNow = c.before == "loadDead"
		Add(tonumber(c.scenes))
		if c.before == "login" then
			-- (A fresh login, alive: the event before the cell's.)
			wow.Fire("PLAYER_ENTERING_WORLD", true, false)
		elseif c.before == "died" then
			deadNow = true
			wow.Fire("PLAYER_DEAD")
		elseif c.before == "loadDead" then
			wow.Fire("PLAYER_ENTERING_WORLD", false, true)
		elseif c.before == "diedOff" then
			-- (Died and came back with your triggers off, then on again.)
			Triggers(false)
			deadNow = true
			wow.Fire("PLAYER_DEAD")
			deadNow = false
			wow.Fire("PLAYER_UNGHOST")
			Triggers(true)
		end
		now = now + 1
		deadNow = c.read == "dead"
		fired = 0
		wow.Fire(c.back)
		local out = "fired " .. fired
		deadNow = false
		return out
	end,
	pins = {
		-- (No death seen: nothing.)
		{ "", "fired 0" },
		-- (After a death seen, back alive: every scene with the moment.)
		{ "before=died read=alive scenes=1", "fired 1" },
		{ "before=died read=alive scenes=2", "fired 2" },
		{ "before=loadDead read=alive scenes=1", "fired 1" },
		{ "before=loadDead read=alive scenes=2", "fired 2" },
		-- (Back at the corpse or a spirit healer: back, whatever the read says
		-- at that moment, as before.)
		{ "before=died back=PLAYER_UNGHOST scenes=1", "fired 1" },
		{ "before=died back=PLAYER_UNGHOST scenes=2", "fired 2" },
		{ "before=loadDead back=PLAYER_UNGHOST scenes=1", "fired 1" },
		{ "before=loadDead back=PLAYER_UNGHOST scenes=2", "fired 2" },
	},
})
