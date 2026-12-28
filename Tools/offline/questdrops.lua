-- Quest Vision's backup for mobs whose tooltip has no quest line (offline):
--   python -I Tools/offline/run.py Tools/offline/questdrops.lua < /dev/null
-- The user, 2026-12-28: Troll Necklace Bounty's trolls had no mark. Forever writes "0/5 Troll Tribal Necklace", the
-- count first; KillName (Visions/QuestMobs.lua) read only "Troll Tribal Necklace: 0/5", so no name was ever found and no
-- drop learned. Both wordings here: a troll unmarked, one necklace looted, every troll of that kind marked, no other;
-- a kill objective by name; none left once the objective is done. Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212
local now, item, kill, finished = 100, nil, nil, false
local units = { target = { "Witherbark Hideskinner", 2651, 1 }, focus = { "Witherbark Hideskinner", 2651, 2 },
	mouseover = { "Witherbark Venomblood", 2648, 3 }, softenemy = { "Green Sludge", 2655, 4 } }
local function Guid(unit)
	local u = units[unit]
	return u and ("Creature-0-1-2-3-%d-%010d"):format(u[2], u[3]) or nil
end
local ns, wow = dofile("Tools/offline/load.lua")("forever", nil, function()
	GetTime = function() return now end
	QUEST_MONSTERS_KILLED = "%s slain: %d/%d"
	UnitName = function(unit) return units[unit] and units[unit][1] or nil end
	UnitGUID = Guid
	UnitExists = function(unit) return units[unit] ~= nil end
	UnitIsPlayer = function() return false end
	UnitIsDead = function() return false end
	UnitCanAttack = function() return true end
	C_TooltipInfo = C_TooltipInfo or {}
	C_TooltipInfo.GetUnit = function(unit) return { lines = { { type = 2, leftText = units[unit] and units[unit][1] } } } end
	C_QuestLog = C_QuestLog or {}
	C_QuestLog.GetNumQuestLogEntries = function() return 2 end
	C_QuestLog.GetInfo = function(i) return { questID = 2879 + i, isHeader = false, title = "Quest" } end
	C_QuestLog.GetQuestIDForLogIndex = function(i) return i <= 2 and 2879 + i or nil end
	C_QuestLog.GetQuestObjectives = function(id)
		if id == 2880 then
			return { { type = "item", text = item, finished = finished, numFulfilled = finished and 5 or 0, numRequired = 5 } }
		end
		return { { type = "monster", text = kill, finished = false, numFulfilled = 0, numRequired = 10 } }
	end
	C_QuestLog.UnitIsRelatedToActiveQuest = function() return false end
	C_QuestLog.ReadyForTurnIn = function() return false end
	C_QuestLog.IsComplete = function() return false end
	GetQuestLogQuestText = function() return "The foul trolls sometimes carry tribal necklaces.", "Bring 5 necklaces." end
	GetNumLootItems = function() return 1 end
	GetLootSlotInfo = function() return 1, "Troll Tribal Necklace", 1 end
	GetLootSourceInfo = function() return Guid("target"), 1 end
end)
-- luacheck: pop
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Fire(event)
	for _, frame in ipairs(wow.frames) do
		local script = frame._events and frame._events[event] and frame:GetScript("OnEvent")
		if script then script(frame, event) end
	end
end
local function LogChanged()
	Fire("QUEST_LOG_UPDATE")
	now = now + 60 -- (past every kept no)
end

for _, way in ipairs({ { "count first", "0/5 Troll Tribal Necklace", "0/10 Green Sludge slain", "%s slain: %d/%d" },
	{ "count first, the game's own words too", "0/5 Troll Tribal Necklace", "0/10 Green Sludge slain", "%d/%d %s slain" },
	{ "count last", "Troll Tribal Necklace: 0/5", "Green Sludge slain: 0/10", "%s slain: %d/%d" } }) do
	local name = way[1] .. ": "
	item, kill, finished = way[2], way[3], false
	QUEST_MONSTERS_KILLED = way[4] -- luacheck: ignore 121
	CinematicDB.questDrops = nil -- luacheck: ignore 112 113
	ns.IsQuestMob("target")
	LogChanged()
	Check(name .. "no mark before a necklace is looted", not ns.IsQuestMob("target"))
	Check(name .. "a kill objective's mob by its name", ns.IsQuestMob("softenemy"))
	Fire("LOOT_OPENED")
	local drops = CinematicDB.questDrops -- luacheck: ignore 113
	Check(name .. "the drop is learned", drops and drops[2651] and drops[2651]["Troll Tribal Necklace"] == true)
	now = now + 60
	Check(name .. "that troll is marked", ns.IsQuestMob("target"))
	Check(name .. "another of its kind is marked", ns.IsQuestMob("focus"))
	Check(name .. "a kind not looted yet is not", not ns.IsQuestMob("mouseover"))
	local goal = ns.QuestMobGoal("target")
	Check(name .. "its mark is a loot one, for that quest", goal and goal.kind == "loot" and goal.quest == 2880)
	finished = true
	item = item:gsub("0/5", "5/5")
	LogChanged()
	Check(name .. "five looted: no mark", not ns.IsQuestMob("target"))
end
print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
