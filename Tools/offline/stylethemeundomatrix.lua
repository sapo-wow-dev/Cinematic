-- The Interface pages' switches through a theme pick and its Undo
-- (StyleThemes.lua's ns.StyleSnapshot, ns.ApplyStyleTheme, ns.UndoStyleTheme;
-- The game's pick turns pages at the game's look off: StylePages.lua's
-- ns.SettleStyleToGame), every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-10-style-theme-undo-pages.md):
--   python -I Tools/offline/run.py Tools/offline/stylethemeundomatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/stylethemeundomatrix.lua forever --base <ref>
-- Each Interface page (ns.STYLE_GAME_OFF) on at its game's look, on a theme of
-- ours or The game's; then a theme picked (The game's, or one of ours), then
-- Undo.
-- Each cell: the page's switch after the pick and after Undo.
-- The rule (the user, 2026-12-10): Undo puts back everything the pick changed,
-- every page's switch too.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
InCombatLockdown = function() return false end
pcall(ns.SetProfile, "Cinema")

local PAGES = { "ufStyle", "prdStyle", "rfStyle", "abStyle", "cdmStyle", "combatTextStyle", "handlePlateStyle",
	"bubblesStyle", "tooltipStyle", "minimapStyle" }
-- (Combat Text's defaults draw ours: its game's look is every "By" the game's.)
local GAME = { combatTextDamageBy = "game", combatTextHealBy = "game", combatTextPetBy = "game" }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "style-theme-undo",
	fixed = { client = client },
	dims = {
		{ "page", PAGES },
		{ "from", { "game", "reel" } },
		{ "pick", { "game", "reel" } },
	},
	cell = function(c)
		pcall(ns.SetProfile, "Cinema")
		local db = ns.db
		-- (The plates at the game's look: Cinema's base shows your target's arrow.)
		db.targetArrowAlways = false
		for key, value in pairs(GAME) do db[key] = value end
		ns.ApplyStyleTheme(c.from, true)
		db = ns.db
		db.styleThemeKept = nil
		db[c.page] = true
		ns.BumpSettings()
		if c.from == c.pick then return "same theme" end
		ns.ApplyStyleTheme(c.pick)
		local picked = ns.db[c.page] and "on" or "off"
		ns.UndoStyleTheme()
		local undone = ns.db[c.page] and "on" or "off"
		return ("pick=%s undo=%s"):format(picked, undone)
	end,
	pins = {
		{ "", "same theme" },
		-- (A theme of ours: its pages on; Undo: as it was, on.)
		{ "pick=reel from=game", "pick=on undo=on" },
		-- (The game's: a page at the game's look off; Undo: on again.)
		{ "pick=game from=reel", "pick=off undo=on" },
		-- (Nameplate Style's page stays on: its marks and colors follow its own switches, b8c60777.)
		{ "page=handlePlateStyle from=reel pick=game", "pick=on undo=on" },
		-- (Pages a theme of ours doesn't dress keep the game's look under it, so
		-- The game's turns them off as well: the ring's and Combat Text's.)
	},
})
-- luacheck: pop
