-- Themes 2.0, in the making (the user, 2026-12-26): a theme is the game's own player frame and bars, untouched,
-- with one crest or other painted game art behind your portrait. Only your own frame: target, party and pet stay
-- the game's (Honor alone has those too, ThemesTwoHonor.lua). Nothing of the live themes (StyleThemes.lua) is read or changed here.
--
-- The art is the game's, drawn by path from the player's own files; none of it is in the addon. Places are in the
-- file's own pixels (a path is always the same file, unlike an atlas). To tune a theme, change its numbers here
-- and /reload: x, y and scale are points from the portrait's middle, at the frame's size of 100%.
--
-- What's saved: CinematicDB.devThemesTwo (its own table: no profile, theme or My Theme holds it).
-- Cost: a few textures made the first time a theme is shown, placed again only when you change it. No event
-- (ClassSet.lua puts the picked one back on at login), no OnUpdate.
-- Dev copy only (CinematicDev.toc) until the release it goes in.
local _, ns = ...
ns.Module("style", function() -- (with the class frames it lists)

local PORTRAIT_X, PORTRAIT_Y = 54, -49 -- (the portrait's middle in PlayerFrameContainer, Blizzard's PlayerFrame.xml)
local CREDITS = "Interface\\Glues\\CREDITS\\"
local POWER = "Interface\\UNITPOWERBARALT\\"

-- A piece: file, its size (w, h), the box drawn (left, right, top, bottom), its middle from the portrait's (x, y up),
-- points to a pixel, then front = over the frame, flip = mirrored.
local function Piece(file, w, h, left, right, top, bottom, x, y, scale, more)
	local piece = { file = file, w = w, h = h, left = left, right = right, top = top, bottom = bottom, x = x, y = y, scale = scale }
	for key, value in pairs(more or {}) do piece[key] = value end
	return piece
end

-- A crest of the game's credits: four 256 tiles, two by two. size: all 512 pixels in points; skip: a box of the 512
-- left out (the artist's name), inside the lower left tile.
local function Crest(name, size, x, y, skip)
	local scale, pieces = size / 512, {}
	local function Add(tile, left, right, top, bottom)
		local ox, oy = ((tile - 1) % 2) * 256, math.floor((tile - 1) / 2) * 256
		pieces[#pieces + 1] = Piece(CREDITS .. name .. tile, 256, 256, left, right, top, bottom,
			x + (ox + (left + right) / 2 - 256) * scale, y - (oy + (top + bottom) / 2 - 256) * scale, scale)
	end
	for tile = 1, 4 do
		if skip and tile == 3 then
			Add(3, 0, 256, 0, skip[2] - 256)
			Add(3, 0, skip[1], skip[2] - 256, skip[3] - 256)
			Add(3, 0, 256, skip[3] - 256, 256)
		else
			Add(tile, 0, 256, 0, 256)
		end
	end
	return pieces
end
-- A round frame of the game's bars: a whole 128 picture with a hole of 28.5 in its middle, laid on a hole of so many points.
local function Round(name, hole)
	return { Piece(POWER .. name .. "_Circular_Frame", 128, 128, 0, 128, 0, 128, 0, 0, hole / 28.5) }
end
local function Join(...)
	local all = {}
	for _, list in ipairs({ ... }) do
		for _, piece in ipairs(list) do all[#all + 1] = piece end
	end
	return all
end
local function Tentacle(left, right, top, bottom, x, y)
	return Piece(POWER .. "NZoth_Horizontal_Frame", 256, 64, left, right, top, bottom, x, y, 0.62)
end

-- The themes, in the page's order. option: one of two tries of the same theme, not both to ship. yours: it has art for your own frame alone. whole: a frame of its
-- own in place of the game's (ThemesTwoHonor.lua, Style/Class/ClassFrames.lua), not a crest behind it: no pieces, no size and place to tune.
local THEMES = {
	{ key = "honor", name = "Honor", about = "The game's frame in steel and laurel for you, steel for the other frames, bars and panels", pieces = {}, whole = ns.ThemesTwoHonor },
	{ key = "warrior", name = "Warrior", about = "Your own frame under a horned helmet, a sword and two shields", pieces = {}, whole = ns.ThemesTwoWarrior },
	{ key = "warlock", name = "Warlock", about = "Your own frame under a demon's horned skull, wings below", pieces = {}, whole = ns.ThemesTwoWarlock },
	{ key = "druid", name = "Druid", about = "Your own frame in red bark, the moon between two antlers", pieces = {}, whole = ns.ThemesTwoDruid },
	{ key = "paladin", name = "Paladin", about = "Your own frame under a steel lion's head, its mane gold plates", pieces = {}, whole = ns.ThemesTwoPaladin },
	{ key = "mage", name = "Mage", about = "Your own frame on an open spellbook, an eye over it, crystals", pieces = {}, whole = ns.ThemesTwoMage },
	{ key = "hunter", name = "Hunter", about = "Your own frame under a stag's skull, a gun behind it", pieces = {}, whole = ns.ThemesTwoHunter },
	{ key = "shaman", name = "Shaman", about = "Your own frame under a stone wolf's head, lava in the rocks", pieces = {}, whole = ns.ThemesTwoShaman },
	{ key = "rogue", name = "Rogue", about = "Your own frame under a hooded skull, poisoned blades", pieces = {}, whole = ns.ThemesTwoRogue },
	{ key = "priest", name = "Priest", about = "Your own frame under a blindfolded angel, her wings and halo", pieces = {}, whole = ns.ThemesTwoPriest },
	{ key = "evoker", name = "Evoker", about = "Your own frame under a gold dragon's mask, its wings round you", pieces = {}, whole = ns.ThemesTwoEvoker },
	{ key = "monk", name = "Monk", about = "Your own frame in bamboo and jade, a bear's paw over it", pieces = {}, whole = ns.ThemesTwoMonk },
	{ key = "deathknight", name = "Death Knight", about = "Your own frame under a crowned skull, cold iron and frost", pieces = {}, whole = ns.ThemesTwoDeathKnight },
	{ key = "demonhunter", name = "Demon Hunter", about = "Your own frame under a horned skull, fel glaives round it", pieces = {}, whole = ns.ThemesTwoDemonHunter },
	{ key = "orc", name = "Orc (race)", about = "Your own frame between two tusks and two axes", pieces = {}, whole = ns.RACE_FRAMES and ns.RACE_FRAMES.orc, yours = true },
	{ key = "adventurer", name = "Adventurer", about = "The elite golden dragon", pieces = {
		Piece("Interface\\HUD\\UIUnitFrameBoss2x", 512, 512, 1, 198, 1, 162, -14, 2, 0.6, { front = true, flip = true }) } },
	{ key = "glade", name = "Moonlit Glade", about = "Night Elf crest", pieces = Crest("Nightelfcrest", 128, -3, 0) },
	{ key = "vanguardHorde", name = "Crimson Vanguard", option = "Horde", about = "Orc axes and shield",
		pieces = Crest("Orcshield", 119, 0, 9) },
	{ key = "vanguardAlliance", name = "Crimson Vanguard", option = "Alliance", about = "Griffins and lion",
		pieces = Crest("Acrest", 118, 0.6, 2.3) },
	{ key = "rune", name = "Runestone", about = "Runecarving's lit ring", pieces = {
		Piece("Interface\\Runecarving\\RuneCarvingUI", 1024, 2048, 8, 415, 712, 1102, -3.6, 1, 0.256),
		Piece("Interface\\Runecarving\\RuneCarvingUI", 1024, 2048, 8, 415, 1623, 2013, -3.6, 1, 0.256) } },
	{ key = "fel", name = "Fel Pact", about = "Legion horns and fire", pieces = {
		Piece("Interface\\ExtraButton\\Fel", 256, 128, 0, 256, 0, 128, 0, 0.9, 0.86) } },
	{ key = "void", name = "Void Whisper", about = "N'Zoth's eye", pieces = {
		Tentacle(42, 88, 4, 19, -33, 28), Tentacle(168, 214, 4, 19, 33, 28), Tentacle(17, 34, 14, 43, -43, 0),
		Tentacle(19, 70, 44, 63, -30, -30), Tentacle(186, 237, 44, 63, 30, -30),
		Piece(POWER .. "NZoth_Horizontal_Frame", 256, 64, 94, 162, 1, 32, 0, 33, 0.7, { front = true }) } },
	{ key = "emberRock", name = "Emberforge", option = "Molten Core", about = "Molten Core rock", pieces = Round("MoltenRock", 33.6) },
	{ key = "emberDwarf", name = "Emberforge", option = "Dwarf", about = "Dwarf crest", pieces = Crest("DwarfCrest", 127, -1.4, 0.4) },
	{ key = "frost", name = "Frostbound", about = "The Lich King's sword in ice",
		pieces = Join(Crest("undeadcrest", 128, -0.5, -3), Round("Ice", 32.5)) },
	{ key = "sunwell", name = "Cathedral", option = "Sunwell", about = "Blood Elf crest",
		pieces = Crest("BloodElf_Icon", 150, 25.6, 3.8, { 192, 424, 446 }) },
	{ key = "naaru", name = "Cathedral", option = "Naaru", about = "Draenei crest", pieces = Crest("Draenei_Crest", 144, 2, 2.5) },
}
local BY_KEY = {}
for _, theme in ipairs(THEMES) do BY_KEY[theme.key] = theme end
ns.THEMES_TWO = THEMES

-- The dark behind the name and bars, so a crest doesn't show through them: the game's own boss panel.
local PANEL = { file = "Interface\\HUD\\UIUnitFrameBossCenter2x", w = 512, h = 512, left = 12, right = 476, top = 10, bottom = 50 }

-- Your choice: { theme = key or nil, tune = { [key] = { size =, x =, y = } } }.
local function Saved()
	CinematicDB.devThemesTwo = CinematicDB.devThemesTwo or {}
	local saved = CinematicDB.devThemesTwo
	saved.tune = saved.tune or {}
	return saved
end
ns.ThemesTwoSaved = Saved

local function Dress(texture, piece)
	texture:SetTexture(piece.file)
	local left, right = piece.left / piece.w, piece.right / piece.w
	if piece.flip then left, right = right, left end
	texture:SetTexCoord(left, right, piece.top / piece.h, piece.bottom / piece.h)
end

-- A theme's pieces on any frame, round a middle given from its top left. pool: its textures, kept and used again.
-- Drawn under the frame's own art, which starts at BACKGROUND 0.
local function Lay(frame, pool, theme, midX, midY, size, moveX, moveY)
	local used = 0
	for _, piece in ipairs(theme and theme.pieces or {}) do
		used = used + 1
		local texture = pool[used]
		if not texture then
			texture = frame:CreateTexture(nil, "BACKGROUND")
			pool[used] = texture
		end
		if piece.front then texture:SetDrawLayer("ARTWORK", 7) else texture:SetDrawLayer("BACKGROUND", math.min(-8 + used - 1, -2)) end
		Dress(texture, piece)
		texture:SetSize((piece.right - piece.left) * piece.scale * size, (piece.bottom - piece.top) * piece.scale * size)
		texture:ClearAllPoints()
		texture:SetPoint("CENTER", frame, "TOPLEFT", midX + moveX + piece.x * size, midY + moveY + piece.y * size)
		texture:Show()
	end
	for i = used + 1, #pool do pool[i]:Hide() end
end
ns.ThemesTwoLay = Lay

local pool, panel = {}, nil
-- Your player frame wearing the saved theme (nil: none, everything of ours hidden). pick: the Style page's Class set in its
-- place (ClassSet.lua): { key =, parts = { player =, ... }, others =, rares =, still = }.
function ns.ApplyThemesTwo(pick)
	local saved = Saved()
	local key, parts = saved.theme, pick and pick.parts
	if pick then key = pick.key end
	local theme = key and BY_KEY[key]
	if theme and theme.yours then parts = { player = not (ns.StyleOn and ns.StyleOn("ufStyle")) } end -- (never over a look of your own)
	local yours = not parts or parts.player
	local holder = _G.PlayerFrame and _G.PlayerFrame.PlayerFrameContainer
	if not holder then return false, "no PlayerFrameContainer" end
	local whole = theme and theme.whole
	local honor = whole ~= nil and whole == ns.ThemesTwoHonor
	if not honor then ns.ThemesTwoHonor.Wear(false) end
	-- (A class's look and all that goes with it, or all of that off; Honor has its own for the other frames.)
	local ok, why = ns.WearClass(whole and not honor and { key = key, parts = parts, others = pick and pick.others, rares = pick and pick.rares, still = pick and pick.still } or {})
	if honor then ok, why = ns.ThemesTwoHonor.Wear(yours) end
	if whole then theme = nil end -- (no crest, no panel)
	if not ok then return false, why end
	if not theme and #pool == 0 then return true end
	local tune = theme and saved.tune[theme.key] or {}
	Lay(holder, pool, theme, PORTRAIT_X, PORTRAIT_Y, tune.size or 1, tune.x or 0, tune.y or 0)
	if not panel then
		panel = holder:CreateTexture(nil, "BACKGROUND", nil, -1)
		Dress(panel, PANEL)
		panel:SetPoint("TOPLEFT", holder, "TOPLEFT", 67, -26)
		panel:SetPoint("BOTTOMRIGHT", holder, "TOPLEFT", 211, -72)
	end
	panel:SetShown(theme ~= nil)
	return true
end

-- What a test reads: the textures in use and the panel.
function ns.ThemesTwoState() return pool, panel, BY_KEY end

-- This page's pick goes over the Style page's Class set, till a set is picked there.
local Set = ns.ClassSet
Set.Dress = ns.ApplyThemesTwo
function Set.Over()
	if not Saved().theme then return false end
	Set.dressed = true
	ns.ApplyThemesTwo()
	return true
end
function Set.ClearDev()
	if not Saved().theme then return end
	Saved().theme = nil
	Set.Again()
end

-- The page (the Dev hub): a small player frame per theme, a click puts it on your real one at once; under them the
-- picked one's size and place. Made on first open.
local COLUMNS, TILE_W, TILE_H, GAP = 4, 134, 100, 8
local SMALL = 0.48 -- (a tile's frame to the real one)
local ART = { x = 17, y = -14.5, w = 198, h = 71 } -- (the game's frame art in PlayerFrameContainer, run q427f)
local BARS = ns.isRetail and { { 85, -40, 20, 0.1, 0.7, 0.1 }, { 85, -61, 10, 0.1, 0.35, 0.85 } }
	or { { 87, -46, 15, 0.2, 0.55, 0.1 }, { 87, -61, 10, 0.1, 0.25, 0.75 } }

-- The game's frame, small: its panel, face, art and bars.
local function GameLook(tile, small)
	local back = small:CreateTexture(nil, "BACKGROUND", nil, -1)
	Dress(back, PANEL)
	back:SetPoint("TOPLEFT", 67, -26)
	back:SetPoint("BOTTOMRIGHT", small, "TOPLEFT", 211, -72)
	tile.face = small:CreateTexture(nil, "BACKGROUND", nil, 1)
	tile.face:SetSize(60, 60)
	tile.face:SetPoint("TOPLEFT", 24, -19)
	local round = small:CreateMaskTexture() -- (a class icon is square)
	round:SetAtlas("CircleMask", false, nil, nil, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	round:SetAllPoints(tile.face)
	tile.face:AddMaskTexture(round)
	local art = small:CreateTexture(nil, "BACKGROUND", nil, 2)
	art:SetAtlas("UI-HUD-UnitFrame-Player-PortraitOn")
	art:SetSize(ART.w, ART.h)
	art:SetPoint("TOPLEFT", ART.x, ART.y)
	for _, bar in ipairs(BARS) do
		local fill = small:CreateTexture(nil, "BORDER")
		fill:SetPoint("TOPLEFT", bar[1], bar[2])
		fill:SetSize(122, bar[3])
		fill:SetColorTexture(bar[4], bar[5], bar[6])
	end
end

local function MakeTile(parent, theme, onClick)
	local tile = CreateFrame("Button", nil, parent)
	tile:SetSize(TILE_W, TILE_H)
	-- (The small frame, a size of its own so its points are the real frame's.)
	local small = CreateFrame("Frame", nil, tile)
	small:SetScale(SMALL)
	small:SetSize(232, 100)
	small:SetPoint("TOPLEFT", tile, "TOPLEFT", 24 / SMALL, -14 / SMALL)
	small:EnableMouse(false)
	if theme and theme.whole then
		local drawn = theme.whole.Preview(small)
		tile.face, tile.art = drawn.face, drawn.art
	else
		if theme then Lay(small, {}, theme, PORTRAIT_X, PORTRAIT_Y, 1, 0, 0) end
		GameLook(tile, small)
	end
	local name = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	local up = theme and theme.option and 18 or 11
	name:SetPoint("BOTTOMLEFT", 4, up)
	name:SetPoint("BOTTOMRIGHT", -4, up)
	name:SetWordWrap(false)
	name:SetText(theme and theme.name or "None")
	if theme and theme.option then
		local option = tile:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		option:SetPoint("BOTTOM", 0, 5)
		option:SetText(theme.option)
	end
	tile.name = name
	function tile.Paint(self, picked, hover)
		local c = ns.CardColors()
		if picked then ns.CardBox(self, c.PICK, c.PICK_EDGE)
		elseif hover then ns.CardBox(self, c.HOVER, c.HOVER_EDGE)
		else ns.CardBox(self, c.RAISED, c.EDGE) end
	end
	tile:SetScript("OnEnter", function(self)
		self:Paint(self.picked, true)
		if not theme then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(theme.name .. (theme.option and (": " .. theme.option) or ""), 1, 0.82, 0)
		GameTooltip:AddLine(theme.about, 1, 1, 1)
		GameTooltip:Show()
	end)
	tile:SetScript("OnLeave", function(self)
		self:Paint(self.picked)
		GameTooltip:Hide()
	end)
	tile:SetScript("OnClick", function() onClick(theme) end)
	tile.key = theme and theme.key
	return tile
end

function ns.CreateThemesTwoPage(kit)
	local canvas, content = kit.CreateScrollPage(true)
	local title = kit.Label(content, "GameFontNormalLarge", "Themes 2.0")
	title:SetPoint("TOPLEFT", 16, -16)
	local function MakeBody()
		local tiles, sliders = {}, {}
		local reset, styled
		local function Tune(make)
			local saved = Saved()
			if not saved.theme then return nil end
			if make and not saved.tune[saved.theme] then saved.tune[saved.theme] = {} end
			return saved.tune[saved.theme]
		end
		local function Refresh()
			local saved = Saved()
			for _, tile in ipairs(tiles) do
				tile.picked = tile.key == (BY_KEY[saved.theme or ""] and saved.theme or nil)
				tile:Paint(tile.picked)
				ns.ThemesTwoHonor.Face(tile.face, "player")
			end
			local now = BY_KEY[saved.theme or ""]
			local on = now ~= nil and not now.whole
			for _, slider in ipairs(sliders) do
				slider:SetShown(on)
				slider:Refresh()
			end
			reset:SetShown(on)
			-- (Cinematic's own look on the unit frames hides the game's art the crest goes behind.)
			-- (Or, for Honor, its look on action bar 1.)
			local frames = ns.StyleOn ~= nil and ns.StyleOn("ufStyle")
			local bars = not frames and now ~= nil and now.whole == ns.ThemesTwoHonor and ns.StyleOn ~= nil and ns.StyleOn("abStyle")
			styled.page = bars and "Action Style" or "Unit Style"
			styled:SetText(bars and "Action Bars Style is on" or "Unit Frames Style is on")
			styled:SetShown((frames or bars) and true or false)
		end
		local function Pick(theme)
			Saved().theme = theme and theme.key or nil
			ns.ApplyClassSet(true) -- (None: the Style page's Class set again, if that's on)
			Refresh()
			kit.FitContentHeight(content) -- (the sliders came or went: they hung past its bottom, q30d7)
		end
		for i = 0, #THEMES do
			local tile = MakeTile(content, THEMES[i], Pick)
			tile:SetPoint("TOPLEFT", 16 + (i % COLUMNS) * (TILE_W + GAP), -48 - math.floor(i / COLUMNS) * (TILE_H + GAP))
			tiles[#tiles + 1] = tile
		end
		local under = -48 - (math.floor(#THEMES / COLUMNS) + 1) * (TILE_H + GAP) - 26
		local function Slide(index, field, label, low, high, step, fmt, scale, default)
			local slider = kit.Slider(content, {
				get = function()
					local tune = Tune()
					return tune and tune[field] or default
				end,
				set = function(value)
					local tune = Tune(true)
					if not tune then return end
					tune[field] = value
					ns.ApplyThemesTwo()
				end,
			}, label, low, high, step, fmt, scale)
			slider.noSettingId = true -- (its value is in CinematicDB.devThemesTwo, no setting of ours)
			slider:SetWidth(TILE_W - 10)
			slider:SetPoint("TOPLEFT", 16 + (index - 1) * (TILE_W + GAP), under)
			sliders[index] = slider
		end
		Slide(1, "size", "Size", 50, 150, 1, "%d%%", 100, 1)
		Slide(2, "x", "Left or right", -40, 40, 1, "%d", 1, 0)
		Slide(3, "y", "Up or down", -40, 40, 1, "%d", 1, 0)
		reset = ns.PanelButton(content)
		reset:SetSize(120, 22)
		reset:SetPoint("TOPLEFT", 16 + 3 * (TILE_W + GAP), under + 3)
		reset:SetText("Reset")
		reset:SetScript("OnClick", function()
			local saved = Saved()
			if saved.theme then saved.tune[saved.theme] = nil end
			ns.ApplyThemesTwo()
			Refresh()
		end)
		styled = ns.PanelButton(content)
		styled:SetSize(200, 22)
		styled:SetPoint("TOPRIGHT", content, "TOPLEFT", 16 + COLUMNS * TILE_W + (COLUMNS - 1) * GAP, -16)
		styled:SetScript("OnClick", function(self) ns.OpenOptions(self.page) end)
		ns.themesTwoPage = { tiles = tiles, sliders = sliders, reset = reset, styled = styled }
		canvas:SetScript("OnShow", kit.PageShown(Refresh, content))
	end
	ns.LazyPageBody(canvas, "Themes 2.0", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Themes 2.0", "Themes 2.0")
end
end) -- (ns.Module "style")
