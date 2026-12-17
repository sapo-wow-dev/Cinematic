-- The field alarm (B79 post-mortem), offline, Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/slowstepalarm.lua [forever|retail] < /dev/null
-- A tick step over 16 ms is logged ("cpu": slow step: <name> took N ms (managed
-- frames, added frames)), once per step, again only when twice as slow, at most 3
-- lines a step, not while logging in; a fast step logs nothing, and a step that
-- errors still reports its error. The clock is stubbed. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client)
-- luacheck: pop
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local Step = ns.RunStep
Check(type(Step) == "function", "ns.RunStep is there")

local now = 0
rawset(_G, "debugprofilestop", function() return now end)
local lines = {}
local realLog = ns.Log
ns.Log = function(category, text) lines[#lines + 1] = category .. ": " .. tostring(text) end
local function Slow(ms) return function() now = now + ms return "done" end end
local function Count(pattern)
	local n = 0
	for _, l in ipairs(lines) do if l:find(pattern, 1, true) then n = n + 1 end end
	return n
end

ns.managed = { {}, {}, {} }
ns.db.extraFrames = { a = true, b = true }

-- a fast step: nothing, and the result is handed on
function ns.BenchFastStep() now = now + 3 return "ok" end
Check(Step(ns.BenchFastStep) == "ok" and #lines == 0, "a 3 ms step logs nothing and returns its result")
Check(Step(Slow(16)) == "done" and #lines == 0, "exactly 16 ms is not slow")

-- a slow step: one line, named from ns, with the counts
function ns.BenchSlowStep() now = now + 100 return "x" end
Check(Step(ns.BenchSlowStep) == "x", "a slow step still returns its result")
Check(Count("slow step: BenchSlowStep took 100 ms (managed frames 3, added frames 2), 1 so far") == 1,
	"a 100 ms step: one line, its name, ms, managed and added counts")
Check(lines[1] and lines[1]:find("^cpu:") ~= nil, "the line is in the cpu category")

-- repeats: not logged again at the same speed; logged at twice; at most 3
Step(ns.BenchSlowStep); Step(ns.BenchSlowStep)
Check(Count("BenchSlowStep") == 1 and ns.slowSteps.BenchSlowStep.n == 3, "the same speed again: counted, not logged")
function ns.BenchSlowStep() now = now + 250 return "x" end -- (the table key holds the new function)
Step(ns.BenchSlowStep)
Check(Count("BenchSlowStep") == 2, "2.5x as slow: logged again")
Check(ns.slowSteps.BenchSlowStep.worst == 250, "the worst is kept")
function ns.BenchSlowStep() now = now + 600 return "x" end
Step(ns.BenchSlowStep)
function ns.BenchSlowStep() now = now + 2000 return "x" end
Step(ns.BenchSlowStep)
Check(Count("BenchSlowStep") == 3, "never more than 3 lines a step")

-- an unnamed (local) step is named so
Step(Slow(40))
Check(Count("slow step: (local step) took 40 ms") == 1, "a local step is logged as (local step)")

-- logging in: no line
-- (startSnapUntil is Core's local, so the gate is checked by its source line.)
local src = io.open("Core.lua"):read("*a")
Check(src:find("if GetTime() < startSnapUntil then return end", 1, true) ~= nil, "the login window is skipped (source)")

-- an error in a slow step still goes to ReportError, the alarm doesn't hide it
local reported = 0
local realReport = ns.ReportError
ns.ReportError = function() reported = reported + 1 end
Step(function() now = now + 30 error("boom") end)
Check(reported == 1, "a step that errors still reports its error")
ns.ReportError = realReport
ns.Log = realLog

print(failed == 0 and "ALL PASS" or ("FAILED " .. failed))
if failed > 0 then os.exit(1) end
