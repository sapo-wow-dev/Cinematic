-- Themes 2.0, your own player frame drawn whole for a class: the Warrior (2026-12-28, the user's own design, in place of
-- an old war blade), a great axe with your face in its ring; the Warlock (2026-12-27), a horned skull over the ring and a demon's wing under it;
-- the Druid (2026-12-27), old oak, antlers and vines, the moon over your face and your level in the sun;
-- the Paladin (2026-12-28, the user's second one), a steel lion's head as big as your face, its mane gold plates round the ring, two swords and indigo cloth;
-- the Mage (2026-12-28, the user's second one), an open spellbook behind the ring, an eye over it, crystals in the air;
-- the Hunter (2026-12-28, the user's own design), a drawn bow with fangs in its ring, the bars its arrow;
-- the Shaman, the Rogue and the Priest (2026-12-28, the user's own designs): standing rocks and a wolf's head; a hood and a
-- poisoned blade; a blindfolded angel under a halo, her wings round the ring.
-- Your name is on the metal or wood, health and power are set into it. Only yours: target, pet and party stay the game's,
-- but the Warlock's pet frame takes its violet: the game's own metal, gray and tinted.
-- The art is our own (Media/make_class_art.py for the Shaman, Rogue, Priest, Warrior, Paladin and Mage, make_warrior_art.py for the bars' fill, make_warlock_art.py, make_druid_art.py,
-- make_hunter_art.py), not the game's.
--
-- The picture lies over the face and bars, with holes for them; what's behind is cut to the holes (one mask), so nothing
-- shows through it in a fade. The game's art, bars and texts are see-through while it's on, its icons stay; the click
-- area is the game's. A third bar (the game's own code has one for Astral Power, none in Cat or Bear Form) isn't on it yet.
-- Health and power are secret in the game's hands: Honor's own calls pass them straight into the bars, never read.
--
-- Cost: nothing until picked. Then your own unit events (a few a second in a fight), a call or two each, no table, no
-- OnUpdate. Off: every event let go.
-- Dev copy only (CinematicDev.toc, .pkgmeta) until the release it goes in.
local ADDON_NAME, ns = ...

local FONT = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Fonts\\Marcellus-Regular.ttf"
local CLAMP = "CLAMPTOBLACKADDITIVE"
local HEALTH, MANA, TONE = { 0.22, 0.64, 0.19 }, { 0.14, 0.33, 0.72 }, 0.64
local GOLD = { 1, 0.87, 0.45 }
-- A class's look. art, health, power: x, y down from the game's frame's top left, wide, high (its make_*_art.py prints them).
-- pictures: the art at each size, the first whose { from this many pixels wide on screen, file } fits. tile: the page's small one.
-- name: x, y of its left middle, and how wide it may be (112 without).
local WARRIOR = {
	key = "warrior", art = { 2.05, -18.99, 227.64, 136.43 }, holes = "WarriorHoles",
	pictures = { { 600, "WarriorFrame" }, { 300, "WarriorFrameSmall" }, { 0, "WarriorFrameTiny" } },
	face = 28.3, health = { 86.74, 33.69, 123.53, 19.42 }, power = { 86.89, 55.75, 123.53, 9.01 },
	name = { 93.2, 24.5, 81 }, level = { 29.22, 73.54 }, tile = { scale = 0.78, x = -3.9, y = -19.5 },
}
local WARLOCK = {
	key = "warlock", art = { -4.95, -1.41, 221.35, 110.68 }, holes = "WarlockHoles",
	pictures = { { 600, "WarlockFrame" }, { 300, "WarlockFrameSmall" }, { 0, "WarlockFrameTiny" } },
	face = 28.59, health = { 84.79, 33.47, 126.17, 20.82 }, power = { 84.48, 54.76, 126.17, 10.57 },
	name = { 93.7, 27.83 }, level = { 29.22, 73.42 }, tile = { scale = 1, x = -16, y = 0 },
	pet = { 0.81, 0.58, 1 },
}
-- (Its name starts right of the vine that hangs over the plank.)
local DRUID = {
	key = "druid", art = { -0.38, -10.31, 225.68, 112.84 }, holes = "DruidHoles",
	pictures = { { 600, "DruidFrame" }, { 300, "DruidFrameSmall" }, { 0, "DruidFrameTiny" } },
	face = 28.67, health = { 84.79, 33.32, 125.87, 20.2 }, power = { 84.48, 54.6, 126.18, 10.41 },
	name = { 101, 27.83, 107 }, level = { 29.22, 73.42 }, tile = { scale = 0.95, x = -20, y = -9.5 },
}
-- (Its swords stand 15 points over the game's frame's top; its name starts right of the mane.)
local PALADIN = {
	key = "paladin", art = { -2.92, -16.5, 232.77, 138.76 }, holes = "PaladinHoles",
	pictures = { { 600, "PaladinFrame" }, { 300, "PaladinFrameSmall" }, { 0, "PaladinFrameTiny" } },
	face = 28.67, health = { 86.43, 33.38, 124, 20.2 }, power = { 86.12, 54.98, 124.31, 10.26 },
	name = { 108.5, 26.2, 105 }, level = { 29.02, 73.62 }, tile = { scale = 0.77, x = -0.1, y = -17 },
}
-- (Its name starts right of the ring's bolt; the strip is short: it ends in a step.)
local MAGE = {
	key = "mage", art = { -2.45, -9.2, 233.55, 111.26 }, holes = "MageHoles",
	pictures = { { 600, "MageFrame" }, { 300, "MageFrameSmall" }, { 0, "MageFrameTiny" } },
	face = 28.59, health = { 86.27, 33.38, 124.15, 20.36 }, power = { 85.96, 54.82, 124.47, 10.41 },
	name = { 88, 24.7, 70 }, level = { 29, 73.6 }, tile = { scale = 0.88, x = -15.6, y = -13.2 },
}
-- (Its health bar ends in the arrow's point; the power bar is shorter, under the arrowhead's barb.)
local HUNTER = {
	key = "hunter", art = { -1.58, -5.74, 230.01, 119.82 }, holes = "HunterHoles",
	pictures = { { 600, "HunterFrame" }, { 300, "HunterFrameSmall" }, { 0, "HunterFrameTiny" } },
	face = 28.3, health = { 88.6, 34, 116.07, 19.11 }, power = { 88.29, 55.13, 103.8, 9.79 },
	name = { 88.89, 25.78, 99 }, level = { 29.22, 73.54 }, tile = { scale = 0.89, x = -16, y = -6.5 },
}
-- (Its name strip is short: it ends at the rope round the log.)
local SHAMAN = {
	key = "shaman", art = { 1.9, -18.52, 226.71, 136.59 }, holes = "ShamanHoles",
	pictures = { { 600, "ShamanFrame" }, { 300, "ShamanFrameSmall" }, { 0, "ShamanFrameTiny" } },
	face = 28.7, health = { 86.74, 33.69, 123.53, 19.42 }, power = { 89.07, 55.6, 121.05, 10.1 },
	name = { 90.3, 22.8, 68 }, level = { 29.22, 73.54 }, tile = { scale = 0.78, x = -3.3, y = -19 },
}
-- (The tallest: its hood stands 22 points over the game's frame's top.)
local ROGUE = {
	key = "rogue", art = { -5.25, -22.87, 234.17, 145.91 }, holes = "RogueHoles",
	pictures = { { 600, "RogueFrame" }, { 300, "RogueFrameSmall" }, { 0, "RogueFrameTiny" } },
	face = 28.4, health = { 88.29, 33.53, 118.72, 19.89 }, power = { 96.68, 55.13, 102.56, 9.79 },
	name = { 90.7, 28.15, 95 }, level = { 29.22, 73.54 }, tile = { scale = 0.73, x = 7.8, y = -23.4 },
}
-- (Its halo stands 22 points over the game's frame's top; the name has a panel of its own, the shortest of all.)
local PRIEST = {
	key = "priest", art = { -5.56, -23.03, 235.26, 141.4 }, holes = "PriestHoles",
	pictures = { { 600, "PriestFrame" }, { 300, "PriestFrameSmall" }, { 0, "PriestFrameTiny" } },
	face = 28.59, health = { 89.54, 33.53, 120.89, 20.04 }, power = { 89.54, 54.98, 121.05, 10.1 },
	name = { 124, 25.1, 64 }, level = { 29, 73.6 }, tile = { scale = 0.75, x = 4.5, y = -23.5 },
}

local Honor = ns.ThemesTwoHonor

local function Place(region, box)
	region:SetSize(box[3], box[4])
	region:SetPoint("TOPLEFT", box[1], -box[2])
end

-- The picture nearer its size on screen: the game draws a big one small by skipping pixels, and thin lines break up.
local function Fit(f)
	local look, wide = f.look, Honor.Dots(f) * f.look.art[3]
	for _, picture in ipairs(look.pictures) do
		if wide > picture[1] then
			if f.picture == picture[2] then return end
			f.picture = picture[2]
			return f.art:SetTexture(ns.TEXTURES .. picture[2])
		end
	end
end

local function Cut(f, on, ...)
	local mask = on:CreateMaskTexture()
	mask:SetTexture(ns.TEXTURES .. f.look.holes, CLAMP, CLAMP)
	mask:SetAllPoints(f.art)
	for i = 1, select("#", ...) do select(i, ...):AddMaskTexture(mask) end
end

local function Bar(f, box, color)
	local bar = CreateFrame("StatusBar", nil, f)
	bar:SetFrameLevel(f:GetFrameLevel()) -- (the art's layer is over it)
	bar:EnableMouse(false)
	Place(bar, box)
	bar:SetStatusBarTexture(ns.TEXTURES .. "WarriorFill") -- (gray, tinted: every class's)
	bar:SetStatusBarColor(color[1], color[2], color[3])
	bar.tone, bar.mana = TONE, MANA
	local fill = bar:GetStatusBarTexture()
	fill:SetDrawLayer("ARTWORK", 0)
	-- (The dark only where it's empty, and the bright line at the fill's end: both hang on the fill.)
	bar.ground = bar:CreateTexture(nil, "ARTWORK", nil, 0)
	bar.ground:SetPoint("TOPLEFT", fill, "TOPRIGHT")
	bar.ground:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
	bar.ground:SetColorTexture(0.075, 0.075, 0.08)
	bar.tip = bar:CreateTexture(nil, "ARTWORK", nil, 1)
	bar.tip:SetWidth(1.2)
	bar.tip:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
	bar.tip:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
	bar.tip:SetColorTexture(1, 1, 0.9, 0.4)
	Cut(f, bar, fill, bar.ground, bar.tip)
	return bar
end

-- (Numbers in the game's own font: Marcellus' 1 reads as an I, and its 3, 5 and 7 hang below the line. qd4fc.)
local function Text(f, font, size, point, x, y, color)
	local text = f:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall", 2)
	if size then text:SetFont(FONT, size, "") end
	text:SetPoint(point, f, "TOPLEFT", x, -y)
	text:SetTextColor(color[1], color[2], color[3])
	if size or color == GOLD then
		text:SetShadowColor(0, 0, 0, 1)
		text:SetShadowOffset(1, -1)
	end
	return text
end

local function Draw(look, on)
	local f = CreateFrame("Frame", nil, on)
	f.look = look
	f.spec = { yours = true } -- (no bands, no sides: Honor's calls ask)
	f:SetAllPoints(on)
	f:SetFrameLevel(on:GetFrameLevel() + 1)
	f:EnableMouse(false)
	f.art = f:CreateTexture(nil, "OVERLAY", nil, 0)
	f.art:SetTexelSnappingBias(0)
	f.art:SetSnapToPixelGrid(false)
	Place(f.art, look.art)
	Fit(f)
	f.face = f:CreateTexture(nil, "BACKGROUND", nil, 2)
	f.face:SetSize(2 * look.face + 1, 2 * look.face + 1)
	f.face:SetPoint("CENTER", f, "TOPLEFT", 54, -49)
	Cut(f, f, f.face)
	f.health = Bar(f, look.health, HEALTH)
	f.power = Bar(f, look.power, MANA)
	local health, power, white = look.health, look.power, { 1, 1, 1 }
	local middle = health[1] + health[3] / 2 + 1.5
	f.name = Text(f, nil, 11, "LEFT", look.name[1], look.name[2], GOLD)
	f.name:SetWidth(look.name[3] or 112)
	f.name:SetJustifyH("LEFT")
	f.name:SetWordWrap(false)
	f.healthText = Text(f, "TextStatusBarText", nil, "CENTER", middle, health[2] + health[4] / 2, white)
	f.powerText = Text(f, "TextStatusBarText", nil, "CENTER", middle, power[2] + power[4] / 2, white)
	f.level = Text(f, "GameFontNormalSmall", nil, "CENTER", look.level[1], look.level[2], GOLD)
	return f
end

-- The pet frame's metal in a class's color, or the game's own (white, not gray: how the game leaves it).
-- (The alpha goes along as it is: a tint's alpha is the texture's own, and CineMode may have faded it.)
local function TintPet(color)
	local metal = _G.PetFrameTexture
	if not metal then return end
	metal:SetDesaturated(color ~= nil)
	metal:SetVertexColor(color and color[1] or 1, color and color[2] or 1, color and color[3] or 1, metal:GetAlpha())
end

-- One class's frame: Preview(on) the page's small one, Wear(on) your real one, State() what a test reads.
local function Make(look)
	local Theme, own, wearing = {}, nil, false

	-- (Numbers that never change, your face; the whole picture fits the tile.)
	function Theme.Preview(on)
		local box = CreateFrame("Frame", nil, on)
		box:SetScale(look.tile.scale)
		box:SetSize(232, 100)
		box:SetPoint("TOPLEFT", look.tile.x, look.tile.y)
		box:EnableMouse(false)
		local f = Draw(look, box)
		f.health:SetMinMaxValues(0, 1)
		f.health:SetValue(0.82)
		f.power:SetMinMaxValues(0, 1)
		f.power:SetValue(0.55)
		f.name:SetText((UnitName("player")))
		f.level:SetText(UnitLevel("player"))
		f.healthText:SetText("82%")
		return f
	end

	local function Refresh()
		if not (wearing and own.host:IsVisible()) then return end -- (shown again: OnShow brings it up to date)
		Fit(own.f)
		Honor.Refresh(own)
	end
	local function OnEvent(_, event, arg)
		if not (wearing and own.host:IsVisible()) then return end
		if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
			if arg == (own.host.unit or "player") then Honor.Health(own) end
		elseif event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER" then
			if arg == (own.host.unit or "player") then Honor.Power(own) end
		elseif event == "PLAYER_LEVEL_UP" then Honor.Level(own, arg)
		elseif event == "CVAR_UPDATE" then
			if arg == "statusText" or arg == "statusTextDisplay" then Refresh() end
		else -- (a form, a vehicle, a new zone or screen size: the game's own frame first, then ours by it)
			Refresh()
			C_Timer.After(0, Refresh)
		end
	end

	function Theme.Wear(on)
		on = on and true or false
		if on == wearing then return true end
		local host = _G.PlayerFrame
		if on and not own then
			-- (fixed is nil: the unit is the frame's own, the vehicle while driving one.)
			own = { key = look.key, host = host, f = Draw(look, host), events = CreateFrame("Frame") }
			own.events:SetScript("OnEvent", OnEvent)
			host:HookScript("OnShow", Refresh)
		end
		wearing = on
		own.f:SetShown(on)
		Honor.PARTS.player(host, on)
		if look.pet then TintPet(on and look.pet or nil) end
		if not on then
			own.events:UnregisterAllEvents()
			return true
		end
		for _, list in ipairs({ Honor.EVENTS, Honor.MORE.player, { "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" } }) do
			for _, event in ipairs(list) do
				if event:find("^UNIT_") then own.events:RegisterUnitEvent(event, "player", "vehicle") else own.events:RegisterEvent(event) end
			end
		end
		Refresh()
		return true
	end

	function Theme.State() return own and own.f, wearing, own end
	return Theme
end

ns.ThemesTwoWarrior, ns.ThemesTwoWarlock = Make(WARRIOR), Make(WARLOCK)
ns.ThemesTwoDruid, ns.ThemesTwoPaladin = Make(DRUID), Make(PALADIN)
ns.ThemesTwoMage, ns.ThemesTwoHunter = Make(MAGE), Make(HUNTER)
ns.ThemesTwoShaman, ns.ThemesTwoRogue, ns.ThemesTwoPriest = Make(SHAMAN), Make(ROGUE), Make(PRIEST)
