-- The profiler's rows for a timed call run again inside itself, every state
-- (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-11-30-perf-self-nested.md):
--   python -I Tools/offline/run.py Tools/offline/profilerselfmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/profilerselfmatrix.lua --base <ref>
-- Profiler.lua alone, on a clock the test moves. K (2 ms) sets off, inside
-- itself, a call of the same label (as "Unit power keep": KeepColor sets the
-- fill's color, whose hook runs Keep again), or of another label L; K runs as
-- a section or as a part under a section T. Each cell: the rows recorded, with
-- their parts, ms and calls.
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

local function Cell(c)
	local inner = 0
	local K
	local again = ns.Profiled(c.callee == "itself" and "K" or "L", function() now = now + 1 end)
	K = ns.Profiled("K", function()
		now = now + 2
		inner = inner + 1
		if inner == 1 then again() end
	end)
	local T = ns.Profiled("T", function() K() end)
	ns.StartProfile(9999, true, false)
	if c.runs == "section" then K() else T() end
	ns.StopProfile()
	local rows = {}
	for _, s in ipairs(ns.lastProfile.sections) do
		local kids = {}
		for _, k in ipairs(s.children) do kids[#kids + 1] = ("%s %.0f x%.0f"):format(k.name, k.ms, k.calls) end
		table.sort(kids)
		rows[#rows + 1] = ("%s %.0f x%.0f%s"):format(s.name, s.ms, s.calls,
			#kids > 0 and (" [" .. table.concat(kids, ", ") .. "]") or "")
	end
	table.sort(rows)
	return table.concat(rows, "; ")
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "profiler-self",
	fixed = { client = client },
	dims = { { "callee", { "itself", "another" } }, { "runs", { "section", "part" } } },
	cell = Cell,
	pins = {
		{ "callee=itself runs=section", "K 3 x1" },
		{ "callee=another runs=section", "K 3 x1 [L 1 x1]" },
		{ "callee=another runs=part", "T 3 x1 [K 3 x1, L 1 x1]" },
		{ "callee=itself runs=part", "T 3 x1 [K 3 x1]" },
	},
})
