-- /cine debug questframeart: the game's quest window art, for a "Quest window" emote
-- card (2026-12-19, the user: "probe to find game assets"). Nothing to do.
--   1 list   the atlases the window is made of (size, sheet, coords), the
--            textures on QuestFrame itself (read while hidden, never shown) and
--            its fonts
--   2 draw   that art on three cards of our own at the emote card's size, at
--            1x and 2x, a screenshot each: the game's portrait corner with the
--            parchment stretched whole, the same with the parchment cut in nine
--            (torn right and bottom edges mirrored to the left and top), and
--            the frame without the portrait
-- Into CinematicDB.questFrameArtTestLog. Dev copy only.
local _, ns = ...

local PAPER = "QuestBG-Parchment"
local ATLASES = {
	PAPER, "UI-Frame-PortraitMetal-CornerTopLeft", "UI-Frame-Metal-CornerTopLeft", "UI-Frame-Metal-CornerTopRight",
	"UI-Frame-Metal-CornerBottomLeft", "UI-Frame-Metal-CornerBottomRight", "_UI-Frame-Metal-EdgeTop",
	"_UI-Frame-Metal-EdgeBottom", "!UI-Frame-Metal-EdgeLeft", "!UI-Frame-Metal-EdgeRight",
	"_UI-Frame-TopTileStreaks", "UI-Frame-InnerTopLeft", "UI-Frame-InnerBotLeftCorner",
}
local ROCK = "Interface\\FrameGeneral\\UI-Background-Rock"
local WIDE, HIGH = 300, 118

local function Info(atlas)
	return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
end

-- Every texture and font string under a frame, one log line each.
local function Walk(r, frame, depth, count)
	if depth > 5 or count.n >= 120 or (frame.IsForbidden and frame:IsForbidden()) then return end
	for _, region in ipairs({ frame:GetRegions() }) do
		if count.n >= 120 then break end
		local ok, line = pcall(function()
			local name = region.GetDebugName and region:GetDebugName() or "?"
			if region:IsObjectType("FontString") then
				local file, size = region:GetFont()
				return ("font %s: %s %.1f"):format(name, tostring(file), size or 0)
			end
			if not region:IsObjectType("Texture") or region:IsObjectType("MaskTexture") then return nil end
			local atlas, file = region:GetAtlas(), region:GetTexture()
			if not (atlas or file) then return nil end
			local l, t, _, b, rt = region:GetTexCoord()
			return ("tex %s: atlas %s file %s coords %.3f %.3f %.3f %.3f size %.0fx%.0f %s%s"):format(name, tostring(atlas),
				tostring(file), l or 0, rt or 0, t or 0, b or 0, region:GetWidth() or 0, region:GetHeight() or 0,
				tostring(region:GetDrawLayer()), region:IsShown() and "" or " (hidden)")
		end)
		if not ok then r:Log("walk: " .. tostring(line))
		elseif line then
			count.n = count.n + 1
			r:Log(line)
		end
	end
	for _, child in ipairs({ frame:GetChildren() }) do Walk(r, child, depth + 1, count) end
end

local function Tex(f, layer, x, y, w, h)
	local t = f:CreateTexture(nil, layer)
	t:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
	t:SetSize(w, h)
	return t
end

-- The parchment cut in nine from its atlas: the torn right and bottom edges,
-- mirrored for the left and top. e: the edge in the art's pixels, d: on screen.
local function Sliced(f, x, y, w, h)
	local a = Info(PAPER)
	if not a then return false end
	local file = a.file or a.filename
	local du, dv = a.rightTexCoord - a.leftTexCoord, a.bottomTexCoord - a.topTexCoord
	local e, d = 16, 9
	local eu, ev = du * e / a.width, dv * e / a.height
	local l, r, t, b = a.leftTexCoord, a.rightTexCoord, a.topTexCoord, a.bottomTexCoord
	local mu0, mu1, mv0, mv1 = l + du * 0.12, r - eu, t + dv * 0.1, b - ev
	local cols = { { 0, d, r, r - eu }, { d, w - 2 * d, mu0, mu1 }, { w - d, d, r - eu, r } }
	local rows = { { 0, d, b, b - ev }, { d, h - 2 * d, mv0, mv1 }, { h - d, d, b - ev, b } }
	for _, c in ipairs(cols) do
		for _, row in ipairs(rows) do
			local piece = Tex(f, "BORDER", x + c[1], y + row[1], c[2], row[2])
			piece:SetTexture(file)
			piece:SetTexCoord(c[3], c[4], row[3], row[4])
		end
	end
	return true
end

-- One card. portrait: the game's portrait corner; sliced: the parchment in nine.
local function Card(portrait, sliced)
	local f = CreateFrame("Frame", nil, UIParent)
	f:SetSize(WIDE, HIGH)
	f:SetFrameStrata("HIGH")
	local rock = Tex(f, "BACKGROUND", 2, 2, WIDE - 4, HIGH - 4)
	rock:SetTexture(ROCK, "REPEAT", "REPEAT")
	rock:SetHorizTile(true)
	rock:SetVertTile(true)
	local paper
	if sliced then paper = Sliced(f, 8, 26, WIDE - 16, 50)
	else
		paper = Info(PAPER) ~= nil
		Tex(f, "BORDER", 8, 26, WIDE - 16, 50):SetAtlas(PAPER)
	end
	local heading = f:CreateFontString(nil, "OVERLAY", "QuestTitleFont")
	heading:SetPoint("LEFT", f, "TOPLEFT", portrait and 58 or 20, -51)
	heading:SetText("Left your group")
	local edge = CreateFrame("Frame", nil, f)
	edge:SetAllPoints()
	edge:SetFrameLevel(f:GetFrameLevel() + 2)
	local framed, why = pcall(function()
		_G.NineSliceUtil.ApplyLayoutByName(edge, portrait and "PortraitFrameTemplate" or "ButtonFrameTemplateNoPortrait")
	end)
	if portrait then
		local face = Tex(f, "ARTWORK", -5, -7, 62, 62)
		SetPortraitTexture(face, "player")
		local mask = f:CreateMaskTexture()
		mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetPoint("TOPLEFT", face, "TOPLEFT", 2, 0)
		mask:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -2, 4)
		face:AddMaskTexture(mask)
	end
	local top = CreateFrame("Frame", nil, f)
	top:SetAllPoints()
	top:SetFrameLevel(f:GetFrameLevel() + 3)
	local title = top:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOP", top, "TOP", portrait and 14 or 0, -6)
	title:SetText("Twilight Enforcer")
	local close = CreateFrame("Button", nil, top, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 3, 2)
	for i, word in ipairs({ "Bye", "Wave", "Thank" }) do
		local button = CreateFrame("Button", nil, top, "UIPanelButtonTemplate")
		button:SetSize(90, 22)
		button:SetPoint("TOPLEFT", 9 + (i - 1) * 96, -86)
		button:SetText(word)
	end
	f:Hide()
	return f, framed and edge.TopLeftCorner ~= nil and paper, why
end

local cards

local function Show(scale, gap)
	for i, f in ipairs(cards) do
		f:SetScale(scale)
		f:ClearAllPoints()
		f:SetPoint("CENTER", UIParent, "CENTER", 0, (2 - i) * gap)
		f:Show()
	end
end

local function HideCards()
	for _, f in ipairs(cards or {}) do f:Hide() end
end

ns.TestKit.Define({
	name = "questframeart",
	key = "questFrameArtTest",
	title = "Quest window art",
	about = "lists the quest window's art and draws it on card-sized frames, screenshots, nothing to do",
	files = { "Dev/QuestWindowArtTest.lua" },
	putBack = HideCards,
	steps = {
		{ key = "list", title = "the quest window's atlases, textures and fonts", run = function(r)
			local found = {}
			for _, name in ipairs(ATLASES) do
				local a = Info(name)
				found[name] = a ~= nil
				if a then
					r:Log(("atlas %s: %dx%d file %s coords %.4f %.4f %.4f %.4f tile %s %s"):format(name, a.width, a.height,
						tostring(a.file or a.filename), a.leftTexCoord, a.rightTexCoord, a.topTexCoord, a.bottomTexCoord,
						tostring(a.tilesHorizontally), tostring(a.tilesVertically)))
				else r:Log("atlas " .. name .. ": not there") end
			end
			for _, name in ipairs({ "QuestTitleFont", "QuestFont", "GameFontNormal" }) do
				local font = _G[name]
				local file, size = nil, nil
				if font then file, size = font:GetFont() end
				r:Log(("font object %s: %s %s"):format(name, tostring(file), tostring(size)))
			end
			local count = { n = 0 }
			if _G.QuestFrame then Walk(r, _G.QuestFrame, 0, count) end
			r:Verdict(found[PAPER] and found["UI-Frame-PortraitMetal-CornerTopLeft"],
				"the parchment and the portrait corner atlases are there")
			r:Verdict(count.n > 0, count.n .. " textures and fonts read off QuestFrame")
		end },
		{ key = "draw", title = "the art on card-sized frames", run = function(r)
			if not cards then
				cards = {}
				for i, spec in ipairs({ { true, false }, { true, true }, { false, true } }) do
					local f, ok, why = Card(spec[1], spec[2])
					cards[i] = f
					r:Verdict(ok, ("card %d (portrait %s, sliced %s) drew%s"):format(i, tostring(spec[1]), tostring(spec[2]),
						why and (": " .. tostring(why)) or ""))
				end
			end
			Show(1, HIGH + 40)
			r:Shot("1x: top stretched paper, middle nine-sliced, bottom no portrait", { behind = cards, pad = 24 })
			Show(2, HIGH + 30)
			r:Shot("2x, the same three", { behind = cards, pad = 24 })
			HideCards()
		end },
	},
})
