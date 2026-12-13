-- The Cinematic layout's lift (Profiles/Layouts.lua, ns.LayoutStack's block) on a copy of the layout made before
-- 2026-12-13, which places the cast bar, cooldown rows, Tracked Buffs and swing timers itself (the audit kit's
-- matrix, fix card Tools/audits/2026-12-13-layout-lift-old-copy.md):
--   python -I Tools/offline/run.py Tools/offline/layoutoldliftmatrix.lua < /dev/null
-- Which of those frames the layout places x the stance bar up x in a fight as the game places the stack. Each
-- cell: how high the game's bottom stack stands (what's left in it: an extra action button, the talking head).
-- The rule: with none of them in the stack it stays where the game has it, 35 up; else over our bars.
local Game = dofile("Tools/offline/layoutstackgame.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ALL = { "PlayerCastingBarFrame", "UtilityCooldownViewer", "EssentialCooldownViewer", "BuffIconCooldownViewer",
	"SwingTimerMainHandFrame" }
local PLACED = {
	["new"] = {},
	["old"] = ALL,
	["cast"] = { "PlayerCastingBarFrame" }, -- (the new one, the cast bar moved in Edit Mode)
	["all-but-cast"] = { ALL[2], ALL[3], ALL[4], ALL[5] }, -- (an old one, the cast bar reset in Edit Mode)
	["all-but-timer"] = { ALL[1], ALL[2], ALL[3], ALL[4] },
}
Matrix.Run({
	name = "layout-old-lift",
	dims = { { "placed", { "new", "old", "cast", "all-but-cast", "all-but-timer" } }, { "stance", { "up", "none" } },
		{ "fight", { "no", "yes" } } },
	cell = function(c)
		-- (The off hand's and ranged timers go with the main hand's: the stand-in game has that one only.)
		rawset(_G, "SwingTimerOffHandFrame", false)
		rawset(_G, "SwingTimerRangedFrame", false)
		local g = Game()
		local moved = {}
		for i, name in ipairs(PLACED[c.placed]) do
			moved[name] = { "BOTTOM", g.frames.MultiBarBottomLeft, "TOP", 141, 6 + 40 * (i - 1) }
		end
		g.frames.StanceBar.up = c.stance == "up"
		g.fight = c.fight == "yes"
		g.Apply({ name = "Cinematic", design = true, moved = moved })
		local up = g.Bottom()
		return up < 36 and "the game's 35" or up > 140 and "over our bars" or tostring(up)
	end,
	pins = { { "", "over our bars" }, { "placed=old", "the game's 35" } },
})
