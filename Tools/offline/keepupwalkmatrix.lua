-- A frame a file keeps up by a state of its own (ns.KEEP_UP: the stopwatch
-- counting, Whisper Messenger's icon) comes up and goes on the very pass its
-- change wakes (fix card Tools/audits/2026-12-28-keep-up-walk.md; the audit
-- kit's matrix, Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/keepupwalkmatrix.lua [forever|retail] < /dev/null
-- A partial walk (tickTables.DirtyWalk) left it standing till the next whole
-- one. Each cell: the frame's target before the change and on the pass after
-- it. kind: one with a keep-up, or none. change: its state turned on, or off.
-- whole: the last whole walk just before the change, or long ago. cine:
-- CineMode on or off. row: never up by itself, or Always.
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local client = arg and arg[1] or "forever"
local now = 100
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return now end
	GetCursorPosition = function() return 900, 100 end
	IsMouselooking = function() return false end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	GetMouseFoci = function() return { WorldFrame } end
	GetMouseFocus = function() return WorldFrame end
	ChatEdit_GetActiveWindow = function() return nil end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
end)
local db = ns.db
db.handleFrames = true
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.SpellbookOpen = function() return false end
for _, list in ipairs({ "cineShow", "combatShow", "quietShow", "camShow", "enemyShow", "friendlyShow",
	"bgShow", "worldShow", "cityShow", "groupShow", "instanceShow" }) do
	db[list] = db[list] or {}
	for _, key in ipairs({ "mainbar", "bottomleft", "bar6" }) do db[list][key] = false end
end
wipe(ns.managed)
local entries = {}
for i, name in ipairs({ "MultiBarBottomLeft", "MultiBar5" }) do
	local frame = CreateFrame("Frame", nil, UIParent)
	frame.IsVisible = function() return true end
	frame.IsMouseOver = function() return false end
	frame.GetRect = function() return 50, 50, 10, 10 end
	entries[i] = { frame = frame, name = name, group = "bars", alpha = 1 }
	ns.managed[i] = entries[i]
	ns.KEEP_UP[name] = nil
end
local kept = false
ns.KEEP_UP.MultiBar5 = function() if kept then return "kept" end end
local ENTRY = { keepup = entries[2], none = entries[1] }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "keepup-walk",
	fixed = { client = client },
	dims = {
		{ "kind", { "keepup", "none" } },
		{ "change", { "on", "off" } },
		{ "whole", { "justbefore", "longago" } },
		{ "cine", { "on", "off" } },
		{ "row", { "never", "always" } },
	},
	cell = function(c)
		local cine = c.cine == "on"
		kept = c.change == "off"
		db.cineShow.bottomleft, db.cineShow.bar6 = c.row == "always", c.row == "always"
		if ns.BumpSettings then ns.BumpSettings() end
		if ns.ForgetCombatShown then ns.ForgetCombatShown() end
		now = now + 100
		-- (Settled: the fades done, each pass far enough from the last to be whole.)
		for _ = 1, 20 do now = now + 2.5 ns.UpdateFrames(cine, 2.5) end
		local entry = ENTRY[c.kind]
		local was = (entry.alpha or 1) > 0.5 and "up" or "down"
		now = now + (c.whole == "justbefore" and 0.5 or 3)
		kept = not kept
		ns.UpdateFrames(cine, 0.05)
		-- (Its target, by which way the alpha moves: two short steps more.)
		local a = entry.alpha or 1
		now = now + 0.05
		ns.UpdateFrames(cine, 0.05)
		local b = entry.alpha or 1
		local is = b > a and "up" or b < a and "down" or (b > 0.5 and "up" or "down")
		return was .. ">" .. is
	end,
	pins = {
		{ "", "down>down" },
		{ "kind=keepup change=on", "down>up" },
		{ "kind=keepup change=off", "up>down" },
		{ "row=always", "up>up" },
		{ "cine=off", "up>up" },
	},
})
-- luacheck: pop
