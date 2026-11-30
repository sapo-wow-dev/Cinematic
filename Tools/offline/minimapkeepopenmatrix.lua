-- The Minimap's switches, every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-11-30-minimap-keep-open-tab.md):
--   python -I Tools/offline/run.py Tools/offline/minimapkeepopenmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/minimapkeepopenmatrix.lua --base <ref>
-- The Minimap icon's Show switch (showInMinimap), Show Advanced's
-- (handleMinimap) and Keep Open's (minimapKeepOpen), each on or off. Each
-- cell: whether Keep Open and Show Advanced are on as the frames read them
-- (ns.PageOn walks every switch above). The rule (the user, 2026-11-30: "Yes,
-- move it"): Keep Open is a tab inside Show Advanced, so Show Advanced off
-- stops it too (memory page-switch-gates-all, tab-is-container). Before, the
-- two were side by side under Show (2026-11-17).

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "minimap-keep-open",
	fixed = { client = client },
	dims = {
		{ "show", { "on", "off" } },
		{ "advanced", { "on", "off" } },
		{ "keep", { "on", "off" } },
	},
	cell = function(c)
		db.handleFrames = true -- (the Interface hub's switch, above them all: on)
		db.showInMinimap = c.show == "on"
		db.handleMinimap = c.advanced == "on"
		db.minimapKeepOpen = c.keep == "on"
		return ("advanced=%s keepOpen=%s"):format(ns.PageOn("handleMinimap") and "on" or "off",
			ns.PageOn("minimapKeepOpen") and "on" or "off")
	end,
	pins = {
		{ "", "advanced=off keepOpen=off" },
		{ "show=on advanced=on", "advanced=on keepOpen=off" },
		{ "show=on advanced=on keep=on", "advanced=on keepOpen=on" },
	},
})
