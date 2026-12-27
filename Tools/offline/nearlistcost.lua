-- What the Enemies in ~30 yd fade costs a look, and a yards ask after a bar
-- slot's event, old way vs new (fix cards 2026-12-05-near-enemy-list,
-- 2026-12-05-ring-slot-read):
--   python -I Tools/offline/run.py Tools/offline/nearlistcost.lua [forever|retail] < /dev/null
-- A city: 30 friendly player plates and 2 enemy NPC plates. Per look: KB
-- made, game questions asked, ms. Then a yards ask after ACTIONBAR_SLOT_CHANGED
-- for a slot whose spell can't change a ring: whole reads and ms. PASS when
-- the new way makes no list and asks fewer questions than the old a look,
-- sleeps with friendly plates only, and reads nothing after the slot event.
-- (The stand-in world's calls cost next to nothing: the ms are Lua's own
-- work, not the game's; the questions count is what the game would pay.)
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local now = 1000
local timers = {}
local asked = 0
local SPELLS = { [101] = { max = 30 }, [102] = { max = 20 } }
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	C_Timer.NewTicker = function() return { Cancel = function() end } end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + seconds, fn = fn } end
	GetActionInfo = function(slot)
		if slot <= 60 then return "spell", slot % 2 == 0 and 101 or 102 end
	end
	C_SpellBook = nil
	C_Spell = C_Spell or {}
	C_Spell.GetSpellInfo = function(id)
		local s = SPELLS[id]
		return s and { minRange = 0, maxRange = s.max }
	end
	C_Spell.IsSpellHarmful = function(id) return SPELLS[id] ~= nil end
	C_Spell.IsSpellHelpful = function() return false end
	C_Spell.IsSpellInRange = function() return true end
end)
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local db = ns.db
db.handlePlates, db.calmTime, db.plateAlwaysNearbyEnemies, db.plateNearYards = true, 0, true, 30
ns.PlateSuffix = function() return "World" end
ns.IsPvPFlagged = function() return false end
for _, kind in ipairs(ns.PLATE_KINDS) do
	db["plateCombat" .. kind], db["plateAlways" .. kind], db["plateInWorld" .. kind] = false, false, false
end

local enemy = { nameplate31 = true, nameplate32 = true }
local function Count(fn) return function(...) asked = asked + 1 return fn(...) end end
UnitIsFriend = Count(function(_, unit) return not enemy[unit] end)
UnitIsPlayer = Count(function(unit) return not enemy[unit] end)
UnitPlayerControlled = Count(function(unit) return not enemy[unit] end)
UnitReaction = Count(function(unit) return enemy[unit] and 2 or 5 end)
UnitClassification = Count(function() return "normal" end)
UnitGUID = Count(function(unit) return (enemy[unit] and "Creature-0-0-0-0-1-" or "Player-0-") .. unit end)
local plates, mine = {}, {}
for i = 1, 32 do
	local unit = "nameplate" .. i
	plates[i] = { namePlateUnitToken = unit, UnitFrame = { unit = unit } }
	mine[plates[i]] = true
end
local friendsOnly = false
C_NamePlate.GetNamePlates = function()
	asked = asked + 1
	local list = {}
	for i, plate in ipairs(plates) do
		if not (friendsOnly and i > 30) then list[#list + 1] = plate end
	end
	return list
end
C_NamePlate.GetNamePlateForUnit = Count(function() return nil end)
local reachable = ns.Reachable
ns.Reachable = function(f) return not mine[f] and reachable(f) end
local RealWithin = ns.UnitWithinYards -- (the slot part below asks the real one)
ns.UnitWithinYards = function() return true end -- (the same for old and new: not counted)
for i = 1, 32 do wow.Fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end
for _ = 1, 40 do now = now + 0.1 pcall(ns.UpdatePlates, true, 0.1) end -- (CineMode: the row's level up)

local N = 2000
local function Looks(old)
	ns.perfOld = old and { nearList = true } or nil
	local p = ns.plates
	p.nearAt = 0
	p.NearUpdate(p.nearFrame, 0.01) -- (settled: the first look's sync done)
	collectgarbage("stop")
	local kb, calls, t = collectgarbage("count"), asked, os.clock()
	for _ = 1, N do
		now = now + 0.2
		p.nearAt = 0
		p.nearFrame:Show()
		p.NearUpdate(p.nearFrame, 0.01)
	end
	local ms = (os.clock() - t) * 1000 / N
	local made = (collectgarbage("count") - kb) / N
	collectgarbage("restart")
	ns.perfOld = nil
	return made, (asked - calls) / N, ms
end
local oldKB, oldAsk, oldMs = Looks(true)
local newKB, newAsk, newMs = Looks(false)
print(("COST a look, 30 friends + 2 enemies: old %.3f KB, %.1f game questions (sides, list; yards apart), %.4f ms; new %.3f KB, %.1f questions, %.4f ms")
	:format(oldKB, oldAsk, oldMs, newKB, newAsk, newMs))
Check("a look makes less garbage", newKB < oldKB, ("%.3f -> %.3f KB"):format(oldKB, newKB))
Check("a look asks the game fewer questions", newAsk < oldAsk, ("%.1f -> %.1f"):format(oldAsk, newAsk))

-- Friendly plates only: the new way asleep, the old looking.
friendsOnly = true
for i = 31, 32 do wow.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate" .. i) end
local function Asleep(old)
	ns.perfOld = old and { nearList = true } or nil
	local p = ns.plates
	p.nearAt = 0
	p.nearFrame:Show()
	p.NearUpdate(p.nearFrame, 0.01)
	local looked = asked
	now = now + 3
	for _ = 1, 15 do
		now = now + 0.2
		for i = #timers, 1, -1 do
			if timers[i].at <= now then table.remove(timers, i).fn() end
		end
		if p.nearFrame:IsShown() then p.NearUpdate(p.nearFrame, 0.2) end
	end
	ns.perfOld = nil
	return asked - looked
end
local oldIdle, newIdle = Asleep(true), Asleep(false)
print(("COST 3 s with 30 friendly plates only: old %d game questions, new %d"):format(oldIdle, newIdle))
Check("friendly plates only: asleep, no questions", newIdle == 0 and oldIdle > 0, oldIdle .. " -> " .. newIdle)

-- A yards ask after a bar slot's event that can't change a ring.
local function SlotAsk(old)
	ns.perfOld = old and { ringSlot = true } or nil
	now = now + 1
	RealWithin("nameplate31", 30)
	local reads, t = ns.ringCount.reads, os.clock()
	local M = 200
	for _ = 1, M do
		wow.Fire("ACTIONBAR_SLOT_CHANGED", 7)
		now = now + 0.2 -- (40 s in all: inside the once-a-minute read)
		RealWithin("nameplate31", 30)
	end
	ns.perfOld = nil
	return ns.ringCount.reads - reads, (os.clock() - t) * 1000 / M
end
local oldReads, oldSlotMs = SlotAsk(true)
local newReads, newSlotMs = SlotAsk(false)
print(("COST a yards ask after a slot event (200): old %d whole reads, %.4f ms; new %d, %.4f ms")
	:format(oldReads, oldSlotMs, newReads, newSlotMs))
Check("a slot event that can't change a ring reads nothing", newReads == 0 and oldReads == 200, oldReads .. " -> " .. newReads)
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
