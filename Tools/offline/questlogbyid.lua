-- Quest log walks by quest ID (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/questlogbyid.lua < /dev/null
-- /perf 2026-12-05: Quest Vision's kill and item names (Visions/QuestMobs.lua
-- KillNames, worked out again at each loot after a quest log change, ~50 KB)
-- and the quest focus's progress scan (Frames.lua, 0.2 s after each
-- QUEST_LOG_UPDATE, ~15 KB) read every log entry with C_QuestLog.GetInfo, a
-- table of ~30 fields each. They now go by GetQuestIDForLogIndex (nil on a
-- header). On a stand-in log (headers, kill, item and done quests, one with
-- a progress bar): the same names, item texts and quests moved on old
-- (ns.perfOld.questLogInfo) and new, GetInfo not asked by the new way, and
-- the garbage of each. Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212
local now = 100
local timers = {}
local calls = { info = 0, id = 0 }
-- (The log: headers and quests; each quest's objectives; done quests.)
local log = {
	{ header = true, title = "Elwynn Forest" },
	{ id = 101, objectives = { { type = "monster", text = "Kobold Vermin slain: 3/10", finished = false, numFulfilled = 3 } } },
	{ id = 102, objectives = { { type = "item", text = "Gold Dust: 1/10", finished = false, numFulfilled = 1 } },
		text = { "Bring me gold dust from the kobolds.", "Gold Dust: 1/10" } },
	{ header = true, title = "Westfall" },
	{ id = 103, objectives = { { type = "monster", text = "Defias Trapper slain: 0/8", finished = false, numFulfilled = 0 },
		{ type = "item", text = "Red Linen Bandana: 6/6", finished = true, numFulfilled = 6 } } },
	{ id = 104, objectives = { { type = "monster", text = "Harvest Watcher slain: 10/10", finished = true, numFulfilled = 10 } } },
	{ id = 105, objectives = { { type = "item", text = "Okra: 2/8", finished = false, numFulfilled = 2 } },
		text = { "Okra grows in the fields.", "Okra: 2/8" } },
}
for _ = 1, 30 do -- (a full log: ~35 entries, as in game)
	log[#log + 1] = { id = 200 + #log, objectives = { { type = "event", text = "Explore", finished = false, numFulfilled = 0 } } }
end
local function Info(i)
	calls.info = calls.info + 1
	local e = log[i]
	if not e then return nil end
	local info = { title = e.title or ("Quest " .. tostring(e.id)), questLogIndex = i, questID = e.header and 0 or e.id,
		isHeader = e.header or false, level = 10, difficultyLevel = 10, suggestedGroup = 0, frequency = 0,
		isCollapsed = false, startEvent = false, isTask = false, isBounty = false, isStory = false, isScaling = false,
		isOnMap = true, hasLocalPOI = false, isHidden = false, isAutoComplete = false, overridesSortOrder = false,
		readyForTranslation = true, campaignID = 0, isLegendarySort = false, isInternalOnly = false, sortAsLocalQuest = false,
		useMinimalHeader = false, isAbandonOnDisable = false, isMeta = false, questClassification = 0 }
	return info
end
local function Objectives(questID)
	for _, e in ipairs(log) do
		if e.id == questID then
			local copy = {}
			for k, o in ipairs(e.objectives) do
				copy[k] = { type = o.type, text = o.text, finished = o.finished, numFulfilled = o.numFulfilled }
			end
			return copy
		end
	end
	return nil
end
local ns, wow = dofile("Tools/offline/load.lua")("forever", nil, function()
	GetTime = function() return now end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + (seconds or 0), fn = fn } end
	C_QuestLog = C_QuestLog or {}
	C_QuestLog.GetNumQuestLogEntries = function() return #log end
	C_QuestLog.GetInfo = Info
	C_QuestLog.GetQuestIDForLogIndex = function(i)
		calls.id = calls.id + 1
		local e = log[i]
		return e and not e.header and e.id or nil
	end
	C_QuestLog.GetQuestObjectives = Objectives
	C_QuestLog.GetTitleForQuestID = function(id)
		for _, e in ipairs(log) do
			if e.id == id then return "Quest " .. tostring(id) end
		end
		return nil
	end
	-- (104 ready to hand in: its lines ignored, its kills not counted.)
	C_QuestLog.ReadyForTurnIn = function(id) return id == 104 end
	C_QuestLog.IsComplete = function() return false end
	C_QuestLog.IsQuestFlaggedCompleted = function() return false end
	GetQuestLogQuestText = function(i)
		local e = log[i]
		if e and e.text then return e.text[1], e.text[2] end
		return "", ""
	end
end)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Fire(event, ...)
	for _, frame in ipairs(wow.frames) do
		if frame._events and frame._events[event] then
			local script = frame:GetScript("OnEvent")
			if script then script(frame, event, ...) end
		end
	end
end
local function Advance(seconds)
	now = now + seconds
	local due = timers
	timers = {}
	for _, t in ipairs(due) do
		if t.at <= now then t.fn() else timers[#timers + 1] = t end
	end
end

-- 1. Quest Vision's names, old and new.
ns.QuestLogItems() -- (its events heard from the first ask, as in game)
local function Names(old)
	ns.perfOld = ns.perfOld or {}
	ns.perfOld.questLogInfo = old or nil
	Fire("QUEST_LOG_UPDATE") -- (the kept names forgotten)
	Advance(0.01)
	calls.info, calls.id = 0, 0
	collectgarbage("collect")
	collectgarbage("stop")
	local kb = collectgarbage("count")
	local text = ns.DescribeQuestKills("target")
	kb = collectgarbage("count") - kb
	collectgarbage("restart")
	return text, calls.info, kb
end
local oldText, oldInfo, oldKB = Names(true)
local newText, newInfo, newKB = Names(false)
print("OLD " .. oldText)
print("NEW " .. newText)
Check("kill and item names the same old and new", oldText == newText)
Check("kill names found", newText:find("Kobold Vermin", 1, true) ~= nil and newText:find("Defias Trapper", 1, true) ~= nil,
	newText)
Check("item names and their quest texts found", newText:find("(2 quest texts)", 1, true) ~= nil, newText)
Check("a quest ready to hand in: its lines ignored, not counted as kills",
	newText:find("kill objectives: Defias Trapper slain, Kobold Vermin slain;", 1, true) ~= nil
	and newText:find("ready to hand in): harvest watcher slain", 1, true) ~= nil, newText)
-- (Quest titles: the plates' and the tooltip cut's lists, Effects.lua and TooltipParts.lua.)
local function Titles(old)
	ns.perfOld.questLogInfo = old or nil
	local names = {}
	for i = 1, C_QuestLog.GetNumQuestLogEntries() do
		local title = ns.LogQuestTitle(i)
		if title then names[#names + 1] = title end
	end
	return table.concat(names, ",")
end
Check("quest titles the same old and new, no headers", Titles(true) == Titles(false)
	and not Titles(false):find("Elwynn", 1, true), Titles(false):sub(1, 60))
Check("GetInfo asked per entry the old way, never the new", oldInfo >= #log and newInfo == 0,
	("old %d, new %d"):format(oldInfo, newInfo))
print(("KB names: old %.2f, new %.2f"):format(oldKB, newKB))
Check("the names' garbage at least halved", newKB * 2 < oldKB, ("%.2f -> %.2f KB"):format(oldKB, newKB))

-- 2. The quest focus's progress scan: the same quests moved on.
local moved = {}
ns.questFocusRecKeys = ns.questFocusRecKeys or function() return "" end
ns.questFocusRec = function(kind, text)
	if kind == "scan" then moved[#moved + 1] = text:match("quest (%d+) moved on") end
end
local function Scan(old)
	ns.perfOld.questLogInfo = old or nil
	for k in pairs(moved) do moved[k] = nil end
	Fire("QUEST_LOG_UPDATE")
	Advance(0.3) -- (the scan, 0.2 s after)
	-- (Progress: 101 up a kill, 105 up an item, 102 the same.)
	log[2].objectives[1].numFulfilled = log[2].objectives[1].numFulfilled + 1
	log[7].objectives[1].numFulfilled = log[7].objectives[1].numFulfilled + 1
	calls.info = 0
	collectgarbage("collect")
	collectgarbage("stop")
	local kb = collectgarbage("count")
	Fire("QUEST_LOG_UPDATE")
	Advance(0.3)
	kb = collectgarbage("count") - kb
	collectgarbage("restart")
	table.sort(moved)
	return table.concat(moved, " "), calls.info, kb
end
local oldMoved, oldScanInfo, oldScanKB = Scan(true)
local newMoved, newScanInfo, newScanKB = Scan(false)
print(("MOVED old [%s], new [%s]"):format(oldMoved, newMoved))
Check("the same quests moved on old and new", oldMoved == newMoved and newMoved == "101 105", newMoved)
Check("the scan asks GetInfo the old way only", oldScanInfo >= #log and newScanInfo == 0,
	("old %d, new %d"):format(oldScanInfo, newScanInfo))
print(("KB scan: old %.2f, new %.2f"):format(oldScanKB, newScanKB))
ns.perfOld.questLogInfo = nil
print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
