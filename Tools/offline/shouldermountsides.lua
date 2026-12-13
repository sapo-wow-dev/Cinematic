-- The Shoulder Cam's sizes for a mount's two sides (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/shouldermountsides.lua [forever|retail] < /dev/null
-- A player (Forever, a Felsteed, 2026-12-02) sat right behind their mount
-- over the right shoulder while the left one worked: the game moves a
-- mount's rider far less to the right (forever/retail.overshoulder.mounted-
-- sides). So a mount's size is per side (Camera/ShoulderCam.lua, ScaleOf and
-- MOUNT_SIDE_ESTIMATE): the driver runs here as the game would, on foot and
-- on a mount, each side, and the offset it writes and where it says you sit
-- are checked. Then a measured side, the Calibrate tab's line and its Reset,
-- and a form's own offsets (on foot's, not the mount's; Reset clears them).
-- PASS or FAIL lines.
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local cvars = {}
local clock, mounted = 1000, false
local named, loopFrames = {}, {}
local function Install(_, ns)
	GetCVar = function(name) return cvars[name] or "0" end
	SetCVar = function(name, value) cvars[name] = tostring(value) end
	GetTime = function() return clock end
	GetCameraZoom = function() return 8 end
	UnitExists = function(unit) return unit == "player" end
	UnitCanAttack = function() return false end
	UnitIsUnit = function(a, b) return a == b end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitOnTaxi = function() return false end
	UnitRace = function() return "Orc", "Orc" end
	UnitSex = function() return 2 end
	IsMounted = function() return mounted end
	IsFlying = function() return false end
	IsIndoors = function() return false end
	GetShapeshiftFormID = function() return nil end
	UnitCastingInfo = function() return nil end
	GetUnitSpeed = function() return 0 end
	IsMouseButtonDown = function() return false end
	GetCursorPosition = function() return 960, 540 end
	C_MountJournal = {
		GetMountIDs = function() return { 5, 17 } end,
		GetMountInfoByID = function(id) return "Mount " .. id, id * 10, nil, mounted and id == 17 end,
		GetMountFromSpell = function() return nil end,
	}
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
rawset(UIParent, "GetWidth", function() return 1920 end)
rawset(UIParent, "GetHeight", function() return 1080 end)
rawset(WorldFrame, "GetWidth", function() return 1920 end)
rawset(WorldFrame, "GetHeight", function() return 1080 end)

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
-- (Frames the driver ran; the biggest step the offset took between two.)
local biggest = 0
local function Tick(frames)
	for _ = 1, frames do
		local was = tonumber(cvars.test_cameraOverShoulder) or 0
		clock = clock + 1 / 60
		for _, frame in ipairs(loopFrames) do
			local run = frame:IsShown() and frame:GetScript("OnUpdate")
			if run then run(frame, 1 / 60) end
		end
		biggest = math.max(biggest, math.abs((tonumber(cvars.test_cameraOverShoulder) or 0) - was))
	end
end
local function Offset() return tonumber(cvars.test_cameraOverShoulder) or 0 end

local db = ns.db
cvars.cameraFov, cvars.CameraKeepCharacterCentered = "90", "1"
db.shoulderCamNoticed, db.cameraModes, db.shoulderCam = true, true, true
db.shoulderCamFrames = true -- (the frames that follow you: off to start with since b8adafea)
db.shoulderCamAlways, db.shoulderCamSide, db.shoulderCamSwapTime = true, "right", 1.5
db.shoulderCamBackAfter, db.shoulderCamScales, db.shoulderCalibrations = 0, {}, {}
ns.ApplyShoulderCam()

local function Side(side)
	db.shoulderCamSide = side
	ns.ApplyShoulderCam()
	Tick(240)
	return Offset(), ns.ShoulderYouShift()
end
local function Mount(on)
	mounted = on
	wow.Fire("PLAYER_MOUNT_DISPLAY_CHANGED")
	ns.ApplyShoulderCam()
	Tick(240)
end

-- On foot: one size, both sides alike.
Tick(240)
local footScale = ns.ShoulderModelScale()
Check(ns.ShoulderModelScale("right") == footScale and ns.ShoulderModelScale("left") == footScale,
	("on foot both sides go by the Orc's one size: %s, right %s, left %s"):format(footScale,
	ns.ShoulderModelScale("right"), ns.ShoulderModelScale("left")))
local footRight, footRightShift = Side("right")
local footLeft, footLeftShift = Side("left")
Check(footRight > 0.5 and math.abs(footRight + footLeft) < 0.02,
	("on foot the offset's the same each side: right %.2f, left %.2f"):format(footRight, footLeft))

-- On the mount, not measured: each side by its estimate (right 0.25, left 2:
-- run q3713's War Wolf and retail's six mounts).
Side("right")
Mount(true)
Check(ns.ShoulderModelKey() == "mount17", "on the mount the key is the mount's: " .. tostring(ns.ShoulderModelKey()))
local rScale, rFrom = ns.ShoulderModelScale("right")
local lScale, lFrom = ns.ShoulderModelScale("left")
Check(rScale == ns.SHOULDER_MOUNT_SIDE_ESTIMATE.right and tostring(rFrom):find("estimated") ~= nil,
	("a mount not measured, right side: the estimate %.2f (%s)"):format(rScale, tostring(rFrom)))
Check(rScale == 0.25 and lScale == 2 and lScale == ns.SHOULDER_MOUNT_SIDE_ESTIMATE.left and tostring(lFrom):find("estimated") ~= nil,
	("the estimates are q3713's: right %.2f, left %.2f (%s)"):format(rScale, lScale, tostring(lFrom)))
local mountRight, mountRightShift = Offset(), ns.ShoulderYouShift()
local want = footRight * footScale / rScale
Check(math.abs(mountRight - want) < 0.03,
	("on the mount the right side's offset grows by the size: %.2f (on foot %.2f x %.2f / %.2f = %.2f)"):format(
	mountRight, footRight, footScale, rScale, want))
Check(math.abs(mountRightShift - footRightShift) < 1,
	("where you sit (the frames that follow you) on the mount's right side as on foot: %.1f vs %.1f"):format(
	mountRightShift, footRightShift))
biggest = 0
local mountLeft, mountLeftShift = Side("left")
local wantLeft = footLeft * footScale / lScale
Check(math.abs(mountLeft - wantLeft) < 0.03 and math.abs(mountLeftShift - footLeftShift) < 1,
	("on the mount the left side's offset shrinks by its size, you where you are on foot: offset %.2f (%.2f), you at %.1f (%.1f)")
	:format(mountLeft, wantLeft, mountLeftShift, footLeftShift))
-- (The swap across: no jump at the middle, where the side's size changes.)
Check(biggest < 0.25, ("swapping sides on the mount glides, no jump: biggest step a frame %.3f"):format(biggest))

-- A side measured by a Calibrate run on the mount: that side goes by it.
db.shoulderCamScales["mount17-right"] = 0.25
Side("right")
rScale, rFrom = ns.ShoulderModelScale("right")
Check(rScale == 0.25 and rFrom == "measured here, right side", ("the right side measured: %.2f (%s)"):format(rScale, rFrom))
Check(math.abs(Offset() - footRight * footScale / 0.25) < 0.03,
	("its offset by the measured size: %.2f"):format(Offset()))
Check(ns.ShoulderModelScale("left") == ns.SHOULDER_MOUNT_SIDE_ESTIMATE.left,
	"the left side not measured stays its estimate: " .. ns.ShoulderModelScale("left"))

-- The Calibrate tab: its line names each side, its Reset takes both off.
db.shoulderCalibrations.mount17 = { factor = 0.25, spread = 0.02, readings = 8, good = false, rider = "Orc-2",
	when = "2026-12-02 20:00", sides = { right = { factor = 0.25, spread = 0.02, readings = 4, good = true },
	left = { factor = 1.10, spread = 0.20, readings = 4, good = false } } }
local line = ns.ShoulderCalibrationLine and ns.ShoulderCalibrationLine() or ""
Check(line:find("mount17%-right=0%.25/0%.020/4/Orc%-2") ~= nil and line:find("mount17%-left=1%.10/0%.200/4/redo/Orc%-2") ~= nil,
	"the Share line has each side: " .. line)
ns.ShoulderCalibrationReset("mount17")
Check(db.shoulderCamScales["mount17-right"] == nil and db.shoulderCalibrations.mount17 == nil,
	"Reset takes the mount's sides off too")
Side("right")
Check(ns.ShoulderModelScale("right") == ns.SHOULDER_MOUNT_SIDE_ESTIMATE.right, "after Reset the right side's the estimate again")

-- A Calibrate side's "good": the spread allowed grows past a size of 1 (run
-- qd6a3: mount 317's left 5.02, spread 0.129, was called redo; the right
-- side's 0.50, spread 0.015, good).
local Good = ns.ShoulderSideGood
Check(Good and Good(5.02, 0.129, 4) and Good(0.50, 0.015, 4) and not Good(0.50, 0.08, 4)
	and not Good(5.02, 0.4, 4) and not Good(5.02, 0.129, 2) and Good(1, 0.06, 3) and not Good(1, 0.061, 3),
	"a side's readings agree: 5.02/0.129 good, 0.50/0.015 good, 0.50/0.08 not, 5.02/0.4 not, 2 readings not, 1/0.06 the edge")

-- Off the mount: one size again.
Mount(false)
local backRight = Side("right")
Check(math.abs(backRight - footRight) < 0.02, ("off the mount the offset's as before: %.2f (%.2f)"):format(backRight, footRight))

-- A form's own offsets (the Calibrate tab's Horizontal and Vertical columns,
-- 2026-12-10): on foot (Orc-2) its own spot, the mount still the page's.
db.shoulderCamSpot, db.shoulderCamSpotFar, db.shoulderCamHeight = 0.2, nil, 0.25
db.shoulderCamForms = nil
Side("right")
local pagePad = cvars.test_cameraDynamicPitchBaseFovPad
local pageOffset = Offset()
ns.ShoulderFormOffsetSet("Orc-2", "spot", 0.3)
Tick(240)
Check(math.abs(Offset() - pageOffset * 1.5) < 0.03,
	("on foot its own Horizontal 30%% (page 20%%): offset %.2f, the page's x 1.5 = %.2f"):format(Offset(), pageOffset * 1.5))
Check(math.abs(ns.ShoulderSpotAt(30) - 0.3) < 1e-6 and math.abs(ns.ShoulderSpotAt(30, true) - 0.2) < 1e-6,
	("zoomed out with no far value: form's %.2f, page's %.2f"):format(ns.ShoulderSpotAt(30), ns.ShoulderSpotAt(30, true)))
db.shoulderCamSpotFar = 0.1
ns.ApplyShoulderCam()
Check(math.abs(ns.ShoulderSpotAt(30) - 0.15) < 1e-6 and math.abs(ns.ShoulderSpotAt(30, true) - 0.1) < 1e-6,
	("zoomed out scales with the form's own: page far 10%% -> form %.3f (0.15), page %.3f"):format(
	ns.ShoulderSpotAt(30), ns.ShoulderSpotAt(30, true)))
db.shoulderCamSpotFar = nil
ns.ShoulderFormOffsetSet("Orc-2", "height", 0.8)
Tick(240)
local ownPad = cvars.test_cameraDynamicPitchBaseFovPad
Check(pagePad ~= nil and ownPad ~= nil and tonumber(ownPad) < tonumber(pagePad),
	("its own Vertical 80%% (page 25%%) lowers the pad: %s -> %s"):format(tostring(pagePad), tostring(ownPad)))
Mount(true)
Side("right")
Check(ns.ShoulderFormOffsets().spot == 0.2 and ns.ShoulderFormOffsets().height == 0.25,
	("on the mount (no own offsets) the page's: spot %s, height %s"):format(ns.ShoulderFormOffsets().spot,
	ns.ShoulderFormOffsets().height))
Check(cvars.test_cameraDynamicPitchBaseFovPad == pagePad, "on the mount the pad's the page's again: "
	.. tostring(cvars.test_cameraDynamicPitchBaseFovPad))
Mount(false)
Side("right")
Check(math.abs(Offset() - pageOffset * 1.5) < 0.03 and cvars.test_cameraDynamicPitchBaseFovPad == ownPad,
	("back on foot its own come back: offset %.2f, pad %s"):format(Offset(), tostring(cvars.test_cameraDynamicPitchBaseFovPad)))
-- The setter: clamped, rounded to the steps; nil = the page's; an empty entry goes.
ns.ShoulderFormOffsetSet("Orc-2", "spot", 0.55)
Check(db.shoulderCamForms["Orc-2"].spot == 0.4, "Horizontal past 40% clamps to 40%: " .. tostring(db.shoulderCamForms["Orc-2"].spot))
ns.ShoulderFormOffsetSet("Orc-2", "height", 0.272549)
Check(db.shoulderCamForms["Orc-2"].height == 0.2725, "a typed 27.2549% kept to 4 places (27.25%): "
	.. tostring(db.shoulderCamForms["Orc-2"].height))
ns.ShoulderFormOffsetSet("Orc-2", "height", 0.1 + 0.05 + 0.05)
Check(db.shoulderCamForms["Orc-2"].height == 0.2, "0.1 + 0.05 + 0.05 kept as a round 20%: " .. tostring(db.shoulderCamForms["Orc-2"].height))
ns.ShoulderFormOffsetSet("Orc-2", "spot", nil)
Tick(240)
Check(db.shoulderCamForms["Orc-2"].spot == nil and math.abs(Offset() - pageOffset) < 0.03,
	("right-click: Horizontal back to the page's, offset %.2f (%.2f)"):format(Offset(), pageOffset))
ns.ShoulderFormOffsetSet("Orc-2", "height", nil)
Check(db.shoulderCamForms["Orc-2"] == nil, "both back to the page's: the entry goes")
-- Reset clears the whole row: measurement and own offsets.
db.shoulderCamScales["Orc-2"] = 0.9
db.shoulderCalibrations["Orc-2"] = { factor = 0.9, spread = 0.01, readings = 12, good = true, when = "2026-12-10 12:00" }
ns.ShoulderFormOffsetSet("Orc-2", "spot", 0.3)
ns.ShoulderCalibrationReset("Orc-2")
Check(db.shoulderCamScales["Orc-2"] == nil and db.shoulderCalibrations["Orc-2"] == nil and db.shoulderCamForms["Orc-2"] == nil
	and ns.ShoulderFormOffsets().spot == 0.2, "Reset clears the row: size, measurement and own offsets")
-- A typed size (the Calibrate tab's Size box, up to 4 decimals): over a
-- measured one, the offset by it, rounded to 4 places, never shared.
db.shoulderCamScales["Orc-2"] = 0.9
db.shoulderCalibrations["Orc-2"] = { factor = 0.9, spread = 0.01, readings = 12, good = true, when = "2026-12-10 12:00" }
Side("right")
local measuredOffset = Offset()
ns.ShoulderFormOffsetSet("Orc-2", "size", 1.234567)
Side("right")
local typed, typedFrom = ns.ShoulderModelScale("right")
Check(typed == 1.2346 and typedFrom == "edited here", ("typed 1.234567: kept as %s (%s)"):format(typed, tostring(typedFrom)))
Check(math.abs(Offset() - measuredOffset * 0.9 / 1.2346) < 0.03,
	("the offset by the typed size: %.2f (measured's %.2f x 0.9 / 1.2346 = %.2f)"):format(Offset(), measuredOffset,
	measuredOffset * 0.9 / 1.2346))
Check((ns.ShoulderCalibrationLine() or ""):find("Orc%-2=0%.90/") ~= nil,
	"the Share line keeps the measured 0.90, not the typed size: " .. tostring(ns.ShoulderCalibrationLine()))
ns.ShoulderFormOffsetSet("Orc-2", "size", 50)
Check(db.shoulderCamForms["Orc-2"].size == 10, "a size past 10 clamps to 10: " .. tostring(db.shoulderCamForms["Orc-2"].size))
ns.ShoulderFormOffsetSet("Orc-2", "size", nil)
Side("right")
Check(ns.ShoulderModelScale("right") == 0.9 and math.abs(Offset() - measuredOffset) < 0.03,
	("empty: the measured 0.9 again (%s), offset %.2f"):format(ns.ShoulderModelScale("right"), Offset()))
-- (A mount's per side: right typed, left its own.)
Mount(true)
ns.ShoulderFormOffsetSet("mount17", "right", 0.4321)
Side("right")
local mr, mrFrom = ns.ShoulderModelScale("right")
Check(mr == 0.4321 and mrFrom == "edited here, right side" and ns.ShoulderModelScale("left") == ns.SHOULDER_MOUNT_SIDE_ESTIMATE.left,
	("a mount's right side typed 0.4321 (%s, %s), its left the estimate %s"):format(mr, tostring(mrFrom),
	ns.ShoulderModelScale("left")))
ns.ShoulderCalibrationReset("mount17")
Side("right")
Check(db.shoulderCamForms["mount17"] == nil and ns.ShoulderModelScale("right") == ns.SHOULDER_MOUNT_SIDE_ESTIMATE.right,
	"Reset takes the typed side off too")
Mount(false)
ns.ShoulderCalibrationReset("Orc-2")
Side("right")

-- (Not shared: the Share line carries no offsets.)
ns.ShoulderFormOffsetSet("Orc-2", "spot", 0.3)
Check(ns.ShoulderCalibrationLine() == nil, "own offsets alone put nothing on the Share line")
ns.ShoulderFormOffsetSet("Orc-2", "spot", nil)

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
