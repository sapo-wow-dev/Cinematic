-- Height on screen (shoulderCamHeight, Camera/ShoulderCam.lua): the game's
-- tilt written as the Shoulder Cam applies, and your own two values given
-- back at 0% and with the Shoulder Cam off. On a stand-in CVar store.
--   python -I Tools/offline/run.py Tools/offline/shoulderheight.lua [forever|retail] < /dev/null
-- (The in-game side: /cine debug shoulder height, and heightsweep for where
-- the tilt puts you, rule forever.dynamicpitch.pad-curve.)

local client = arg and arg[1] or "forever"
local cvars = {}
local taxi = false
-- (The wheel: the zoom keys and what Cinematic binds over them; every zoom
-- call's amount, out +, in -.)
local KEYS = { CAMERAZOOMIN = { "MOUSEWHEELUP", "PAGEUP" }, CAMERAZOOMOUT = { "SHIFT-MOUSEWHEELDOWN" } }
local overrides, zooms = {}, {}
-- (A clock moved by Settle: the tilt eases in and out with the offset since
-- 2026-12-09, over the offset's blend.)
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
	-- (The stand-in's answers said mounted, on a taxi...: paused. As
	-- shoulderdrivematrix.lua has them: standing outdoors, nothing targeted.)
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
	CameraZoomIn = function(n) zooms[#zooms + 1] = -(n or 1) end
	CameraZoomOut = function(n) zooms[#zooms + 1] = n or 1 end
	-- luacheck: pop
end

local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
ns.db.shoulderCamNoticed = true
ns.db.cameraModes = true -- (Cameras > General's Enable Cameras: a fresh install's is off)
ns.db.shoulderCamAlways = true -- (no Show in rule to pause it on the stand-in)
-- (You're not moving the camera: the stand-in's mouse reads as on it, and
-- the way back in waits for you then. As shoulderdrivematrix.lua has it.)
ns.IsMouseOnCamera = function() return false end
ns.GetLastCameraInput = function() return -1000 end

local P, PAD = "test_cameraDynamicPitch", "test_cameraDynamicPitchBaseFovPad"
local YOURS_P, YOURS_PAD = "0", "0.4"
local pass, fail = 0, 0
local function Check(ok, text)
	if ok then pass = pass + 1 else fail = fail + 1 end
	print((ok and "PASS " or "FAIL ") .. text)
end
local function Tilt() return tonumber(cvars[P]), tonumber(cvars[PAD]) end
local function Apply(on, height)
	ns.db.shoulderCam = on
	ns.db.shoulderCamHeight = height
	ns.ApplyShoulderCam()
end
-- Applied every 0.2 s (the driver's POLL) for seconds: the ease run out.
-- Gives each pad written, in order.
local function Settle(seconds)
	local pads = {}
	for _ = 1, math.floor((seconds or 4) / 0.2) do
		now = now + 0.2
		ns.ApplyShoulderCam()
		pads[#pads + 1] = cvars[PAD]
	end
	return pads
end

cvars[P], cvars[PAD] = YOURS_P, YOURS_PAD
Apply(true, 0)
local p, pad = Tilt()
Check(p == 0 and pad == 0.4, ("at 0%%: the tilt untouched (%s, %s)"):format(tostring(p), tostring(pad)))
Check((ns.db.shoulderCamYours or {})[P] == nil, "at 0%: nothing of yours kept for the tilt")
Check(ns.DEFAULTS.shoulderCamHeight == 0.25, "the default is 25% (since 2026-12-10)")

-- (Turned on fresh, the offset eases in, and the tilt with it: from the pad
-- that sits you where the tilt off would (0.62 at 8 yards), to its own.)
Apply(true, 1)
p, pad = Tilt()
Check(p == 1 and math.abs(pad - ns.ShoulderTilt.OffPad(8)) < 0.006, ("fresh on at 8 yards: the tilt on at the off pad, "
	.. "nothing moved (%s, %s, off pad %.3f)"):format(tostring(p), tostring(pad), ns.ShoulderTilt.OffPad(8)))
local pads = Settle(3)
local down = true
for i = 2, #pads do if tonumber(pads[i]) > tonumber(pads[i - 1]) + 1e-9 then down = false end end
Check(down and tonumber(pads[#pads]) == 0.2 and #pads > 3, ("easing in: the pad only goes down, to 0.20 (%s)")
	:format(table.concat(pads, " ")))
for _, case in ipairs({ { 1, 0.2 }, { 0.5, 0.3 }, { 0.05, 0.39 }, { 2, 0.2 } }) do
	Apply(true, case[1])
	p, pad = Tilt()
	Check(p == 1 and pad == case[2], ("%d%%: tilt %s pad %s (want 1, %.2f)"):format(case[1] * 100, tostring(p),
		tostring(pad), case[2]))
end
local yours = ns.db.shoulderCamYours or {}
Check(yours[P] == YOURS_P and yours[PAD] == YOURS_PAD, ("yours kept while it's on (%s, %s)"):format(tostring(yours[P]),
	tostring(yours[PAD])))

Apply(true, 0)
p, pad = Tilt()
Check(p == 0 and pad == 0.4, ("back to 0%%: yours again (%s, %s)"):format(tostring(p), tostring(pad)))

Apply(true, 1)
Apply(false, 1)
p, pad = Tilt()
Check(p == 0 and pad == 0.4, ("Shoulder Cam off at 100%%: yours again (%s, %s)"):format(tostring(p), tostring(pad)))

-- (Paused, here on a flight path (Flight camera unticked, its default): the
-- tilt eases out with the offset, the pad up to the off pad, then yours back;
-- the checkup of a606a8f4 had it given back at once, a 0.2 s jump. And the
-- tilt eases in again when it's back.)
Apply(true, 1)
Settle(3)
taxi = true
Apply(true, 1)
local why = ns.ShoulderPauseReason()
p, pad = Tilt()
Check(why ~= nil and p == 1, ("paused (%s): the tilt still on as it starts easing out (%s, %s)"):format(tostring(why),
	tostring(p), tostring(pad)))
pads = Settle(7) -- (a flight path's own time out: shoulderCamTimeFlight, 5 s)
local up, last = true, nil
for i = 2, #pads do
	local a, b = tonumber(pads[i - 1]), tonumber(pads[i])
	if b < a - 1e-9 and b ~= 0.4 then up = false end
	if b ~= 0.4 then last = b end
end
-- (Within a hundredth, the pad's step: the last write before k reaches 0.)
Check(up and last and math.abs(last - ns.ShoulderTilt.OffPad(8)) < 0.011, ("easing out: the pad only goes up, to the off "
	.. "pad %.2f before it's given back (%s)"):format(ns.ShoulderTilt.OffPad(8), table.concat(pads, " ")))
p, pad = Tilt()
Check(p == 0 and pad == 0.4, ("paused, all the way out: yours again (%s, %s)"):format(tostring(p), tostring(pad)))
taxi = false
Apply(true, 1)
p, pad = Tilt()
Check(p == 1 and math.abs(pad - ns.ShoulderTilt.OffPad(8)) < 0.006, ("back from the pause: the tilt on at the off pad "
	.. "(%s, %s)"):format(tostring(p), tostring(pad)))
Settle(7)
p, pad = Tilt()
Check(p == 1 and pad == 0.2, ("back from the pause, eased in: 0.20 again (%s, %s)"):format(tostring(p), tostring(pad)))
-- (The off pad by zoom: the rule's three heights, straight between, held past.)
local off = ns.ShoulderTilt.OffPad
Check(math.abs(off(4) - 0.298) < 1e-9 and math.abs(off(8) - 0.616) < 1e-9 and math.abs(off(15) - 0.787) < 1e-9
	and off(2) == off(4) and off(30) == off(15) and math.abs(off(6) - 0.457) < 1e-9,
	("off pads: 4 yd %.3f, 6 %.3f, 8 %.3f, 15 %.3f, 2 %.3f, 30 %.3f"):format(off(4), off(6), off(8), off(15), off(2), off(30)))
Check(ns.ShoulderTilt.Pad(0.5, 1, 8) == ns.ShoulderTilt.Pad(0.5, 1, 8) and rawequal(ns.ShoulderTilt.Pad(0.5, 1, 8), "0.30"),
	"the pad's words kept, one string per hundredth")

-- (Paused by one of our cameras (the quest camera playing, its Cameras tick
-- off by default): the tilt given back at once, as before 20c59257, while the
-- offset still eases out; the checkup of 20c59257. Back in eased as any.)
Check(ns.db.shoulderCamAllowQuest == nil or ns.db.shoulderCamAllowQuest == false, "the quest camera pauses it (its tick off)")
local offsetBefore = cvars.test_cameraOverShoulder
ns.activeCam = "quest"
Apply(true, 1)
why = ns.ShoulderPauseReason()
p, pad = Tilt()
Check(why == "quest" and p == 0 and pad == 0.4, ("paused by our quest camera (%s): yours at once (%s, %s)")
	:format(tostring(why), tostring(p), tostring(pad)))
Check(cvars.test_cameraOverShoulder == offsetBefore and tonumber(offsetBefore) ~= 0,
	("the offset still eases out, not dropped (%s -> %s)"):format(tostring(offsetBefore),
	tostring(cvars.test_cameraOverShoulder)))
pads = Settle(4)
local stayed = true
for _, each in ipairs(pads) do if each ~= YOURS_PAD then stayed = false end end
Check(stayed and cvars[P] == YOURS_P, ("the tilt stays yours through the camera's pause (%s)"):format(table.concat(pads, " ")))
ns.activeCam = nil
Apply(true, 1)
p, pad = Tilt()
Check(p == 1 and math.abs(pad - ns.ShoulderTilt.OffPad(8)) < 0.006, ("the camera done: the tilt on at the off pad "
	.. "(%s, %s)"):format(tostring(p), tostring(pad)))
Settle(7)
p, pad = Tilt()
Check(p == 1 and pad == 0.2, ("the camera done, eased in: 0.20 again (%s, %s)"):format(tostring(p), tostring(pad)))
Check(ns.ShoulderTilt.OurCamera("show in") == false and ns.ShoulderTilt.OurCamera("flight") == false,
	"a pause that isn't our camera (Show in, a flight path) isn't taken for one")
-- (A short camera of ours: over with the offset still most of the way in
-- (run q878e: 84%). The tilt eases in from the off pad over what's left,
-- not back at pad 0.23 in one write.)
ns.activeCam = "quest"
Apply(true, 1)
Settle(0.4)
local shareThen = ns.ShoulderBlendShare()
ns.activeCam = nil
Apply(true, 1)
p, pad = Tilt()
Check(shareThen > 0.5 and shareThen < 1 and p == 1 and math.abs(pad - ns.ShoulderTilt.OffPad(8)) < 0.006,
	("a short camera done (the offset %.2f in): the tilt on at the off pad (%s, %s)"):format(shareThen, tostring(p),
	tostring(pad)))
pads = Settle(4)
down = true
for i = 2, #pads do if tonumber(pads[i]) > tonumber(pads[i - 1]) + 1e-9 then down = false end end
Check(down and pads[#pads] == "0.20" and tonumber(pads[1]) > 0.25, ("then eased down to 0.20 (%s)"):format(table.concat(pads, " ")))

-- (A player who had the tilt on themselves: theirs back, not the game's default.)
Apply(false, 0)
cvars[P], cvars[PAD] = "1", "0.25"
Apply(true, 1)
Apply(true, 0)
p, pad = Tilt()
Check(p == 1 and pad == 0.25, ("your own tilt (1, 0.25) back at 0%% (%s, %s)"):format(tostring(p), tostring(pad)))


-- The wheel (Core.lua's zoom keys): Height on screen on, only the keys that
-- are a mouse wheel go to Cinematic's buttons; a notch comes out as 10 zooms
-- of 0.1, the first at once, the rest a frame each; off, the game's keys.
local function Frames(n)
	local _, _, _, slider = ns.SmoothZoomState()
	local fn = slider and slider:GetScript("OnUpdate")
	for _ = 1, n do if fn then fn(slider, 0.016) end end
end
local function Sum(from)
	local t = 0
	for i = from or 1, #zooms do t = t + zooms[i] end
	return t
end
taxi = false
Apply(true, 0)
local armed = ns.SmoothZoomState()
Check(not armed and next(overrides) == nil, ("0%%: the wheel is the game's (keys %s)"):format(tostring(armed)))
Apply(true, 1)
armed = ns.SmoothZoomState()
Check(armed == "wheel" and overrides.MOUSEWHEELUP == "CinematicZoomKeyIn" and overrides["SHIFT-MOUSEWHEELDOWN"] == "CinematicZoomKeyOut"
	and overrides.PAGEUP == nil, ("100%%: the wheel keys only go to Cinematic (MOUSEWHEELUP %s, SHIFT-MOUSEWHEELDOWN %s, PAGEUP %s)")
	:format(tostring(overrides.MOUSEWHEELUP), tostring(overrides["SHIFT-MOUSEWHEELDOWN"]), tostring(overrides.PAGEUP)))
zooms = {}
ns.SmoothZoomClick("CameraZoomIn")
Check(#zooms == 0, ("a notch in: nothing at once, the slide's frame does it (%d call(s); one at once made that frame's step double, run q28fa)")
	:format(#zooms))
Frames(20)
Check(#zooms == 10 and math.abs(Sum() + 1) < 1e-9, ("then a frame each: 10 calls, 1 yard in all (%d, %.3f)"):format(#zooms, Sum()))
zooms = {}
ns.SmoothZoomClick("CameraZoomIn")
ns.SmoothZoomClick("CameraZoomIn")
Frames(30)
Check(#zooms == 20 and math.abs(Sum() + 2) < 1e-9, ("two notches at once: 20 calls, 2 yards (%d, %.3f)"):format(#zooms, Sum()))
-- (Quick notches, one every 3 frames, as a fast scroll: each frame one
-- 0.1, never two; the jitter, 2026-12-09, was a 0.2 on each notch's frame.)
zooms = {}
local most = 0
for f = 1, 40 do
	if f % 3 == 1 and f < 12 then ns.SmoothZoomClick("CameraZoomIn") end
	local before = #zooms
	Frames(1)
	most = math.max(most, #zooms - before)
end
Check(most == 1 and #zooms == 40 and math.abs(Sum() + 4) < 1e-9, ("4 quick notches: one 0.1 a frame, never two (most in a frame %d, %d calls, %.2f yards)")
	:format(most, #zooms, Sum()))
zooms = {}
ns.SmoothZoomClick("CameraZoomIn")
Frames(4)
ns.SmoothZoomClick("CameraZoomOut")
Frames(20)
local _, _, left = ns.SmoothZoomState()
Check(left == 0 and math.abs(Sum()) < 1e-9, ("in, then out mid-slide: added up as the game does, back where it began (%.3f)")
	:format(Sum()))
zooms = {}
for _, name in ipairs({ "CameraZoomIn", "CameraZoomIn", "CameraZoomIn", "CameraZoomOut" }) do
	ns.SmoothZoomClick(name)
	Frames(2)
end
Frames(40)
Check(math.abs(Sum() + 2) < 1e-9, ("in, in, in, out quickly: 2 yards in, as the game's (%.3f)"):format(Sum()))
-- (A hooksecurefunc's wrapper on the zoom, as the game makes one: still
-- split. Run q7c4e: the old check, "_G is the game's", was never true in game,
-- where our own hooks swap the global, and nothing slid.)
local game = CameraZoomIn
rawset(_G, "CameraZoomIn", function(n) return game(n) end)
zooms = {}
ns.SmoothZoomClick("CameraZoomIn")
Frames(20)
Check(#zooms == 10, ("the zoom wrapped by a hook: still split (%d calls)"):format(#zooms))
-- (DynamicCam's zoom on, ns.zoomBypass: straight to it, unsplit.)
ns.zoomBypass = true
zooms = {}
ns.SmoothZoomClick("CameraZoomIn")
Frames(5)
Check(#zooms == 1 and zooms[1] == -1, ("DynamicCam's zoom on: one call, unsplit (%d, %s)"):format(#zooms, tostring(zooms[1])))
ns.zoomBypass = nil
rawset(_G, "CameraZoomIn", game)
Apply(true, 0)
armed = ns.SmoothZoomState()
Check(not armed and next(overrides) == nil, "back to 0%: the wheel the game's again")
Apply(true, 1)
Settle(3)
taxi = true
Apply(true, 1)
armed = ns.SmoothZoomState()
Check(armed == "wheel", "pausing (a flight path), the tilt easing out: the wheel still slides")
Settle(7)
armed = ns.SmoothZoomState()
Check(not armed, "paused (a flight path), all the way out: the wheel the game's")
taxi = false
Apply(true, 1)
Apply(false, 1)
armed = ns.SmoothZoomState()
Check(not armed and next(overrides) == nil, "Shoulder Cam off: the wheel the game's")

-- The welcome window's demo (2026-12-10, the user: it shows the new default):
-- with the Shoulder Cam on, yours (0 here: no tilt); with it off, the
-- default's 25% whatever yours is. (Yours back to the game's first: the
-- wheel's checks above leave the stand-in's tilt on as yours.)
Settle(7)
cvars[P], cvars[PAD] = YOURS_P, YOURS_PAD
Apply(true, 0)
Settle(4)
Check(ns.ShoulderCamDemo(), "demo with the Shoulder Cam on: starts")
Settle(3)
p = Tilt()
Check(p == 0, ("demo with it on, yours 0%%: no tilt, yours kept (%s)"):format(tostring(p)))
ns.StopShoulderCamDemo()
Check(not ns.ShoulderCamDemoRunning(), "...stopped")
Apply(false, 0)
Settle(7)
p, pad = Tilt()
Check(p == 0 and pad == 0.4, ("Shoulder Cam off, all the way out: the tilt yours (%s, %s)"):format(tostring(p), tostring(pad)))
Check(ns.ShoulderCamDemo(), "demo with the Shoulder Cam off: starts")
Settle(3)
p, pad = Tilt()
local want = ns.ShoulderTilt.Pad and ns.ShoulderTilt.Pad(0.25, 1, zoomNow)
Check(p == 1 and pad and pad < 0.4 and (not want or math.abs(pad - tonumber(want)) < 0.006),
	("demo with it off, yours 0%%: the tilt at the default's 25%% (%s, pad %s, 25%%'s %s)"):format(tostring(p),
	tostring(pad), tostring(want)))
Check(ns.db.shoulderCamHeight == 0, "...yours untouched (" .. tostring(ns.db.shoulderCamHeight) .. ")")

print(("%s: %d pass, %d fail"):format(fail == 0 and "ALL PASS" or "FAIL", pass, fail))
if fail > 0 then os.exit(1) end
