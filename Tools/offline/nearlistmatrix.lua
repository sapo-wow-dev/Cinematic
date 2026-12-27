-- The Enemies in ~30 yd fade's enemy plates, kept from plate events (the
-- audit kit's matrix, Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/nearlistmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/nearlistmatrix.lua --base <ref>
-- CineMode on, the Nameplates page on, Enemies in ~30 yd on Always, the
-- enemy kinds' own rows off (this row alone lifts their plates). Plates up
-- at the start: none; three friendly players; those and a hostile NPC 15 yd
-- away (inside); or those, the NPC and an enemy player 35 yd away (outside).
-- Then, over the second watched: nothing (rest); a hostile NPC plate added
-- 15 yd away; the NPC's plate removed; the NPC turning friendly (its
-- UNIT_FACTION); a new place (PLAYER_ENTERING_WORLD, the same plates).
-- Each cell: each plate's alpha at the end (KindAlpha: what the player
-- sees), then the cost over the watched second: the game's plate list read
-- (lists=), plates' sides worked out (sides=, UnitIsPlayer asked) and
-- how the loop ran (loop=: asleep, looks or fading).
-- The rule (user audit 2026-12-05): who's an enemy comes from events; only
-- the yards are looked at on a timer, only with an enemy plate up. What
-- the plates look like is the same as before. Old code: ns.perfOld.nearList
-- (the "old" dimension; on code from before it, the same as old=no).
-- old=events: ns.perfOld.nearEvents, the list read again on every plate
-- come or gone (before 2026-12-06); old=no keeps it from the events alone.
-- phase churn: a friendly plate added and removed five times (turning the
-- camera in a city): no list read, the loop not woken (/perf 2026-12-06).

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
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
db.handlePlates, db.calmTime, db.plateAlwaysNearbyEnemies, db.plateNearYards = true, 0, true, 30
db.fadeInTime, db.fadeOutTime = 1, 1
ns.PlateSuffix = function() return "World" end
ns.IsPvPFlagged = function() return false end

-- The world: unit -> { friend, player, yards }.
local units = {}
local count = { lists = 0, sides = 0 }
-- luacheck: push ignore 111 112 113 121 122
UnitIsFriend = function(_, unit) return units[unit] ~= nil and units[unit].friend == true end
UnitIsPlayer = function(unit)
	count.sides = count.sides + 1
	return units[unit] ~= nil and units[unit].player == true
end
UnitPlayerControlled = function(unit) return units[unit] ~= nil and units[unit].player == true end
UnitReaction = function(unit) return units[unit] and units[unit].friend and 5 or 2 end
UnitClassification = function() return "normal" end
UnitGUID = function(unit)
	return (units[unit] and units[unit].player and "Player-0-" or "Creature-0-0-0-0-1-") .. tostring(unit)
end
local plates, byUnit = {}, {}
for i = 1, 6 do
	local unit = "nameplate" .. i
	byUnit[unit] = { namePlateUnitToken = unit, UnitFrame = { unit = unit } }
end
C_NamePlate.GetNamePlates = function()
	count.lists = count.lists + 1
	local list = {}
	for _, plate in ipairs(plates) do list[#list + 1] = plate end
	return list
end
C_NamePlate.GetNamePlateForUnit = function(unit) return byUnit[unit] end
-- luacheck: pop
local reachable = ns.Reachable
local mine = {}
for _, plate in pairs(byUnit) do mine[plate] = true end
ns.Reachable = function(f) return not mine[f] and reachable(f) end
ns.UnitWithinYards = function(unit, yards)
	local u = units[unit]
	if not u then return nil end
	return u.yards <= yards
end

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
local near = ns.plates.nearFrame
local Step = near:GetScript("OnUpdate")

local STEP = 0.03
local runs = 0
local function Run(seconds)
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
		if near:IsShown() then
			runs = runs + 1
			Step(near, STEP)
		end
	end
end

local function Add(unit, u)
	units[unit] = u
	plates[#plates + 1] = byUnit[unit]
	wow.Fire("NAME_PLATE_UNIT_ADDED", unit)
end
local function Remove(unit)
	for i, plate in ipairs(plates) do
		if plate == byUnit[unit] then table.remove(plates, i) break end
	end
	wow.Fire("NAME_PLATE_UNIT_REMOVED", unit)
	units[unit] = nil
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "near-list",
	fixed = { client = client },
	dims = {
		{ "old", { "no", "events", "yes" } },
		{ "plates", { "none", "friends", "npc", "mixed" } },
		{ "phase", { "rest", "added", "removed", "sides", "zone", "churn" } },
	},
	cell = function(c)
		ns.perfOld = c.old == "yes" and { nearList = true } or c.old == "events" and { nearEvents = true } or nil
		for _, kind in ipairs(ns.PLATE_KINDS) do
			db["plateCombat" .. kind], db["plateAlways" .. kind], db["plateGroup" .. kind] = false, false, false
			db["plateInWorld" .. kind], db["plateCinematic" .. kind] = false, false
			db["plateCombatPvP" .. kind] = false
		end
		-- (A clean start: no plate, nothing kept, the loop running.)
		for i = #plates, 1, -1 do
			local unit = plates[i].namePlateUnitToken
			Remove(unit)
		end
		locked = false
		now = now + 1000
		ns.plates.seen.at = nil
		Run(3)
		if c.plates ~= "none" then
			for i = 1, 3 do Add("nameplate" .. i, { friend = true, player = true, yards = 10 }) end
		end
		if c.plates == "npc" or c.plates == "mixed" then
			Add("nameplate4", { yards = 15 })
		end
		if c.plates == "mixed" then
			Add("nameplate5", { player = true, yards = 35 })
		end
		ns.plates.nearAt = 0
		near:Show()
		Run(3)
		count.lists, count.sides, runs = 0, 0, 0
		if c.phase == "added" then
			Add("nameplate6", { yards = 15 })
		elseif c.phase == "removed" then
			if units.nameplate4 then Remove("nameplate4") end
		elseif c.phase == "sides" then
			if units.nameplate4 then
				units.nameplate4.friend = true
				wow.Fire("UNIT_FACTION", "nameplate4")
			end
		elseif c.phase == "churn" then
			for _ = 1, 5 do
				Add("nameplate6", { friend = true, player = true, yards = 10 })
				Run(0.1)
				Remove("nameplate6")
				Run(0.1)
			end
		elseif c.phase == "zone" then
			-- (The fade's own handler only: the rest of the stand-in world
			-- can't take a whole new place.)
			near:GetScript("OnEvent")(near, "PLAYER_ENTERING_WORLD")
		end
		Run(2)
		local seen = {}
		for i = 1, 6 do
			local unit = "nameplate" .. i
			if units[unit] then seen[#seen + 1] = ("%d=%.2f"):format(i, KindAlpha(unit)) end
		end
		-- (runs: asleep (0 or 1 frame), looking (a look every NEAR_EVERY) or
		-- fading (most frames); the fade's own steps can move the count a little.)
		local loop = runs <= 1 and "asleep" or runs <= 12 and "looks" or "fading"
		local out = ("%s lists=%d sides=%d loop=%s"):format(#seen > 0 and table.concat(seen, ",") or "no plates",
			count.lists, count.sides, loop)
		ns.perfOld = nil
		return out
	end,
	pins = {
		-- (Every cell's alphas are the old code's (old=yes): the enemy NPC inside
		-- at 1, the enemy player outside and friends at 0, a plate turned
		-- friendly faded out, a removed one gone. New: the plate list read once
		-- per plate change, not each look (lists 9-10 -> 1-2 a cell); with no
		-- enemy plate up (friends; npc removed) the loop asleep, not looking;
		-- sides worked out once a plate, not each look. lists= and sides=
		-- count other files' asks too: the plates' own pass. 2026-12-06: the
		-- list read on no plate event at all (old=events: once each), a
		-- friendly plate's churn leaving the loop asleep; sides= re-pinned
		-- after 8efa0c18's kind read once a check, the alphas the same.
		-- 2026-12-11: lists= re-pinned, one more or one less in 26 cells, all
		-- else the same: the filtered plates' timed refresh reads the list at
		-- its own time since b091cb5f. OK'd by the user 2026-12-11.)
		{ "old=no plates=none phase=rest", "no plates lists=1 sides=0 loop=asleep" },
		{ "old=no plates=none phase=added", "6=1.00 lists=1 sides=3 loop=fading" },
		{ "old=no plates=none phase=removed", "no plates lists=1 sides=0 loop=asleep" },
		{ "old=no plates=none phase=sides", "no plates lists=1 sides=0 loop=asleep" },
		{ "old=no plates=none phase=zone", "no plates lists=2 sides=0 loop=asleep" },
		{ "old=no plates=none phase=churn", "no plates lists=1 sides=5 loop=asleep" },
		{ "old=no plates=friends phase=rest", "1=0.00,2=0.00,3=0.00 lists=1 sides=3 loop=asleep" },
		{ "old=no plates=friends phase=added", "1=0.00,2=0.00,3=0.00,6=1.00 lists=1 sides=6 loop=fading" },
		{ "old=no plates=friends phase=removed", "1=0.00,2=0.00,3=0.00 lists=1 sides=3 loop=asleep" },
		{ "old=no plates=friends phase=sides", "1=0.00,2=0.00,3=0.00 lists=1 sides=3 loop=asleep" },
		{ "old=no plates=friends phase=zone", "1=0.00,2=0.00,3=0.00 lists=2 sides=3 loop=asleep" },
		{ "old=no plates=friends phase=churn", "1=0.00,2=0.00,3=0.00 lists=2 sides=8 loop=asleep" },
		{ "old=no plates=npc phase=rest", "1=0.00,2=0.00,3=0.00,4=1.00 lists=1 sides=4 loop=looks" },
		{ "old=no plates=npc phase=added", "1=0.00,2=0.00,3=0.00,4=1.00,6=1.00 lists=1 sides=7 loop=fading" },
		{ "old=no plates=npc phase=removed", "1=0.00,2=0.00,3=0.00 lists=1 sides=3 loop=asleep" },
		{ "old=no plates=npc phase=sides", "1=0.00,2=0.00,3=0.00,4=0.00 lists=2 sides=8 loop=fading" },
		{ "old=no plates=npc phase=zone", "1=0.00,2=0.00,3=0.00,4=1.00 lists=2 sides=5 loop=looks" },
		{ "old=no plates=npc phase=churn", "1=0.00,2=0.00,3=0.00,4=1.00 lists=1 sides=9 loop=fading" },
		{ "old=no plates=mixed phase=rest", "1=0.00,2=0.00,3=0.00,4=1.00,5=0.00 lists=1 sides=5 loop=looks" },
		{ "old=no plates=mixed phase=added", "1=0.00,2=0.00,3=0.00,4=1.00,5=0.00,6=1.00 lists=1 sides=8 loop=fading" },
		{ "old=no plates=mixed phase=removed", "1=0.00,2=0.00,3=0.00,5=0.00 lists=1 sides=4 loop=looks" },
		{ "old=no plates=mixed phase=sides", "1=0.00,2=0.00,3=0.00,4=0.00,5=0.00 lists=2 sides=10 loop=fading" },
		{ "old=no plates=mixed phase=zone", "1=0.00,2=0.00,3=0.00,4=1.00,5=0.00 lists=2 sides=7 loop=looks" },
		{ "old=no plates=mixed phase=churn", "1=0.00,2=0.00,3=0.00,4=1.00,5=0.00 lists=1 sides=10 loop=fading" },
		{ "old=events plates=none phase=rest", "no plates lists=1 sides=0 loop=asleep" },
		{ "old=events plates=none phase=added", "6=1.00 lists=2 sides=3 loop=fading" },
		{ "old=events plates=none phase=removed", "no plates lists=1 sides=0 loop=asleep" },
		{ "old=events plates=none phase=sides", "no plates lists=1 sides=0 loop=asleep" },
		{ "old=events plates=none phase=zone", "no plates lists=2 sides=0 loop=asleep" },
		{ "old=events plates=none phase=churn", "no plates lists=6 sides=5 loop=looks" },
		{ "old=events plates=friends phase=rest", "1=0.00,2=0.00,3=0.00 lists=1 sides=3 loop=asleep" },
		{ "old=events plates=friends phase=added", "1=0.00,2=0.00,3=0.00,6=1.00 lists=2 sides=6 loop=fading" },
		{ "old=events plates=friends phase=removed", "1=0.00,2=0.00,3=0.00 lists=1 sides=3 loop=asleep" },
		{ "old=events plates=friends phase=sides", "1=0.00,2=0.00,3=0.00 lists=1 sides=3 loop=asleep" },
		{ "old=events plates=friends phase=zone", "1=0.00,2=0.00,3=0.00 lists=2 sides=3 loop=asleep" },
		{ "old=events plates=friends phase=churn", "1=0.00,2=0.00,3=0.00 lists=6 sides=8 loop=looks" },
		{ "old=events plates=npc phase=rest", "1=0.00,2=0.00,3=0.00,4=1.00 lists=1 sides=4 loop=looks" },
		{ "old=events plates=npc phase=added", "1=0.00,2=0.00,3=0.00,4=1.00,6=1.00 lists=2 sides=7 loop=fading" },
		{ "old=events plates=npc phase=removed", "1=0.00,2=0.00,3=0.00 lists=2 sides=3 loop=asleep" },
		{ "old=events plates=npc phase=sides", "1=0.00,2=0.00,3=0.00,4=0.00 lists=2 sides=8 loop=fading" },
		{ "old=events plates=npc phase=zone", "1=0.00,2=0.00,3=0.00,4=1.00 lists=2 sides=5 loop=looks" },
		{ "old=events plates=npc phase=churn", "1=0.00,2=0.00,3=0.00,4=1.00 lists=7 sides=9 loop=fading" },
		{ "old=events plates=mixed phase=rest", "1=0.00,2=0.00,3=0.00,4=1.00,5=0.00 lists=1 sides=5 loop=looks" },
		{ "old=events plates=mixed phase=added", "1=0.00,2=0.00,3=0.00,4=1.00,5=0.00,6=1.00 lists=2 sides=8 loop=fading" },
		{ "old=events plates=mixed phase=removed", "1=0.00,2=0.00,3=0.00,5=0.00 lists=2 sides=4 loop=looks" },
		{ "old=events plates=mixed phase=sides", "1=0.00,2=0.00,3=0.00,4=0.00,5=0.00 lists=2 sides=10 loop=fading" },
		{ "old=events plates=mixed phase=zone", "1=0.00,2=0.00,3=0.00,4=1.00,5=0.00 lists=2 sides=7 loop=looks" },
		{ "old=events plates=mixed phase=churn", "1=0.00,2=0.00,3=0.00,4=1.00,5=0.00 lists=7 sides=10 loop=fading" },
		{ "old=yes plates=none phase=rest", "no plates lists=1 sides=0 loop=asleep" },
		{ "old=yes plates=none phase=added", "6=1.00 lists=11 sides=12 loop=fading" },
		{ "old=yes plates=none phase=removed", "no plates lists=1 sides=0 loop=asleep" },
		{ "old=yes plates=none phase=sides", "no plates lists=1 sides=0 loop=asleep" },
		{ "old=yes plates=none phase=zone", "no plates lists=1 sides=0 loop=asleep" },
		{ "old=yes plates=none phase=churn", "no plates lists=11 sides=5 loop=looks" },
		{ "old=yes plates=friends phase=rest", "1=0.00,2=0.00,3=0.00 lists=10 sides=3 loop=looks" },
		{ "old=yes plates=friends phase=added", "1=0.00,2=0.00,3=0.00,6=1.00 lists=10 sides=14 loop=fading" },
		{ "old=yes plates=friends phase=removed", "1=0.00,2=0.00,3=0.00 lists=10 sides=3 loop=looks" },
		{ "old=yes plates=friends phase=sides", "1=0.00,2=0.00,3=0.00 lists=10 sides=3 loop=looks" },
		{ "old=yes plates=friends phase=zone", "1=0.00,2=0.00,3=0.00 lists=10 sides=3 loop=looks" },
		{ "old=yes plates=friends phase=churn", "1=0.00,2=0.00,3=0.00 lists=16 sides=8 loop=fading" },
		{ "old=yes plates=npc phase=rest", "1=0.00,2=0.00,3=0.00,4=1.00 lists=10 sides=13 loop=looks" },
		{ "old=yes plates=npc phase=added", "1=0.00,2=0.00,3=0.00,4=1.00,6=1.00 lists=10 sides=24 loop=fading" },
		{ "old=yes plates=npc phase=removed", "1=0.00,2=0.00,3=0.00 lists=10 sides=3 loop=looks" },
		{ "old=yes plates=npc phase=sides", "1=0.00,2=0.00,3=0.00,4=0.00 lists=10 sides=8 loop=fading" },
		{ "old=yes plates=npc phase=zone", "1=0.00,2=0.00,3=0.00,4=1.00 lists=10 sides=13 loop=looks" },
		{ "old=yes plates=npc phase=churn", "1=0.00,2=0.00,3=0.00,4=1.00 lists=16 sides=24 loop=fading" },
		{ "old=yes plates=mixed phase=rest", "1=0.00,2=0.00,3=0.00,4=1.00,5=0.00 lists=10 sides=23 loop=looks" },
		{ "old=yes plates=mixed phase=added", "1=0.00,2=0.00,3=0.00,4=1.00,5=0.00,6=1.00 lists=10 sides=34 loop=fading" },
		{ "old=yes plates=mixed phase=removed", "1=0.00,2=0.00,3=0.00,5=0.00 lists=10 sides=13 loop=looks" },
		{ "old=yes plates=mixed phase=sides", "1=0.00,2=0.00,3=0.00,4=0.00,5=0.00 lists=10 sides=19 loop=fading" },
		{ "old=yes plates=mixed phase=zone", "1=0.00,2=0.00,3=0.00,4=1.00,5=0.00 lists=10 sides=23 loop=looks" },
		{ "old=yes plates=mixed phase=churn", "1=0.00,2=0.00,3=0.00,4=1.00,5=0.00 lists=16 sides=40 loop=fading" },
	},
})
