-- The mouse leaving a row with nothing faded (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-12-hover-leave-all-up.md):
--   python -I Tools/offline/run.py Tools/offline/hoverleavematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/hoverleavematrix.lua forever --base <ref>
-- The time a row stays up counts from the first frames pass that sees the mouse
-- off it (735f9a88), so the mouse leaving must bring that pass at once. The hover
-- probe (ns.HoverProbe) says whether it does. It answered no with every frame
-- up, so the time started at the next timed pass, up to 5 s late.
-- Each cell: the probe's answer as the mouse moves.
-- mouse: leaves the tracker it was on at the last pass; stays on it; comes
-- onto it; is never near it. faded: whether any frame is faded below full.
-- parts: a unit frame part hidden. page: Show on mouseover on or off.
-- The rule: leaving always brings the pass (its time starts then); coming on
-- does only where the mouse could bring something up; no move on or off a
-- frame, or the page off, never does.
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local client = arg and arg[1] or "forever"
local now, cx = 100, 900
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	GetCursorPosition = function() return cx, 100 end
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
local db = ns.db
db.handleFrames, db.mouseover, db.mouseoverHold = true, true, 3
db.hoverGroups = { { name = "A", members = { "quests", "minimap" }, triggers = {} } }
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end

-- The tracker, with one section under the cursor at x 50 to 250.
local tracker = ObjectiveTrackerFrame or CreateFrame("Frame", "ObjectiveTrackerFrame", UIParent)
local function Place(frame)
	frame.IsVisible = function() return true end
	frame.IsShown = frame.IsVisible
	frame.GetRect = function() return 50, 50, 200, 400 end
	frame.GetLeft, frame.GetBottom = function() return 50 end, function() return 50 end
	frame.GetRight, frame.GetTop = function() return 250 end, function() return 450 end
	frame.GetEffectiveScale = function() return 1 end
	frame.IsMouseOver = function() return cx >= 50 and cx <= 250 end
end
Place(tracker)
local section = CreateFrame("Frame", nil, tracker)
Place(section)
tracker.GetChildren = function() return section end
-- (The tracker alone: any other frame's answer is nothing to do with it.)
local entry
for _, each in ipairs(ns.managed) do
	if each.frame == tracker then entry = each end
end
wipe(ns.managed)
ns.managed[1] = entry or { frame = tracker, name = "ObjectiveTrackerFrame", group = "quests", alpha = 1 }
ns.managedVersion = (ns.managedVersion or 0) + 1

local faded, parts = 0, false
ns.FadedEntryCount = function() return faded end
ns.AnyUnitPartHidden = function() return parts end

local FROM = { leaves = 100, stays = 100, comes = 900, away = 900 }
local TO = { leaves = 900, stays = 100, comes = 100, away = 900 }
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "hover-leave",
	fixed = { client = client },
	dims = {
		{ "mouse", { "leaves", "stays", "comes", "away" } },
		{ "faded", { "some", "none" } },
		{ "parts", { "yes", "no" } },
		{ "page", { "on", "off" } },
	},
	cell = function(c)
		-- (Away long enough that no earlier cell's hold is left.)
		db.mouseover, cx, now = true, 900, now + 300
		for _ = 1, 3 do
			now = now + 0.1
			ns.UpdateFrames(true, 0.1)
		end
		db.mouseover, cx = c.page == "on", FROM[c.mouse]
		for _ = 1, 3 do
			now = now + 0.1
			ns.UpdateFrames(true, 0.1)
		end
		faded, parts, cx, now = c.faded == "some" and 1 or 0, c.parts == "yes", TO[c.mouse], now + 0.1
		return ns.HoverProbe() and "pass" or "no pass"
	end,
	pins = {
		{ "", "no pass" },
		{ "mouse=leaves page=on", "pass" },
		{ "mouse=comes page=on faded=some", "pass" },
		{ "mouse=comes page=on parts=yes", "pass" },
	},
})
-- luacheck: pop
