-- A synthetic profiler recording (offline, Lua 5.1 via run.py): the real
-- Profiler.lua times known work, so the analyzer's sums can be checked
-- against the truth (Tools/perf/wrappertest.py reads this output).
--   python -I Tools/offline/run.py Tools/offline/profilersynth.lua <forever|retail> [deep|normal]
-- The work each "frame": section A does work, calls B K times; each B does
-- work and calls C M times (B and C both listed flat under A, as Record does);
-- U is untimed work, outside any wrapper. The truth is each one's time with
-- no profiling at all, and the game's figure is the wall time of the whole
-- profiled frame. Clock: os.clock (1 ms ticks on Windows; averaged over many
-- calls, so many reps).
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local mode = arg and arg[2] or "deep"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local osclock = os.clock
debugprofilestop = function() return osclock() * 1000 end
GetTime = function() return osclock() end
local ns = { L = setmetatable({}, { __index = function(_, k) return k end }) }
ns.SetOnUpdate = function(frame, fn) frame._onUpdate = fn end
ns.Log, ns.Print, ns.ShowText, ns.Version = function() end, function() end, function() end, function() return "?" end
assert(loadfile("Profiler.lua"))("Cinematic", ns)
-- luacheck: pop

local function Busy(n)
	local x = 0
	for i = 1, n do x = x + i % 7 end
	return x
end
local K, M, REPS = 4, 5, 40000
local WA, WB, WC, WU = 400, 150, 40, 300
local rawC = function() return Busy(WC) end
local C = ns.Profiled("C", rawC)
local rawB = function() Busy(WB) for _ = 1, M do C() end end
local B = ns.Profiled("B", rawB)
local rawA = function() Busy(WA) for _ = 1, K do B() end end
local A = ns.Profiled("A", rawA)
local function U() return Busy(WU) end

-- The truth: the same work, not wrapped.
local function Truth(fn)
	local t0 = osclock()
	for _ = 1, REPS do fn() end
	return (osclock() - t0) * 1000 / REPS
end
local function TrueA() Busy(WA) for _ = 1, K do Busy(WB) for _ = 1, M do Busy(WC) end end end
local function TrueB() Busy(WB) for _ = 1, M do Busy(WC) end end
local trueA, trueB, trueC, trueU = Truth(TrueA), Truth(TrueB) * K, Truth(rawC) * K * M, Truth(U)
print(("TRUE A %.6f B %.6f C %.6f U %.6f"):format(trueA, trueB, trueC, trueU))

ns.StartProfile(9999, true, mode == "deep")
local t0 = osclock()
for _ = 1, REPS do
	A()
	U()
end
local wall = (osclock() - t0) * 1000 / REPS
ns.StopProfile()
local p = ns.lastProfile
-- (The run counted no frames: its figures are totals; per rep below.)
print(("GAME %.6f OVERHEAD %.8f INSIDE %s"):format(wall, p.overhead, tostring(p.overheadIn)))
-- (The run's own calibration is 2000 calls: too few for os.clock's 1 ms
-- ticks. The same measure over 200,000: a wrapped call's whole cost, and the
-- part inside its own row.)
-- (As parts inside a section, as Profiler.lua's Calibrate: most wrapped
-- calls are, and a section's own pcall isn't in a part's cost.)
local CAL = 200000
local noop = ns.Profiled("(noop)", function() end)
local whole
local holder = ns.Profiled("(holder)", function()
	local c0 = osclock()
	for _ = 1, CAL do noop() end
	whole = (osclock() - c0) * 1000 / CAL
end)
ns.StartProfile(9999, true, false)
holder()
ns.StopProfile()
local inside = 0
for _, s in ipairs(ns.lastProfile.sections) do
	for _, c in ipairs(s.children) do
		if c.name == "(noop)" then inside = c.ms / CAL end
	end
end
print(("CAL %.8f %.8f"):format(whole, inside))
-- (nested: "-" where the recorder doesn't count it)
local function Nested(row) return row.nested and ("%.4f"):format(row.nested / REPS) or "-" end
for _, s in ipairs(p.sections) do
	print(("ROW - %s %.6f %.4f %s"):format(s.name, s.ms / REPS, s.calls / REPS, Nested(s)))
	for _, c in ipairs(s.children) do
		print(("ROW %s %s %.6f %.4f %s"):format(s.name, c.name, c.ms / REPS, c.calls / REPS, Nested(c)))
	end
end
