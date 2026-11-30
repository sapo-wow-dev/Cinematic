-- The profiler around a section that errors, every state (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-11-30-perf-errored-section.md):
--   python -I Tools/offline/run.py Tools/offline/profilererrormatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/profilererrormatrix.lua --base <ref>
-- Profiler.lua alone, on a clock the test moves. In one frame: section X
-- (2 ms, with a 1 ms part P) runs fine or errors after its part (caught by a
-- pcall, as the game's script call does), on the main thread or in a
-- coroutine; then section Y (3 ms) runs, or nothing. Each cell: the sections
-- and their parts as recorded, the frame's measured time (its worst), and
-- whether the error came out as it went in.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local now = 0
debugprofilestop = function() return now end
GetTime = function() return 0 end
local onUpdate
local ns = { L = setmetatable({}, { __index = function(_, k) return k end }) }
ns.SetOnUpdate = function(_, fn) onUpdate = fn end
ns.Log, ns.Print, ns.ShowText, ns.Version = function() end, function() end, function() end, function() return "?" end
assert(loadfile("Profiler.lua"))("Cinematic", ns)
-- luacheck: pop

local function Work(ms) now = now + ms end
local P = ns.Profiled("P", function() Work(1) end)
local function RawX(fails)
	Work(1)
	P()
	if fails then error("X broke") end
end
local X = ns.Profiled("X", RawX)
local Y = ns.Profiled("Y", function() Work(3) end)

local function Cell(c)
	local fails = c.x == "errors"
	local _, wanted = pcall(RawX, fails) -- (the error as it comes without the profiler)
	ns.StartProfile(9999, true, false)
	onUpdate(nil, 0.016) -- (the first frame only starts the count)
	local ok, err
	if c.thread == "main" then
		ok, err = pcall(X, fails)
	else
		ok, err = coroutine.resume(coroutine.create(function() return X(fails) end))
	end
	if c.after == "section" then
		pcall(Y)
	end
	onUpdate(nil, 0.016)
	ns.StopProfile()
	local rows = {}
	for _, s in ipairs(ns.lastProfile.sections) do
		local kids = {}
		for _, k in ipairs(s.children) do kids[#kids + 1] = ("%s %.0f"):format(k.name, k.ms) end
		rows[#rows + 1] = ("%s %.0f%s"):format(s.name, s.ms, #kids > 0 and (" [" .. table.concat(kids, ", ") .. "]") or "")
	end
	local said = ok and "no error" or (err == wanted and "error as it was" or ("error changed: " .. tostring(err)))
	return ("%s; frame %.0f ms; %s"):format(table.concat(rows, ", "), ns.lastProfile.worst, said)
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "profiler-error",
	fixed = { client = client },
	dims = { { "x", { "fine", "errors" } }, { "thread", { "main", "coroutine" } }, { "after", { "section", "none" } } },
	cell = Cell,
	pins = {
		{ "x=fine after=section", "Y 3, X 2 [P 1]; frame 5 ms; no error" },
		{ "x=fine after=none", "X 2 [P 1]; frame 2 ms; no error" },
		{ "x=errors thread=main after=section", "Y 3, X 2 [P 1]; frame 5 ms; error as it was" },
		{ "x=errors thread=main after=none", "X 2 [P 1]; frame 2 ms; error as it was" },
		-- (Known limit: in a coroutine a section isn't run through pcall, which
		-- can't be yielded across; X stays open till the frame's end, so Y is
		-- filed under it and out of the frame's time, as before 2026-11-30.)
		{ "x=errors thread=coroutine after=section", "X 0 [Y 3, P 1]; frame 0 ms; error as it was" },
		{ "x=errors thread=coroutine after=none", "X 0 [P 1]; frame 0 ms; error as it was" },
	},
})
