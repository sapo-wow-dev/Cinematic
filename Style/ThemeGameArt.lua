-- A style theme drawn with the game's own painted pieces (Hearthside: the player housing windows' timber,
-- planks and round window). Nothing of the game's is in the addon: each piece is named by its atlas and drawn
-- from the player's own game. A client without a piece, or with it at another size, has that part
-- drawn as the theme's plain look instead (ns.GameArt gives nil).
--
-- theme.gameArt = "timber" (StyleThemes.lua) asks for it. What uses it: shaped panels (ns.DressThemeSlice), the
-- unit frames' rows, name strip and portrait ring (UnitStyle.lua, the preview's too).
-- Cost: textures made once per panel or frame, placed again only when its size changes. Nothing runs by itself.
local _, ns = ...

-- Where each piece is, measured on the game's big sheets, in their pixels: its atlas's own box there (left, right,
-- top, bottom), then the part of it that's drawn (last: its pixels to a point, 2 unless said). The game has two sets of sheets, the small ones on a screen under
-- some 1200 lines, half the size and laid out their own way (run q6ce0, 2026-12-26), so a place on a sheet is
-- worked out from where the client says the atlas is, never kept as one.
local PIECES = {
	frame = { "housing-wood-frame", 2, 898, 2, 642, 2, 898, 2, 640 },
	thin = { "housing-simple-wood-frame", 1, 129, 1, 129, 1, 129, 1, 129, 1 },
	sign = { "housing-woodsign", 1, 373, 1, 57, 1, 373, 1, 57 },
	window = { "house-upgrade-radial-windowframe", 1, 513, 853, 1169, 30, 512, 858, 1169 },
	ring = { "housing-dashboard-fillbar-icon-frame", 139, 239, 891, 991, 139, 239, 891, 991 },
	planks = { "house-chest-nav-bg_primary", 1, 157, 131, 1427, 4, 148, 690, 1290 },
	planks2 = { "house-chest-nav-bg", 1, 157, 131, 1427, 4, 148, 690, 1290 },
}
local found = {}
-- A piece: { file, across, from, left, right, top, bottom, down, from }, its box in the pixels above; a place x of it
-- is at from + x * across on the client's sheet, y the same with down (Paint). nil where this client hasn't it, or
-- has it another size (another picture then).
function ns.GameArt(name)
	local piece = found[name]
	if piece ~= nil then return piece or nil end
	local want, info = PIECES[name], nil
	if C_Texture and C_Texture.GetAtlasInfo then info = C_Texture.GetAtlasInfo(want[1]) end
	local file = info and (info.file or info.filename)
	local wide, tall = want[3] - want[2], want[5] - want[4]
	piece = false
	if file and info.leftTexCoord and info.rightTexCoord and info.topTexCoord and info.bottomTexCoord
		and info.width and info.height and math.abs(info.width * (want[10] or 2) - wide) <= 2
		and math.abs(info.height * (want[10] or 2) - tall) <= 2 then
		local across, down = (info.rightTexCoord - info.leftTexCoord) / wide, (info.bottomTexCoord - info.topTexCoord) / tall
		piece = { file, across, info.leftTexCoord - want[2] * across, want[6], want[7], want[8], want[9], down,
			info.topTexCoord - want[4] * down }
	end
	found[name] = piece
	return piece or nil
end
-- What the client says of every piece, for a test's log.
function ns.GameArtReport()
	local lines = {}
	for name, want in pairs(PIECES) do
		local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(want[1])
		lines[#lines + 1] = ("%s (%s): %s; file %s, %sx%s, %s %s %s %s"):format(name, want[1],
			ns.GameArt(name) and "used" or "NOT used", tostring(info and (info.file or info.filename)),
			tostring(info and info.width), tostring(info and info.height), tostring(info and info.leftTexCoord),
			tostring(info and info.rightTexCoord), tostring(info and info.topTexCoord), tostring(info and info.bottomTexCoord))
	end
	table.sort(lines)
	return lines
end

-- The theme's game art, "timber" or nil. (own: as ns.ActiveStyleTheme's.)
function ns.ThemeGameArt(own)
	local art = ns.ActiveStyleTheme(own).gameArt
	return art and ns.GameArt("frame") and ns.GameArt("thin") and art or nil
end

local function Plain(value)
	if type(value) == "number" and not (issecretvalue and issecretvalue(value)) then return value end
end

local function Paint(texture, piece, left, right, top, bottom)
	texture:SetTexture(piece[1])
	local across, x, down, y = piece[2], piece[3], piece[8], piece[9]
	texture:SetTexCoord(x + left * across, x + right * across, y + top * down, y + bottom * down)
end

-- A frame in nine (the middle left out unless filled) round the box from one corner to the other. Each corner
-- keeps its shape; the sides stretch. cuts: the corners' size on the sheet, { left, top, right, bottom }.
local SIDES = { { 1, 1 }, { 3, 1 }, { 1, 3 }, { 3, 3 }, { 2, 1 }, { 2, 3 }, { 1, 2 }, { 3, 2 }, { 2, 2 } }
local function Pieces(frame, layer, sub)
	local set = {}
	for i = 1, #SIDES do
		set[i] = frame:CreateTexture(nil, layer, nil, sub)
		ns.ThemeNoSnap(set[i])
	end
	local tl, tr, bl, br = set[1], set[2], set[3], set[4]
	local function Between(piece, a, aPoint, b, bPoint)
		piece:SetPoint("TOPLEFT", a, aPoint)
		piece:SetPoint("BOTTOMRIGHT", b, bPoint)
	end
	Between(set[5], tl, "TOPRIGHT", tr, "BOTTOMLEFT")
	Between(set[6], bl, "TOPRIGHT", br, "BOTTOMLEFT")
	Between(set[7], tl, "BOTTOMLEFT", bl, "TOPRIGHT")
	Between(set[8], tr, "BOTTOMLEFT", br, "TOPRIGHT")
	Between(set[9], tl, "BOTTOMRIGHT", br, "TOPLEFT")
	return set
end
-- even: the bottom as the top's, turned over (the timber's vines are only at its bottom).
local function Dress(set, name, cuts, scale, alpha, filled, even)
	local piece = ns.GameArt(name)
	local across = { { piece[4], piece[4] + cuts[1] }, { piece[4] + cuts[1], piece[5] - cuts[3] }, { piece[5] - cuts[3], piece[5] } }
	local down = { { piece[6], piece[6] + cuts[2] }, { piece[6] + cuts[2], piece[7] - cuts[4] }, { piece[7] - cuts[4], piece[7] } }
	if even then down[3] = { piece[6] + cuts[2], piece[6] } end
	local low = even and cuts[2] or cuts[4]
	for i, side in ipairs(SIDES) do
		local x, y = across[side[1]], down[side[2]]
		Paint(set[i], piece, x[1], x[2], y[1], y[2])
		set[i]:SetAlpha(alpha or 1)
		set[i]:SetShown(i < 9 or filled or false)
	end
	set[1]:SetSize(cuts[1] * scale, cuts[2] * scale)
	set[2]:SetSize(cuts[3] * scale, cuts[2] * scale)
	set[3]:SetSize(cuts[1] * scale, low * scale)
	set[4]:SetSize(cuts[3] * scale, low * scale)
end
local function Hide(set) for _, texture in ipairs(set) do texture:Hide() end end

-- Planks over a box w by h (either nil: not known, the whole piece): one piece cut to its shape, so no seams.
-- On their side: the sheet has them standing.
local function DressPlanks(texture, w, h, alpha, r, g, b)
	local piece = ns.GameArt("planks") or ns.GameArt("planks2")
	if not piece then
		texture:SetTexCoord(0, 1, 0, 1)
		texture:SetColorTexture(r, g, b, 1)
		texture:SetAlpha(alpha)
		return
	end
	local long, wide = piece[7] - piece[6], piece[5] - piece[4]
	if w and h and w > 0 and h > 0 then
		local grow = math.max(w / (long / 2), h / (wide / 2), 1)
		long, wide = w * 2 / grow, h * 2 / grow
	end
	local right, left = piece[3] + piece[5] * piece[2], piece[3] + (piece[5] - wide) * piece[2]
	local top, bottom = piece[9] + piece[6] * piece[8], piece[9] + (piece[6] + long) * piece[8]
	texture:SetTexture(piece[1])
	texture:SetTexCoord(right, top, left, top, right, bottom, left, bottom)
	texture:SetAlpha(alpha)
end

-- A panel: planks in a timber frame with braced corners, vines in the lower two; a thin frame on one too small
-- for them, or whose size can't be read (a tooltip's on Forever).
local TIMBER, THIN = { 100, 90, 120, 105 }, { 12, 12, 12, 12 }
local TIMBER_TALL, TIMBER_MOST, TIMBER_LEAST = 370, 0.31, 58
local function Fit(frame)
	local panel = frame.gameArtPanel
	local w, h = Plain(frame:GetWidth()), Plain(frame:GetHeight())
	local wide, tall = w and math.floor(w + 0.5) or -1, h and math.floor(h + 0.5) or -1
	if panel.w == wide and panel.h == tall and panel.a == panel.wantA and panel.edgeA == panel.wantEdge then return end
	panel.w, panel.h, panel.a, panel.edgeA = wide, tall, panel.wantA, panel.wantEdge
	DressPlanks(panel.fill, w, h, panel.wantA, panel.r, panel.g, panel.b)
	if h and w and h >= TIMBER_LEAST and w >= TIMBER_LEAST * 1.5 then
		local cuts = TIMBER
		Dress(panel.edge, "frame", { cuts[1], cuts[2], cuts[1], cuts[4] }, math.min(TIMBER_MOST, h / TIMBER_TALL), panel.wantEdge)
	else
		Dress(panel.edge, "thin", THIN, 0.5, panel.wantEdge)
	end
end
function ns.HideGameArtPanel(frame)
	local panel = frame.gameArtPanel
	if not (panel and panel.on) then return end
	panel.on, panel.w = false, nil
	panel.fill:Hide()
	Hide(panel.edge)
end
function ns.DressGameArtPanel(frame, r, g, b, alpha, edgeAlpha)
	local panel = frame.gameArtPanel
	if not panel then
		panel = { fill = frame:CreateTexture(nil, "BACKGROUND", nil, -6), edge = Pieces(frame, "BACKGROUND", -5) }
		frame.gameArtPanel = panel
		local out = frame.themeSliceOut or 0
		panel.fill:SetPoint("TOPLEFT", 2 - out, out - 2)
		panel.fill:SetPoint("BOTTOMRIGHT", out - 2, 2 - out)
		for i, at in ipairs({ { "TOPLEFT", -1, 1 }, { "TOPRIGHT", 1, 1 }, { "BOTTOMLEFT", -1, -1 }, { "BOTTOMRIGHT", 1, -1 } }) do
			panel.edge[i]:SetPoint(at[1], at[2] * out, at[3] * out)
		end
		-- (Dressed as it's shown, sized a moment later: fitted again then, while this art's on it.)
		frame:HookScript("OnSizeChanged", function(self) if self.gameArtPanel.on then Fit(self) end end)
	end
	panel.on = true
	panel.r, panel.g, panel.b, panel.wantA, panel.wantEdge = r, g, b, alpha or 1, edgeAlpha or 1
	panel.fill:Show()
	Fit(frame)
end

-- The unit frames' rows: planks and timber round them, on the rows' shadow (its box reaches SHADOW past them).
-- small: the pet's and party's, in the thin frame. on nil: off.
local SHADOW, ROWS_OUT = 11, 5
function ns.DressGameArtRows(shadow, on, small)
	local rows = shadow.gameArtRows
	if not on then
		if rows then
			rows.fill:Hide()
			Hide(rows.edge)
		end
		return
	end
	if not rows then
		rows = { fill = shadow:CreateTexture(nil, "BACKGROUND", nil, -7), edge = Pieces(shadow, "BACKGROUND", -6) }
		shadow.gameArtRows = rows
		local inset = SHADOW - ROWS_OUT
		rows.fill:SetPoint("TOPLEFT", inset + 1, -inset - 1)
		rows.fill:SetPoint("BOTTOMRIGHT", -inset - 1, inset + 1)
		for i, at in ipairs({ { "TOPLEFT", 1, -1 }, { "TOPRIGHT", -1, -1 }, { "BOTTOMLEFT", 1, 1 }, { "BOTTOMRIGHT", -1, 1 } }) do
			rows.edge[i]:SetPoint(at[1], at[2] * inset, at[3] * inset)
		end
	end
	local back = ns.ThemePanel() or { 0.17, 0.115, 0.085 }
	local w, h = Plain(shadow:GetWidth()), Plain(shadow:GetHeight())
	rows.fill:Show()
	DressPlanks(rows.fill, w, h, 1, back[1], back[2], back[3])
	if small then
		Dress(rows.edge, "thin", THIN, 0.4)
	else
		Dress(rows.edge, "frame", { 100, 90, 100, 90 }, h and math.min(0.2, (h - 12) / 200) or 0.2, 1, false, true)
	end
end
-- The name's strip as a wood sign.
function ns.DressGameArtSign(plate, on)
	local sign = plate.gameArtSign
	if not (on and ns.GameArt("sign")) then
		if sign then Hide(sign) end
		return
	end
	if not sign then
		sign = Pieces(plate, "BACKGROUND", -1)
		for i, at in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do sign[i]:SetPoint(at) end
		plate.gameArtSign = sign
	end
	Dress(sign, "sign", { 22, 22, 22, 22 }, 0.3, 1, true)
end

-- The portrait's ring: the round window on a big portrait, a plain wood ring on a small one. PICTURE: what
-- shows of a portrait cut to a circle (its radius, in the portrait's widths: Media/make_shape_art.py's cut).
local PICTURE = 0.424
local WINDOW_X, WINDOW_Y, WINDOW_HOLE, WINDOW_OUT = 271, 1027, 115, 165 -- (on its sheet: its middle, where the glass ends, its rim)
local RING_HOLE = 39
local OUT_HOLE = 29 / 128 -- (PortraitCircleOut: its hole's radius, in its own width)
local BIG = 45 -- (a portrait this wide has the window)
-- Which one a portrait gets, "window", "ring" or nil, and how far it reaches past the portrait's edge, in its widths.
function ns.GameArtRing(shape, wide)
	if shape ~= "circle" or not ns.ThemeGameArt() then return nil end
	if wide and wide >= BIG and ns.GameArt("window") then return "window", PICTURE * WINDOW_OUT / WINDOW_HOLE - 0.5 end
	return ns.GameArt("ring") and "ring" or nil, 0
end
-- Draws it round portrait, on holder (a frame over the picture). kind nil: off.
function ns.DressGameArtRing(holder, portrait, wide, kind)
	local art = holder.gameArtRing
	if not kind then
		if art then art:Hide() end
		return
	end
	if not art then
		art = holder:CreateTexture(nil, "OVERLAY", nil, 1)
		ns.ThemeNoSnap(art)
		holder.gameArtRing = art
	end
	local piece = ns.GameArt(kind)
	Paint(art, piece, piece[4], piece[5], piece[6], piece[7])
	art:ClearAllPoints()
	local scale = wide * PICTURE / (kind == "window" and WINDOW_HOLE or RING_HOLE)
	if kind == "window" then
		art:SetPoint("TOPLEFT", portrait, "CENTER", (piece[4] - WINDOW_X) * scale, (WINDOW_Y - piece[6]) * scale)
	else
		art:SetPoint("CENTER", portrait, "CENTER")
	end
	art:SetSize((piece[5] - piece[4]) * scale, (piece[7] - piece[6]) * scale)
	-- (The window's dark band inside its wood cut away: the picture has that room.)
	local hole = holder.gameArtHole
	if kind == "window" and not hole then
		hole = holder:CreateMaskTexture()
		ns.ThemeNoSnap(hole)
		hole:SetTexture(ns.ThemePortraitOut("circle"), "CLAMPTOWHITE", "CLAMPTOWHITE")
		holder.gameArtHole = hole
	end
	if hole then
		if kind == "window" then
			hole:ClearAllPoints()
			hole:SetPoint("CENTER", portrait, "CENTER")
			hole:SetSize(wide * PICTURE / OUT_HOLE, wide * PICTURE / OUT_HOLE)
		end
		if (kind == "window") ~= (holder.gameArtHoled or false) then
			holder.gameArtHoled = kind == "window"
			if holder.gameArtHoled then art:AddMaskTexture(hole) else art:RemoveMaskTexture(hole) end
		end
	end
	art:Show()
end
