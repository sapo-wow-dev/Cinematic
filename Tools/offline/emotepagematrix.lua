-- The Emote card's look with its Style page on or off (fix card
-- Tools/audits/2026-12-19-release-v2167-fixes.md):
--   python -I Tools/offline/run.py Tools/offline/emotepagematrix.lua < /dev/null
--   python -I Tools/audit.py diff Tools/offline/emotepagematrix.lua forever --base <ref>
-- page: the Style page on or off; player: had Cinematic before the Quest window
-- look (the flag the update writes) or new; saved: the look kept in settings.
-- A cell: the look the card takes.
-- luacheck: ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local pageOn = true
local realPageOn = ns.PageOn
ns.PageOn = function(tab, ...)
	if tab == "emoteStyle" then return pageOn end
	return realPageOn(tab, ...)
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "emote-look-page",
	fixed = { client = client },
	dims = {
		{ "page", { "on", "off" } },
		-- (A new install's is the Quest window: dcd948ab, emotelooks.lua.)
		{ "player", { "old" } },
		{ "saved", { "classic", "banner" } },
	},
	cell = function(c)
		pageOn = c.page == "on"
		ns.db.emoteLookOldDefault = c.player == "old" or nil
		ns.GetDB().emoteVisionLook = c.saved
		return tostring(ns.EmoteOpt("emoteVisionLook"))
	end,
	pins = {
		{ "", "?" },
		{ "page=on saved=classic", "classic" },
		{ "page=on saved=banner", "banner" },
		{ "page=off player=old", "classic" },
	},
})
