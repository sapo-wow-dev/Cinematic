-- Style General's Names card: a dot as its page's switch, as every card of a page with
-- one (Options.lua: ns.HubCards' opts.extra, holder.Refresh; Style/GeneralStyle.lua's
-- extras; the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-10-style-names-dot.md):
--   python -I Tools/offline/run.py Tools/offline/stylenamesdotmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/stylenamesdotmatrix.lua forever --base <ref>
-- Names (Name Style) is a Style page again since d6797251, a card of the hub with its
-- switch's dot; Style General's extras (cards for pages that are no icon of the hub)
-- still added Names too: two Names cards, the second with no dot. Name Style's switch
-- on or off x Enable Style on or off (held: the page reads off). Each cell: the card's
-- count on Style General and their dots. What's right: one Names card, On with the
-- switch on and Style on, else Off (held reads off), as hubcards.lua's "dot as its
-- switch" wants. The control: Cast Bars' card, an extra of a page that's no card of
-- the hub: one, no dot.
-- Checkup 2026-12-10.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
end)
if ns.MakeLazyPages then ns.MakeLazyPages("stylenamesdot test") end
ns.OpenOptions("Style General")
local holder = (ns.hubCardsMade or {})["Style"]
local db = ns.db
-- (Nameplates' own switch, the plate looks' feature since 813c496b: off on a fresh
-- install till a profile's picked.)
db.handlePlates, db.handleNames = true, true
-- (The stand-in keeps no texture: each dot's last one noted as it's set.)
for _, card in ipairs(holder and holder.cards or {}) do
	local dot = card.dot
	if dot then
		local Set = dot.SetTexture
		dot.SetTexture = function(self, texture, ...)
			self.cineTexture = texture
			return Set(self, texture, ...)
		end
	end
end
-- The cards opening a page, and their dots as the last paint left them.
local function Cards(name)
	local n, dots = 0, {}
	for _, card in ipairs(holder and holder.cards or {}) do
		if card.entry and card.entry.open == name then
			n = n + 1
			local texture = card.dot and card.dot.cineTexture
			dots[#dots + 1] = not card.dot and "no dot" or texture == ns.HUB_DOTS[true] and "On"
				or texture == ns.HUB_DOTS[false] and "Off" or "unpainted"
		end
	end
	return ("%d card(s): %s"):format(n, table.concat(dots, ", "))
end
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "style-names-dot",
	fixed = { client = client },
	dims = {
		{ "card", { "Names", "Cast Bars" } },
		{ "switch", { "on", "off" } },
		{ "style", { "on", "off" } },
	},
	cell = function(c)
		db.plateNameStyle = c.switch == "on"
		db.styleGeneral = c.style == "on"
		if ns.BumpSettings then ns.BumpSettings() end
		if holder then holder.Refresh() end
		return Cards(c.card == "Names" and "Name Style" or "Cast Bar Style")
	end,
	pins = {
		{ "card=Names", "1 card(s): Off" },
		{ "card=Names switch=on style=on", "1 card(s): On" },
		-- (5a57ca8b: the Cast Bars card shows an "Off" dot on a fresh install.
		-- Pin updated at the checkup of 2026-12-11, OK'd by the user.)
		{ "card=Cast Bars", "1 card(s): Off" },
	},
})
-- luacheck: pop
