-- Plate Layout: a kind's own layout as it starts (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-11-25-plate-layout-kind-copy.md):
--   python -I Tools/offline/run.py Tools/offline/platelayoutkindmatrix.lua < /dev/null
--   python -I Tools/audit.py diff Tools/offline/platelayoutkindmatrix.lua forever --base <ref>
-- The Layout tab with Layout for on Hostile: All plates' layout empty or with
-- the level box 10 right and Balanced; then crowd control nudged 1 right with
-- the arrow key, or nothing. Each cell: what Hostile's plates get
-- (ns.PlateLayoutFor): a whole layout of its own or not, the level box's and crowd control's
-- left / right, its center.
-- (Since the plate is the menu, 2026-12: on Nameplates > Style's page, a part opened, platepage_drive.lua.)
-- luacheck: ignore 111 112 113 121 122 212 431
local parts = dofile("Tools/offline/gameplate_parts.lua")(function() end)
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	issecretvalue = function() return false end
	parts.Install()
end)
local page = dofile("Tools/offline/platepage_drive.lua")(ns)
IsShiftKeyDown = function() return false end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "platelayout-kindcopy",
	fixed = { client = "forever" },
	dims = { { "all", { "empty", "levelRight" } }, { "action", { "nudge", "none" } } },
	cell = function(c)
		if not page then error("no Layout tab in this code") end -- (v2.1.34 had none: old code errors, a NOTE. OK'd by the user 2026-11-26)
		ns.db.plateLayout = true
		ns.db.plateLayoutData = c.all == "levelRight" and { all = { center = "balanced", parts = { level = { x = 10 } } } }
			or nil
		page.Edit("all")
		page.Edit("hostile")
		if c.action == "nudge" then
			page.Select("crowd")
			local keys = page.keys
			keys.SetPropagateKeyboardInput = function() end
			keys.EnableKeyboard = function() end
			page.holder.IsMouseOver = function() return true end
			page.holder.IsVisible = function() return true end
			local onKey = keys:GetScript("OnKeyDown")
			if onKey then onKey(keys, "RIGHT") end
		end
		local data = ns.db.plateLayoutData or {}
		local hostile = type(data.hostile) == "table" and data.hostile or {}
		local got = ns.PlateLayoutFor("hostile") or {}
		local p = got.parts or {}
		return ("own=%s level=%s crowd=%s center=%s"):format(tostring(hostile.own and true or false),
			tostring(p.level and p.level.x or 0), tostring(p.crowd and p.crowd.x or 0), tostring(got.center or "bar"))
	end,
	pins = {
		-- What's right: Hostile takes All plates' layout, and only what's moved for it is its own.
		{ "all=empty action=nudge", "own=true level=0 crowd=1 center=bar" },
		{ "all=empty action=none", "own=false level=0 crowd=0 center=bar" },
		{ "all=levelRight action=nudge", "own=true level=10 crowd=1 center=balanced" },
		{ "all=levelRight action=none", "own=false level=10 crowd=0 center=balanced" },
	},
})
