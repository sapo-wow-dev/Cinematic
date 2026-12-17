-- The Profiler page's By feature tab (ProfilerFeatures.lua, ProfilerPage.lua), offline, Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/profilerfeatures.lua [forever|retail] < /dev/null
-- Labels filed under their feature, a recording rolled up (the update tick split by its parts, a deep
-- recording's "ns.X" twin counted once, what's left of the tick kept with the shared engine, the
-- rest "Unmapped"), the sums equal the recording's total, the page's two tabs, the second drawn from
-- ns.lastProfile when picked, the Recording tab's parts still on the first tab, and what a roll-up
-- costs (a new table or two per feature, once per recording, not per second).
-- The Lua table and Tools/perf/features.py agree on every saved recording: python -I Tools/perf/features.py --parity.
-- PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

-- Labels
local cases = {
	["Camera/Director.lua timer"] = "Camera director", ["loop PlateParts.lua:2971"] = "Nameplates",
	["ns.UpdatePlates"] = "Nameplates", ["UpdateReadyOnly"] = "Cooldown icons", ["frames pass: targets"] = "Fading UI",
	["Shoulder Cam follower"] = "Shoulder Cam", ["Vitals"] = "Vitals", ["Visions/CardMoments.lua hook AddMessage"] = "Card moments",
	["Update tick"] = "Shared engine", ["Update tick: its own code and small parts"] = "Shared engine",
	["tick: pace"] = "Shared engine", ["Dev/PerfTest.lua timer"] = "Dev tests", ["loop NpcNamesTest.lua:740"] = "Dev tests",
	["UI/Chat.lua timer"] = "Chat", ["Server message watch"] = "Chat", ["SetCVar (the game's)"] = "Shared engine",
}
for label, want in pairs(cases) do
	local got = ns.ProfileFeature(label)
	Check(got == want, ("%q -> %s (wanted %s)"):format(label, tostring(got), want))
end
Check(ns.ProfileFeature("a label nobody mapped") == nil, "a label no rule names: nil (Unmapped)")
Check(ns.ProfileFeature("a label nobody mapped") == nil, "...asked again (kept answer): still nil")

-- Every rule is well made: a kind we know, a feature name, a text.
local KINDS = { exact = true, prefix = true, has = true, file = true, fileend = true }
local badRule = 0
for i, rule in ipairs(ns.ProfileFeatureRules) do
	if not (KINDS[rule[2]] and type(rule[1]) == "string" and rule[1] ~= "" and type(rule[3]) == "string") then
		badRule = badRule + 1
		print("  rule " .. i .. " is not well made")
	end
end
Check(badRule == 0, "every rule has a feature, a known kind and a text")

-- A roll-up
local function Row(name, ms, children)
	return { name = name, ms = ms, calls = 1, average = ms, worst = ms, kb = 0, children = children or {} }
end
local summary = { total = 0.60, sections = {
	Row("Update tick", 0.40, { Row("UpdatePlates", 0.05), Row("ns.UpdatePlates", 0.05), Row("UpdateFrames", 0.10),
		Row("UpdateReadyOnly", 0.04) }),
	Row("Vitals", 0.12), Row("Shoulder Cam follower", 0.05), Row("Some brand new label", 0.03) } }
local list = ns.ProfileRollup(summary)
local byName = {}
for _, f in ipairs(list) do byName[f.name] = f end
local function Near(a, b) return math.abs((a or -1) - b) < 1e-9 end
Check(Near(byName["Nameplates"] and byName["Nameplates"].ms, 0.05), "the plates' time counted once (its ns. twin left out)")
Check(Near(byName["Fading UI"] and byName["Fading UI"].ms, 0.10), "UpdateFrames filed under Fading UI")
Check(Near(byName["Cooldown icons"] and byName["Cooldown icons"].ms, 0.04), "UpdateReadyOnly under Cooldown icons")
Check(Near(byName["Shared engine"] and byName["Shared engine"].ms, 0.21), "what the tick's parts don't name stays with the shared engine (0.40 - 0.19)")
Check(Near(byName["Vitals"] and byName["Vitals"].ms, 0.12), "a section outside the tick filed whole")
Check(Near(byName["Unmapped"] and byName["Unmapped"].ms, 0.03), "a label no rule names is Unmapped")
local sum = 0
for _, f in ipairs(list) do sum = sum + f.ms end
Check(Near(sum, 0.60), "the features add to the recording's total (0.60: the twin isn't counted, what it covered stays in the tick's rest)")
Check(list[#list].unmapped and list[#list - 1].shared, "the shared engine then Unmapped come last")
Check(list[1].ms >= list[2].ms, "the rest biggest first")
Check(byName["Nameplates"].parts[1].name == "UpdatePlates", "a feature's parts listed, biggest first")

-- The page
ns.MakeLazyPages("profilerfeatures test", { { canvas = ns.settingsCanvases and ns.settingsCanvases.Profiler } })
local parts = ns.profilerPageParts
Check(parts ~= nil and parts.featureTable ~= nil, "the page made, with a By feature table")
if parts and parts.featureTable then
	ns.lastProfile = nil
	parts.PickTab(2)
	Check(parts.featureTable:IsShown() == false, "no recording yet: no table")
	ns.lastProfile = summary
	parts.PickTab(2)
	Check(parts.featureTable:IsShown(), "a recording: the table shows")
	local first = parts.featureTable.rows[1]
	Check(first and first:IsShown() and first.cells[1]:GetText() == list[1].name,
		"its first row is the biggest feature: " .. tostring(first and first.cells[1]:GetText()))
	local shown = 0
	for _, row in ipairs(parts.featureTable.rows) do if row:IsShown() then shown = shown + 1 end end
	Check(shown == #list, ("one row a feature: %d of %d"):format(shown, #list))
	local lastRow = parts.featureTable.rows[#list]
	Check(lastRow and lastRow.cells[1]:GetText() == "Unmapped", "the last row is Unmapped")
	parts.PickTab(1)
	Check(parts.tabHosts[1]:IsShown() and not parts.tabHosts[2]:IsShown(), "tab 1 picked: the Recording tab shows, By feature hides")
	Check(parts.partTable:GetParent() == parts.tabHosts[1], "the Recording tab's table moved onto the first tab")
	Check(parts.graph:GetParent() == parts.tabHosts[1], "...and its graph")

	-- Performance mode: one card a lever, every card and its switch at the same left
	-- edge (the first build hung each switch from the last row's text and stepped them in,
	-- the user 2026-12-17 "looks terrible").
	parts.PickTab(3)
	local levers = 0
	for i, one in ipairs(parts.perfCards or {}) do
		levers = levers + 1
		local _, _, _, x = one.card:GetPoint(1)
		Check(x == 0, "card " .. i .. " sits at the same left edge, no step in: " .. tostring(x))
		Check(one.cost:GetText() ~= nil and one.text:GetText() ~= nil, "card " .. i .. " has its cost and its text")
		-- (2026-12-17: "does turning it on make it faster or slower?": the switch names the pace and
		-- the catch has its own labelled line.)
		Check(one.check and one.check.labelText and one.check.labelText:GetText() == "Lighter: half as often",
			"card " .. i .. "'s switch says Lighter, not just on")
		Check((one.text:GetText() or ""):find("The catch:", 1, true) ~= nil, "card " .. i .. " labels its catch")
	end
	Check(levers == #ns.PERF_LEVERS, "one card a lever: " .. levers)
end

-- What a roll-up costs
collectgarbage()
collectgarbage("stop")
local before = collectgarbage("count")
local clock = os.clock()
local N = 200
for _ = 1, N do ns.ProfileRollup(summary) end
local ms = (os.clock() - clock) * 1000 / N
local kb = (collectgarbage("count") - before) / N
collectgarbage("restart")
print(("(a roll-up of 4 sections and 4 parts: %.4f ms, %.2f KB; once per recording, never a frame)"):format(ms, kb))
Check(ms < 5 and kb < 40, "a roll-up is a small, once-only cost")
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
-- luacheck: pop
