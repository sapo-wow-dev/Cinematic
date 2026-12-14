-- Fades out from full, a batch a pass (Frames.lua tickTables.FadeOutHeld),
-- on the replay bench with your saved settings (dev tool, offline, Lua 5.1):
--   python -I Tools/offline/run.py Tools/offline/fadebatch.lua < /dev/null
-- /perf 2026-12-05: as the Calm Timer ended every faded frame started its
-- fade out in one pass, a 9 ms frame. Every managed frame sent up, then all
-- down at once (as the Calm Timer's end does), new code against old
-- (ns.perfOld.fadeBatch): the first frame starts at most ns.FADE_OUT_BATCH
-- frames (whole groups: the batch can go over it to finish one), every group
-- whole each frame (none half started), all the rest start the next frame,
-- and every frame ends at 0 as the old code's did, no later than a frame
-- after. Old: all start in the first frame. Says PASS or FAIL per check.
local Bench = dofile("Tools/sim/bench.lua")

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local PATH = "Tools/sim/scenarios/calibrate-quest-forever.lua"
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
local bench = Bench.New({ client = "forever", fps = 30, saved = SavedFile(),
	frameMap = Bench.FrameMap(scenario, "forever"), plateMap = scenario.plateMap })
local ns = bench.ns
-- (The personal resource display on, as a profile that wants it turns it on:
-- off, its rows are left out of the frames' pass and never fade, whatever
-- the saved settings have for prdOn.)
ns.db.prdOn = true
ns.ApplyProfileSwitches()
local dt = 1 / 30
for _ = 1, 60 do bench:Step(dt) end

-- Every managed frame's target forced (the Keybinds page's frame keys' way).
local forced
local forcedTarget, forceOn = ns.FrameForcedTarget, ns.frameForceOn
ns.FrameForcedTarget = function(entry, target)
	if forced then return forced end
	return forcedTarget(entry, target)
end
local function Force(goal, frames)
	forced, ns.frameForceOn, ns.framesWake = goal, true, "test"
	for _ = 1, frames do bench:Step(dt) end
end

-- One run: all up and settled, then all sent down; each frame's starts.
local function Run(old)
	ns.perfOld = old and { fadeBatch = true } or nil
	Force(1, 120)
	local up = {}
	for _, entry in ipairs(ns.managed) do
		if entry.alpha == 1 then up[#up + 1] = entry end
	end
	local started, perFrame, split = {}, {}, {}
	forced, ns.framesWake = 0, "test"
	for frame = 1, 120 do
		bench:Step(dt)
		local n, groupStarted, groupAt = 0, {}, {}
		for _, entry in ipairs(up) do
			local key = entry.group or entry
			if entry.alpha < 1 and not started[entry] then
				started[entry], n = frame, n + 1
			end
			groupStarted[key] = groupStarted[key] or (entry.alpha < 1)
			groupAt[key] = groupAt[key] or (entry.alpha == 1)
		end
		for key in pairs(groupStarted) do
			if groupStarted[key] and groupAt[key] then split[#split + 1] = ("%s at frame %d"):format(tostring(key), frame) end
		end
		perFrame[frame] = n
		if os.getenv("FADEBATCH_DEBUG") and frame <= 5 then
			print(("  DEBUG %s frame %d: started %d, fading list %d, fadeOnly %s, settled %s"):format(old and "old" or "new",
				frame, n, #ns.FadingFramesList(), tostring(ns.framesFadeOnly), tostring(ns.framesSettled)))
		end
	end
	local ends, still = {}, {}
	for _, entry in ipairs(up) do
		ends[entry] = entry.alpha
		if entry.alpha ~= 0 and not entry.ownAlpha then still[#still + 1] = tostring(entry.name or entry.group) end
	end
	ns.perfOld = nil
	return #up, perFrame, split, ends, still, started
end

-- (A first run thrown away: the bench's first trip down after its start
-- waits for the tick's own pace, either code.)
Run(true)
local upNew, framesNew, splitNew, endsNew, stillNew, startedNew = Run(false)
local upOld, framesOld, _, endsOld, stillOld = Run(true)
forced, ns.frameForceOn, ns.FrameForcedTarget = nil, forceOn, forcedTarget
print(("  frames up: %d new, %d old; batch %d"):format(upNew, upOld, ns.FADE_OUT_BATCH))
print(("  starts by frame, new: %d %d %d %d; old: %d %d %d"):format(framesNew[1], framesNew[2], framesNew[3],
	framesNew[4], framesOld[1], framesOld[2], framesOld[3]))
Check("enough frames up to need a batch", upNew > ns.FADE_OUT_BATCH + 10, upNew)
-- (The batch can go over to finish the last group it started: a group's
-- frames, the biggest group in the list at most.)
local biggest, sizes = 0, {}
for _, entry in ipairs(ns.managed) do
	local key = entry.group or entry
	sizes[key] = (sizes[key] or 0) + 1
	if sizes[key] > biggest then biggest = sizes[key] end
end
-- (From the first frame any started: the tick's pace can put the first pass
-- a few frames after the trip down, either code.)
local function First(perFrame)
	for frame = 1, #perFrame do if perFrame[frame] > 0 then return frame end end
	return #perFrame
end
local oldFirst, newFirst = First(framesOld), First(framesNew)
local worstNew = 0
for frame = 1, #framesNew do worstNew = math.max(worstNew, framesNew[frame]) end
Check("old: every frame starts in one frame", framesOld[oldFirst] == upOld, ("%d of %d"):format(framesOld[oldFirst],
	upOld))
Check("new: the first frame starts the batch, whole groups (at most a group over)",
	framesNew[newFirst] >= ns.FADE_OUT_BATCH and framesNew[newFirst] < ns.FADE_OUT_BATCH + biggest,
	("%d, batch %d, biggest group %d"):format(framesNew[newFirst], ns.FADE_OUT_BATCH, biggest))
Check("new: no frame starts more than a batch and a group", worstNew < ns.FADE_OUT_BATCH + biggest, worstNew)
-- (Each pass after starts the next batch; at most one batch a pass.)
local within = math.ceil(upNew / ns.FADE_OUT_BATCH)
local startedSoon = 0
for frame = newFirst, newFirst + within - 1 do startedSoon = startedSoon + (framesNew[frame] or 0) end
Check(("new: every frame started within %d frames of the first"):format(within), startedSoon == upNew,
	("%d of %d"):format(startedSoon, upNew))
Check("new: no group half started at any frame", #splitNew == 0, table.concat(splitNew, "; ", 1,
	math.min(#splitNew, 4)))
local differ = {}
for entry, alpha in pairs(endsOld) do
	if endsNew[entry] ~= alpha then differ[#differ + 1] = ("%s %s/%s"):format(tostring(entry.name or entry.group),
		tostring(endsNew[entry]), tostring(alpha)) end
end
Check("every frame ends where the old code's did", #differ == 0 and #stillNew == #stillOld,
	("%d differ: %s; not at 0: new %d, old %d"):format(#differ, table.concat(differ, ", ", 1, math.min(#differ, 4)),
	#stillNew, #stillOld))
local late = 0
for _, frame in pairs(startedNew) do if frame >= newFirst + within then late = late + 1 end end
Check("none started later than that", late == 0, late)
local errors = {}
for e, n in pairs(bench.count.errors) do errors[#errors + 1] = n .. "x " .. e end
for r in pairs(bench.count.stops) do errors[#errors + 1] = "STOP " .. r end
Check("no errors, no safety stop", #errors == 0, table.concat(errors, "; "))
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
