-- The Combat Log's saved filter at logout, set by Combat Text Style (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-03-combat-log-filter-logout.md):
--   python -I Tools/offline/run.py Tools/offline/combattextfiltermatrix.lua [forever] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/combattextfiltermatrix.lua forever --base <ref>
-- The page on or off, its numbers (Numbers ticked) on or off, ForeverCombatText
-- loaded (our numbers held back) or not; the saved filter What happened to
-- me? (none of your hits) or My actions. Seen: the filter saved after logout.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local Matrix = dofile("Tools/offline/matrix.lua")
local ME, PET = 17681, 12561
local myActions = { name = "My actions", filters = {
	{ eventList = { SWING_DAMAGE = true }, sourceFlags = { [ME] = true } },
	{ eventList = { SWING_DAMAGE = true }, destFlags = { [ME] = false, [PET] = false } } } }
local whatHappened = { name = "What happened to me?", filters = {
	{ eventList = { SWING_DAMAGE = true }, sourceFlags = { [32334] = false, [PET] = false, [ME] = false } },
	{ eventList = { SWING_DAMAGE = true }, destFlags = { [ME] = true, [PET] = false } } } }
local NAMES = { [1] = "my-actions", [2] = "what-happened" }
Matrix.Run({
	name = "logout-filter",
	fixed = { client = client },
	dims = {
		{ "page", { "on", "off" } },
		{ "numbers", { "on", "off" } },
		{ "blocked", { "no", "yes" } },
		{ "saved", { "what-happened", "my-actions" } },
	},
	cell = function(c)
		ns.db.styleGeneral = true
		ns.db.combatTextStyle = c.page == "on"
		ns.db.combatTextNumbers = c.numbers == "on"
		ns.combatTextBlocked = c.blocked == "yes" and "ForeverCombatText" or nil
		ns.BumpSettings()
		local all = { currentFilter = c.saved == "my-actions" and 1 or 2, filters = { myActions, whatHappened } }
		Blizzard_CombatLog_Filters = all -- luacheck: ignore 111
		pcall(ns.CombatTextFixFilterAtLogout)
		ns.combatTextBlocked = nil
		return "saved=" .. (NAMES[all.currentFilter] or tostring(all.currentFilter))
	end,
	pins = {
		-- (Left as the player had it, unless our numbers are on to need it.)
		{ "saved=what-happened", "saved=what-happened" },
		{ "saved=my-actions", "saved=my-actions" },
		-- (Our numbers on and not held back: set to one that sends your hits.)
		{ "page=on numbers=on blocked=no saved=what-happened", "saved=my-actions" },
	},
})
