-- /cine debug platecost: one run finding where the cost of plates goes while
-- the camera turns fast in a crowd (plates coming and going), and what
-- sleeping plates (PlateSleep.lua) save. Hands off: the test turns the camera
-- itself at the turn lag test's fast pace (TurnLagTest.lua), CineMode on
-- unless said.
-- 2026-11-17's first run (fewer plates by distance, names-only plates, the
-- game's frame stripped by hand): distance didn't cut the count in a city
-- (the 40-plate cap), Forever has no names-only setting, stripping saved ~4 ms.
--
-- A kit test (Dev/TestKit.lua). Timed steps:
--   1 ready             10 s to stand in the busiest spot, then hands off
--   2 baseline          plates never sleep (as before 2026-11-17)
--   3 sleep, ours       our work skipped on plates showing nothing
--   4 sleep, hide       and the game's frame on them hidden
--   5 sleep, strip      and its events taken away too (given back on waking)
--   6 baseline again    (drift check: crowd moving, warm caches)
--   7 CineMode off      (the game alone, near enough)
--   8 verdicts          each step against the baseline (PASS: measured)
-- Each measured step logs: frames, average and worst frame time, frames
-- over 33 and 50 ms, Cinematic's ms a frame, the game's plate add-on's
-- (always 0 on Forever: its profiler doesn't time it), all addons', memory
-- made a second, plates added and taken away a second, plates up on
-- average, plates slept and woken, and a screenshot. A fight in a step: a
-- SKIP. CineMode and the sleep mode put back at the end, or after a /reload
-- that cuts it short (the kit's putBack). Into CinematicDB.plateCostLog. Dev
-- copy only (CinematicDev.toc).
local _, ns = ...

local SETUP, WAIT = 10, 3 -- seconds: before the first step, settling at each step's start before measuring
local FAST = 2 -- of the camera's yaw speed: about a turn a second (TurnLagTest.lua's FAST)
local STEP_SECONDS = 14
-- (Where the game's own plate code is an add-on the profiler may report.)
local PLATE_ADDONS = { "Blizzard_NamePlates", "Blizzard_Nameplates" }

local run -- { kit, notes, turning }

local function Say(text)
	if run and run.kit then run.kit:Log(text) end
end
local function Ensure(r)
	run = run or { notes = {} }
	run.kit = r
	return run
end

local function Turn(speed)
	if not run then return end
	if speed and run.turning ~= speed then
		if run.turning then pcall(MoveViewLeftStop) end
		run.turning = speed
		pcall(MoveViewLeftStart, speed)
	elseif not speed and run.turning then
		run.turning = false
		pcall(MoveViewLeftStop)
	end
end
local function CineMode(on)
	if (ns.lastCinematic and true or false) == on then return end
	if Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
end

-- The game's profiler: one add-on's ms this frame (nil if it won't say).
local function MetricId()
	local metrics = Enum and Enum.AddOnProfilerMetric
	return metrics and metrics.LastTime
end
local function AddOnMs(name)
	local profiler, id = C_AddOnProfiler, MetricId()
	if not (profiler and profiler.GetAddOnMetric and id) then return nil end
	local ok, value = pcall(profiler.GetAddOnMetric, name, id)
	if ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) then return value end
	return nil
end
-- Which of PLATE_ADDONS the profiler answers for (found once).
local plateAddOn
local function PlateAddOnMs()
	if plateAddOn == nil then
		plateAddOn = false
		for _, name in ipairs(PLATE_ADDONS) do
			if AddOnMs(name) ~= nil then plateAddOn = name break end
		end
	end
	return plateAddOn and AddOnMs(plateAddOn) or nil
end

local function PlateCount()
	return #(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {})
end

-- Per frame while a step measures.
local meter = CreateFrame("Frame")
meter:Hide()
local m -- the step's figures
ns.SetOnUpdate(meter, function(_, elapsed)
	if not m then return end
	local ms = elapsed * 1000
	m.frames = m.frames + 1
	m.ms = m.ms + ms
	if ms > m.worst then m.worst = ms end
	if ms > 33 then m.over33 = m.over33 + 1 end
	if ms > 50 then m.over50 = m.over50 + 1 end
	local ours = ns.ProfileGameMetric and ns.ProfileGameMetric("addon", "LastTime")
	if ours then
		m.ourFrames = m.ourFrames + 1
		m.ours = m.ours + ours
		m.all = m.all + (ns.ProfileGameMetric("overall", "LastTime") or 0)
	end
	local blizz = PlateAddOnMs()
	if blizz then
		m.blizzFrames = m.blizzFrames + 1
		m.blizz = m.blizz + blizz
	end
	m.platesSum = m.platesSum + PlateCount()
	local kb = collectgarbage("count")
	if kb > m.kbLast then m.kbMade = m.kbMade + kb - m.kbLast end
	m.kbLast = kb
end)
local plateEvents = CreateFrame("Frame")
plateEvents:RegisterEvent("NAME_PLATE_UNIT_ADDED")
plateEvents:RegisterEvent("NAME_PLATE_UNIT_REMOVED")

plateEvents:SetScript("OnEvent", function(_, event)
	if m then
		if event == "NAME_PLATE_UNIT_ADDED" then m.added = m.added + 1 else m.removed = m.removed + 1 end
	end
end)

local function Measure()
	m = { at = GetTime(), frames = 0, ms = 0, worst = 0, over33 = 0, over50 = 0, ourFrames = 0, ours = 0, all = 0,
		blizzFrames = 0, blizz = 0, platesSum = 0, kbLast = collectgarbage("count"), kbMade = 0, added = 0, removed = 0 }
	meter:Show()
end
-- The step's figures: a line for the log and the numbers for the verdicts.
local function Result()
	meter:Hide()
	if not m or m.frames == 0 then
		m = nil
		return "nothing measured"
	end
	local seconds = math.max(0.1, GetTime() - m.at)
	local figures = {
		fps = m.frames / seconds, frame = m.ms / m.frames, worst = m.worst,
		ours = m.ourFrames > 0 and m.ours / m.ourFrames or nil,
		all = m.ourFrames > 0 and m.all / m.ourFrames or nil,
		blizz = m.blizzFrames > 0 and m.blizz / m.blizzFrames or nil,
		added = m.added / seconds, plates = m.platesSum / m.frames,
	}
	local function Ms(value) return value and ("%.2f"):format(value) or "n/a" end
	local line = ("%d frames in %.1f s (%.0f fps): frame %.1f ms average, worst %.0f, over 33 ms %d, over 50 ms %d; "
		.. "Cinematic %s ms a frame, game plate code (%s) %s, all addons %s; memory made %.0f KB a second; "
		.. "plates added %.1f, removed %.1f a second, %.1f up on average"):format(m.frames, seconds, figures.fps,
		figures.frame, m.worst, m.over33, m.over50, Ms(figures.ours), plateAddOn or "not reported", Ms(figures.blizz),
		Ms(figures.all), m.kbMade / seconds, figures.added, m.removed / seconds, figures.plates)
	m = nil
	return line, figures
end

-- Sleeping plates' modes (PlateSleep.lua), set for a step: every plate
-- woken first so the step starts clean.
local function Mode(mode)
	local sleep = ns.plateSleep
	if not sleep then return "skipped: no plate sleep here" end
	run.kit:Keep("sleepMode", sleep.mode)
	sleep.mode = mode
	sleep.WakeAll()
	Say("plate sleep mode " .. mode)
end
local function SleepCounts()
	if ns.plateSleep then Say(ns.plateSleep.Describe()) end
	-- (Friendly players' plates: CineMode turns them on only where a row wants them.)
	local set = ns.plates and ns.plates.FRIEND_PLAYER_CVARS
	Say(("friendly player plates: game setting %s, held on by CineMode %s, yours %s"):format(
		tostring(GetCVar("nameplateShowFriendlyPlayers")), tostring(set and set.active or false),
		tostring(ns.db.savedCVars and ns.db.savedCVars.nameplateShowFriendlyPlayers)))
end

local SPECS = {
	{ key = "baseline", say = "CineMode ON, plates NOT sleeping (as before). Turning FAST. Hands off.",
		act = function() CineMode(true) Turn(FAST) return Mode("off") end },
	{ key = "sleep-ours", say = "CineMode ON, plates SLEEP (our work only). Turning FAST. Hands off.",
		act = function() CineMode(true) Turn(FAST) return Mode("ours") end },
	{ key = "sleep-hide", say = "CineMode ON, plates SLEEP (game frame hidden). Turning FAST. Hands off.",
		act = function() CineMode(true) Turn(FAST) return Mode("hide") end },
	{ key = "sleep-strip", say = "CineMode ON, plates SLEEP (game frame hidden, no events). Turning FAST. Hands off.",
		act = function() CineMode(true) Turn(FAST) return Mode("strip") end },
	{ key = "baseline-again", say = "CineMode ON, plates NOT sleeping, again. Turning FAST. Hands off.",
		act = function() CineMode(true) Turn(FAST) return Mode("off") end },
	{ key = "cinemode-off", say = "CineMode OFF, turning FAST. Hands off.",
		act = function() Mode("hide") CineMode(false) Turn(FAST) end },
}

local function SpecStep(spec)
	return function(r)
		Ensure(r)
		local note = {}
		run.notes[spec.key] = note
		if InCombatLockdown() then
			note.skipped = "a fight: not measured"
			return r:Skip(note.skipped)
		end
		local ok, skipped = pcall(spec.act)
		if ok and type(skipped) == "string" then note.skipped = skipped end
		r:Log(("CineMode %s, plates up %d%s"):format(tostring(ns.lastCinematic), PlateCount(),
			ok and (note.skipped and (" " .. note.skipped) or "") or (" error: " .. tostring(skipped))))
		if not ok then
			Turn(nil)
			return r:Fail("its setup errored: " .. tostring(skipped))
		end
		if note.skipped then
			Turn(nil)
			return r:Skip(note.skipped)
		end
		r:Prompt(("Hands off: %s"):format(spec.say), "Get ready, then recording.", STEP_SECONDS, nil, true)
		r:Sleep(WAIT)
		Measure()
		r:Sleep(STEP_SECONDS / 2 - WAIT)
		r:Shot(spec.key)
		r:Sleep(math.max(0.5, STEP_SECONDS / 2 - 2.7))
		local line, figures = Result()
		note.figures = figures
		r:Log(line)
		pcall(SleepCounts)
		if InCombatLockdown() then
			note.figures, note.skipped = nil, "a fight started: not counted"
			r:Skip(note.skipped)
		end
	end
end

-- Each step against the two baselines' average: frame time and fps.
local function Verdicts(r)
	Ensure(r)
	Turn(nil)
	local base1, base2 = run.notes.baseline, run.notes["baseline-again"]
	local b1, b2 = base1 and base1.figures, base2 and base2.figures
	local base = b1 and b2 and (b1.frame + b2.frame) / 2 or (b1 or b2) and (b1 or b2).frame
	if b1 and b2 then
		r:Log(("drift: baseline %.1f ms then %.1f ms a frame (%.0f%% apart%s)"):format(b1.frame, b2.frame,
			math.abs(b1.frame - b2.frame) / math.max(b1.frame, b2.frame) * 100,
			math.abs(b1.frame - b2.frame) / math.max(b1.frame, b2.frame) > 0.15 and ": crowd changed, read the rest loosely"
				or ""))
	end
	local measured = 0
	for i, spec in ipairs(SPECS) do
		local note = run.notes[spec.key]
		local f = note and note.figures
		if note and note.skipped then
			r:Log(("%d %s: %s"):format(i, spec.key, note.skipped))
		elseif not f then
			r:Log(("%d %s: not run"):format(i, spec.key))
		elseif base and not spec.key:find("^baseline") then
			measured = measured + 1
			local saved = base - f.frame
			r:Log(("%d %s: %.1f ms a frame vs baseline %.1f (%s%.1f ms, %.0f fps), %.1f plates up, %.1f added a second; "
				.. "Cinematic %s ms, game plate code %s ms"):format(i, spec.key, f.frame, base, saved >= 0 and "saves " or "costs ",
				math.abs(saved), f.fps, f.plates, f.added, f.ours and ("%.2f"):format(f.ours) or "n/a",
				f.blizz and ("%.2f"):format(f.blizz) or "n/a"))
		else
			measured = measured + 1
			r:Log(("%d %s: %.1f ms a frame (%.0f fps), %.1f plates up, %.1f added a second; Cinematic %s ms, "
				.. "game plate code %s ms"):format(i, spec.key, f.frame, f.fps, f.plates, f.added,
				f.ours and ("%.2f"):format(f.ours) or "n/a", f.blizz and ("%.2f"):format(f.blizz) or "n/a"))
		end
	end
	r:Verdict(measured > 0 and base ~= nil, ("%d of %d steps measured, a baseline %s"):format(measured, #SPECS,
		base and ("%.1f ms a frame"):format(base) or "missing"))
	run = nil
end

local steps = {
	{ key = "ready", title = "the busiest spot", seconds = SETUP, run = function(r)
		Ensure(r)
		run.notes = {}
		plateAddOn = nil
		local loaded = {}
		for _, name in ipairs(PLATE_ADDONS) do
			local isLoaded = C_AddOns and C_AddOns.IsAddOnLoaded and select(1, C_AddOns.IsAddOnLoaded(name))
			loaded[#loaded + 1] = ("%s loaded %s, profiler %s"):format(name, tostring(isLoaded),
				AddOnMs(name) ~= nil and "reports it" or "silent")
		end
		r:Log(("CineMode %s, plates up %d, nameplateMaxDistance %s, nameplateShowOnlyNames %s, "
			.. "nameplateShowOffscreen %s, NamePlateDriverFrame %s; %s"):format(tostring(ns.lastCinematic), PlateCount(),
			tostring(GetCVar("nameplateMaxDistance")), tostring(GetCVar("nameplateShowOnlyNames")),
			tostring(GetCVar("nameplateShowOffscreen")), _G.NamePlateDriverFrame and "found" or "not found",
			table.concat(loaded, "; ")))
		r:Keep("cine", ns.lastCinematic and true or false)
		r:Prompt("Stand in the BUSIEST spot (lots of players), out of a fight. Then let go of the mouse and "
			.. "keyboard: the test turns the camera and switches CineMode by itself.", nil, SETUP)
		r:Sleep(SETUP)
	end },
}
for _, spec in ipairs(SPECS) do
	steps[#steps + 1] = { key = spec.key, title = spec.say:match("^(.-)%. "), seconds = STEP_SECONDS, handsOff = true,
		run = SpecStep(spec) }
end
steps[#steps + 1] = { key = "verdicts", title = "each step against the baseline", handsOff = true, run = Verdicts }

ns.TestKit.Define({
	name = "platecost",
	key = "plateCost",
	title = "Plate cost",
	about = "where plates' cost goes while turning fast in a crowd, and what sleeping plates save",
	needs = "A busy city spot (lots of players), out of a fight",
	cineMode = true, -- (the steps switch it themselves)
	cvars = { "nameplateMaxDistance", "nameplateShowOffscreen", "nameplateShowFriendlyPlayers" },
	files = { "Plates/PlateSleep.lua", "Effects.lua" },
	putBack = function(extra)
		local said = {}
		meter:Hide()
		m = nil
		if run and run.turning then Turn(nil) else pcall(MoveViewLeftStop) end
		run = nil
		-- (Game settings an older run of this test changed.)
		if CinematicDB.plateCostCVars then
			for name, value in pairs(CinematicDB.plateCostCVars) do pcall(SetCVar, name, value) end
			CinematicDB.plateCostCVars = nil
			said[#said + 1] = "an older run's plate settings"
		end
		if ns.plateSleep and extra.sleepMode ~= nil and extra.sleepMode ~= "<nil>" then
			ns.plateSleep.mode = extra.sleepMode
			ns.plateSleep.WakeAll()
			said[#said + 1] = "plate sleep mode " .. tostring(extra.sleepMode)
		end
		local was = extra.cine
		if was ~= nil and was ~= "<nil>" and (ns.lastCinematic and true or false) ~= was then
			CineMode(was)
			said[#said + 1] = "CineMode " .. (was and "on" or "off")
		end
		return #said > 0 and (table.concat(said, ", ") .. " again") or "the turning stopped"
	end,
	steps = steps,
})
