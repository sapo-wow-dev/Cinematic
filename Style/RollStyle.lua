-- Roll Vision's two settings tabs, drawn as the menu mock the user OK'd
-- (2026-12-21, Tools/style-lab/out/roll-menu-mock.html): Vision (which rolls
-- get a card) and Style (how the cards look). Each a large preview with Try it
-- and Move beside it, then rounded panels of rows, pill choices, on/off
-- switches and - / + steppers. The window itself: RollWindow.lua. (Loaded with
-- Style left out too, Modules.lua: Roll Vision's page has them.)

local _, ns = ...

-- The two pages' tabs (picked: 1 Vision, 2 Style): a small pill bar.
function ns.RollTabs(content, title, picked)
	local L = ns.L
	content.tabPills = 100 -- (StylePages.lua's ns.PageTabs: pills, this wide each, centered)
	ns.VisionTabs(content, title, "Roll Vision", "Roll Style", picked,
		L["Turning it on, and which rolls it shows."], L["How the roll window looks."])
end

ns.Module("visions", function() -- (a Vision's look: with Visions loaded, Style or not. Fix card Tools/audits/2026-12-06-vision-looks-without-style.md)
local L = ns.L

local WIDTH, ROW_H = 540, 36
local PANEL, TRACK, PICK = { 0.12, 0.105, 0.085, 0.96 }, { 0.18, 0.16, 0.125, 1 }, { 0.34, 0.28, 0.17, 1 }
local LINE, CLEAR = { 1, 1, 1, 0.07 }, { 0, 0, 0, 0 }
local SOFT, DIM, WHITE = { 0.8, 0.77, 0.7 }, { 0.6, 0.56, 0.48 }, { 1, 1, 1 }
local GOLD, GOLD_HOVER, DARK = { 1, 0.82, 0.33, 1 }, { 1, 0.89, 0.55, 1 }, { 0.14, 0.11, 0.03 }
local GREY, GREY_HOVER = { 0.27, 0.28, 0.24, 1 }, { 0.36, 0.37, 0.32, 1 }

-- A rounded fill (StyleThemes.lua's ns.RoundBox; flat with Style left out).
local function Box(frame, fill, edge, corner)
	if ns.RoundBox then return ns.RoundBox(frame, fill, edge or CLEAR, corner or 8) end
	local flat = frame.flatBox
	if not flat then
		flat = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
		flat:SetAllPoints()
		frame.flatBox = flat
	end
	flat:SetColorTexture(fill[1], fill[2], fill[3], fill[4] or 1)
end

local function Text(parent, font, words, color)
	local text = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
	text:SetText(words or "")
	if color then text:SetTextColor(color[1], color[2], color[3]) end
	return text
end

-- A rounded button with its words. kind: "gold" (the main one), else grey.
local function Pill(parent, words, width, height, kind)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(width, height or 26)
	local text = Text(button, "GameFontHighlight", nil)
	text:SetPoint("CENTER", 0, 0)
	button:SetFontString(text)
	button:SetText(words)
	local gold = kind == "gold"
	local function Paint(over)
		Box(button, gold and (over and GOLD_HOVER or GOLD) or (over and GREY_HOVER or GREY), nil, 12)
		local c = gold and DARK or WHITE
		text:SetTextColor(c[1], c[2], c[3])
		button:SetAlpha(button:IsEnabled() and 1 or 0.45)
	end
	-- (The button puts its font object's color back as the mouse comes and goes.)
	button:SetScript("OnEnter", function() Paint(true) end)
	button:SetScript("OnLeave", function() Paint(false) GameTooltip:Hide() end)
	button:SetScript("OnEnable", function() Paint(false) end)
	button:SetScript("OnDisable", function() Paint(false) end)
	button.Paint = Paint
	Paint(false)
	return button
end

local function Tip(frame, words)
	frame:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(words, 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Try it and Move beside a preview's cards (their words and whether they can
-- be pressed: the caller's). x: from the preview's left.
function ns.RollHeroButtons(preview, x)
	local try = Pill(preview, L["Try it"], 96, 30, "gold")
	try:SetPoint("BOTTOMLEFT", preview, "LEFT", x, 3)
	Tip(try, L["Plays sample rolls on your screen until you press it again."])
	try:SetScript("OnClick", function() ns.RollTry() end)
	local move = Pill(preview, L["Move"], 96, 30)
	move:SetPoint("TOPLEFT", try, "BOTTOMLEFT", 0, -8)
	Tip(move, L["Holds sample cards on your screen to drag into place, till you press Done."])
	move:SetScript("OnClick", function() ns.RollMove() end)
	try:SetFrameLevel(preview:GetFrameLevel() + 20)
	move:SetFrameLevel(preview:GetFrameLevel() + 20)
	try.zoomSkip, move.zoomSkip = true, true
	return try, move
end

-- The preview's rounded ground.
function ns.RollHeroBack(preview)
	Box(preview, { 0.14, 0.16, 0.115, 0.96 }, { 1, 1, 1, 0.06 }, 12)
end

-- A section's small heading over a panel.
local function Heading(content, words, under, gap)
	local text = Text(content, "GameFontHighlightSmall", words, DIM)
	text:SetPoint("TOPLEFT", under, "BOTTOMLEFT", 4, -(gap or 18))
	text:SetJustifyH("LEFT")
	text:SetHeight(14)
	local anchor = CreateFrame("Frame", nil, content)
	anchor:SetSize(1, 1)
	anchor:SetPoint("TOPLEFT", text, "BOTTOMLEFT", -4, -6)
	return anchor, text
end

-- A rounded panel of rows. :Row(height, test) adds one; :Layout() places those
-- whose test holds, a hairline between them, and sets the panel's height.
local function Group(content, under)
	local group = CreateFrame("Frame", nil, content)
	group:SetSize(WIDTH, 1)
	group:SetPoint("TOPLEFT", under, "BOTTOMLEFT", 0, 0)
	Box(group, PANEL, { 1, 1, 1, 0.05 }, 10)
	group.rows = {}
	function group:Row(height, test)
		local row = CreateFrame("Frame", nil, group)
		row:SetSize(WIDTH, height or ROW_H)
		row.tall, row.test = height or ROW_H, test
		row.line = row:CreateTexture(nil, "ARTWORK")
		row.line:SetColorTexture(LINE[1], LINE[2], LINE[3], LINE[4])
		row.line:SetHeight(1)
		row.line:SetPoint("TOPLEFT", 14, 0)
		row.line:SetPoint("TOPRIGHT", -14, 0)
		self.rows[#self.rows + 1] = row
		return row
	end
	function group:Layout()
		local db, y = ns.GetDB() or {}, 0
		for _, row in ipairs(self.rows) do
			local shown = not row.test or (row.test(db) and true or false)
			row:SetShown(shown)
			if shown then
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
				row.line:SetShown(y > 0)
				y = y + row.tall
			end
		end
		-- (away: the other group's panel, its place kept by no one.)
		self:SetHeight(y > 0 and y or 0.001)
		self:SetShown(y > 0 and not self.away)
		return y
	end
	return group
end

-- A row's name at its left (indent: a rule under a quality).
local function RowName(row, words, indent, color)
	local text = Text(row, "GameFontHighlight", words, color)
	text:SetPoint("LEFT", row, "TOPLEFT", 14 + (indent or 0), -ROW_H / 2)
	text:SetJustifyH("LEFT")
	return text
end

-- An on/off switch at a row's right end for a setting: the whole row clicks.
-- put(value): what a click writes (nil: the setting itself).
local function SwitchRow(kit, content, row, key, label, tip, put)
	local name = RowName(row, label, row.indent)
	local check = CreateFrame("CheckButton", nil, row)
	check:SetSize(36, 20)
	check:SetPoint("RIGHT", row, "TOPRIGHT", -14, -ROW_H / 2)
	check:SetHitRectInsets(-(WIDTH - 36 - 28), 0, -8, -8)
	local look = CreateFrame("Frame", nil, check)
	look:SetPoint("CENTER")
	ns.MakeSwitchLook(look, 36, 20)
	check.labelText = name
	check.searchLabel = label
	check.searchEdges = { top = check, bottom = check, left = name, right = check }
	check.settingKey = key
	local function Paint()
		ns.PaintSwitchLook(look, check:GetChecked() and true or false, not check:IsEnabled())
		name:SetAlpha(check:IsEnabled() and 1 or 0.45)
	end
	check:SetScript("OnClick", function(self)
		local value = self:GetChecked() and true or false
		if put then put(value) else ns.GetDB()[key] = value end
		Paint()
		kit.Refresh()
	end)
	check:HookScript("OnEnable", Paint)
	check:HookScript("OnDisable", Paint)
	check.Refresh = function(self)
		self:SetChecked(ns.GetDB()[key] and true or false)
		Paint()
	end
	if tip then Tip(check, tip) end
	kit.AddControl(check)
	kit.RecordKey(content, key)
	return check
end

-- Pill choices (ns.Segments' behavior, drawn rounded): key a setting or
-- { get, set }.
local function Choices(parent, key, list, width, onChange)
	local holder = ns.Segments(parent, key, list, width, onChange)
	holder:SetHeight(24)
	local ground = CreateFrame("Frame", nil, holder)
	ground:SetPoint("TOPLEFT", -3, 2)
	ground:SetPoint("BOTTOMRIGHT", 3, -2)
	ground:SetFrameLevel(holder:GetFrameLevel())
	ground:EnableMouse(false)
	Box(ground, TRACK, nil, 9)
	for _, button in ipairs(holder.buttons) do
		button:SetFrameLevel(holder:GetFrameLevel() + 2)
		button.back:Hide()
		button.line:SetAlpha(0)
		button.words:ClearAllPoints()
		button.words:SetPoint("LEFT", 3, 0)
		button.words:SetPoint("RIGHT", -3, 0)
		local plate = CreateFrame("Frame", nil, button)
		plate:SetAllPoints()
		plate:SetFrameLevel(holder:GetFrameLevel() + 1)
		plate:EnableMouse(false)
		button.plate = plate
	end
	local refresh = holder.Refresh
	holder.Refresh = function(self)
		refresh(self)
		for _, button in ipairs(self.buttons) do
			local on = button.line:IsShown()
			Box(button.plate, on and PICK or CLEAR, nil, 8)
			local c = on and WHITE or SOFT
			button.words:SetTextColor(c[1], c[2], c[3])
		end
	end
	return holder
end

-- Pill choices at a row's right end, the row's name at its left.
local function ChoiceRow(row, label, key, list, width, onChange, rightOf)
	local name = RowName(row, label, row.indent)
	local pills = Choices(row, key, list, width, onChange)
	pills:SetPoint("RIGHT", row, "TOPRIGHT", -17 - (rightOf or 0), -ROW_H / 2)
	pills.searchLabel = label
	return pills, name
end

-- "- 4 +" at a row's right end: the setting (shown times scale) in steps.
local function StepRow(kit, content, row, label, key, low, high, step, fmt, scale, tip, changed)
	local name = RowName(row, label, row.indent)
	local holder = CreateFrame("Frame", nil, row)
	holder:SetSize(104, 24)
	holder:SetPoint("RIGHT", row, "TOPRIGHT", -14, -ROW_H / 2)
	Box(holder, TRACK, nil, 9)
	scale = scale or 1
	local value = Text(holder, "GameFontHighlight")
	value:SetPoint("CENTER")
	local function Now() return math.floor((tonumber(ns.GetDB()[key]) or low / scale) * scale + 0.5) end
	local function Button(words, side, by)
		local button = CreateFrame("Button", nil, holder)
		button:SetSize(28, 24)
		button:SetPoint(side)
		local text = Text(button, "GameFontHighlightLarge", words, SOFT)
		text:SetPoint("CENTER", 0, 1)
		button.words = text
		local glow = button:CreateTexture(nil, "HIGHLIGHT")
		glow:SetAllPoints()
		glow:SetColorTexture(1, 1, 1, 0.08)
		button:SetScript("OnClick", function()
			local to = math.max(low, math.min(high, Now() + by))
			ns.GetDB()[key] = to / scale
			changed()
			kit.Refresh()
		end)
		return button
	end
	holder.minus = Button("-", "LEFT", -step)
	holder.plus = Button("+", "RIGHT", step)
	holder.value = value
	holder.settingKey, holder.searchLabel = key, label
	holder.Refresh = function()
		value:SetText(fmt:format(Now()))
	end
	function holder:SetEnabled(on)
		self.minus:SetEnabled(on)
		self.plus:SetEnabled(on)
		self:SetAlpha(on and 1 or 0.45)
		name:SetAlpha(on and 1 or 0.45)
	end
	if tip then
		Tip(holder.minus, tip)
		Tip(holder.plus, tip)
	end
	kit.AddControl(holder)
	kit.RecordKey(content, key)
	return holder
end

-- A round color chip for r, g, b settings (pickKey: set to "custom" by a pick).
local function Swatch(kit, content, row, keys, pickKey, tip, changed)
	local swatch = CreateFrame("Button", nil, row)
	swatch:SetSize(22, 22)
	swatch:SetPoint("RIGHT", row, "TOPRIGHT", -14, -ROW_H / 2)
	swatch.Refresh = function()
		local db = ns.GetDB()
		Box(swatch, { db[keys[1]] or 0, db[keys[2]] or 0, db[keys[3]] or 0, 1 }, { 1, 1, 1, 0.45 }, 9)
	end
	function swatch:SetEnabled(on)
		self:EnableMouse(on)
		self:SetAlpha(on and 1 or 0.4)
	end
	Tip(swatch, tip)
	swatch:SetScript("OnClick", function()
		local db = ns.GetDB()
		kit.OpenColorPicker(db[keys[1]] or 0, db[keys[2]] or 0, db[keys[3]] or 0, function(r, g, b)
			db[keys[1]], db[keys[2]], db[keys[3]] = r, g, b
			if pickKey then db[pickKey] = "custom" end
			changed()
			kit.Refresh()
		end)
	end)
	kit.AddControl(swatch)
	for _, key in ipairs(keys) do kit.RecordKey(content, key) end
	return swatch
end

-- A dropdown at a row's right end (list: a function giving { value, text }).
local function DropRow(kit, content, row, label, key, list, changed)
	local name = RowName(row, label, row.indent)
	local dropdown = kit.Dropdown(row, key, list, 220, changed)
	if not dropdown then return nil end
	dropdown:SetPoint("RIGHT", row, "TOPRIGHT", -14, -ROW_H / 2)
	dropdown.searchLabel = label
	kit.RecordKey(content, key)
	return dropdown, name
end

-- Every setting shown in a control is greyed with the page's switch; a test
-- of its own on top.
local function Grey(kit, control, test)
	if control then kit.GreyUnless(control, test) end
	return control
end

---------------------------------------------------------------------------
-- The Vision tab. anchor: the page's hidden Enable switch.
local GROUPS = {
	{ key = "Party", text = "Party/Dungeon", short = "Party", max = 5,
		tip = "The rules while you're in a party: in a dungeon, a delve or out in the world." },
	{ key = "Raid", text = "Raid", short = "Raid", max = 10, tip = "The rules while you're in a raid group." },
}
local QUALITIES = { { "Uncommon", 2 }, { "Rare", 3 }, { "Epic", 4 }, { "Legendary", 5 } }

function ns.BuildRollVisionBody(kit, content, anchor)
	local function RollsOn(db) return db.rollWindow end
	local function Rolls() ns.RefreshRollWindow() end
	local layouts = {} -- (the panels, laid out again as a setting changes)
	local tall
	local function Fit()
		local now = 0
		for _, group in ipairs(layouts) do
			local y = group:Layout()
			if not group.away then now = now + y end
		end
		-- (The page measured again only as its panels' height changes.)
		if now ~= tall then
			tall = now
			if kit.FitContentHeight then kit.FitContentHeight(content) end
		end
	end

	-- The preview (RollWindow.lua: made-up drops getting their cards, or not,
	-- as the window decides with these settings).
	local preview
	local top = anchor
	if ns.MakeRollVisionPreview and ns.MakeVisionPreview then
		preview = ns.MakeRollVisionPreview(content, function(key)
			local db = ns.GetDB()
			return db and db[key]
		end)
		preview:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 2, -10)
		top = preview
	end

	-- "Show a card for": the group picked, its own switch, and a panel of the
	-- four qualities.
	local head = CreateFrame("Frame", nil, content)
	head:SetSize(WIDTH, 30)
	head:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -16)
	local title = Text(head, "GameFontHighlightSmall", L["Show a card for"], DIM)
	title:SetPoint("BOTTOMLEFT", 4, 4)
	local picked = IsInRaid and IsInRaid() and 2 or 1 -- (the group you're in, to start)
	local grids, pickers, groupSwitches = {}, {}, {}
	local Pick

	local ground = CreateFrame("Frame", nil, head)
	ground:SetSize(2 * 72 + 7, 30)
	ground:SetPoint("BOTTOMRIGHT", 0, 0)
	Box(ground, TRACK, nil, 9)
	for g, group in ipairs(GROUPS) do
		local button = CreateFrame("Button", nil, ground)
		button:SetSize(72, 24)
		button:SetPoint("LEFT", 3 + (g - 1) * 73, 0)
		local words = Text(button, "GameFontHighlightSmall")
		words:SetPoint("CENTER")
		button:SetFontString(words)
		button:SetText(L[group.short])
		button.words = words
		button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		button:SetScript("OnClick", function(self, mouse)
			if mouse == "RightButton" and self.flipKey then
				ns.FlipSettingKey(self.flipKey)
			else
				Pick(g)
			end
		end)
		Tip(button, L[group.tip])
		-- (ns.TabContainer's: the group's own switch, "tabOn:Roll Vision:<n>".)
		button.SetFlip = function(self, key) self.flipKey = key end
		pickers[g] = button
	end

	local below = CreateFrame("Frame", nil, content)
	below:SetSize(1, 1)
	below:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -8)

	for g, groupInfo in ipairs(GROUPS) do
		local grid = Group(content, below)
		grids[g] = grid
		layouts[#layouts + 1] = grid
		grid.openSection = function() Pick(g) end -- (a search match on it: its group first)
		grid.lines = {}
		local function Open(r)
			grid.open = r
			for i, line in ipairs(grid.lines) do
				line.more:SetText(i == r and "-" or "...")
			end
			Fit()
		end
		for r, quality in ipairs(QUALITIES) do
			local name, index = quality[1], quality[2]
			local line = grid:Row(ROW_H + 8)
			grid.lines[r] = line
			local showKey = "rollShow" .. groupInfo.key .. name
			local function RowShown(db) return RollsOn(db) and (db[showKey] or "off") ~= "off" end
			local function RowAll(db) return RollsOn(db) and db[showKey] == "all" end
			local function RuleTip(words) return L[groupInfo.text] .. ", " .. L[name] .. ": " .. words end
			local function Search(words) return L[groupInfo.text] .. " " .. L[name] .. " " .. words end
			local label = Text(line, "GameFontHighlight", L[name])
			label:SetPoint("LEFT", 14, 0)
			local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[index]
			if color then label:SetTextColor(color.r, color.g, color.b) end

			local more = Pill(line, "...", 28, 24)
			more:SetPoint("RIGHT", -14, 0)
			Tip(more, L["More rules for this quality."])
			more:SetScript("OnClick", function() Open(grid.open ~= r and r or nil) end)
			line.more = more

			local show = Choices(line, showKey, {
				{ value = "off", text = L["Off"], tip = RuleTip(L["No panel; rolls show only in chat."]) },
				{ value = "winner", text = L["Winner"], tip = RuleTip(L["Shows a panel with the winner once the item's won."]) },
				{ value = "all", text = L["All rolls"], tip = RuleTip(L["Shows a panel as soon as the item drops, with everyone's picks and rolls as they come in, then " ..
					"the winner."]) },
			}, 72, Rolls)
			show:SetPoint("RIGHT", more, "LEFT", -12, 0)
			show.searchLabel = Search(L["Show"])
			kit.RecordKey(content, showKey)
			Grey(kit, show, RollsOn)

			local function IsOpen() return grid.open == r end
			local function Rule(column, words, test)
				local key = "roll" .. column .. groupInfo.key .. name
				local row = grid:Row(ROW_H, IsOpen)
				row.indent = 14
				row.openSection = function()
					Pick(g)
					Open(r)
				end
				local tick = SwitchRow(kit, content, row, key, words, RuleTip(words), function(value)
					ns.GetDB()[key] = value
					ns.RefreshRollWindow()
				end)
				tick.searchLabel = Search(words)
				Grey(kit, tick, test)
				if preview then preview:Watch(row, name .. ":" .. column, groupInfo.key) end
			end
			Rule("Usable", L["Only items I can use"], RowShown)
			Rule("Best", L["Hide Greed once someone needs"], RowAll)
			local maxKey = "rollMax" .. groupInfo.key .. name
			local row = grid:Row(ROW_H, IsOpen)
			row.indent = 14
			row.openSection = function()
				Pick(g)
				Open(r)
			end
			local players = StepRow(kit, content, row, L["Players listed"], maxKey, 1, groupInfo.max, 1, "%d", 1,
				RuleTip(L["Each item lists at most this many players' rolls; click its panel to see everyone."]), Rolls)
			players.searchLabel = Search(L["Players listed"])
			Grey(kit, players, RowAll)
			if preview then
				preview:Watch(row, name .. ":Max", groupInfo.key)
				preview:Watch(show, name .. ":Show", groupInfo.key)
				preview:Watch(line, name, groupInfo.key)
			end
		end
		-- The group's own switch (its folder tab's before the mock).
		local key = "tabOn:Roll Vision:" .. g
		ns.TabContainer(pickers[g], grid, key)
		local switch = CreateFrame("Button", nil, head)
		ns.MakeSwitchLook(switch, 36, 20)
		switch:SetPoint("RIGHT", ground, "LEFT", -10, 0)
		switch:SetScript("OnClick", function() ns.FlipSettingKey(key) end)
		Tip(switch, L["Turns everything on this tab on or off."])
		switch.key = key
		groupSwitches[g] = switch
	end

	-- The group's panel shown, and its pill and switch.
	local function PaintGroup()
		local db = ns.GetDB()
		for g in ipairs(GROUPS) do
			Box(pickers[g], g == picked and PICK or CLEAR, nil, 8)
			local c = g == picked and WHITE or SOFT
			pickers[g].words:SetTextColor(c[1], c[2], c[3])
			local switch = groupSwitches[g]
			switch:SetShown(g == picked)
			ns.PaintSwitchLook(switch, db[switch.key] ~= false, not db.rollWindow)
		end
	end

	-- "Cards": how many, yours, who passed.
	local cardsAnchor = CreateFrame("Frame", nil, content)
	cardsAnchor:SetSize(1, 1)
	local under = Heading(content, L["Cards"], cardsAnchor, 0)
	local cards = Group(content, under)
	layouts[#layouts + 1] = cards
	Pick = function(g)
		picked = g
		for i, grid in ipairs(grids) do
			grid.away = i ~= g
			grid:SetShown(i == g)
		end
		cardsAnchor:ClearAllPoints()
		cardsAnchor:SetPoint("TOPLEFT", grids[g], "BOTTOMLEFT", 0, -16)
		if preview then preview:SetMode(GROUPS[g].key) end -- (its scene the group's)
		kit.Refresh()
		PaintGroup()
		Fit()
	end

	local row = cards:Row()
	local at = StepRow(kit, content, row, L["Cards at once"], "rollMaxPanels", 1, 8, 1, "%d", 1,
		L["How many items the window shows at once; the oldest goes when a new one drops."], Rolls)
	Grey(kit, at, RollsOn)
	if preview then preview:Watch(row, "panels") end
	row = cards:Row()
	Grey(kit, SwitchRow(kit, content, row, "rollShowSelf", L["Always show my roll"],
		L["Your own roll always shows on an item's panel."], function(value)
			ns.GetDB().rollShowSelf = value
			ns.RefreshRollWindow()
		end), RollsOn)
	if preview then preview:Watch(row, "self") end
	row = cards:Row()
	Grey(kit, SwitchRow(kit, content, row, "rollAlwaysNeed", L["Always show items I need"],
		L["Items you roll Need on always show everyone's rolls."], function(value)
			ns.GetDB().rollAlwaysNeed = value
			ns.RefreshRollWindow()
		end), RollsOn)
	if preview then preview:Watch(row, "need") end
	-- (Two settings, rollFooterParty and rollFooterRaid, as one pick.)
	row = cards:Row()
	local footer = ChoiceRow(row, L["Show who passed"], {
		get = function()
			local db = ns.GetDB()
			if not db then return nil end
			local party, raid = db.rollFooterParty, db.rollFooterRaid
			return party and (raid and "both" or "party") or (raid and "raid" or "off")
		end,
		set = function(value)
			local db = ns.GetDB()
			db.rollFooterParty = value == "party" or value == "both"
			db.rollFooterRaid = value == "raid" or value == "both"
			ns.RefreshRollWindow()
		end,
	}, {
		{ value = "off", text = L["Off"] }, { value = "party", text = L["Party"] },
		{ value = "raid", text = L["Raid"] }, { value = "both", text = L["Both"] },
	}, 56)
	for _, key in ipairs({ "rollFooterParty", "rollFooterRaid" }) do kit.RecordKey(content, key) end
	Tip(row, L["Shows the extra lines under an item's players, like who passed, in a party, raid or both."])
	Grey(kit, footer, RollsOn)
	if preview then preview:Watch(row, "footer") end
	row = cards:Row()
	Grey(kit, SwitchRow(kit, content, row, "rollFade", L["Step aside for other loot addons"],
		L["Stays hidden while another addon handles loot rolls."], function(value)
			ns.GetDB().rollFade = value
			ns.RefreshRollWindow()
		end), RollsOn)

	-- (Where the window comes up (rollPlace) is picked on the screen, the
	-- preview's Move; this page's reset still puts it back.)
	kit.RecordKey(content, "rollPlace")
	if preview and preview.buttons[1] then
		preview.buttons[1].searchLabel = L["Popup location"]
		kit.AddControl(preview.buttons[1])
		preview.buttons[1].Refresh = function() end
	end

	-- (The switches and panels follow each change.)
	kit.AddControl({ debugName = "roll vision panels", owner = content, Refresh = function()
		PaintGroup()
		Fit()
	end })

	Pick(picked)
	if preview then
		-- (Main: the Party group, the test's start.)
		ns.RegisterVisionPreview("roll", { preview = preview, page = "Roll Vision", Main = function() Pick(1) end })
	end
end

---------------------------------------------------------------------------
-- The Style tab.
function ns.CreateRollStylePanel(kit)
	if not ns.hasRollWindow then -- (no loot history on this client: no window to style)
		return
	end
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Roll Vision"])
	ns.RollTabs(content, title, 2)
	local intro = kit.PageIntro(content, title,
		L["How the group loot roll window looks."])

	local preview -- (below: drawn again as each setting changes)
	local function Changed()
		if ns.RefreshRollStyle then ns.RefreshRollStyle() end
		if preview then preview:Refresh() end
	end

	local switch = kit.PageSwitch(content, "rollStyle", L["Enable Page"],
		L["When on, the window looks the way this page sets it. When off, it uses Roll Vision's usual look."], intro, Changed)
	-- (Everything below is made the first time the page is needed, not at
	-- login: Options.lua's lazyPages, Tools/lazy-pages-plan.md.)
	local function MakeBody()
	local function On(db) return ns.StyleOn("rollStyle", db) end
	-- (Classic has its own art: the plain card's rows are there only while it's Plain.)
	local function Plain() return not ns.RollClassic() end
	local groups = {}
	local function Fit()
		for _, group in ipairs(groups) do group:Layout() end
		if kit.FitContentHeight then kit.FitContentHeight(content) end
	end
	local function Picked()
		Changed()
		kit.Refresh()
	end

	-- The preview: a won drop and one being picked on, Try it and Move beside.
	preview = ns.MakeRollPreview(content, WIDTH, -62)
	preview:SetPoint("TOPLEFT", switch, "BOTTOMLEFT", 2, -10)
	ns.RollHeroBack(preview)
	kit.AddControl(preview)
	preview.pageSwitch = false
	-- (The same two as the Vision tab's. With the page off too: the look it goes
	-- back to. Off with Roll Vision itself.)
	local try, move = ns.RollHeroButtons(preview, WIDTH / 2 + 90)
	for button, how in pairs({ [try] = "try", [move] = "move" }) do
		local words = how == "try" and L["Try it"] or L["Move"]
		button.pageSwitch = false
		button.Refresh = function(self)
			self:SetEnabled(ns.GetDB().rollWindow and true or false)
			self:SetText(ns.RollHeld() == how and L["Stop"] or words)
		end
		kit.AddControl(button)
	end

	-- The Style page's own switch, at the tabs' right (its folder tab's before).
	local own = CreateFrame("Button", nil, content)
	ns.MakeSwitchLook(own, 36, 20)
	own:SetPoint("BOTTOMRIGHT", preview, "TOPRIGHT", -4, 16)
	own:SetScript("OnClick", function() ns.FlipSettingKey("rollStyle") end)
	Tip(own, L["When on, the window looks the way this page sets it. When off, it uses Roll Vision's usual look."])
	own.pageSwitch = false
	own.Refresh = function(self) ns.PaintSwitchLook(self, ns.GetDB().rollStyle ~= false) end
	kit.AddControl(own)

	local cardAnchor = Heading(content, L["Card"], preview)
	local last
	for i, kind in ipairs({ "classic", "plain" }) do
		local words = kind == "classic" and L["Classic"] or L["Plain"]
		local tile = ns.MakeRollStyleTile(content, kind, words)
		if i == 1 then
			tile:SetPoint("TOPLEFT", cardAnchor, "BOTTOMLEFT", 0, 0)
		else
			tile:SetPoint("LEFT", last, "RIGHT", 12, 0)
		end
		tile.searchLabel = words
		tile.searchChoice = true
		kit.Tooltip(tile, kind == "classic" and L["Looks like part of the game's loot roll window."]
			or L["A dark card you can change below."])
		tile:SetScript("OnClick", function(self)
			ns.GetDB().rollLook = self.kind
			Picked()
		end)
		tile.Refresh = function(self) self:Draw((ns.RollClassic() and "classic" or "plain") == self.kind) end
		kit.GreyUnless(tile, On)
		kit.AddControl(tile)
		last = tile
	end
	kit.RecordKey(content, "rollLook")
	local tiles = CreateFrame("Frame", nil, content)
	tiles:SetSize(WIDTH, 170)
	tiles:SetPoint("TOPLEFT", cardAnchor, "BOTTOMLEFT", 0, 0)

	local function Under(frame, words, gap)
		local anchor, text = Heading(content, words, frame, gap)
		local group = Group(content, anchor)
		group.heading = text
		groups[#groups + 1] = group
		return group
	end
	local function Pills(group, label, key, list, width, test)
		local row = group:Row(ROW_H, test)
		local choices = {}
		for i, each in ipairs(list) do choices[i] = { value = each[1], text = each[2], tip = each[3] } end
		local control = ChoiceRow(row, label, key, choices, width, Picked)
		Grey(kit, control, On)
		return control, row
	end
	local function Step(group, label, key, low, high, step, fmt, scale, tip, test)
		local row = group:Row(ROW_H, test)
		Grey(kit, StepRow(kit, content, row, label, key, low, high, step, fmt, scale, tip, Picked), On)
	end
	local function Color(group, label, keys, tip, test)
		local row = group:Row(ROW_H, test)
		row.indent = 14
		RowName(row, label, 14)
		Grey(kit, Swatch(kit, content, row, keys, nil, tip, Picked), On)
	end

	-- The plain card's own settings.
	local plain = Under(tiles, L["Plain card"], 18)
	Pills(plain, L["Cards on"], "rollPanel", {
		{ "rounded", L["The game's frame"], L["A dark panel in the rounded edge of the game's roll frames, " ..
			"in the item's quality color."] },
		{ "flat", L["Flat"], L["A dark panel with a thin line around it, in the item's quality color."] },
		{ "none", L["Nothing"], L["Just the text, over the world."] },
	}, 104, Plain)
	Step(plain, L["Opacity"], "rollAlpha", 20, 100, 5, "%d%%", 100, L["How see-through the cards are."],
		function(db) return Plain() and db.rollPanel ~= "none" end)
	local row = plain:Row(ROW_H, Plain)
	Grey(kit, (DropRow(kit, content, row, L["Bar texture"], "rollBarTexture", function()
		return ns.StyleTextureChoices(L["Flat"], "rollBarTexture")
	end, Picked)), On)
	row = plain:Row(ROW_H, Plain)
	Grey(kit, (ChoiceRow(row, L["Bar color"], "rollBarColor", {
		{ value = "quality", text = L["The item's quality"] }, { value = "gold", text = L["Gold"] },
		{ value = "custom", text = L["Custom"] },
	}, 96, Picked, 32)), On)
	Grey(kit, Swatch(kit, content, row, { "rollBarR", "rollBarG", "rollBarB" }, "rollBarColor",
		L["Pick the bar's color."], Picked), On)
	Step(plain, L["Dark ground"], "rollBarGround", 0, 100, 5, "%d%%", 100, L["How dark it is behind the bar."], Plain)
	Step(plain, L["Bar height"], "rollBarHeight", 2, 10, 1, "%d", 1, L["How tall the bar for the time left is."], Plain)

	-- (Under the plain card's panel: no height and no room while it's Classic.)
	local rows = Under(plain, L["Rows"])
	Pills(rows, L["Spacing"], "rollDensity", { { "roomy", L["Roomy"] }, { "compact", L["Compact"] } }, 74)
	Pills(rows, L["Picks shown as"], "rollPicks", {
		{ "icons", L["Icons"], L["The game's dice and coin before each name."] },
		{ "words", L["Words"], L["Need, Greed or Transmog after each name, in their colors."] },
	}, 74)
	local function Words(db) return db.rollPicks == "words" end
	Color(rows, L["Need"], { "rollNeedR", "rollNeedG", "rollNeedB" }, L["Pick Need's color."], Words)
	Color(rows, L["Greed"], { "rollGreedR", "rollGreedG", "rollGreedB" }, L["Pick Greed's color."], Words)
	Color(rows, L["Transmog"], { "rollTransmogR", "rollTransmogG", "rollTransmogB" }, L["Pick Transmog's color."], Words)
	row = rows:Row()
	Grey(kit, SwitchRow(kit, content, row, "rollNumbers", L["Roll numbers"],
		L["Shows each player's roll number once the game reveals the rolls."], function(value)
			ns.GetDB().rollNumbers = value
			Changed()
		end), On)
	Pills(rows, L["Winner's row"], "rollWinner", {
		{ "lit", L["Glow"], L["A glow along the row, a crown and the number in its color."] },
		{ "crown", L["Crown"], L["A crown and the number in its color."] },
		{ "plain", L["Top only"] },
	}, 74)
	row = rows:Row(ROW_H, function(db) return db.rollWinner ~= "plain" end)
	row.indent = 14
	Grey(kit, (ChoiceRow(row, L["Winner color"], "rollWinnerColor", {
		{ value = "gold", text = L["Gold"] }, { value = "custom", text = L["Custom"] },
	}, 74, Picked, 32)), On)
	Grey(kit, Swatch(kit, content, row, { "rollWinnerR", "rollWinnerG", "rollWinnerB" }, "rollWinnerColor",
		L["Pick the winner's color."], Picked), On)

	local text = Under(rows, L["Text"])
	row = text:Row()
	Grey(kit, (DropRow(kit, content, row, L["Font"], "rollFont", function()
		local list, choices = {}, ns.StyleFontChoices()
		local general = ns.GeneralStyleValue("rollFont")
		if general ~= nil then
			list[1] = { value = "general",
				text = ns.SharedStyleSource("rollFont") .. " (" .. ns.StyleFontName(general) .. ")" }
		end
		for _, choice in ipairs(choices) do list[#list + 1] = choice end
		return list
	end, Picked)), On)
	Step(text, L["Size"], "rollTextSize", 70, 140, 5, "%d%%", 100, L["How big the text is, next to its usual size."])
	-- (General's first, where the page follows it.)
	local function Shared(key, value, list)
		if ns.GeneralStyleValue(key) ~= nil then table.insert(list, 1, { value, ns.SharedStyleSource(key) }) end
		return list
	end
	Pills(text, L["Outline"], "rollOutline", Shared("rollOutline", -1,
		{ { 0, L["None"] }, { 1, L["Thin"] }, { 2, L["Thick"] } }), 98)
	Pills(text, L["Shadow"], "rollShadow", Shared("rollShadow", "general",
		{ { "game", L["The game's"] }, { "on", L["On"] }, { "none", L["None"] } }), 98)

	-- (The page's reset puts these back.)
	for _, key in ipairs({ "rollDensity", "rollPanel", "rollAlpha", "rollBarTexture", "rollBarColor", "rollBarGround",
		"rollBarHeight", "rollPicks", "rollNumbers", "rollWinner", "rollWinnerColor" }) do
		kit.RecordKey(content, key)
	end

	-- (The panels follow each change; a hidden one's heading with it.)
	local function Panels()
		Fit()
		for _, group in ipairs(groups) do group.heading:SetShown(group:IsShown()) end
		-- (Classic: Rows right under the tiles, the plain card's room left out.)
		rows.heading:ClearAllPoints()
		rows.heading:SetPoint("TOPLEFT", plain:IsShown() and plain or tiles, "BOTTOMLEFT", 4, -18)
	end
	kit.AddControl({ debugName = "roll style panels", owner = content, Refresh = Panels })
	Panels()

	canvas:SetScript("OnShow", kit.PageShown(kit.Refresh, content))
	end
	ns.LazyPageBody(canvas, "Roll Style", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Roll Style", L["Roll Vision"])
end
end) -- (ns.Module "visions")
