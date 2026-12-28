-- Quest Vision asks Questie last (offline):
--   python -I Tools/offline/run.py Tools/offline/questieobjective.lua < /dev/null
-- The user, 2026-12-28: a mob the game and the learned drops say nothing about (Troll Necklace Bounty's trolls) is asked
-- of Questie, which knows its drops: our mark with the quest log's own progress. Every state: Questie not in, off, in;
-- the objective open, done, the quest ready; its own made-up objectives, a mob it doesn't know, a friendly NPC, its mobs
-- learned late, two objectives, its data broken, the three Questie's icons choices. Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Login(loaded, off)
	local s = { now = 100, friendly = false, ready = false, npc = 2651,
		objectives = { { type = "item", text = "2/5 Troll Tribal Necklace", finished = false, numFulfilled = 2, numRequired = 5 } } }
	local tips = { lookupByKey = {} }
	function tips:RegisterObjectiveTooltip(quest, key, objective)
		self.lookupByKey[key] = self.lookupByKey[key] or {}
		self.lookupByKey[key][quest .. " " .. objective.Index] = { questId = quest, objective = objective }
	end
	local plates = { GetIcon = function() return next(tips.lookupByKey) and "loot" or nil end }
	s.tips = tips
	function s.Learn(index, more)
		local objective = { Index = index, Update = function() end }
		for k, v in pairs(more or {}) do objective[k] = v end
		tips:RegisterObjectiveTooltip(2880, "m_2651", objective)
	end
	local ns, wow = dofile("Tools/offline/load.lua")("forever", nil, function()
		CinematicDB = { loadVisions = true, questVision = true, addonSupportOff = off and { Questie = true } or nil }
		CinematicCharDB = nil
		C_AddOns.IsAddOnLoaded = function(name) return name == "Questie" and loaded end
		IsAddOnLoaded = C_AddOns.IsAddOnLoaded
		QuestieLoader = loaded and { ImportModule = function(_, name) return name == "QuestieNameplate" and plates or tips end } or nil
		Questie = loaded and { db = { profile = { nameplateEnabled = true, nameplateTargetFrameEnabled = true } } } or nil
		hooksecurefunc = function(a, b, c)
			local tbl, name, fn = a, b, c
			if type(a) == "string" then tbl, name, fn = _G, a, b end
			local real = tbl[name]
			rawset(tbl, name, function(...)
				local r = real and { real(...) } or {}
				fn(...)
				return unpack(r)
			end)
		end
		GetTime = function() return s.now end
		UnitName = function() return "Witherbark Hideskinner" end
		UnitGUID = function() return ("Creature-0-1-2-3-%d-0000000001"):format(s.npc) end
		UnitIsPlayer = function() return false end
		UnitIsDead = function() return false end
		UnitExists = function() return true end
		IsInInstance = function() return false end
		UnitCanAttack = function() return not s.friendly end
		C_TooltipInfo = C_TooltipInfo or {}
		C_TooltipInfo.GetUnit = function() return { lines = { { type = 2, leftText = "Witherbark Hideskinner" } } } end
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
	if loaded then wow.Fire("ADDON_LOADED", "Questie") end
	s.ns = ns
	return s
end
-- luacheck: pop
local function Asked(s) return s.ns.IsQuestMob("target", true) end

local s = Login(false)
Check("no Questie: no mark, no error", Asked(s) == false)
s = Login(true, true)
s.Learn(1)
Check("Questie's support off: not asked", Asked(s) == false)

s = Login(true)
Check("Questie in, doesn't know the mob: no mark", Asked(s) == false)
s.Learn(1)
Check("Questie knows it: marked", Asked(s) == true)
local goal = s.ns.QuestMobGoal("target")
Check("its progress is the quest log's", goal and goal.kind == "loot" and goal.quest == 2880 and math.abs(goal.share - 0.4) < 0.001,
	goal and goal.share)
s.npc = 9999
Check("another mob: no mark", Asked(s) == false)
s.npc, s.friendly = 2651, true
Check("a friendly NPC: no mark", Asked(s) == false)
s.friendly, s.ready = false, true
Check("the quest ready to hand in: no mark", Asked(s) == false)
s.ready, s.objectives[1].finished = false, true
Check("the objective done: no mark", Asked(s) == false)

for name, more in pairs({ ["a source item"] = { IsSourceItem = true }, ["a required source item"] = { IsRequiredSourceItem = true },
	["one with no Update"] = { Update = false } }) do
	s = Login(true)
	s.Learn(1, more)
	Check(name .. " of its own making: no mark", Asked(s) == false)
end
s = Login(true)
s.Learn(65)
Check("an objective the log hasn't got: no mark", Asked(s) == false)
s.tips.lookupByKey = nil
Check("its list gone (another version): no mark, no error", Asked(s) == false)

s = Login(true)
s.objectives[2] = { type = "monster", text = "1/4 Witherbark Troll slain", finished = false, numFulfilled = 1, numRequired = 4 }
s.Learn(1)
s.Learn(2)
Asked(s)
local one, two = s.ns.QuestMobGoal("target")
Check("two objectives: both, each at its own count", one and two and one.share == 0.25 and two.share == 0.4)

-- (Learned late, as after login: kept answers, not fresh ones.)
s = Login(true)
for _ = 1, 3 do
	s.ns.IsQuestMob("target")
	s.now = s.now + 3
end
s.Learn(1)
s.now = s.now + 2.1
Check("its mobs learned late: marked within seconds, not 30", s.ns.IsQuestMob("target") == true)

for _, mode in ipairs({ "ours", "both", "questie" }) do
	s.ns.db.questVision, s.ns.db.questieIcons = true, mode
	Check(mode .. ": our mark " .. (mode == "questie" and "steps aside" or "shows"),
		s.ns.QuestieMarks("target") == (mode == "questie"))
end
print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
