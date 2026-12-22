-- Cinematic: the quest tracker follows the Quest Log's search box (Map & Quest
-- Log, "Search Quest Log"; Quest tracker page, Follow the quest log search).
-- Typing there lists the matching quests (tracked first, the others under a
-- "Not tracked" line, with Include untracked quests on) in a list of our own on the
-- tracker, the game's quests faded out under it (Frames.lua
-- ns.QuestSearchSet), until the box is empty. The game's quests are never
-- moved: every match shows whatever the tracker had room for or has
-- collapsed, and a click on a row opens that quest. The game clears the box when the map
-- closes (QuestMapFrame_OnHide), which ends it. Forever and retail
-- (QuestScrollFrame.SearchBox); Classic Era has no such box.
--
-- Search box in the quest tracker (questSearchBox): our own box on the
-- tracker's header. A magnifier opens it; it filters the same way and wins
-- over the Quest Log's box while it has text. Enter keeps the filter and gives
-- the keys back, Escape or the X ends it. Ours only, children of the header:
-- nothing is written to the game's frames.
--
-- The game's own matcher (QuestSearcher) is file-local, so the match is
-- ours: every word typed is found, any case, in the quest's name or its
-- objectives' text. Performance: runs once per change of the box's text (and
-- once more, half a second after a quest log event, while a search is up),
-- never per frame; the list's rows are pooled and laid out only then. Each
-- quest's lowercased text is kept (rebuilt only after a
-- quest log event, from the log's own calls) so a keystroke walks strings
-- and calls nothing of the game's; the tables are reused.
local _, ns = ...
local CreateFrame = ns.TimedFile("UI/QuestSearch.lua")

local questLog = C_QuestLog
local texts = {}   -- [questID] = lowercased name and objectives, kept until a log event
local dirty = true -- the log changed since texts was built
local matches = {} -- the questIDs that match now (reused)
local data = {}    -- [questID] = { title, lines = { { text, done } } }, for the list's rows
local order = {}   -- the questIDs in the log's order
local words = {}   -- the words typed (reused)
local applyAt = nil -- a re-apply is waiting (after a log event while searching)
local hooked = false

local function Plain(value)
	return type(value) == "string" and not (issecretvalue and issecretvalue(value))
end

local function Number(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value))
end

local function Box()
	local scroll = _G.QuestScrollFrame
	return type(scroll) == "table" and scroll.SearchBox or nil
end

-- The quest the arrow points to, or nil.
local function Tracked()
	local read = _G.C_SuperTrack and _G.C_SuperTrack.GetSuperTrackedQuestID
	local questID = read and read()
	if Number(questID) then return questID end
end

-- "[44] " as the tracker writes it before a name: always on WoW Forever ("+"
-- an elite), on retail with its quest level or colorblind setting on. The
-- settings are read by C_CVar, not the game's cache (ours would taint it).
local function Level(questID)
	local read = _G.C_CVar and _G.C_CVar.GetCVarBool
	if ns.isRetail and not (read and (read("showQuestLevel") or read("colorblindMode"))) then return "" end
	local level = questLog.GetQuestDifficultyLevel and questLog.GetQuestDifficultyLevel(questID)
	if not (Number(level) and level > 0) then return "" end
	local elite = not ns.isRetail and questLog.IsEliteQuest and questLog.IsEliteQuest(questID)
	return "[" .. level .. ((elite and ns.Flag(elite)) and "+] " or "] ")
end

-- The name as the tracker writes it: level first, the "(Dungeon)" tag after
-- (WoW Forever), and all of it in the difficulty's color with that setting on.
-- The two game functions asked only read; its cached setting is not asked.
local function Title(questID, name)
	local overrides = _G.QuestUtilsOverrides
	local tag = overrides and overrides.GetQuestTagText and overrides.GetQuestTagText(questID)
	if Plain(tag) and tag ~= "" then name = name .. " " .. tag end
	name = Level(questID) .. name
	local read = _G.C_CVar and _G.C_CVar.GetCVarBool
	local difficulty = _G.C_PlayerInfo and _G.C_PlayerInfo.GetContentDifficultyQuestForPlayer
	if not (read and read("showQuestDifficultyColor") and difficulty and _G.GetDifficultyColor) then return name end
	local of = difficulty(questID)
	local color = Number(of) and _G.GetDifficultyColor(of)
	if not color then return name end
	return ("|cff%02x%02x%02x%s|r"):format(color.r * 255 + 0.5, color.g * 255 + 0.5, color.b * 255 + 0.5, name)
end

-- (The kinds of line: color, no dash, ticked. One kind a line, not three
-- fields: less garbage.)
local KINDS = {
	open = { "Normal" },
	done = { "Complete", true, true },
	hand = { "Normal", true },
	ready = { "Complete", true },
	failed = { "Failed", true },
}

local function Line(entry, text, kind)
	if Plain(text) and text ~= "" then
		entry.lines[#entry.lines + 1] = { text = text, kind = kind or "open" }
	end
end

-- A quest's lines, as the tracker's quest module picks them (DoQuestObjectives
-- and UpdateSingle): a finished objective ticked, no dash; a finished quest
-- only its hand-in line; the next waypoint first for the tracked quest.
local function Lines(entry, questID, index, info, objectives, isTracked)
	local waypoint = questLog.GetNextWaypointText and (isTracked or entry.complete)
		and questLog.GetNextWaypointText(questID)
	-- (Above the hand-in line or the objectives, the tracked quest's only.)
	local above = nil
	if isTracked and Plain(waypoint) then
		local format = _G.WAYPOINT_OBJECTIVE_FORMAT_OPTIONAL
		above = format and format:format(waypoint) or waypoint
	end
	if entry.complete then
		local how = _G.GetQuestLogCompletionText and _G.GetQuestLogCompletionText(index)
		if info.isAutoComplete then
			Line(entry, _G.QUEST_WATCH_QUEST_COMPLETE)
			Line(entry, _G.QUEST_WATCH_CLICK_TO_COMPLETE)
		elseif Plain(how) and how ~= "" then
			Line(entry, above)
			Line(entry, how, "hand")
		elseif Plain(waypoint) then
			Line(entry, waypoint)
		else
			Line(entry, _G.QUEST_WATCH_QUEST_READY or "Ready for turn-in", "ready")
		end
		return
	end
	local failed = questLog.IsFailed and questLog.IsFailed(questID)
	if failed and ns.Flag(failed) then
		Line(entry, _G.FAILED or "Failed", "failed")
		return
	end
	Line(entry, above)
	local sequenced = _G.IsQuestSequenced and _G.IsQuestSequenced(questID)
	sequenced = sequenced and ns.Flag(sequenced)
	for o = 1, type(objectives) == "table" and #objectives or 0 do
		local objective = objectives[o]
		if objective then
			if not objective.finished then
				Line(entry, objective.text)
			elseif not sequenced then
				Line(entry, objective.text, "done")
			end
		end
	end
end

-- Every quest in the log (not its headers): its name and objectives, lowercased.
local function Build()
	wipe(texts)
	wipe(data)
	wipe(order)
	dirty = false
	if not (questLog and questLog.GetNumQuestLogEntries and questLog.GetInfo) then return end
	local objectivesOf = questLog.GetQuestObjectives
	local watch = questLog.GetQuestWatchType
	local tracked = Tracked()
	for i = 1, questLog.GetNumQuestLogEntries() do
		local info = questLog.GetInfo(i)
		local questID = info and not info.isHeader and info.questID
		if type(questID) == "number" and questID > 0 then
			local text = Plain(info.title) and info.title or ""
			local entry = { title = text, lines = {} }
			local complete = questLog.IsComplete and questLog.IsComplete(questID)
			entry.complete = complete and ns.Flag(complete) and true or false
			-- (Tracked or not, and the entries the Quest Log itself leaves out:
			-- hidden, a task, a bounty not done: QuestMapFrame's list filter.)
			entry.watched = not watch or watch(questID) ~= nil
			entry.hidden = info.isHidden == true or info.isTask == true
				or (info.isBounty == true and not entry.complete)
			local kind = _G.C_QuestInfoSystem and _G.C_QuestInfoSystem.GetQuestClassification
				and _G.C_QuestInfoSystem.GetQuestClassification(questID)
			if Number(kind) then entry.kind = kind end
			entry.title = Title(questID, entry.title)
			local objectives = objectivesOf and objectivesOf(questID)
			if type(objectives) == "table" then
				for o = 1, #objectives do
					local line = objectives[o] and objectives[o].text
					if Plain(line) and line ~= "" then text = text .. "\n" .. line end
				end
			end
			Lines(entry, questID, i, info, objectives, tracked == questID)
			texts[questID] = text:lower()
			data[questID] = entry
			order[#order + 1] = questID
		end
	end
end

-- The questIDs matching the words, in `matches`; false with nothing typed.
local function Match(typed)
	wipe(words)
	for word in typed:lower():gmatch("%S+") do words[#words + 1] = word end
	if #words == 0 then return false end
	if dirty then Build() end
	wipe(matches)
	-- (Quests you aren't tracking too, unless the switch is off: then only the tracked.)
	local untracked = not (ns.db and ns.db.questSearchAll == false)
	for questID, text in pairs(texts) do
		local entry = data[questID]
		if entry and (entry.watched or (untracked and not entry.hidden)) then
			local all = true
			for i = 1, #words do
				if not text:find(words[i], 1, true) then all = false break end
			end
			if all then matches[questID] = true end
		end
	end
	return true
end

local bar = nil -- { button, box }: made the first time it's wanted

-- What to search for: our box's text, else the Quest Log's (with its switch on).
local function Typed()
	if bar and bar.box:IsShown() then
		local own = bar.box:GetText()
		if Plain(own) and own:find("%S") then return own, true end
	end
	if ns.db and ns.db.questSearch and ns.db.questSearchBox and ns.PageOn and ns.PageOn("handleQuests") then
		local box = Box()
		local typed = box and box.GetText and box:GetText()
		if Plain(typed) then return typed, false end
	end
end

-- The list of matches: ours, a child of the tracker (it fades with it), under
-- its header. It takes the mouse over the whole of the faded tracker, so no
-- click lands on a quest or item button that can't be seen.
local list = nil -- { frame, rows, more, none, shown, count }
-- (The game's own: a quest block 10 under the one before it and its lines 4 apart, the title too;
-- Dev/QuestFocusTest.lua "match", run qf610. SEP: the "Not tracked" line's height.)
local ROW_GAP, LINE_GAP, INDENT, SEP = 10, 4, 28, 18
local TITLE, TITLE_OVER = { 0.75, 0.61, 0 }, { 1, 0.82, 0 }
local SHADES = { Normal = { 0.8, 0.8, 0.8 }, Complete = { 0.6, 0.6, 0.6 }, Failed = { 0.8, 0.1, 0.1 },
	NormalHighlight = { 1, 1, 1 }, FailedHighlight = { 1, 0.13, 0.13 } }
-- A line's color under the mouse; a finished one keeps its own.
local OVER = { Normal = "NormalHighlight", Failed = "FailedHighlight" }
local TICK = "ui-questtracker-tracker-check"

local function Color(name, fallback)
	local colors = _G.OBJECTIVE_TRACKER_COLOR
	local color = type(colors) == "table" and colors[name]
	if color then return color.r, color.g, color.b end
	return fallback[1], fallback[2], fallback[3]
end

-- The round icon the tracker puts left of a quest: the game's own pictures
-- on two textures of ours (its button would run its code from our row). By
-- the quest's classification: { circle, hand-in mark }.
local ICONS = {}
do
	local kinds = _G.Enum and _G.Enum.QuestClassification or {}
	local function Kind(name, art, bang)
		local pair = {
			"UI-QuestPoi" .. art .. "-QuestNumber",
			bang or ("UI-QuestPoi" .. art .. "-QuestBangTurnIn"),
		}
		pair[3] = pair[1] .. "-SuperTracked"
		ICONS[name == "plain" and "plain" or kinds[name] or name] = pair
	end
	Kind("plain", "", "UI-QuestIcon-TurnIn-Normal")
	Kind("Campaign", "Campaign")
	Kind("Calling", "Campaign", "UI-DailyQuestPoiCampaign-QuestBangTurnIn")
	Kind("Legendary", "Legendary")
	Kind("Important", "Important")
	Kind("Recurring", "Recurring")
	Kind("Meta", "Wrapper")
end

local function Icon(row, questID, entry)
	local pair = ICONS[entry.kind or "plain"] or ICONS.plain
	local chosen = Tracked() == questID
	-- (The tracker draws no icons with the game's questPOI off.)
	local read = _G.C_CVar and _G.C_CVar.GetCVarBool
	local icons = not (read and read("questPOI") == false)
	row.disc:SetShown(icons)
	row.mark:SetShown(icons)
	row.disc:SetAtlas(pair[chosen and 3 or 1], true)
	if entry.complete then
		row.mark:SetAtlas(pair[2], true)
	else
		row.mark:SetAtlas(chosen and "Quest-In-Progress-Icon-Brown" or "Quest-In-Progress-Icon-yellow", true)
	end
end

local function Font(name, fallback) return _G[name] and name or fallback end

local function PadUI()
	local input = _G.InputUtil
	return input ~= nil and input.IsGamepadUIEnabled ~= nil and input.IsGamepadUIEnabled() == true
end

-- The quest opened as a click on its name in the tracker does. Not in a
-- fight: the game refuses an addon's windows there. And never from here with
-- the gamepad UI on: the map then takes the controller, refused under our
-- code with blocked lines that go on after (quest-details-gamepad-open). The
-- cover below makes the click the game's own.
local function OpenQuest(questID)
	if InCombatLockdown() or PadUI() then return end
	local open = _G.QuestMapFrame_OpenToQuestDetails
	if open then open(questID) end
end

-- A row's colors, lit under the mouse as the tracker lights a quest: the
-- unfinished lines and their dashes. (A name in its difficulty's color stays
-- that color: the tracker's does too.)
local function Paint(row)
	local over = row.over
	row.title:SetTextColor(Color(over and "HeaderHighlight" or "Header", over and TITLE_OVER or TITLE))
	for i = 1, #row.tones do
		local tone = row.tones[i]
		local lit = over and OVER[tone]
		local name = lit or tone
		row.lines[i]:SetTextColor(Color(name, SHADES[name]))
		name = lit and "NormalHighlight" or tone
		row.dashes[i]:SetTextColor(Color(name, SHADES[name]))
	end
end
-- With the gamepad UI on: a secure button over the row under the mouse, which
-- clicks the game's own name of that quest in the tracker (faded, still
-- there). No block for it (past the screen's end): the game's Quest Log button.
local MODULES = { "QuestObjectiveTracker", "CampaignQuestObjectiveTracker" }
local function GameClick(questID)
	for i = 1, #MODULES do
		local module = _G[MODULES[i]]
		local block = module and module.GetExistingBlock and module:GetExistingBlock(questID)
		if block and block.HeaderButton then return block.HeaderButton end
	end
	local map = _G.WorldMapFrame
	if not (map and map:IsShown()) then return _G.QuestLogMicroButton end
end

local cover
local function Uncover()
	if cover and cover:IsShown() and not InCombatLockdown() then
		local row = cover.row
		cover:Hide()
		if row then row.over = false Paint(row) end
	end
end

local function Cover(row)
	if InCombatLockdown() then return end
	local target = GameClick(row.questID)
	if not target then return Uncover() end
	-- (By screen rect: a secure frame can't be anchored to our plain rows.)
	local left, bottom, width, height = row:GetRect()
	if not (Number(left) and Number(bottom) and Number(width) and Number(height)) then return end
	if not cover then
		cover = CreateFrame("Button", "CinematicQuestSearchOpen", UIParent, "SecureActionButtonTemplate")
		cover:SetAttribute("type", "click")
		cover:SetAttribute("useOnKeyDown", false)
		cover:RegisterForClicks("LeftButtonUp")
		cover:SetFrameStrata("DIALOG")
		cover:SetScript("OnEnter", function(self) self.row.over = true Paint(self.row) end)
		cover:SetScript("OnLeave", Uncover)
	end
	local scale = row:GetEffectiveScale() / UIParent:GetEffectiveScale()
	cover.row = row
	cover:SetAttribute("clickbutton", target)
	cover:ClearAllPoints()
	cover:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * scale, bottom * scale)
	cover:SetSize(width * scale, height * scale)
	cover:Show()
end

function ns.QuestSearchCover() return cover end

local function RowEnter(row)
	row.over = true
	Paint(row)
	if PadUI() then Cover(row) end
end
local function RowLeave(row) row.over = false Paint(row) end
local function RowClick(row) OpenQuest(row.questID) end

local function Text(parent, font)
	local text = parent:CreateFontString(nil, "OVERLAY", font)
	text:SetJustifyH("LEFT")
	text:SetWordWrap(true)
	return text
end

-- Where the game's own quest names start, to line ours up with them: how far right (or left) of
-- a left edge of ours our name goes, and the width a row needs for its text to wrap where the
-- game's does. Read from any quest block the game has up; kept when it has none (no quests in it).
local gameShift, gameWidth = 0, nil
local function GameBlock(refLeft)
	local tracker = _G.ObjectiveTrackerFrame
	local modules = tracker and tracker.modules
	if Number(refLeft) and type(modules) == "table" then
		for _, module in ipairs(modules) do
			for _, group in pairs(type(module.usedBlocks) == "table" and module.usedBlocks or {}) do
				for _, block in pairs(type(group) == "table" and group or {}) do
					if type(block) == "table" and block.HeaderText and block.GetLeft then
						local left, wide = block:GetLeft(), block:GetWidth()
						if Number(left) and Number(wide) and wide > 100 then
							gameShift = math.max(-60, math.min(60, left - refLeft - INDENT))
							gameWidth = wide + INDENT
							return gameShift, gameWidth
						end
					end
				end
			end
		end
	end
	return gameShift, gameWidth
end

local function Row(pool, i)
	local row = pool.rows[i]
	if row then return row end
	row = CreateFrame("Button", nil, pool.frame)
	-- (The game draws a quest's name in its line font; the header font is the areas'.)
	row.title = Text(row, Font("ObjectiveTrackerLineFont", "GameFontNormal"))
	row.title:SetPoint("TOPLEFT", row, "TOPLEFT", INDENT, 0)
	row.lines, row.dashes, row.checks, row.tones = {}, {}, {}, {}
	row.over = false
	row.disc = row:CreateTexture(nil, "ARTWORK", nil, 0)
	row.disc:SetPoint("CENTER", row, "TOPLEFT", INDENT - 17, -5)
	row.mark = row:CreateTexture(nil, "ARTWORK", nil, 1)
	row.mark:SetPoint("CENTER", row.disc, "CENTER", 0, 0)
	row:SetScript("OnEnter", RowEnter)
	row:SetScript("OnLeave", RowLeave)
	row:SetScript("OnHide", RowLeave)
	row:SetScript("OnClick", RowClick)
	pool.rows[i] = row
	if ns.ClicksChanged then ns.ClicksChanged() end
	return row
end

-- One quest in its row; returns the row's height. Bare: its name only (the
-- Other quests section).
local function Fill(row, questID, width, bare)
	local entry = data[questID]
	row.questID = questID
	row:SetWidth(width)
	row.title:SetWidth(width - INDENT)
	row.title:SetText(entry.title)
	Icon(row, questID, entry)
	local height = row.title:GetStringHeight()
	local font = Font("ObjectiveTrackerLineFont", "GameFontHighlightSmall")
	local count = bare and 0 or #entry.lines
	for i = 1, count do
		local text, dash = row.lines[i], row.dashes[i]
		if not text then
			text, dash = Text(row, font), row:CreateFontString(nil, "OVERLAY", font)
			dash:SetText(_G.QUEST_DASH or "- ")
			row.lines[i], row.dashes[i] = text, dash
		end
		local line = entry.lines[i]
		local kind = KINDS[line.kind]
		row.tones[i] = kind[1]
		-- (A line without a dash keeps its place: the text stays in step.)
		local indent = dash:GetStringWidth()
		if not (Number(indent) and indent > 0) then indent = 8 end
		local y = height + LINE_GAP
		dash:ClearAllPoints()
		dash:SetPoint("TOPLEFT", row, "TOPLEFT", INDENT, -y + 1)
		dash:SetShown(not kind[2])
		text:ClearAllPoints()
		text:SetPoint("TOPLEFT", row, "TOPLEFT", INDENT + indent, -y)
		text:SetWidth(width - INDENT - indent)
		text:SetText(line.text)
		text:Show()
		local check = row.checks[i]
		if kind[3] and not check then
			check = row:CreateTexture(nil, "ARTWORK")
			check:SetSize(16, 16)
			check:SetAtlas(TICK, false)
			row.checks[i] = check
		end
		if check then
			check:ClearAllPoints()
			check:SetPoint("TOPLEFT", row, "TOPLEFT", INDENT - 10, -y + 2)
			check:SetShown(kind[3] == true)
		end
		height = y + text:GetStringHeight()
	end
	for i = count + 1, #row.lines do
		row.lines[i]:Hide()
		row.dashes[i]:Hide()
		row.tones[i] = nil
		if row.checks[i] then row.checks[i]:Hide() end
	end
	Paint(row)
	row:SetHeight(height)
	return height
end

local function HideList()
	Uncover()
	if list then
		list.frame:Hide()
		list.shown, list.count = false, 0
	end
end

-- The tracker's background (Edit Mode, Opacity) is faded with its quests and
-- is as tall as all of them: the same pictures on a panel of ours, ending under
-- the last row. The player's alpha is the one kept from before the fade
-- (ns.FadeRelative). Made the first time there is one to draw.
local BOTTOM = 10 -- (the game's bottomModulePadding)
-- Below: the Other quests section's own panel, from its top (a card under the
-- tracker's), not from the tracker's.
local function Backing(pool, tracker, height, below)
	local slice = tracker.NineSlice
	local alpha = slice and (slice.cinematicOwnAlpha or slice:GetAlpha())
	local panel = pool.backing
	if not (Number(alpha) and alpha > 0 and _G.NineSliceUtil) then
		if panel then panel:Hide() end
		return
	end
	if not panel then
		panel = CreateFrame("Frame", nil, pool.frame)
		_G.NineSliceUtil.ApplyLayoutByName(panel, "UniqueCornersLayout", "common-opacity-background")
		pool.backing = panel
	end
	panel:SetFrameLevel(tracker:GetFrameLevel()) -- (under the header and our rows)
	panel:ClearAllPoints()
	if below then
		panel:SetPoint("TOPLEFT", pool.frame, "TOPLEFT", -30, 8)
		panel:SetPoint("TOPRIGHT", pool.frame, "TOPRIGHT", 5, 8)
	else
		panel:SetPoint("TOPLEFT", tracker, "TOPLEFT", -30, 0)
		panel:SetPoint("TOPRIGHT", tracker, "TOPRIGHT", 5, 0)
	end
	panel:SetPoint("BOTTOM", pool.frame, "TOP", 0, -(height + BOTTOM))
	panel:SetAlpha(alpha)
	panel:Show()
end

-- The matching tracked quests, in the log's order, as far down as the screen goes.
local function ShowList(tracker)
	local header = tracker.Header
	if not list then
		local frame = CreateFrame("Frame", nil, tracker)
		frame:EnableMouse(true)
		list = { frame = frame, rows = {}, shown = false, count = 0 }
		if ns.ClicksChanged then ns.ClicksChanged() end -- (faded, it takes no clicks)
		list.more = Text(frame, "GameFontDisableSmall")
		list.none = Text(frame, "GameFontDisableSmall")
		list.sep = Text(frame, "GameFontDisableSmall")
		list.sep:SetText(ns.L["Not tracked"])
	end
	list.none:SetText(ns.L[(ns.db and ns.db.questSearchAll == false) and "No tracked quest matches" or "No quest matches"])
	local frame = list.frame
	frame:SetFrameLevel(math.min(9000, tracker:GetFrameLevel() + 60))
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -6)
	local width, bottom, whole = header:GetWidth(), header:GetBottom(), tracker:GetHeight()
	if not (Number(width) and width > 0) then width = 248 end
	local shift, gameWide = GameBlock(header:GetLeft())
	if gameWide then width = gameWide end
	local room = Number(bottom) and bottom - 40 or 500
	-- (The tracked quests first, then the others under a "Not tracked" line.)
	local used, more, y, untracked, sepY = 0, 0, 0, 0, 0
	for pass = 1, 2 do
		for i = 1, #order do
			local questID = order[i]
			if matches[questID] and data[questID].watched == (pass == 1) then
				if more > 0 then
					more = more + 1
				else
					local lead = (pass == 2 and untracked == 0) and SEP or 0
					local row = Row(list, used + 1)
					local height = Fill(row, questID, width)
					if y + lead + height > room and used > 0 then
						row:Hide()
						more = 1
					else
						used = used + 1
						if pass == 2 then
							if untracked == 0 then sepY, y = y, y + lead end
							untracked = untracked + 1
						end
						row:ClearAllPoints()
						row:SetPoint("TOPLEFT", frame, "TOPLEFT", shift, -y)
						row:Show()
						y = y + height + ROW_GAP
					end
				end
			end
		end
	end
	for i = used + 1, #list.rows do list.rows[i]:Hide() end
	list.sep:ClearAllPoints()
	list.sep:SetPoint("TOPLEFT", frame, "TOPLEFT", INDENT + shift, -sepY)
	list.sep:SetShown(untracked > 0)
	list.none:ClearAllPoints()
	list.none:SetPoint("TOPLEFT", frame, "TOPLEFT", INDENT + shift, 0)
	list.none:SetShown(used == 0)
	list.more:ClearAllPoints()
	list.more:SetPoint("TOPLEFT", frame, "TOPLEFT", INDENT + shift, -y)
	list.more:SetShown(more > 0)
	if more > 0 then list.more:SetText("+" .. more) end
	frame:SetSize(width, math.max(y + 16, Number(whole) and whole - 40 or 0))
	-- (Down to the last row's end; the "+N" or "no match" line takes 16.)
	local last = used > 0 and y - ROW_GAP or 0
	if more > 0 then last = y + 16 elseif used == 0 then last = 16 end
	Backing(list, tracker, last)
	frame:Show()
	list.shown, list.count = true, used
	-- (The rows made again under the mouse: covered again, or not at all.)
	if cover and cover:IsShown() then
		if cover.row:IsShown() then Cover(cover.row) else Uncover() end
		if cover:IsShown() then cover.row.over = true Paint(cover.row) end
	end
end

-- The tracker up and open, to draw a list on (an addon's tracker in its place,
-- or a collapsed one: none, ns.QuestSearchSet still filters).
local function OpenTracker()
	local tracker = _G.ObjectiveTrackerFrame
	if type(tracker) ~= "table" or type(tracker.Header) ~= "table" or tracker.isCollapsed then return end
	if tracker.IsVisible and ns.Flag(tracker:IsVisible()) then return tracker end
end

-- The Other quests section (questOthers): a card of our own under the tracker,
-- with a header (a count, a + or - to fold it), then every quest in the log that
-- isn't watched, its name only, one line each (the game's tracker holds 25
-- watches). A click opens the quest, as a search row's does. A child of the
-- tracker: it moves and fades with it. Hidden while a search list is up, with
-- the tracker collapsed or out of room, or with nothing to list.
-- Performance: laid out when the log changes (once, half a second after a burst
-- of events), the tracker opens or closes, or a switch is clicked; never per
-- frame. Off: one table read.
local others = nil -- { frame, head, more, rows, collapsed, started, shown, count, total }
local othersAt = false
local HEAD, OTHER_GAP = 22, ROW_GAP
local FLOOR = 190 -- (above the screen's end: the action bars' art, about 120 px at a 0.64 scale)
local ShowOthers

local function HideOthers()
	if others and others.shown then
		Uncover()
		others.frame:Hide()
		others.shown = false
	end
end

-- Where the tracker's quests end: the lowest bottom of its shown modules with something in
-- them; nil when none can be read (then its own frame's bottom).
local function ContentBottom(tracker)
	local low
	local modules = tracker.modules
	for i = 1, type(modules) == "table" and #modules or 0 do
		local module = modules[i]
		if type(module) == "table" and module.IsShown and ns.Flag(module:IsShown()) then
			local bottom, height = module:GetBottom(), module:GetHeight()
			if Number(bottom) and Number(height) and height > 1 and (not low or bottom < low) then low = bottom end
		end
	end
	return low
end

local function MakeOthers(tracker)
	local frame = CreateFrame("Frame", nil, tracker)
	local head = CreateFrame("Button", nil, frame)
	head:SetHeight(HEAD - 4)
	head:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	head.icon = head:CreateTexture(nil, "ARTWORK")
	head.icon:SetSize(12, 12)
	head.icon:SetPoint("LEFT", head, "LEFT", 6, 0)
	head.text = Text(head, Font("ObjectiveTrackerHeaderFont", "GameFontNormal"))
	head.text:SetWordWrap(false)
	head.text:SetPoint("LEFT", head, "LEFT", 24, 0)
	head:SetScript("OnClick", function()
		others.collapsed = not others.collapsed
		ShowOthers()
	end)
	local more = Text(frame, "GameFontDisableSmall")
	-- (A tracker collapsed from its own header: the section goes with it.)
	local button = tracker.Header and tracker.Header.MinimizeButton
	if button and button.HookScript then button:HookScript("OnClick", function() ShowOthers() end) end
	others = { frame = frame, head = head, more = more, rows = {}, shown = false, count = 0, total = 0 }
	if ns.ClicksChanged then ns.ClicksChanged() end
	return others
end

ShowOthers = function()
	local db = ns.db
	local tracker = OpenTracker()
	if not (tracker and db and db.questOthers and ns.PageOn and ns.PageOn("handleQuests"))
		or (list and list.shown) then
		return HideOthers()
	end
	-- (Under the tracker; with no room there above the action bars' art, beside it on its
	-- left, from its top: run q8658, a tall tracker's section ran under the bar's gryphon.)
	-- (Under where its quests end, not under its frame: that is as tall as the Edit Mode size,
	-- run qa0b5, a tracker of 8 quests ended 330 units above its frame's bottom.)
	local bottom, top = tracker:GetBottom(), tracker:GetTop()
	local edge = ContentBottom(tracker)
	local from = edge or bottom
	local inside = edge ~= nil and Number(bottom) and edge > bottom + 20
	local below = not Number(from) or from - 16 - FLOOR >= HEAD + 40
	if not below and not (Number(top) and top - 40 - FLOOR >= HEAD + 40) then return HideOthers() end
	if dirty then Build() end
	local total = 0
	for i = 1, #order do
		local entry = data[order[i]]
		if entry and not entry.watched and not entry.hidden then total = total + 1 end
	end
	if total == 0 then return HideOthers() end
	local section = others or MakeOthers(tracker)
	local fold = db.questOthersCollapsed == true
	if section.started ~= fold then section.started, section.collapsed = fold, fold end
	local frame, head = section.frame, section.head
	frame:SetFrameLevel(math.min(9000, tracker:GetFrameLevel() + 10))
	frame:ClearAllPoints()
	if below and edge and Number(top) then
		frame:SetPoint("TOPLEFT", tracker, "TOPLEFT", 0, -(top - edge) - 16)
	elseif below then
		frame:SetPoint("TOPLEFT", tracker, "BOTTOMLEFT", 0, -16)
	else
		frame:SetPoint("TOPRIGHT", tracker, "TOPLEFT", -40, -40)
	end
	section.side, section.edge = below and "below" or "left", edge
	local width = tracker.Header and tracker.Header:GetWidth()
	if not (Number(width) and width > 0) then width = 248 end
	local shift, gameWide = GameBlock(tracker:GetLeft())
	if gameWide then width = gameWide end
	local room = below and (Number(from) and from - 16 - FLOOR - HEAD or 400) or (top - 40 - FLOOR - HEAD)
	local used, more, y = 0, 0, 0
	if not section.collapsed then
		for i = 1, #order do
			local questID = order[i]
			local entry = data[questID]
			if entry and not entry.watched and not entry.hidden then
				if more > 0 then
					more = more + 1
				else
					local row = Row(section, used + 1)
					local height = Fill(row, questID, width, true)
					if y + height > room and used > 0 then
						row:Hide()
						more = 1
					else
						used = used + 1
						row:ClearAllPoints()
						row:SetPoint("TOPLEFT", frame, "TOPLEFT", shift, -(HEAD + y))
						row:Show()
						y = y + height + OTHER_GAP
					end
				end
			end
		end
	end
	for i = used + 1, #section.rows do section.rows[i]:Hide() end
	head:SetWidth(width)
	head.text:SetWidth(width - 26)
	head.text:SetText(ns.L["Other quests"] .. " (" .. total .. ")")
	head.icon:SetTexture(section.collapsed and "Interface\\Buttons\\UI-PlusButton-Up"
		or "Interface\\Buttons\\UI-MinusButton-Up")
	section.more:ClearAllPoints()
	section.more:SetPoint("TOPLEFT", frame, "TOPLEFT", INDENT + shift, -(HEAD + y))
	section.more:SetShown(more > 0)
	if more > 0 then section.more:SetText("+" .. more) end
	local last = HEAD - 4
	if more > 0 then last = HEAD + y + 16 elseif used > 0 then last = HEAD + y - OTHER_GAP end
	frame:SetSize(width, last + 1)
	-- (Inside the tracker's own card, its background is already behind us: no second one.)
	if inside then
		if section.backing then section.backing:Hide() end
	else
		Backing(section, tracker, last, true)
	end
	frame:Show()
	section.shown, section.count, section.total = true, used, total
	-- (The rows made again under the mouse: covered again, or not at all.)
	if cover and cover:IsShown() and cover.row.questID and section.rows[1] then
		for i = 1, #section.rows do
			if section.rows[i] == cover.row then
				if cover.row:IsShown() then Cover(cover.row) else Uncover() end
				break
			end
		end
	end
end

-- (Tests: the Other quests section, once made.)
function ns.QuestOthers() return others end

-- Whether the search holds the tracker up: always with Keep open; else only
-- while you're in the box you type in.
local function In(box) return box and box.HasFocus and ns.Flag(box:HasFocus()) or false end
local function Held(own)
	if not (ns.db and ns.db.questSearchKeepOpen == false) then return true end
	if own then return In(bar.box) end
	return In(Box())
end

local function Apply()
	applyAt = nil
	local typed, own = Typed()
	local none = false
	if typed and Match(typed) then
		local tracker = OpenTracker()
		-- (True: the game's quests are faded and ours go in their place.)
		if ns.QuestSearchSet(matches, tracker ~= nil, Held(own)) then
			ShowList(tracker)
			none = own and list.count == 0 or false
		else
			HideList()
		end
	else
		HideList()
		-- (Else nothing to follow, and a keystroke with the switch off wakes nothing.
		-- Audit 2026-12-19.)
		if ns.questSearchOn then ns.QuestSearchSet(nil) end
	end
	-- (Our box holds the tracker while it's open: not once you've left it with
	-- Keep open off and text in it.)
	if bar and bar.box:IsShown() and ns.QuestSearchBoxHold then
		ns.QuestSearchBoxHold(not (own and not Held(true)))
	end
	if bar then
		if none then bar.box:SetTextColor(1, 0.4, 0.4) else bar.box:SetTextColor(1, 1, 1) end
	end
	-- (Out of the way while the search list is up, back when it ends.)
	if (ns.db and ns.db.questOthers) or others then ShowOthers() end
end

-- Our box emptied, hidden, and the tracker let go.
local function Close()
	if not (bar and bar.box:IsShown()) then return end
	bar.box:Hide() -- (hidden first: the focus it loses calls this again)
	bar.box:SetText("")
	bar.box:ClearFocus()
	bar.button:Show()
	-- (SetText on a hidden box runs no OnTextChanged: its X and hint put right here.)
	if _G.SearchBoxTemplate_OnTextChanged then pcall(_G.SearchBoxTemplate_OnTextChanged, bar.box) end
	if ns.QuestSearchBoxHold then ns.QuestSearchBoxHold(false) end
	Apply()
end

local function Open()
	-- (The box has its own magnifier: ours out of its way, one on screen.)
	GameTooltip:Hide()
	bar.button:Hide()
	bar.box:Show()
	if ns.QuestSearchBoxHold then ns.QuestSearchBoxHold(true) end
	bar.box:SetFocus()
	Apply()
end

local function Header()
	local tracker = _G.ObjectiveTrackerFrame
	local header = type(tracker) == "table" and tracker.Header
	if type(header) == "table" and header.MinimizeButton then return header end
end

local function Make(header)
	local button = CreateFrame("Button", nil, header)
	button:SetSize(16, 16)
	local filter = header.FilterButton
	button:SetPoint("RIGHT", (filter and filter:IsShown()) and filter or header.MinimizeButton, "LEFT", -4, 0)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	icon:SetAtlas("common-search-magnifyingglass")
	button:SetScript("OnClick", function()
		if bar.box:IsShown() then Close() else Open() end
	end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(ns.L["Search quests"])
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)

	local box = CreateFrame("EditBox", nil, header, "SearchBoxTemplate")
	box:Hide()
	box:SetAutoFocus(false)
	box:SetHeight(20)
	box:SetPoint("LEFT", header, "LEFT", 10, 0)
	box:SetPoint("RIGHT", button, "RIGHT", 0, 0)
	box:SetFrameLevel(header:GetFrameLevel() + 5)
	-- (Over the header's title.)
	local cover = box:CreateTexture(nil, "BACKGROUND", nil, -8)
	cover:SetColorTexture(0.05, 0.04, 0.02, 1)
	cover:SetPoint("TOPLEFT", -8, 1)
	cover:SetPoint("BOTTOMRIGHT", 3, -1)
	box:HookScript("OnTextChanged", Apply)
	box:SetScript("OnEscapePressed", Close)
	box:SetScript("OnEnterPressed", box.ClearFocus)
	box:HookScript("OnEditFocusLost", function(self)
		-- (Left empty: closed, or an empty box would hold the tracker up.)
		if self:GetText() == "" then Close() else Apply() end
	end)
	box:HookScript("OnEditFocusGained", Apply)
	if box.clearButton then box.clearButton:HookScript("OnClick", Close) end

	-- (Collapsing the tracker ends the search: its quests are gone with it.)
	header.MinimizeButton:HookScript("OnClick", function()
		Close()
		Apply()
	end)
	bar = { button = button, box = box, icon = icon }
	if ns.ClicksChanged then ns.ClicksChanged() end
end

-- The magnifier in the header title's color (the atlas is grey: greyed out
-- first, so the tint comes out as that color).
local function Tint(header)
	local title = header and header.Text
	if not (title and title.GetTextColor) then return end
	local r, g, b = title:GetTextColor()
	if not (Number(r) and Number(g) and Number(b)) then return end
	bar.icon:SetDesaturated(true)
	bar.icon:SetVertexColor(r, g, b)
end

-- The magnifier there or not, as the switches say.
local function ShowBar()
	if ns.db and ns.db.questSearchBox and ns.PageOn and ns.PageOn("handleQuests") then
		if not bar then
			local header = Header()
			if not header then return end
			Make(header)
		end
		bar.button:SetShown(not bar.box:IsShown())
		Tint(Header())
	elseif bar then
		Close()
		bar.button:Hide()
	end
end

-- A switch on the Quest tracker page was clicked: follow the boxes now, or let go.
function ns.QuestSearchRefresh()
	ShowBar()
	Apply() -- (and the Other quests section, as its switches say)
end

-- (Tests: the header's magnifier and box, once made.)
function ns.QuestSearchBar()
	return bar
end

-- (Tests: the list of matches, once made.)
function ns.QuestSearchList()
	return list
end

-- (Tests, Dev/QuestFocusTest.lua: the matching alone, for a text.)
function ns.QuestSearchMatches(typed)
	if Match(typed) then return matches end
end

local function Hook()
	local box = Box()
	if hooked or not (box and box.HookScript) then return end
	hooked = true
	box:HookScript("OnTextChanged", Apply)
	-- (Keep open off: left, the tracker is let go; back in, held again.)
	local function Left() if ns.questSearchOn then Apply() end end
	box:HookScript("OnEditFocusGained", Left)
	box:HookScript("OnEditFocusLost", Left)
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED",
	"SUPER_TRACKING_CHANGED", "PLAYER_REGEN_DISABLED" }) do
	pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event)
	-- (A secure button can't be moved or hidden once the fight has locked.)
	if event == "PLAYER_REGEN_DISABLED" then return Uncover() end
	if event == "PLAYER_LOGIN" then
		Hook()
		ShowBar()
		return
	end
	if event == "SUPER_TRACKING_CHANGED" then
		-- (The lit circle and the waypoint line move: the list made again.)
		dirty = true
		if list and list.shown then Apply() end
		return
	end
	ShowBar() -- (a profile or page switch since: two table reads when nothing changed)
	dirty = true
	-- (The box may not exist yet at login: tried again on these events until it is hooked.)
	if not hooked then Hook() end
	-- (While a search is up its quests' text may have moved on: look again, once,
	-- after the burst of log events settles.)
	if ns.questSearchOn and not applyAt then
		applyAt = true
		ns.TimedAfter("UI/QuestSearch.lua", 0.5, Apply)
	end
	-- (The Other quests section: once, after the burst.)
	if ns.db and ns.db.questOthers and not othersAt then
		othersAt = true
		ns.TimedAfter("UI/QuestSearch.lua", 0.5, function()
			othersAt = false
			ShowOthers()
		end)
	end
end)
