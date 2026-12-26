-- Where Range Vision's click line lands, over the shoulder (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/clicklanding.lua [forever|retail] < /dev/null
-- The user, 2026-12-12: Shoulder Cam on without the Cinematic layout (so
-- Frames follow you off), every click landed at Under you's fixed spot,
-- mid-screen, not on their character. The real Shoulder Cam driver runs here
-- with their settings; the landing is read where the line draws it. Their
-- video's feet, worked out from its frames: 0.071 of half the screen left of
-- the middle, 0.248 of its height up. PASS or FAIL lines.
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local cvars = {}
local clock, zoom = 1000, 15
local W, H = 3440, 1440
local named, loopFrames = {}, {}
local function Install(_, ns)
	GetCVar = function(name) return cvars[name] or "0" end
	SetCVar = function(name, value) cvars[name] = tostring(value) end
	GetTime = function() return clock end
	GetCameraZoom = function() return zoom end
	UnitExists = function(unit) return unit == "player" end
	UnitCanAttack = function() return false end
	UnitIsUnit = function(a, b) return a == b end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitOnTaxi = function() return false end
	UnitRace = function() return "Night Elf", "NightElf" end
	UnitSex = function() return 3 end
	IsMounted = function() return false end
	IsFlying = function() return false end
	IsIndoors = function() return false end
	GetShapeshiftFormID = function() return nil end
	UnitCastingInfo = function() return nil end
	GetUnitSpeed = function() return 0 end
	IsMouseButtonDown = function() return false end
	GetCursorPosition = function() return 960, 540 end
	setmetatable(ns, { __newindex = function(t, k, v)
		if k == "Profiled" then
			rawset(t, k, function(name, fn)
				local wrapped = v(name, fn)
				named[wrapped] = name
				return wrapped
			end)
		elseif k == "SetOnUpdate" then
			rawset(t, k, function(frame, fn, ...)
				if fn and named[fn] == "Shoulder Cam driver" then
					local seen = false
					for _, f in ipairs(loopFrames) do if f == frame then seen = true end end
					if not seen then loopFrames[#loopFrames + 1] = frame end
				end
				return v(frame, fn, ...)
			end)
		else
			rawset(t, k, v)
		end
	end })
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
-- luacheck: pop
assert(#loopFrames > 0, "no Shoulder Cam driver found")
wow.Fire("PLAYER_ENTERING_WORLD")
ns.RowOnNow = function() return true end
ns.IsMouseOnCamera = function() return false end
ns.GetLastCameraInput = function() return -1000 end
rawset(UIParent, "GetWidth", function() return W end)
rawset(UIParent, "GetHeight", function() return H end)
rawset(WorldFrame, "GetWidth", function() return W end)
rawset(WorldFrame, "GetHeight", function() return H end)

rawset(UIParent, "GetEffectiveScale", function() return 1 end)

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local function Tick(frames)
	for _ = 1, frames do
		clock = clock + 1 / 60
		for _, frame in ipairs(loopFrames) do
			local run = frame:IsShown() and frame:GetScript("OnUpdate")
			if run then run(frame, 1 / 60) end
		end
	end
end

local db = ns.db
cvars.cameraFov, cvars.CameraKeepCharacterCentered = "90", "1"
db.shoulderCamNoticed, db.cameraModes, db.shoulderCam = true, true, true
db.shoulderCamAlways, db.shoulderCamSide, db.shoulderCamSwapTime = true, "right", 1.5
db.shoulderCamBackAfter, db.shoulderCamScales, db.shoulderCalibrations = 0, {}, {}
ns.ApplyShoulderCam()


local RL = ns.RangeLooks
local HOME_X, HOME_Y = ns.DEFAULTS.rangeHintX * W, ns.DEFAULTS.rangeHintY * H
RL.frames.you.GetCenter = function() return HOME_X, HOME_Y end
RL.frames.you.GetEffectiveScale = function() return 1 end
-- Shoulder Cam on or off, Frames follow you (the Cinematic layout) on or off,
-- Range Vision picked to follow or not; gives the landing from the spot.
local function Land(cam, follow, picked, side, height)
	db.shoulderCam, db.shoulderCamFrames, db.shoulderCamFollowRangeHint = cam, follow, picked
	db.shoulderCamSide, db.shoulderCamHeight = side, height
	ns.ApplyShoulderCam()
	Tick(300)
	local x, y = RL.Landing()
	return x - HOME_X, y - HOME_Y
end
db.shoulderCamSpot, db.shoulderCamFramesStrength = 0.2, 1
local x, y = Land(true, false, true, "right", 0.25)
Check(math.abs(x / (W / 2) + 0.071) < 0.02 and math.abs((HOME_Y + y) / H - 0.248) < 0.03,
	("as in the video: lands on the feet (%.3f of half across, want -0.071; %.3f up, want 0.248)"):format(
	x / (W / 2), (HOME_Y + y) / H))
local lx, ly = Land(true, false, true, "left", 0.25)
Check(math.abs(lx + x) < 2 and math.abs(ly - y) < 2, ("left shoulder: the same the other way (%.0f, %.0f)"):format(lx, ly))
local fx, fy = Land(true, false, true, "right", 0)
Check(math.abs(fx - x) < 2 and fy == 0, ("no Vertical offset: across only (%.0f, %.0f)"):format(fx, fy))
zoom = 6
local nx = Land(true, false, true, "right", 0.25)
Check(nx < x - 20, ("zoomed in to 6: further across, as you are (%.0f against %.0f)"):format(nx, x))
zoom = 15
local cx, cy = Land(true, true, true, "right", 0.25)
Check(cx == 0 and cy == 0, ("Cinematic layout (the spot follows you itself): nothing added twice (%.0f, %.0f)"):format(cx, cy))
local px, py = Land(true, true, false, "right", 0.25)
Check(math.abs(px - x) < 2 and math.abs(py - y) < 2, ("Frames follow you on, Range Vision unticked there: still on you (%.0f, %.0f)")
	:format(px, py))
local ox, oy = Land(false, false, true, "right", 0.25)
Check(ox == 0 and oy == 0, ("Shoulder Cam off: Under you's spot (%.0f, %.0f)"):format(ox, oy))

-- The line itself: its landing flash drawn there, not at the spot.
Land(true, false, true, "right", 0.25)
db.rangeLookClick = "lightning"
db.handleRangeHint, db.handleFrames, db.visionsAll = true, true, true
ns.RangeHint.frame:Show()
local layer, at = RL.frames.clickLayer, nil
layer.GetEffectiveScale = function() return 1 end
layer.GetLeft, layer.GetBottom = function() return 0 end, function() return 0 end
layer.GetWidth, layer.GetHeight = function() return W end, function() return H end
RL.frames.clickFlash.SetPoint = function(_, _, _, _, fx2, fy2) at = { fx2, fy2 } end
ns.RangeLooksRefresh()
RL.Click(2183, 241, true) -- (In range: since 273fb1e9 a click too far breaks up before it gets to you, no flash. 2026-12-26)
for _ = 1, 120 do
	clock = clock + 1 / 60
	local draw = RL.driver:IsShown() and RL.driver:GetScript("OnUpdate")
	if draw then draw(RL.driver, 1 / 60) end
end
Check(at and math.abs(at[1] - HOME_X - x) < 2 and math.abs(at[2] - HOME_Y - y) < 2,
	("a click under you: its flash on you (%s, %s)"):format(tostring(at and at[1]), tostring(at and at[2])))
print(failed == 0 and "all passed" or failed .. " failed")
os.exit(failed == 0 and 0 or 1)
