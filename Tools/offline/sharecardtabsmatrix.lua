-- A shared profile code made before Card Vision's Events tab lost its
-- situation tabs (6f72f48d), every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-share-card-tabs.md):
--   python -I Tools/offline/run.py Tools/offline/sharecardtabsmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/sharecardtabsmatrix.lua forever --base <ref>
-- The code holds the Player vs. player tab off, on, or left out, and one card
-- under it (Duel) ticked, unticked or left out. Each cell: the imported Duel
-- card (the code's, else the default) and whether the import counts a setting
-- as skipped.
-- The rule (the release review 2026-12-11): a code imports as its maker had
-- it. A tab they'd switched off kept its cards off; the update makes each
-- card under such a tab unticked (Migrations.lua's ns.CardTabsToTicks), so an
-- old code's off tab unticks its cards too, and the gone tab key isn't a
-- skipped setting.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
local Matrix = dofile("Tools/offline/matrix.lua")
local TAB = "tabOn:Card Vision/events:6"

Matrix.Run({
	name = "share-card-tabs",
	fixed = { client = client },
	dims = {
		{ "tab", { "off", "on", "out" } },
		{ "tick", { "on", "off", "out" } },
	},
	cell = function(c)
		local settings = { styleFont = "x" } -- (one other setting: a code's never empty)
		if c.tab ~= "out" then settings[TAB] = c.tab == "on" end
		if c.tick ~= "out" then settings.cardDuelOn = c.tick == "on" end
		local read, why = ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M",
			npcWord = "target", defaultsSince = 20261211, settings = settings }))
		if not read then return "not read: " .. tostring(why) end
		local value = read.settings.cardDuelOn
		if value == nil then value = ns.DEFAULTS.cardDuelOn end
		return ("duel=%s%s"):format(tostring(value), read.skipped > 0 and ("; " .. read.skipped .. " skipped") or "")
	end,
	pins = {
		-- (Its own tick, or the default left out; no skipped setting.)
		{ "tick=on", "duel=true" },
		{ "tick=off", "duel=false" },
		{ "tick=out", "duel=" .. tostring(ns.DEFAULTS.cardDuelOn) },
		-- (Its tab off: the card off, as its maker saw it.)
		{ "tab=off", "duel=false" },
	},
})
-- luacheck: pop
