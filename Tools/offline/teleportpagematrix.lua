-- Teleport Vision's own camera, in place of the Departing scene's row (2026-12-24): what a Hearthstone
-- cast shows for each kind of player from before, after the update (Migrations.lua's
-- ns.TeleportPageFromScene; the audit kit's matrix, Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/teleportpagematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/teleportpagematrix.lua --base <ref>
-- Each cell: the camera a cast plays (tele or none), the portal and the edges on screen, whether the
-- cast bar fades, whether the scene is still on the Scenes page, and music and CineMode with it.
-- The rule: the same on screen as before, but the portal plays whenever its page is on (the user,
-- 2026-12-24: it waited for the camera's scene, B63).
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now, casting = 100, false
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(stand)
	GetTime = function() return now end
	UnitCastingInfo = function(unit)
		if unit == "player" and casting then return "Hearthstone", "", "", now * 1000, (now + 10) * 1000 end
	end
	local bar = stand.CreateFrame("StatusBar", "PlayerCastingBarFrame", UIParent)
	bar:Show()
	local Create = CreateFrame
	CreateFrame = function(...)
		local frame = Create(...)
		local source = debug.getinfo(2, "S")
		if tostring(source.source):find("TeleportVision", 1, true) then
			stand.teleFrames = stand.teleFrames or {}
			stand.teleFrames[#stand.teleFrames + 1] = frame
		end
		return frame
	end
end)
local db = ns.db
local barAlpha = 1
rawset(PlayerCastingBarFrame, "SetAlpha", function(_, a) barAlpha = a end)
rawset(PlayerCastingBarFrame, "GetAlpha", function() return barAlpha end)
local edgeAlpha = 0
local SetVignette = ns.SetVignette
ns.SetVignette = function(pieces, size, alpha, ...) edgeAlpha = alpha return SetVignette(pieces, size, alpha, ...) end
local function Run(seconds)
	ns.SyncFeatureLoops()
	for _ = 1, math.floor(seconds * 10 + 0.5) do
		now = now + 0.1
		for _, frame in ipairs(wow.teleFrames or {}) do
			local update = frame._scripts and frame._scripts.OnUpdate
			if update then pcall(update, frame, 0.1) end
		end
	end
end
local KEYS = { "teleportVision", "teleportVisionPortal", "teleportVisionEdges", "teleportVisionCamera", "teleportVisionScene",
	"teleportVisionHideCast", "teleportVisionFadeTooltip", "sceneOffHearth", "sceneOffTeleport", "eventHearthCamera",
	"eventTeleportCamera", "eventHearthMusic", "eventTeleportMusic", "eventHearthCine", "eventTeleportCine", "cameraModes",
	"cameraScenes", "visionsAll" }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "teleport-page",
	fixed = { client = client },
	dims = {
		{ "vision", { "on", "off" } },
		{ "scene", { "on", "ticked off", "no camera", "deleted", "a copy", "a When", "apart", "page off" } },
		{ "extras", { "none", "music+cine" } },
		{ "cameras", { "on", "off" } },
		{ "visions", { "on", "off" } },
	},
	cell = function(c)
		ns.departCast = nil
		casting = false
		Run(3)
		for _, key in ipairs(KEYS) do db[key] = ns.DEFAULTS[key] end
		db.cameraRows, db.combatShow["trig:Hearth"], db.worldShow["trig:Hearth"] = {}, nil, nil
		db.camAlwaystele = true -- (its cameras' When, the same before and after: always)
		db.teleportVision = c.vision == "on"
		db.cameraModes, db.visionsAll = c.cameras == "on", c.visions == "on"
		if c.extras ~= "none" then
			db.eventHearthMusic, db.eventTeleportMusic, db.eventHearthCine, db.eventTeleportCine = true, true, true, true
		end
		if c.scene == "ticked off" then db.sceneOffHearth, db.sceneOffTeleport = true, true
		elseif c.scene == "no camera" then db.eventHearthCamera, db.eventTeleportCamera = "none", "none"
		elseif c.scene == "deleted" then db.cameraRows.deleted = "Hearth,Teleport"
		elseif c.scene == "a copy" then db.cameraRows.order = "Hearth,Hearth2" db.cameraRows["Hearth2.camera"] = "tele"
		elseif c.scene == "a When" then db.cameraRows["Hearth.always"] = true
		elseif c.scene == "apart" then db.eventTeleportCamera = "none"
		elseif c.scene == "page off" then db.cameraScenes = false end
		if ns.TeleportPageFromScene then ns.TeleportPageFromScene(db, ns.DEFAULTS, true) end
		ns.CameraRowsChanged()
		ns.BumpSettings()
		now = now + 5
		barAlpha, edgeAlpha = 1, 0
		casting = true
		wow.Fire("UNIT_SPELLCAST_START", "player", "guid", 8690)
		if not ns.departCast then return "no cast noted" end
		Run(5)
		local camera = tostring(ns.TriggerSetting("Hearth", "camera") or "none"):gsub("^script:", "")
		local shown = ns.TeleportVisionShown()
		local listed = false
		for _, id in ipairs(ns.CameraRowOrder()) do listed = listed or id == "Hearth" end
		local portal = shown and db.teleportVisionPortal ~= false
		local out = ("camera=%s portal=%s edges=%s bar=%s scene=%s extras=%s"):format(camera, portal and "yes" or "no",
			shown and edgeAlpha > 0 and "yes" or "no", barAlpha < 0.5 and "faded" or "full", listed and "listed" or "gone",
			(ns.TriggerSetting("Hearth", "music") and "m" or "") .. (ns.TriggerSetting("Hearth", "cine") and "c" or ""))
		casting = false
		wow.Fire("UNIT_SPELLCAST_INTERRUPTED", "player", "guid", 8690)
		Run(3)
		return out
	end,
	expect = function(c)
		local vision, cameras = c.vision == "on" and c.visions == "on", c.cameras == "on"
		local own = c.scene == "a copy" or c.scene == "a When" or c.scene == "apart"
		local plays = c.scene == "on" or own
		-- (Kept on the Scenes page: one of its own, or with Visions off.)
		local kept = own or (c.scene == "on" and c.visions == "off")
		local played = plays and cameras
		return ("camera=%s portal=%s edges=%s bar=%s scene=%s extras=%s"):format(played and "tele" or "none",
			vision and "yes" or "no", vision and "yes" or "no", vision and "faded" or "full", kept and "listed" or "gone",
			played and c.extras ~= "none" and "mc" or "")
	end,
})
-- luacheck: pop
