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
local function NotIgnoring() return false end
local function Ignoring() return true end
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
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
