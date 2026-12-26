-- Settings search and Card Vision's cards, every view (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-card-list-search.md):
--   python -I Tools/offline/run.py Tools/offline/cardsearchmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cardsearchmatrix.lua forever --base <ref>
-- A card (Duel, Reputation, Boss) with home up, its own page, another card's or
-- Gains; each cell whether the Settings search has the card's name on Card
-- Vision. The rule (the release review 2026-12-11): a card's row out of sight
-- is still found (its group's openSection opens it).
-- card-list-dim: its row with its switch off, and with the card it needs off.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
C_Timer.After = function(_, fn) pcall(fn) end
ns.db.cards = true
ns.MakeLazyPages("cardsearchmatrix")
ns.OpenOptions("Card Vision")
local page = ns.cardPages["Card Vision"]
local L = ns.L
local Matrix = dofile("Tools/offline/matrix.lua")

Matrix.Run({
	name = "card-list-search",
	fixed = { client = client },
	dims = {
		{ "card", { "duel", "reputation", "boss" } },
		{ "view", { "home", "its", "other", "gains" } },
	},
	cell = function(c)
		if not page or not ns.CARD_BY_ID[c.card] then return "no page" end
		if c.view == "its" then page.Go("card", c.card)
		elseif c.view == "other" then page.Go("card", "zone")
		else page.Go(c.view) end
		local want = L[ns.CARD_BY_ID[c.card].name]:lower()
		for _, entry in ipairs((ns.BuildSearchIndex())) do
			if entry.page and entry.page.key == "Card Vision" and entry.lower == want then return "found" end
		end
		return "not found"
	end,
	pins = { { "", "found" } },
})

-- (A card's row on home: lit, or grey with its switch or the card it needs off.)
Matrix.Run({
	name = "card-list-dim",
	fixed = { client = client },
	dims = { { "card", { "duel", "subzone" } }, { "switch", { "on", "off" } }, { "zone", { "on", "off" } } },
	cell = function(c)
		ns.db[ns.CARD_BY_ID[c.card].on], ns.db[ns.CARD_BY_ID.zone.on] = c.switch == "on", c.zone == "on"
		page.Go("home")
		local row, seen = page.rows[c.card], nil
		rawset(row.text, "SetTextColor", function(_, r) seen = r end)
		row:fit()
		return seen == 1 and "lit" or "grey"
	end,
	pins = {
		{ "", "lit" },
		{ "card=subzone zone=off", "grey" },
		{ "switch=off", "grey" },
	},
})
-- luacheck: pop
