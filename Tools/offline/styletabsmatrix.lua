-- A Style page's tabs over its look (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-11-25-style-look-tabs.md):
--   python -I Tools/offline/run.py Tools/offline/styletabsmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/styletabsmatrix.lua forever --base <ref>
-- Chat Bubble Style (read through ns.StyleLook, StylePages.lua): its page's
-- switch, and its old Bubbles tab (no tabs since the Behind Bubbles tab went,
-- 2026-12-26: one turned off before stays off till the page changes something).
-- Each cell: what the bubbles read (bubblesBack: Dark set, "ours", or "game").
-- (Audit 2026-11-25, C2: only the page's switch was asked.)

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
if ns.MapTabContainers then ns.MapTabContainers() end -- (a timer in game)
local TAB = "tabOn:Bubble Style/page:1"

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "style-look-tabs",
	fixed = { client = client },
	dims = {
		{ "page", { "on", "off" } },
		{ "bubbles", { "on", "off" } },
	},
	cell = function(c)
		db.styleGeneral, db.bubblesStyle = true, c.page == "on"
		db[TAB], db.bubblesBack = c.bubbles == "on", "dark"
		local out = "bubble=" .. (ns.BubbleLook().bubblesBack == "dark" and "ours" or "game")
		db[TAB], db.bubblesStyle, db.bubblesBack = true, true, "game"
		return out
	end,
	pins = {
		{ "", "bubble=game" },
		{ "page=on bubbles=on", "bubble=ours" },
	},
})
