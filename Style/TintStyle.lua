-- The Atmosphere hub's Tint Style page: the look of the color grading over
-- the world. Pictures of each look (a gray scale graded as the world
-- would be), your own tints, one Strength slider, the day cycle as a bar
-- and the place you're standing in. (The tint itself: Tint.lua. Where and
-- when it shows: its Show in row, UI/CardKit.lua's.)
local _, ns = ...
ns.Module("atmosphere", function() -- (an Atmosphere effect's look: with Atmosphere loaded, Style or not. Fix card Tools/audits/2026-12-06-atmosphere-looks-without-style.md)
local L = ns.L

ns.DEFAULTS.tintStyle = true -- this page at all (its switch; off: the tint's plain look, Tint.lua's Look)

local WHITE = "Interface\\Buttons\\WHITE8X8"
local PAGE_W = 600
local GAP = 6
local SECTION_GAP = 22
local GREY_EDGE = { 0.32, 0.3, 0.27 }
-- The main looks (None: the way to turn it off), then the one-color looks,
-- shown among your own tints as more looks.
local LIVING = { "zonetime", "timeofday", "zone", "none" }
local FIXED = { "warm", "cool", "night", "dusk", "sepia", "dreamy" }
local TIME_LOOKS = { timeofday = true, zonetime = true }
local ZONE_LOOKS = { zone = true, zonetime = true }
-- Quick colors for a tint of your own (any other: the color picker).
local PALETTE = {
	{ 1, 0.82, 0.6 }, { 1, 0.7, 0.5 }, { 1, 0.62, 0.62 }, { 0.95, 0.72, 0.88 }, { 0.79, 0.63, 1 },
	{ 0.62, 0.7, 1 }, { 0.62, 0.85, 1 }, { 0.66, 0.9, 0.81 }, { 0.78, 0.94, 0.63 }, { 0.94, 0.9, 0.55 },
	{ 0.75, 0.75, 0.75 }, { 0.54, 0.59, 0.66 },
}

local function Copy(color) return color and { color[1], color[2], color[3] } end

-- A color as the tint grades it at strength (Tint.lua's ApplyTint): multiply
-- blends from white toward it, a glow adds it.
local function Grade(color, strength, mode)
	local out = { 1, 1, 1, 1 }
	for c = 1, 3 do
		if mode == "ADD" then
			out[c] = math.min(1, color[c] * strength)
		else
			out[c] = math.max(0, 1 - (1 - color[c]) * strength)
		end
	end
	return out
end

local function Edges(frame)
	frame.edges = ns.MakeStyleEdges(frame)
	function frame.Ring(_, on)
		if on then
			ns.DressStyleEdges(frame.edges, 2, 1, 0.82, 0, 1)
		else
			ns.DressStyleEdges(frame.edges, 1, GREY_EDGE[1], GREY_EDGE[2], GREY_EDGE[3], 1)
		end
	end
	frame:Ring(false)
end

local function Text(parent, font, text)
	local fs = parent:CreateFontString(nil, "OVERLAY", font)
	fs:SetJustifyH("LEFT")
	fs:SetText(text or "")
	return fs
end

local function TipOn(widget, tip)
	widget:HookScript("OnEnter", function(self)
		local shown = type(tip) == "function" and tip() or tip
		if not shown or shown == "" then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(shown, 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	widget:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- A color panel: a soft gray scale, dark on the left to light on the right,
-- with a wash over it graded as the world would be (the way a color grading
-- tool shows a look): panel:Tint(top, bottom, mode, strength) or :Tint(nil).
-- Coloring shows on the light end, a glow lifts the dark end. from: how far
-- from the left the wash starts (0-1), for a before and after.
local RAMP_DARK, RAMP_LIGHT = 0.1, 0.86
local function Scene(parent, width, height, from)
	local scene = CreateFrame("Frame", nil, parent)
	scene:SetSize(width, height)
	local ramp = scene:CreateTexture(nil, "BACKGROUND")
	ramp:SetTexture(WHITE)
	ramp:SetAllPoints()
	ns.TintSetGradient(ramp, "HORIZONTAL", { RAMP_DARK, RAMP_DARK, RAMP_DARK, 1 },
		{ RAMP_LIGHT, RAMP_LIGHT, RAMP_LIGHT, 1 })
	local wash = scene:CreateTexture(nil, "ARTWORK")
	wash:SetTexture(WHITE)
	wash:SetPoint("TOPRIGHT")
	wash:SetPoint("BOTTOMRIGHT")
	wash:SetWidth(width * (1 - (from or 0)))
	wash:Hide()
	-- A faint line along the top: the panel's edge on the dark menu.
	local edge = scene:CreateTexture(nil, "OVERLAY")
	edge:SetColorTexture(1, 1, 1, 0.08)
	edge:SetPoint("TOPLEFT")
	edge:SetPoint("TOPRIGHT")
	edge:SetHeight(1)
	function scene.Tint(_, top, bottom, mode, strength)
		if not top or not strength or strength <= 0 then
			wash:Hide()
			return
		end
		wash:SetBlendMode(mode == "ADD" and "ADD" or "MOD")
		ns.TintSetGradient(wash, "VERTICAL", Grade(bottom or top, strength, mode), Grade(top, strength, mode))
		wash:Show()
	end
	return scene
end

-- A rounded card (ns.RoundBox, the look C cards), or a flat one with grey edges where
-- the Style art isn't loaded (Atmosphere alone). card:Ring(true) = picked (gold edge).
-- Cached: a redraw of the page repaints only what changed (no garbage, no texture calls).
local CARD_FILL, CARD_PICK = { 0.09, 0.09, 0.1 }, { 0.24, 0.2, 0.06 }
local CARD_EDGE, CARD_PICK_EDGE = { 0.3, 0.3, 0.32, 0.85 }, { 1, 0.82, 0, 0.7 }
local function RoundCard(frame, corner, fill)
	if not ns.RoundBox then
		local back = frame:CreateTexture(nil, "BACKGROUND")
		back:SetAllPoints()
		back:SetColorTexture(0.1, 0.095, 0.085, 0.95)
		Edges(frame)
		return frame
	end
	function frame.Ring(self, on)
		on = on and true or false
		if self.cardOn == on then return end
		self.cardOn = on
		ns.RoundBox(self, on and CARD_PICK or fill or CARD_FILL, on and CARD_PICK_EDGE or CARD_EDGE, math.min(corner or 8, 8))
	end
	frame:Ring(false)
	return frame
end

-- A look's tile: its scene, its name under it; ring gold while picked.
local function Tile(parent, width, height, sceneHeight)
	local tile = CreateFrame("Button", nil, parent)
	tile:SetSize(width, height)
	tile.scene = Scene(tile, width - 6, sceneHeight)
	tile.scene:SetPoint("TOP", 0, -3)
	tile.scene:EnableMouse(false)
	tile.name = Text(tile, ns.LOOK_TEXT)
	tile.name:SetPoint("TOPLEFT", tile.scene, "BOTTOMLEFT", 5, -5)
	tile.name:SetPoint("TOPRIGHT", tile.scene, "BOTTOMRIGHT", -5, -5)
	tile.name:SetWordWrap(false)
	-- (A long name, in German, Russian, French...: the letters shrink to fit the tile, down to 8 px,
	-- instead of being cut off. The Menu Lab found 17 on the Color tint page, 2026-12-19. Done when a
	-- name is set, a few times when a page paints, never per frame.)
	local room = width - 16
	local setText = tile.name.SetText
	tile.name.SetText = function(self, text)
		setText(self, text)
		local font, size, flags = self:GetFont()
		if not (font and size) then return end
		self.fitBase = self.fitBase or size
		size = self.fitBase
		self:SetFont(font, size, flags)
		-- (A cut name's own width is what's drawn: the whole text's is asked.)
		while size > 8 and (self.GetUnboundedStringWidth or self.GetStringWidth)(self) > room do
			size = size - 1
			self:SetFont(font, size, flags)
		end
	end
	local glow = tile:CreateTexture(nil, "HIGHLIGHT")
	glow:SetPoint("TOPLEFT", 4, -4)
	glow:SetPoint("BOTTOMRIGHT", -4, 4)
	glow:SetColorTexture(1, 1, 1, 0.08)
	RoundCard(tile, 5, { 0.1, 0.095, 0.085 }) -- (rounded, 2026-12-18; the scene sits inside it)
	return tile
end

-- A soft button (2026-12-18, in place of the game's square panel button): a rounded box in the cards' art,
-- gold words, a lighter fill under the mouse, gold while picked (button:Pick(on)), dim while disabled. It
-- fits its words as the panel button did. Painted only when its state changes (never per frame); a flat
-- box where the Style art isn't loaded.
local SOFT = {
	fill = { 0.1, 0.1, 0.11 }, over = { 0.16, 0.16, 0.17 }, pick = { 0.24, 0.2, 0.06 }, off = { 0.07, 0.07, 0.08 },
	edge = { 0.3, 0.3, 0.32, 0.85 }, edgeOver = { 0.5, 0.5, 0.53, 0.95 }, edgePick = { 1, 0.82, 0, 0.7 },
	edgeOff = { 0.22, 0.22, 0.24, 0.6 },
}
local function PaintSoft(button)
	local off = not button:IsEnabled()
	local on, over = button.picked and true or false, (not off) and button.hover and true or false
	local state = (on and 1 or 0) + (over and 2 or 0) + (off and 4 or 0)
	if button.softState == state then return end
	button.softState = state
	local fill = off and SOFT.off or on and SOFT.pick or over and SOFT.over or SOFT.fill
	local edge = off and SOFT.edgeOff or on and SOFT.edgePick or over and SOFT.edgeOver or SOFT.edge
	if ns.RoundBox then
		ns.RoundBox(button, fill, edge, 5) -- (about a quarter of its 22 px: 7 made the ends look squished, 2026-12-18)
	else
		if not button.flat then
			button.flat = button:CreateTexture(nil, "BACKGROUND")
			button.flat:SetAllPoints()
		end
		button.flat:SetColorTexture(fill[1], fill[2], fill[3], 1)
	end
end
local function SoftFit(button)
	if button.fittingWords then return end
	local text = button:GetFontString()
	local words = text and (tonumber(text:GetUnboundedStringWidth()) or 0) or 0
	local width = tonumber(button:GetWidth()) or 0
	if words > 0 and width > 0 and words + 20 > width then
		button.fittingWords = true
		button:SetWidth(math.ceil(words) + 20)
		button.fittingWords = nil
	end
end
local function SoftButton(parent)
	if ns.PageBuildStep then ns.PageBuildStep() end -- (a settings page made ahead: may stop here till the next frame)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(80, 22)
	local words = button:CreateFontString(nil, "OVERLAY", "GameFontNormal") -- (its own words, a region of the button)
	words:SetPoint("CENTER")
	button:SetFontString(words)
	button:SetNormalFontObject("GameFontNormal")
	button:SetHighlightFontObject("GameFontHighlight")
	button:SetDisabledFontObject("GameFontDisable")
	hooksecurefunc(button, "SetText", SoftFit)
	hooksecurefunc(button, "SetWidth", SoftFit)
	hooksecurefunc(button, "SetSize", SoftFit)
	button:HookScript("OnEnter", function(self) self.hover = true; PaintSoft(self) end)
	button:HookScript("OnLeave", function(self) self.hover = false; PaintSoft(self) end)
	for _, method in ipairs({ "SetEnabled", "Enable", "Disable" }) do
		hooksecurefunc(button, method, PaintSoft)
	end
	function button.Pick(self, on)
		self.picked = on and true or false
		PaintSoft(self)
	end
	PaintSoft(button)
	return button
end

-- A soft button that goes gold while picked (the clocks, the zone and area choice...).
local function Chip(parent, text, width)
	local button = SoftButton(parent)
	button:SetSize(width or 80, 22)
	button:SetText(text)
	return button
end

-- Every color square on these pages is a rounded one (2026-12-18): a frame whose rounded box (ns.RoundBox,
-- the cards' art) is the color, with a soft light edge, gold while picked or hovered. box:SetColor(color)
-- paints it, only when the color or state changed (a settings click, never per frame); a flat square where
-- the Style art isn't loaded.
local SQUARE_EDGE, SQUARE_LIT = { 0.85, 0.85, 0.85, 0.5 }, { 1, 0.82, 0, 1 }
local function PaintSquare(box)
	local color = box.rgb
	local edge = (box.picked or box.hover) and SQUARE_LIT or SQUARE_EDGE
	if ns.RoundBox then
		ns.RoundBox(box, color, edge, box.corner)
	else
		if not box.flat then
			box.flat = box:CreateTexture(nil, "ARTWORK")
			box.flat:SetAllPoints()
		end
		box.flat:SetColorTexture(color[1], color[2], color[3], 1)
	end
end
local function MakeSquare(box, corner)
	box.corner = corner or 4
	box.rgb = { 1, 1, 1, 1 }
	box.painted = false
	function box.SetColor(self, color)
		local rgb = self.rgb
		if self.painted and rgb[1] == color[1] and rgb[2] == color[2] and rgb[3] == color[3] then return end
		rgb[1], rgb[2], rgb[3] = color[1], color[2], color[3]
		self.painted = true
		PaintSquare(self)
	end
	function box.LightUp(self, picked, hover)
		picked, hover = picked and true or false, hover and true or false
		if self.picked == picked and self.hover == hover and self.painted then return end
		self.picked, self.hover = picked, hover
		self.painted = true
		PaintSquare(self)
	end
	box:LightUp(false, false)
	return box
end
local function Square(parent, width, height, corner)
	local box = CreateFrame("Frame", nil, parent)
	box:SetSize(width, height or width)
	return MakeSquare(box, corner)
end

-- A color square that opens the color picker.
local function Swatch(parent, size)
	local swatch = CreateFrame("Button", nil, parent)
	swatch:SetSize(size, size)
	MakeSquare(swatch, size >= 22 and 5 or 3)
	swatch:HookScript("OnEnter", function(self) self:LightUp(self.picked, true) end)
	swatch:HookScript("OnLeave", function(self) self:LightUp(self.picked, false) end)
	function swatch.Pick(self, on)
		self:LightUp(on, self.hover)
	end
	return swatch
end

-- A section: a frame the page stacks under the one before (Layout).
local function Section(content, height)
	local section = CreateFrame("Frame", nil, content)
	section:SetSize(PAGE_W, height)
	section.recordAs = content -- (its settings are the page's: Reset page)
	section.recordSection = true -- (under the section its own heading names: Options.lua's RecordKey)
	return section
end

-- inset: a heading inside a card (its distance from the card's edges).
local function Heading(kit, section, text, note, inset)
	local head = kit.Header(section, text, section, 0)
	head:ClearAllPoints()
	head:SetPoint("TOPLEFT", section, "TOPLEFT", inset or 0, inset and -12 or 0)
	if note then
		local small = Text(section, "GameFontHighlightSmall", note)
		-- (Both points on the top, not LEFT and RIGHT: the right one sat at the section's middle, so
		-- the note fell onto the slider under a heading (Menu Lab: Tint's Strength), 2026-12-17.)
		small:SetPoint("TOPLEFT", head, "TOPRIGHT", 10, -1)
		small:SetPoint("TOPRIGHT", section, "TOPRIGHT", -(inset or 0), inset and -13 or -1)
		small:SetWordWrap(false)
		small:SetTextColor(0.66, 0.63, 0.59)
		head.note = small
	end
	return head
end

local function GroupLabel(section, text)
	return Text(section, ns.LOOK_DIM, text)
end

-- The Tint's pages under its folder tabs (Tint, Time of day, Zones, Style): one
-- builder, each page only its own tab's sections (which: "look" = the Style tab,
-- "time", "zones"). They share the one switch, tintStyle (Enable Page), as the
-- Style tab always held all three.
-- Three sidebar pages since 2026-12-18 (before: folder tabs of the Tint page):
--   time  = "Tint" (shown as Time of day): the tint effect's switch and Show in row, the time of day colors
--   zones = "Tint Zones" (Zones): each place's mood
--   look  = "Tint Style" (Color tint): one look laid over the other two, its own switch
local TINT_PAGES = {
	look = { page = "Tint Style", name = "Color tint", switch = "tintColorOn",
		intro = "One color over the whole screen, on top of the time of day and zone colors." },
	time = { page = "Tint", name = "Time of day", switch = "tintPage",
		intro = "The color for each part of the day. The row below sets where and when the tint shows." },
	zones = { page = "Tint Zones", name = "Zones", switch = "tintStyle",
		intro = "Each zone's and area's mood." },
}
-- The main look (tintPreset) is only the time of day and zone parts now (zonetime, timeofday, zone, none);
-- the Color tint is its own setting. The switches are the parts: Tint.lua's FilterPreset takes each part out
-- of the look while its page is off, so no switch writes tintPreset (2026-12-18).
function ns.CreateTintStylePanel(kit, which)
	which = TINT_PAGES[which] and which or "look"
	local pageInfo = TINT_PAGES[which]
	local canvas, content = kit.CreateScrollPage()
	-- Every page's sections are built on each page (one builder), but only this page's own count as its
	-- settings (Reset page, /cine find, the modules' scopes): another page's section records into a sink.
	local sink = CreateFrame("Frame")
	local function Own(section, tabName)
		section.tab = tabName
		if tabName ~= nil and tabName ~= which then section.recordAs = sink end
	end
	local title = kit.Label(content, "GameFontNormalLarge", L[pageInfo.name])
	-- (Nothing above it now: the folder tabs, ns.EffectTabs, anchored it. Without a point, everything under
	-- it had none and the page drew empty, 2026-12-18.)
	title:SetPoint("TOPLEFT", content, "TOPLEFT", 16, -16)
	local intro = kit.PageIntro(content, title, L[pageInfo.intro])
	-- (Time of day: the time colors' switch, its Show in row below. Zones: the zone moods'; off, no moods, and
	-- the page's own colors aren't used (Tint.lua's Look). Color tint: its own switch. Each is one part of
	-- the look, Tint.lua's FilterPreset.)
	local switchTip = {
		look = L["When on, the color shows over the world, on top of the time of day and zone colors."],
		time = L["When on, the tint shows where the row below says. Turn it off for no tint at all: the time of day " ..
			"colors, the zone moods and the Color tint go with it. The pages keep their settings for when you " ..
			"turn it back on."],
		zones = L["When on, the zone moods show, set the way this page says. Turn it off for no zone moods; " ..
			"this page keeps its settings for when you turn it back on."],
	}
	local switch = kit.PageSwitch(content, pageInfo.switch, L["Enable Page"], switchTip[which], intro,
		function()
			-- (The switch is also the page's part of the look: Tint.lua's FilterPreset reads it.)
			ns.letterboxDirty = true; ns.RefreshTint()
		end)
	for _, key in ipairs(({ time = { "tintPreset", "tintClock" }, zones = { "tintPreset" },
		look = {} })[which]) do
		kit.RecordKey(content, key)
	end
	-- (Everything below is made the first time the page is needed, not at
	-- login: Options.lua's lazyPages, Tools/lazy-pages-plan.md. Not indented
	-- a step more, to keep the change small. Its zone watcher only redraws
	-- the page while it shows, so it waits with it.)
	local function MakeBody()

	local presetInfo = {}
	for _, preset in ipairs(ns.TINT_PRESETS) do presetInfo[preset.key] = preset end

	local sections = {}
	local hoverKey, draft -- a tile under the mouse; the tint you're making (or editing)
	local editing -- another place being edited on the Zones tab (its name), or nil: where you stand
	local tab = which -- the tab this page is: "look", "zones" or "time" (folder tabs of the Tint, not in-page buttons since 2026-12-18)
	local pickedPhase -- the phase picked to change (and shown), or nil
	local RefreshAll, UpdatePreview, RefreshRecipe

	-- Sections stack in order: those of the tab shown (section.tab) and the
	-- ones above the tabs, each unless it's not wanted now (section.wanted).
	local function Layout()
		local above
		for _, section in ipairs(sections) do
			section:ClearAllPoints()
			section:SetShown((section.tab == nil or section.tab == tab) and section.wanted ~= false)
			if section:IsShown() then
				if above then
					section:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -SECTION_GAP)
				else
					section:SetPoint("TOPLEFT", switch, "BOTTOMLEFT", 2, 0) -- (the hidden switch: 1px under the intro)
				end
				above = section
			end
		end
		kit.FitContentHeight(content)
	end

	-- (Every control redrawn: the sliders too, then the page, through master.)
	local function Changed()
		ns.RefreshTint()
		kit.Refresh()
	end

	-- ── The preview: the scene without and with the look ──────────────────
	-- (A rounded card: what's shown now above, the scene, then the recipe as pills.)
	local preview = Section(content, 124)
	RoundCard(preview, 10)
	sections[#sections + 1] = preview
	local SPLIT = 0.38
	local scene = Scene(preview, PAGE_W - 24, 52, SPLIT)
	scene:SetPoint("TOPLEFT", 12, -32)
	local line = scene:CreateTexture(nil, "OVERLAY")
	line:SetColorTexture(1, 0.82, 0, 1)
	line:SetSize(2, 52)
	line:SetPoint("TOPLEFT", (PAGE_W - 24) * SPLIT - 1, 0)
	local function Badge(text, point, x, gold)
		local back = scene:CreateTexture(nil, "OVERLAY")
		back:SetColorTexture(0, 0, 0, 0.6)
		local words = Text(scene, ns.LOOK_TEXT, text)
		words:SetPoint(point, scene, point, x, -6)
		back:SetPoint("TOPLEFT", words, "TOPLEFT", -5, 3)
		back:SetPoint("BOTTOMRIGHT", words, "BOTTOMRIGHT", 5, -3)
		if gold then words:SetTextColor(1, 0.82, 0) end
	end
	Badge(L["Without"], "TOPLEFT", 10)
	Badge(L["With tint"], "TOPRIGHT", -10, true)
	local status = Text(preview, "GameFontHighlightSmall")
	status:SetPoint("TOPLEFT", preview, "TOPLEFT", 14, -12)
	status:SetWidth(PAGE_W - 28)
	status:SetWordWrap(false)
	-- What the look is made of, by the names of the parts below that change
	-- each: Zone mood × Time of day = what you see. Each part a rounded pill
	-- with its color in an outlined dot (a white one reads as a color).
	local recipe = CreateFrame("Frame", nil, preview)
	recipe:SetSize(PAGE_W - 24, 24)
	recipe:SetPoint("TOPLEFT", scene, "BOTTOMLEFT", 0, -10)
	local recipeParts = {}
	local function RecipePart(after)
		local part = {}
		part.op = Text(recipe, "GameFontHighlight")
		part.op:SetTextColor(0.66, 0.63, 0.59)
		part.pill = CreateFrame("Frame", nil, recipe)
		part.pill:SetHeight(24)
		RoundCard(part.pill, 6, { 0.05, 0.05, 0.06 })
		if after then
			part.op:SetPoint("LEFT", after.pill, "RIGHT", 8, 0)
			part.pill:SetPoint("LEFT", part.op, "RIGHT", 8, 0)
		else
			part.pill:SetPoint("LEFT", recipe, "LEFT", 0, 0)
		end
		part.swatch = Square(part.pill, 16, 16, 4)
		part.swatch:SetPoint("LEFT", 6, 0)
		part.text = Text(part.pill, "GameFontHighlightSmall")
		part.text:SetPoint("LEFT", part.swatch, "RIGHT", 6, 0)
		part.text:SetWordWrap(false)
		recipeParts[#recipeParts + 1] = part
		return part
	end
	local zonePart = RecipePart()
	local timePart = RecipePart(zonePart)
	local colorPart = RecipePart(timePart)
	local resultPart = RecipePart(colorPart)
	-- (Placed again each redraw: the parts the look uses, in a row, none left gaps.)
	local function ChainParts(list)
		-- (Four parts, the longest names, are wider than the card: each pill gives up its share, its text
		-- cut short. Seen once the page drew, Menu Lab 2026-12-18: +46 and +176 px past the edge.)
		local used = 0
		for i, part in ipairs(list) do
			used = used + part.pill:GetWidth() + (i > 1 and 16 + math.ceil(part.op:GetStringWidth()) or 0)
		end
		local over = used - (PAGE_W - 24)
		if over > 0 then
			local give = math.ceil(over / #list)
			for _, part in ipairs(list) do
				local width = math.max(60, part.pill:GetWidth() - give)
				part.pill:SetWidth(width)
				part.text:SetWidth(width - 36)
			end
		end
		for i, part in ipairs(list) do
			part.pill:ClearAllPoints()
			part.op:ClearAllPoints()
			if i == 1 then
				part.pill:SetPoint("LEFT", recipe, "LEFT", 0, 0)
			else
				part.op:SetPoint("LEFT", list[i - 1].pill, "RIGHT", 8, 0)
				part.pill:SetPoint("LEFT", part.op, "RIGHT", 8, 0)
			end
		end
	end

	-- (The time of day and zone colors' own tick is gone, 2026-12-18: the page's switch up top does it, see
	-- the switch's callback above.)

	-- ── The Color tint's looks (Color tint page) ──────────────────────────
	local looks = Section(content, 100)
	Own(looks, "look")
	sections[#sections + 1] = looks
	Heading(kit, looks, L["Choose a look"])
	local tiles = {}
	local function PickLook(key)
		local db = ns.GetDB()
		db.tintColor = key
		db.tintColorOn = true
		draft = nil
		Changed()
	end
	local function LookTile(key, width, height, sceneHeight)
		local tile = Tile(looks, width, height, sceneHeight)
		tile.key = key
		tile:SetScript("OnClick", function(self)
			if self.key:find("^mine") and ns.GetDB().tintColor == self.key and ns.GetDB().tintColorOn and not draft then
				-- (A picked tint of yours, clicked again: edit it.)
				local mine = ns.GetMyTint(self.key)
				if mine then
					draft = { key = mine.key, name = mine.name, color = Copy(mine.color), color2 = Copy(mine.color2),
						glow = mine.glow }
					RefreshAll()
					return
				end
			end
			PickLook(self.key)
		end)
		tile:SetScript("OnEnter", function(self)
			hoverKey = self.key
			UpdatePreview()
		end)
		tile:SetScript("OnLeave", function()
			hoverKey = nil
			UpdatePreview()
		end)
		tiles[#tiles + 1] = tile
		return tile
	end

	-- The one-color looks, your own tints, + New tint (placed by RefreshLooks).
	local SMALL_W = math.floor((PAGE_W - 6 * GAP) / 7)
	local mineLabel = GroupLabel(looks, "") -- (only the anchor the tiles hang from)
	mineLabel:SetPoint("TOPLEFT", looks, "TOPLEFT", 0, -22)
	local function ShortName(key)
		return (presetInfo[key].label:gsub(" /.*", ""):gsub("%-ish$", ""):gsub(" gradient$", ""))
	end
	local fixedTiles = {}
	for i, key in ipairs(FIXED) do
		local tile = LookTile(key, SMALL_W, 50, 24)
		tile.name:SetText(ShortName(key))
		TipOn(tile, presetInfo[key].label .. "\n" .. presetInfo[key].tip)
		fixedTiles[i] = tile
	end
	local mineTiles = {}
	local newTile = CreateFrame("Button", nil, looks)
	newTile:SetSize(SMALL_W, 50)
	RoundCard(newTile, 5, { 0.07, 0.065, 0.06 })
	local plus = Text(newTile, "GameFontNormalLarge", "+")
	plus:SetPoint("CENTER", 0, 7)
	local newWords = Text(newTile, ns.LOOK_TEXT, L["New tint"])
	newWords:SetPoint("TOP", plus, "BOTTOM", 0, -4)
	newWords:SetTextColor(1, 0.82, 0)
	local newGlow = newTile:CreateTexture(nil, "HIGHLIGHT")
	newGlow:SetPoint("TOPLEFT", 4, -4)
	newGlow:SetPoint("BOTTOMRIGHT", -4, 4)
	newGlow:SetColorTexture(1, 1, 1, 0.08)
	TipOn(newTile, L["Make your own tint with your own colors."])
	newTile:SetScript("OnClick", function()
		draft = { name = L["My tint"], color = { 0.79, 0.63, 1 } }
		RefreshAll()
	end)

	-- ── Your own tint: making or editing one ──────────────────────────────
	-- (208 tall: Cancel and Save sit 24 under the Start from row, not touching it, 2026-12-18.)
	local editor = Section(content, 208)
	sections[#sections + 1] = editor
	Own(editor, "look")
	-- (A rounded card with a gold edge: the one being made is picked.)
	RoundCard(editor, 10, { 0.11, 0.1, 0.08 })
	if ns.RoundBox then
		ns.RoundBox(editor, { 0.11, 0.1, 0.08 }, CARD_PICK_EDGE, 8)
	else
		editor:Ring(true)
	end
	local editorTitle = Text(editor, "GameFontNormal", L["Make your own tint"])
	editorTitle:SetPoint("TOPLEFT", 12, -10)
	local editorNote = Text(editor, "GameFontHighlightSmall", L["The scene above shows it as you choose."])
	editorNote:SetPoint("LEFT", editorTitle, "RIGHT", 10, 0)
	editorNote:SetTextColor(0.66, 0.63, 0.59)

	local nameLabel = Text(editor, "GameFontHighlightSmall", L["Name"])
	nameLabel:SetPoint("TOPLEFT", 12, -36)
	-- (Not the game's input box: its art is square. A plain edit box on a rounded back.)
	local nameBox = CreateFrame("EditBox", nil, editor)
	nameBox:SetFontObject("GameFontHighlight")
	nameBox:SetTextInsets(8, 8, 0, 0)
	RoundCard(nameBox, 4,{ 0.05, 0.05, 0.06 })
	nameBox:SetSize(150, 22)
	nameBox:SetAutoFocus(false)
	nameBox:SetMaxLetters(24)
	nameBox:SetPoint("LEFT", nameLabel, "RIGHT", 12, 0)
	nameBox:SetScript("OnTextChanged", function(self, typed)
		if typed and draft then draft.name = self:GetText() end
	end)
	nameBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	nameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	nameBox:SetScript("OnEditFocusGained", function(self) self:Ring(true) end) -- (gold while typing)
	nameBox:SetScript("OnEditFocusLost", function(self) self:Ring(false) end)

	local function DraftCheck(text, tip, x, y)
		local check = ns.SkinCheck(CreateFrame("CheckButton", nil, editor, "UICheckButtonTemplate"))
		check:SetSize(22, 22)
		check:SetPoint("TOPLEFT", x, y)
		local words = Text(editor, "GameFontHighlightSmall", text)
		words:SetPoint("LEFT", check, "RIGHT", 2, 0)
		check.words = words
		TipOn(check, tip)
		return check
	end
	local glowCheck = DraftCheck(L["Soft glow"], L["Adds a soft light over the world instead of coloring it."], 300, -34)
	glowCheck:SetScript("OnClick", function(self)
		if draft then draft.glow = self:GetChecked() or nil end
		RefreshAll()
	end)

	local colorLabel = Text(editor, "GameFontHighlightSmall", L["Color"])
	colorLabel:SetPoint("TOPLEFT", 12, -70)
	local mainSwatch = Swatch(editor, 22)
	mainSwatch:SetPoint("LEFT", colorLabel, "RIGHT", 12, 0)
	TipOn(mainSwatch, L["Any color: opens the color picker."])
	mainSwatch:SetScript("OnClick", function()
		if not draft then return end
		local c = draft.color
		kit.OpenColorPicker(c[1], c[2], c[3], function(r, g, b)
			if draft then draft.color = { r, g, b } end
			RefreshAll()
		end)
	end)
	local paletteSwatches = {}
	for i, color in ipairs(PALETTE) do
		local swatch = Swatch(editor, 18)
		swatch:SetPoint("LEFT", mainSwatch, "RIGHT", 14 + (i - 1) * 22, 0)
		swatch:SetColor(color)
		swatch.color = color
		swatch:SetScript("OnClick", function(self)
			if draft then draft.color = Copy(self.color) end
			RefreshAll()
		end)
		paletteSwatches[i] = swatch
	end

	local fadeCheck = DraftCheck(L["A second color at the bottom"], L["Fades the tint to a second color at the bottom of the screen."],
		10, -98)
	local bottomSwatch = Swatch(editor, 18)
	bottomSwatch:SetPoint("LEFT", fadeCheck.words, "RIGHT", 10, 0)
	TipOn(bottomSwatch, L["The bottom color: opens the color picker."])
	fadeCheck:SetScript("OnClick", function(self)
		if draft then draft.color2 = self:GetChecked() and { 1, 1, 1 } or nil end
		RefreshAll()
	end)
	bottomSwatch:SetScript("OnClick", function()
		if not draft or not draft.color2 then return end
		local c = draft.color2
		kit.OpenColorPicker(c[1], c[2], c[3], function(r, g, b)
			if draft then draft.color2 = { r, g, b } end
			RefreshAll()
		end)
	end)

	-- Start from one of the one-color looks, then change it.
	local startLabel = Text(editor, "GameFontHighlightSmall", L["Start from"])
	startLabel:SetPoint("TOPLEFT", 12, -132)
	for i, key in ipairs(FIXED) do
		local start = SoftButton(editor)
		start:SetSize(68, 20)
		start:SetPoint("LEFT", startLabel, "RIGHT", 12 + (i - 1) * 72, 0)
		start:SetText(ShortName(key))
		TipOn(start, L["Fills in %s's colors, to change from there."]:format(presetInfo[key].label))
		start:SetScript("OnClick", function()
			if not draft then return end
			local top, bottom, mode = ns.GetTintPictureColors(key)
			if not top then return end
			local function own(c)
				-- (A glow keeps about a third of its color: Tint.lua's GLOW_SCALE.)
				if mode ~= "ADD" then return Copy(c) end
				return { math.min(1, c[1] / 0.35), math.min(1, c[2] / 0.35), math.min(1, c[3] / 0.35) }
			end
			draft.color = own(top)
			local same = bottom[1] == top[1] and bottom[2] == top[2] and bottom[3] == top[3]
			draft.color2 = not same and own(bottom) or nil
			draft.glow = mode == "ADD" or nil
			-- A new tint not named yet takes the look's name.
			if not draft.key and (draft.name == L["My tint"] or draft.started) then
				draft.name, draft.started = L["My %s"]:format(ShortName(key):lower()), true
				nameBox:SetText(draft.name)
			end
			RefreshAll()
		end)
	end

	local saveButton = SoftButton(editor)
	saveButton:SetSize(90, 22)
	saveButton:SetPoint("BOTTOMRIGHT", -12, 10)
	saveButton:SetText(L["Save tint"])
	saveButton:SetScript("OnClick", function()
		if not draft then return end
		local name = (nameBox:GetText() or ""):match("^%s*(.-)%s*$")
		local fields = { name = name ~= "" and name or L["My tint"], color = draft.color,
			color2 = draft.color2 or false, glow = draft.glow or nil }
		local key = draft.key
		if key then
			ns.UpdateMyTint(key, fields)
		else
			fields.color2 = draft.color2
			key = ns.AddMyTint(fields)
		end
		ns.GetDB().tintColor, ns.GetDB().tintColorOn = key, true
		draft = nil
		nameBox:ClearFocus()
		Changed()
	end)
	local cancelButton = SoftButton(editor)
	cancelButton:SetSize(80, 22)
	cancelButton:SetPoint("RIGHT", saveButton, "LEFT", -6, 0)
	cancelButton:SetText(CANCEL or L["Cancel"])
	cancelButton:SetScript("OnClick", function()
		draft = nil
		nameBox:ClearFocus()
		RefreshAll()
	end)
	local deleteButton = SoftButton(editor)
	deleteButton:SetSize(80, 22)
	deleteButton:SetPoint("BOTTOMLEFT", 12, 10)
	deleteButton:SetText(DELETE or L["Delete"])
	TipOn(deleteButton, L["Deletes this tint for good."])
	deleteButton:SetScript("OnClick", function()
		if draft and draft.key then ns.DeleteMyTint(draft.key) end
		draft = nil
		nameBox:ClearFocus()
		Changed()
	end)

	-- ── Strength: the Color tint's own (Color tint page) ──────────────────
	-- (A rounded top row since 2026-12-18, first on the page like the Zones page's: Strength at 14, -28.)
	local strength = Section(content, 60)
	RoundCard(strength, 10)
	sections[#sections + 1] = strength
	Own(strength, "look")
	local strengthSlider = kit.Slider(strength, "tintColorStrength", L["Strength"], 5, 100, 1, "%d%%", 100, function()
		ns.RefreshTint()
		UpdatePreview()
		RefreshAll()
	end)
	strengthSlider:SetWidth(300)
	strengthSlider:SetPoint("TOPLEFT", 14, -28)
	kit.Tooltip(strengthSlider, L["How strongly the color shows over the world."])

	-- ── Time of day: the look's time part (Time of day, Zone + time of day) ─
	local day = Section(content, 330)
	RoundCard(day, 10)
	sections[#sections + 1] = day
	Own(day, "time")
	local dayHead = Heading(kit, day, L["Time of day"], L["Click the bar to preview any hour."], 14)
	local clockGame = Chip(day, L["Game time"], 90)
	local clockLocal = Chip(day, L["My clock"], 90)
	clockLocal:SetPoint("TOPRIGHT", day, "TOPRIGHT", -14, -10)
	clockGame:SetPoint("RIGHT", clockLocal, "LEFT", -4, 0)
	TipOn(clockGame, L["Follows the game's own day and night."])
	TipOn(clockLocal, L["Follows your computer's clock."])
	clockGame:SetScript("OnClick", function() ns.GetDB().tintClock = "game"; Changed() end)
	clockLocal:SetScript("OnClick", function() ns.GetDB().tintClock = "local"; Changed() end)
	dayHead.note:SetPoint("RIGHT", clockGame, "LEFT", -8, 0) -- (stops short of the clock buttons)
	local BAR_W, BAR_H = PAGE_W - 28, 34
	local CELL_W = BAR_W / 24
	local bar = CreateFrame("Frame", nil, day)
	bar:SetSize(BAR_W, BAR_H)
	bar:SetPoint("TOPLEFT", 14, -66) -- (the arrow and its time pill sit above the bar: its top, 29 px over the bar, stays under the clock buttons' bottom, 32 px down)
	local cells = {}
	for hour = 0, 23 do
		local cell = CreateFrame("Button", nil, bar)
		cell:SetSize(CELL_W, BAR_H)
		cell:SetPoint("TOPLEFT", hour * CELL_W, 0)
		cell.fill = cell:CreateTexture(nil, "ARTWORK")
		cell.fill:SetAllPoints()
		cell.fill:SetTexture(WHITE)
		local glow = cell:CreateTexture(nil, "HIGHLIGHT")
		glow:SetAllPoints()
		glow:SetColorTexture(1, 1, 1, 0.25)
		cell.hour = hour
		TipOn(cell, function()
			return ("%02d:00 - %s"):format(hour, L[ns.GetTimeOfDayPhaseAt(hour)]) .. "\n" ..
				L["Click to preview the tint at this hour; click again to go back."]
		end)
		-- A click previews the hour; the same hour again goes back to the real time.
		cell:SetScript("OnClick", function(self)
			local db = ns.GetDB()
			db.tintPreviewHour = db.tintPreviewHour == self.hour and -1 or self.hour
			pickedPhase = nil -- (an hour, not a phase: none picked)
			Changed()
		end)
		cells[hour] = cell
	end
	-- (A rounded tray under the bar, 3 px bigger all round, in place of the square outline: the hours stay
	-- flat colors, so the tray's soft corners hold them.)
	local barTray = CreateFrame("Frame", nil, day)
	barTray:SetPoint("TOPLEFT", bar, "TOPLEFT", -3, 3)
	barTray:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 3, -3)
	barTray:SetFrameLevel(math.max(0, bar:GetFrameLevel() - 1))
	RoundCard(barTray, 6, { 0.05, 0.05, 0.06 })
	local marker = bar:CreateTexture(nil, "OVERLAY")
	marker:SetColorTexture(0.08, 0.06, 0, 1)
	marker:SetSize(3, BAR_H)
	local markerTop = bar:CreateTexture(nil, "OVERLAY")
	markerTop:SetColorTexture(1, 0.82, 0, 1)
	markerTop:SetSize(9, 4)
	markerTop:SetPoint("BOTTOM", marker, "TOP", 0, 0)
	for i, text in ipairs({ "00:00", "06:00", "12:00", "18:00", "24:00" }) do
		local fs = Text(day, ns.LOOK_DIM, text)
		local x = (i - 1) * BAR_W / 4
		if i == 1 then fs:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -3)
		elseif i == 5 then fs:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -3)
		else fs:SetPoint("TOP", bar, "BOTTOMLEFT", x, -3) end
	end
	local dayNow = Text(day, "GameFontHighlightSmall")
	dayNow:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -20)
	-- The real time, always (2026-12-18): a gold arrow over the bar with the time in a small pill on it. The
	-- marker above is the previewed hour, only while one is previewed.
	local nowArrow = CreateFrame("Frame", nil, day)
	nowArrow:SetSize(12, 10)
	nowArrow:SetFrameLevel(bar:GetFrameLevel() + 4)
	-- (The left list's own fold arrow, Textures/ListArrow.tga, a smooth gold triangle drawn at 32 px, turned
	-- down. The first tries, the scroll button's art and rows of gold pixels, drew a box and then jagged
	-- edges, 2026-12-18. Its tip is about 5.6 px under its center at this size, so the center sits that far
	-- above the frame's bottom, which is the point on the bar.)
	local arrowArt = nowArrow:CreateTexture(nil, "OVERLAY")
	arrowArt:SetTexture((ns.HELP_DISC:gsub("HelpDisc$", "ListArrow")))
	arrowArt:SetSize(18, 18)
	arrowArt:SetPoint("CENTER", nowArrow, "BOTTOM", 0, 5.6)
	arrowArt:SetRotation(-math.pi / 2)
	local nowPill = CreateFrame("Frame", nil, nowArrow)
	nowPill:SetSize(60, 16) -- (a width before it is dressed: its top and bottom lines, held left and right, were negative at width 0 and never drew in game, q8c2b 2026-12-18; PlaceNow sets the true one)
	nowPill:SetFrameLevel(nowArrow:GetFrameLevel() + 1)
	RoundCard(nowPill, 5, { 0.24, 0.2, 0.06 })
	nowPill:Ring(true)
	local nowWords = Text(nowPill, "GameFontNormalSmall")
	nowWords:SetPoint("CENTER")
	local lastNow
	local function PlaceNow()
		local db = ns.GetDB()
		if not db then return end
		local realHour, realMinute
		if db.tintClock == "local" then
			local now = date("*t")
			realHour, realMinute = now.hour, now.min
		else
			realHour, realMinute = GetGameTime()
		end
		realHour, realMinute = realHour or 0, realMinute or 0
		local stamp = (realHour * 60 + realMinute) * 2 + (db.tintClock == "local" and 1 or 0)
		if stamp == lastNow then return end -- (the same minute: nothing to move)
		lastNow = stamp
		local x = (realHour + realMinute / 60) * CELL_W
		nowArrow:ClearAllPoints()
		nowArrow:SetPoint("BOTTOM", bar, "TOPLEFT", x, 2)
		nowWords:SetText(L["Now %02d:%02d"]:format(realHour, realMinute))
		local half = math.ceil((tonumber(nowWords:GetStringWidth()) or 40) / 2) + 8
		nowPill:SetWidth(half * 2)
		-- (The pill stays inside the bar's width; the arrow keeps the true place.)
		local shift = math.max(half - x, 0) - math.max(x + half - BAR_W, 0)
		nowPill:ClearAllPoints()
		nowPill:SetPoint("BOTTOM", nowArrow, "TOP", shift, 1)
	end

	local phaseCards = {}
	local CARD_W = math.floor((BAR_W - 4 * GAP) / 5)
	for i, phase in ipairs(ns.GetTimePhases()) do
		local card = CreateFrame("Button", nil, day)
		card:SetSize(CARD_W, 54)
		card:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", (i - 1) * (CARD_W + GAP), -44)
		local glow = card:CreateTexture(nil, "HIGHLIGHT")
		glow:SetPoint("TOPLEFT", 3, -3)
		glow:SetPoint("BOTTOMRIGHT", -3, 3)
		glow:SetColorTexture(1, 1, 1, 0.08)
		-- (The phase's color: a band across the top of the rounded card.)
		card.swatch = Square(card, 20, 14, 4)
		card.swatch:SetPoint("TOPLEFT", 6, -6)
		card.swatch:SetPoint("TOPRIGHT", -6, -6)
		card.label = Text(card, ns.LOOK_TEXT, L[phase.name])
		card.label:SetPoint("TOPLEFT", card.swatch, "BOTTOMLEFT", 2, -5)
		card.sub = Text(card, ns.LOOK_DIM)
		card.sub:SetPoint("TOPLEFT", card.label, "BOTTOMLEFT", 0, -2)
		RoundCard(card, 6, { 0.05, 0.05, 0.06 })
		card.name, card.hour = phase.name, phase.hour
		TipOn(card, L["Click to change %s and see it; click again to go back."]:format(
			L[phase.name]))
		-- A click picks the phase and shows it; again (while shown), back to the real time.
		card:SetScript("OnClick", function(self)
			local db = ns.GetDB()
			if pickedPhase == self.name then
				pickedPhase, db.tintPreviewHour = nil, -1
			else
				pickedPhase = self.name
				db.tintPreviewHour = self.hour
			end
			Changed()
		end)
		phaseCards[i] = card
	end

	-- The picked phase's editor: a card under the phase cards, folded away (no card, no hint) until a phase is
	-- picked (2026-12-18).
	local phaseRow = CreateFrame("Frame", nil, day)
	phaseRow:SetSize(BAR_W, 58)
	phaseRow:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -108)
	RoundCard(phaseRow, 8, { 0.05, 0.05, 0.06 })
	phaseRow.recordAs = day.recordAs
	local phaseName = Text(phaseRow, "GameFontNormal")
	phaseName:SetPoint("LEFT", 14, 0)
	phaseName:SetWidth(90)
	local phaseSwatch = Swatch(phaseRow, 26)
	phaseSwatch:SetPoint("LEFT", 104, 0)
	TipOn(phaseSwatch, L["Click to choose this phase's color."])
	local function PhaseOf(name)
		for _, p in ipairs(ns.GetTimePhases()) do
			if p.name == name then return p end
		end
	end
	phaseSwatch:SetScript("OnClick", function()
		local phase = PhaseOf(pickedPhase)
		if not phase then return end
		local c = phase.color
		kit.OpenColorPicker(c[1], c[2], c[3], function(r, g, b)
			ns.SetTimePhaseColor(pickedPhase, { r, g, b })
			RefreshAll()
		end)
	end)
	local phaseSlider = kit.Slider(phaseRow, {
		noSettingId = true, -- (a time of day's: no one setting for /cine find)
		get = function() local p = PhaseOf(pickedPhase); return p and p.shown or 0.5 end,
		set = function(value) ns.SetTimePhaseShown(pickedPhase, value) end,
	}, L["Strength"], 0, 100, 5, "%d%%", 100, function()
		ns.RefreshTint()
		UpdatePreview()
	end)
	phaseSlider:SetWidth(200)
	phaseSlider:SetPoint("LEFT", phaseSwatch, "RIGHT", 22, -6) -- (its label sits above the track: the row is tall enough, q8d6c)
	local phaseReset = SoftButton(phaseRow)
	phaseReset:SetSize(80, 22)
	phaseReset:SetPoint("LEFT", phaseSlider, "RIGHT", 20, 0)
	phaseReset:SetText(L["Reset"])
	TipOn(phaseReset, L["Back to the built-in color and strength."])
	phaseReset:SetScript("OnClick", function()
		ns.SetTimePhaseColor(pickedPhase, nil)
		ns.SetTimePhaseStrength(pickedPhase, nil)
		Changed()
	end)
	-- (The day card ends under the phase editor: its Strength is the card under it, More the one after.)
	local DAY_H_CLOSED, DAY_H_OPEN = 66 + BAR_H + 44 + 54 + 14, 66 + BAR_H + 44 + 54 + 14 + 58 + 14
	day:SetHeight(DAY_H_CLOSED)

	-- ── Show in (Time of day page): where and when the tint shows ─────────
	-- (The tint effect's row, as its page had it: Always, Combat, Target, Location. It gates the
	-- zone and Color tint too: one effect.)
	-- (A drawer since 2026-12-18: closed, the top row's pill says Always or Set below; open, this section shows
	-- under the top row. The same row on the Zones page: one master for the tint.)
	local showIn = Section(content, 64) -- (the heading, the column labels and the one row: no empty space under it)
	sections[#sections + 1] = showIn
	Own(showIn, which == "zones" and "zones" or "time")
	showIn.wanted = false
	local showOpen = false
	local showHead = Heading(kit, showIn, L["Show in"])
	if which ~= "look" then
		ns.ShowTable(showIn, showHead, { opts = { quiet = true, cam = true, anyFight = true }, underHeader = true,
			ns.EffectShowRow("tint", L["Tint"], -- (UI/CardKit.lua)
				L["Shows the whole time in CineMode, including fights and the Calm Timer after them."], function()
					ns.letterboxDirty = true
					if ns.RefreshTint then ns.RefreshTint() end
				end) }, L["Tint"])
	end

	-- ── The top row (Time of day and Zones): Strength on the left, the Show in pill on the right ──
	local topRow = Section(content, 60)
	RoundCard(topRow, 10)
	sections[#sections + 1] = topRow
	Own(topRow, which == "zones" and "zones" or "time")
	local overall = kit.Slider(topRow, "tintStrength", L["Strength"], 5, 100, 1, "%d%%", 100, function()
		ns.RefreshTint()
		UpdatePreview()
		RefreshAll()
	end)
	overall:SetWidth(300)
	overall:SetPoint("TOPLEFT", 14, -28)
	kit.Tooltip(overall, L["How strongly the tint colors the world."])
	local showPill = SoftButton(topRow)
	showPill:SetSize(150, 24)
	showPill:SetPoint("TOPRIGHT", topRow, "TOPRIGHT", -14, -26)
	local pillArrow = showPill:CreateTexture(nil, "OVERLAY")
	pillArrow:SetSize(16, 16)
	pillArrow:SetPoint("RIGHT", showPill, "RIGHT", -4, 0)
	pillArrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up")
	pillArrow:SetTexCoord(0.2, 0.8, 0.25, 0.75)
	local pillWords = showPill:GetFontString()
	pillWords:ClearAllPoints()
	pillWords:SetPoint("LEFT", showPill, "LEFT", 10, 0)
	pillWords:SetPoint("RIGHT", pillArrow, "LEFT", -2, 0)
	pillWords:SetJustifyH("LEFT")
	pillWords:SetWordWrap(false)
	local showLabel = Text(topRow, "GameFontHighlightSmall", L["Show in"])
	showLabel:SetPoint("BOTTOMLEFT", showPill, "TOPLEFT", 2, 3)
	showLabel:SetTextColor(0.66, 0.63, 0.59)
	TipOn(showPill, L["Where and when the tint shows in CineMode. Click to change."])
	showPill:SetScript("OnClick", function()
		showOpen = not showOpen
		RefreshAll()
	end)

	-- ── More (Time of day page) ───────────────────────────────────────────

	-- More: the settings few change, folded away (a click on its title opens it).
	local timeMoreHead = Section(content, 24)
	sections[#sections + 1] = timeMoreHead
	Own(timeMoreHead, "time")
	local timeMore = Section(content, 14 + 3 * 46 + 2 * 30 + 6)
	RoundCard(timeMore, 10)
	sections[#sections + 1] = timeMore
	Own(timeMore, "time")
	local function MoreHead(head, body)
		local button = CreateFrame("Button", nil, head)
		button:SetPoint("TOPLEFT")
		button:SetSize(160, 24) -- (its own room: the head's width is the layout's, the Menu Lab saw "+ More" cut)
		button.words = Text(button, "GameFontNormal")
		button.words:SetPoint("LEFT", 2, 0)
		button.words:SetWidth(160) -- (the text has room: the Menu Lab saw "+ More" cut without a width)
		local glow = button:CreateTexture(nil, "HIGHLIGHT")
		glow:SetAllPoints()
		glow:SetColorTexture(1, 1, 1, 0.05)
		button:SetScript("OnClick", function()
			body.opened = not body.opened
			RefreshAll()
		end)
		head.button = button
		function head.Paint()
			button.words:SetText((body.opened and "- " or "+ ") .. L["More"])
			body.wanted = body.opened and true or false
			for _, follower in ipairs(head.followers or {}) do follower.wanted = body.wanted end
		end
	end
	MoreHead(timeMoreHead, timeMore)
	local function MoreSlider(parent, row, key, label, minV, maxV, step, fmt, tip)
		local slider = kit.Slider(parent, key, label, minV, maxV, step, fmt, 100, function() ns.RefreshTint() end)
		slider:SetWidth(300)
		slider:SetPoint("TOPLEFT", 14, -14 - (row - 1) * 46 - 18)
		kit.Tooltip(slider, tip)
		return slider
	end
	local function Off(value) return value == 0 and L["Off"] or ("%d%%"):format(value) end
	-- (No second "Time of day strength" here since 2026-12-18: the Strength in the top row is the one. The
	-- saved timeTintStrength still applies as it was.)
	MoreSlider(timeMore, 1, "tintFloor", L["Never darker than"], 0, 80, 5, Off,
		L["Stops the tint, with the weather's, going below this brightness, whatever the time and zone."])
	-- (All the way left is Off: tintDrift off, the amount kept for next time.)
	kit.RecordKey(timeMore, "tintDrift")
	kit.RecordKey(timeMore, "tintDriftAmount")
	local driftAmount = kit.Slider(timeMore, {
		key = "tintDriftAmount", -- (its id for /cine find)
		get = function()
			local db = ns.GetDB()
			return db.tintDrift and db.tintDriftAmount or 0
		end,
		set = function(value)
			local db = ns.GetDB()
			db.tintDrift = value > 0
			if value > 0 then db.tintDriftAmount = value end
		end,
	}, L["Drift amount"], 0, 15, 1, function(value)
		return value == 0 and L["Off"] or ("+/-%d%%"):format(value)
	end, 100, ns.RefreshTint)
	driftAmount:SetWidth(300)
	driftAmount:SetPoint("TOPLEFT", 14, -14 - 1 * 46 - 18)
	kit.Tooltip(driftAmount, L["Lets the tint's strength slowly drift up and down by this much."])
	MoreSlider(timeMore, 3, "mapDim", L["Dim the world map"], 0, 80, 5, Off,
		L["Darkens and tints the world map in CineMode so it doesn't flash bright."])
	local matchTint = kit.Check(timeMore, "mapDimFollowTint", L["Match the tint"],
		L["Dims the world map only as much as the tint is dark right now."], function(value)
			ns.GetDB().mapDimFollowTint = value
			ns.RefreshTint()
		end)
	matchTint:SetPoint("TOPLEFT", 12, -14 - 3 * 46 - 6)
	if not ns.isRetail then -- (retail's world shows the tint as it is)
		local boost = kit.Check(timeMore, "tintClassicBoost", L["Classic boost"],
			L["Makes the tint stronger on this client, whose brighter world shows it less."], function(value)
				ns.GetDB().tintClassicBoost = value
				ns.RefreshTint()
			end)
		boost:SetPoint("TOPLEFT", 12, -14 - 3 * 46 - 36)
	end

	-- ── Zone mood: the look's zone part, for where you're standing ────────
	-- Four rounded cards in one section: the place (name, mood, which part, the
	-- place picker), the mood choices, then Strength here and Look here side by side.
	-- (One card since 2026-12-18: the place, its Mood pill and Strength here on a row; the mood tiles are a
	-- drawer under them, shut until the pill is clicked.)
	local place = Section(content, 124)
	sections[#sections + 1] = place
	Own(place, "zones")
	local card = CreateFrame("Frame", nil, place)
	card:SetPoint("TOPLEFT", 0, 0)
	card:SetPoint("TOPRIGHT", 0, 0)
	card:SetHeight(124)
	card.recordAs = place.recordAs
	RoundCard(card, 10)
	local moodCard = CreateFrame("Frame", nil, card) -- (the drawer of mood tiles)
	moodCard:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -124)
	moodCard:SetPoint("TOPRIGHT", card, "TOPRIGHT", -14, -124)
	moodCard.recordAs = place.recordAs
	moodCard:Hide()
	local moodOpen = false
	local HALF_W = math.floor((PAGE_W - 8) / 2)
	-- (Under More, with the zone borders, holidays and places: a section of its own, shown when More is open.)
	local zonesMoreHead = Section(content, 24)
	sections[#sections + 1] = zonesMoreHead
	Own(zonesMoreHead, "zones")
	local hereRow = Section(content, 66)
	sections[#sections + 1] = hereRow
	Own(hereRow, "zones")
	zonesMoreHead.body = hereRow
	-- (Strength here moved up into the place's card; Look here is the one card left in More.)
	local lookCard = CreateFrame("Frame", nil, hereRow)
	lookCard:SetSize(HALF_W, 66)
	lookCard:SetPoint("TOPLEFT", hereRow, "TOPLEFT", 0, 0)
	lookCard.recordAs = hereRow.recordAs
	RoundCard(lookCard, 10)
	-- (2026-12-18: the place card is a Place pill with a searchable drawer, then a Zone row and, inside a
	-- subzone, a Subzone row; each row has its own Mood pill and Strength here.)
	local placeOpen, placeUnfolded, placeFilter = false, {}, ""
	local PLACE_ROWS, PLACE_ROW_H = 9, 20
	local PLACE_DRAWER_H = 6 + 26 + 6 + PLACE_ROWS * PLACE_ROW_H + 6
	local tiers = {} -- "zone" and "area": { kind, name, pill, dot, slider, reset }

	-- What the choices below change: where you stand (the zone, or the area
	-- you're in), or another place picked from the list (editing: its name).
	local target = "zone"
	local function TargetName()
		if editing then return editing end
		local area = ns.GetAreaTintInfo()
		if target == "area" and area then return area end
		return GetRealZoneText() or ""
	end
	local function TargetColor()
		if editing then
			local _, _, _, color = ns.GetZoneTintInfo(editing)
			return color
		end
		local area, _, _, areaColor = ns.GetAreaTintInfo()
		if target == "area" and area then return areaColor end
		local _, _, _, color = ns.GetZoneTintInfo()
		return color
	end
	-- Edit a place: where you stand when it's your zone or area, else that place.
	local function Edit(name)
		local area = ns.GetAreaTintInfo()
		if name == nil or name == GetRealZoneText() then
			editing, target = nil, "zone"
		elseif name == area then
			editing, target = nil, "area"
		else
			editing = name
		end
		placeOpen = false
		kit.Refresh()
	end
	local function ChangedPlaces()
		local db, list, listed = ns.GetDB(), {}, {}
		-- (The menu is first built with the page, before the saved settings
		-- are loaded: nothing changed yet then. It errored each login.)
		if not db then return list end
		for _, source in ipairs({ db.zoneTints or {}, db.zoneTintStrength or {}, db.zonePresets or {} }) do
			for zone in pairs(source) do
				if not listed[zone] then
					listed[zone] = true
					list[#list + 1] = zone
				end
			end
		end
		table.sort(list)
		return list
	end
	-- A pill for the card: a soft button with a color dot at its left and a drop arrow at its right.
	local function PillButton(parent, width)
		local pill = SoftButton(parent)
		pill:SetSize(width, 26)
		local arrow = pill:CreateTexture(nil, "OVERLAY")
		arrow:SetSize(16, 16)
		arrow:SetPoint("RIGHT", pill, "RIGHT", -4, 0)
		arrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up")
		arrow:SetTexCoord(0.2, 0.8, 0.25, 0.75)
		local dot = Square(pill, 14, 14, 3)
		dot:SetPoint("LEFT", 8, 0)
		local words = pill:GetFontString()
		words:ClearAllPoints()
		words:SetPoint("LEFT", dot, "RIGHT", 6, 0)
		words:SetPoint("RIGHT", arrow, "LEFT", -2, 0)
		words:SetJustifyH("LEFT")
		words:SetWordWrap(false)
		pill.dot = dot
		return pill
	end
	-- The Place pill and its drawer: a search box; with nothing typed, Where you are, the places you've
	-- changed, then the zones in groups by mood (each folded); typed words list every match.
	local placeLabel = Text(card, "GameFontHighlightSmall", L["Place"])
	placeLabel:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -10)
	placeLabel:SetTextColor(0.66, 0.63, 0.59)
	local placePill = PillButton(card, 240)
	placePill:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -26)
	placePill.isPlacePill = true -- (for the tests)
	TipOn(placePill, L["Edit another place's mood without going there."])
	local placeTrail = Text(card, "GameFontHighlightSmall")
	-- (Top corners and the pill's height, not LEFT / RIGHT to two frames: their two centers disagreed and the
	-- Menu Lab drew the line on the Zone row's Mood pill, 2026-12-18.)
	placeTrail:SetPoint("TOPLEFT", placePill, "TOPRIGHT", 12, 0)
	placeTrail:SetPoint("TOPRIGHT", card, "TOPRIGHT", -14, -26)
	placeTrail:SetHeight(26)
	placeTrail:SetJustifyV("MIDDLE")
	placeTrail:SetJustifyH("RIGHT")
	placeTrail:SetWordWrap(false)
	placeTrail:SetTextColor(0.66, 0.63, 0.59)
	local placeDrawer = CreateFrame("Frame", nil, card)
	placeDrawer:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -58)
	placeDrawer:SetPoint("TOPRIGHT", card, "TOPRIGHT", -14, -58)
	placeDrawer:SetHeight(PLACE_DRAWER_H)
	placeDrawer.recordAs = place.recordAs
	placeDrawer:EnableMouseWheel(true)
	placeDrawer:Hide()
	RoundCard(placeDrawer, 8, { 0.07, 0.065, 0.06 })
	local placeScroll, placeEntries = 0, {}
	local placeRowsUI = {}
	local PaintPlaceList
	local okSearch, placeSearch = pcall(CreateFrame, "EditBox", nil, placeDrawer, "SearchBoxTemplate")
	if not okSearch or not placeSearch then
		placeSearch = ns.SkinEditBox(CreateFrame("EditBox", nil, placeDrawer, "InputBoxTemplate"))
	end
	placeSearch:SetHeight(22)
	placeSearch:SetPoint("TOPLEFT", placeDrawer, "TOPLEFT", 10, -6)
	placeSearch:SetPoint("TOPRIGHT", placeDrawer, "TOPRIGHT", -8, -6)
	placeSearch:SetAutoFocus(false)
	placeSearch.searchSkip = true
	if placeSearch.Instructions then placeSearch.Instructions:SetText(L["Search zones and places..."]) end
	placeSearch:HookScript("OnTextChanged", function(self)
		placeFilter = (self:GetText() or ""):match("^%s*(.-)%s*$")
		placeScroll = 0
		if PaintPlaceList then PaintPlaceList() end
	end)
	placeSearch:SetScript("OnEscapePressed", function(self)
		self:SetText("")
		self:ClearFocus()
	end)
	placeSearch:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	-- (The game's own filler zones, left out of the list.)
	local function RealZone(name)
		return not name:find("^%*%*%*") and not name:lower():find("unused", 1, true)
	end
	local function PlaceEntry(name, head)
		local _, label, _, color = ns.GetZoneTintInfo(name)
		return { text = name, name = name, right = label, color = color, head = head }
	end
	local function BuildPlaceEntries()
		local list, query = {}, placeFilter:lower()
		local hereZone, _, _, hereColor = ns.GetZoneTintInfo()
		local area = ns.GetAreaTintInfo()
		if query == "" then
			list[#list + 1] = { text = L["Where you are"], name = false, right = area or hereZone, color = hereColor,
				on = editing == nil }
			local changed = ChangedPlaces()
			if #changed > 0 then
				list[#list + 1] = { text = L["Places you've changed"] .. " (" .. #changed .. ")", head = true }
				for _, name in ipairs(changed) do list[#list + 1] = PlaceEntry(name) end
			end
			list[#list + 1] = { text = L["Zones"], head = true }
			local byMood = {}
			for _, zone in ipairs(ns.GetMoodZones()) do
				if RealZone(zone.name) then
					byMood[zone.mood] = byMood[zone.mood] or {}
					table.insert(byMood[zone.mood], zone.name)
				end
			end
			for _, mood in ipairs(ns.GetZoneMoods()) do
				local zones = byMood[mood.key]
				if zones then
					local open = placeUnfolded[mood.key]
					list[#list + 1] = { text = (open and "- " or "+ ") .. mood.label .. "  |cff8a8478" .. #zones .. "|r",
						fold = mood.key, color = mood.color }
					if open then
						for _, name in ipairs(zones) do
							local row = PlaceEntry(name)
							row.indent = true
							list[#list + 1] = row
						end
					end
				end
			end
		else
			local seen = {}
			local function Add(name)
				if name and name ~= "" and not seen[name] and name:lower():find(query, 1, true) then
					seen[name] = true
					list[#list + 1] = PlaceEntry(name)
				end
			end
			Add(area)
			Add(hereZone)
			for _, name in ipairs(ChangedPlaces()) do Add(name) end
			for _, zone in ipairs(ns.GetMoodZones()) do
				if RealZone(zone.name) then Add(zone.name) end
			end
			if #list == 0 then list[1] = { text = L["Nothing matches."], head = true } end
		end
		for _, entry in ipairs(list) do
			if entry.name and editing == entry.name then entry.on = true end
		end
		return list
	end
	for i = 1, PLACE_ROWS do
		local row = CreateFrame("Button", nil, placeDrawer)
		row:SetHeight(PLACE_ROW_H)
		row:SetPoint("TOPLEFT", placeDrawer, "TOPLEFT", 8, -(38 + (i - 1) * PLACE_ROW_H))
		row:SetPoint("TOPRIGHT", placeDrawer, "TOPRIGHT", -8, -(38 + (i - 1) * PLACE_ROW_H))
		row.recordAs = place.recordAs
		local glow = row:CreateTexture(nil, "HIGHLIGHT")
		glow:SetAllPoints()
		glow:SetColorTexture(1, 1, 1, 0.07)
		row.dot = Square(row, 10, 10, 2)
		row.dot:SetPoint("LEFT", 6, 0)
		row.words = Text(row, ns.LOOK_TEXT, "")
		row.words:SetPoint("LEFT", row.dot, "RIGHT", 8, 0)
		row.words:SetJustifyH("LEFT")
		row.words:SetWordWrap(false)
		row.right = Text(row, "GameFontHighlightSmall", "")
		row.right:SetPoint("RIGHT", -6, 0)
		row.right:SetJustifyH("RIGHT")
		row.right:SetTextColor(0.66, 0.63, 0.59)
		row.right:SetWidth(150)
		row.words:SetPoint("RIGHT", row.right, "LEFT", -6, 0)
		row:SetScript("OnClick", function(self)
			local entry = self.entry
			if not entry or entry.head then return end
			if entry.fold then
				placeUnfolded[entry.fold] = not placeUnfolded[entry.fold] or nil
				kit.Refresh()
			else
				Edit(entry.name or nil)
			end
		end)
		placeRowsUI[i] = row
	end
	PaintPlaceList = function()
		placeEntries = BuildPlaceEntries()
		placeScroll = math.max(0, math.min(placeScroll, #placeEntries - PLACE_ROWS))
		for i, row in ipairs(placeRowsUI) do
			local entry = placeEntries[i + placeScroll]
			row.entry = entry
			if entry then
				local color = entry.on and "|cffffd100" or (entry.head and "|cffe0b050" or "")
				row.words:SetText(color .. (entry.indent and "   " or "") .. entry.text .. (color ~= "" and "|r" or ""))
				row.right:SetText(entry.right or "")
				row.dot:SetShown(entry.color ~= nil)
				if entry.color then row.dot:SetColor(entry.color) end
				row:Show()
				row:SetEnabled(not entry.head)
			else
				row:Hide()
			end
		end
	end
	placeDrawer:SetScript("OnMouseWheel", function(_, delta)
		placeScroll = placeScroll - delta * 3
		PaintPlaceList()
	end)
	placePill:SetScript("OnClick", function()
		placeOpen = not placeOpen
		placeSearch:SetText("")
		placeScroll = 0
		kit.Refresh()
	end)

	local function SetHere(value)
		local name = TargetName()
		if name ~= "" then
			ns.SetZoneTint(name, value)
			Changed()
		end
	end
	-- (An empty label: the anchor the chips below hang from, under the heading.)
	local moodLabel = Text(moodCard, "GameFontHighlightSmall", "")
	moodLabel:SetPoint("TOPLEFT", 0, 0)
	local moodChips = {}
	local MOOD_ACROSS = 4 -- (5 cut "Swamp and jungle": the Menu Lab, 2026-12-18, seen once the tab was its own page)
	local MOOD_W = math.floor((PAGE_W - 28 - (MOOD_ACROSS - 1) * 4) / MOOD_ACROSS)
	for i, mood in ipairs(ns.GetZoneMoods()) do
		local chip = CreateFrame("Button", nil, moodCard)
		chip:SetSize(MOOD_W, 24)
		-- (After the two tiles in front, Built-in and No tint here.)
		local col, row = (i + 1) % MOOD_ACROSS, math.floor((i + 1) / MOOD_ACROSS)
		chip:SetPoint("TOPLEFT", moodLabel, "BOTTOMLEFT", col * (MOOD_W + 4), -2 - row * 30)
		-- (A rounded square with a light edge, so a white one reads as a color.)
		local dot = Square(chip, 14, 14, 4)
		dot:SetPoint("LEFT", 5, 0)
		dot:SetColor(mood.color)
		local words = Text(chip, ns.LOOK_TEXT, mood.label)
		words:SetPoint("LEFT", dot, "RIGHT", 5, 0)
		words:SetPoint("RIGHT", -2, 0)
		words:SetWordWrap(false)
		local glow = chip:CreateTexture(nil, "HIGHLIGHT")
		glow:SetPoint("TOPLEFT", 3, -3)
		glow:SetPoint("BOTTOMRIGHT", -3, 3)
		glow:SetColorTexture(1, 1, 1, 0.08)
		RoundCard(chip, 6, { 0.05, 0.05, 0.06 })
		chip.key = mood.key
		chip:SetScript("OnClick", function(self) SetHere(self.key) end)
		moodChips[i] = chip
	end
	-- (The drawer's tiles: Built-in and No tint here first, then the moods, then Any color... last; the lit one is in use.)
	local moodRows = math.ceil((#moodChips + 3) / MOOD_ACROSS)
	local MOOD_DRAWER_H = 2 + moodRows * 30
	local function GridSpot(button, index)
		button:SetSize(MOOD_W, 24)
		button:SetPoint("TOPLEFT", moodLabel, "BOTTOMLEFT", (index % MOOD_ACROSS) * (MOOD_W + 4),
			-2 - math.floor(index / MOOD_ACROSS) * 30)
	end
	local anyColor = SoftButton(moodCard)
	GridSpot(anyColor, #moodChips + 2)
	anyColor:SetText(L["Any color..."])
	local noTint = SoftButton(moodCard)
	GridSpot(noTint, 1)
	noTint:SetText(L["No tint here"])
	noTint:SetScript("OnClick", function() SetHere("none") end)
	local builtIn = SoftButton(moodCard)
	GridSpot(builtIn, 0)
	builtIn:SetText(L["Built-in mood"])
	TipOn(builtIn, L["Back to the mood Cinematic gives this place."])
	builtIn:SetScript("OnClick", function() SetHere(nil) end)
	TipOn(anyColor, L["Choose your own color for this place."])
	anyColor:SetScript("OnClick", function()
		local name = TargetName()
		if name == "" then return end
		local color = TargetColor()
		kit.OpenColorPicker(color[1], color[2], color[3], function(r, g, b)
			ns.SetZoneTint(name, { r, g, b })
			Changed()
		end)
	end)

	-- The Mood pill: the place's mood now, its color in a dot; a click opens the tiles under it.
	-- The rows: Zone (or the place picked from the list), then Subzone inside one. Each has its own name,
	-- Mood pill (its color in a dot; a click opens the mood tiles for that row), Strength here and a Reset.
	local TIER_H = 56
	local function TierName(level)
		if level == "area" then return (ns.GetAreaTintInfo()) or "" end
		return editing or GetRealZoneText() or ""
	end
	local function TierStrength(level)
		if level == "area" then
			local _, _, _, _, areaStrength, _, areaOwn = ns.GetAreaTintInfo()
			return areaStrength or 1, areaOwn
		end
		return ns.GetZoneTintStrength(TierName("zone"))
	end
	local function MakeTier(level)
		local tier = { which = level }
		tier.kind = Text(card, "GameFontHighlightSmall", "")
		tier.kind:SetTextColor(0.66, 0.63, 0.59)
		tier.name = Text(card, "GameFontNormal", "")
		tier.name:SetWidth(122)
		tier.name:SetJustifyH("LEFT")
		tier.name:SetWordWrap(false)
		tier.pill = PillButton(card, 240) -- (196 cut "Built-in mood: Swamp and jungle" after "Built-"; seen in game, 2026-12-18)
		tier.pill.isMoodPill = true -- (for the tests)
		tier.pill.which = level
		TipOn(tier.pill, L["Pick this place's mood. Click to open the moods."])
		tier.pill:SetScript("OnClick", function()
			if moodOpen and target == level then
				moodOpen = false
			else
				moodOpen, target = true, level
			end
			kit.Refresh()
		end)
		tier.slider = kit.Slider(card, {
			noSettingId = true, -- (a zone's: no one setting for /cine find)
			get = function() return (TierStrength(level)) end,
			set = function(value)
				local name = TierName(level)
				if name ~= "" then ns.SetZoneTintStrength(name, value) end
			end,
		}, L["Strength here"], 0, 100, 5, "%d%%", 100, function()
			ns.RefreshTint()
			UpdatePreview()
		end)
		tier.slider:SetWidth(130)
		kit.Tooltip(tier.slider, L["How strong the zone looks are in this place."])
		-- (Back to the main Strength: shown only while this row has its own.)
		tier.reset = SoftButton(card)
		tier.reset:SetSize(46, 20)
		tier.reset:SetText(L["Reset"])
		TipOn(tier.reset, L["Back to the main Strength in this place."])
		tier.reset:SetScript("OnClick", function()
			local name = TierName(level)
			if name ~= "" then ns.SetZoneTintStrength(name, nil) end
			Changed()
		end)
		tiers[level] = tier
		return tier
	end
	MakeTier("zone")
	MakeTier("area")
	-- The card top to bottom: the Place pill (and its drawer, when open), the shown rows, the mood tiles.
	local function LayoutPlace()
		local y = 62
		placeDrawer:SetShown(placeOpen)
		if placeOpen then y = y + PLACE_DRAWER_H + 8 end
		for _, level in ipairs({ "zone", "area" }) do
			local tier = tiers[level]
			for _, part in ipairs({ tier.kind, tier.name, tier.pill, tier.slider, tier.reset }) do
				part:ClearAllPoints()
				part:SetShown(tier.shown and true or false)
			end
			if tier.shown then
				tier.kind:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -(y + 6))
				tier.name:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -(y + 24))
				tier.pill:SetPoint("TOPLEFT", card, "TOPLEFT", 146, -(y + 18))
				-- (The slider's own top sits 26 above where it draws its bar: seen in game, 2026-12-18; the bar lines
				-- up with the Mood pill's middle.)
				tier.slider:SetPoint("TOPLEFT", card, "TOPLEFT", 396, -(y + 28))
				tier.reset:SetPoint("TOPRIGHT", card, "TOPRIGHT", -14, -(y + 21))
				tier.reset:SetShown(tier.ownStrength and true or false)
				y = y + TIER_H
			end
		end
		local height = y + 10
		moodCard:ClearAllPoints()
		moodCard:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -height)
		moodCard:SetPoint("TOPRIGHT", card, "TOPRIGHT", -14, -height)
		moodCard:SetHeight(MOOD_DRAWER_H)
		moodCard:SetShown(moodOpen)
		if moodOpen then height = height + MOOD_DRAWER_H + 12 end
		card:SetHeight(height)
		place:SetHeight(height)
	end

	-- Another look in this place (left out on clients without the menu).
	local lookHere
	local ok, dropdown = ns.MenuDropdown(lookCard)
	if ok and dropdown and dropdown.SetupMenu then
		lookHere = dropdown
		lookHere:SetWidth(lookCard:GetWidth() - 28)
		lookHere:SetPoint("TOPLEFT", lookCard, "TOPLEFT", 14, -34)
		lookHere:SetupMenu(function(_, root)
			local function current() return ns.GetZonePreset(TargetName()) end
			local function set(value)
				local name = TargetName()
				if name ~= "" then
					ns.SetZonePreset(name, value)
					Changed()
				end
			end
			local isArea = target == "area" and ns.GetAreaTintInfo()
			root:CreateRadio(isArea and L["Same as the zone"] or L["Same as everywhere"],
				function() return current() == nil end, function() set(nil) end)
			for _, key in ipairs(LIVING) do
				root:CreateRadio(presetInfo[key].label, function() return current() == key end, function() set(key) end)
			end
			for _, key in ipairs(FIXED) do
				root:CreateRadio(presetInfo[key].label, function() return current() == key end, function() set(key) end)
			end
			for _, mine in ipairs(ns.GetMyTints()) do
				root:CreateRadio(mine.name or "?", function() return current() == mine.key end,
					function() set(mine.key) end)
			end
		end)
		local lookLabel = Text(lookCard, "GameFontHighlightSmall", L["Look here"])
		lookLabel:SetPoint("BOTTOMLEFT", lookHere, "TOPLEFT", 2, 3)
		lookLabel:SetTextColor(0.66, 0.63, 0.59)
		TipOn(lookHere, L["A look of its own for this place, used instead of your main look."])
	end
	tiers.zone.shown = true
	LayoutPlace()

	-- ── At zone borders: how one zone's mood gives way to the next ────────
	local borders = Section(content, 30 + 3 * 46 + 6)
	RoundCard(borders, 10)
	sections[#sections + 1] = borders
	Own(borders, "zones")
	Heading(kit, borders, L["At zone borders"], nil, 14)
	for i, spec in ipairs({
		{ "zoneFadeTime", L["Fade time"], 0.5, 10, 0.5, L["%.1f sec"],
			L["How long one zone's mood takes to fade out and the next to fade in."] },
		{ "zoneGapFlying", L["Pause between tints when flying"], 0, 20, 1, L["%d sec"],
			L["An untinted gap between two zones' moods while you're flying."] },
		{ "zoneGapTime", L["Pause between tints on the ground"], 0, 10, 0.5, L["%.1f sec"],
			L["The same pause when you cross a border on foot or riding."] },
	}) do
		local slider = kit.Slider(borders, spec[1], spec[2], spec[3], spec[4], spec[5], spec[6])
		slider:SetWidth(300)
		slider:SetPoint("TOPLEFT", 14, -48 - (i - 1) * 46)
		kit.Tooltip(slider, spec[7])
	end

	-- ── Holidays (holidayMoods, Atmosphere/Holidays.lua) ──────────────────
	local holidays = Section(content, 84)
	RoundCard(holidays, 10)
	sections[#sections + 1] = holidays
	Own(holidays, "zones")
	Heading(kit, holidays, L["Holidays"], nil, 14)
	local holidayCheck = kit.Check(holidays, "holidayMoods", L["Holiday moods"],
		L["During a holiday such as the Feast of Winter Veil, capital cities' color leans toward the holiday's, " ..
			"and the time of day under the zone's name says which holiday it is. A city with its own color keeps it."],
		function(value)
			ns.GetDB().holidayMoods = value
			if ns.RefreshHolidays then ns.RefreshHolidays() end
			Changed()
		end)
	holidayCheck:SetPoint("TOPLEFT", 12, -40)
	local holidayNow = Text(holidays, "GameFontHighlightSmall")
	holidayNow:SetPoint("TOPLEFT", holidayCheck, "BOTTOMLEFT", 4, -2)
	holidayNow:SetTextColor(0.66, 0.63, 0.59)
	-- (Moods count only with the page's look on: ns.HolidayMoodsOn, Enable Style
	-- and this page's switch. Till 2026-12-10 it read the tick alone: "No holiday
	-- today." with the page off, the holiday not shown.)
	local function RefreshHolidays(db)
		local on = db.holidayMoods and (not ns.HolidayMoodsOn or ns.HolidayMoodsOn())
		local name = on and ns.HolidayNow and ns.HolidayNow()
		holidayNow:SetText(name and L["On now: %s"]:format(name) or
			(on and L["No holiday today."] or L["Off."]))
	end

	-- ── Places you've changed ─────────────────────────────────────────────
	local places = Section(content, 70)
	RoundCard(places, 10)
	sections[#sections + 1] = places
	Own(places, "zones")
	local placesHead = Heading(kit, places, L["Places you've changed"], nil, 14)
	local MAX_ROWS = 15
	local placeRows = {}
	for i = 1, MAX_ROWS do
		local row = CreateFrame("Frame", nil, places)
		row:SetSize(PAGE_W - 24, 24)
		row:SetPoint("TOPLEFT", 12, -38 - (i - 1) * 24)
		local stripe = row:CreateTexture(nil, "BACKGROUND")
		stripe:SetAllPoints()
		stripe:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.02 or 0.045)
		row.swatch = Square(row, 14, 14, 4)
		row.swatch:SetPoint("LEFT", 8, 0)
		row.name = Text(row, "GameFontHighlightSmall")
		row.name:SetPoint("LEFT", row.swatch, "RIGHT", 8, 0)
		row.name:SetWidth(170)
		row.name:SetWordWrap(false)
		row.desc = Text(row, ns.LOOK_DIM)
		row.desc:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
		row.desc:SetPoint("RIGHT", row, "RIGHT", -140, 0)
		row.desc:SetWordWrap(false)
		row.stripe = stripe
		row.edit = SoftButton(row)
		row.edit:SetSize(56, 20)
		row.edit:SetPoint("RIGHT", -76, 0)
		row.edit:SetText(L["Edit"])
		TipOn(row.edit, L["Loads this place into the editor above, wherever you are."])
		row.edit:SetScript("OnClick", function() if row.zone then Edit(row.zone) end end)
		row.reset = SoftButton(row)
		row.reset:SetSize(66, 20)
		row.reset:SetPoint("RIGHT", -4, 0)
		row.reset:SetText(L["Reset"])
		row.reset:SetScript("OnClick", function()
			if row.zone then
				ns.SetZoneTint(row.zone, nil)
				ns.SetZoneTintStrength(row.zone, nil)
				ns.SetZonePreset(row.zone, nil)
				Changed()
			end
		end)
		row:Hide()
		placeRows[i] = row
	end
	local placesMore = Text(places, "GameFontHighlightSmall")
	-- (The Zones page's More: the Strength here and Look here cards, the borders, holidays and the places.)
	zonesMoreHead.followers = { borders, holidays, places }
	MoreHead(zonesMoreHead, hereRow)

	-- ── Refreshing ────────────────────────────────────────────────────────
	local function PaintTile(tile, key)
		local top, bottom, mode = ns.GetTintPictureColors(key)
		local db = ns.GetDB()
		local shown = math.max(math.min(1, db.tintColorStrength or 1), 0.8)
		tile.scene:Tint(top, bottom, mode, top and shown)
	end

	local function DraftColors()
		local function shade(c)
			if not draft.glow then return c end
			return { c[1] * 0.35, c[2] * 0.35, c[3] * 0.35 }
		end
		return shade(draft.color), shade(draft.color2 or draft.color), draft.glow and "ADD" or "MOD"
	end

	local function Mul(a, b) return { a[1] * b[1], a[2] * b[2], a[3] * b[3] } end

	-- What the preview and the line under it show: the place being edited on
	-- the Zones tab, else where you stand. Returns the look there, the
	-- place's zone color, its strength for the zone looks (another place's),
	-- how the zone part reads, whether it's another place, and whether the
	-- look is the place's own.
	local function Shown()
		local db = ns.GetDB()
		-- (The Time of day switch is the tint effect's own: off, nothing draws, so the look shown is None.)
		local off = db.tintPage == false
		if editing and tab == "zones" then
			local _, label, _, color = ns.GetZoneTintInfo(editing)
			return off and "none" or ns.FilterTintPreset(ns.GetZonePreset(editing) or db.tintPreset), color, (ns.GetZoneTintStrength(editing)),
				label .. " (" .. editing .. ")", true, ns.GetZonePreset(editing) ~= nil
		end
		local here, from = ns.GetTintPresetHere()
		local area, areaLabel, areaOwn = ns.GetAreaTintInfo()
		local zone, label = ns.GetZoneTintInfo()
		return off and "none" or here or ns.FilterTintPreset(db.tintPreset), (ns.GetTintPictureColors("zone")), nil,
			(areaOwn and areaLabel or label) .. " (" .. (areaOwn and area or zone) .. ")", false, from ~= nil
	end

	UpdatePreview = function()
		local db = ns.GetDB()
		if not db then return end
		if draft then
			local top, bottom, mode = DraftColors()
			scene:Tint(top, bottom, mode, math.min(1, db.tintStrength or 1))
			return
		end
		if tab == "look" then
			-- (The Color tint page: the color alone, as it's drawn at its own strength.)
			local top, bottom, mode = ns.GetTintPictureColors(hoverKey or db.tintColor)
			scene:Tint(top, bottom, mode, top and math.min(1, db.tintColorStrength or 1))
			return
		end
		local key, zoneColor, zoneStrength, _, other = Shown()
		key = hoverKey or key
		local top, bottom, mode, shown
		if other and ZONE_LOOKS[key] then
			-- (Another place: its own mood and strength, with the time of day as it is now.)
			top = zoneColor
			if key == "zonetime" then top = Mul(zoneColor, (ns.GetTintPictureColors("timeofday"))) end
			bottom, mode, shown = top, "MOD", math.min(1, zoneStrength or db.tintStrength or 1)
		else
			top, bottom, mode = ns.GetTintPictureColors(key)
			shown = top and math.min(1, ns.GetTintStrengthFor(key) or 1)
		end
		-- (The Color tint over it, when it's on: both multiply, so the two colors as drawn, multiplied.)
		local colorTop, colorBottom, colorMode = nil, nil, nil
		-- (The Time of day switch is the tint effect's own: off, the Color tint isn't drawn either.)
		if db.tintColorOn and db.tintPage ~= false then colorTop, colorBottom, colorMode = ns.GetTintPictureColors(db.tintColor) end
		if colorTop and colorMode ~= "ADD" and (not top or mode ~= "ADD") then
			local colorShown = math.min(1, db.tintColorStrength or 1)
			if not top then
				top, bottom, mode, shown = colorTop, colorBottom, colorMode, colorShown
			else
				local a, b = Grade(top, shown or 0, "MOD"), Grade(bottom or top, shown or 0, "MOD")
				local c, d = Grade(colorTop, colorShown, "MOD"), Grade(colorBottom or colorTop, colorShown, "MOD")
				top, bottom, mode, shown = Mul(a, c), Mul(b, d), "MOD", 1
			end
		end
		scene:Tint(top, bottom, mode, shown)
	end

	local function StatusText(key, own, other)
		local look = "|cffffd100" .. ns.GetTintPresetLabel(key) .. "|r"
		local text = other and L["In %s: %s"]:format(editing, look) or L["Right now: %s"]:format(look)
		if own then
			text = text .. " " .. L["(this place's own look)"]
		end
		-- (The Time of day switch is the tint's own, so on the Zones page nothing shows while it is off: say why.)
		if tab == "zones" and ns.GetDB().tintPage == false then
			text = text .. " " .. L["(Time of day is off: no tint shows)"]
		end
		return text
	end

	-- The recipe line: each part the look uses, its color and what it is now.
	local function ShowPart(part, op, color, name, value)
		part.op:SetText(op or "")
		if color then
			part.swatch:SetColor(color)
		end
		part.swatch:SetShown(color ~= nil)
		part.text:SetText("|cffffd100" .. name .. "|r" .. (value and ("  " .. value) or ""))
		part.text:SetWidth(0) -- (its own width again: ChainParts may have cut it)
		part.pill:SetWidth(math.ceil(part.text:GetStringWidth()) + 36) -- (6 + dot 16 + 6 before the text, 8 after)
		part.pill:Show()
		part.op:Show()
		part.text:Show()
	end
	local function HidePart(part)
		part.pill:Hide()
		part.op:Hide()
		part.swatch:Hide()
		part.text:Hide()
	end
	-- The parts the look uses: Zone mood × Time of day × Color tint = what you see. (Not on the Color tint
	-- page: its picture is the color alone.)
	function RefreshRecipe(db, key, zoneColor, zoneValue)
		local usesZone, usesTime = ZONE_LOOKS[key], TIME_LOOKS[key]
		local usesColor = db.tintColorOn and db.tintPage ~= false and ns.GetTintPictureColors(db.tintColor) and true or false
		if tab == "look" then usesZone, usesTime, usesColor = false, false, false end
		local list, product = {}, nil
		local function Add(part, color, name, value)
			-- (All three inputs and the result: the names alone, the card is not wide enough for each one's value too.)
			if usesZone and usesTime and usesColor then value = nil end
			list[#list + 1] = part
			ShowPart(part, #list > 1 and "×" or nil, color, name, value)
			product = product and Mul(product, color) or color
		end
		HidePart(zonePart)
		HidePart(timePart)
		HidePart(colorPart)
		HidePart(resultPart)
		if usesZone then Add(zonePart, zoneColor, L["Zone mood"], zoneValue) end
		if usesTime then
			local phase, hour, minute = ns.GetTimeOfDayInfo()
			local timeValue
			if (db.tintPreviewHour or -1) >= 0 then
				timeValue = L[phase] .. (" (%02d:00, %s)"):format(hour, L["preview"])
			else
				timeValue = L[phase] .. (" (%02d:%02d)"):format(hour, minute)
			end
			Add(timePart, (ns.GetTintPictureColors("timeofday")), L["Time of day"], timeValue)
		end
		if usesColor then
			Add(colorPart, (ns.GetTintPictureColors(db.tintColor)), L["Color tint"], ns.GetTintPresetLabel(db.tintColor))
		end
		-- (Not on the Zones page: the strip of parts is left out there, 2026-12-18.)
		local showRecipe = #list > 0 and tab ~= "zones"
		recipe:SetShown(showRecipe)
		preview:SetHeight(showRecipe and 124 or 94)
		if not showRecipe then return end
		if #list > 1 then
			list[#list + 1] = resultPart
			ShowPart(resultPart, "=", product, L["what you see"])
		end
		ChainParts(list)
	end

	local function RefreshLooks(db)
		for _, tile in ipairs(tiles) do
			PaintTile(tile, tile.key)
			tile:Ring(not draft and db.tintColorOn and db.tintColor == tile.key)
		end
		local mine = ns.GetMyTints()
		local across = 7
		local function Place(frame, slot)
			local col, row = (slot - 1) % across, math.floor((slot - 1) / across)
			frame:ClearAllPoints()
			frame:SetPoint("TOPLEFT", mineLabel, "BOTTOMLEFT", col * (SMALL_W + GAP), -5 - row * (50 + GAP))
		end
		for i, tile in ipairs(fixedTiles) do Place(tile, i) end
		local first = #fixedTiles
		for i, tint in ipairs(mine) do
			local tile = mineTiles[i]
			if not tile then
				tile = LookTile(tint.key, SMALL_W, 50, 24)
				TipOn(tile, function()
					return (tile.tintName or "") .. "\n" .. L["Your own tint. Once it's picked, click it again to change it."]
				end)
				mineTiles[i] = tile
				tiles[#tiles] = nil -- (painted below, not with the built-in ones)
			end
			tile.key, tile.tintName = tint.key, tint.name
			tile.name:SetText(tint.name or "?")
			Place(tile, first + i)
			PaintTile(tile, tint.key)
			tile:Ring(db.tintColorOn and db.tintColor == tint.key and (not draft or draft.key == tint.key))
			tile:Show()
		end
		for i = #mine + 1, #mineTiles do mineTiles[i]:Hide() end
		local slots = first + #mine + 1
		Place(newTile, slots)
		newTile:Ring(draft ~= nil and draft.key == nil)
		local rows = math.ceil(slots / across)
		looks:SetHeight(22 + 5 + rows * 50 + (rows - 1) * GAP + 4)
	end

	local function RefreshEditor()
		editor.wanted = draft ~= nil
		if not draft then return end
		editorTitle:SetText(draft.key and L["Change your tint"] or L["Make your own tint"])
		if not nameBox:HasFocus() then nameBox:SetText(draft.name or "") end
		mainSwatch:SetColor(draft.color)
		for _, swatch in ipairs(paletteSwatches) do
			local c = swatch.color
			swatch:Pick(math.abs(c[1] - draft.color[1]) + math.abs(c[2] - draft.color[2])
				+ math.abs(c[3] - draft.color[3]) < 0.01)
		end
		glowCheck:SetChecked(draft.glow and true or false)
		fadeCheck:SetChecked(draft.color2 ~= nil)
		bottomSwatch:SetShown(draft.color2 ~= nil)
		if draft.color2 then bottomSwatch:SetColor(draft.color2) end
		deleteButton:SetShown(draft.key ~= nil)
	end

	local function RefreshDay(db)
		clockGame:Pick(db.tintClock ~= "local")
		clockLocal:Pick(db.tintClock == "local")
		for hour = 0, 23 do
			local c = ns.GetTimeOfDayColorAt(hour)
			cells[hour].fill:SetVertexColor(c[1], c[2], c[3], 1)
		end
		local previewing = (db.tintPreviewHour or -1) >= 0
		local phase, hour, minute = ns.GetTimeOfDayInfo()
		marker:ClearAllPoints()
		marker:SetPoint("TOPLEFT", bar, "TOPLEFT", (hour + (minute or 0) / 60) * CELL_W - 1, 0)
		if previewing then
			dayNow:SetText("|cffffd100" .. L["Previewing: %s (%02d:00)"]:format(L[phase], hour) .. "|r  " ..
				L["(click it again for the real time)"])
		else
			dayNow:SetText((db.tintClock == "local" and L["Now: %s (%02d:%02d your time)"]
				or L["Now: %s (%02d:%02d game time)"]):format(L[phase], hour, minute))
		end
		-- (The marker is the previewed hour only; the arrow is always the real time.)
		marker:SetShown(previewing)
		markerTop:SetShown(previewing)
		PlaceNow()
		for _, c in ipairs(phaseCards) do
			local p = PhaseOf(c.name)
			c.swatch:SetColor(p.color)
			c.sub:SetText(("%d%%"):format(p.shown * 100 + 0.5) .. ((p.own or p.ownStrength) and
				("  ·  " .. L["yours"]) or ""))
			c:Ring(c.name == pickedPhase)
		end
		-- The phase row only with a phase picked; the day card is as tall as what shows (the page lays out after).
		local p = pickedPhase and PhaseOf(pickedPhase)
		phaseRow:SetShown(p and true or false)
		day:SetHeight(p and DAY_H_OPEN or DAY_H_CLOSED)
		if p then
			phaseRow:Ring(true)
			phaseName:SetShown(true)
			phaseSwatch:SetShown(true)
			phaseSlider:SetShown(true)
			phaseReset:SetShown(true)
			phaseName:SetText(L[pickedPhase])
			phaseSwatch:SetColor(p.color)
			phaseReset:SetEnabled(p.own or p.ownStrength)
		end
	end

	local function RefreshPlace(db)
		local area = ns.GetAreaTintInfo()
		if not area or editing then target = "zone" end
		local zones = db.zoneTints or {}
		-- The Place pill: where you are, or the place picked; the trail shows zone > subzone.
		local zoneName, zoneLabel, _, zoneColor = ns.GetZoneTintInfo(editing)
		if editing then
			placePill:SetText(editing)
			placePill.dot:SetColor(zoneColor)
			placeTrail:SetText(L["Not where you are"])
		else
			placePill:SetText(L["Where you are"])
			placePill.dot:SetColor(zoneColor)
			placeTrail:SetText(area and (zoneName .. "  >  " .. area) or zoneName)
		end
		placePill:Pick(placeOpen)
		if placeOpen then PaintPlaceList() end
		-- The rows: Zone (or the place picked), and Subzone while you're in one.
		local zone, sub = tiers.zone, tiers.area
		zone.shown, sub.shown = true, (area ~= nil and not editing)
		zone.kind:SetText(editing and L["Place"] or L["Zone"])
		zone.name:SetText(zoneName ~= "" and zoneName or "?")
		local zoneNow = zones[TierName("zone")]
		zone.pill.dot:SetColor(zoneColor)
		zone.pill:SetText(zoneNow == nil and (L["Built-in mood"] .. ": " .. zoneLabel) or
			(zoneNow == "none" and L["No tint here"] or zoneLabel))
		zone.pill:Pick(moodOpen and target == "zone")
		local _, zoneOwnStrength = TierStrength("zone")
		zone.ownStrength = zoneOwnStrength
		if sub.shown then
			local _, areaLabel, _, areaColor = ns.GetAreaTintInfo()
			local subNow = zones[area]
			sub.kind:SetText(L["Subzone"])
			sub.name:SetText(area)
			sub.pill.dot:SetColor(areaColor)
			sub.pill:SetText(subNow == nil and L["Same as zone"] or (subNow == "none" and L["No tint here"] or areaLabel))
			sub.pill:Pick(moodOpen and target == "area")
			local _, areaOwnStrength = TierStrength("area")
			sub.ownStrength = areaOwnStrength
		end
		local current = zones[TargetName()]
		for _, chip in ipairs(moodChips) do chip:Ring(current == chip.key) end
		-- (Which choice is in use here: none of the three is lit while a built-in mood chip is the pick.)
		builtIn:SetText(target == "area" and L["Same as zone"] or L["Built-in mood"])
		builtIn:Pick(current == nil)
		noTint:Pick(current == "none")
		anyColor:Pick(type(current) == "table")
		LayoutPlace()
		if lookHere then lookHere:GenerateMenu() end
	end

	local function RefreshPlaces()
		local list = ChangedPlaces()
		local editingName = TargetName()
		placesHead:SetText(L["Places you've changed"] .. ((#list > 0) and ("  |cff8a8478(" .. #list .. ")|r") or ""))
		for i, row in ipairs(placeRows) do
			local zone = list[i]
			row.zone = zone
			if zone then
				local _, label, _, color = ns.GetZoneTintInfo(zone)
				row.swatch:SetColor(color)
				local strengthHere, ownStrength = ns.GetZoneTintStrength(zone)
				local preset = ns.GetZonePreset(zone)
				row.name:SetText(zone)
				row.desc:SetText(("%s%s%s"):format(
					preset and L["%s look, "]:format(ns.GetTintPresetLabel(preset)) or "", label,
					ownStrength and (L[", %d%% strength"]):format(strengthHere * 100 + 0.5) or ""))
				-- (The one in the editor above: marked gold.)
				if zone == editingName then
					row.stripe:SetColorTexture(1, 0.82, 0, 0.12)
				else
					row.stripe:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.02 or 0.045)
				end
			end
			row:SetShown(zone ~= nil)
		end
		local shownRows = math.min(#list, MAX_ROWS)
		placesMore:ClearAllPoints()
		placesMore:SetPoint("TOPLEFT", places, "TOPLEFT", 14, -42 - shownRows * 24)
		if #list == 0 then
			placesMore:SetText(L["None yet. Pick a mood or a look above and the place shows here."])
		elseif #list > MAX_ROWS then
			placesMore:SetText((L["...and %d more."]):format(#list - MAX_ROWS))
		else
			placesMore:SetText("")
		end
		places:SetHeight(42 + shownRows * 24 + 22)
	end

	-- The preview above all; then each page's own sections (section.tab: the page it's for).
	-- (Show in first on the Time of day page, the row that says where the tint shows, 2026-12-18.)
	sections = { topRow, strength, showIn, preview, day, timeMoreHead, timeMore,
		place, zonesMoreHead, hereRow, borders, holidays, places, looks, editor }
	-- (/cine find on a setting in a tab's section: that tab picked first,
	-- Options.lua's ShowMatch. /cine find holidayMoods glowed the Zones tab's
	-- hidden row: the findcheck sweep, 2026-12-10.)
	-- (Each tab is its own page now: the sections of the other tabs are made
	-- here too, never shown, and left out of the page's search; /cine find
	-- reaches a setting on the page whose tab it is.)
	for _, section in ipairs(sections) do
		if section.tab then
			if section.tab == tab then
				section.openWhenHidden = true
			else
				section.searchSkip = true
			end
		end
	end

	RefreshAll = function()
		local db = ns.GetDB()
		if not db then return end
		local key, zoneColor, _, zoneValue, other, own = Shown()
		status:SetText(tab == "look" and L["Right now: %s"]:format("|cffffd100" .. ns.GetTintPresetLabel(
			db.tintColorOn and db.tintPage ~= false and db.tintColor or "none") .. "|r")
			.. (db.tintPage == false and (" " .. L["(Time of day is off: no tint shows)"]) or "") or StatusText(key, own, other))
		-- (Only this page's own sections: the others' aren't shown.)
		if tab == "look" then
			RefreshLooks(db)
			RefreshEditor()
		end
		RefreshRecipe(db, key, zoneColor, zoneValue)
		if tab ~= "look" then
			showPill:SetText(db.tintAlways and L["Always"] or L["Set below"])
			showPill:Pick(showOpen)
			showIn.wanted = showOpen
		end
		if tab == "time" then
			RefreshDay(db)
			timeMoreHead.Paint()
		end
		if tab == "zones" then
			RefreshPlace(db)
			RefreshHolidays(db)
			RefreshPlaces()
			zonesMoreHead.Paint()
		end
		UpdatePreview()
		Layout()
		-- (Page off: its tiles and pickers, not kit controls, dim and take no clicks.)
		local on = ns.PageOn(pageInfo.switch)
		for _, section in ipairs(sections) do section:SetAlpha(on and 1 or 0.45) end
		if not on and not content.offBlock then
			local block = CreateFrame("Frame", nil, content)
			block:SetFrameLevel(content:GetFrameLevel() + 100)
			block:EnableMouse(true)
			if block.EnableMouseWheel then block:EnableMouseWheel(false) end
			content.offBlock = block
		end
		if content.offBlock then
			local block = content.offBlock
			block:ClearAllPoints()
			block:SetPoint("TOPLEFT", switch, "BOTTOMLEFT", 0, 0)
			block:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT")
			block:SetShown(not on)
		end
	end
	-- (What the other pages' sections recorded: dropped, they aren't this page's settings.)
	if ns.ForgetPageKeys then ns.ForgetPageKeys(sink) end
	-- One control for the whole page: kit.Refresh (a profile switch, Reset page) redraws it.
	local master = CreateFrame("Frame", nil, content)
	master:SetSize(1, 1)
	master:SetPoint("TOPLEFT")
	master.Refresh = function() RefreshAll() end
	kit.AddControl(master)

	-- Keep "Zone mood" up to date crossing a border with the page open.
	local watcher = CreateFrame("Frame", nil, canvas)
	watcher:RegisterEvent("ZONE_CHANGED_NEW_AREA")
	watcher:RegisterEvent("ZONE_CHANGED")
	watcher:SetScript("OnEvent", function()
		if canvas:IsVisible() then RefreshAll() end
	end)
	-- ...and its Holidays line as the calendar's answer comes (Holidays.lua):
	-- it said "No holiday today." with the Faire on, q47ac.
	-- (Three pages now, each made on its first open: each passes it on.)
	local passOn = ns.TintPageHolidayChanged
	ns.TintPageHolidayChanged = function()
		if passOn then passOn() end
		if canvas:IsVisible() then RefreshAll() end
	end

	-- (The Time of day page's arrow follows the clock while the page shows: a check each 15 s, which moves it
	-- only when the minute changed. Nothing runs with the page shut.)
	local nowTicker
	canvas:SetScript("OnShow", kit.PageShown(function()
		ns.SetTintPreview(true)
		kit.Refresh()
		if tab == "time" and not nowTicker and C_Timer and C_Timer.NewTicker then
			nowTicker = C_Timer.NewTicker(15, function()
				if canvas:IsVisible() then PlaceNow() end
			end)
		end
	end, content))
	canvas:SetScript("OnHide", function()
		if nowTicker then nowTicker:Cancel(); nowTicker = nil end
		ns.SetTintPreview(false)
		draft, hoverKey, editing, pickedPhase = nil, nil, nil, nil	end)
	end
	ns.LazyPageBody(canvas, pageInfo.page, MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, pageInfo.page, L[pageInfo.page])
end
end) -- (ns.Module "atmosphere")
