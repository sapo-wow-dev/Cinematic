-- The rescan's per-part timing (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/scanpartcount.lua < /dev/null
-- ns.BuildManagedListStep, while ns.profiling is on, counts each part's time
-- ("scan part us: <part>", microseconds) and runs ("scan part runs: <part>"),
-- so a recording says which part of the 5-second rescan is the slow one in the
-- game (Tools/tests/ownsync.md, run 8). With the profiler off it counts nothing.
-- Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1])
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local counts = {}
ns.ProfileCount = function(name, n) counts[name] = (counts[name] or 0) + (n or 1) end

local function Round()
	local steps = 0
	repeat
		steps = steps + 1
	until ns.BuildManagedListStep() or steps > 200
	return steps
end

ns.profiling = false
Round()
local any = false
for _ in pairs(counts) do any = true end
Check("profiler off: nothing counted", not any)

ns.profiling = true
local steps = Round()
local runs, us = 0, 0
local names = 0
for name, n in pairs(counts) do
	if name:find("^scan part runs: ") then runs = runs + n names = names + 1 end
	if name:find("^scan part us: ") then us = us + n end
end
Check("profiler on: every step of the round counted once", runs == steps, ("%d runs, %d steps"):format(runs, steps))
Check("profiler on: the parts are named", names >= 5, names)
Check("profiler on: a time per part (never negative)", us >= 0, us)
Check("profiler on: the named frames part is there", counts["scan part runs: named frames"] == 1)
Check("profiler on: the last part (buff collapse or the parents check) is there",
	(counts["scan part runs: buff collapse"] or 0) + (counts["scan part runs: parents check (RecomputeNesting)"] or 0) == 1)

print(fails == 0 and "scanpartcount: all PASS" or ("scanpartcount: %d FAIL"):format(fails))
os.exit(fails == 0 and 0 or 1)
