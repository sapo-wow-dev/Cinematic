-- The dot sweep with the faded minimap parked off the screen (B96; offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/sweepparked.lua < /dev/null
-- WoW Forever parks the faded minimap at every fade since v2.1.61 (B75), and the sweep refused to start
-- while it was parked: Nearby Dots never brought the minimap up. On a stand-in minimap with real anchors:
--   1. parked: the sweep is not refused for it; shrunk: still refused;
--   2. your mouse over the spot it left: refused as the mouse on the minimap;
--   3. a sweep going: the frames' pass parking it again leaves it and the sweep alone;
--   4. the sweep over: back off the screen, its own spot still saved;
--   3-5. Track Quest POIs off while it has the map and back after; yours off stays off.
-- PASS or FAIL per check.
-- luacheck: ignore 111 112 113 121 122 212

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	Minimap.AdjustPointsOffset = Minimap.AdjustPointsOffset or function() end
	Minimap.SetIconScale = Minimap.SetIconScale or function() end
	-- (The pointer on the world.)
	GetMouseFoci = function() return { WorldFrame } end
	GetMouseFocus = function() return WorldFrame end
end)

local points = { { "TOPRIGHT", UIParent, "TOPRIGHT", -10, -12 } }
rawset(Minimap, "ClearAllPoints", function() points = {} end)
rawset(Minimap, "SetPoint", function(_, point, relativeTo, relativePoint, x, y)
	points[#points + 1] = { point, relativeTo, relativePoint, x, y }
end)
rawset(Minimap, "GetPoint", function(_, i)
	local p = points[i or 1]
	if p then return p[1], p[2], p[3], p[4], p[5] end
end)
rawset(Minimap, "GetNumPoints", function() return #points end)
rawset(Minimap, "AdjustPointsOffset", function(_, x, y)
	for _, p in ipairs(points) do p[4], p[5] = p[4] + x, p[5] + y end
end)
rawset(Minimap, "GetLeft", function() return 1500 end)
rawset(Minimap, "GetBottom", function() return 700 end)
rawset(Minimap, "GetWidth", function() return 198 end)
rawset(Minimap, "GetRect", function() return 1500, 700, 198, 198 end)
rawset(Minimap, "GetEffectiveScale", function() return 1 end)
rawset(Minimap, "GetEffectiveAlpha", function() return 0 end)
rawset(Minimap, "IsVisible", function() return true end)
rawset(Minimap, "IsMouseOver", function() return false end)

local cursorX, cursorY = 500, 400
IsMouselooking = function() return false end
IsMouseButtonDown = function() return false end
GetCursorPosition = function() return cursorX, cursorY end
InCombatLockdown = function() return false end
UnitAffectingCombat = function() return false end
local realTime = GetTime
local later = 1000
GetTime = function() return realTime() + later end
ns.IsGatheringTrackingOn = function() return true end
ns.RowOnNow = function() return true end

-- The Tracking list: one entry, Track Quest POIs.
local questOn, sets = true, {}
Enum.MinimapTrackingFilter = Enum.MinimapTrackingFilter or {}
Enum.MinimapTrackingFilter.QuestPOIs = 65536
C_Minimap.GetNumTrackingTypes = function() return 1 end
C_Minimap.GetTrackingFilter = function() return { filterID = 65536 } end
C_Minimap.GetTrackingInfo = function() return { name = "Track Quest POIs", active = questOn } end
C_Minimap.SetTracking = function(_, on) questOn = on; sets[#sets + 1] = on end

local entry = { frame = Minimap, name = "Minimap", baseAlpha = 1, group = "minimap" }
for i = #ns.managed, 1, -1 do
	if ns.managed[i].frame == Minimap then table.remove(ns.managed, i) end
end
table.insert(ns.managed, entry)
ns.managedVersion = (ns.managedVersion or 0) + 1
entry.alpha = 0
ns.ParkFullSize(entry)

local function Waits()
	return ns.MinimapSweepState():match("waits: (.-)%), reveal") or "?"
end
Check("1 parked off the screen", ns.IsParked(entry), points[1] and points[1][4])
local why = Waits()
Check("1 parked: the sweep is not refused for it", not why:find("minimap is"), why)
entry.shrunk = true
Check("1 shrunk: still refused", Waits() == "the minimap is shrunk", Waits())
entry.shrunk = false

-- (The pointer is read once a frame: a new time for each place it is put.)
cursorX, cursorY, later = 1550, 750, later + 1
Check("2 the mouse where it was: refused", Waits() == "your mouse is over the minimap", Waits())
cursorX, cursorY, later = 500, 400, later + 1

local driver = ns.cursorSweepDriver
local step = driver and driver:GetScript("OnUpdate")
Check("3 the sweep's driver is there", step ~= nil)
local parkedX = points[1][4]
ns.StartCursorSweepForTest(false)
for _ = 1, 12 do
	if step and driver:IsShown() then step(driver, 0.016) end
end
local running = ns.MinimapSweepBusy()
local movedX = points[1] and points[1][4]
Check("3 a sweep under way, the minimap moved from its parked place", running and movedX ~= parkedX,
	tostring(running) .. " x " .. tostring(movedX) .. " parked " .. tostring(parkedX))
Check("3 quest tracking off while the sweep has the map", questOn == false, tostring(questOn))
ns.ParkFullSize(entry)
Check("3 parked again by the pass: left where the sweep has it",
	ns.MinimapSweepBusy() and points[1][4] == movedX, "x " .. tostring(points[1][4]))

ns.EndCursorSweep("the test's end")
Check("4 the sweep over: back off the screen", ns.IsParked(entry) and points[1][4] == parkedX, points[1][4])
Check("4 the sweep over: quest tracking back on, one off and one on", questOn == true and #sets == 2, #sets)
-- Yours off already: the sweep leaves it off.
questOn, sets = false, {}
ns.StartCursorSweepForTest(false)
for _ = 1, 12 do
	if step and driver:IsShown() then step(driver, 0.016) end
end
ns.EndCursorSweep("the test's end")
Check("5 quest tracking you turned off stays off", questOn == false and #sets == 0, #sets)
-- The game not taking the call that puts it back: tried again till it does.
questOn, sets = true, {}
ns.ParkFullSize(entry)
ns.StartCursorSweepForTest(false)
for _ = 1, 3 do
	if step and driver:IsShown() then step(driver, 0.016) end
end
local take, timers = C_Minimap.SetTracking, {}
local after = C_Timer.After
C_Timer.After = function(seconds, fn) timers[#timers + 1] = { seconds, fn } end
C_Minimap.SetTracking = function() end
ns.EndCursorSweep("the test's end")
local retry
for _, t in ipairs(timers) do
	if t[1] == 2 then retry = t[2] end
end
Check("6 not taken: still off, a try booked", questOn == false and retry ~= nil, tostring(questOn))
C_Minimap.SetTracking = take
if retry then retry() end
C_Timer.After = after
Check("6 tried again: back on", questOn == true)
ns.UnparkFullSize(entry)
Check("4 unparked: its own spot", points[1][1] == "TOPRIGHT" and points[1][4] == -10 and points[1][5] == -12,
	("%s %s %s"):format(tostring(points[1][1]), tostring(points[1][4]), tostring(points[1][5])))

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
