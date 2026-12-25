-- Death Vision's page over its dark, its camera and its banner (2026-12-25): what dying shows for each kind of
-- player from before, after the update (Migrations.lua's ns.DeathPageFromScene; the audit kit's matrix,
-- Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/deathpagematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/deathpagematrix.lua --base <ref>
-- Each cell: whether the death camera is wanted, the dark comes up, and the banner's card is fired, 5 seconds
-- after you die. The rule: as before, but with the page on the dark and the banner no longer wait for the camera
-- (the user, 2026-12-25), and in a dungeon nothing, as before.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now, dead, place = 100, false, nil
local timers = {}
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	UnitIsDead = function(unit) return unit == "player" and dead end
	UnitIsDeadOrGhost = function(unit) return unit == "player" and dead end
	UnitIsGhost = function() return false end
	C_Timer.After = function(wait, fn) timers[#timers + 1] = { at = now + wait, fn = fn } end
end)
local db = ns.db
ns.GetPlaceType = function() return place end
IsInInstance = function() return place == "dungeon", place == "dungeon" and "party" or "none" end
if ns.CreateDeathScreen then ns.CreateDeathScreen() end
local fired = false
ns.Cards.Fire = function(id)
	-- (Refused as the real one: Card Vision or its Death row off.)
	if id == "death" and ns.PageSetting("cards") and db.cardDeathOn then fired = true end
end
ns.Cards.Cut = function() end
local function Run(seconds)
	for _ = 1, seconds * 10 do
		now = now + 0.1
		for i = #timers, 1, -1 do
			if timers[i].at <= now then pcall(table.remove(timers, i).fn) end
		end
		ns.UpdateDeathVision(0.1)
	end
end
local KEYS = { "deathScreen", "deathVisionDark", "deathOrbit", "sceneOffDeath", "cameraModes", "cameraAuto",
	"cameraScenes", "visionsAll", "cardDeathOn" }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "death-page",
	fixed = { client = client },
	dims = {
		{ "page", { "on", "off" } },
		{ "scene", { "on", "ticked off", "no camera", "deleted", "a copy", "scenes page off" } },
		{ "banner", { "on", "off" } },
		{ "cameras", { "on", "off" } },
		{ "visions", { "on", "off" } },
		{ "place", { "world", "dungeon" } },
	},
	cell = function(c)
		dead, place = false, nil
		Run(3)
		for _, key in ipairs(KEYS) do db[key] = ns.DEFAULTS[key] end
		db.enabled, db.outsideCineDeath, db.outsideCineCameras, db.deathVignetteTime = true, true, true, 3
		db.deathOffWithSelfRes, db.deathAfterBoss = false, false
		db.cameraRows, db.cards = {}, true
		db.deathScreen, db.cardDeathOn = c.page == "on", c.banner == "on"
		db.cameraModes, db.visionsAll = c.cameras == "on", c.visions == "on"
		if c.scene == "ticked off" then db.sceneOffDeath = true
		elseif c.scene == "no camera" then db.deathOrbit = false
		elseif c.scene == "deleted" then db.cameraRows.deleted = "Death"
		elseif c.scene == "a copy" then
			db.sceneOffDeath = true
			db.cameraRows.order = "Death,Death2"
			db.cameraRows["Death2.camera"] = true
			db.worldShow["trig:Death2"] = true -- (a copy's own When)
		elseif c.scene == "scenes page off" then db.cameraScenes = false end
		if ns.DeathPageFromScene then ns.DeathPageFromScene(db, ns.DEFAULTS) end
		ns.CameraRowsChanged()
		ns.BumpSettings()
		place = c.place == "dungeon" and "dungeon" or nil
		fired = false
		Run(2)
		dead = true
		Run(5)
		local out = ("camera=%s dark=%s banner=%s"):format(ns.DeathCinematicWanted() and "yes" or "no",
			ns.DeathScreenBusy() and "yes" or "no", fired and "yes" or "no")
		dead = false
		Run(3)
		return out
	end,
	expect = function(c)
		local world = c.place == "world"
		local plays = (c.scene == "on" or c.scene == "a copy") and c.cameras == "on"
		local visions = c.visions == "on"
		-- (Page off with its camera playing: the page on without its dark, so the banner still comes.)
		local page = c.page == "on" or plays
		return ("camera=%s dark=%s banner=%s"):format(plays and world and "yes" or "no",
			c.page == "on" and visions and world and "yes" or "no",
			page and visions and world and c.banner == "on" and "yes" or "no")
	end,
})
-- luacheck: pop
