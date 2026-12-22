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


-- Can ONE dot explain what was heard? (2026-12-22: the grid is 12 units, a dot is heard within 15.)
assert(ns.MinimapCopyOneDisc, "the one-dot test isn't there")
local function Pass(dots, ox, oy)
	local heard, quiet = {}, {}
	for gx = -36, 36, 12 do
		for gy = -36, 36, 12 do
			local x, y, hit = gx + ox, gy + oy, false
			for _, d in ipairs(dots) do
				if (x - d[1]) ^ 2 + (y - d[2]) ^ 2 <= 225 then hit = true end
			end
			local list = hit and heard or quiet
			list[#list + 1] = { x = x, y = y }
		end
	end
	return heard, quiet
end
local function Passes(dots, shifts)
	local heard, quiet = {}, {}
	for _, s in ipairs(shifts) do
		local h, q = Pass(dots, s[1], s[2])
		for _, p in ipairs(h) do heard[#heard + 1] = p end
		for _, p in ipairs(q) do quiet[#quiet + 1] = p end
	end
	return heard, quiet
end
local halfStep = { { 0, 0 }, { 6, 6 }, { 6, 0 }, { 0, 6 } }
local lone = true
for _, at in ipairs({ { 0.5, 0.5 }, { 3, 4 }, { 5.5, 1 }, { -4, 5 }, { 2, -5.5 } }) do
	local h, q = Pass({ at }, 0, 0)
	if not ns.MinimapCopyOneDisc(h, q, 15, 2) then lone = false end
	h, q = Passes({ at }, halfStep)
	if not ns.MinimapCopyOneDisc(h, q, 15, 2) then lone = false end
end
Check("a lone dot is never called two (5 places, one pass and four)", lone)
local h, q = Pass({ { -13, 0 }, { 13, 0 } }, 0.5, 0.5)
Check("a pair 26 apart is two, from one pass", not ns.MinimapCopyOneDisc(h, q, 15, 2))
h, q = Passes({ { -5, 0 }, { 5, 0 } }, halfStep)
Check("a pair 10 apart is two, from four shifted passes", not ns.MinimapCopyOneDisc(h, q, 15, 2))
h, q = Pass({ { 0, 0 }, { 0, 0 } }, 1, 1)
Check("two dots on the same spot look like one", ns.MinimapCopyOneDisc(h, q, 15, 2))
Check("nothing heard: nothing to explain", ns.MinimapCopyOneDisc({}, {}, 15, 2))

-- Which dots explain the points: Centers, and the whole Gather with its ring of passes (2026-12-22).
assert(ns.MinimapCopyCenters, "the centres aren't there")
local function Near(c, x, y, within) return math.abs(c.x - x) <= within and math.abs(c.y - y) <= within end
local function Sorted(list) table.sort(list, function(a, b) return a.x < b.x end) return list end
local hh, qq = Passes({ { -5, 0 }, { 5, 0 } }, halfStep)
local cs = Sorted(ns.MinimapCopyCenters(hh, qq, 15, 2, 2, 0))
Check("a pair 10 apart comes back as two dots", #cs == 2)
Check("and each is near its dot (within 5)", #cs == 2 and Near(cs[1], -5, 0, 5) and Near(cs[2], 5, 0, 5))
hh, qq = Passes({ { 3, 4 } }, halfStep)
cs = ns.MinimapCopyCenters(hh, qq, 15, 2, 2, 0)
Check("a lone dot comes back as one, near its place", #cs == 1 and Near(cs[1], 3, 4, 4))
hh, qq = Passes({ { -24, 0 }, { 0, 0 }, { 24, 0 } }, halfStep)
local three = ns.MinimapCopyCenters(hh, qq, 15, 2, 2, 0)
Check("three dots in a row come back as three", #three == 3)

-- Gather: the game's view and the minimap's size as a plain 1:1 (1 yard a unit), a pair heard over four passes.
rawset(C_Minimap, "GetViewRadius", function() return 100 end)
rawset(Minimap, "GetWidth", function() return 200 end)
rawset(_G, "UnitPosition", function() return 0, 0 end)
local function GatherPass(dots, shift)
	local heardList, probedList = {}, {}
	for gx = -36, 36, 12 do
		for gy = -36, 36, 12 do
			local x, y = gx + shift[1], gy + shift[2]
			local hit = false
			for _, d in ipairs(dots) do
				if (x - d[1]) ^ 2 + (y - d[2]) ^ 2 <= 225 then hit = true end
			end
			-- (a point's n is north, w is west: w = -x)
			probedList[#probedList + 1] = { n = y, w = -x, px = x, py = y }
			if hit then heardList[#heardList + 1] = { n = y, w = -x, px = x, py = y, node = true } end
		end
	end
	return heardList, probedList
end
ns.NodeHearRadius = function() return 15 end
local lastDots
for k, shift in ipairs(halfStep) do
	local hl, pl = GatherPass({ { -5, 0 }, { 5, 0 } }, shift)
	local ringSize
	lastDots, ringSize = ns.MinimapCopyGatherTest(hl, pl, k == 1)
	if k == 1 then Check("the first pass is in the ring", ringSize == 1) end
end
Check("a pair 10 apart over four passes: two dots drawn", #lastDots == 2)
Check("both flagged as one of a split pair", lastDots[1].split == true and lastDots[2].split == true)
local ah, ap = GatherPass({ { 2, 3 } }, halfStep[1])
local alone = ns.MinimapCopyGatherTest(ah, ap, true)
Check("a single dot heard once is one dot", #alone == 1)

-- A quest dot beside a split pair of nodes stays (2026-12-22): only node dots are replaced.
do
	for k, shift in ipairs(halfStep) do
		local hl, pl = GatherPass({ { -8, 0 }, { 8, 0 } }, shift)
		-- (a quest dot heard at one point 25 from the pair's far dot, past the merge, within reach of its points: not a node)
		hl[#hl + 1] = { n = 0, w = -33, px = 33, py = 0, text = "quest" }
		pl[#pl + 1] = { n = 0, w = -33, px = 33, py = 0 }
		if k == 4 then
			local dots = ns.MinimapCopyGatherTest(hl, pl, false)
			local quest = 0
			for _, d in ipairs(dots) do if d.text == "quest" and not d.node then quest = quest + 1 end end
			Check("the quest dot beside the pair is still drawn", quest == 1)
		else
			ns.MinimapCopyGatherTest(hl, pl, k == 1)
		end
	end
end
