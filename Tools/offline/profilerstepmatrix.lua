-- The profiler's rows for the update tick's steps, every state (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-11-30-perf-step-once.md):
--   python -I Tools/offline/run.py Tools/offline/profilerstepmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/profilerstepmatrix.lua --base <ref>
-- Profiler.lua alone, on a clock the test moves. A section Tick runs one
-- step as Core.lua's Step does (ns.ProfileMark, the function, ns.ProfileStep):
-- a plain ns function, one wrapped by ns.Profiled under its own label, or
-- one wrapped by ns.Profiled under its own key's name (as SetEntryAlpha);
-- in a normal run or a deep one (every ns function wrapped as "ns.<key>").
-- Each cell: Tick's parts with their ms and calls. Each step once.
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

local function Raw() now = now + 2 end
local STEPS = {
	plain = function() return Raw end,
	labeled = function() return ns.Profiled("Update X", Raw) end,
	samename = function() return ns.Profiled("UpdateX", Raw) end,
}

local function Cell(c)
	ns.UpdateX = STEPS[c.step]()
	local Tick = ns.Profiled("Tick", function()
		local started, memory = ns.ProfileMark()
		local fn = ns.UpdateX -- (read at the call, as Core.lua's Step(ns.UpdateX))
		fn()
		ns.ProfileStep(fn, started, memory)
	end)
	ns.StartProfile(9999, true, c.run == "deep")
	Tick()
	ns.StopProfile()
	local kids = {}
	for _, s in ipairs(ns.lastProfile.sections) do
		if s.name == "Tick" then
			for _, k in ipairs(s.children) do
				kids[#kids + 1] = ("%s %.0f ms x%.0f"):format(k.name, k.ms, k.calls)
			end
		end
	end
	table.sort(kids)
	return #kids > 0 and table.concat(kids, ", ") or "no parts"
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "profiler-step",
	fixed = { client = client },
	dims = { { "step", { "plain", "labeled", "samename" } }, { "run", { "normal", "deep" } } },
	cell = Cell,
	pins = {
		{ "step=plain run=normal", "UpdateX 2 ms x1" },
		{ "step=plain run=deep", "ns.UpdateX 2 ms x1" },
		{ "step=labeled", "Update X 2 ms x1" },
		{ "step=samename", "UpdateX 2 ms x1" },
	},
})
