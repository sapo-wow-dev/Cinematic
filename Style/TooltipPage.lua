-- Cinematic: Interface > Mouseover > Tooltip Style, one page (the mock the user OK'd 2026-12-25,
-- Tools/tooltips-one-page-mock.src.html), as Name Style's (Plates/NamePage.lua) and Personal Resource Style's
-- (Style/PersonalPage.lua). Three tooltips on top; under them the look, or the one part you opened, with Back. A part of
-- a tooltip clicked opens it.
-- What's drawn: Style/TooltipStyle.lua (its sample there too, ns.MakeTooltipSample). The pieces: Style/RowKit.lua.
-- Cost: every view made the first time it's opened and kept; drawn on a change or a hover, nothing a frame.
local _, ns = ...
ns.Module("style", function()
local K = ns.RowKit
if not (K and ns.MakeTooltipSample) then return end
local L, Studio, C = ns.L, ns.Studio, ns.Studio.C
local LOOK, Same = ns.LOOK_C, K.Same
local WIDTH, STAGE, HEAD, PART_H, TITLE_H, ROW_H = K.WIDTH, K.STAGE, K.HEAD, K.PART_H, K.TITLE_H, K.ROW_H
local PAGE = "Tooltip Style"
local RGB = { "R", "G", "B" }
local OWN_TIP = L["Changed. Click for the usual."]

local P = { PAGE = PAGE, view = "home", pages = {} }
ns.tooltipPage = P

-- Settings ------------------------------------------------------------------------------------------------
local function DB() return ns.GetDB and ns.GetDB() or ns.db or {} end
local function Value(key)
	local value = DB()[key]
	if value == nil then value = ns.DEFAULTS[key] end
	return value
end
P.Value = Value
-- A saved key as it is (nil too), so Undo puts back exactly what was there.
local raws = {}
local function Raw(key)
	local field = raws[key]
	if not field then
		field = { saved = key, noHover = true, get = function() return DB()[key] end, set = function(value) DB()[key] = value end }
		raws[key] = field
	end
	return field
end
local function Color(stem) return { Value(stem .. "R"), Value(stem .. "G"), Value(stem .. "B") } end
-- What a setting is with none of your own: the picked theme's, else as it starts.
local function Usual(key)
	local themed = ns.ThemeSetting and ns.ThemeSetting(key)
	if themed ~= nil then return themed end
	return Studio.ProfileDefault(key)
end
P.Usual = Usual
-- (A color's three with it: its first names it.)
local function Each(keys, fn)
	for _, key in ipairs(keys) do
		local stem = key:match("^(.*)R$")
		if stem and ns.DEFAULTS[stem .. "G"] ~= nil then
			for _, part in ipairs(RGB) do fn(stem .. part) end
		else
			fn(key)
		end
	end
end
-- (A color, a thickness or a direction kept from before but not in use isn't a change: only what shows counts.)
local USED = {
	tooltipBackR = function() return Value("tooltipBack") == "custom" end,
	tooltipBarR = function() return Value("tooltipBarColor") == "custom" end,
	tooltipEdgeSize = function() return Value("tooltipEdge") == "custom" end,
	tooltipEdgeR = function() return Value("tooltipEdge") == "custom" end,
	tooltipGradR = function() return Value("tooltipGradient") == "on" end,
	tooltipGradDir = function() return Value("tooltipGradient") ~= "off" end,
}
local function Changed(keys)
	local used, changed = {}, false
	for _, key in ipairs(keys) do if not USED[key] or USED[key]() then used[#used + 1] = key end end
	Each(used, function(key) changed = changed or not Same(Value(key), Usual(key)) end)
	return changed
end
local function Clear(keys)
	local list = {}
	Each(keys, function(key) list[#list + 1] = { key, Usual(key) } end)
	return list
end
local function Frame() return Studio.frames.tooltips end
-- One change: one Undo step, the tooltips and the page drawn again (the Studio frame's refresh).
local function Write(words, changes)
	if #changes == 0 then return end
	local list = {}
	for i, each in ipairs(changes) do list[i] = { Raw(each[1]), each[2] } end
	Studio.Apply(Frame(), L[PAGE] .. " · " .. words, list)
	P.Draw()
end
P.Write = Write

-- Rows ----------------------------------------------------------------------------------------------------
local function Words(options)
	return function()
		local list = {}
		for i, option in ipairs(options) do list[i] = { option[1], L[option[2]] } end
		return list
	end
end
local BORDERS = Words({ { "general", "Default" }, { "game", "The game's" }, { "none", "None" }, { "thin", "Thin" }, { "thick", "Thick" },
	{ "colored", "In its color" }, { "custom", "My own" } })
local OUTLINES = Words({ { -1, "Default" }, { 0, "None" }, { 1, "Thin" }, { 2, "Thick" } })
local SHADOWS = Words({ { "general", "Default" }, { "game", "The game's" }, { "on", "On" }, { "none", "None" } })
local function Renamed(list, tint)
	for _, option in ipairs(list) do
		if option.value == "general" then option.text = L["Default"] end
		option.tint = tint
	end
	return list
end
local function Textures() return Renamed(ns.StyleTextureChoices(nil, "tooltipBarTexture"), { 0.25, 0.72, 0.3 }) end
local fontRow
local function Fonts()
	fontRow = fontRow or Studio.R.Font("tooltipFont")
	return Renamed(fontRow.options())
end
local function NameIn(list, value)
	for _, option in ipairs(list) do
		local each = option.value
		if each == nil then each = option[1] end
		if each == value then return option.text or option[2] end
	end
	return tostring(value)
end
local function Percent(k, l, min, max, has)
	return { t = "slide", k = k, l = l, min = min / 100, max = max / 100, step = 0.05, scale = 100, unit = "%", has = has }
end
local function Seg(k, l, options, has) return { t = "seg", k = k, l = l, options = Words(options), has = has } end
local function Sel(k, l, options, has) return { t = "sel", k = k, l = l, options = options, has = has } end
local function Nav(to, l, has) return { t = "nav", to = to, l = l, has = has } end
-- A color: stem's three, and (word) the setting that says to use them, its other values as leads.
local function Col(stem, l, word, has, leads)
	local row = { t = "col", k = word or stem .. "R", keys = { word or stem .. "R", word and stem .. "R" }, l = l, has = has }
	if leads then
		row.lead = {}
		for i, lead in ipairs(leads) do row.lead[i] = lead[1] end
		local function Of(value) for _, lead in ipairs(leads) do if lead[1] == value then return lead end end end
		function row.leadColor(value) return Of(value)[3] end
		function row.leadTip(value) return L[Of(value)[2]] end
	end
	function row.now()
		local value = word and Value(word)
		if word and value ~= "custom" then return value end
		return Color(stem)
	end
	function row.writes(value)
		if type(value) ~= "table" then return { { word, value } } end
		local list = {}
		if word then list[1] = { word, "custom" } end
		for i, part in ipairs(RGB) do list[#list + 1] = { stem .. part, value[i] } end
		return list
	end
	return row
end
local function Mine() return Value("tooltipEdge") == "custom" end
local function BarOn() return Value("tooltipBar") ~= "none" end
local function Fades() return Value("tooltipGradient") ~= "off" end
local ROWS = {
	back = function()
		local color = Col("tooltipBack", "Color", "tooltipBack", nil,
			{ { "game", "Default", { 0.05, 0.05, 0.11 } }, { "dark", "Dark", { 0.03, 0.03, 0.04 } } })
		color.rim = true
		return { color, Percent("tooltipAlpha", "Opacity", 20, 100) }
	end,
	border = function()
		return { Sel("tooltipEdge", "Border", BORDERS),
			{ t = "slide", k = "tooltipEdgeSize", l = "Size", min = 1, max = 10, step = 1, unit = "px", has = Mine },
			Col("tooltipEdge", "Color", nil, Mine) }
	end,
	text = function()
		return { Percent("tooltipTextSize", "Size", 80, 140),
			Seg("tooltipNames", "Name color", { { "game", "Default" }, { "class", "Class" } }),
			Sel("tooltipFont", "Font", Fonts, function() return ns.TOOLTIP_FONT_PICK end), Nav("textMore", "More") }
	end,
	textMore = function() return { Sel("tooltipOutline", "Outline", OUTLINES), Sel("tooltipShadow", "Shadow", SHADOWS) } end,
	bar = function()
		return { Seg("tooltipBar", "Position", { { "under", "Below" }, { "top", "Above" }, { "none", "Hidden" } }),
			Sel("tooltipBarTexture", "Texture", Textures, BarOn),
			Col("tooltipBar", "Color", "tooltipBarColor", BarOn, { { "game", "Default", { 0, 0.82, 0 } } }),
			{ t = "slide", k = "tooltipBarHeight", l = "Height", min = 2, max = 12, step = 1, unit = "px", has = BarOn },
			Nav("barMore", "More", BarOn) }
	end,
	barMore = function()
		return { Seg("tooltipGradient", "Gradient", { { "off", "Off" }, { "shade", "Darker" }, { "on", "Your color" } }),
			Col("tooltipGrad", "Fades to", nil, function() return Value("tooltipGradient") == "on" end),
			Seg("tooltipGradDir", "Direction", { { "right", "Left to right" }, { "left", "Right to left" }, { "down", "Top to bottom" } }, Fades),
			Percent("tooltipBarGround", "Bar background", 0, 100) }
	end,
}
local LABEL = { back = "Background", border = "Border", text = "Text", bar = "Health bar" }
local PARTS = { "back", "border", "text", "bar" }
local UP = { textMore = "text", barMore = "bar" } -- (a More page: what it's of)
local VIEWS = { "back", "border", "text", "textMore", "bar", "barMore" }
P.PARTS, P.VIEWS = PARTS, VIEWS
-- What each one's gold dot stands for, and what a click on it clears.
local KEYS = { back = { "tooltipBack", "tooltipBackR", "tooltipAlpha" }, border = { "tooltipEdge", "tooltipEdgeSize", "tooltipEdgeR" },
	textMore = { "tooltipOutline", "tooltipShadow" }, barMore = { "tooltipGradient", "tooltipGradR", "tooltipGradDir", "tooltipBarGround" },
	text = { "tooltipTextSize", "tooltipNames", "tooltipFont", "tooltipOutline", "tooltipShadow" },
	bar = { "tooltipBar", "tooltipBarTexture", "tooltipBarColor", "tooltipBarR", "tooltipBarHeight", "tooltipGradient", "tooltipGradR",
		"tooltipGradDir", "tooltipBarGround" } }
P.KEYS = KEYS

local api = { ownTip = OWN_TIP }
function api.Now(row)
	if row.t == "nav" then return nil end
	if row.now then return row.now() end
	return Value(row.k)
end
function api.Default(row) return Usual(row.k) end
local function Writes(row, value) return row.writes and row.writes(value) or { { row.k, value } } end
function api.Pick(row, value, words)
	if not words then
		if type(value) == "number" then
			words = ("%g"):format(math.floor(value * (row.scale or 1) * 10 + 0.5) / 10) .. (row.unit and " " .. row.unit or "")
		else
			words = type(value) == "string" and (row.options and NameIn(row.options(), value) or row.leadTip and row.leadTip(value)) or ""
		end
	end
	P.peek = nil
	Write(L[row.l] .. " > " .. words, Writes(row, value))
end
-- (A slider dragged or a choice pointed at: the stage alone shows it.)
function api.Slid(row, value)
	P.peek = value ~= nil and { row = row, value = value } or nil
	P.DrawStage()
end
function api.Has(row) return not row.has or row.has() end
function api.Off() return false end
local function KeysOf(row) return row.t == "nav" and KEYS[row.to] or row.keys or { row.k } end
function api.Own(row) return Changed(KeysOf(row)) end
function api.Follow(row) Write(L[row.l] .. " > " .. L["Default"], Clear(KeysOf(row))) end
local RowBox = K.Rows(api)

-- The stage -------------------------------------------------------------------------------------------------
local function PartOf(view) return UP[view] or view end
local function DrawStage()
	local stage = P.stage
	if not (stage and stage:IsVisible()) then return end
	-- (A look only pointed at: there while the sample's drawn, the settings put back at once.)
	local was = {}
	for i, each in ipairs(P.peek and Writes(P.peek.row, P.peek.value) or {}) do
		was[i] = { each[1], DB()[each[1]] }
		DB()[each[1]] = each[2]
	end
	local scale
	local ok, err = pcall(function()
		local wide, high = P.sample:Dress(WIDTH - 28)
		-- (Too big for the stage, in big text: all three smaller, and how much.)
		scale = math.min(1, (WIDTH - 28) / math.max(1, wide), (STAGE - 8) / math.max(1, high))
		P.sample:Fit(scale)
	end)
	for i = #was, 1, -1 do DB()[was[i][1]] = was[i][2] end
	if not ok then error(err, 0) end
	P.small:SetShown(scale < 0.995)
	P.small:SetText(math.floor(scale * 100 + 0.5) .. " %")
	for _, spots in ipairs(P.spots) do
		local level = spots.tip.words:GetFrameLevel() + 10
		for i, spot in ipairs(spots) do spot:SetFrameLevel(level + (i > 2 and 2 or i - 1)) end
		if spots.bar then spots.bar:SetShown(spots.tip.bar:IsShown()) end
	end
	local last = Studio.CanUndo()
	P.undo:SetShown(last ~= nil and last:find(L[PAGE] .. " · ", 1, true) == 1)
end
P.DrawStage = DrawStage
-- A part pointed at on the stage: its line under it lit.
function P.Point(part)
	local home = P.view == "home" and P.pages.home
	for each, line in pairs(home and home.parts or {}) do
		line.name:SetTextColor(1, each == part and 0.82 or 1, each == part and 0 or 1)
	end
end
-- What's clicked on one tooltip: its border, inside that its background, each of its lines, its health bar.
local function Spots(tip)
	local spots = { tip = tip }
	local function Spot(part, over, inset)
		local spot = CreateFrame("Button", nil, tip)
		spot:SetPoint("TOPLEFT", over, "TOPLEFT", inset, -inset)
		spot:SetPoint("BOTTOMRIGHT", over, "BOTTOMRIGHT", -inset, inset)
		spot.part = part
		spot:SetScript("OnClick", function() if PartOf(P.view) ~= part then P.Open(part) end end)
		spot:SetScript("OnEnter", function() P.Point(part) end)
		spot:SetScript("OnLeave", function() P.Point(nil) end)
		spots[#spots + 1] = spot
		return spot
	end
	Spot("border", tip, 0)
	Spot("back", tip, 7)
	for _, text in ipairs(tip.lines) do Spot("text", text, 0) end
	if tip.bar then spots.bar = Spot("bar", tip.bar, 0) end
	return spots
end

-- Going round -----------------------------------------------------------------------------------------------
local KeysOn, KeysOff = function() end, function() end
function P.Go(view)
	C.CloseList()
	P.view, P.peek = view, nil
	if view == "home" then KeysOff() else KeysOn() end
	P.Draw()
end
P.Open = P.Go
function P.Home() P.Go("home") end
function P.Back() P.Go(UP[P.view] or "home") end

-- The pages under the stage ---------------------------------------------------------------------------------
local function NewPage(view)
	local page = CreateFrame("Frame", nil, P.under)
	page:SetAllPoints()
	page.searchSkip = view ~= "home" -- (the stands say them: MakeStands)
	P.pages[view] = page
	return page
end
local SUM = {
	back = function()
		local back, alpha = Value("tooltipBack"), math.floor((tonumber(Value("tooltipAlpha")) or 1) * 100 + 0.5)
		local words = back == "game" and L["Default"] or back == "dark" and L["Dark"] or nil
		if alpha < 100 then words = (words and words .. ", " or "") .. alpha .. " %" end
		return words, back == "custom" and { Color("tooltipBack") } or nil
	end,
	border = function() return NameIn(BORDERS(), Value("tooltipEdge")), Mine() and { Color("tooltipEdge") } or nil end,
	text = function()
		local size = math.floor((tonumber(Value("tooltipTextSize")) or 1) * 100 + 0.5)
		return (ns.TOOLTIP_FONT_PICK and NameIn(Fonts(), Value("tooltipFont")) or L["Default"]) .. (size ~= 100 and ", " .. size .. " %" or "")
	end,
	bar = function()
		if not BarOn() then return L["Hidden"] end
		return NameIn(Textures(), Value("tooltipBarTexture")) .. (Value("tooltipBar") == "top" and ", " .. L["Above"]:lower() or ""),
			Value("tooltipBarColor") == "custom" and { Color("tooltipBar") } or nil
	end,
}
local function MakeHome()
	local page = NewPage("home")
	page.panel = K.Box(page, 0, TITLE_H + (#PARTS + 1) * PART_H + 2)
	page.title = K.Title(page.panel, 0, L["Look"])
	local column = K.Column(page.panel, TITLE_H, (#PARTS + 1) * PART_H, 0, WIDTH)
	page.theme = K.Line(column, 1, PART_H, L["Theme"], function() ns.OpenOptions("Style Themes") end)
	page.parts = {}
	for i, part in ipairs(PARTS) do
		local line = K.Line(column, i + 1, PART_H, L[LABEL[part]], function() P.Open(part) end)
		line.own = K.Own(line, OWN_TIP, function() Write(L[LABEL[part]] .. " > " .. L["Default"], Clear(KEYS[part])) end)
		page.parts[part] = line
	end
	function page:Refresh()
		local theme = ns.ActiveStyleTheme and ns.ActiveStyleTheme()
		self.theme:SetSummary(theme and L[theme.name] or L["The game's"])
		for part, line in pairs(self.parts) do
			line:SetSummary(SUM[part]())
			line.own:SetShown(Changed(KEYS[part]))
		end
	end
	return page
end
-- (A choice pointed at shows on the stage: each segment and color dot, hooked as it's made.)
local function HookPeeks(box)
	for _, frame in ipairs(box.rows) do
		local row = frame.row
		for _, button in ipairs(frame.control.buttons or frame.control.dots or {}) do
			if not button.peeks then
				button.peeks = true
				button:HookScript("OnEnter", function(self)
					if self.value ~= nil then api.Slid(row, self.value) end
				end)
				button:HookScript("OnLeave", function() if P.peek then api.Slid(row, nil) end end)
			end
		end
	end
end
local function TitleOf(view) return UP[view] and L[LABEL[UP[view]]] .. ", " .. L["More"]:lower() or L[LABEL[view]] end
local function MakeRows(view)
	local page = NewPage(view)
	page.head = K.Head(page, P.Back)
	page.box = RowBox(page, HEAD, ROWS[view](), function(row) P.Open(row.to) end)
	function page:Refresh()
		self.head:Set(TitleOf(view))
		self.box:Refresh()
		HookPeeks(self.box)
	end
	return page
end
-- Everything again: the tooltips, and the page that's up. Off, the page is grey.
function P.Draw()
	if not (P.under and P.under:IsVisible()) then return end
	-- (No bar: nothing more to set of it. Another profile's.)
	if P.view == "barMore" and not BarOn() then P.view = "bar" end
	local view = P.view
	local page = P.pages[view] or (view == "home" and MakeHome or MakeRows)(view)
	for _, each in pairs(P.pages) do if each ~= page then each:Hide() end end
	page:Show()
	DrawStage()
	page:Refresh()
	local off = not ns.StyleOn("tooltipStyle", DB())
	P.note:SetShown(off)
	if off then P.undo:Hide() end
	for _, spots in ipairs(P.spots) do for _, spot in ipairs(spots) do spot:EnableMouse(not off) end end
	P.under:SetAlpha(off and 0.4 or 1)
	P.shield:SetShown(off)
end

-- For the search: every setting by its page's name, each opening its page and glowing on its row. One small frame
-- each, made once with the page.
local function Stand(view, row)
	local f = CreateFrame("Frame", nil, P.stands)
	f:SetAllPoints(P.stage)
	f.searchAlways = true
	f.searchLabel = L[LABEL[PartOf(view)]] .. " > " .. L[row.l]
	f.settingKey = row.k
	function f.openSection()
		if P.under:IsVisible() then P.Open(view) else P.next = view end
		local page = P.pages[view]
		for _, frame in ipairs(page and page.box and page.box.rows or {}) do
			if frame.row.k == row.k then f:SetAllPoints(frame) end
		end
	end
end
local function MakeStands()
	P.stands = CreateFrame("Frame", nil, P.root)
	P.stands:SetAllPoints(P.stage)
	P.stands:EnableMouse(false)
	for _, view in ipairs(VIEWS) do
		for _, row in ipairs(ROWS[view]()) do
			if row.t ~= "nav" and not (row.k == "tooltipFont" and not ns.TOOLTIP_FONT_PICK) then Stand(view, row) end
		end
	end
end
-- What Reset page puts back: every setting on the page.
local function Record(kit, content)
	for _, part in ipairs(PARTS) do Each(KEYS[part], function(key) kit.RecordKey(content, key) end) end
	kit.OnReset(content, function()
		ns.RefreshTooltipStyle()
		P.Draw()
	end)
end

-- The page itself -------------------------------------------------------------------------------------------
function ns.CreateTooltipStylePanel(kit)
	local canvas, content = kit.CreateScrollPage()
	canvas:Hide()
	P.canvas, P.content = canvas, content
	content.fitTail = 0
	local title = kit.Label(content, "GameFontNormalLarge", L[PAGE])
	local tabs = ns.PageTabs(content, ns.ShowInTabs("mouse"), ns.ShowInIndex("mouse", PAGE))
	title:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 8, -14)
	local intro = kit.PageIntro(content, title, L["How the game's tooltips look."])
	local switch = kit.PageSwitch(content, "tooltipStyle", L["Enable Page"],
		L["When on, tooltips look the way this page sets them. When off, they use the game's own look."], intro, function()
		ns.RefreshTooltipStyle()
		P.Draw()
	end)
	ns.MockPageHeader(content, PAGE, title, intro, switch)
	-- (Everything below is made the first time the page is needed: Options.lua's lazyPages.)
	local function MakeBody()
		local root = CreateFrame("Frame", nil, content)
		root:SetPoint("TOPLEFT", content.mockHead or tabs, "BOTTOMLEFT", 0, -15)
		root:SetSize(WIDTH, STAGE + K.GAP + HEAD + 5 * ROW_H + 4)
		P.root = root
		local stage = CreateFrame("Button", nil, root)
		stage:SetPoint("TOPLEFT")
		stage:SetSize(WIDTH, STAGE)
		stage.zoomSkip = true
		if stage.SetClipsChildren then stage:SetClipsChildren(true) end
		ns.LookDStage(stage)
		stage:SetScript("OnClick", function() if P.view ~= "home" then P.Home() end end)
		P.stage = stage
		P.sample = ns.MakeTooltipSample(stage)
		P.sample:SetPoint("CENTER")
		P.spots = {}
		for i, tip in ipairs(P.sample.tips) do P.spots[i] = Spots(tip) end
		-- (Over the tooltips: Undo, how much smaller they're drawn, and that the page is off.)
		local over = CreateFrame("Frame", nil, stage)
		over:SetAllPoints()
		over:SetFrameLevel(stage:GetFrameLevel() + 60)
		P.undo = CreateFrame("Button", nil, over)
		P.undo.words = K.Text(P.undo, "GameFontHighlightSmall", L["Undo"], "LEFT", 0, LOOK.SOFT)
		P.undo:SetSize(P.undo.words:GetStringWidth() + 8, 22)
		P.undo:SetPoint("TOPLEFT", 14, -4)
		P.undo:SetScript("OnEnter", function(self) self.words:SetTextColor(1, 0.82, 0) end)
		P.undo:SetScript("OnLeave", function(self) self.words:SetTextColor(LOOK.SOFT[1], LOOK.SOFT[2], LOOK.SOFT[3]) end)
		P.undo:SetScript("OnClick", function()
			Studio.Undo()
			P.Draw()
		end)
		local function Corner(words, point, x, color)
			local text = K.Text(over, "GameFontHighlightSmall", words, point, x, color)
			text:ClearAllPoints()
			text:SetPoint(point, x, -9)
			text.searchSkip = true
			text:Hide()
			return text
		end
		P.small = Corner("", "TOPRIGHT", -14, LOOK.SOFT)
		P.note = Corner(L["Off"], "TOPLEFT", 14, { 1, 0.55, 0.3 })
		local under = CreateFrame("Frame", nil, root)
		under:SetPoint("TOPLEFT", stage, "BOTTOMLEFT", 0, -K.GAP)
		under:SetPoint("BOTTOMRIGHT")
		P.under = under
		P.shield = CreateFrame("Button", nil, root)
		P.shield:SetAllPoints(under)
		P.shield:SetFrameLevel(under:GetFrameLevel() + 60)
		P.shield:Hide()
		-- Esc, heard only while a page is open under the stage, never in a fight.
		local keys = CreateFrame("Frame", nil, root)
		KeysOn, KeysOff = K.Keys(keys, function(key)
			if key ~= "ESCAPE" or P.view == "home" or C.ListShown() then return false end
			P.Back()
			return true
		end)
		keys:SetScript("OnEvent", function(_, event)
			if event == "PLAYER_REGEN_DISABLED" then KeysOff() elseif P.view ~= "home" then KeysOn() end
		end)
		root:SetScript("OnShow", function()
			keys:RegisterEvent("PLAYER_REGEN_DISABLED")
			keys:RegisterEvent("PLAYER_REGEN_ENABLED")
		end)
		root:SetScript("OnHide", function()
			keys:UnregisterAllEvents()
			KeysOff()
		end)
		if root:IsVisible() then root:GetScript("OnShow")(root) end
		Record(kit, content)
		MakeStands()
		-- (With the page's controls too: a profile switched while it's open. A plain table: Refresh only.)
		kit.AddControl({ owner = stage, debugName = PAGE .. " page", Refresh = function()
			if stage:IsVisible() then P.Draw() end
		end })
		canvas:SetScript("OnShow", kit.PageShown(function()
			P.view, P.next = P.next or "home", nil
			kit.Refresh()
			C_Timer.After(0, function() P.Go(P.view) end)
		end, content))
	end
	ns.LazyPageBody(canvas, PAGE, MakeBody)
	kit.RegisterSubpage(canvas, PAGE, L[PAGE])
end
end) -- (ns.Module "style")
