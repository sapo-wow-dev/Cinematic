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
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
