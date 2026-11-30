-- The profiler's slow-call lines, every layout of parts (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-11-30-perf-analyze-rows.md):
--   python -I Tools/offline/run.py Tools/offline/profilerslowmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/profilerslowmatrix.lua --base <ref>
-- Profiler.lua alone, on a clock the test moves: a 10+ ms section A whose
-- timed parts sit in each other (a chain), side by side (siblings), both, a
-- loop timed by ns.ProfileAdd inside a part (with its start or not), a
-- stretch reported later with its start (Frames.lua's pass), and a step handed over wrapped
-- (Core.lua's Step timer around its ns.Profiled wrapper: same start, same end).
-- Each cell: the slow call's parts and, since 2026-11-30, each one's own time
-- no part in it covers (" ; own:"), the section's too: what the analyzer
-- names as hidden time (2026-11-28 audit A5: it had guessed every part sat
-- under the biggest).
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local now = 0
debugprofilestop = function() return now end
GetTime = function() return 0 end
local ns = { L = setmetatable({}, { __index = function(_, k) return k end }) }
ns.SetOnUpdate = function(frame, fn) frame._onUpdate = fn end
ns.Log, ns.Print, ns.ShowText, ns.Version = function() end, function() end, function() end, function() return "?" end
assert(loadfile("Profiler.lua"))("Cinematic", ns)
-- luacheck: pop

local function Work(ms) now = now + ms end
local function Part(name, ms, inner)
	return ns.Profiled(name, function()
		Work(ms)
		if inner then inner() end
	end)
end
local S = Part("ns.S", 6)
ns.S = S -- (named "S" by its key, as Core.lua's Step names a step)
local LAYOUTS = {
	-- A 4 of its own, B 3, C 3 inside B
	chain = function()
		local C = Part("C", 3)
		local B = Part("B", 3, C)
		return function() Work(4) B() end
	end,
	-- A 2, then B 4 and C 4 one after the other
	siblings = function()
		local B, C = Part("B", 4), Part("C", 4)
		return function() Work(2) B() C() end
	end,
	-- A 2, B 2 with C 3 inside, then D 3
	mixed = function()
		local C = Part("C", 3)
		local B = Part("B", 2, C)
		local D = Part("D", 3)
		return function() Work(2) B() D() end
	end,
	-- A 3, B 2 with a 5 ms loop timed by ProfileAdd inside it
	added = function()
		local B = ns.Profiled("B", function()
			Work(2)
			local t = now
			Work(5)
			ns.ProfileAdd("loop", now - t, 0)
		end)
		return function() Work(3) B() end
	end,
	-- As added, the loop's start given (one stretch: ns.ProfileAdd's 4th value)
	addedstart = function()
		local B = ns.Profiled("B", function()
			Work(2)
			local t = now
			Work(5)
			ns.ProfileAdd("loop", now - t, 0, t)
		end)
		return function() Work(3) B() end
	end,
	-- As Frames.lua's pass: A 3, a stretch "span" reported later with its
	-- start, holding a wrapped C (4: 1, a 2 ms sum reported inside it, 1),
	-- then A 2 more before "span" is reported.
	batched = function()
		local C = ns.Profiled("C", function()
			Work(1)
			local s = now
			Work(2)
			ns.ProfileAdd("sum", now - s, 0)
			Work(1)
		end)
		return function()
			Work(3)
			local t0 = now
			C()
			local t1 = now
			Work(2)
			ns.ProfileAdd("span", t1 - t0, 0, t0)
		end
	end,
	-- A 4, the step S (6) timed by Step around its own wrapper
	step = function()
		return function()
			Work(4)
			local started, memory = ns.ProfileMark()
			S()
			ns.ProfileStep(S, started, memory)
		end
	end,
}

-- (No collection during a cell: one that ran made the line say so, ", memory
-- -N KB: a collection ran in it", at random. Read past that clause too.)
local function Cell(c)
	local A = ns.Profiled("A", LAYOUTS[c.layout]())
	collectgarbage("stop")
	ns.StartProfile(9999, true, false)
	A()
	ns.StopProfile()
	collectgarbage("restart")
	for _, line in ipairs(ns.lastProfile.lines) do
		local rest = line:match("^    at .-%(fight [^)]*%)(.*)$")
		rest = rest and rest:gsub("^, memory [-%d]+ KB: a collection ran in it", "")
		local parts = rest and rest:match("^: (.*)$")
		if parts then return parts end
	end
	return "no slow call"
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "profiler-slow",
	fixed = { client = client },
	dims = { { "layout", { "chain", "siblings", "mixed", "added", "addedstart", "batched", "step" } } },
	cell = Cell,
	pins = {
		{ "layout=chain", "B 6.0, C 3.0 ; own: A 4.0, B 3.0, C 3.0" },
		{ "layout=siblings", "B 4.0, C 4.0 ; own: B 4.0, C 4.0, A 2.0" },
		{ "layout=mixed", "B 5.0, C 3.0, D 3.0 ; own: C 3.0, D 3.0, A 2.0, B 2.0" },
		-- (A part reported with no start: where it lay isn't known, so no own time
		-- of its own; it sits in what ran as it was reported. 2026-11-30.)
		{ "layout=added", "B 7.0, loop 5.0 ; own: A 3.0, B 2.0" },
		{ "layout=addedstart", "B 7.0, loop 5.0 ; own: loop 5.0, A 3.0, B 2.0" },
		{ "layout=batched", "C 4.0, span 4.0, sum 2.0 ; own: A 5.0, C 2.0" },
		{ "layout=step", "ns.S 6.0 ; own: ns.S 6.0, A 4.0" },
	},
})
