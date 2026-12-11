-- LazyPageDefaults.lua's links and defaults as a player has them at login, before any settings page is
-- opened (2026-12-11 fix card Tools/audits/2026-12-11-lazy-defaults-stale.md). The list is made by
-- Tools/offline/lazyaudit.lua --write; from 2026-12-04 its --write saw no page's defaults (Modules.lua's
-- per-part DEFAULTS watcher took lazyaudit's off), so it was edited by hand and kept entries no page makes:
-- Style General's old Pages tabs ("tabOn:Style General/pages:<n>", named "/part" since 2026-12-06) with
-- the Theme ticks (styleThemeReach<Part>) hung under them, and Card Vision's card switches under "cards"
-- (Core.lua puts them there too).
--   python -I Tools/offline/run.py Tools/offline/lazylinksmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/lazylinksmatrix.lua forever --base <ref>
-- old: the saved switch of Style General's old Pages tab 1 (only settable in v2.1.40-v2.1.44).
-- style: Style's General switch. cards: Card Vision's page switch.
-- Outcome: Theme tick (Bars) under an off switch | Rested card under an off switch | old tab key a default.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client)
local db = ns.db

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "lazy-links",
	fixed = { client = client },
	dims = {
		{ "old", { "unset", "on", "off" } },
		{ "style", { "on", "off" } },
		{ "cards", { "on", "off" } },
	},
	cell = function(c)
		local OLD = "tabOn:Style General/pages:1"
		local saved = { [OLD] = db[OLD], styleGeneral = db.styleGeneral, cards = db.cards }
		if c.old == "unset" then db[OLD] = nil else db[OLD] = c.old == "on" end
		db.styleGeneral = c.style == "on"
		db.cards = c.cards == "on"
		local reach = ns.MasterOff("styleThemeReachBars") and "reach-held" or "reach-free"
		local card = ns.MasterOff("cardRestedOn") and "rested-held" or "rested-free"
		local dead = ns.DEFAULTS[OLD] ~= nil and "old-default" or "no-old-default"
		for k, v in pairs(saved) do db[k] = v end
		return reach .. " " .. card .. " " .. dead
	end,
	pins = {
		-- (The Theme ticks under Style's General switch, as since v2.1.40; never under Style General's old
		-- Pages tab switch, gone since 2026-12-06 with nothing to turn it back on.)
		{ "", "reach-free rested-free no-old-default" },
		{ "style=off", "reach-held rested-free no-old-default" },
		-- (The card switches under Card Vision's page switch, from Core.lua: unchanged.)
		{ "cards=off", "reach-free rested-held no-old-default" },
		{ "style=off cards=off", "reach-held rested-held no-old-default" },
	},
})
