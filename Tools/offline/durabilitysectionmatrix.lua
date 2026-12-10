-- Menus & Info's Show in switch over the damaged gear figure, every state (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-10-durability-section-gate.md):
--   python -I Tools/offline/run.py Tools/offline/durabilitysectionmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/durabilitysectionmatrix.lua forever --base <ref>
-- The figure's fade group (misc, DurabilityFrame) next to a neighbor in the
-- same section (micro, the micro menu), with the Game Frames switch
-- (handleFrames) and Menus & Info's Show in switch (showInInterface) on or
-- off. Each cell: whether CineMode handles the group (ns.GroupHandled) or lets
-- it go. The rule (page switch gates all): a section switched off lets every
-- row in it go, the figure as the micro menu.
-- (Before the fix the durability row, a row since 2026-12-10, had no groups:
-- the section map filed it under "durability", the figure's group misc
-- under none, so it stayed handled with the section off.)
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "durability-section",
	fixed = { client = client },
	dims = {
		{ "group", { "misc", "micro" } },
		{ "gameFrames", { "on", "off" } },
		{ "section", { "on", "off" } },
	},
	cell = function(c)
		db.handleFrames = c.gameFrames == "on"
		db.showInInterface = c.section == "on"
		local out = ns.GroupHandled(c.group) and "handled" or "let go"
		db.handleFrames, db.showInInterface = true, true
		return out
	end,
	pins = {
		{ "", "let go" },
		{ "gameFrames=on section=on", "handled" },
	},
})
