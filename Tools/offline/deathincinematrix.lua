-- Death Vision held to CineMode (its row on the CineMode page unticked, a new player's start) as you die and are released,
-- with the death camera on or off. Without that camera CineMode goes off while you lie dead: the dark is there all the same,
-- as CineMode is off for nothing else. The audit kit's matrix, 2026-12-26 checkup:
--   python -I Tools/offline/run.py Tools/offline/deathincinematrix.lua [forever|retail] < /dev/null
-- Each cell: CineMode on or off a second after, and whether the dark may show.
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local now, state = 1000, "alive"
local holding = false
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	UnitIsDead = function(unit) return unit == "player" and state == "dead" end
	UnitIsGhost = function(unit) return unit == "player" and state == "ghost" end
	UnitIsDeadOrGhost = function(unit) return unit == "player" and state ~= "alive" end
	CursorHasItem = function() return holding end
	StaticPopup_FindVisible = function() return nil end
	GetCursorInfo = function() if holding then return "item", 1 end end
end)
local db = ns.db
if ns.CreateDeathScreen then ns.CreateDeathScreen() end
-- (ShouldBeCinematic and DarkOn, locals: found from what holds them.)
local function Find(fn, want, seen, depth)
	if type(fn) ~= "function" or seen[fn] or depth > 6 then return nil end
	seen[fn] = true
	for i = 1, 80 do
		local name, value = debug.getupvalue(fn, i)
		if not name then break end
		if name == want then return value end
		local found = Find(value, want, seen, depth + 1)
		if found then return found end
	end
end
local Should
for _, value in pairs(ns) do
	Should = Should or Find(value, "ShouldBeCinematic", {}, 0)
end
local DarkOn = Find(ns.UpdateDeathVision, "DarkOn", {}, 0)
assert(Should and DarkOn, "found")
local function Tick(seconds)
	for _ = 1, seconds * 5 do
		now = now + 0.2
		ns.lastCinematic = Should(now) and true or false
	end
end
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "death-in-cine-" .. client,
	fixed = { client = client },
	dims = { { "row", { "always", "cinemode" } }, { "cine", { "on", "off" } }, { "camera", { "on", "off" } },
		{ "when", { "alive", "dead", "released" } }, { "cursor", { "free", "item" } } },
	cell = function(c)
		db.enabled, db.deathScreen, db.visionsAll, db.deathVisionDark = true, true, true, true
		db.fadeUI, db.profileChosen, db.revealOnDrag = c.cine == "on", true, true
		db.outsideCineDeath, db.outsideCineCameras = c.row == "always", true
		db.cameraModes, db.cameraAuto, db.cameraScenes, db.sceneOffDeath = true, true, true, false
		db.deathOrbit = c.camera == "on"
		db.cameraRows, db.deathOffWithSelfRes, db.deathAfterBoss = {}, false, false
		ns.CameraRowsChanged()
		ns.BumpSettings()
		state, holding = "alive", false
		Tick(20)
		holding = c.cursor == "item"
		if c.when ~= "alive" then state = "dead" end
		Tick(4)
		if c.when == "released" then state = "ghost" end
		Tick(1)
		return ("cine=%s dark=%s"):format(ns.lastCinematic and "on" or "off", DarkOn(true) and "yes" or "no")
	end,
	expect = function(c)
		local cine = c.cine == "on" and c.cursor == "free"
		local lies = c.when == "dead" and c.camera == "off"
		-- (Released, CineMode's back once Back into CineMode after is over: not a second later. The dark stays meanwhile.)
		local back = c.when == "released" and c.camera == "off"
		local on = cine and not lies and not back
		return ("cine=%s dark=%s"):format(on and "on" or "off", (c.row == "always" or cine) and "yes" or "no")
	end,
})
