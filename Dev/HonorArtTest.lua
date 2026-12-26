-- /cine debug honorart: the painted art the Crimson "Honor" mock-ups use, in the game. Nothing to do: it draws on
-- boards of its own and takes screenshots; no frame of yours, no setting and no theme is touched. A kit test
-- (Dev/TestKit.lua). Steps:
--   1 names    each file's id (a made-up path beside it: does a missing file say so?), and which of the game's atlases
--              sits where each piece is cut (C_Texture.GetAtlasElements: every name the client knows)
--   2 pieces   every piece on a board, cut by its place in the file: does it draw, is it the right picture
--   3 corners  the steel border at its three sizes with square corners, one mask over the panel, a mask per corner
--   4 together the pieces put together at real size: layers, tints, a live portrait under the ring, stretched parts
-- Into CinematicDB.honorArtTestLog. Dev copy only. The pictures: Tools/style-lab/out/honor-screen-2.png.
local _, ns = ...
local I = "Interface\\"

-- file, the size it had in Forever's art export
local FILES = {
	honor = { I .. "PVPFrame\\PvPHonorSystem", 1024, 1024 },
	fill = { I .. "PVPFrame\\PvPHonorSystemHorizontal", 256, 64 },
	steel = { I .. "FrameGeneral\\UIFrameVenthyr", 1024, 1024 },
	side = { I .. "FrameGeneral\\UIFrameVenthyrVertical", 64, 256 },
	hall = { I .. "CovenantSanctum\\CovenantSanctumVenthyr", 2048, 1024 },
	band = { I .. "QuestFrame\\QuestLogCampaignHeaders", 2048, 1024 },
	bar = { I .. "HUD\\UIUnitFrame2x", 2048, 1024 },
}
local FILE_ORDER = { "honor", "fill", "steel", "side", "hall", "band", "bar" }
-- name, file, left, top, right, bottom in its pixels
local PIECES = {
	{ "laurel ring", "honor", 650, 10, 888, 208 },
	{ "cloth", "honor", 20, 20, 600, 360 },
	{ "XP bar frame", "honor", 0, 386, 521, 430 },
	{ "XP bar fill", "fill", 0, 1, 256, 18 },
	{ "red rim", "steel", 2, 240, 205, 347 },
	{ "steel top left", "steel", 1, 519, 166, 683 },
	{ "steel top right", "steel", 1, 856, 166, 1020 },
	{ "steel bottom left", "steel", 1, 350, 167, 515 },
	{ "steel bottom right", "steel", 1, 687, 166, 851 },
	{ "steel top", "steel", 0, 1, 1024, 31 },
	{ "steel bottom", "steel", 0, 33, 1024, 62 },
	{ "steel left", "side", 1, 0, 31, 256 },
	{ "steel right", "side", 33, 0, 63, 256 },
	{ "steel ring", "hall", 55, 638, 291, 873 },
	{ "gem plate", "hall", 4, 922, 242, 1000 },
	{ "red band", "band", 1290, 284, 1660, 398 },
	{ "green band", "band", 646, 144, 1016, 258 },
	{ "gray band", "band", 646, 8, 1016, 122 },
	{ "bar", "bar", 446, 461, 634, 501 },
}
local BY_NAME = {}
for _, piece in ipairs(PIECES) do BY_NAME[piece[1]] = piece end

-- (128 x 128, its corners round over about 28. Asked when drawn: ns.TEXTURES comes with Options.lua, loaded later.)
local function RoundShape() return ns.TEXTURES .. "ActionRoundedMask" end
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local CLAMP = "CLAMPTOBLACKADDITIVE"

-- A part of a file (l, t, r, b in its pixels) on a frame, x and y from its top left, downwards.
local function Cut(on, file, l, t, r, b, x, y, w, h, layer, sub)
	local sheet = FILES[file]
	local tex = on:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
	tex:SetTexture(sheet[1])
	tex:SetTexCoord(l / sheet[2], r / sheet[2], t / sheet[3], b / sheet[3])
	tex:SetSize(w, h)
	tex:SetPoint("TOPLEFT", x, -y)
	return tex
end

local function Piece(on, name, x, y, w, h, layer, sub)
	local p = BY_NAME[name]
	return Cut(on, p[2], p[3], p[4], p[5], p[6], x, y, w, h, layer, sub)
end

local function Label(on, text, x, y)
	local line = on:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	line:SetPoint("TOPLEFT", x, -y)
	line:SetText(text)
end

-- A frame of ours whose lengths are the art's pixels, drawn at `scale`.
local function Pixels(on, x, y, w, h, scale)
	local f = CreateFrame("Frame", nil, on)
	f:SetScale(scale)
	f:SetSize(w / scale, h / scale)
	f:SetPoint("TOPLEFT", x / scale, -y / scale)
	return f, w / scale, h / scale
end

-- The red rim round x..h, cut in nine with its middle left out.
local function Rim(on, x, y, w, h, scale)
	local f, W, H = Pixels(on, x, y, w, h, scale)
	local p, c = BY_NAME["red rim"], 30
	local sx, sy = { p[3], p[3] + c, p[5] - c, p[5] }, { p[4], p[4] + c, p[6] - c, p[6] }
	local dx, dy = { 0, c, W - c, W }, { 0, c, H - c, H }
	for j = 1, 3 do
		for i = 1, 3 do
			if i ~= 2 or j ~= 2 then
				Cut(f, "steel", sx[i], sy[j], sx[i + 1], sy[j + 1], dx[i], dy[j], dx[i + 1] - dx[i], dy[j + 1] - dy[j], "OVERLAY")
			end
		end
	end
end

-- The steel border, its outer edge on x..h. way: "square", "one" (one mask cut in nine over the whole panel) or
-- "each" (a mask per corner). Returns what the masks answered.
local function Steel(on, x, y, w, h, scale, way)
	local f, W, H = Pixels(on, x, y, w, h, scale)
	local c = 165
	local corners = {
		Piece(f, "steel top left", 0, 0, 165, 164, "OVERLAY"), Piece(f, "steel top right", W - 165, 0, 165, 164, "OVERLAY"),
		Piece(f, "steel bottom left", 0, H - 165, 166, 165, "OVERLAY"),
		Piece(f, "steel bottom right", W - 165, H - 164, 165, 164, "OVERLAY"),
	}
	-- (The straight parts repeat: their file is as long as the part, so it wraps with no seam.)
	local function Rail(file, l, r, t, b, px, py, pw, ph)
		local tex = f:CreateTexture(nil, "ARTWORK")
		tex:SetTexture(FILES[file][1], file == "steel" and "REPEAT" or "CLAMP", file == "side" and "REPEAT" or "CLAMP")
		tex:SetTexCoord(l, r, t, b)
		tex:SetSize(pw, ph)
		tex:SetPoint("TOPLEFT", px, -py)
	end
	local across, down = W - 2 * c, H - 2 * c
	if across > 0 then
		Rail("steel", 0, across / 1024, 1 / 1024, 31 / 1024, c, -1, across, 30)
		Rail("steel", 0, across / 1024, 33 / 1024, 62 / 1024, c, H - 165 + 136, across, 29)
	end
	if down > 0 then
		Rail("side", 1 / 64, 31 / 64, 0, down / 256, 0, c, 30, down)
		Rail("side", 33 / 64, 63 / 64, 0, down / 256, W - 165 + 136, c, 30, down)
	end
	if way == "one" then
		local mask = f:CreateMaskTexture()
		mask:SetTexture(RoundShape(), CLAMP, CLAMP)
		local ok, err = pcall(function() mask:SetTextureSliceMargins(40, 40, 40, 40) end)
		mask:SetAllPoints(f)
		for _, tex in ipairs(corners) do tex:AddMaskTexture(mask) end
		return ("slice margins %s%s, masks on a corner %s"):format(ok and "taken" or "refused", err and (" (" .. tostring(err) .. ")") or "",
			tostring(corners[1].GetNumMaskTextures and corners[1]:GetNumMaskTextures()))
	elseif way == "each" then
		-- (Wider than the corner by its own far corners, so only the outer tip is cut.)
		local points = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }
		for i, tex in ipairs(corners) do
			local mask = f:CreateMaskTexture()
			mask:SetTexture(RoundShape(), CLAMP, CLAMP)
			mask:SetSize(210, 210)
			mask:SetPoint(points[i], f, points[i])
			tex:AddMaskTexture(mask)
		end
		return "four masks, masks on a corner " .. tostring(corners[1].GetNumMaskTextures and corners[1]:GetNumMaskTextures())
	end
	return "no mask"
end

local function Panel(on, x, y, w, h, scale, way)
	local o = 31 * scale - 1
	Cut(on, "honor", 20, 20, 20 + math.min(580, w / 0.6), 20 + math.min(340, h / 0.6), x + o, y + o, w - 2 * o, h - 2 * o, "BACKGROUND")
	return Steel(on, x, y, w, h, scale, way)
end

local function Board(w, h, scale)
	local board = CreateFrame("Frame", nil, UIParent)
	board:SetFrameStrata("HIGH")
	board:SetScale(scale or 1)
	board:SetSize(w, h)
	board:SetPoint("CENTER")
	return board
end

-- One bar: a dark ground and the game's gray bar, tinted.
local function Fill(on, x, y, w, h, part, r, g, b)
	local ground = on:CreateTexture(nil, "BORDER", nil, 1)
	ground:SetColorTexture(0.05, 0.04, 0.05, 0.94)
	ground:SetSize(w, h)
	ground:SetPoint("TOPLEFT", x, -y)
	local p = BY_NAME.bar
	Cut(on, "bar", p[3], p[4], p[3] + (p[5] - p[3]) * part, p[6], x, y, w * part, h, "BORDER", 2):SetVertexColor(r, g, b)
end

-- A live portrait cut to a circle, under a ring (its box, middle and hole in the art's pixels).
local function Face(on, unit, cx, cy, r, ring, mx, my, hole)
	local top = CreateFrame("Frame", nil, on)
	top:SetAllPoints()
	local face = top:CreateTexture(nil, "ARTWORK")
	face:SetSize(2.04 * r, 2.04 * r)
	face:SetPoint("CENTER", top, "TOPLEFT", cx, -cy)
	SetPortraitTexture(face, unit)
	local mask = top:CreateMaskTexture()
	mask:SetTexture(CIRCLE, CLAMP, CLAMP)
	mask:SetAllPoints(face)
	face:AddMaskTexture(mask)
	local p, k = BY_NAME[ring], r / hole
	Piece(top, ring, cx + (p[3] - mx) * k, cy + (p[4] - my) * k, (p[5] - p[3]) * k, (p[6] - p[4]) * k, "OVERLAY")
end

local function Overlap(a, b)
	local w = math.min(a[3], b[3]) - math.max(a[1], b[1])
	local h = math.min(a[4], b[4]) - math.max(a[2], b[2])
	if w <= 0 or h <= 0 then return 0 end
	local both = w * h
	return both / ((a[3] - a[1]) * (a[4] - a[2]) + (b[3] - b[1]) * (b[4] - b[2]) - both)
end

ns.TestKit.Define({
	name = "honorart",
	key = "honorArtTest",
	title = "Honor art",
	gamepad = false,
	about = "the Honor theme's painted art and rounded steel corners on boards, screenshots, nothing to do",
	files = { "Dev/HonorArtTest.lua" },
	steps = {
		{ key = "names", title = "files and atlas names", proven = "honorart qddf0, 2026-12-26, both clients: all 7 files, 18 of 19 pieces named", run = function(r)
			local function Id(path) return GetFileIDFromPath and GetFileIDFromPath(path) end
			local none = Id(I .. "PVPFrame\\CinematicNoSuchFile")
			r:Log("a made-up path's id: " .. tostring(none) .. (none and " (so an id proves nothing here, the shots decide)" or ""))
			local ids = {}
			for _, key in ipairs(FILE_ORDER) do
				local id = Id(FILES[key][1])
				if id then ids[id] = key end
				r:Verdict(id ~= nil and id ~= 0, ("%s: id %s"):format(FILES[key][1], tostring(id)))
			end
			if not (C_Texture and C_Texture.GetAtlasElements) then return r:Skip("no GetAtlasElements on this client: no atlas names") end
			local names = C_Texture.GetAtlasElements()
			local best, perFile = {}, {}
			for i, name in ipairs(names) do
				local info = C_Texture.GetAtlasInfo(name)
				local key = info and ids[info.file or 0]
				if key then
					perFile[key] = (perFile[key] or 0) + 1
					local at = { info.leftTexCoord, info.topTexCoord, info.rightTexCoord, info.bottomTexCoord }
					for _, p in ipairs(PIECES) do
						if p[2] == key then
							local w, h = FILES[key][2], FILES[key][3]
							local share = Overlap({ p[3] / w, p[4] / h, p[5] / w, p[6] / h }, at)
							if share > 0 and share > (best[p[1]] and best[p[1]].share or 0) then
								best[p[1]] = { share = share, name = name, info = info, w = w, h = h }
							end
						end
					end
				end
				-- (Spread out: tens of thousands of names, a table each.)
				if i % 800 == 0 then r:Sleep(0.03) end
			end
			r:Log(("%d atlas names on this client"):format(#names))
			for _, key in ipairs(FILE_ORDER) do r:Log(("%s: %d atlases in that file"):format(key, perFile[key] or 0)) end
			local found = 0
			for _, p in ipairs(PIECES) do
				local b = best[p[1]]
				if b then
					if b.share > 0.6 then found = found + 1 end
					local info = b.info
					r:Log(("%s: %s, same place %.0f%%, %s x %s points, pixels %.1f %.1f %.1f %.1f, repeats %s %s"):format(p[1], b.name,
						b.share * 100, tostring(info.width), tostring(info.height), info.leftTexCoord * b.w, info.topTexCoord * b.h,
						info.rightTexCoord * b.w, info.bottomTexCoord * b.h, tostring(info.tilesHorizontally), tostring(info.tilesVertically)))
				else
					r:Log(p[1] .. ": no atlas there in this file (by path only, or its atlas uses another file at this screen size)")
				end
			end
			r:Pass(("%d of %d pieces have an atlas in the same place"):format(found, #PIECES))
		end },
		{ key = "pieces", title = "every piece on a board", proven = "honorart qddf0, 2026-12-26, both clients: all draw; retail's gray bar is another picture", run = function(r)
			local board = Board(900, 520)
			for i, p in ipairs(PIECES) do
				local x, y = ((i - 1) % 5) * 180, math.floor((i - 1) / 5) * 130
				local w, h = p[5] - p[3], p[6] - p[4]
				local k = math.min(1, 165 / w, 100 / h)
				Piece(board, p[1], x + 6, y + 18, w * k, h * k)
				Label(board, p[1], x + 6, y + 2)
			end
			r:Shot("pieces", { behind = board })
			board:Hide()
			r:Pass(#PIECES .. " pieces drawn, the shot decides")
		end },
		{ key = "corners", title = "steel with round corners", proven = "honorart qddf0, 2026-12-26, both clients: one mask cut in nine rounds them", run = function(r)
			local ways = { { "square", "as the art is" }, { "one", "one mask" }, { "each", "a mask per corner" } }
			local board = Board(860, 540)
			for i, way in ipairs(ways) do
				local y = (i - 1) * 180
				Label(board, way[2], 0, y)
				local said = Panel(board, 0, y + 18, 494, 58, 0.165, way[1])
				Panel(board, 510, y + 18, 170, 106, 0.2, way[1])
				Panel(board, 690, y + 18, 170, 153, 0.2, way[1])
				r:Log(way[2] .. ": " .. said)
				if way[1] == "one" then r:Verdict(said:find("taken") ~= nil, "one mask cut in nine: " .. said) end
			end
			r:Shot("steel real size", { behind = board })
			board:Hide()
			local close = Board(550, 130, 2.2)
			for i, way in ipairs(ways) do
				Label(close, way[2], (i - 1) * 185, 0)
				Panel(close, (i - 1) * 185, 16, 170, 106, 0.2, way[1])
			end
			r:Shot("steel close up", { behind = close })
			close:Hide()
			r:Pass("three ways drawn, the shots decide")
		end },
		{ key = "together", title = "the pieces together", run = function(r)
			local board = Board(520, 270, 1.6)
			-- Your frame (the numbers of out/theme-verdicts/honor.py).
			local cx, cy, k = 72, 66, 29.5 / 53
			local x, x0, y = cx + 26.55, cx + 104 * k, cy - 24
			local w = x0 + 140 - x
			Cut(board, "honor", 20, 20, 20 + (w + 6) * 2, 132, x - 3, y - 3, w + 6, 56, "BACKGROUND")
			Piece(board, "red band", x, y - 1, w, 19.5, "BORDER")
			Fill(board, x0, y + 20, x + w - x0, 20, 0.82, 1, 0.17, 0.2)
			Fill(board, x0, y + 41.5, x + w - x0, 8.5, 0.55, 0.5, 0.6, 0.88)
			Rim(board, x - 5, y - 5, w + 10, 60, 0.27)
			Face(board, "player", cx, cy, 29.5, "laurel ring", 769, 108.5, 53)
			-- The small frame: party and pet.
			local px, py = 330, 66
			Cut(board, "honor", 20, 20, 228, 90, px + 10, py - 17.5, 104, 35, "BACKGROUND")
			Piece(board, "green band", px + 12, py - 16.5, 99, 12.5, "BORDER")
			Fill(board, px + 18.75, py - 3, 92.25, 11, 0.88, 1, 0.17, 0.2)
			Fill(board, px + 18.75, py + 9.5, 92.25, 6, 0.7, 0.5, 0.6, 0.88)
			Rim(board, px + 8, py - 19.5, 107, 39, 0.2)
			Face(board, "player", px, py, 15, "steel ring", 173.3, 755, 89.5)
			-- The cast bar: its ends and spike keep their shape, only the plain parts grow.
			local p, q, wide = BY_NAME["gem plate"], 0.62, 236
			local cuts = { 0, 60, 82, 156, 178, 238 }
			local grow, at = (wide - 238 * q) / 2, 20
			for i = 1, 5 do
				local part = (cuts[i + 1] - cuts[i]) * q + ((i == 2 or i == 4) and grow or 0)
				Cut(board, "hall", p[3] + cuts[i], p[4], p[3] + cuts[i + 1], p[6], at, 120, part, 78 * q, "ARTWORK")
				at = at + part
			end
			-- (Over the plate: its middle is painted dark.)
			local bar = BY_NAME.bar
			Cut(board, "bar", bar[3], bar[4], bar[5], bar[6], 20 + 24 * q + 1, 120 + 39 * q - 7.25, (wide - 48 * q) * 0.6, 14.5, "ARTWORK", 2)
				:SetVertexColor(1, 0.55, 0.2)
			-- The XP bar.
			local z = 463 / 521
			Piece(board, "XP bar fill", 37 * z, 200 + 10 * z, 471 * z * 0.58, 21 * z, "BORDER"):SetVertexColor(0.8, 0.55, 0.5)
			Piece(board, "XP bar frame", 0, 200, 463, 44 * z, "ARTWORK")
			-- The minimap's ring.
			Face(board, "player", 460, 160, 36, "steel ring", 173.3, 755, 89.5)
			r:Shot("together", { behind = board })
			board:Hide()
			r:Pass("drawn together, the shot decides")
		end },
	},
})
