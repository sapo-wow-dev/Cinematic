-- The controller's focus counts as the mouse on a frame (Frames.lua ns.PadFocusFrame, 2026-12-19: view
-- buffs left them faded):
--   python -I Tools/offline/run.py Tools/offline/padfocushover.lua [forever|retail] < /dev/null
-- The quest tracker as the frame. Gamepad UI on or off, the focus in it, in another frame or nowhere, the
-- mouse away: its row up, or not. Then Show on mouseover off and its group Off (as a mouse: not up), the
-- focus leaving (down after the hold), and the watch waking the pass as the focus comes and goes.
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local client = arg and arg[1] or "forever"
local now, padOn, focused = 100, false, nil
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	GetCursorPosition = function() return 900, 100 end
	IsMouselooking = function() return false end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	GetMouseFoci = function() return {} end
	ChatEdit_GetActiveWindow = function() return nil end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
end)
-- luacheck: pop
_G.InputUtil = { IsGamepadUIEnabled = function() return padOn end }
_G.SmartNavigation = { GetActiveFrame = function() return focused end }
local db = ns.db
db.handleFrames, db.mouseover, db.mouseoverHold = true, true, 3
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end

local tracker = _G.ObjectiveTrackerFrame or CreateFrame("Frame", "ObjectiveTrackerFrame", UIParent)
tracker.IsVisible = function() return true end
tracker.IsShown = tracker.IsVisible
tracker.IsMouseOver = function() return false end
local found = false
for _, entry in ipairs(ns.managed) do found = found or entry.frame == tracker end
if not found then
	ns.managed[#ns.managed + 1] = { frame = tracker, name = "ObjectiveTrackerFrame", group = "quests", alpha = 0 }
end

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local function Up()
	for _ = 1, 3 do
		now = now + 0.1
		ns.UpdateFrames(true, 0.1)
	end
	return (ns.HoverRowsNow()).quests and true or false
end
local function Groups(off)
	db.hoverGroups = { { name = "A", members = { "quests" }, triggers = {}, off = off or nil } }
	db.hoverGroups = ns.CopyHoverGroups()
end

local other = CreateFrame("Frame", nil, UIParent)
-- Focus gone and any hold run out (it counts from the first pass without it, as for the mouse).
local function Settle()
	focused = nil
	now = now + 300
	Up()
	now = now + 10
end
Groups()
for _, pad in ipairs({ true, false }) do
	for _, where in ipairs({ "tracker", "other", "none" }) do
		Settle()
		padOn, focused = pad, (where == "tracker" and tracker) or (where == "other" and other) or nil
		local want = client == "forever" and pad and where == "tracker"
		Check(Up() == want, ("gamepad %s, focus %s: tracker %s"):format(pad and "on" or "off", where,
			want and "up" or "not up"))
	end
end

padOn, focused = true, tracker
now = now + 300
db.mouseover = false
Check(not Up(), "Show on mouseover off: not up, as for the mouse")
db.mouseover = true
now = now + 300
Groups(true)
Check(not Up(), "its group Off: not up, as for the mouse")
Groups()

if client == "forever" then
	now = now + 300
	Up()
	focused = nil
	now = now + 0.1
	ns.UpdateFrames(true, 0.1)
	now = now + 10
	Check(not Up(), "focus gone, past the hold: down again")
	ns.FramesWatch() -- (the first look: seen, no wake)
	ns.FramesWatch()
	focused = tracker
	Check(ns.FramesWatch() ~= nil, "focus arriving wakes the pass")
	focused = nil
	Check(ns.FramesWatch() ~= nil, "focus leaving wakes the pass")
end

print(failed == 0 and "PASS padfocushover" or ("FAIL padfocushover: " .. failed))
os.exit(failed == 0 and 0 or 1)
