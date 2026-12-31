-- EllesmereUI's aura bars hovered while faded (Support/EllesmereUI.lua: ns.HOVER_BY_RECT), and no copy of a
-- buff drawn while an addon hides the game's buff frame (Frames.lua: ns.BuffRowHidden, ns.MirrorBuffs):
--   python -I Tools/offline/run.py Tools/offline/euiaurahover.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/euiaurahover.lua forever --base <ref>
-- Run qcfad (2026-12-31, Forever): its icons' IsVisible is secret out of a fight too, so the icon check never
-- found one under the mouse (B333); and a copy of a buff with a timer standing still over its bar (B334).
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local cx, cy, now = 0, 0, 100
local SECRET = {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() now = now + 0.01 return now end
	GetCursorPosition = function() return cx, cy end
	InCombatLockdown = function() return false end
	issecretvalue = function(value) return rawequal(value, SECRET) end
end)
local function Make(name, parent, rect, visible)
	local frame = CreateFrame("Frame", name, parent or UIParent)
	frame:Show()
	frame.visibleHere = visible
	frame.GetRect = function() return rect[1], rect[2], rect[3], rect[4] end
	frame.GetEffectiveScale = function() return 1 end
	frame.IsVisible = function(self) return self.visibleHere end
	frame.IsMouseEnabled = function() return true end
	frame.IsMouseMotionEnabled = function() return true end
	frame.IsForbidden = function() return false end
	frame.IsMouseOver = function(_, top, bottom, left, right)
		return cx >= rect[1] + (left or 0) and cx <= rect[1] + rect[3] + (right or 0)
			and cy >= rect[2] + (bottom or 0) and cy <= rect[2] + rect[4] + (top or 0)
	end
	return frame
end
local focus = nil
rawset(_G, "GetMouseFoci", function() return { focus } end)
rawset(_G, "GetMouseFocus", function() return focus end)
wow.Fire("ADDON_LOADED", "EllesmereUIUnitFrames")
local other = Make("CineTestOnTop", UIParent, { 900, 600, 800, 400 }, true)
local bars = {}
for _, part in ipairs({ "Buffs", "Debuffs", "CustomBuff1", "CustomDebuff20" }) do
	local bar = Make("EllesmereUIPlayerAuraBars_" .. part, UIParent, { 1000, 700, 400, 80 }, true)
	local container = Make(nil, bar, { 1000, 700, 400, 80 }, SECRET)
	bars[part] = { bar = bar, icon = Make(nil, container, { 1000, 748, 32, 32 }, SECRET) }
end
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "eui-aura-hover",
	fixed = { client = client },
	dims = {
		{ "bar", { "Buffs", "Debuffs", "CustomBuff1", "CustomDebuff20" } },
		{ "mouse", { "icon", "off" } },
		{ "focus", { "world", "other" } },
	},
	cell = function(c)
		focus = c.focus == "other" and other or nil
		cx, cy = c.mouse == "icon" and 1010 or 1500, 760
		local bar = bars[c.bar].bar
		return ns.IsEntryHovered({ frame = bar, name = bar:GetName(), group = "buffs", alpha = 0 }) and "hovered" or "not"
	end,
	pins = { { "", "not" }, { "mouse=icon focus=world", "hovered" } },
})
-- The game's buff frame: in view, hidden by an addon, or not told (a fight).
local row = Make("CineTestBuffFrame", UIParent, { 0, 0, 200, 40 }, true)
row.GetEffectiveAlpha = function() return 1 end
UIParent.GetEffectiveAlpha = function() return 1 end
rawset(_G, "BuffFrame", row)
local button = Make(nil, row, { 0, 0, 30, 40 }, true)
Matrix.Run({
	name = "buff-copies-hidden-row",
	fixed = { client = client },
	dims = { { "row", { "shown", "hidden", "secret" } }, { "as", { "drawn", "after" } } },
	cell = function(c)
		local visible = c.row == "shown"
		if c.row == "secret" then visible = SECRET end
		-- (after: hidden once the copy is up already, before the next pass.)
		row.visibleHere = c.as == "after" or visible
		ns.MirrorBuffs({ button }, { { button = button, level = 1 } })
		row.visibleHere = visible
		local holder = ns.buffMirrorHolder
		if not (holder and holder:IsShown()) then return "none" end
		local alpha = 1
		holder.SetAlpha = function(_, value) alpha = value end
		holder:GetScript("OnUpdate")(holder, 0.016)
		return alpha > 0 and "copy" or "none"
	end,
	pins = { { "", "copy" }, { "row=hidden", "none" } },
})
-- luacheck: pop
