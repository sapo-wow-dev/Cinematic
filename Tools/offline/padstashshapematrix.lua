-- Shared settings: the other input's kept values (padStash) taken from an import or a
-- backup only in the shape the gamepad UI's swap reads (Profiles/Profiles.lua:
-- ns.KnownProfileSetting, ns.ProfileTableShaped; the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-10-pad-stash-shape.md):
--   python -I Tools/offline/run.py Tools/offline/padstashshapematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/padstashshapematrix.lua forever --base <ref>
-- Each cell: a padStash from a shared string, one part of it of the wrong kind; taken
-- or refused (the whole list, as for the other lists). A side's rows or a row list that
-- isn't a table made the swap (ns.PadValuesSwap's Put) error at load and at every switch
-- of WoW Forever's gamepad UI; a value of the wrong kind was written live (checkup
-- 2026-12-10, 45a891a4). The control: the stash as Take makes it, and empty.
-- luacheck: push ignore 111 112 113
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local function Side()
	return { rows = { combatShow = { player = false, prd = true }, enemyShow = { player = true } },
		keys = { shoulderCamFrames = true, prHealthPlayer = 1 } }
end
local STASHES = {
	empty = function() return {} end,
	good = function() return { mouse = Side() } end,
	both = function() return { mouse = Side(), pad = Side() } end,
	side = function() return { mouse = 5 } end,
	rows = function() local s = Side() s.rows = "x" return { pad = s } end,
	list = function() local s = Side() s.rows.combatShow = 5 return { mouse = s } end,
	row = function() local s = Side() s.rows.enemyShow.prd = "up" return { mouse = s } end,
	keys = function() local s = Side() s.keys = 3 return { pad = s } end,
	value = function() local s = Side() s.keys.prHealthPlayer = { 1 } return { mouse = s } end,
}
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "pad-stash-shape",
	fixed = { client = client },
	dims = {
		{ "stash", { "empty", "good", "both", "side", "rows", "list", "row", "keys", "value" } },
	},
	cell = function(c)
		return ns.KnownProfileSetting("padStash", STASHES[c.stash]()) and "taken" or "refused"
	end,
	pins = {
		{ "", "refused" },
		{ "stash=empty", "taken" },
		{ "stash=good", "taken" },
		{ "stash=both", "taken" },
	},
})
-- luacheck: pop
