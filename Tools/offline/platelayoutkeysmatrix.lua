-- Plate Layout: the arrow keys (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-11-25-plate-layout-keys.md):
--   python -I Tools/offline/run.py Tools/offline/platelayoutkeysmatrix.lua < /dev/null
--   python -I Tools/audit.py diff Tools/offline/platelayoutkeysmatrix.lua forever --base <ref>
-- The level box picked on the Layout tab, the keys taken; then a key with the
-- mouse over the preview or away.
-- Each cell: the level box's left / right, whether the key went on to the game,
-- and whether the keyboard is still held. Every key but an arrow always goes
-- on to the game (the first build took every key in the game, 2026-11-25).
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
	name = "platelayout-keys",
	fixed = { client = "forever" },
	dims = { { "mouse", { "preview", "away" } }, { "key", { "RIGHT", "W" } } },
	cell = function(c)
		if not page then error("no Layout tab in this code") end -- (v2.1.34 had none: old code errors, a NOTE. OK'd by the user 2026-11-26)
		ns.db.plateLayout = true
		ns.db.plateLayoutData = { all = { parts = {} } }
		page.Edit("all")
		local keys = page.keys
		local passed, held = nil, false
		keys.SetPropagateKeyboardInput = function(_, on) passed = on end
		keys.EnableKeyboard = function(_, on) held = on and true or false end
		page.holder.IsVisible = function() return true end
		page.holder.IsMouseOver = function() return c.mouse == "preview" end
		page.Select("level")
		local onKey = keys:GetScript("OnKeyDown")
		if not onKey then return "no keys" end
		onKey(keys, c.key)
		local p = ns.db.plateLayoutData.all.parts.level
		return ("x=%s passed=%s held=%s"):format(tostring(p and p.x or 0), tostring(passed), tostring(held))
	end,
	pins = {
		-- What's right (the audit, 2026-11-25): the arrows nudge from the preview; any
		-- other key goes on to the game; away, every key goes on (the keyboard kept for Escape, which goes back a view).
		{ "mouse=preview key=RIGHT", "x=1 passed=false held=true" },
		{ "mouse=away key=RIGHT", "x=0 passed=true held=true" },
		{ "mouse=preview key=W", "x=0 passed=true held=true" },
		{ "mouse=away key=W", "x=0 passed=true held=true" },
	},
})
