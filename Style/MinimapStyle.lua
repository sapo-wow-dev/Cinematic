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
DEFAULTS.mmScale = 1 -- the minimap's size over the game's own (kept from before 2026-12-25: the page sets the game's now, Edit below)
DEFAULTS.mmHideZoom = false -- the Hide rows: for good, not just in CineMode
DEFAULTS.mmHideZoneBar = false
DEFAULTS.mmHideRow = false -- (with it: the clock, tracking, calendar and addons' count go too)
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
	if not ns.DetachedWriting() and type(alpha) == "number" and not (issecretvalue and issecretvalue(alpha)) then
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
			local alpha = ns.OwnAlpha(texture)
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

-- The zone's bar: WoW Forever's zone button's art, retail's zone button's BorderTop
-- (looked for on the cluster till 2026-12-25: themes never reached it), classic
-- clients' MinimapBorderTop.
local function ZoneBarArt()
	local cluster = _G.MinimapCluster
	local button = type(cluster) == "table" and cluster.ZoneTextButton or _G.MinimapZoneTextButton
	if type(button) == "table" and button.StateTexture then return button.StateTexture, button end
	if type(button) == "table" and button.BorderTop then return button.BorderTop, button end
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
		-- (Retail's bar fades with its button in CineMode, WoW Forever's by itself, Frames.lua's
		-- AddHeaderArt: ours hangs on the button there, or it'd stay up when the button's gone.)
		local rides = type(button) == "table" and art == button.BorderTop
		local holder = rides and button or _G.MinimapCluster or art:GetParent()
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
	return square.on, square.maskOk, square.edges ~= nil and square.edges:IsShown(), square.edges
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
		-- (Placed by the game since, an Edit Mode change: that's where it goes back to.)
		if moved[frame] and select(2, frame:GetPoint(1)) ~= map then moved[frame] = nil end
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
-- The game's own Size and Header Underneath, Edit Mode's minimap settings, for the page (Style/MinimapPage.lua): read,
-- and written into the layout that's on as the raid-style party switch is (UI/GroupFrames.lua; engine rule
-- retail.editmode.raidstyleparty-writable). Edit Mode puts the row, the map and what's under them in their places.
-- Cost: a write per click, every frame of Edit Mode's set again by the game; reading, two calls as the page is drawn.
local L = ns.L
local Edit = {}
ns.MinimapEdit = Edit
local SETTING = Enum and Enum.EditModeMinimapSetting
local SIZE_LOW, SIZE_STEP = 50, 10
local waiting -- (written and not taken yet: { [setting] = shown value, index = its layout })
local function EditCluster()
	local cluster = _G.MinimapCluster
	return SETTING and SETTING.Size and SETTING.HeaderUnderneath and type(cluster) == "table" and cluster.GetSettingValue
		and Enum.EditModeSystem and Enum.EditModeSystem.Minimap and C_EditMode and C_EditMode.SaveLayouts and C_EditMode.SetActiveLayout
		and _G.EditModeManagerFrame and cluster or nil
end
function Edit.Has() return EditCluster() ~= nil end
local function Read(setting)
	local ok, value = pcall(function() return EditCluster():GetSettingValue(setting) end)
	return ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value or nil
end
-- (Taken: the game's own answer from here on.)
local function Now(setting)
	if waiting then
		local size, under = waiting[SETTING.Size], waiting[SETTING.HeaderUnderneath]
		if (not size or size == Read(SETTING.Size)) and (not under or under == Read(SETTING.HeaderUnderneath)) then waiting = nil end
	end
	return waiting and waiting[setting] or Read(setting)
end
function Edit.Size() return Edit.Has() and (Now(SETTING.Size) or 100) / 100 or 1 end
function Edit.Under() return Edit.Has() and Now(SETTING.HeaderUnderneath) == 1 end
-- What stands in the way of a write (UI/GroupFrames.lua's words), or nil, the layouts and the one that's on.
local function Active()
	if not Edit.Has() then return "none" end
	if InCombatLockdown() then return "fight" end
	if ns.GamepadUIOn and ns.GamepadUIOn() then return "pad" end
	if _G.EditModeManagerFrame:IsShown() then return "open" end
	local info = C_EditMode.GetLayouts()
	local presets = _G.EditModePresetLayoutManager
	presets = presets and presets:GetCopyOfPresetLayouts() or {}
	local index = waiting and waiting.index or info.activeLayout
	local layout = info.layouts[index - #presets]
	if not layout then return "preset", info, presets[index], index, #presets end
	return nil, info, layout, index, #presets
end
function Edit.Why() return (Active()) end
function Edit.WhyNot(why)
	if why == "pad" then return L["not with the gamepad UI on"] end
	if why == "full" then return L["you already have %d account layouts in Edit Mode; delete one there first"]:format(5) end
	return ns.GroupFrames.WhyNot(why)
end
-- (The game's own layouts can't be changed: a copy of the one that's on, under a name of its own.)
local function CopyOf(info, preset)
	local account, count, taken = Enum.EditModeLayoutType and Enum.EditModeLayoutType.Account or 1, 0, {}
	for _, layout in ipairs(info.layouts) do
		taken[layout.layoutName] = true
		if layout.layoutType == account then count = count + 1 end
	end
	local most = Constants and Constants.EditModeConsts and Constants.EditModeConsts.EditModeMaxLayoutsPerType or 5
	if type(most) ~= "number" then most = 5 end
	if not preset or count >= most then return nil end
	local name, n = preset.layoutName, 2
	while taken[name .. " " .. n] do n = n + 1 end
	preset.layoutName, preset.layoutType = name .. " " .. n, account
	info.layouts[#info.layouts + 1] = preset
	return preset
end
-- setting = value as it's shown (Size 50 to 200, Header Underneath 0 or 1). copy: on one of the game's layouts, a copy
-- is made and put on. Gives true, or false and why not.
local function WriteEdit(setting, value, copy)
	if Now(setting) == value then return true end
	local why, info, layout, index, presets = Active()
	local made
	if why == "preset" and copy then
		layout = CopyOf(info, layout)
		if not layout then return false, "full" end
		why, made = nil, layout.layoutName
	end
	if why then return false, why end
	local entry
	for _, system in ipairs(layout.systems) do
		if system.system == Enum.EditModeSystem.Minimap then
			for _, each in ipairs(system.settings) do if each.setting == setting then entry = each end end
		end
	end
	if not entry then return false, "missing" end
	entry.value = setting == SETTING.Size and math.floor((value - SIZE_LOW) / SIZE_STEP + 0.5) or value
	if ns.UnshrinkForLayout then ns.UnshrinkForLayout() end
	C_EditMode.SaveLayouts(info)
	if made then
		index = nil
		for i, each in ipairs(C_EditMode.GetLayouts().layouts) do if each.layoutName == made then index = presets + i end end
		if not index then return false, "refused" end
	end
	local mine = waiting or {}
	mine[setting], mine.index, mine.turn = value, index, (mine.turn or 0) + 1
	waiting = mine
	local turn = mine.turn
	C_EditMode.SetActiveLayout(index)
	-- (Not taken after all: said, and the page shows what the game has.)
	C_Timer.After(2, function()
		if waiting ~= mine or mine.turn ~= turn then return end
		waiting = nil
		if Read(setting) ~= value then ns.Print(Edit.WhyNot("refused")) end
		if ns.minimapPage then ns.minimapPage.Draw() end
	end)
	return true
end
-- As the Studio's keys, so they're in the same Undo. (One that can't be written is said, and stays.)
local function EditKey(setting, default, Get, ToShown)
	return { default = default, get = Get, set = function(value)
		local ok, why = WriteEdit(setting, ToShown(value), Edit.copyOk)
		if not ok then ns.Print(Edit.WhyNot(why)) end
	end }
end
if SETTING then
	Edit.SIZE = EditKey(SETTING.Size, 1, Edit.Size, function(value) return math.floor(value * SIZE_STEP + 0.5) * SIZE_STEP end)
	Edit.UNDER = EditKey(SETTING.HeaderUnderneath, false, Edit.Under, function(value) return value and 1 or 0 end)
end

-- Our own size, from before the page set the game's: from the corner by the screen's edge, so the map grows away from
-- its row (from its middle till 2026-12-25: over the row and off the screen). With the row under the map it stays from
-- the middle: from the corner it ran off the top of the screen (run q57f2); picking Under on the page makes it the game's.
local homePoints -- (where the game has it, while ours is on)
local dialPoint -- (and WoW Forever's day and night dial, which stands in the map's box, not on the map)
local function PlaceDial(map, scale)
	local dial = _G.MinimapCluster and _G.MinimapCluster.DielFrame
	if type(dial) ~= "table" or not dial.GetPoint then return end
	if scale then
		local point, to, relative, x, y = dial:GetPoint(1)
		if to ~= map and type(x) == "number" then dialPoint = { point, to, relative, x, y } end -- (the game's, or placed by it again)
		if not dialPoint then return end
		dial:ClearAllPoints()
		dial:SetPoint("CENTER", map, "CENTER", dialPoint[4] * scale, dialPoint[5] * scale)
	elseif dialPoint then
		if select(2, dial:GetPoint(1)) == map then
			dial:ClearAllPoints()
			dial:SetPoint(unpack(dialPoint))
		end
		dialPoint = nil
	end
end
local function PlaceMap(map, scale)
	local box = map:GetParent()
	local cluster = _G.MinimapCluster
	if scale > 1 and not Edit.Under() and type(cluster) == "table" and box == cluster.MinimapContainer then
		if not homePoints then
			homePoints = {}
			for i = 1, ns.NumPoints(map) do homePoints[i] = { map:GetPoint(i) } end
		end
		local x, y = (box:GetWidth() - map:GetWidth()) / 2, (box:GetHeight() - map:GetHeight()) / 2
		map:ClearAllPoints()
		map:SetPoint("TOPRIGHT", box, "TOPRIGHT", -x, -y)
		PlaceDial(map, scale)
	elseif homePoints then
		map:ClearAllPoints()
		for _, at in ipairs(homePoints) do map:SetPoint(unpack(at)) end
		homePoints = nil
		PlaceDial(map)
	end
end
local scaled = false
-- What a fight held back (the header's move, the map's size and place): the whole look again at its end. Listened
-- for only while something is. (MinimapPartsState's waiting: the tests'.)
local fightEnd
local function AfterFight()
	if not fightEnd then
		fightEnd = CreateFrame("Frame")
		fightEnd:SetScript("OnEvent", function(self)
			self:UnregisterEvent("PLAYER_REGEN_ENABLED")
			self.waiting = false
			ns.RefreshMinimapStyle()
		end)
	end
	if fightEnd.waiting then return end
	fightEnd.waiting = true
	fightEnd:RegisterEvent("PLAYER_REGEN_ENABLED")
end
-- look: the page's (false: the page off or another addon's minimap).
local function DressParts(map, look, squared, hideZone)
	local cluster = type(_G.MinimapCluster) == "table" and _G.MinimapCluster or nil
	local zoom = look and look.mmHideZoom == true
	HidePart(map.ZoomIn or _G.MinimapZoomIn, zoom)
	HidePart(map.ZoomOut or _G.MinimapZoomOut, zoom)
	local zone = ZoneButton(cluster)
	HidePart(zone, hideZone)
	HidePart(cluster and cluster.BorderTop, hideZone)
	local row = hideZone and look.mmHideRow == true
	HidePart(_G.TimeManagerClockButton, row)
	HidePart(_G.GameTimeFrame, row)
	HidePart(_G.AddonCompartmentFrame, row)
	local tracking = cluster and cluster.Tracking
	HidePart(tracking, row)
	HidePart(tracking and tracking.Button, row) -- (its mouse is the button's)
	HidePart(cluster and cluster.DielFrame, look and look.mmHideDial == true)
	HidePart(_G.MinimapNorthTag, squared) -- (classic clients' N: off a square map's corner)
	local inside = squared and look and look.mmHeaderInside == true and not hideZone
	if not InCombatLockdown() then
		pcall(MoveInside, zone, inside, map, "TOP", 0, -4)
		pcall(MoveInside, _G.TimeManagerClockButton, inside, map, "BOTTOMRIGHT", -4, 4)
	elseif inside or next(moved) then
		AfterFight()
	end
	local scale = look and tonumber(look.mmScale) or 1
	if (scale ~= 1 or scaled) and InCombatLockdown() and map.IsProtected and ns.Flag(map:IsProtected()) then
		AfterFight()
	elseif (scale ~= 1 or scaled) and map.SetScale then
		pcall(map.SetScale, map, scale)
		pcall(PlaceMap, map, scale)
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
		zone = Alpha(zone), dial = Alpha(cluster and cluster.DielFrame), zoneInside = okAt and at == map, bar = zoneBar,
		waiting = fightEnd ~= nil and fightEnd.waiting == true }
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
	local color = pageOn and ns.ThemeRing()
	local on = color and not others and true or false
	-- (Before the square hides the ring: its color put back sets its alpha too, so with a theme on
	-- the round ring stayed drawn over a map just made square, seen in game 2026-12-25.)
	TintRings(on and not squared and color or nil)
	SetSquare(map, squared, size > 0, size, edge)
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
pcall(watcher.RegisterEvent, watcher, "EDIT_MODE_LAYOUTS_UPDATED")
watcher:SetScript("OnEvent", function(_, event)
	-- (Edit Mode put the minimap back in its places: ours go on again, after it's done.)
	if event == "EDIT_MODE_LAYOUTS_UPDATED" then
		C_Timer.After(0, function()
			if ns.db and (styled or Live()) then ns.RefreshMinimapStyle() end
			if ns.minimapPage then ns.minimapPage.Draw() end
		end)
		return
	end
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
-- For the page's own drawn minimap (Style/MinimapPage.lua): its colors as here.
ns.MinimapStyleParts = { Brighter = Brighter, BorderColor = BorderColor, RING_LIFT = RING_LIFT, SHADE_INNER = SHADE_INNER }
end) -- (ns.Module "style")
