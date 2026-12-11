-- Card Vision's Events tab panel, every pick (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-card-panel-size.md):
--   python -I Tools/offline/run.py Tools/offline/cardpanelmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cardpanelmatrix.lua forever --base <ref>
-- card-panel-rows: a type or a spot picked (in a bar or not), or All card
-- types; each cell the panel's controls shown. The rule (the release review
-- 2026-12-11): a bar's types show Letterbox scale and Size (what they use with
-- no letterbox up, CombatVision.lua), the rest Size, All card types Font alone.
-- card-panel-reset: each of a type's look settings the panel changes, and
-- whether Card Vision's page records it (its Reset puts it back). The rule:
-- Reset page puts back what the page changes (the user, 2026-12-11, "Fix it":
-- before 6f72f48d the Events tab recorded each type's Size).
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
C_Timer.After = function(_, fn) pcall(fn) end
ns.db.cards = true
ns.MakeLazyPages("cardpanelmatrix")
ns.OpenOptions("Card Vision")
local page = ns.cardEventsPage
local Matrix = dofile("Tools/offline/matrix.lua")
local function Shown(frame) return frame ~= nil and frame._shown ~= false end

-- (A type of each kind: the first in a bar, the first elsewhere.)
local first = {}
for _, style in ipairs(ns.CARD_STYLES) do
	local spot = page.SpotOf(style.id)
	local kind = (spot == "top" or spot == "bottom") and "bar" or "other"
	first[kind] = first[kind] or { style = style.id, spot = spot }
end

Matrix.Run({
	name = "card-panel-rows",
	fixed = { client = client },
	dims = {
		{ "pick", { "type", "spot", "all" } },
		{ "where", { "bar", "other" } },
	},
	cell = function(c)
		if not page then return "no page" end
		local one = first[c.where]
		if c.pick == "type" then page.Pick(one.style)
		elseif c.pick == "spot" then page.PickSpot(one.spot)
		else page.PickSpot("all") end
		local parts = page.parts
		return ("scale=%s size=%s font=%s"):format(Shown(parts.scale) and "shown" or "hidden",
			Shown(parts.size) and "shown" or "hidden", parts.font and (Shown(parts.font) and "shown" or "hidden") or "none")
	end,
	pins = {
		{ "", "scale=hidden size=shown font=shown" },
		{ "where=bar", "scale=shown size=shown font=shown" },
		{ "pick=all", "scale=hidden size=hidden font=shown" },
	},
})

local settings = ns.PageSettings()["Card Vision"]
Matrix.Run({
	name = "card-panel-reset",
	fixed = { client = client },
	dims = {
		{ "field", { "Size", "BarScale", "Font" } },
		{ "where", { "bar", "other" } },
	},
	cell = function(c)
		if not settings then return "no page" end
		return settings.keys[ns.CardStyleKey(c.field, first[c.where].style)] ~= nil and "reset" or "kept"
	end,
	pins = { { "", "reset" } },
})
-- luacheck: pop
