-- The Death Cam's switch on the welcome shelf, by Death Vision's page, which holds that camera (2026-12-25): switched on, the
-- camera is on, whatever kept it off; Undo puts every setting back. The audit kit's matrix, 2026-12-26 checkup:
--   python -I Tools/offline/run.py Tools/offline/deathcamswitchmatrix.lua [forever|retail] < /dev/null
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
local db = ns.db
local KEYS = { "deathScreen", "sceneOffDeath", "visionsAll", "deathOrbit", "deathVisionDark" }
local function Said()
	local out = {}
	for i, key in ipairs(KEYS) do out[i] = tostring(db[key]) end
	return table.concat(out, ",")
end
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "death-cam-switch-" .. client,
	fixed = { client = client },
	dims = { { "page", { "on", "off" } }, { "scene", { "on", "off" } }, { "visions", { "on", "off" } } },
	cell = function(c)
		db.enabled, db.cameraModes, db.cameraScenes, db.deathOrbit, db.deathVisionDark = true, true, true, true, true
		db.deathScreen, db.sceneOffDeath, db.visionsAll = c.page == "on", c.scene == "off", c.visions == "on"
		ns.CameraRowsChanged()
		ns.BumpSettings()
		local was, on = Said(), ns.ShowMeOn("deathCam")
		local changed = ns.ShowMeSwitch("deathCam", true)
		local now = ns.ShowMeOn("deathCam")
		if type(changed) == "table" then ns.ShowMeUnswitch(changed) end
		return ("%s -> %s, undo: %s"):format(on and "on" or "off", now and "on" or "off", Said() == was and "as it was" or Said())
	end,
	expect = function(c)
		local on = c.scene == "on" and (c.page == "on" or c.visions == "off")
		return (on and "on" or "off") .. " -> on, undo: as it was"
	end,
})
