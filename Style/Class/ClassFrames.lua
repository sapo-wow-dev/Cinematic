-- The class looks, your own player frame drawn whole for a class (2026-12-28, the user's own designs, all with a name panel of their own):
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
-- The art is our own (Media/make_class_art.py, make_class_plain.py), not the game's.
--
-- The picture lies over the face and bars, with holes for them; what's behind is cut to the holes (one mask), so nothing
-- shows through it in a fade. The game's art, bars and texts are see-through while it's on, its icons stay; the click
-- area is the game's. A third bar (the game's own code has one for Astral Power, none in Cat or Bear Form) isn't on it yet.
-- Health and power are secret in the game's hands: Honor's own calls pass them straight into the bars, never read.
--
-- Cost: nothing until picked. Then your own unit events (a few a second in a fight), a call or two each, no table, no
-- OnUpdate. Off: every event let go. What moves (the Warrior's fire, the Death Knight's frost, the Rogue's poison, the Hunter's wind) is played by the game itself (animations), only while it's shown.
local ADDON_NAME, ns = ...
ns.Module("style", function()

local FONT = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Fonts\\Marcellus-Regular.ttf"
local CLAMP = "CLAMPTOBLACKADDITIVE"
-- (Health's fill has its own greens; power's is gray, tinted.)
local HEALTH, MANA, TONE = { 1, 1, 1 }, { 0.16, 0.42, 0.86 }, 1 -- (0.8 made energy olive, q02c4)
-- (Your name's sizes: the first it fits at. 11 filled the panels, a y hung over the edge, qb5f2.)
local NAME_SIZES = { 10, 9.5, 9, 8.5 }
local GOLD = { 1, 0.87, 0.45 }
-- What moves on nine of the classes, piece by piece (how to read one: Media/make_class_moves.py; STEPS below plays them).
local PIECES = {}
-- (What make_class_moves.py writes, from here
PIECES.priest = {
	{ "PriestTasselLeft", { 17.13, 64.61, 15.54, 42.89 },
		{ 23, 0,
			{ "turn", 0.958, 0.862, 2.6, 0, "IN_OUT" }, { "turn", 1.821, 1.246, -6.2, 0, "IN_OUT" }, { "turn", 3.067, 1.246, 5.8, 0, "IN_OUT" }, { "turn", 4.312, 1.246, -3.1, 0, "IN_OUT" }, { "turn", 5.558, 1.15, 0.9, 0, "IN_OUT" },
			{ "turn", 13.896, 0.863, -1.8, 0, "IN_OUT" }, { "turn", 14.758, 1.246, 3.8, 0, "IN_OUT" }, { "turn", 16.004, 1.246, -2.8, 0, "IN_OUT" }, { "turn", 17.25, 0.958, 0.8, 0, "IN_OUT" } } },
	{ "PriestTasselRight", { 73.38, 51.56, 18.02, 57.8 },
		{ 27, 0,
			{ "turn", 9.562, 1.237, -2, 0, "IN_OUT" }, { "turn", 10.8, 1.8, 5, 0, "IN_OUT" }, { "turn", 12.6, 1.8, -4.9, 0, "IN_OUT" }, { "turn", 14.4, 1.8, 2.7, 0, "IN_OUT" }, { "turn", 16.2, 1.35, -0.8, 0, "IN_OUT" },
			{ "turn", 22.5, 1.125, 1.4, 0, "IN_OUT" }, { "turn", 23.625, 1.688, -2.6, 0, "IN_OUT" }, { "turn", 25.312, 1.238, 1.2, 0, "IN_OUT" } } },
	{ "PriestGlow", { 29.4, -32.35, 48.48, 28.59 }, layer = 2, add = true, alpha = 0.15,
		{ 6, 0, { "fade", 0, 3, 0.15, 1, "IN_OUT" }, { "fade", 3, 3, 1, 0.15, "IN_OUT" } } },
	{ "PriestMote", { 33.44, -17.43, 11.19, 11.19 }, layer = 3, alpha = 0,
		{ 12, 0,
			{ "move", 0, 5, 0, 18.336 }, { "move", 0, 2.5, -2.486, 0, "IN_OUT" }, { "move", 2.5, 2.5, 1.989, 0, "IN_OUT" }, { "fade", 0, 1.25, 0, 0.95, "IN_OUT" }, { "fade", 2.5, 2.5, 0.95, 0, "IN_OUT" } } },
	{ "PriestMote", { 74.68, -12.55, 9.51, 9.51 }, layer = 3, alpha = 0,
		{ 12, 0,
			{ "move", 1.1, 5.4, 0, 20.2 }, { "move", 1.1, 2.7, 2.797, 0, "IN_OUT" }, { "move", 3.8, 2.7, -2.238, 0, "IN_OUT" }, { "fade", 1.1, 1.35, 0, 0.9, "IN_OUT" }, { "fade", 3.8, 2.7, 0.9, 0, "IN_OUT" } } },
	{ "PriestMote", { 5.72, 0.53, 10.07, 10.07 }, layer = 3, alpha = 0,
		{ 12, 0,
			{ "move", 2, 5.6, 0, 20.2 }, { "move", 2, 2.8, 2.175, 0, "IN_OUT" }, { "move", 4.8, 2.8, -1.74, 0, "IN_OUT" }, { "fade", 2, 1.4, 0, 0.85, "IN_OUT" }, { "fade", 4.8, 2.8, 0.85, 0, "IN_OUT" } } },
	{ "PriestMote", { 41.83, -21.01, 8.39, 8.39 }, layer = 3, alpha = 0,
		{ 12, 0,
			{ "move", 3, 4.6, 0, 14.917 }, { "move", 3, 2.3, -1.554, 0, "IN_OUT" }, { "move", 5.3, 2.3, 1.243, 0, "IN_OUT" }, { "fade", 3, 1.15, 0, 0.9, "IN_OUT" }, { "fade", 5.3, 2.3, 0.9, 0, "IN_OUT" } } },
	{ "PriestMote", { 88.6, -0.03, 11.19, 11.19 }, layer = 3, alpha = 0,
		{ 12, 0,
			{ "move", 3.9, 5.6, 0, 20.977 }, { "move", 3.9, 2.8, -2.486, 0, "IN_OUT" }, { "move", 6.7, 2.8, 1.989, 0, "IN_OUT" }, { "fade", 3.9, 1.4, 0, 0.9, "IN_OUT" }, { "fade", 6.7, 2.8, 0.9, 0, "IN_OUT" } } },
	{ "PriestMote", { 23.99, -10.72, 8.95, 8.95 }, layer = 3, alpha = 0,
		{ 12, 0,
			{ "move", 4.9, 5.2, 0, 19.89 }, { "move", 4.9, 2.6, 2.486, 0, "IN_OUT" }, { "move", 7.5, 2.6, -1.989, 0, "IN_OUT" }, { "fade", 4.9, 1.3, 0, 0.9, "IN_OUT" }, { "fade", 7.5, 2.6, 0.9, 0, "IN_OUT" } } },
	{ "PriestMote", { 62.34, -17.43, 11.19, 11.19 }, layer = 3, alpha = 0,
		{ 12, 0,
			{ "move", 5.8, 5, 0, 17.403 }, { "move", 5.8, 2.5, 2.175, 0, "IN_OUT" }, { "move", 8.3, 2.5, -1.74, 0, "IN_OUT" }, { "fade", 5.8, 1.25, 0, 0.95, "IN_OUT" }, { "fade", 8.3, 2.5, 0.95, 0, "IN_OUT" } } },
	{ "PriestMote", { -1.8, 11.65, 8.95, 8.95 }, layer = 3, alpha = 0,
		{ 12, 11.78,
			{ "move", 6.38, 5.6, 0, 20.2 }, { "move", 6.38, 2.8, -1.554, 0, "IN_OUT" }, { "move", 9.18, 2.8, 1.243, 0, "IN_OUT" }, { "fade", 6.38, 1.4, 0, 0.8, "IN_OUT" }, { "fade", 9.18, 2.8, 0.8, 0, "IN_OUT" } } },
	{ "PriestMote", { 56.31, -22.22, 8.95, 8.95 }, layer = 3, alpha = 0,
		{ 12, 11.88,
			{ "move", 7.38, 4.6, 0, 13.985 }, { "move", 7.38, 2.3, 1.865, 0, "IN_OUT" }, { "move", 9.68, 2.3, -1.492, 0, "IN_OUT" }, { "fade", 7.38, 1.15, 0, 0.9, "IN_OUT" }, { "fade", 9.68, 2.3, 0.9, 0, "IN_OUT" } } },
	{ "PriestMote", { 14.48, -7.49, 11.19, 11.19 }, layer = 3, alpha = 0,
		{ 12, 10.18,
			{ "move", 6.58, 5.4, 0, 20.977 }, { "move", 6.58, 2.7, -2.175, 0, "IN_OUT" }, { "move", 9.28, 2.7, 1.74, 0, "IN_OUT" }, { "fade", 6.58, 1.35, 0, 0.9, "IN_OUT" }, { "fade", 9.28, 2.7, 0.9, 0, "IN_OUT" } } },
	{ "PriestMote", { 81.8, -5.13, 8.95, 8.95 }, layer = 3, alpha = 0,
		{ 12, 9.08,
			{ "move", 6.58, 5.4, 0, 20.2 }, { "move", 6.58, 2.7, 1.865, 0, "IN_OUT" }, { "move", 9.28, 2.7, -1.492, 0, "IN_OUT" }, { "fade", 6.58, 1.35, 0, 0.9, "IN_OUT" }, { "fade", 9.28, 2.7, 0.9, 0, "IN_OUT" } } },
	{ "PriestMote", { 28.93, -16.04, 8.39, 8.39 }, layer = 3, alpha = 0,
		{ 12, 8.38,
			{ "move", 6.98, 5, 0, 18.647 }, { "move", 6.98, 2.5, 1.554, 0, "IN_OUT" }, { "move", 9.48, 2.5, -1.243, 0, "IN_OUT" }, { "fade", 6.98, 1.25, 0, 0.85, "IN_OUT" }, { "fade", 9.48, 2.5, 0.85, 0, "IN_OUT" } } },
}
PIECES.evoker = {
	{ "EvokerMouth", { 45.87, 18.62, 16.16, 14.61 }, alpha = 0.08,
		{ 6, 0, { "fade", 0, 3, 0.08, 0.42, "IN_OUT" }, { "fade", 3, 3, 0.42, 0.08, "IN_OUT" } } },
	{ "EvokerGemRed", { 48.36, -0.96, 11.19, 11.19 }, alpha = 0,
		{ 9.7, 0,
			{ "fade", 1.1, 0.836, 0, 1, "IN_OUT" }, { "fade", 1.936, 1.364, 1, 0, "IN_OUT" }, { "fade", 6.9, 0.646, 0, 0.8, "IN_OUT" }, { "fade", 7.546, 1.054, 0.8, 0, "IN_OUT" } } },
	{ "EvokerGemBlue", { 41.83, 3.39, 10.88, 11.19 }, alpha = 0,
		{ 12.1, 0,
			{ "fade", 3.6, 0.76, 0, 1, "IN_OUT" }, { "fade", 4.36, 1.24, 1, 0, "IN_OUT" }, { "fade", 9.3, 0.874, 0, 0.9, "IN_OUT" }, { "fade", 10.174, 1.426, 0.9, 0, "IN_OUT" } } },
	{ "EvokerGemGreen", { 55.2, 3.08, 10.88, 11.5 }, alpha = 0,
		{ 12.9, 0,
			{ "fade", 0.2, 0.646, 0, 0.8, "IN_OUT" }, { "fade", 0.846, 1.054, 0.8, 0, "IN_OUT" }, { "fade", 5.2, 0.912, 0, 1, "IN_OUT" }, { "fade", 6.112, 1.488, 1, 0, "IN_OUT" } } },
	{ "EvokerGemPurple", { 41.83, 11.16, 10.57, 11.19 }, alpha = 0,
		{ 10.8, 0,
			{ "fade", 2.4, 0.684, 0, 0.85, "IN_OUT" }, { "fade", 3.084, 1.116, 0.85, 0, "IN_OUT" }, { "fade", 8.1, 0.836, 0, 1, "IN_OUT" }, { "fade", 8.936, 1.364, 1, 0, "IN_OUT" } } },
	{ "EvokerGemOrange", { 55.51, 11.47, 10.88, 10.88 }, alpha = 0,
		{ 13.9, 7.68,
			{ "fade", 4.18, 0.874, 0, 1, "IN_OUT" }, { "fade", 5.054, 1.426, 1, 0, "IN_OUT" }, { "fade", 10.28, 0.646, 0, 0.85, "IN_OUT" }, { "fade", 10.926, 1.054, 0.85, 0, "IN_OUT" } } },
	{ "EvokerEmberCool", { 44.8, 23.14, 5.88, 5.88 }, layer = 2, alpha = 0,
		{ 6, 0,
			{ "move", 0, 4.6, -18.336, 29.834 }, { "move", 0, 2.3, -2.175, 0, "IN_OUT" }, { "move", 2.3, 2.3, 2.175, 0, "IN_OUT" }, { "grow", 0, 4.6, 1.764, 1.764 }, { "fade", 0, 0.322, 0, 1 },
			{ "fade", 3.22, 1.38, 1, 0 } } },
	{ "EvokerEmberHot", { 44.8, 23.14, 5.88, 5.88 }, layer = 3, alpha = 0,
		{ 6, 0,
			{ "move", 0, 4.6, -18.336, 29.834 }, { "move", 0, 2.3, -2.175, 0, "IN_OUT" }, { "move", 2.3, 2.3, 2.175, 0, "IN_OUT" }, { "grow", 0, 4.6, 1.764, 1.764 }, { "fade", 0, 0.322, 0, 1 },
			{ "fade", 1.15, 2.07, 1, 0.1 }, { "fade", 3.22, 0.23, 0.1, 0 } } },
	{ "EvokerEmberCool", { 57.81, 23.56, 5.03, 5.03 }, layer = 2, alpha = 0,
		{ 6, 4.48,
			{ "move", 1.18, 4.8, 17.87, 30.767 }, { "move", 1.18, 2.4, 2.175, 0, "IN_OUT" }, { "move", 3.58, 2.4, -2.175, 0, "IN_OUT" }, { "grow", 1.18, 4.8, 1.764, 1.764 }, { "fade", 1.18, 0.336, 0, 1 },
			{ "fade", 4.54, 1.44, 1, 0 } } },
	{ "EvokerEmberHot", { 57.81, 23.56, 5.03, 5.03 }, layer = 3, alpha = 0,
		{ 6, 4.48,
			{ "move", 1.18, 4.8, 17.87, 30.767 }, { "move", 1.18, 2.4, 2.175, 0, "IN_OUT" }, { "move", 3.58, 2.4, -2.175, 0, "IN_OUT" }, { "grow", 1.18, 4.8, 1.764, 1.764 }, { "fade", 1.18, 0.336, 0, 1 },
			{ "fade", 2.38, 2.16, 1, 0.1 }, { "fade", 4.54, 0.24, 0.1, 0 } } },
	{ "EvokerEmberCool", { 46.24, 23.96, 3.92, 3.92 }, layer = 2, alpha = 0,
		{ 12, 0,
			{ "move", 7.4, 4.2, -19.89, 22.065 }, { "move", 7.4, 2.1, -1.243, 0, "IN_OUT" }, { "move", 9.5, 2.1, 1.243, 0, "IN_OUT" }, { "grow", 7.4, 4.2, 1.764, 1.764 }, { "fade", 7.4, 0.294, 0, 0.95 },
			{ "fade", 10.34, 1.26, 0.95, 0 } } },
	{ "EvokerEmberHot", { 46.24, 23.96, 3.92, 3.92 }, layer = 3, alpha = 0,
		{ 12, 0,
			{ "move", 7.4, 4.2, -19.89, 22.065 }, { "move", 7.4, 2.1, -1.243, 0, "IN_OUT" }, { "move", 9.5, 2.1, 1.243, 0, "IN_OUT" }, { "grow", 7.4, 4.2, 1.764, 1.764 }, { "fade", 7.4, 0.294, 0, 0.95 },
			{ "fade", 8.45, 1.89, 0.95, 0.095 }, { "fade", 10.34, 0.21, 0.095, 0 } } },
	{ "EvokerEmberCool", { 57.76, 23.98, 4.2, 4.2 }, layer = 2, alpha = 0,
		{ 12, 10.78,
			{ "move", 7.78, 4.2, 19.268, 22.065 }, { "move", 7.78, 2.1, 1.243, 0, "IN_OUT" }, { "move", 9.88, 2.1, -1.243, 0, "IN_OUT" }, { "grow", 7.78, 4.2, 1.764, 1.764 }, { "fade", 7.78, 0.294, 0, 0.95 },
			{ "fade", 10.72, 1.26, 0.95, 0 } } },
	{ "EvokerEmberHot", { 57.76, 23.98, 4.2, 4.2 }, layer = 3, alpha = 0,
		{ 12, 10.78,
			{ "move", 7.78, 4.2, 19.268, 22.065 }, { "move", 7.78, 2.1, 1.243, 0, "IN_OUT" }, { "move", 9.88, 2.1, -1.243, 0, "IN_OUT" }, { "grow", 7.78, 4.2, 1.764, 1.764 }, { "fade", 7.78, 0.294, 0, 0.95 },
			{ "fade", 8.83, 1.89, 0.95, 0.095 }, { "fade", 10.72, 0.21, 0.095, 0 } } },
	{ "EvokerEmberCool", { 35.37, -9.29, 16.02, 16.02 }, layer = 2, alpha = 0,
		{ 6, 5.98,
			{ "move", 1.58, 4.4, -1.243, 24.24 }, { "move", 1.58, 2.2, 2.02, 0, "IN_OUT" }, { "move", 3.78, 2.2, -2.02, 0, "IN_OUT" }, { "grow", 1.58, 4.4, 0.633, 0.633 }, { "fade", 1.58, 0.308, 0, 1 },
			{ "fade", 4.66, 1.32, 1, 0 } } },
	{ "EvokerEmberHot", { 35.37, -9.29, 16.02, 16.02 }, layer = 3, alpha = 0,
		{ 6, 5.98,
			{ "move", 1.58, 4.4, -1.243, 24.24 }, { "move", 1.58, 2.2, 2.02, 0, "IN_OUT" }, { "move", 3.78, 2.2, -2.02, 0, "IN_OUT" }, { "grow", 1.58, 4.4, 0.633, 0.633 }, { "fade", 1.58, 0.308, 0, 1 },
			{ "fade", 2.68, 1.98, 1, 0.1 }, { "fade", 4.66, 0.22, 0.1, 0 } } },
	{ "EvokerEmberCool", { 55.79, -10.16, 17.77, 17.77 }, layer = 2, alpha = 0,
		{ 6, 2.98,
			{ "move", 1.38, 4.6, 1.243, 25.173 }, { "move", 1.38, 2.3, -2.02, 0, "IN_OUT" }, { "move", 3.68, 2.3, 2.02, 0, "IN_OUT" }, { "grow", 1.38, 4.6, 0.633, 0.633 }, { "fade", 1.38, 0.322, 0, 1 },
			{ "fade", 4.6, 1.38, 1, 0 } } },
	{ "EvokerEmberHot", { 55.79, -10.16, 17.77, 17.77 }, layer = 3, alpha = 0,
		{ 6, 2.98,
			{ "move", 1.38, 4.6, 1.243, 25.173 }, { "move", 1.38, 2.3, -2.02, 0, "IN_OUT" }, { "move", 3.68, 2.3, 2.02, 0, "IN_OUT" }, { "grow", 1.38, 4.6, 0.633, 0.633 }, { "fade", 1.38, 0.322, 0, 1 },
			{ "fade", 2.53, 2.07, 1, 0.1 }, { "fade", 4.6, 0.23, 0.1, 0 } } },
	{ "EvokerEmberCool", { 36.3, -7.75, 11.07, 11.07 }, layer = 2, alpha = 0,
		{ 12, 0,
			{ "move", 5, 3.8, 1.554, 18.647 }, { "move", 5, 1.9, -1.554, 0, "IN_OUT" }, { "move", 6.9, 1.9, 1.554, 0, "IN_OUT" }, { "grow", 5, 3.8, 0.633, 0.633 }, { "fade", 5, 0.266, 0, 0.9 },
			{ "fade", 7.66, 1.14, 0.9, 0 } } },
	{ "EvokerEmberHot", { 36.3, -7.75, 11.07, 11.07 }, layer = 3, alpha = 0,
		{ 12, 0,
			{ "move", 5, 3.8, 1.554, 18.647 }, { "move", 5, 1.9, -1.554, 0, "IN_OUT" }, { "move", 6.9, 1.9, 1.554, 0, "IN_OUT" }, { "grow", 5, 3.8, 0.633, 0.633 }, { "fade", 5, 0.266, 0, 0.9 },
			{ "fade", 5.95, 1.71, 0.9, 0.09 }, { "fade", 7.66, 0.19, 0.09, 0 } } },
	{ "EvokerEmberCool", { 42.59, -14.5, 13.39, 13.39 }, layer = 2, alpha = 0,
		{ 12, 0,
			{ "move", 2.2, 4, -3.108, 20.511 }, { "move", 2.2, 2, -1.554, 0, "IN_OUT" }, { "move", 4.2, 2, 1.554, 0, "IN_OUT" }, { "grow", 2.2, 4, 0.633, 0.633 }, { "fade", 2.2, 0.28, 0, 1 },
			{ "fade", 5, 1.2, 1, 0 } } },
	{ "EvokerEmberHot", { 42.59, -14.5, 13.39, 13.39 }, layer = 3, alpha = 0,
		{ 12, 0,
			{ "move", 2.2, 4, -3.108, 20.511 }, { "move", 2.2, 2, -1.554, 0, "IN_OUT" }, { "move", 4.2, 2, 1.554, 0, "IN_OUT" }, { "grow", 2.2, 4, 0.633, 0.633 }, { "fade", 2.2, 0.28, 0, 1 },
			{ "fade", 3.2, 1.8, 1, 0.1 }, { "fade", 5, 0.2, 0.1, 0 } } },
	{ "EvokerEmberCool", { 52.41, -15.87, 14.28, 14.28 }, layer = 2, alpha = 0,
		{ 12, 11.48,
			{ "move", 7.78, 4.2, 3.108, 21.443 }, { "move", 7.78, 2.1, 1.709, 0, "IN_OUT" }, { "move", 9.88, 2.1, -1.709, 0, "IN_OUT" }, { "grow", 7.78, 4.2, 0.633, 0.633 }, { "fade", 7.78, 0.294, 0, 1 },
			{ "fade", 10.72, 1.26, 1, 0 } } },
	{ "EvokerEmberHot", { 52.41, -15.87, 14.28, 14.28 }, layer = 3, alpha = 0,
		{ 12, 11.48,
			{ "move", 7.78, 4.2, 3.108, 21.443 }, { "move", 7.78, 2.1, 1.709, 0, "IN_OUT" }, { "move", 9.88, 2.1, -1.709, 0, "IN_OUT" }, { "grow", 7.78, 4.2, 0.633, 0.633 }, { "fade", 7.78, 0.294, 0, 1 },
			{ "fade", 8.83, 1.89, 1, 0.1 }, { "fade", 10.72, 0.21, 0.1, 0 } } },
	{ "EvokerEmberCool", { 48.45, -24.96, 11.94, 11.94 }, layer = 2, alpha = 0,
		{ 12, 9.48,
			{ "move", 8.38, 3.6, 1.554, 13.053 }, { "move", 8.38, 1.8, 1.398, 0, "IN_OUT" }, { "move", 10.18, 1.8, -1.398, 0, "IN_OUT" }, { "grow", 8.38, 3.6, 0.633, 0.633 }, { "fade", 8.38, 0.252, 0, 0.95 },
			{ "fade", 10.9, 1.08, 0.95, 0 } } },
	{ "EvokerEmberHot", { 48.45, -24.96, 11.94, 11.94 }, layer = 3, alpha = 0,
		{ 12, 9.48,
			{ "move", 8.38, 3.6, 1.554, 13.053 }, { "move", 8.38, 1.8, 1.398, 0, "IN_OUT" }, { "move", 10.18, 1.8, -1.398, 0, "IN_OUT" }, { "grow", 8.38, 3.6, 0.633, 0.633 }, { "fade", 8.38, 0.252, 0, 0.95 },
			{ "fade", 9.28, 1.62, 0.95, 0.095 }, { "fade", 10.9, 0.18, 0.095, 0 } } },
}
PIECES.shaman = {
	{ "ShamanLavaLeft", { 3.92, 4.94, 28.59, 27.97 },
		{ 4, 0, { "flip", 0, 4 } } },
	{ "ShamanLavaRight", { 74.77, 4.94, 28.9, 27.66 },
		{ 4, 0, { "flip", 0, 4 } } },
	{ "ShamanRockLeft", { 5.47, -26.45, 25.79, 32.01 },
		{ 6, 0, { "flip", 0, 6 } } },
	{ "ShamanRockRight", { 76.02, -26.45, 25.79, 32.01 },
		{ 6, 0, { "flip", 0, 6 } } },
	{ "ShamanChipTop", { 21.8, -24.87, 11.81, 14.92 },
		{ 4, 1.4,
			{ "move", 0, 2, 0, 3.419, "IN_OUT" }, { "move", 2, 2, 0, -3.419, "IN_OUT" }, { "turn", 0, 0.3, -0.979, 0, "OUT" }, { "turn", 0.3, 2, 18, 0, "IN_OUT" }, { "turn", 2.3, 1.7, -17.021, 0, "IN" } } },
	{ "ShamanChipLeft", { 6.21, 1.32, 10.57, 9.32 },
		{ 4, 3.2,
			{ "move", 0, 2, 0, 2.222, "IN_OUT" }, { "move", 2, 2, 0, -2.222, "IN_OUT" }, { "turn", 0, 0.3, 0.87, 0, "OUT" }, { "turn", 0.3, 2, -16, 0, "IN_OUT" }, { "turn", 2.3, 1.7, 15.13, 0, "IN" } } },
	{ "ShamanChipRight", { 89.05, -1.36, 13.05, 12.12 },
		{ 3, 0.45,
			{ "move", 0, 1.5, 0, 2.222, "IN_OUT" }, { "move", 1.5, 1.5, 0, -2.222, "IN_OUT" }, { "turn", 0, 0.225, -0.87, 0, "OUT" }, { "turn", 0.225, 1.5, 16, 0, "IN_OUT" }, { "turn", 1.725, 1.275, -15.13, 0, "IN" } } },
	{ "ShamanGem1", { 3.92, 32.91, 16.16, 16.78 }, add = true, alpha = 0,
		{ 12, 0,
			{ "fade", 0.6, 0.45, 0, 1, "IN_OUT" }, { "fade", 1.05, 1.15, 1, 0, "IN_OUT" }, { "fade", 6.9, 0.45, 0, 1, "IN_OUT" }, { "fade", 7.35, 1.15, 1, 0, "IN_OUT" } } },
	{ "ShamanGem2", { 3.92, 45.96, 16.16, 16.78 }, add = true, alpha = 0,
		{ 12, 0,
			{ "fade", 3.4, 0.45, 0, 1, "IN_OUT" }, { "fade", 3.85, 1.15, 1, 0, "IN_OUT" }, { "fade", 9.9, 0.45, 0, 1, "IN_OUT" }, { "fade", 10.35, 1.15, 1, 0, "IN_OUT" } } },
	{ "ShamanGem3", { 73.84, 63.37, 18.02, 18.02 }, add = true, alpha = 0,
		{ 12, 0,
			{ "fade", 2, 0.45, 0, 1, "IN_OUT" }, { "fade", 2.45, 1.15, 1, 0, "IN_OUT" }, { "fade", 8.3, 0.45, 0, 1, "IN_OUT" }, { "fade", 8.75, 1.15, 1, 0, "IN_OUT" } } },
	{ "ShamanGem4", { 63.59, 72.38, 18.02, 18.02 }, add = true, alpha = 0,
		{ 12, 5.68,
			{ "fade", 4.78, 0.45, 0, 1, "IN_OUT" }, { "fade", 5.23, 1.15, 1, 0, "IN_OUT" }, { "fade", 10.38, 0.45, 0, 1, "IN_OUT" }, { "fade", 10.83, 1.15, 1, 0, "IN_OUT" } } },
	{ "ShamanGem5", { 45.56, 76.42, 16.16, 21.44 }, add = true, alpha = 0,
		{ 12, 0, { "fade", 5.8, 0.45, 0, 1, "IN_OUT" }, { "fade", 6.25, 1.15, 1, 0, "IN_OUT" } } },
	{ "ShamanBoltRight0", { 55.2, 83.88, 25.17, 17.09 }, layer = 2, add = true, alpha = 0,
		{ 12, 0, { "fade", 1.6, 0.04, 0.8, 0.8 }, { "fade", 1.64, 0.04, 0.55, 0.55 }, { "fade", 1.68, 0.01, 0, 0 } } },
	{ "ShamanBoltRight1", { 56.44, 81.7, 26.11, 18.96 }, layer = 2, add = true, alpha = 0,
		{ 12, 0,
			{ "fade", 1.72, 0.04, 0.9, 0.9 }, { "fade", 1.76, 0.04, 0.45, 0.45 }, { "fade", 1.8, 0.04, 0.18, 0.18 }, { "fade", 1.84, 0.01, 0, 0 } } },
	{ "ShamanBoltRight3", { 67.94, 75.18, 25.17, 21.13 }, layer = 2, add = true, alpha = 0,
		{ 12, 0, { "fade", 9.2, 0.04, 0.8, 0.8 }, { "fade", 9.24, 0.04, 0.55, 0.55 }, { "fade", 9.28, 0.01, 0, 0 } } },
	{ "ShamanBoltRight2", { 71.04, 64.3, 27.35, 28.59 }, layer = 2, add = true, alpha = 0,
		{ 12, 0,
			{ "fade", 9.32, 0.04, 0.9, 0.9 }, { "fade", 9.36, 0.04, 0.45, 0.45 }, { "fade", 9.4, 0.04, 0.18, 0.18 }, { "fade", 9.44, 0.01, 0, 0 } } },
	{ "ShamanBoltLeft3", { 1.74, 64.61, 18.65, 24.86 }, layer = 2, add = true, alpha = 0,
		{ 12, 0, { "fade", 6, 0.04, 0.8, 0.8 }, { "fade", 6.04, 0.04, 0.55, 0.55 }, { "fade", 6.08, 0.01, 0, 0 } } },
	{ "ShamanBoltLeft4", { 8.89, 77.35, 27.35, 18.65 }, layer = 2, add = true, alpha = 0,
		{ 12, 0,
			{ "fade", 6.12, 0.04, 0.9, 0.9 }, { "fade", 6.16, 0.04, 0.45, 0.45 }, { "fade", 6.2, 0.04, 0.18, 0.18 }, { "fade", 6.24, 0.01, 0, 0 } } },
}
PIECES.druid = {
	{ "DruidVineLeft", { 28.62, 76.58, 24.24, 41.64 }, layer = -1,
		{ 24, 0,
			{ "grow", 0, 2.1, 1, 0.836, "IN_OUT" }, { "grow", 2.1, 2, 1, 1.261, "IN_OUT" }, { "grow", 4.1, 2.3, 1, 0.816, "IN_OUT" }, { "grow", 6.4, 1.9, 1, 1.176, "IN_OUT" }, { "grow", 8.3, 2, 1, 0.802, "IN_OUT" },
			{ "grow", 10.3, 2.3, 1, 1.284, "IN_OUT" }, { "grow", 12.6, 2.3, 1, 0.831, "IN_OUT" }, { "grow", 14.9, 1.9, 1, 1.182, "IN_OUT" }, { "grow", 16.8, 2.2, 1, 0.799, "IN_OUT" }, { "grow", 19, 2.4, 1, 1.23, "IN_OUT" },
			{ "grow", 21.4, 1.3, 1, 0.916, "IN_OUT" }, { "grow", 22.7, 1.3, 1, 1.086, "IN_OUT" } },
		{ 24, 23.5,
			{ "turn", 0, 2.1, 16.2, 0, "IN_OUT" }, { "turn", 2.1, 2, -21.6, 0, "IN_OUT" }, { "turn", 4.1, 2.3, 19.2, 0, "IN_OUT" }, { "turn", 6.4, 1.9, -15, 0, "IN_OUT" }, { "turn", 8.3, 2, 19.8, 0, "IN_OUT" },
			{ "turn", 10.3, 2.3, -22.8, 0, "IN_OUT" }, { "turn", 12.6, 2.3, 17.4, 0, "IN_OUT" }, { "turn", 14.9, 1.9, -15.6, 0, "IN_OUT" }, { "turn", 16.8, 2.2, 20.4, 0, "IN_OUT" }, { "turn", 19, 2.4, -18.6, 0, "IN_OUT" },
			{ "turn", 21.4, 1.3, 8.4, 0, "IN_OUT" }, { "turn", 22.7, 1.3, -7.8, 0, "IN_OUT" } } },
	{ "DruidVineRight", { 54.73, 82.2, 24.86, 28.84 }, layer = -1,
		{ 24, 0,
			{ "grow", 0, 1.9, 1, 1.239, "IN_OUT" }, { "grow", 1.9, 1.8, 1, 0.764, "IN_OUT" }, { "grow", 3.7, 2.1, 1, 1.28, "IN_OUT" }, { "grow", 5.8, 1.8, 1, 0.81, "IN_OUT" }, { "grow", 7.6, 1.9, 1, 1.306, "IN_OUT" },
			{ "grow", 9.5, 2.2, 1, 0.772, "IN_OUT" }, { "grow", 11.7, 1.8, 1, 1.241, "IN_OUT" }, { "grow", 13.5, 1.9, 1, 0.755, "IN_OUT" }, { "grow", 15.4, 2.2, 1, 1.314, "IN_OUT" }, { "grow", 17.6, 1.8, 1, 0.819, "IN_OUT" },
			{ "grow", 19.4, 2.1, 1, 1.274, "IN_OUT" }, { "grow", 21.5, 2.5, 1, 0.785, "IN_OUT" } },
		{ 24, 23.5,
			{ "turn", 0, 1.9, -22.95, 0, "IN_OUT" }, { "turn", 1.9, 1.8, 28.05, 0, "IN_OUT" }, { "turn", 3.7, 2.1, -25.5, 0, "IN_OUT" }, { "turn", 5.8, 1.8, 22.1, 0, "IN_OUT" }, { "turn", 7.6, 1.9, -28.9, 0, "IN_OUT" },
			{ "turn", 9.5, 2.2, 28.05, 0, "IN_OUT" }, { "turn", 11.7, 1.8, -22.95, 0, "IN_OUT" }, { "turn", 13.5, 1.9, 28.9, 0, "IN_OUT" }, { "turn", 15.4, 2.2, -28.05, 0, "IN_OUT" }, { "turn", 17.6, 1.8, 21.25, 0, "IN_OUT" },
			{ "turn", 19.4, 2.1, -26.35, 0, "IN_OUT" }, { "turn", 21.5, 2.5, 26.35, 0, "IN_OUT" } } },
	{ "DruidLeaf", { 42.14, -28.93, 25.48, 50.66 },
		{ 8, 0, { "flip", 0, 8 } },
		{ 24, 0,
			{ "turn", 0, 3.2, -2, 0, "IN_OUT" }, { "turn", 3.2, 2, -5.5, 0, "IN_OUT" }, { "turn", 5.2, 2.7, 5, 0, "IN_OUT" }, { "turn", 7.9, 2, -2, 0, "IN_OUT" }, { "turn", 9.9, 3.1, 5, 0, "IN_OUT" },
			{ "turn", 13, 3.6, -2, 0, "IN_OUT" }, { "turn", 16.6, 2.1, -7.5, 0, "IN_OUT" }, { "turn", 18.7, 1.7, 4, 0, "IN_OUT" }, { "turn", 20.4, 1.4, -1.2, 0, "IN_OUT" }, { "turn", 21.8, 2.2, 6.2, 0, "IN_OUT" } } },
	{ "DruidMoon", { 35.93, -8.42, 35.43, 36.05 }, layer = 2, add = true, alpha = 0.1,
		{ 24, 0,
			{ "fade", 0, 4.8, 0.1, 0.9, "IN_OUT" }, { "fade", 4.8, 4.6, 0.9, 0.2, "IN_OUT" }, { "fade", 9.4, 2.2, 0.2, 0.35, "IN_OUT" }, { "fade", 11.6, 2.4, 0.35, 0.1, "IN_OUT" }, { "fade", 14, 4.4, 0.1, 1, "IN_OUT" },
			{ "fade", 18.4, 5.6, 1, 0.1, "IN_OUT" } } },
	{ "DruidGem", { 35.31, 70.83, 24.55, 23 }, layer = 2, add = true, alpha = 0.3,
		{ 24, 0,
			{ "fade", 0, 2.8, 0.3, 0.08, "IN_OUT" }, { "fade", 2.8, 3.8, 0.08, 0.08, "IN_OUT" }, { "fade", 6.6, 3.2, 0.08, 1, "IN_OUT" }, { "fade", 9.8, 2.8, 1, 0.3, "IN_OUT" }, { "fade", 12.6, 2.2, 0.3, 0.55, "IN_OUT" },
			{ "fade", 14.8, 3.8, 0.55, 0.08, "IN_OUT" }, { "fade", 18.6, 3, 0.08, 0.8, "IN_OUT" }, { "fade", 21.6, 2.4, 0.8, 0.3, "IN_OUT" } } },
}
PIECES.mage = {
	{ "MageRune1", { 8.89, 17.99, 5.28, 59.36 }, alpha = 0,
		{ 5.333, 0, { "fade", 0, 0.35, 0, 1 }, { "fade", 0.35, 1.25, 1, 0 } } },
	{ "MageRune2", { 11.69, 17.68, 4.66, 60.29 }, alpha = 0,
		{ 5.333, 0, { "fade", 0.283, 0.35, 0, 1 }, { "fade", 0.633, 1.25, 1, 0 } } },
	{ "MageRune3", { 13.86, 17.68, 4.35, 59.67 }, alpha = 0,
		{ 5.333, 0, { "fade", 0.567, 0.35, 0, 1 }, { "fade", 0.917, 1.25, 1, 0 } } },
	{ "MageRune4", { 15.73, 17.68, 4.66, 58.11 }, alpha = 0,
		{ 5.333, 0, { "fade", 0.85, 0.35, 0, 1 }, { "fade", 1.2, 1.25, 1, 0 } } },
	{ "MageRune5", { 17.9, 18.3, 4.35, 47.86 }, alpha = 0,
		{ 5.333, 0, { "fade", 1.133, 0.35, 0, 1 }, { "fade", 1.483, 1.25, 1, 0 } } },
	{ "MageRune6", { 19.77, 18.93, 4.66, 44.44 }, alpha = 0,
		{ 5.333, 0, { "fade", 1.417, 0.35, 0, 1 }, { "fade", 1.767, 1.25, 1, 0 } } },
	{ "MageRune7", { 21.94, 18.93, 4.66, 14.61 }, alpha = 0,
		{ 5.333, 0, { "fade", 1.7, 0.35, 0, 1 }, { "fade", 2.05, 1.25, 1, 0 } } },
	{ "MageRune8", { 76.64, 14.89, 6.53, 8.39 }, alpha = 0,
		{ 5.333, 0, { "fade", 1.95, 0.35, 0, 1 }, { "fade", 2.3, 1.25, 1, 0 } } },
	{ "MageRune9", { 80.06, 14.89, 5.28, 12.43 }, alpha = 0,
		{ 5.333, 0, { "fade", 2.22, 0.35, 0, 1 }, { "fade", 2.57, 1.25, 1, 0 } } },
	{ "MageRune10", { 82.54, 14.58, 5.28, 13.98 }, alpha = 0,
		{ 5.333, 0, { "fade", 2.49, 0.35, 0, 1 }, { "fade", 2.84, 1.25, 1, 0 } } },
	{ "MageRune11", { 84.72, 14.26, 5.28, 14.3 }, alpha = 0,
		{ 5.333, 0, { "fade", 2.76, 0.35, 0, 1 }, { "fade", 3.11, 1.25, 1, 0 } } },
	{ "MageRune12", { 87.21, 14.26, 5.28, 13.36 }, alpha = 0,
		{ 5.333, 0, { "fade", 3.03, 0.35, 0, 1 }, { "fade", 3.38, 1.25, 1, 0 } } },
	{ "MageRune13", { 89.38, 14.26, 5.59, 11.81 }, alpha = 0,
		{ 5.333, 0, { "fade", 3.3, 0.35, 0, 1 }, { "fade", 3.65, 1.25, 1, 0 } } },
	{ "MageCrystalLeft", { 21.01, -0.34, 11.81, 17.09 }, layer = 2,
		{ 5.333, 0, { "move", 0, 2.667, 0, 2.642, "IN_OUT" }, { "move", 2.667, 2.667, 0, -2.642, "IN_OUT" } } },
	{ "MageGlowLeft", { 18.21, -4.07, 16.47, 22.69 }, layer = 3, add = true, alpha = 0.05,
		{ 5.333, 0, { "move", 0, 2.667, 0, 2.642, "IN_OUT" }, { "move", 2.667, 2.667, 0, -2.642, "IN_OUT" } },
		{ 4, 0.4, { "fade", 0, 2, 0.05, 1, "IN_OUT" }, { "fade", 2, 2, 1, 0.05, "IN_OUT" } } },
	{ "MageCrystalBelow", { 24.74, 8.05, 9.63, 9.94 }, layer = 2,
		{ 5.333, 0.64, { "move", 0, 2.667, 0.777, 2.175, "IN_OUT" }, { "move", 2.667, 2.667, -0.777, -2.175, "IN_OUT" } } },
	{ "MageGlowBelow", { 24.74, 8.36, 9.63, 10.88 }, layer = 3, add = true, alpha = 0.045,
		{ 5.333, 0.64, { "move", 0, 2.667, 0.777, 2.175, "IN_OUT" }, { "move", 2.667, 2.667, -0.777, -2.175, "IN_OUT" } },
		{ 5.333, 2.933, { "fade", 0, 2.667, 0.045, 0.9, "IN_OUT" }, { "fade", 2.667, 2.667, 0.9, 0.045, "IN_OUT" } } },
	{ "MageCrystalDot", { 30.64, 2.14, 8.08, 6.84 }, layer = 2,
		{ 8, 4.4, { "move", 0, 4, 0.155, 2.02, "IN_OUT" }, { "move", 4, 4, -0.155, -2.02, "IN_OUT" } } },
	{ "MageGlowDot", { 30.33, -0.03, 9.32, 9.63 }, layer = 3, add = true, alpha = 0.045,
		{ 8, 4.4, { "move", 0, 4, 0.155, 2.02, "IN_OUT" }, { "move", 4, 4, -0.155, -2.02, "IN_OUT" } },
		{ 4, 2.48, { "fade", 0, 2, 0.045, 0.9, "IN_OUT" }, { "fade", 2, 2, 0.9, 0.045, "IN_OUT" } } },
	{ "MageCrystalRight", { 72.91, 0.59, 12.74, 14.92 }, layer = 2,
		{ 8, 3.2, { "move", 0, 4, 0, 2.642, "IN_OUT" }, { "move", 4, 4, 0, -2.642, "IN_OUT" } } },
	{ "MageGlowRight", { 71.36, -3.14, 16.16, 22.07 }, layer = 3, add = true, alpha = 0.05,
		{ 8, 3.2, { "move", 0, 4, 0, 2.642, "IN_OUT" }, { "move", 4, 4, 0, -2.642, "IN_OUT" } },
		{ 5.333, 1.867, { "fade", 0, 2.667, 0.05, 1, "IN_OUT" }, { "fade", 2.667, 2.667, 1, 0.05, "IN_OUT" } } },
	{ "MageCrystalChip", { 69.49, -0.03, 9.01, 8.39 }, layer = 2,
		{ 5.333, 3.733, { "move", 0, 2.667, -0.311, 1.865, "IN_OUT" }, { "move", 2.667, 2.667, 0.311, -1.865, "IN_OUT" } } },
	{ "MageGlowChip", { 70.42, -2.21, 9.32, 10.88 }, layer = 3, add = true, alpha = 0.045,
		{ 5.333, 3.733, { "move", 0, 2.667, -0.311, 1.865, "IN_OUT" }, { "move", 2.667, 2.667, 0.311, -1.865, "IN_OUT" } },
		{ 4, 3.4, { "fade", 0, 2, 0.045, 0.9, "IN_OUT" }, { "fade", 2, 2, 0.9, 0.045, "IN_OUT" } } },
	{ "MageSpark1", { 7.96, 16.44, 12.43, 12.43 }, layer = 4, alpha = 0,
		{ 5.333, 0,
			{ "move", 0, 3.6, -1.554, 13.674, "OUT" }, { "fade", 0, 0.36, 0, 1 }, { "fade", 0.36, 0.576, 1, 0.55 }, { "fade", 0.936, 0.504, 0.55, 1 }, { "fade", 1.44, 0.504, 1, 0.4 },
			{ "fade", 1.944, 0.504, 0.4, 0.85 }, { "fade", 2.448, 0.432, 0.85, 0.35 }, { "fade", 2.88, 0.288, 0.35, 0.5 }, { "fade", 3.168, 0.432, 0.5, 0 } } },
	{ "MageSpark2", { 11.07, 22.66, 12.43, 12.43 }, layer = 4, alpha = 0,
		{ 8, 0,
			{ "move", 2.4, 4, 1.243, 13.053, "OUT" }, { "fade", 2.4, 0.4, 0, 1 }, { "fade", 2.8, 0.64, 1, 0.55 }, { "fade", 3.44, 0.56, 0.55, 1 }, { "fade", 4, 0.56, 1, 0.4 },
			{ "fade", 4.56, 0.56, 0.4, 0.85 }, { "fade", 5.12, 0.48, 0.85, 0.35 }, { "fade", 5.6, 0.32, 0.35, 0.5 }, { "fade", 5.92, 0.48, 0.5, 0 } } },
	{ "MageSpark3", { 6.71, 28.25, 12.43, 12.43 }, layer = 4, alpha = 0,
		{ 5.333, 3.946,
			{ "move", 1.613, 3.7, -1.865, 14.296, "OUT" }, { "fade", 1.613, 0.37, 0, 1 }, { "fade", 1.983, 0.592, 1, 0.55 }, { "fade", 2.575, 0.518, 0.55, 1 }, { "fade", 3.093, 0.518, 1, 0.4 },
			{ "fade", 3.611, 0.518, 0.4, 0.85 }, { "fade", 4.129, 0.444, 0.85, 0.35 }, { "fade", 4.573, 0.296, 0.35, 0.5 }, { "fade", 4.869, 0.444, 0.5, 0 } } },
	{ "MageSpark4", { 9.82, 39.44, 12.43, 12.43 }, layer = 4, alpha = 0,
		{ 8, 6.58,
			{ "move", 4.18, 3.8, -1.243, 12.12, "OUT" }, { "fade", 4.18, 0.38, 0, 1 }, { "fade", 4.56, 0.608, 1, 0.55 }, { "fade", 5.168, 0.532, 0.55, 1 }, { "fade", 5.7, 0.532, 1, 0.4 },
			{ "fade", 6.232, 0.532, 0.4, 0.85 }, { "fade", 6.764, 0.456, 0.85, 0.35 }, { "fade", 7.22, 0.304, 0.35, 0.5 }, { "fade", 7.524, 0.456, 0.5, 0 } } },
	{ "MageSpark5", { 8.11, 66.48, 12.43, 12.43 }, layer = 4, alpha = 0,
		{ 8, 0,
			{ "move", 1, 3.9, -2.175, 13.363, "OUT" }, { "fade", 1, 0.39, 0, 1 }, { "fade", 1.39, 0.624, 1, 0.55 }, { "fade", 2.014, 0.546, 0.55, 1 }, { "fade", 2.56, 0.546, 1, 0.4 },
			{ "fade", 3.106, 0.546, 0.4, 0.85 }, { "fade", 3.652, 0.468, 0.85, 0.35 }, { "fade", 4.12, 0.312, 0.35, 0.5 }, { "fade", 4.432, 0.468, 0.5, 0 } } },
	{ "MageSpark6", { 79.44, 10.85, 12.43, 12.43 }, layer = 4, alpha = 0,
		{ 5.333, 0,
			{ "move", 1.7, 3.6, 1.865, 12.742, "OUT" }, { "fade", 1.7, 0.36, 0, 1 }, { "fade", 2.06, 0.576, 1, 0.55 }, { "fade", 2.636, 0.504, 0.55, 1 }, { "fade", 3.14, 0.504, 1, 0.4 },
			{ "fade", 3.644, 0.504, 0.4, 0.85 }, { "fade", 4.148, 0.432, 0.85, 0.35 }, { "fade", 4.58, 0.288, 0.35, 0.5 }, { "fade", 4.868, 0.432, 0.5, 0 } } },
	{ "MageSpark7", { 82.85, 9.6, 12.43, 12.43 }, layer = 4, alpha = 0,
		{ 8, 5.98,
			{ "move", 3.98, 4, 1.243, 13.985, "OUT" }, { "fade", 3.98, 0.4, 0, 1 }, { "fade", 4.38, 0.64, 1, 0.55 }, { "fade", 5.02, 0.56, 0.55, 1 }, { "fade", 5.58, 0.56, 1, 0.4 },
			{ "fade", 6.14, 0.56, 0.4, 0.85 }, { "fade", 6.7, 0.48, 0.85, 0.35 }, { "fade", 7.18, 0.32, 0.35, 0.5 }, { "fade", 7.5, 0.48, 0.5, 0 } } },
}
PIECES.warlock = {
	{ "WarlockEyeball", { 45.25, 72.07, 22.38, 18.65 }, layer = -5 },
	{ "WarlockIris", { 45.25, 72.07, 22.38, 18.65 }, layer = -4,
		{ 24, 0,
			{ "move", 5, 0.3, -1.049, 0, "IN_OUT" }, { "move", 6.9, 0.35, 1.049, 0, "IN_OUT" }, { "move", 18, 0.3, 0.991, 0.175, "IN_OUT" }, { "move", 19.5, 0.25, -0.291, -0.175, "IN_OUT" }, { "move", 20.6, 0.35, -0.699, 0, "IN_OUT" } } },
	{ "WarlockPupil", { 45.25, 72.07, 22.38, 18.65 }, layer = -3,
		{ 24, 0,
			{ "move", 5, 0.3, -1.398, 0, "IN_OUT" }, { "move", 6.9, 0.35, 1.398, 0, "IN_OUT" }, { "move", 18, 0.3, 1.321, 0.233, "IN_OUT" }, { "move", 19.5, 0.25, -0.388, -0.233, "IN_OUT" }, { "move", 20.6, 0.35, -0.932, 0, "IN_OUT" } } },
	{ "WarlockBlink", { 45.25, 72.07, 22.38, 18.65 }, layer = -2, alpha = 0,
		{ 24, 0, { "flip", 12.5, 1 }, { "fade", 12.5, 1, 1, 1 }, { "fade", 13.5, 0.01, 0, 0 } } },
	{ "WarlockGlowEyes", { 39.03, 8.36, 31.7, 18.96 }, alpha = 0.634,
		{ 6, 0,
			{ "fade", 0, 0.5, 0.634, 0.963, "IN_OUT" }, { "fade", 0.5, 0.5, 0.963, 0.358, "IN_OUT" }, { "fade", 1, 0.5, 0.358, 0.961, "IN_OUT" }, { "fade", 1.5, 0.5, 0.961, 0.484, "IN_OUT" }, { "fade", 2, 0.5, 0.484, 0.567, "IN_OUT" },
			{ "fade", 2.5, 0.5, 0.567, 0.871, "IN_OUT" }, { "fade", 3, 0.5, 0.871, 0.557, "IN_OUT" }, { "fade", 3.5, 0.5, 0.557, 0.662, "IN_OUT" }, { "fade", 4, 0.5, 0.662, 0.271, "IN_OUT" }, { "fade", 4.5, 0.5, 0.271, 0.815, "IN_OUT" },
			{ "fade", 5, 0.5, 0.815, 0.654, "IN_OUT" }, { "fade", 5.5, 0.5, 0.654, 0.634, "IN_OUT" } } },
	{ "WarlockGlowLeft", { 17.28, 32.29, 13.67, 30.15 }, alpha = 0.446,
		{ 6, 0,
			{ "fade", 0, 0.5, 0.446, 0.474, "IN_OUT" }, { "fade", 0.5, 0.5, 0.474, 0.861, "IN_OUT" }, { "fade", 1, 0.5, 0.861, 0.319, "IN_OUT" }, { "fade", 1.5, 0.5, 0.319, 0.7, "IN_OUT" }, { "fade", 2, 0.5, 0.7, 0.796, "IN_OUT" },
			{ "fade", 2.5, 0.5, 0.796, 0.391, "IN_OUT" }, { "fade", 3, 0.5, 0.391, 0.291, "IN_OUT" }, { "fade", 3.5, 0.5, 0.291, 0.456, "IN_OUT" }, { "fade", 4, 0.5, 0.456, 0.743, "IN_OUT" }, { "fade", 4.5, 0.5, 0.743, 0.672, "IN_OUT" },
			{ "fade", 5, 0.5, 0.672, 0.363, "IN_OUT" }, { "fade", 5.5, 0.5, 0.363, 0.446, "IN_OUT" } } },
	{ "WarlockGlowRight", { 72.6, 25.14, 17.71, 42.27 }, alpha = 0.314,
		{ 4, 0,
			{ "fade", 0, 0.5, 0.314, 0.428, "IN_OUT" }, { "fade", 0.5, 0.5, 0.428, 0.851, "IN_OUT" }, { "fade", 1, 0.5, 0.851, 0.687, "IN_OUT" }, { "fade", 1.5, 0.5, 0.687, 0.321, "IN_OUT" }, { "fade", 2, 0.5, 0.321, 0.575, "IN_OUT" },
			{ "fade", 2.5, 0.5, 0.575, 0.609, "IN_OUT" }, { "fade", 3, 0.5, 0.609, 0.37, "IN_OUT" }, { "fade", 3.5, 0.5, 0.37, 0.314, "IN_OUT" } } },
	{ "WarlockEyeFireLeft", { 37.48, 0.9, 16.16, 19.89 }, layer = 2,
		{ 4, 0, { "flip", 0, 4 } } },
	{ "WarlockEyeFireRight", { 56.13, 0.9, 16.16, 19.89 }, layer = 2,
		{ 4, 1.625, { "flip", 0, 4 } } },
	{ "WarlockCrackLight", { 72.21, 23.2, 11.03, 15.38 }, alpha = 0,
		{ 12, 0, { "fade", 3.14, 0.22, 0, 1, "OUT" }, { "fade", 3.36, 1.1, 1, 0, "IN_OUT" } } },
	{ "WarlockCrackLight", { 75.94, 29.57, 11.03, 15.38 }, alpha = 0,
		{ 12, 0, { "fade", 2.76, 0.22, 0, 1, "OUT" }, { "fade", 2.98, 1.1, 1, 0, "IN_OUT" } } },
	{ "WarlockCrackLight", { 76.95, 36.49, 13.98, 19.58 }, alpha = 0,
		{ 12, 0, { "fade", 2.38, 0.22, 0, 1, "OUT" }, { "fade", 2.6, 1.1, 1, 0, "IN_OUT" } } },
	{ "WarlockCrackLight", { 75.16, 53.19, 11.03, 15.38 }, alpha = 0,
		{ 12, 0, { "fade", 2, 0.22, 0, 1, "OUT" }, { "fade", 2.22, 1.1, 1, 0, "IN_OUT" } } },
	{ "WarlockCrackLight", { 20.62, 30.19, 11.03, 15.38 }, alpha = 0,
		{ 12, 0, { "fade", 2.76, 0.22, 0, 1, "OUT" }, { "fade", 2.98, 1.1, 1, 0, "IN_OUT" } } },
	{ "WarlockCrackLight", { 16.66, 36.8, 13.98, 19.58 }, alpha = 0,
		{ 12, 0, { "fade", 2.38, 0.22, 0, 1, "OUT" }, { "fade", 2.6, 1.1, 1, 0, "IN_OUT" } } },
	{ "WarlockCrackLight", { 19.53, 48.37, 11.03, 15.38 }, alpha = 0,
		{ 12, 0, { "fade", 2, 0.22, 0, 1, "OUT" }, { "fade", 2.22, 1.1, 1, 0, "IN_OUT" } } },
	{ "WarlockCrackLight", { 36.11, 5.89, 22, 17.99 }, alpha = 0,
		{ 12, 0, { "fade", 3.52, 0.3, 0, 0.45, "OUT" }, { "fade", 4.42, 1.5, 0.45, 0, "IN_OUT" } } },
	{ "WarlockCrackLight", { 51.65, 5.89, 22, 17.99 }, alpha = 0,
		{ 12, 0, { "fade", 3.52, 0.3, 0, 0.45, "OUT" }, { "fade", 4.42, 1.5, 0.45, 0, "IN_OUT" } } },
	{ "WarlockFlareLeft", { 37.48, 0.9, 16.16, 19.89 }, layer = 3, alpha = 0,
		{ 12, 0, { "fade", 3.52, 0.3, 0, 1, "OUT" }, { "fade", 4.52, 1.3, 1, 0, "IN_OUT" } },
		{ 3, 0, { "flip", 0, 3 } } },
	{ "WarlockFlareRight", { 56.13, 0.9, 16.16, 19.89 }, layer = 3, alpha = 0,
		{ 12, 0, { "fade", 3.52, 0.3, 0, 1, "OUT" }, { "fade", 4.52, 1.3, 1, 0, "IN_OUT" } },
		{ 3, 0, { "flip", 0, 3 } } },
	{ "WarlockCrackFireRight", { 75.75, 24.91, 3.96, 7.92 }, layer = 2, alpha = 0.8,
		{ 4, 0.4, { "flip", 0, 4 } } },
	{ "WarlockCrackFireRight", { 79.12, 30.11, 4.66, 9.32 }, layer = 2, alpha = 0.9,
		{ 4, 2.2, { "flip", 0, 4 } } },
	{ "WarlockCrackFireRight", { 80.91, 36.8, 6.06, 12.12 }, layer = 2, alpha = 1,
		{ 4, 2.8, { "flip", 0, 4 } } },
	{ "WarlockCrackFireRight", { 78.46, 54.12, 4.43, 8.86 }, layer = 2, alpha = 0.9,
		{ 4, 0.2, { "flip", 0, 4 } } },
	{ "WarlockCrackFireLeft", { 24.16, 31.9, 3.96, 7.92 }, layer = 2, alpha = 0.8,
		{ 4, 1.2, { "flip", 0, 4 } } },
	{ "WarlockCrackFireLeft", { 20.62, 37.11, 6.06, 12.12 }, layer = 2, alpha = 1,
		{ 4, 1.4, { "flip", 0, 4 } } },
	{ "WarlockCrackFireLeft", { 22.84, 49.3, 4.43, 8.86 }, layer = 2, alpha = 0.9,
		{ 4, 3.2, { "flip", 0, 4 } } },
}
PIECES.demonhunter = {
	{ "DemonHunterFireLeft", { 23.81, -35.46, 22.38, 44.75 },
		{ 2.667, 0, { "flip", 0, 2.667 } } },
	{ "DemonHunterFireRight", { 61.1, -33.91, 22.38, 44.75 },
		{ 2.667, 1.083, { "flip", 0, 2.667 } } },
	{ "DemonHunterEyes", { 41.52, 11.16, 24.86, 13.05 }, alpha = 0.1,
		{ 4, 0, { "fade", 0, 2, 0.1, 1, "IN_OUT" }, { "fade", 2, 2, 1, 0.1, "IN_OUT" } } },
	{ "DemonHunterGlintLow", { 0.5, 45.65, 38.54, 77.07 }, layer = 2, alpha = 0,
		{ 8, 0, { "flip", 0.5, 1.15 }, { "fade", 0.5, 1.15, 1, 1 }, { "fade", 1.65, 0.01, 0, 0 } } },
	{ "DemonHunterGlintLeft", { -10.07, -10.29, 21.13, 42.27 }, layer = 2, alpha = 0,
		{ 8, 0, { "flip", 1.55, 1.1 }, { "fade", 1.55, 1.1, 1, 1 }, { "fade", 2.65, 0.01, 0, 0 } } },
	{ "DemonHunterGlintRight", { 97.46, -9.66, 15.54, 31.08 }, layer = 2, alpha = 0,
		{ 8, 0, { "flip", 2.5, 0.95 }, { "fade", 2.5, 0.95, 1, 1 }, { "fade", 3.45, 0.01, 0, 0 } } },
}
PIECES.monk = { mask = { 7.65, -16.81, 93.85, 112.5 },
	{ "MonkFeathersLeftRest", { -6.03, -9.98, 53.45, 60.91 }, layer = -1, alpha = 1,
		{ 24, 0,
			{ "fade", 0.8, 4.6, 0, 0 }, { "fade", 5.4, 0.01, 1, 1 }, { "fade", 8.9, 3.4, 0, 0 }, { "fade", 12.3, 0.01, 1, 1 }, { "fade", 13.6, 5.2, 0, 0 },
			{ "fade", 18.8, 0.01, 1, 1 }, { "fade", 20.4, 3.2, 0, 0 }, { "fade", 23.6, 0.01, 1, 1 } } },
	{ "MonkFeathersLeft", { -6.03, -9.98, 53.45, 60.91 }, layer = -1, alpha = 0,
		{ 24, 0,
			{ "flip", 0.8, 4.6 }, { "fade", 0.8, 4.6, 1, 1 }, { "fade", 5.4, 0.01, 0, 0 }, { "flip", 8.9, 3.4 }, { "fade", 8.9, 3.4, 1, 1 },
			{ "fade", 12.3, 0.01, 0, 0 }, { "flip", 13.6, 5.2 }, { "fade", 13.6, 5.2, 1, 1 }, { "fade", 18.8, 0.01, 0, 0 }, { "flip", 20.4, 3.2 },
			{ "fade", 20.4, 3.2, 1, 1 }, { "fade", 23.6, 0.01, 0, 0 } } },
	{ "MonkFeathersRightRest", { 62.65, -9.98, 45.99, 41.33 }, layer = -1, alpha = 1,
		{ 24, 0,
			{ "fade", 1.5, 4, 0, 0 }, { "fade", 5.5, 0.01, 1, 1 }, { "fade", 7, 3.2, 0, 0 }, { "fade", 10.2, 0.01, 1, 1 }, { "fade", 14.4, 4.4, 0, 0 },
			{ "fade", 18.8, 0.01, 1, 1 }, { "fade", 19.2, 3.6, 0, 0 }, { "fade", 22.8, 0.01, 1, 1 } } },
	{ "MonkFeathersRight", { 62.65, -9.98, 45.99, 41.33 }, layer = -1, alpha = 0,
		{ 24, 0,
			{ "flip", 1.5, 4 }, { "fade", 1.5, 4, 1, 1 }, { "fade", 5.5, 0.01, 0, 0 }, { "flip", 7, 3.2 }, { "fade", 7, 3.2, 1, 1 },
			{ "fade", 10.2, 0.01, 0, 0 }, { "flip", 14.4, 4.4 }, { "fade", 14.4, 4.4, 1, 1 }, { "fade", 18.8, 0.01, 0, 0 }, { "flip", 19.2, 3.6 },
			{ "fade", 19.2, 3.6, 1, 1 }, { "fade", 22.8, 0.01, 0, 0 } } },
	{ "MonkTasselLeft", { 2.83, -17.12, 16.16, 91.99 },
		{ 24, 0,
			{ "turn", 0, 1.3, 0.7, 0, "IN_OUT" }, { "turn", 1.3, 1.1, -3.7, 0, "IN_OUT" }, { "turn", 2.4, 1.1, 5.7, 0, "IN_OUT" }, { "turn", 3.5, 1.1, -4, 0, "IN_OUT" }, { "turn", 4.6, 1.1, 2.7, 0, "IN_OUT" },
			{ "turn", 5.7, 1.2, -1.5, 0, "IN_OUT" }, { "turn", 6.9, 1.7, 0.7, 0, "IN_OUT" }, { "turn", 8.6, 1.2, -2.3, 0, "IN_OUT" }, { "turn", 9.8, 1.1, 3.5, 0, "IN_OUT" }, { "turn", 10.9, 1.1, -2.1, 0, "IN_OUT" },
			{ "turn", 12, 1.9, 1.2, 0, "IN_OUT" }, { "turn", 13.9, 1.2, 2.5, 0, "IN_OUT" }, { "turn", 15.1, 1.1, -5.4, 0, "IN_OUT" }, { "turn", 16.2, 1.1, 3.9, 0, "IN_OUT" }, { "turn", 17.3, 1.1, -2.3, 0, "IN_OUT" },
			{ "turn", 18.4, 2.2, 1.1, 0, "IN_OUT" }, { "turn", 20.6, 1.1, -1.9, 0, "IN_OUT" }, { "turn", 21.7, 1.1, 2.5, 0, "IN_OUT" }, { "turn", 22.8, 1.2, -1.3, 0, "IN_OUT" } } },
	{ "MonkTasselLow", { 43.39, 55.6, 22.38, 58.43 },
		{ 24, 0,
			{ "turn", 0, 1, -0.7, 0, "IN_OUT" }, { "turn", 1, 1.1, 3.5, 0, "IN_OUT" }, { "turn", 2.1, 0.9, -5.5, 0, "IN_OUT" }, { "turn", 3, 0.9, 3.8, 0, "IN_OUT" }, { "turn", 3.9, 0.9, -2.3, 0, "IN_OUT" },
			{ "turn", 4.8, 1.4, 1.1, 0, "IN_OUT" }, { "turn", 6.2, 1.2, -0.5, 0, "IN_OUT" }, { "turn", 7.4, 0.9, -2.6, 0, "IN_OUT" }, { "turn", 8.3, 0.9, 4.7, 0, "IN_OUT" }, { "turn", 9.2, 0.9, -3, 0, "IN_OUT" },
			{ "turn", 10.1, 0.9, 1.6, 0, "IN_OUT" }, { "turn", 11, 2.3, -0.7, 0, "IN_OUT" }, { "turn", 13.3, 1.3, -1.8, 0, "IN_OUT" }, { "turn", 14.6, 0.9, 4.9, 0, "IN_OUT" }, { "turn", 15.5, 0.9, -4.7, 0, "IN_OUT" },
			{ "turn", 16.4, 0.9, 2.8, 0, "IN_OUT" }, { "turn", 17.3, 1.8, -1.4, 0, "IN_OUT" }, { "turn", 19.1, 1.1, 2.2, 0, "IN_OUT" }, { "turn", 20.2, 0.9, -3.1, 0, "IN_OUT" }, { "turn", 21.1, 0.9, 2.1, 0, "IN_OUT" },
			{ "turn", 22, 2, -0.4, 0, "IN_OUT" } } },
	{ "MonkMistC", { 9.51, 4.48, 90.12, 90.12 }, layer = 2, alpha = 0.8, mask = "MonkMistMask",
		{ 24, 0, { "turn", 0, 24, -360, 0 } },
		{ 12, 6, { "fade", 0, 6, 0.8, 1, "IN_OUT" }, { "fade", 6, 6, 1, 0.8, "IN_OUT" } } },
	{ "MonkMistB", { 25.05, -17.28, 59.05, 59.05 }, layer = 3, alpha = 0.5, mask = "MonkMistMask",
		{ 24, 0, { "turn", 0, 24, -360, 0 } },
		{ 8, 4.8, { "fade", 0, 4, 0.5, 0.85, "IN_OUT" }, { "fade", 4, 4, 0.85, 0.5, "IN_OUT" } } },
	{ "MonkMistA", { 25.05, -17.28, 59.05, 59.05 }, layer = 4, alpha = 0.8, mask = "MonkMistMask",
		{ 12, 0, { "turn", 0, 12, -360, 0 } },
		{ 12, 0, { "fade", 0, 6, 0.8, 1, "IN_OUT" }, { "fade", 6, 6, 1, 0.8, "IN_OUT" } } },
}
PIECES.paladin = {
	{ "PaladinHalo1", { 23.19, -32.04, 62.16, 40.71 }, layer = -9, alpha = 0.153,
		{ 12, 6, { "fade", 0, 6, 0.153, 0.697, "IN_OUT" }, { "fade", 6, 6, 0.697, 0.153, "IN_OUT" } } },
	{ "PaladinHalo2", { 22.56, -30.49, 63.4, 39.78 }, layer = -9, alpha = 0.153,
		{ 12, 0, { "fade", 0, 6, 0.153, 0.697, "IN_OUT" }, { "fade", 6, 6, 0.697, 0.153, "IN_OUT" } } },
	{ "PaladinEyes", { 32.82, -14.02, 42.27, 22.38 }, alpha = 0.9 },
	{ "PaladinGlintLeft", { 8.58, -20.23, 17.09, 34.19 }, layer = 2, add = true, alpha = 0,
		{ 12, 0, { "flip", 2.2, 1.5 }, { "fade", 2.2, 1.5, 1, 1 }, { "fade", 3.7, 0.01, 0, 0 } } },
	{ "PaladinGlintRight", { 82.23, -20.23, 17.09, 34.19 }, layer = 2, add = true, alpha = 0,
		{ 12, 0, { "flip", 3, 1.5 }, { "fade", 3, 1.5, 1, 1 }, { "fade", 4.5, 0.01, 0, 0 } } },
	{ "PaladinShimmer", { -1.37, -14.95, 109.39, 109.39 }, layer = 3, add = true, alpha = 0,
		{ 12, 0, { "flip", 6.6, 1.9 }, { "fade", 6.6, 1.9, 1, 1 }, { "fade", 8.5, 0.01, 0, 0 } } },
}
-- to here.)
-- A class's look. art, health, power: x, y down from the game's frame's top left, wide, high (its make_*_art.py prints them).
-- pictures: the art at each size, the first whose { from this many pixels wide on screen, file } fits. tile: the page's small one.
-- aim: the same boxes on your target and focus, the plain frame (name: its middle and room, and its height where that differs; the end of this file;
-- auras: its solid lower and upper edges, the buffs sit flush against them: Style/UnitAuraLift.lua).
-- name: x, y of its panel's clear middle, and how wide it may be. faceAt: its ring's middle, where it isn't the game's (54, 49).
-- (The tallest: its sword stands 32 points over the game's frame's top.)
local WARRIOR = {
	aim = { art = { -5.93, 10.69, 226.09, 80.03 }, health = { 21.73, 33.53, 122.75, 19.89 }, power = { 21.73, 54.98, 122.75, 10.1 }, auras = { 69.1, 17.9 }, name = { 90.8, 112 }, panel = { 20.8, 21, 134.09, 10.8 } },
	key = "warrior", art = { -6.34, -33.13, 237.43, 141.09 }, holes = "WarriorHoles", sd = "WarriorFrameSD",
	pictures = { { 256, "WarriorFrameSmall", "Small" }, { 0, "WarriorFrameTiny", "Tiny" } },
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
	aim = { art = { 1.84, 4.76, 219.46, 87.55 }, health = { 22.58, 34.33, 123.46, 19.20 }, power = { 22.58, 55.64, 123.84, 9.60 }, auras = { 68.7, 15.7 }, name = { 86.1, 122.9, 25.7 }, panel = { 21.4, 19, 127.2, 12.9 }, faceAt = { 178.4, 48.9 }, face = 28.44, level = { 203.2, 73.9 } },
	key = "warlock", art = { -5.87, -0.5, 235.26, 109.86 }, holes = "WarlockHoles", sd = "WarlockFrameSD",
	pictures = { { 256, "WarlockFrameSmall", "Small" }, { 0, "WarlockFrameTiny", "Tiny" } }, -- (as the Shaman's: never stretched)
	face = 28.67, health = { 89.23, 33.53, 121.2, 20.04 }, power = { 93.42, 54.67, 117.01, 11.19 },
	name = { 158.8, 23.3, 86.9 }, level = { 28.9, 73.7 }, tile = { scale = 0.87, x = -11.2, y = -7.3 },
}
-- (Its leaf stands 24 points over the game's frame's top; its name starts right of the vine.)
local DRUID = {
	aim = { art = { 8.94, 8.22, 210.43, 81.60 }, health = { 24.69, 35.29, 118.85, 18.24 }, power = { 24.69, 55.64, 119.62, 9.79 }, auras = { 71.3, 17.8 }, name = { 85.6, 109, 26.9 }, panel = { 23.6, 21.1, 117.4, 11.7 }, faceAt = { 178.0, 49.0 }, face = 27.68, level = { 203.2, 73.9 } },
	key = "druid", art = { -5.87, -17.12, 232.77, 129.75 }, holes = "DruidHoles", sd = "DruidFrameSD",
	pictures = { { 256, "DruidFrameSmall", "Small" }, { 0, "DruidFrameTiny", "Tiny" } }, -- (as the Shaman's: never stretched)
	face = 28.67, health = { 89.69, 33.69, 120.43, 19.58 }, power = { 89.69, 55.13, 120.43, 9.79 },
	name = { 149.0, 25.7, 86.0 }, level = { 28.9, 73.6 }, tile = { scale = 0.75, x = 6.2, y = -25.8 },
}
-- (Its swords stand 15 points over the game's frame's top; its name starts right of the mane.)
local PALADIN = {
	aim = { art = { 4.14, 8.99, 214.85, 83.90 }, health = { 21.62, 34.52, 123.07, 18.82 }, power = { 21.62, 56.03, 122.88, 8.83 }, auras = { 69.6, 15.2 }, name = { 90.5, 113, 25.3 }, panel = { 20.7, 18.9, 137.11, 12.6 }, faceAt = { 178.5, 49.6 }, face = 28.35, level = { 203.2, 73.9 } },
	key = "paladin", art = { -2.92, -16.5, 232.77, 138.76 }, holes = "PaladinHoles", sd = "PaladinFrameSD",
	pictures = { { 256, "PaladinFrameSmall", "Small" }, { 0, "PaladinFrameTiny", "Tiny" } }, -- (as the Shaman's: never stretched)
	face = 28.67, health = { 86.43, 33.38, 124, 20.2 }, power = { 86.12, 54.98, 124.31, 10.26 },
	name = { 155.5, 24.2, 93.6 }, level = { 29, 73.6 }, tile = { scale = 0.76, x = 1.7, y = -17.7 },
}
-- (Its name has a panel of its own, a crystal at each end.)
local MAGE = {
	aim = { art = { -2.67, 10.38, 221.27, 82.2 }, health = { 21.73, 33.53, 122.75, 19.89 }, power = { 21.73, 54.98, 122.75, 10.1 }, auras = { 70.7, 17.8 }, name = { 86.0, 125.5 }, panel = { 20.7, 21.4, 129.1, 8.6 } },
	key = "mage", art = { -2.45, -9.2, 233.55, 111.26 }, holes = "MageHoles", sd = "MageFrameSD",
	pictures = { { 256, "MageFrameSmall", "Small" }, { 0, "MageFrameTiny", "Tiny" } },
	face = 28.67, health = { 86.27, 33.38, 124.15, 20.36 }, power = { 85.96, 54.82, 124.47, 10.41 },
	name = { 153.2, 25.7, 108.4 }, level = { 28.9, 73.6 }, tile = { scale = 0.87, x = -13.8, y = -15.3 },
}
-- (Its antlers stand 27 points over the game's frame's top; its name is on leather laced to the iron.)
local HUNTER = {
	aim = { art = { 10.86, 13.21, 208.70, 77.38 }, health = { 22.58, 34.14, 123.07, 19.39 }, power = { 22.58, 55.84, 123.26, 9.41 }, auras = { 69.7, 16.5 }, name = { 92.5, 109, 26 }, panel = { 21.7, 20.7, 131.74, 11 }, faceAt = { 178.3, 49.5 }, face = 28.16, level = { 203.2, 73.9 } },
	key = "hunter", art = { -6.18, -28.62, 236.81, 139.69 }, holes = "HunterHoles", sd = "HunterFrameSD",
	pictures = { { 256, "HunterFrameSmall", "Small" }, { 0, "HunterFrameTiny", "Tiny" } }, -- (as the Shaman's: never stretched)
	-- (The arrow swings from its ring, the red eyes glow. All its fur stays still, the user's wish, 2026-12-29: Media/make_hunter_wind.py.)
	moves = {
		flames = {
			{ "HunterArrow", { 45.25, 60.88, 16.47, 60.91 }, 8, swing = { { 1.4, 7.5 }, { 1.4, -8.5 }, { 1.3, 6.7 }, { 1.4, -6.2 }, { 1.3, 4.2 }, { 1.2, -3.7 } } },
			{ "HunterEyes", { 34.06, 6.81, 39.78, 19.89 }, 4, glow = 0.12 },
		},
		bits = {},
	},
	face = 28.67, health = { 89.85, 33.53, 120.58, 19.58 }, power = { 89.85, 55.29, 120.43, 9.32 },
	name = { 152.8, 25.4, 94.0 }, level = { 29, 73.5 }, tile = { scale = 0.71, x = 11, y = -29.6 },
}
-- (Its name strip ends at the corner's bracket; a hammer's head was there, off since 2026-12-29, the user.)
local SHAMAN = {
	aim = { art = { -7.38, 14.36, 224.64, 74.11 }, health = { 21.81, 34.91, 125.38, 18.24 }, power = { 21.81, 56.41, 125.19, 8.45 }, auras = { 68.2, 18.1 }, name = { 88.0, 119.0, 25.7 }, panel = { 21, 20.8, 127.3, 9.4 }, faceAt = { 178.1, 49.7 }, face = 27.77, level = { 203.2, 73.9 } },
	key = "shaman", art = { -3.7, -27.07, 229.82, 138.29 }, holes = "ShamanHoles", sd = "ShamanFrameSD",
	-- (The smaller file only while the frame is no wider than it: stretched, it was softer than the bar's ends, the user, 2026-12-29.)
	pictures = { { 256, "ShamanFrameSmall", "Small" }, { 0, "ShamanFrameTiny", "Tiny" } },
	face = 28.67, health = { 89.69, 33.53, 120.74, 19.89 }, power = { 89.69, 55.13, 120.74, 9.94 },
	name = { 157.4, 25.8, 95.2 }, level = { 28.9, 73.7 }, tile = { scale = 0.77, x = 1.1, y = -27.6 },
}
-- (Its name is on a blade's sheath, from the poison to the steel tip.)
local ROGUE = {
	aim = { art = { -0.18, 6.81, 219.25, 82.82 }, health = { 21.73, 33.53, 123.53, 19.89 }, power = { 21.73, 54.98, 123.69, 10.1 }, auras = { 70.2, 16.2 }, name = { 87.2, 127.9 }, panel = { 20.7, 19, 137.31, 11.9 } },
	key = "rogue", art = { -4.94, -17.43, 226.71, 125.24 }, holes = "RogueHoles", sd = "RogueFrameSD",
	pictures = { { 256, "RogueFrameSmall", "Small" }, { 0, "RogueFrameTiny", "Tiny" } },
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
	aim = { art = { 14.51, 5.92, 211.78, 81.60 }, health = { 22.38, 33.95, 124.61, 19.58 }, power = { 22.38, 55.45, 124.61, 9.79 }, auras = { 70.0, 18.0 }, name = { 88, 116, 27.4 }, panel = { 21.4, 22.2, 135, 10.5 }, faceAt = { 178.5, 49.5 }, face = 28.54, level = { 203.2, 73.9 } },
	key = "priest", art = { -5.56, -23.03, 226.24, 141.4 }, holes = "PriestHoles", sd = "PriestFrameSD",
	pictures = { { 256, "PriestFrameSmall", "Small" }, { 0, "PriestFrameTiny", "Tiny" } }, -- (as the Shaman's: never stretched)
	face = 28.67, health = { 89.54, 33.53, 121.67, 20.04 }, power = { 89.54, 54.98, 121.05, 10.1 },
	name = { 144.2, 25.7, 91.3 }, level = { 28.9, 73.6 }, tile = { scale = 0.75, x = 4.6, y = -23.5 },
}
-- (Its health bar's end is under the gold claw.)
local EVOKER = {
	aim = { art = { 2.99, 9.76, 216.58, 80.26 }, health = { 22.58, 34.33, 121.15, 19.01 }, power = { 22.58, 55.84, 121.34, 9.02 }, auras = { 69.3, 19.5 }, name = { 86.1, 122.9, 27.2 }, panel = { 21.4, 23.6, 128, 8.1 }, faceAt = { 178.3, 49.5 }, face = 27.58, level = { 203.2, 73.9 } },
	key = "evoker", art = { -5.1, -21.78, 229.82, 128.66 }, holes = "EvokerHoles", sd = "EvokerFrameSD",
	pictures = { { 256, "EvokerFrameSmall", "Small" }, { 0, "EvokerFrameTiny", "Tiny" } }, -- (as the Shaman's: never stretched)
	face = 28.67, health = { 86.89, 33.84, 126.8, 19.42 }, power = { 86.89, 55.29, 126.8, 9.63 },
	name = { 146.2, 27.3, 110.5 }, level = { 29, 73.6 }, tile = { scale = 0.82, x = -3.1, y = -22.3 },
}
-- (Its holes are a little smaller.)
local MONK = {
	aim = { art = { -4.22, 8.98, 223.13, 80.49 }, health = { 21.73, 33.53, 121.67, 19.27 }, power = { 21.73, 55.75, 121.36, 10.1 }, auras = { 69.0, 17.8 }, name = { 86.0, 125.5 }, panel = { 20.8, 21.7, 132.75, 9 } },
	key = "monk", art = { -6.34, -15.72, 233.55, 110.48 }, holes = "MonkHoles", sd = "MonkFrameSD",
	pictures = { { 256, "MonkFrameSmall", "Small" }, { 0, "MonkFrameTiny", "Tiny" } }, -- (as the Shaman's: never stretched)
	face = 27, health = { 95.6, 33.53, 112.35, 19.42 }, power = { 95.6, 55.75, 112.35, 10.26 },
	name = { 150.2, 26.0, 97.7 }, level = { 29.3, 73.5 }, tile = { scale = 0.83, x = -5, y = -16.3 },
}
-- (Its ring is smaller and 4 points further right, and its bars are shorter.)
local DEATHKNIGHT = {
	aim = { art = { 8.37, 13.02, 210.82, 78.34 }, health = { 22.38, 36.25, 120.77, 16.51 }, power = { 22.38, 56.22, 121.54, 8.64 }, auras = { 69.3, 17.9 }, name = { 83.2, 119.0, 27.8 }, panel = { 21.3, 21.4, 131.13, 12.5 }, faceAt = { 173.7, 49.7 }, face = 24.70, level = { 203.2, 73.9 } },
	key = "deathknight", art = { -2.61, -9.66, 229.97, 104.27 }, holes = "DeathKnightHoles", sd = "DeathKnightFrameSD",
	pictures = { { 256, "DeathKnightFrameSmall", "Small" }, { 0, "DeathKnightFrameTiny", "Tiny" } }, -- (as the Shaman's: never stretched)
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
-- (Its horns stand 27 points over the game's frame's top; its name runs to the copper corner: no blade there, the user, 2026-12-29.)
local DEMONHUNTER = {
	aim = { art = { 10.48, 6.11, 207.74, 82.94 }, health = { 23.73, 34.14, 121.72, 19.39 }, power = { 23.73, 55.45, 121.92, 9.79 }, auras = { 69.0, 19.1 }, name = { 91.5, 111, 27.2 }, panel = { 22.8, 22.1, 128.94, 10.5 }, faceAt = { 178.0, 49.3 }, face = 28.25, level = { 203.2, 73.9 } },
	key = "demonhunter", art = { -7.58, -28.47, 229.82, 152.44 }, holes = "DemonHunterHoles", sd = "DemonHunterFrameSD",
	pictures = { { 256, "DemonHunterFrameSmall", "Small" }, { 0, "DemonHunterFrameTiny", "Tiny" } }, -- (as the Shaman's: never stretched)
	face = 28.67, health = { 86.12, 33.53, 124.31, 20.04 }, power = { 85.65, 54.98, 124.78, 10.1 },
	name = { 145.9, 26.6, 117.5 }, level = { 29, 73.6 }, tile = { scale = 0.69, x = 16.5, y = -29.9 },
}

local Units = ns.ClassUnits

local function Place(region, box)
	region:SetSize(box[3], box[4])
	region:SetPoint("TOPLEFT", box[1], -box[2])
end

-- The picture nearer its size on screen: the game draws a big one small by skipping pixels, and thin lines break up.
-- (SD, the Class set's Theme Look: one coarse picture at any size, for a look that has one: Media/make_class_sd.py.)
local coarse, drawn = false, {} -- (drawn: every frame made)
-- (A class's target frame: its name panel in a creature's side color, Paneled below. Media/make_side_panels.py.)
local function PanelArt(f)
	if f.panel then f.panel:SetTexture(ns.TEXTURES .. f.look.panelFile .. (f.picture == f.look.sd and "SD" or "")) end
end
local function Fit(f)
	local look = f.look
	if coarse and look.sd then
		if f.picture == look.sd then return end
		f.picture = look.sd
		f.art:SetTexture(ns.TEXTURES .. look.sd)
		PanelArt(f)
		for _, flame in ipairs(f.flames or {}) do flame:SetTexture(ns.TEXTURES .. flame.file .. "SD") end
		return
	end
	local wide = Units.Dots(f) * look.art[3]
	for _, picture in ipairs(look.pictures) do
		if wide > picture[1] then
			if f.picture == picture[2] then return end
			f.picture = picture[2]
			f.art:SetTexture(ns.TEXTURES .. picture[2])
			PanelArt(f)
			for _, flame in ipairs(f.flames or {}) do flame:SetTexture(ns.TEXTURES .. flame.file .. picture[3]) end
			return
		end
	end
end

function ns.ClassSD() return coarse end
function ns.SetClassSD(on)
	if on == coarse then return end
	coarse = on
	for _, f in ipairs(drawn) do Fit(f) end
end

-- A long name a little smaller, before it's cut with dots. (Only when your frame is brought up to date, never on a health
-- or power event; a name that fits at 10 costs one width read.)
local function FitName(f)
	for _, size in ipairs(f.look.sizes or NAME_SIZES) do
		if f.nameSize ~= size then
			f.nameSize = size
			ns.SetTextFont(f.name, FONT, size, "") -- (never SetFont: a Russian, Korean or Chinese name would be boxes)
		end
		local wide = f.name:GetUnboundedStringWidth()
		if not wide or issecretvalue and issecretvalue(wide) or wide <= f.look.name[3] then return end
	end
end

-- (The art hidden, the Unit Frames page's row: nothing to cut to, so the face is a plain round and the bars whole. Bitten at the art's
-- horns before, q10f6.)
local function Whole(f, mask, whole)
	if whole then mask:SetTexture(mask.face and "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask" or "Interface\\Buttons\\WHITE8X8", CLAMP, CLAMP)
	else mask:SetTexture(ns.TEXTURES .. f.look.holes, CLAMP, CLAMP) end
	mask:SetAllPoints(whole and mask.face or f.art)
end
local function Cut(f, on, ...)
	local mask = on:CreateMaskTexture()
	mask.face = f.face and select(1, ...) == f.face and f.face or nil
	f.cuts = f.cuts or {}
	f.cuts[#f.cuts + 1] = mask
	Whole(f, mask, false)
	for i = 1, select("#", ...) do select(i, ...):AddMaskTexture(mask) end
end

local function Bar(f, box, color, file)
	local bar = CreateFrame("StatusBar", nil, f)
	bar:SetFrameLevel(f:GetFrameLevel()) -- (the art's layer is over it)
	bar:EnableMouse(false)
	Place(bar, box)
	bar:SetStatusBarTexture(ns.TEXTURES .. file) -- (darker at its left end; the dark edge round it is on the art)
	bar:SetStatusBarColor(color[1], color[2], color[3])
	bar.tone, bar.mana, bar.color = TONE, MANA, color
	local fill = bar:GetStatusBarTexture()
	fill:SetDrawLayer("ARTWORK", 0)
	-- (The dark only where it's empty, and the bright line at the fill's end: both hang on the fill.)
	bar.ground = bar:CreateTexture(nil, "ARTWORK", nil, 0)
	bar.ground:SetPoint("TOPLEFT", fill, "TOPRIGHT")
	bar.ground:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
	bar.ground:SetColorTexture(0, 0, 0, 0.5) -- (as the game's: the world shows through where it's empty, the user, 2026-12-29; measured, half its light)
	bar.tip = bar:CreateTexture(nil, "ARTWORK", nil, 1)
	bar.tip:SetWidth(1.2)
	bar.tip:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
	bar.tip:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
	bar.tip:SetColorTexture(1, 1, 0.9, 0.3) -- (a full bar's is under the art's dark edge)
	Cut(f, bar, fill, bar.ground, bar.tip)
	return bar
end

-- The heals on their way (the user, 2026-12-29: the game's own preview went see-through with its frame): a paler piece from the health's end on,
-- as wide as they're worth, cut to the bar's own box (the class's holes have the face's too: past full health it showed there, q4bb4). The heal is secret in a fight: it goes straight into the bar. Shown for all healers in one color.
local function Coming(f, health)
	local bar, fill = CreateFrame("StatusBar", nil, health), health:GetStatusBarTexture()
	bar:SetFrameLevel(health:GetFrameLevel())
	bar:EnableMouse(false)
	bar:SetPoint("TOPLEFT", fill, "TOPRIGHT")
	bar:SetPoint("BOTTOMLEFT", fill, "BOTTOMRIGHT")
	bar:SetWidth(f.look.health[3])
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	bar:SetStatusBarColor(0.55, 0.95, 0.6, 0.65)
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(0)
	local own = bar:GetStatusBarTexture()
	own:SetDrawLayer("ARTWORK", 2)
	Cut(f, bar, own)
	local box = bar:CreateMaskTexture()
	box:SetTexture(ns.TEXTURES .. "ClassSolid", CLAMP, CLAMP)
	box:SetAllPoints(health)
	own:AddMaskTexture(box)
	return bar
end

-- A shield (the game's own went see-through with its frame): a pale piece over the health bar, from its right end back, so it shows on full
-- health too: how much is over can't be worked out, a shield's size being secret (rule forever.absorbs.secret-out-of-combat).
local function Shield(f, health)
	local bar = CreateFrame("StatusBar", nil, health)
	bar:SetFrameLevel(health:GetFrameLevel())
	bar:EnableMouse(false)
	bar:SetAllPoints(health)
	bar:SetReverseFill(true)
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	bar:SetStatusBarColor(0.72, 0.9, 1, 0.5)
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(0)
	local own = bar:GetStatusBarTexture()
	own:SetDrawLayer("ARTWORK", 3)
	Cut(f, bar, own)
	return bar
end

-- (Numbers in the game's own font: Marcellus' 1 reads as an I, and its 3, 5 and 7 hang below the line. qd4fc.)
local function Text(f, font, size, point, x, y, color)
	local text = f:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall", 7)
	if size then ns.SetTextFont(text, FONT, size, "") end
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
-- A piece's steps: each kind's animation, and what its two numbers are. All of a group's steps wait their own time in one order (a finished one
-- stays where it ended), so a round is as long as its last step: a plain wait fills it up.
local STEPS = {
	fade = { "Alpha", function(step, from, to)
		step:SetFromAlpha(from)
		step:SetToAlpha(to)
	end },
	move = { "Translation", function(step, right, up) step:SetOffset(right, up) end },
	turn = { "Rotation", function(step, degrees)
		step:SetDegrees(degrees)
		step:SetOrigin("CENTER", 0, 0)
	end },
	grow = { "Scale", function(step, x, y)
		step:SetScaleFrom(1, 1)
		step:SetScaleTo(x, y)
		step:SetOrigin("CENTER", 0, 0)
	end },
	flip = { "FlipBook", function(step)
		step:SetFlipBookRows(4)
		step:SetFlipBookColumns(8)
		step:SetFlipBookFrames(32)
		step:SetFlipBookFrameWidth(0)
		step:SetFlipBookFrameHeight(0)
	end },
}
local function Pieces(f, pieces)
	local mask
	if pieces.mask then -- (it stands still while what it cuts turns, as in the game's own action button glow)
		mask = f:CreateMaskTexture()
		Place(mask, pieces.mask)
	end
	for _, one in ipairs(pieces) do
		local layer = one.layer or 1
		local texture = f:CreateTexture(nil, layer == -9 and "BACKGROUND" or "OVERLAY", nil, layer == -9 and 1 or layer)
		texture:SetTexelSnappingBias(0)
		texture:SetSnapToPixelGrid(false)
		Place(texture, one[2])
		if one.add then texture:SetBlendMode("ADD") end
		if one.alpha then texture:SetAlpha(one.alpha) end
		if one.mask then
			mask:SetTexture(ns.TEXTURES .. one.mask, CLAMP, CLAMP)
			texture:AddMaskTexture(mask)
		end
		texture.file = one[1]
		f.flames[#f.flames + 1] = texture
		for i = 3, #one do
			local round, group, last = one[i], texture:CreateAnimationGroup(), 0
			group:SetLooping("REPEAT")
			for j = 3, #round do
				local step = round[j]
				local kind = STEPS[step[1]]
				if step[1] == "flip" then texture.sheet = true end
				local move = group:CreateAnimation(kind[1])
				move:SetStartDelay(step[2])
				move:SetDuration(step[3])
				kind[2](move, step[4], step[5])
				if step[6] then move:SetSmoothing(step[6]) end
				last = math.max(last, step[2] + step[3])
			end
			if last < round[1] then group:CreateAnimation("Animation"):SetDuration(round[1]) end
			f.burning[#f.burning + 1] = { group, round[2] }
		end
	end
end
local function Burn(f, moves)
	f.flames, f.bits, f.burning = {}, {}, {}
	if moves.pieces then Pieces(f, moves.pieces) end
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
			flame.sheet = true
		end
		if one[5] then Bit(f, one[5], Piece(f), group) end
		f.flames[i], f.burning[#f.burning + 1] = flame, { group, one[4] or 0 }
	end
	for _, one in ipairs(moves.bits) do
		local bit, group = Moving(f)
		Bit(f, one, bit, group)
		f.burning[#f.burning + 1] = { group, one[9] }
	end
	local still = false
	local function Play()
		if still then return end
		for _, one in ipairs(f.burning) do one[1]:Play(false, one[2]) end
	end
	local function Rest() for _, one in ipairs(f.burning) do one[1]:Stop() end end
	f.Burn = Play
	-- (Animation off: each piece as it stands before it moves, the first of a sheet's 32 pictures.)
	function f.Still(on)
		on = on and true or false
		if on == still then return end
		still = on
		Rest()
		for _, flame in ipairs(f.flames) do
			if flame.sheet then flame:SetTexCoord(0, on and 1 / 8 or 1, 0, on and 1 / 4 or 1) end
		end
		if f:IsVisible() then Play() end
	end
	f:SetScript("OnShow", Play)
	f:SetScript("OnHide", Rest)
	if f:IsVisible() then Play() end
end

-- (kind: a small frame's, KINDS below: quiet, no numbers; bare, no name; its scale.)
local drawing -- (the one being drawn)
local function Draw(look, on, kind)
	local f = CreateFrame("Frame", nil, on)
	drawing = f
	f.look = look
	f.spec = { yours = true } -- (no bands, no sides: Honor's calls ask)
	if kind and kind.scale then f:SetScale(kind.scale) end
	f:SetAllPoints(on)
	f:SetFrameLevel(on:GetFrameLevel() + (kind and 0 or 1)) -- (a party member's icons stay over it)
	f:EnableMouse(false)
	f.art = f:CreateTexture(nil, "OVERLAY", nil, 0)
	f.art:SetTexelSnappingBias(0)
	f.art:SetSnapToPixelGrid(false)
	Place(f.art, look.art)
	if look.moves then Burn(f, look.moves) end
	drawn[#drawn + 1] = f
	Fit(f)
	f.face = f:CreateTexture(nil, "BACKGROUND", nil, 2)
	f.face:SetSize(2 * look.face + 1, 2 * look.face + 1)
	local at = look.faceAt
	f.face:SetPoint("CENTER", f, "TOPLEFT", at and at[1] or 54, at and -at[2] or -49)
	Cut(f, f, f.face)
	f.health = Bar(f, look.health, HEALTH, "ClassHealthFill")
	f.power = Bar(f, look.power, MANA, "ClassPowerFill")
	if not (kind and kind.quiet) then f.coming = Coming(f, f.health) end -- (the game's own quiet ones have none either)
	if not (kind and kind.quiet) and UnitGetTotalAbsorbs then f.shield = Shield(f, f.health) end
	local health, power, white = look.health, look.power, { 1, 1, 1 }
	local middle = health[1] + health[3] / 2 + 1.5
	f.name = Text(f, nil, NAME_SIZES[1], "CENTER", look.name[1], look.name[2], GOLD)
	f.nameSize = NAME_SIZES[1]
	f.name:SetShown(not (kind and kind.bare))
	f.name:SetWidth(look.name[3])
	f.name:SetJustifyH("CENTER")
	f.name:SetWordWrap(false)
	if not (kind and kind.quiet) then
		f.healthText = Text(f, "TextStatusBarText", nil, "CENTER", middle, health[2] + health[4] / 2, white)
		f.powerText = Text(f, "TextStatusBarText", nil, "CENTER", middle, power[2] + power[4] / 2, white)
		-- (Middle, left, right: where the game writes each, Units.Copy. Both bars' in line, clear of the ring.)
		local left, right = math.max(health[1], power[1]) + 4, math.min(health[1] + health[3], power[1] + power[3]) - 4
		f.healthTexts, f.powerTexts = { f.healthText }, { f.powerText }
		for texts, box in pairs({ [f.healthTexts] = health, [f.powerTexts] = power }) do
			texts[2] = Text(f, "TextStatusBarText", nil, "LEFT", left, box[2] + box[4] / 2, white)
			texts[3] = Text(f, "TextStatusBarText", nil, "RIGHT", right, box[2] + box[4] / 2, white)
		end
	end
	if kind then -- (no level on the small ones; their numbers a little smaller, for the lower bars)
		if f.healthText then
			local file, _, flags = f.healthText:GetFont()
			for i = 1, 3 do
				f.healthTexts[i]:SetFont(file, 9, flags)
				f.powerTexts[i]:SetFont(file, 8, flags)
			end
		end
		if look.creature then
			f.strip = f:CreateTexture(nil, "ARTWORK", nil, -1)
			f.strip:SetTexture(ns.TEXTURES .. "CreatureLittleStrip")
			f.strip:SetAllPoints(f.art)
		end
		return f
	end
	f.level = Text(f, "GameFontNormalSmall", nil, "CENTER", look.level[1], look.level[2], GOLD)
	if look.strip then -- (a creature's: its side's color behind its name, the game's own skull in its level's place)
		f.strip = f:CreateTexture(nil, "ARTWORK", nil, -1)
		f.strip:SetTexture(ns.TEXTURES .. "CreatureStrip")
		Place(f.strip, look.strip)
		f.skull = f:CreateTexture(nil, "OVERLAY", nil, 6)
		f.skull:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
		f.skull:SetSize(16, 16)
		f.skull:SetPoint("CENTER", f, "TOPLEFT", look.level[1], -look.level[2])
		f.skull:Hide()
	end
	return f
end

-- Drawn, or nil: an error in it is told as any other, what there was of it is hidden, and the game's frame stays (it was taken off first
-- before, and an error left you with none). The frames after it go on.
local function Drawn(look, on, kind)
	drawing = nil
	local ok, f = pcall(Draw, look, on, kind)
	if ok then return f end
	if drawing then drawing:Hide() end
	geterrorhandler()(f)
end

-- Your third bar (a Shadow Priest's mana, a Brewmaster's stagger...), under the frame's lower rim. The game's own goes on by itself see-through:
-- ours copies what it's given (its values may be secret: only passed on), so every kind of it works, one the game adds later too.
-- Cost: nothing without one. With one, the game sets its bar each frame, and ours with it: one call.
local RIM = { warrior = 8.3, warlock = 10, druid = 6.5, paladin = 3.7, mage = 5.7, hunter = 4.7, shaman = 8.7, rogue = 6.3, priest = 4.7,
	evoker = 3.7, monk = 10, deathknight = 8, demonhunter = 3.3 } -- (how far the art goes under the power bar, measured on each)
-- (Hidden parts on a piece that's new here: as the game's own are, at once; put right by the rows next frame, once for all of them.
-- Nothing hidden: nothing done.)
local function HideAgain(f)
	if not (ns.AnyUnitPartHidden and ns.AnyUnitPartHidden()) then return end
	if f then
		local host = f:GetParent()
		ns.ClassFrameParts(host, "Art") -- (its parts, made if they weren't)
		if f.parts then ns.HideClassParts(host, f.parts) end
	end
	ns.UnitThemeArtMade()
end
local copies, watched = {}, {} -- (the game's bar: ours that copies it now; hooked)
local function Paint(bar, from)
	local info = from.overrideArtInfo or _G.PowerBarColor and _G.PowerBarColor[from.powerName]
	if from.powerName ~= "MANA" and type(info) == "table" and info.r then bar:SetStatusBarColor(info.r * TONE, info.g * TONE, info.b * TONE)
	else bar:SetStatusBarColor(MANA[1], MANA[2], MANA[3]) end
end
local function Watch(from)
	if watched[from] then return end
	watched[from] = true
	hooksecurefunc(from, "SetValue", function(_, value) if copies[from] then copies[from]:SetValue(value) end end)
	hooksecurefunc(from, "SetMinMaxValues", function(_, low, high) if copies[from] then copies[from]:SetMinMaxValues(low, high) end end)
	hooksecurefunc(from, "SetStatusBarColor", function() if copies[from] then Paint(copies[from], from) end end)
end
local function MakeThird(f)
	local power = f.look.power
	local bar = CreateFrame("StatusBar", nil, f)
	bar:SetFrameLevel(f:GetFrameLevel()) -- (the art's layer is over it)
	bar:EnableMouse(false)
	Place(bar, { power[1] + 8, power[2] + power[4] + (f.look.rim or RIM[f.look.key]) + 0.6, power[3] - 16, 7 })
	bar:SetStatusBarTexture(ns.TEXTURES .. "ClassPowerFill")
	for i, edge in ipairs({ { 2, 0.48, 0.44, 0.38 }, { 1.2, 0.03, 0.03, 0.03 } }) do
		local box = bar:CreateTexture(nil, "BACKGROUND", nil, i)
		box:SetPoint("TOPLEFT", -edge[1], edge[1])
		box:SetPoint("BOTTOMRIGHT", edge[1], -edge[1])
		box:SetColorTexture(edge[2], edge[3], edge[4], 1)
	end
	-- (Its numbers, on the frame itself: over the art. A size less than the others, for its lower bar.)
	local x, y, wide = power[1] + 8, power[2] + power[4] + (f.look.rim or RIM[f.look.key]) + 4.1, power[3] - 16
	f.thirdTexts = {}
	for i, at in ipairs({ { "CENTER", wide / 2 }, { "LEFT", 3 }, { "RIGHT", wide - 3 } }) do
		local text = Text(f, "TextStatusBarText", nil, at[1], x + at[2], y, { 1, 1, 1 })
		local file, _, flags = text:GetFont()
		text:SetFont(file, 8, flags)
		f.thirdTexts[i] = text
	end
	return bar
end
local function Third(o)
	local f, from, area = o.f, _G.PlayerFrame.activeAlternatePowerBar, _G.PlayerFrameAlternatePowerBarArea
	if o.from then from, area = o.from, o.from end -- (the test's, for a class with none)
	local on = from and area and from:IsShown() and area:IsShown() and true or false
	for bar, ours in pairs(copies) do
		if ours == f.third and (bar ~= from or not on) then
			copies[bar] = nil
			Units.Copy(bar, f.thirdTexts, false)
		end
	end
	if on then
		f.third = f.third or MakeThird(f)
		if f.parts and not f.parts.third then
			f.parts.third = true
			table.insert(f.parts.Power, f.third)
			for _, text in ipairs(f.thirdTexts) do
				table.insert(f.parts.Power, text)
				table.insert(f.parts.Numbers, text)
			end
			HideAgain(f)
		end
		if copies[from] ~= f.third then
			Watch(from)
			copies[from] = f.third
			f.third:SetMinMaxValues(from:GetMinMaxValues())
			f.third:SetValue(from:GetValue())
			Paint(f.third, from)
			Units.Copy(from, f.thirdTexts, true)
		end
	end
	if f.third then f.third:SetShown(on) end
end

-- The parts of a frame of ours, by the Unit Frames page's own names: hidden, faded and brought back with the game's (Frames.lua's
-- ApplyUnitFrameParts asks here; nil for a frame that isn't worn). What moves plays its own alpha, so the art goes by a frame of its
-- own that's only told the alpha.
local wornBy = {} -- (the game's frame: ours on it)
local function Parts(f)
	local gate = CreateFrame("Frame", nil, f)
	hooksecurefunc(gate, "SetAlpha", function(_, alpha)
		if type(alpha) ~= "number" or issecretvalue and issecretvalue(alpha) then return end
		f.art:SetAlpha(alpha)
		local gone = alpha < 0.05
		if gone == (f.gone or false) then return end
		f.gone = gone
		for _, mask in ipairs(f.cuts) do Whole(f, mask, gone) end
		if not f.flames then return end
		for _, list in ipairs({ f.flames, f.bits }) do for _, one in ipairs(list) do one:SetShown(not gone) end end
		if not gone and f:IsVisible() then f.Burn() end
	end)
	-- (Its side's color behind the name goes as the game's strip does: with the name, by the name background's row, and with the art.)
	local side = f.strip or f.panel
	f.parts = {
		Portrait = { f.face }, Name = { f.name, f.shade, [3] = side }, NameBack = { side }, Level = { f.level, f.skull }, Art = { gate, side },
		Health = { f.health }, Power = { f.power }, Numbers = {}, DeadText = f.fallen,
	}
	for _, text in ipairs(f.fallen or {}) do table.insert(f.parts.Health, text) end -- (the game's go with its health bar too)
	for part, texts in pairs({ Health = f.healthTexts or {}, Power = f.powerTexts or {} }) do
		for _, text in ipairs(texts) do
			table.insert(f.parts[part], text)
			table.insert(f.parts.Numbers, text)
		end
	end
	return f.parts
end
-- (Its numbers: the game's own words. The Shoulder Cam's stand-in is you: your frame's.)
local function Numbers(f, host, on)
	if not (f and f.healthTexts) then return end
	local from = host.stand and _G.PlayerFrame or host
	f.copied = Units.Copy(from.healthbar, f.healthTexts, on)
	Units.Copy(from.manabar, f.powerTexts, on)
end
local function Wears(host, f)
	local was = wornBy[host]
	if was == f then return end
	Numbers(was, host, false)
	Numbers(f, host, true)
	if was and was.parts then ns.LetGoClassParts(was.parts) end
	wornBy[host] = f
	HideAgain(f)
end
function ns.ClassFrameParts(host, part)
	local f = wornBy[host]
	return f and (f.parts or Parts(f))[part]
end

-- One class's frame: Preview(on) the page's small one, Wear(on) your real one, State() what a test reads.
local function Make(look)
	local Theme, own, wearing, still = {}, nil, false, false
	if PIECES[look.key] then look.moves = { flames = {}, bits = {}, pieces = PIECES[look.key] } end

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
		if f.shield then f.shield:Hide() end
		return f
	end

	local function Refresh()
		if not (wearing and own.host:IsVisible()) then return end -- (shown again: OnShow brings it up to date)
		Fit(own.f)
		Units.Refresh(own)
		Third(own)
		FitName(own.f)
	end
	Theme.Refresh = Refresh
	local function OnEvent(_, event, arg)
		if not (wearing and own.host:IsVisible()) then return end
		if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
			if arg == (own.host.unit or "player") then Units.Health(own, event == "UNIT_MAXHEALTH") end
		elseif event == "UNIT_HEAL_PREDICTION" then
			if arg == (own.host.unit or "player") then Units.Coming(own) end
		elseif event == "UNIT_ABSORB_AMOUNT_CHANGED" then
			if arg == (own.host.unit or "player") then Units.Shield(own) end
		elseif event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER" then
			if arg == (own.host.unit or "player") then Units.Power(own) end
		elseif event == "PLAYER_LEVEL_UP" then Units.Level(own, arg)
		elseif event == "CVAR_UPDATE" then
			if Units.FOLLOWS[arg] then Refresh() end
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
			local f = Drawn(look, host)
			if not f then return false end
			own = { key = look.key, host = host, f = f, events = CreateFrame("Frame") }
			own.events:SetScript("OnEvent", OnEvent)
			host:HookScript("OnShow", Refresh)
			if still and own.f.Still then own.f.Still(true) end
		end
		wearing = on
		if on then Wears(host, own.f) elseif wornBy[host] == own.f then Wears(host, nil) end
		own.f:SetShown(on)
		Units.PARTS.player(host, on)
		if not on then
			own.events:UnregisterAllEvents()
			for bar, ours in pairs(copies) do
				if ours == own.f.third then
					copies[bar] = nil
					Units.Copy(bar, own.f.thirdTexts, false)
				end
			end
			return true
		end
		for _, list in ipairs({ Units.EVENTS, Units.MORE.player, { "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" } }) do
			for _, event in ipairs(list) do
				if event:find("^UNIT_") then own.events:RegisterUnitEvent(event, "player", "vehicle") else own.events:RegisterEvent(event) end
			end
		end
		Refresh()
		return true
	end

	-- (The Class set's Animation, off: nothing of it moves, worn now or later.)
	function Theme.Still(on)
		still = on and true or false
		if own and own.f.Still then own.f.Still(still) end
	end

	Theme.FitName = FitName -- (the test's long name)
	function Theme.State() return own and own.f, wearing, own end
	return Theme
end

ns.MakeClassFrame = Make -- (a look that's no class's: its own rim on it, Dev/RaceCard.lua)
ns.ThemesTwoWarrior, ns.ThemesTwoWarlock = Make(WARRIOR), Make(WARLOCK)
ns.ThemesTwoDruid, ns.ThemesTwoPaladin = Make(DRUID), Make(PALADIN)
ns.ThemesTwoMage, ns.ThemesTwoHunter = Make(MAGE), Make(HUNTER)
ns.ThemesTwoShaman, ns.ThemesTwoRogue, ns.ThemesTwoPriest = Make(SHAMAN), Make(ROGUE), Make(PRIEST)
ns.ThemesTwoEvoker, ns.ThemesTwoMonk = Make(EVOKER), Make(MONK)
ns.ThemesTwoDeathKnight, ns.ThemesTwoDemonHunter = Make(DEATHKNIGHT), Make(DEMONHUNTER)
ns.CLASS_FRAMES = { warrior = ns.ThemesTwoWarrior, warlock = ns.ThemesTwoWarlock, druid = ns.ThemesTwoDruid, paladin = ns.ThemesTwoPaladin,
	mage = ns.ThemesTwoMage, hunter = ns.ThemesTwoHunter, shaman = ns.ThemesTwoShaman, rogue = ns.ThemesTwoRogue, priest = ns.ThemesTwoPriest,
	evoker = ns.ThemesTwoEvoker, monk = ns.ThemesTwoMonk, deathknight = ns.ThemesTwoDeathKnight, demonhunter = ns.ThemesTwoDemonHunter }

-- (The game shows, swaps and hides its third bar here: a new spec, a form, a vehicle.)
if type(_G.PlayerFrame_UpdateArt) == "function" then
	hooksecurefunc("PlayerFrame_UpdateArt", function()
		for _, Theme in pairs(ns.CLASS_FRAMES) do
			local _, on, own = Theme.State()
			if on then return Third(own) end
		end
	end)
end

-- Your target and your focus (the small frames: KINDS below) while they're players: their own class's frame, flipped, still and plain (the user, 2026-12-29: all the art was too
-- much there): the ring, the bars' frame, the name strip, the level. A creature: the look you picked, a rare, an elite or a boss its dragon (CREATURES below). A
-- player whose class the game keeps secret (rule forever.plate.names-in-battleground) keeps the game's frame.
-- (Runs on their own events only; each class's and rank's frame is made when first seen, and kept.)
local BY_CLASS = {}
for _, look in ipairs({ WARRIOR, WARLOCK, DRUID, PALADIN, MAGE, HUNTER, SHAMAN, ROGUE, PRIEST, EVOKER, MONK, DEATHKNIGHT, DEMONHUNTER }) do
	BY_CLASS[look.key:upper()] = look
end
-- A creature's, by its rank (the user's dragon, 2026-12-29; art and boxes: Media/make_creature_art.py): silver rails for a party member's pet (a normal
-- creature wears your look: the user, 2026-12-29: 'themes arent working for target except when its myself'), a silver dragon for a rare, winged for a rare elite, a gold one for an elite; a boss is the elite with the game's skull for its level, as in the game.
local function Creature(key, file, room)
	return {
		key = key, creature = true, art = { 15.54, -2.45, 228.54, 105.57 }, holes = "CreatureHoles", strip = { 21.27, 18.59, 136.94, 10.9 },
		pictures = { { 300, "Creature" .. file .. "Small", "Small" }, { 0, "Creature" .. file .. "Tiny", "Tiny" } }, sd = "Creature" .. file .. "SD",
		face = 28.67, faceAt = { 178, 49 }, health = { 21.85, 33.51, 122.78, 19.89 }, power = { 21.85, 54.93, 122.97, 10.13 },
		name = { 84.7, 24.2, room }, level = { 203.1, 73.7 },
	}
end
local CREATURES = {
	normal = Creature("normal", "Normal", 118), rare = Creature("rare", "Rare", 94),
	rareelite = Creature("rareelite", "RareElite", 94), elite = Creature("elite", "Elite", 94),
}
CREATURES.worldboss = CREATURES.elite
-- (The strip by its side: an enemy, a neutral one, a friend, someone else's kill or one the game won't tell.)
local SIDES = { foe = { 0.71, 0.08, 0.06 }, neutral = { 0.71, 0.53, 0.06 }, friend = { 0.12, 0.48, 0.09 }, taken = { 0.38, 0.38, 0.4 } }
-- (A small frame's, with no room for more: the name says it. The foe's red is a hostile player's too.)
local NAMES = { foe = { 1, 0.5, 0.4 }, neutral = { 1, 0.86, 0.16 }, friend = { 0.5, 0.95, 0.42 }, taken = { 0.66, 0.66, 0.68 } }
-- (A class's target frame: its own name panel takes the color, the name white on it, the user's pick, 2026-12-31. A quarter lighter than they
-- look: the panel's gray is that much darker.)
local PANELS = { foe = { 1, 0.14, 0.09 }, neutral = { 1, 0.75, 0.09 }, friend = { 0.19, 0.68, 0.14 }, taken = { 0.53, 0.53, 0.55 } }
local LITTLE_NEUTRAL = { 0.87, 0.63, 0.07 } -- (a small frame's: darker, for its smaller white name)
local WHITE = { 1, 0.97, 0.91 }
local WIDE = 232 -- (the game's frame, yours and theirs)
local function Flip(look)
	local file, at = look.holes:gsub("Holes$", "Target"), look.faceAt or { 54, 49 }
	local aim = look.aim
	return {
		key = look.key, art = aim.art, holes = file .. "Holes", sd = look.sd and file .. "SD", pictures = { { look.pictures[2][1], file .. "Small", "Small" }, { 0, file .. "Tiny", "Tiny" } },
		face = aim.face or look.face, faceAt = aim.faceAt or { WIDE - at[1], at[2] }, health = aim.health, power = aim.power,
		panel = aim.panel, panelFile = file .. "Panel", auras = aim.auras, name = { aim.name[1], aim.name[3] or look.name[2], aim.name[2] }, level = aim.level or { WIDE - look.level[1], look.level[2] },
	}
end
local function Plain(value) return value ~= nil and not (issecretvalue and issecretvalue(value)) end
local Targets = {}
ns.ThemesTwoTargets = Targets
-- (aims: the records, by "target", "focus", "pet", "tot", "focustot", "self", a party frame by itself.)
local aims, aiming, flipped = {}, false, {}

-- The small ones: your pet's (the look you picked), a party member's and a target's target's (their own class's; a creature's the look you picked), a party pet's (plain, at half size). One shape: the game's 120x49 frame, the face at the left, one emblem of the
-- class at the lower left; still. Media/make_little_art.py. Raid-style party frames are left alone.
local KINDS = { pet = {}, party = {}, tot = { quiet = true }, partypet = { quiet = true, bare = true, scale = 0.5 } }
local little, mine = {}, nil -- (little: look -> its small one; mine: the look picked)
-- (The Class set's, nil for all of it: which frames wear one, by part; others, rares "mine": the look you picked there too.)
local wants, rules
local PART = { focus = "target", tot = "target", self = "target", partypet = "party" } -- (the others by their own name)
local function Wanted(kind) return not wants or wants[PART[kind] or kind] and true or false end
local function Little(look)
	local file = (look.creature and "Creature" or look.holes:gsub("Holes$", "")) .. (look.noEmblem and "LittleBare" or "Little")
	return {
		key = look.key, creature = look.creature, art = { -8, -5, 136, 60 }, holes = file .. "Holes", sd = look.sd and file .. "SD", pictures = { { 128, file, "" }, { 0, file .. "Tiny", "" } },
		face = 17.4, faceAt = { 23.5, 23.5 }, health = { 42.6, 18.6, 75.5, 11.4 }, power = { 37.8, 30.7, 80.3, 7.1 },
		name = { 82, 11.2, 68 }, sizes = { 9, 8, 7 }, panel = look.noEmblem and { 35, 5, 83, 13 } or nil, panelFile = file .. "Panel",
	}
end
-- (A creature's in a target's target: your look with no emblem, which read as the creature's class; the user, 2026-12-31. Media/make_little_bare.py.)
local noEmblem = {}
local function NoEmblem(look)
	noEmblem[look] = noEmblem[look] or setmetatable({ noEmblem = true }, { __index = look })
	return noEmblem[look]
end
local function Unit(o) return o.fixed or o.host.unit or o.host.unitToken or o.key end -- (as Honor's: the vehicle while in one)

-- (UnitIsPlayer says no for a friend you just buffed: rule forever.unit.unitisplayer-false. Its GUID tells, and where that's secret,
-- whether a player controls it.)
local function LookOf(unit, o)
	local pretend = o.pretend or Targets.pretend -- (the test's)
	if o.key == "pet" then return mine end
	if o.key == "partypet" then return CREATURES.normal end
	if pretend ~= nil then return BY_CLASS[pretend] or CREATURES[pretend] end
	local player, guid = UnitIsPlayer(unit), UnitGUID(unit)
	if Plain(player) and player or Plain(guid) and guid:find("^Player%-") then
		if rules and rules.others == "mine" then return mine end
		local _, class = UnitClass(unit)
		return Plain(class) and BY_CLASS[class] or nil
	end
	if not Plain(player) then return nil end
	if not Plain(guid) then
		local driven = UnitPlayerControlled(unit)
		if not Plain(driven) or driven then return nil end
	end
	local rank = UnitClassification(unit)
	if not Plain(rank) then return nil end
	local dragon = not KINDS[o.key] and rank ~= "normal" and not (rules and rules.rares == "mine")
	return dragon and CREATURES[rank] or mine, true -- (trivial, minus: as a normal one)
end
-- A creature on a class's target frame, or in your target's target: the name panel in its side's color, over the art and under the name (nil: a player, the panel as painted).
-- True if it's colored. Made at the first creature; then a color when your target or its side changes.
local function Paneled(f, side)
	if not f.look.panel then return false end
	if side and not f.panel then
		f.panel = f:CreateTexture(nil, "OVERLAY", nil, 1)
		f.panel:SetTexelSnappingBias(0)
		f.panel:SetSnapToPixelGrid(false)
		Place(f.panel, f.look.panel)
		PanelArt(f)
		if f.parts then
			f.parts.Art[2], f.parts.Name[3], f.parts.NameBack[1] = f.panel, f.panel, f.panel
			HideAgain(f)
		end
	end
	if not f.panel then return false end
	f.panel:SetShown(side ~= nil)
	if side then
		local color = side == "neutral" and f.look.sizes and LITTLE_NEUTRAL or PANELS[side]
		f.panel:SetVertexColor(color[1], color[2], color[3])
	end
	return side ~= nil
end
-- A name in its side's color on a class's frame, a soft dark behind it (red on the Druid's bark couldn't be read, qc92c); a plain one in gold, nothing
-- behind it. Dark right to its ends: a long name's first and last letters were lost on the art (the user, 2026-12-29). As wide as the name's room, not the name: a name's width can be secret. Made at the first colored name.
local function Named(f, color)
	color = color or GOLD
	f.name:SetTextColor(color[1], color[2], color[3])
	local on = color ~= GOLD and color ~= WHITE
	if on and not f.shade then
		local name = f.look.name
		f.shade = f:CreateTexture(nil, "OVERLAY", nil, 1)
		f.shade:SetTexture(ns.TEXTURES .. "ClassNameDark")
		f.shade:SetVertexColor(0, 0, 0, 0.72)
		f.shade:SetSize(name[3] + 8, f.look.sizes and 11 or 14) -- (sizes: a small frame's)
		f.shade:SetPoint("CENTER", f, "TOPLEFT", name[1], -name[2])
		if f.parts then
			f.parts.Name[2] = f.shade
			HideAgain(f)
		end
	end
	if f.shade then f.shade:SetShown(on) end
end
-- What only a creature's has: its side's color, on its strip or its name, its face gray when it's someone else's kill, the skull.
local function Dress(f, unit, own)
	local taken, how, rank, level = UnitIsTapDenied(unit), UnitReaction(unit, "player"), UnitClassification(unit), UnitLevel(unit)
	if Plain(taken) and taken then
		local driven = UnitPlayerControlled(unit)
		taken = Plain(driven) and not driven
	else taken = false end
	local side = own or Targets.side or taken and "taken" or not Plain(how) and "taken" or how >= 5 and "friend" or how == 4 and "neutral" or "foe"
	local color, shade = SIDES[side], taken and 0.5 or 1
	f.side = side
	if f.strip then f.strip:SetVertexColor(color[1], color[2], color[3])
	else Named(f, Paneled(f, side) and WHITE or NAMES[side]) end
	f.face:SetVertexColor(shade, shade, shade)
	if not f.skull then return end -- (a small one, a class's: its level says ??)
	if Targets.pretend then rank = Targets.pretend end
	local skull = Plain(rank) and rank == "worldboss" or Plain(level) and level <= 0
	f.skull:SetShown(skull)
	f.level:SetShown(not skull)
end
-- DEAD and UNCONSCIOUS, in the game's own words and font, in the middle of the health bar as its are.
local function Fallen(f, o)
	local bar
	if o.key == "tot" then bar = o.host.HealthBar
	elseif o.key == "target" or o.key == "focus" then bar = o.host.TargetFrameContent.TargetFrameContentMain.HealthBarsContainer end
	local dead, out = bar and bar.DeadText, bar and bar.UnconsciousText
	if not (dead and out) then return end
	local box = f.look.health
	f.fell, f.fallen = { dead, out }, {}
	for i, theirs in ipairs(f.fell) do
		local text = Text(f, "GameFontNormalSmall", nil, "CENTER", box[1] + box[3] / 2, box[2] + box[4] / 2, GOLD)
		text:SetText(theirs:GetText())
		text:Hide()
		f.fallen[i] = text
	end
end
local function Aim(o)
	if not (aiming and o.on and o.host:IsVisible()) then return end -- (shown again: OnShow brings it up to date)
	local unit, kind = Unit(o), KINDS[o.key]
	if not UnitExists(unit) then return end
	local look, creature = LookOf(unit, o)
	if kind and look and look.creature then look = CREATURES.normal end -- (one for every rank)
	if o.key == "tot" and creature and look and not look.creature then look = NoEmblem(look) end
	if look and look == o.bad then look = nil end -- (it couldn't be drawn: the game's frame)
	if look ~= o.look then
		local f = look and o.made[look]
		if look and not f then
			if kind then little[look] = little[look] or Little(look)
			else flipped[look] = flipped[look] or look.creature and look or Flip(look) end
			f = Drawn(kind and little[look] or flipped[look], o.host, kind)
			if f then f.spec = { bare = look.creature } -- (its level as a target's: ??, and red for a stronger enemy; no + beside a dragon)
			else o.bad, look = look, nil end -- (not met again)
			if look then
				o.made[look] = f
				Fallen(f, o)
			end
		end
		if o.f then o.f:Hide() end
		if (look == nil) ~= (o.look == nil) then Units.PARTS[o.key](o.host, look ~= nil) end
		o.look, o.f = look, f or nil
		if o.f then o.f:Show() end
		Wears(o.host, o.f)
		if (o.key == "target" or o.key == "focus" or o.key == "self") and ns.UnitAuraEdges then
			ns.UnitAuraEdges(o.host.stand or o.host, o.f and o.f.look.auras) -- (its buffs flush against it; a creature's: the game's place)
		end
		if o.key == "target" and ns.RangePortraitMoved then ns.RangePortraitMoved() end
	end
	if not look then return end
	Fit(o.f)
	Units.Refresh(o)
	Units.Fallen(o)
	if o.key == "party" then -- (its role icon sits at the end of the name's strip)
		local icon = o.host.PartyMemberOverlay and o.host.PartyMemberOverlay.RoleIcon
		local shown = icon and icon:IsShown()
		local room = Plain(shown) and shown and 13 or 0
		if o.f.room ~= room then
			o.f.room = room
			o.f.name:SetWidth(o.f.look.name[3] - room)
			o.f.name:SetPoint("CENTER", o.f, "TOPLEFT", o.f.look.name[1] - room / 2, -o.f.look.name[2])
		end
	end
	if not (kind and kind.bare) then FitName(o.f) end
	if creature or look.creature then return Dress(o.f, unit, o.side) end
	o.f.side = nil
	Paneled(o.f, nil)
	o.f.face:SetVertexColor(1, 1, 1) -- (a creature may have worn it last)
	-- (The game's strip of red for an enemy went with its frame: the name says it.)
	local foe = UnitCanAttack("player", unit)
	Named(o.f, Plain(foe) and foe and NAMES.foe or nil)
end
local function OnAim(events, event, arg)
	local o = events.o
	if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
		if o.f and arg == Unit(o) and o.host:IsVisible() then Units.Health(o, event == "UNIT_MAXHEALTH") end
	elseif event == "UNIT_HEAL_PREDICTION" then
		if o.f and arg == Unit(o) and o.host:IsVisible() then Units.Coming(o) end
	elseif event == "UNIT_ABSORB_AMOUNT_CHANGED" then
		if o.f and arg == Unit(o) and o.host:IsVisible() then Units.Shield(o) end
	elseif event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER" then
		if o.f and arg == Unit(o) and o.host:IsVisible() then Units.Power(o) end
	elseif event == "UNIT_PORTRAIT_UPDATE" or event == "PORTRAITS_UPDATED" then
		if o.f and o.host:IsVisible() then Units.Face(o.f.face, Unit(o)) end
	elseif event ~= "CVAR_UPDATE" or Units.FOLLOWS[arg] then
		Aim(o)
		if KINDS[o.key] then C_Timer.After(0, o.Soon) end -- (a new pet, a vehicle: the game's own frame first, then ours by it)
	end
end
-- (The game sends no events for a target's target: a look 5 times a second while one is up, as Honor's.)
local function Look(o)
	if o.looks or not (aiming and o.on and o.host:IsVisible()) then return end
	o.looks = C_Timer.NewTicker(0.2, function()
		if not (aiming and o.on and o.host:IsVisible()) then
			o.looks:Cancel()
			o.looks = nil
		elseif o.f and UnitExists(Unit(o)) then
			Units.Health(o)
			Units.Power(o)
			Units.Fallen(o)
		end
	end)
end
local SIZED = { "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "UNIT_CLASSIFICATION_CHANGED" }
local TOT = { "CVAR_UPDATE", "UNIT_TARGET", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "PORTRAITS_UPDATED", "PLAYER_ENTERING_WORLD", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }
local function Listen(o)
	local one, two, parent = o.key, nil, o.host:GetParent()
	if one == "self" then one = "player"
	elseif one == "pet" then two = "player" -- (driving a vehicle, you're in the pet frame)
	elseif one == "party" then one, two = o.host.unitToken, o.host.petUnitToken
	elseif one == "partypet" then one, two = o.host.unitToken, parent and parent.unitToken
	elseif one == "tot" then one = parent and parent.unit end -- (whose target it is)
	if not one or o.listens == one then return end
	o.listens = one
	for _, list in ipairs(o.key == "tot" and { TOT } or { Units.EVENTS, Units.MORE[o.key], SIZED }) do
		for _, event in ipairs(list) do
			if not event:find("^UNIT_") then o.events:RegisterEvent(event)
			elseif two then o.events:RegisterUnitEvent(event, one, two)
			else o.events:RegisterUnitEvent(event, one) end
		end
	end
end
local function PutOn(id, key, host)
	local o = aims[id]
	if not o then
		o = { key = key, host = host, made = {}, events = CreateFrame("Frame") }
		aims[id], o.events.o = o, o
		o.Soon = function() Aim(o) end
		o.events:SetScript("OnEvent", OnAim)
		host:HookScript("OnShow", o.Soon)
		if key == "tot" then host:HookScript("OnShow", function() Look(o) end) end
		-- (After the game's own look at whether it's dead: ours may hear the event first. A target's target asks every frame: its ticker, Look.)
		if (key == "target" or key == "focus") and type(host.CheckDead) == "function" then
			hooksecurefunc(host, "CheckDead", function() Units.Fallen(o) end)
		end
		if key == "party" and host.UpdateArt then -- (the game deals its party frames out anew here)
			hooksecurefunc(host, "UpdateArt", function()
				if not (aiming and o.on) then return end
				Listen(o)
				Aim(o)
			end)
		end
	end
	if o.on then return o end
	o.on = true
	Listen(o)
	Aim(o)
	if key == "tot" then Look(o) end
	return o
end
local function TakeOff(o)
	if not (o and o.on) then return end
	o.events:UnregisterAllEvents()
	if o.f then o.f:Hide() end
	if o.look then Units.PARTS[o.key](o.host, false) end
	o.look, o.f, o.on, o.listens, o.bad = nil, nil, false, nil, nil
	Wears(o.host, nil)
	if ns.UnitAuraEdges then ns.UnitAuraEdges(o.host.stand or o.host, nil) end
	if o.key == "target" and ns.RangePortraitMoved then ns.RangePortraitMoved() end
end
local function Members()
	local members = _G.PartyFrame and _G.PartyFrame.PartyMemberFramePool
	if not (members and Wanted("party")) or ns.RaidStyleParty and ns.RaidStyleParty() then return end
	for host in members:EnumerateActive() do
		PutOn(host, "party", host)
		-- (Its number may be another one since: the game deals the frames out anew. Listen asks again only then.)
		if host.PetFrame then Listen(PutOn(host.PetFrame, "partypet", host.PetFrame)) end
	end
end
-- (Raid-style turned off, in the options or Edit Mode: the game shows its party frames here, no roster event with it.)
local dealt = false
local function WatchParty()
	if dealt or not (_G.PartyFrame and _G.PartyFrame.UpdatePartyFrames) then return end
	dealt = true
	hooksecurefunc(_G.PartyFrame, "UpdatePartyFrames", function() if aiming and Wanted("party") then Members() end end)
end
-- With the Shoulder Cam's "Keep the shoulder", selecting yourself clears your target and a stand-in of ours shows you (ShoulderCam.lua, which
-- calls this as it comes up): dressed as your target frame would be with you in it, on a box where the game's frame round that art is.
-- (It listens only while it's up.)
local function DressSelf()
	local stand = aiming and Wanted("self") and ns.ShoulderSelfTargetFrame and ns.ShoulderSelfTargetFrame()
	if not (stand and stand:IsShown()) then return end
	local o = aims.self
	if o then return PutOn("self", "self", o.host) end
	local host = CreateFrame("Frame", nil, stand)
	host.stand, host.unit = stand, "player"
	host:SetSize(WIDE, 100)
	host:SetPoint("CENTER", stand, "CENTER") -- (the stand-in is as big as the art, and the art is in the middle of the game's frame)
	host:SetFrameLevel(math.max(stand:GetFrameLevel() - 1, 0)) -- (ours one over it: under its buffs and PvP icon)
	host:EnableMouse(false)
	o = PutOn("self", "self", host)
	host:HookScript("OnShow", function() if o.on then Listen(o) end end)
	host:HookScript("OnHide", function()
		o.events:UnregisterAllEvents()
		o.listens = nil
	end)
end
ns.DressSelfTarget = DressSelf
local roster = CreateFrame("Frame")
roster:SetScript("OnEvent", Members)
-- (key: the look you picked, your pet's too. parts, says: the Class set's own, { target =, pet =, party = } and { others =, rares = }: nil, all of it.)
function Targets.Wear(on, key, parts, says)
	on = on and (not parts or parts.target or parts.pet or parts.party) and true or false
	local look = on and key and BY_CLASS[key:upper()] or nil
	local other = look ~= mine or (rules and rules.others) ~= (says and says.others) or (rules and rules.rares) ~= (says and says.rares)
	mine, wants, rules, aiming = look, parts, says, on
	if not (on and Wanted("party")) then roster:UnregisterEvent("GROUP_ROSTER_UPDATE") end
	for _, o in pairs(aims) do
		if not (on and Wanted(o.key)) then TakeOff(o)
		elseif other and o.on then Aim(o) end -- (your pet's, and a creature's on the rest)
	end
	if not on then return end
	if Wanted("target") then
		for id, host in pairs({ target = _G.TargetFrame, focus = _G.FocusFrame }) do
			if host.TargetFrameContainer then PutOn(id, id, host) end
			if host.totFrame then PutOn(id == "target" and "tot" or "focustot", "tot", host.totFrame) end
		end
		DressSelf()
	end
	if Wanted("pet") and _G.PetFrame and _G.PetPortrait then PutOn("pet", "pet", _G.PetFrame) end
	if Wanted("party") then
		Members()
		WatchParty()
		roster:RegisterEvent("GROUP_ROSTER_UPDATE")
	end
end
-- One for a page: kind "own", "target" or "little", key a class, or a creature's rank (a target's). On a box of the page's, the game's
-- frame's size; made once for each and kept, the one before put away. Who's in it is the page's to say.
function ns.ClassSample(host, kind, key)
	host.made = host.made or {}
	local f = host.made[kind .. key]
	if host.up and host.up ~= f then host.up:Hide() end
	if not f then
		local look = BY_CLASS[key:upper()] or CREATURES[key]
		if kind == "little" then
			little[look] = little[look] or Little(look)
			look = little[look]
		elseif kind == "target" then
			flipped[look] = flipped[look] or look.creature and look or Flip(look)
			look = flipped[look]
		end
		f = Draw(look, host, kind == "little" and KINDS.pet or nil)
		f.Fit, f.FitName, f.Named = Fit, FitName, Named
		function f.Side(side) Named(f, Paneled(f, side) and WHITE or side and NAMES[side] or nil) end
		host.made[kind .. key] = f
	end
	host.up = f
	f:Show()
	Fit(f)
	return f
end
-- Your target's face while a class's frame is on it, and that frame (Visions/RangeLooks.lua draws on it): nil, the game's own.
function ns.ClassTargetFace()
	local o = aims.target
	if o and o.on and o.f then return o.f.face, o.f, 2 * o.f.look.face + 1 end
end
-- What a test reads: a frame's own, whether they're on, its record; and one class or rank on every target (false: none, nil: their own), a side.
Targets.PutOn = PutOn -- (a test's stand-ins: its own id, a kind, a frame with a unit)
function Targets.State(key) return aims[key] and aims[key].f, aiming, aims[key] end
function Targets.Pretend(class, side)
	Targets.pretend, Targets.side = class, side
	for _, o in pairs(aims) do Aim(o) end
end
end) -- (ns.Module "style")
