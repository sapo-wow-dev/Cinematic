-- Hidden frames and clicks, as a state matrix (the audit kit, offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/clickthroughmatrix.lua [forever|retail]
-- 2026-12-17: a frame hidden or fading in takes no clicks, in every group (was: the
-- action bars only, at alpha 0). Cells: group x how far the fade is x Opacity while
-- hidden x Edit Mode; the outcome is whether the frame's own clicks are on. Runs on the
-- old code too (audit.py diff): only ns.UpdateEntryClicks(entry, alpha) and entry fields
-- the old code has. Its twin with the walk's cap, regions, fights and timers is
-- Tools/offline/clickthrough.lua.
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local now, editing = 100, false
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	EditModeManagerFrame = { IsEditModeActive = function() return editing end }
end)
ns.Reachable = function(frame) return type(frame) == "table" end
-- luacheck: pop

local Frame = {}
Frame.__index = Frame
function Frame:IsMouseClickEnabled() return self.clicks end
function Frame:SetMouseClickEnabled(on) self.clicks = on and true or false end
function Frame:GetChildren() return unpack(self.kids) end
function Frame:GetNumChildren() return #self.kids end
function Frame:IsForbidden() return false end
local function New()
	return setmetatable({ clicks = true, kids = {} }, Frame)
end

-- How far each fade is: alpha, and the alpha it fades to.
local STATES = {
	hidden = { 0, 0 }, fadingout = { 0.6, 0 }, fadingin = { 0.3, 1 }, hoverin = { 0.3, 1 }, arrived = { 0.5, 0.5 }, full = { 1, 1 },
}

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "click-through",
	fixed = { client = client },
	dims = {
		{ "group", { "bars", "sidebars", "quests", "buffs", "chat", "player", "cooldowns" } },
		{ "fade", { "hidden", "fadingout", "fadingin", "hoverin", "arrived", "full" } },
		{ "faint", { "no", "yes" } },
		{ "editmode", { "off", "on" } },
	},
	cell = function(c)
		now = now + 1
		editing = c.editmode == "on"
		local frame = New()
		frame.kids[1] = New()
		local alpha, target = STATES[c.fade][1], STATES[c.fade][2]
		local entry = { frame = frame, group = c.group, name = "M_" .. c.group, alpha = alpha, dirtyTarget = target,
			hoverUp = c.fade == "hoverin" or nil } -- (the mouse on it, coming up: B93)
		-- (Opacity while hidden: drawn from its floor up, as SetEntryAlpha passes it.)
		local drawn = alpha
		if c.faint == "yes" then
			entry.hiddenFloor = 0.3
			drawn = 0.3 + 0.7 * alpha
		end
		ns.UpdateEntryClicks(entry, drawn)
		return (frame.clicks and frame.kids[1].clicks) and "clicks on" or "clicks off"
	end,
	-- What's right: off while hidden or on its way (fading in, or out to hidden), with
	-- no faint look and no Edit Mode; on otherwise. The bars' own old answer for the
	-- same cells is what audit.py diff compares.
	expect = function(c)
		if c.editmode == "on" or c.faint == "yes" or c.fade == "arrived" or c.fade == "full" or c.fade == "hoverin" then return "clicks on" end
		return "clicks off"
	end,
})
