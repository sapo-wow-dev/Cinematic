-- Themes 2.0, your own player frame drawn whole for a class (2026-12-28, the user's own designs, all with a name panel of their own):
-- the Warrior, a horned helmet on a sword, two shields and fire; the Warlock, a horned demon's skull over the ring, wings and an eye under it;
-- the Druid (2026-12-28, the user's second one), red bark, the moon between two antlers, leaves under it;
-- the Paladin (2026-12-28, the user's second one), a steel lion's head as big as your face, its mane gold plates round the ring, two swords and indigo cloth;
-- the Mage (2026-12-28, the user's second one), an open spellbook behind the ring, an eye over it, crystals in the air;
-- the Hunter, the Shaman, the Rogue and the Priest (2026-12-28, the user's second ones): a stag's skull over a gun; a stone wolf's head,
-- lava in the rocks; a hooded skull, poisoned blades; a blindfolded angel under a halo, her wings round the ring;
-- the Evoker and the Monk (2026-12-28, the user's), retail's: a gold dragon's mask, its wings round the ring; bamboo, jade and a bear's paw;
-- the Death Knight and the Demon Hunter (2026-12-28, the user's), retail's: a crowned skull in cold iron, frost under it; a horned skull, a fel glaive on each side.
-- Your name is on the metal or wood, health and power are set into it. Only yours: target, pet and party stay the game's,
-- but the Warlock's pet frame takes its violet: the game's own metal, gray and tinted.
-- The art is our own (Media/make_class_art.py; make_warrior_art.py for the bars' fill), not the game's.
--
-- The picture lies over the face and bars, with holes for them; what's behind is cut to the holes (one mask), so nothing
-- shows through it in a fade. The game's art, bars and texts are see-through while it's on, its icons stay; the click
-- area is the game's. A third bar (the game's own code has one for Astral Power, none in Cat or Bear Form) isn't on it yet.
-- Health and power are secret in the game's hands: Honor's own calls pass them straight into the bars, never read.
--
-- Cost: nothing until picked. Then your own unit events (a few a second in a fight), a call or two each, no table, no
-- OnUpdate. Off: every event let go. What moves (the Warrior's fire, the Death Knight's frost, the Rogue's poison, the Hunter's wind) is played by the game itself (animations), only while it's shown.
-- Dev copy only (CinematicDev.toc, .pkgmeta) until the release it goes in.
local ADDON_NAME, ns = ...

local FONT = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Fonts\\Marcellus-Regular.ttf"
local CLAMP = "CLAMPTOBLACKADDITIVE"
local HEALTH, MANA, TONE = { 0.22, 0.64, 0.19 }, { 0.14, 0.33, 0.72 }, 0.64
-- (Your name's sizes: the first it fits at. 11 filled the panels, a y hung over the edge, qb5f2.)
local NAME_SIZES = { 10, 9.5, 9, 8.5 }
local GOLD = { 1, 0.87, 0.45 }
-- A class's look. art, health, power: x, y down from the game's frame's top left, wide, high (its make_*_art.py prints them).
-- pictures: the art at each size, the first whose { from this many pixels wide on screen, file } fits. tile: the page's small one.
-- name: x, y of its panel's clear middle, and how wide it may be. faceAt: its ring's middle, where it isn't the game's (54, 49).
-- (The tallest: its sword stands 32 points over the game's frame's top.)
local WARRIOR = {
	key = "warrior", art = { -6.34, -33.13, 237.43, 140.94 }, holes = "WarriorHoles",
	pictures = { { 600, "WarriorFrame", "" }, { 300, "WarriorFrameSmall", "Small" }, { 0, "WarriorFrameTiny", "Tiny" } },
	-- (Two moving flames on the sword's guard, Media/make_warrior_fire.py: file, box. Sparks: see Burn.)
	moves = {
		loop = 1.6, flames = { { "WarriorFireLeft", { 20.08, -19.92, 14.92, 29.83 } }, { "WarriorFireRight", { 72.6, -19.92, 14.92, 29.83 } } },
		bits = {
			{ "WarriorSpark", 27.5, -11.8, -2.5, 14.8, 3, 3, 2.8, 0, 1 }, { "WarriorSpark", 80, -11.8, 2.2, 14.8, 3, 3, 3.4, 0, 1 },
			{ "WarriorSpark", 27.5, -11.8, 1.9, 14.8, 3, 3, 4.2, 0, 1 }, { "WarriorSpark", 80, -11.8, -1.6, 14.8, 3, 3, 4.9, 0, 1 },
		},
	},
	face = 28.67, health = { 92.18, 33.53, 118.25, 20.04 }, power = { 87.21, 54.98, 123.22, 10.26 },
	name = { 150.0, 26.5, 97.0 }, level = { 28.8, 73.7 }, tile = { scale = 0.75, x = 4.3, y = -34.2 },
}
-- (Its name starts right of the horn, in a panel of its own.)
local WARLOCK = {
	key = "warlock", art = { -5.87, -0.5, 235.26, 109.86 }, holes = "WarlockHoles",
	pictures = { { 600, "WarlockFrame" }, { 300, "WarlockFrameSmall" }, { 0, "WarlockFrameTiny" } },
	face = 28.67, health = { 89.23, 33.53, 121.2, 20.04 }, power = { 93.42, 54.67, 117.01, 11.19 },
	name = { 158.8, 23.3, 86.9 }, level = { 28.9, 73.7 }, tile = { scale = 0.87, x = -11.2, y = -7.3 },
	pet = { 0.81, 0.58, 1 },
}
-- (Its leaf stands 24 points over the game's frame's top; its name starts right of the vine.)
local DRUID = {
	key = "druid", art = { -5.87, -25.2, 232.77, 141.71 }, holes = "DruidHoles",
	pictures = { { 600, "DruidFrame" }, { 300, "DruidFrameSmall" }, { 0, "DruidFrameTiny" } },
	face = 28.67, health = { 89.69, 33.69, 120.43, 19.58 }, power = { 89.69, 55.13, 120.43, 9.79 },
	name = { 149.0, 25.7, 86.0 }, level = { 28.9, 73.6 }, tile = { scale = 0.75, x = 6.2, y = -25.8 },
}
-- (Its swords stand 15 points over the game's frame's top; its name starts right of the mane.)
local PALADIN = {
	key = "paladin", art = { -2.92, -16.5, 232.77, 138.76 }, holes = "PaladinHoles",
	pictures = { { 600, "PaladinFrame" }, { 300, "PaladinFrameSmall" }, { 0, "PaladinFrameTiny" } },
	face = 28.67, health = { 86.43, 33.38, 124, 20.2 }, power = { 86.12, 54.98, 124.31, 10.26 },
	name = { 155.5, 24.2, 93.6 }, level = { 29, 73.6 }, tile = { scale = 0.76, x = 1.7, y = -17.7 },
}
-- (Its name has a panel of its own, a crystal at each end.)
local MAGE = {
	key = "mage", art = { -2.45, -9.2, 233.55, 111.26 }, holes = "MageHoles",
	pictures = { { 600, "MageFrame" }, { 300, "MageFrameSmall" }, { 0, "MageFrameTiny" } },
	face = 28.67, health = { 86.27, 33.38, 124.15, 20.36 }, power = { 85.96, 54.82, 124.47, 10.41 },
	name = { 147.8, 25.7, 97.5 }, level = { 28.9, 73.6 }, tile = { scale = 0.87, x = -13.8, y = -15.3 },
}
-- (Its antlers stand 27 points over the game's frame's top; its name is on leather laced to the iron.)
local HUNTER = {
	key = "hunter", art = { -6.18, -28.62, 236.81, 139.69 }, holes = "HunterHoles",
	pictures = { { 600, "HunterFrame", "" }, { 300, "HunterFrameSmall", "Small" }, { 0, "HunterFrameTiny", "Tiny" } },
	-- (Wind: four tufts of fur bend, the arrow swings from its ring; the red eyes glow. The claws and the fur round the skull and by
	-- the name bar stay still, the user's wish: Media/make_hunter_wind.py.)
	moves = {
		flames = {
			{ "HunterFur1", { 32.82, 79.22, 18.02, 19.58 }, 4 }, { "HunterFur2", { 57.37, 76.73, 20.51, 22.07 }, 4 },
			{ "HunterFur3", { 3.3, 38.51, 19.58, 29.83 }, 4 }, { "HunterFur4", { 79.44, 58.39, 12.43, 15.23 }, 4 },
			{ "HunterArrow", { 45.25, 60.88, 16.47, 60.91 }, 8, swing = { { 1.4, 7.5 }, { 1.4, -8.5 }, { 1.3, 6.7 }, { 1.4, -6.2 }, { 1.3, 4.2 }, { 1.2, -3.7 } } },
			{ "HunterEyes", { 34.06, 6.81, 39.78, 19.89 }, 4, glow = 0.12 },
		},
		bits = {},
	},
	face = 28.67, health = { 89.85, 33.53, 120.58, 19.58 }, power = { 89.85, 55.29, 120.43, 9.32 },
	name = { 152.8, 25.4, 94.0 }, level = { 29, 73.5 }, tile = { scale = 0.71, x = 11, y = -29.6 },
}
-- (Its name strip ends at the hammer.)
local SHAMAN = {
	key = "shaman", art = { -3.7, -27.07, 232.46, 138.29 }, holes = "ShamanHoles",
	pictures = { { 600, "ShamanFrame" }, { 300, "ShamanFrameSmall" }, { 0, "ShamanFrameTiny" } },
	face = 28.67, health = { 89.69, 33.53, 120.74, 19.89 }, power = { 89.69, 55.13, 120.74, 9.94 },
	name = { 153.5, 25.8, 87.4 }, level = { 28.9, 73.7 }, tile = { scale = 0.77, x = 1.1, y = -27.6 },
}
-- (Its name is on a blade's sheath, from the poison to the steel tip.)
local ROGUE = {
	key = "rogue", art = { -4.94, -17.43, 235.1, 125.24 }, holes = "RogueHoles",
	pictures = { { 600, "RogueFrame", "" }, { 300, "RogueFrameSmall", "Small" }, { 0, "RogueFrameTiny", "Tiny" } },
	-- (Poison drips off three blades, each in its own time, and lets a drop go; two short drips do now and then: Media/make_rogue_poison.py.)
	moves = {
		flames = {
			{ "RoguePoison", { 6.64, 90.72, 9.94, 19.89 }, 4, 0, { "RoguePoisonDrop", 11.6, 105, 0, -16.3, 3.1, 6.2, 3.63, 0, 1 } },
			{ "RoguePoison", { 88.99, 90.72, 9.94, 19.89 }, 4, 2.3, { "RoguePoisonDrop", 94, 105, 0, -16.3, 3.1, 6.2, 3.63, 0, 1 } },
			{ "RoguePoison", { -3.93, 17.94, 8.55, 17.11 }, 6, 3.4, { "RoguePoisonDrop", 0.3, 30.2, 0, -14.8, 2.7, 5.3, 5.07, 0, 1 } },
		},
		bits = { { "RoguePoisonDrop", 16.9, 96.3, 0, -13.2, 2.2, 4.5, 12, 9.35, 1 }, { "RoguePoisonDrop", 90.2, 95.7, 0, -13.2, 2.2, 4.5, 12, 3.15, 1 } },
	},
	face = 28.67, health = { 89.54, 33.53, 120.89, 20.04 }, power = { 89.54, 54.98, 120.89, 10.1 },
	name = { 154.3, 24.4, 88.2 }, level = { 28.9, 73.5 }, tile = { scale = 0.85, x = -9.7, y = -18 },
}
-- (Its halo stands 22 points over the game's frame's top; the name has a panel of its own.)
local PRIEST = {
	key = "priest", art = { -5.56, -23.03, 235.26, 141.4 }, holes = "PriestHoles",
	pictures = { { 600, "PriestFrame" }, { 300, "PriestFrameSmall" }, { 0, "PriestFrameTiny" } },
	face = 28.67, health = { 89.54, 33.53, 120.89, 20.04 }, power = { 89.54, 54.98, 121.05, 10.1 },
	name = { 144.2, 25.7, 91.3 }, level = { 28.9, 73.6 }, tile = { scale = 0.75, x = 4.6, y = -23.5 },
}
-- (Its health bar's end is under the gold claw.)
local EVOKER = {
	key = "evoker", art = { -5.1, -21.78, 229.82, 128.66 }, holes = "EvokerHoles",
	pictures = { { 600, "EvokerFrame" }, { 300, "EvokerFrameSmall" }, { 0, "EvokerFrameTiny" } },
	face = 28.67, health = { 86.89, 33.84, 126.8, 19.42 }, power = { 86.89, 55.29, 126.8, 9.63 },
	name = { 146.2, 27.3, 110.5 }, level = { 29, 73.6 }, tile = { scale = 0.82, x = -3.1, y = -22.3 },
}
-- (Its holes are a little smaller.)
local MONK = {
	key = "monk", art = { -6.34, -15.72, 233.55, 128.19 }, holes = "MonkHoles",
	pictures = { { 600, "MonkFrame" }, { 300, "MonkFrameSmall" }, { 0, "MonkFrameTiny" } },
	face = 27, health = { 95.6, 33.53, 112.35, 19.42 }, power = { 95.6, 55.75, 112.35, 10.26 },
	name = { 150.2, 26.0, 97.7 }, level = { 29.3, 73.5 }, tile = { scale = 0.83, x = -5, y = -16.3 },
}
-- (Its ring is smaller and 4 points further right, and its bars are shorter.)
local DEATHKNIGHT = {
	key = "deathknight", art = { -2.61, -9.66, 229.97, 104.27 }, holes = "DeathKnightHoles",
	pictures = { { 600, "DeathKnightFrame", "" }, { 300, "DeathKnightFrameSmall", "Small" }, { 0, "DeathKnightFrameTiny", "Tiny" } },
	-- (Cold curls off the horns; mist sinks off the ice, a little rises off the horns, flakes fall: Media/make_deathknight_frost.py.)
	moves = {
		loop = 2.4, flames = { { "DeathKnightFrostLeft", { 21.32, -10.91, 12.43, 24.86 } }, { "DeathKnightFrostRight", { 83.01, -10.91, 12.43, 24.86 } } },
		bits = {
			{ "DeathKnightMist1", 50.2, 84.2, -4, -5.3, 18.6, 9, 3.6, 0.2, 0.95 }, { "DeathKnightMist2", 63.1, 87.6, 0.9, -5.3, 21.8, 9.3, 3.6, 2.9, 0.85 },
			{ "DeathKnightMist1", 71.7, 85.3, 4.7, -5.9, 23.3, 9.6, 3.6, 2, 0.95 }, { "DeathKnightMist2", 79.4, 80.6, 6.2, -5.6, 18.6, 8.4, 3.6, 1.1, 0.85 },
			{ "DeathKnightMist2", 57.7, 87.6, -2.5, -6.8, 21.8, 8.7, 7.2, 1.6, 0.8 }, { "DeathKnightMist1", 70.1, 86.8, 2.8, -7.1, 23.3, 9, 7.2, 5.4, 0.8 },
			{ "DeathKnightMist1", 32.2, 10.2, -5.3, 6.2, 10.9, 6.2, 7.2, 2, 0.45 }, { "DeathKnightMist2", 84.7, 10.2, 5.3, 6.5, 10.9, 6.2, 7.2, 5.8, 0.45 },
			{ "DeathKnightFlake", 50.2, 85.3, -2.2, -13.2, 2.6, 2.6, 3.6, 1.1, 0.95 }, { "DeathKnightFlake", 69.3, 89.2, 1.2, -12.4, 2.6, 2.6, 7.2, 3.1, 0.95 },
			{ "DeathKnightFlake", 77.9, 83.7, 2.8, -14, 2.6, 2.6, 3.6, 2.7, 0.95 }, { "DeathKnightFlake", 85.7, 77.5, 2.2, -12.4, 2.6, 2.6, 7.2, 0, 0.95 },
		},
	},
	face = 26.5, faceAt = { 58.2, 50 }, health = { 89.23, 35.71, 106.6, 17.4 }, power = { 88.91, 55.44, 96.81, 9.48 },
	name = { 137.0, 26.2, 91.0 }, level = { 29.9, 73.5 }, tile = { scale = 0.89, x = -14.1, y = -17.9 },
}
-- (Its horns stand 27 points over the game's frame's top; its name ends at the glaive.)
local DEMONHUNTER = {
	key = "demonhunter", art = { -7.58, -28.47, 235.72, 152.44 }, holes = "DemonHunterHoles",
	pictures = { { 600, "DemonHunterFrame" }, { 300, "DemonHunterFrameSmall" }, { 0, "DemonHunterFrameTiny" } },
	face = 28.67, health = { 86.12, 33.53, 124.31, 20.04 }, power = { 85.65, 54.98, 124.78, 10.1 },
	name = { 137.7, 26.6, 101.2 }, level = { 29, 73.6 }, tile = { scale = 0.69, x = 16.5, y = -29.9 },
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
			f.art:SetTexture(ns.TEXTURES .. picture[2])
			for _, flame in ipairs(f.flames or {}) do flame:SetTexture(ns.TEXTURES .. flame.file .. picture[3]) end
			return
		end
	end
end

-- A long name a little smaller, before it's cut with dots. (Only when your frame is brought up to date, never on a health
-- or power event; a name that fits at 10 costs one width read.)
local function FitName(f)
	for _, size in ipairs(NAME_SIZES) do
		if f.nameSize ~= size then
			f.nameSize = size
			f.name:SetFont(FONT, size, "")
		end
		local wide = f.name:GetUnboundedStringWidth()
		if not wide or issecretvalue and issecretvalue(wide) or wide <= f.look.name[3] then return end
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

-- What moves on a class's art, under the texts: the game turns the flames' pictures and drifts the bits (sparks, mist,
-- flakes), none of our code runs. (Started as the frame shows, stopped as it hides.)
-- A bit: file, from x, y, goes sideways, up, wide, high, seconds a round, where in it it starts, its strongest.
-- It waits, then lives: seconds, till it's all there, from when it fades, its color, how it grows, and does it fall (faster and faster).
-- A flame: file, box, and if it isn't the class's one loop from its start: its seconds a round, where in it it starts, a bit it lets go
-- (in the flame's own round, so the two can't drift apart). swing: one picture the game turns, not 32, about its own middle (what it
-- hangs from is there: rule forever.animation.origin-offset-far): seconds and degrees, one after the other, back where it began. glow: one picture that comes and goes, its weakest.
local BITS = {
	WarriorSpark = { 1.3, 0.2, 0.5 },
	DeathKnightMist1 = { 3.4, 0.85, 1.36, { 0.72, 0.88, 0.97 }, 0.65, 1.4 }, DeathKnightMist2 = { 3.4, 0.85, 1.36, { 0.72, 0.88, 0.97 }, 0.65, 1.4 },
	DeathKnightFlake = { 2.2, 0.33, 1.32, { 0.85, 0.96, 1 } },
	RoguePoisonDrop = { 0.75, 0.03, 0.49, nil, nil, nil, true },
}
local function Piece(f)
	local texture = f:CreateTexture(nil, "OVERLAY", nil, 1)
	texture:SetTexelSnappingBias(0)
	texture:SetSnapToPixelGrid(false)
	return texture
end
local function Moving(f)
	local texture = Piece(f)
	local group = texture:CreateAnimationGroup()
	group:SetLooping("REPEAT")
	return texture, group
end
local function Bit(f, one, bit, group)
	local life, whole, fade, color, small, big, falls = unpack(BITS[one[1]], 1, 7)
	bit:SetTexture(ns.TEXTURES .. one[1])
	if color then bit:SetVertexColor(color[1], color[2], color[3]) end
	bit:SetSize(one[6], one[7])
	bit:SetPoint("CENTER", f, "TOPLEFT", one[2], -one[3])
	bit:SetAlpha(0)
	local function Add(kind, from, till)
		local step = group:CreateAnimation(kind)
		if group:GetParent() ~= bit then step:SetTarget(bit) end
		step:SetStartDelay(one[8] - life + from)
		step:SetDuration(till - from)
		return step
	end
	local go = Add("Translation", 0, life)
	go:SetOffset(one[4], one[5])
	if falls then go:SetSmoothing("IN") end
	if small then
		local grow = Add("Scale", 0, life)
		grow:SetScaleFrom(small, small)
		grow:SetScaleTo(big, big)
	end
	local up, out = Add("Alpha", 0, whole), Add("Alpha", fade, life)
	up:SetFromAlpha(0)
	up:SetToAlpha(one[10])
	out:SetFromAlpha(one[10])
	out:SetToAlpha(0)
	bit.go = go
	f.bits[#f.bits + 1] = bit
end
local function Burn(f, moves)
	f.flames, f.bits, f.burning = {}, {}, {}
	for i, one in ipairs(moves.flames) do
		local flame, group = Moving(f)
		flame.file = one[1]
		Place(flame, one[2])
		if one.swing then
			for order, step in ipairs(one.swing) do
				local turn = group:CreateAnimation("Rotation")
				turn:SetOrder(order)
				turn:SetDuration(step[1])
				turn:SetDegrees(step[2])
				turn:SetOrigin("CENTER", 0, 0)
				turn:SetSmoothing("IN_OUT")
			end
		elseif one.glow then
			flame:SetAlpha(one.glow)
			for order = 1, 2 do
				local glow = group:CreateAnimation("Alpha")
				glow:SetOrder(order)
				glow:SetDuration(one[3] / 2)
				glow:SetFromAlpha(order == 1 and one.glow or 1)
				glow:SetToAlpha(order == 1 and 1 or one.glow)
				glow:SetSmoothing("IN_OUT")
			end
		else
			local flip = group:CreateAnimation("FlipBook")
			flip:SetDuration(one[3] or moves.loop)
			flip:SetFlipBookRows(4)
			flip:SetFlipBookColumns(8)
			flip:SetFlipBookFrames(32)
			flip:SetFlipBookFrameWidth(0)
			flip:SetFlipBookFrameHeight(0)
		end
		if one[5] then Bit(f, one[5], Piece(f), group) end
		f.flames[i], f.burning[#f.burning + 1] = flame, { group, one[4] or 0 }
	end
	for _, one in ipairs(moves.bits) do
		local bit, group = Moving(f)
		Bit(f, one, bit, group)
		f.burning[#f.burning + 1] = { group, one[9] }
	end
	local function Play() for _, one in ipairs(f.burning) do one[1]:Play(false, one[2]) end end
	f.Burn = Play
	f:SetScript("OnShow", Play)
	f:SetScript("OnHide", function() for _, one in ipairs(f.burning) do one[1]:Stop() end end)
	if f:IsVisible() then Play() end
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
	if look.moves then Burn(f, look.moves) end
	Fit(f)
	f.face = f:CreateTexture(nil, "BACKGROUND", nil, 2)
	f.face:SetSize(2 * look.face + 1, 2 * look.face + 1)
	local at = look.faceAt
	f.face:SetPoint("CENTER", f, "TOPLEFT", at and at[1] or 54, at and -at[2] or -49)
	Cut(f, f, f.face)
	f.health = Bar(f, look.health, HEALTH)
	f.power = Bar(f, look.power, MANA)
	local health, power, white = look.health, look.power, { 1, 1, 1 }
	local middle = health[1] + health[3] / 2 + 1.5
	f.name = Text(f, nil, NAME_SIZES[1], "CENTER", look.name[1], look.name[2], GOLD)
	f.nameSize = NAME_SIZES[1]
	f.name:SetWidth(look.name[3])
	f.name:SetJustifyH("CENTER")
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
		FitName(f)
		f.level:SetText(UnitLevel("player"))
		f.healthText:SetText("82%")
		return f
	end

	local function Refresh()
		if not (wearing and own.host:IsVisible()) then return end -- (shown again: OnShow brings it up to date)
		Fit(own.f)
		Honor.Refresh(own)
		FitName(own.f)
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

	Theme.FitName = FitName -- (the test's long name)
	function Theme.State() return own and own.f, wearing, own end
	return Theme
end

ns.ThemesTwoWarrior, ns.ThemesTwoWarlock = Make(WARRIOR), Make(WARLOCK)
ns.ThemesTwoDruid, ns.ThemesTwoPaladin = Make(DRUID), Make(PALADIN)
ns.ThemesTwoMage, ns.ThemesTwoHunter = Make(MAGE), Make(HUNTER)
ns.ThemesTwoShaman, ns.ThemesTwoRogue, ns.ThemesTwoPriest = Make(SHAMAN), Make(ROGUE), Make(PRIEST)
ns.ThemesTwoEvoker, ns.ThemesTwoMonk = Make(EVOKER), Make(MONK)
ns.ThemesTwoDeathKnight, ns.ThemesTwoDemonHunter = Make(DEATHKNIGHT), Make(DEMONHUNTER)
