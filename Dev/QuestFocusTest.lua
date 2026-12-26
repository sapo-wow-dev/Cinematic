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
local unforce -- (the pace step's hold on the other frames, let go)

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

local function Search(r) return (r.arg or ""):find("search") ~= nil end

-- (The search step's reads: each drawn quest block's alpha, by quest ID, from every
-- section's usedBlocks; Steps.Num keeps a secret one out.)
local function BlockAlphas()
	local out, count = {}, 0
	local tracker = _G.ObjectiveTrackerFrame
	if type(tracker) ~= "table" or type(tracker.modules) ~= "table" then return out, 0 end
	for _, section in ipairs(tracker.modules) do
		if type(section) == "table" and type(section.usedBlocks) == "table" then
			for _, group in pairs(section.usedBlocks) do
				if type(group) == "table" then
					for id, block in pairs(group) do
						if type(id) == "number" and type(block) == "table" and block.GetAlpha then
							local ok, alpha = pcall(block.GetAlpha, block)
							alpha = ok and ns.TestSteps.Num(alpha) or nil
							if alpha then out[id] = alpha count = count + 1 end
						end
					end
				end
			end
		end
	end
	return out, count
end

local function SearchLine(alphas, set)
	local parts = {}
	for id, alpha in pairs(alphas) do
		parts[#parts + 1] = ("%d%s=%.2f"):format(id, set[id] and "*" or "", alpha)
	end
	table.sort(parts)
	return table.concat(parts, " ")
end

-- (Our list of matches, UI/QuestSearch.lua: the quest IDs on its rows, and whether it shows.)
local function Listed()
	local list = ns.QuestSearchList and ns.QuestSearchList()
	local ids, count = {}, 0
	if not (list and list.frame:IsVisible()) then return ids, 0, false, list end
	for i = 1, list.count do
		ids[list.rows[i].questID] = true
		count = count + 1
	end
	return ids, count, true, list
end

-- (The game's quest blocks still to be seen.)
local function StillUp()
	local up, high = 0, 0
	for _, alpha in pairs((BlockAlphas())) do
		high = math.max(high, alpha)
		if alpha >= 0.05 then up = up + 1 end
	end
	return up, high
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

-- A quest of the log that isn't tracked: its id and name. Every quest tracked: one
-- that isn't the arrow's, with the id and watch type to track again (the caller
-- untracks it and puts it back). Nil: none could be had.
local function Untracked(log)
	local id, name, retrack, retype
	for i = 1, log.GetNumQuestLogEntries() do
		local info = log.GetInfo(i)
		local qid = info and not info.isHeader and info.questID
		if type(qid) == "number" and not (issecretvalue and issecretvalue(qid)) and not info.isHidden
			and not info.isTask and log.GetQuestWatchType(qid) == nil
			and type(info.title) == "string" and not (issecretvalue and issecretvalue(info.title)) then
			return qid, info.title
		end
	end
	if log.GetNumQuestWatches and log.RemoveQuestWatch and log.AddQuestWatch then
		local arrow = _G.C_SuperTrack and _G.C_SuperTrack.GetSuperTrackedQuestID
		local pointed = arrow and arrow()
		for i = 1, log.GetNumQuestWatches() do
			local qid = log.GetQuestIDForQuestWatchIndex(i)
			local title = qid and log.GetTitleForQuestID(qid)
			if type(qid) == "number" and qid ~= pointed and type(title) == "string"
				and not (issecretvalue and (issecretvalue(qid) or issecretvalue(title))) then
				id, name, retrack, retype = qid, title, qid, log.GetQuestWatchType(qid)
				break
			end
		end
	end
	return id, name, retrack, retype
end

-- (Steps pace and alone: the others fading back as Just that quest ends, with
-- the action bars fading beside them or kept down. Alone, the frames pass
-- counted as settled and they came back in a few jumps: offline
-- questfocuspacematrix.lua, 2026-12-26.)
local function Pace(r, beside)
	if not ((r.arg or ""):find(beside and "pace" or "alone") or Numbered(r)) then return r:Skip("questfocus " .. (beside and "pace" or "alone") .. " runs this") end
	local Steps = ns.TestSteps
	local tracker = _G.ObjectiveTrackerFrame
	if not (tracker and ns.TestQuestReveal and ns.FrameForcedTarget) then return r:Skip("no quest tracker here") end
	if InCombatLockdown() then return r:Skip("in a fight: out of combat first") end
	if not ns.PageOn("handleQuests") then return r:Skip("Quest tracker page off") end
	local ids = {}
	for id in pairs((BlockAlphas())) do ids[#ids + 1] = id end
	table.sort(ids)
	if #ids < 2 then return r:Skip(("%d quest(s) drawn in the tracker: two or more first"):format(#ids)) end
	if not Steps.Cine(r, true) then return end
	r:Set("questRevealOnProgress", true)
	r:Set("questRevealOnlyThat", true)
	r:Set("questRevealCollapse", false)
	r:Set("questProgressCalm", false)
	r:Set("questRevealTime", 30)
	-- (A reveal still up, the step before's 30 s one: ended, or the tracker never hides. Run q303f.)
	if ns.QuestSearchBoxHold then ns.QuestSearchBoxHold(false) end
	r:Prompt("Hands off, mouse away from the tracker: it shows one quest, then all of them.", nil, 15, nil, true)
	-- (The action bars down and up as their keys would, Keybinds page: plain fades, which the passes in
	-- between carry. Every frame at once, the minimap and others that can't go on alone kept whole passes
	-- running and the case was never reached, run qa2d6.)
	local forced
	local was, wasOn = ns.FrameForcedTarget, ns.frameForceOn
	local function Hook(entry, target)
		if forced and entry.group == "bars" then return forced end
		return was(entry, target)
	end
	unforce = function()
		if ns.FrameForcedTarget == Hook then ns.FrameForcedTarget, ns.frameForceOn = was, wasOn end
		if ns.QuestSearchBoxHold then ns.QuestSearchBoxHold(false) end
		ns.framesWake = "test"
	end
	ns.FrameForcedTarget, ns.frameForceOn = Hook, true
	forced, ns.framesWake = 0, "test"
	r:WaitStable(function()
		local alpha = Steps.Num(tracker:GetAlpha())
		return alpha and alpha < 0.05
	end, 2, 12)
	local before = Steps.Num(tracker:GetAlpha())
	if not before or before >= 0.05 then
		unforce()
		return r:Skip("the tracker did not fade (alpha " .. Steps.Show(before) .. ")")
	end
	ns.TestQuestReveal(ids[1])
	r:Sleep(3)
	-- (The lowest of the other quests' blocks.)
	local function Others()
		local low
		for id, alpha in pairs((BlockAlphas())) do
			if id ~= ids[1] then low = math.min(low or alpha, alpha) end
		end
		return low
	end
	local shownAlpha, low = Steps.Num(tracker:GetAlpha()), Others()
	if not (shownAlpha and shownAlpha > 0.9 and low and low < 0.1) then
		unforce()
		return r:Fail(("quest %d not shown alone: tracker alpha %s, others %s"):format(ids[1],
			Steps.Show(shownAlpha), Steps.Show(low)))
	end
	local fade = ns.FadeInTime()
	r:Set("questRevealOnlyThat", false)
	if beside then forced = 1 end -- (else the bars stay down: nothing fades but the other quests)
	ns.framesWake = "test"
	local from, took, stepped, line, most = GetTime(), nil, false, {}, 0
	while GetTime() - from < 6 do
		r:Sleep(0.1)
		stepped = stepped or ns.framesFadeOnly == true
		most = math.max(most, #ns.FadingFramesList())
		low = Others()
		line[#line + 1] = ("%.1f=%s"):format(GetTime() - from, low and ("%.2f"):format(low) or "?")
		if low and low >= 0.95 then took = GetTime() - from break end
	end
	unforce()
	r:Log("others' lowest alpha by seconds: " .. table.concat(line, " ")
		.. ("; other frames fading: %d at most, steps in between ran %s"):format(most, tostring(stepped)))
	if beside and not stepped then
		return r:Skip("the passes in between never ran: the case was not reached")
	end
	r:Verdict(took ~= nil and took <= fade + 0.6, ("others back in %s, fade %.2f s, %s")
		:format(took and ("%.2f s"):format(took) or "more than 6 s", fade,
		beside and "frames fading beside them" or "nothing made to fade beside them"))
end

ns.TestKit.Define({
	name = "questfocus",
	key = "questFocus",
	title = "Quest focus test",
	about = "the Quest tracker's Show just that quest while you quest 4 min (height: the tracker's height tries, 2 3; search: the Quest Log's search box, hands off, 4, and the box on the tracker's header and its list, two clicks and a few letters, 5; its background and text size, hands off, 7; a quest you aren't tracking found, hands off, 8: questfocus all; the Other quests section under the tracker, hands off, 9: questfocus others)",
	needs = "Quests in your tracker with mobs to kill for them (search: 2 or more quests in the tracker, out of combat; retail: a Campaign one and a Quests one)",
	gamepad = false, -- (every step looks at the tracker and the map with the mouse)
	settings = { "questRevealOnProgress", "questRevealOnAccept", "questRevealOnScenario", "questRevealOnlyThat",
		"questRevealCollapse", "questProgressCalm", "questAcceptCalm", "questRevealTime", "calmTime", "questSearch",
		"questSearchBox", "questSearchKeepOpen", "questSearchAll", "questOthers", "questOthersCollapsed",
		"handleQuests" },
	files = { "Frames.lua", "UI/QuestStandIn.lua", "UI/QuestSearch.lua" },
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
		if unforce then unforce() end
		if ns.QuestSearchRefresh then ns.QuestSearchRefresh() end -- (the header box, as the settings say)
		if blockWatch then blockWatch:UnregisterAllEvents() end
		return "the recording stopped"
	end,
	steps = {
		{ key = "record", title = "4 minutes of questing recorded", seconds = LENGTH, run = function(r)
			if Search(r) and not Numbered(r) then return r:Skip("questfocus search: the search step only") end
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
		-- Self-running, hands off (the user, 2026-12-17: the tracker follows the Quest Log's search box,
		-- Tools/quest-tracker-search-plan.md): CineMode on, Follow the quest log search on, the Quest Log
		-- opened, the box set to the first watched quest's name, the tracker's blocks read (the match
		-- up, the rest faded), shot, the box emptied (all back), then typed again and the map closed
		-- (the game clears the box: the search must end). Out of combat, 2 watched quests.
		{ key = "search", title = "the tracker follows the Quest Log's search box", seconds = 40, handsOff = true,
			run = function(r)
			if not Search(r) and not Numbered(r) then return r:Skip("questfocus search runs this") end
			local Steps = ns.TestSteps
			local log, tracker, scroll = C_QuestLog, _G.ObjectiveTrackerFrame, _G.QuestScrollFrame
			local OpenQuestLog, WorldMapFrame = _G.OpenQuestLog, _G.WorldMapFrame
			if not (log and log.GetNumQuestWatches and tracker and scroll and scroll.SearchBox and ns.QuestSearchMatches
				and OpenQuestLog and WorldMapFrame) then
				return r:Skip("no quest watches API, tracker, Quest Log search box or ns.QuestSearchMatches here")
			end
			if InCombatLockdown() then return r:Skip("in a fight: out of combat first") end
			local watched = {}
			for i = 1, log.GetNumQuestWatches() do
				local id = log.GetQuestIDForQuestWatchIndex(i)
				local title = id and log.GetTitleForQuestID(id)
				if type(id) == "number" and type(title) == "string" and not (issecretvalue and issecretvalue(title)) then
					watched[#watched + 1] = { id = id, title = title }
				end
			end
			if #watched < 2 then return r:Skip(("%d watched quest(s): two or more in the tracker first"):format(#watched)) end
			if not Steps.Cine(r, true) then return end
			r:Set("questSearchBox", true)
			r:Set("questSearch", true)
			local word = watched[1].title
			local set = ns.QuestSearchMatches(word)
			if not set then return r:Fail("no match set for " .. word) end
			local inSet, notInSet = 0, 0
			for _, q in ipairs(watched) do
				if set[q.id] then inSet = inSet + 1 else notInSet = notInSet + 1 end
			end
			r:Log(("search text %q: %d of %d watched quests match"):format(word, inSet, #watched))
			if inSet == 0 or notInSet == 0 then
				return r:Skip("the first quest's name matches none or all of the watched quests: nothing to tell apart")
			end
			OpenQuestLog()
			local box = scroll.SearchBox
			local till = GetTime() + 5
			while not box:IsVisible() and GetTime() < till do r:Sleep(0.25) end
			r:Log(("quest log open: box visible %s, map maximized %s, tracker shown %s, tracker alpha %s"):format(
				tostring(box:IsVisible()), tostring(WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized()),
				tostring(tracker:IsShown()), Steps.Show(Steps.Num(tracker:GetAlpha()))))
			if not box:IsVisible() then return r:Fail("the Quest Log's search box never showed") end

			box:SetText(word)
			r:Sleep(0.5) -- (OnTextChanged runs next frame; the game's quests are faded at once)
			local up, high = StillUp()
			local ids, count, shown = Listed()
			local missing = 0
			for _, q in ipairs(watched) do
				if set[q.id] and not ids[q.id] then missing = missing + 1 end
			end
			r:Verdict(ns.questSearchOn == true and shown and count > 0 and missing == 0 and up == 0,
				("typed %q: search on %s; list shown %s, %d row(s), %d match(es) missing; %d game block(s) still up (highest %.2f)")
				:format(word, tostring(ns.questSearchOn), tostring(shown), count, missing, up, high))
			r:Shot("typed: the list with the quest log open")

			box:SetText("")
			r:Sleep(0.5)
			local after = BlockAlphas()
			local min, max = 1, 0
			for _, alpha in pairs(after) do min, max = math.min(min, alpha), math.max(max, alpha) end
			r:Log("emptied: blocks: " .. SearchLine(after, set))
			r:Shot("emptied: the tracker with the quest log open")
			local _, _, stillShown = Listed()
			r:Verdict(ns.questSearchOn == false and max - min < 0.05 and not stillShown,
				("emptied: search on %s, block alphas %.2f to %.2f, list shown %s"):format(tostring(ns.questSearchOn), min, max,
				tostring(stillShown)))

			-- (The game clears the box when the map closes: the search must end with it.)
			box:SetText(word)
			r:Sleep(1)
			local was = ns.questSearchOn
			HideUIPanel(WorldMapFrame)
			r:Sleep(2.5)
			r:Verdict(was == true and ns.questSearchOn == false,
				("map closed: search was %s, now %s; the box says %s"):format(tostring(was), tostring(ns.questSearchOn),
				Steps.Show(box:GetText())))
		end },
		-- (The box on the tracker's header, Tools/quest-tracker-search-plan.md part 2: faded it
		-- takes no clicks; opened it holds the tracker and its header up; typed it filters, the
		-- quests under the header; Escape ends it. Then the player does it once for real.)
		{ key = "box", title = "the search box on the tracker's header", seconds = 40, run = function(r)
			if not Search(r) and not Numbered(r) then return r:Skip("questfocus search runs this") end
			local Steps = ns.TestSteps
			local log, tracker = C_QuestLog, _G.ObjectiveTrackerFrame
			local header = tracker and tracker.Header
			if not (log and log.GetNumQuestWatches and header and ns.QuestSearchBar) then
				return r:Skip("no quest watches API, tracker header or ns.QuestSearchBar here")
			end
			if InCombatLockdown() then return r:Skip("in a fight: out of combat first") end
			local word
			for i = 1, log.GetNumQuestWatches() do
				local id = log.GetQuestIDForQuestWatchIndex(i)
				local title = id and log.GetTitleForQuestID(id)
				if type(title) == "string" and not (issecretvalue and issecretvalue(title)) then word = title break end
			end
			if not word then return r:Skip("no watched quest: one in the tracker first") end
			if not Steps.Cine(r, true) then return end
			r:Set("questSearch", false)
			r:Set("questSearchBox", true)
			ns.QuestSearchRefresh()
			local bar = ns.QuestSearchBar()
			if not bar then
				return r:Fail("no box made (Quest tracker page on " .. tostring(ns.PageOn("handleQuests")) .. ")")
			end
			local function Alpha(frame) return Steps.Show(Steps.Num(frame:GetAlpha())) end
			r:Prompt("Hands off: the tracker fades, then its search box is tried.", nil, 8, nil, true)
			r:WaitStable(function() local alpha = Steps.Num(tracker:GetAlpha()) return alpha and alpha < 0.05 end, 2, 15)
			local faded = Steps.Num(tracker:GetAlpha())
			if faded and faded < 0.05 then
				r:Verdict(not bar.button:IsMouseClickEnabled(), ("faded: tracker alpha %.2f, magnifier takes clicks %s")
					:format(faded, tostring(bar.button:IsMouseClickEnabled())))
			else
				r:Log("tracker did not fade (alpha " .. Alpha(tracker) .. "): the faded click check not made")
			end

			bar.button:Click()
			r:Sleep(2)
			r:Verdict(bar.box:IsShown() and bar.box:HasFocus() and (Steps.Num(tracker:GetAlpha()) or 0) > 0.9,
				("opened: box shown %s, cursor in it %s, tracker alpha %s, header alpha %s"):format(
				tostring(bar.box:IsShown()), tostring(bar.box:HasFocus()), Alpha(tracker), Alpha(header)))
			r:Shot("box open and empty", { behind = header })

			bar.box:SetText(word)
			r:Sleep(0.5)
			local set = ns.QuestSearchMatches(word) or {}
local _, count, shown, list = Listed()
			local up, high = StillUp()
			r:Log(("typed %s: rows %d, game blocks: %s"):format(word, count, SearchLine((BlockAlphas()), set)))
			r:Verdict(ns.questSearchOn == true and shown and count > 0 and up == 0 and (Steps.Num(header:GetAlpha()) or 0) > 0.9,
				("typed: search on %s, list shown %s with %d row(s), %d game block(s) still up (highest %.2f), header alpha %s")
				:format(tostring(ns.questSearchOn), tostring(shown), count, up, high, Alpha(header)))
			r:Shot("typed: the list of matches under the box", { behind = list and list.frame or tracker })

			-- (Each row's round icon against the one on the game's own block.)
			local function Compare(what)
				local same, other = 0, {}
				local quests, differ = 0, {}
				local function Said(text, dash, tick) -- (one line: its words, dash and tick)
					return ("%s%s%s"):format(dash and "- " or "", tostring(text), tick and " [tick]" or "")
				end
				local function Shown(region) return region and region:IsShown() and true or false end
				local function SameLines(row, block)
					local theirs, ours = {}, {}
					for _, line in pairs(type(block.usedLines) == "table" and block.usedLines or {}) do
						local text = line.Text and line.Text:GetText()
						if type(text) == "string" and not (issecretvalue and issecretvalue(text)) then
							theirs[#theirs + 1] = Said(text, Shown(line.Dash), Shown(line.Icon))
						end
					end
					for i, text in ipairs(row.lines) do
						if text:IsShown() then ours[#ours + 1] = Said(text:GetText(), Shown(row.dashes[i]), Shown(row.checks[i])) end
					end
					table.sort(theirs)
					table.sort(ours)
					local a, b = table.concat(ours, " / "), table.concat(theirs, " / ")
					if a == b then quests = quests + 1
					else differ[#differ + 1] = ("quest %d ours {%s} game's {%s}"):format(row.questID, a, b) end
				end
				local levels, wrong = 0, {}
				local titles, unlike = 0, {}
				local sized, sizes = 0, {}
				local function Size(text) local _, size = text:GetFont() return size and math.floor(size * 10 + 0.5) / 10 end
				local function Lead(text) -- ("[44] " before a name, without color codes)
					if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return "unreadable" end
					return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")):match("^%[%d+%+?%]") or "none"
				end
				local function Art(region)
					local atlas = region and region.GetAtlas and region:GetAtlas()
					return type(atlas) == "string" and atlas:lower() or "none"
				end
				for i = 1, count do
					local row = list.rows[i]
					for _, section in ipairs(type(tracker.modules) == "table" and tracker.modules or {}) do
						for _, blocks in pairs(type(section.usedBlocks) == "table" and section.usedBlocks or {}) do
							local block = type(blocks) == "table" and blocks[row.questID]
							if type(block) == "table" then SameLines(row, block) end
							local poi = type(block) == "table" and block.poiButton
							if type(block) == "table" and block.HeaderText then
								local ourSize, itsSize = Size(row.title), Size(block.HeaderText)
								if ourSize and ourSize == itsSize then sized = sized + 1
								else sizes[#sizes + 1] = ("quest %d ours %s, game's %s"):format(row.questID,
									tostring(ourSize), tostring(itsSize)) end
								-- (The whole title, color codes and tag and all.)
								local mine, its = row.title:GetText(), block.HeaderText:GetText()
								if type(its) == "string" and not (issecretvalue and issecretvalue(its)) then
									if mine:lower() == its:lower() then titles = titles + 1
									else unlike[#unlike + 1] = ("quest %d ours %s, game's %s"):format(row.questID,
										(mine:gsub("|", "||")), (its:gsub("|", "||"))) end
								end
								local ours, theirs = Lead(row.title:GetText()), Lead(block.HeaderText:GetText())
								if ours == theirs then levels = levels + 1
								else wrong[#wrong + 1] = ("quest %d ours %s, game's %s"):format(row.questID, ours, theirs) end
							end
							if poi then
								local ours = Art(row.disc) .. " + " .. Art(row.mark)
								local theirs = Art(poi.NormalTexture) .. " + " .. Art(poi.Display and poi.Display.Icon)
								if ours == theirs then same = same + 1
								else other[#other + 1] = ("quest %d ours %s, game's %s"):format(row.questID, ours, theirs) end
							end
						end
					end
				end
				r:Verdict(same > 0 and #other == 0, (what .. ": row icons: %d the same as the game's, %d not %s")
					:format(same, #other, table.concat(other, "; ")))
				r:Verdict(quests > 0 and #differ == 0, (what .. ": rows' lines: %d the same as the game's, %d not %s")
					:format(quests, #differ, table.concat(differ, "; ")))
				r:Verdict(levels > 0 and #wrong == 0, (what .. ": row levels: %d the same as the game's, %d not %s")
					:format(levels, #wrong, table.concat(wrong, "; ")))
				r:Verdict(titles > 0 and #unlike == 0, (what .. ": row titles with color and tag: %d the same as the game's, %d not %s")
					:format(titles, #unlike, table.concat(unlike, "; ")))
				r:Verdict(sized > 0 and #sizes == 0, (what .. ": row title size: %d the same as the game's, %d not %s")
					:format(sized, #sizes, table.concat(sizes, "; ")))
			end
			Compare("one match")

			-- (A watched quest from each area of the tracker, retail's Campaign apart from Quests.)
			local watchType, areas = log.GetQuestWatchType, 0
			for i, section in ipairs(type(tracker.modules) == "table" and tracker.modules or {}) do
				local name = Steps.Show(section.headerText or i)
				local id, title
				for _, blocks in pairs(type(section.usedBlocks) == "table" and section.usedBlocks or {}) do
					for blockID in pairs(blocks) do
						local t = type(blockID) == "number" and watchType and watchType(blockID) ~= nil
							and log.GetTitleForQuestID(blockID)
						if type(t) == "string" and not (issecretvalue and issecretvalue(t)) then id, title = blockID, t end
					end
				end
				if id then
					areas = areas + 1
					bar.box:SetText(title)
					r:Sleep(0.5)
					local ids, rows, listUp = Listed()
					up = StillUp()
					r:Verdict(listUp and ids[id] == true and up == 0, ("%s area: its quest listed %s (%d row(s)), %d game block(s) still up")
						:format(name, tostring(ids[id] == true), rows, up))
					r:Shot("searched in the " .. name .. " area", { behind = list and list.frame or tracker })
				end
			end
			r:Log(("areas with a watched quest: %d"):format(areas))

			-- (Many matches: a letter most quests have, to see the list's length and its "+N".)
			bar.box:SetText("e")
			r:Sleep(0.5)
			_, count = Listed()
			Compare("many matches")
			r:Log(("'e': %d row(s), more line %s, list height %s, header bottom %s"):format(count,
				Steps.Show(list and list.more:IsShown() and list.more:GetText() or "none"),
				Steps.Show(list and Steps.Num(list.frame:GetHeight())), Steps.Show(Steps.Num(header:GetBottom()))))
			r:Shot("many matches", { behind = list and list.frame or tracker })

			bar.box:SetText("zzzz")
			r:Sleep(0.5)
			_, count, shown = Listed()
			up = StillUp()
			r:Verdict(shown and count == 0 and list.none:IsShown() and up == 0,
				("no match: list shown %s, %d row(s), %d game block(s) still up"):format(tostring(shown), count, up))
			r:Shot("no match", { behind = tracker })

			-- (A row's click opens the quest's details, as the tracker's own name click does:
			-- an addon asking for the map, so the step's blocked count is the answer.)
			bar.box:SetText(word)
			r:Sleep(0.5)
			local row = list and list.count > 0 and list.rows[1]
			if row then
				row:Click()
				r:Sleep(1.5)
				local details = _G.QuestMapFrame and _G.QuestMapFrame.DetailsFrame
				r:Verdict(_G.WorldMapFrame:IsShown() and details and details:IsShown() and details.questID == row.questID,
					("row clicked (by the test): map shown %s, details shown %s, of quest %s (wanted %d)"):format(
					tostring(_G.WorldMapFrame:IsShown()), tostring(details and details:IsShown()),
					Steps.Show(details and details.questID), row.questID))
				r:Shot("row clicked: the quest's details")
				HideUIPanel(_G.WorldMapFrame)
				r:Sleep(0.5)
			else
				r:Fail("no row to click")
			end

			bar.box:GetScript("OnEscapePressed")(bar.box)
			r:Sleep(0.5)
			local low, top, after = 1, 0, 0
			for _, alpha in pairs((BlockAlphas())) do low, top, after = math.min(low, alpha), math.max(top, alpha), after + 1 end
			local _, _, stillShown = Listed()
			r:Verdict(not bar.box:IsShown() and not stillShown and ns.questSearchOn == false and top - low < 0.05,
				("Escape: box shown %s, list shown %s, search on %s, %d block(s) alpha %.2f to %.2f"):format(
				tostring(bar.box:IsShown()), tostring(stillShown), tostring(ns.questSearchOn), after, low, top))

			-- (Keep open off: left with text in it, the tracker fades as usual, still filtered.)
			r:Set("questSearchKeepOpen", false)
			bar.button:Click()
			bar.box:SetText("e")
			bar.box:SetFocus()
			r:Sleep(0.5)
			bar.box:ClearFocus()
			r:Prompt("Hands off, mouse away from the tracker: it fades with the search still on.", nil, 15, nil, true)
			r:WaitStable(function()
				local alpha = Steps.Num(tracker:GetAlpha())
				return alpha and alpha < 0.05
			end, 1, 15)
			local gone = Steps.Num(tracker:GetAlpha())
			local first = list and list.rows[1]
			r:Verdict(gone and gone < 0.05 and ns.questSearchOn == true and bar.box:GetText() == "e" and first ~= nil
				and not first:IsMouseClickEnabled() and not bar.box:IsMouseClickEnabled(),
				("Keep open off, box left: tracker alpha %s, search on %s, a row takes clicks %s, the box %s"):format(
				Steps.Show(gone), tostring(ns.questSearchOn), tostring(first and first:IsMouseClickEnabled()),
				tostring(bar.box:IsMouseClickEnabled())))
			r:Set("questSearchKeepOpen", true)
			ns.QuestSearchRefresh()
			r:Sleep(1.5)
			local up2 = Steps.Num(tracker:GetAlpha())
			r:Verdict(up2 and up2 > 0.95, ("Keep open ticked again: tracker alpha %s"):format(Steps.Show(up2)))
			bar.box:GetScript("OnEscapePressed")(bar.box)
			r:Sleep(0.5)

			-- (The real thing: a click, keys, a click on a row and Escape.)
			local typed, since, strays = nil, nil, {}
			local function Mouse()
				local frame = list and list.frame
				if not (frame and frame:IsVisible() and frame:IsMouseOver() and GetMouseFoci) then return end
				local focus = GetMouseFoci()[1]
				local at = focus
				while at and at ~= frame and at.GetParent do at = at:GetParent() end
				if focus and at ~= frame and focus ~= bar.box then
					strays[Steps.Show(focus.GetDebugName and focus:GetDebugName())] = true
				end
			end
			r:WaitFor("Click the magnifier, type a few letters of one quest, then hold the mouse on a listed quest.", {
				check = function()
					Mouse()
					local text = bar.box:IsShown() and bar.box:GetText() or ""
					if text ~= "" and text ~= typed then typed, since = text, GetTime() end
					if since == nil or GetTime() - since < 2 or not list then return false end
						for _, row in ipairs(list.rows) do -- (on a quest, not a gap)
							if row:IsVisible() and row:IsMouseOver() then return true end
						end
						return false
				end })
			_, count, shown = Listed()
			up = StillUp()
			local stray = next(strays)
			r:Verdict(shown and up == 0 and not stray, ("by hand, typed %q: %d row(s), %d game block(s) still up, under the mouse %s")
				:format(tostring(typed), count, up, stray and ("the game's " .. stray) or "only ours"))
			-- (Lit as the tracker lights a quest: the unfinished lines white.)
			local lit, seen = true, {}
			for _, row in ipairs(list and list.rows or {}) do
				if row:IsVisible() and row:IsMouseOver() then
					for i, tone in ipairs(row.tones) do
						local red, green, blue = row.lines[i]:GetTextColor()
						seen[#seen + 1] = ("%s %.2f %.2f %.2f"):format(tone, red, green, blue)
						if tone == "Normal" and green < 0.95 then lit = false end
					end
				end
			end
			r:Verdict(#seen > 0 and lit, "by hand: the quest under the mouse lit: " .. table.concat(seen, ", "))
			r:Shot("by hand: typed, the mouse on the list", { behind = list and list.frame or tracker })
			local map, opened = _G.WorldMapFrame, false
			r:WaitFor("Click that quest, close the map, click in the box and press Escape.", {
				check = function()
					if map:IsShown() then opened = true end
					return opened and not map:IsShown() and not bar.box:IsShown()
				end })
			r:Verdict(opened and ns.questSearchOn == false,
				("by hand: the click opened the map %s, closed with Escape, search on %s"):format(tostring(opened),
				tostring(ns.questSearchOn)))
		end },
		-- (Self-running: the Quest Tracker's QoL tab in each switch state, the user, 2026-12-19.)
		{ key = "menu", title = "the Quest Tracker's QoL tab", seconds = 25, handsOff = true, run = function(r)
			if not Search(r) and not Numbered(r) and not (r.arg or ""):find("menu") then
				return r:Skip("questfocus menu runs this")
			end
			if not (_G.QuestScrollFrame and ns.OpenOptions and _G.SettingsPanel) then return r:Skip("no QoL tab here") end
			if InCombatLockdown() then return r:Skip("in a fight: out of combat first") end
			local L = ns.L
			local names = { L["Search box in quest tracker"], L["Include untracked quests"],
				L["Keep open while filtered"], L["Follow the quest log search"],
				L["Other quests in quest tracker"], L["Start collapsed"] }
			-- (The boxes on screen, by their labels.)
			local function Find(frame, found)
				local text = frame.Text or frame.text
				if frame.GetChecked and text and text.GetText and frame:IsVisible() then
					for i, name in ipairs(names) do
						if text:GetText() == name then found[i] = frame end
					end
				end
				for _, child in ipairs({ frame:GetChildren() }) do
					if not (child.IsForbidden and child:IsForbidden()) then Find(child, found) end
				end
				return found
			end
			-- (Box, page, Other quests: the sub options grey with their own box.)
			local states = { { "box off", false, true, false }, { "box on", true, true, true },
				{ "page off", true, false, true } }
			for _, state in ipairs(states) do
				r:Set("questSearchBox", state[2])
				r:Set("handleQuests", state[3])
				r:Set("questOthers", state[4])
				local ok, err = pcall(ns.OpenOptions, "Quest QoL")
				r:Sleep(1)
				local found, hit = Find(_G.SettingsPanel, {}), {}
				for i = 1, 6 do
					if found[i] then
						for _, other in ipairs(r:Overlaps(found[i], _G.SettingsPanel)) do hit[#hit + 1] = other end
					end
				end
				local seen = found[1] and found[2] and found[3] and found[4] and found[5] and found[6]
				local live = state[2] and state[3]
				local greys = seen and (found[2]:IsEnabled() and true or false) == live
					and (found[3]:IsEnabled() and true or false) == live
					and (found[4]:IsEnabled() and true or false) == live
					and (found[6]:IsEnabled() and true or false) == (state[3] and state[4])
				if state[3] then
					r:Verdict(ok and seen and greys and #hit == 0, ("%s: opened %s, six boxes %s, sub options %s, over them %s")
						:format(state[1], tostring(ok or err), tostring(seen and true or false),
						greys and "right" or "wrong", #hit == 0 and "nothing" or table.concat(hit, ", ")))
				else
					r:Log(("%s: opened %s, six boxes %s"):format(state[1], tostring(ok or err), tostring(seen and true or false)))
				end
				r:Shot("QoL tab, " .. state[1], { behind = _G.SettingsPanel })
			end
			r:Set("handleQuests", true)
			HideUIPanel(_G.SettingsPanel)
		end },
		-- (Self-running, hands off: the list's background and text against the tracker's own,
		-- the user's shots 2026-12-20: the Edit Mode opacity was lost in a search. The opacity
		-- and the text size are set on the widgets alone, as Edit Mode would, and put back.)
		{ key = "look", title = "the search list keeps the tracker's background and text size", seconds = 20,
			handsOff = true, run = function(r)
			if not ((r.arg or ""):find("look") or Search(r) or Numbered(r)) then return r:Skip("questfocus look runs this") end
			local Steps = ns.TestSteps
			local log, tracker = C_QuestLog, _G.ObjectiveTrackerFrame
			local slice, font = tracker and tracker.NineSlice, _G.ObjectiveTrackerLineFont
			if not (log and log.GetNumQuestWatches and slice and font and ns.QuestSearchBar) then
				return r:Skip("no quest watches API, tracker background or line font here")
			end
			if InCombatLockdown() then return r:Skip("in a fight: out of combat first") end
			local word
			for i = 1, log.GetNumQuestWatches() do
				local id = log.GetQuestIDForQuestWatchIndex(i)
				local title = id and log.GetTitleForQuestID(id)
				if type(title) == "string" and not (issecretvalue and issecretvalue(title)) then word = title break end
			end
			if not word then return r:Skip("no watched quest: one in the tracker first") end
			if not Steps.Cine(r, true) then return end
			r:Set("questSearchBox", true)
			ns.QuestSearchRefresh()
			local bar = ns.QuestSearchBar()
			if not bar then return r:Fail("no box made") end
			local alpha, object = Steps.Num(slice.cinematicOwnAlpha or slice:GetAlpha()), font:GetFontObject()
			if not (alpha and object) then return r:Skip("the background's alpha or the font unreadable") end
			unforce = function()
				unforce = nil
				slice:SetAlpha(alpha)
				font:SetFontObject(object)
				bar.box:GetScript("OnEscapePressed")(bar.box)
			end
			r:Prompt("Hands off: the search's background and text size are tried.", nil, 15, nil, true)
			slice:SetAlpha(0.7)
			bar.button:Click()
			r:Sleep(1.5)
			r:Shot("look 1: the tracker itself, background at 70%")

			-- (The panel's sides against the game's background's, its end under the last row.)
			local function Judge(what, size)
				local list = ns.QuestSearchList()
				local panel = list and list.backing
				if not (panel and panel:IsVisible() and list.count > 0) then
					return r:Fail(what .. ": no background of ours up (rows " .. tostring(list and list.count) .. ")")
				end
				local row = list.rows[list.count]
				local function Off(a, b) a, b = Steps.Num(a), Steps.Num(b) return a and b and a - b end
				local left, right = Off(panel:GetLeft(), slice:GetLeft()), Off(panel:GetRight(), slice:GetRight())
				local under = not list.more:IsShown() and Off(row:GetBottom(), panel:GetBottom())
				local _, drawn = list.rows[1].title:GetFont()
				drawn = Steps.Num(drawn)
				r:Verdict(Off(panel:GetAlpha(), 0.7) and math.abs(panel:GetAlpha() - 0.7) < 0.01
					and (Steps.Num(slice:GetAlpha()) or 1) < 0.01 and left and math.abs(left) < 1 and right
					and math.abs(right) < 1 and (under == false or under and math.abs(under - 10) < 1)
					and (not size or drawn and math.abs(drawn - size) < 0.5),
					("%s: ours at alpha %s, the game's %s, sides off %s / %s, ends %s under the last row, title size %s")
					:format(what, Steps.Show(Steps.Num(panel:GetAlpha())), Steps.Show(Steps.Num(slice:GetAlpha())),
					Steps.Show(left), Steps.Show(right), Steps.Show(under or nil), Steps.Show(drawn)))
			end
			bar.box:SetText(word)
			r:Sleep(1)
			Judge("one match")
			r:Shot("look 2: one match, the same background")
			bar.box:SetText("")
			font:SetFontObject("ObjectiveTrackerFont20")
			bar.box:SetText(word)
			r:Sleep(1)
			Judge("text size 20", 20)
			r:Shot("look 3: text size 20")
			unforce()
			r:Sleep(0.5)
		end },
		-- (Self-running, hands off: a quest of the log that isn't tracked, searched for by its name:
		-- listed under the Not tracked line with Include untracked quests on, not with it off.
		-- Asked by name: questfocus all.)
		{ key = "all", title = "the search finds a quest you aren't tracking", seconds = 20,
			handsOff = true, run = function(r)
			if not ((r.arg or ""):find("all") or Numbered(r)) then return r:Skip("questfocus all runs this") end
			local Steps = ns.TestSteps
			local log = C_QuestLog
			if not (log and log.GetNumQuestLogEntries and log.GetInfo and log.GetQuestWatchType and ns.QuestSearchBar) then
				return r:Skip("no quest log API or search box here")
			end
			if InCombatLockdown() then return r:Skip("in a fight: out of combat first") end
			local id, name, retrack, retype = Untracked(log)
			if not id then return r:Skip("every quest in your log is tracked, and none could be untracked here") end
			r:Log(("an untracked quest: %d, %s%s"):format(id, name, retrack and " (untracked by this step)" or ""))
			if not Steps.Cine(r, true) then return end
			if retrack then
				unforce = function()
					unforce = nil
					log.AddQuestWatch(retrack, retype)
				end
				log.RemoveQuestWatch(retrack)
				r:Sleep(1)
				r:Log("still watched after untracking it: " .. tostring(log.GetQuestWatchType(retrack) ~= nil))
			end
			r:Set("questSearchBox", true)
			r:Set("questSearchAll", true)
			ns.QuestSearchRefresh()
			local bar = ns.QuestSearchBar()
			if not bar then return r:Fail("no box made") end
			local undo = unforce
			unforce = function()
				unforce = nil
				bar.box:GetScript("OnEscapePressed")(bar.box)
				if undo then undo() end
			end
			r:Prompt("Hands off: the search looks for a quest you aren't tracking.", nil, 15, nil, true)
			bar.button:Click()
			bar.box:SetText(name)
			r:Sleep(1.5)
			local function Listed()
				local list = ns.QuestSearchList()
				local found = false
				for i = 1, list and list.count or 0 do
					if list.rows[i].questID == id then found = true end
				end
				return found, list
			end
			local found, list = Listed()
			r:Verdict(found and list.sep:IsShown(),
				("Include untracked on: %s listed %s, the Not tracked line %s"):format(name, tostring(found),
				tostring(list and list.sep:IsShown())))
			r:Shot("all 1: the untracked quest, under its line")
			r:Set("questSearchAll", false)
			ns.QuestSearchRefresh()
			r:Sleep(1)
			found, list = Listed()
			r:Verdict(not found and not list.sep:IsShown(),
				("Include untracked off: %s listed %s"):format(name, tostring(found)))
			r:Shot("all 2: off, nothing for it")
			unforce()
			r:Sleep(0.5)
		end },
		-- (Self-running, hands off: the Other quests section under the tracker: an untracked quest listed
		-- in it, under the tracker's own card and on screen, folded by its header, Start collapsed, and
		-- gone with the switch off. Asked by name: questfocus others.)
		{ key = "others", title = "the Other quests section under the tracker", seconds = 25,
			handsOff = true, run = function(r)
			if not ((r.arg or ""):find("others") or Numbered(r)) then return r:Skip("questfocus others runs this") end
			local Steps = ns.TestSteps
			local log, tracker = C_QuestLog, _G.ObjectiveTrackerFrame
			if not (log and log.GetNumQuestLogEntries and log.GetInfo and log.GetQuestWatchType and ns.QuestOthers
				and tracker and tracker.GetBottom) then
				return r:Skip("no quest log API or tracker here")
			end
			if InCombatLockdown() then return r:Skip("in a fight: out of combat first") end
			local id, name, retrack, retype = Untracked(log)
			if not id then return r:Skip("every quest in your log is tracked, and none could be untracked here") end
			r:Log(("an untracked quest: %d, %s%s"):format(id, name, retrack and " (untracked by this step)" or ""))
			-- (CineMode off: the tracker is up as a player sees it. run qa03f, with it on, shot a faded
			-- tracker and the section with it: nothing but the dark backing in both shots.)
			if not Steps.Cine(r, false) then return end
			if retrack then
				unforce = function()
					unforce = nil
					log.AddQuestWatch(retrack, retype)
				end
				log.RemoveQuestWatch(retrack)
				r:Sleep(1)
			end
			local undo = unforce
			unforce = function()
				unforce = nil
				if undo then undo() end
				ns.QuestSearchRefresh()
			end
			r:Set("questOthers", true)
			r:Set("questOthersCollapsed", false)
			r:Set("handleQuests", true)
			r:Prompt("Hands off: the Other quests section under the tracker.", nil, 20, nil, true)
			ns.QuestSearchRefresh()
			r:Sleep(1.5)
			local section = ns.QuestOthers()
			if not (section and section.shown) then
				r:Verdict(false, "Other quests on: the section is not up (" .. tostring(section and section.total) .. " listed)")
				return unforce()
			end
			local function Listed()
				for i = 1, section.count do
					if section.rows[i].questID == id then return section.rows[i] end
				end
			end
			local row = Listed()
			-- (Where it is: under the tracker's own card, on the screen.)
			-- (Under where the quests end: the content's bottom, found from the tracker's modules, else its frame's.)
			local top = Steps.Num(section.frame:GetTop())
			local base = Steps.Num(section.edge) or Steps.Num(tracker:GetBottom())
			r:Log(("the quests end at %s (%s), the tracker's frame at %s"):format(Steps.Show(Steps.Num(section.edge)),
				section.edge and "from its modules" or "not found: the frame's bottom", Steps.Show(Steps.Num(tracker:GetBottom()))))
			local gap = top and base and base - top
			-- (Beside the tracker, its top is the tracker's, not 16 under its bottom: only "below" has a gap.)
			if section.side == "left" then gap = 0 end
			-- (Seen: the tracker and the section both drawn at an alpha above 0.)
			local seen = Steps.Num(tracker:GetEffectiveAlpha())
			local sees = Steps.Num(section.frame:GetEffectiveAlpha())
			-- (Its rows stay above the action bars' art: 150 or more from the screen's end.)
			local lowest = Steps.Num(section.rows[section.count] and section.rows[section.count]:GetBottom())
			r:Verdict(row ~= nil and gap ~= nil and gap >= 0 and (section.side == "left" or gap < 40) and lowest ~= nil and lowest >= 150 and seen ~= nil
				and seen > 0 and sees ~= nil and sees > 0,
				("on: %s listed %s, %d of %d rows, %s of the tracker (%s), its lowest row %s from the screen's end, alpha %s / %s")
				:format(name, tostring(row ~= nil), section.count, section.total, section.side or "?", Steps.Show(gap),
				Steps.Show(lowest), Steps.Show(seen), Steps.Show(sees)))
			r:Shot("others 1: the section under the tracker", { behind = { tracker, section.frame } })
			-- (Its own header folds it.)
			section.head:Click()
			r:Sleep(0.5)
			r:Verdict(section.collapsed and section.count == 0 and section.shown,
				("a click on the header folds it: %d rows, header shown %s"):format(section.count, tostring(section.shown)))
			r:Shot("others 2: folded", { behind = { tracker, section.frame } })
			section.head:Click()
			r:Sleep(0.5)
			r:Verdict(not section.collapsed and section.count > 0, ("and again: %d rows"):format(section.count))
			r:Set("questOthersCollapsed", true)
			ns.QuestSearchRefresh()
			r:Sleep(0.5)
			r:Verdict(section.collapsed and section.count == 0, "Start collapsed on: folded")
			r:Set("questOthersCollapsed", false)
			ns.QuestSearchRefresh()
			r:Set("questOthers", false)
			ns.QuestSearchRefresh()
			r:Sleep(0.5)
			r:Verdict(not section.shown and not section.frame:IsShown(), "switch off: the section is gone")
			unforce()
			r:Sleep(0.5)
		end },
		-- (Self-running, hands off, a PROBE: how the game's quest blocks are laid out, against our search
		-- rows (with objectives) and the Other quests rows (names only): sizes, offsets, gaps between
		-- quests, and how many quests there are against the room. Nothing asserted: the numbers say what
		-- to match. Asked by name: questfocus match.)
		{ key = "match", title = "probe: the game's quest blocks against our rows", seconds = 40,
			handsOff = true, run = function(r)
			if not ((r.arg or ""):find("match") or Numbered(r)) then return r:Skip("questfocus match runs this") end
			local Steps = ns.TestSteps
			local log, tracker = C_QuestLog, _G.ObjectiveTrackerFrame
			if not (log and log.GetNumQuestLogEntries and log.GetInfo and ns.QuestOthers and tracker and tracker.modules) then
				return r:Skip("no quest log API or tracker here")
			end
			if InCombatLockdown() then return r:Skip("in a fight: out of combat first") end
			if not Steps.Cine(r, false) then return end
			local Num, Show = Steps.Num, Steps.Show
			local function Sub(a, b) a, b = Num(a), Num(b) return a and b and math.floor((a - b) * 10 + 0.5) / 10 or nil end
			local function Size(text)
				local ok, _, size = pcall(text.GetFont, text)
				return ok and size and math.floor(size * 10 + 0.5) / 10 or nil
			end
			local function FontName(text)
				local ok, name = pcall(text.GetFont, text)
				return ok and type(name) == "string" and (name:match("[^\\/]+$") or name) or "nil"
			end
			-- (One quest's look, offsets from its own top left: the name, its first two lines, the round icon.)
			local function Look(what, frame, title, lines, icon)
				local left, top = Num(frame:GetLeft()), Num(frame:GetTop())
				local function Off(region)
					if not (region and region.GetLeft) then return "nil" end
					return ("(%s,%s)"):format(Show(Sub(region:GetLeft(), left)), Show(Sub(top, region:GetTop())))
				end
				local out = {}
				out[#out + 1] = ("%s: height %s width %s"):format(what, Show(Num(frame:GetHeight())), Show(Num(frame:GetWidth())))
				if title then
					out[#out + 1] = ("title at %s, %s %s, text %sx%s"):format(Off(title), FontName(title), Show(Size(title)),
						Show(Num(title:GetStringWidth())), Show(Num(title:GetStringHeight())))
				end
				for i = 1, math.min(#lines, 2) do
					local text, dash = lines[i].text, lines[i].dash
					out[#out + 1] = ("line %d at %s, dash at %s, %s %s, %sx%s, %q"):format(i, Off(text), Off(dash), FontName(text),
						Show(Size(text)), Show(Num(text:GetStringWidth())), Show(Num(text:GetStringHeight())),
						Show((text:GetText() or ""):sub(1, 24)))
				end
				if icon then
					out[#out + 1] = ("icon at %s, size %sx%s"):format(Off(icon), Show(Num(icon:GetWidth())), Show(Num(icon:GetHeight())))
				end
				r:Log(table.concat(out, " | "))
				-- (Absolute: where its name starts, and the gap from the name to its first line.)
				return title and Num(title:GetLeft()), title and lines[1] and Sub(title:GetBottom(), lines[1].text:GetTop())
			end
			local game, mine, other = {}, {}, {}
			-- (The game's blocks, in screen order, with the gap from each one's bottom to the next one's top.)
			local blocks = {}
			for _, module in ipairs(tracker.modules) do
				for _, group in pairs(type(module.usedBlocks) == "table" and module.usedBlocks or {}) do
					for id, block in pairs(type(group) == "table" and group or {}) do
						if type(block) == "table" and block.HeaderText and block.IsShown and block:IsShown() and Num(block:GetTop()) then
							blocks[#blocks + 1] = { id = id, block = block, top = Num(block:GetTop()) }
						end
					end
				end
			end
			table.sort(blocks, function(a, b) return a.top > b.top end)
			r:Log(("the game's tracker: %d quest block(s) shown"):format(#blocks))
			for i = 1, math.min(#blocks, 7) do
				local block = blocks[i].block
				local lines = {}
				for _, line in pairs(type(block.usedLines) == "table" and block.usedLines or {}) do
					if line.Text and Num(line.Text:GetTop()) then lines[#lines + 1] = { text = line.Text, dash = line.Dash } end
				end
				table.sort(lines, function(a, b) return Num(a.text:GetTop()) > Num(b.text:GetTop()) end)
				local at, toLine = Look("game block " .. i .. " (quest " .. tostring(blocks[i].id) .. ")", block, block.HeaderText,
					lines, block.poiButton or block.Icon)
				if i == 1 then game.left, game.toLine = at, toLine end
				local nextBlock = blocks[i + 1] and blocks[i + 1].block
				if nextBlock then
					game.gap = game.gap or Sub(block:GetBottom(), nextBlock:GetTop())
					-- (Two lines or more: the gap between them, seen once.)
					if #lines >= 2 and not game.between then
						game.between = Sub(lines[1].text:GetBottom(), lines[2].text:GetTop())
					end
					r:Log(("  gap from its bottom to the next block's top: %s; line-to-line gaps: %s"):format(
						Show(Sub(block:GetBottom(), nextBlock:GetTop())),
						(function()
							local gaps = {}
							for j = 1, #lines - 1 do gaps[#gaps + 1] = Show(Sub(lines[j].text:GetBottom(), lines[j + 1].text:GetTop())) end
							if #lines > 0 then gaps[#gaps + 1] = "title->line1 " .. Show(Sub(block.HeaderText:GetBottom(), lines[1].text:GetTop())) end
							return table.concat(gaps, ", ")
						end)()))
				end
			end
			-- (Our search list with objectives: a letter most quests have.)
			r:Set("handleQuests", true)
			ns.QuestSearchRefresh()
			local bar = ns.QuestSearchBar()
			if bar then
				bar.button:Click()
				r:Sleep(1)
				bar.box:SetText("e")
				r:Sleep(1)
				local _, count, shown, list = Listed()
				r:Log(("our search list: shown %s, %d row(s)"):format(tostring(shown), count))
				for i = 1, math.min(count, 4) do
					local row = list.rows[i]
					local lines = {}
					for j, text in ipairs(row.lines) do
						if text:IsShown() then lines[#lines + 1] = { text = text, dash = row.dashes[j] } end
					end
					local at, toLine = Look("our list row " .. i, row, row.title, lines, row.disc)
					if i == 1 then mine.left, mine.toLine = at, toLine end
					local nextRow = list.rows[i + 1]
					if nextRow and i < count then
						mine.gap = mine.gap or Sub(row:GetBottom(), nextRow:GetTop())
						if #lines >= 2 and not mine.between then mine.between = Sub(lines[1].text:GetBottom(), lines[2].text:GetTop()) end
						r:Log(("  gap to the next row: %s"):format(Show(Sub(row:GetBottom(), nextRow:GetTop()))))
					end
				end
				r:Shot("match 1: our search list", { behind = { tracker, list.frame } })
				bar.box:SetText("")
				bar.box:ClearFocus()
				r:Sleep(0.5)
				bar.button:Click()
				r:Sleep(0.5)
			else
				r:Log("no search box made")
			end
			-- (The Other quests rows now: names only.)
			local id, _, retrack, retype = Untracked(log)
			if id then
				if retrack then
					unforce = function() unforce = nil log.AddQuestWatch(retrack, retype) end
					log.RemoveQuestWatch(retrack)
					r:Sleep(1)
				end
				local undo = unforce
				unforce = function() unforce = nil if undo then undo() end ns.QuestSearchRefresh() end
				r:Set("questOthers", true)
				r:Set("questOthersCollapsed", false)
				ns.QuestSearchRefresh()
				r:Sleep(1.5)
				local section = ns.QuestOthers()
				if section and section.shown then
					r:Log(("Other quests: %d of %d rows, %s the tracker, header %sx%s"):format(section.count, section.total,
						tostring(section.side), Show(Num(section.head:GetWidth())), Show(Num(section.head:GetHeight()))))
					for i = 1, math.min(section.count, 3) do
						local row = section.rows[i]
						local lines = {}
						for j, text in ipairs(row.lines) do
							if text:IsShown() then lines[#lines + 1] = { text = text, dash = row.dashes[j] } end
						end
						local at, toLine = Look("other row " .. i, row, row.title, lines, row.disc)
						if i == 1 then other.left, other.toLine, other.lines = at, toLine, #lines end
						local nextRow = section.rows[i + 1]
						if nextRow and i < section.count then
							other.gap = other.gap or Sub(row:GetBottom(), nextRow:GetTop())
							r:Log(("  gap to the next row: %s"):format(Show(Sub(row:GetBottom(), nextRow:GetTop()))))
						end
					end
					r:Shot("match 2: the Other quests rows", { behind = { tracker, section.frame } })
				else
					r:Log("Other quests section not up")
				end
				r:Set("questOthers", false)
				ns.QuestSearchRefresh()
				unforce()
			else
				r:Log("every quest is tracked: no Other quests rows to measure")
			end
			-- (The size of the problem: the quests in the log, tracked and not, against the room.)
			local total, watched = 0, 0
			for i = 1, log.GetNumQuestLogEntries() do
				local info = log.GetInfo(i)
				if info and not info.isHeader and not info.isHidden then
					total = total + 1
					if log.GetQuestWatchType and log.GetQuestWatchType(info.questID) ~= nil then watched = watched + 1 end
				end
			end
			r:Log(("the log: %d quest(s), %d tracked, %d not; the tracker's frame %s tall, screen %s tall"):format(total, watched,
				total - watched, Show(Num(tracker:GetHeight())), Show(Num(UIParent:GetHeight()))))
			-- (The match: ours against the game's, within a unit.)
			local function Near(a, b) return a ~= nil and b ~= nil and math.abs(a - b) <= 1 end
			r:Verdict(Near(mine.left, game.left), ("search list: names start where the game's do: ours %s, game's %s"):format(Show(mine.left), Show(game.left)))
			r:Verdict(Near(other.left, game.left), ("Other quests: names start where the game's do: ours %s, game's %s"):format(Show(other.left), Show(game.left)))
			r:Verdict(Near(mine.gap, game.gap) and Near(other.gap, game.gap), ("gap between quests: list %s, Other quests %s, game's %s")
				:format(Show(mine.gap), Show(other.gap), Show(game.gap)))
			r:Verdict(Near(mine.toLine, game.toLine) and Near(other.toLine, game.toLine), ("name to first line: list %s, Other quests %s, game's %s")
				:format(Show(mine.toLine), Show(other.toLine), Show(game.toLine)))
			r:Verdict(other.lines ~= nil and other.lines > 0, ("Other quests rows have their objective lines: %s"):format(Show(other.lines)))
			-- (Line to line: logged where a quest with two lines was seen on both sides.)
			r:Log(("line to line gap: game's %s, list %s"):format(Show(game.between), Show(mine.between)))
			r:Pass("probe done: read the numbers")
		end },
		-- (Self-running, hands off: one quest shown alone, then the focus ends while the other frames fade in
		-- beside it. The other quests stopped part way for seconds then: the passes in between didn't tick the
		-- focus (run q1690; offline Tools/offline/questfocuspace.lua). Asked by name: questfocus pace.)
		{ key = "pace", title = "the other quests fade back at the fade's pace", seconds = 25, handsOff = true,
			run = function(r) return Pace(r, true) end },
		{ key = "alone", title = "the same with nothing fading beside them", proven = "qfbbb 2026-12-26, retail", seconds = 25, handsOff = true,
			run = function(r) return Pace(r, false) end },
	},
})

-- A search result clicked with the gamepad UI on (2026-12-19: our own call to
-- open the quest raised blocked lines, and more of them after): the player's
-- real click, on the secure button over the row, then the map closed by them
-- and a few steps, where the lines that followed came.
ns.TestKit.Define({
	name = "questpad",
	key = "questPad",
	title = "Quest search, gamepad UI",
	about = "a listed quest clicked in the tracker's search with the gamepad UI on: its details open, nothing blocked",
	needs = "WoW Forever, out of combat, 2 or more quests in the tracker",
	gamepad = true,
	settings = { "questSearchBox", "questSearchKeepOpen", "handleQuests" },
	files = { "UI/QuestSearch.lua" },
	putBack = function()
		if ns.QuestSearchRefresh then ns.QuestSearchRefresh() end
	end,
	steps = {
		{ key = "open", title = "a listed quest opens from a real click", seconds = 60, run = function(r)
			local Steps = ns.TestSteps
			if not (ns.QuestSearchRefresh and ns.QuestSearchCover and _G.WorldMapFrame) then
				return r:Skip("no quest search or world map here")
			end
			if InCombatLockdown() then return r:Skip("in a fight: out of combat first") end
			if not Steps.Cine(r, true) then return end
			r:Set("questSearchBox", true)
			ns.QuestSearchRefresh()
			local details = _G.QuestMapFrame and _G.QuestMapFrame.DetailsFrame
			local covered
			r:Set("questSearchKeepOpen", true)
			-- (The tracker's Opacity is per Edit Mode layout: at 0 there is no
			-- background to copy, q5f3e's case as far as its log can say.)
			local slice = _G.ObjectiveTrackerFrame and _G.ObjectiveTrackerFrame.NineSlice
			local function Opacity()
				return slice and Steps.Num(slice.cinematicOwnAlpha or slice:GetAlpha())
			end
			r:Log("the tracker's background opacity: " .. Steps.Show(Opacity()))
			if Opacity() == 0 then
				r:WaitFor("Your quest tracker's background is off. In Edit Mode, click the tracker, raise Opacity to about 50%, save and close. Set it back after the test.", {
					buttons = { { kind = "editmode" }, "Leave it off" },
					check = function()
						local mode = _G.EditModeManagerFrame
						return (Opacity() or 0) > 0 and not (mode and mode:IsShown())
					end })
				r:Log("the tracker's background opacity now: " .. Steps.Show(Opacity()))
			end
			r:WaitFor("Point at the quest tracker, click its magnifier, type a few letters of one quest. Don't click the quest yet.", {
				check = function()
					local _, count, shown = Listed()
					return shown and count > 0
				end })
			r:Sleep(0.5)
			local _, _, _, list = Listed()
			local panel = list and list.backing
			local own, ours = Opacity(), panel and panel:IsVisible() and Steps.Num(panel:GetAlpha())
			if own == 0 then
				r:Skip("the tracker's background is off: nothing to copy")
			else
				r:Verdict(own ~= nil and ours and math.abs(ours - own) < 0.01,
					("our background behind the list, gamepad UI on: opacity %s, the tracker's %s"):format(
					Steps.Show(ours or nil), Steps.Show(own)))
			end
			r:Shot("the search list, gamepad UI on")
			-- (The click and the walk after it: q1923 and q5f3e, nothing blocked.)
			if r:Proven("q5f3e: a row clicked with the gamepad UI on, 0 blocked") then return end
			r:WaitFor("Now click that quest.", {
				check = function()
					local cover = ns.QuestSearchCover()
					if cover and cover:IsShown() and cover.row then
						covered = { quest = cover.row.questID, target = cover:GetAttribute("clickbutton") }
					end
					return _G.WorldMapFrame:IsShown()
				end })
			r:Sleep(1.5)
			if not covered then
				return r:Fail("the map opened with no secure button seen over a row")
			end
			local micro = covered.target == _G.QuestLogMicroButton
			r:Log(("button over quest %s clicks %s"):format(tostring(covered.quest),
				micro and "the Quest Log button (no block in the tracker)" or "the game's name of the quest"))
			local shown = details and details:IsShown()
			r:Verdict(shown and details.questID == covered.quest or micro,
				("details shown %s, of quest %s (wanted %s)"):format(tostring(shown),
				Steps.Show(details and details.questID), tostring(covered.quest)))
			r:Shot("the quest's details, gamepad UI on")
			r:WaitFor("Close the map, then walk a few steps.", {
				check = function() return not _G.WorldMapFrame:IsShown() end })
			r:Prompt("Keep walking a little: the step counts blocked lines.", nil, 12, nil, false)
			r:Sleep(12)
		end },
	},
})

-- /cine debug dungeontracker: a retail player's normal dungeons don't show the
-- tracker's boss list (2026-12-26). Inside a real dungeon, CineMode at its
-- defaults: is the scenario section hidden with the Quest tracker row, does
-- progress bring it, and does it come back whole after a quest's reveal faded
-- it, with the row's Instances tick and with Exit CineMode's Dungeons?
-- Hands off once inside. The reveals are the real ones, called by hand.
do
	local LISTS = { "cineShow", "combatShow", "enemyShow", "friendlyShow", "groupShow", "instanceShow", "frameRules",
		"rowFollow", "rowHiddenAlpha" }
	local whole -- the scenario section's shown parts and their alpha, with CineMode off

	local function Num(value) return ns.TestSteps.Num(value) end
	local function TrackerAlpha()
		local tracker = _G.ObjectiveTrackerFrame
		return tracker and Num(tracker:GetEffectiveAlpha())
	end
	-- (Each shown part of the scenario section, itself first: fn(part, name, its alpha on screen).)
	local function EachPart(fn)
		local section = _G.ScenarioObjectiveTracker
		if not section then return end
		local parts = { section, section:GetChildren() }
		for i, part in ipairs(parts) do
			if not (part.IsForbidden and part:IsForbidden()) and ns.Flag(part:IsShown()) then
				fn(part, i == 1 and "section" or (part.GetDebugName and part:GetDebugName()) or ("child " .. i),
					Num(part:GetEffectiveAlpha()))
			end
		end
	end
	-- (True when every part seen whole at the start is that strong again; else what isn't.)
	local function Back()
		local wrong
		for part, was in pairs(whole or {}) do
			local now = ns.Flag(part:IsVisible()) and Num(part:GetEffectiveAlpha()) or 0
			if now < was - 0.05 then wrong = ("%s %.2f, was %.2f"):format(part:GetDebugName(), now, was) end
		end
		return wrong == nil, wrong
	end
	local function Log(r, label)
		local parts = {}
		EachPart(function(_, name, alpha) parts[#parts + 1] = name .. "=" .. ns.TestSteps.Show(alpha) end)
		local tracker = _G.ObjectiveTrackerFrame
		r:Log(("%s: CineMode %s (%s), place %s, tracker shown %s alpha %s collapsed %s; scenario: %s"):format(label,
			tostring(ns.lastCinematic), ns.lastCinematic and "in" or tostring(ns.cineOffWhy), tostring(ns.GetPlaceType()),
			tostring(tracker and ns.Flag(tracker:IsVisible())), ns.TestSteps.Show(TrackerAlpha()),
			tostring(tracker and tracker.isCollapsed), #parts > 0 and table.concat(parts, ", ") or "not shown"))
	end
	local function Tick(r, list, on)
		local copy = {}
		for key, value in pairs(ns.db[list] or {}) do copy[key] = value end
		copy.quests = on
		r:Set(list, copy)
	end
	-- (The Quest tracker row and its page as a new install has them.)
	local function Defaults(r)
		for _, list in ipairs(LISTS) do Tick(r, list, nil) end
		for _, key in ipairs({ "handleQuests", "showInQuests", "stayInCombat", "questRevealOnScenario",
			"questRevealOnProgress", "questRevealOnlyThat", "questTimerShow" }) do r:Set(key, true) end
		for _, key in ipairs({ "offInDungeons", "offInParty", "offInRaidGroup", "questSearchBox" }) do r:Set(key, false) end
		r:Set("questRevealTime", 8)
	end
	local function Hidden(r)
		return r:WaitStable(function() return (TrackerAlpha() or 1) < 0.02 end, 1, 25)
	end
	-- (The scenario section seen whole with CineMode off, everything at its
	-- defaults: what the later steps compare with. True once seen.)
	local function SeeWhole(r)
		Defaults(r)
		if not ns.TestSteps.Cine(r, false) then return false end
		local up = r:WaitStable(function()
			local section = _G.ScenarioObjectiveTracker
			return section and ns.Flag(section:IsVisible()) and (Num(section:GetEffectiveAlpha()) or 0) > 0.95
		end, 1, 15)
		Log(r, "CineMode off")
		if not up then return false end
		whole = {}
		EachPart(function(part, _, alpha) if alpha and alpha > 0.1 then whole[part] = alpha end end)
		return true
	end
	-- (A step run alone looks for itself: q312e, letgo queued without step 1, skipped.)
	local function Ready(r)
		if not ns.TestSteps.Need(r, "instance", { kind = "dungeon" }) then return false end
		if not whole and not (ns.TestSteps.Need(r, "outOfFight") and SeeWhole(r)) then
			r:Skip("the scenario section isn't up with CineMode off")
			return false
		end
		return true
	end

	-- The player's second report (2026-12-26): with the row kept up, the boss
	-- list keeps its place and its tooltips but isn't drawn. Do its parts refuse
	-- addon code while the game limits it (then the fade back in would skip them)?
	-- No, not even in a fight (q2687). The tracker let go mid-reveal did leave
	-- them at 0 (step letgo; fixed, ns.QuestFocusLetGo). (Reads guarded: a part that refuses errors.)
	local FORCED = { "addonEncounterRestrictionsForced", "addonCombatRestrictionsForced",
		"addonChallengeModeRestrictionsForced", "addonMapRestrictionsForced" }
	local function SetForced(name, value) pcall(C_CVar and C_CVar.SetCVar or SetCVar, name, value) end
	local function Alpha(part)
		local ok, alpha = pcall(part.GetAlpha, part)
		return not ok and "refused" or ns.TestSteps.Show(alpha)
	end
	local function LockLine()
		local tracker, section = _G.ObjectiveTrackerFrame, _G.ScenarioObjectiveTracker
		local parts = { { "tracker", tracker }, { "section", section }, { "header", section.Header },
			{ "contents", section.ContentsFrame }, { "stage", section.StageBlock }, { "bosses", section.ObjectivesBlock },
			{ "quests", _G.QuestObjectiveTracker }, { "campaign", _G.CampaignQuestObjectiveTracker } }
		local out = {}
		for _, item in ipairs(parts) do
			local part = item[2]
			if type(part) == "table" then
				local ok, can = pcall(part.CanBeAccessedInContext, part)
				out[#out + 1] = ("%s access=%s reach=%s alpha=%s"):format(item[1], ok and ns.TestSteps.Show(can) or "error",
					tostring(ns.Reachable(part)), Alpha(part))
			end
		end
		return table.concat(out, "; ")
	end
	-- (Whole again: the two parts the walk fades at full, the tracker up.)
	local function PartsBack()
		local section = _G.ScenarioObjectiveTracker
		local okH, header = pcall(section.Header.GetAlpha, section.Header)
		local okC, contents = pcall(section.ContentsFrame.GetAlpha, section.ContentsFrame)
		header, contents = okH and Num(header) or -1, okC and Num(contents) or -1
		return header > 0.95 and contents > 0.95 and (TrackerAlpha() or 0) > 0.95
	end
	-- (A quest's reveal, held: the boss list's parts faded out.)
	local function FadeBosses(r)
		if not Hidden(r) then r:Skip("the tracker never hid") return false end
		r:Set("questRevealTime", 600)
		r:Set("questRevealOnScenario", false) -- (a boss killed meanwhile would show the list itself)
		local quest = ns.PerfQuestReveal()
		if not quest then ns.TestQuestReveal(1) end
		local contents = _G.ScenarioObjectiveTracker.ContentsFrame
		local gone = r:WaitStable(function() return (Num(contents:GetAlpha()) or 1) < 0.02 end, 0.5, 10)
		r:Log(("quest %s revealed, boss list faded %s: %s"):format(tostring(quest or "made up"), tostring(gone), LockLine()))
		if not gone then r:Skip("the reveal didn't fade the boss list") end
		return gone
	end
	local function EndReveal()
		if ns.QuestSearchBoxHold then ns.QuestSearchBoxHold(false) end
	end

	ns.TestKit.Define({
		name = "dungeontracker",
		key = "dungeonTracker",
		title = "Dungeon objectives in CineMode",
		about = "the quest tracker's boss list inside a dungeon: hidden by its row, up on progress, back whole with the Instances tick or Dungeons under Exit CineMode",
		needs = "Retail, just inside a normal or follower dungeon, not fighting, the mouse away from the quest tracker",
		gamepad = false,
		settings = { "cineShow", "combatShow", "enemyShow", "friendlyShow", "groupShow", "instanceShow", "frameRules",
			"rowFollow", "rowHiddenAlpha", "handleQuests", "showInQuests", "stayInCombat", "questRevealOnScenario",
			"questRevealOnProgress", "questRevealOnlyThat", "questTimerShow", "offInDungeons", "offInParty",
			"offInRaidGroup", "questSearchBox", "questRevealTime" },
		files = { "Frames.lua" },
		putBack = function(extra)
			whole = nil
			for _, name in ipairs(FORCED) do
				if extra and extra["force:" .. name] ~= nil then SetForced(name, extra["force:" .. name]) end
			end
			EndReveal()
		end,
		steps = {
			{ key = "whole", title = "CineMode off: the boss list is there", run = function(r)
				local Steps = ns.TestSteps
				if not Steps.Need(r, "instance", { kind = "dungeon" }) then return r:Skip("not in a dungeon") end
				if not Steps.Need(r, "outOfFight") then return r:Skip("in a fight") end
				local up = SeeWhole(r)
				r:Verdict(up, "the scenario section shows with CineMode off")
				if not up then return end
				r:Shot("CineMode off", { behind = _G.ScenarioObjectiveTracker })
			end },
			{ key = "hidden", title = "CineMode on, as it comes: hidden", proven = "qc575 2026-12-26, retail, Windrunner Spire", handsOff = true, run = function(r)
				if not Ready(r) or not ns.TestSteps.Cine(r, true) then return end
				local gone = Hidden(r)
				Log(r, "CineMode on, defaults")
				r:Verdict(gone, "CineMode stays on in a dungeon and hides the whole tracker (what the player sees)")
				r:Shot("CineMode on, defaults")
			end },
			{ key = "progress", title = "progress brings the boss list", proven = "qc575 2026-12-26, retail, Windrunner Spire", handsOff = true, run = function(r)
				if not Ready(r) or not ns.TestSteps.Cine(r, true) then return end
				if not Hidden(r) then return r:Skip("the tracker never hid: nothing to reveal") end
				ns.TestQuestReveal("scenario")
				local up = r:WaitStable(Back, 0.5, 5)
				Log(r, "scenario reveal")
				r:Verdict(up, "a scenario reveal shows the section whole: " .. tostring(select(2, Back()) or "all parts back"))
				r:Verdict(Hidden(r), "and it hides again after")
			end },
			{ key = "instances", title = "a quest's reveal, then the row's Instances tick", proven = "qc575 2026-12-26, retail, Windrunner Spire", handsOff = true, run = function(r)
				if not Ready(r) or not ns.TestSteps.Cine(r, true) then return end
				if not Hidden(r) then return r:Skip("the tracker never hid") end
				local quest = ns.PerfQuestReveal()
				if not quest then ns.TestQuestReveal(1) end
				r:Sleep(0.4)
				r:Log("quest revealed: " .. tostring(quest or "none drawn, a made up one"))
				Log(r, "during the quest's reveal")
				Tick(r, "instanceShow", true)
				local up = r:WaitStable(Back, 1, 15)
				Log(r, "Instances ticked")
				r:Verdict(up and ns.lastCinematic, "Instances ticked: the boss list is back whole, still in CineMode: "
					.. tostring(select(2, Back()) or "all parts back"))
				r:Shot("Instances ticked", { behind = _G.ScenarioObjectiveTracker })
				Tick(r, "instanceShow", nil)
			end },
			{ key = "exit", title = "a quest's reveal, then Exit CineMode in dungeons", proven = "qc575 2026-12-26, retail, Windrunner Spire", handsOff = true, run = function(r)
				if not Ready(r) or not ns.TestSteps.Cine(r, true) then return end
				if not Hidden(r) then return r:Skip("the tracker never hid") end
				if not ns.PerfQuestReveal() then ns.TestQuestReveal(1) end
				r:Sleep(0.4)
				r:Set("offInDungeons", true)
				local up = r:WaitStable(function() return not ns.lastCinematic and Back() end, 1, 15)
				Log(r, "Exit CineMode: Dungeons")
				r:Verdict(up, "Dungeons ticked under Exit CineMode: the boss list is back whole: "
					.. tostring(select(2, Back()) or "all parts back"))
				r:Set("offInDungeons", false)
			end },
			{ key = "locks", title = "the boss list faded in while the game limits addons", proven = "q2687 2026-12-26, retail, Windrunner Spire", handsOff = true, run = function(r)
				if not Ready(r) or not ns.TestSteps.Cine(r, true) then return end
				r:Log("no limits: " .. LockLine())
				for _, name in ipairs(FORCED) do
					local was = GetCVar(name)
					if was == nil then
						r:Log(name .. ": not on this client")
					else
						if not FadeBosses(r) then return end
						r:Keep("force:" .. name, was)
						SetForced(name, "1")
						r:Sleep(0.5)
						r:Log(name .. " on: " .. LockLine())
						Tick(r, "instanceShow", true)
						r:Sleep(4)
						r:Log(name .. " on, Instances ticked: " .. LockLine())
						SetForced(name, was)
						r:Sleep(4)
						r:Log(name .. " off again: " .. LockLine())
						r:Verdict(PartsBack(), name .. ": the boss list is back once the limit is over")
						Tick(r, "instanceShow", nil)
						EndReveal()
					end
				end
			end },
			{ key = "fight", title = "the boss list faded in during a real fight", proven = "q2687 2026-12-26, retail, Windrunner Spire", run = function(r)
				if not Ready(r) or not ns.TestSteps.Cine(r, true) then return end
				if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
				if not FadeBosses(r) then return end
				if not ns.TestSteps.Need(r, "fight", { ask = "Pull anything, then fight on for about 6 s" }) then
					EndReveal()
					return r:Skip("no fight")
				end
				r:Sleep(0.5)
				r:Log("in the fight: " .. LockLine())
				Tick(r, "instanceShow", true)
				r:Sleep(5)
				r:Log(("Instances ticked, still fighting %s: %s"):format(tostring(InCombatLockdown()), LockLine()))
				if not ns.TestSteps.Need(r, "outOfFight", { ask = "Finish the fight" }) then return end
				r:Sleep(4)
				r:Log("after the fight: " .. LockLine())
				r:Verdict(PartsBack(), "the boss list is back after the fight")
				r:Shot("after the fight", { behind = _G.ObjectiveTrackerFrame })
				Tick(r, "instanceShow", nil)
				EndReveal()
			end },
			{ key = "letgo", title = "the tracker let go while the boss list is faded", proven = "q28b0 2026-12-26, retail, Windrunner Spire", handsOff = true, run = function(r)
				if not Ready(r) or not ns.TestSteps.Cine(r, true) then return end
				if not FadeBosses(r) then return end
				r:Set("showInQuests", false)
				r:Sleep(4)
				r:Log("the page's Show in off: " .. LockLine())
				r:Verdict(PartsBack(), "the page's Show in switched off mid-reveal: the boss list is back")
				r:Shot("Show in off", { behind = _G.ObjectiveTrackerFrame })
				r:Set("showInQuests", true)
				EndReveal()
			end },
		},
	})
end
