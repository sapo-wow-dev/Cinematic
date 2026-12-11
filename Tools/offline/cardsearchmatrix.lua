-- Settings search and Card Vision's Events list, every pick (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-card-list-search.md):
--   python -I Tools/offline/run.py Tools/offline/cardsearchmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cardsearchmatrix.lua forever --base <ref>
-- A card (Duel, Reputation, Boss) with its own type picked, another type
-- picked, or All card types; each cell whether the Settings search has the
-- card's name on Card Vision. The rule (the release review 2026-12-11): a
-- list row the pick leaves out is still found (its openSection picks its
-- type, UI/GridRows.lua), as every row was before 6f72f48d.
-- greyed: the same row's words with its card's switch off, name and situation
-- dimmed alike (a dimmed row's "· situation" kept full grey before the fix).
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
C_Timer.After = function(_, fn) pcall(fn) end
ns.db.cards = true
ns.MakeLazyPages("cardsearchmatrix")
ns.OpenOptions("Card Vision")
local page = ns.cardEventsPage
local L = ns.L
local Matrix = dofile("Tools/offline/matrix.lua")

local function Other(style)
	local spot = page.SpotOf(style)
	for _, each in ipairs(ns.CARD_STYLES) do
		if page.SpotOf(each.id) ~= spot then return each.id end
	end
end

Matrix.Run({
	name = "card-list-search",
	fixed = { client = client },
	dims = {
		{ "card", { "duel", "reputation", "boss" } },
		{ "pick", { "its", "other", "all" } },
	},
	cell = function(c)
		if not page or not ns.CARD_BY_ID[c.card] then return "no page" end
		local own = ns.CardBase(c.card)
		if c.pick == "its" then page.Pick(own)
		elseif c.pick == "other" then page.Pick(Other(own))
		else page.PickSpot("all") end
		local want = L[ns.CARD_BY_ID[c.card].name]:lower()
		for _, entry in ipairs((ns.BuildSearchIndex())) do
			if entry.page and entry.page.key == "Card Vision" and entry.lower == want then return "found" end
		end
		return "not found"
	end,
	pins = { { "", "found" } },
})

-- (A row's words, its card off: name and situation alike.)
local list = page and page.list
Matrix.Run({
	name = "card-list-dim",
	fixed = { client = client },
	dims = { { "card", { "on", "off" } } },
	cell = function(c)
		if not list or not list.rows then return "no list" end
		local event = ns.CARD_BY_ID.duel
		ns.db[event.on] = c.card == "on"
		page.Pick(ns.CardBase("duel"))
		list.Refresh()
		ns.RefreshOptions() -- (the rows' chips and dimming: the kit's Refresh)
		-- (Duel's row: the one whose name reads Duel.)
		local want = ns.L[event.name]
		for _, row in ipairs(list.rows) do
			local named = false
			for _, region in ipairs({ row:GetRegions() }) do
				named = named or (region.GetText and region:GetText() == want)
			end
			for _, child in ipairs({ row:GetChildren() }) do
				for _, region in ipairs({ child:GetRegions() }) do
					named = named or (region.GetText and region:GetText() == want)
				end
			end
			if named and row.suffix then
				-- (The stand-in keeps no alpha: recorded here.)
				row.suffix._alpha = 1
				rawset(row.suffix, "SetAlpha", function(self, alpha) self._alpha = alpha end)
				rawset(row.suffix, "GetAlpha", function(self) return self._alpha end)
				-- (Its chips' Refresh sets the dimming: the open page's, run here.)
				for _, child in ipairs({ row:GetChildren() }) do
					if child.Refresh then child.Refresh(child) end
				end
				return ("suffix=%s"):format(tostring(row.suffix:GetAlpha()))
			end
		end
		return "no row"
	end,
	pins = { { "card=on", "suffix=1" }, { "card=off", "suffix=0.5" } },
})
-- luacheck: pop
