-- The mouse's three pages (Tools/show-one-page-plan.md): Mouseover (the Hover Groups), Tooltips and Cursor. As UI/ShowPages.lua's.
-- Mouseover: a line a group, the picture the whole screen: pointing at a frame there, or at a group's line, brings up what
-- comes with it (its groups' own rows, ns.HoverGroupRowKey, read as the game code reads them).
-- Cost: made as each page opens; what a line opens at its first opening. Pointing at another frame of the picture: one walk
-- over the groups' members (about 60) and an alpha a frame that changed, no garbage. Nothing runs while the pages are shut.
local _, ns = ...
local L, S = ns.L, ns.ShowRow
local Make, Kit, Scenes, Fields = ns.ShowPageTables, ns.ShowPageKit, ns.ShowScenes, ns.ShowFields
if not (Make and Scenes) then return end

local CTRL_X, INNER = Fields.CTRL_X, Fields.INNER
local function DB() return ns.GetDB() end
local function Bump() if ns.BumpSettings then ns.BumpSettings() end end

-- Keys: a line's two buttons for a binding, the same as the Keybinds page's. ------------------------------------------
-- how: { action, or get = fn(create) giving it, after = fn, keep = fn(action) giving what makes sure of it as it's redone }.
local function KeyButtons(P, parent, how)
	local buttons = {}
	for slot = 1, 2 do
		local button = P.kit.CreateKeybindButton(P.content, how.action or "", slot)
		button:SetSize(112, 22)
		button:SetParent(parent)
		button:SetFrameLevel(parent:GetFrameLevel() + 2)
		button.getAction, button.afterBind, button.keepAction = how.get, how.after, how.keep
		button.searchSkip = true
		buttons[slot] = button
	end
	return buttons
end
-- The page listens for a key only while it's open.
local function WatchKeys(P)
	local canvas, kit = P.canvas, P.kit
	canvas:HookScript("OnShow", kit.RefreshKeybinds)
	canvas:HookScript("OnHide", kit.StopListening)
	-- (The game says so more than once for one key set: one layout a frame.)
	local later
	canvas:RegisterEvent("UPDATE_BINDINGS")
	canvas:SetScript("OnEvent", function()
		if later or not canvas:IsVisible() then return end
		later = true
		C_Timer.After(0, function()
			later = nil
			if not canvas:IsVisible() then return end
			kit.RefreshKeybinds()
			P.Layout()
		end)
	end)
end
-- { kind = "keys", label, tip, action or get, after }
function Fields.keys(body, field, wanted)
	local line = body:Line(field.label, field.tip)
	line.keys = KeyButtons(body.P, line, field)
	line.keys[1]:SetPoint("TOPLEFT", CTRL_X, -5)
	line.keys[2]:SetPoint("LEFT", line.keys[1], "RIGHT", 8, 0)
	line.text.searchSkip = nil
	body:Add(line, wanted)
	return line
end

-- Tooltips ------------------------------------------------------------------------------------------------------
local PARTS = {
	Border = { L["Background and border"], L["The box around the tooltip."] },
	Health = { L["Health bar"], L["The health bar under the tooltips of players, NPCs and mobs."] },
	Guild = { L["Guild and title (<...>)"], L["A player's <Guild> line, or an NPC's <Innkeeper>-style title."] },
	LevelPlayer = { L["Level (friendly players)"], L["The level line of players you can't attack."] },
	Level = { L["Level (friendly NPCs)"], L["The level line of NPCs you can't attack."] },
	LevelEnemy = { L["Level (enemies)"], L["The level line of players and NPCs you can attack."] },
	Spec = { L["Spec and class"], L["A player's spec and class line (\"Fury Warrior\")."] },
	Location = { L["Location"], L["The zone under a party member's class when they're out of sight (\"Stormwind City\")."] },
	Type = { L["Creature type"], L["The kind of creature: Elemental, Beast, Humanoid and so on."] },
	Corpse = { L["Corpse"], L["The Corpse line on a dead player, NPC or mob."] },
	Faction = { L["Faction and PvP (yours)"], L["The Horde or Alliance and PvP lines of your own faction."] },
	FactionEnemy = { L["Faction and PvP (enemies)"], L["The Horde or Alliance and PvP lines of the other faction."] },
	Rep = { L["Reputation faction"], L["The faction an NPC belongs to, whose reputation you earn (\"Hara'ti\")."] },
	Threat = { L["Threat"], L["How much of the mob's threat you have (\"100% Threat\")."] },
	Quest = { L["Quest lines"], L["The names of your quests the unit is for, and their objectives (\"5/7 Thistle Boar slain\")."] },
	ObjQuest = { L["Quest lines on objects"], L["The same on things in the world you use or pick up for a quest (\"0/1 Palehill Runestone\")."] },
	Hint = { L["Right-click hints"], L["The right-click hint lines on frames and items."] },
}
ns.OnLanguage(function() for _, words in pairs(PARTS) do words[1], words[2] = L[words[1]], L[words[2]] end end)
local KEYS = { First = {}, Later = {} } -- (each part's two saved settings)
for _, part in ipairs(ns.TOOLTIP_PARTS) do
	for when, keys in pairs(KEYS) do keys[part] = "tooltipShow" .. part .. when end
end
local function After() return tonumber(DB().tooltipFullAfter) or 0 end
-- (Off: the seconds turning it on gives.)
local function OnSeconds()
	local start = tonumber(ns.DEFAULTS.tooltipFullAfter) or 0
	return start > 0 and start or 2
end
local function AfterWords() return L["After %d sec"]:format(After() > 0 and math.max(1, After()) or OnSeconds()) end
local function StillKey() return DB().tooltipStillMode == "show" and "tooltipShowStill" or "tooltipHideStill" end
local function StillOn() return DB().tooltipStillMode ~= "off" and (tonumber(DB()[StillKey()]) or 0) > 0 end
local function Never()
	local entries = {}
	for entry in (DB().tooltipNeverShow or ""):gmatch("[^,]+") do
		entry = entry:match("^%s*(.-)%s*$")
		if entry ~= "" then entries[#entries + 1] = entry end
	end
	return entries
end
local function SaveNever(entries)
	DB().tooltipNeverShow = table.concat(entries, ", ")
	Bump()
end


-- Its Parts, a view of the page's own (2026-12-29, Tools/tooltip-parts-mock.src.html): each part asked once, when it
-- shows. An answer is the two settings a part always had, First and Later; a part a player had only at first says so till
-- they pick (no row's color). Four rows hold several parts, one step in.
-- Cost: made the first time it's opened (or a search asks). Pointing at a row or a pick: the picture's ~26 lines looked at
-- once, no table made. Pointing at a tooltip in the picture: one timer, gone as the mouse leaves. Nothing while it's shut.
local ANSWERS = { now = { First = true, Later = true }, later = { First = false, Later = true }, never = { First = false, Later = false } }
local function AnswerOf(parts)
	local db, all = DB(), nil
	for _, part in ipairs(parts) do
		local later = db[KEYS.Later[part]]
		local answer = db[KEYS.First[part]] and (later and "now" or "only") or later and "later" or "never"
		if all and all ~= answer then return "mix" end
		all = answer
	end
	return all
end
local function SetAnswer(parts, answer)
	local db = DB()
	for _, part in ipairs(parts) do
		db[KEYS.First[part]], db[KEYS.Later[part]] = ANSWERS[answer].First, ANSWERS[answer].Later
	end
	Bump()
end
local function Has(list, part)
	for _, each in ipairs(list) do if each == part then return true end end
	return false
end
local PART_H = 30 -- (all ten rows and the title over them, with no scrolling: 31 was 7 too tall in game, run q2fca)
local function PartsView(P, page, event)
	local kit, content, canvas, INSET = P.kit, P.content, P.canvas, 14
	local bars, titles, head = {}, {}, nil
	for _, part in ipairs(ns.TOOLTIP_PARTS) do
		kit.RecordKey(content, KEYS.First[part])
		kit.RecordKey(content, KEYS.Later[part])
	end
	kit.RecordKey(content, "tooltipNoWaitQuest")
	kit.RecordKey(content, "tooltipFullAfter") -- (its slider is only made with the view: Reset page left it before that)

	-- The picture: what's right away; pointed at, a tooltip fills in after your seconds, as in the game.
	local caption = P.Text(P.pic.stage, "GameFontHighlightSmall", "", "BOTTOMRIGHT", -12)
	caption:SetPoint("BOTTOMRIGHT", -12, 9)
	local function Caption()
		local later = page.tryParts and page.tryAnswer ~= "now"
		for _, f in ipairs(P.pic.stage.frames) do later = later or f.revealed end
		caption:SetText(page.view and After() > 0 and (later and AfterWords() or L["Right away"]) or "")
	end
	local function Repaint()
		P.pic.Paint()
		Caption()
	end
	local function Try(parts, answer)
		if not page.view or page.tryParts == parts and page.tryAnswer == answer then return end
		page.tryParts, page.tryAnswer = parts, answer
		Repaint()
	end
	local timer
	local function Leave()
		if timer then timer:Cancel() end
		timer = nil
		local was = false
		for _, f in ipairs(P.pic.stage.frames) do was, f.revealed = was or f.revealed, nil end
		return was
	end
	for _, f in ipairs(P.pic.stage.frames) do
		f:HookScript("OnEnter", function()
			if not page.view then return end
			GameTooltip:Hide()
			Leave()
			if After() <= 0 then return end
			timer = C_Timer.NewTimer(f.kind == "tipenemy" and DB().tooltipNoWaitQuest and 0 or After(), function()
				timer, f.revealed = nil, true
				Repaint()
			end)
		end)
		f:HookScript("OnLeave", function() if Leave() and page.view then Repaint() end end)
	end

	local Build
	function page.Go(view)
		if view then Build() end
		Leave()
		page.view, page.tryParts, page.tryAnswer = view, nil, nil
		content.fitTail = view and 0 or nil -- (the ten rows end at the page's end: no scroll bar)
		if canvas.scroll then canvas.scroll:SetVerticalScroll(0) end
		P.Layout()
		kit.Refresh()
	end
	event.go = function() page.Go("parts") end
	local function Back() page.Go(page.view ~= "parts" and "parts" or nil) end
	ns.OnPageInnerBack(function() -- (mouse button 4: as the "<", UI/PageBack.lua)
		if not (page.view and canvas:IsVisible()) then return false end
		Back()
		return true
	end)
	canvas:HookScript("OnHide", function()
		Leave()
		page.view, page.tryParts, page.tryAnswer, content.fitTail = nil, nil, nil, nil
	end)
	for _, card in ipairs(P.cards) do card.when = function() return not page.view end end

	local function Head()
		local card = P.Card({ bare = true, when = function() return page.view ~= nil end })
		-- (A search's match in it, the seconds, opens the view.)
		card.frame.searchAlways = true
		card.frame.openSection = function() page.Go("parts") end
		head = CreateFrame("Frame", nil, card.host)
		card:Part(head)
		head.label = event.label
		head.edges = { top = head, bottom = head, left = head, right = head }
		local back = CreateFrame("Button", nil, head)
		back:SetPoint("LEFT")
		back:SetHeight(28)
		back.arrow = P.Text(back, "GameFontNormal", "<", "LEFT", 6)
		back.words = P.Text(back, "GameFontHighlightLarge", "", "LEFT", 24)
		back:SetScript("OnClick", Back)
		back:SetScript("OnEnter", function() back.words:SetTextColor(1, 0.82, 0) end)
		back:SetScript("OnLeave", function() back.words:SetTextColor(1, 1, 1) end)
		back.searchSkip = true
		local on = P.Switch(head, { get = function() return S.EventOn(event) end, set = function(value) S.SetEvent(event, value) end,
			label = event.label, tip = event.tip })
		on:ClearAllPoints()
		on:SetPoint("LEFT", back, "RIGHT", 10, 0)
		local slider = P.Slider(head, { key = "tooltipFullAfter", min = 1, max = 10, step = 1, fmt = Kit.Seconds, label = L["After hovering for"],
			tip = L["How long you hover before the rest of the tooltip shows."] })
		slider:SetWidth(130)
		slider:ClearAllPoints()
		slider:SetPoint("RIGHT", head, "RIGHT", -62, 0)
		local wait = P.Text(head, "GameFontHighlightSmall", L["After hovering for"], "RIGHT")
		wait:ClearAllPoints()
		wait:SetPoint("RIGHT", slider, "LEFT", -12, 0)
		wait:SetTextColor(0.74, 0.74, 0.76)
		head.back, head.power, head.secs, head.wait = back, on, slider, wait -- (not .switch, .slider: the list shows a line's own)
		head.fit = function()
			local top = page.view == "parts"
			back.words:SetText(top and event.label or titles[page.view] or "")
			back:SetWidth(back.words:GetStringWidth() + 28)
			on:SetShown(top)
			slider:SetShown(top and After() > 0)
			slider.title:SetShown(slider:IsShown()) -- (its value is no part of it)
			wait:SetShown(slider:IsShown())
			return 30
		end
	end
	-- A row: its name, and when. parts: what it answers for. view: where a click on it leads (several parts).
	local function Row(card, label, parts, view)
		local one = #parts == 1 and parts[1] or nil
		local line = card:Line(label, { room = 1000, go = view and function() page.Go(view) end or nil,
			picks = { key = one and KEYS.First[one], label = one and PARTS[one][1] or label, room = 280,
				choices = { { "now", L["Right away"] }, { "later", AfterWords }, { "never", L["Never"] } },
				get = function() return AnswerOf(parts) end, set = function(answer) SetAnswer(parts, answer) end } })
		line:SetHeight(PART_H)
		local bar = line.picks
		bar:ClearAllPoints()
		bar:SetPoint("RIGHT", line, "RIGHT", -INSET + 2, 0)
		bar.parts = parts
		-- (Every refresh of the page turns each control on: off with Parts all the same, run q2fca.)
		local Enable = bar.SetEnabled
		function bar:SetEnabled(on) Enable(self, on and After() > 0) end
		bar.word = P.Text(line, "GameFontHighlightSmall", one and L["Only at first"] or L["Mixed"], "RIGHT")
		bar.word:ClearAllPoints()
		bar.word:SetPoint("RIGHT", bar, "LEFT", -10, 0)
		bar.word:SetTextColor(0.74, 0.74, 0.76)
		-- (Its name up to the picks, and a wider "After 10 sec"; up to that word while it's there.)
		bar.room = line:GetWidth() - 12 - INSET - bar:GetWidth() - (view and 20 or 0) - 14
		P.Fit(line.text, bar.room)
		bar.name, bar.long = line.text, line.text:GetStringWidth()
		if view then
			line.chev:ClearAllPoints()
			line.chev:SetPoint("LEFT", line.text, "RIGHT", 8, 0)
		else
			line:EnableMouse(true)
			kit.Tooltip(line, PARTS[one][2])
			-- (Its other setting: found at the same row.)
			local spot = CreateFrame("Frame", nil, line)
			spot:SetSize(1, 1)
			spot:SetPoint("LEFT")
			spot.settingKey, spot.searchEdges, spot.noSettingId = KEYS.Later[one], line.edges, true
			P.controls[KEYS.Later[one]] = spot
		end
		line:HookScript("OnEnter", function() Try(parts) end)
		line:HookScript("OnLeave", function() Try(nil) end)
		for _, button in ipairs(bar.buttons) do
			button:HookScript("OnEnter", function() Try(parts, After() > 0 and button.value or nil) end)
			button:HookScript("OnLeave", function() Try(nil) end)
		end
		bars[#bars + 1] = bar
		return line
	end
	local function List(view)
		local card = P.Card({ when = function() return page.view == view end })
		-- (A search's match in it opens it.)
		card.frame.searchAlways = true
		card.frame.openSection = function() page.Go(view) end
		return card
	end
	function Build()
		if head then return end
		Head()
		local list = List("parts")
		local function Several(view, label, ...)
			local parts = {}
			titles[view] = label
			local card = List(view)
			for _, each in ipairs({ ... }) do
				parts[#parts + 1] = each[2]
				Row(card, each[1], { each[2] })
			end
			Row(list, label, parts, view)
			return card
		end
		Row(list, L["Background and border"], { "Border" })
		Row(list, L["Health bar"], { "Health" })
		Several("level", L["Level"], { L["Friendly players"], "LevelPlayer" }, { L["Friendly NPCs"], "Level" }, { L["Enemies"], "LevelEnemy" })
		Row(list, L["Guild and title"], { "Guild" })
		Several("type", L["Class and type"], { L["Spec and class"], "Spec" }, { L["Creature type"], "Type" }, { L["Corpse"], "Corpse" })
		Row(list, L["Location"], { "Location" })
		Several("faction", L["Faction"], { L["Faction and PvP (yours)"], "Faction" }, { L["Faction and PvP (enemies)"], "FactionEnemy" },
			{ L["Reputation faction"], "Rep" })
		local quests = Several("quests", L["Quests"], { L["Quest lines"], "Quest" }, { L["Quest lines on objects"], "ObjQuest" })
		local wait = quests:Line(L["No wait for quest objective mobs"], { switch = { key = "tooltipNoWaitQuest",
			tip = L["The tooltips of mobs your quests need skip the wait."] } })
		wait.switch:SetPoint("RIGHT", wait, "RIGHT", -INSET, 0)
		Row(list, L["Threat"], { "Threat" })
		Row(list, L["Right-click hints"], { "Hint" })
		page.bars, page.head, page.views = bars, head, { "level", "type", "faction", "quests" } -- (the tests')
	end
	P.makers[#P.makers + 1] = Build
	function page.paint()
		Caption()
		if not page.view then return end
		local on = After() > 0
		for _, bar in ipairs(bars) do
			bar:Refresh()
			bar:SetEnabled(on)
			bar.name:SetAlpha(on and 1 or 0.5)
			local answer = AnswerOf(bar.parts)
			bar.word:SetShown(on and (answer == "mix" or answer == "only"))
			local room = bar.room - (bar.word:IsShown() and bar.word:GetStringWidth() + 10 or 0)
			if bar.long > room or bar.cut then
				bar.cut = bar.long > room
				bar.name:SetWidth(math.min(bar.long + 1, room))
			end
		end
	end
end

Make["Tooltips"] = function()
	local parts = { id = "parts", quiet = true, label = L["Parts"], shows = { "tooltipFullAfter" },
		tip = L["Pick which parts of the tooltip show and when."],
		reads = function() return After() > 0 end,
		writes = function(_, on)
			DB().tooltipFullAfter = on and OnSeconds() or 0
		end,
		says = function()
			local n = 0
			for _, part in ipairs(ns.TOOLTIP_PARTS) do if DB()[KEYS.First[part]] then n = n + 1 end end
			return ("%d / %d"):format(n, #ns.TOOLTIP_PARTS) .. S.DOT .. Kit.Seconds(After())
		end,
	}
	local still = { id = "still", quiet = true, label = L["Mouse still"], shows = { "tooltipStillMode" },
		tip = L["Hides tooltips once the mouse is still, or shows them only once it's still."],
		reads = StillOn,
		writes = function(_, on)
			local db = DB()
			if not on then db.tooltipStillMode = "off" return end
			if db.tooltipStillMode == "off" then db.tooltipStillMode = "hide" end
			local key = StillKey()
			if (tonumber(db[key]) or 0) <= 0 then db[key] = ns.DEFAULTS[key] end
		end,
		says = function()
			return (DB().tooltipStillMode == "show" and L["Show"] or L["Hide"]) .. S.DOT .. Kit.Seconds(DB()[StillKey()] or 0)
		end,
		fields = {
			{ kind = "picks", key = "tooltipStillMode", label = L["Mouse still"], choices = { { "hide", L["Hide"], L["Hide when the mouse is still"] },
				{ "show", L["Show"], L["Hide until the mouse is still"] } } },
			{ kind = "slider", key = "tooltipHideStill", label = L["After"], min = 1, max = 30, step = 1, fmt = Kit.Seconds,
				records = { "tooltipShowStill" },
				get = function() return math.max(1, tonumber(DB()[StillKey()]) or 0) end,
				set = function(value) DB()[StillKey()] = value end },
		} }
	local filtered = { id = "filtered", quiet = true, plain = true, label = L["Filtered tooltips"],
		says = function()
			local n = #Never()
			return n > 0 and tostring(n) or L["None"]
		end,
		fields = { { kind = "list", key = "tooltipNeverShow", label = L["Never show"],
			items = function()
				local list = {}
				for i, entry in ipairs(Never()) do
					list[i] = { text = entry, remove = function()
						local entries = Never()
						table.remove(entries, i)
						SaveNever(entries)
					end }
				end
				return list
			end,
			typed = { tip = L["Type a tooltip's top line as the game shows it."], add = function(text)
				text = text:gsub(",", ""):match("^%s*(.-)%s*$")
				if text == "" then return end
				local entries = Never()
				for _, each in ipairs(entries) do if each:lower() == text:lower() then return end end
				entries[#entries + 1] = text
				SaveNever(entries)
			end } } } }
	local page
	page = {
		start = "world",
		rows = { { key = "tooltip:All", label = L["Tooltips"], tip = L["Every tooltip, in the world and on the UI."], alone = true,
			anyFight = true, words = { nocombat = true }, combat = { "combat", "nocombat", "enemy", "friendly" },
			setting = "tooltipAlways", settingId = "tooltipAlways",
			always = { get = function() return DB().tooltipAlways end, set = function(value) DB().tooltipAlways = value end },
			fields = { { kind = "menu", key = "tooltipCursorMode", label = L["Position"], choices = {
				{ value = "corner", text = L["Default position"] }, { value = "cursor", text = L["At the mouse cursor"] },
				{ value = "combat", text = L["At the mouse cursor in combat"] } },
				tip = L["Where tooltips show: their usual corner or by your mouse."] } } } },
		events = { parts, still, filtered },
		extra = function(P, card)
			PartsView(P, page, parts)
			card:Line(L["Fade in/out"], { slider = { key = "tooltipFadeTime", min = 0, max = 3, step = 0.1, fmt = Kit.Zero(L["Off"], Kit.Tenths),
				tip = L["How long tooltips take to fade in and out."] } })
			card:Line(L["Show or hide tooltips"], { at = true, button = function(row)
				local host = CreateFrame("Frame", nil, row)
				host:SetSize(232, 22)
				host:SetPoint("LEFT", 200, 0)
				host:SetFrameLevel(row:GetFrameLevel() + 1)
				host.Wanted = function() return true end
				local keys = KeyButtons(P, host, { action = "CINEMATIC_TOGGLETOOLTIPS" })
				keys[1]:SetPoint("LEFT")
				keys[2]:SetPoint("LEFT", keys[1], "RIGHT", 8, 0)
				return host
			end })
		end,
		click = function(id) if not page.view then page.P.OpenLine(id) end end,
		IsLit = function(f, hot, id)
			if page.view then return page.tryParts ~= nil and Has(page.tryParts, "Border") end
			return hot == f.id or id == f.id
		end,
		Up = function(id, f)
			if page.view then return true end
			local facts = page.P.facts
			facts[f.kind] = true
			local up = S.Up(page.P.rowOf[id], facts)
			facts[f.kind] = nil
			return up
		end,
		done = WatchKeys,
	}
	return page
end

-- A tooltip of each kind: a line's part, its words, its color ("bar": the health bar).
local BLUE, GREEN, RED, YELLOW, WHITE = { 0.56, 0.66, 1 }, { 0.31, 0.88, 0.31 }, { 1, 0.23, 0.16 }, { 1, 0.82, 0 }, { 1, 1, 1 }
local TIPS = {
	{ kind = "tipfriendly", w = 150, { nil, "Jaina", BLUE }, { "Guild", "<Kirin Tor>", WHITE }, { "LevelPlayer", "Level 60 Human", WHITE },
		{ "Spec", "Frost Mage", { 0.25, 0.78, 0.92 } }, { "Location", "Stormwind City", WHITE }, { "Faction", "Alliance", WHITE },
		{ "Hint", _G.UNIT_POPUP_RIGHT_CLICK or "<Right click for Frame Settings>", { 0.38, 0.88, 0.38 } }, { "Health", "bar" } },
	{ kind = "tipfriendly", w = 112, { nil, "Farley", GREEN }, { "Guild", "<Innkeeper>", WHITE }, { "Level", "Level 30", WHITE },
		{ "Type", "Humanoid", WHITE }, { "Rep", "Stormwind", WHITE }, { "Health", "bar" } },
	{ kind = "tipenemy", w = 150, { nil, "Gnoll Brute", RED }, { "LevelEnemy", "Level 12 Elite", WHITE }, { "Type", "Humanoid", WHITE },
		{ "Threat", "62% Threat", { 1, 0.54, 0.19 } }, { "Quest", "Riverpaw Gnoll Bounty", YELLOW }, { "Quest", " - Gnoll Armband: 5/8", WHITE },
		{ "Health", "bar" } },
	{ kind = "tipquest", w = 148, { nil, "Palehill Runestone", WHITE }, { "ObjQuest", "Runes of the Hills", YELLOW },
		{ "ObjQuest", " - Palehill Runestone: 0/1", WHITE } },
}
-- A thin gold line round a tooltip's line: the one its row is about.
local function Mark(spot)
	local mark = CreateFrame("Frame", nil, spot)
	mark:SetPoint("TOPLEFT", -2, 1)
	mark:SetPoint("BOTTOMRIGHT", 1, 0)
	ns.CardBox(mark, { 1, 0.82, 0, 0.08 }, { 1, 0.82, 0, 0.8 }, 3)
	return mark
end
Scenes["Tooltips"] = function(stage, D)
	local P = stage.P
	local page = P.page
	local x = 8
	for _, tip in ipairs(TIPS) do
		local f = stage:Frame("tooltip:All", x, 8, tip.w, 40)
		x = x + tip.w + 10
		f.kind = tip.kind
		local box = CreateFrame("Frame", nil, f.art)
		box:SetAllPoints()
		ns.CardBox(box, { 0.02, 0.02, 0.05, 0.9 }, { 0.8, 0.8, 0.84, 0.9 }, 5)
		local spots = {}
		f.spots = spots
		for i, each in ipairs(tip) do
			local spot = CreateFrame("Frame", nil, f.art)
			spot:SetSize(tip.w - 10, each[2] == "bar" and 7 or 12.5)
			if each[2] == "bar" then
				D.Fill(spot, 1, 1, tip.w - 12, 5, 0.14, 0.62, 0.18)
				D.Fill(spot, 1, 1, tip.w - 12, 2, 1, 1, 1, 0.2, "OVERLAY")
			else
				D.Words(spot, each[2], 1, 1, i == 1 and 10 or 9.5, each[3][1], each[3][2], each[3][3], tip.w - 11, "LEFT")
			end
			spot.part = each[1]
			spots[i] = spot
		end
		local pointer = D.File(f.art, "Cursor\\Point", tip.w - 12, 4, 20, 20, "OVERLAY", 3)
		f.Paint = function(facts)
			local db, parts, answer = DB(), page.tryParts, page.tryAnswer
			-- (Its Parts open: right away, till it's pointed at long enough or a row shows its parts. demoPhase: UI/InterfaceDemos.lua's.)
			local which = page.demoPhase or "Later"
			if page.view then which = (parts and answer ~= "now" or f.revealed) and "Later" or "First" end
			local all, y = After() <= 0, 5
			local function On(part, lit)
				if all or not part then return true end
				if lit and answer then return ANSWERS[answer][which] end
				return db[KEYS[which][part]] and true or false
			end
			for _, spot in ipairs(spots) do
				local lit = parts and spot.part and Has(parts, spot.part) or false
				spot:SetShown(On(spot.part, lit))
				if lit and not spot.mark then spot.mark = Mark(spot) end
				if spot.mark then spot.mark:SetShown(lit) end
				if spot:IsShown() then
					spot:ClearAllPoints()
					spot:SetPoint("TOPLEFT", 5, -y)
					y = y + spot:GetHeight()
				end
			end
			f:SetHeight(y + 5)
			box:SetShown(On("Border", parts and Has(parts, "Border")))
			local mode = db.tooltipCursorMode
			pointer:SetShown(mode == "cursor" or mode == "combat" and facts.combat and true or false)
			pointer:ClearAllPoints()
			pointer:SetPoint("TOPLEFT", f.art, "BOTTOMRIGHT", -12, 4)
		end
	end
end

-- Cursor --------------------------------------------------------------------------------------------------------
-- One card (2026-12-26, Tools/cursor-page-mock.src.html): how soon it's gone, the cameras it hides in, its icon; under
-- + More its key and the game's cursor over things. No warning screen: turning the page on is the yes
-- (ns.SayCursorHide), a tag by the switch says it's experimental and what to type if the cursor's ever stuck.
-- Cost: nothing while it's shut. Open: the picture's cursor moved or faded, one or two calls a frame, no garbage.
local POINT = "Interface\\Cursor\\Point"
-- The ones picked from at once; the rest of the game's in the icon browser behind "...".
local PICKS = { "unableitem", "attack", "buy", "cast", "crosshairs", "gatherherbs", "inspect", "interact", "lootall", "mail", "mine",
	"pickup", "speak" }
local PICK = 26
local ROW = "cursor:hide"
-- (Cameras you don't rest in: only by a rule.)
local BY_RULE = { death = true, quest = true, chatcam = true }

-- Its icon now: the game's own while nothing's picked in its place.
local function IconNow() return DB().cursorReplaceIcon and ns.cursorKit.Icon() or POINT end
local function IsPoint(path) return path:lower() == POINT:lower() end
-- (The game's own picked: only the switch off, the last pick kept.)
local function SetIcon(path)
	if IsPoint(path) then
		DB().cursorReplaceIcon = false
	else
		DB().cursorHideIcon, DB().cursorReplaceIcon = path, true
	end
	ns.ApplyCursorHide()
	Bump()
end

-- Where it hides: "always", "cams" (and which, by their keys: none is never) or "rule" (its words: anything more than
-- cameras one or another, ticks from before too).
local function Cameras(text)
	local cams = {}
	for word in (text:lower() .. " or "):gmatch("%s*(.-)%s+or%s+") do
		local cam = word:match("^cam_(%a+)$")
		if not cam or BY_RULE[cam] then return nil end
		cams[cam] = true
	end
	for _, cam in ipairs(ns.CAMERA_OFF_CAMS) do cams[cam[1]] = cams[cam[1]] and 1 or nil end
	for _, known in pairs(cams) do if known ~= 1 then return nil end end
	return cams
end
local function HidesIn(row)
	if DB().cursorHideAlways then return "always" end
	local kind, what = S.Read(row)
	if kind == "never" then return "cams", {} end
	local text = kind == "rule" and what or ns.RowTicksRule(row.key)
	local cams = Cameras(text)
	if cams then return "cams", cams end
	return "rule", text
end
-- (Said the way it starts when it's the same cameras, so it reads as unchanged.)
local function SetCameras(row, cams)
	local words = {}
	for _, cam in ipairs(ns.CAMERA_OFF_CAMS) do
		if cams[cam[1]] then words[#words + 1] = "cam_" .. cam[1] end
	end
	if #words == 0 then return S.SetNever(row) end
	local start, same = Cameras(ns.RULE_DEFAULTS[ROW]), true
	for _, cam in ipairs(ns.CAMERA_OFF_CAMS) do same = same and (start[cam[1]] ~= nil) == (cams[cam[1]] ~= nil) end
	local db = DB()
	db.cursorHideAlways = false
	db.frameRules = db.frameRules or {}
	db.frameRules[ROW] = same and ns.RULE_DEFAULTS[ROW] or table.concat(words, " or ")
	S.Changed(row)
end
local function SetAlways(row, on)
	if on then return S.SetAlways(row) end
	S.SetWhen(row)
	if S.Read(row) == "never" then SetCameras(row, Cameras(ns.RULE_DEFAULTS[ROW])) end
end
-- (Its own names for the rest of the menu's cameras; every page's, once the language is known.)
local function HidesInWords(row)
	local how, what = HidesIn(row)
	if how == "always" then return L["Always"] end
	if how == "rule" then return (ns.ColoredRule(what)) end
	local names = {}
	for _, cam in ipairs(ns.CAMERA_OFF_CAMS) do
		if what[cam[1]] then names[#names + 1] = cam[2] end
	end
	return #names > 0 and table.concat(names, ", ") or L["Never"]
end
ns.cursorPage = { HidesIn = HidesIn, SetCameras = SetCameras, SetAlways = SetAlways, SetIcon = SetIcon } -- (the tests')

-- What Hides in opens: Always, a chip a camera, Rule...; a rule of more than cameras in their place.
local function HidesInBody(row)
	return function(body)
		local P = body.P
		local function Rule() return HidesIn(row) == "rule" end
		local chips = { { text = L["Always"], on = function() return HidesIn(row) == "always" end, click = function(on) SetAlways(row, on) end } }
		for _, cam in ipairs(ns.CAMERA_OFF_CAMS) do
			local key = cam[1]
			if not BY_RULE[key] then
				chips[#chips + 1] = { text = cam[2], on = function()
					local how, cams = HidesIn(row)
					return how == "cams" and cams[key] ~= nil
				end, click = function(on)
					-- (From Always, where none is lit: the one clicked.)
					local how, cams = HidesIn(row)
					cams = how == "cams" and cams or {}
					cams[key] = on and 1 or nil
					SetCameras(row, cams)
				end }
			end
		end
		chips[#chips + 1] = { text = L["Rule..."], button = true, tip = L["Edit as a rule"], click = function() ns.EditShowRule(P, row, row.label) end }
		body.owner.cameras = body:Chips("", chips, { wanted = function() return not Rule() end, at = Fields.LABEL_X })
		body.owner.said = body:RuleLine(row, { label = L["Rule"], name = row.label, wanted = Rule, text = function() return select(2, HidesIn(row)) end,
			tip = L["Back to the cameras."], back = function() SetCameras(row, Cameras(ns.RULE_DEFAULTS[ROW])) end })
	end
end

-- What Icon opens: the game's own, the one picked if it isn't among these, these, then the way to the rest.
local function IconBody(body)
	local P, cursor = body.P, ns.cursorKit
	local line = body:Line("", nil)
	line.settingKey, line.searchLabel = "cursorHideIcon", L["Cursor"]
	P.controls.cursorHideIcon = line
	local buttons, paths, browser = {}, {}, nil
	line.buttons = buttons
	local function Button(i)
		local button = CreateFrame("Button", nil, line)
		button:SetSize(PICK, PICK)
		button:SetFrameLevel(line:GetFrameLevel() + 2)
		button.icon = button:CreateTexture(nil, "ARTWORK")
		button.icon:SetPoint("TOPLEFT", 3, -3)
		button.icon:SetPoint("BOTTOMRIGHT", -3, 3)
		button:SetScript("OnClick", function(self)
			if not P.On() then return end
			local function Pick(path)
				SetIcon(path)
				P.Touched()
				P.kit.Refresh()
			end
			if self.path then return Pick(self.path) end
			browser = browser or ns.IconBrowser(P.canvas, function(_, icon) Pick(icon) end, cursor.Source())
			browser:Open(self, "cursorHideIcon", IconNow())
		end)
		button.searchSkip = true
		buttons[i] = button
		return button
	end
	body:Add(line, nil, function()
		local now = IconNow()
		local there = IsPoint(now)
		for i = #paths, 1, -1 do paths[i] = nil end
		paths[1] = POINT
		for _, name in ipairs(PICKS) do
			local path = cursor.FOLDER .. name
			if cursor.Usable(path) then
				paths[#paths + 1] = path
				there = there or path:lower() == now:lower()
			end
		end
		if not there then table.insert(paths, 2, now) end
		local n, x, y = #paths, Fields.LABEL_X, 4
		for i = 1, n + 1 do
			local button = buttons[i] or Button(i)
			button.path = paths[i]
			local on = paths[i] ~= nil and paths[i]:lower() == now:lower()
			ns.CardBox(button, on and { 0.29, 0.24, 0.07 } or { 0.06, 0.06, 0.07 }, on and { 1, 0.82, 0, 1 } or { 0.27, 0.27, 0.29, 1 }, 6)
			if paths[i] then button.icon:SetTexture(paths[i]) end
			button.icon:SetShown(paths[i] ~= nil)
			if not button.words then button.words = P.Text(button, "GameFontNormalSmall", "...", "CENTER") end
			button.words:SetShown(paths[i] == nil)
			if x + PICK > INNER - 12 then x, y = Fields.LABEL_X, y + PICK + 4 end
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", x, -y)
			button:Show()
			x = x + PICK + 4
		end
		for i = n + 2, #buttons do buttons[i]:Hide() end
		return y + PICK + 6
	end)
end

-- "Experimental" by the page's switch (made as the page first shows: Options.lua's MakeHeaderSwitch).
local function Tag(P)
	local switch = P.content.pageSwitch
	if P.tag or not switch then return end
	local tag = CreateFrame("Frame", nil, switch)
	tag.words = P.Text(tag, "GameFontHighlightSmall", L["Experimental"], "CENTER")
	tag.words:SetTextColor(0.79, 0.73, 0.42)
	tag:SetSize(math.ceil(tag.words:GetStringWidth()) + 18, 20)
	tag:SetPoint("LEFT", switch, "RIGHT", 10, 0)
	ns.CardBox(tag, { 0.06, 0.06, 0.07 }, { 0.42, 0.35, 0.12, 1 }, 7)
	tag:EnableMouse(true)
	tag:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
		GameTooltip:SetText(L["Experimental"], 1, 0.82, 0)
		GameTooltip:AddLine(L["It can flicker, or leave a black square while you're in another window."], 1, 1, 1, true)
		GameTooltip:AddLine(L["Stuck? Type %s"]:format("|cffffd100/cine reset cursor|r"), 1, 1, 1, true)
		GameTooltip:Show()
	end)
	tag:SetScript("OnLeave", GameTooltip_Hide)
	P.tag = tag
end

Make["Cursor Hide"] = function()
	local cursor = ns.cursorKit
	local row = { key = ROW, label = L["Cursor Hide"], alone = true, anyFight = true, words = { nocombat = true },
		combat = { "combat", "nocombat", "enemy", "friendly" }, setting = "cursorHideAlways", settingId = "cursorHideAlways",
		always = { get = function() return DB().cursorHideAlways end, set = function(value) DB().cursorHideAlways = value end },
		apply = cursor.RowChanged }
	local page = { start = "camera", rows = { row }, faint = 1, bright = true, IsLit = function() return false end }
	function page.build(P)
		local kit = P.kit
		row.page, P.rowOf[ROW] = page, row
		S.Known(row)
		P.RecordRow(row)
		local card = P.Card()
		card:Line(L["Gone after"], { slider = { key = "cursorHideDelay", min = cursor.MIN, max = cursor.MAX, step = 0.5, fmt = Kit.Tenths,
			label = L["Gone after the mouse is still for"], tip = L["Gone after the mouse is still for"] } })
		local where = card:Line(L["Hides in"], { opens = true, wide = true, value = function() return HidesInWords(row) end })
		where.row, where.RowId = row, function() return ROW end
		where.settingKey = "cursorHideAlways"
		P.lineOf[ROW], P.controls["row:" .. ROW] = where, where
		P.OpenPart(where, HidesInBody(row))
		local icon = card:Line(L["Icon"], { opens = true, wide = true, value = function()
			local now = IconNow()
			return ("|T%s:18:18|t"):format(now) .. (IsPoint(now) and "  " .. L["The game's"] or "")
		end })
		icon.settingKey, P.lineOf.swap, P.controls.cursorReplaceIcon = "cursorReplaceIcon", icon, icon
		for _, key in ipairs({ "cursorReplaceIcon", "cursorHideIcon" }) do kit.RecordKey(P.content, key) end
		P.OpenPart(icon, IconBody)

		local more = P.More()
		local key = more:Line(L["Hide Cursor till moves"], {})
		kit.Tooltip(key, L["Hides the cursor right away until you move the mouse."])
		key.keys = KeyButtons(P, key, { action = "CINEMATIC_HIDECURSOR" })
		key.keys[2]:SetPoint("RIGHT", -14, 0)
		key.keys[1]:SetPoint("RIGHT", key.keys[2], "LEFT", -8, 0)
		P.Fit(key.text, INNER - 12 - 14 - 232 - 10)
		local over = more:Line(L["Game's cursor over things"], { switch = { key = "cursorReplaceGameCursors",
			tip = L["Mailboxes, NPCs and enemies keep the game's own cursor; it can flash as you move."] } })
		over.switch:ClearAllPoints()
		over.switch:SetPoint("RIGHT", -14, 0)
		local stuck = P.Card({ gap = 8, bare = true, when = function() return P.moreOpen end })
		local words = CreateFrame("Frame", nil, stuck.host)
		stuck:Part(words)
		words.fit = function() return 20 end
		words.text = P.Text(words, "GameFontHighlightSmall", L["Cursor stuck?"] .. " |cffc9ba6b/cine reset cursor|r", "LEFT", 0)
		words.text:SetTextColor(0.565, 0.565, 0.585)
		page.paint = function()
			Tag(P)
			over:SetAlpha(DB().cursorReplaceIcon and 1 or 0.45) -- (nothing of ours over the game's: nothing to step aside for)
		end
	end
	function page.done(P)
		WatchKeys(P)
		P.pic.bar:Hide() -- (one moment, a camera's: nothing to pick)
		P.canvas:HookScript("OnShow", function() Tag(P) C_Timer.After(0, function() Tag(P) end) end)
		Tag(P)
	end
	return page
end

-- The picture: it moves about, rests for your seconds, goes, and is back as it moves (UI/InterfaceDemos.lua's card plays
-- the same once).
local MOVING, GONE, FADE = 2.4, 2, 0.3
Scenes["Cursor Hide"] = function(stage, D)
	local art
	local f = stage:Frame(ROW, 290, 62, 32, 32, function(on) art = D.File(on, "Cursor\\Point", 0, 0, 32, 32) end)
	if not f then return end
	local P = stage.P
	if P.page.demo then
		f.Paint = function(_, up)
			art:SetTexture(IconNow())
			art:SetAlpha(up and 0.12 or 1)
		end
		return
	end
	f:EnableMouse(false) -- (it's never still: nothing to click)
	local pill = CreateFrame("Frame", nil, stage)
	pill:SetFrameLevel(stage:GetFrameLevel() + 20)
	pill:SetPoint("BOTTOM", 0, 10)
	ns.CardBox(pill, { 0.05, 0.05, 0.06, 0.9 }, { 0.27, 0.27, 0.29, 1 }, 8)
	pill.text = P.Text(pill, "GameFontHighlightSmall", "", "CENTER")
	local at, says, icon = 0, nil, nil
	local function Say(what, words)
		if says == what then return end
		says = what
		pill.text:SetText(words)
		pill:SetSize(math.ceil(pill.text:GetStringWidth()) + 24, 22)
	end
	local function Draw()
		local rest = math.max(ns.cursorKit.MIN, tonumber(DB().cursorHideDelay) or 3)
		local on = P.On()
		if at >= MOVING + rest + GONE then at = 0 end
		if at < MOVING then
			local turn = at / MOVING * math.pi * 2
			f:SetPoint("TOPLEFT", 400 - 95 * (1 - math.cos(turn)), -(60 + 34 * math.sin(turn)))
			art:SetAlpha(1)
			Say("moving", L["Moving"])
			return
		end
		local over = on and at - MOVING - rest or -1
		art:SetAlpha(math.max(0, math.min(1, 1 - over / FADE)))
		if over >= 0 then Say("gone", L["Hidden"]) else Say("still", L["Mouse still"]) end
	end
	f.Paint = function()
		local now = IconNow()
		if icon ~= now then
			icon = now
			art:SetTexture(now)
		end
		Draw()
	end
	local loop = CreateFrame("Frame", nil, stage) -- (runs only while the page shows)
	ns.SetOnUpdate(loop, function(_, elapsed)
		at = at + math.min(0.1, elapsed or 0)
		Draw()
	end)
	P.cursorStory = { art = art, pill = pill, Set = function(to) at = to Draw() end }
end

-- Mouseover -----------------------------------------------------------------------------------------------------
-- The frames a group can have: the rows (the supported addons' too), what you added, and at a search any other named
-- frame on the screen (picking one of those fades it too).
local byKey, catalog
local function Add(key, label, tag)
	if byKey[key] then return end
	local item = { key = key, label = label, tag = tag, find = label:lower() }
	catalog[#catalog + 1], byKey[key] = item, item
end
local function Catalog()
	if not catalog then
		byKey, catalog = {}, {}
		for _, item in ipairs(ns.HOVER_ROWS) do
			if ns.OptionAvailable(item) then Add(item.key, item.hoverLabel or item.label, item.key:find("^addon:") and L["addon"] or nil) end
		end
	end
	for name in pairs(DB().extraFrames or {}) do Add("extra:" .. name, name, L["custom"]) end
	return catalog
end
local function Scan()
	Catalog()
	local faded = {}
	for _, entry in ipairs(ns.managed) do
		if entry.name then faded[entry.name] = true end
	end
	for _, frame in ipairs({ UIParent:GetChildren() }) do
		local name = ns.Reachable(frame) and frame:GetName()
		if name and not (issecretvalue and issecretvalue(name)) and frame:IsShown() and not faded[name] and not name:find("^Cinematic") then Add("frame:" .. name, name, L["not faded yet"]) end
	end
end
-- A member's name; nil for a frame this client hasn't (it stays in the group, unlisted).
local function Name(key)
	return byKey[key] and byKey[key].label or key:match("^extra:(.+)$")
end
local function Groups() return ns.GetHoverGroups() end
-- (The first change makes the defaults the player's own copy.)
local function Writable()
	local db = DB()
	if not db.hoverGroups then db.hoverGroups = ns.CopyHoverGroups() end
	return db.hoverGroups
end
local function In(group, key)
	for _, member in ipairs(group.members or {}) do
		if member == key then return true end
	end
	return false
end
local function Others(key, index)
	local names = {}
	for i, group in ipairs(Groups()) do
		if i ~= index and In(group, key) then names[#names + 1] = group.name end
	end
	return table.concat(names, ", ")
end
-- Whether an action bar is in it: its hover reach works only on those.
local function HasBar(group)
	for _, entry in ipairs(ns.managed) do
		if (entry.group == "bars" or entry.group == "sidebars") and In(group, entry.row or ns.HoverRowFor(entry)) then return true end
	end
	return false
end

-- The unit frames' parts, for the group to bring or leave out (only what's left out is kept).
local UNITS = { player = { "Player", "UNIT_PARTS_PLAYER" }, petframe = { "Pet", "UNIT_PARTS_PET" }, target = { "Target", "UNIT_PARTS_TARGET" },
	tot = { "ToT", "UNIT_PARTS_TOT" }, focus = { "Focus", "UNIT_PARTS_TARGET" } }
local partsOf = {}
local function PartsOf(key)
	local info = UNITS[key]
	if not (info and ns.HasUnitFrameParts and ns.HasUnitFrameParts()) then return nil end
	if not partsOf[key] then
		local list = {}
		for _, part in ipairs(ns.UnitPartLabels()) do
			local only = ns.UNIT_PART_ONLY[part[1]]
			if ns[info[2]][part[1]] ~= nil and (not only or only[info[1]] == true) then list[#list + 1] = part end
		end
		partsOf[key] = list
	end
	return partsOf[key]
end
local function PartOff(group, key, part)
	local off = group.parts and group.parts[key]
	return off and off[part] or false
end
local function SetPartOff(group, key, part, value)
	local parts = group.parts or {}
	local off = parts[key] or {}
	off[part] = value or nil
	parts[key] = next(off) and off or nil
	group.parts = next(parts) and parts or nil
end

local FOUND = 8
Make["Mouseover groups"] = function()
	local page = { start = "world", rows = {}, anyFrame = true, faint = 0.42, done = WatchKeys }
	page.build = function(P)
		local kit, canvas, content = P.kit, P.canvas, P.content
		Catalog()
		kit.RecordKey(content, "hoverGroups")
		local card = P.Card()
		local slots, recorded = {}, {}
		local finding, text -- (the group whose search is open, and what's typed)
		local triggers = {}
		for _, trigger in ipairs(ns.HOVER_TRIGGERS) do
			if not trigger.gamepad or C_GamePad and not ns.isRetail then triggers[#triggers + 1] = trigger end
		end
		local picker
		local function Pick(owner, index)
			picker = picker or ns.IconBrowser(canvas, function(i, file)
				local group = Writable()[i]
				if group then group.icon = file end
				P.Touched()
			end)
			picker:Open(owner, index, ns.HoverGroupIcon(Groups()[index]))
		end
		local function Bound(group)
			local action = ns.HoverKeyAction(group)
			local key = action and GetBindingKey(action)
			return key and (GetBindingText and GetBindingText(key) or key) or nil
		end
		-- Adding a frame. One on the screen that isn't faded yet goes on the Advanced Frames list first, as /cine add does.
		local function AddMember(index, item)
			local key = item.key
			local name = key:match("^frame:(.+)$")
			if name then
				-- (One holding a row's frames can't be faded on its own: the row that fades them goes in, and the chat says so.)
				local row = ns.HeldMemberRow(name)
				if row and byKey[row] then
					ns.Print(L["%s holds frames that fade with the %s row: that row is in the group now."]:format(name, byKey[row].label))
					key = row
				else
					ns.AddUnderMouse(name)
					if not (DB().extraFrames or {})[name] then return end
					key = "extra:" .. name
					Add(key, name, L["custom"])
				end
			end
			local group = Writable()[index]
			if not In(group, key) then group.members[#group.members + 1] = key end
			Bump()
		end

		local function Body(line, index)
			local row = line.hoverRow
			local function Group() return Groups()[index] or Groups()[1] end
			local function Set(field, value)
				Writable()[index][field] = value
				Bump()
			end
			return function(body)
				-- Its frames: the x takes one out; one with parts opens them under it.
				local chips = {} -- (member -> its chip, kept)
				local function Chip(key)
					local how = chips[key]
					if how then return how end
					how = { on = function() return true end, picked = function() return P.pick == key and PartsOf(key) ~= nil end,
						text = function()
							local parts, left = PartsOf(key), 0
							if not parts then return Name(key) or key end
							for _, part in ipairs(parts) do if not PartOff(Group(), key, part[1]) then left = left + 1 end end
							return left == #parts and Name(key) .. " ..." or ("%s  %d / %d"):format(Name(key), left, #parts)
						end,
						click = PartsOf(key) and function() P.pick = P.pick ~= key and key or nil end or nil,
						remove = function()
							local group = Writable()[index]
							for i, member in ipairs(group.members) do
								if member == key then table.remove(group.members, i) break end
							end
							if group.parts then
								group.parts[key] = nil
								if not next(group.parts) then group.parts = nil end
							end
							if P.pick == key then P.pick = nil end
							Bump()
						end }
					chips[key] = how
					return how
				end
				local add = { text = "+ " .. L["Add"], button = true, on = function() return finding == index end, click = function()
					finding, text = finding ~= index and index or nil, nil
					if finding then Scan() end
				end }
				body:Chips(L["Frames"], function()
					local list = {}
					for _, key in ipairs(Group().members) do
						if Name(key) then
							local how, also = Chip(key), Others(key, index)
							how.tip = also ~= "" and L["also in %s"]:format(also) or nil
							list[#list + 1] = how
						end
					end
					list[#list + 1] = add
					return list
				end)
				local function Picked() return P.pick and In(Group(), P.pick) and PartsOf(P.pick) end
				local partChips = {}
				body:Chips(L["Parts"], function()
					local key, list = P.pick, {}
					for _, part in ipairs(Picked() or {}) do
						local id = key .. "/" .. part[1]
						partChips[id] = partChips[id] or { text = part[2], on = function() return not PartOff(Group(), key, part[1]) end,
							click = function(on)
								SetPartOff(Writable()[index], key, part[1], not on)
								Bump()
							end }
						list[#list + 1] = partChips[id]
					end
					return list
				end, { inset = 14, wanted = Picked, tip = L["Which parts of this frame come up with this group."] })

				-- A search for one to add.
				local function Finding() return finding == index end
				local search = body:Line("", nil)
				local box = Kit.Box(P, search, 230, L["Add a frame: type to search..."])
				box:SetPoint("TOPLEFT", CTRL_X, -4)
				box.searchSkip = true
				box:HookScript("OnTextChanged", function(self, typed)
					if not typed then return end
					text = self:GetText():lower()
					P.Layout()
				end)
				box:SetScript("OnEscapePressed", function(self)
					self:ClearFocus()
					finding = nil
					P.Layout()
				end)
				local found
				box:SetScript("OnEnterPressed", function(self)
					if text and text ~= "" and found and found[1] and found[1].click then
						found[1].click()
						self:SetText("")
						text = nil
						P.Touched()
					end
				end)
				local wasFinding
				body:Add(search, Finding, nil, function()
					if wasFinding ~= text and (text or "") == "" then box:SetText("") end
					wasFinding = text
				end)
				local results = body:Chips("", function()
					found = {}
					local group = Group()
					for _, item in ipairs(catalog) do
						if #found >= FOUND then break end
						if not In(group, item.key) and (not text or text == "" or item.find:find(text, 1, true)) then
							local also = Others(item.key, index)
							found[#found + 1] = { text = item.label, tip = also ~= "" and L["in %s"]:format(also) or item.tag,
								click = function() AddMember(index, item) end }
						end
					end
					if #found == 0 then found[1] = { text = L["No frames match"], dim = function() return "" end } end
					return found
				end, { wanted = Finding })
				line.search, line.results = box, results

				local events = {}
				for i, trigger in ipairs(triggers) do
					events[i] = { text = trigger.label, tip = trigger.tip, on = function() return (Group().triggers or {})[trigger.key] end,
						click = function(on)
							local group = Writable()[index]
							group.triggers = group.triggers or {}
							group.triggers[trigger.key] = on or nil
							Bump()
						end }
				end
				body:Chips(L["Also for"], events)
				body:Answer(row, { label = L["Works"], name = function() return Group().name end, noNever = true })
				body:Slide(L["Stays"], { label = L["Stays after mouseover"], min = -1, max = 60, step = 1,
					tip = L["How long this group stays after your mouse leaves it."],
					get = function() return Group().stay or -1 end, set = function(value) Set("stay", value >= 0 and value or nil) end,
					fmt = function(value)
						return value < 0 and L["Default (%s)"]:format(Kit.Seconds(DB().mouseoverHold or 0)) or Kit.Seconds(value)
					end })
				body:Slide(L["Hover reach"], { min = 0, max = 40, step = 1, fmt = L["%d px"],
					tip = L["How close the mouse must come to this group's buttons to bring it up."],
					get = function() return ns.HoverGroupReach(Group()) end, set = function(value) Set("reach", value) end },
					{ wanted = function() return HasBar(Group()) end })
				line.keys = Fields.keys(body, { label = L["Hide/show key"],
					tip = L["Press it to hide this group's frames, press it again to bring them back."],
					get = function(create)
						local group = Groups()[index]
						if group and group.keyId then return ns.HoverKeyAction(group) end
						if not (group and create) then return nil end
						group = Writable()[index]
						ns.NewHoverKeyId(group)
						return ns.HoverKeyAction(group)
					end, after = function() P.Layout() end, keep = function()
						-- (An earlier edit of the group undone and redone writes it as it was then: with no id.)
						local id = Group().keyId
						return function()
							local group = Groups()[index]
							if not group or group.keyId or not id then return end
							group = Writable()[index]
							group.keyId = id
							ns.NameHoverKeyBinding(group)
							Bump()
						end
					end }).keys

				-- Its icon, its name, and away with it.
				local last = body:Line(L["Name"], nil)
				local icon = CreateFrame("Button", nil, last)
				icon:SetSize(26, 26)
				icon:SetPoint("TOPLEFT", CTRL_X, -3)
				icon:SetFrameLevel(last:GetFrameLevel() + 2)
				ns.CardBox(icon, { 0.06, 0.06, 0.07 }, { 0.45, 0.38, 0.2, 1 }, 6)
				icon.art = icon:CreateTexture(nil, "ARTWORK")
				icon.art:SetPoint("TOPLEFT", 3, -3)
				icon.art:SetPoint("BOTTOMRIGHT", -3, 3)
				icon.art:SetTexCoord(0.07, 0.93, 0.07, 0.93)
				icon:RegisterForClicks("LeftButtonUp", "RightButtonUp")
				icon:SetScript("OnClick", function(self, button)
					if not P.On() then return end
					if button ~= "RightButton" then return Pick(self, index) end
					if ns.HoverGroupPreset(Group()) and Group().icon then -- (a default group's own back)
						Set("icon", nil)
						P.Touched()
					end
				end)
				kit.Tooltip(icon, L["Click to pick its icon."])
				icon.searchSkip = true
				local name = Kit.Box(P, last, 230)
				name:SetPoint("TOPLEFT", CTRL_X + 34, -4)
				name.searchSkip = true
				kit.Tooltip(name, L["The group's name: click to change it."])
				name:SetScript("OnEscapePressed", function(self)
					self:SetText(Group().name or "")
					self:ClearFocus()
				end)
				name:SetScript("OnEditFocusLost", function(self)
					local typed, group = self:GetText(), Groups()[index]
					if not group or typed == "" or typed == group.name then return self:SetText(group and group.name or "") end
					local preset = ns.HoverGroupPreset(group)
					group = Writable()[index]
					local was = ns.HoverGroupRowKey(group)
					-- (A default group stays one, with its icon, under a new name.)
					group.preset = preset and preset.preset or group.preset
					group.name = typed
					ns.NameHoverKeyBinding(group)
					ns.RenameHoverGroupRow(DB(), was, ns.HoverGroupRowKey(group)) -- (when it works goes with it)
					Bump()
					P.Touched()
				end)
				local delete = ns.PanelButton(last)
				delete:SetSize(90, 24)
				delete:SetText(L["Delete"])
				delete:SetPoint("TOPRIGHT", -14, -4)
				delete.searchSkip = true
				kit.Tooltip(delete, L["Its frames come up on their own again (or with their other groups)."])
				delete:SetScript("OnClick", function()
					if not P.On() then return end
					-- (A name half typed goes with it: let go of after, it'd name the group that takes its place.)
					name:SetText(Group().name or "")
					name:ClearFocus()
					ns.ForgetHoverKey(Group()) -- (its keys unbound, its rows back to theirs)
					table.remove(Writable(), index)
					card.open, finding, P.pick = nil, nil, nil
					Bump()
					P.Touched()
					kit.Refresh()
				end)
				line.name, line.icon, line.delete = name, icon, delete
				body:Add(last, nil, nil, function()
					icon.art:SetTexture(ns.HoverGroupIcon(Group()))
					if not name:HasFocus() then name:SetText(Group().name or "") end
				end)
				line.body = body
			end
		end

		-- A line a group, by its place in the list: groups come, go and change names.
		local function Slot(index)
			local line = card:Line("", { opens = true, dot = true, wide = true, opensOff = true, when = function() return Groups()[index] ~= nil end,
				switch = { label = L["Mouseover"], tip = L["Off: the mouse won't bring its frames up."],
					get = function() local group = Groups()[index] return group and not group.off end,
					set = function(on)
						if not Groups()[index] then return end
						Writable()[index].off = not on or nil
						Bump()
					end },
				value = function()
					local group = Groups()[index]
					if not group then return "" end
					local out, first, n = {}, nil, 0
					for _, key in ipairs(group.members) do
						local name = Name(key)
						if name then first, n = first or name, n + 1 end
					end
					out[1] = first and (n > 1 and ("%s +%d"):format(first, n - 1) or first) or L["No frames yet."]
					if slots[index] and S.Read(slots[index].hoverRow) ~= "always" then
						local says, kind = S.Says(slots[index].hoverRow)
						if kind ~= "never" then out[2] = says end
					end
					out[#out + 1] = Bound(group)
					return table.concat(out, S.DOT)
				end })
			line.switch.searchSkip, line.noSettingId = true, true
			line.dot:SetSize(20, 20)
			line.dot:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			line.text:SetPoint("LEFT", 42, 0)
			line.text.searchSkip = nil
			line.hoverRow = { key = "", label = "", page = page, alone = true, anyFight = true, words = { nocombat = true },
				combat = { "combat", "nocombat" } }
			line.faint = function() local group = Groups()[index] return group and group.off end
			line.id = "group:" .. index
			P.lineOf[line.id] = line
			line:HookScript("OnEnter", function() P.hot = line.id P.Lit() end)
			line:HookScript("OnLeave", function() if P.hot == line.id then P.hot = nil P.Lit() end end)
			slots[index] = line
			P.OpenPart(line, Body(line, index))
			return line
		end
		local function Sync()
			local groups = Groups()
			for index, group in ipairs(groups) do
				local line = slots[index] or Slot(index)
				local key, row = ns.HoverGroupRowKey(group), line.hoverRow
				row.key, row.label = key, group.name
				if not recorded[key] then
					recorded[key] = true
					P.RecordRow(row)
				end
				if line.label ~= group.name then
					line.label = group.name or ""
					line.text:SetText(line.label)
					line.text:SetWidth(0)
					P.Fit(line.text, 200)
					line.switch.searchLabel = line.label
				end
				line.dot:SetTexture(ns.HoverGroupIcon(group))
				line.dot:SetDesaturated(group.off and true or false)
			end
			if card.open and not card.open:IsShown() and not groups[tonumber(card.open.id:match("%d+"))] then card.open = nil end
		end
		local Layout = P.Layout
		P.Layout = function()
			if not DB() then return end
			Sync()
			return Layout()
		end

		local new = P.Card({ gap = 8, bare = true })
		local button = ns.PanelButton(new.host)
		local spot = CreateFrame("Frame", nil, new.host)
		new:Part(spot)
		spot.fit = function() return 24 end
		button:SetSize(130, 24)
		button:SetText("+ " .. L["New group"])
		button:SetPoint("TOPLEFT", spot, "TOPLEFT", -4, 0)
		button:SetScript("OnClick", function()
			if not P.On() then return end
			local groups = Writable()
			groups[#groups + 1] = { name = L["Group %d"]:format(#groups + 1), members = {}, triggers = {}, icon = ns.UnusedHoverGroupIcon() }
			Bump()
			Sync()
			P.Open(slots[#groups], true)
			finding, text = #groups, nil -- (its frames first)
			Scan()
			P.Layout()
			P.RevealLine(slots[#groups])
		end)
		page.newGroup = button

		-- Frames in no group come up on their own.
		local alone, grouped = {}, {}
		local function Alone()
			for key in pairs(grouped) do grouped[key] = nil end
			for i = #alone, 1, -1 do alone[i] = nil end
			for _, group in ipairs(Groups()) do
				for _, key in ipairs(group.members) do grouped[key] = true end
			end
			for _, item in ipairs(Catalog()) do
				if not grouped[item.key] and not item.key:find("^frame:") then alone[#alone + 1] = item end
			end
			return alone
		end
		local loose = P.Card({ gap = 10, when = function() return #Alone() > 0 end })
		local line = loose:Line(L["In no group"], { opens = true, wide = true, dot = true, value = function() return tostring(#alone) end })
		line.dot:Hide()
		P.OpenPart(line, function(body)
			local chips = {}
			body:Chips(L["Frames"], function()
				local list = {}
				for i, item in ipairs(alone) do
					chips[item.key] = chips[item.key] or { text = item.label, tip = item.tag, on = function() return false end }
					list[i] = chips[item.key]
				end
				return list
			end)
		end)

		local more = P.More()
		more:Line(L["Stays after mouseover"], { slider = { key = "mouseoverHold", min = 0, max = 30, step = 1, fmt = Kit.Seconds,
			label = L["Stays after mouseover (default)"], tip = L["How long a frame stays after your mouse leaves it."] } })

		P.Opened = function() finding, text = nil, nil end
		canvas:HookScript("OnHide", function() if picker then picker:Hide() end end)

		-- The picture: what comes up with the frame or the group under the mouse, else the open group's.
		local up, own = {}, {}
		function page.Read()
			for key in pairs(up) do up[key] = nil end
			for key in pairs(own) do own[key] = nil end
			local open = card.open
			local hot = P.hot
			local at = hot and hot:match("^group:(%d+)$") or not hot and open and open.id:match("%d+")
			if at or not hot then
				local group = at and Groups()[tonumber(at)]
				local works = group and not group.off and S.Up(slots[tonumber(at)].hoverRow, P.facts)
				for _, key in ipairs(group and group.members or {}) do own[key], up[key] = true, works or nil end
				return
			end
			local grouped2, blocked = false, true
			for i, group in ipairs(Groups()) do
				if In(group, hot) then
					grouped2 = true
					if not group.off then
						blocked = false
						if S.Up(slots[i].hoverRow, P.facts) then
							for _, key in ipairs(group.members) do up[key] = true end
						end
					end
				end
			end
			own[hot], up[hot] = true, not (grouped2 and blocked) or nil
		end
		page.up = up
		page.IsLit = function(f) return own[f.id] == true end
		page.Up = function(id) return up[id] end
		if P.pic then
			local Lit = P.pic.Lit
			P.pic.Lit = function()
				page.Read()
				for _, f in ipairs(P.pic.stage.frames) do f.up = up[f.id] == true end
				Lit()
			end
		end
		-- (A click on a frame opens its group, the first it's in.)
		page.click = function(id)
			for i, group in ipairs(Groups()) do
				if In(group, id) then return P.OpenLine("group:" .. i) end
			end
			P.Open(line, true)
		end
	end
	return page
end

-- The whole screen, small: every frame a group starts with, where it is.
local MICRO = { "SpellbookAbilities", "SpecTalents", "Questlog", "Achievements", "Groupfinder", "GameMenu" }
Scenes["Mouseover groups"] = function(stage, D)
	Catalog()
	local function At(key, x, y, w, h, draw)
		local item = byKey[key]
		if not item then return end
		local f = stage:Frame(key, x, y, w, h, draw)
		f:HookScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(item.label, 1, 1, 1)
			local names = Others(key)
			if names ~= "" then GameTooltip:AddLine(names, 1, 0.82, 0, true) end
			GameTooltip:Show()
		end)
	end
	local function Icons(key, x, y, n, from, size, cols)
		At(key, x, y, cols * (size + 2) - 2, math.ceil(n / cols) * (size + 2) - 2, function(on)
			for i = 0, n - 1 do D.Icon(on, i + from + 1, i % cols * (size + 2), math.floor(i / cols) * (size + 2), size) end
		end)
	end
	local function Unit(key, x, y, scale, kind, face, name, strip)
		local shape = ns.SHOW_UNIT_SHAPES[kind]
		At(key, x, y, shape.w * scale, shape.h * scale, function(on)
			local unit = D.Unit(on, { scale = scale, kind = kind, face = face, name = name, health = 0.9, strip = strip })
			unit.Parts({ Portrait = true, Art = true, NameBack = true, Health = true, Power = true, Name = true }, false)
		end)
	end
	local function Bar(key, x, y, w, h, share, r, g, b)
		At(key, x, y, w, h, function(on) D.Bar(on, 0, 0, w, h, share, r, g, b) end)
	end
	local function Cells(key, x, y, n, cols)
		At(key, x, y, cols * 21 - 1, math.ceil(n / cols) * 8 - 1, function(on)
			for i = 0, n - 1 do
				local r, g, b = D.ClassColor(i * 3 % 10 + 1)
				D.Fill(on, i % cols * 21, math.floor(i / cols) * 8, 20, 7, 0, 0, 0, 1, "BACKGROUND")
				D.Fill(on, i % cols * 21 + 1, math.floor(i / cols) * 8 + 1, 18, 5, r, g, b)
			end
		end)
	end
	Unit("player", 8, 4, 0.5, "player", "PLAYER", "Thrall")
	Unit("target", 112, 4, 0.5, "target", "TARGET", "Gnoll Brute", { 0.82, 0.09, 0.06 })
	Unit("focus", 214, 4, 0.4, "target", "FOCUS", "Jaina", { 0.13, 0.31, 0.78 })
	Unit("petframe", 8, 42, 0.46, "small", "PET", "Wolf")
	Icons("totemtimers", 68, 46, 3, 4, 9, 3)
	Unit("tot", 150, 40, 0.46, "small", "PLAYER", "Thrall")
	Unit("focustot", 240, 33, 0.4, "small", "PARTY", "Varian")
	At("party", 8, 68, 50, 72, function(on)
		for i = 0, 2 do
			D.Face(on, ({ "PARTY", "FOCUS", "PET" })[i + 1], 0, i * 24, 20)
			D.Fill(on, 22, i * 24 + 5, 27, 5, 0.18, 0.66, 0.21)
			D.Fill(on, 22, i * 24 + 11, 27, 3, 0.18, 0.38, 0.85)
		end
	end)
	At("raidmanager", 0, 84, 6, 34, function(on)
		D.Fill(on, 0, 0, 6, 34, 0.47, 0.47, 0.49, 1, "BACKGROUND", 0)
		D.Fill(on, 0, 1, 5, 32, 0.15, 0.15, 0.17, 1, "BACKGROUND", 1)
	end)
	At("chat", 70, 72, 140, 68, function(on)
		D.Fill(on, 0, 12, 140, 56, 0, 0, 0, 0.66, "BACKGROUND")
		D.Words(on, _G.GENERAL or "General", 6, 1, 9, 1, 0.82, 0)
		for i, each in ipairs({ { "Guild: evening all", 0.25, 1, 0.25 }, { "The road is safe.", 1, 1, 1 }, { "Jaina whispers: ready?", 1, 0.5, 1 } }) do
			D.Words(on, each[1], 5, 3 + i * 15, 9.5, each[2], each[3], each[4])
		end
	end)
	Cells("raidplayers", 318, 4, 20, 5)
	Cells("raidpets", 318, 40, 2, 2)
	Icons("buffs", 428, 4, 6, 3, 11, 6)
	At("minimap", 508, 2, 60, 60, function(on)
		D.Ground(on, 3, 3, 54)
		D.Atlas(on, "ui-hud-minimap-frame", 0, -1, 60, 62)
	end)
	At("belowminimap", 508, 66, 60, 14, function(on)
		D.Box(on, 0, 0, 60, 14, 0.8)
		D.Words(on, "2/5", 0, 2, 9, 1, 1, 1, 60)
	end)
	At("quests", 468, 84, 100, 30, function(on)
		D.Words(on, "Red Linen Goods", 0, 0, 10, 1, 0.82, 0)
		D.Words(on, "- Red Linen: 2/6", 6, 13, 9.5)
	end)
	Icons("right1", 590, 2, 12, 2, 9.4, 1)
	Icons("right2", 577, 2, 12, 5, 9.4, 1)
	Bar("prd", 256, 56, 96, 7, 0.86, 0.18, 0.66, 0.21)
	Bar("prdpower", 256, 65, 96, 5, 0.35, 0.77, 0.16, 0.11)
	Icons("cooldownsbuffs", 366, 56, 4, 8, 11, 4)
	Icons("cooldowns", 256, 73, 8, 0, 11, 8)
	Icons("cooldownsutility", 366, 70, 4, 6, 11, 4)
	At("cooldownsbars", 366, 84, 50, 10, function(on)
		for i = 0, 1 do D.Fill(on, 0, i * 6, 50 - i * 14, 4, 0.79, 0.54, 0.11) end
	end)
	Bar("castbar", 256, 87, 96, 6, 0.6, 0.85, 0.63, 0.13)
	At("gamepadbars", 222, 56, 28, 28, function(on)
		for i, at in ipairs({ { 9, 0 }, { 0, 9 }, { 18, 9 }, { 9, 18 } }) do D.Icon(on, i, at[1], at[2], 8) end
	end)
	Icons("pet", 238, 97, 8, 7, 8, 8)
	Icons("stance", 330, 97, 3, 3, 8, 3)
	Icons("totems", 366, 97, 3, 4, 8, 3)
	Icons("bottomright", 238, 108, 12, 6, 8.6, 12)
	Icons("bottomleft", 238, 119, 12, 3, 8.6, 12)
	Icons("mainbar", 238, 130, 12, 0, 8.6, 12)
	Icons("bar6", 372, 108, 6, 1, 8.6, 6)
	Icons("bar7", 372, 119, 6, 4, 8.6, 6)
	Icons("bar8", 372, 130, 6, 8, 8.6, 6)
	At("micro", 470, 118, 66, 12, function(on)
		for i, name in ipairs(MICRO) do
			if not D.Atlas(on, "UI-HUD-MicroMenu-" .. name .. "-Up", (i - 1) * 11, 0, 10, 12) then D.Box(on, (i - 1) * 11, 0, 10, 12) end
		end
	end)
	At("bags", 540, 119, 30, 9, function(on) for i = 0, 2 do D.Box(on, i * 10, 0, 8, 8) end end)
	Bar("xp", 440, 133, 64, 4, 0.6, 0.54, 0.25, 0.75)
	Bar("rep", 506, 133, 64, 4, 0.4, 0.18, 0.61, 0.27)
end
