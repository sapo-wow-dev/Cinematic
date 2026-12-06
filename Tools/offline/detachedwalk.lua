-- The detached parts walk (FadeDetached.lua WalkRoot), offline, Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/detachedwalk.lua [forever|retail] < /dev/null
-- A faded root with a wide row of children (the main action bar's ~100
-- buttons) and a deep chain, regions on each; parts ignoring their parent's
-- alpha at depths 1 to 5 (the walk goes 4 deep). Checks: the parts it takes
-- (1-4 deep, a region one too; not 5 deep, not one that follows its parent),
-- the garbage of a walk (2026-11-30: each frame's children and regions copied
-- into two new tables, ~36 KB a walk in game), and the time of 200 walks.
-- PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client)
-- luacheck: pop
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
-- (Game calls a walk makes, counted: /perf 2026-12-05, ~5-6 a part asked
-- in the old order, ns.perfOld.detachedOrder.)
local calls = { forbidden = 0, ignoring = 0, parent = 0 }
local function NotIgnoring() calls.ignoring = calls.ignoring + 1 return false end
local function Ignoring() calls.ignoring = calls.ignoring + 1 return true end
local function NotForbidden() calls.forbidden = calls.forbidden + 1 return false end
local alpha = 0.5
local root = wow.CreateFrame("Frame", nil, UIParent)
rawset(root, "GetEffectiveAlpha", function() return alpha end)
rawset(root, "IsIgnoringParentAlpha", NotIgnoring)
rawset(root, "SetAlpha", function() end)
local writes = {}
local function Node(parent, name, ignoring, region)
	local f = region and parent:CreateTexture() or wow.CreateFrame("Frame", nil, parent)
	rawset(f, "IsIgnoringParentAlpha", ignoring and Ignoring or NotIgnoring)
	rawset(f, "GetName", function() return name end)
	rawset(f, "IsForbidden", NotForbidden)
	local GetParent = f.GetParent
	rawset(f, "GetParent", function(self) calls.parent = calls.parent + 1 return GetParent(self) end)
	rawset(f, "SetAlpha", function() writes[name] = (writes[name] or 0) + 1 end)
	-- (As in game: it fades with the root unless it ignores its parent.)
	rawset(f, "GetEffectiveAlpha", function() return ignoring and 1 or alpha end)
	return f
end
-- (A wide row: 100 buttons, 3 regions each; one of them ignores, 1 deep.)
for i = 1, 100 do
	local button = Node(root, "button" .. i, i == 50)
	for r = 1, 3 do Node(button, "button" .. i .. "art" .. r, false, true) end
end
-- (A chain 1..5 deep, each with an ignoring child, and an ignoring region at 2.)
local at = root
for depth = 1, 5 do
	at = Node(at, "chain" .. depth, false)
	Node(at, "part" .. (depth + 1), true)
	if depth == 1 then Node(at, "region2", true, true) end
end
ns.SyncDetached(root)
local took = {}
for name in pairs(writes) do took[#took + 1] = name end
table.sort(took)
-- (button50 1 deep; part2..part4 at 2..4 deep, region2 at 2; part5's at 5
-- and part6's at 6: past the walk's 4.)
Check(table.concat(took, " ") == "button50 part2 part3 part4 region2",
	"the parts taken: 1-4 deep and a region, none deeper: " .. table.concat(took, " "))
-- Garbage and time: the root up, then down (a fresh walk each time).
local function Walk()
	alpha = 1
	ns.SyncDetached(root)
	alpha = 0.5
	ns.SyncDetached(root)
end
for _ = 1, 5 do Walk() end
collectgarbage("collect")
collectgarbage("stop")
local before = collectgarbage("count")
for _ = 1, 20 do Walk() end
local kb = (collectgarbage("count") - before) / 20
collectgarbage("restart")
print(("KB %.2f a walk"):format(kb))
Check(kb < 2, ("a walk makes %.2f KB (each frame's lists not copied)"):format(kb))
local t0 = os.clock()
for _ = 1, 200 do Walk() end
print(("TIME %.0f ms for 200 walks"):format((os.clock() - t0) * 1000))
-- Old order against new: the same parts taken, fewer game calls a walk.
local function Took()
	for k in pairs(writes) do writes[k] = nil end
	Walk()
	local names = {}
	for name in pairs(writes) do names[#names + 1] = name end
	table.sort(names)
	return table.concat(names, " ")
end
local function Calls(old)
	ns.perfOld = ns.perfOld or {}
	ns.perfOld.detachedOrder = old or nil
	Took()
	calls.forbidden, calls.ignoring, calls.parent = 0, 0, 0
	local names = Took()
	local n = calls.forbidden + calls.ignoring + calls.parent
	print(("CALLS %s: %d forbidden, %d ignoring, %d parent = %d a walk"):format(old and "old" or "new",
		calls.forbidden, calls.ignoring, calls.parent, n))
	return names, n
end
local oldNames, oldCalls = Calls(true)
local newNames, newCalls = Calls(false)
ns.perfOld.detachedOrder = nil
Check(oldNames == newNames and newNames ~= "", "the same parts taken old and new: " .. newNames)
Check(newCalls * 2 < oldCalls, ("game calls a walk %d -> %d (under half)"):format(oldCalls, newCalls))
local t1 = os.clock()
ns.perfOld.detachedOrder = true
for _ = 1, 200 do Walk() end
local oldMs = (os.clock() - t1) * 1000
ns.perfOld.detachedOrder = nil
t1 = os.clock()
for _ = 1, 200 do Walk() end
print(("TIME old %.0f ms, new %.0f ms for 200 walks"):format(oldMs, (os.clock() - t1) * 1000))
-- A root inside a root (MinimapCluster over Minimap, both rows of the minimap
-- group, faded in that order): each part walked once a fade, not twice. The
-- inner one's part taken by the outer's walk alone too (its row not set), and
-- given back as the outer comes up (/perf 2026-12-05 walkreal: ~4.5 ms in one
-- frame as the minimap faded). ns.perfOld.detachedKids: the old way.
local cluster = Node(UIParent, "cluster", false)
local minimap = Node(cluster, "minimap", false)
local pinAsks = 0
local function PinAsk() pinAsks = pinAsks + 1 return false end
for i = 1, 300 do
	local pin = Node(minimap, "pin" .. i, false)
	rawset(pin, "IsIgnoringParentAlpha", PinAsk)
end
local loosePin = Node(minimap, "loosepin", true)
local function Fade(to, rows)
	alpha = to
	for _, row in ipairs(rows) do ns.SyncDetached(row) end
end
local function Asks(old)
	ns.perfOld = ns.perfOld or {}
	ns.perfOld.detachedKids = old or nil
	Fade(1, { cluster, minimap })
	Fade(0.5, { cluster, minimap }) -- (first time: both known as roots after)
	Fade(1, { cluster, minimap })
	pinAsks, writes.loosepin = 0, nil
	Fade(0.5, { cluster, minimap })
	local asks, took = pinAsks, writes.loosepin
	Fade(1, { cluster, minimap })
	ns.perfOld.detachedKids = nil
	return asks, took
end
local oldAsks, oldTook = Asks(true)
local newAsks, newTook = Asks(false)
print(("ASKS a fade of the minimap's 300 pins: old %d, new %d"):format(oldAsks, newAsks))
Check(oldAsks == 600, ("old: each pin asked twice a fade (%d)"):format(oldAsks))
Check(newAsks == 300, ("new: each pin asked once a fade (%d)"):format(newAsks))
Check(oldTook ~= nil and newTook ~= nil, "the loose pin taken old and new")
-- (The outer's row alone faded and brought up: the inner root's part taken
-- and given back all the same.)
Fade(0.5, { cluster })
local downWrites = writes.loosepin or 0
Check(downWrites > 0 and loosePin:GetAlpha() ~= nil, "the outer row alone faded: the loose pin taken")
local lastSet
rawset(loosePin, "SetAlpha", function(_, a) lastSet = a writes.loosepin = (writes.loosepin or 0) + 1 end)
Fade(1, { cluster })
Check(lastSet == 1, ("the outer row alone up: the loose pin given back its own alpha (%s)"):format(tostring(lastSet)))
-- The walk split over frames (2026-12-05 walkreal: the minimap's 1543 parts,
-- 4.4 ms in one walk). A root with 1543 pins, the loose one last, on a pretend
-- clock (each look at the time 0.05 ms on): the walk stops at its 1.5 ms a
-- frame and goes on in the next frames from where it was; the loose pin taken
-- once it's done, the same as the whole walk takes; a pin's frame gone
-- forbidden mid-walk left alone. And a frame's 1543 children read 16 at a
-- time: the walk timed new against old (ns.perfOld.detachedSplit).
-- luacheck: push ignore 121 122
local bigmap = Node(UIParent, "bigmap", false)
for i = 1, 1543 do Node(bigmap, "bigpin" .. i, false) end
Node(bigmap, "bigloose", true)
local walkerFrame
for _, frame in ipairs(wow.frames) do
	if rawget(frame, "timedDrain") then walkerFrame = frame end
end
local clock, frameTime = 0, 1000
local realStop, realTime = debugprofilestop, GetTime
debugprofilestop = function() clock = clock + 0.05 return clock end
GetTime = function() return frameTime end
alpha = 1
ns.SyncDetached(bigmap)
writes.bigloose = nil
alpha = 0.5
ns.SyncDetached(bigmap) -- (its first slice, inline)
local afterFirst = writes.bigloose
local frames = 1
while walkerFrame and walkerFrame:GetScript("OnUpdate") and frames < 50 do
	frameTime = frameTime + 0.02
	frames = frames + 1
	walkerFrame:GetScript("OnUpdate")(walkerFrame, 0.02)
end
print(("SPLIT the 1543 pins' walk over %d frames"):format(frames))
Check(walkerFrame ~= nil, "the walker's frame found")
Check(afterFirst == nil, "the first frame stopped at its budget, the loose pin not reached yet")
Check(frames >= 2 and frames < 50, ("the walk went on over the next frames and ended (%d frames)"):format(frames))
Check((writes.bigloose or 0) > 0, "the loose pin taken once the walk was done")
-- (Mid-walk, a pin's frame refusing our code: not gone into after the pause.
-- Its own root, the pin after 300 others (its turn after the pause), each
-- look at the time 0.5 ms on: a pause in the 300's loop.)
local deepmap = Node(UIParent, "deepmap", false)
for i = 1, 300 do Node(deepmap, "deepmappin" .. i, false) end
local deepPin = Node(deepmap, "deeppin", false)
Node(deepPin, "deeploose", true)
local refusing = false
rawset(deepPin, "IsForbidden", function() return refusing end)
local step = 0.5
debugprofilestop = function() clock = clock + step return clock end
local function DeepFade(refuse)
	alpha = 1
	ns.SyncDetached(deepmap)
	writes.deeploose = nil
	alpha = 0.5
	ns.SyncDetached(deepmap)
	local paused = walkerFrame:GetScript("OnUpdate") ~= nil
	refusing = refuse
	local n = 0
	while walkerFrame:GetScript("OnUpdate") and n < 50 do
		frameTime = frameTime + 0.02
		n = n + 1
		walkerFrame:GetScript("OnUpdate")(walkerFrame, 0.02)
	end
	refusing = false
	alpha = 1
	ns.SyncDetached(deepmap)
	return paused, writes.deeploose
end
local paused, tookRefusing = DeepFade(true)
Check(paused, "the deep root's walk paused in its first frame")
Check(tookRefusing == nil, "a frame refusing our code since the pause: its parts left alone")
local _, tookReachable = DeepFade(false)
Check((tookReachable or 0) > 0, "reachable all along: its loose part taken (so the check above says something)")
-- A fade's first step (0.97, as a fight's start or the Calm Timer's end fade
-- frames out): nothing walked in that frame, the walker set going; the next
-- frames take the same parts as a drop to 0.5 does (inline). Old
-- (ns.perfOld.detachedNow): taken in that frame. /perf 2026-12-05: ~1 ms of
-- the fight's first frame.
-- (A root never walked before each time: one walked keeps its last list,
-- set again at once as it goes down.)
step = 0.001
local function FreshRoot(tag)
	local fresh = Node(UIParent, "fresh" .. tag, false)
	for i = 1, 40 do Node(fresh, "fpin" .. i, i == 20) end
	local chain = Node(fresh, "fchain", false)
	Node(chain, "fpart2", true)
	Node(chain, "fregion2", true, true)
	return fresh
end
local function FirstStep(old, tag)
	ns.perfOld = old and { detachedNow = true } or nil
	local fresh = FreshRoot(tag)
	alpha = 1
	ns.SyncDetached(fresh)
	frameTime = frameTime + 0.02
	for k in pairs(writes) do writes[k] = nil end
	alpha = 0.97
	ns.SyncDetached(fresh)
	local inline = {}
	for name in pairs(writes) do inline[#inline + 1] = name end
	local set = walkerFrame:GetScript("OnUpdate") ~= nil
	-- (Its OnUpdate later in the same frame: still nothing, the budget's spent.)
	if set then walkerFrame:GetScript("OnUpdate")(walkerFrame, 0) end
	local sameFrame = next(writes) == nil
	local n = 0
	while walkerFrame:GetScript("OnUpdate") and n < 50 do
		frameTime = frameTime + 0.02
		n = n + 1
		walkerFrame:GetScript("OnUpdate")(walkerFrame, 0.02)
	end
	local names = {}
	for name in pairs(writes) do names[#names + 1] = name end
	table.sort(names)
	ns.perfOld = nil
	return #inline, set, sameFrame, n, table.concat(names, " ")
end
local newInline, newSet, newSame, newFrames, firstTook = FirstStep(false, "new")
Check(newInline == 0 and newSet and newSame, ("first step at 0.97: nothing walked that frame (%d parts set), the walker "
	.. "set going, nothing in its own run that frame either"):format(newInline))
Check(newFrames >= 1 and firstTook == "fpart2 fpin20 fregion2", ("the next frame on: its parts taken (%s, %d frames)")
	:format(firstTook, newFrames))
local oldInline, _, _, _, oldFirstTook = FirstStep(true, "old")
Check(oldInline > 0 and oldFirstTook == firstTook, ("old (detachedNow): taken in that frame (%d parts set), the same parts")
	:format(oldInline))
-- (Straight to 0 (or under 0.9): in that frame, as before.)
local zeroRoot = FreshRoot("zero")
alpha = 1
ns.SyncDetached(zeroRoot)
frameTime = frameTime + 0.02
for k in pairs(writes) do writes[k] = nil end
alpha = 0
ns.SyncDetached(zeroRoot)
Check(writes.fpin20 ~= nil, "straight to 0: its parts taken in that frame")
alpha = 1
debugprofilestop, GetTime = realStop, realTime
local function BigWalk(old)
	ns.perfOld = old and { detachedSplit = true } or nil
	local t = os.clock()
	for _ = 1, 20 do
		alpha = 0.5
		ns.SyncDetached(bigmap)
		while walkerFrame:GetScript("OnUpdate") do
			frameTime = frameTime + 0.02
			walkerFrame:GetScript("OnUpdate")(walkerFrame, 0.02)
		end
		alpha = 1
		ns.SyncDetached(bigmap)
	end
	ns.perfOld = nil
	return (os.clock() - t) * 1000 / 20
end
-- (The parts the split walk goes over: the same as the whole one, deep and
-- wide trees both. qd6ff: a stack of all of a frame's children first went
-- over 3044 of the minimap's parts, the whole walk 1366.)
for _, each in ipairs({ { "the wide row and chain", root }, { "1543 pins", bigmap }, { "the deep root", deepmap } }) do
	local wholeVisited, wholeFound = ns.DetachedWalkBench(each[2])
	local splitVisited, splitFound = ns.DetachedWalkBench(each[2], true)
	Check(wholeVisited == splitVisited and wholeFound == splitFound, ("%s: the split walk visits %d parts, finds %d "
		.. "(whole: %d, %d)"):format(each[1], splitVisited, splitFound, wholeVisited, wholeFound))
end
-- (Over MAX_NODES: pins with regions and children of their own, so the cap
-- stops the walk going into them partway, both walks at the same pin.)
local capped = Node(UIParent, "capped", false)
for i = 1, 400 do
	local pin = Node(capped, "cappin" .. i, false)
	Node(pin, "cappin" .. i .. "art", false, true)
	Node(pin, "cappin" .. i .. "child", false)
end
local wholeVisited = ns.DetachedWalkBench(capped)
local splitVisited = ns.DetachedWalkBench(capped, true)
Check(wholeVisited == splitVisited and wholeVisited < 1200, ("over the cap: the split walk visits %d parts (whole: %d, "
	.. "of 1200)"):format(splitVisited, wholeVisited))
local wholeMs, splitMs = BigWalk(true), BigWalk(false)
print(("TIME the 1543 pins' walk: old %.2f ms, new %.2f ms (all its frames together)"):format(wholeMs, splitMs))
Check(splitMs < wholeMs, ("the walk in all no slower: %.2f -> %.2f ms"):format(wholeMs, splitMs))
-- luacheck: pop
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
