-- Whether the Profiler page's scroll height is fitted again when a recording ends with the
-- page open, and only then (ProfilerPage.lua's once-a-second look; the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-27-profiler-page-fit.md):
--   python -I Tools/offline/run.py Tools/offline/profilerfitmatrix.lua [forever|retail] < /dev/null
-- event: a recording starts, runs on, or ends (its rows fill the table); nothing at all.
-- tab: the one open (Recording, By feature, Performance mode). Each cell: whether the
-- page was fitted in that second, and whether the recording's rows were in the table by
-- then. (Fitting is seen by a fit of our own on the page's list, content.boxFits: every
-- FitContentHeight runs them. The fits a tab pick asks for are over before.)
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
if C_AddOns then C_AddOns.GetNumAddOns = function() return 0 end end
GetNumAddOns = function() return 0 end
ns.MakeLazyPages("profilerfit test", { { canvas = ns.settingsCanvases.Profiler } })
ns.Print = function() end
ns.GetDB().profilerPage = true
local parts = ns.profilerPageParts
local canvas = ns.settingsCanvases.Profiler
local content = parts.tabHosts[1]
while content and not content.boxFits do content = content:GetParent() end
local fits, rowsThen = 0, 0
local function Rows()
	local n = 0
	for _, row in ipairs(parts.partTable.rows) do if row:IsShown() then n = n + 1 end end
	return n
end
content.boxFits[#content.boxFits + 1] = function() fits, rowsThen = fits + 1, Rows() end
local clock = 1000
GetTime = function() return clock end
local function Second()
	clock = clock + 1.5
	canvas._scripts.OnUpdate(canvas, 1.5)
end
local function Section(name)
	return { name = name, ms = 0.1, own = 0.1, calls = 1, average = 0.1, worst = 0.1, kb = 0, children = {} }
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "profiler-page-fit",
	fixed = { client = client },
	dims = {
		{ "event", { "none", "starts", "runs", "ends" } },
		{ "tab", { "recording", "features", "perf" } },
	},
	cell = function(c)
		ns.StopProfile()
		ns.lastProfile = nil
		parts.PickTab(c.tab == "recording" and 1 or (c.tab == "features" and 2 or 3))
		Second()
		if c.event == "runs" or c.event == "ends" then ns.StartProfile(300, true) Second() end
		if c.event == "starts" then ns.StartProfile(300, true) end
		if c.event == "ends" then
			ns.StopProfile()
			for i = 1, 30 do ns.lastProfile.sections[i] = Section("part " .. i) end
		end
		fits, rowsThen = 0, 0
		Second()
		if fits == 0 then return "not fitted" end
		return rowsThen >= 30 and "fitted with its rows" or "fitted"
	end,
	pins = {
		{ "", "not fitted" },

		{ "event=ends", "fitted with its rows" },
	},
})
-- luacheck: pop
