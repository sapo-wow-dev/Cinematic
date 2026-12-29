-- Cinematic: Interface > Action Bars > Style, one page (the mock the user OK'd 2026-12-25,
-- Tools/action-bars-one-page-mock.src.html), as Minimap's (Style/MinimapPage.lua): bar 1 on top, its look under it; a line
-- or a part of the bar clicked opens its few settings in the same place, with Back.
-- What it sets: Style/ActionBarStyle.lua (the buttons here are dressed by its own code) and the Overrides tab's two rows
-- for the bars. The pieces: Style/RowKit.lua.
-- Cost: made the first time the page is opened and kept; drawn on a change or a hover, nothing a frame.
local _, ns = ...
ns.Module("style", function()
local K, Parts = ns.RowKit, ns.ActionBarParts
if not (K and Parts) then return end
local L, Studio, C = ns.L, ns.Studio, ns.Studio.C
local LOOK, Same = ns.LOOK_C, K.Same
local WIDTH, STAGE, HEAD, HIGH = K.WIDTH, K.STAGE, K.HEAD, K.PART_H
local PAGE, TITLE, SWITCH = "Action Style", "Action Bar Style", "abStyle"
local KEYS = { "abShape", "abEdge", "abEdgeSize", "abEdgeR", "abEdgeG", "abEdgeB", "abSlots", "abAlpha", "styleOver_barArt",
	"styleOver_barDividers" }
local P = { PAGE = PAGE, view = "home", pages = {} }
ns.actionPage = P

local function DB() return ns.GetDB and ns.GetDB() or ns.db or {} end
local function On() return ns.StyleOn(SWITCH, DB()) and not ns.ActionBarsSkinnedBy() end
local function Set(key)
	local value = DB()[key]
	if value == nil then value = ns.DEFAULTS[key] end
	return value
end
-- What's drawn: the game's while the page is off.
local function V(key)
	if not On() then return ns.DEFAULTS[key] end
	return Set(key)
end
-- The bars' look, but these (one a tile stands for).
local GAME = setmetatable({}, { __index = function(_, key) return ns.DEFAULTS[key] end })
local function Plan(shape, edge)
	local look = On() and Parts.Look() or GAME
	if shape or edge then look = setmetatable({ abShape = shape, abEdge = edge }, { __index = look }) end
	return Parts.Plan(look)
end

-- The two settings the Overrides tab has too, which count only with it on. One picked here while it's off turns on its
-- Action bars part alone: its other parts, asleep till now, stay so.
local TABS = "tabOn:Style Overrides:"
local OVER = { barArt = "styleOver_barArt", barDividers = "styleOver_barDividers" }
local function Over(part)
	return ns.StyleOverrideOn(part) and Set(OVER[part]) or "row"
end
local function OverWrites(part, value)
	local list = { { OVER[part], value } }
	if ns.StyleOverrideOn(part) then return list end
	if Set("styleOverrides") == false then
		list[2] = { "styleOverrides", true }
		for i = 1, 4 do list[#list + 1] = { TABS .. i, false } end
	end
	list[#list + 1] = { TABS .. 5, true }
	list[#list + 1] = { OVER[part == "barArt" and "barDividers" or "barArt"], "row" }
	return list
end

-- Bar 1 on the stage --------------------------------------------------------------------------------------
-- (Places from the game's own window code: buttons of 45, 2 apart, its gryphons, band, dividers and page arrows round them.)
local COUNT, SIZE, STEP = 12, 45, 47
local WIDE = COUNT * SIZE + (COUNT - 1) * 2
local CAP = ns.isRetail and { left = { -95.5, -31, 104.5, 98 }, right = { WIDE - 8, -31, 104.5, 98 }, scale = 0.77, x = (WIDTH - WIDE * 0.77) / 2, y = 59 }
	or { left = { -124, -30, 154, 95 }, scale = 0.82, x = (WIDTH - (WIDE + 124) * 0.82) / 2 + 124 * 0.82, y = 52 } -- (Forever's right one is past the bags)
local CLOSE, CLOSE_STEP = 1.9, 54 -- (Border open: five of them up close)
local SAMPLES = { "Spell_Fire_FlameBolt", "Spell_Frost_FrostBolt02", "Spell_Fire_Fireball02", "Spell_Fire_SelfDestruct", "Spell_Frost_FrostNova",
	"Spell_Frost_IceShock", "Spell_Nature_Polymorph", false, "Spell_Arcane_Blink", "Spell_Frost_IceStorm", "Spell_Holy_MagicalSentry", false }
local function HasAtlas(name) return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil end
local function Plain(value) return value ~= nil and not (issecretvalue and issecretvalue(value)) and value or nil end
-- What's on your bar 1 now, and its keys; samples while it's near empty. Always one empty slot, for its background.
local function Slots()
	local list, filled = {}, 0
	for i = 1, COUNT do
		local real = _G["ActionButton" .. i]
		local ok, icon = pcall(function() return GetActionTexture(real.action or i) end)
		icon = ok and Plain(icon) or false
		local okKey, key = pcall(function() return real.HotKey:GetText() end)
		key = okKey and Plain(key) or nil
		if type(key) ~= "string" or key == _G.RANGE_INDICATOR then key = "" end
		list[i] = { icon = icon, key = key }
		if icon then filled = filled + 1 end
	end
	if filled < 4 then
		for i, name in ipairs(SAMPLES) do list[i].icon = name and "Interface\\Icons\\" .. name or false end
	elseif filled == COUNT then
		list[COUNT].icon = false
	end
	return list
end
local function CapAtlas(side)
	local bar = _G.MainActionBar or _G.MainMenuBar
	local ok, atlas = pcall(function() return bar.EndCaps[side == "left" and "LeftEndCap" or "RightEndCap"].Texture:GetAtlas() end)
	atlas = ok and Plain(atlas) or nil
	if type(atlas) == "string" and atlas ~= "" then return atlas end
	return ("ui-hud-actionbar-%s-%s"):format(UnitFactionGroup("player") == "Horde" and "wyvern" or "gryphon", side)
end
local function Lit(button, on)
	if on and not button.lit then
		button.lit = CreateFrame("Frame", nil, button)
		button.lit:SetPoint("TOPLEFT", -2, 2)
		button.lit:SetPoint("BOTTOMRIGHT", 2, -2)
		button.lit:SetFrameLevel(button:GetFrameLevel() + 8)
		button.lit:EnableMouse(false)
		ns.RoundBox(button.lit, { 0, 0, 0, 0 }, { 0.75, 0.75, 0.75 }, 6)
	end
	if button.lit then button.lit:SetShown(on and true or false) end
end
local function MakeSample(stage)
	local bar = CreateFrame("Frame", nil, stage)
	bar:SetSize(WIDE, SIZE)
	local base = stage:GetFrameLevel() + 2
	bar:SetFrameLevel(base)
	local S = { bar = bar, buttons = {}, cuts = {}, caps = {} }
	S.band = bar:CreateTexture(nil, "BACKGROUND", nil, -3)
	S.band:SetPoint("TOPLEFT", -6, 6)
	S.band:SetPoint("BOTTOMRIGHT", 4, -5)
	S.hasBand = HasAtlas("UI-HUD-ActionBar-Frame")
	if S.hasBand then S.band:SetAtlas("UI-HUD-ActionBar-Frame") end
	for i = 1, COUNT do
		local b = Parts.MakeButton(bar, SIZE, "")
		b:SetFrameLevel(base + 2)
		b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
		b.cooldown:SetPoint("TOPLEFT", b.icon, "TOPLEFT", 3, -3)
		b.cooldown:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", -3, 3)
		b.cooldown:EnableMouse(false)
		for _, set in ipairs({ { "SetDrawEdge", false }, { "SetDrawBling", false }, { "SetHideCountdownNumbers", true }, { "SetSwipeColor", 0, 0, 0, 0.64 } }) do
			if b.cooldown[set[1]] then b.cooldown[set[1]](b.cooldown, unpack(set, 2)) end
		end
		b.cooldown:Hide()
		local top = CreateFrame("Frame", nil, b)
		top:SetAllPoints()
		top:SetFrameLevel(base + 7)
		b.key = top:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
		b.key:SetPoint("TOPRIGHT", -3, -4)
		b.key.searchSkip = true
		b:SetScript("OnClick", function(self)
			if self.filled then P.Go("border") else P.ShowSlots() end
		end)
		b:SetScript("OnEnter", function(self) S:Light(self.filled and "border" or "slots") end)
		b:SetScript("OnLeave", function() S:Light(nil) end)
		S.buttons[i] = b
		if i < COUNT then
			local cut = CreateFrame("Frame", nil, bar)
			cut:SetSize(12, SIZE)
			cut:SetPoint("TOPLEFT", i * STEP - 7, 0)
			cut:SetFrameLevel(base + 1) -- (under the buttons, as the game's)
			cut.layoutType = "ThreeSliceVerticalLayout" -- (NineSlice asks the frame, not the call: without it nothing is drawn)
			cut.made = HasAtlas("ui-hud-actionbar-frame-divider-ThreeSlice-EdgeTop") and _G.NineSliceUtil and _G.NineSliceUtil.ApplyLayoutByName
				and pcall(_G.NineSliceUtil.ApplyLayoutByName, cut, cut.layoutType, "ui-hud-actionbar-frame-divider") or false
			S.cuts[i] = cut
		end
	end
	for _, side in ipairs({ "left", "right" }) do
		local at = CAP[side]
		if at then
			local cap = CreateFrame("Button", nil, bar)
			-- (What's beside the bar is clicked; its picture reaches over the end button, as the game's.)
			local from = side == "left" and at[1] or WIDE + 1
			cap:SetPoint("TOPLEFT", from, -at[2])
			cap:SetSize(side == "left" and -at[1] - 1 or at[1] + at[3] - WIDE - 1, at[4])
			cap:SetFrameLevel(base + 12)
			local paint = CreateFrame("Frame", nil, cap)
			paint:SetPoint("TOPLEFT", at[1] - from, 0)
			paint:SetSize(at[3], at[4])
			cap.art = paint:CreateTexture(nil, "OVERLAY")
			cap.art:SetAllPoints()
			cap:SetScript("OnClick", function() P.Go("more") end)
			cap:SetScript("OnEnter", function() S:Light("more") end)
			cap:SetScript("OnLeave", function() S:Light(nil) end)
			S.caps[#S.caps + 1] = cap
			cap.side = side
		end
	end
	S.arrows = CreateFrame("Frame", nil, bar)
	S.arrows:SetPoint("TOPLEFT", -21, -2)
	S.arrows:SetSize(17, 34)
	S.arrows:SetFrameLevel(base + 13)
	for _, each in ipairs({ { "ui-hud-actionbar-pageuparrow-up", "TOP" }, { "ui-hud-actionbar-pagedownarrow-up", "BOTTOM" } }) do
		if HasAtlas(each[1]) then
			local t = S.arrows:CreateTexture(nil, "OVERLAY")
			t:SetAtlas(each[1])
			t:SetSize(17, 14)
			t:SetPoint(each[2])
		end
	end
	local number = S.arrows:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	number:SetPoint("CENTER", -1, 0)
	number:SetText("1")
	number.searchSkip = true

	-- What's pointed at (a part, or the row that sets it): its parts outlined, its line under the stage gold.
	function S:Light(part, fromRow)
		for _, b in ipairs(self.buttons) do Lit(b, part == "slots" and not b.filled or not fromRow and part == "border" and b.filled and b:IsMouseOver()) end
		for _, cap in ipairs(self.caps) do cap.art:SetVertexColor(1, 1, 1) if part == "more" then cap.art:SetVertexColor(1, 0.9, 0.55) end end
		local home = P.view == "home" and P.pages.home
		if fromRow or not home then return end
		for _, frame in ipairs(home.box.rows) do
			local row = frame.row
			local on = part ~= nil and (row.to == part or row.k == "abSlots" and part == "slots")
			if row.to or row.k == "abSlots" then frame.name:SetTextColor(1, on and 0.82 or 1, on and 0 or 1) end
		end
	end
	-- plan: the look; art, cuts: the two overrides, "row", "show" or "hide".
	function S:Dress(plan, art, cuts, close)
		local slots = Slots()
		local shown, empty = {}, nil
		for i, slot in ipairs(slots) do
			if slot.icon and #shown < 4 then shown[#shown + 1] = i elseif not slot.icon and not empty then empty = i end
		end
		table.insert(shown, math.min(4, #shown + 1), empty)
		local cooling = 0
		for i, slot in ipairs(slots) do
			local b = self.buttons[i]
			b.filled = slot.icon and true or false
			b.icon:SetTexture(slot.icon or "")
			b.icon:SetShown(b.filled)
			b.key:SetText(slot.key)
			local at = not close and i or nil
			if close then for n, each in ipairs(shown) do if each == i then at = n end end end
			b:SetShown(at ~= nil)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", ((at or 1) - 1) * (close and CLOSE_STEP or STEP), 0)
			Parts.Dress(b, plan)
			b:SetAlpha(plan.alpha)
			-- (One of them cooling down: its sweep has the shape too.)
			if b.filled then cooling = cooling + 1 end
			local cool = b.filled and cooling == 2
			b.cooldown:SetShown(cool)
			if cool then
				b.cooldown:SetCooldown(GetTime() - 38, 100)
				if b.cooldown.Pause then b.cooldown:Pause() end
			end
		end
		local caps = art == "show" or art ~= "hide" and not plan.loose
		self.band:SetShown(self.hasBand and not close and caps and not plan.loose)
		for _, cap in ipairs(self.caps) do
			local atlas = CapAtlas(cap.side)
			local there = HasAtlas(atlas)
			if there and cap.atlas ~= atlas then
				cap.atlas = atlas
				cap.art:SetAtlas(atlas)
			end
			cap:SetShown(there and caps and not close)
		end
		for _, cut in ipairs(self.cuts) do
			cut:SetShown(cut.made and not close and (cuts == "show" or cuts ~= "hide" and not plan.loose))
		end
		self.arrows:SetShown(not close and not plan.loose)
		local scale = close and CLOSE or CAP.scale
		local wide = (#shown - 1) * CLOSE_STEP + SIZE
		bar:SetScale(scale)
		bar:ClearAllPoints()
		bar:SetPoint("TOPLEFT", stage, "TOPLEFT", (close and (WIDTH - wide * CLOSE) / 2 or CAP.x) / scale, -(close and (STAGE - SIZE * CLOSE) / 2 or CAP.y) / scale)
	end
	return S
end

-- Rows ------------------------------------------------------------------------------------------------------
local EDGES = { { "game", "The game's" }, { "none", "None" }, { "thin", "Thin" }, { "thick", "Thick" }, { "colored", "Class" }, { "custom", "My own" } }
local ARTS = { { "row", "Default" }, { "show", "Shown" }, { "hide", "Hidden" } }
local CDM = { bars = "Same as action bars", square = "Square", round = "Round" }
local function Words(list)
	local made = {}
	for i, each in ipairs(list) do made[i] = { each[1], L[each[2]] } end
	return made
end
local function NameIn(list, value)
	for _, each in ipairs(list) do if each[1] == value then return each[2] end end
	return tostring(value)
end
local function Edges() return Words(EDGES) end
local function EdgeColor() return { V("abEdgeR"), V("abEdgeG"), V("abEdgeB") } end
local function EdgeDot()
	local edge = V("abEdge")
	if edge == "custom" then return EdgeColor() end
	if edge ~= "colored" then return nil end
	local plan = Plan()
	return { plan.r, plan.g, plan.b }
end
local function Mine() return Set("abEdge") == "custom" end
local function OverRow(part, l)
	return { t = "seg", over = part, k = OVER[part], l = l, options = function() return Words(ARTS) end,
		now = function() return Over(part) end, writes = function(value) return OverWrites(part, value) end }
end
local TITLES = { border = "Border", more = "More" }
local ROWS = {
	home = { title = "Look", high = HIGH,
		{ t = "line", l = "Theme", go = "»", open = function() ns.OpenOptions("Style General") end, sum = function()
			local theme = ns.ActiveStyleTheme and ns.ActiveStyleTheme()
			return theme and L[theme.name] or L["The game's"]
		end },
		{ t = "tiles", k = "abShape", l = "Shape", high = 122, options = function() return ns.ActionShapes() end,
			plan = function(value) return Plan(value) end },
		{ t = "line", to = "border", l = "Border", sum = function() return NameIn(Edges(), V("abEdge")) end, dot = EdgeDot },
		{ t = "sw", k = "abSlots", l = "Empty slot background", yes = true, no = false, lights = "slots" },
		{ t = "slide", k = "abAlpha", l = "Opacity", min = 0.2, max = 1, step = 0.05, scale = 100, unit = "%" },
		{ t = "line", to = "more", l = "More", lights = "more" },
	},
	border = {
		{ t = "tiles", k = "abEdge", l = "Border", bare = true, high = 94, options = Edges, plan = function(value) return Plan(nil, value) end },
		{ t = "slide", k = "abEdgeSize", l = "Size", min = 1, max = 10, step = 1, unit = "px", has = Mine },
		{ t = "col", k = "abEdgeR", keys = { "abEdgeR", "abEdgeG", "abEdgeB" }, l = "Color", has = Mine, now = EdgeColor, rim = true,
			writes = function(color) return { { "abEdgeR", color[1] }, { "abEdgeG", color[2] }, { "abEdgeB", color[3] } } end },
	},
	more = {
		OverRow("barArt", "Action bar art"), OverRow("barDividers", "Button dividers"),
		{ t = "line", l = "Cooldown Manager", go = "»", open = function() ns.OpenOptions("Cooldown Manager Style") end,
			sum = function() return L[CDM[Set("cdmIconShape")] or "Same as action bars"] end },
	},
}
P.ROWS = ROWS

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
-- One change: one Undo step, the bars and the page drawn again (the Studio frame's refresh).
local function Frame() return Studio.frames.action end
local function Write(words, list)
	local made = {}
	for i, each in ipairs(list) do made[i] = { Raw(each[1]), each[2] } end
	P.peek = nil
	Studio.Apply(Frame(), L[TITLE] .. ns.DOT .. words, made)
	P.Draw()
end
P.Write = Write

local api = { ownTip = "", controls = {}, clicks = { line = true } }
function api.Now(row)
	if row.now then return row.now() end
	return row.k and V(row.k)
end
function api.Default(row) return Studio.ProfileDefault(row.k) end
local function Writes(row, value) return row.writes and row.writes(value) or { { row.k, value } } end
function api.Pick(row, value)
	-- (What's set already, clicked: nothing to undo.)
	if type(value) ~= "table" and Same(api.Now(row), value) then return end
	local words = ""
	if row.options then
		words = NameIn(row.options(), value)
	elseif type(value) == "number" then
		words = ("%g %s"):format(math.floor(value * (row.scale or 1) * 10 + 0.5) / 10, row.unit)
	elseif row.t == "sw" then
		words = value == row.yes and L["On"] or L["Off"]
	end
	Write(L[row.l] .. " > " .. words, Writes(row, value))
end
-- (A slider dragged or a choice pointed at: the stage alone shows it.)
function api.Slid(row, value)
	P.peek = value ~= nil and { row = row, value = value } or nil
	P.DrawStage()
end
function api.Has(row) return not row.has or row.has() end
function api.Off() return false end
function api.Own() return false end -- (every bar has the one look: nothing here is set apart from another's)
function api.Follow() end
-- A line that opens something: a summary, maybe a color, ">" (here) or "»" (another page).
function api.controls.line(frame, row)
	local arrow = K.Text(frame, K.VALUE_FONT, row.go or ">", "RIGHT", -12, LOOK.SOFT)
	local sum = K.Text(frame, K.VALUE_FONT, "", "RIGHT", -30, K.BRIGHT)
	local dot, rim = K.Dot(frame, 12, "OVERLAY"), K.Dot(frame, 14, "ARTWORK")
	dot:SetPoint("RIGHT", -30, 0)
	rim:SetPoint("CENTER", dot)
	rim:SetVertexColor(0.47, 0.47, 0.49)
	frame.sum = sum
	return arrow, function()
		local color = row.dot and row.dot()
		dot:SetShown(color ~= nil)
		rim:SetShown(color ~= nil)
		if color then dot:SetVertexColor(color[1], color[2], color[3]) end
		sum:ClearAllPoints()
		sum:SetPoint("RIGHT", color and -50 or -30, 0)
		sum:SetText(row.sum and row.sum() or "")
	end
end
-- Pictures to pick from: a button in each look, its name under it. (control: a point, so the row's name keeps its room.)
local TILE_W, NONE, GOLD, GRAY = 97, { 0, 0, 0, 0 }, { 1, 0.82, 0 }, { 0.4, 0.4, 0.42 }
local TILE_ICON = "Interface\\Icons\\Spell_Fire_FlameBolt"
function api.controls.tiles(frame, row)
	local control = CreateFrame("Frame", nil, frame)
	control:SetSize(1, 1)
	control.buttons = {}
	frame.name:ClearAllPoints()
	frame.name:SetPoint("TOPLEFT", 14, -7)
	frame.name:SetAlpha(row.bare and 0 or 1)
	local options = row.options()
	local from, top = (WIDTH - #options * TILE_W) / 2, row.bare and 6 or 30
	for i, option in ipairs(options) do
		local tile = CreateFrame("Button", nil, frame)
		tile:SetPoint("TOPLEFT", from + (i - 1) * TILE_W, -top)
		tile:SetSize(TILE_W - 2, row.high - top - 4)
		tile.value = option[1]
		tile.sample = Parts.MakeButton(tile, SIZE, TILE_ICON)
		tile.sample:SetScale(0.88)
		tile.sample:SetPoint("TOP", 0, -6)
		tile.sample:EnableMouse(false)
		-- (On a frame of their own: the layout check takes a button's text for one line.)
		local under = CreateFrame("Frame", nil, tile)
		under:SetAllPoints()
		tile.words = under:CreateFontString(nil, "OVERLAY", K.WORD_FONT)
		tile.words:SetPoint("TOP", 0, -49)
		tile.words:SetWidth(TILE_W - 8)
		tile.words:SetWordWrap(true)
		if tile.words.SetNonSpaceWrap then tile.words:SetNonSpaceWrap(false) end
		tile.words:SetText(option[2])
		-- (A word longer than its tile, or three lines of them: smaller letters.)
		local longest = 0
		for word in option[2]:gmatch("%S+") do
			tile.words:SetText(word)
			longest = math.max(longest, (tile.words.GetUnboundedStringWidth or tile.words.GetStringWidth)(tile.words))
		end
		tile.words:SetText(option[2])
		if longest > TILE_W - 8 or tile.words:GetStringHeight() > 32 then
			tile.words:SetFontObject("GameFontHighlightSmall")
			tile.words:SetWidth(TILE_W + 3)
		end
		function tile:Paint(over)
			ns.RoundBox(self, NONE, self.on and GOLD or over and GRAY or NONE, 8)
			local color = (self.on or over) and GOLD or K.BRIGHT
			self.words:SetTextColor(color[1], color[2], color[3])
		end
		tile:SetScript("OnEnter", function(self) self:Paint(true) api.Slid(row, self.value) end)
		tile:SetScript("OnLeave", function(self) self:Paint() if P.peek then api.Slid(row, nil) end end)
		tile:SetScript("OnClick", function(self) api.Pick(row, self.value) end)
		control.buttons[i] = tile
	end
	return control, function(value)
		for _, tile in ipairs(control.buttons) do
			tile.on = tile.value == value
			local plan = row.plan(tile.value)
			Parts.Dress(tile.sample, plan)
			tile:Paint(tile:IsMouseOver())
		end
	end
end
local RowBox = K.Rows(api)

-- The stage and going round ------------------------------------------------------------------------------------
function P.DrawStage()
	local stage = P.stage
	if not (stage and stage:IsVisible()) then return end
	-- (A look only pointed at: there while the bar's drawn, the settings put back at once.)
	local peek, db, was = P.peek, DB(), {}
	local over = peek and peek.row.over
	if peek and not over then
		for i, each in ipairs(Writes(peek.row, peek.value)) do
			was[i] = { each[1], db[each[1]] }
			db[each[1]] = each[2]
		end
	end
	local ok, err = pcall(function()
		local function Art(part)
			if over == part then return peek.value end
			return Over(part)
		end
		P.sample:Dress(Plan(), Art("barArt"), Art("barDividers"), P.view == "border")
	end)
	for i = #was, 1, -1 do db[was[i][1]] = was[i][2] end
	if not ok then error(err, 0) end
	local last = Studio.CanUndo()
	P.undo:SetShown(On() and last ~= nil and last:find(L[TITLE] .. ns.DOT, 1, true) == 1)
end
local KeysOn, KeysOff = function() end, function() end
function P.Go(view)
	C.CloseList()
	P.view, P.peek = view, nil
	if view == "home" then KeysOff() else KeysOn() end
	P.Draw()
	P.sample:Light(nil)
end
function P.Back() P.Go("home") end
-- An empty slot clicked: its switch, on the first page, shown a moment.
function P.ShowSlots()
	if P.view ~= "home" then P.Back() end
	for _, frame in ipairs(P.pages.home.box.rows) do
		if frame.row.k == "abSlots" then
			if not frame.flash then
				frame.flash = frame:CreateTexture(nil, "BACKGROUND")
				frame.flash:SetPoint("TOPLEFT", 4, -1)
				frame.flash:SetPoint("BOTTOMRIGHT", -4, 1)
				frame.flash:SetColorTexture(1, 0.82, 0, 0.16)
			end
			frame.flash:Show()
			C_Timer.After(0.9, function() frame.flash:Hide() end)
		end
	end
end
-- (A segment or color dot pointed at shows on the stage: each hooked as it's made.)
local function HookPeeks(box)
	for _, frame in ipairs(box.rows) do
		local row = frame.row
		for _, button in ipairs(row.t ~= "tiles" and (frame.control.buttons or frame.control.dots) or {}) do
			if not button.peeks then
				button.peeks = true
				button:HookScript("OnEnter", function(self) if self.value ~= nil then api.Slid(row, self.value) end end)
				button:HookScript("OnLeave", function() if P.peek then api.Slid(row, nil) end end)
			end
		end
	end
end
local function MakePage(view)
	local page = CreateFrame("Frame", nil, P.under)
	page:SetAllPoints()
	page.searchSkip = view ~= "home" -- (the stands say them: MakeStands)
	P.pages[view] = page
	if view ~= "home" then page.head = K.Head(page, P.Back) end
	page.box = RowBox(page, view == "home" and 0 or HEAD, ROWS[view], function(row)
		if row.open then row.open() else P.Go(row.to) end
	end)
	for _, frame in ipairs(page.box.rows) do
		local lights = frame.row.lights
		if lights then
			frame:HookScript("OnEnter", function() P.sample:Light(lights, true) end)
			frame:HookScript("OnLeave", function() P.sample:Light(nil, true) end)
		end
	end
	function page:Refresh()
		if self.head then self.head:Set(L[TITLES[view]]) end
		self.box:Refresh()
		HookPeeks(self.box)
	end
	return page
end
-- Everything again: the bar, and the page that's up. Off, or another addon's to dress: grey, and says which.
function P.Draw()
	if not (P.under and P.under:IsVisible()) then return end
	local page = P.pages[P.view] or MakePage(P.view)
	for _, each in pairs(P.pages) do if each ~= page then each:Hide() end end
	page:Show()
	P.DrawStage()
	page:Refresh()
	local off = not On()
	local yielded = ns.StyleSwitchYielded(SWITCH)
	P.note:SetText(ns.ActionBarsSkinnedBy() or yielded and yielded.addon or L["Off"] .. ": " .. L["The game's"]:lower())
	P.note:SetShown(off)
	P.under:SetAlpha(off and 0.4 or 1)
	P.shield:SetShown(off)
	P.cover:SetShown(off)
end

-- For the search: the settings not on the first page, each opening its page and glowing on its row. One small frame
-- each, made once with the page.
local function MakeStands()
	P.stands = CreateFrame("Frame", nil, P.root)
	P.stands:SetAllPoints(P.stage)
	P.stands:EnableMouse(false)
	for view, title in pairs(TITLES) do
		for _, row in ipairs(ROWS[view]) do
			local f = CreateFrame("Frame", nil, P.stands)
			f:SetAllPoints(P.stage)
			f.searchAlways = true
			f.searchLabel = row.bare and L[row.l] or L[title] .. " > " .. L[row.l]
			f.settingKey = row.k
			function f.openSection()
				if P.under:IsVisible() then P.Go(view) else P.next = view end
				for _, frame in ipairs(P.pages[view] and P.pages[view].box.rows or {}) do
					if frame.row == row and frame:IsShown() then f:SetAllPoints(frame) end
				end
			end
		end
	end
end

-- The page itself ---------------------------------------------------------------------------------------------
function ns.CreateActionBarStylePanel(kit)
	local canvas, content = kit.CreateScrollPage()
	canvas:Hide()
	P.canvas, P.content = canvas, content
	content.fitTail = 0
	local title = kit.Label(content, "GameFontNormalLarge", L[TITLE])
	local tabs = ns.PageTabs(content, ns.ShowInTabs("bars"), ns.ShowInIndex("bars", PAGE))
	title:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 8, -14)
	local intro = kit.PageIntro(content, title, L["How the game's action buttons look."])
	local switch = kit.PageSwitch(content, SWITCH, L["Enable Page"], L["Turns this page's action button look on or off."], intro, function()
		ns.RefreshActionBarStyle()
		P.Draw()
	end)
	ns.MockPageHeader(content, PAGE, title, intro, switch)
	-- (Everything below is made the first time the page is needed: Options.lua's lazyPages.)
	local function MakeBody()
		local root = CreateFrame("Frame", nil, content)
		root:SetPoint("TOPLEFT", content.mockHead or tabs, "BOTTOMLEFT", 0, -15)
		root:SetSize(WIDTH, STAGE + K.GAP + 318) -- (to the window's bottom, no scroll bar)
		P.root = root
		local stage = CreateFrame("Button", nil, root)
		stage:SetPoint("TOPLEFT")
		stage:SetSize(WIDTH, STAGE)
		stage.zoomSkip = true
		if stage.SetClipsChildren then stage:SetClipsChildren(true) end
		ns.LookDStage(stage)
		stage:SetScript("OnClick", function() if P.view ~= "home" then P.Back() end end)
		P.stage = stage
		P.sample = MakeSample(stage)
		P.cover = CreateFrame("Button", nil, stage) -- (off: nothing on the bar to click)
		P.cover:SetAllPoints()
		P.cover:SetFrameLevel(stage:GetFrameLevel() + 50)
		P.cover:Hide()
		local over = CreateFrame("Frame", nil, stage)
		over:SetAllPoints()
		P.undo = CreateFrame("Button", nil, stage)
		P.undo.words = K.Text(P.undo, "GameFontHighlightSmall", L["Undo"], "LEFT", 0, LOOK.SOFT)
		P.undo:SetSize(P.undo.words:GetStringWidth() + 8, 22)
		P.undo:SetPoint("TOPLEFT", 14, -4)
		P.undo:SetScript("OnEnter", function(self) self.words:SetTextColor(1, 0.82, 0) end)
		P.undo:SetScript("OnLeave", function(self) self.words:SetTextColor(LOOK.SOFT[1], LOOK.SOFT[2], LOOK.SOFT[3]) end)
		P.undo:SetScript("OnClick", function()
			Studio.Undo()
			P.Draw()
		end)
		P.note = K.Text(over, "GameFontHighlightSmall", "", "TOPLEFT", 14, { 1, 0.55, 0.3 })
		P.note:SetPoint("TOPLEFT", 14, -8)
		P.note.searchSkip = true
		for _, corner in ipairs({ P.undo, over }) do corner:SetFrameLevel(stage:GetFrameLevel() + 60) end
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
		-- What Reset page puts back.
		for _, key in ipairs(KEYS) do kit.RecordKey(content, key) end
		kit.OnReset(content, function()
			ns.RefreshActionBarStyle()
			P.Draw()
		end)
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
	kit.RegisterSubpage(canvas, PAGE, L[TITLE])
end
end) -- (ns.Module "style")
