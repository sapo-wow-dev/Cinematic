-- Wheel Zoom (the Shoulder Cam page's Wheel Zoom tab, Core.lua's zoom keys,
-- Tools/wheel-zoom-plan.md): how far each notch goes, the glide by time (the
-- same at 30, 60 and 144 fps), every ask a fiftieth, the fast scroll's extra,
-- a notch the other way dropping what's left, both caps, glide 0, DynamicCam's
-- zoom, the tab off and the Shoulder Cam off or paused. On a stand-in camera.
--   python -I Tools/offline/run.py Tools/offline/wheelzoom.lua [forever|retail] < /dev/null
-- (In game: /cine debug shoulderpage wheelzoom, Dev/ShoulderCamTest.lua.)

local client = arg and arg[1] or "forever"
local cvars = { cameraDistanceMaxZoomFactor = "1", cameraDistanceRateMult = "1", cameraZoomSpeed = "20" }
local rateWrites = 0
local taxi = false
local KEYS = { CAMERAZOOMIN = { "MOUSEWHEELUP", "PAGEUP" }, CAMERAZOOMOUT = { "MOUSEWHEELDOWN" } }
local overrides, zooms = {}, {}
local now, zoomNow = 100, 8
-- (A driven camera: yards a second, out +; lost = the game not following it,
-- its zoom reading the end of the range at once, as run qa4dd saw.)
local drive, lost, moves, short = 0, false, {}, false
local function Move(out, share)
	moves[#moves + 1] = { out, share }
	drive = (out and 1 or -1) * share * 20
	if lost and share > 0 then zoomNow = out and 15 or 0 end
end
local function World(dt)
	if not lost then zoomNow = math.max(0, math.min(15 * tonumber(cvars.cameraDistanceMaxZoomFactor), zoomNow + drive * dt)) end
end

local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	GetCameraZoom = function() return zoomNow end
	GetCVar = function(name) return cvars[name] or "0" end
	SetCVar = function(name, value)
		if name == "cameraDistanceRateMult" then rateWrites = rateWrites + 1 end
		cvars[name] = tostring(value)
	end
	InCombatLockdown = function() return false end
	IsIndoors = function() return false end
	IsMounted = function() return false end
	UnitOnTaxi = function() return taxi end
	UnitIsDead = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitExists = function() return false end
	UnitIsUnit = function(a, b) return a == b end
	UnitCastingInfo = function() return nil end
	GetShapeshiftFormID = function() return nil end
	GetBindingKey = function(action) return unpack(KEYS[action] or {}) end
	ClearOverrideBindings = function() overrides = {} end
	SetOverrideBindingClick = function(_, _, key, name) overrides[key] = name end
	-- (The stand-in camera moves as asked, never past 0.)
	CameraZoomIn = function(n)
		zooms[#zooms + 1] = -(n or 1)
		-- (short: the next ask in moves only half, as the stop's did, q8c9c.)
		local moved = n or 1
		if short then short, moved = false, moved / 2 end
		zoomNow = math.max(0, zoomNow - moved)
	end
	CameraZoomOut = function(n) zooms[#zooms + 1] = n or 1 zoomNow = zoomNow + (n or 1) end
	MoveViewOutStart = function(share) Move(true, share) end
	MoveViewInStart = function(share) Move(false, share) end
	MoveViewOutStop = function() drive = 0 end
	MoveViewInStop = function() drive = 0 end
	-- luacheck: pop
end

local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
ns.db.shoulderCamNoticed = true
ns.db.cameraModes = true
ns.db.shoulderCamAlways = true
ns.IsMouseOnCamera = function() return false end
ns.GetLastCameraInput = function() return -1000 end

local pass, fail = 0, 0
local function Check(ok, text)
	if ok then pass = pass + 1 else fail = fail + 1 end
	print((ok and "PASS " or "FAIL ") .. text)
end
local TAB = ns.WHEEL_ZOOM_TAB_KEY
local function Apply(on, tab, height)
	ns.db.shoulderCam = on
	ns.db[TAB] = tab
	ns.db.shoulderCamHeight = height or 0
	ns.ApplyShoulderCam()
end
local function Sum(from)
	local t = 0
	for i = from or 1, #zooms do t = t + zooms[i] end
	return t
end
-- Frames of dt till the glide's done (or max): the frames it took (the last one that zoomed).
local function Run(dt, max)
	local _, _, _, slider = ns.SmoothZoomState()
	local fn = slider and slider:GetScript("OnUpdate")
	local last = 0
	for f = 1, max or 400 do
		local before = #zooms
		if fn then fn(slider, dt) end
		World(dt)
		if #zooms > before then last = f end
		if select(3, ns.SmoothZoomState()) == 0 and not ns.WheelDolly() then break end
	end
	return last
end
local function Fiftieths()
	for i = 1, #zooms do
		local n = math.abs(zooms[i]) / 0.02
		if math.abs(n - math.floor(n + 0.5)) > 1e-6 or zooms[i] == 0 then return false, zooms[i] end
	end
	return true
end
local function Notch(name, n)
	for _ = 1, n or 1 do ns.SmoothZoomClick(name) end
end
local function Fresh(at)
	zooms, zoomNow = {}, at or 8
	now = now + 10 -- (a fresh scroll: the last notch long ago)
end

-- Defaults: off, 1 yard, 0.15 s, fast on, 2 yards more.
local D = ns.DEFAULTS
Check(D[TAB] == false and D.wheelZoomStep == 1 and D.wheelZoomGlide == 0.15 and D.wheelZoomFast == true
	and D.wheelZoomFastStep == 2, "defaults: tab off, 1 yd, 0.15 s, fast on, +2 yd")
for _, key in ipairs({ "wheelZoomStep", "wheelZoomGlide", "wheelZoomFast", "wheelZoomFastStep" }) do
	ns.db[key] = D[key]
end

-- The tab off, no Vertical offset: the game's wheel.
Apply(true, false, 0)
local armed, _, _, _, _, wheel = ns.SmoothZoomState()
Check(not armed and not wheel and next(overrides) == nil, "tab off, no offset: the wheel is the game's")

-- On: only the wheel keys go to Cinematic.
Apply(true, true, 0)
armed, _, _, _, _, wheel = ns.SmoothZoomState()
Check(armed == "wheel" and wheel == true and overrides.MOUSEWHEELUP == "CinematicZoomKeyIn"
	and overrides.MOUSEWHEELDOWN == "CinematicZoomKeyOut" and overrides.PAGEUP == nil,
	("tab on: the wheel keys only (%s, %s, PAGEUP %s)"):format(tostring(overrides.MOUSEWHEELUP),
		tostring(overrides.MOUSEWHEELDOWN), tostring(overrides.PAGEUP)))

-- One notch, glided over 0.15 s whatever the frame rate, every ask a fiftieth.
local times = {}
for _, fps in ipairs({ 30, 60, 144 }) do
	Fresh()
	Notch("CameraZoomIn")
	Check(#zooms == 0, fps .. " fps: nothing asked at the notch itself")
	local frames = Run(1 / fps)
	local took = frames / fps
	times[#times + 1] = took
	local ok, odd = Fiftieths()
	Check(math.abs(Sum() + 1) < 1e-6 and ok and took >= 0.15 - 1e-6 and took <= 0.15 + 1 / fps + 1e-6,
		("%d fps: 1 yard in, in %.3f s (%d frames), every ask a fiftieth (odd %s)"):format(fps, took, frames, tostring(odd)))
end
Check(math.abs(times[1] - times[3]) <= 1 / 30 + 1e-6, ("the same time at 30 and 144 fps (%.3f, %.3f)"):format(times[1], times[3]))

-- Each notch's size.
ns.db.wheelZoomStep = 0.5
Fresh()
Notch("CameraZoomOut")
Run(1 / 60)
Check(math.abs(Sum() - 0.5) < 1e-6, ("Each notch 0.5: half a yard out (%.3f)"):format(Sum()))
ns.db.wheelZoomStep = 3
Fresh()
Notch("CameraZoomOut")
Run(1 / 60)
Check(math.abs(Sum() - 3) < 1e-6, ("Each notch 3: 3 yards out (%.3f)"):format(Sum()))
ns.db.wheelZoomStep = 1

-- Scrolling fast: a notch the same way within 0.25 s of the last adds the extra
-- (B89: it was "more than 1.2 yards still to go", which a normal scroll never
-- reached and Glide 0 never showed).
local function Quick(n, gap) -- n notches, gap seconds apart (the clock moves, no frames)
	for i = 1, n do
		if i > 1 then now = now + gap end
		Notch("CameraZoomIn")
	end
end
now = now + 10
Fresh()
Quick(3, 0.1) -- (1, then +1 +2, then +1 +2)
local _, _, left = ns.SmoothZoomState()
Check(math.abs(left + 7) < 1e-6, ("3 notches 0.1 s apart, fast on: 1 + 3 + 3 = 7 yards to go (%.3f)"):format(left))
Run(1 / 60)
Check(math.abs(Sum() + 7) < 1e-6, ("...7 yards in (%.3f)"):format(Sum()))
-- (The player's case: a normal scroll, the glide long done between some notches' frames.)
now = now + 10
Fresh()
Quick(2, 0.2)
_, _, left = ns.SmoothZoomState()
Check(math.abs(left + 4) < 1e-6, ("2 notches 0.2 s apart: 1 + 3 = 4 yards to go (%.3f)"):format(left))
Run(1 / 60)
-- (Glide 0: the extra shows too.)
ns.db.wheelZoomGlide = 0
now = now + 10
Fresh()
Quick(2, 0.1)
Check(math.abs(Sum() + 4) < 1e-6, ("Glide 0, 2 notches 0.1 s apart: 1 + 3 = 4 yards (%.3f)"):format(Sum()))
ns.db.wheelZoomGlide = 0.15
-- (Past the gap: slow, no extra.)
now = now + 10
Fresh()
Quick(3, 0.3)
Run(1 / 60)
Check(math.abs(Sum() + 3) < 1e-6, ("3 notches 0.3 s apart: 3 yards, no extra (%.3f)"):format(Sum()))
-- (The other way, even a moment after: no extra, it turns.)
now = now + 10
Fresh()
Notch("CameraZoomIn")
now = now + 0.05
Notch("CameraZoomOut")
_, _, left = ns.SmoothZoomState()
Check(math.abs(left - 1) < 1e-6, ("in, then out 0.05 s later: 1 yard out, no extra (%.3f)"):format(left))
Run(1 / 60)
ns.db.wheelZoomFast = false
now = now + 10
Fresh()
Quick(3, 0.1)
Run(1 / 60)
Check(math.abs(Sum() + 3) < 1e-6, ("fast off: 3 quick notches, 3 yards (%.3f)"):format(Sum()))
ns.db.wheelZoomFast, ns.db.wheelZoomFastStep = true, 4
now = now + 10
Fresh(14) -- (room to zoom in 11)
Quick(3, 0.1)
Run(1 / 60)
Check(math.abs(Sum() + 11) < 1e-6, ("Extra each notch 4: 1 + 5 + 5 = 11 yards (%.3f)"):format(Sum()))
ns.db.wheelZoomFastStep = 2

-- The lower ends read Off (2026-12-18, the user): Each notch Off = the game's own
-- 1 yard (not a wheel that does nothing), Extra each notch Off = no extra, the
-- tops of the sliders work too.
ns.db.wheelZoomStep = 0
now = now + 10
Fresh()
Notch("CameraZoomOut")
Run(1 / 60)
Check(math.abs(Sum() - 1) < 1e-6, ("Each notch Off (0): the game's own 1 yard out (%.3f)"):format(Sum()))
now = now + 10
Fresh(14)
Quick(3, 0.1)
Run(1 / 60)
Check(math.abs(Sum() + 7) < 1e-6, ("Each notch Off, 3 quick notches: 1 + 3 + 3 = 7 yards in (%.3f)"):format(Sum()))
ns.db.wheelZoomStep = 1
ns.db.wheelZoomFastStep = 0
now = now + 10
Fresh()
Quick(3, 0.1)
Run(1 / 60)
Check(math.abs(Sum() + 3) < 1e-6, ("Extra each notch Off (0): 3 quick notches, 3 yards, no extra (%.3f)"):format(Sum()))
ns.db.wheelZoomFastStep = 2
ns.db.wheelZoomStep = 10
now = now + 10
Fresh(30)
Notch("CameraZoomIn")
Run(1 / 60)
Check(math.abs(Sum() + 10) < 1e-6, ("Each notch at its top, 10: 10 yards in (%.3f)"):format(Sum()))
ns.db.wheelZoomStep, ns.db.wheelZoomFastStep = 10, 10
now = now + 10
Fresh(30)
Quick(2, 0.1)
Run(1 / 60)
Check(math.abs(Sum() + 30) < 1e-6, ("Each notch 10 + Extra 10, 2 quick notches: 10 + 20 = 30 yards in (%.3f)"):format(Sum()))
ns.db.wheelZoomStep, ns.db.wheelZoomFastStep = 1, 2

-- A notch the other way mid-glide: what's left dropped, the new one whole.
Fresh()
Notch("CameraZoomIn")
Run(1 / 60, 3)
local went = Sum()
Notch("CameraZoomOut")
_, _, left = ns.SmoothZoomState()
local from = #zooms + 1
Run(1 / 60)
Check(went < 0 and math.abs(left - 1) < 1e-6 and math.abs(Sum(from) - 1) < 1e-6,
	("in, then out 3 frames later: %.2f in, the rest dropped, then 1 yard out (left %.2f, out %.3f)"):format(went, left, Sum(from)))

-- The caps: never in past 0, never out past 15 x the factor.
Fresh(0.5)
Notch("CameraZoomIn")
Run(1 / 60)
Check(math.abs(Sum() + 0.5) < 1e-6 and zoomNow < 1e-6, ("at 0.5 yd, a notch in: 0.5, to 0 (%.3f)"):format(Sum()))
Fresh(14.6)
Notch("CameraZoomOut")
Run(1 / 60)
Check(math.abs(Sum() - 0.4) < 1e-6, ("at 14.6 yd, factor 1, a notch out: 0.4, to 15 (%.3f)"):format(Sum()))
Fresh(18.4) -- (past the farthest, the factor lowered after: asking out would go IN, rule forever.zoom.out-past-farthest-snaps-in)
Notch("CameraZoomOut")
Run(1 / 60)
Check(#zooms == 0, ("past the farthest (18.4 at factor 1): a notch out asks nothing (%d asks)"):format(#zooms))
cvars.cameraDistanceMaxZoomFactor = "2.6"
Fresh(38.5)
Notch("CameraZoomOut")
Run(1 / 60)
Check(math.abs(Sum() - 0.5) < 1e-6, ("factor 2.6 (39 yd), at 38.5: 0.5 out (%.3f)"):format(Sum()))
cvars.cameraDistanceMaxZoomFactor = "1"

-- Glide 0: the whole notch asked at once (the game's own zoom moves it).
ns.db.wheelZoomGlide = 0
Fresh()
Notch("CameraZoomIn")
_, _, left = ns.SmoothZoomState()
Check(#zooms == 1 and zooms[1] == -1 and left == 0, ("Glide 0: one ask of 1 at the notch (%d, %s)"):format(#zooms, tostring(zooms[1])))
ns.db.wheelZoomGlide = 0.5
Fresh()
Notch("CameraZoomIn")
local frames = Run(1 / 60)
Check(math.abs(Sum() + 1) < 1e-6 and frames >= 30 and frames <= 31, ("Glide 0.5: 1 yard over 30 frames at 60 fps (%d)"):format(frames))
ns.db.wheelZoomGlide = 0.15

-- DynamicCam's zoom on: straight to it, as the game's.
ns.zoomBypass = true
Fresh()
Notch("CameraZoomIn")
Run(1 / 60, 5)
Check(#zooms == 1 and zooms[1] == -1, ("DynamicCam's zoom on: one call of 1, ours aside (%d)"):format(#zooms))
ns.zoomBypass = nil

-- The tab off with Vertical offset on: the offset's own 10 tenths, as before.
Apply(true, false, 1)
armed, _, _, _, _, wheel = ns.SmoothZoomState()
Fresh()
Notch("CameraZoomIn")
Run(1 / 60, 30)
Check(armed == "wheel" and not wheel and #zooms == 10 and math.abs(Sum() + 1) < 1e-6,
	("tab off, offset on: the offset's split, 10 calls (%d, %.3f)"):format(#zooms, Sum()))
-- Tab on with the offset: Wheel Zoom's glide wins.
Apply(true, true, 1)
Fresh()
Notch("CameraZoomIn")
local f2 = Run(1 / 60)
Check(math.abs(Sum() + 1) < 1e-6 and f2 >= 9 and f2 <= 10, ("tab and offset on: Wheel Zoom's 0.15 s glide (%d frames)"):format(f2))
-- A glide left running as the tab goes off: dropped, the offset's split from the next notch.
Notch("CameraZoomIn")
Run(1 / 60, 2)
Apply(true, false, 1)
Fresh()
Notch("CameraZoomIn")
Run(1 / 60, 30)
Check(#zooms == 10 and math.abs(Sum() + 1) < 1e-6, ("tab off mid-glide: the rest dropped, the next notch the offset's (%d, %.3f)")
	:format(#zooms, Sum()))

-- Paused (a flight path, a mount: B123, 2026-12-22): Wheel Zoom stays on, the
-- pause is the offset's. The Shoulder Cam off: the game's.
Apply(true, true, 0)
taxi = true
for _ = 1, 40 do now = now + 0.2 ns.ApplyShoulderCam() end
armed, _, _, _, _, wheel = ns.SmoothZoomState()
Check(wheel == true and armed == "wheel", ("paused (a flight path): Wheel Zoom stays on (%s)"):format(tostring(armed)))
taxi = false
for _ = 1, 40 do now = now + 0.2 ns.ApplyShoulderCam() end
_, _, _, _, _, wheel = ns.SmoothZoomState()
Check(wheel == true, "back from the flight: still on")
Apply(false, true, 0)
armed, _, _, _, _, wheel = ns.SmoothZoomState()
-- (2026-12-22, the user: Wheel Zoom works without the Shoulder Cam; its own tab and the Controls
-- page's switch are what turn it off.)
Check(wheel == true and armed == "wheel", "Shoulder Cam off, its tab on: Wheel Zoom still on")
Apply(false, false, 0)
armed, _, _, _, _, wheel = ns.SmoothZoomState()
Check(not wheel and not armed and next(overrides) == nil, "its tab off: the game's wheel")
ns.db.cameraControls = false
Apply(false, true, 0)
armed, _, _, _, _, wheel = ns.SmoothZoomState()
Check(not wheel and not armed and next(overrides) == nil, "the Controls page off: the game's wheel")
ns.db.cameraControls = nil
Apply(false, false, 0)

-- Camera speed (wheelZoomRate, 2026-12-18, B89): the game's camera rate held
-- around your own scroll only. Default 1 writes nothing.
Check(D.wheelZoomRate == 1, "default Camera speed 1")
local RATE = "cameraDistanceRateMult"
local function Frames(n, dt) -- n frames of the slider's own OnUpdate
	local _, _, _, slider = ns.SmoothZoomState()
	local fn = slider and slider:GetScript("OnUpdate")
	for _ = 1, n do
		if fn then fn(slider, dt) end
		World(dt)
	end
end
Apply(true, true, 0)
ns.db.wheelZoomRate = 1
cvars[RATE], rateWrites = "1", 0
Fresh()
Notch("CameraZoomIn")
Frames(60, 1 / 60)
Check(rateWrites == 0 and cvars[RATE] == "1", ("Camera speed 1: the rate never written (%d writes)"):format(rateWrites))
-- Over 1: taken on the first notch, once while notches keep coming, back 0.5 s after the glide.
ns.db.wheelZoomRate = 3
Fresh()
Quick(3, 0.1)
Check(tonumber(cvars[RATE]) == 3 and rateWrites == 1,
	("Camera speed 3: set on the scroll's first notch, once (%s, %d writes)"):format(cvars[RATE], rateWrites))
Frames(30, 1 / 60) -- (the glide, 0.15 s, then 0.35 s of the 0.5 s hold: still held)
Check(tonumber(cvars[RATE]) == 3, ("...still 3 while the hold runs (%s)"):format(cvars[RATE]))
Frames(30, 1 / 60)
Check(tonumber(cvars[RATE]) == 1 and rateWrites == 2 and next(ns.db.heldSpeeds) == nil,
	("...yours (1) back 0.5 s after the glide, nothing left held (%s, %d writes)"):format(cvars[RATE], rateWrites))
-- A second scroll takes it again.
Fresh()
Notch("CameraZoomIn")
Check(tonumber(cvars[RATE]) == 3, "a second scroll takes it again")
Frames(120, 1 / 60)
Check(tonumber(cvars[RATE]) == 1, "...and puts it back")
-- Glide 0, Camera speed over 1: driven all the same, the hold runs and ends.
ns.db.wheelZoomGlide = 0
Fresh()
Notch("CameraZoomIn")
Check(tonumber(cvars[RATE]) == 3 and #zooms == 0 and ns.WheelDolly() ~= nil,
	("Glide 0, Camera speed 3: set, and a drive, not one ask (%d asks)"):format(#zooms))
Frames(40, 1 / 60)
Check(not ns.WheelDolly() and drive == 0, "Glide 0: the drive over and stopped")
Check(tonumber(cvars[RATE]) == 1, ("Glide 0: back after the hold (%s)"):format(cvars[RATE]))
ns.db.wheelZoomGlide = 0.15
-- Yours is the player's own change during the hold: not written over.
Fresh()
Notch("CameraZoomIn")
cvars[RATE] = "2"
Frames(120, 1 / 60)
Check(tonumber(cvars[RATE]) == 2 and next(ns.db.heldSpeeds) == nil, ("a change of yours during the hold stays (%s)"):format(cvars[RATE]))
cvars[RATE] = "1"
-- The tab off mid-hold: back at once.
Fresh()
Notch("CameraZoomIn")
Frames(5, 1 / 60)
Apply(true, false, 0)
Check(tonumber(cvars[RATE]) == 1 and next(ns.db.heldSpeeds) == nil, ("the tab off mid-hold: yours back at once (%s)"):format(cvars[RATE]))
Apply(true, true, 0)
-- Logout while held (ReleaseAllSpeeds): back, and the next scroll takes it again.
Fresh()
Notch("CameraZoomIn")
ns.ReleaseAllSpeeds("test")
Check(tonumber(cvars[RATE]) == 1, "logout while held: yours back")
Frames(5, 1 / 60)
Fresh()
Notch("CameraZoomIn")
Check(tonumber(cvars[RATE]) == 3, "...and the next scroll takes it again")
Frames(120, 1 / 60)
-- DynamicCam's zoom on: nothing written.
ns.zoomBypass = true
rateWrites = 0
Fresh()
Notch("CameraZoomIn")
Frames(60, 1 / 60)
Check(rateWrites == 0, ("DynamicCam's zoom on, Camera speed 3: nothing written (%d)"):format(rateWrites))
ns.zoomBypass = nil
-- A client without the setting: nothing held, no error.
local keepRate = cvars[RATE]
cvars[RATE] = nil
local noCVar = GetCVar
GetCVar = function(name) if name == RATE then return nil end return noCVar(name) end -- luacheck: ignore 121 122
rateWrites = 0
Fresh()
Notch("CameraZoomIn")
Frames(60, 1 / 60)
Check(rateWrites == 0 and next(ns.db.heldSpeeds) == nil, "no such setting on the client: nothing written, nothing held")
GetCVar = noCVar -- luacheck: ignore 121 122
cvars[RATE] = keepRate
-- A saved value far past the game's useful range is held to 12.
ns.db.wheelZoomRate = 40
Fresh()
Notch("CameraZoomIn")
Check(tonumber(cvars[RATE]) == 12, ("Camera speed 40 saved: held to 12 (%s)"):format(cvars[RATE]))
Frames(120, 1 / 60)
Check(tonumber(cvars[RATE]) == 1, "...and yours back")
ns.db.wheelZoomRate = 1

-- Camera speed reaches farther on quick notches (2026-12-20, a player: 5 looked
-- like 1): a share of the distance headed for, never on the first notch.
local function Flick(rate, from, n, gap, name)
	ns.db.wheelZoomRate = rate
	now = now + 10
	Fresh(from)
	for i = 1, n do
		if i > 1 then now = now + gap end
		Notch(name)
	end
	local _, _, toGo = ns.SmoothZoomState()
	if ns.WheelDolly() then toGo = ns.WheelDolly() - zoomNow end
	Frames(120, 1 / 60)
	return math.abs(toGo)
end
local one, five = Flick(1, 3, 1, 0.06, "CameraZoomOut"), Flick(5, 3, 1, 0.06, "CameraZoomOut")
Check(math.abs(one - 1) < 1e-6 and math.abs(five - 1) < 1e-6, ("a single scroll: 1 yard at speed 1 and 5 (%.2f, %.2f)"):format(one, five))
one, five = Flick(1, 3, 3, 0.06, "CameraZoomOut"), Flick(5, 3, 3, 0.06, "CameraZoomOut")
Check(math.abs(one - 7) < 1e-6 and math.abs(five - 12) < 1e-6,
	("3 quick notches out from 3 yd: speed 1 goes 7, speed 5 to the far end (%.2f, %.2f)"):format(one, five))
local two, three = Flick(2, 3, 2, 0.06, "CameraZoomOut"), Flick(3, 3, 2, 0.06, "CameraZoomOut")
Check(math.abs(two - 4.4) < 1e-6 and math.abs(three - 4.8) < 1e-6,
	("2 quick notches from 3 yd: speed 2 goes 4.4, speed 3 4.8 (%.2f, %.2f)"):format(two, three))
local slow = Flick(5, 3, 3, 0.3, "CameraZoomOut")
Check(math.abs(slow - 3) < 1e-6, ("speed 5, 3 notches 0.3 s apart: 1 yard each, no reach (%.2f)"):format(slow))
local back = Flick(5, 15, 3, 0.06, "CameraZoomIn")
Check(back > 13 and back <= 15, ("3 quick notches in from 15 yd at speed 5: nearly all the way (%.2f)"):format(back))

-- The dolly (Camera speed over 1, Glide on; runs qe12c, qa4dd): woken at speed
-- 0 on the notch's own frame, driven fast then slower, stopped on the goal.
Apply(true, true, 0)
ns.db.wheelZoomRate, ns.db.wheelZoomGlide = 5, 0.15
local function Start(at, name)
	now = now + 10
	Fresh(at)
	moves = {}
	Notch(name or "CameraZoomOut")
end
ns.db.wheelZoomStep = 8
Start(5)
Check(#moves == 1 and moves[1][2] == 0 and #zooms == 0, "dolly: the notch only wakes it (one start at 0, no zoom asked)")
Frames(1, 1 / 90)
Check(#moves == 1, "...the notch's own frame drives nothing")
Frames(1, 1 / 90)
local firstShare = moves[#moves][2]
Frames(1, 1 / 90)
Check(firstShare > 0 and moves[#moves][2] < firstShare, ("...then fast and easing off (%.2f, %.2f)"):format(firstShare, moves[#moves][2]))
Frames(40, 1 / 90)
Check(not ns.WheelDolly() and drive == 0 and math.abs(zoomNow - 13) < 0.03,
	("...stopped, on the goal, nothing left moving (%.3f, speed %.1f)"):format(zoomNow, drive))
for _, fps in ipairs({ 30, 60, 144 }) do
	Start(13, "CameraZoomIn")
	Frames(math.ceil(fps * 0.3), 1 / fps)
	Check(not ns.WheelDolly() and math.abs(zoomNow - 5) < 0.03, ("dolly in at %d fps: lands on 5 (%.3f)"):format(fps, zoomNow))
end
ns.db.wheelZoomStep = 4
Start(3)
Frames(3, 1 / 90)
now = now + 0.05
Notch("CameraZoomOut")
local further = ns.WheelDolly()
Frames(40, 1 / 90)
Check(further and further > 7 and math.abs(zoomNow - further) < 0.03,
	("a second notch mid-drive: it goes on to the farther goal (%.2f, %.2f)"):format(further or -1, zoomNow))
Start(3)
Frames(5, 1 / 90)
local at = zoomNow
now = now + 0.05
Notch("CameraZoomIn")
Check(math.abs((ns.WheelDolly() or -9) - math.max(0, at - 4)) < 0.03 and drive == 0,
	("a notch the other way mid-drive: stopped, turned from where the camera is (%.2f from %.2f)"):format(ns.WheelDolly() or -9, at))
Frames(40, 1 / 90)
Check(not ns.WheelDolly() and drive == 0, "...and it ends stopped")
lost = true
Start(5)
Frames(4, 1 / 90)
lost = false
Check(not ns.WheelDolly() and drive == 0 and math.abs(zoomNow - 9) < 0.03,
	("not followed (the zoom reads the farthest): stopped at once, the game's zoom asked to the goal (%.2f)"):format(zoomNow))
Start(5)
Frames(4, 1 / 90)
Apply(true, false, 0)
Check(not ns.WheelDolly() and drive == 0, "the tab off mid-drive: stopped")
Apply(true, true, 0)
Start(0)
Check(not ns.WheelDolly() and #moves == 0, "out of first person: the game's own zoom, no drive")
Run(1 / 60)
ns.db.wheelZoomStep = 8
Start(4, "CameraZoomIn")
Frames(3, 1 / 90)
drive = 0 -- (the camera hanging short of the goal as the drive ends)
MoveViewInStart = function() end -- luacheck: ignore 121 122
Frames(13, 1 / 90)
short = true
Frames(30, 1 / 90)
Check(not ns.WheelDolly() and zoomNow < 1e-6, ("into first person, the stop's ask short: asked again, there (%.2f)"):format(zoomNow))
MoveViewInStart = function(share) Move(false, share) end -- luacheck: ignore 121 122
Start(5, "CameraZoomIn")
ns.db.wheelZoomStep = 4.5
now = now + 10
Fresh(5)
Notch("CameraZoomIn")
Check(ns.WheelDolly() == 0, ("a goal under a yard heading in is first person (%s)"):format(tostring(ns.WheelDolly())))
Frames(60, 1 / 90)
ns.db.wheelZoomStep, ns.db.wheelZoomRate = 1, 1

-- Action (2026-12-21): a scroll goes to the next stop; the same way waits.
Check(D.wheelZoomAction == false and D.wheelZoomPause == 1 and D.wheelZoomActionSpeed == 4
	and D.wheelZoomBehind == 5 and D.wheelZoomMedium == 12 and D.wheelZoomFar == 22 and D.wheelZoomSkipFirst == false
	and D.wheelZoomSkipMax == false, "defaults: Smooth picked, 1 s, speed 4, stops 5 / 12 / 22, all on")
for _, key in ipairs({ "wheelZoomPause", "wheelZoomActionSpeed", "wheelZoomBehind", "wheelZoomMedium", "wheelZoomFar",
	"wheelZoomSkipFirst", "wheelZoomSkipBehind", "wheelZoomSkipMedium", "wheelZoomSkipFar", "wheelZoomSkipMax" }) do
	ns.db[key] = D[key]
end
ns.db.wheelZoomAction = true
cvars.cameraDistanceMaxZoomFactor = "2.6" -- (39 yards, so Far's 22 is short of the farthest)
local function Land() Frames(120, 1 / 90) return zoomNow end
local function At(yards) return math.abs(zoomNow - yards) < 0.06 end
Fresh(12)
Notch("CameraZoomOut")
Land()
Check(At(22), ("Medium, a scroll out: Far (%.2f)"):format(zoomNow))
-- A wild flick moves one stop; the same way waits out the pause.
Fresh(5)
Notch("CameraZoomOut", 8)
Land()
Check(At(12), ("eight notches from Behind: one stop (%.2f)"):format(zoomNow))
now = now + 0.6
Notch("CameraZoomOut")
Land()
Check(At(12), ("0.6 s later: still held (%.2f)"):format(zoomNow))
now = now + 1.1
Notch("CameraZoomOut")
Land()
Check(At(22), ("1 s after the last: the next one (%.2f)"):format(zoomNow))
-- The other way at once, and mid-move back to the stop it left.
Notch("CameraZoomIn")
Land()
Check(At(12), ("the other way at once (%.2f)"):format(zoomNow))
Fresh(12)
Notch("CameraZoomOut")
Frames(4, 1 / 90)
Notch("CameraZoomIn")
Land()
Check(At(12), ("turned back mid-move: the stop it left (%.2f)"):format(zoomNow))
-- A stop off is passed over; the ends stay put.
ns.db.wheelZoomSkipMedium = true
Fresh(5)
Notch("CameraZoomOut")
Land()
Check(At(22), ("Medium off: Behind to Far (%.2f)"):format(zoomNow))
ns.db.wheelZoomSkipMedium = false
Fresh(5)
Notch("CameraZoomIn")
Land()
Check(At(0), ("Behind, in: first person (%.2f)"):format(zoomNow))
now = now + 10
zooms = {}
Notch("CameraZoomIn")
Check(not ns.WheelDolly() and #zooms == 0, "first person, in: nothing")
now = now + 10
Notch("CameraZoomOut")
Land()
Check(At(5), ("first person, out: Behind, by the game's own zoom (%.2f)"):format(zoomNow))
-- The pause runs from the notch that moved, not from later ones (the user,
-- 2026-12-21): notches 0.2 s apart, 0.3 s pause: moves at 0 and 0.4 s only.
ns.db.wheelZoomPause = 0.3
Fresh(5)
for _ = 1, 3 do
	Notch("CameraZoomOut")
	now = now + 0.2
	Land() -- (the camera has arrived by the next notch, as it does in game)
end
Check(At(22), ("3 notches 0.2 s apart, 0.3 s pause: two stops, not one or three (%.2f)"):format(zoomNow))
now = now + 0.35
Notch("CameraZoomOut")
Land()
Check(zoomNow > 22.5, ("0.35 s after the stop's move: on to the farthest (%.2f)"):format(zoomNow))
ns.db.wheelZoomPause = 0
Fresh(5)
Notch("CameraZoomOut")
Land()
Notch("CameraZoomOut")
Land()
Check(At(22), ("no pause: each notch a stop (%.2f)"):format(zoomNow))
ns.db.wheelZoomPause, ns.db.wheelZoomAction = 1, false
-- The page's dot, dragged: asks are for the change since the last one.
zooms, zoomNow = {}, 8
local sent = ns.WheelZoomShow(10)
ns.WheelZoomShow(14, sent)
Check(math.abs(Sum() - 6) < 1e-6, ("a dragged dot: 8 to 10 to 14, 6 yards asked (%.2f)"):format(Sum()))

print(("%d passed, %d failed"):format(pass, fail))
print(fail == 0 and "ALL PASS" or (fail .. " FAILED"))
if fail > 0 then os.exit(1) end
