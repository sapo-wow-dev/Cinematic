-- The Error messages card's cost on a red line with no letterbox up (Visions/
-- CardMoments.lua: ErrorLine; the audit kit's matrix, Tools/offline/matrix.lua; fix
-- card Tools/audits/2026-12-10-error-card-no-letterbox.md):
--   python -I Tools/offline/run.py Tools/offline/errorcardcostmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/errorcardcostmatrix.lua forever --base <ref>
-- A red line comes with the Error messages card ticked. The letterbox up or not; the
-- card's place in the top bar or the screen's middle; in a bar with no letterbox up,
-- "Don't show" (none) or a bar of its own. Each cell: the card took the line or the
-- game's line stayed, and whether the card's gates (ns.CardAllowed) were asked.
-- What's right: the same card or line as before every time; with no letterbox up and
-- the card set to show only in the letterbox's bar, nothing asked (each red line out
-- of CineMode ran Fire and CardAllowed, checkup 2026-12-09).
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	CinematicDB = CinematicDB or {}
	CinematicDB.loadQoL, CinematicDB.loadVisions = true, true
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
end)
local db = ns.db
local letterbox = false
ns.LetterboxUp = function() return letterbox end
local look = {}
local cardLook = ns.CardLook
ns.CardLook = function(id)
	if id == "error" then return setmetatable(look, { __index = cardLook(id) }) end
	return cardLook(id)
end
local asked = 0
local allowed = ns.CardAllowed
ns.CardAllowed = function(...) asked = asked + 1 return allowed(...) end
db.cards, db.cardsError = true, true
for _, key in ipairs({ "cardError", "cardsOn", "cardErrorOn" }) do db[key] = true end
local n = 0
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "error-card-no-letterbox",
	fixed = { client = client },
	dims = {
		{ "letterbox", { "up", "none" } },
		{ "place", { "top", "screen" } },
		{ "fallback", { "none", "bar" } },
	},
	cell = function(c)
		n = n + 1
		if ns.Cards.Cut then ns.Cards.Cut("error") end
		letterbox = c.letterbox == "up"
		look.combatPlace, look.combatBarFallback = c.place, c.fallback
		asked = 0
		local took = ns.CardErrorLine(("Not ready yet %d."):format(n))
		if ns.Cards.Cut then ns.Cards.Cut("error") end
		return (took and "card" or "line") .. (asked > 0 and ", asked" or ", not asked")
	end,
	pins = {
		{ "", "card, asked" },
		{ "letterbox=none place=top fallback=none", "line, not asked" },
	},
})
-- luacheck: pop
