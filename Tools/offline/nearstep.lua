-- The Enemies in ~30 yd fade's steps (Effects.lua ns.plates.NearUpdate),
-- offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/nearstep.lua [forever|retail] < /dev/null
-- Run q6853 (2026-12-05): walking past mobs it ran 30 times a second, a
-- plate crossing 30 yd worked out again every frame of its 1.5 s fade (0.056
-- ms a frame, 15 KB/s). Now a fade steps at most 30 times a second between
-- looks. At 80 fps, the NPC's plate walked out of 30 yd and back: old
-- (ns.perfOld.nearStep) and new, its fade steps counted (each ns.Approach)
-- and its level read every frame. Checked: new steps 30 a second or fewer,
-- old one a frame; each step's time no more than a step and a frame; the
-- level where the old one's is within a step's worth (1/30 s of a 1.5 s
-- fade) every frame; both end faded out, then back in, at the same time.
-- PASS or FAIL.
local client = arg and arg[1] or "forever"
local now, locked = 1000, false
local timers = {}
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	InCombatLockdown = function() return locked end
	UnitAffectingCombat = function() return locked end
	C_Timer.NewTicker = function() return { Cancel = function() end } end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + seconds, fn = fn } end
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
db.handlePlates, db.calmTime, db.plateAlwaysNearbyEnemies, db.plateNearYards = true, 0, true, 30
db.fadeInTime, db.fadeOutTime = 1.5, 1.5
ns.PlateSuffix = function() return "World" end
ns.IsPvPFlagged = function() return false end

-- luacheck: push ignore 111 112 113 121 122
-- Two plates: nameplate1 a hostile NPC, nameplate2 an enemy player.
local PLAYERS = { nameplate2 = true }
UnitIsFriend = function() return false end
UnitIsPlayer = function(unit) return PLAYERS[unit] == true end
UnitPlayerControlled = function(unit) return PLAYERS[unit] == true end
UnitReaction = function() return 2 end
UnitClassification = function() return "normal" end
UnitGUID = function(unit) return (PLAYERS[unit] and "Player-0-" or "Creature-0-0-0-0-1-") .. tostring(unit) end
local plates = {
	{ namePlateUnitToken = "nameplate1", UnitFrame = { unit = "nameplate1" } },
	{ namePlateUnitToken = "nameplate2", UnitFrame = { unit = "nameplate2" } },
}
C_NamePlate.GetNamePlates = function() return plates end
-- luacheck: pop
local reachable = ns.Reachable
local mine = { [plates[1]] = true, [plates[2]] = true }
ns.Reachable = function(f) return not mine[f] and reachable(f) end
-- Both inside; each yards question counted.
local asked = { nameplate1 = 0, nameplate2 = 0 }
local inside = { nameplate1 = true, nameplate2 = true }
ns.UnitWithinYards = function(unit)
	asked[unit] = (asked[unit] or 0) + 1
	return inside[unit]
end

local function Upvalue(fn, name)
	for i = 1, 200 do
		local n, v = debug.getupvalue(fn, i)
		if not n then return nil end
		if n == name then return v end
	end
end
-- (KindAlpha: the plate file's own, found through the upvalues of the
-- functions it reaches; the same on the old code and the new.)
local function Find(fn, name, depth, seen)
	if type(fn) ~= "function" or seen[fn] or depth > 4 then return nil end
	seen[fn] = true
	for i = 1, 200 do
		local n, v = debug.getupvalue(fn, i)
		if not n then break end
		if n == name and type(v) == "function" then return v end
	end
	for i = 1, 200 do
		local n, v = debug.getupvalue(fn, i)
		if not n then break end
		local found = Find(v, name, depth + 1, seen)
		if found then return found end
	end
end
local KindAlpha = Find(ns.plates.NearUpdate, "KindAlpha", 1, {})
assert(KindAlpha, "KindAlpha not found")
local combatCap = Upvalue(ns.UpdatePlates, "combatCap")
local near = ns.plates.nearFrame
local Step = near:GetScript("OnUpdate")

local STEP = 1 / 80
-- Frame by frame: the plates' pass, the timers due, the fade's loop while shown.
local function Run(seconds, watch)
	local stop = now + seconds
	while now < stop do
		now = now + STEP
		ns.UpdatePlates(true, STEP)
		local i = 1
		while i <= #timers do
			if timers[i].at <= now then
				local fn = table.remove(timers, i).fn
				fn()
			else
				i = i + 1
			end
		end
		if near:IsShown() then Step(near, STEP) end
		if watch then
			for unit, low in pairs(watch) do
				watch[unit] = math.min(low, KindAlpha(unit))
			end
		end
	end
end


local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
for _, kind in ipairs(ns.PLATE_KINDS) do
	db["plateCombat" .. kind], db["plateAlways" .. kind], db["plateGroup" .. kind] = false, false, false
	db["plateInWorld" .. kind], db["plateCinematic" .. kind] = false, false
	db["plateCombatPvP" .. kind] = false
end
local approach = ns.Approach
local steps, longest = 0, 0
ns.Approach = function(level, target, elapsed, time)
	steps = steps + 1
	if elapsed > longest then longest = elapsed end
	return approach(level, target, elapsed, time)
end
-- One way: from in to out (or back), 2 s, the level read every frame.
local function Cross(old, out)
	ns.perfOld = old and { nearStep = true } or nil
	inside.nameplate1 = not out
	steps, longest = 0, 0
	local levels = {}
	local stop = now + 2
	local i = 0
	while now < stop do
		now = now + STEP
		ns.UpdatePlates(true, STEP)
		local t = 1
		while t <= #timers do
			if timers[t].at <= now then table.remove(timers, t).fn() else t = t + 1 end
		end
		if near:IsShown() then Step(near, STEP) end
		i = i + 1
		levels[i] = ns.plates.nearLevels.nameplate1 or 0
	end
	ns.perfOld = nil
	return steps, longest, levels
end
local function Start()
	now = now + 1000
	for k in pairs(combatCap) do combatCap[k] = nil end
	ns.plates.seen.at = nil
	ns.plates.nearAt = 0
	inside.nameplate1 = true
	near:Show()
	Run(3)
end
Start()
local oldOut, _, oldLevels = Cross(true, true)
local oldIn, _, oldBack = Cross(true, false)
Start()
local newOut, newLong, newLevels = Cross(false, true)
local newIn, _, newBack = Cross(false, false)
print(("STEPS a plate's fade out and back in: old %d and %d, new %d and %d (2 s each at 80 fps)"):format(oldOut, oldIn,
	newOut, newIn))
Check("old: a step a frame while it fades", oldOut >= 110, oldOut)
Check("new: 30 steps a second or fewer while it fades", newOut <= 50 and newIn <= 50 and newOut >= 30,
	newOut .. ", " .. newIn)
Check("new: each step's time no more than a step and a frame", newLong <= 1 / 30 + STEP + 1e-6, ("%.4f s"):format(newLong))
-- (Each fade from the frame it started: a look every 0.2 s sees the crossing,
-- and the two runs' looks fall at different moments.)
local function From(levels, start)
	for i = 1, #levels do if levels[i] ~= start then return i end end
	return #levels + 1
end
local worst, frames = 0, math.min(#oldLevels, #newLevels)
for _, pair in ipairs({ { oldLevels, newLevels, 1 }, { oldBack, newBack, 0 } }) do
	local a, b = From(pair[1], pair[3]) - 1, From(pair[2], pair[3]) - 1
	for i = 1, frames do
		local x, y = pair[1][a + i], pair[2][b + i]
		if x and y then worst = math.max(worst, math.abs(x - y)) end
	end
end
Check("new: the level within a step's worth of the old every frame, from the fade's start",
	worst <= (1 / 30 + STEP) / 1.5 + 1e-6, ("%.3f"):format(worst))
Check("both: faded out by the end", oldLevels[frames] == 0 and newLevels[frames] == 0)
Check("both: back in by the end", oldBack[frames] == 1 and newBack[frames] == 1, tostring(newBack[frames]))
-- (q9bdd: its runs a second walking were frames skipped, looks and plate
-- steps together. Counted while recording: every frame the loop ran is a
-- skip or a step, and each plate step is one ns.Approach.)
local counted = {}
local profileCount = ns.ProfileCount
ns.ProfileCount = function(name, n) counted[name] = (counted[name] or 0) + (n or 1) end
ns.profiling = true
Start()
for k in pairs(counted) do counted[k] = nil end
local ran = 0
local step = Step
Step = function(...) ran = ran + 1 return step(...) end
local countedSteps = Cross(false, true)
Step = step
ns.profiling, ns.ProfileCount = nil, profileCount
local skipped, looks, plateSteps = counted["near fade: frame skipped"] or 0, counted["near fade: look"] or 0,
	counted["near fade: plate stepped"] or 0
print(("COUNTS a fade out, 2 s at 80 fps: %d frames run, %d skipped, %d looks, %d plate steps"):format(ran, skipped,
	looks, plateSteps))
Check("counts: plate steps are its fade's steps", plateSteps == countedSteps, plateSteps .. " vs " .. countedSteps)
Check("counts: most frames skipped", skipped > ran / 2, skipped .. " of " .. ran)
Check("counts: a look about 5 a second", looks >= 8 and looks <= 12, looks)
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
