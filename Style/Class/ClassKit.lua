-- The class looks' kits (the user, 2026-12-29: "Build all 13"): with a class's look on your frame, the rest of the screen in the same art:
-- the minimap's ring, the zone's panel, the cast bar's frame and an ornament at each end of action bar 1. Still pictures over the
-- game's own parts, which are see-through meanwhile and come back with None. Art and numbers: Media/make_class_kit.py.
-- Each part is left alone, and Kit.State() says why, where something else dresses it: our Minimap or cast bar page, another addon's
-- minimap, a map that turns with you, a cast bar locked to your frame, a standing bar 1. A square map (the user, 2026-12-29) wears the
-- ring laid along a square, in place of our Minimap page's plain border; a border color picked there is kept.
-- What moves out of the art's way: the zone's row (a little lower, its two buttons further out), the coordinates (into the map),
-- on a square map the mail and the addons' count.
-- Cost: 7 textures made once. No events but a fight's end, no OnUpdate: hooks on what the game, CineMode or our pages set now and then.
local ADDON_NAME, ns = ...
ns.Module("style", function()

local ART = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\" -- (never a name written out: the dev copy has its own folder, qd268)
local FILES = { deathknight = "DeathKnight", demonhunter = "DemonHunter" } -- (the others: the key with a capital)
-- Points. ring: its box from the map's middle (left, top, w, h); square: the same on a square map. zone: w, h. cast: its box from the bar's middle, then how far under it
-- the spell's name goes. bar: w, h, how far it hangs under the bar's lower edge, and how far it reaches
-- over the bar (a statue holding the bar's border: drawn over it, under the buttons).
local LOOKS = {
	paladin = { ring = { -111.7, -111.7, 223.4, 224.3 }, square = { -112.9, -112.6, 226.2, 225.9 }, zone = { 182.2, 30.3 }, cast = { -115.8, -14.6, 231.6, 45.5, 16.1 }, bar = { 117.3, 88.4, 11.9 }, sd = true },
	priest = { ring = { -112, -111.7, 224, 224.6 }, square = { -113.3, -112.6, 226.2, 226.5 }, zone = { 182.8, 27.1 }, cast = { -117.3, -13.3, 234.4, 42.9, 16.1 }, bar = { 97.6, 121.2, 5.4, 8.8 }, sd = true },
	demonhunter = { ring = { -111.7, -114.8, 223.4, 232.1 }, square = { -124.5, -120.1, 239, 238.4 }, zone = { 175.7, 27.1 }, cast = { -123.7, -14.3, 247.4, 44, 16.1 }, bar = { 109.5, 124.8, 10.3, 7.6 }, sd = true },
	evoker = { ring = { -113.6, -111.7, 227.1, 226.5 }, square = { -114.2, -112.9, 228.7, 228.4 }, zone = { 190.3, 33.1 }, cast = { -125, -18.4, 250.7, 48.3, 16.1 }, bar = { 120.5, 100.6, 9.1, 4.1 }, sd = true },
	shaman = { ring = { -111.4, -111.4, 225.3, 226.5 }, square = { -112.6, -113.6, 227.1, 229.3 }, zone = { 183.1, 30.6 }, cast = { -115, -16.1, 230, 47.8, 16.1 }, bar = { 90.5, 99.8, 6.9, 6.7 }, sd = true },
	warlock = { ring = { -112.6, -112.6, 225.3, 227.8 }, square = { -113.6, -116.7, 227.4, 232.8 }, zone = { 179.7, 27.1 }, cast = { -122.4, -13.3, 245.1, 43.2, 16.1 }, bar = { 79, 95.8, 9.5, 7 }, sd = true },
	hunter = { ring = { -111.7, -111.7, 223.4, 225.9 }, square = { -116.7, -113.6, 229.3, 228.7 }, zone = { 179.1, 29.3 }, cast = { -126.3, -18.7, 252.5, 51.6, 16.1 }, bar = { 95, 107.2, 7.4, 5.4 }, sd = true },
	deathknight = { ring = { -112, -111.4, 224, 227.8 }, square = { -112.9, -112.3, 225.9, 229.6 }, zone = { 184.7, 32.1 }, cast = { -114.8, -15.3, 229.8, 52.7, 16.1 }, bar = { 84.1, 113.3, 4.1, 6.1 }, sd = true },
	druid = { ring = { -114.8, -112.3, 227.1, 228.4 }, square = { -115.4, -115.1, 230.6, 232.1 }, zone = { 185.8, 36.3 }, cast = { -122.7, -19.7, 246.1, 52.1, 16.4 }, bar = { 149.1, 97.3, 9.2, 5 }, sd = true },
	rogue = { ring = { -112, -111.7, 223.7, 226.2 }, square = { -113.3, -113.9, 226.5, 229.3 }, zone = { 181, 29.6 }, cast = { -127.3, -26.3, 254.6, 62.4, 16.1 }, bar = { 91.9, 110.9, 9, 2.3 }, sd = true },
	monk = { ring = { -111.7, -111.7, 223.4, 225 }, square = { -112.9, -112.6, 226.2, 226.8 }, zone = { 181, 27.1 }, cast = { -126.3, -17.1, 252.5, 50.1, 16.1 }, bar = { 113.4, 85.7, 4.5, 4.6 }, sd = true },
	mage = { inset = 10, ring = { -111.7, -111.7, 223.4, 233.4 }, square = { -115.8, -114.8, 231.2, 237.1 }, zone = { 183.1, 29.6 }, cast = { -124, -15.6, 248.4, 46.8, 16.1 }, bar = { 107.6, 92.9, 7, 6.4 }, sd = true },
	warrior = { ring = { -112, -111.7, 226.5, 225 }, square = { -112.9, -112.9, 228.4, 227.1 }, zone = { 186.9, 28.4 }, cast = { -115.3, -13.8, 230.3, 45.5, 16.1 }, bar = { 120.2, 113.4, 17.7, 7 }, sd = true },
}
-- (The spell's name: its middle 8 under its top, the bar's 5.5: 2.5 between. Not read: a text's size can be secret.)
local NAME = -10 -- (the game's: its cast bar name's place)
-- (The coordinates go from 18 under the map to 18 over its lower edge, clear of the ring's gem. Under the ring, a quest list right below hid them, qd268.)
local COORDS = 36
local MAP = 198 -- (the game's map, across)
local LOW, DOWN = 2.5, 5               -- (the ornaments' ground under the buttons, level with the border's own lower edge: 5 hung 3 pixels under it, seen on Retail with the bar off the screen's edge, the user, 2026-12-29; the zone's row down from the screen's edge)
local MINIMAPS = { "SexyMap", "EllesmereUIMinimap", "BasicMinimap", "ElvUI" }

local Kit = {}
ns.ThemesTwoKit = Kit
local want, parts, why = nil, {}, {} -- (want: the look picked; parts: name -> its texture or frame, .on; why: name -> why it's left alone)
local function Plain(value) return value ~= nil and not (issecretvalue and issecretvalue(value)) end

-- The game's own parts, see-through while ours are on. What they're set to meanwhile is kept, and is what they go back to; a part of
-- ours that stands in for one (stand) takes the alpha it's given: CineMode fades the zone's bar and the bar's art by theirs.
local veiled, asked, stands, veiling = {}, {}, {}, false
local function Again(region)
	if veiling or not veiled[region] then return end
	veiling = true
	region:SetAlpha(0)
	veiling = false
end
local function Veil(region, on, stand)
	if not region then return end
	if stand then stands[region] = stand end
	if on == (veiled[region] or false) then return end
	if on then
		if asked[region] == nil then
			hooksecurefunc(region, "SetAlpha", function(self, alpha)
				if veiling or ns.DetachedWriting() or not Plain(alpha) then return Again(self) end
				asked[self] = alpha
				if veiled[self] and stands[self] then stands[self]:SetAlpha(alpha) end
				Again(self)
			end)
			if region.SetVertexColor then hooksecurefunc(region, "SetVertexColor", Again) end
		end
		local now = ns.OwnAlpha(region)
		asked[region] = Plain(now) and now or 1
		if stands[region] then stands[region]:SetAlpha(asked[region]) end
		veiled[region] = true
		ns.alphaHolds[region] = true -- (CineMode's fade: not to be written round, Frames.lua)
		return Again(region)
	end
	veiled[region] = nil
	ns.alphaHolds[region] = false
	region:SetAlpha(asked[region])
end

-- A game frame moved by so much from its own place; the game putting it somewhere else meanwhile is its place from then on.
local spots = {}
local function Near(a, b) return math.abs(a - b) < 0.01 end
local function Shift(frame, dx, dy)
	if not frame or ns.NumPoints(frame) ~= 1 then return end
	local point, to, toPoint, x, y = frame:GetPoint(1)
	if not (Plain(x) and Plain(y)) then return end
	local spot = spots[frame]
	if not (spot and spot.point == point and spot.to == to and Near(x, spot.atX) and Near(y, spot.atY)) then
		if dx == 0 and dy == 0 then return end -- (its spot kept: our Minimap page moves the zone's button into a square map, and puts it back where we had it)
		spot = { point = point, to = to, toPoint = toPoint, x = x, y = y }
	end
	spot.atX, spot.atY = spot.x + dx, spot.y + dy
	spots[frame] = (dx ~= 0 or dy ~= 0) and spot or nil
	frame:ClearAllPoints()
	frame:SetPoint(point, to, toPoint, spot.atX, spot.atY)
end

local function File(look) return ART .. (FILES[look.key] or look.key:gsub("^%l", string.upper)) end
-- (sd: it has coarse pictures too, for the Class set's Theme Look: Media/make_class_sd.py.)
local function Art(look, part) return File(look) .. part .. (look.sd and ns.ClassSD() and "SD" or "") end
local function Hook(frame, method, again)
	if frame and type(frame[method]) == "function" then hooksecurefunc(frame, method, again) end
end
local Soon

-- The minimap's ring, on what holds the game's own (it's drawn there, under the zoom buttons and the dial), and the coordinates inside it.
local function Shape() return type(_G.GetMinimapShape) == "function" and _G.GetMinimapShape() or "ROUND" end
-- (Our Minimap page's square map with nothing picked for its border: the frame goes round it. All else it sets: left alone.)
local function OursIsPlain()
	if not (ns.MinimapSquareState and ns.MinimapSquareState()) or ns.ThemeRing() then return false end
	local border = ns.StyleLook("minimapStyle").mmBorderColor
	return border == nil or border == "theme"
end
local function MapTaken()
	if not (_G.Minimap and _G.MinimapBackdrop and _G.MinimapCompassTexture) then return "not the game's own minimap" end
	if ns.MinimapStyleLive and ns.MinimapStyleLive() and not OursIsPlain() then return "our Minimap page dresses it" end
	for _, name in ipairs(MINIMAPS) do if C_AddOns.IsAddOnLoaded(name) then return name .. " dresses it" end end
	local shape = Shape()
	if shape ~= "ROUND" and shape ~= "SQUARE" then return "the map isn't round or square" end
	if GetCVarBool("rotateMinimap") then return "the map turns with you" end
end
local function ZoneTaken()
	local cluster = _G.MinimapCluster
	local button = cluster and cluster.ZoneTextButton
	if not (button and button.StateTexture) then return "not WoW Forever's zone bar" end
	local look = ns.MinimapStyleLive and ns.MinimapStyleLive() and ns.StyleLook("minimapStyle")
	if look and look.mmHideZoneBar == true then return "our Minimap page hides it" end
	if select(2, button:GetPoint(1)) == _G.Minimap then return "it's inside the map" end
end
local function Ring(look)
	local ring = parts.ring
	if look and not ring then
		ring = _G.MinimapBackdrop:CreateTexture(nil, "OVERLAY", nil, 2)
		parts.ring = ring
	end
	if not ring then return end
	ring.on = look ~= nil
	ring:SetShown(ring.on)
	ring.square = ring.on and Shape() == "SQUARE"
	-- (On a square map the game's ring is hidden already, by whoever made it square. Our page's plain border: under the frame's edge, out of sight.)
	local compass = _G.MinimapCompassTexture
	local was = veiled[compass]
	Veil(compass, ring.on and not ring.square)
	local ours = ns.MinimapSquareState and ns.MinimapSquareState()
	local edges = ns.MinimapSquareState and select(4, ns.MinimapSquareState())
	if ours then
		-- (The page hid it while it was see-through for us: whole is what it goes back to, or it's gone for good, q4bb4. The hold on it is the page's.)
		if was and not veiled[compass] then compass:SetAlpha(1) end
		ns.alphaHolds[compass] = true
	end
	if edges then edges:SetAlpha(ring.square and 0 or 1) end
	Veil(_G.MinimapCompassTextureUnderlay, ring.on)
	local coords = _G.MinimapCluster and _G.MinimapCluster.MinimapContainer and _G.MinimapCluster.MinimapContainer.PlayerCoords
		or _G.Minimap.PlayerCoords
	if coords and ring.on ~= (ring.coords ~= nil) then -- (over the map's picture while they're on it)
		local level = ring.coords or coords:GetFrameLevel()
		ring.coords = ring.on and level or nil
		coords:SetFrameLevel(ring.on and _G.Minimap:GetFrameLevel() + 10 or level)
	end
	if not look then return Shift(coords, 0, 0) end
	local box, wide = ring.square and look.square or look.ring, _G.Minimap:GetWidth()
	local k = ring.square and Plain(wide) and wide > 0 and wide / MAP or 1 -- (another addon's square map can be any size)
	ring:SetTexture(Art(look, ring.square and "MapSquare" or "MapRing"))
	ring:SetSize(box[3] * k, box[4] * k)
	ring:ClearAllPoints()
	ring:SetPoint("TOPLEFT", _G.Minimap, "CENTER", box[1] * k, -box[2] * k)
	Shift(coords, 0, COORDS)
end

-- The zone's panel, on its button, under its words. (WoW Forever's; retail's bar is another shape: left alone.)
local function Zone(look)
	local cluster = _G.MinimapCluster
	local button = cluster and cluster.ZoneTextButton
	local panel = parts.zone
	if look and not panel then
		panel = button:CreateTexture(nil, "BACKGROUND", nil, 2)
		panel:SetPoint("CENTER")
		parts.zone = panel
		if ns.DetachWhileFading then ns.DetachWhileFading(panel, "minimapheader") end
	end
	if not panel then return end
	panel.on = look ~= nil
	panel:SetShown(panel.on)
	Veil(button.StateTexture, panel.on, panel)
	Veil(button.AddTexture, panel.on)
	local out, down, inset = 0, 0, 0
	if look then
		panel:SetTexture(Art(look, "ZonePanel"))
		panel:SetSize(look.zone[1], look.zone[2])
		out, down, inset = look.zone[1] / 2 - button:GetWidth() / 2 + 1, DOWN, look.inset or 0
	end
	-- (Its row hangs on the button: the buttons beside it, the addons' count and the mail go down with it. Under the map: no need to.)
	Shift(button, 0, button:GetPoint(1) == "TOP" and -down or 0)
	Shift(cluster.Tracking, -out, 0)
	Shift(_G.GameTimeFrame, out, 0)
	Shift(_G.MinimapZoneText, inset, 0)
	Shift(_G.TimeManagerClockButton, -inset, 0)
end

-- A square frame's upper corners are where the mail and the addons' count hang: the mail goes into the map's corner, the count to the row's left end.
local cornered = false
local function Corners(square)
	local cluster, map, cal, count = _G.MinimapCluster, _G.Minimap, _G.GameTimeFrame, _G.AddonCompartmentFrame
	local mail, button, side = cluster and cluster.IndicatorFrame, cluster and cluster.ZoneTextButton, cluster and cluster.Tracking
	if not (mail and button and side and cal and count) then return end
	if square and select(2, button:GetPoint(1)) == map then square = false end -- (the whole row is inside the map)
	if not (square or cornered) then return end
	if square ~= cornered then
		cornered = square
		mail:SetFrameLevel(square and map:GetFrameLevel() + 10 or cluster:GetFrameLevel() + 1)
	end
	if not square then
		Shift(mail, 0, 0)
		return Shift(count, 0, 0)
	end
	local under = button:GetPoint(1) ~= "TOP" -- (Edit Mode's header underneath: the lower corners)
	local s = map:GetEffectiveScale() / cluster:GetEffectiveScale()
	local left, edge, from = map:GetLeft(), under and map:GetBottom() or map:GetTop(), button:GetLeft()
	local at, first, last = under and button:GetTop() or button:GetBottom(), side:GetLeft(), cal:GetLeft()
	if not (Plain(left) and Plain(edge) and Plain(from) and Plain(at) and Plain(first) and Plain(last)) then return end
	Shift(mail, left * s - from + 5, edge * s - at + (under and 5 or -5))
	Shift(count, first - 1 - count:GetWidth() / 2 - last - cal:GetWidth() / 2, (under and -1 or 1) * ((cal:GetHeight() + count:GetHeight()) / 2 - 1))
end

-- The cast bar's frame, over the bar where the game's was; the spell's name in its lower panel.
local function CastTaken()
	local bar = _G.PlayerCastingBarFrame
	if not (bar and bar.Border and bar.TextBorder and bar.Text) then return "not the game's own cast bar" end
	if bar.attachedToPlayerFrame or bar.look and bar.look ~= "CLASSIC" or bar.classicStyleCastBar then return "it's locked to your frame" end
	if ns.CastLookChanges and ns.CastLookChanges("PLAYER") then return "our cast bar page dresses it" end
end
local function Cast(look)
	local bar, frame = _G.PlayerCastingBarFrame, parts.cast
	if look and not frame then
		frame = bar:CreateTexture(nil, "ARTWORK", nil, 4)
		parts.cast = frame
		if bar.Background then -- (the game's grey stone, too light and of no frame's make: see-through black, as the health bars' empty part, the user, 2026-12-29)
			frame.ground = bar:CreateTexture(nil, "BACKGROUND", nil, 2)
			frame.ground:SetColorTexture(0, 0, 0, 0.5)
			frame.ground:SetAllPoints(bar.Background)
		end
	end
	if not frame then return end
	local was = frame.on
	frame.on = look ~= nil
	frame:SetShown(frame.on)
	Veil(bar.Border, frame.on)
	Veil(bar.TextBorder, frame.on)
	Veil(bar.Background, frame.on)
	if frame.ground then frame.ground:SetShown(frame.on) end
	local classic = not bar.look or bar.look == "CLASSIC" -- (locked to your frame, its name has another place: the game's to set)
	if classic and (was or frame.on) then
		bar.Text:ClearAllPoints()
		bar.Text:SetPoint("TOP", 0, look and -(look.cast[5] - 2.5) or NAME)
	end
	if not look then return end
	local box = look.cast
	frame:SetTexture(Art(look, "CastBar"))
	frame:SetSize(box[3], box[4])
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", bar, "CENTER", box[1], -box[2])
end

-- An ornament at each end of bar 1, hung on its first button's holder (the bar measures all it holds itself), as big as the game's
-- griffins would be. The page arrows stay the game's, over it beside the bar (outside it they were too far off: the user, 2026-12-29).
local function EndsTaken()
	local host, first = _G.MainActionBar, _G.ActionButton1
	local holder = first and first:GetParent()
	if not (host and host.EndCaps and host.EndCaps.LeftEndCap and holder and holder ~= host and holder:GetParent() == host) then return "not the game's own bar 1" end
	if host.isHorizontal == false then return "bar 1 stands" end
end
-- (WoW Forever's default layout has the menu and the bags in one row with bar 1: the right one goes past the bags, as the game's does.)
local function RightOf(host)
	local bags = _G.BagsBar
	local _, to = host.EndCaps.RightEndCap:GetPoint(1)
	if not bags or to ~= bags or not bags:IsVisible() then return host end
	local left, low, right, base = bags:GetLeft(), bags:GetBottom(), host:GetRight(), host:GetBottom()
	return left and low and right and base and left >= right - 5 and math.abs(low - base) < 20 and bags or host
end
-- (Bars of yours in one row with bar 1, as our Cinematic layout has bar 3: the ends go round them all, not over their buttons (the user,
-- 2026-12-29). How far past bar 1 the row reaches at each side, in the ends' own points; a bar hidden away by CineMode is shrunk
-- and off its place: then it stays as it was.)
local BARS = { "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7" }
local row = { left = 0, right = 0 }
local function Away(frame) return frame:GetScale() < 0.05 end
local function MeasureRow(host, scale)
	local left, low, wide = host:GetScaledRect()
	if not (Plain(left) and left and wide) or Away(host) then return end
	local from, to, near, rects = left, left + wide, 24 * scale, {}
	for _, name in ipairs(BARS) do
		local bar = _G[name]
		if bar and bar:IsVisible() then
			if Away(bar) then return end
			local x, y, w = bar:GetScaledRect()
			if Plain(x) and x and math.abs(y - low) < 8 * scale then rects[#rects + 1] = { x, x + w } end
		end
	end
	local grew = true
	while grew do
		grew = false
		for _, rect in ipairs(rects) do
			if rect[2] > to + 1 and math.abs(rect[1] - to) < near then to, grew = rect[2], true end
			if rect[1] < from - 1 and math.abs(rect[2] - from) < near then from, grew = rect[1], true end
		end
	end
	row.left, row.right = (left - from) / scale, (to - left - wide) / scale
end
local RowSoon
local function Ends(look)
	local host, ends = _G.MainActionBar, parts.ends
	if look and not ends then
		local holder = _G.ActionButton1:GetParent()
		ends = CreateFrame("Frame", nil, holder)
		ends:SetAllPoints(host)
		ends:EnableMouse(false)
		ends.left, ends.right = ends:CreateTexture(nil, "ARTWORK"), ends:CreateTexture(nil, "ARTWORK")
		ends.right:SetTexCoord(1, 0, 0, 1)
		parts.ends = ends
		if ns.DetachWhileFading then ns.DetachWhileFading(ends, "barart", ns.BarArtApart) end
		hooksecurefunc(host.EndCaps, "SetAlpha", function(_, alpha) if ends.on then ends:SetAlpha(alpha) end end)
		Hook(host, "ApplySystemAnchor", RowSoon)
		for _, name in ipairs(BARS) do -- (a bar shown, hidden, moved, resized, or back from CineMode)
			local bar = _G[name]
			if bar then
				for _, method in ipairs({ "ApplySystemAnchor", "UpdateGridLayout", "SetScale" }) do Hook(bar, method, RowSoon) end
				bar:HookScript("OnShow", RowSoon)
				bar:HookScript("OnHide", RowSoon)
			end
		end
	end
	if not ends then return end
	ends.on = look ~= nil
	ends:SetShown(ends.on)
	Veil(host.EndCaps.LeftEndCap.Texture, ends.on)
	Veil(host.EndCaps.RightEndCap.Texture, ends.on)
	if not look then return end
	local box, file = look.bar, Art(look, "BarEnd")
	ends:SetFrameLevel(host:GetFrameLevel() + (box[4] and 1 or 0))
	ends:SetScale(host.EndCaps:GetEffectiveScale() / ends:GetParent():GetEffectiveScale())
	ends:SetAlpha(host.EndCaps:GetAlpha())
	MeasureRow(host, host.EndCaps:GetEffectiveScale())
	local past = RightOf(host)
	for key, side in pairs({ left = "LEFT", right = "RIGHT" }) do
		local art = ends[key]
		art:SetTexture(file)
		art:SetSize(box[1], box[2])
		art:ClearAllPoints()
		art:SetPoint("BOTTOM" .. (key == "left" and "RIGHT" or "LEFT"), key == "left" and host or past, "BOTTOM" .. side,
			(key == "left" and 1 or -1) * ((box[4] or 0) - (past == host and row[key] or 0)), -box[3] - LOW)
	end
end
-- (Only the ends, once, a frame after the last of them: the map and the cast bar have no part in it.)
local rowWaits = false
function RowSoon()
	if rowWaits or not parts.ends.on then return end
	rowWaits = true
	C_Timer.After(0, function()
		rowWaits = false
		if parts.ends.on and want and not InCombatLockdown() then Ends(want) elseif want then Soon() end
	end)
end

local picked -- (the parts let in, nil: all)
local function Dress()
	local function Part(name, taken, dress)
		why[name] = want and taken or nil
		dress(want and not taken and want or nil)
	end
	local function Off(part) return picked and not picked[part] and "it's off" or nil end
	local map = want and (Off("minimap") or MapTaken())
	Part("ring", map, Ring)
	Part("zone", map or want and ZoneTaken() or nil, Zone)
	Corners(parts.ring ~= nil and parts.ring.on and parts.ring.square)
	Part("cast", want and (Off("cast") or CastTaken()), Cast)
	Part("ends", want and (Off("bar") or EndsTaken()), Ends)
end
-- (The action bar is locked in fights: then all of it waits for the end.)
local after = CreateFrame("Frame")
local function Now()
	if InCombatLockdown() then return after:RegisterEvent("PLAYER_REGEN_ENABLED") end
	after:UnregisterEvent("PLAYER_REGEN_ENABLED")
	Dress()
end
after:SetScript("OnEvent", Now)
local waiting = false
function Soon() -- (the game laid a part out again: after it's done, once)
	if waiting or not want then return end
	waiting = true
	C_Timer.After(0, function()
		waiting = false
		Now()
	end)
end

-- What can free a part, or take it: heard from the first look on, whether the part could be worn then or not (a map that turned at login never
-- got its ring back). Each frame's once.
local heard = {}
local function Hear(frame, ...)
	if not frame or heard[frame] then return end
	heard[frame] = true
	for i = 1, select("#", ...) do Hook(frame, (select(i, ...)), Soon) end
end
-- (Our cast bar page: dressed again only if it took the bar or gave it back, not at each step of a slider.)
local function CastAgain()
	if not want or picked and not picked.cast then return end
	local on = parts.cast ~= nil and parts.cast.on
	if (CastTaken() == nil) ~= on then Soon() end
end
local follows = false
-- (only: the Class set's parts, { minimap =, cast =, bar = }; nil, all.)
function Kit.Wear(on, key, only)
	on = on and (not only or only.minimap or only.cast or only.bar) and true or false
	picked = only
	if on and not follows then
		follows = true
		if ns.RefreshMinimapStyle then hooksecurefunc(ns, "RefreshMinimapStyle", Soon) end -- (our Minimap page: the map made square, round again)
		if ns.RefreshPlateCastStyle then hooksecurefunc(ns, "RefreshPlateCastStyle", CastAgain) end
	end
	if on then
		Hear(_G.MinimapCluster, "UpdateMinimapConfig", "SetHeaderUnderneath")
		Hear(_G.PlayerCastingBarFrame, "SetLook")
		Hear(_G.MainActionBar, "EditModeSetScale", "UpdateSystemSettingOrientation")
	end
	local look = on and LOOKS[key] or nil
	if look == want and not look then return end
	want = look
	Now()
end
for key, look in pairs(LOOKS) do look.key = key end
Kit.LOOKS, Kit.File, Kit.Art = LOOKS, File, Art
Kit.row = row -- (for the tests)
Kit.MapTaken, Kit.CastTaken = MapTaken, CastTaken -- (why it would be left alone, by the settings now: the builder page)
-- What a test reads: the look on, its parts (.on), why one is left alone, what's moved.
function Kit.State() return want, parts, why, spots end
end) -- (ns.Module "style")
