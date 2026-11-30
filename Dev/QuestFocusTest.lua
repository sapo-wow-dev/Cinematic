-- /cine debug questfocus: one run recording the Quest tracker page's "Show
-- just that quest" (Frames.lua's quest reveal and ns.QuestFocusTick) while
-- you quest for 4 minutes: every quest event, each quest the log scan saw
-- move on (tracked or not), each reveal (for which quest, the tracker's alpha
-- then, whether focus took), why focus let go, what kept the tracker up each
-- pass (on change), the tracker's shape (its sections and the quest IDs in
-- them) at the start and after each reveal, your settings and the other
-- addons' trackers. A screenshot 1.5 s after each reveal.
--
-- /cine debug questfocus height: can the game's tracker be given room to
-- draw every tracked quest for a reveal? Out of combat: its height fields and
-- methods, then A (its Edit Mode height raised, its update called) and B (the
-- frame made taller, its update called), each counted (quests drawn), shot
-- and put back; whether its fields are still secure; then 3 minutes of play
-- (fights too) watching for blocked actions the tries may have left.
--
-- A kit test (Dev/TestKit.lua), into CinematicDB.questFocusLog. Steps:
--   1 record  (questfocus) 4 minutes of questing recorded (PASS: a reveal
--             seen)
--   2 height  (questfocus height) A and B tried and put back, hands off
--             (PASS: the tracker's fields still secure)
--   3 play    (questfocus height) 3 minutes of play, blocked actions logged
--             (PASS: none)
-- Plain questfocus runs 1, questfocus height 2 and 3 (step numbers pick
-- any). Dev copy only (CinematicDev.toc).
local _, ns = ...

local LENGTH = 240 -- seconds
local MAX_LINES, MAX_SHOTS = 4000, 15
local HEIGHT_PLAY = 180
local BIG = 3000

local active -- { r, last, shots, lines, reveals }: the recording going

function ns.questFocusRecKeys(set)
	local keys = {}
	for key in pairs(set or {}) do keys[#keys + 1] = tostring(key) end
	table.sort(keys)
	return #keys > 0 and table.concat(keys, ",") or "none"
end

local function Height(r) return (r.arg or ""):find("height") ~= nil end
local function Numbered(r) return (" " .. (r.arg or "") .. " "):find("%s%d+%s") ~= nil end

local function Add(r, text)
	if active then
		if active.lines >= MAX_LINES then return end
		active.lines = active.lines + 1
	end
	r:Log(text)
end

local function Shown(frame)
	if type(frame) ~= "table" or not frame.IsShown then return "none" end
	local okShown, shown = pcall(frame.IsShown, frame)
	local okAlpha, alpha = pcall(frame.GetEffectiveAlpha, frame)
	return ("shown %s, alpha %s"):format(okShown and tostring(shown) or "?",
		okAlpha and type(alpha) == "number" and ("%.2f"):format(alpha) or "?")
end

local function Watched(id)
	local log = C_QuestLog
	if type(id) ~= "number" or not (log and log.GetQuestWatchType) then return "?" end
	local ok, watch = pcall(log.GetQuestWatchType, id)
	return ok and tostring(watch) or "error"
end

-- The game tracker's sections and the quest IDs in each one's usedBlocks.
local function Shape(r, why)
	local tracker = _G.ObjectiveTrackerFrame
	Add(r, ("shape (%s): ObjectiveTrackerFrame %s, modules %s, Header %s"):format(why, Shown(tracker),
		tracker and type(tracker.modules) == "table" and #tracker.modules or "no",
		tracker and Shown(tracker.Header) or "none"))
	if type(tracker) ~= "table" then return end
	local sections = type(tracker.modules) == "table" and tracker.modules or { tracker:GetChildren() }
	for i, section in ipairs(sections) do
		local okName, name = pcall(section.GetName, section)
		local line = ("  section %d %s: %s"):format(i, okName and tostring(name) or "?", Shown(section))
		if type(section.usedBlocks) == "table" then
			local ids = {}
			for template, blocks in pairs(section.usedBlocks) do
				if type(blocks) == "table" then
					for id in pairs(blocks) do
						ids[#ids + 1] = ("%s(%s, watch %s)"):format(tostring(id), type(id), Watched(id))
					end
				else
					ids[#ids + 1] = "template " .. tostring(template) .. " not a table"
				end
			end
			line = line .. ", blocks: " .. (#ids > 0 and table.concat(ids, " ") or "none")
		else
			line = line .. ", no usedBlocks"
		end
		Add(r, line)
	end
	local log = C_QuestLog
	if log and log.GetNumQuestWatches then
		local ok, count = pcall(log.GetNumQuestWatches)
		Add(r, "  quest watches: " .. (ok and tostring(count) or "error"))
	end
end

-- Frames.lua's quest reveal tells us each thing it does (ns.questFocusRec).
local function Record(kind, text)
	local rec = active
	if not rec then return end
	-- (Each pass's state: only when it changes.)
	if kind == "tick" or kind == "why" or kind == "standin" then
		if rec.last[kind] == text then return end
		rec.last[kind] = text
	end
	Add(rec.r, kind .. ": " .. text)
	if kind == "reveal" then
		rec.reveals = rec.reveals + 1
		C_Timer.After(0.6, function() if active == rec then Shape(rec.r, "0.6 s after reveal") end end)
		if rec.shots < MAX_SHOTS then
			rec.shots = rec.shots + 1
			local number = rec.shots
			C_Timer.After(1.5, function()
				if active == rec then
					pcall(Screenshot)
					Add(rec.r, ("screenshot %d (1.5 s after that reveal): WoWScrnShot_%s"):format(number,
						date("%m%d%y_%H%M%S")))
				end
			end)
		end
	end
end

-- (The height test's reads.)
local function Blocks()
	local section = _G.QuestObjectiveTracker
	local count = 0
	if type(section) == "table" and type(section.usedBlocks) == "table" then
		for _, blocks in pairs(section.usedBlocks) do
			if type(blocks) == "table" then
				for _ in pairs(blocks) do count = count + 1 end
			end
		end
	end
	return count
end

local function Fields(r, name, object)
	if type(object) ~= "table" then
		r:Log(name .. ": none")
		return
	end
	local out = {}
	for key, value in pairs(object) do
		if type(key) == "string" and (key:find("Height") or key:find("Layout") or key:find("Update")
			or key:find("Max") or key:find("Avail") or key:find("Size") or key:find("Dirty")) then
			out[#out + 1] = key .. "=" .. (type(value) == "function" and "fn" or tostring(value))
		end
	end
	table.sort(out)
	r:Log(name .. ": " .. (#out > 0 and table.concat(out, ", ") or "nothing matching"))
end

local function Measure(r, why)
	local tracker = _G.ObjectiveTrackerFrame
	local okH, height = pcall(tracker.GetHeight, tracker)
	local okT, top = pcall(tracker.GetTop, tracker)
	local okB, bottom = pcall(tracker.GetBottom, tracker)
	local watches = C_QuestLog and C_QuestLog.GetNumQuestWatches and C_QuestLog.GetNumQuestWatches()
	r:Log(("%s: height %s, top %s, bottom %s, editModeHeight %s, quests drawn %d of %s watched"):format(why,
		okH and tostring(height) or "?", okT and tostring(top) or "?", okB and tostring(bottom) or "?",
		tostring(tracker.editModeHeight), Blocks(), tostring(watches)))
end

local function Update(r, why)
	local tracker = _G.ObjectiveTrackerFrame
	local tries = {
		{ "ObjectiveTrackerFrame:UpdateHeight", tracker.UpdateHeight, tracker },
		{ "ObjectiveTrackerFrame:Update", tracker.Update, tracker },
		{ "ObjectiveTrackerManager:UpdateAll", _G.ObjectiveTrackerManager and _G.ObjectiveTrackerManager.UpdateAll,
			_G.ObjectiveTrackerManager },
		{ "ObjectiveTracker_Update", _G.ObjectiveTracker_Update },
	}
	local done = {}
	for _, try in ipairs(tries) do
		if type(try[2]) == "function" then
			local ok, err = pcall(try[2], try[3])
			done[#done + 1] = try[1] .. (ok and " ok" or (" error " .. tostring(err)))
		end
	end
	r:Log(why .. " update: " .. (#done > 0 and table.concat(done, "; ") or "no update function found"))
end

-- Whether the tracker's fields are still the game's own; true when all are.
local function Secure(r, why)
	local tracker = _G.ObjectiveTrackerFrame
	local out, all = {}, true
	for _, key in ipairs({ "editModeHeight", "UpdateHeight", "Update" }) do
		local ok, secure, taint = pcall(issecurevariable, tracker, key)
		if ok and not secure then all = false end
		out[#out + 1] = ("%s %s%s"):format(key, ok and (secure and "secure" or "TAINTED") or "?",
			ok and taint and (" by " .. tostring(taint)) or "")
	end
	r:Log(why .. " secure: " .. table.concat(out, ", "))
	return all, table.concat(out, ", ")
end

local blockWatch -- (blocked actions, the height test's play)

ns.TestKit.Define({
	name = "questfocus",
	key = "questFocus",
	title = "Quest focus test",
	about = "the Quest tracker's Show just that quest while you quest 4 min (height: the tracker's height tries, 2 3)",
	needs = "Quests in your tracker with mobs to kill for them",
	settings = { "questRevealOnProgress", "questRevealOnAccept", "questRevealOnScenario", "questRevealOnlyThat",
		"questRevealCollapse", "questProgressCalm", "questAcceptCalm", "questRevealTime", "calmTime" },
	files = { "Frames.lua", "UI/QuestStandIn.lua" },
	context = function()
		local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
		return ("Quest tracker page on %s; addons: Questie %s (Questie_BaseFrame %s), EllesmereUI tracker %s, addon tracker up %s")
			:format(tostring(ns.PageOn and ns.PageOn("handleQuests")), tostring(loaded and loaded("Questie")),
			Shown(_G.Questie_BaseFrame), Shown(_G.EUI_CustomQuestTracker),
			tostring(ns.QuestTrackerOfAddonUp and ns.QuestTrackerOfAddonUp()))
	end,
	putBack = function()
		active = nil
		ns.questFocusRec = nil
		if blockWatch then blockWatch:UnregisterAllEvents() end
		return "the recording stopped"
	end,
	steps = {
		{ key = "record", title = "4 minutes of questing recorded", seconds = LENGTH, run = function(r)
			if Height(r) and not Numbered(r) then return r:Skip("questfocus height: the height steps only") end
			active = { r = r, last = {}, shots = 0, lines = 0, reveals = 0 }
			local rec = active
			Shape(r, "start")
			ns.questFocusRec = Record
			local stopAt = GetTime() + LENGTH
			r:WaitFor("Kill mobs for a quest in your tracker (one not in it too, if you can). Don't hover the tracker.",
				{ seconds = LENGTH, check = function() return GetTime() >= stopAt end })
			ns.questFocusRec = nil
			Shape(r, "end")
			active = nil
			r:Verdict(rec.reveals > 0, ("%d reveal(s) seen, %d screenshot(s), %d line(s)"):format(rec.reveals, rec.shots,
				rec.lines))
		end },
		{ key = "height", title = "the tracker's height: A and B tried, put back", seconds = 9, handsOff = true,
			run = function(r)
				if not Height(r) and not Numbered(r) then return r:Skip("questfocus height runs this") end
				local tracker = _G.ObjectiveTrackerFrame
				if type(tracker) ~= "table" then return r:Skip("no game quest tracker") end
				if InCombatLockdown() then return r:Skip("in a fight: out of combat first") end
				Fields(r, "ObjectiveTrackerFrame", tracker)
				Fields(r, "ObjectiveTrackerManager", _G.ObjectiveTrackerManager)
				Fields(r, "QuestObjectiveTracker", _G.QuestObjectiveTracker)
				Secure(r, "before")
				Measure(r, "before")
				r:Prompt("Tracker height test: stand still, out of combat. Don't touch the tracker (hands off).", nil, 9, nil,
					true)
				local savedEdit, savedHeight = tracker.editModeHeight, tracker:GetHeight()
				-- (The tracker shown fully for the test, to see it.)
				local savedAlpha = tracker:GetAlpha()
				local broke = false
				local function Step(delay, fn)
					if broke then return end
					r:Sleep(delay)
					if InCombatLockdown() then
						r:Log("combat started: steps skipped, put back")
						tracker.editModeHeight = savedEdit
						pcall(tracker.SetHeight, tracker, savedHeight)
						broke = true
						return
					end
					local ok, err = pcall(fn)
					if not ok then r:Log("step error: " .. tostring(err)) end
				end
				local function Snap(label)
					pcall(Screenshot)
					r:Log(("screenshot %s: WoWScrnShot_%s"):format(label, date("%m%d%y_%H%M%S")))
				end
				Step(1, function()
					tracker:SetAlpha(1)
					Snap("1: as it is")
					if type(savedEdit) == "number" then
						tracker.editModeHeight = BIG
						Update(r, "A (editModeHeight " .. BIG .. ")")
					else
						r:Log("A skipped: no editModeHeight")
					end
				end)
				Step(1.5, function()
					Measure(r, "A")
					tracker:SetAlpha(1)
					Snap("2: A")
					tracker.editModeHeight = savedEdit
					Update(r, "A put back")
				end)
				Step(1.5, function()
					Measure(r, "A put back")
					tracker:SetHeight(BIG)
					Update(r, "B (SetHeight " .. BIG .. ")")
				end)
				Step(1.5, function()
					Measure(r, "B")
					tracker:SetAlpha(1)
					Snap("3: B")
					tracker:SetHeight(savedHeight)
					Update(r, "B put back")
				end)
				Step(1.5, function()
					Measure(r, "B put back")
					tracker:SetAlpha(savedAlpha)
					Snap("4: put back")
				end)
				if broke then return r:Skip("a fight started: A / B cut short, put back") end
				local secure, text = Secure(r, "after")
				r:Verdict(secure, "the tracker's fields after the tries: " .. text)
			end },
		{ key = "play", title = "3 minutes of play, blocked actions logged", seconds = HEIGHT_PLAY, run = function(r)
			if not Height(r) and not Numbered(r) then return r:Skip("questfocus height runs this") end
			local blocked = 0
			blockWatch = blockWatch or CreateFrame("Frame")
			for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do blockWatch:RegisterEvent(event) end
			blockWatch:SetScript("OnEvent", function(_, event, addon, action)
				blocked = blocked + 1
				r:Log(("%s: %s %s (in combat %s)"):format(event, tostring(addon), tostring(action), tostring(InCombatLockdown())))
			end)
			local stopAt = GetTime() + HEIGHT_PLAY
			r:WaitFor("Play 3 min: fight, use a quest item if you have one. Blocked actions get logged.",
				{ seconds = HEIGHT_PLAY, check = function() return GetTime() >= stopAt end })
			blockWatch:UnregisterAllEvents()
			r:Verdict(blocked == 0, ("%d blocked action(s) while you played"):format(blocked))
		end },
	},
})
