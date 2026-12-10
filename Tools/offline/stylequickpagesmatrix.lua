-- The Style hub's General quick settings turning the Style pages on
-- (StyleThemes.lua's PagesOn, from ns.ThemeQuickField, ns.ThemeSmallFontField
-- and ns.ThemeTitleFontField), every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-10-style-quick-pages-reach.md):
--   python -I Tools/offline/run.py Tools/offline/stylequickpagesmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/stylequickpagesmatrix.lua forever --base <ref>
-- Each page a theme dresses (StyleThemes.lua's SWITCHES), off to start (The
-- game's theme), its part on the Pages tab reached or not (Frames, Panels,
-- Bars, Plates, Casts, Visions; the Minimap has none), and one quick setting
-- changed: the text font, the small names font or the title font.
-- Each cell: the page's switch after.
-- The rule (the user, 2026-12-10): a quick setting turns on the pages it
-- reaches, as a theme pick does; a part unticked on the Pages tab isn't
-- reached; the Minimap doesn't follow the quick settings (only a theme's ring
-- and panel color), so it isn't turned on by them.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
InCombatLockdown = function() return false end
pcall(ns.SetProfile, "Cinema")

local PAGES = { "ufStyle", "rfStyle", "prdStyle", "tooltipStyle", "bubblesStyle", "abStyle", "plateCastStyle",
	"questTalkStyled", "questItemStyle", "rollStyle", "minimapStyle", "handlePlateStyle" }
local FIELDS = {
	font = function() return ns.ThemeQuickField("styleFont") end,
	smallfont = function() return ns.ThemeSmallFontField() end,
	titlefont = function() return ns.ThemeTitleFontField() end,
}

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "style-quick-pages",
	fixed = { client = client },
	dims = {
		{ "page", PAGES },
		{ "reach", { "on", "off" } },
		{ "field", { "font", "smallfont", "titlefont" } },
	},
	cell = function(c)
		pcall(ns.SetProfile, "Cinema")
		ns.ApplyStyleTheme("game", true)
		local db = ns.db
		db.styleGeneral, db.styleTheme = true, "game"
		for _, page in ipairs(PAGES) do db[page] = false end
		for _, part in ipairs(ns.THEME_PARTS) do db["styleThemeReach" .. part] = true end
		local part = ns.ThemePartOf(c.page)
		if c.reach == "off" then
			if not part then return "no part" end
			db["styleThemeReach" .. part] = false
		end
		ns.BumpSettings()
		local field = FIELDS[c.field]()
		local was = field.get()
		field.set(was == "Matrix Font" and "Matrix Font 2" or "Matrix Font")
		return "switch=" .. (db[c.page] == true and "on" or "off")
	end,
	pins = {
		-- (A page the quick settings reach: turned on.)
		{ "", "switch=on" },
		-- (Its part unticked on the Pages tab: left off.)
		{ "reach=off", "switch=off" },
		-- (The Minimap: no part, doesn't follow them: left off.)
		{ "page=minimapStyle", "switch=off" },
		{ "page=minimapStyle reach=off", "no part" },
	},
})
-- luacheck: pop
