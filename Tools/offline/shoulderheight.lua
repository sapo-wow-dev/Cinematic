-- Height on screen (shoulderCamHeight, Camera/ShoulderCam.lua): the game's
-- tilt written as the Shoulder Cam applies, and your own two values given
-- back at 0% and with the Shoulder Cam off. On a stand-in CVar store.
--   python -I Tools/offline/run.py Tools/offline/shoulderheight.lua [forever|retail] < /dev/null
-- (The in-game side: /cine debug shoulder height, and heightsweep for where
-- the tilt puts you, rule forever.dynamicpitch.pad-curve.)

local client = arg and arg[1] or "forever"
local cvars = {}
local taxi, dead = false, false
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
	UnitIsDead = function() return dead end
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
-- Gives each pad written, in order, and the tilt (on/off) at each.
local function Settle(seconds)
	local pads, tilts = {}, {}
	for _ = 1, math.floor((seconds or 4) / 0.2) do
		now = now + 0.2
		ns.ApplyShoulderCam()
		pads[#pads + 1], tilts[#tilts + 1] = cvars[PAD], cvars[P]
	end
	return pads, tilts
end
-- (Paused all the way out, the pad's kept at the off pad for the zoom, not
-- given back, so the way back eases from there: the Shoulder Cam sim's dip
-- from yours, 2026-12-10.)
local function OffPadNow() return tonumber(ns.ShoulderTilt.Pad(1, 0, zoomNow)) end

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

-- Higher than the game does (Vertical offset under 0, 2026-12-18, a player's
-- wish; rule forever.dynamicpitch.pad-high-cap, runs qf193 and qaaea): the pad
-- from the zoom's tilt-off pad up to 0.85 at -100%, never above (the game
-- takes 0 to 1 and 0.9 up reads as 0.85). Positive values above are the old
-- ones, unchanged.
Apply(false, 0)
Settle(7)
cvars[P], cvars[PAD] = YOURS_P, YOURS_PAD
zoomNow = 8
Apply(true, -1)
Settle(4)
p, pad = Tilt()
Check(p == 1 and pad == 0.85, ("-100%%: the tilt on at pad 0.85 (%s, %s)"):format(tostring(p), tostring(pad)))
-- (Turned off, the pad eases back down to the off pad, then yours are given back.)
Apply(false, -1)
pads = Settle(7)
local downOut = true
for i = 2, #pads do if tonumber(pads[i]) > tonumber(pads[i - 1]) + 1e-9 then downOut = false end end
p, pad = Tilt()
Check(downOut and p == 0 and pad == 0.4, ("Shoulder Cam off at -100%%: the pad only goes down, then yours again (%s, %s)")
	:format(tostring(p), tostring(pad)))
local HT, heightWas = ns.ShoulderTilt, UIParent.GetHeight
local function Close(x, y) return math.abs(x - y) < 1e-6 end
local off8 = ns.ShoulderTilt.OffPad(8)
cvars[P], cvars[PAD] = YOURS_P, YOURS_PAD
Apply(true, -1)
Settle(4)
for _, case in ipairs({ { -1, 0.85 }, { -2, 0.85 }, { -0.5, off8 + (0.85 - off8) * 0.5 }, { -0.05, off8 + (0.85 - off8) * 0.05 } }) do
	Apply(true, case[1])
	p, pad = Tilt()
	Check(p == 1 and math.abs(pad - case[2]) < 0.0006, ("%d%%: tilt %s pad %s (want 1, %.3f)"):format(case[1] * 100,
		tostring(p), tostring(pad), case[2]))
end
Apply(true, 0)
p, pad = Tilt()
Check(p == 0 and pad == 0.4, ("back to 0%%: yours again (%s, %s)"):format(tostring(p), tostring(pad)))
-- (The pad is always one the game takes and never above the cap, whatever the height or zoom.)
local inRange = true
for height = -3, 3, 0.25 do
	for zoom = 1, 40 do
		local value = tonumber(ns.ShoulderTilt.Pad(height, 1, zoom))
		if not (value and value >= 0.2 - 1e-9 and value <= 0.85 + 1e-9) then inRange = false end
	end
end
Check(inRange, "the pad written is always 0.2 to 0.85, whatever the height and zoom")
Check(Close(HT.Drop(-1, 8), -(0.85 - off8) * 75) and Close(HT.Drop(-2, 8), HT.Drop(-1, 8)) and HT.Drop(-1, 8) < -15
	and HT.Drop(-0.5, 8) > HT.Drop(-1, 8) and Close(HT.Drop(0, 8), 12.5) and Close(HT.Drop(1, 8), 25.6),
	("the drop under 0 is a lift (-100%% at 8 yd %.2f), the positive side unchanged"):format(HT.Drop(-1, 8)))
rawset(UIParent, "GetHeight", function() return 768 end)
Apply(true, -1)
Settle(4)
Check(HT.k == 1 and HT.height == -1 and HT.Lift(8) > 0 and Close(HT.Lift(8), -HT.Drop(-1, 8) / 100 * 384),
	("-100%%: the frames that follow you lift up with you, %.1f units (k %s, height %s)"):format(HT.Lift(8), tostring(HT.k),
	tostring(HT.height)))
Apply(true, 0)
Check(HT.Lift(8) == 0, "0%: no lift")
rawset(UIParent, "GetHeight", heightWas)
Apply(true, 0)
Settle(2)
if ns.ShoulderFormOffsetSet then
	ns.ShoulderFormOffsetSet("onfoot", "height", -0.5)
	Check(ns.db.shoulderCamForms and ns.db.shoulderCamForms.onfoot and ns.db.shoulderCamForms.onfoot.height == -0.5,
		"a form's own Vertical takes -50%")
	ns.ShoulderFormOffsetSet("onfoot", "height", -3)
	Check(ns.db.shoulderCamForms.onfoot.height == -1, "...and -300% is kept at -100%")
	ns.ShoulderFormOffsetSet("onfoot", "height", nil)
else
	Check(false, "ns.ShoulderFormOffsetSet is there (ShoulderCalibrate.lua loaded)")
end
Apply(false, 0)
Settle(7)
cvars[P], cvars[PAD] = YOURS_P, YOURS_PAD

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
local tilts
pads, tilts = Settle(7) -- (a flight path's own time out: shoulderCamTimeFlight, 5 s)
local up, last = true, nil
for i = 2, #pads do
	local a, b = tonumber(pads[i - 1]), tonumber(pads[i])
	if b < a - 1e-9 and b ~= 0.4 then up = false end
	if b ~= 0.4 then last = b end
end
-- (Within a hundredth, the pad's step: the last write before k reaches 0.)
Check(up and last and math.abs(last - ns.ShoulderTilt.OffPad(8)) < 0.011, ("easing out: the pad only goes up, to the off "
	.. "pad %.2f before it's given back (%s)"):format(ns.ShoulderTilt.OffPad(8), table.concat(pads, " ")))
-- (No stalls: every POLL's write a new pad till it's out, in thousandths.
-- Hundredths left 0.3-0.6 s gaps on a slow ease, each write a 0.3 s glide:
-- "small steps", the user, run qbef3, 2026-12-10. Counted while the tilt's
-- on: once it's off, the pad's kept at the off pad.)
local stalls, fine = 0, false
for i = 2, #pads do
	if pads[i] ~= "0.4" and pads[i] == pads[i - 1] and tilts[i] == "1" then stalls = stalls + 1 end
	if pads[i] ~= "0.4" and #pads[i] == 5 then fine = true end
end
Check(stalls == 0 and fine, ("easing out: a new pad every write (%d stalls), thousandths written (%s)")
	:format(stalls, tostring(fine)))
p, pad = Tilt()
Check(p == 0 and pad == OffPadNow(), ("paused, all the way out: the tilt yours, the pad kept at the off pad %.3f "
	.. "(%s, %s)"):format(OffPadNow(), tostring(p), tostring(pad)))
-- (The camera's zoom moving meanwhile: the kept pad follows it.)
zoomNow = 12
Settle(0.4)
p, pad = Tilt()
Check(p == 0 and pad == OffPadNow(), ("...the zoom out to 12 meanwhile: the pad kept at its off pad %.3f (%s, %s)")
	:format(OffPadNow(), tostring(p), tostring(pad)))
zoomNow = 8
Settle(0.2)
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
-- off by default): the tilt eases out with the offset over the camera's
-- time, as a flight path's does (the user, 2026-12-10: "when starting a cam
-- the new vertical offset is not smooth"; 839a635d gave it back at once).)
Check(ns.db.shoulderCamAllowQuest == nil or ns.db.shoulderCamAllowQuest == false, "the quest camera pauses it (its tick off)")
local offsetBefore = cvars.test_cameraOverShoulder
ns.activeCam = "quest"
Apply(true, 1)
why = ns.ShoulderPauseReason()
p, pad = Tilt()
Check(why == "quest" and p == 1 and pad and pad < 0.25, ("paused by our quest camera (%s): the tilt still on as it "
	.. "starts easing out, no jump (%s, %s)"):format(tostring(why), tostring(p), tostring(pad)))
Check(cvars.test_cameraOverShoulder == offsetBefore and tonumber(offsetBefore) ~= 0,
	("the offset eases out too, not dropped (%s -> %s)"):format(tostring(offsetBefore),
	tostring(cvars.test_cameraOverShoulder)))
pads = Settle(4)
up, last = true, nil
local steps = 0
for i = 2, #pads do
	local a, b = tonumber(pads[i - 1]), tonumber(pads[i])
	if b < a - 1e-9 and b ~= 0.4 then up = false end
	if b ~= 0.4 then last = b end
	if b ~= a then steps = steps + 1 end
end
-- (Within 0.03: its 0.9 s blend steps further per POLL than a flight path's 5 s.)
Check(up and steps > 2 and last and math.abs(last - ns.ShoulderTilt.OffPad(8)) < 0.03, ("the quest camera: the pad "
	.. "goes up in steps to the off pad %.2f, and stays (%s)"):format(ns.ShoulderTilt.OffPad(8), table.concat(pads, " ")))
p, pad = Tilt()
Check(p == 0 and pad == OffPadNow(), ("the quest camera, all the way out: the tilt yours, the pad kept at the off pad "
	.. "(%s, %s)"):format(tostring(p), tostring(pad)))
ns.activeCam = nil
Apply(true, 1)
p, pad = Tilt()
Check(p == 1 and math.abs(pad - ns.ShoulderTilt.OffPad(8)) < 0.006, ("the camera done: the tilt on at the off pad "
	.. "(%s, %s)"):format(tostring(p), tostring(pad)))
Settle(7)
p, pad = Tilt()
Check(p == 1 and pad == 0.2, ("the camera done, eased in: 0.20 again (%s, %s)"):format(tostring(p), tostring(pad)))
local Cuts = ns.ShoulderTilt.Cuts
ns.activeCam = "quest"
local questCuts = Cuts("quest")
ns.activeCam = "death"
local deathCuts, flightCuts = Cuts("dead"), Cuts("flight")
ns.activeCam = nil
Check(Cuts("show in") == false and Cuts("dead") == false and questCuts == false and flightCuts == false
	and deathCuts == true, "only you dead with our death camera playing cuts the tilt")

-- (Our death camera: the tilt given back at once, while the offset still
-- eases out ("Flight eases, death cuts", the user, 2026-12-10). Back in eased
-- as any.)
ns.db.shoulderCamAllowDeath = false
offsetBefore = cvars.test_cameraOverShoulder
dead, ns.activeCam = true, "death"
Apply(true, 1)
why = ns.ShoulderPauseReason()
p, pad = Tilt()
Check(why == "dead" and p == 0 and pad == OffPadNow(), ("dead with our death camera (%s): the tilt yours at once, the "
	.. "pad kept at the off pad (%s, %s)"):format(tostring(why), tostring(p), tostring(pad)))
Check(cvars.test_cameraOverShoulder == offsetBefore and tonumber(offsetBefore) ~= 0,
	("the offset still eases out, not dropped (%s -> %s)"):format(tostring(offsetBefore),
	tostring(cvars.test_cameraOverShoulder)))
pads, tilts = Settle(4)
local stayed = true
for i, each in ipairs(pads) do if tonumber(each) ~= OffPadNow() or tilts[i] ~= YOURS_P then stayed = false end end
Check(stayed, ("the tilt stays yours through the death camera, the pad at the off pad (%s)"):format(table.concat(pads, " ")))
dead, ns.activeCam = false, nil
Apply(true, 1)
p, pad = Tilt()
Check(p == 1 and math.abs(pad - ns.ShoulderTilt.OffPad(8)) < 0.006, ("the death camera done: the tilt on at the off "
	.. "pad (%s, %s)"):format(tostring(p), tostring(pad)))
Settle(7)
-- (A short one: over with the offset still most of the way in (run q878e:
-- 84%). The tilt eases in from the off pad over what's left, not back at pad
-- 0.23 in one write.)
dead, ns.activeCam = true, "death"
Apply(true, 1)
Settle(0.4)
local shareThen = ns.ShoulderBlendShare()
dead, ns.activeCam = false, nil
Apply(true, 1)
p, pad = Tilt()
Check(shareThen > 0.5 and shareThen < 1 and p == 1 and math.abs(pad - ns.ShoulderTilt.OffPad(8)) < 0.006,
	("a short death camera done (the offset %.2f in): the tilt on at the off pad (%s, %s)"):format(shareThen, tostring(p),
	tostring(pad)))
pads = Settle(4)
down = true
for i = 2, #pads do if tonumber(pads[i]) > tonumber(pads[i - 1]) + 1e-9 then down = false end end
Check(down and pads[#pads] == "0.20" and tonumber(pads[1]) > 0.25, ("then eased down to 0.20 (%s)"):format(table.concat(pads, " ")))

-- Frames follow you's drop (2026-12-10, the user: "follow, with floor"): how
-- much lower the tilt sits you, from rule forever.dynamicpitch.pad-curve's
-- table (hundredths of half the screen), straight between, held past; the
-- followed frames down by it as far as the tilt is in, no lower than the floor.
local T = ns.ShoulderTilt
local function Near(a, b) return math.abs(a - b) < 1e-6 end
Check(Near(T.Drop(1, 8), 25.6) and Near(T.Drop(0.5, 8), 19.1) and Near(T.Drop(0, 8), 12.5)
	and Near(T.Drop(0.25, 8), 15.8) and Near(T.Drop(1, 15), 37.7) and Near(T.Drop(0, 4), -9.5),
	("drop at the measured points, and 25%% between 0.3 and 0.4 (8 yd: 100%% %.2f, 50%% %.2f, 25%% %.2f, 0%% %.2f)")
	:format(T.Drop(1, 8), T.Drop(0.5, 8), T.Drop(0.25, 8), T.Drop(0, 8)))
Check(Near(T.Drop(1, 11.5), 31.65) and Near(T.Drop(1, 2), 3.9) and Near(T.Drop(1, 30), 37.7) and Near(T.Drop(2, 8), 25.6),
	("between zooms, held past the ends and past 100%% (11.5 yd %.2f, 2 yd %.2f, 30 yd %.2f)")
	:format(T.Drop(1, 11.5), T.Drop(1, 2), T.Drop(1, 30)))
local uiHeight = UIParent.GetHeight
rawset(UIParent, "GetHeight", function() return 768 end)
local kWas, hWas = T.k, T.height
T.k, T.height = 1, 0.25
Check(Near(T.Lift(8), -15.8 / 100 * 384), ("25%%, 8 yd, all the way in: down %.1f units"):format(-T.Lift(8)))
Check(Near(T.Lift(8, 0.5), -15.8 / 100 * 384 * 0.5), "Follow strength 50%: half of it")
T.k = 0.5
Check(Near(T.Lift(8), -15.8 / 100 * 384 * 0.5), "the tilt half way in: half of it")
T.k, T.height = 1, 1
Check(Near(T.Lift(15), -37.7 / 100 * 384), ("100%%, 15 yd: the whole drop from Lift, %.1f (the floor's the follower's, Room)")
	:format(T.Lift(15)))
-- The floor (2026-12-10, the user: "a floor setting that defaults to action
-- bars top"; a fixed 80 left the PRD over your legs at 25%, run qec03): Room,
-- how far the frames may go down, from the lowest shown one's bottom to the
-- highest bottom action bar's top plus Lowest point.
local uiScale = UIParent.GetEffectiveScale
rawset(UIParent, "GetEffectiveScale", function() return 1 end)
local function Box(bottom, top, shown, scale)
	return { IsVisible = function() return shown ~= false end, GetBottom = function() return bottom end,
		GetTop = function() return top end, GetEffectiveScale = function() return scale or 1 end }
end
local saved = {}
local function Bars(list)
	for _, name in ipairs(T.BARS) do
		if saved[name] == nil then saved[name] = rawget(_G, name) or false end
		rawset(_G, name, list[name] or false)
	end
end
Bars({})
Check(T.BarsTop() == 0, "no action bars: the floor's the screen's bottom (0)")
Bars({ MultiBarBottomLeft = Box(60, 100), FlareUI_ActionBar1 = Box(80, 120),
	MultiBarBottomRight = Box(700, 740), MainMenuBar = Box(150, 300, false) })
Check(T.BarsTop() == 120, ("the highest shown bottom bar's top, FlareUI's counted, one at the top and a hidden one not (%s)")
	:format(tostring(T.BarsTop())))
Check(T.Room({ [Box(250, 280)] = true }, 0, 0) == 130, ("a frame at 250, nothing on it yet: 130 down to the bars (%s)")
	:format(tostring(T.Room({ [Box(250, 280)] = true }, 0, 0))))
Check(T.Room({ [Box(200, 230)] = true }, -50, 0) == 130, "the same frame 50 down already: still 130 from where the game has it")
Check(T.Room({ [Box(250, 280)] = true }, 0, 40) == 90, "Lowest point +40: 90")
Check(T.Room({ [Box(250, 280)] = true }, 0, -100) == 230, "Lowest point -100: below the bars' top, 230")
Check(T.Room({ [Box(250, 280)] = true, [Box(170, 200)] = true, [Box(20, 40, false)] = true }, 0, 0) == 50,
	"the lowest shown frame decides (170: 50); a hidden one under the bars doesn't")
local lowBox = Box(170, 200)
local lowY, lowFrame = T.Lowest({ [Box(250, 280)] = true, [lowBox] = true }, true)
Check(lowY == 170 and lowFrame == lowBox, "Lowest gives the bottom and its frame (the debug's followLowest, qcb55)")
Check(T.Room({ [Box(100, 130)] = true }, 0, 0) == 0, "a frame already under the floor: 0, never lifted by it")
Check(T.Room({ [Box(200, 230, false)] = true, [Box(250, 280, false)] = true }, 0, 0) == 80,
	"none shown: the hidden ones' places (200: 80), so one coming up is already in place")
Check(T.Room({ [Box(nil, nil, false)] = true }, 0, 0) == 0, "none readable: 0")
Check(T.Room({ [Box(500, 560, true, 0.5)] = true }, 0, 0) == 130, "a frame at half scale: its bottom in UIParent's units (250)")
local secret = {}
rawset(_G, "issecretvalue", function(v) return v == secret end)
Check(T.Room({ [Box(secret, 280)] = true, [Box(250, 280)] = true }, 0, 0) == 130, "a secret bottom passed over, not read")
rawset(_G, "issecretvalue", nil)
for name, was in pairs(saved) do rawset(_G, name, was or nil) end
rawset(UIParent, "GetEffectiveScale", uiScale)
T.k, T.height = 1, 0
Check(T.Lift(8) == 0, "0%: no tilt, no drop")
T.k, T.height = 1, 0.25
Check(T.Lift(4) > 0, ("4 yd: the tilt lifts you, the frames up with you (%.1f)"):format(T.Lift(4)))
T.k, T.height = kWas, hWas
rawset(UIParent, "GetHeight", uiHeight)
-- (What the driver keeps for it: the tilt's share and your Vertical offset.)
Apply(true, 0.5)
Settle(7)
Check(T.k == 1 and T.height == 0.5, ("the tilt all the way in at 50%%: kept k %s, height %s"):format(tostring(T.k), tostring(T.height)))
ns.activeCam = "quest"
Apply(true, 0.5)
local kStart = T.k
Settle(4)
Check(kStart > 0.9 and T.k == 0, ("paused by our camera: k eases from %s to 0, the frames' drop with the tilt (%s)")
	:format(tostring(kStart), tostring(T.k)))
ns.activeCam = nil
Apply(false, 0.5)
Check(T.k == 0, ("Shoulder Cam off: k 0 (%s)"):format(tostring(T.k)))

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
-- (Every call a tenth: odd sizes come up short in game, 0.15 moves 0.14,
-- rule forever.dynamicpitch.split-zoom-smooth.)
local function AllTenths()
	for i = 1, #zooms do
		if math.abs(math.abs(zooms[i]) - 0.1) > 1e-9 then return false, zooms[i] end
	end
	return true
end
-- (Several notches at once: a step a frame per notch to go, so 5 notches end
-- in 10 frames as one does. One step a frame whatever was queued took 50
-- frames: "sluggish", the user 2026-12-10.)
zooms = {}
for _ = 1, 5 do ns.SmoothZoomClick("CameraZoomIn") end
Frames(10)
local _, _, queued = ns.SmoothZoomState()
local tenths, odd = AllTenths()
Check(queued == 0 and #zooms == 50 and math.abs(Sum() + 5) < 1e-9 and tenths,
	("5 notches at once: done in 10 frames, 50 calls of 0.1, 5 yards (left %s, %d calls, %.3f, odd size %s)")
	:format(tostring(queued), #zooms, Sum(), tostring(odd)))
-- (Quick notches, one every 3 frames, as a fast scroll: never more in a
-- frame than notches still to go, ends 10 frames after the last notch
-- (frame 10, by frame 20) as a lone notch does, no zoom of 0 asked, every
-- call a tenth. The jitter, 2026-12-09, was a 0.2 on each notch's frame
-- alone, the step size changing; now only the count of tenths does.)
zooms = {}
local most, lastFrame = 0, 0
for f = 1, 40 do
	if f % 3 == 1 and f < 12 then ns.SmoothZoomClick("CameraZoomIn") end
	local before = #zooms
	Frames(1)
	most = math.max(most, #zooms - before)
	if #zooms > before then lastFrame = f end
end
tenths, odd = AllTenths()
Check(most <= 4 and lastFrame <= 20 and #zooms == 40 and math.abs(Sum() + 4) < 1e-9 and tenths,
	("4 quick notches: at most 4 tenths a frame, done by frame 20 (was 40), every call 0.1 (most %d, last frame %d, %d calls, %.2f yards, odd %s)")
	:format(most, lastFrame, #zooms, Sum(), tostring(odd)))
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
