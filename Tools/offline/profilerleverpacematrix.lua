-- What a Performance mode card says when the recording was made with Lighter already on
-- (Profiler.lua's Summary, ProfilerPage.lua's DrawPerf; the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-27-perf-card-lighter-twice.md):
--   python -I Tools/offline/run.py Tools/offline/profilerleverpacematrix.lua [forever|retail] < /dev/null
-- recorded: the switch while it recorded: full, lighter, or changed on the way; unknown: a
-- recording saved before it was kept. now: the switch as the tab is read. The recorder is
-- the real one (started and stopped, its timers' rows put in by hand: 0.020 ms measured).
-- Each cell: the figures on the card and in the total line. A figure measured at Lighter is
-- what Lighter costs: it isn't halved again, and Full pace is about double it.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local function Up(fn, wanted)
	for i = 1, 200 do
		local name, value = debug.getupvalue(fn, i)
		if not name then return nil end
		if name == wanted then return value end
	end
end
ns.MakeLazyPages("profilerleverpace test", { { canvas = ns.settingsCanvases.Profiler } })
ns.Print = function() end
local parts = ns.profilerPageParts
local DrawPerf = Up(Up(StaticPopupDialogs.CINEMATIC_PROFILER_CLEAR.OnAccept, "Refresh"), "DrawPerf")
local total = Up(DrawPerf, "perfTotal")
local INDEX = { plates = 1, shoulder = 2, icons = 3 }
local function Figures(text)
	text = (text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	local out = {}
	for n in text:gmatch("%d+%.%d+") do out[#out + 1] = n end
	return #out > 0 and table.concat(out, ">") or "record first"
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "perf-card-pace",
	fixed = { client = client },
	dims = {
		{ "lever", { "plates", "shoulder", "icons" } },
		{ "recorded", { "unknown", "full", "lighter", "changed" } },
		{ "now", { "full", "lighter" } },
	},
	cell = function(c)
		local lever, db = ns.PERF_LEVERS[INDEX[c.lever]], ns.GetDB()
		for _, each in ipairs(ns.PERF_LEVERS) do db[each.key] = false end
		db[lever.key] = c.recorded == "lighter"
		ns.StartProfile(30, true)
		if c.recorded == "changed" then db[lever.key] = true end
		ns.StopProfile()
		local last = ns.lastProfile
		if c.recorded == "unknown" then last.lighter = nil end
		last.sections = { { name = lever.part, ms = 0.020, own = 0.020, calls = 1, average = 0.02, worst = 0.02, kb = 0,
			children = {} } }
		db[lever.key] = c.now == "lighter"
		for i, one in ipairs(parts.perfCards) do one.check:SetChecked(i == INDEX[c.lever] and c.now == "lighter") end
		parts.PickTab(3)
		return ("card %s, total %s"):format(Figures(parts.perfCards[INDEX[c.lever]].cost:GetText()), Figures(total:GetText()))
	end,
	pins = {
		{ "now=full", "card 0.020, total 0.020" },
		{ "now=lighter", "card 0.020>0.010, total 0.010>0.010" },
		{ "recorded=lighter now=full", "card 0.020>0.040, total 0.040" },
		{ "recorded=lighter now=lighter", "card 0.020, total 0.020>0.020" },
		-- (Part at one pace, part at the other: no figure for either.)
		{ "recorded=changed", "card record first, total record first" },
	},
})
-- luacheck: pop
