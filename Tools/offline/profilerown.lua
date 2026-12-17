-- The profiler's own times (Profiler.lua kidMs, 2026-12-17; the Profiler page's By feature tab adds parts up
-- by feature, so nothing may be counted twice):
--   python -I Tools/offline/run.py Tools/offline/profilerown.lua [forever|retail] < /dev/null
-- Profiler.lua alone, on a clock the test moves. A section Tick runs its own code, a step (ns.ProfileMark,
-- the function, ns.ProfileStep) holding a wrapped part holding another, a wrapped step, a "tick: ..."
-- stretch holding a step, and a split reported by ns.ProfileAdd. Each part's own time is the time none of
-- its own parts covers; the parts' own times and the section's add up to the section's time, in a normal
-- run and a deep one (every ns function wrapped too), and nothing leaks into the next frame's.
-- PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local now = 0
debugprofilestop = function() return now end
GetTime = function() return 0 end
local ns = { L = setmetatable({}, { __index = function(_, k) return k end }) }
ns.SetOnUpdate = function() end
ns.Log, ns.Print, ns.ShowText, ns.Version = function() end, function() end, function() end, function() return "?" end
assert(loadfile("Profiler.lua"))("Cinematic", ns)
-- luacheck: pop
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

local function Run(deep)
	local X = ns.Profiled("X", function() now = now + 4 end)
	local W = ns.Profiled("W", function() now = now + 2 X() now = now + 1 end) -- 7 ms, own 3
	local B = ns.Profiled("B", function() now = now + 2 end)
	ns.StepA = function() now = now + 1 W() end -- (a plain step on ns: wrapped as ns.StepA in a deep run)
	local function C() now = now + 1 end
	ns.ProfileName(C, "C")
	local function Step(fn)
		local started, memory = ns.ProfileMark()
		fn()
		ns.ProfileStep(fn, started, memory)
	end
	local Tick = ns.Profiled("Tick", function()
		now = now + 1 -- (the tick's own)
		Step(ns.StepA) -- 8 ms, own 1 (plain run)
		Step(B) -- wrapped: 2 ms, B's own
		local t0 = now
		now = now + 2 -- (code of the stretch's own)
		Step(C) -- 1 ms inside the stretch
		now = now + 1
		ns.ProfileAdd("tick: calm", now - t0, 0, t0) -- 4 ms, 1 covered by C: own 3
		ns.ProfileAdd("frames pass: split", 1, 0, now - 1) -- a split: own 0
		ns.ProfileAdd("frames pass: sum", 2, 0) -- a sum with no start: own 0
	end)
	ns.StartProfile(9999, true, deep)
	Tick()
	Tick() -- (a second frame: nothing left open from the first)
	ns.StopProfile()
	local section
	for _, s in ipairs(ns.lastProfile.sections) do
		if s.name == "Tick" then section = s end
	end
	return section
end

for _, deep in ipairs({ false, true }) do
	local label = deep and "deep" or "normal"
	local section = Run(deep)
	Check(section ~= nil, label .. ": the section is recorded")
	if section then
		local own = {} -- (no frame hook runs here: the figures are the raw ms)
		local sum = section.own
		for _, k in ipairs(section.children) do
			own[k.name] = k.own
			sum = sum + k.own
		end
		Check(section.ms == 30, label .. ": the section is 2 x 15 ms: " .. section.ms)
		Check(math.abs(sum - section.ms) < 1e-9, ("%s: the parts' own times and the section's add up to its time (%.3f of %.3f)")
			:format(label, sum, section.ms))
		Check(section.own == 2, label .. ": the section's own is its code (2 of 30): " .. section.own)
		Check(own["X"] == 8, label .. ": X's own is all its time (2 x 4): " .. tostring(own["X"]))
		Check(own["W"] == 6, label .. ": W's own is its time less X's (2 x 3): " .. tostring(own["W"]))
		Check(own["B"] == 4, label .. ": the wrapped step B once, its own (2 x 2): " .. tostring(own["B"]))
		Check(own["C"] == 2, label .. ": the plain step C (2 x 1): " .. tostring(own["C"]))
		Check(own["tick: calm"] == 6, label .. ": the tick stretch takes only what C doesn't cover (2 x 3): " .. tostring(own["tick: calm"]))
		Check(own["frames pass: split"] == 0 and own["frames pass: sum"] == 0,
			label .. ": a split and a sum hold no time of their own")
		if deep then
			Check(own["ns.StepA"] ~= nil and own["StepA"] == nil, "deep: the step on ns is its wrapper's row")
		else
			Check(own["StepA"] == 2, "normal: a plain step's own is its code (2 x 1): " .. tostring(own["StepA"]))
		end
	end
end
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
