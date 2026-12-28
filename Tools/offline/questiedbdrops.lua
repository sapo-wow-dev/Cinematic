-- Quest Vision with only QuestieDB on (offline):
--   python -I Tools/offline/run.py Tools/offline/questiedbdrops.lua < /dev/null
-- The user, 2026-12-28: trolls marked from the first one with Questie's database alone. Its library as the real 1.1.18
-- answers (Quest 2880 wants item 9259, 28 kinds drop it, 2651 one of them: run outside the game that day). Every state:
-- QuestieDB not in, Questie in too, Questie's support off, no library given, the objective open, done, the quest ready;
-- another mob, a friendly NPC, an item near every mob drops, two items, a translated name, its asks counted.
-- luacheck: push ignore 111 112 113 121 122 212
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Login(o)
	o = o or {}
	local s = { now = 100, npc = 2651, asks = 0, objectives = { { type = "item", text = "2/5 Troll Tribal Necklace", finished = false,
		numFulfilled = 2, numRequired = 5 } }, wants = { { 9259, nil, 0 } }, names = { [9259] = "Troll Tribal Necklace", [77] = "Troll Tusk" },
		drops = { [9259] = { 2639, 2651, 2648 }, [77] = { 2651 } } }
	local lib = { Quest = { Get = function(id, key)
		s.asks = s.asks + 1
		return id == 2880 and key == "objectives" and { nil, nil, s.wants } or nil
	end }, Item = { Get = function(id, key) return key == "name" and s.names[id] or key == "npcDrops" and s.drops[id] or nil end } }
	local ns, wow = dofile("Tools/offline/load.lua")("forever", nil, function()
		CinematicDB = { loadVisions = true, questVision = true, addonSupportOff = o.off and { Questie = true } or nil }
		CinematicCharDB = nil
		C_AddOns.IsAddOnLoaded = function(name) return name == "QuestieDB" and not o.none or name == "Questie" and o.questie or false end
		IsAddOnLoaded = C_AddOns.IsAddOnLoaded
		Questie = o.questie and { db = { profile = {} } } or nil
		QuestieLoader = nil
		GetLibQuestieDB = not o.none and function(contract, name)
			assert(contract == 6 and type(name) == "string" and name ~= "")
			if o.refused then return nil, "contract mismatch" end
			return lib
		end or nil
		GetTime = function() return s.now end
		UnitName = function() return "Witherbark Hideskinner" end
		UnitGUID = function() return ("Creature-0-1-2-3-%d-0000000001"):format(s.npc) end
		UnitIsPlayer = function() return false end
		UnitIsDead = function() return false end
		UnitCanAttack = function() return not s.friendly end
		C_TooltipInfo = C_TooltipInfo or {}
		C_TooltipInfo.GetUnit = function() return { lines = { { type = 2, leftText = "Witherbark Hideskinner" } } } end
		C_Item = C_Item or {}
		C_Item.GetItemNameByID = function(id) return s.local_ and s.local_[id] or nil end
		C_QuestLog = C_QuestLog or {}
		C_QuestLog.GetNumQuestLogEntries = function() return 1 end
		C_QuestLog.GetInfo = function() return { questID = 2880, isHeader = false, title = "Troll Necklace Bounty" } end
		C_QuestLog.GetQuestIDForLogIndex = function(i) return i == 1 and 2880 or nil end
		C_QuestLog.GetQuestObjectives = function(id) return id == 2880 and s.objectives or nil end
		C_QuestLog.UnitIsRelatedToActiveQuest = function() return false end
		C_QuestLog.ReadyForTurnIn = function() return s.ready end
		C_QuestLog.IsComplete = function() return s.ready end
		GetQuestLogQuestText = function() return "The foul trolls carry necklaces.", "Bring 5." end
	end)
	s.ns, s.wow = ns, wow
	return s
end
-- luacheck: pop
local function Asked(s) return s.ns.IsQuestMob("target", true) end
local function LogChanged(s)
	Asked(s)
	s.wow.Fire("QUEST_LOG_UPDATE")
end

Check("no QuestieDB: no mark, no error", Asked(Login({ none = true })) == false)
Check("Questie itself in: its database isn't asked", (function() local s = Login({ questie = true }) return Asked(s) == false and s.asks == 0 end)())
Check("Questie's support off: not asked", (function() local s = Login({ off = true }) return Asked(s) == false and s.asks == 0 end)())
Check("no library given (too old or too new): no mark, no error", Asked(Login({ refused = true })) == false)

local s = Login()
Check("the first troll is marked, nothing looted", Asked(s) == true)
local goal = s.ns.QuestMobGoal("target")
Check("its progress is the quest log's", goal and goal.kind == "loot" and goal.quest == 2880 and math.abs(goal.share - 0.4) < 0.001)
s.npc = 2648
Check("another kind that drops it is marked", Asked(s) == true)
s.npc = 9999
Check("a mob that doesn't drop it: no mark", Asked(s) == false)
s.npc, s.friendly = 2651, true
Check("a friendly NPC: no mark", Asked(s) == false)
s.friendly = false
for _ = 1, 5 do LogChanged(s) end
Check("asked once a quest, not again as the log changes", Asked(s) == true and s.asks == 1, s.asks)
s.objectives[1].finished = true
LogChanged(s)
Check("the objective done: no mark", Asked(s) == false)
s.objectives[1].finished, s.ready = false, true
LogChanged(s)
Check("the quest ready to hand in: no mark", Asked(s) == false)

s = Login()
for i = 1, 100 do s.drops[9259][i] = 2650 + i end
Check("100 kinds drop it: still marked", Asked(s) == true)
s = Login()
for i = 1, 101 do s.drops[9259][i] = 2650 + i end
Check("over 100 kinds drop it: left out", Asked(s) == false)

s = Login()
s.wants[2] = { 77, nil, 0 }
s.objectives[2] = { type = "item", text = "1/4 Troll Tusk", finished = false, numFulfilled = 1, numRequired = 4 }
Asked(s)
local one, two = s.ns.QuestMobGoal("target")
Check("two items off one mob: both, each at its own count", one and two and one.share + two.share == 0.65)

s = Login()
s.objectives[1].text, s.local_ = "2/5 Collier tribal troll", { [9259] = "Collier tribal troll" }
Check("a name in another language: by the game's own", Asked(s) == true)
s = Login()
s.wants = nil
Check("a quest it has no items for: no mark, no error", Asked(s) == false)
print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
