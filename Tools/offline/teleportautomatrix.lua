-- Teleport Vision's camera for a player from before with Auto Cams off (v2.1.74 release review): no
-- scene played for them, so the update may not start the camera (Migrations.lua's TeleportPageFromScene;
-- the audit kit's matrix, Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/teleportautomatrix.lua [forever|retail] < /dev/null
-- Each cell: the camera a Hearthstone cast plays (tele or none).
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 100
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function() GetTime = function() return now end end)
-- luacheck: pop
local db = ns.db
local KEYS = { "teleportVision", "teleportVisionPortal", "teleportVisionEdges", "teleportVisionCamera", "teleportVisionScene",
	"teleportVisionHideCast", "teleportVisionFadeTooltip", "cameraModes", "cameraScenes", "cameraAuto", "visionsAll" }
dofile("Tools/offline/matrix.lua").Run({
	name = "teleport-auto",
	fixed = { client = client },
	dims = {
		{ "auto", { "on", "off" } },
		{ "cameras", { "on", "off" } },
		{ "vision", { "on", "off" } },
		{ "visions", { "on", "off" } },
		{ "scene", { "on", "a copy", "page off" } },
	},
	cell = function(c)
		for _, key in ipairs(KEYS) do db[key] = ns.DEFAULTS[key] end
		db.cameraRows = {}
		db.camAlwaystele = true
		db.cameraAuto, db.cameraModes = c.auto == "on", c.cameras == "on"
		db.teleportVision, db.visionsAll = c.vision == "on", c.visions == "on"
		if c.scene == "a copy" then db.cameraRows.order = "Hearth,Hearth2" db.cameraRows["Hearth2.camera"] = "tele"
		elseif c.scene == "page off" then db.cameraScenes = false end
		if ns.TeleportPageFromScene then ns.TeleportPageFromScene(db, ns.DEFAULTS, true) end
		ns.CameraRowsChanged()
		ns.BumpSettings()
		now = now + 5
		return (tostring(ns.TriggerSetting("Hearth", "camera") or "none"):gsub("^script:", ""))
	end,
	expect = function(c)
		return c.auto == "on" and c.cameras == "on" and c.scene ~= "page off" and "tele" or "none"
	end,
})
