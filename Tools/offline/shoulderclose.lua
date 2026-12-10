-- Shoulder Cam up close (Camera/ShoulderCam.lua, SpotYards): the offset
-- written at each zoom, as a share of the screen, now (eased to the middle
-- only under 1 yard) and with the old ease of 1 to 4 yards set by
-- ns.ShoulderTestEase (/cine debug shoulderclose's A/B), then ours back.
-- A player (2026-12-10): "it just keeps my character dead center" zoomed in.
--   python -I Tools/offline/run.py Tools/offline/shoulderclose.lua [forever|retail] < /dev/null

local client = arg and arg[1] or "forever"
local cvars = {}
local now = 100
local zoomNow = 8

local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	GetCameraZoom = function() return zoomNow end
	GetCVar = function(name) return cvars[name] or "0" end
	SetCVar = function(name, value) cvars[name] = tostring(value) end
	InCombatLockdown = function() return false end
	IsIndoors = function() return false end
	IsMounted = function() return false end
	UnitOnTaxi = function() return false end
	UnitIsDead = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitExists = function() return false end
	UnitIsUnit = function(a, b) return a == b end
	UnitCastingInfo = function() return nil end
	GetShapeshiftFormID = function() return nil end
	-- luacheck: pop
end

local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
ns.db.shoulderCamNoticed = true
ns.db.cameraModes = true
ns.db.shoulderCamAlways = true
ns.db.shoulderCam = true
ns.db.shoulderCamHeight = 0
ns.IsMouseOnCamera = function() return false end
ns.GetLastCameraInput = function() return -1000 end

local pass, fail = 0, 0
local function Check(ok, text)
	if ok then pass = pass + 1 else fail = fail + 1 end
	print((ok and "PASS " or "FAIL ") .. text)
end

-- The share of the screen the written offset puts you at, at a zoom, once
-- the blend and SeenZoom have run out.
local function ShareAt(zoom)
	zoomNow = zoom
	for _ = 1, 40 do
		now = now + 0.2
		ns.ApplyShoulderCam()
	end
	local yards = math.abs(tonumber(cvars.test_cameraOverShoulder) or 0)
	return yards * ns.ShoulderModelScale("right") / (zoom * ns.ShoulderViewWidth())
end

local ZOOMS = { 5, 4, 3, 2, 1.5, 1 }
local function Pass(label)
	local at, parts = {}, {}
	for _, z in ipairs(ZOOMS) do
		at[z] = ShareAt(z)
		parts[#parts + 1] = ("%.1f:%.3f"):format(z, at[z])
	end
	print(("%s (zoom:share) %s"):format(label, table.concat(parts, " ")))
	return at
end

-- (Since 2026-12-10 the Shoulder Cam's own ease is 0 to 1 yard: your spot
-- held down to 1 yard, run q4b28. The old 1 to 4 kept to show it centered.)
local spot = ns.db.shoulderCamSpot or 0.2
local held = Pass("now")
Check(math.abs(held[5] - spot) < 0.01, ("now: your spot at 5 yards (%.3f, spot %.2f)"):format(held[5], spot))
Check(math.abs(held[3] - spot) < 0.01 and math.abs(held[2] - spot) < 0.01 and math.abs(held[1] - spot) < 0.01,
	("now: your spot held at 3, 2 and 1 yards (%.3f, %.3f, %.3f): the player's wish"):format(held[3], held[2], held[1]))
local from, to = ns.ShoulderTestEase(1, 4)
Check(from == 1 and to == 4, ("the test's ease set: %s to %s"):format(tostring(from), tostring(to)))
local old = Pass("old")
Check(old[2] < 0.35 * old[5], ("old: near the middle at 2 yards (%.3f, %.0f%% of 5 yards'): the player's report")
	:format(old[2], 100 * old[2] / old[5]))
from, to = ns.ShoulderTestEase()
local back = ShareAt(2)
Check(from == 0 and to == 1 and math.abs(back - held[2]) < 0.001,
	("ours back: %s to %s, 2 yards %.3f again"):format(tostring(from), tostring(to), back))

print(("%s: %d pass, %d fail"):format(fail == 0 and "ALL PASS" or "FAILED", pass, fail))
if fail > 0 then error("shoulderclose failed") end
