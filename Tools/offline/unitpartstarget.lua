-- Unit frame parts on UNIT_TARGET (Frames.lua), offline:
--   python -I Tools/offline/run.py Tools/offline/unitpartstarget.lua [forever|retail] < /dev/null
-- /perf 2026-12-05 q0b0c: the mob turning to you as a fight starts
-- (UNIT_TARGET) applied every unit frame's parts in the fight's first frame,
-- 0.94 ms. Now: none in that frame, one the next however many came, none if
-- a whole apply ran since (a target change in the same frame); old
-- (ns.perfOld.partsTargetNow): one each, at once. PLAYER_TARGET_CHANGED at
-- once, and a fight's end on the next frame, as before. PASS or FAIL.
local client = arg and arg[1] or "forever"
local timers = {}
-- luacheck: push ignore 111 112 113 121 122 212
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
end)
-- luacheck: pop
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
-- (The next frame: every timer set so far runs; one of the addon's own that
-- errors here is left be.)
local function NextFrame()
	local due = timers
	timers = {}
	for _, fn in ipairs(due) do pcall(fn) end
end
NextFrame()
local applies = 0
local apply = ns.ApplyUnitFrameParts
ns.ApplyUnitFrameParts = function(...)
	applies = applies + 1
	return apply(...)
end
local function Frame(events, old)
	ns.perfOld = old and { partsTargetNow = true } or nil
	NextFrame()
	applies = 0
	for _, e in ipairs(events) do wow.Fire(e[1], e[2]) end
	local inFrame = applies
	NextFrame()
	local after = applies - inFrame
	NextFrame()
	ns.perfOld = nil
	return inFrame, after
end

local a, b = Frame({ { "UNIT_TARGET", "target" } })
Check(a == 0 and b == 1, ("the mob turning to you: none in that frame, one the next (%d, %d)"):format(a, b))
a, b = Frame({ { "UNIT_TARGET", "target" }, { "UNIT_TARGET", "focus" }, { "UNIT_TARGET", "target" } })
Check(a == 0 and b == 1, ("three in one frame: one apply the next (%d, %d)"):format(a, b))
a, b = Frame({ { "UNIT_TARGET", "target" }, { "PLAYER_TARGET_CHANGED" } })
Check(a == 1 and b == 0, ("with a target change in the same frame: its apply at once, none the next (%d, %d)")
	:format(a, b))
a, b = Frame({ { "PLAYER_TARGET_CHANGED" } })
Check(a == 1 and b == 0, ("a target change alone: at once, as before (%d, %d)"):format(a, b))
a, b = Frame({ { "PLAYER_REGEN_ENABLED" } })
Check(a == 0 and b == 1, ("a fight's end: the next frame, as before (%d, %d)"):format(a, b))
a, b = Frame({ { "UNIT_TARGET", "target" }, { "UNIT_TARGET", "focus" } }, true)
Check(a == 2 and b == 0, ("old (partsTargetNow): one each, at once (%d, %d)"):format(a, b))
-- (Queued again after its frame: the next UNIT_TARGET queues anew.)
a, b = Frame({ { "UNIT_TARGET", "target" } })
Check(a == 0 and b == 1, ("again later: queued anew (%d, %d)"):format(a, b))
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
