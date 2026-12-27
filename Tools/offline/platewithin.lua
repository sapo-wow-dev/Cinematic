-- Nameplate distances (Tools/plate-distance-ladder-plan.md): the items' yes or no ahead of your spells
-- (Frames.lua's ns.UnitWithinYards), Show within's fades (Plates/PlateWithin.lua) in the plates' own alpha
-- (Effects.lua's KindAlpha), Enemies in's pick, and the render distance settings.
--   python -I Tools/offline/run.py Tools/offline/platewithin.lua [forever|retail] < /dev/null
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now, locked, timers, asked, blocked = 1000, false, {}, 0, 0
-- The items the addon asks, by yards; 1399-like trap: 835 has another range on "oddItems".
local ITEMS = { [8149] = 5, [9606] = 10, [4559] = 15, [30651] = 15, [1191] = 20, [835] = 30, [4945] = 40, [1434] = 30,
	[22259] = 5, [21267] = 10, [20065] = 15, [21519] = 20, [20908] = 30 }
local FRIENDS = { [22259] = true, [21267] = true, [20065] = true, [21519] = true, [20908] = true }
local units = {
	nameplate1 = { yards = 12, kind = "npc" }, nameplate2 = { yards = 35, kind = "npc" },
	nameplate3 = { yards = 33, kind = "mob" }, nameplate4 = { yards = 25, kind = "player" },
	nameplate5 = { yards = 60, kind = "npc", mute = true },
}
local requests, lost = 0, 0 -- (lost: how many asks for an item's data get no reply)
local plates, cvars, loaded = {}, { nameplateMaxDistance = "60", nameplatePlayerMaxDistance = "60" }, true
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return locked end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + seconds, fn = fn } end
	CheckInteractDistance = function() return nil end
	GetActionInfo = function(slot) if slot == 1 then return "spell", 101 end end
	C_SpellBook = nil
	C_Spell = C_Spell or {}
	C_Spell.GetSpellInfo = function(id)
		if id == 101 then return { name = "Bolt", minRange = 0, maxRange = 36 } end
		if type(id) == "number" and id > 900000 then return { minRange = 0, maxRange = ITEMS[id - 900000] } end
	end
	C_Spell.IsSpellHarmful = function(id) return id == 101 end
	C_Spell.IsSpellHelpful = function() return false end
	C_Spell.IsSpellInRange = function(id, unit)
		local u = units[unit]
		if id == 101 and u and u.kind == "mob" then return u.yards <= 36 end
	end
	C_Item = C_Item or {}
	C_Item.RequestLoadItemDataByID = function(id)
		if id == 21519 then requests = requests + 1 end
	end
	C_Item.GetItemSpell = function(id) if loaded and ITEMS[id] and (id ~= 21519 or requests > lost) then return "Use", 900000 + id end end
	C_Item.IsItemInRange = function(id, unit)
		local u = units[unit]
		asked = asked + 1
		if locked and FRIENDS[id] then blocked = blocked + 1 return nil end
		if not u or u.mute or not ITEMS[id] or (u.kind ~= "mob") ~= (FRIENDS[id] or false) then return nil end
		return u.yards <= ITEMS[id]
	end
	UnitIsFriend = function(_, unit) return units[unit] ~= nil and units[unit].kind ~= "mob" end
	UnitIsPlayer = function(unit) return units[unit] ~= nil and units[unit].kind == "player" end
	UnitPlayerControlled = UnitIsPlayer
	UnitReaction = function(unit) return units[unit] and units[unit].kind == "mob" and 2 or 5 end
	UnitClassification = function() return "normal" end
	UnitGUID = function(unit)
		return units[unit] and (units[unit].kind == "player" and "Player-1-" or "Creature-0-0-0-0-1-") .. unit or nil
	end
	local get, set = GetCVar, SetCVar
	GetCVar = function(name) if cvars[name] ~= nil then return cvars[name] end return get(name) end
	SetCVar = function(name, value) if cvars[name] ~= nil then cvars[name] = value else return set(name, value) end end
	for i = 1, 5 do
		plates[i] = { namePlateUnitToken = "nameplate" .. i, UnitFrame = { unit = "nameplate" .. i } }
	end
	C_NamePlate.GetNamePlates = function() return plates end
	C_NamePlate.GetNamePlateForUnit = function(unit)
		for _, plate in ipairs(plates) do if plate.namePlateUnitToken == unit then return plate end end
	end
end)
-- luacheck: pop
local db, W = ns.db, ns.PlateWithin
ns.IsEnemyUnit = function(unit) return units[unit] and units[unit].kind == "mob" end
local bad, good = 0, 0
local function Check(ok, what)
	if ok then good = good + 1 else bad = bad + 1 end
	print((ok and "PASS " or "FAIL ") .. what)
end
local frame -- PlateWithin's own, through its State
for i = 1, 40 do
	local name, value = debug.getupvalue(W.State, i)
	if name == "frame" then frame = value end
end
local update, event = frame:GetScript("OnUpdate"), frame:GetScript("OnEvent")
local function Pass(seconds)
	for _ = 1, math.ceil(seconds / 0.05) do
		now = now + 0.05
		local due = timers
		timers = {}
		for _, t in ipairs(due) do if t.at <= now then t.fn() else timers[#timers + 1] = t end end
		if frame:IsShown() then update(frame, 0.05) end
	end
end
-- (Its own timer or frame going; the rest of the addon has timers too.)
local function Running() local _, _, _, shown, ticking = W.State("none") return shown or ticking end
local function Level(i) return (W.State("nameplate" .. i)) end

-- 1. Measuring.
loaded = false
Check(ns.UnitWithinYards("nameplate3", 30) == true, "items not loaded: your spell nearest 30 (36) answers, 33 yd is in")
loaded = true
now = now + 2
Check(ns.UnitWithinYards("nameplate3", 30) == false, "loaded: the 30 yd item answers, 33 yd is out")
Check(ns.UnitWithinYards("nameplate3", 40) == true, "33 yd is within 40")
locked, now = true, now + 1
Check(ns.UnitWithinYards("nameplate3", 30) == false, "the same in a fight")
ns.UnitWithinYards("nameplate1", 10)
Check(blocked == 0, "no friend asked in a fight")
locked, now = false, now + 1
ITEMS[835], ITEMS[1434] = 28, 28 -- (already proven ready: the range is read once)
Check(ns.UnitWithinYards("nameplate1", 10) == false and ns.UnitWithinYards("nameplate1", 15) == true, "a friend at 12 yd: past 10, within 15")
ITEMS[835], ITEMS[1434] = 30, 30
Check(ns.UnitWithinYards("nameplate5", 30) == nil, "a unit nothing measures: no answer")

-- (A lost reply: 20's only friendly item, its data asked for till it comes, also past the first ten looks.)
lost = 3
units.nameplate1.yards = 25
for _ = 1, 9 do now = now + 1.1 ns.UnitWithinYards("nameplate1", 20) end
Check(requests == 2, "20's item not come: asked for again (" .. requests .. " asks in 9 looks)")
for _ = 1, 4 do now = now + 31 ns.UnitWithinYards("nameplate1", 20) end
Check(ns.UnitWithinYards("nameplate1", 20) == false and ns.UnitWithinYards("nameplate1", 30) == true,
	"it came late: 25 yd is past 20 and within 30")
units.nameplate1.yards = 12
now = now + 1

-- 2. Show within.
db.fadeInTime, db.fadeOutTime = 0.5, 0.5
db.plateWithinFriendly, db.plateWithinNPCs = 0, 0
W.SetOn(true)
asked = 0
Check(W.Level("nameplate2", "FriendlyNPCs") == 1, "Any: shown at 35 yd")
Pass(2)
Check(asked == 0 and not Running(), "Any: nothing asked, nothing running")
db.plateWithinNPCs = 20
W.Changed()
Check(Level(2) == 1, "20 picked: the far one starts whole, no drop")
Pass(0.3)
Check(Level(2) > 0 and Level(2) < 1, "and fades")
Pass(1)
Check(Level(2) == 0 and Level(1) == 1, "35 yd hidden, 12 yd shown")
Check(Level(5) == 1, "one nothing measures: shown")
Check(Level(4) == nil and W.Level("nameplate4", "Friends") == 1, "players: their own pick, still Any")
Check(W.Level("nameplate3", "EnemyNPCs") == 1, "enemies: untouched")
Check(not frame:IsShown(), "asleep between looks")
units.nameplate2.yards = 15
Pass(1.2)
Check(Level(2) == 1, "you came near: shown")
asked = 0
Pass(2)
Check(asked >= 18 and asked <= 33, "at rest: a question a plate, five times a second at most (" .. asked .. " in 2 s, 3 plates)")
locked, asked = true, 0
units.nameplate2.yards = 50
Pass(2)
Check(Level(2) == 1 and asked == 0 and blocked == 0, "in a fight: the last answer kept, nothing asked")
event(frame, "NAME_PLATE_UNIT_REMOVED", "nameplate1")
Check(Level(1) == nil and W.Level("nameplate1", "FriendlyNPCs") == 0, "one that comes up in a fight: hidden")
locked = false
event(frame, "PLAYER_REGEN_ENABLED")
Pass(1.2)
Check(Level(1) == 1 and Level(2) == 0, "the fight over: both where they belong")
W.SetOn(false)
Check(Level(2) == 0, "out of CineMode: no jump")
Pass(1.5)
Check(Level(2) == nil and not Running(), "faded back in, let go, nothing running")

-- 3. The plates' own alpha goes by it.
local function Find(fn, want, depth, seen)
	if type(fn) ~= "function" or seen[fn] or depth > 5 then return end
	seen[fn] = true
	for i = 1, 200 do
		local name, value = debug.getupvalue(fn, i)
		if not name then break end
		if name == want then return value end
	end
	for i = 1, 200 do
		local name, value = debug.getupvalue(fn, i)
		if not name then break end
		local found = Find(value, want, depth + 1, seen)
		if found then return found end
	end
end
local KindAlpha = Find(ns.PlateBodyLevel, "KindAlpha", 1, {})
local rows = Find(ns.PlateBodyLevel, "unitRowLevel", 1, {})
assert(KindAlpha and rows, "Effects.lua's own not found")
W.SetOn(true)
Pass(1.5)
ns.plates.KindLevel = function() return 1 end
Check(KindAlpha("nameplate2", plates[2]) == 0 and KindAlpha("nameplate1", plates[1]) == 1, "the far NPC's plate at 0, the near one's at 1")
db.plateWithinFriendly = 20
W.Changed()
Pass(1.5)
Check(KindAlpha("nameplate4", plates[4]) == 0, "a player at 25 yd past 20: 0")
rows.GroupMembers = 1
UnitPlayerOrPetInParty = function(unit) return unit == "nameplate4" end -- luacheck: ignore 121
Check(KindAlpha("nameplate4", plates[4]) == 1, "in your group: shown")
rows.GroupMembers = 0
ns.db["tabOn:Nameplates:FriendlyNPCs"] = false
W.SetOn(true)
Pass(1.5)
Check(KindAlpha("nameplate2", plates[2]) == 1, "the tab switched off: no limit")
ns.db["tabOn:Nameplates:FriendlyNPCs"] = nil

-- 4. Enemies in.
local InUnitRow = Find(ns.PlateBodyLevel, "InUnitRow", 1, {})
now = now + 1
units.nameplate3.yards = 15
db.plateNearYards = 10
Check(InUnitRow("NearbyEnemies", "nameplate3", "EnemyNPCs") == false, "Enemies in 10: a mob at 15 yd is out")
db.plateNearYards = 20
Check(InUnitRow("NearbyEnemies", "nameplate3", "EnemyNPCs") == true, "Enemies in 20: it's in")
db.plateNearYards = 0
units.nameplate3.yards = 55
Check(InUnitRow("NearbyEnemies", "nameplate3", "EnemyNPCs") == true and InUnitRow("NearbyEnemies", "nameplate3", "Enemies") == true,
	"Enemies at Any: 55 yd off is in, an enemy player too")
Check(InUnitRow("NearbyEnemies", "nameplate3", "NeutralNPCs") == false and InUnitRow("NearbyEnemies", "nameplate3", "Friends") == false,
	"Any: still hostile ones only")
Check(ns.DEFAULTS.plateNearYards == 0 and ns.DEFAULTS.plateWithinNPCs == 0 and ns.DEFAULTS.plateWithinFriendly == 0,
	"to start with: Any, Any, Any")

-- 5. Render distance.
Check(W.SetRender("nameplatePlayerMaxDistance", 40) and cvars.nameplatePlayerMaxDistance == "40", "players' set")
Check(W.SetRender("nameplateMaxDistance", 45) and cvars.nameplateMaxDistance == "45", "NPCs' set")
ns.SetModuleWanted("atmosphere", true)
db.visualEffects = true
db.graphicsPlus, db.graphicsPlusPlateDistanceOn, db.graphicsPlusPlateDistance = true, true, 80
ns.ApplyGraphicsPlus()
if cvars.nameplateMaxDistance == "80" then
	Check(W.SetRender("nameplateMaxDistance", 50) and db.graphicsPlusPlateDistance == 50, "Graphics Boost holding it: its slider moves")
	ns.ApplyGraphicsPlus()
	Check(cvars.nameplateMaxDistance == "50", "and it stays")
else
	Check(false, "Graphics Boost didn't take the setting: " .. tostring(cvars.nameplateMaxDistance))
end
-- (Yours noted as a slider first moves, and put back by a reset.)
local NPCS, PLAYERS = "nameplateMaxDistance", "nameplatePlayerMaxDistance"
local function Fresh(boostOn, boostYards)
	db.graphicsPlusPlateDistanceOn = false
	ns.ApplyGraphicsPlus()
	ns.chardb.renderNotes = nil
	cvars[NPCS], cvars[PLAYERS] = "60", "55"
	db.graphicsPlusPlateDistanceOn, db.graphicsPlusPlateDistance = boostOn, boostYards
	ns.ApplyGraphicsPlus()
end
Fresh(false)
W.PutBackRender()
Check(cvars[NPCS] == "60" and cvars[PLAYERS] == "55", "never moved: a reset writes nothing")
W.SetRender(NPCS, 40) W.SetRender(NPCS, 30) W.SetRender(PLAYERS, 80)
W.PutBackRender()
Check(cvars[NPCS] == "60" and cvars[PLAYERS] == "55", "moved twice: the reset puts the first back, each its own")
Check(ns.chardb.renderNotes == nil, "and nothing's left noted")
W.SetRender(NPCS, 40) W.SetRender(NPCS, 60)
Check(ns.chardb.renderNotes[NPCS] == nil, "moved back to yours: nothing noted")
W.SetRender(NPCS, 40)
cvars[NPCS] = "70"
W.PutBackRender()
Check(cvars[NPCS] == "70", "changed elsewhere since: left alone")
W.SetRender(NPCS, 40) cvars[NPCS] = "75" W.SetRender(NPCS, 35)
W.PutBackRender()
Check(cvars[NPCS] == "75", "changed elsewhere, then moved again: the newer one is yours")
Fresh(false)
W.SetRender(NPCS, 40)
local mine = ns.chardb
ns.chardb = {}
W.PutBackRender()
Check(cvars[NPCS] == "40", "another character's reset leaves this one's")
ns.chardb = mine
W.PutBackRender()
Check(cvars[NPCS] == "60", "this one's own puts it back")
Fresh(true, 80)
W.SetRender(NPCS, 50)
W.PutBackRender()
Check(cvars[NPCS] == "80" and db.graphicsPlusPlateDistance == 80, "Graphics Boost holding it: its slider back")
db.graphicsPlusPlateDistanceOn = false
ns.ApplyGraphicsPlus()
Check(cvars[NPCS] == "60", "and off, the game's own")
Fresh(false, 80)
W.SetRender(NPCS, 40)
db.graphicsPlusPlateDistanceOn = true
ns.ApplyGraphicsPlus()
W.PutBackRender()
Check(cvars[NPCS] == "80", "moved, then Graphics Boost on: a reset leaves what it holds")
db.graphicsPlusPlateDistanceOn = false
ns.ApplyGraphicsPlus()
Check(cvars[NPCS] == "60", "and once it's off, yours from before the slider, not ours")
Fresh(false)
W.SetRender(PLAYERS, 40)
local owed
local makeFrame = ns.TimedFrame
ns.TimedFrame = function(...)
	owed = makeFrame(...)
	return owed
end
locked = true
W.PutBackRender()
Check(cvars[PLAYERS] == "40" and owed ~= nil, "reset in a fight: not yet")
locked = false
ns.TimedFrame = makeFrame
if owed then owed:GetScript("OnEvent")(owed, "PLAYER_REGEN_ENABLED") end
Check(cvars[PLAYERS] == "55", "and put back once it's over")
W.SetRender(PLAYERS, 40)
locked = true
Check(not W.SetRender("nameplatePlayerMaxDistance", 90) and cvars.nameplatePlayerMaxDistance == "40", "not in a fight")
print(("%d passed, %d failed (%s)"):format(good, bad, client))
if bad > 0 then os.exit(1) end
