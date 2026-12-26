-- Card Vision's sizes and font, by view and look (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-card-panel-size.md):
--   python -I Tools/offline/run.py Tools/offline/cardpanelmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cardpanelmatrix.lua forever --base <ref>
-- card-panel-rows: a card whose look sits in a bar or not, or home (every
-- type's Font); each cell the controls shown. The rule (the release review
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
local page = ns.cardPages["Card Vision"]
local Matrix = dofile("Tools/offline/matrix.lua")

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
		{ "view", { "card", "home" } },
		{ "where", { "bar", "other" } },
	},
	cell = function(c)
		if not page then return "no page" end
		ns.db.cardBase_combatIn = first[c.where].style
		page.Go(c.view, "combatIn", true)
		local seen = {}
		for _, card in ipairs(page.cards) do
			for _, row in ipairs(card.frame:IsShown() and card.lines or {}) do
				for _, field in ipairs(row:IsShown() and row.ownFields or {}) do seen[field] = true end
				if row:IsShown() and row.label == ns.L["Font"] then seen.Font = true end
			end
		end
		return ("scale=%s size=%s font=%s"):format(seen.BarScale and "shown" or "hidden", seen.Size and "shown" or "hidden",
			seen.Font and "shown" or "hidden")
	end,
	pins = {
		{ "", "scale=hidden size=shown font=shown" },
		{ "where=bar", "scale=shown size=shown font=shown" },
		{ "view=home", "scale=hidden size=hidden font=shown" },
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
