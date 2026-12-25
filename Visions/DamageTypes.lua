-- Damage Vision's types drawn with the game's own art: the group's race, Duel, Medal, Orb, Podium and Place call
-- (the gap bar, the two-player race track and the ladder are DamageVision.lua's), and the game's bar frames.
-- As there: in a fight the totals are secret, so nothing here does math on one. A bar's max is the top total, its
-- value a player's; what moves with it is anchored to the bar's fill. Your place, the order and classes are plain.
-- Each type's parts are made the first time it's drawn, on the display it's drawn on (the screen's or the page's).
-- The art is loaded from the game by path, never copied; a file this client lacks leaves its piece out.

local _, ns = ...
ns.Module("visions", function()
local P = ns.DamageVisionParts

local T = {}
ns.DamageTypes = T

-- name = { file, and the part of it used: left, top, right, bottom, of its width, height }
local MEDAL = "Interface\\Challenges\\challenges-"
local ART = {
	gold = { MEDAL .. "gold" }, silver = { MEDAL .. "silver" }, bronze = { MEDAL .. "bronze" }, copper = { MEDAL .. "copper" },
	glow = { MEDAL .. "metalglow" },
	ring = { "Interface\\UNITPOWERBARALT\\WowUI_Circular_Frame" },
	orb = { "Interface\\UNITPOWERBARALT\\Generic1_Circular_Fill", 32, 32, 96, 96, 128, 128 },
	laurel = { "Interface\\PVPFrame\\PvPHonorSystem", 655, 20, 883, 215, 1024, 1024 },
	swords = { "Interface\\Widgets\\worldstateuitextures", 64, 0, 102, 36, 512, 256 },
	strip = { "Interface\\LevelUp\\BossBanner", 50, 228, 396, 294, 512, 512 },
	line = { "Interface\\LevelUp\\LEVELUPTEX", 0, 11, 418, 18, 512, 512 },
	up = { "Interface\\LevelUp\\LEVELUPTEX", 370, 20, 400, 52, 512, 512 },
	-- (The race's panel: its flags have it baked in behind them, so the whole of it, in three.)
	panelLeft = { "Interface\\Widgets\\DragonridingWidgets", 0, 0, 46, 43, 512, 64 },
	panelMiddle = { "Interface\\Widgets\\DragonridingWidgets", 46, 0, 318, 43, 512, 64 },
	panelRight = { "Interface\\Widgets\\DragonridingWidgets", 318, 0, 364, 43, 512, 64 },
}
T.ART = ART
-- The game's bar frames, 256 x 64, the bar's hole 36 to 220 across and 21 to 43 down in each.
local FRAMES = { gold = "WowUI", bronze = "MetalBronze", steel = "MetalEternium", stone = "StoneDesign" }
T.FRAMES = FRAMES
local FRAME_PATH = "Interface\\UNITPOWERBARALT\\%s_Horizontal_Frame"
function T.FramePath(name) return FRAMES[name] and FRAME_PATH:format(FRAMES[name]) end

local missing = {} -- (art this client lacks)
T.missing = missing
local function Set(texture, name)
	local art = ART[name]
	if missing[name] or texture:SetTexture(art[1]) == false then
		missing[name] = true
		texture:SetTexture(nil)
		return false
	end
	if art[2] then
		texture:SetTexCoord(art[2] / art[6], art[4] / art[6], art[3] / art[7], art[5] / art[7])
	else
		texture:SetTexCoord(0, 1, 0, 1)
	end
	return true
end
local function Art(parent, name, width, height, layer, sub)
	local texture = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub)
	texture:SetSize(width, height)
	Set(texture, name)
	return texture
end
local function Above(parent, by) -- (a frame over parent's own parts)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetAllPoints()
	frame:SetFrameLevel(parent:GetFrameLevel() + by)
	return frame
end
local function MedalName(rank) return rank == 1 and "gold" or rank == 2 and "silver" or rank == 3 and "bronze" or "copper" end

-- A medal with the place on it from #4 down (or with its art missing). Touched only as the place changes.
-- (parent: the frame it's on; numbered over it.)
local function NewMedal(parent, size, font)
	local medal = Art(parent, "gold", size, size, "ARTWORK", 2)
	medal.number = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
	medal.number:SetPoint("CENTER", medal)
	function medal:Place(rank)
		if self.rank == rank then return end
		self.rank = rank
		local ok = Set(self, MedalName(rank))
		self.number:SetText((rank > 3 or not ok) and rank or "")
	end
	return medal
end
T.NewMedal = NewMedal

-- A frame of the game's round a bar, in eight pieces: its ends keep their shape at any width.
local CUT_X, CUT_Y = { 0, 48, 208, 256 }, { 0, 24, 40, 64 }
function T.Frame(bar, name, height)
	local path = T.FramePath(name)
	if path and missing[path] then path = nil end
	local frame = bar.gameFrame
	if not path then
		if frame then frame:Hide() end
		return false
	end
	if not frame then
		frame = Above(bar, 3)
		bar.gameFrame = frame
		for i = 1, 8 do frame[i] = frame:CreateTexture(nil, "ARTWORK") end
	end
	if frame.path ~= path or frame.height ~= height then
		if frame[1]:SetTexture(path) == false then
			missing[path] = true
			frame:Hide()
			return false
		end
		frame.path, frame.height, frame.name = path, height, name
		local k, n = height / 24, 0
		local inX, inY, outX, outY = 12 * k, 3 * k, 36 * k, 21 * k
		for column = 1, 3 do
			for row = 1, 3 do
				if column ~= 2 or row ~= 2 then
					n = n + 1
					local piece = frame[n]
					piece:SetTexture(path)
					piece:SetTexCoord(CUT_X[column] / 256, CUT_X[column + 1] / 256, CUT_Y[row] / 64, CUT_Y[row + 1] / 64)
					piece:ClearAllPoints()
					piece:SetPoint("TOPLEFT", bar, (row == 3 and "BOTTOM" or "TOP") .. (column == 3 and "RIGHT" or "LEFT"),
						column == 1 and -outX or column == 2 and inX or -inX, row == 1 and outY or row == 2 and -inY or inY)
					piece:SetPoint("BOTTOMRIGHT", bar, (row == 1 and "TOP" or "BOTTOM") .. (column == 1 and "LEFT" or "RIGHT"),
						column == 1 and inX or column == 2 and -inX or outX, row == 1 and -inY or row == 2 and inY or -outY)
				end
			end
		end
	end
	frame:Show()
	return true
end
-- How far the frame shown round a bar reaches over it.
local RISE = { gold = 10, bronze = 19, steel = 13, stone = 15 }
function T.Rise(bar)
	local frame = bar.gameFrame
	if not (frame and frame:IsShown()) then return 0 end
	return (RISE[frame.name] or 10) * frame.height / 24
end
-- A bar's edge: the game's frame if one is picked (and here), else its plain border.
function T.Edge(bar, _, height)
	if T.Frame(bar, ns.GetDB().damageVisionFrame, height) then bar.edges:Hide() end
end

local function Words(parent, look, font)
	local text = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
	P.StyleText(text, look)
	return text
end
local function RivalName(text, rival)
	if rival and P.Look().damageVisionRivalName then
		pcall(text.SetText, text, rival.name)
		text:SetTextColor(P.ClassColor(rival))
	else
		text:SetText("")
	end
end
-- Your color: behind or ahead.
local function Mine(rank, look)
	local behind, ahead = P.BarColors(look)
	return rank == 1 and ahead or behind
end
-- A bar as the gap: full the one ahead, filled the one behind (alone: full).
local function Gap(bar, rows, rank, look)
	local mine, rival = rows[rank], rows[P.Rival(rank)]
	if rival then
		P.SetBar(bar, (rank == 1 and mine or rival).totalAmount, (rank == 1 and rival or mine).totalAmount)
	else
		P.SetBar(bar, 1, 1)
	end
	local color = Mine(rank, look)
	bar:SetStatusBarColor(color[1], color[2], color[3], 1)
end
-- A player's round face: yours your portrait (or class icon), theirs their class's icon.
local function Face(dot, row, look)
	local kind = look.damageVisionDots
	if row.isLocalPlayer ~= true and kind == "portrait" then kind = "class" end
	dot:SetVertexColor(P.ClassColor(row))
	dot:Face(kind ~= "circle" and kind or nil, row.classFilename)
end
local function Ring(dot, size)
	dot.ring:Hide()
	dot.gameRing = dot.gameRing or Art(dot, "ring", 1, 1, "OVERLAY", 3)
	dot.gameRing:SetPoint("CENTER")
	dot.gameRing:SetSize(size * 2.1, size * 2.1)
end

-- The types. New(p, look): its parts on p, once. Dress(p, look): as the look says. Draw(p, rows, rank, top, look, was):
-- was, your place at the last read (nil: a new fight). Size(look): how wide and tall it is. noPlace: it says your
-- place itself. crownUp: its crown's middle, up from its top (nil: beside your place). noCrown: none.
local TYPES = {}
T.TYPES = TYPES

-- Race, the whole group: a clear bar a runner, its face on the fill's edge. Yours over the track, the rest under it.
local RUNNERS, PANEL = 5, 1.4
TYPES.raceGroup = {
	Size = function(look) return look.damageVisionWidth + 2 * (46 * PANEL - 4), 43 * PANEL end,
	New = function(p)
		p.left = Art(p, "panelLeft", 46 * PANEL, 43 * PANEL, "BACKGROUND")
		p.left:SetPoint("TOPLEFT")
		p.right = Art(p, "panelRight", 46 * PANEL, 43 * PANEL, "BACKGROUND")
		p.right:SetPoint("TOPRIGHT")
		p.middle = Art(p, "panelMiddle", 1, 43 * PANEL, "BACKGROUND")
		p.middle:SetPoint("TOPLEFT", p.left, "TOPRIGHT")
		p.middle:SetPoint("BOTTOMRIGHT", p.right, "BOTTOMLEFT")
		p.track = P.NewBar(p, 6)
		p.between = p.track:CreateTexture(nil, "ARTWORK")
		p.runners = {}
		for i = 1, RUNNERS do
			local lane = CreateFrame("StatusBar", nil, p.track)
			lane:SetAllPoints()
			lane:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
			lane:SetStatusBarColor(1, 1, 1, 0)
			lane.dot = P.NewDot(p.track, 18)
			p.runners[i] = lane
		end
	end,
	Dress = function(p, look)
		local height = math.max(3, math.floor(look.damageVisionBarHeight / 2))
		p.track:SetSize(look.damageVisionWidth, height)
		p.track:ClearAllPoints()
		p.track:SetPoint("CENTER", p, "TOP", 0, -36)
		P.DressBar(p.track, look, height)
		p.track.spark:Hide()
		if not ns.SetStyleTexture(p.between, look.damageVisionTexture) then p.between:SetTexture(P.BAR_TEXTURE) end
		p.between:ClearAllPoints()
		p.between:SetPoint("TOPLEFT", p.track:GetStatusBarTexture(), "TOPRIGHT")
		p.between:SetPoint("BOTTOMRIGHT", p.track, "BOTTOMRIGHT")
	end,
	Draw = function(p, rows, rank, top, look)
		local color, alone = Mine(rank, look), rows[2] == nil
		Gap(p.track, rows, rank, look)
		p.track:SetStatusBarColor(0.55, 0.55, 0.55, 0.6)
		p.between:SetVertexColor(color[1], color[2], color[3], 1)
		p.between:SetShown(not alone)
		for i, lane in ipairs(p.runners) do
			-- (Further down than the last: you in its place.)
			local index = i == RUNNERS and rank > RUNNERS and rank or i
			local row = rows[index]
			lane:SetShown(row ~= nil)
			lane.dot:SetShown(row ~= nil)
			if row then
				local you = index == rank
				P.SetBar(lane, top, row.totalAmount)
				local size = you and 26 or 18
				lane.dot:SetSize(size, size)
				if you then Ring(lane.dot, size) else lane.dot.ring:Show() end
				if lane.dot.gameRing then lane.dot.gameRing:SetShown(you) end
				lane.dot:Pin(lane:GetStatusBarTexture(), "RIGHT", you, p.track:GetHeight() / 2, true)
				Face(lane.dot, row, look)
				if you then lane.dot:SetVertexColor(color[1], color[2], color[3]) end
				lane.dot:Front(you)
			end
		end
	end,
}

-- Duel: two bars to the middle, yours from the left, your rival's from the right; the top total fills either.
local FACE = 40
TYPES.duel = {
	Size = function(look) return look.damageVisionWidth + 2 * (FACE + 12), math.max(FACE * 1.4, look.damageVisionBarHeight + 2) end,
	New = function(p, look)
		p.whole = P.NewBar(p, 16) -- (the dark behind both, and the frame round them)
		p.whole:SetPoint("CENTER")
		p.whole:SetStatusBarColor(0, 0, 0, 0)
		p.you, p.them = P.NewBar(p.whole, 16), P.NewBar(p.whole, 16)
		p.you:SetPoint("LEFT")
		p.them:SetPoint("RIGHT")
		p.them:SetReverseFill(true)
		p.over = Above(p.whole, 6)
		p.swords = Art(p.over, "swords", 34, 32)
		p.swords:SetPoint("CENTER")
		p.youFace, p.themFace = P.NewDot(p.over, FACE), P.NewDot(p.over, FACE)
		p.youFace:SetPoint("CENTER", p.whole, "LEFT", -FACE / 2 - 2, 0)
		p.themFace:SetPoint("CENTER", p.whole, "RIGHT", FACE / 2 + 2, 0)
		Ring(p.youFace, FACE)
		Ring(p.themFace, FACE)
		p.name = Words(p.over, look)
		p.name:SetPoint("TOP", p.themFace, "BOTTOM", 0, -8)
	end,
	Dress = function(p, look)
		local width, height = look.damageVisionWidth, look.damageVisionBarHeight + 2
		p.whole:SetSize(width, height)
		P.DressBar(p.whole, look, height)
		p.whole.spark:Hide()
		T.Edge(p.whole, look, height)
		for _, bar in ipairs({ p.you, p.them }) do
			bar:SetSize(width / 2, height)
			P.DressBar(bar, look, height)
			bar.track:Hide()
			bar.edges:Hide()
		end
		p.them.spark:Hide()
		P.StyleText(p.name, look)
	end,
	Draw = function(p, rows, rank, top, look)
		local color, rival = Mine(rank, look), rows[P.Rival(rank)]
		P.SetBar(p.you, top, rows[rank].totalAmount)
		p.you:SetStatusBarColor(color[1], color[2], color[3], 1)
		Face(p.youFace, rows[rank], look)
		p.them:SetShown(rival ~= nil)
		p.themFace:SetShown(rival ~= nil)
		if rival then
			P.SetBar(p.them, top, rival.totalAmount)
			p.them:SetStatusBarColor(P.ClassColor(rival))
			Face(p.themFace, rival, look)
		end
		RivalName(p.name, rival)
	end,
}

-- Medal: gold, silver, bronze, or copper with your place on it, the gap under it. A new place pops in.
local BIG = 84
TYPES.medal = {
	noPlace = true, crownUp = 6,
	Size = function(look) return math.max(BIG, look.damageVisionWidth * 0.4), BIG + 6 + math.max(4, look.damageVisionBarHeight * 0.45) end,
	New = function(p, look)
		p.glow = Art(p, "glow", BIG * 2, BIG * 2, "BACKGROUND")
		p.glow:SetBlendMode("ADD")
		p.medal = NewMedal(p, BIG, "GameFontNormalLarge")
		p.medal:SetPoint("TOP")
		p.glow:SetPoint("CENTER", p.medal)
		p.bar = P.NewBar(p, 6)
		p.bar:SetPoint("BOTTOM")
		p.name = Words(p, look)
		p.name:SetPoint("TOP", p.bar, "BOTTOM", 0, -4)
		p.pop = p.medal:CreateAnimationGroup()
		local grow = p.pop:CreateAnimation("Scale")
		grow:SetScaleFrom(1.35, 1.35)
		grow:SetScaleTo(1, 1)
		grow:SetDuration(0.4)
		grow:SetSmoothing("OUT")
	end,
	Dress = function(p, look)
		local height = math.max(4, look.damageVisionBarHeight * 0.45)
		p.bar:SetSize(look.damageVisionWidth * 0.4, height)
		P.DressBar(p.bar, look, height)
		p.bar.spark:Hide()
		P.StyleText(p.medal.number, look)
		P.StyleText(p.name, look)
	end,
	Draw = function(p, rows, rank, _, look, was)
		p.medal:Place(rank)
		p.glow:SetAlpha(rank == 1 and 0.55 or 0)
		if was and was ~= rank and not p.still then
			p.pop:Stop()
			p.pop:Play()
		end
		Gap(p.bar, rows, rank, look)
		RivalName(p.name, rows[P.Rival(rank)])
	end,
}

-- Orb: fills as you catch up, full when you lead. A clear upright bar, and a round fill cut to the bar's fill (a
-- frame that clips, over it: a secret value moves that too, engine rule forever.statusbar.secret-clip-edge).
local K = 0.62
TYPES.orb = {
	noPlace = true, crownUp = -12,
	Size = function() return 228 * K, 195 * K end,
	New = function(p)
		local across, up = 108 * K, 9.5 * K
		p.back = p:CreateTexture(nil, "BACKGROUND")
		p.back:SetTexture(P.DISC)
		p.back:SetSize(across, across)
		p.back:SetPoint("CENTER", 0, up)
		p.bar = CreateFrame("StatusBar", nil, p)
		p.bar:SetSize(across, across)
		p.bar:SetPoint("CENTER", 0, up)
		p.bar:SetOrientation("VERTICAL")
		p.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
		p.bar:SetStatusBarColor(1, 1, 1, 0)
		p.clip = CreateFrame("Frame", nil, p.bar)
		p.clip:SetAllPoints(p.bar:GetStatusBarTexture())
		p.clip:SetClipsChildren(true)
		p.holder = CreateFrame("Frame", nil, p.clip)
		p.holder:SetAllPoints(p.bar)
		p.fill = Art(p.holder, "orb", across, across)
		p.fill:SetPoint("CENTER")
		p.over = Above(p, 6)
		p.glow = Art(p.over, "glow", 150, 150, "BACKGROUND")
		p.glow:SetBlendMode("ADD")
		p.glow:SetPoint("CENTER", 0, up)
		p.ring = Art(p.over, "laurel", 228 * K, 195 * K)
		p.ring:SetPoint("CENTER")
		p.number = p.over:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		p.number:SetPoint("CENTER", 0, -58 * K)
	end,
	Dress = function(p, look)
		p.back:SetVertexColor(0, 0, 0, math.min(1, look.damageVisionTrack + 0.15))
		P.StyleText(p.number, look)
		p.number:SetTextColor(P.TextColor(look))
	end,
	Draw = function(p, rows, rank, _, look)
		if rank == 1 then P.SetBar(p.bar, 1, 1) else P.SetBar(p.bar, rows[1].totalAmount, rows[rank].totalAmount) end
		local color = Mine(rank, look)
		p.fill:SetVertexColor(color[1], color[2], color[3], 1)
		p.glow:SetAlpha(rank == 1 and 0.35 or 0)
		p.number:SetText(rank)
	end,
}

-- Podium: the top three, #1 in the middle; you in the third if you're further down.
-- (A step under each column holds its medal, and each face stands on the fill, not across it: low, your face
-- covered your place. Seen in game 2026-12-26. HEAD: a face's room over a full column.)
local COLUMN, TALL, STEP, BASE, HEAD, DIP = 44, 60, 54, 24, 26, 7
local function PodiumNames(p) return ns.GetDB().damageVisionPodiumNames and not (p and p.tile) end
local SPOTS = { 0, -STEP, STEP } -- (1st, 2nd and 3rd, across)
TYPES.podium = {
	noPlace = true, noCrown = true,
	Size = function(_, p) return COLUMN + 2 * STEP, HEAD + TALL + BASE + (PodiumNames(p) and 14 or 0) end,
	New = function(p, look)
		p.columns = {}
		for i = 1, 3 do
			local column = P.NewBar(p, TALL)
			column:SetSize(COLUMN, TALL)
			column:SetPoint("TOP", SPOTS[i], -HEAD)
			column:SetOrientation("VERTICAL")
			if column.SetRotatesTexture then column:SetRotatesTexture(true) end
			column.over = Above(column, 4)
			local base = column:CreateTexture(nil, "BACKGROUND")
			base:SetColorTexture(0, 0, 0, 0.65)
			base:SetPoint("TOPLEFT", column, "BOTTOMLEFT")
			base:SetPoint("BOTTOMRIGHT", 0, -BASE)
			column.medal = NewMedal(column.over, 22, "GameFontNormalSmall")
			column.medal:SetPoint("CENTER", column, "BOTTOM", 0, -BASE / 2)
			column.dot = P.NewDot(column.over, 26)
			column.name = Words(column.over, look)
			column.name:SetPoint("TOP", column, "BOTTOM", 0, -BASE - 3)
			column.name:SetWidth(STEP - 2)
			column.name:SetWordWrap(false)
			p.columns[i] = column
		end
	end,
	Dress = function(p, look)
		for _, column in ipairs(p.columns) do
			P.DressBar(column, look, 14)
			column.spark:Hide()
			P.StyleText(column.name, look)
		end
	end,
	Draw = function(p, rows, rank, top, look)
		for i, column in ipairs(p.columns) do
			local index = i == 3 and rank > 3 and rank or i
			local row = rows[index]
			column:SetShown(row ~= nil)
			if row then
				local you, dot = index == rank, column.dot
				P.SetBar(column, top, row.totalAmount)
				if you then
					local color = Mine(rank, look)
					column:SetStatusBarColor(color[1], color[2], color[3], 1)
				else
					local r, g, b = P.ClassColor(row)
					column:SetStatusBarColor(r, g, b, 0.6)
				end
				local size = you and 32 or 26
				dot:SetSize(size, size)
				if you then Ring(dot, size) else dot.ring:Show() end
				if dot.gameRing then dot.gameRing:SetShown(you) end
				dot:ClearAllPoints()
				dot:SetPoint("BOTTOM", column:GetStatusBarTexture(), "TOP", 0, -DIP)
				Face(dot, row, look)
				column.medal:Place(index)
				if PodiumNames(p) then -- (a page tile: too small to read)
					pcall(column.name.SetText, column.name, row.name)
				else
					column.name:SetText("")
				end
			end
		end
	end,
}

-- Place call: nothing till your place changes, then a banner for a few seconds (its fades the game's own
-- animation, no loop). p.still: held up (the page's tile).
TYPES.call = {
	noPlace = true, noCrown = true,
	Size = function() return 346, 66 end,
	New = function(p)
		local banner = CreateFrame("Frame", nil, p)
		banner:SetAllPoints()
		banner:Hide()
		p.banner = banner
		local strip = Art(banner, "strip", 346, 66, "BACKGROUND")
		strip:SetPoint("CENTER")
		local top, bottom = Art(banner, "line", 300, 5, "BORDER"), Art(banner, "line", 300, 5, "BORDER")
		top:SetPoint("CENTER", banner, "TOP", 0, -1)
		bottom:SetPoint("CENTER", banner, "BOTTOM", 0, 1)
		p.medal = NewMedal(banner, 64)
		p.medal:SetPoint("CENTER", -38, 0)
		p.glow = Art(banner, "glow", 150, 150, "BORDER", 1)
		p.glow:SetBlendMode("ADD")
		p.glow:SetPoint("CENTER", p.medal)
		p.number = banner:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
		p.number:SetPoint("LEFT", banner, "CENTER", 6, 0)
		p.up = Art(banner, "up", 22, 24)
		p.up:SetPoint("LEFT", p.number, "RIGHT", 8, 0)
		local anim = banner:CreateAnimationGroup()
		local function Fade(from, to, seconds, order)
			local fade = anim:CreateAnimation("Alpha")
			fade:SetFromAlpha(from)
			fade:SetToAlpha(to)
			fade:SetDuration(seconds)
			fade:SetOrder(order)
			return fade
		end
		Fade(0, 1, 0.25, 1)
		p.hold = Fade(1, 1, 3, 2)
		Fade(1, 0, 0.8, 3)
		anim:SetScript("OnFinished", function() banner:Hide() end)
		p.anim = anim
	end,
	Dress = function(p, look)
		P.StyleText(p.number, look)
		p.number:SetTextColor(P.TextColor(look))
		P.StyleText(p.medal.number, look)
	end,
	Draw = function(p, _, rank, _, _, was)
		if not p.still and (was == nil or was == rank) then return end
		local rose = p.still or rank < was
		p.medal:Place(rank)
		p.number:SetText("#" .. rank)
		p.up:SetShown(rose and rank < 5)
		p.glow:SetAlpha(rose and (rank == 1 and 0.7 or 0.4) or 0)
		p.banner:Show()
		p.anim:Stop()
		if p.still then return end
		p.hold:SetDuration(ns.GetDB().damageVisionCallHold or 3)
		p.anim:Play()
	end,
	Off = function(p)
		p.anim:Stop()
		p.banner:Hide()
	end,
}

-- The type of this file style is drawn as, if it's one of these. (The race: the group's; two runners is DamageVision.lua's.)
function T.For(style)
	if style == "race" then return ns.GetDB().damageVisionRunners == "group" and "raceGroup" or nil end
	return TYPES[style] and style ~= "raceGroup" and style or nil
end

-- Only this one's parts shown on display (nil: none).
function T.Show(display, name)
	for each, p in pairs(display.types or {}) do
		if each ~= name and p:IsShown() then
			if TYPES[each].Off then TYPES[each].Off(p) end
			p:Hide()
		end
	end
	if name and display.types and display.types[name] then display.types[name]:Show() end
end

-- As the look says now (a setting changed): what's made; the rest as it's made.
local function DressOne(display, name, look)
	local p, info = display.types[name], TYPES[name]
	p:SetSize(info.Size(look, p))
	info.Dress(p, look)
end
function T.Dress(display, look)
	for name in pairs(display.types or {}) do DressOne(display, name, look) end
end

-- Draws one on display, making it the first time; gives its size.
function T.Draw(display, name, rows, rank, top, look, was)
	display.types = display.types or {}
	local p = display.types[name]
	if not p then
		p = CreateFrame("Frame", nil, display)
		p:SetPoint("TOP")
		p.still, p.tile = display.still, display.look ~= nil
		p:SetSize(TYPES[name].Size(look, p))
		display.types[name] = p
		TYPES[name].New(p, look)
		DressOne(display, name, look)
	end
	T.Show(display, name)
	TYPES[name].Draw(p, rows, rank, top, look, was)
	return p:GetSize()
end
end) -- (ns.Module "visions")
