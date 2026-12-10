-- Opacity while hidden under the CineMode tab's Settings switch before its
-- page was ever opened (the audit kit's matrix, Tools/offline/matrix.lua; fix
-- card Tools/audits/2026-12-10-hidden-alpha-lazy-link.md):
--   python -I Tools/offline/run.py Tools/offline/hiddenalphalinkmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/hiddenalphalinkmatrix.lua --base <ref>
-- The CineMode page is made on first open (Options.lua's lazyPages), and its
-- build puts hiddenAlpha under its Settings tab's switch; LazyPageDefaults.lua
-- puts that link in at login, so the switch tree is the same before the page
-- is opened. Each cell, at login with the page unopened: what ns.Setting and
-- ns.MasterOff (Core.lua) say for hiddenAlpha, with the tab's switch on or
-- off and the slider at 0% or 30%.
-- (Before the fix the link was missing: the tab off didn't gate it till the
-- page was opened. Tools/offline/lazyaudit.lua's "missing" line.)
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
local TAB = "tabOn:CineMode/settings:1"

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "hidden-alpha-lazy-link",
	fixed = { client = client },
	dims = {
		{ "tab", { "on", "off" } },
		{ "slider", { "0", "30" } },
	},
	cell = function(c)
		db[TAB] = c.tab == "on"
		db.hiddenAlpha = tonumber(c.slider) / 100
		local value = ns.Setting("hiddenAlpha")
		return ("setting=%s masterOff=%s"):format(type(value) == "number" and ("%d%%"):format(value * 100 + 0.5)
			or tostring(value), tostring(ns.MasterOff("hiddenAlpha") and true or false))
	end,
	pins = {
		{ "tab=on slider=0", "setting=0% masterOff=false" },
		{ "tab=on slider=30", "setting=30% masterOff=false" },
		{ "tab=off", "setting=false masterOff=true" },
	},
})
