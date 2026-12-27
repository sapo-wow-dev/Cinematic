-- Card Vision: a card's place picked on its page (Visions/CardsPage.lua, PutSpot), and the height it had there (B221; the
-- audit kit's matrix, fix card Tools/audits/2026-12-27-revived-spot.md):
--   python -I Tools/offline/run.py Tools/offline/cardspotputmatrix.lua [forever|retail] < /dev/null
-- up: Move up as saved: the start's, the 15% v2.1.73 and v2.1.74 started Vitality restored with (kept for their players), or
-- a player's own. Each cell: Move up after the pick.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
C_Timer.After = function(_, fn) pcall(fn) end
-- luacheck: pop
local db, Matrix = ns.db, dofile("Tools/offline/matrix.lua")
db.cards, db.styleGeneral = true, true
ns.MakeLazyPages("cardspotput")
ns.OpenOptions("Card Vision")
local page = ns.cardPages["Card Vision"]
local UP = { start = nil, shipped = 0.15, own = 0.3 }
Matrix.Run({
	name = "card-spot-put",
	fixed = { client = client },
	dims = { { "card", { "revived", "felled", "zone" } }, { "up", { "start", "shipped", "own" } }, { "to", { "same", "top", "third", "screen" } } },
	cell = function(c)
		for _, field in ipairs({ "OffsetY", "Place", "Style" }) do
			local key = ns.CardKey(field, c.card)
			db[key] = ns.DEFAULTS[key]
		end
		if UP[c.up] then db[ns.CardKey("OffsetY", c.card)] = UP[c.up] end
		page.Go("card", c.card)
		local style, place = ns.CardRaw(c.card, "Style"), ns.CardRaw(c.card, "Place")
		local at = style == "banner" and "banner" or (place == "top" or place == "bottom" or place == "third") and place or "screen"
		page.PutSpot(c.to == "same" and at or c.to)
		return ("%.2f%s"):format(tonumber(ns.CardRaw(c.card, "OffsetY")) or 0, c.to == at and " (already there)" or "")
	end,
})
