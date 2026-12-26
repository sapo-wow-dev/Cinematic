-- The Style hub's Tooltips page: how the game's tooltips look. Their
-- background (the game's, dark or a color of your own) and its opacity, their
-- edge (the game's, a thin black line, a line in the unit's or item's color,
-- or none), their words' font, size and outline, players' and NPCs' names
-- in class or reaction colors, and the health bar under unit tooltips: where
-- it goes, its texture and height. Which lines show and when: the UI
-- Manager's Tooltips page (TooltipParts.lua). Its page: Style/TooltipPage.lua.

local _, ns = ...
local CreateFrame, hooksecurefunc = ns.TimedFile("Style/TooltipStyle.lua")
ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)
local L = ns.L

local DEFAULTS = ns.DEFAULTS
DEFAULTS.tooltipStyle = false         -- the page's switch (off: these defaults, whatever it's set to; off to start, the game's look: StylePages.lua's STYLE_GAME_OFF)
DEFAULTS.tooltipBack = "game"         -- the background: "game", "dark" or "custom" (tooltipBackR/G/B)
DEFAULTS.tooltipBackR, DEFAULTS.tooltipBackG, DEFAULTS.tooltipBackB = 0.1, 0.08, 0.16
DEFAULTS.tooltipAlpha = 1             -- ...its opacity
DEFAULTS.tooltipEdge = "general"      -- the edge: "game", "none", "thin", "thick", "colored" (the unit's or item's), "custom"
DEFAULTS.tooltipFont = "general"      -- the words' font (ns.QUEST_ITEM_FONTS' names; general: General's)
DEFAULTS.tooltipTextSize = 1          -- ...times their usual size
DEFAULTS.tooltipOutline = -1          -- ...outline: 0 none, 1 thin, 2 thick (-1: General's)
DEFAULTS.tooltipShadow = "general"    -- ...shadow: "game", "on" or "none" (ns.SetTextShadow; general: General's)
DEFAULTS.tooltipNames = "game"        -- names: "game" or "class" (players' class, NPCs' reaction colors)
DEFAULTS.tooltipBar = "under"         -- the health bar: "under" (the game's place), "top" (over the tooltip) or "none"
DEFAULTS.tooltipBarTexture = "general" -- ...its texture: "game" or a texture (ns.StyleTexturePath; general: General's)
DEFAULTS.tooltipBarHeight = 8         -- ...its height
DEFAULTS.tooltipBarColor = "game"     -- ...its color: "game" (by the unit) or "custom"
DEFAULTS.tooltipBarR, DEFAULTS.tooltipBarG, DEFAULTS.tooltipBarB = 0, 0.83, 0
DEFAULTS.tooltipGradient = "off"      -- ...its gradient: "off", "shade" (a darker one of its color) or "on" (tooltipGradR/G/B)
DEFAULTS.tooltipGradR, DEFAULTS.tooltipGradG, DEFAULTS.tooltipGradB = 0.1, 0.1, 0.1
DEFAULTS.tooltipGradDir = "right"     -- ...which way: "right" (its color at the left), "left" or "down" (at the top)
DEFAULTS.tooltipBarGround = 0         -- ...how dark it is behind it, 0 to 1

local function Look()
	return ns.StyleLook("tooltipStyle")
end

-- On but unchanged costs nothing (Tools/inert-plan.md, the user 2026-12-03):
-- every look the game's (the page's defaults on theme "game"), no hook, no
-- write to the game's tooltips, fonts or bar. Whether anything is changed,
-- and whether the health bar is (BarDressed), kept (ns.SettingsGate).
-- (The game's bar is 8 high: GameTooltip.xml's StatusBar, <Size y="8"/>,
-- read in the game's own UI code for Forever, 2026-12-03. So Height 8, the
-- default, is the game's.)
local GAME_BAR_HEIGHT = 8
local function EdgeMovesBar(look)
	local kind = ns.StyleBorder(look, "tooltipEdge")
	return kind == "line" or kind == "colored"
end
local function BarDressed(look)
	if (look.tooltipBar or "under") ~= "under" then return true end
	local height = tonumber(look.tooltipBarHeight)
	if height and height ~= GAME_BAR_HEIGHT then return true end
	if ns.StyleTexturePath and ns.StyleTexturePath(look.tooltipBarTexture, true) then return true end
	if look.tooltipBarColor == "custom" or (look.tooltipGradient or "off") ~= "off" then return true end
	if (tonumber(look.tooltipBarGround) or 0) > 0 then return true end
	-- (General's Bar shape, as ns.DressBarShape reads it. Release review
	-- 2026-12-03: with the rest the game's the bar stayed square.)
	local shape = ns.db.styleBarShape
	if shape and shape ~= "square" then return true end
	-- (A panel with a line or a shape moves the bar clear of it: ns.TooltipBarSpot.)
	return EdgeMovesBar(look) or look.tooltipBack == "custom" or look.tooltipBack == "dark"
end
local function Dressed(look)
	if look.tooltipBack == "custom" or look.tooltipBack == "dark" then return true end
	if (tonumber(look.tooltipAlpha) or 1) ~= 1 then return true end
	if (look.tooltipEdge or "game") ~= "game" then return true end
	if (look.tooltipFont or "game") ~= "game" or (tonumber(look.tooltipTextSize) or 1) ~= 1
		or (tonumber(look.tooltipOutline) or 0) ~= 0 then return true end
	local shadow = look.tooltipShadow
	if shadow == "on" or shadow == "none" or shadow == "soft" then return true end
	if look.tooltipNames == "class" then return true end
	return BarDressed(look)
end
local Live, LiveAgain = ns.SettingsGate(function()
	return ns.StyleOn("tooltipStyle") and Dressed(Look())
end)
local BarLive, BarLiveAgain = ns.SettingsGate(function()
	return ns.StyleOn("tooltipStyle") and BarDressed(Look())
end)
ns.TooltipStyleLive = Live -- (StylePages.lua's ns.SettleStyleToGame: the page changes anything)

local WHITE = "Interface\\Buttons\\WHITE8X8"
local DARK = { 0.03, 0.03, 0.04 }

local function Readable(value)
	return value ~= nil and not (issecretvalue and issecretvalue(value))
end

-- The back's color, if it's one of ours (Dark, Custom).
local function BackColor(look)
	if look.tooltipBack == "custom" then
		return look.tooltipBackR, look.tooltipBackG, look.tooltipBackB
	elseif look.tooltipBack == "dark" then
		return unpack(DARK)
	end
end

-- A unit's color: a player's class, else its reaction to you (nil: unknown,
-- or secret in a fight).
local function UnitColor(unit)
	if not Readable(unit) then return end
	local ok, r, g, b = pcall(function()
		if UnitIsPlayer(unit) then
			local _, class = UnitClass(unit)
			local color = Readable(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
			if color then return color.r, color.g, color.b end
		end
		local reaction = UnitReaction(unit, "player")
		local color = Readable(reaction) and FACTION_BAR_COLORS and FACTION_BAR_COLORS[reaction]
		if color then return color.r, color.g, color.b end
	end)
	if ok and Readable(r) then return r, g, b end
end

-- An item's quality color (nil: unknown).
local function ItemColor(link)
	if not (Readable(link) and type(link) == "string") then return end
	local ok, r, g, b = pcall(function()
		local quality = C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(link)
			or select(3, GetItemInfo(link))
		if not Readable(quality) then return end
		if C_Item and C_Item.GetItemQualityColor then
			return C_Item.GetItemQualityColor(quality)
		end
		local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
		if color then return color.r, color.g, color.b end
	end)
	if ok and Readable(r) then return r, g, b end
end

-- Our back and edge, behind a tooltip's words: a flat color (Dark, Custom)
-- and a line round it (Thin black, In its color). On the game's nine-slice,
-- so the Tooltips page hiding that (its border part) hides ours too.
local SIDES = { { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" },
	{ "TOPRIGHT", "BOTTOMRIGHT" } }
local function MakeSkin(parent, inside)
	local skin = CreateFrame("Frame", nil, parent)
	skin:SetPoint("TOPLEFT", inside, "TOPLEFT", 1, -1)
	skin:SetPoint("BOTTOMRIGHT", inside, "BOTTOMRIGHT", -1, 1)
	skin.back = skin:CreateTexture(nil, "BACKGROUND", nil, -7)
	skin.back:SetAllPoints()
	skin.back:SetTexture(WHITE)
	skin.border = ns.MakeStyleEdges(skin, "BORDER")
	skin.border.ornate = true
	skin.edges = {}
	for i, side in ipairs(SIDES) do
		local edge = skin:CreateTexture(nil, "BORDER")
		edge:SetTexture(WHITE)
		edge:SetPoint(side[1])
		edge:SetPoint(side[2])
		if i <= 2 then edge:SetHeight(1) else edge:SetWidth(1) end
		skin.edges[i] = edge
	end
	return skin
end

-- color: the unit's or item's (r, g, b), for In its color.
local SHAPE_OUT, BAR_GAP, SHAPE_BAR_INSET = 5, 3, 10
local function DressSkin(skin, look, r, g, b)
	local alpha = tonumber(look.tooltipAlpha) or 1
	local br, bg, bb = BackColor(look)
	skin.back:SetShown(br ~= nil)
	if br then
		ns.DressThemeGrain(skin.back)
		skin.back:SetVertexColor(br, bg, bb, alpha)
	end
	for _, line in ipairs(skin.edges) do line:Hide() end -- (the old 1-pixel lines: ours now, any thickness)
	local kind, size, er, eg, eb = ns.StyleBorder(look, "tooltipEdge")
	if kind == "colored" then er, eg, eb = r or 0.6, g or 0.6, b or 0.6 end
	local lined = kind == "line" or kind == "colored"
	-- (In the game's own edge: as far in as the game's back is, not out past its round corners. 2026-12-25.)
	local center = kind == "game" and br ~= nil and skin.center or nil
	if skin.backIn ~= center then
		skin.backIn = center
		skin.back:ClearAllPoints()
		skin.back:SetAllPoints(center or skin)
	end
	-- (A shaped panel in place of the rectangle and its lines, a little bigger
	-- than the tooltip: the first and last lines sit close to its corners.)
	skin.themeSliceOut = SHAPE_OUT
	local shaped = br ~= nil and ns.DressThemeSlice(skin, br, bg, bb, alpha, er or 0.5, eg or 0.5, eb or 0.5, 1)
	if br == nil then ns.HideThemeSlice(skin) end
	if shaped then skin.back:Hide() end
	skin.border:SetShown(lined and not shaped)
	if lined and not shaped then ns.DressStyleEdges(skin.border, size, er, eg, eb, 1, false) end
	skin:SetShown(br ~= nil or lined)
end

-- The game's nine-slice: its fill (Center) at the look's opacity, or faded
-- out for a back of ours; its edge pieces faded out unless the edge is the
-- game's. Put back as it was with look nil.
local touched = setmetatable({}, { __mode = "k" }) -- texture -> true, while faded
local function SetAlphaOf(region, alpha)
	if alpha ~= 1 then
		touched[region] = true
		region:SetAlpha(alpha)
	elseif touched[region] then
		touched[region] = nil
		region:SetAlpha(1)
	end
end

-- (A line of ours round the game's back: the back out to it, else 4 pixels see-through between them. The game puts
-- it back itself each time it lays a tooltip's edge out; otherwise as its TooltipDefaultLayout has it. 2026-12-25.)
local widened = setmetatable({}, { __mode = "k" }) -- slice -> true
local function PlaceCenter(slice, wide)
	local center, first, last = slice.Center, slice.TopLeftCorner, slice.BottomRightCorner
	if not (center and first and last) or not (wide or widened[slice]) then return end
	widened[slice] = wide or nil
	center:ClearAllPoints()
	if wide then
		center:SetPoint("TOPLEFT", slice, "TOPLEFT", 1, -1)
		center:SetPoint("BOTTOMRIGHT", slice, "BOTTOMRIGHT", -1, 1)
	else
		center:SetPoint("TOPLEFT", first, "BOTTOMRIGHT", -4, 4)
		center:SetPoint("BOTTOMRIGHT", last, "TOPLEFT", 4, -4)
	end
end

local function DressSlice(slice, look)
	local ours = look and BackColor(look)
	PlaceCenter(slice, look and not ours and EdgeMovesBar(look) or false)
	local fill = not look and 1 or ours and 0 or tonumber(look.tooltipAlpha) or 1
	local edge = not look and 1 or look.tooltipEdge == "game" and 1 or 0
	for _, region in ipairs({ slice:GetRegions() }) do
		if region:GetObjectType() == "Texture" then
			SetAlphaOf(region, region == slice.Center and fill or edge)
		end
	end
end

-- The words: the tooltips' font objects (every tooltip's lines use them),
-- each with the look's font, size and outline; their own put back with
-- the look's font and size as the game's.
local ROMAN = not ({ ruRU = true, koKR = true, zhCN = true, zhTW = true })[GetLocale and GetLocale() or ""]
local FONT_OBJECTS = { "GameTooltipHeaderText", "GameTooltipText", "GameTooltipTextSmall" }
local ownFonts = {}
-- A font object's letters in the look: its file, size and outline (own: the game's).
local function Letters(own, look)
	return ROMAN and ns.StyleFontFile(look.tooltipFont) or own[1], own[2] * (tonumber(look.tooltipTextSize) or 1),
		ns.OutlinedFlags and ns.OutlinedFlags(own[3], tonumber(look.tooltipOutline) or 0) or own[3]
end
ns.TOOLTIP_FONT_PICK = ROMAN -- (its page: no Font row where the game's letters stay)
local function DressFonts(look)
	local plain = not look or (look.tooltipFont == "game" and (tonumber(look.tooltipTextSize) or 1) == 1
		and (tonumber(look.tooltipOutline) or 0) == 0)
	for _, name in ipairs(FONT_OBJECTS) do
		local font = _G[name]
		if font and font.GetFont then
			local own = ownFonts[name]
			if plain then
				if own then
					font:SetFont(own[1], own[2], own[3])
					ownFonts[name] = nil
				end
			else
				if not own then
					local file, height, flags = font:GetFont()
					if file and height then
						own = { file, height, flags or "" }
						ownFonts[name] = own
					end
				end
				if own then font:SetFont(Letters(own, look)) end
			end
			ns.SetTextShadow(font, look and look.tooltipShadow)
		end
	end
end

-- The health bar clear of a panel with a line or a shape, inside its cut
-- corners. False: there's neither (the game's place is fine).
function ns.TooltipBarSpot(bar, tooltip, look)
	local shaped = ns.ThemePanelShape() and BackColor(look) ~= nil
	local kind = ns.StyleBorder(look, "tooltipEdge")
	if not (shaped or kind == "line" or kind == "colored") then return false end
	local inset = shaped and SHAPE_BAR_INSET or 2
	local away = BAR_GAP + (shaped and SHAPE_OUT or 0)
	if look.tooltipBar == "top" then
		bar:SetPoint("BOTTOMLEFT", tooltip, "TOPLEFT", inset, away)
		bar:SetPoint("BOTTOMRIGHT", tooltip, "TOPRIGHT", -inset, away)
	else
		bar:SetPoint("TOPLEFT", tooltip, "BOTTOMLEFT", inset, -away)
		bar:SetPoint("TOPRIGHT", tooltip, "BOTTOMRIGHT", -inset, -away)
	end
	return true
end

-- The health bar: its place, texture and height (the game's, as first seen,
-- put back with the look's as the game's), its dark ground and color.
local barOwn
-- (A color of the page's own over the one the game gives it for each unit:
-- put on again whenever the game sets its own.)
local barLook, barBusy
-- (And its gradient, from the color it has (ours, else the game's for the
-- unit, as set or read; secret: flat), the way the page says. 2026-11-19.)
local function Known(v) return type(v) == "number" and not (issecretvalue and issecretvalue(v)) end
-- (barColorOn: a color or gradient of ours. Neither, and none left on the
-- bar: the game's set costs one look. Its color in three locals, not a
-- table a set. 2026-12-03.)
local barColorOn = false
local function BarColor(bar, r, g, b)
	if barBusy or not (barColorOn or bar.cineShaded) then return end
	local look = barLook
	barBusy = true
	local cr, cg, cb
	if look and look.tooltipBarColor == "custom" then
		cr, cg, cb = look.tooltipBarR or 0, look.tooltipBarG or 0.83, look.tooltipBarB or 0
		bar:SetStatusBarColor(cr, cg, cb)
	elseif Known(r) and Known(g) and Known(b) then
		cr, cg, cb = r, g, b
	end
	local fade = look and ns.UnitStyleFade and ns.UnitStyleFade(look, "tooltip", "tooltipGradDir")
	local fill = bar:GetStatusBarTexture()
	-- (Ours: the fill in it, the fade over it. The game's: the fade alone over
	-- whatever color it gives the unit, read or not: the whole-bar layer
	-- needs none.)
	if fade and fill then
		if look.tooltipBarColor == "custom" and cr then
			ns.UnitStyleSetFade(fill, cr, cg, cb, fade)
		else
			ns.UnitStyleFadeOnly(fill, fade)
		end
		bar.cineShaded = true
	elseif bar.cineShaded and fill then
		bar.cineShaded = nil
		ns.UnitStyleClearFade(fill)
		pcall(function() fill:SetVertexColor(bar:GetStatusBarColor()) end)
	end
	barBusy = false
end
-- (barWorn: the bar has a look of ours on it now; put back once, then left be.)
local barWorn = false
local function DressBar(bar, tooltip, look)
	if not bar or (not look and not barWorn) then return end
	barWorn = look ~= nil
	if not bar.cineGround then
		bar.cineGround = bar:CreateTexture(nil, "BACKGROUND", nil, -8)
		bar.cineGround:SetAllPoints()
	end
	bar.cineGround:SetColorTexture(0, 0, 0, look and tonumber(look.tooltipBarGround) or 0)
	barLook = look
	barColorOn = look ~= nil and (look.tooltipBarColor == "custom" or (look.tooltipGradient or "off") ~= "off")
	-- (The game sets its color for each unit: hooked only once a color or
	-- gradient of ours wants it put on again. A hook can't be taken off: it rests.)
	if barColorOn and not bar.cineColorHooked then
		bar.cineColorHooked = true
		hooksecurefunc(bar, "SetStatusBarColor", BarColor)
	end
	BarColor(bar)
	if not barOwn then
		local texture = bar:GetStatusBarTexture()
		barOwn = { height = bar:GetHeight(), points = {},
			file = texture and texture:GetTexture(), atlas = texture and texture.GetAtlas and texture:GetAtlas() }
		for i = 1, ns.NumPoints(bar) do barOwn.points[i] = { bar:GetPoint(i) } end
	end
	local where = look and look.tooltipBar or "under"
	local height = look and tonumber(look.tooltipBarHeight) or barOwn.height
	bar:ClearAllPoints()
	if not (look and ns.TooltipBarSpot(bar, tooltip, look)) then
		if where == "top" then
			bar:SetPoint("BOTTOMLEFT", tooltip, "TOPLEFT", 2, 2)
			bar:SetPoint("BOTTOMRIGHT", tooltip, "TOPRIGHT", -2, 2)
		else
			for _, point in ipairs(barOwn.points) do bar:SetPoint(unpack(point)) end
		end
	end
	if Readable(height) then bar:SetHeight(height) end
	bar:SetAlpha(where == "none" and 0 or 1)
	if look and ns.SetBarTexture(bar, look.tooltipBarTexture, true) then -- (full: a health bar, as unit frames')
		return
	end
	if barOwn.atlas and bar.SetStatusBarTexture then
		local own = bar:GetStatusBarTexture()
		if own and own.SetAtlas then own:SetAtlas(barOwn.atlas) end
	elseif barOwn.file then
		bar:SetStatusBarTexture(barOwn.file)
	end
	local fill = bar:GetStatusBarTexture()
	if fill and fill.SetDesaturated then fill:SetDesaturated(false) end
end

-- One tooltip dressed as the look says (look nil: as the game has it).
-- r, g, b: its unit's or item's color, for In its color.
local skins = setmetatable({}, { __mode = "k" })
-- (The game's tooltips our skin is on now: none once the page is off and each
-- is put back, so their shows then cost nothing. Audit 2026-11-25: skins stayed made.)
local worn = setmetatable({}, { __mode = "k" })
local function Dress(tooltip, look, r, g, b)
	local slice = tooltip.NineSlice
	if not slice then return end
	DressSlice(slice, look)
	local skin = skins[tooltip]
	if not skin and look then
		skin = MakeSkin(slice, tooltip)
		skin.center = slice.Center
		skins[tooltip] = skin
	end
	if skin then
		-- (Another addon's tooltip look with its Addon Conflicts row on Ours: on
		-- the tooltip itself, as that addon hides the game's art, ours with it.)
		local _, pick = ns.ConflictState("style:tooltip")
		local parent = (look and pick == "ours") and tooltip or slice
		if skin:GetParent() ~= parent then skin:SetParent(parent) end
		-- (Under the tooltip's own words, which are on the tooltip itself, not
		-- over them; its lines and corners stay on top.)
		local level = tooltip:GetFrameLevel()
		skin:SetFrameLevel(math.max(level - 1, 0))
		skin.border:SetFrameLevel(level + 1)
		if look then DressSkin(skin, look, r, g, b) else skin:Hide() end
	end
end

local TOOLTIPS = { "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "EmbeddedItemTooltip" }

-- A tooltip's unit or item color, as it is now.
local function ColorOf(tooltip)
	local unit = ns.TooltipUnitToken(tooltip) -- (a dungeon mob's too: Effects.lua)
	if unit then
		local r, g, b = UnitColor(unit)
		if r then return r, g, b end
	end
	if tooltip.GetItem then
		local itemOk, _, link = pcall(tooltip.GetItem, tooltip)
		if itemOk then return ItemColor(link) end
	end
end

-- The name line of a unit's tooltip in its class or reaction color.
local function ColorName(tooltip)
	if not Live() then return end
	local look = Look()
	if not (ns.StyleOn("tooltipStyle") and look.tooltipNames == "class") then return end
	if not ns.Reachable(tooltip) then return end
	local unit = ns.TooltipUnitToken(tooltip)
	if not unit then return end
	local r, g, b = UnitColor(unit)
	local line = _G[tooltip:GetName() .. "TextLeft1"]
	if r and line then
		line:SetTextColor(r, g, b)
		if line.SetVertexColor then line:SetVertexColor(r, g, b) end
	end
end

local function Apply(tooltip)
	-- (Page on with every look the game's: as off. 2026-12-03.)
	local active = Live()
	-- (This tooltip not dressed since its last put-back: nothing to do.
	-- Audit 2026-11-25: any skin or faded piece made, the preview's too, ran it all.)
	if not active and not worn[tooltip] then return end
	-- (One the game has locked, or won't let an addon touch in this fight: left as it is.)
	if not ns.Reachable(tooltip) then return end
	Dress(tooltip, active and Look() or nil, ColorOf(tooltip))
	worn[tooltip] = active or nil -- (the game's tooltips only, not the preview's. Audit 2026-11-25)
end

-- Every tooltip again, and the fonts and bar (the page's settings changing).
-- (dressed: a look of ours put on by the last pass. Every look the game's
-- and nothing to put back: nothing to do, no hook made. 2026-12-03.)
local hooked, dressed = false, false
local Hook -- (below)
-- (Also after a profile loaded, a theme picked, the settings window closed,
-- and at login: each a settings write, its kept answers asked afresh.)
function ns.RefreshTooltipStyle()
	LiveAgain()
	BarLiveAgain()
	local live = Live()
	if not live and not dressed then return end
	if live and not hooked then Hook() end
	dressed = live
	local look = live and Look() or nil
	DressFonts(look)
	if GameTooltip then
		local bar = _G.GameTooltipStatusBar or GameTooltip.StatusBar
		local barLook = look and BarLive() and look or nil
		DressBar(bar, GameTooltip, barLook)
		if bar and bar.cineGround then ns.DressBarShape(bar, bar.cineGround, not barLook) end
	end
	for _, name in ipairs(TOOLTIPS) do
		local tooltip = _G[name]
		if tooltip and tooltip.NineSlice then Apply(tooltip) end
	end
end
-- (A profile loaded, a theme picked, the settings window closed.)
local loggedIn = false
ns.Listen("SETTINGS_CHANGED", function()
	if loggedIn then ns.RefreshTooltipStyle() end
end)

function Hook()
	if hooked then return end
	hooked = true
	for _, name in ipairs(TOOLTIPS) do
		local tooltip = _G[name]
		if tooltip and tooltip.HookScript then
			ns.TimedHookScript("Style/TooltipStyle.lua", tooltip, "OnShow", Apply)
		end
	end
	-- (The game sets a tooltip's colors again as it fills it.)
	for _, name in ipairs({ "SharedTooltip_SetBackdropStyle", "GameTooltip_SetBackdropStyle" }) do
		if type(_G[name]) == "function" then
			hooksecurefunc(name, function(tooltip) if tooltip then Apply(tooltip) end end)
		end
	end
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
		TooltipDataProcessor.AddTooltipPostCall(TooltipDataProcessor.AllTypes or "ALL", function(tooltip)
			Apply(tooltip)
			ColorName(tooltip)
		end)
	elseif GameTooltip then
		hooksecurefunc(GameTooltip, "SetUnit", function(tooltip)
			Apply(tooltip)
			ColorName(tooltip)
		end)
	end
end

-- (At login only once a look isn't the game's; else at the first refresh
-- that wants it.)
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self)
	self:UnregisterAllEvents()
	loggedIn = true
	ns.RefreshTooltipStyle()
end)

-- Tooltips drawn by the same code, for the page (ns.MakeTooltipSample) and the previews elsewhere: a player's and an
-- enemy's with their health bars, and an epic item's. A line: its words, its font, its color (none: the name's).
-- (The game's own colors, GameTooltip_UnitColor and GameTooltip.xml: a player of your side in white, an NPC by its
-- reaction, the bar 0 1 0. Drawn white and 0 0.83 0 till 2026-12-25.)
local WHITE_TEXT = { 1, 1, 1 }
local BAR_GREEN, BAR_FILL = { 0, 1, 0 }, "Interface\\TargetingFrame\\UI-TargetingFrame-BarFill"
local function Hostile()
	local color = FACTION_BAR_COLORS and FACTION_BAR_COLORS[2]
	return color and type(color.r) == "number" and { color.r, color.g, color.b } or { 0.8, 0.3, 0.22 }
end
local function Shaman()
	local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS.SHAMAN
	return color and type(color.r) == "number" and { color.r, color.g, color.b } or { 0, 0.44, 0.87 }
end
-- (The game's own words, in its language.)
local function LevelLine()
	local race = C_CreatureInfo and C_CreatureInfo.GetRaceInfo and C_CreatureInfo.GetRaceInfo(2)
	race = type(race) == "table" and race.raceName
	local class = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE.SHAMAN
	local words, level = _G.TOOLTIP_UNIT_LEVEL_RACE_CLASS, ns.isRetail and 90 or 60
	if type(words) == "string" and type(race) == "string" and type(class) == "string" then
		local ok, line = pcall(string.format, words, level, race, class)
		if ok then return line end
	end
	return L["Level 60 Orc Shaman"]
end
local TIPS = {
	player = { color = Shaman, name = WHITE_TEXT, health = 0.86, lines = {
		{ "Thrall", "header" }, { LevelLine, "text", WHITE_TEXT } } },
	enemy = { color = Hostile, health = 0.64, lines = {
		{ "Gnarlpine Ambusher", "header" }, { "Level 6 Humanoid", "text", WHITE_TEXT }, { "Gnarlpine", "text", WHITE_TEXT } } },
	item = { color = function() return { 0.64, 0.21, 0.93 } end, lines = {
		{ "Staff of the Wandering Moon", "header" }, { "Item Level 40", "text", { 1, 0.82, 0 } },
		{ "Two-Hand", "text", WHITE_TEXT }, { "+12 Intellect", "text", WHITE_TEXT },
		{ "Equip: Restores 4 mana per 5 sec.", "text", { 0.12, 1, 0 } } } },
}
local function Words(line)
	if type(line[1]) == "function" then return line[1]() end
	return line[1] == "Thrall" and "Thrall" or L[line[1]]
end

-- (count: how many of its lines, all unless said.)
local function MakeTip(holder, kind, count)
	local info = TIPS[kind]
	local tip = CreateFrame("Frame", nil, holder)
	tip:SetSize(220, 60)
	tip.info, tip.color = info, info.color()
	if _G.NineSliceUtil and _G.NineSliceUtil.ApplyLayoutByName then
		tip.NineSlice = CreateFrame("Frame", nil, tip, "NineSlicePanelTemplate")
		tip.NineSlice:SetAllPoints()
		if not pcall(_G.NineSliceUtil.ApplyLayoutByName, tip.NineSlice, "TooltipDefaultLayout") then
			tip.NineSlice:Hide()
			tip.NineSlice = nil
		end
	end
	if tip.NineSlice then
		local color = _G.TOOLTIP_DEFAULT_BACKGROUND_COLOR
		if color and tip.NineSlice.SetCenterColor then tip.NineSlice:SetCenterColor(color.r, color.g, color.b, 1) end
	end
	-- (Its words on a frame of their own, over the nine-slice and our skin:
	-- a child frame draws over its parent's own text.)
	local words = CreateFrame("Frame", nil, tip)
	words:SetAllPoints()
	tip.words = words -- (its level: set as it's drawn, the page moving it up after it's made)
	tip.lines = {}
	for i = 1, count or #info.lines do
		local text = words:CreateFontString(nil, "OVERLAY", info.lines[i][2] == "header" and "GameTooltipHeaderText" or "GameTooltipText")
		text:SetJustifyH("LEFT")
		if i == 1 then
			text:SetPoint("TOPLEFT", tip, "TOPLEFT", 10, -10)
		else
			text:SetPoint("TOPLEFT", tip.lines[i - 1], "BOTTOMLEFT", 0, -2)
		end
		tip.lines[i] = text
	end
	if info.health then
		local bar = CreateFrame("StatusBar", nil, tip)
		bar:SetMinMaxValues(0, 1)
		bar:SetValue(info.health)
		bar.cineGround = bar:CreateTexture(nil, "BACKGROUND", nil, -8)
		bar.cineGround:SetAllPoints()
		tip.bar = bar
	end
	return tip
end

local function DrawTipBar(tip, look)
	local bar = tip.bar
	bar:ClearAllPoints()
	if not ns.TooltipBarSpot(bar, tip, look) then
		if look.tooltipBar == "top" then
			bar:SetPoint("BOTTOMLEFT", tip, "TOPLEFT", 2, 2)
			bar:SetPoint("BOTTOMRIGHT", tip, "TOPRIGHT", -2, 2)
		else
			bar:SetPoint("TOPLEFT", tip, "BOTTOMLEFT", 2, -1)
			bar:SetPoint("TOPRIGHT", tip, "BOTTOMRIGHT", -2, -1)
		end
	end
	bar:SetHeight(tonumber(look.tooltipBarHeight) or GAME_BAR_HEIGHT)
	bar:SetShown(look.tooltipBar ~= "none")
	if not ns.SetBarTexture(bar, look.tooltipBarTexture, true) then
		bar:SetStatusBarTexture(BAR_FILL)
		bar:GetStatusBarTexture():SetDesaturated(false)
	end
	local r, g, b = unpack(BAR_GREEN)
	if look.tooltipBarColor == "custom" then
		r, g, b = look.tooltipBarR or 0, look.tooltipBarG or 0.83, look.tooltipBarB or 0
	end
	bar:SetStatusBarColor(r, g, b)
	-- (Its gradient, else flat: the color on the fill itself clears one.)
	ns.UnitStyleSetFade(bar:GetStatusBarTexture(), r, g, b, ns.UnitStyleFade(look, "tooltip", "tooltipGradDir"))
	bar.cineGround:SetColorTexture(0, 0, 0, tonumber(look.tooltipBarGround) or 0)
	ns.DressBarShape(bar, bar.cineGround)
end

-- One of them in the look as it is now, as big as its words (least: its smallest width).
local function DrawTip(tip, look, least)
	local wide, high = 0, 18
	for i, text in ipairs(tip.lines) do
		local line = tip.info.lines[i]
		local name = line[2] == "header" and "GameTooltipHeaderText" or "GameTooltipText"
		-- (The font object again, for its shadow; then the look's letters, which a slider being dragged hasn't given it.)
		text:SetFontObject(name)
		local own = ownFonts[name] or _G[name] and { _G[name]:GetFont() }
		if own and type(own[1]) == "string" and type(own[2]) == "number" then
			text:SetFont(Letters({ own[1], own[2], own[3] or "" }, look))
		end
		text:SetWidth(0)
		text:SetText(Words(line))
		local color = line[3] or look.tooltipNames ~= "class" and tip.info.name or tip.color
		text:SetTextColor(color[1], color[2], color[3])
		local w, h = text:GetStringWidth(), text:GetStringHeight()
		wide = math.max(wide, type(w) == "number" and w or 0)
		-- (A little room of its own, inside the tooltip's edge: drawn smaller, an outlined word came out wider than
		-- measured and broke in two, "Thral" over "l", 2026-12-25.)
		if type(w) == "number" and w > 0 then text:SetWidth(w + 8) end
		high = high + (type(h) == "number" and h or 12) + 2
	end
	tip:SetSize(math.max(least or 0, wide + 20), high)
	Dress(tip, look, unpack(tip.color))
	tip.words:SetFrameLevel((tip.NineSlice or tip):GetFrameLevel() + 5)
	if tip.bar then DrawTipBar(tip, look) end
end

-- The page's (Style/TooltipPage.lua): the three side by side, each in the middle of the row's height. sample:Dress(room)
-- draws them as the settings are now, closer together where that fits them in room, and gives how wide and how high they
-- are together, their bars counted.
local GAP, CLOSE = 26, 12
function ns.MakeTooltipSample(parent)
	local sample = CreateFrame("Frame", nil, parent)
	sample.tips = { MakeTip(sample, "player"), MakeTip(sample, "enemy"), MakeTip(sample, "item", 4) }
	function sample:Dress(room)
		self:SetScale(1) -- (words measured at full size: shrunk, they measured otherwise and the fit wandered, 74 to 77 %, qaa42)
		local look, wide, high = Look(), 0, 0
		for _, tip in ipairs(self.tips) do
			DrawTip(tip, look)
			wide = wide + tip:GetWidth()
		end
		local gap = math.max(CLOSE, math.min(GAP, (room - wide) / (#self.tips - 1)))
		wide = 0
		for i, tip in ipairs(self.tips) do
			if i > 1 then wide = wide + gap end
			tip:ClearAllPoints()
			tip:SetPoint("LEFT", self, "LEFT", wide, 0)
			wide = wide + tip:GetWidth()
			local bar = tip.bar and tip.bar:IsShown() and tip.bar:GetHeight() + BAR_GAP or 0
			high = math.max(high, tip:GetHeight() + bar * 2)
		end
		self:SetSize(wide, high)
		return wide, high
	end
	-- As big as scale has it, a border's lines as thick as on the real tooltip: shrunk with it, 2 px at 74 % came out 2 on
	-- one side, 1 on the others (seen in game, 2026-12-25).
	function sample:Fit(scale)
		self:SetScale(scale)
		if scale == 1 then return end
		local look = Look()
		for _, tip in ipairs(self.tips) do
			local border = skins[tip] and skins[tip].border
			if border and border:IsShown() then
				local _, size, r, g, b = ns.StyleBorder(look, "tooltipEdge")
				if look.tooltipEdge == "colored" then r, g, b = unpack(tip.color) end
				local px = ns.UnitsToPixels(border, size / scale)
				if px then ns.DressStyleEdges(border, ns.PixelsToUnits(border, math.max(1, math.floor(px + 0.5))), r, g, b, 1, false) end
			end
		end
	end
	return sample
end

function ns.MakeTooltipPreview(parent, width)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(width, 200)
	if holder.SetClipsChildren then holder:SetClipsChildren(true) end
	local caption = holder:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	caption:SetPoint("TOPLEFT", 6, -5)
	caption:SetText(L["Preview"])
	caption.searchSkip = true
	local unit, item = MakeTip(holder, "enemy"), MakeTip(holder, "item")
	unit:SetPoint("TOPLEFT", holder, "TOPLEFT", 20, -40)
	item:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -20, -26)
	function holder:Refresh()
		ns.StyleScene(self, 0.5, 0.85)
		local look = Look()
		DrawTip(unit, look, 140)
		DrawTip(item, look, 140)
	end
	holder:SetScript("OnShow", holder.Refresh)
	return holder
end
end) -- (ns.Module "style")
