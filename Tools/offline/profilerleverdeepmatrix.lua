-- What a Performance mode card says its loop costs after a Detailed recording, which names
-- a timed ns function "ns.X" (ProfilerFeatures.lua's ns.ProfilePartCost, ProfilerPage.lua's
-- DrawPerf; the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-27-perf-card-detailed.md):
--   python -I Tools/offline/run.py Tools/offline/profilerleverdeepmatrix.lua [forever|retail] < /dev/null
-- names: "X"; "ns.X" (Detailed); both, the one inside the other: from an older recording
-- (no own times, each the whole 0.020) or a new one (own times, 0.019 and 0.001). where:
-- a part of the update tick, a part of another section, or sections of their own (then two
-- are two calls, not one in the other). real: the recorder itself, Detailed, the tick
-- running ns.UpdateReadyOnly. Each cell: the figure on the Cooldown icons card.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
-- (A clock that moves 1 ms a read, once the real recorder is asked: it keeps the one it loads with.)
local clock, ticking = 0, false
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	debugprofilestop = function()
		if ticking then clock = clock + 1 end
		return clock
	end
end)
ns.MakeLazyPages("profilerleverdeep test", { { canvas = ns.settingsCanvases.Profiler } })
ns.Print = function() end
local parts = ns.profilerPageParts
local LABEL = ns.PERF_LEVERS[3].part
local function Row(name, ms, own, children)
	return { name = name, ms = ms, own = own, calls = 1, average = ms, worst = ms, kb = 0, children = children or {} }
end
local function Card(last)
	ns.lastProfile = last
	for _, one in ipairs(parts.perfCards) do one.check:SetChecked(false) end
	parts.PickTab(3)
	local text = (parts.perfCards[3].cost:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", "")
	return text:match("%d+%.%d+") or "record first"
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "perf-card-detailed",
	fixed = { client = client },
	dims = {
		{ "names", { "plain", "deep", "bothold", "bothnew" } },
		{ "where", { "tick", "inside", "section" } },
	},
	cell = function(c)
		local rows
		if c.names == "plain" then rows = { Row(LABEL, 0.020, 0.020) }
		elseif c.names == "deep" then rows = { Row("ns." .. LABEL, 0.020, 0.020) }
		elseif c.names == "bothold" then rows = { Row("ns." .. LABEL, 0.020), Row(LABEL, 0.020) }
		else rows = { Row("ns." .. LABEL, 0.020, 0.001), Row(LABEL, 0.019, 0.019) } end
		local sections = rows
		if c.where == "tick" then sections = { Row("Update tick", 0.3, 0.1, rows) }
		elseif c.where == "inside" then sections = { Row("loop Some.lua:1", 0.03, 0.01, rows) } end
		return Card({ total = 0.3, sections = sections, lines = {} })
	end,
	pins = {
		{ "", "0.020" },
		-- (Inside another section the inner one's whole time counts, once.)
		{ "names=bothnew where=inside", "0.019" },
		{ "names=bothold where=section", "0.040" },
		{ "names=bothnew where=section", "0.039" },
	},
})
Matrix.Run({
	name = "perf-card-detailed-real",
	fixed = { client = client },
	dims = { { "recording", { "usual", "detailed" } } },
	cell = function(c)
		local old = ns.UpdateReadyOnly
		ns.UpdateReadyOnly = function() end
		ticking = true
		ns.StartProfile(30, true, c.recording == "detailed")
		ns.Profiled("Update tick", function()
			-- (Core.lua's Step)
			local fn = ns.UpdateReadyOnly
			local started, memory = ns.ProfileMark()
			fn()
			ns.ProfileStep(fn, started, memory)
		end)()
		ns.StopProfile()
		ticking, ns.UpdateReadyOnly = false, old
		return Card(ns.lastProfile) == "record first" and "no figure" or "a figure"
	end,
	pins = { { "", "a figure" } },
})
-- luacheck: pop
