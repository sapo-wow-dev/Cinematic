-- The Style hub's Minimap page (Minimap Style, its own page since 2026-11-23;
-- Interface Recolor's Minimap rows before): the minimap square with a border
-- (a player's ask, Discord 2026-11-19), and the minimap's own ring in the theme's color (the
-- game's art, turned grey and tinted, so its light, shadow and north point stay
-- just as the game draws them), with a little dark just inside it. The buttons
-- on it take the color too: their rings (the game's tracking border art, which
-- addon buttons use as well, and WoW Forever's dial and square buttons). Only
-- with a theme picked on General: with the game's look the minimap keeps the
-- game's. The zone's bar above it is the theme's panel: its shape, color and line.
--
-- Everything goes back to the game's own as soon as the page says so. A minimap
-- another addon made square or skins itself is left be.

local _, ns = ...
local _, hooksecurefunc, C_Timer = ns.TimedFile("Style/MinimapStyle.lua")
ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)

local DEFAULTS = ns.DEFAULTS
DEFAULTS.minimapStyle = false -- the page's switch (Migrations.lua: off for anyone whose Interface Recolor was; off to start, the game's look: StylePages.lua's STYLE_GAME_OFF; a theme turns it on)
DEFAULTS.mmSquare = false -- the minimap square (WoW Forever and classic clients; not retail, untested there)
DEFAULTS.mmSquareBorderSize = 2 -- the border round the square minimap (0: none)
DEFAULTS.mmBorderColor = "theme" -- theme (its ring color), black, white, gold or class
DEFAULTS.mmHeaderInside = false -- the zone name and clock inside the square
DEFAULTS.mmScale = 1 -- the minimap's size
DEFAULTS.mmHideZoom = false -- the Hide rows: for good, not just in CineMode
DEFAULTS.mmHideZoneBar = false
DEFAULTS.mmHideDial = false
DEFAULTS.mmShade = true -- the dark just inside the ring
DEFAULTS.mmButtons = true -- the round buttons' rings in the theme's color
DEFAULTS.mmZoneBar = true -- the zone's bar as the theme's panel

-- The game's ring round the minimap, by client (WoW Forever's and retail's compass,
-- classic clients' border): whichever there are.
local GAME_RINGS = { "MinimapCompassTexture", "MinimapBorder" }
-- Addons that dress the minimap themselves, round or not.
local OTHER_SKINS = { "SexyMap", "EllesmereUIMinimap", "BasicMinimap" }
-- The round buttons' ring art: the game's tracking border, by file id or path.
local BUTTON_RING_ID = 136430
local BUTTON_RING_PATH = "minimap%-trackingborder"
-- Frames whose buttons sit on the minimap's edge.
local BUTTON_HOLDERS = { "Minimap", "MinimapCluster", "MinimapBackdrop", "GameTimeFrame" }
local SHADE_INNER = 114 / 128 -- (the shade's circle, of its size: Media/make_shape_art.py's MINIMAP_INNER)

local function Look()
	return ns.StyleLook("minimapStyle")
end

-- Ours, while the square minimap's on (the global minimap addons set for a
-- square map, read by LibDBIcon, our minimap button and NodeSweep.lua).
local function SquareShape() return "SQUARE" end

local function OthersSkinIt()
	-- (An addon's own square minimap with its Addon Conflicts row on Ours: dressed anyway.)
	local _, pick = ns.ConflictState("style:minimap")
	if pick == "ours" then return false end
	local shape = type(_G.GetMinimapShape) == "function" and _G.GetMinimapShape ~= SquareShape and _G.GetMinimapShape()
	if shape and shape ~= "ROUND" then return true end
	local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	if not IsLoaded then return false end
	for _, name in ipairs(OTHER_SKINS) do
		if IsLoaded(name) then return true end
	end
	return false
end

-- The game's art we've hidden stays hidden: the game sets its alpha again. What
-- stands in for it (follows) takes the alpha it was given: the zone's bar fades
-- in CineMode by its art's alpha (Frames.lua's minimap header).
local hidden, hooked, follows = {}, {}, {}
local hiding = false
local function HideAgain(texture, alpha)
	if hiding or not hidden[texture] then return end
	if type(alpha) == "number" and not (issecretvalue and issecretvalue(alpha)) then
		hidden[texture] = alpha -- (what it goes back to: hidden while faded out, it'd come back at 0)
		local follower = follows[texture]
		if follower then follower:SetAlpha(alpha) end
	end
	hiding = true
	texture:SetAlpha(0)
	hiding = false
end
local function SetHidden(texture, hide)
	if type(texture) ~= "table" or type(texture.SetAlpha) ~= "function" then return end
	if hide then
		if not hidden[texture] then
			local alpha = texture:GetAlpha()
			hidden[texture] = (issecretvalue and issecretvalue(alpha)) and 1 or alpha
			if follows[texture] then follows[texture]:SetAlpha(hidden[texture]) end
		end
		if not hooked[texture] then
			hooked[texture] = true
			hooksecurefunc(texture, "SetAlpha", HideAgain)
		end
		ns.alphaHolds[texture] = true -- (CineMode's fade: not to be written round, Frames.lua)
		HideAgain(texture)
	elseif hidden[texture] then
		local alpha = hidden[texture]
		hidden[texture] = nil
		ns.alphaHolds[texture] = false
		texture:SetAlpha(type(alpha) == "number" and alpha or 1)
	end
end

-- The buttons' rings we've tinted, so they go back to the game's.
local tinted = {}
-- (The day/night dial's ring on WoW Forever, MinimapCluster.DielFrame: art of its own,
-- told by its atlas's name.)
local DIAL_RING_WORDS = { "border", "ring", "frame-cycle" }
-- (WoW Forever's square buttons by the minimap: the tracking button's back. The
-- calendar's and the tracking button's gold frames are one picture with what's in
-- them (the calendar, the magnifying glass), drawn in several layers: one tinted copy
-- cut to the frame goes over them all, so what's in them keeps its colors.)
local SQUARE_BUTTON_ATLASES = { "ui-hud-minimap-button" }
local FRAME_ONLY_ATLASES = { "ui-hud-minimap-calendar-button", "ui-hud-minimap-tracking-button" }
local function Plain(value)
	return not (issecretvalue and issecretvalue(value)) and value or nil
end
-- The theme's color a little brighter for the game's art, which goes darker grey than
-- ours: by a quarter, or less so no part tops out (a gold capped at full red and green
-- would turn yellow-green).
local function Brighter(color)
	local top = math.max(color[1], color[2], color[3], 0.01)
	local lift = math.min(1.25, 1 / top)
	return color[1] * lift, color[2] * lift, color[3] * lift
end
local function IsButtonRing(region, inDial)
	if type(region) ~= "table" or not region.GetObjectType then return false end
	local okType, kind = pcall(region.GetObjectType, region)
	if not (okType and kind == "Texture") then return false end
	local ok, file = pcall(region.GetTexture, region)
	file = ok and Plain(file)
	if file == BUTTON_RING_ID then return true end
	if type(file) == "string" and file:lower():find(BUTTON_RING_PATH) then return true end
	local okAtlas, atlas = pcall(function() return region.GetAtlas and region:GetAtlas() end)
	atlas = okAtlas and type(Plain(atlas)) == "string" and atlas:lower() or nil
	if atlas then
		for _, name in ipairs(SQUARE_BUTTON_ATLASES) do
			if atlas == name then return true end
		end
		for _, name in ipairs(FRAME_ONLY_ATLASES) do
			if atlas == name then return "frame" end
		end
	end
	if not inDial then return false end
	local name = atlas or (type(file) == "string" and file:lower()) or ""
	for _, word in ipairs(DIAL_RING_WORDS) do
		if name:find(word, 1, true) then return true end
	end
	return false
end
local function EachButtonRing(visit)
	local seen = {}
	local cluster = _G.MinimapCluster
	local dial = type(cluster) == "table" and cluster.DielFrame or nil
	-- (The addon compartment's button, "1": all its art is its frame.)
	local box = _G.AddonCompartmentFrame
	local function Look(frame, depth, inDial, inBox)
		if type(frame) ~= "table" or seen[frame] or not frame.GetRegions then return end
		seen[frame] = true
		inDial = inDial or frame == dial
		inBox = inBox or (box ~= nil and frame == box)
		local okRegions, regions = pcall(function() return { frame:GetRegions() } end)
		for _, region in ipairs(okRegions and regions or {}) do
			local okType, kind = pcall(function() return region:GetObjectType() end)
			local found = inBox and okType and kind == "Texture" or IsButtonRing(region, inDial)
			if found then visit(region, found) end
		end
		if depth < 2 and frame.GetChildren then
			local okKids, kids = pcall(function() return { frame:GetChildren() } end)
			for _, kid in ipairs(okKids and kids or {}) do Look(kid, depth + 1, inDial, inBox) end
		end
	end
	Look(dial, 0)
	Look(box, 0)
	for _, name in ipairs(BUTTON_HOLDERS) do Look(_G[name], 0) end
end
-- A tinted copy of a button's art over it, cut to its frame (kind "frame").
-- (One per button, on top of all its layers, placed by the first of them showing.)
local copies = {}
local function FrameCopy(art)
	local owner = art:GetParent()
	local copy = copies[owner]
	if not copy then
		copy = owner:CreateTexture(nil, "OVERLAY", nil, 7)
		copy.mask = owner:CreateMaskTexture()
		copy.mask:SetTexture(ns.THEME_SQUARE_FRAME_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		copy:AddMaskTexture(copy.mask)
		copies[owner] = copy
	end
	copy:ClearAllPoints()
	copy:SetAllPoints(art)
	copy.mask:ClearAllPoints()
	copy.mask:SetAllPoints(art)
	return copy
end
local function TintButtons(color)
	for _, copy in pairs(copies) do copy:Hide() end
	if color then
		local r, g, b = Brighter(color)
		local placed = {}
		EachButtonRing(function(ring, kind)
			if kind == "frame" then
				local owner = ring:GetParent()
				if placed[owner] then return end
				-- (Only by one showing: a button's pressed art waits hidden.)
				local okAtlas, atlas = pcall(function() return ring:GetAtlas() end)
				if not (okAtlas and type(Plain(atlas)) == "string") then return end
				local okShown, shown = pcall(function() return ring:IsShown() end)
				if okShown and Plain(shown) == false then return end
				placed[owner] = true
				local copy = FrameCopy(ring)
				copy:SetAtlas(atlas)
				copy:SetDesaturated(true)
				copy:SetVertexColor(r, g, b, 1)
				copy:Show()
				return
			end
			tinted[ring] = true
			ring:SetDesaturated(true)
			ring:SetVertexColor(r, g, b, 1)
		end)
		return
	end
	for ring in pairs(tinted) do
		ring:SetDesaturated(false)
		ring:SetVertexColor(1, 1, 1, 1)
	end
	tinted = {}
end

-- The zone's bar: WoW Forever's zone button's art, retail's BorderTop, classic
-- clients' MinimapBorderTop.
local function ZoneBarArt()
	local cluster = _G.MinimapCluster
	local button = type(cluster) == "table" and cluster.ZoneTextButton or _G.MinimapZoneTextButton
	if type(button) == "table" and button.StateTexture then return button.StateTexture, button end
	if type(cluster) == "table" and cluster.BorderTop then return cluster.BorderTop, button end
	return _G.MinimapBorderTop, button
end
local zoneBar
local ZONE_CORNER = 8 -- (the panel shape's corners: the bar's short)
local ZONE_GAP = 2 -- (between the bar and the buttons at its ends)
-- (The game's bar runs on under the buttons at its ends, the calendar and the
-- tracking button, hidden by them; ours, with its line and shaped corners, would show
-- past them: it stops short of them.)
local function Edge(frame, side)
	if type(frame) ~= "table" or not frame.GetLeft then return nil end
	local ok, value = pcall(side == "left" and frame.GetLeft or frame.GetRight, frame)
	return ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value or nil
end
local function FitZoneBar(art)
	local cluster = _G.MinimapCluster
	local left, right = Edge(art, "left"), Edge(art, "right")
	local inLeft, inRight = 0, 0
	if left and right then
		local tracking = type(cluster) == "table" and cluster.Tracking
		local trackRight = Edge(tracking, "right")
		if trackRight and trackRight > left and trackRight < right then inLeft = trackRight + ZONE_GAP - left end
		local calendarLeft = Edge(_G.GameTimeFrame, "left")
		if calendarLeft and calendarLeft < right and calendarLeft > left then inRight = right - calendarLeft + ZONE_GAP end
	end
	zoneBar:ClearAllPoints()
	zoneBar:SetPoint("TOPLEFT", art, "TOPLEFT", inLeft, 0)
	zoneBar:SetPoint("BOTTOMRIGHT", art, "BOTTOMRIGHT", -inRight, 0)
end
-- (Our panel hangs on the cluster, not on the zone's button: the game hides
-- that button, or its art, in some places, and the panel stayed up empty.
-- It shows only while the game's bar would be drawn.)
local zoneBarOn, zoneBarArt = false, nil
local function ArtDrawn(art)
	local ok, visible = pcall(art.IsVisible, art)
	if not ok or (issecretvalue and issecretvalue(visible)) then return true end
	return visible and true or false
end
local function SyncZoneBar()
	if not zoneBar then return end
	zoneBar:SetShown(zoneBarOn and zoneBarArt ~= nil and ArtDrawn(zoneBarArt))
end
local zoneHooked = {}
local function WatchZoneArt(art, button)
	if zoneHooked[art] then return end
	zoneHooked[art] = true
	local function Later() C_Timer.After(0, SyncZoneBar) end
	for _, method in ipairs({ "Show", "Hide", "SetShown" }) do
		if type(art[method]) == "function" then hooksecurefunc(art, method, Later) end
	end
	-- (The frames it hangs on, up to the cluster: the button and whatever holds it.)
	local frame, cluster = type(button) == "table" and button or art:GetParent(), _G.MinimapCluster
	for _ = 1, 4 do
		if type(frame) ~= "table" or frame == cluster or frame == UIParent or not frame.HookScript then break end
		ns.TimedHookScript("Style/MinimapStyle.lua", frame, "OnShow", Later)
		ns.TimedHookScript("Style/MinimapStyle.lua", frame, "OnHide", Later)
		frame = frame:GetParent()
	end
end
-- (hide: Hide > Zone bar. The art hidden itself, not only its button: in CineMode
-- it ignores the button's alpha, Frames.lua's AddHeaderArt, and stayed up without
-- the zone's name, 2026-12-25.)
local function DressZoneBar(on, hide)
	local art, button = ZoneBarArt()
	if type(art) ~= "table" or not art.GetParent then return end
	if on and not zoneBar then
		-- (Under the zone's button, so its words show over it.)
		local holder = _G.MinimapCluster or art:GetParent()
		zoneBar = CreateFrame("Frame", nil, holder)
		zoneBar:SetAllPoints(art)
		zoneBar:EnableMouse(false)
		zoneBar.cineName = "Cinematic zone bar panel" -- (named in /cine debug mapback)
		local below = type(button) == "table" and button.GetFrameLevel and button:GetFrameLevel() or holder:GetFrameLevel() + 1
		zoneBar:SetFrameLevel(math.max(0, below - 1))
		zoneBar.themeSliceCorner = ZONE_CORNER
		zoneBar.back = zoneBar:CreateTexture(nil, "BACKGROUND", nil, -7)
		zoneBar.back:SetAllPoints()
		zoneBar.edges = ns.MakeStyleEdges(zoneBar, "BORDER")
		follows[art] = zoneBar
	end
	SetHidden(art, on or hide)
	if not zoneBar then return end
	zoneBarOn, zoneBarArt = on, art
	WatchZoneArt(art, button)
	SyncZoneBar()
	if not on then return end
	FitZoneBar(art)
	local back, edge = ns.ThemePanel()
	back = back or { 0.05, 0.05, 0.06, 0.85 }
	edge = edge or ns.ThemeRing() or { 0.5, 0.5, 0.5, 1 }
	local shaped = ns.DressThemeSlice(zoneBar, back[1], back[2], back[3], back[4] or 1, edge[1], edge[2], edge[3], 1)
	zoneBar.back:SetShown(not shaped)
	zoneBar.edges:SetShown(not shaped)
	if not shaped then
		ns.DressThemeGrain(zoneBar.back)
		zoneBar.back:SetVertexColor(back[1], back[2], back[3], back[4] or 1)
		ns.DressStyleEdges(zoneBar.edges, 1, edge[1], edge[2], edge[3], 1, false)
	end
end

-- The game's ring, grey and tinted (as the buttons' are, a little brighter than the
-- theme's color, which the grey darkens), or back as it was.
-- Grey, the game's frame is darker than our portraits' rings: a copy of it added
-- over it (ADD) brings it up to theirs, turning with it as the map does.
local ringsTinted, lifts = {}, {}
local RING_LIFT = 0.28
local function Lift(ring)
	local lift = lifts[ring]
	if lift then return lift end
	local okAtlas, atlas = pcall(function() return ring.GetAtlas and ring:GetAtlas() end)
	if not (okAtlas and type(Plain(atlas)) == "string") then return nil end
	local layer, sub = ring:GetDrawLayer()
	lift = ring:GetParent():CreateTexture(nil, layer or "ARTWORK", nil, math.min(7, (sub or 0) + 1))
	lift:SetAllPoints(ring)
	lift:SetAtlas(atlas)
	lift:SetDesaturated(true)
	lift:SetBlendMode("ADD")
	if ring.GetRotation and lift.SetRotation then
		local okTurn, turn = pcall(ring.GetRotation, ring)
		if okTurn and type(Plain(turn)) == "number" then lift:SetRotation(turn) end
		-- (Only while it's tinted, the copy shown: turned to the ring again as it
		-- shows, TintRings. Audit 2026-11-25: it kept turning the hidden copy.)
		hooksecurefunc(ring, "SetRotation", function(self, angle)
			if not ringsTinted[self] then return end
			if type(Plain(angle)) == "number" then lift:SetRotation(angle) end
		end)
	end
	lifts[ring] = lift
	return lift
end
local function TintRings(color)
	for _, name in ipairs(GAME_RINGS) do
		local ring = _G[name]
		if type(ring) == "table" and ring.SetDesaturated then
			if color then
				ringsTinted[ring] = true
				local r, g, b = Brighter(color)
				ring:SetDesaturated(true)
				ring:SetVertexColor(r, g, b, 1)
				local lift = Lift(ring)
				if lift then
					lift:SetVertexColor(r, g, b, RING_LIFT)
					-- (Turned as the ring is now: its hook rests while untinted. Audit 2026-11-25.)
					if ring.GetRotation and lift.SetRotation then
						local okTurn, turn = pcall(ring.GetRotation, ring)
						if okTurn and type(Plain(turn)) == "number" then lift:SetRotation(turn) end
					end
					lift:Show()
				end
			elseif ringsTinted[ring] then
				ringsTinted[ring] = nil
				ring:SetDesaturated(false)
				ring:SetVertexColor(1, 1, 1, 1)
				if lifts[ring] then lifts[ring]:Hide() end
			end
		end
	end
end

-- The dark just inside the ring, its circle on the map's edge.
local shade
local function SizeShade()
	local map = _G.Minimap
	if not (shade and map) then return end
	local wide = map:GetWidth()
	if type(wide) ~= "number" or (issecretvalue and issecretvalue(wide)) or wide <= 0 then return end
	shade:SetSize(wide / SHADE_INNER, wide / SHADE_INNER)
end

-- The square minimap: the map cut square (the mask other addons use for it),
-- the game's round ring hidden, GetMinimapShape saying SQUARE, and a border
-- round it. Off: the game's round mask back (WoW Forever's own atlas: its old
-- "Textures\\MinimapMask" left the map blank, engine rule
-- forever.minimap.mask-restore-atlas) and the shape as it was.
local SQUARE_MASK = "Interface\\ChatFrame\\ChatFrameBackground"
local ROUND_ATLAS = "ui-hud-minimap-frame-generic-mask"
local square = { on = false }
local function RoundMask()
	if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(ROUND_ATLAS) then return ROUND_ATLAS end
	return "Textures\\MinimapMask"
end
local function SetSquare(map, on, border, size, color)
	if on and not square.on then
		square.on = true
		square.before = _G.GetMinimapShape
		_G.GetMinimapShape = SquareShape
		square.maskOk = pcall(map.SetMaskTexture, map, SQUARE_MASK)
	elseif not on and square.on then
		square.on = false
		-- (Another addon's shape since ours: theirs, mask and all, left be.)
		if _G.GetMinimapShape == SquareShape then
			_G.GetMinimapShape = square.before
			pcall(map.SetMaskTexture, map, RoundMask())
		end
		square.before = nil
	end
	for _, name in ipairs(GAME_RINGS) do SetHidden(_G[name], on) end
	if on and border and not square.edges then
		square.edges = ns.MakeStyleEdges(map, "OVERLAY")
		square.edges:EnableMouse(false)
	end
	if square.edges then
		square.edges:SetShown(on and border)
		if on and border then
			ns.DressStyleEdges(square.edges, size, color[1], color[2], color[3], 1, true)
		end
	end
	if ns.UpdateMinimapButton then pcall(ns.UpdateMinimapButton) end -- (its spot on the edge: round or square)
end
-- (The tests': Tools/offline/squaremap.lua, /cine debug minimapstyle square.)
function ns.MinimapSquareState()
	return square.on, square.maskOk, square.edges ~= nil and square.edges:IsShown()
end

-- The border's color: the theme's ring color (black on a theme with none),
-- or one picked.
local BORDER_COLORS = { black = { 0, 0, 0 }, white = { 1, 1, 1 }, gold = { 0.93, 0.74, 0.34 } }
local function BorderColor(look)
	local pick = look.mmBorderColor
	if pick == "class" then
		local _, class = UnitClass("player")
		local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
		if color then return { color.r, color.g, color.b } end
	end
	return BORDER_COLORS[pick] or ns.ThemeRing() or BORDER_COLORS.black
end

-- Parts of the minimap hidden for good (the Hide rows; CineMode's own rows
-- only hide them in CineMode): alpha 0, held there, and no mouse.
local mouseKept = {}
local function HidePart(frame, hide)
	if type(frame) ~= "table" or type(frame.SetAlpha) ~= "function" then return end
	SetHidden(frame, hide and true or false)
	if not (frame.EnableMouse and frame.IsMouseEnabled) then return end
	if hide and mouseKept[frame] == nil then
		mouseKept[frame] = frame:IsMouseEnabled() and true or false
		pcall(frame.EnableMouse, frame, false)
	elseif not hide and mouseKept[frame] ~= nil then
		pcall(frame.EnableMouse, frame, mouseKept[frame])
		mouseKept[frame] = nil
	end
end
-- The zone name and clock moved inside the square map, and put back where
-- they were (their points and frame level kept).
local moved = {}
local function MoveInside(frame, on, map, point, x, y)
	if type(frame) ~= "table" or not frame.GetNumPoints then return end
	if on then
		if not moved[frame] then
			local kept = { level = frame:GetFrameLevel() }
			for i = 1, ns.NumPoints(frame) do kept[i] = { frame:GetPoint(i) } end
			moved[frame] = kept
		end
		frame:ClearAllPoints()
		frame:SetPoint(point, map, point, x, y)
		frame:SetFrameLevel(map:GetFrameLevel() + 10)
	elseif moved[frame] then
		local kept = moved[frame]
		moved[frame] = nil
		frame:ClearAllPoints()
		for _, at in ipairs(kept) do frame:SetPoint(unpack(at)) end
		frame:SetFrameLevel(kept.level)
	end
end
local function ZoneButton(cluster)
	return cluster and cluster.ZoneTextButton or _G.MinimapZoneTextButton
end
local scaled = false
-- look: the page's (false: the page off or another addon's minimap).
local function DressParts(map, look, squared, hideZone)
	local cluster = type(_G.MinimapCluster) == "table" and _G.MinimapCluster or nil
	local zoom = look and look.mmHideZoom == true
	HidePart(map.ZoomIn or _G.MinimapZoomIn, zoom)
	HidePart(map.ZoomOut or _G.MinimapZoomOut, zoom)
	local zone = ZoneButton(cluster)
	HidePart(zone, hideZone)
	HidePart(cluster and cluster.BorderTop, hideZone)
	HidePart(cluster and cluster.DielFrame, look and look.mmHideDial == true)
	HidePart(_G.MinimapNorthTag, squared) -- (classic clients' N: off a square map's corner)
	local inside = squared and look and look.mmHeaderInside == true and not hideZone
	if not InCombatLockdown() then
		pcall(MoveInside, zone, inside, map, "TOP", 0, -4)
		pcall(MoveInside, _G.TimeManagerClockButton, inside, map, "BOTTOMRIGHT", -4, 4)
	end
	local scale = look and tonumber(look.mmScale) or 1
	if (scale ~= 1 or scaled) and map.SetScale then
		pcall(map.SetScale, map, scale)
		scaled = scale ~= 1
	end
end
-- (The tests': Tools/offline/squaremap.lua, /cine debug minimapsquare.)
function ns.MinimapPartsState()
	local map, cluster = _G.Minimap, type(_G.MinimapCluster) == "table" and _G.MinimapCluster or nil
	local function Alpha(frame) return type(frame) == "table" and frame.GetAlpha and frame:GetAlpha() or "none" end
	local buttons, moves = 0, 0
	for _ in pairs(tinted) do buttons = buttons + 1 end
	for _, copy in pairs(copies) do if copy:IsShown() then buttons = buttons + 1 end end
	for _ in pairs(moved) do moves = moves + 1 end
	local zone = ZoneButton(cluster)
	local okAt, _, at = pcall(function() return zone:GetPoint(1) end)
	return { buttons = buttons, moved = moves, edge = BorderColor(Look()),
		scale = map and map.GetScale and map:GetScale(), zoom = Alpha(map and map.ZoomIn or _G.MinimapZoomIn),
		zone = Alpha(zone), dial = Alpha(cluster and cluster.DielFrame), zoneInside = okAt and at == map }
end

-- On but unchanged costs nothing (Tools/inert-plan.md, the user 2026-12-03):
-- every look the game's (no theme ring, round, its own border, size 1, nothing
-- hidden), no pass at each loading screen. Kept (ns.SettingsGate).
local Live, LiveAgain = ns.SettingsGate(function()
	if not ns.StyleOn("minimapStyle") then return false end
	if ns.ThemeRing() then return true end
	local look = Look()
	local border = look.mmBorderColor
	return look.mmSquare == true or (border ~= nil and border ~= "theme") or (tonumber(look.mmScale) or 1) ~= 1
		or look.mmHideZoom == true or look.mmHideZoneBar == true or look.mmHideDial == true
		or look.mmHeaderInside == true
end)
ns.MinimapStyleLive = Live -- (StylePages.lua's ns.SettleStyleToGame: the page changes anything)
local styled = false -- (the last pass was with a look of ours: the next puts it back)
function ns.RefreshMinimapStyle()
	local map = _G.Minimap
	if type(map) ~= "table" or not map.GetWidth then return end
	LiveAgain()
	styled = Live()
	local look, pageOn, others = Look(), ns.StyleOn("minimapStyle"), OthersSkinIt()
	local mine = pageOn and not others
	local squared = mine and not ns.isRetail and look.mmSquare == true and map.SetMaskTexture ~= nil
	local edge = BorderColor(look)
	local size = tonumber(look.mmSquareBorderSize) or 2
	SetSquare(map, squared, size > 0, size, edge)
	local color = pageOn and ns.ThemeRing()
	local on = color and not others and true or false
	TintRings(on and not squared and color or nil)
	-- (A theme with no ring color, the game's look: the buttons take the border's
	-- only when one's picked or the square map has one; otherwise the game's rings.)
	local picked = look.mmBorderColor ~= nil and look.mmBorderColor ~= "theme"
	local buttonColor = color or ((picked or (squared and size > 0)) and edge) or nil
	TintButtons(mine and look.mmButtons ~= false and buttonColor or nil)
	local hideZone = mine and look.mmHideZoneBar == true
	DressZoneBar(on and look.mmZoneBar ~= false and not hideZone, hideZone)
	DressParts(map, mine and look, squared, hideZone)
	local shaded = on and not squared and look.mmShade ~= false
	if shaded and not shade then
		local holder = CreateFrame("Frame", nil, map)
		holder:SetAllPoints()
		holder:SetFrameLevel(map:GetFrameLevel() + 1)
		holder:EnableMouse(false)
		shade = holder:CreateTexture(nil, "ARTWORK")
		shade:SetPoint("CENTER")
		shade:SetTexture(ns.THEME_MINIMAP_SHADE)
		ns.ThemeNoSnap(shade)
		ns.TimedHookScript("Style/MinimapStyle.lua", map, "OnSizeChanged", SizeShade)
	end
	if shade then
		shade:SetShown(shaded)
		SizeShade()
	end
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
local function Again() ns.RefreshMinimapStyle() end
watcher:SetScript("OnEvent", function()
	-- (Every look the game's and none on: nothing to do. 2026-12-03.)
	if not ns.db or not (styled or Live()) then return end
	ns.RefreshMinimapStyle()
	-- (Other addons' minimap shape and buttons, made a moment later.)
	C_Timer.After(1, Again)
	C_Timer.After(5, Again)
end)

-- For /cine debug minimapstyle: what this client's minimap has, and our state.
function ns.ReportMinimapStyle()
	local map = _G.Minimap
	print(("Cinematic: Minimap Style: page %s, square %s (mask set %s), theme ring %s, others skin it %s, shape %s, game %s"):format(
		tostring(ns.StyleOn("minimapStyle")), tostring(square.on), tostring(square.maskOk), tostring(ns.ThemeRing() ~= nil), tostring(OthersSkinIt()),
		tostring(type(_G.GetMinimapShape) == "function" and _G.GetMinimapShape() or "none"),
		tostring(select(4, GetBuildInfo()))))
	if map then
		print(("map %s x %s, level %s, strata %s"):format(tostring(map:GetWidth()), tostring(map:GetHeight()),
			tostring(map:GetFrameLevel()), tostring(map:GetFrameStrata())))
	end
	for _, name in ipairs(GAME_RINGS) do
		local art = _G[name]
		local okAtlas, atlas = pcall(function() return art and art.GetAtlas and art:GetAtlas() end)
		print(("  %s: %s%s"):format(name, art and "yes" or "no", art and (", alpha " .. tostring(art:GetAlpha())
			.. ", atlas " .. tostring(okAtlas and atlas) .. (ringsTinted[art] and ", tinted by us" or "")) or ""))
	end
	if shade then
		print(("shade shown %s, size %s"):format(tostring(shade:IsShown()), tostring(shade:GetWidth())))
	end
	local rings = 0
	EachButtonRing(function() rings = rings + 1 end)
	print(("button rings found %d, tinted %d"):format(rings, (function()
		local count = 0
		for _ in pairs(tinted) do count = count + 1 end
		return count
	end)()))
	-- (The day/night dial's parts, WoW Forever's MinimapCluster.DielFrame, to find its ring.)
	local cluster = _G.MinimapCluster
	local dial = type(cluster) == "table" and cluster.DielFrame or nil
	if not (dial and dial.GetRegions) then return print("  no DielFrame") end
	local function Dump(frame, label, depth)
		for i, region in ipairs({ frame:GetRegions() }) do
			local okFile, file = pcall(function() return region.GetTexture and region:GetTexture() end)
			local okAtlas, atlas = pcall(function() return region.GetAtlas and region:GetAtlas() end)
			print(("  %s #%d %s: %s %s%s"):format(label, i, tostring(region:GetObjectType()),
				tostring(okFile and file), tostring(okAtlas and atlas), tinted[region] and " (tinted)" or ""))
		end
		if depth < 2 then
			for i, kid in ipairs({ frame:GetChildren() }) do Dump(kid, label .. "." .. i, depth + 1) end
		end
	end
	Dump(dial, "DielFrame", 0)
	-- (The square buttons: every texture, tinted or copied or not.)
	for label, frame in pairs({ Tracking = cluster and cluster.Tracking, Calendar = _G.GameTimeFrame,
		AddOns = _G.AddonCompartmentFrame }) do
		if type(frame) == "table" and frame.GetRegions then
			local function Square(f, name, depth)
				for i, region in ipairs({ f:GetRegions() }) do
					if region:GetObjectType() == "Texture" then
						local okFile, file = pcall(function() return region:GetTexture() end)
						local okAtlas, atlas = pcall(function() return region:GetAtlas() end)
						print(("  %s #%d: %s %s, shown %s%s%s"):format(name, i, tostring(okFile and file),
							tostring(okAtlas and atlas), tostring(region:IsShown()), tinted[region] and " (tinted)" or "",
							copies[f] and copies[f]:IsShown() and " (frame copied)" or ""))
					end
				end
				if depth < 2 then
					for i, kid in ipairs({ f:GetChildren() }) do Square(kid, name .. "." .. (kid:GetName() or i), depth + 1) end
				end
			end
			Square(frame, label, 0)
		else
			print("  no " .. label)
		end
	end
	-- (And the art round the minimap left as it is: a frame to color that isn't found yet.)
	local function Others(frame, label, depth)
		local okRegions, regions = pcall(function() return { frame:GetRegions() } end)
		for i, region in ipairs(okRegions and regions or {}) do
			local okAtlas, atlas = pcall(function() return region.GetAtlas and region:GetAtlas() end)
			if okAtlas and type(atlas) == "string" and not tinted[region] then
				print(("  %s #%d: %s"):format(label, i, atlas))
			end
		end
		if depth < 2 then
			local okKids, kids = pcall(function() return { frame:GetChildren() } end)
			for i, kid in ipairs(okKids and kids or {}) do
				Others(kid, label .. "." .. (kid.GetName and kid:GetName() or i), depth + 1)
			end
		end
	end
	if cluster then Others(cluster, "Cluster", 0) end
end
-- The page: the Style hub's Minimap icon, and the Interface hub's Minimap
-- icon's last tab (StylePages.lua's SHOW_IN_TABS.minimap).
function ns.CreateMinimapStylePanel(kit)
	local L = ns.L
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Minimap Style"])
	local tabs = ns.PageTabs(content, ns.ShowInTabs("minimap"), ns.ShowInIndex("minimap", "Minimap Style"))
	title:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 8, -14)
	local intro = kit.PageIntro(content, title, L["How the minimap looks: its shape, border and ring."])
	local function Changed() ns.RefreshMinimapStyle() end
	local switch = kit.PageSwitch(content, "minimapStyle", L["Enable Page"],
		L["Turns this page's minimap look on or off."], intro, Changed)
	-- (Everything below is made the first time the page is needed, not at
	-- login: Options.lua's lazyPages, Tools/lazy-pages-plan.md. Not indented
	-- a step more, to keep the change small.)
	local function MakeBody()
	local stack = kit.Stack(switch, "check")
	local rows = ns.StyleRows(kit, content, stack, Changed, "minimapStyle")
	local function Square(db) return rows.On(db) and db.mmSquare == true end
	local function Bordered(db) return Square(db) and (tonumber(db.mmSquareBorderSize) or 0) > 0 end
	-- One section, one left edge: size, shape, then the square's own rows
	-- (greyed while it's round: the switch tree).
	stack:Header(content, L["Size and shape"])
	rows.Slider("mmScale", L["Size"], 50, 200, 5, "%d%%", 100, L["How big the minimap is."])
	if not ns.isRetail then -- (untested there: hidden)
		rows.Check("mmSquare", L["Square minimap"], L["Makes the minimap square."])
		rows.Slider("mmSquareBorderSize", L["Border size"], 0, 6, 1, "%d", nil,
			L["How thick the border round the square minimap is. 0: no border."], Square)
		local colors = kit.Dropdown(content, "mmBorderColor", {
			{ value = "theme", text = L["Theme"] },
			{ value = "black", text = L["Black"] },
			{ value = "white", text = L["White"] },
			{ value = "gold", text = L["Gold"] },
			{ value = "class", text = L["Class color"] },
		}, 160, Changed)
		if colors then
			local name = stack:Add(kit.Label(content, "GameFontHighlight", L["Border color:"]), "label")
			name:SetHeight(30) -- (as tall as its dropdown)
			name:SetJustifyV("MIDDLE")
			colors:SetPoint("LEFT", name, "RIGHT", 10, 0)
			kit.GreyUnless(colors, Bordered)
			kit.Tooltip(colors, L["Theme uses your theme's ring color, or black when it has none."])
		end
		rows.Check("mmHeaderInside", L["Zone name and clock inside"],
			L["Puts the zone name at the top of the square minimap and the clock in its corner."], Square)
	end
	-- Hide: the three on one line.
	stack:Header(content, L["Hide"])
	local function Plain(key, label, tip)
		local check = kit.Check(content, key, label, tip, function(value)
			ns.GetDB()[key] = value
			Changed()
			kit.Refresh()
		end)
		kit.GreyUnless(check, rows.On)
		return check
	end
	local zoom = stack:Add(Plain("mmHideZoom", L["Zoom buttons"], L["Hides the minimap's zoom buttons."]), "check")
	local last = Plain("mmHideZoneBar", L["Zone bar"], L["Hides the zone name bar over the minimap."])
	last:SetPoint("LEFT", zoom.Text or zoom.text, "RIGHT", 24, 0)
	local cluster = _G.MinimapCluster
	if type(cluster) == "table" and cluster.DielFrame then -- (WoW Forever's)
		local dial = Plain("mmHideDial", L["Day and night dial"], L["Hides the day and night dial on the minimap's edge."])
		dial:SetPoint("LEFT", last.Text or last.text, "RIGHT", 24, 0)
	end
	stack:Header(content, L["Ring and buttons"])
	rows.Check("mmButtons", L["Color the buttons' rings"],
		L["Colors the rings around minimap buttons in your theme's ring color, or the border color when it has none."])
	-- (These two need a theme with a ring color: hidden on one without, a
	-- line in their place. Last on the page, so hiding them leaves no gap.)
	local shade = rows.Check("mmShade", L["Shade inside the edge"],
		L["A little shading just inside the ring, so the map looks set into it."],
		function(db) return rows.On(db) and db.mmSquare ~= true end)
	local zoneLook = rows.Check("mmZoneBar", L["Zone bar in the theme's look"], L["Gives the zone name bar the theme's panel look."],
		function(db) return rows.On(db) and db.mmHideZoneBar ~= true end)
	local note = kit.Label(content, "GameFontDisableSmall",
		L["Shade and the zone bar's look come with themes that have a ring color."])
	note:SetPoint("TOPLEFT", shade, "TOPLEFT", 4, -6)
	local function Ringed()
		local ringed = ns.ThemeRing() ~= nil
		shade:SetShown(ringed)
		zoneLook:SetShown(ringed)
		note:SetShown(not ringed)
	end

	canvas:SetScript("OnShow", kit.PageShown(function()
		kit.Refresh()
		Ringed()
	end, content))
	end
	ns.LazyPageBody(canvas, "Minimap Style", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Minimap Style", L["Minimap Style"])
end
end) -- (ns.Module "style")
