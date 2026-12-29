-- Cinematic: Interface > Minimap > Style, one page (the mock the user OK'd 2026-12-25, Tools/minimap-one-page-mock.src.html),
-- as Unit Frames' (Style/UnitPage.lua): the minimap on top, its look under it; a line or a part of it clicked opens its few
-- settings in the same place, with Back.
-- What it sets: Style/MinimapStyle.lua. The pieces: Style/RowKit.lua. The minimap here is drawn: the game has only one of
-- its own (engine rule forever.minimap.no-second-minimap). Its art's the game's, placed as the game's own window code says,
-- or as the real one's parts are now.
-- Cost: made the first time the page is opened and kept; drawn on a change or a hover, nothing a frame.
local _, ns = ...
ns.Module("style", function()
local K = ns.RowKit
local Look, Edit = ns.MinimapStyleParts, ns.MinimapEdit
if not (K and Look and Edit) then return end
local L, Studio, C = ns.L, ns.Studio, ns.Studio.C
local LOOK, Same = ns.LOOK_C, K.Same
local WIDTH, STAGE, HEAD = K.WIDTH, K.STAGE, K.HEAD
local PAGE, TITLE, SWITCH = "Minimap Style", "Minimap Style", "minimapStyle"
local DISC = (ns.HELP_DISC:gsub("HelpDisc$", "Themes\\Shapes\\SwitchKnob"))
local KEYS = { "mmScale", "mmSquare", "mmSquareBorderSize", "mmBorderColor", "mmHeaderInside", "mmHideZoom", "mmHideZoneBar", "mmHideRow", "mmHideDial",
	"mmShade", "mmButtons", "mmZoneBar" }
local P = { PAGE = PAGE, view = "home", pages = {} }
ns.minimapPage = P

local function DB() return ns.GetDB and ns.GetDB() or ns.db or {} end
local function On() return ns.StyleOn(SWITCH, DB()) end
-- (A key that's a table: one of Edit Mode's, MinimapStyle.lua's Edit.)
local function Set(key)
	if type(key) == "table" then return key.get() end
	local value = DB()[key]
	if value == nil then value = ns.DEFAULTS[key] end
	return value
end
local function DefaultOf(key)
	if type(key) == "table" then return key.default end
	return Studio.ProfileDefault(key)
end
-- What's drawn: the game's while the page is off.
local function V(key)
	if not On() then return ns.DEFAULTS[key] end
	return Set(key)
end
local function Ring() return On() and ns.ThemeRing() or nil end
local function CanSquare() return not ns.isRetail end -- (untested there: hidden)
local function Square() return CanSquare() and V("mmSquare") == true end
local function Inside() return Square() and V("mmHeaderInside") == true and V("mmHideZoneBar") ~= true end
-- The game's size, and ours over it (set before the page set the game's), or the slider's while it's dragged.
local function Kept() return P.trial and Edit.Has() and 1 or tonumber(V("mmScale")) or 1 end
local function GameSize() return P.trial and Edit.Has() and P.trial or Edit.Size() end
local function Size() return GameSize() * Kept() end
local function Under() return Edit.Under() and not Inside() end
local function BorderSize() return tonumber(V("mmSquareBorderSize")) or 2 end
local function Bordered() return Square() and BorderSize() > 0 end
local function Edge(pick) return Look.BorderColor({ mmBorderColor = pick or V("mmBorderColor") }) end
local function Picked() return (V("mmBorderColor") or "theme") ~= "theme" end
-- The buttons' rings' color, or nil for the game's (MinimapStyle.lua's RefreshMinimapStyle).
local function ButtonColor()
	if not On() or V("mmButtons") == false then return nil end
	return Ring() or (Picked() or Bordered()) and Edge() or nil
end
local function BarThemes() return Ring() ~= nil and V("mmHideZoneBar") ~= true end
local function HasDial() return type(_G.MinimapCluster) == "table" and _G.MinimapCluster.DielFrame ~= nil end

-- The minimap on the stage --------------------------------------------------------------------------------
-- In the game's units from the map's middle, x right and y down.
-- (Elwynn by Goldshire, off the game's minimap: the same place on every client, its name in the game's language.)
local MAP_TILE, MAP_CUT, MAP_AREA = 204454, { 0.4, 0.96, 0.34, 0.9 }, 87
-- Where the row over the map sits: its zone button's box, the rest from that button's top left. Used where the real
-- one's can't be read (measured in game on both, 2026-12-25).
local ROW = ns.isRetail and { zone = { -96.5, -137, 175, 12 }, bar = { 0, -2, 175, 16 }, tracking = { -17, -2.5, 17, 17 }, glass = { -15, -1, 13, 14 },
	calendar = { 176, -2, 19, 18 }, count = { 176, 16, 16, 16 }, text = { 4, 0 }, clock = { 131, 0, 40, 16 } }
	or { zone = { -76, -157, 152, 23 }, bar = { 0, 0, 152, 21 }, tracking = { -21.5, 0, 21, 21 }, calendar = { 154, 0, 20, 21 },
	count = { 154.5, 23.5, 19, 17 }, text = { 8, 1 }, clock = { 109, 4, 40, 16 } }
local ART = ns.isRetail and { bar = nil, tracking = "ui-hud-minimap-button", glass = "ui-hud-minimap-tracking-up", calendar = "ui-hud-calendar-1-up",
	count = "ui-hud-minimap-button" } or { bar = "ui-hud-minimap-header-button", tracking = "ui-hud-minimap-tracking-button",
	calendar = "ui-hud-minimap-calendar-button", count = "ui-hud-minimap-addon-indicator" }
-- (Which of them the theme's color goes on, as MinimapStyle.lua's buttons: whole, or their frame alone.)
local TINT = ns.isRetail and { tracking = "all", count = "all" } or { tracking = "frame", calendar = "frame", count = "all" }
-- (Under the map: the row's side and what's over its calendar. MinimapClusterMixin:SetHeaderUnderneath.)
local BELOW = ns.isRetail and { x = -97.5, y = 10, count = -17 } or { x = -87, y = 1, count = -16 }
-- (The game's box round the map: MinimapCluster.MinimapContainer. WoW Forever's as measured in game, run q57f2.)
local BOX = ns.isRetail and { 215, 226 } or { 250, 250 }
local RING, DIAL = ns.isRetail and { 215, 226 } or { 217, 225 }, { 55, -86, 42 }
local ADDON = { "Interface\\Icons\\INV_Misc_Spyglass_03", "Interface\\Minimap\\MiniMap-TrackingBorder" }

local function Num(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value or nil
end
local function AtlasInfo(name) return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) or nil end
-- An art's own size, where it's between these; else what's given.
local function ArtSize(info, low, high, w, h)
	local wide, tall = info and Num(info.width), info and Num(info.height)
	if wide and tall and wide > low and wide < high then return wide, tall end
	return w, h
end
local function At(region, over, x, y, w, h)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", over, "CENTER", x, -y)
	region:SetSize(math.max(1, w), math.max(1, h))
end
-- The real one's part now, from its zone button's top left; nil where it can't be read.
local function RealPart(name)
	local cluster = type(_G.MinimapCluster) == "table" and _G.MinimapCluster or nil
	local zone = cluster and cluster.ZoneTextButton
	if not zone then return nil end
	local tracking = cluster.Tracking
	local part = name == "bar" and (zone.StateTexture or cluster.BorderTop or zone.BorderTop)
		or name == "tracking" and tracking and (ns.isRetail and tracking.Background or tracking.Button and tracking.Button.StateTexture)
		or name == "glass" and tracking and tracking.Button and tracking.Button.StateTexture
		or name == "calendar" and _G.GameTimeFrame and _G.GameTimeFrame.StateTexture
		or name == "count" and _G.AddonCompartmentFrame and _G.AddonCompartmentFrame.StateTexture
	return type(part) == "table" and part.GetLeft and part or nil, zone
end
local function PartBox(name)
	local kept = ROW[name]
	if name == "count" and Under() then kept = { kept[1], BELOW.count, kept[3], kept[4] } end
	local part, zone = RealPart(name)
	if part then
		local ok, left, top, right, bottom, x, y = pcall(function()
			return part:GetLeft(), part:GetTop(), part:GetRight(), part:GetBottom(), zone:GetLeft(), zone:GetTop()
		end)
		left, top, right, bottom, x, y = Num(ok and left), Num(top), Num(right), Num(bottom), Num(x), Num(y)
		if left and top and right and bottom and x and y then
			-- (Near where it's kept only: another addon's moved it, or none of it is placed yet.)
			local box = { left - x, y - top, right - left, top - bottom }
			local near = true
			for i = 1, 4 do near = near and math.abs(box[i] - kept[i]) < 14 end
			if near then return box end
		end
	end
	return kept
end
local function PartAtlas(name)
	local part = RealPart(name)
	local ok, atlas = pcall(function() return part and part.GetAtlas and part:GetAtlas() end)
	if ok and type(atlas) == "string" and not (issecretvalue and issecretvalue(atlas)) then return atlas end
	return ART[name]
end

local function Bronze(texture, color)
	texture:SetDesaturated(color ~= nil)
	if color then texture:SetVertexColor(Look.Brighter(color)) else texture:SetVertexColor(1, 1, 1) end
end
-- The zone's bar as the theme's panel (as MinimapStyle.lua's DressZoneBar).
local function DressPanel(frame)
	local back, edge = ns.ThemePanel()
	back = back or { 0.05, 0.05, 0.06, 0.85 }
	edge = edge or ns.ThemeRing() or { 0.5, 0.5, 0.5, 1 }
	local shaped = ns.DressThemeSlice(frame, back[1], back[2], back[3], back[4] or 1, edge[1], edge[2], edge[3], 1)
	frame.back:SetShown(not shaped)
	frame.edges:SetShown(not shaped)
	if not shaped then
		ns.DressThemeGrain(frame.back)
		frame.back:SetVertexColor(back[1], back[2], back[3], back[4] or 1)
		ns.DressStyleEdges(frame.edges, 1, edge[1], edge[2], edge[3], 1, false)
	end
end
-- One of the row's buttons, or the dial: its art, and (its frame alone in color) a copy cut to its frame.
local function Piece(parent, tint)
	local f = CreateFrame("Frame", nil, parent)
	f.art = f:CreateTexture(nil, "ARTWORK")
	f.art:SetAllPoints()
	if tint == "frame" then
		f.over = f:CreateTexture(nil, "OVERLAY", nil, 7)
		f.over:SetAllPoints()
		local mask = f:CreateMaskTexture()
		mask:SetAllPoints()
		mask:SetTexture(ns.THEME_SQUARE_FRAME_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		f.over:AddMaskTexture(mask)
	end
	function f:Dress(atlas, color)
		if self.atlas ~= atlas then
			self.atlas = atlas
			local there = AtlasInfo(atlas) ~= nil
			if there then self.art:SetAtlas(atlas) end
			self.art:SetShown(there)
			if self.over and there then self.over:SetAtlas(atlas) end
		end
		if self.over then
			self.over:SetShown(color ~= nil and self.art:IsShown())
			if color then Bronze(self.over, color) end
		elseif tint then
			Bronze(self.art, color)
		end
	end
	return f
end

local function MakeSample(stage)
	-- (Hung on the page, not in what scrolls: the game counts the parts cut off at the stage's edge in the scroll's
	-- length too, engine rule forever.scrollframe.range-counts-clipped, so up close the page scrolled, 2026-12-25.)
	local lens = CreateFrame("Frame", nil, P.canvas)
	lens:SetAllPoints(stage)
	lens:SetFrameLevel(stage:GetFrameLevel() + 1)
	if lens.SetClipsChildren then lens:SetClipsChildren(true) end
	local cam = CreateFrame("Frame", nil, lens)
	cam:SetSize(1, 1)
	cam:SetPoint("CENTER")
	local base = lens:GetFrameLevel() + 1
	local S = { cam = cam, lens = lens, spots = {} }
	-- The map, with what's on it: all of it grows with Size.
	local map = CreateFrame("Frame", nil, cam)
	map:SetSize(198, 198)
	map:SetPoint("CENTER")
	map:SetFrameLevel(base + 4)
	local land = map:CreateTexture(nil, "BACKGROUND")
	land:SetAllPoints()
	land:SetTexture(MAP_TILE)
	land:SetTexCoord(unpack(MAP_CUT))
	local round = map:CreateMaskTexture()
	round:SetAllPoints()
	round:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	land:AddMaskTexture(round)
	local you = map:CreateTexture(nil, "ARTWORK")
	you:SetTexture("Interface\\Minimap\\MinimapArrow")
	you:SetSize(24, 24)
	you:SetPoint("CENTER")
	local shade = map:CreateTexture(nil, "ARTWORK", nil, 1)
	shade:SetPoint("CENTER")
	shade:SetSize(198 / Look.SHADE_INNER, 198 / Look.SHADE_INNER)
	shade:SetTexture(ns.THEME_MINIMAP_SHADE)
	ns.ThemeNoSnap(shade)
	local rim = CreateFrame("Frame", nil, map)
	rim:SetAllPoints()
	rim:SetFrameLevel(base + 6)
	local ring, lift = rim:CreateTexture(nil, "ARTWORK"), rim:CreateTexture(nil, "ARTWORK", nil, 1)
	local info = AtlasInfo("ui-hud-minimap-frame")
	-- (Its art's own size, as the game sets it: a sheet's may be wider than what's drawn on it.)
	local wide, tall = RING[1], RING[2]
	if not ns.isRetail then wide, tall = ArtSize(info, 150, 300, wide, tall) end
	for _, t in ipairs({ ring, lift }) do
		t:SetPoint("CENTER")
		t:SetSize(wide, tall)
		if info then
			t:SetAtlas("ui-hud-minimap-frame")
		else -- (clients with the old round border)
			t:SetTexture("Interface\\Minimap\\UI-Minimap-Border")
			t:SetTexCoord(0.25, 1, 0.125, 0.875)
			t:SetSize(270, 270)
			t:SetPoint("CENTER", -14, -31)
		end
	end
	lift:SetDesaturated(true)
	lift:SetBlendMode("ADD")
	local edges = ns.MakeStyleEdges(map, "OVERLAY")
	edges:EnableMouse(false)
	edges:SetFrameLevel(base + 6)
	-- An addon's button on its edge.
	local addon = CreateFrame("Frame", nil, map)
	addon:SetSize(31, 31)
	addon:SetFrameLevel(base + 8)
	local ground = addon:CreateTexture(nil, "BACKGROUND")
	ground:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	ground:SetSize(24, 24)
	ground:SetPoint("CENTER")
	local icon = addon:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(ADDON[1])
	icon:SetSize(18, 18)
	icon:SetPoint("CENTER")
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local border = addon:CreateTexture(nil, "OVERLAY")
	border:SetTexture(ADDON[2])
	border:SetSize(50, 50)
	border:SetPoint("TOPLEFT")
	-- The zoom buttons: with the mouse over the map, as the game's.
	local zoom = CreateFrame("Frame", nil, map)
	zoom:SetAllPoints()
	zoom:SetFrameLevel(base + 8)
	for _, each in ipairs({ { "ui-hud-minimap-zoom-in", 88, -68, 17, 17 }, { "ui-hud-minimap-zoom-out", 72, -84, 17, 9 } }) do
		if AtlasInfo(each[1]) then
			local t = zoom:CreateTexture(nil, "ARTWORK")
			t:SetAtlas(each[1])
			t:SetSize(each[4], each[5])
			t:SetPoint("CENTER", each[2], each[3])
		end
	end
	-- The row over it.
	local row = {}
	for _, name in ipairs({ "tracking", "glass", "calendar", "count" }) do
		if ROW[name] then row[name] = Piece(cam, TINT[name]) end
	end
	local count = row.count:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	count:SetPoint("CENTER", ns.isRetail and 1 or 0, 0)
	count:SetText("1")
	local bar = CreateFrame("Frame", nil, cam)
	local barArt
	if ART.bar then
		barArt = Piece(bar)
		barArt:SetAllPoints()
	else
		barArt = CreateFrame("Frame", nil, bar)
		barArt:SetAllPoints()
		local ok = _G.NineSliceUtil and _G.NineSliceUtil.ApplyLayoutByName
			and pcall(_G.NineSliceUtil.ApplyLayoutByName, barArt, "UniqueCornersLayout", "ui-hud-minimap-button")
		if not ok then
			local t = barArt:CreateTexture(nil, "BACKGROUND")
			t:SetAllPoints()
			t:SetColorTexture(0.05, 0.05, 0.05, 0.8)
		end
	end
	local themed = CreateFrame("Frame", nil, cam)
	themed.back = themed:CreateTexture(nil, "BACKGROUND", nil, -7)
	themed.back:SetAllPoints()
	themed.edges = ns.MakeStyleEdges(themed, "BORDER")
	themed.themeSliceCorner = 8
	local words = CreateFrame("Frame", nil, cam)
	words:SetAllPoints()
	words:SetFrameLevel(base + 16)
	local zone = words:CreateFontString(nil, "OVERLAY", ns.isRetail and "GameFontNormal" or "GameFontHighlightSmall")
	zone:SetSize(ns.isRetail and 130 or 96, 12)
	zone:SetJustifyH("LEFT")
	zone:SetWordWrap(false)
	zone:SetTextColor(1, 0.82, 0)
	zone:SetText(C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(MAP_AREA) or L["Zone"])
	zone.searchSkip, count.searchSkip = true, true
	local clock = words:CreateFontString(nil, "OVERLAY", _G.WhiteNormalNumberFont and "WhiteNormalNumberFont" or "GameFontHighlightSmall")
	clock:SetText("2:23")
	clock.searchSkip = true
	local dial = Piece(cam, "all")
	dial:SetFrameLevel(base + 11) -- (under the row: the zone bar inside a square map goes over it)
	dial.sky = dial:CreateTexture(nil, "BACKGROUND")
	dial.sky:SetPoint("CENTER")
	S.map, S.zoom, S.zone, S.clock, S.dial, S.bar, S.themed, S.row, S.ring, S.land, S.edges = map, zoom, zone, clock, dial, bar, themed, row, ring, land, edges

	-- A part to click: it opens its settings.
	local function Spot(name, part, parent, curved)
		local spot = CreateFrame("Button", nil, parent)
		spot:SetFrameLevel(base + 24)
		spot.part = part
		spot.lit = CreateFrame("Frame", nil, spot)
		spot.lit:SetPoint("TOPLEFT", -1, 1)
		spot.lit:SetPoint("BOTTOMRIGHT", 1, -1)
		ns.RoundBox(spot.lit, { 0, 0, 0, 0 }, { 0.75, 0.75, 0.75 }, curved and 8 or 3)
		spot.lit:EnableMouse(false)
		spot.lit:Hide()
		spot:SetScript("OnClick", function() if P.view ~= part then P.Go(part) end end)
		spot:SetScript("OnEnter", function(self) self.lit:Show() P.Point(part) end)
		spot:SetScript("OnLeave", function(self) self.lit:Hide() P.Point(nil) end)
		S.spots[name] = spot
		return spot
	end
	Spot("zone", "zone", cam):SetFrameLevel(base + 25)
	for name in pairs({ tracking = 1, calendar = 1, count = 1 }) do Spot(name, "buttons", cam) end
	Spot("dial", "buttons", cam, true)
	Spot("addon", "buttons", map, true):SetAllPoints(addon)
	Spot("zoom", "buttons", zoom)
	S.spots.zoom:SetPoint("TOPLEFT", zoom, "CENTER", 62, -58)
	S.spots.zoom:SetSize(36, 32)
	for i, box in ipairs({ { -106, -106, 212, 14 }, { -106, 92, 212, 14 }, { -106, -92, 14, 184 }, { 92, -92, 14, 184 } }) do
		At(Spot("border" .. i, "border", map), map, unpack(box))
	end

	-- Where the picture looks: all of it, or up close at what's open.
	function S:Camera(top)
		local s, view, under = Size(), P.view, Under()
		if view == "zone" then
			if Inside() then return 0, 0, (STAGE - 8) / (198 * s + 12) end
			return 0, top + 13, 1.6
		elseif view == "buttons" then
			if P.near == "zoom" then return 60 * s, 52 * s, 1.45 end
			return ns.isRetail and 40 or 30, under and top - 28 or top + 40, 1.45
		elseif view == "border" then
			return -45 * s, -78 * s, 1.35
		end
		-- (As near at every size, so it's seen to grow: too big for the stage, the row's end of it.)
		local near, half = (STAGE - 8) / (113 - ROW.zone[2]), 113 * s
		local high, low = -half, half
		if not Inside() then
			if under then low = top + ROW.zone[4] + 8 else high = top - 3 end
		end
		local room = (STAGE - 8) / near
		if low - high <= room then return 0, (high + low) / 2, near end
		return 0, under and low - room / 2 or high + room / 2, near
	end
	function S:Zooms()
		zoom:SetShown(On() and V("mmHideZoom") ~= true and (P.view == "buttons" or P.over == true) or false)
	end
	function S:Dress()
		-- (Levels from where it is now: a window raised since moved them all.)
		if lens:GetFrameLevel() <= stage:GetFrameLevel() then lens:SetFrameLevel(stage:GetFrameLevel() + 1) end
		local base = lens:GetFrameLevel() + 1
		local s, squared, theme, color = Size(), Square(), Ring(), ButtonColor()
		-- (Where the game's own box for the map is, from the map's middle: ours over the game's size grows from its corner.)
		local size, kept, under = GameSize(), math.max(1, Kept()), Under()
		local offX, offY = 0, 0
		if not under then offX, offY = BOX[1] / 2 * size * (kept - 1), -BOX[2] / 2 * size * (kept - 1) end
		local hidden, inside = V("mmHideZoneBar") == true, Inside()
		map:SetScale(s)
		if self.squared ~= squared then
			self.squared = squared
			if squared then land:RemoveMaskTexture(round) else land:AddMaskTexture(round) end
		end
		rim:SetShown(not squared)
		Bronze(ring, theme)
		lift:SetShown(theme ~= nil)
		if theme then
			local r, g, b = Look.Brighter(theme)
			lift:SetVertexColor(r, g, b, Look.RING_LIFT)
		end
		shade:SetShown(theme ~= nil and not squared and V("mmShade") ~= false)
		local thick = BorderSize()
		edges:SetShown(squared and thick > 0)
		if squared and thick > 0 then
			local e = Edge()
			ns.DressStyleEdges(edges, thick, e[1], e[2], e[3], 1, true)
		end
		addon:ClearAllPoints()
		addon:SetPoint("CENTER", map, "CENTER", squared and -109 or -98, squared and -50 or -45)
		Bronze(border, color)
		self:Zooms()
		-- The row. Inside: the zone's button goes to the map's top, the ones that hang on it go with it (the addons' count behind the map).
		local home = ROW.zone
		local top = under and BOX[2] / 2 * size + BELOW.y or offY + home[2] + BOX[2] / 2 * (1 - size)
		local x0, y0 = offX + (under and BELOW.x or home[1]), inside and -99 * s + 4 or top
		if inside then x0 = -home[3] / 2 end
		local boxes, gone = {}, hidden and V("mmHideRow") == true
		for name, piece in pairs(row) do
			local box = PartBox(name)
			boxes[name] = box
			piece:SetShown(not gone)
			At(piece, cam, x0 + box[1], y0 + box[2], box[3], box[4])
			piece:SetFrameLevel(inside and name == "count" and base + 1 or base + (name == "glass" and 13 or 12))
			piece:Dress(PartAtlas(name), TINT[name] and color or nil)
			local spot = self.spots[name]
			if spot then
				At(spot, cam, x0 + box[1], y0 + box[2], box[3], box[4])
				spot:SetShown(not gone and not (inside and name == "count"))
			end
		end
		local b = PartBox("bar")
		local ours = BarThemes() and V("mmZoneBar") ~= false
		bar:SetShown(not hidden and not ours)
		bar:SetFrameLevel(base + 14)
		At(bar, cam, x0 + b[1], y0 + b[2], b[3], b[4])
		if barArt.Dress then barArt:Dress(PartAtlas("bar")) end
		themed:SetShown(ours)
		if ours then
			-- (Short of the buttons at its ends, as the real one: MinimapStyle.lua's FitZoneBar.)
			local left = math.max(b[1], boxes.tracking[1] + boxes.tracking[3] + 2)
			local right = math.min(b[1] + b[3], boxes.calendar[1] - 2)
			themed:SetFrameLevel(base + 13)
			At(themed, cam, x0 + left, y0 + b[2], right - left, b[4])
			DressPanel(themed)
		end
		At(self.spots.zone, cam, x0 + b[1], y0 + b[2], b[3], b[4])
		self.spots.zone:SetShown(not hidden)
		zone:SetShown(not hidden)
		zone:ClearAllPoints()
		zone:SetPoint("LEFT", cam, "CENTER", x0 + ROW.text[1], -(y0 + home[4] / 2 + ROW.text[2]))
		local at = ROW.clock
		clock:SetShown(not gone)
		clock:ClearAllPoints()
		if inside then
			clock:SetPoint("CENTER", cam, "CENTER", 99 * s - 4 - at[3] / 2, -(99 * s - 4 - at[4] / 2))
		else
			clock:SetPoint("CENTER", cam, "CENTER", x0 + at[1] + at[3] / 2 + 3, -(top + at[2] + at[4] / 2))
		end
		-- The day and night dial (WoW Forever's).
		local dialed = HasDial() and V("mmHideDial") ~= true
		dial:SetShown(dialed)
		self.spots.dial:SetShown(dialed)
		if dialed then
			local frame, sky = AtlasInfo("UI-HUD-Minimap-Frame-Cycle"), AtlasInfo("UI-HUD-Minimap-DayCycle")
			local w = ArtSize(frame, 20, 60, DIAL[3], DIAL[3])
			local on = under and size or size * kept -- (with the map, as PlaceDial puts it)
			local x, y = DIAL[1] * on, DIAL[2] * on
			At(dial, cam, x - w / 2, y - w / 2, w, w)
			At(self.spots.dial, cam, x - w / 2, y - w / 2, w, w)
			dial:Dress("UI-HUD-Minimap-Frame-Cycle", color)
			dial.sky:SetSize(ArtSize(sky, 0, 60, w - 8, w - 8))
			if sky then dial.sky:SetAtlas("UI-HUD-Minimap-DayCycle") end
		end
		for i = 1, 4 do self.spots["border" .. i]:SetShown(squared) end
		local x, y, scale = self:Camera(top)
		cam:SetScale(scale)
		cam:ClearAllPoints()
		cam:SetPoint("CENTER", stage, "CENTER", -x, y)
		if not On() then for _, spot in pairs(self.spots) do spot:Hide() end end
	end
	return S
end

-- Rows ------------------------------------------------------------------------------------------------------
local function DotOf(color)
	return ("|T%s:12:12:0:0:64:64:0:64:0:64:%d:%d:%d|t"):format(DISC, color[1] * 255, color[2] * 255, color[3] * 255)
end
local function Words(options)
	local list = {}
	for i, option in ipairs(options) do list[i] = { option[1], L[option[2]] } end
	return list
end
local function With(row, opts)
	for key, value in pairs(opts or {}) do row[key] = value end
	return row
end
-- (A setting the page says the other way round: hidden there, shown here.)
local function Shown(k, l, opts) return With({ t = "sw", k = k, l = l, yes = false, no = true }, opts) end
local COLOR_TIP = { game = "The game's", theme = "Theme", black = "Black", white = "White", gold = "Gold", class = "Class color" }
local function ColorOf(lead) return lead == "game" and { 0.55, 0.42, 0.24 } or Edge(lead) end
local function Colors(l, leads, opts)
	return With({ t = "col", k = "mmBorderColor", l = l, lead = leads, only = true, leadColor = ColorOf, leadTip = function(lead) return L[COLOR_TIP[lead]] end }, opts)
end
local function Changed(keys)
	for _, key in ipairs(keys) do if not Same(Set(key), DefaultOf(key)) then return true end end
	return false
end
local TITLES = { zone = "Zone bar", buttons = "Buttons", border = "Border" }
-- (What counts for a line's dot and its click: only what's on its page now.)
local function ZoneKeys()
	local keys = { "mmHideZoneBar", "mmHideRow" }
	if Edit.Has() then keys[3] = Edit.UNDER end
	if Square() then keys[#keys + 1] = "mmHeaderInside" end
	if BarThemes() then keys[#keys + 1] = "mmZoneBar" end
	return keys
end
local function RingsOnly() return not Ring() and not Bordered() end
local function ButtonKeys()
	local keys = { "mmButtons", "mmHideZoom" }
	if HasDial() then keys[3] = "mmHideDial" end
	if RingsOnly() and not Square() then keys[#keys + 1] = "mmBorderColor" end
	return keys
end
local function Place()
	if V("mmHideZoneBar") == true then return V("mmHideRow") == true and "hidden" or "name" end
	return Inside() and "inside" or Edit.Under() and "under" or "above"
end
-- (Name hidden: what Hidden was till 2026-12-25, offered only while it's what's set.)
local PLACES = { above = "Above", under = "Under", inside = "Inside", hidden = "Hidden", name = "Name hidden" }
local function Places()
	local list = {}
	for _, place in ipairs({ "above", "under", "inside", "hidden", "name" }) do
		if (place ~= "under" or Edit.Has()) and (place ~= "inside" or Square()) and (place ~= "name" or Place() == "name") then
			list[#list + 1] = { place, PLACES[place] }
		end
	end
	return Words(list)
end
local ROWS = {
	home = { title = "Look",
		{ t = "nav", l = "Theme", open = function() ns.OpenOptions("Style General") end, sum = function()
			local theme = ns.ActiveStyleTheme and ns.ActiveStyleTheme()
			return theme and L[theme.name] or L["The game's"]
		end },
		{ t = "seg", k = "mmSquare", l = "Shape", has = CanSquare, options = function() return Words({ { false, "Round" }, { true, "Square" } }) end },
		{ t = "slide", edit = true, l = "Size", min = 0.5, max = 2, step = 0.1, scale = 100, unit = "%", has = Edit.Has, now = function() return Size() end,
			default = 1, keys = { Edit.SIZE or "mmScale", "mmScale" }, writes = function(value) return { { Edit.SIZE, value }, { "mmScale", 1 } } end },
		-- (No Edit Mode: ours.)
		{ t = "slide", k = "mmScale", l = "Size", min = 0.5, max = 2, step = 0.05, scale = 100, unit = "%", has = function() return not Edit.Has() end },
		{ t = "nav", to = "zone", l = "Zone bar", keys = ZoneKeys, sum = function() return L[PLACES[Place()]] end },
		{ t = "nav", to = "buttons", l = "Buttons", keys = ButtonKeys, sum = function()
			local color = ButtonColor()
			return color and DotOf(color) or L["Default"]
		end },
		{ t = "nav", to = "border", l = "Border", has = Square, keys = { "mmSquareBorderSize", "mmBorderColor" }, sum = function()
			local size = BorderSize()
			return size > 0 and ("%d px "):format(size) .. DotOf(Edge()) or L["None"]
		end },
		{ t = "sw", k = "mmShade", l = "Shade inside the edge", yes = true, no = false, has = function() return Ring() ~= nil and not Square() end },
	},
	zone = {
		{ t = "seg", edit = true, k = "mmHideZoneBar", l = "Place", now = Place, options = Places,
			keys = function()
				local keys = { "mmHideZoneBar", "mmHideRow" }
				if Edit.Has() then keys[3] = Edit.UNDER end
				if Square() then keys[#keys + 1] = "mmHeaderInside" end
				return keys
			end,
			writes = function(value)
				if value == "hidden" or value == "name" then return { { "mmHideZoneBar", true }, { "mmHideRow", value == "hidden" } } end
				local list = { { "mmHideZoneBar", false }, { "mmHideRow", false } }
				if Edit.Has() and value ~= "inside" then list[3] = { Edit.UNDER, value == "under" } end
				-- (A size of ours: the game's now, as it makes no room for ours over a row under the map.)
				if value == "under" and Kept() ~= 1 then
					list[#list + 1] = { Edit.SIZE, math.floor(math.max(0.5, math.min(2, Size())) * 10 + 0.5) / 10 }
					list[#list + 1] = { "mmScale", 1 }
				end
				if Square() then list[#list + 1] = { "mmHeaderInside", value == "inside" } end
				return list
			end },
		{ t = "seg", k = "mmZoneBar", l = "Look", has = BarThemes,
			options = function() return Words({ { true, "The theme's" }, { false, "The game's" } }) end },
	},
	buttons = {
		{ t = "sw", k = "mmButtons", l = "Color the buttons' rings", yes = true, no = false, has = function() return not RingsOnly() end },
		-- (Neither the theme nor a border gives them a color: one picked here.)
		Colors("Rings", { "game", "black", "white", "gold", "class" }, { has = RingsOnly, keys = { "mmButtons", "mmBorderColor" },
			now = function() return V("mmButtons") ~= false and Picked() and V("mmBorderColor") or "game" end,
			writes = function(value) return { { "mmBorderColor", value == "game" and "theme" or value }, { "mmButtons", true } } end }),
		Shown("mmHideZoom", "Zoom buttons", { near = "zoom" }),
		Shown("mmHideDial", "Day and night dial", { has = HasDial }),
	},
	border = {
		{ t = "slide", k = "mmSquareBorderSize", l = "Size", min = 0, max = 6, step = 1, unit = "px" },
		Colors("Color", { "theme", "black", "white", "gold", "class" }, { has = function() return Ring() ~= nil and BorderSize() > 0 end }),
		-- (A theme with no ring color, or none: Theme is black.)
		Colors("Color", { "black", "white", "gold", "class" }, { has = function() return Ring() == nil and BorderSize() > 0 end,
			now = function() return Picked() and V("mmBorderColor") or "black" end,
			writes = function(value) return { { "mmBorderColor", value == "black" and "theme" or value } } end }),
	},
}
P.ROWS, P.Place = ROWS, Place

-- One change: one Undo step, the minimap and the page drawn again (the Studio frame's refresh).
local function Frame() return Studio.frames.minimap end
-- (One of Edit Mode's in it that can't be written now: nothing changes, and why is said; on one of the game's own
-- layouts, a copy is offered.)
local function Write(words, list, copy)
	for _, each in ipairs(list) do
		if type(each[1]) == "table" and each[2] ~= each[1].get() then
			local why = Edit.Why()
			if why == "preset" and not copy then
				ns.AskGameSetting(L["Your Edit Mode layout is one of the game's own, which can't be changed. This makes a copy of it, puts it on and changes that one."],
					function() Write(words, list, true) end)
			elseif why and why ~= "preset" then
				ns.Print(Edit.WhyNot(why))
			end
			if why and not (why == "preset" and copy) then return P.Draw() end
		end
	end
	Edit.copyOk = copy
	Studio.Apply(Frame(), L[TITLE] .. ns.DOT .. words, list)
	Edit.copyOk = nil
	P.Draw()
end
P.Write = Write
local function KeysOf(row)
	local keys = row.keys or { row.k }
	return type(keys) == "function" and keys() or keys
end
local api = { ownTip = L["Changed. Click for the default."] }
function api.Now(row)
	if row.t == "nav" then return nil end
	if row.now then return row.now() end
	return V(row.k)
end
function api.Default(row) return row.default or Studio.ProfileDefault(row.k) end
local function Writes(row, value) return row.writes and row.writes(value) or { { row.k, value } } end
function api.Pick(row, value, words)
	if not words then
		if type(value) == "number" then
			words = ("%g"):format(math.floor(value * (row.scale or 1) * 10 + 0.5) / 10) .. " " .. row.unit
		elseif row.t == "sw" then
			words = value == row.yes and L["On"] or L["Off"]
		elseif row.t == "seg" then
			for _, option in ipairs(row.options()) do if option[1] == value then words = option[2] end end
		else
			words = L[COLOR_TIP[value]]
		end
	end
	Write(L[row.l] .. " > " .. (words or ""), Writes(row, value))
end
-- (A slider dragged: the stage alone follows, the setting put back before the change is made as one step.)
local held
function api.Slid(row, value)
	if row.edit then
		P.trial = value
		return P.DrawStage()
	end
	if held then DB()[held[1]] = held[2] end
	held = nil
	if value ~= nil then
		held = { row.k, DB()[row.k] }
		DB()[row.k] = value
	end
	P.DrawStage()
end
function api.Has(row) return not row.has or row.has() end
-- (The game won't change Edit Mode's settings in a fight.)
function api.Off(row) return row.edit and Edit.Has() and InCombatLockdown() end
function api.Own(row) return (row.k or row.keys) ~= nil and Changed(KeysOf(row)) end
function api.Follow(row)
	local list = {}
	for i, key in ipairs(KeysOf(row)) do list[i] = { key, DefaultOf(key) } end
	Write(L[row.l] .. " > " .. L["Default"], list)
end
local RowBox = K.Rows(api)

-- The stage and going round ------------------------------------------------------------------------------------
function P.DrawStage()
	local stage = P.stage
	if not (stage and stage:IsVisible()) then return end
	P.sample:Dress()
	local last = Studio.CanUndo()
	P.undo:SetShown(last ~= nil and last:find(L[TITLE] .. ns.DOT, 1, true) == 1)
end
-- The mouse over the picture: its zoom buttons, and the line of the part it's on lit.
function P.Point(part)
	P.over = P.stage:IsMouseOver() and true or false
	P.sample:Zooms()
	local home = P.pages.home
	for _, frame in ipairs(P.view == "home" and home and home.box.rows or {}) do
		local on = part ~= nil and frame.row.to == part
		if frame.row.to then frame.name:SetTextColor(1, on and 0.82 or 1, on and 0 or 1) end
	end
end
local KeysOn, KeysOff = function() end, function() end
function P.Go(view)
	C.CloseList()
	P.view, P.near = view, nil
	if view == "home" then KeysOff() else KeysOn() end
	P.Draw()
end
function P.Back() P.Go("home") end
local function MakePage(view)
	local page = CreateFrame("Frame", nil, P.under)
	page:SetAllPoints()
	page.searchSkip = view ~= "home" -- (the stands say them: MakeStands)
	P.pages[view] = page
	if view ~= "home" then page.head = K.Head(page, P.Back) end
	page.box = RowBox(page, view == "home" and 0 or HEAD, ROWS[view], function(row)
		if row.open then row.open() else P.Go(row.to) end
	end, view == "buttons" and function(row, on)
		-- (The zoom buttons are at the map's other end: the picture goes there while their row's pointed at.)
		if on and P.near ~= row.near then
			P.near = row.near
			P.DrawStage()
		end
	end or nil)
	function page:Refresh()
		if self.head then self.head:Set(L[TITLES[view]]) end
		self.box:Refresh()
	end
	return page
end
-- Everything again: the minimap, and the page that's up. Off, the page is grey.
function P.Draw()
	if not (P.under and P.under:IsVisible()) then return end
	if P.view == "border" and not Square() then P.view = "home" KeysOff() end
	local page = P.pages[P.view] or MakePage(P.view)
	for _, each in pairs(P.pages) do if each ~= page then each:Hide() end end
	page:Show()
	P.DrawStage()
	page:Refresh()
	local off = not On()
	P.note:SetShown(off)
	P.under:SetAlpha(off and 0.4 or 1)
	P.shield:SetShown(off)
end

-- For the search: every setting by its page's name, each opening its page and glowing on its row. One small frame
-- each, made once with the page.
local function MakeStands()
	P.stands = CreateFrame("Frame", nil, P.root)
	P.stands:SetAllPoints(P.stage)
	P.stands:EnableMouse(false)
	for view, title in pairs(TITLES) do
		for _, row in ipairs(ROWS[view]) do
			if not (row.has == HasDial and not HasDial() or view == "border" and not CanSquare()) then
				local f = CreateFrame("Frame", nil, P.stands)
				f:SetAllPoints(P.stage)
				f.searchAlways = true
				f.searchLabel = L[title] .. " > " .. L[row.l]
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
end

-- The page itself ---------------------------------------------------------------------------------------------
function ns.CreateMinimapStylePanel(kit)
	local canvas, content = kit.CreateScrollPage()
	canvas:Hide()
	P.canvas, P.content = canvas, content
	content.fitTail = 0
	local title = kit.Label(content, "GameFontNormalLarge", L[TITLE])
	local tabs = ns.PageTabs(content, ns.ShowInTabs("minimap"), ns.ShowInIndex("minimap", PAGE))
	title:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 8, -14)
	local intro = kit.PageIntro(content, title, L["How the minimap looks: its shape, border and ring."])
	local switch = kit.PageSwitch(content, SWITCH, L["Enable Page"], L["Turns this page's minimap look on or off."], intro, function()
		ns.RefreshMinimapStyle()
		P.Draw()
	end)
	ns.MockPageHeader(content, PAGE, title, intro, switch)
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
		stage:SetScript("OnEnter", function() P.Point(nil) end)
		stage:SetScript("OnLeave", function() P.Point(nil) end)
		P.stage = stage
		P.sample = MakeSample(stage)
		local over = CreateFrame("Frame", nil, stage)
		over:SetAllPoints()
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
		-- (While it isn't styled, by this page's switch or one over it.)
		P.note = K.Text(over, "GameFontHighlightSmall", L["Off"] .. ": " .. L["The game's"]:lower(), "TOPLEFT", 14, { 1, 0.55, 0.3 })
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
			C_Timer.After(0, P.Draw) -- (Edit Mode's rows grey in a fight)
		end)
		root:SetScript("OnShow", function()
			keys:RegisterEvent("PLAYER_REGEN_DISABLED")
			keys:RegisterEvent("PLAYER_REGEN_ENABLED")
			P.sample.lens:Show()
		end)
		root:SetScript("OnHide", function()
			P.sample.lens:Hide()
			keys:UnregisterAllEvents()
			KeysOff()
		end)
		if root:IsVisible() then root:GetScript("OnShow")(root) end
		-- What Reset page puts back.
		for _, key in ipairs(KEYS) do kit.RecordKey(content, key) end
		kit.OnReset(content, function()
			ns.RefreshMinimapStyle()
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
