-- Shared settings: a row's own Opacity while hidden (rowHiddenAlpha) taken from an import
-- or a backup only as numbers (Profiles/Profiles.lua: ns.KnownProfileSetting,
-- ns.ProfileTableShaped; the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-10-import-row-alpha.md):
--   python -I Tools/offline/run.py Tools/offline/importrowalphamatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/importrowalphamatrix.lua forever --base <ref>
-- Each cell: a list from a shared string, its entries' kind; taken or refused (the
-- whole list, as for the other lists). A row's value that isn't a number reached
-- ns.RowHiddenAlpha and errored at every fade of that row (checkup 2026-12-09, 3495379e).
-- The control: the other row lists (frameRules, rowFollow) as before.
-- luacheck: push ignore 111 112 113
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local VALUES = {
	empty = function() return {} end,
	numbers = function() return { chat = 0, mainbar = 0.3, minimap = 1 } end,
	string = function() return { chat = "0.3" } end,
	table = function() return { chat = { 0.3 } } end,
	boolean = function() return { chat = true } end,
	mixed = function() return { chat = 0.2, mainbar = "x" } end,
}
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "import-row-alpha",
	fixed = { client = client },
	dims = {
		{ "key", { "rowHiddenAlpha", "frameRules", "rowFollow" } },
		{ "entries", { "empty", "numbers", "string", "table", "boolean", "mixed" } },
	},
	cell = function(c)
		return ns.KnownProfileSetting(c.key, VALUES[c.entries]()) and "taken" or "refused"
	end,
	pins = {
		{ "", "taken" },
		{ "key=rowHiddenAlpha entries=string", "refused" },
		{ "key=rowHiddenAlpha entries=table", "refused" },
		{ "key=rowHiddenAlpha entries=boolean", "refused" },
		{ "key=rowHiddenAlpha entries=mixed", "refused" },
	},
})
-- luacheck: pop
