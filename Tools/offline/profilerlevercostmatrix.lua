-- What a Performance mode card says its loop costs, by where the last recording has the
-- loop's timer (ProfilerPage.lua's DrawPerf; the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-27-perf-card-plate-names.md):
--   python -I Tools/offline/run.py Tools/offline/profilerlevercostmatrix.lua [forever|retail] < /dev/null
-- where: a section of its own; a part of the Update tick; a part of another section (the
-- Plate names loop, once ns.PerfPaced wrapped it: "loop PlateParts.lua:4998 > Plate names",
-- the newest saved recordings); both a section and such a part; not in it; no recording.
-- now: the card's switch, Full pace or Lighter. Each cell: the figures on the card and in
-- the total line.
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
ns.MakeLazyPages("profilerlevercost test", { { canvas = ns.settingsCanvases.Profiler } })
local parts = ns.profilerPageParts
local DrawPerf = Up(Up(StaticPopupDialogs.CINEMATIC_PROFILER_CLEAR.OnAccept, "Refresh"), "DrawPerf")
local total = Up(DrawPerf, "perfTotal")
local INDEX = { plates = 1, shoulder = 2, icons = 3 }
local function Row(name, ms, children)
	return { name = name, ms = ms, own = ms, calls = 1, average = ms, worst = ms, kb = 0, children = children or {} }
end
-- (The figures alone, colors and words off: "0.020>0.010".)
local function Figures(text)
	text = (text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	local out = {}
	for n in text:gmatch("%d+%.%d+") do out[#out + 1] = n end
	return #out > 0 and table.concat(out, ">") or "record first"
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "perf-card-cost",
	fixed = { client = client },
	dims = {
		{ "lever", { "plates", "shoulder", "icons" } },
		{ "where", { "section", "tick", "inside", "both", "absent", "norecording" } },
		{ "now", { "full", "lighter" } },
	},
	cell = function(c)
		local label = ns.PERF_LEVERS[INDEX[c.lever]].part
		local sections = { Row("Vitals", 0.05), Row("Update tick", 0.30, { Row("UpdateFrames", 0.10) }) }
		if c.where == "section" or c.where == "both" then sections[#sections + 1] = Row(label, 0.020) end
		if c.where == "tick" then table.insert(sections[2].children, Row(label, 0.020)) end
		if c.where == "inside" or c.where == "both" then
			sections[#sections + 1] = Row("loop PlateParts.lua:4998", 0.012, { Row(label, 0.008) })
		end
		ns.lastProfile = c.where ~= "norecording" and { total = 0.4, sections = sections, lines = {} } or nil
		for i, one in ipairs(parts.perfCards) do
			one.check:SetChecked(i == INDEX[c.lever] and c.now == "lighter")
		end
		parts.PickTab(3)
		return ("card %s, total %s"):format(Figures(parts.perfCards[INDEX[c.lever]].cost:GetText()), Figures(total:GetText()))
	end,
	pins = {
		{ "now=full", "card 0.020, total 0.020" },
		{ "now=lighter", "card 0.020>0.010, total 0.010>0.010" },
		{ "where=inside now=full", "card 0.008, total 0.008" },
		{ "where=inside now=lighter", "card 0.008>0.004, total 0.004>0.004" },
		{ "where=both now=full", "card 0.028, total 0.028" },
		{ "where=both now=lighter", "card 0.028>0.014, total 0.014>0.014" },
		{ "where=absent", "card record first, total record first" },
		{ "where=norecording", "card record first, total record first" },
	},
})
-- luacheck: pop
