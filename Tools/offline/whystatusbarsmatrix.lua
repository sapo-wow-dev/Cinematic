-- Which Show in row Inspect (/cine why) explains the XP and reputation bars by (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-29-why-gamepad-status-bars.md, B204):
--   python -I Tools/offline/run.py Tools/offline/whystatusbarsmatrix.lua [forever|retail] < /dev/null
-- frame: the bars' two slots, and frames with one row; pad: gamepad mode; main: the bar in the first slot (the other
-- one is in the second). Each cell: the row, and the page its line opens. Right: the row the frames pass goes by.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local F = dofile("Tools/style-lab/frames.lua")
local pad = false
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	C_GamePad = C_GamePad or {}
	local Was = GetCVarBool
	GetCVarBool = function(name, ...) if name == "GamePadEnable" then return pad end return Was(name, ...) end
end)
StatusTrackingBarInfo = { BarsEnum = { None = -1, Reputation = 1, Experience = 4 } }
GamepadMainActionBarFrame = CreateFrame("Frame", nil, UIParent)
GamepadMainActionBarFrame.IsShown = function() return pad end
MainStatusTrackingBarContainer = CreateFrame("Frame", nil, UIParent)
SecondaryStatusTrackingBarContainer = CreateFrame("Frame", nil, UIParent)
local why = ns.why
local Matrix = dofile("Tools/offline/matrix.lua")
local cells = Matrix.Run({
	name = "why-status-bars",
	fixed = { client = client },
	dims = {
		{ "frame", { "CinematicStatusSlot1", "CinematicStatusSlot2", "PlayerFrame", "BagsBar" } },
		{ "pad", { "off", "on" } },
		{ "main", { "xp", "rep" } },
	},
	cell = function(c)
		pad = c.pad == "on"
		assert(ns.IsGamePadOn() == pad, "gamepad mode not as asked")
		MainStatusTrackingBarContainer.shownBarIndex = c.main == "xp" and 4 or 1
		SecondaryStatusTrackingBarContainer.shownBarIndex = c.main == "xp" and 1 or 4
		ns.StatusBars.Sort()
		local entry = { frame = CreateFrame("Frame", nil, UIParent), name = c.frame, group = "none" }
		local item, key = why.RowItem(entry), why.RowKey(entry)
		assert(not item or item.key == key, "RowItem and RowKey differ")
		return key .. " @" .. tostring(why.FramePage(key))
	end,
	expect = function(c)
		local slot = c.frame:match("Slot(%d)")
		if not slot then return c.frame == "PlayerFrame" and "player @HUD:units" or "bags @HUD:interface" end
		local kind = (slot == "1") == (c.main == "xp") and "xp" or "rep"
		if client == "forever" and c.pad == "on" then return "gamepad" .. kind .. " @Gamepad" end
		return kind .. " @HUD:interface"
	end,
})
os.exit((cells.fails or 0) == 0 and 0 or 1)
-- luacheck: pop
