-- The Profiler's "turned" mark for each second (ProfilerPage.lua's DoingNow), by when
-- the last camera input was noted (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-10-profiler-turn-second.md):
--   python -I Tools/offline/run.py Tools/offline/profilerturnmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/profilerturnmatrix.lua forever --base <ref>
-- A sample at T, then the next at T+1. The last camera input (ns.GetLastCameraInput):
-- none, noted at T itself (the input of the sample before, in its frame: mouselook held
-- to then), between the two, or at T+1. Each cell: whether the second sample says turned.
-- The rule: a second is turned only for an input after the sample before it; one the
-- sample before already counted isn't counted again (the second after you stop turning
-- read "turning", checkup 2026-12-09, profilerreadout).
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local tickers = {}
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	C_Timer.NewTicker = function(every, fn)
		tickers[#tickers + 1] = { every = every, fn = fn }
		return { Cancel = function() end }
	end
end)
local sample
for _, ticker in ipairs(tickers) do
	local info = debug.getinfo(ticker.fn, "S")
	if ticker.every == 1 and info.source:find("ProfilerPage") then sample = ticker.fn end
end
-- (The page on and the game's figures there, or the sampler stops before it marks anything.)
C_AddOnProfiler = {
	GetAddOnMetric = function() return 0.04 end,
	GetOverallMetric = function() return 0.2 end,
	GetApplicationMetric = function() return 10 end,
}
if type(Enum) ~= "table" then Enum = {} end
rawset(Enum, "AddOnProfilerMetric", { LastTime = 1, RecentAverageTime = 2, PeakTime = 3, SessionAverageTime = 4 })
ns.GetDB().profilerPage = true
local clock = 100
GetTime = function() return clock end
IsMouselooking = function() return false end
ns.IsMouseOnCamera = function() return false end
ns.playerMoving = false
local lastInput = 0
ns.GetLastCameraInput = function() return lastInput end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "profiler-turn-second",
	fixed = { client = client },
	dims = {
		{ "input", { "none", "atlast", "between", "atnow" } },
	},
	cell = function(c)
		if not sample then return "no sampler" end
		clock = clock + 10
		lastInput = 0
		sample() -- (the sample before, at T: marks cleared)
		local at = clock
		if c.input == "atlast" then lastInput = at
		elseif c.input == "between" then lastInput = at + 0.5
		elseif c.input == "atnow" then lastInput = at + 1 end
		clock = at + 1
		sample()
		local _, doing = ns.ProfilerDoing(1)
		return (doing or 0) % 4 >= 2 and "turned" or "still"
	end,
	pins = {
		{ "", "still" },
		{ "input=between", "turned" },
		{ "input=atnow", "turned" },
	},
})
-- luacheck: pop
