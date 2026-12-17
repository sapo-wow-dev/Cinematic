-- A Hover Group's own Stays after mouseover (group.stay; the audit kit's
-- matrix, Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/hoverstaymatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/hoverstaymatrix.lua forever --base <ref>
-- The mouse rests on the quest tracker, then leaves: how long each row is
-- held, the fade out counted (seconds, to the nearest half). The tracker is in
-- group A with the minimap's row (a), and with setup=shared in group B with the
-- bags' row too (b, on the page's 3 seconds).
-- stay: A's own time: none (the page's), 0, 10 or 40. where: CineMode, a
-- flight camera playing, or the flight ending a second after the mouse left.
-- a group: on; off; in fights only (not now); or the page switched off.
-- pace: the passes while the mouse rests, quick (each 0.1 s) or calm (one, then
-- none for 1.2 s till the mouse leaves: Core.lua's whole passes come up to 5 s
-- apart). The time counts from the mouse leaving: it counted from the last
-- pass, so 3 and 8 seconds were 1.2 s short in game (run qdd9f, 2026-12-12).
-- The rule (the user, 2026-12-12): a group stays its own time, all the way
-- left the page's; a frame in two groups stays for the longer, each group's
-- others for their own; a camera mode lets all go at once; a group left out
-- changes nothing. stay=none must be as it was before this came in.
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local client = arg and arg[1] or "forever"
local now, cx = 100, 100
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
local found = false
for _, entry in ipairs(ns.managed) do found = found or entry.frame == tracker end
if not found then
	ns.managed[#ns.managed + 1] = { frame = tracker, name = "ObjectiveTrackerFrame", group = "quests", alpha = 0 }
end

local STEP = 0.1
local function Pass()
	now = now + STEP
	ns.UpdateFrames(true, STEP)
	return (ns.HoverRowsNow())
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "hover-stay",
	fixed = { client = client },
	dims = {
		{ "stay", { "none", "0", "10", "40" } },
		{ "setup", { "alone", "shared" } },
		{ "where", { "cine", "flight", "flightends" } },
		{ "group", { "on", "off", "fights", "pageoff" } },
		{ "pace", { "quick", "calm" } },
	},
	cell = function(c)
		now, cx = now + 300, 900
		ns.activeCam = nil
		db.mouseover = true
		local groups = { { name = "A", members = { "quests", "minimap" }, triggers = {}, stay = tonumber(c.stay),
			off = c.group == "off" or nil, when = c.group == "fights" and "combat" or nil } }
		-- (In fights only: the old When "Only in combat" (the code before 2026-12-17
		-- reads it) and its Show in rule, what it became (the code after reads it).)
		db.frameRules = { ["hover:A"] = c.group == "fights" and "combat" or nil }
		if c.setup == "shared" then
			groups[2] = { name = "B", members = { "quests", "bags" }, triggers = {} }
		end
		db.hoverGroups = groups
		-- (As the page's next edit leaves them: the copy must keep the time.)
		db.hoverGroups = ns.CopyHoverGroups()
		for _ = 1, 4 do Pass() end
		db.mouseover = c.group ~= "pageoff"
		if c.where ~= "cine" then ns.activeCam = "flight" end
		cx = 100
		-- (Resting on it a while, past any hold: up the whole time.)
		local rested = true
		for i = 1, 80 do
			local rows = Pass()
			if i > 4 and not rows.quests then rested = false end
		end
		if c.pace == "calm" then now = now + 1.2 end
		cx = 900
		local left, last = now, {}
		for i = 1, 900 do
			if c.where == "flightends" and i == 10 then ns.activeCam = nil end
			local any = false
			for row in pairs(Pass()) do last[row], any = now - left, true end
			-- (All down a while after the flight's end: none can come back.)
			if not any and i > 40 then break end
		end
		ns.activeCam, db.mouseover = nil, true
		local function Held(row)
			local at = last[row]
			-- (A pass after it, and the fade out: gone this long after the mouse left.)
			return at and ("%g"):format(math.floor((at + ns.FadeOutTime()) * 2 + 0.5) / 2) or "0"
		end
		return ("rest=%s tracker=%s a=%s b=%s"):format(rested and "up" or "down", Held("quests"), Held("minimap"), Held("bags"))
	end,
	pins = {
		{ "setup=alone where=cine", "rest=up tracker=3 a=3 b=0" },
		{ "setup=shared where=cine", "rest=up tracker=3 a=3 b=3" },
		{ "stay=0 setup=alone where=cine", "rest=up tracker=0 a=0 b=0" },
		{ "stay=0 setup=shared where=cine", "rest=up tracker=3 a=0 b=3" },
		{ "stay=10 setup=alone where=cine", "rest=up tracker=10 a=10 b=0" },
		{ "stay=10 setup=shared where=cine", "rest=up tracker=10 a=10 b=3" },
		{ "stay=40 setup=alone where=cine", "rest=up tracker=40 a=40 b=0" },
		{ "stay=40 setup=shared where=cine", "rest=up tracker=40 a=40 b=3" },
		-- (A left out: the tracker on the page's time, the minimap not at all.)
		-- (Turned Off, its frames no longer come up under the mouse (audit
		-- 2026-12-17): the tracker only alone in it comes up no more, in
		-- group B too it still does, by B.)
		{ "group=off setup=alone", "rest=down tracker=0 a=0 b=0" },
		{ "group=off setup=shared where=cine", "rest=up tracker=3 a=0 b=3" },
		{ "group=fights setup=alone where=cine", "rest=up tracker=3 a=0 b=0" },
		{ "group=fights setup=shared where=cine", "rest=up tracker=3 a=0 b=3" },
		-- (A camera mode: all at once, and no coming back as it ends.)
		{ "where=flight", "rest=up tracker=0 a=0 b=0" },
		{ "where=flightends", "rest=up tracker=0 a=0 b=0" },
		{ "group=off setup=alone where=flight", "rest=down tracker=0 a=0 b=0" },
		{ "group=off setup=alone where=flightends", "rest=down tracker=0 a=0 b=0" },
		{ "group=pageoff", "rest=down tracker=0 a=0 b=0" },
	},
})
-- luacheck: pop
