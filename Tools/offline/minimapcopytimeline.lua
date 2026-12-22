-- The copy scan's timeline (Dev/MinimapCopy.lua, 2026-12-22): which dots a whole pass lost, which are
-- new, their age in passes, and the recorder's tail:
--   python -I Tools/offline/run.py Tools/offline/minimapcopytimeline.lua [forever|retail] < /dev/null
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")

local function Check(name, ok)
	assert(ok, "FAIL " .. name)
	print("PASS " .. name)
end

assert(ns.MinimapCopyCompare, "the compare isn't there")
-- Two dots known (one 100 yd from the player, one 10 yd), a pass hears the first again plus a new one.
local old = { { n = 100, w = 0, age = 3 }, { n = 10, w = 0, age = 1 } }
local new = { { n = 101, w = 1 }, { n = -50, w = 40 } }
local lost, inView, gained = ns.MinimapCopyCompare(old, new, 10, 0, 0, 150)
Check("the dot heard again keeps counting its age", new[1].age == 4)
Check("a new dot starts at one pass and counts as gained", new[2].age == 1 and gained == 1)
Check("the dot not heard is lost, and is in view (10 yd of a 150 yd view)", #lost == 1 and inView == 1
	and lost[1]:find("IN VIEW", 1, true) ~= nil and lost[1]:find("seen 1 pass", 1, true) ~= nil)
-- One far out (past 80% of the view) isn't counted as lost in view; no position: none counted.
local far = { { n = 140, w = 0, age = 2 } }
local _, farView = ns.MinimapCopyCompare(far, {}, 10, 0, 0, 150)
Check("a dot lost near the rim is not counted in view", farView == 0)
local _, noPlace = ns.MinimapCopyCompare(far, {}, 10, nil, nil, 150)
Check("with no position nothing is counted in view", noPlace == 0)
-- The recorder: off by default, one table on, nil off, the tail empty when off.
Check("the timeline is off until a test turns it on", ns.MinimapCopyTimeline() == nil)
Check("off: the tail is empty", #ns.MinimapCopyTimelineTail(10) == 0)
local t = ns.MinimapCopyTimeline(true)
Check("on: it counts from zero", t and t.passes == 0 and t.dropped == 0 and #t.events == 0)
ns.MinimapCopyTimeline(false)
Check("off again", ns.MinimapCopyTimeline() == nil)

-- A pass isn't started with a window under the pointer (it would be cut at once, after turning Track
-- Quest POIs off and on, qc94d): the world and the minimap's own parts are not windows.
local focus
ns.MouseFocus = function() return focus end
focus = nil
Check("no focus: not on a window", ns.MinimapCopyOnWindow() == false)
focus = WorldFrame
Check("the world: not on a window", ns.MinimapCopyOnWindow() == false)
focus = Minimap
Check("the minimap: not on a window", ns.MinimapCopyOnWindow() == false)
focus = CreateFrame("Frame", nil, Minimap)
Check("a child of the minimap: not on a window", ns.MinimapCopyOnWindow() == false)
focus = CreateFrame("Frame", nil, UIParent)
Check("a frame of the UI: on a window", ns.MinimapCopyOnWindow() == true)

-- A cluster of heard points is one dot when its points are within two hearing radii, two dots when not (2026-12-22).
assert(ns.MinimapCopySplit, "the split isn't there")
local one = { n = 0, w = 0, count = 3, node = true, pts = { { n = -10, w = 0 }, { n = 12, w = 0 }, { n = 0, w = 8 } } }
Check("points 22 yd apart with a 15 yd radius: one dot", #ns.MinimapCopySplit(one, 15) == 1)
local two = { n = 0, w = 0, count = 4, node = true, result = "r", pts = { { n = -20, w = 0 }, { n = 22, w = 0 }, { n = 0, w = 3 }, { n = 5, w = 1 } } }
local pieces = ns.MinimapCopySplit(two, 15)
Check("points 42 yd apart with a 15 yd radius: two dots", #pieces == 2)
Check("each dot sits one radius in from its own far edge", math.abs(pieces[1].n - -5) < 0.01 and math.abs(pieces[2].n - 7) < 0.01)
Check("the pieces keep what the cluster was heard as", pieces[1].node == true and pieces[2].result == "r" and pieces[1].split == true)
Check("a single point or no points is left alone", #ns.MinimapCopySplit({ n = 1, w = 1, count = 1, pts = { { n = 1, w = 1 } } }, 15) == 1
	and #ns.MinimapCopySplit({ n = 1, w = 1, count = 1 }, 15) == 1)

