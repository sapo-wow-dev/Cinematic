-- Cinematic: Interface > Personal Resources > Style, one page (the mock the user OK'd 2026-12-25,
-- Tools/personal-resources-one-page-mock.src.html; Tools/personal-resources-one-page-plan.md), as Unit Frames' Style's
-- (Style/UnitPage.lua). The bars on top; under them the look they share and each one, or the one thing you opened,
-- with Back. A bar clicked opens it.
-- What's drawn: Style/PersonalStyle.lua (its sample there too, ns.MakePersonalSample) and Style/PersonalMana.lua.
-- The pieces: Style/RowKit.lua.
-- Cost: every view made the first time it's opened and kept; drawn on a change or a hover, nothing a frame.
local _, ns = ...
ns.Module("style", function()
local K = ns.RowKit
if not (K and ns.MakePersonalSample) then return end
local L, Studio, C = ns.L, ns.Studio, ns.Studio.C
local LOOK, Same = ns.LOOK_C, K.Same
local WIDTH, STAGE, HEAD, PART_H, TITLE_H = K.WIDTH, K.STAGE, K.HEAD, K.PART_H, K.TITLE_H
local PAGE, TITLE = "Personal Style", "Personal Resource Style"
local RGB = { "R", "G", "B" }
local OWN_TIP = L["Changed. Click for the usual."]

local P = { PAGE = PAGE, view = "home", pages = {} }
ns.personalPage = P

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
-- (A gradient's color or direction kept from before but not in use isn't a change: only what shows counts.)
local USED = {}
for _, stem in ipairs({ "prd", "prdPower", "prdMana" }) do
	USED[stem .. "GradR"] = function() return Value(stem .. "Gradient") == "on" end
	USED[stem .. "GradDir"] = function() return Value(stem .. "Gradient") ~= "off" end
end
local function Changed(keys)
	local used, changed = {}, false
	for _, key in ipairs(keys) do if not USED[key] or USED[key]() then used[#used + 1] = key end end
	Each(used, function(key) changed = changed or not Same(Value(key), Studio.ProfileDefault(key)) end)
	return changed
end
local function Clear(keys)
	local list = {}
	Each(keys, function(key) list[#list + 1] = { key, Studio.ProfileDefault(key) } end)
	return list
end
local function Frame() return Studio.frames.prd end
-- One change: one Undo step, the bars and the page drawn again (the Studio frame's refresh).
local function Write(words, changes)
	if #changes == 0 then return end
	local list = {}
	for i, each in ipairs(changes) do list[i] = { Raw(each[1]), each[2] } end
	-- (A druid who had this page on before their second mana bar was on it: it stays the game's till the first
	-- change here, Migrations.lua's personalFormV1.)
	if ns.PersonalFormMana() and Value("prdFormMana") == false then list[#list + 1] = { Raw("prdFormMana"), true } end
	Studio.Apply(Frame(), L[TITLE] .. ns.DOT .. words, list)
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
	{ "custom", "My own" } })
local WAYS = { { "right", "Left to right" }, { "left", "Right to left" }, { "down", "Top to bottom" } }
local UNITS = { { "pct", "Percent" }, { "px", "Pixels" } }
local function Textures()
	local list = ns.StyleTextureChoices(nil, "prdTexture")
	for _, option in ipairs(list) do
		if option.value == "general" then option.text = L["Default"] end
		option.tint = { 0.25, 0.72, 0.3 }
	end
	return list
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
-- A color: stem's three, and (word) the setting that says to use them, its other values as leads.
local function Col(stem, l, word, lead, leadColor, has)
	local row = { t = "col", k = word or stem .. "R", keys = { stem .. "R", word }, l = l, lead = lead, leadColor = leadColor, has = has }
	function row.now()
		local value = word and Value(word)
		if word and value ~= (row.on or "custom") then return value end
		return Color(stem)
	end
	function row.writes(value)
		if type(value) ~= "table" then return { { word, value } } end
		local list = {}
		if word then list[1] = { word, row.on or "custom" } end
		for i, part in ipairs(RGB) do list[#list + 1] = { stem .. part, value[i] } end
		return list
	end
	return row
end
-- A bar's gradient: what it fades to, and which way while it does. part: whose sample's color it fades from.
local function Fade(stem, part)
	return K.Fades(Col(stem .. "Grad", "Fades to", stem .. "Gradient"), function() return P.sample and P.sample[part].base end)
end
local function Way(stem) return Seg(stem .. "GradDir", "Direction", WAYS, function() return Value(stem .. "Gradient") ~= "off" end) end
-- A bar's height and width: a percent of the game's, or pixels on screen.
local function Sizes(stem, which)
	local unit, wide, px = stem .. "WidthUnit", stem .. "Width", stem .. "WidthPx"
	local pick = Seg(unit, "Width in", UNITS)
	pick.still = true
	function pick.writes(value)
		local list = { { unit, value } }
		-- (Pixels, never set: the width it has now.)
		if value == "px" and (tonumber(Value(px)) or 0) <= 0 then list[2] = { px, ns.PersonalBarPixels(which) or 200 } end
		return list
	end
	return Percent(stem .. "Height", "Height", 20, 200), pick,
		Percent(wide, "Width", 20, 200, function() return Value(unit) ~= "px" end),
		{ t = "slide", k = px, l = "Width", min = 10, max = 2000, step = 5, unit = "px", has = function() return Value(unit) == "px" end }
end
local function ManaColor(blue)
	local row = Col("prdMana", "Mana color", "prdManaColor", { "game" }, function() return blue end)
	row.mana = true
	return row
end
local function HealthLead(lead)
	if lead == "game" then return { 0, 0.8, 0 } end
	local _, class = UnitClass("player")
	local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	return color and { color.r, color.g, color.b } or { 1, 1, 1 }
end
local function Border()
	local border = Value("prdBorder")
	if border == "general" then border = ns.GeneralStyleValue("prdBorder") end
	return border
end
local function Mine() return Value("prdBorder") == "custom" end
local ROWS = {
	bars = function() return { { t = "sel", k = "prdTexture", l = "Texture", options = Textures } } end,
	border = function()
		return { { t = "sel", k = "prdBorder", l = "Border", options = BORDERS },
			{ t = "slide", k = "prdBorderSize", l = "Size", min = 1, max = 10, step = 1, unit = "px", has = Mine },
			Col("prdBorder", "Color", nil, nil, nil, Mine),
			Percent("prdBack", "Background", 0, 100, function() return Border() ~= "game" end) }
	end,
	health = function() return { Col("prdHealth", "Color", "prdHealthColor", { "game", "class" }, HealthLead), Fade("prd", "health"), Way("prd"),
		Sizes("prdHealth", "health") } end,
	power = function() return { ManaColor({ 0.1, 0.25, 1 }), Fade("prdPower", "power"), Way("prdPower"), Sizes("prdPower", "power") } end,
	mana = function() return { ManaColor({ 0, 0.55, 1 }), Fade("prdMana", "mana"), Way("prdMana"), Sizes("prdMana", "mana") } end,
	form = function() return { ManaColor({ 0, 0, 1 }), Fade("prdMana", "form"), Way("prdMana"), Sizes("prdForm", "form") } end,
	pieces = function() return { Percent("prdPiecesScale", "Size", 20, 200) } end,
}
local LABEL = { bars = "Bars", border = "Border", health = "Health bar", power = "Power bar", mana = "Cine Mana Bar", form = "Mana bar",
	pieces = "Class resource" }
local LOOKS = { "bars", "border" }
local PARTS = { "health", "power" }
if ns.PERSONAL_MANA then PARTS[#PARTS + 1] = "mana" end
if ns.PersonalFormMana() then PARTS[#PARTS + 1] = "form" end
PARTS[#PARTS + 1] = "pieces"
P.LOOKS, P.PARTS = LOOKS, PARTS
-- What each one's gold dot stands for, and what a click on it clears.
local MANA = { "prdManaColor", "prdManaR" }
local function BarKeys(stem, more, fade)
	local keys = { stem .. "Height", stem .. "Width", stem .. "WidthUnit", stem .. "WidthPx", fade .. "Gradient", fade .. "GradR", fade .. "GradDir" }
	for _, key in ipairs(more) do keys[#keys + 1] = key end
	return keys
end
local KEYS = { health = BarKeys("prdHealth", { "prdHealthColor", "prdHealthR" }, "prd"), power = BarKeys("prdPower", MANA, "prdPower"),
	mana = BarKeys("prdMana", MANA, "prdMana"), form = BarKeys("prdForm", MANA, "prdMana"), pieces = { "prdPiecesScale" } }
P.KEYS = KEYS

local api = { ownTip = OWN_TIP }
function api.Now(row)
	if row.now then return row.now() end
	return Value(row.k)
end
function api.Default(row) return Studio.ProfileDefault(row.k) end
local function Writes(row, value) return row.writes and row.writes(value) or { { row.k, value } } end
function api.Pick(row, value, words)
	if not words then
		if type(value) == "number" then
			words = ("%g"):format(math.floor(value * (row.scale or 1) * 10 + 0.5) / 10) .. (row.unit and " " .. row.unit or "")
		else
			words = type(value) == "string" and (row.options and NameIn(row.options(), value) or row.leadTip and row.leadTip(value)) or ""
		end
	end
	-- (The Power bar's page alone: as mana, a druid's second mana bar isn't there to show the rest of its page.)
	if row.mana and P.view == "power" then P.asMana = true end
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
function api.Own(row) return row.own and Changed(row.keys or { row.k }) end
function api.Follow(row) Write(L[row.l] .. " > " .. L["Default"], Clear(row.keys or { row.k })) end
local RowBox = K.Rows(api)

-- The stage -------------------------------------------------------------------------------------------------
local BAR_OF = { health = "health", power = "power", mana = "mana", form = "form", pieces = "pieces" }
-- What the sample shows now: the power, and which of the rest are up.
local function Show()
	local token = select(2, UnitPowerType("player"))
	if type(token) ~= "string" or issecretvalue and issecretvalue(token) then token = "MANA" end
	-- (A druid on WoW Forever in Cat Form, whatever form they're in: where all their bars are.)
	if ns.PersonalFormMana() then token = "ENERGY" end
	local own = token
	local peek = P.peek and P.peek.row.mana
	if P.asMana or peek and P.view == "power" then token = "MANA" end
	local at = P.hot or P.view
	local max = UnitPowerMax("player", 0)
	local hasMana = type(max) == "number" and not (issecretvalue and issecretvalue(max)) and max > 0
	return { token = token, own = own,
		form = ns.PersonalFormMana() and token ~= "MANA",
		mana = ns.PERSONAL_MANA and DB().prdMana and (P.view == "mana" or P.hot == "mana" or token ~= "MANA" and hasMana) or false,
		pieces = at == "pieces" or P.view == "pieces" or ns.PersonalHasPieces() and not (ns.PersonalFormMana() and token == "MANA") }
end
local function Dim()
	for part, field in pairs(BAR_OF) do P.sample[field]:SetAlpha(P.hot and P.hot ~= part and 0.3 or 1) end
end
local function Lit(over)
	for part, spot in pairs(P.spots) do spot.lit:SetShown(part == over or part == P.view) end
end
local function DrawStage()
	local stage = P.stage
	if not (stage and stage:IsVisible()) then return end
	local show = Show()
	-- (A look only pointed at: there while the sample's drawn, the settings put back at once.)
	local was = {}
	for i, each in ipairs(P.peek and Writes(P.peek.row, P.peek.value) or {}) do
		was[i] = { each[1], DB()[each[1]] }
		DB()[each[1]] = each[2]
	end
	local formWas = DB().prdFormMana
	if P.peek and formWas == false and ns.PersonalFormMana() then DB().prdFormMana = true end
	local ok, wide, high = pcall(P.sample.Dress, P.sample, show)
	DB().prdFormMana = formWas
	for i = #was, 1, -1 do DB()[was[i][1]] = was[i][2] end
	if not ok then error(wide, 0) end
	local scale = math.min(1.5, 104 / math.max(1, high), 410 / math.max(1, wide))
	P.sample:SetScale(scale)
	P.sample:ClearAllPoints()
	P.sample:SetPoint("CENTER", stage, "CENTER", 0, 0)
	Dim()
	for part, spot in pairs(P.spots) do spot:SetShown(P.sample[BAR_OF[part]]:IsShown()) end
	Lit()
	local last = Studio.CanUndo()
	P.undo:SetShown(last ~= nil and last:find(L[TITLE] .. ns.DOT, 1, true) == 1)
	P.pick:SetShown(P.view == "power" and show.own ~= "MANA")
	P.pick:SetWords(_G[show.token] or show.token)
	P.shown = show
end
P.DrawStage = DrawStage
-- One pointed at: the others dimmed. (Its line lit when it's a bar on the stage.)
function P.Point(part, fromStage)
	if P.view ~= "home" then return end
	local home = P.pages.home
	for each, line in pairs(home and home.parts or {}) do
		if fromStage then line.name:SetTextColor(1, each == part and 0.82 or 1, each == part and 0 or 1) end
	end
	if fromStage or P.hot == part then return end
	-- (Drawn again only when one not there now comes or goes; else dimmed.)
	local was = P.shown
	P.hot = part
	local now = Show()
	if was and Same(was.mana, now.mana) and Same(was.pieces, now.pieces) then Dim() else DrawStage() end
end
-- A bar on the stage to click: over it, opening it.
local function Spot(part)
	local spot = CreateFrame("Button", nil, P.sample)
	spot:SetAllPoints(P.sample[BAR_OF[part]])
	spot:SetFrameLevel(P.sample:GetFrameLevel() + 40)
	spot.lit = CreateFrame("Frame", nil, spot)
	spot.lit:SetPoint("TOPLEFT", -3, 3)
	spot.lit:SetPoint("BOTTOMRIGHT", 3, -3)
	ns.RoundBox(spot.lit, { 0, 0, 0, 0 }, { 0.75, 0.75, 0.75 }, 4)
	spot.lit:EnableMouse(false)
	spot.lit:Hide()
	spot:SetScript("OnClick", function() if P.view ~= part then P.Open(part) end end)
	spot:SetScript("OnEnter", function()
		Lit(part)
		P.Point(part, true)
	end)
	spot:SetScript("OnLeave", function()
		Lit()
		P.Point(nil, true)
	end)
	return spot
end

-- Going round -----------------------------------------------------------------------------------------------
local KeysOn, KeysOff = function() end, function() end
function P.Go(view)
	C.CloseList()
	P.view, P.hot, P.peek, P.asMana = view, nil, nil, nil
	if view == "home" then KeysOff() else KeysOn() end
	P.Draw()
end
function P.Home() P.Go("home") end
P.Back = P.Home
function P.Open(part)
	if part == "mana" and not DB().prdMana then return ns.OpenOptions("PRD Keep Up") end
	P.Go(part)
end

-- The pages under the stage ---------------------------------------------------------------------------------
local function NewPage(view)
	local page = CreateFrame("Frame", nil, P.under)
	page:SetAllPoints()
	page.searchSkip = view ~= "home" -- (the stands say them: MakeStands)
	P.pages[view] = page
	return page
end
-- (A bar's color as a dot, its gradient in it. color: its own, nil at the game's.)
local function BarDot(part, stem, color)
	local how = Value(stem .. "Gradient")
	if how == "off" then return color and { color } or nil end
	local base = P.sample[part].base or color or { 0.7, 0.7, 0.7 }
	return { { base[1], base[2], base[3], to = how == "on" and Color(stem .. "Grad") or K.FadeTo(how, base) } }
end
local function ManaDot(part, stem) return BarDot(part, stem, Value("prdManaColor") == "custom" and Color("prdMana") or nil) end
local SUM = {
	bars = function() return NameIn(Textures(), Value("prdTexture")) end,
	border = function() return NameIn(BORDERS(), Value("prdBorder")) end,
	health = function()
		local by = Value("prdHealthColor")
		return nil, BarDot("health", "prd", by == "custom" and Color("prdHealth") or by == "class" and HealthLead("class") or nil)
	end,
	power = function() return nil, ManaDot("power", "prdPower") end,
	mana = function()
		if not DB().prdMana then return L["Off"] end
		return nil, ManaDot("mana", "prdMana")
	end,
	form = function() return nil, ManaDot("form", "prdMana") end,
	pieces = function()
		local size = tonumber(Value("prdPiecesScale")) or 1
		return size ~= 1 and math.floor(size * 100 + 0.5) .. " %" or nil
	end,
}
local function MakeHome()
	local page = NewPage("home")
	local high = math.max(#LOOKS + 1, #PARTS)
	page.panel = K.Box(page, 0, TITLE_H + high * PART_H + 2)
	page.titles = { K.Title(page.panel, 0, L["Look"]), K.Title(page.panel, K.COL_X, L["Change it for"]) }
	local one = K.Column(page.panel, TITLE_H, (#LOOKS + 1) * PART_H, 0, K.COL_W)
	local two = K.Column(page.panel, TITLE_H, #PARTS * PART_H, K.COL_X, K.COL_W)
	page.looks, page.parts = {}, {}
	page.theme = K.Line(one, 1, PART_H, L["Theme"], function() ns.OpenOptions("Style General") end)
	for i, part in ipairs(LOOKS) do
		page.looks[part] = K.Line(one, i + 1, PART_H, L[LABEL[part]], function() P.Open(part) end)
	end
	for i, part in ipairs(PARTS) do
		local line = K.Line(two, i, PART_H, L[LABEL[part]], function() P.Open(part) end)
		line.own = K.Own(line, OWN_TIP, function() Write(L[LABEL[part]] .. " > " .. L["Default"], Clear(KEYS[part])) end)
		line.onHover = function(on) P.Point(on and part or nil) end
		page.parts[part] = line
	end
	function page:Refresh()
		local theme = ns.ActiveStyleTheme and ns.ActiveStyleTheme()
		self.theme:SetSummary(theme and L[theme.name] or L["The game's"])
		for part, line in pairs(self.looks) do line:SetSummary(SUM[part]()) end
		for part, line in pairs(self.parts) do
			line:SetSummary(SUM[part]())
			line.own:SetShown(not (part == "mana" and not DB().prdMana) and Changed(KEYS[part]))
		end
	end
	return page
end
-- (A choice pointed at shows on the stage: each segment and color dot, hooked as it's made.)
local function HookPeeks(box)
	for _, frame in ipairs(box.rows) do
		local row = frame.row
		for _, button in ipairs(not row.still and (frame.control.buttons or frame.control.dots) or {}) do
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
local function RowsOf(view)
	local rows = ROWS[view]()
	for _, row in ipairs(rows) do row.own = KEYS[view] ~= nil end
	return rows
end
P.RowsOf = RowsOf
local function MakeRows(view)
	local page = NewPage(view)
	page.head = K.Head(page, P.Back)
	page.box = RowBox(page, HEAD, RowsOf(view), function() end)
	function page:Refresh()
		self.head:Set(L[LABEL[view]])
		self.box:Refresh()
		HookPeeks(self.box)
	end
	return page
end
-- Everything again: the bars, and the page that's up. Off, the page is grey.
function P.Draw()
	if not (P.under and P.under:IsVisible()) then return end
	-- (Another profile's, without the Cine Mana Bar.)
	if P.view == "mana" and not DB().prdMana then P.view = "home" end
	local view = P.view
	local page = P.pages[view] or (view == "home" and MakeHome or MakeRows)(view)
	for _, each in pairs(P.pages) do if each ~= page then each:Hide() end end
	page:Show()
	DrawStage()
	page:Refresh()
	local off = not ns.StyleOn("prdStyle", DB())
	P.note:SetShown(off)
	if off then P.undo:Hide() end
	for _, spot in pairs(P.spots) do spot:EnableMouse(not off) end
	P.under:SetAlpha(off and 0.4 or 1)
	P.shield:SetShown(off)
end

-- For the search: every setting by its page's name, each opening its page and glowing on its row. One small frame
-- each, made once with the page.
local function Stand(view, row)
	local f = CreateFrame("Frame", nil, P.stands)
	f:SetAllPoints(P.stage)
	f.searchAlways = true
	f.searchLabel = L[LABEL[view]] .. " > " .. L[row.l]
	f.settingKey, f.searchTip = row.k, row.searchTip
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
	for _, list in ipairs({ LOOKS, PARTS }) do
		for _, view in ipairs(list) do
			for _, row in ipairs(RowsOf(view)) do Stand(view, row) end
		end
	end
end
-- What Reset page puts back: every setting on the page.
local function Record(kit, content)
	local function One(key) kit.RecordKey(content, key) end
	for _, list in ipairs({ LOOKS, PARTS }) do
		for _, view in ipairs(list) do
			for _, row in ipairs(ROWS[view]()) do Each(row.keys or { row.k }, One) end
		end
	end
	One("prdFormMana")
	kit.OnReset(content, function()
		local f = Frame()
		if f and f.refresh then f.refresh() end
		P.Draw()
	end)
end

-- The page itself -------------------------------------------------------------------------------------------
function ns.CreatePersonalStylePanel(kit)
	local canvas, content = kit.CreateScrollPage()
	canvas:Hide()
	P.canvas, P.content = canvas, content
	content.fitTail = 0
	local title = kit.Label(content, "GameFontNormalLarge", L[TITLE])
	local tabs = ns.PageTabs(content, ns.ShowInTabs("prd"), ns.ShowInIndex("prd", PAGE))
	title:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 8, -14)
	local intro = kit.PageIntro(content, title, L["How the personal resource display under your character looks."])
	local switch = kit.PageSwitch(content, "prdStyle", L["Enable Page"],
		L["When on, the bars look the way this page sets them. When off, they use the game's own look."], intro, function()
		local f = Frame()
		if f and f.refresh then f.refresh() end
		P.Draw()
	end)
	ns.MockPageHeader(content, PAGE, title, intro, switch)
	-- (Everything below is made the first time the page is needed: Options.lua's lazyPages.)
	local function MakeBody()
		local root = CreateFrame("Frame", nil, content)
		root:SetPoint("TOPLEFT", content.mockHead or tabs, "BOTTOMLEFT", 0, -15)
		root:SetSize(WIDTH, STAGE + K.GAP + 318) -- (to the window's bottom under two rows of tabs, no scroll bar)
		P.root = root
		local stage = CreateFrame("Button", nil, root)
		stage:SetPoint("TOPLEFT")
		stage:SetSize(WIDTH, STAGE)
		stage.zoomSkip = true
		if stage.SetClipsChildren then stage:SetClipsChildren(true) end
		ns.LookDStage(stage)
		stage:SetScript("OnClick", function() if P.view ~= "home" then P.Home() end end)
		P.stage = stage
		P.sample = ns.MakePersonalSample(stage)
		P.spots = {}
		for _, part in ipairs(PARTS) do P.spots[part] = Spot(part) end
		-- (Which power the power bar shows: yours, or mana for its color.)
		P.pick = K.Picker(stage, function(self)
			local own = P.shown.own
			C.OpenList(self, { { value = own, text = _G[own] or own }, { value = "MANA", text = _G.MANA or L["Mana"] } }, P.shown.token,
				function(token)
					P.asMana = token == "MANA" or nil
					DrawStage()
				end)
		end, "GameFontHighlightSmall")
		P.pick:SetPoint("TOPRIGHT", -12, -4)
		P.undo = CreateFrame("Button", nil, stage)
		P.undo.words = K.Text(P.undo, "GameFontHighlightSmall", L["Undo"], "LEFT", 0, LOOK.SOFT)
		P.undo:SetSize(P.undo.words:GetStringWidth() + 8, 22)
		P.undo:SetPoint("BOTTOMLEFT", 14, 2)
		P.undo:SetScript("OnEnter", function(self) self.words:SetTextColor(1, 0.82, 0) end)
		P.undo:SetScript("OnLeave", function(self) self.words:SetTextColor(LOOK.SOFT[1], LOOK.SOFT[2], LOOK.SOFT[3]) end)
		P.undo:SetScript("OnClick", function()
			Studio.Undo()
			P.Draw()
		end)
		-- (While they aren't styled, by this page's switch or one over it.)
		local over = CreateFrame("Frame", nil, stage)
		over:SetAllPoints()
		P.note = K.Text(over, "GameFontHighlightSmall", L["Off"] .. ": " .. L["The game's"]:lower(), "BOTTOMLEFT", 14, { 1, 0.55, 0.3 })
		P.note:ClearAllPoints()
		P.note:SetPoint("BOTTOMLEFT", 14, 8)
		P.note.searchSkip = true
		for _, corner in ipairs({ P.pick, P.undo, over }) do corner:SetFrameLevel(stage:GetFrameLevel() + 60) end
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
			C_Timer.After(0, function() P.Open(P.view) end)
		end, content))
	end
	ns.LazyPageBody(canvas, PAGE, MakeBody)
	kit.RegisterSubpage(canvas, PAGE, L[TITLE])
end
end) -- (ns.Module "style")
