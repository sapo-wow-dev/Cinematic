-- The quest tracker following the Quest Log's search box (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/questsearch.lua [forever|retail] < /dev/null
-- UI/QuestSearch.lua + Frames.lua's ns.QuestSearchSet (plan Tools/quest-tracker-search-plan.md).
-- Checks: the match (name, objectives, every word, any case, nothing typed = no
-- search); the box's text driving the tracker's quests (the matching ones stay up,
-- the rest fade, then back when the box empties); the switch off = no filter; a
-- reveal (accepted quest, progress) not adding a quest while a search is up; no
-- match = all faded and held; and the cost: 40 quests, 10 keystrokes = one build
-- of the quest texts, no quest log calls after it, the garbage of a keystroke.
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local T = { now = 1000, fight = false }
package.path = "Tools/offline/?.lua;" .. package.path
T.wow = dofile("Tools/offline/wow.lua")
T.wow.Install(client)

-- The quest log: 40 quests, a header between, each with an objective.
local log, calls = {}, { info = 0, objectives = 0, entries = 0 }
for i = 1, 40 do
	log[#log + 1] = { questID = 1000 + i, title = (i == 7 and "Supplies from Darkshire" or ("Quest number " .. i)),
		isHeader = false, objective = (i == 7 and "Collect 8 Crate of Rations" or ("Kill " .. i .. " Boars")) }
end
table.insert(log, 20, { title = "Elwynn Forest", isHeader = true })
C_QuestLog = C_QuestLog or {}
C_QuestLog.GetNumQuestLogEntries = function() calls.entries = calls.entries + 1 return #log end
C_QuestLog.GetInfo = function(i) calls.info = calls.info + 1 return log[i] end
C_QuestLog.GetQuestObjectives = function(id)
	calls.objectives = calls.objectives + 1
	for _, q in ipairs(log) do
		if q.questID == id then return { { text = q.objective } } end
	end
end
C_QuestLog.GetQuestWatchType = function() return 0 end
C_QuestLog.ReadyForTurnIn = function() return false end
C_QuestLog.IsFailed = function() return false end
local sequencedID = nil
IsQuestSequenced = function(id) return id == sequencedID end
C_QuestLog.GetNextWaypointText = function() return nil end
local superTracked, complete = 0, {}
C_QuestLog.IsComplete = function(id) return complete[id] == true end
C_SuperTrack = { GetSuperTrackedQuestID = function() return superTracked end }
local levels, elites, cvars = {}, {}, {}
C_QuestLog.GetQuestDifficultyLevel = function(id) return levels[id] end
C_QuestLog.IsEliteQuest = function(id) return elites[id] == true end
C_CVar = C_CVar or {}
local realBool = C_CVar.GetCVarBool
C_CVar.GetCVarBool = function(name)
	if cvars[name] ~= nil then return cvars[name] end
	return realBool and realBool(name)
end

-- The Quest Log's search box.
local box = { text = "", hooks = {} }
function box:GetText() return self.text end
function box:HookScript(kind, fn) self.hooks[kind] = fn end
function box:HasFocus() return self.focused == true end
function box:SetFocusForTest(on)
	self.focused = on
	local fn = self.hooks[on and "OnEditFocusGained" or "OnEditFocusLost"]
	if fn then fn(self) end
end
function box:Type(text) self.text = text if self.hooks.OnTextChanged then self.hooks.OnTextChanged(self) end end
QuestScrollFrame = { SearchBox = box }

T.ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		local chunk, err = loadfile((line:gsub("\\", "/")))
		local ok, runErr = chunk ~= nil, err
		if chunk then ok, runErr = pcall(chunk, "Cinematic", T.ns) end
		if not ok then T.wow.Warn(line .. ": " .. tostring(runErr)) end
	end
end
T.wow.Fire("ADDON_LOADED", "Cinematic")
T.wow.Fire("PLAYER_LOGIN")
GetTime = function() return T.now end
InCombatLockdown = function() return T.fight end
UnitAffectingCombat = function() return T.fight end
local ns = T.ns

-- A stand-in tracker, as questfocusfadematrix.lua's: one module, quest blocks.
local function Part()
	local p = { alpha = 1 }
	p.GetAlpha = function(self) return self.alpha end
	p.SetAlpha = function(self, a) self.alpha = a end
	p.GetChildren = function() end
	return p
end
ns.Reachable = function(frame) return type(frame) == "table" end
local tracker, section = Part(), Part()
local blocks = { [1007] = Part(), [1008] = Part(), [1009] = Part() }
section.usedBlocks = { quests = blocks }
tracker.modules = { section }
_G.ObjectiveTrackerFrame = tracker
local entry = { frame = tracker, alpha = 0, group = "quests", name = "ObjectiveTrackerFrame" }
ns.db.handleQuests, ns.db.questRevealOnProgress, ns.db.questRevealOnlyThat = true, true, true
ns.db.questRevealTime = 600
ns.db.handleFrames = true -- (Enable Interface, over the Quest tracker page)

local function Tick(seconds)
	local stop = T.now + seconds
	while T.now < stop - 1e-6 do
		T.now = T.now + 0.1
		ns.questFocusFading = nil
		-- (As the frames pass: not shown for anything else; a search shows its own.)
		local showAll = not ns.questSearchOn and false
		ns.QuestFocusTick(entry, showAll, 0.1, false)
	end
end
local function Alphas() return blocks[1007].alpha, blocks[1008].alpha, blocks[1009].alpha end

-- 1. The match.
ns.db.questSearch, ns.db.questSearchBox = true, true
local function Matched(text)
	local set = ns.QuestSearchMatches(text)
	if not set then return false end
	local n = 0
	for _ in pairs(set) do n = n + 1 end
	return n, set
end
local n, set = Matched("darkshire")
Check(n == 1 and set[1007], "a name word finds its quest")
n, set = Matched("CRATE rations")
Check(n == 1 and set[1007], "words in the objective, any case, all of them")
n = Matched("crate boars")
Check(n == 0, "a word from each of two quests finds none (all words must match)")
n = Matched("boars")
Check(n == 39, "'boars' finds the 39 Kill quests (" .. tostring(n) .. ")")
Check(ns.QuestSearchMatches("   ") == nil and ns.QuestSearchMatches("") == nil, "nothing typed = no search")

-- 2. The box drives the tracker.
Tick(1)
Check(ns.questSearchOn ~= true, "no search up before typing")
box:Type("darkshire")
Check(ns.questSearchOn == true, "typing starts the search")
Tick(1)
local a, b, c = Alphas()
Check(a == 1 and b == 0 and c == 0, ("the match stays, the others fade (%.2f %.2f %.2f)"):format(a, b, c))
box:Type("boars")
Tick(1)
a, b, c = Alphas()
Check(a == 0 and b == 1 and c == 1, ("a new word: the others' turn (%.2f %.2f %.2f)"):format(a, b, c))
box:Type("zzzz")
Tick(1)
a, b, c = Alphas()
Check(ns.questSearchOn == true and a == 0 and b == 0 and c == 0, "no match: every quest faded, the search held")
-- A reveal (progress on quest 1008) must not add it.
ns.TestQuestReveal(1008)
Tick(1)
_, b = Alphas()
Check(b == 0, "a quest's progress while searching doesn't add it")
box:Type("")
Tick(1)
a, b, c = Alphas()
Check(ns.questSearchOn == false and a == 1 and b == 1 and c == 1, "the box emptied: all back")

-- 3. The switch off: no filter; and off mid-search lets go.
ns.db.questSearch = false
box:Type("darkshire")
Tick(1)
a, b, c = Alphas()
Check(ns.questSearchOn ~= true and a == 1 and b == 1 and c == 1, "switch off: typing filters nothing")
-- (And wakes nothing: with the switch off a keystroke does not reach the tracker at all,
-- the audit of 2026-12-19: it set the focus walk's two seconds each time.)
do
	local realSet, sets = ns.QuestSearchSet, 0
	ns.QuestSearchSet = function(...) sets = sets + 1 return realSet(...) end
	box:Type("dark")
	box:Type("darkshire")
	box:Type("")
	ns.QuestSearchSet = realSet
	Check(sets == 0, "switch off: three keystrokes call ns.QuestSearchSet 0 times (" .. sets .. ")")
end
ns.db.questSearch = true
box:Type("darkshire")
Tick(1)
ns.db.questSearch = false
ns.QuestSearchRefresh()
Tick(1)
a, b, c = Alphas()
Check(ns.questSearchOn == false and a == 1 and b == 1 and c == 1, "switch off mid-search: let go at once")
box:Type("")

-- 4. The cost.
ns.db.questSearch = true
collectgarbage() collectgarbage()
local before = collectgarbage("count")
calls.info, calls.objectives = 0, 0
T.wow.Fire("QUEST_LOG_UPDATE") -- (so the texts are built anew, exactly once, in the loop)
local word = "darkshire rations"
for i = 1, 10 do box:Type(word:sub(1, i + 6)) end
local after = collectgarbage("count")
Check(calls.info == 41 and calls.objectives == 40, ("10 keystrokes, one build (%d GetInfo, %d objectives calls)")
	:format(calls.info, calls.objectives))
Check(after - before < 40, ("garbage of 10 keystrokes: %.1f KB"):format(after - before))
calls.info, calls.objectives = 0, 0
box:Type("dark")
box:Type("")
Check(calls.info == 0 and calls.objectives == 0, "later keystrokes call nothing of the quest log's")
-- A quest log event: rebuilt once, the next keystroke only.
T.wow.Fire("QUEST_LOG_UPDATE")
T.wow.Fire("QUEST_LOG_UPDATE")
Check(calls.info == 0, "log events alone read nothing (flag only)")
box:Type("dark")
Check(calls.info == 41, "the next keystroke after a log event rebuilds once (" .. calls.info .. ")")
box:Type("")

-- 5. The box on the tracker's header (questSearchBox).
do
	local function Widget()
		local w = { shown = true, text = "", scripts = {} }
		local function Run(name, ...) for _, fn in ipairs(w.scripts[name] or {}) do fn(w, ...) end end
		w.Run = function(_, ...) Run(...) end
		w.SetScript = function(_, k, fn) w.scripts[k] = { fn } end
		w.HookScript = function(_, k, fn) w.scripts[k] = w.scripts[k] or {} table.insert(w.scripts[k], fn) end
		w.Show = function() w.shown = true end
		w.Hide = function() w.shown = false end
		w.SetShown = function(_, v) w.shown = v and true or false end
		w.IsShown = function() return w.shown end
		w.GetText = function() return w.text end
		w.SetText = function(_, t) w.text = t end
		w.Type = function(_, t) w.text = t Run("OnTextChanged") end
		w.GetFrameLevel = function() return 1 end
		w.SetFocus = function() if not w.focused then w.focused = true Run("OnEditFocusGained") end end
	w.HasFocus = function() return w.focused == true end
		w.ClearFocus = function() if w.focused then w.focused = false Run("OnEditFocusLost") end end
		w.GetStringHeight = function() return 12 end
		w.CreateTexture = function() return Widget() end
		w.CreateFontString = function(_, _, _, template) local f = Widget() f.template = template return f end
		w.SetVertexColor = function(_, ...) w.color = { ... } end
	w.SetTextColor = function(_, ...) w.ink = { ... } end
		w.SetDesaturated = function(_, v) w.grey = v end
		w.SetAtlas = function(_, name) w.atlas = name end
		w.GetStringWidth = function() return 9 end
		return setmetatable(w, { __index = function() return function() end end })
	end
	ObjectiveTrackerHeaderFont, ObjectiveTrackerLineFont = {}, {}
	local header = Widget()
	header.MinimizeButton = Widget()
	tracker.Header = Part()
	tracker.Header.MinimizeButton = header.MinimizeButton
	tracker.Header.CreateFontString = header.CreateFontString
	tracker.Header.GetFrameLevel = header.GetFrameLevel
	local real = CreateFrame

	CreateFrame = function(kind, ...)
		if kind == "Button" or kind == "EditBox" then
			local w = Widget()
			if kind == "EditBox" then w.clearButton = Widget() end

			return w
		end
		return real(kind, ...)
	end
	GameTooltip = GameTooltip or Widget()
	ns.db.handleFrames = true -- (Enable Interface, over the Quest tracker page)
	ns.db.questSearch, ns.db.questSearchBox = false, false
	ns.QuestSearchRefresh()
	Check(ns.QuestSearchBar() == nil, "switch off: nothing is made on the header")
	ns.db.questSearchBox = true
	ns.QuestSearchRefresh()
	local bar = ns.QuestSearchBar()
	Check(bar ~= nil and bar.button.shown and not bar.box.shown, "switch on: the magnifier, the box closed")
	tracker.Header.Text = { GetTextColor = function() return 1, 0.82, 0, 1 end }
	ns.QuestSearchRefresh()
	local tint = bar.icon.color or {}
	Check(bar.icon.grey == true and tint[1] == 1 and tint[2] == 0.82 and tint[3] == 0,
		"the magnifier takes the header title's color")
	bar.button:Run("OnClick")
	Tick(1)
	a, b, c = Alphas()
	Check(bar.box.shown and bar.box.focused and ns.questSearchOn ~= true and a == 1 and b == 1 and c == 1,
		"opened: box up with the cursor, nothing filtered yet")
	Check(not bar.button.shown, "open: the magnifier out of the box's way, one on screen")
	bar.box:Type("darkshire")
	Tick(1)
	a, b, c = Alphas()
	Check(a == 1 and b == 0 and c == 0, ("typed on the header: filtered (%.2f %.2f %.2f)"):format(a, b, c))
	Check(tracker.Header.alpha == 1, "the header stays while its box is open (" .. tracker.Header.alpha .. ")")
	bar.box:ClearFocus() -- (Enter)
	Check(bar.box.shown and ns.questSearchOn == true, "Enter: the filter kept")
	ns.db.questSearch = true
	box:Type("boars")
	Tick(1)
	a, b = Alphas()
	Check(a == 1 and b == 0, "both boxes have text: the tracker's wins")
	box:Type("")
	ns.db.questSearch = false
	bar.box:Type("zzzz")
	Tick(1)
	Check(ns.QuestSearchList() == nil, "no tracker on screen: no list, the game's quests filtered as before")
	bar.box:Run("OnEscapePressed")
	Tick(1)
	a, b, c = Alphas()
	Check(not bar.box.shown and bar.box.text == "" and ns.questSearchOn == false
		and a == 1 and b == 1 and c == 1, "Escape: closed, emptied, all back")
	Check(bar.button.shown, "closed: the magnifier back")
	bar.button:Run("OnClick")
	bar.box:ClearFocus()
	Check(not bar.box.shown, "left empty: it closes")
	bar.button:Run("OnClick")
	bar.box:Type("darkshire")
	header.MinimizeButton:Run("OnClick")
	Check(not bar.box.shown and ns.questSearchOn == false, "the tracker collapsed: the search ends")
	bar.button:Run("OnClick")
	bar.box:Type("darkshire")
	ns.db.questSearchBox = false
	ns.QuestSearchRefresh()
	Check(not bar.box.shown and not bar.button.shown and ns.questSearchOn == false, "switch off mid-search: all gone")

	-- 6. The tracker on screen: our own list of the matches, the game's quests
	-- faded under it at once (no tick between the typing and the check).
	local opened = {}
	QuestMapFrame_OpenToQuestDetails = function(id) opened[#opened + 1] = id end
	tracker.IsVisible = function() return true end
	tracker.GetHeight = function() return 400 end
	tracker.GetFrameLevel = function() return 1 end
	tracker.Header.GetWidth = function() return 250 end
	tracker.Header.GetBottom = function() return 600 end
	tracker.GetLeft = function() return 1000 end
	tracker.Header.GetLeft = function() return 1000 end
	-- (A game quest block 14 right of where our rows would put their names, 240 wide.)
	blocks[1007].HeaderText = {}
	blocks[1007].GetLeft = function() return 1000 + 28 + 14 end
	blocks[1007].GetWidth = function() return 240 end
	CreateFrame =function(kind, name, parent, ...)
		if parent == tracker or kind == "Button" then return Widget() end
		return real(kind, name, parent, ...)
	end
	-- (The tracker's background at the player's opacity, and a stand-in for ours.)
	tracker.NineSlice = Part()
	tracker.NineSlice.alpha = 0.6
	local backing
	NineSliceUtil = { ApplyLayoutByName = function(f, layout, kit)
		backing = { frame = f, layout = layout, kit = kit, shown = false, points = {} }
		f.SetAlpha = function(_, v) backing.alpha = v end
		f.Show = function() backing.shown = true end
		f.Hide = function() backing.shown = false end
		f.ClearAllPoints = function() backing.points = {} end
		f.SetPoint = function(_, point, _, _, _, y) backing.points[point] = y end
	end }
	ns.db.questSearchBox = true
	ns.QuestSearchRefresh()
	Tick(1)
	bar.button:Run("OnClick")
	bar.box:Type("darkshire")
	local list = ns.QuestSearchList()
	a, b, c = Alphas()
	Check(a == 0 and b == 0 and c == 0, ("list up: every quest of the game's faded at once (%.2f %.2f %.2f)")
		:format(a, b, c))
	Check(list and list.frame.shown and list.count == 1 and list.rows[1].questID == 1007
		and list.rows[1].title.text == "Supplies from Darkshire" and list.rows[1].lines[1].text == "Collect 8 Crate of Rations",
		("the match listed with its name and objective (%s: %s / %s)"):format(tostring(list and list.count),
			tostring(list and list.rows[1] and list.rows[1].title.text),
			tostring(list and list.rows[1] and list.rows[1].lines[1] and list.rows[1].lines[1].text)))
	Check(tracker.Header.alpha == 1, "the header stays over the list")
	Check(list.rows[1].title.template == "ObjectiveTrackerLineFont",
		"the name in the line font, as the tracker's: " .. tostring(list.rows[1].title.template))
	local row = list.rows[1]
	Check(row.disc.atlas == "UI-QuestPoi-QuestNumber" and row.mark.atlas == "Quest-In-Progress-Icon-yellow",
		"a row has the tracker's round icon, in progress")
	local function Ink(region) return region.ink and table.concat(region.ink, " ") end
	local still = Ink(row.lines[1])
	row:Run("OnEnter")
	Check(still == "0.8 0.8 0.8" and Ink(row.lines[1]) == "1 1 1" and Ink(row.dashes[1]) == "1 1 1",
		"under the mouse the line and its dash light: " .. tostring(still) .. " -> " .. tostring(Ink(row.lines[1])))
	row:Run("OnLeave")
	Check(Ink(row.lines[1]) == still and Ink(row.dashes[1]) == still, "and dim again as it leaves")
	superTracked = 1007
	T.wow.Fire("SUPER_TRACKING_CHANGED")
	Check(row.disc.atlas == "UI-QuestPoi-QuestNumber-SuperTracked" and row.mark.atlas == "Quest-In-Progress-Icon-Brown",
		"the tracked quest's circle lights at once")
	superTracked, complete[1007] = 0, true
	T.wow.Fire("QUEST_LOG_UPDATE")
	bar.box:Type("darkshire") -- (the pass the log event asks for: no timers here)
	Check(row.disc.atlas == "UI-QuestPoi-QuestNumber" and row.mark.atlas == "UI-QuestIcon-TurnIn-Normal",
		"a finished quest shows the hand-in mark")
	do
		local function Draw()
			T.wow.Fire("QUEST_LOG_UPDATE")
			bar.box:Type("darkshire")
		end
		-- (Still finished here: the hand-in line alone, no dash.)
		Draw()
		local text = row.lines[1]
		Check(text.text == "Ready for turn-in" and row.dashes[1].shown == false and not row.checks[1],
			"a finished quest: the turn-in line, no dash")
		complete[1007] = nil
		local realObjectives = C_QuestLog.GetQuestObjectives
		C_QuestLog.GetQuestObjectives = function(id)
			if id ~= 1007 then return realObjectives(id) end
			return { { text = "8/8 Crate", finished = true }, { text = "0/1 Ledger", finished = false } }
		end
		Draw()
		Check(row.lines[1].text == "8/8 Crate" and row.dashes[1].shown == false and row.checks[1].shown
			and row.checks[1].atlas == "ui-questtracker-tracker-check",
			"a finished objective: ticked, no dash")
		sequencedID = 1007
		Draw()
		Check(row.lines[1].text == "0/1 Ledger" and not row.lines[2].shown, "a quest in steps: its finished ones gone")
		sequencedID = nil
		Draw()
		Check(row.lines[2].text == "0/1 Ledger" and row.dashes[2].shown and not row.checks[2],
			"an open objective: its dash, no tick")
		C_QuestLog.GetNextWaypointText = function() return "Through the gate" end
		superTracked = 1007
		T.wow.Fire("SUPER_TRACKING_CHANGED")
		Check(row.lines[1].text:find("Through the gate") and row.dashes[1].shown and not row.checks[1].shown,
			"the tracked quest: its waypoint first, the tick gone from that line")
		superTracked = 0
		T.wow.Fire("SUPER_TRACKING_CHANGED")
		C_QuestLog.GetNextWaypointText, C_QuestLog.GetQuestObjectives = nil, realObjectives
		Draw()
		Check(not row.checks[1].shown and not row.lines[2].shown and not row.dashes[2].shown,
			"a row used again leaves no tick or dash behind")
	end
	complete[1007] = nil
	do
		local function Title()
			T.wow.Fire("QUEST_LOG_UPDATE")
			bar.box:Type("darkshire")
			return row.title.text
		end
		levels[1007], cvars.showQuestLevel, cvars.colorblindMode = 44, false, false
		local off = Title()
		cvars.showQuestLevel = true
		local on = Title()
		elites[1007] = true
		local elite = Title()
		local name = "Supplies from Darkshire"
		if ns.isRetail then
			Check(off == name and on == "[44] " .. name and elite == "[44] " .. name,
				"retail: the level only with its setting on (" .. on .. ")")
		else
			Check(off == "[44] " .. name and elite == "[44+] " .. name,
				"Forever: the level always, + an elite (" .. elite .. ")")
		end
		elites[1007] = nil
		local realPlayer, realColor, realOverrides = C_PlayerInfo, GetDifficultyColor, QuestUtilsOverrides
		C_PlayerInfo = { GetContentDifficultyQuestForPlayer = function() return 2 end }
		GetDifficultyColor = function() return { r = 1, g = 1, b = 0 } end
		QuestUtilsOverrides = { GetQuestTagText = function(id) return id == 1007 and "(Dungeon)" or nil end }
		cvars.showQuestDifficultyColor = false
		local plain = Title()
		cvars.showQuestDifficultyColor = true
		local colored = Title()
		Check(plain == "[44] " .. name .. " (Dungeon)", "the tag after the name, as the tracker writes it (" .. plain .. ")")
		Check(colored == "|cffffff00[44] " .. name .. " (Dungeon)|r",
			"the difficulty's color round it all, with that setting on")
		C_PlayerInfo, GetDifficultyColor, QuestUtilsOverrides = realPlayer, realColor, realOverrides
		cvars.showQuestDifficultyColor = false
		levels[1007] = nil
		Title()
	end
	list.rows[1]:Run("OnClick")
	T.fight = true
	list.rows[1]:Run("OnClick")
	T.fight = false
	Check(#opened == 1 and opened[1] == 1007, "a click opens that quest; in a fight it does nothing")
	do
		local function Bottom() return backing and backing.points.BOTTOM end
		-- (The title 12, a line gap 4, its one line 12; then the game's 10 under it.)
		Check(backing and backing.shown and backing.alpha == 0.6 and backing.kit == "common-opacity-background"
			and tracker.NineSlice.alpha == 0 and Bottom() == -38,
			("list up: the game's background gone, ours at its opacity under the last row (%s, %s, bottom %s)")
			:format(tostring(backing and backing.alpha), tostring(tracker.NineSlice.alpha), tostring(Bottom())))
		bar.box:Type("zzzz")
		Check(backing.shown and Bottom() == -26, "no match: the background down to that line (" .. tostring(Bottom()) .. ")")
		tracker.NineSlice.alpha, tracker.NineSlice.cinematicOwnAlpha = 0, nil
		bar.box:Type("darkshire")
		Check(not backing.shown, "opacity 0: no background")
		tracker.NineSlice.alpha = 0.6
		bar.box:Type("darkshir")
		Check(backing.shown and backing.alpha == 0.6, "opacity back: the background back")
		cvars.questPOI = false
		bar.box:Type("darkshire")
		Check(row.disc.shown == false and row.mark.shown == false, "questPOI off: no round icon, as the tracker")
		cvars.questPOI = true
		bar.box:Type("darkshir")
		Check(row.disc.shown == true and row.mark.shown == true, "questPOI on: the icon back")
	end
	bar.box:Type("boars")
	local more = tonumber((list.more.text or ""):match("%+(%d+)")) or 0
	Check(list.count > 3 and list.count + more == 39 and list.more.shown,
		("more than fits: %d rows and +%d"):format(list.count, more))
	bar.box:Type("zzzz")
	Check(list.count == 0 and list.none.shown and not list.rows[1].shown, "no match: said in the list")
	Tick(2)
	a, b, c = Alphas()
	Check(a == 0 and b == 0 and c == 0, "still faded after the passes")
	bar.box:Run("OnEscapePressed")
	a, b, c = Alphas()
	Check(not list.frame.shown and a == 1 and b == 1 and c == 1, "Escape: list gone, the game's quests back at once")
	ns.db.questSearch = true
	box:Type("darkshire")
	a, b = Alphas()
	Check(list.frame.shown and list.count == 1 and a == 0 and b == 0, "the Quest Log's box lists the same way")
	tracker.isCollapsed = true
	box:Type("darkshir")
	Check(not list.frame.shown, "tracker collapsed: no list")
	tracker.isCollapsed = false
	box:Type("")
	a, b = Alphas()
	Check(not list.frame.shown and a == 1 and b == 1, "Quest Log box emptied: all back")

	-- 6b. Quests you aren't tracking (questSearchAll): listed after the tracked,
	-- under a line; the log's hidden ones never; the switch off = tracked only.
	local function Entry(id)
		for _, q in ipairs(log) do if q.questID == id then return q end end
	end
	local was = { Entry(1005).title, Entry(1006).title, Entry(1008).title }
	Entry(1005).title, Entry(1006).title, Entry(1008).title = "Zebra hunt", "Zebra pelts", "Zebra trap"
	Entry(1008).isHidden = true
	local untracked = { [1006] = true, [1008] = true }
	C_QuestLog.GetQuestWatchType = function(id) if not untracked[id] then return 0 end end
	T.wow.Fire("QUEST_WATCH_LIST_CHANGED") -- (the texts built again)
	box:Type("zebra")
	Check(list.frame.shown and list.count == 2 and list.rows[1].questID == 1005 and list.rows[2].questID == 1006,
		"untracked: after the tracked, the log's hidden one left out (" .. tostring(list.count) .. " rows)")
	Check(list.sep.shown and list.sep.text == ns.L["Not tracked"], "untracked: the Not tracked line is up")
	box:Type("zebra hunt")
	Check(list.count == 1 and not list.sep.shown, "only tracked ones match: no Not tracked line")
	box:Type("zebra")
	ns.db.questSearchAll = false
	ns.QuestSearchRefresh()
	Check(list.count == 1 and list.rows[1].questID == 1005 and not list.sep.shown,
		"Include untracked off: the tracked one only")
	box:Type("pelts")
	Check(list.count == 0 and list.none.shown and list.none.text == ns.L["No tracked quest matches"],
		"Include untracked off: an untracked quest finds nothing, said as before")
	ns.db.questSearchAll = true
	ns.QuestSearchRefresh()
	Check(list.count == 1 and list.rows[1].questID == 1006 and list.sep.shown and list.none.text == ns.L["No quest matches"],
		"Include untracked back on: it is found, alone under the line")
	Entry(1005).title, Entry(1006).title, Entry(1008).title = was[1], was[2], was[3]
	Entry(1008).isHidden = nil
	C_QuestLog.GetQuestWatchType = function() return 0 end
	T.wow.Fire("QUEST_WATCH_LIST_CHANGED")
	box:Type("")

	-- 6c. Other quests (questOthers): a section under the tracker listing the
	-- quests it doesn't hold, names only; click opens, the header folds it.
	tracker.GetBottom = function() return 300 end
	tracker.GetTop = function() return 900 end
	local gone = { [1006] = true, [1008] = true, [1009] = true }
	Entry(1008).isHidden = true
	C_QuestLog.GetQuestWatchType = function(id) if not gone[id] then return 0 end end
	T.wow.Fire("QUEST_WATCH_LIST_CHANGED")
	ns.db.questOthers, ns.db.questOthersCollapsed = false, false
	ns.QuestSearchRefresh()
	Check(ns.QuestOthers() == nil, "Other quests off: nothing is made")
	ns.db.questOthers = true
	ns.QuestSearchRefresh()
	local others = ns.QuestOthers()
	Check(others and others.frame.shown and others.total == 2 and others.count == 2
		and others.rows[1].questID == 1006 and others.rows[2].questID == 1009,
		"Other quests on: the two untracked quests listed, the hidden one left out ("
		.. tostring(others and others.total) .. ")")
	Check(others.head.text.text == ns.L["Other quests"] .. " (2)", "the header says how many: " .. tostring(others.head.text.text))
	-- (A row looks like the game's: its objective lines under the name, as a search list's row has them.)
	Check(others.rows[1].lines[1] and others.rows[1].lines[1]:IsShown() and others.rows[1].dashes[1].shown ~= nil,
		"a row has its objective lines, like the tracker's: " .. tostring(others.rows[1].lines[1] and others.rows[1].lines[1].text))
	local clicked = #opened
	others.rows[1]:Run("OnClick")
	Check(#opened == clicked + 1 and opened[#opened] == 1006, "a click on a row opens that quest")
	others.head:Run("OnClick")
	Check(not others.rows[1]:IsShown() and others.count == 0 and others.shown and others.total == 2,
		"the header folds it: the rows go, the header stays")
	others.head:Run("OnClick")
	Check(others.rows[1]:IsShown() and others.count == 2, "and again: the rows are back")
	ns.db.questOthersCollapsed = true
	ns.QuestSearchRefresh()
	Check(others.collapsed and others.count == 0, "Start collapsed on: folded")
	ns.db.questOthersCollapsed = false
	ns.QuestSearchRefresh()
	Check(not others.collapsed and others.count == 2, "Start collapsed off: open")
	box:Type("zebra")
	Check(not others.shown and not others.frame.shown, "a search list up: the section steps aside")
	box:Type("")
	Check(others.shown and others.frame.shown, "the search ended: it is back")
	tracker.isCollapsed = true
	ns.QuestSearchRefresh()
	Check(not others.shown, "the tracker collapsed: the section goes with it")
	tracker.isCollapsed = nil
	Check(others.side == "below", "room under the tracker: under it")
	-- (The frame runs to the screen's end, the quests end higher: under the quests, not beside.)
	tracker.GetBottom = function() return 150 end
	tracker.GetTop = function() return 900 end
	local module = { IsShown = function() return true end, GetBottom = function() return 700 end,
		GetHeight = function() return 300 end }
	tracker.modules = { section, module }
	ns.QuestSearchRefresh()
	Check(others.shown and others.side == "below" and others.edge == 700,
		"the quests end at 700 above a frame that runs lower: under the quests (" .. tostring(others.edge) .. ")")
	tracker.modules = { section }
	ns.QuestSearchRefresh()
	Check(others.shown and others.side == "left" and others.count == 2, "no room under the tracker (above the bars' art): beside it, on its left")
	tracker.GetTop = function() return 250 end
	ns.QuestSearchRefresh()
	Check(not others.shown, "no room beside it either: hidden")
	tracker.GetBottom = function() return 300 end
	gone[1006], gone[1009] = nil, nil
	T.wow.Fire("QUEST_WATCH_LIST_CHANGED")
	ns.QuestSearchRefresh()
	Check(not others.shown, "every quest tracked: no section")
	gone[1006], gone[1009] = true, true
	T.wow.Fire("QUEST_WATCH_LIST_CHANGED")
	ns.QuestSearchRefresh()
	Check(others.shown, "an untracked quest again: the section is back")
	-- (A full log, none of it tracked: as many as the room holds, the rest counted on a "+N" line.)
	Entry(1008).isHidden = nil
	C_QuestLog.GetQuestWatchType = function() return nil end
	tracker.GetBottom = function() return 150 end
	tracker.GetTop = function() return 900 end
	T.wow.Fire("QUEST_WATCH_LIST_CHANGED")
	ns.QuestSearchRefresh()
	local listed = others.count
	Check(others.shown and others.total == 40 and listed >= 10 and listed < 40 and others.more.shown
		and others.more.text == "+" .. (40 - listed),
		("all 40 quests untracked: %d listed with their lines, %s for the rest (%s)"):format(listed,
		tostring(others.more.text), tostring(others.side)))
	Check(others.rows[listed].lines[1]:IsShown() and not others.rows[listed + 1]:IsShown(),
		"the last row shown has its lines; the next one is not drawn")
	C_QuestLog.GetQuestWatchType = function(id) if not gone[id] then return 0 end end
	Entry(1008).isHidden = true
	tracker.GetBottom = function() return 300 end
	T.wow.Fire("QUEST_WATCH_LIST_CHANGED")
	ns.QuestSearchRefresh()
	ns.db.questOthers = false
	ns.QuestSearchRefresh()
	Check(not others.shown, "switch off: gone")
	Entry(1008).isHidden = nil
	C_QuestLog.GetQuestWatchType = function() return 0 end
	T.wow.Fire("QUEST_WATCH_LIST_CHANGED")
	ns.QuestSearchRefresh()

	-- 7. The log search is the box's sub option; Keep open while filtered.
	ns.db.questSearchBox = false
	ns.QuestSearchRefresh()
	box:Type("darkshire")
	Check(ns.questSearchOn == false and not list.frame.shown, "the box's switch off: the log search filters nothing")
	box:Type("")
	ns.db.questSearchBox = true
	ns.QuestSearchRefresh()
	local held, set = nil, ns.QuestSearchSet
	ns.QuestSearchSet = function(matches, listed, hold)
		if matches then held = hold end
		return set(matches, listed, hold)
	end
	bar.button:Run("OnClick")
	bar.box:Type("darkshire")
	bar.box:ClearFocus()
	Check(held == true and tracker.Header.alpha == 1, "Keep open on: left, still held")
	ns.db.questSearchKeepOpen = false
	ns.QuestSearchRefresh()
	Check(held == false, "Keep open off and not in the box: not held")
	bar.box:SetFocus()
	Check(held == true, "back in the box: held")
	bar.box:ClearFocus()
	Check(held == false, "left again: let go")
	-- (Faded away and hovered again: still filtered.)
	entry.alpha = 0
	Tick(2)
	a, b, c = Alphas()
	Check(a == 0 and b == 0 and c == 0 and list.frame.shown and ns.questSearchOn == true,
		("let go and faded: still the list, the quests still faded (%.2f %.2f %.2f)"):format(a, b, c))
	ns.db.questSearchKeepOpen = true
	ns.QuestSearchRefresh()
	Check(held == true, "Keep open ticked mid-search: held again")
	bar.box:Run("OnEscapePressed")
	ns.db.questSearchKeepOpen = false
	box:SetFocusForTest(true)
	box:Type("darkshire")
	Check(held == true, "in the Quest Log's box: held")
	box:SetFocusForTest(false)
	Check(held == false, "left the Quest Log's box: let go")
	box:Type("")
	ns.db.questSearchKeepOpen = true
	ns.QuestSearchSet = set

	-- 8. The gamepad UI on: a row's click never opens the quest from our code
	-- (blocked lines), a secure button over it clicks the game's own name.
	local pad, cover = true, nil
	local realInput, realMap, realParent = InputUtil, WorldMapFrame, UIParent
	InputUtil = { IsGamepadUIEnabled = function() return pad end }
	WorldMapFrame = { IsShown = function() return false end }
	UIParent = { GetEffectiveScale = function() return 1 end }
	QuestLogMicroButton = {}
	local header1007 = {}
	QuestObjectiveTracker = { GetExistingBlock = function(_, id)
		if id == 1007 then return { HeaderButton = header1007 } end
	end }
	CampaignQuestObjectiveTracker = { GetExistingBlock = function() end }
	local stub = CreateFrame
	CreateFrame = function(kind, name, ...)
		if name ~= "CinematicQuestSearchOpen" then return stub(kind, name, ...) end
		cover = { attr = {}, scripts = {}, shown = true }
		function cover:SetAttribute(k, v) self.attr[k] = v end
		function cover:SetScript(k, fn) self.scripts[k] = fn end
		function cover:Show() self.shown = true end
		function cover:Hide() self.shown = false end
		function cover:IsShown() return self.shown end
		function cover:SetPoint(_, _, _, x, y) self.x, self.y = x, y end
		function cover:SetSize(w, h) self.w, self.h = w, h end
		function cover:RegisterForClicks() end
		function cover:SetFrameStrata() end
		function cover:ClearAllPoints() end
		return cover
	end
	bar.button:Run("OnClick")
	bar.box:Type("darkshire")
	row = ns.QuestSearchList().rows[1]
	row.GetRect = function() return 10, 20, 250, 40 end
	row.GetEffectiveScale = function() return 2 end
	local before = #opened
	row:Run("OnClick")
	Check(#opened == before, "gamepad UI: the row's own click opens nothing from our code")
	row:Run("OnEnter")
	Check(cover and cover.shown and cover.attr.type == "click" and cover.attr.clickbutton == header1007
		and cover.x == 20 and cover.y == 40 and cover.w == 500 and cover.h == 80,
		"gamepad UI: under the mouse, a secure button over the row clicks the game's name of the quest")
	T.fight = false
	T.wow.Fire("PLAYER_REGEN_DISABLED")
	Check(cover and not cover.shown, "a fight starting takes the button off")
	QuestObjectiveTracker = { GetExistingBlock = function() end }
	row:Run("OnEnter")
	Check(cover.shown and cover.attr.clickbutton == QuestLogMicroButton, "no block for it: the game's Quest Log button")
	bar.box:Run("OnEscapePressed")
	Check(not cover.shown, "the search ended: the button goes with the list")
	pad = false
	bar.button:Run("OnClick")
	bar.box:Type("darkshire")
	cover.shown = false
	row:Run("OnEnter")
	before = #opened
	row:Run("OnClick")
	Check(not cover.shown and #opened == before + 1, "gamepad UI off: no button, the row opens the quest itself")
	bar.box:Run("OnEscapePressed")
	InputUtil, WorldMapFrame, UIParent = realInput, realMap, realParent
	QuestObjectiveTracker, CampaignQuestObjectiveTracker, QuestLogMicroButton = nil, nil, nil
	CreateFrame = real
end

-- luacheck: pop
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
