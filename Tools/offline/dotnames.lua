-- Dot names (UI/NodeSweep.lua cursor.Judge, CanGather, Learn, AllNames),
-- offline (Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/dotnames.lua < /dev/null
-- What a named dot does by the Minimap page's settings: Name it and Reveal
-- ticks, Only nodes you can gather, Dots it can't name (three or more lines too),
-- the Dot names tab switched off; and a dot learned from its loot. Stand-in
-- NameDot results (the widths are measured in game: /cine debug dotname).
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
local db = ns.db
local Judge = ns.DotJudge
local function E(name, kind, skill) return { name = name, kind = kind or "ore", skill = skill or 1, from = "builtin" } end
local function One(...) return { w = 100, h = 34, font = "F", kinds = { ore = true }, fits = { { ... } } } end
local function Reset()
	db.minimapDotNames, db.minimapNodesByCursor = true, true
	db.minimapDotNameOff, db.minimapDotRevealOff, db.minimapDotAdded, db.minimapDotLearned = "", "", "", ""
	db.minimapDotGatherOnly, db.minimapDotUnknown = false, "reveal"
end

Reset()
local reveal, label = Judge(nil)
Check("width unreadable: a dot as before (reveals, no name)", reveal == true and label == nil)
reveal, label = Judge(One(E("Copper Vein")))
Check("one fit: reveals, named", reveal == true and label == "Copper Vein", label)
db.minimapDotRevealOff = "Copper Vein"
reveal, label = Judge(One(E("Copper Vein")))
Check("Reveal unticked: left out, still named", reveal == false and label == "Copper Vein", tostring(reveal))
db.minimapDotRevealOff, db.minimapDotNameOff = "", "Copper Vein"
reveal, label = Judge(One(E("Copper Vein")))
Check("Name it unticked: reveals, no name", reveal == true and label == nil, label)
db.minimapDotNameOff = ""
reveal, label = Judge({ w = 1, h = 2, kinds = {}, fits = { { E("Silver Vein"), E("Iron Deposit") } } })
Check("two nodes: both names", reveal == true and label == "Silver Vein + Iron Deposit", label)
db.minimapDotRevealOff = "Silver Vein"
reveal = Judge({ w = 1, h = 2, kinds = {}, fits = { { E("Silver Vein"), E("Iron Deposit") } } })
Check("two nodes, one left out: the other still reveals", reveal == true)
db.minimapDotRevealOff = ""
reveal, label = Judge({ w = 1, h = 2, kinds = {}, fits = { { E("Iron Deposit") }, { E("Peacebloom", "herb") } } })
Check("two names fit: either", reveal == true and label == "Iron Deposit or Peacebloom", label)
reveal = Judge({ w = 1, h = 2, kinds = {}, fits = {} })
Check("no name fits, Dots it can't name = bring it up", reveal == true)
db.minimapDotUnknown = "skip"
reveal = Judge({ w = 1, h = 2, kinds = {}, fits = {} })
Check("no name fits, Dots it can't name = leave it hidden", reveal == false)
reveal, label = Judge({ w = 1, h = 2, kinds = {}, fits = {}, many = 3 })
Check("three lines, Dots it can't name = leave it hidden: hidden, no \"3 nodes\" (none near, 2026-12-02)",
	reveal == false and label == nil, label)
db.minimapDotUnknown = "reveal"
reveal, label = Judge({ w = 1, h = 2, kinds = {}, fits = {}, many = 3 })
Check("three lines, Dots it can't name = bring it up: up, no name", reveal == true and label == nil, label)

-- Only nodes you can gather: Mining 50.
Reset()
db.minimapDotGatherOnly = true
local skill = { [186] = { rank = 50 }, [182] = nil }
C_SkillInfo = { GetSkillLineInfoByID = function(id) return skill[id] end }
Check("Mining 50: Copper Vein (1) reveals", Judge(One(E("Copper Vein", "ore", 1))) == true)
Check("Mining 50: Tin Vein (65) left out", Judge(One(E("Tin Vein", "ore", 65))) == false)
Check("no Herbalism info: not known, nothing left out", Judge(One(E("Peacebloom", "herb", 1))) == true)
skill[182] = { rank = 0 }
Check("Herbalism 0: a herb left out", Judge(One(E("Peacebloom", "herb", 1))) == false)
Check("treasure always", Judge(One(E("Solid Chest", "treasure"))) == true)
C_SkillInfo = { GetSkillLineInfoByID = function() error("no") end }
Check("skill unreadable: nothing left out", Judge(One(E("Tin Vein", "ore", 65))) == true)
C_SkillInfo = nil

-- Names you added.
Reset()
db.minimapDotAdded = "ore~Filón de cobre"
local function Has(list, name)
	for _, entry in ipairs(list) do if entry.name == name then return entry end end
end
local added = Has(ns.DotNamesAll(), "Filón de cobre")
Check("added name in the list", added ~= nil and added.kind == "ore" and added.from == "added")

-- Learn names from gathering: a dot no name fit, looted, its ore names it.
Reset()
GetNumLootItems = function() return 1 end
GetLootSlotLink = function() return "|cffffffff|Hitem:2770::::::::|h[Copper Ore]|h|r" end
C_Item = C_Item or {}
C_Item.GetItemInfoInstant = function() return 2770, "Trade Goods", "Metal & Stone", "", 0, 7, 7 end
local spot = { dot = { w = 834.65, h = 140.48, font = "Fonts\\FRIZQT__.TTF", kinds = { ore = true }, fits = {} } }
ns.DotLearn(spot)
Check("learned from loot", db.minimapDotLearned == "ore~Dot that gives Copper Ore~834.65~Fonts\\FRIZQT__.TTF",
	db.minimapDotLearned)
Check("the spot named at once", spot.label == "Dot that gives Copper Ore", spot.label)
ns.DotLearn(spot)
Check("not learned twice", select(2, db.minimapDotLearned:gsub(";", "")) == 0, db.minimapDotLearned)
local learned = Has(ns.DotNamesAll(), "Dot that gives Copper Ore")
Check("learned name in the list with its width", learned and learned.from == "learned" and learned.width == 834.65)
local named = { dot = { w = 1, font = "F", kinds = { ore = true }, fits = { { E("Copper Vein") } } } }
db.minimapDotLearned = ""
ns.DotLearn(named)
Check("a named dot isn't learned again", db.minimapDotLearned == "")
db.minimapDotNames = false
ns.DotLearn({ dot = { w = 834.65, font = "F", kinds = { ore = true }, fits = {} } })
Check("Show ore and herb names by the minimap off: nothing learned", db.minimapDotLearned == "")

-- Loot from a mob opened by the dot: its ore doesn't name the dot (the release
-- review, 2026-11-30: a mob's drop taught a wrong name for good).
Reset()
GetLootSourceInfo = function() return "Creature-0-1-2-3-4-5" end
ns.DotLearn({ dot = { w = 834.65, font = "F", kinds = { ore = true }, fits = {} } })
Check("a mob's loot: nothing learned", db.minimapDotLearned == "", db.minimapDotLearned)
GetLootSourceInfo = function() return "GameObject-0-1-2-3-4-5" end
ns.DotLearn({ dot = { w = 834.65, font = "F", kinds = { ore = true }, fits = {} } })
Check("a node's loot: learned", db.minimapDotLearned ~= "", db.minimapDotLearned)
GetLootSourceInfo = nil

-- The name beside the minimap: hidden on a pass that didn't ask the reveals
-- (a flight path, the page off, Keep open), kept on one that did.
local function Up(fn, wanted)
	for i = 1, 200 do
		local n, v = debug.getupvalue(fn, i)
		if not n then return nil end
		if n == wanted then return v end
	end
end
local cursor = Up(ns.DotNameUnasked, "cursor")
rawset(Minimap, "IsVisible", function() return true end)
rawset(Minimap, "GetEffectiveAlpha", function() return 1 end)
Reset()
local clock = 100
local realTime = GetTime
GetTime = function() return clock end
db.mouseoverHold = 3
local found = { label = "Copper Vein", at = 100 }
cursor.ShowName(found)
local tip = Up(ns.DotNameUnasked, "shownTip")
Check("the name shown", tip ~= nil and tip:IsShown() == true)
clock = 102.9
cursor.ShowName(found)
Check("2.9 s after the find (Stays after mouseover 3): still shown", tip:IsShown() == true)
clock = 103.1
cursor.ShowName(found)
Check("3.1 s after the find: the name goes (the hold goes on)", tip:IsShown() == false)
db.mouseoverHold = 10
cursor.ShowName(found)
Check("Stays after mouseover 10: shown again at 3.1 s", tip:IsShown() == true)
db.mouseoverHold = 3
clock = 100
cursor.ShowName(found)
GetTime = realTime
cursor.askedAt = 5
ns.DotNameUnasked(5)
Check("a pass that asked: the name kept", tip and tip:IsShown() == true)
ns.DotNameUnasked(6)
Check("a pass that didn't ask (flight, page off): the name hidden", tip and tip:IsShown() == false)


-- A held dot by your filters now (cursor.Held): its Reveal unticked mid-hold
-- lets it go; Name it unticked takes its name (dotname q530f, 2026-12-02).
Reset()
cursor.spot = { name = "a dot on the minimap", dot = One(E("Copper Vein")), at = 0, label = "Copper Vein" }
db.minimapDotNameOff = "Copper Vein"
pcall(cursor.Held, 1)
Check("held, Name it unticked: the name goes", cursor.spot ~= nil and cursor.spot.label == nil,
	cursor.spot and tostring(cursor.spot.label))
db.minimapDotNameOff, db.minimapDotRevealOff = "", "Copper Vein"
pcall(cursor.Held, 1.5)
Check("held, Reveal unticked under a second later: not judged again yet", cursor.spot ~= nil)
local held = cursor.Held(2)
Check("held, Reveal unticked: let go", held == false and cursor.spot == nil, tostring(held))
cursor.spot = { name = "a dot on the minimap", at = 0 }
db.minimapDotRevealOff = "Copper Vein"
pcall(cursor.Held, 3)
Check("held, no name read (names off): not judged, kept", cursor.spot ~= nil)
cursor.spot = nil

-- Your corpse a known spot while dead or a ghost (ns.CorpseSpot, in
-- cursor.Known): the sweep heard its arrow as a dot, run qbb1e 2026-12-02.
local dead = true
local realDead, realDeath, realMap = UnitIsDeadOrGhost, C_DeathInfo, C_Map
UnitIsDeadOrGhost = function() return dead end
C_DeathInfo = { GetCorpseMapPosition = function() return { x = 0.2, y = 0.3 } end }
C_Map = {
	GetBestMapForUnit = function() return 56 end,
	GetPlayerMapPosition = function() return { x = 0.1, y = 0.1 } end,
	-- (World x north, y west: the map position times 1000, continent 0.)
	GetWorldPosFromMapPos = function(_, p) return 0, { x = p.x * 1000, y = p.y * 1000 } end,
}
local corpse = ns.CorpseSpot()
Check("dead: the corpse is a known spot, from you", corpse and corpse.kind == "corpse"
	and math.abs(corpse.north - 100) < 0.01 and math.abs(corpse.west - 200) < 0.01,
	corpse and ("%s %.1f %.1f"):format(corpse.kind, corpse.north, corpse.west))
dead = false
Check("alive: no corpse spot", ns.CorpseSpot() == nil)
dead = true
C_DeathInfo = { GetCorpseMapPosition = function() return nil end }
Check("dead, no corpse marker on this map: none", ns.CorpseSpot() == nil)
C_DeathInfo = { GetCorpseMapPosition = function() error("no") end }
Check("the marker errors: none, no error", ns.CorpseSpot() == nil)
UnitIsDeadOrGhost, C_DeathInfo, C_Map = realDead, realDeath, realMap

-- The names a dot is matched against, kept (run q6853, 2026-12-05: made afresh
-- for every dot heard, every name a new table, 106 KB a second walking): the
-- same list while nothing it's made from changes; afresh once the kinds
-- tracked, the font, or the names you added or learned change, or while herb
-- names are still loading; the same names as made afresh; and the garbage of
-- 100 dots.
do
	Reset()
	local Candidates = ns.DotCandidates
	local realItem = C_Item
	local loading = true
	C_Item = { GetItemNameByID = function(id) if loading then return nil end return "Herb" .. id end,
		RequestLoadItemDataByID = function() end }
	local kinds = { ore = true, herb = true }
	local first = Candidates(kinds, "F")
	Check("herb names loading: made afresh", Candidates(kinds, "F") ~= first)
	loading = false
	local loaded = Candidates(kinds, "F")
	local herbs = 0
	for _, entry in ipairs(loaded) do if entry.kind == "herb" then herbs = herbs + 1 end end
	Check("herb names loaded: in the list", herbs > 0, herbs)
	Check("nothing changed: the same list kept", Candidates({ ore = true, herb = true }, "F") == loaded)
	Check("another font: afresh", Candidates(kinds, "G") ~= loaded)
	local g = Candidates(kinds, "G")
	Check("other kinds tracked: afresh", Candidates({ ore = true }, "G") ~= g)
	local o = Candidates({ ore = true }, "G")
	db.minimapDotAdded = "ore~Shiny Rock"
	local added = Candidates({ ore = true }, "G")
	local found = false
	for _, entry in ipairs(added) do if entry.name == "Shiny Rock" then found = true end end
	Check("a name added: afresh, with it", added ~= o and found)
	db.minimapDotLearned = "ore~Odd Lump~88.5~G"
	local learned = Candidates({ ore = true }, "G")
	found = false
	for _, entry in ipairs(learned) do if entry.name == "Odd Lump" then found = true end end
	Check("a name learned: afresh, with it", learned ~= added and found)
	-- (Kept against afresh: the same names in the same order.)
	ns.perfOld = { dotCandidates = true }
	local fresh = Candidates({ ore = true }, "G")
	ns.perfOld = nil
	local same = #fresh == #learned
	for i = 1, #fresh do if fresh[i].name ~= learned[i].name or fresh[i].kind ~= learned[i].kind then same = false end end
	Check("kept: the same names as made afresh", same, #fresh .. " and " .. #learned)
	local function Kb(old)
		ns.perfOld = old and { dotCandidates = true } or nil
		Candidates({ ore = true }, "G")
		collectgarbage("collect")
		collectgarbage("stop")
		local before = collectgarbage("count")
		for _ = 1, 100 do Candidates({ ore = true }, "G") end
		local kb = (collectgarbage("count") - before) / 100
		collectgarbage("restart")
		ns.perfOld = nil
		return kb
	end
	local oldKb, newKb = Kb(true), Kb(false)
	print(("KB a dot heard: old %.2f, new %.2f"):format(oldKb, newKb))
	Check("kept: under 0.5 KB a dot (the list not made)", newKb < 0.5 and oldKb > 1, ("%.2f, was %.2f"):format(newKb, oldKb))
	C_Item = realItem
	Reset()
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
