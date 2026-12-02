-- Fades in between on the recorded fight (dev tool, offline, Lua 5.1 via
-- Tools/offline/run.py, the replay bench):
--   python -I Tools/offline/run.py Tools/offline/fadecheap.lua < /dev/null
-- The recorded fight minute (Tools/sim/scenarios/calibrate-quest-forever.lua)
-- with your saved settings: the personal resource rows and the unit frames
-- with parts fade on in the passes in between (ns.UpdateFadingFrames), not a
-- whole pass each step, and the rows' levels the power bars follow still match
-- their frames after every such step. (They held the whole pass going through
-- every fight's fades, 4 of its 6.6 a second, /perf 2026-12-02.)
-- (Its own process: a replayed bench shares state with any other in it.)
-- Says PASS or FAIL per check.
local Bench = dofile("Tools/sim/bench.lua")

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local PATH = "Tools/sim/scenarios/calibrate-quest-forever.lua"
-- (Your saved settings, as Tools/sim/calibrate.lua finds them.)
local function SavedFile()
	local list = io.popen('dir /b /s "C:\\Program Files (x86)\\World of Warcraft\\_forever_\\WTF\\Account\\CinematicDev.lua" 2>nul')
	local found
	for line in (list and list:lines() or function() end) do
		line = line:gsub("\r", "")
		if line:find("\\Account\\[^\\]+\\SavedVariables\\CinematicDev%.lua$") then found = line end
	end
	if list then list:close() end
	return found
end

local scenario = dofile(PATH)
local saved = SavedFile()
Check("saved settings found", saved ~= nil)
local frameMap = Bench.FrameMap(scenario, "forever")
local bench = Bench.New({ client = "forever", fps = 30, saved = saved, frameMap = frameMap,
	plateMap = scenario.plateMap })
local ns = bench.ns
local ROWS = { prd = true, prdpower = true, prdmana = true }
local UNITS = { PetFrame = true, TotemFrame = true, TargetFrameToT = true, FocusFrameToT = true }
local cheap, wrong, seen, full = { prd = 0, units = 0 }, {}, 0, 0
local fading = ns.UpdateFadingFrames
ns.UpdateFadingFrames = function(...)
	local before = {}
	for _, entry in ipairs(ns.managed) do before[entry] = entry.alpha end
	fading(...)
	local health, level, rowsMoved = 1, nil, false
	for _, entry in ipairs(ns.managed) do
		local moved = before[entry] ~= entry.alpha
		if ROWS[entry.group] then
			if moved then cheap.prd, rowsMoved = cheap.prd + 1, true end
			if entry.group == "prd" then health = math.min(health, entry.alpha) end
			if entry.group == "prdpower" then level = entry.alpha end
		elseif moved and UNITS[entry.name] then
			cheap.units = cheap.units + 1
		end
	end
	if rowsMoved and ns.DescribePersonalPower then
		seen = seen + 1
		local h, r = ns.DescribePersonalPower():match("health row ([%d.]+), resource row ([%d.]+)")
		if not h or math.abs(tonumber(h) - health) > 0.01 or (level and math.abs(tonumber(r) - level) > 0.01) then
			wrong[#wrong + 1] = ("health %s (frames %.2f), resource %s (frame %s)"):format(tostring(h), health,
				tostring(r), level and ("%.2f"):format(level) or "-")
		end
	end
end
local whole = ns.UpdateFrames
ns.UpdateFrames = function(...)
	full = full + 1
	return whole(...)
end
bench:Play(scenario)
-- (The recording keeps the personal resource display up the whole minute: after
-- it, its rows sent down and up again by their keys' state, Keybinds page,
-- which leaves the pass free to fade them in between.)
local forced
local forcedTarget, forceOn = ns.FrameForcedTarget, ns.frameForceOn
ns.FrameForcedTarget = function(entry, target)
	if forced and ROWS[entry.group] then return forced end
	return forcedTarget(entry, target)
end
for _, goal in ipairs({ 0, 1 }) do
	forced, ns.frameForceOn, ns.framesWake = goal, true, "test"
	for _ = 1, 90 do bench:Step(1 / 30) end
end
forced, ns.frameForceOn, ns.FrameForcedTarget = nil, forceOn, forcedTarget
ns.UpdateFadingFrames, ns.UpdateFrames = fading, whole

local errors = {}
for e, n in pairs(bench.count.errors) do errors[#errors + 1] = n .. "x " .. e end
for r in pairs(bench.count.stops) do errors[#errors + 1] = "STOP " .. r end
Check("no errors, no safety stop", #errors == 0, table.concat(errors, "; "))
Check("the personal resource rows fade on in between", cheap.prd > 0, cheap.prd .. " steps")
Check("unit frames with parts fade on in between", cheap.units > 0, cheap.units .. " steps")
Check("the rows' levels match their frames after each step in between", seen > 0 and #wrong == 0,
	seen .. " steps; " .. table.concat(wrong, "; ", 1, math.min(#wrong, 3)))
print(("(whole passes: %d in %.0f s)"):format(full, bench:Seconds()))

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
