-- The Shoulder Cam and the Cameras heading's CineMode gate (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/shouldercinegate.lua [forever|retail] < /dev/null
-- Found by the Overview audit, 2026-12-18 (the user: the Shoulder Cam isn't starting right away after a reload).
-- With the Cameras heading on CineMode (outsideCineCameras off), ns.Setting("shoulderCam") reads false until
-- ns.lastCinematic is true (Core.lua OutsideBlocked). The driver looks again only while the camera is already on
-- (RestLook, drive.offset), so a camera held by the gate is woken by nothing when the gate opens. Each case: the gate
-- opens (CineMode comes on, or the heading is picked Always); "applied" = ApplyShoulderCam took the camera on
-- (db.shoulderCamYours is made then) by the time the code that opened it has run, with no other event.
-- Says PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local cvars = {}
local function Install()
	GetCVar = function(name) return cvars[name] or "0" end
	SetCVar = function(name, value) cvars[name] = tostring(value) end
	C_CVar = C_CVar or {}
	C_CVar.GetCVar = GetCVar
	C_CVar.SetCVar = SetCVar
	InCombatLockdown = function() return false end
	GetCameraZoom = function() return 8 end
	local root = { name = "Cinematic" }
	rawset(_G, "Settings", {
		RegisterCanvasLayoutCategory = function(_, name) root.name = name return root end,
		RegisterCanvasLayoutSubcategory = function(parent, frame, name)
			return { name = name, parent = parent, frame = frame, SetExpanded = function() end,
				IsExpanded = function() return false end }
		end,
		RegisterAddOnCategory = function() end,
		OpenToCategory = function() end,
	})
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
-- luacheck: pop
local db = ns.db
-- (The Overview's own page built, as the game does when it is first shown: ns.OutsideTicksOf is made with it.)
local main = ns.settingsCanvases and ns.settingsCanvases.CineMode
if main then
	if ns.MakeLazyPages then ns.MakeLazyPages("the shoulder gate check") end
	main:Show()
	main.PickTab(1)
end

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

db.shoulderCam, db.shoulderCamNoticed, db.cameraModes = true, true, true
db.outsideCineCameras, db.outsideCineShoulder = false, true -- (the heading on CineMode, the new-install default)
ns.SetModuleWanted("cameras", true)
local function Applied() return db.shoulderCamYours ~= nil end
local function Out()
	ns.lastCinematic = false
	ns.ApplyShoulderCam()
	return not Applied()
end

-- 1. Reload: nothing is on yet, then the first tick finds CineMode on (Core.lua: lastCinematic set, then
-- RefreshOutsideCine on the change). The camera should be on by then, not at the next event.
Check("out of CineMode: held off", Out())
ns.lastCinematic = true
ns.RefreshOutsideCine()
Check("CineMode comes on (a reload, a calm): the camera starts with it", Applied())

-- 2. The heading picked Always while out of CineMode: the gate opens on a click.
db.outsideCineCameras = false
Check("out of CineMode again: held off", Out())
local ticks = ns.OutsideTicksOf("Cameras")
local ok, err = pcall(ns.OutsideApply, { name = "Cameras", key = "cameraModes", on = true }, ticks, 3)
Check("the heading picked Always: the pick ran", ok, err)
Check("...the camera starts with it", Applied())

-- 3. Leaving CineMode: the driver's own look (RestLook calls ApplyShoulderCam while it's on) gives it back.
db.outsideCineCameras = false
ns.lastCinematic = true
ns.RefreshOutsideCine()
ns.ApplyShoulderCam()
Check("in CineMode: on", Applied())
ns.lastCinematic = false
ns.ApplyShoulderCam() -- (the driver's look, the next REST_POLL)
Check("leaving CineMode: given back at the driver's next look", not Applied())

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
