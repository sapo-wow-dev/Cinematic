-- Emote Vision's card: which of its Look tab's settings follow the page's
-- switch (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-11-28-emote-spot-switch.md):
--   python -I Tools/offline/run.py Tools/offline/emotespotmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/emotespotmatrix.lua forever --base <ref>
-- Enable Style (styleGeneral) on or off, the Look tab's Enable Page
-- (emoteStyle) on or off, and each setting the card reads through
-- ns.EmoteOpt from that tab: the saved one set to something not its
-- default. Each cell: "yours" (the card uses what you saved) or "default".
-- The rule (the player, 2026-11-28, "it keeps snapping back"): the card's
-- spot (Sits, X, Y: what Move and dragging save) is always yours; its look,
-- face and size follow the switches, off: the defaults.
local client = ...
client = client or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db

-- (Each key: a saved value that isn't its default.)
local MINE = {
	emoteVisionSpot = "own", emoteVisionX = 123, emoteVisionY = 456,
	emoteVisionScale = 1.4, emoteVisionLook = "parchment", emoteVisionPortrait = false,
}
local KEYS = { "emoteVisionSpot", "emoteVisionX", "emoteVisionY", "emoteVisionScale", "emoteVisionLook",
	"emoteVisionPortrait" }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "emote-spot-switch",
	fixed = { client = client },
	dims = {
		{ "enableStyle", { "on", "off" } },
		{ "page", { "on", "off" } },
		{ "key", KEYS },
	},
	cell = function(c)
		if not ns.EmoteOpt then return "n/a" end
		local wasStyle, wasPage, was = db.styleGeneral, db.emoteStyle, db[c.key]
		db.styleGeneral, db.emoteStyle = c.enableStyle == "on", c.page == "on"
		db[c.key] = MINE[c.key]
		local got = ns.EmoteOpt(c.key)
		db.styleGeneral, db.emoteStyle, db[c.key] = wasStyle, wasPage, was
		if got == MINE[c.key] then return "yours" end
		if got == ns.DEFAULTS[c.key] then return "default" end
		return "other " .. tostring(got)
	end,
	pins = {
		{ "", "default" },                           -- (a switch off: the starting look, face and size)
		{ "enableStyle=on page=on", "yours" },       -- (both on: all as you set it)
		{ "key=emoteVisionSpot", "yours" },          -- (where it sits: always yours)
		{ "key=emoteVisionX", "yours" },
		{ "key=emoteVisionY", "yours" },
	},
})
