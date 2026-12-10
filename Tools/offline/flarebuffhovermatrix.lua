-- FlareUI's buffs hovered while faded (Frames.lua: ns.IsEntryHovered's rect case;
-- Support/FlareUI.lua: ns.HOVER_ICONS; the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-10-flare-buff-hover.md):
--   python -I Tools/offline/run.py Tools/offline/flarebuffhovermatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/flarebuffhovermatrix.lua forever --base <ref>
-- Its holder is as big as Max Buffs' whole grid; the icons the game's flow container
-- draws never take the mouse while faded (run qd39c), so the holder's rect counted:
-- the empty part of the grid too (checkup 2026-12-10, e07546cc).
-- Dims: where the mouse is (on an icon, between two, on the grid's empty part, off the
-- grid); the icons (shown, made but none shown, none to read); the frame the game says
-- is under the mouse (the world, another frame).
-- What's right: on or near a shown icon (the buffs' hover pad) counts; the empty
-- grid doesn't once a shown icon can be read; with no icon to read, the grid's rect
-- as before; another frame on top always wins.
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local cx, cy = 0, 0
local now = 100
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() now = now + 0.01 return now end
	GetCursorPosition = function() return cx, cy end
	InCombatLockdown = function() return false end
end)
local function Make(name, parent, rect, mouse)
	local frame = CreateFrame("Frame", name, parent or UIParent)
	frame:Show()
	frame.shownHere = true
	frame.GetRect = function() return rect[1], rect[2], rect[3], rect[4] end
	frame.GetEffectiveScale = function() return 1 end
	frame.IsVisible = function(self) return self.shownHere end
	frame.IsMouseEnabled = function() return mouse end
	frame.IsForbidden = function() return false end
	frame.IsMouseOver = function(_, top, bottom, left, right)
		return cx >= rect[1] + (left or 0) and cx <= rect[1] + rect[3] + (right or 0)
			and cy >= rect[2] + (bottom or 0) and cy <= rect[2] + rect[4] + (top or 0)
	end
	return frame
end
local focus = WorldFrame
rawset(_G, "GetMouseFoci", function() return { focus } end)
rawset(_G, "GetMouseFocus", function() return focus end)
rawset(_G, "FlareUI_TrackerItem1", false)
wow.Fire("ADDON_LOADED", "FlareUI")
-- The grid: 400 x 80; two icons at its top left.
local holder = Make("FlareUI_Buffs", UIParent, { 1000, 700, 400, 80 }, false)
local container = Make(nil, holder, { 1000, 700, 400, 80 }, false)
local icons = { Make(nil, container, { 1000, 748, 32, 32 }, false), Make(nil, container, { 1040, 748, 32, 32 }, false) }
local other = Make("CineTestOnTop", UIParent, { 900, 600, 800, 400 }, true)
local entry = { frame = holder, name = "FlareUI_Buffs", group = "buffs", alpha = 0 }
local SPOT = { icon = { 1010, 760 }, gap = { 1036, 760 }, empty = { 1300, 710 }, off = { 1500, 760 } }
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "flare-buff-hover",
	fixed = { client = client },
	dims = {
		{ "mouse", { "icon", "gap", "empty", "off" } },
		{ "icons", { "shown", "hidden", "none" } },
		{ "focus", { "world", "other" } },
	},
	cell = function(c)
		holder.container = c.icons ~= "none" and container or nil
		for _, icon in ipairs(icons) do icon.shownHere = c.icons == "shown" end
		focus = c.focus == "world" and WorldFrame or other
		cx, cy = SPOT[c.mouse][1], SPOT[c.mouse][2]
		return ns.IsEntryHovered(entry) and "hovered" or "not"
	end,
	pins = {
		{ "", "not" },
		{ "mouse=icon focus=world", "hovered" },
		{ "mouse=gap focus=world", "hovered" },
		{ "mouse=empty icons=hidden focus=world", "hovered" },
		{ "mouse=empty icons=none focus=world", "hovered" },
	},
})
-- luacheck: pop
