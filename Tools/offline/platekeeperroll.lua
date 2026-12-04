-- The faded plates' keeper (Effects.lua "Plate keeper") and its net
-- (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/platekeeperroll.lua < /dev/null
-- 2026-12-02 (run q2b27): in Stormwind it held 40 faded plates and read each
-- one's alpha every frame (0.058 ms a frame) while the game moved none in
-- 20 s. Then, out of a fight, ROLL plates a frame in turn. 2026-12-03: still
-- every frame (0.019 ms a frame at rest, run qa976), while WoW Forever's own
-- UI code sets a plate unit frame's alpha in one place only, its range fade
-- (CompactUnitFrame.lua's UpdateCenterStatusIcon), hooked. Now the net is a
-- timer, every EVERY seconds, every plate, in a fight too; the old pace
-- under ns.perfOld.plateKeeperPace. And an alpha read back rounded (a
-- frame's alpha reads 0.93725496530533 for 0.94) within STEP of ours is left
-- as it is: it was "put back" at every check. Checks, 40 plates faded to 0:
-- no OnUpdate, one timer at EVERY; one look reads all 40 in the order they
-- faded and sets the next timer; every plate the game set to 1 is back at 0
-- by one look; the game's range fade on one plate is undone at once, with
-- no look; in a fight the same timer; a plate read back rounded is left at
-- the new pace and set again at every look at the old; a plate let go (no
-- cinematicAlpha) leaves the keeper; holding none, the keeper hides and sets
-- no timer. Old pace: an OnUpdate reading ROLL a frame out of a fight, all
-- in one, and back to the timer as the old pace ends. A released plate's
-- frame let go. Says PASS or FAIL per check.
local ns, wow = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	-- luacheck: push ignore 111 112 113 121 122
	-- (As Blizzard's CompactUnitFrame.lua: its range fade sets the frame's alpha.)
	CompactUnitFrame_UpdateCenterStatusIcon = function(frame) frame:SetAlpha(0.5) end
	-- (The stand-in's hooksecurefunc runs no hook: this one does, for that
	-- function only, so the rest of the addon loads as in every other test.)
	local standIn = hooksecurefunc
	hooksecurefunc = function(a, b, ...)
		if a == "CompactUnitFrame_UpdateCenterStatusIcon" and type(b) == "function" then
			local game = _G[a]
			_G[a] = function(...) game(...) b(...) end
			return
		end
		return standIn(a, b, ...)
	end
	-- luacheck: pop
end)

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local keeper = ns.platesKeeper
Check("the keeper is reachable", keeper ~= nil and keeper.ROLL == 8 and keeper.EVERY == 0.25 and keeper.Net ~= nil)
if not keeper then os.exit(1) end

-- The game's timer (Effects.lua's C_Timer looks it up at each call).
local timers = {}
C_Timer.After = function(seconds, fn) timers[#timers + 1] = { seconds = seconds, fn = fn } end -- luacheck: ignore 122
local function Look() -- (the pending timers run, as the game would)
	local due = timers
	timers = {}
	for _, t in ipairs(due) do t.fn() end
	return #due
end

-- 40 plates, each with a unit frame counting its alpha reads and sets.
local plates, reads, readOrder, sets = {}, 0, {}, 0
local rounded = {} -- [i] = true: this frame reads its alpha back rounded to 1/255
for i = 1, 40 do
	local plate = wow.CreateFrame("Frame", nil, UIParent)
	local unitFrame = wow.CreateFrame("Frame", nil, plate)
	-- (The stand-in keeps no alpha: this one does, and counts its reads.)
	local alpha = 1
	unitFrame.SetAlpha = function(_, value)
		sets = sets + 1
		alpha = rounded[i] and math.floor(value * 255) / 255 or value
	end
	unitFrame.GetAlpha = function() reads = reads + 1 readOrder[#readOrder + 1] = i return alpha end
	unitFrame.unit = "nameplate" .. i -- (a live plate's: CompactUnitFrame_SetUnit)
	plate.UnitFrame = unitFrame
	plates[i] = plate
	ns.SetPlateAlpha(plate, 0)
end
local function AllAt(alpha)
	local n = 0
	for _, plate in ipairs(plates) do
		if plate.UnitFrame:GetAlpha() == alpha then n = n + 1 end
	end
	return n
end
local realPace = ns.Pace
local fight = false
ns.Pace = function() return { fight = fight, quiet = not fight, wait = 0 } end

local before = AllAt(0)
Check("40 plates faded", before == 40, before)
Check("held: no OnUpdate, one timer at EVERY", keeper:IsShown() and keeper:GetScript("OnUpdate") == nil
	and #timers == 1 and timers[1].seconds == 0.25, ("%d timers, OnUpdate %s"):format(#timers,
	tostring(keeper:GetScript("OnUpdate"))))
reads = 0
readOrder = {}
Look()
Check("one look reads all 40 once", reads == 40, reads .. " reads")
-- (In the order they faded: the replay bench's same play twice read the same.)
Check("one look reads them in turn, from the last faded (a let go takes the last's place)",
	readOrder[1] == 40 and readOrder[40] == 1, readOrder[1] .. ".." .. readOrder[40])
Check("one look sets the next timer, one only", #timers == 1 and timers[1].seconds == 0.25, #timers)

for _, plate in ipairs(plates) do plate.UnitFrame:SetAlpha(1) end -- (the game resets them all)
Look()
Check("every plate the game set to 1 is back at 0 by one look", AllAt(0) == 40, AllAt(0) .. " of 40")

CompactUnitFrame_UpdateCenterStatusIcon(plates[7].UnitFrame) -- luacheck: ignore 113
Check("the game's range fade on a plate is undone at once, no look needed", plates[7].UnitFrame:GetAlpha() == 0,
	plates[7].UnitFrame:GetAlpha())

fight = true
for _, plate in ipairs(plates) do plate.UnitFrame:SetAlpha(1) end
Look()
Check("in a fight: the same timer, one look puts all 40 back", AllAt(0) == 40 and #timers == 1
	and keeper:GetScript("OnUpdate") == nil, AllAt(0) .. " of 40")
fight = false

-- A frame reading its alpha back rounded (0.94 -> 239/255): left at ours.
rounded[5] = true
ns.SetPlateAlpha(plates[5], 0.94)
local read5 = plates[5].UnitFrame:GetAlpha()
sets = 0
for _ = 1, 4 do Look() end
Check("an alpha read back rounded, within a step of ours, is left (no set in 4 looks)", sets == 0
	and read5 ~= 0.94 and math.abs(read5 - 0.94) < keeper.STEP, ("%d sets, read %.17g"):format(sets, read5))
ns.perfOld = { plateKeeperPace = true }
Look() -- (the old pace takes over)
sets = 0
local OnUpdate = keeper:GetScript("OnUpdate")
for _ = 1, 5 do OnUpdate(keeper, 0.02) end
Check("old pace: the rounded alpha set again at every check (5 frames, 8 a frame, 40 plates)", sets == 1, sets)
ns.perfOld = nil
rounded[5] = nil
ns.SetPlateAlpha(plates[5], 0)

-- Old pace: every frame, ROLL a frame in turn out of a fight, all in one.
ns.perfOld = { plateKeeperPace = true }
Look()
OnUpdate = keeper:GetScript("OnUpdate")
Check("old pace: an OnUpdate, no timer", OnUpdate ~= nil and #timers == 0, #timers)
if OnUpdate then
	reads = 0
	readOrder = {}
	OnUpdate(keeper, 0.02)
	Check("old pace, out of a fight: one frame reads 8 plates", reads == 8, reads .. " reads")
	for _ = 1, 4 do OnUpdate(keeper, 0.02) end
	Check("old pace, out of a fight: all 40 read in 5 frames", reads == 40, reads .. " reads")
	fight = true
	for _, plate in ipairs(plates) do plate.UnitFrame:SetAlpha(1) end
	OnUpdate(keeper, 0.02)
	Check("old pace, in a fight: one frame puts all 40 back", AllAt(0) == 40, AllAt(0) .. " of 40")
	fight = false
end
ns.perfOld = nil
if OnUpdate then OnUpdate(keeper, 0.02) end -- (the next frame: back to the timer)
Check("the old pace over: its OnUpdate gone, the timer back", keeper:GetScript("OnUpdate") == nil and #timers == 1,
	#timers)

plates[3].UnitFrame.cinematicAlpha = nil
plates[3].UnitFrame:SetAlpha(1)
Look()
Check("a plate let go is left as the game has it", plates[3].UnitFrame:GetAlpha() == 1)

for _, plate in ipairs(plates) do plate.UnitFrame.cinematicAlpha = nil end
Look()
Check("holding none, the keeper hides and sets no timer", not keeper:IsShown() and #timers == 0, #timers)

-- A plate going the WoW Forever way (Blizzard_NamePlateBase: ClearUnit sets the
-- unit frame's unit to nil, ReleaseUnitFrame gives it back to the pool and sets
-- plate.UnitFrame nil before our NAME_PLATE_UNIT_REMOVED): nothing reaches the
-- frame by its plate any more. The keeper lets go of it (back at full for the
-- next plate the pool hands it to) and sleeps with no plate up: before, it held
-- it for good, "plates checked" ~1 a frame standing still (/perf 2026-12-03).
local function Released(oldWay)
	local plate = plates[1]
	local frame = rawget(plate, "UnitFrame") or plates[1].kept -- (a stand-in frame's missing Field is a stub)
	plates[1].kept = frame
	plate.UnitFrame = frame
	frame.unit = "nameplate1"
	ns.perfOld = oldWay and { plateKeeperGone = true } or nil
	ns.SetPlateAlpha(plate, 0)
	local held = keeper:IsShown()
	frame.unit = nil -- (ClearUnit)
	plate.UnitFrame = nil -- (ReleaseUnitFrame)
	frame:SetAlpha(1) -- (the game moving it, as the recording's "put back late")
	for _ = 1, 3 do Look() end
	local result = { held = held, shown = keeper:IsShown(), alpha = frame:GetAlpha(), ours = frame.cinematicAlpha }
	frame.cinematicAlpha = nil
	for _ = 1, 3 do Look() end
	ns.perfOld = nil
	return result
end
local old = Released(true)
Check("old way: a released plate's frame kept, the keeper on with no plate", old.held and old.shown and old.alpha == 0,
	("shown %s alpha %s"):format(tostring(old.shown), tostring(old.alpha)))
local new = Released(false)
Check("a released plate's frame let go: the keeper asleep with no plate", new.held and not new.shown,
	"shown " .. tostring(new.shown))
Check("a released plate's frame back at full, nothing of ours on it", new.alpha == 1 and new.ours == nil,
	("alpha %s ours %s"):format(tostring(new.alpha), tostring(new.ours)))

-- A held frame the pool hands to a new plate before the keeper let go of it
-- (WoW Forever, probe q81b5 2026-12-04: AcquireUnitFrame, then SetUnit's range
-- fade ran our hook, which put the old plate's alpha on the new plate). Now
-- let go at once by that hook, back at the game's alpha; as before
-- (ns.perfOld.plateKeeperReuse), the old plate's alpha kept on the new one.
local function Reused(oldWay)
	ns.perfOld = oldWay and { plateKeeperReuse = true } or nil
	local oldPlate, newPlate = plates[2], plates[9]
	local frame = rawget(oldPlate, "UnitFrame")
	frame.unit = "nameplate2"
	ns.SetPlateAlpha(oldPlate, 0)
	local spare = rawget(newPlate, "UnitFrame")
	oldPlate.UnitFrame = nil -- (ReleaseUnitFrame)
	newPlate.UnitFrame = frame -- (AcquireUnitFrame)
	frame.unit = "nameplate9" -- (SetUnit)
	CompactUnitFrame_UpdateCenterStatusIcon(frame) -- luacheck: ignore 113 (UpdateAll's range fade: 0.5)
	local result = { alpha = frame:GetAlpha(), ours = frame.cinematicAlpha }
	Look()
	result.later = frame:GetAlpha()
	frame.cinematicAlpha = nil
	oldPlate.UnitFrame, newPlate.UnitFrame = frame, spare
	Look()
	ns.perfOld = nil
	return result
end
local reusedOld = Reused(true)
Check("old way: a held frame given to a new plate keeps the old plate's alpha there", reusedOld.alpha == 0
	and reusedOld.later == 0, ("alpha %s, after a look %s"):format(tostring(reusedOld.alpha), tostring(reusedOld.later)))
local reused = Reused(false)
Check("a held frame given to a new plate: let go at once by the hook, the game's alpha left", reused.alpha == 0.5
	and reused.ours == nil and reused.later == 0.5, ("alpha %s ours %s, after a look %s"):format(tostring(reused.alpha),
	tostring(reused.ours), tostring(reused.later)))
-- (The same frame on the same plate, as on retail where a plate keeps its frame: held.)
ns.SetPlateAlpha(plates[4], 0)
plates[4].UnitFrame:SetAlpha(1)
Look()
Check("a frame still on its plate: held as ever", plates[4].UnitFrame:GetAlpha() == 0)
plates[4].UnitFrame.cinematicAlpha = nil
Look()

ns.Pace = realPace
print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
