-- Cost of the hover pass's per-group work (offline, Lua 5.1; one run):
--   python -I Tools/offline/run.py Tools/offline/hoverworksbench.lua < /dev/null
-- Audit 2026-12-17: ns.HoverGroupWorks for every group once a pass (what the
-- old `group.when ~= offWhen` was), ns.HoverRowBlocked for a hovered frame.
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	GetTime = function() return 100 end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
end)
-- luacheck: pop
local groups = ns.GetHoverGroups()
local N = 20000
collectgarbage() collectgarbage("stop")
local m0, t0 = collectgarbage("count"), os.clock()
for _ = 1, N do
	for _, group in ipairs(groups) do ns.HoverGroupWorks(group, false) end
end
local t1, m1 = os.clock(), collectgarbage("count")
print(("HoverGroupWorks: %d groups x %d passes: %.2f us a pass, %.1f KB garbage in all"):format(#groups, N,
	(t1 - t0) / N * 1e6, m1 - m0))
m0, t0 = collectgarbage("count"), os.clock()
for _ = 1, N do ns.HoverRowBlocked("quests") end
t1, m1 = os.clock(), collectgarbage("count")
print(("HoverRowBlocked: %.2f us a ask, %.1f KB garbage in all"):format((t1 - t0) / N * 1e6, m1 - m0))
-- Not Always: a rule in every group (the slow way: the facts too).
for _, group in ipairs(groups) do ns.db.frameRules[ns.HoverGroupRowKey(group)] = "not combat" end
m0, t0 = collectgarbage("count"), os.clock()
for _ = 1, N do
	for _, group in ipairs(groups) do ns.HoverGroupWorks(group, false) end
end
t1, m1 = os.clock(), collectgarbage("count")
print(("with a rule in each group: %.2f us a pass, %.1f KB garbage in all"):format((t1 - t0) / N * 1e6, m1 - m0))
