-- /cine debug simcalfight, simcalcity and simcalstill: the replay bench's calibration
-- (Tools/sim-plan.md part 5), one minute each, run where you are. Cinematic runs as you play it (CineMode left alone, your own
-- settings), and for one minute at a time the game's events are recorded
-- (the recorder's stream, Tools/sim/recorder/SimCore.lua) while Cinematic's
-- profiler counts every section's calls (ns.StartProfile, quiet). The bench
-- then replays that same minute with the same saved settings, and
-- Tools/sim/calibrate.lua compares its runs a second per job with the
-- profiler's calls a second: where they differ, the bench is wrong and gets
-- fixed before its engine map is used. simcalfight: a minute by mobs,
-- fighting a few; simcalcity: a minute standing still in a busy city;
-- simcalstill: a minute standing still on the character and at the spot of a
-- perf run. Each minute is saved in CinematicDB.simCalibration["quest",
-- "city" or "still"] (the lines, the frames, a header with the profiler's
-- counts), the others kept.
-- After a run:
--   python -I Tools/sim/convert.py --calibration
--   python -I Tools/offline/run.py Tools/sim/calibrate.lua
-- CVAR_UPDATE and CONSOLE_MESSAGE are left out of the recording: with
-- Cinematic on, most are its own writes, and the bench sends those itself
-- when Cinematic writes in the replay. Into CinematicDB.simCalFightTestLog
-- simCalCityTestLog and simCalStillTestLog.
-- Dev copy only.
local _, ns = ...

local Core = ns.SimCore
-- (When the last fight ended, for each minute's header.sinceFight: the bench
-- plays a fight that long before, so Cinematic's calm timer is where the
-- game's was. The city minute after the questing one had it running.)
local lastFightEnd
local loadedAt = GetTime() -- (the login or /reload: this file loads with it)
local fightWatch = CreateFrame("Frame")
fightWatch:RegisterEvent("PLAYER_REGEN_ENABLED")
fightWatch:SetScript("OnEvent", function() lastFightEnd = GetTime() end)

-- The fight list's rows as Cinematic answers them, a second into the first
-- fight: "key=rule,cine,fight,hold;..." (1, 0, or - for no answer). The bench
-- asks the same at the same moment (Tools/sim/calibrate.lua FightRows, the
-- same questions): where they differ is why the bench's fight list held rows
-- the game's didn't (the bars, totems, cooldown bars up on the bench, q9212).
local function Mark(value)
	if value == nil then return "-" end
	return value and "1" or "0"
end
local function FightRows()
	local list = {}
	local facts = ns.RuleFacts and ns.RuleFacts(true)
	for _, item in ipairs(ns.COMBAT_SHOW or {}) do
		local okRule, rule = pcall(ns.RuleShows, item.key, facts)
		local okCine, cine = pcall(ns.IsCineShowOn, item.key)
		local okFight, fight = pcall(ns.IsCombatShowOn, item.key)
		local okHold, hold = pcall(ns.FightHold, item.key)
		list[#list + 1] = ("%s=%s,%s,%s,%s"):format(item.key, okRule and Mark(rule) or "!", okCine and Mark(cine) or "!",
			okFight and Mark(fight and true or false) or "!", okHold and Mark(hold) or "!")
	end
	return table.concat(list, ";")
end
local SECONDS = 60 -- (ns.simCalibrateSeconds overrides it: the offline proof's short minutes)

local function ClientName()
	local toc = select(4, GetBuildInfo()) or 0
	if ns.isRetail then return "retail" end
	if toc >= 16000 and toc < 17000 then return "forever" end
	if toc < 20000 then return "classic_era" end
	return "classic"
end

local function Addons()
	local list = {}
	local num = (C_AddOns and C_AddOns.GetNumAddOns or GetNumAddOns)()
	local info = C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo
	local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
	for i = 1, num do
		local name = info(i)
		if name and loaded(i) then list[#list + 1] = name end
	end
	table.sort(list)
	return table.concat(list, ", ")
end

-- The profiler's calls a second per name: sections, and parts summed over
-- the sections they ran in (the bench counts a name's runs wherever it ran).
local function Calls(summary)
	local calls = {}
	local perSecond = summary.fps or 0
	for _, row in ipairs(summary.sections or {}) do
		calls[row.name] = (calls[row.name] or 0) + (row.calls or 0) * perSecond
		for _, child in ipairs(row.children or {}) do
			calls[child.name] = (calls[child.name] or 0) + (child.calls or 0) * perSecond
		end
	end
	return calls
end

-- Cinematic's garbage by row, right after the recorded minute, doing the same
-- (GARBAGE_SECONDS): the collection paused, the stream stopped (its hooks run
-- inside Cinematic's calls on the game's frames, its caller check a new string
-- each: in its rows' garbage while streaming). Logged as /cine debug perf's
-- "garbage by row" (Tools/sim/garbage.lua reads either), and kept in the
-- minute's header (gameKb: name -> { KB a second, calls a frame, parent }), so
-- the bench sets its rows against the same place and moment offline. The
-- standing-still perf runs were minutes and places apart from the recording;
-- this is the fight's own (2026-12-02).
local GARBAGE_SECONDS = 20
local function GarbageByRow(r, key, header, ask)
	local seconds = ns.simCalibrateGarbageSeconds or GARBAGE_SECONDS
	r:Prompt(ask, ("Garbage by row: %d seconds"):format(seconds), seconds, nil, key ~= "quest")
	collectgarbage("collect")
	collectgarbage("stop")
	local before = ns.lastProfile
	local log, print = ns.Log, ns.Print
	ns.StartProfile(seconds + 15, true, false)
	local stop = GetTime() + seconds
	while GetTime() < stop do
		r:Sleep(1)
	end
	-- (Quiet: the profiler's own summary not printed or logged.)
	ns.Log = function(category, ...) if category ~= "cpu" then return log(category, ...) end end
	ns.Print = function() end
	pcall(ns.StopProfile)
	ns.Log, ns.Print = log, print
	collectgarbage("restart")
	local summary = ns.lastProfile or {}
	ns.lastProfile = before
	local rows, kept = {}, {}
	for _, row in ipairs(summary.sections or {}) do
		rows[#rows + 1] = { name = row.name, kb = row.kb or 0, calls = row.calls or 0 }
		for _, child in ipairs(row.children or {}) do
			rows[#rows + 1] = { name = child.name, kb = child.kb or 0, calls = child.calls or 0, parent = row.name }
		end
	end
	table.sort(rows, function(a, b) return a.kb > b.kb end)
	r:Log(("%s, garbage by row (collection paused, %d s at %.0f fps): %.1f KB a second in the rows"):format(key, seconds,
		summary.fps or 0, summary.kb or 0))
	for i = 1, math.min(30, #rows) do
		local row = rows[i]
		local perCall = row.calls > 0 and (summary.fps or 0) > 0 and row.kb / (row.calls * summary.fps) or 0
		r:Log(("  %s%s: %.2f KB a second, %.2f calls a frame, %.3f KB a call%s"):format(row.parent and "> " or "", row.name,
			row.kb, row.calls, perCall, row.parent and (" (under " .. row.parent .. ")") or ""))
		kept[row.name] = { ("%.3f"):format(row.kb), ("%.3f"):format(row.calls), row.parent }
	end
	header.gameKb = kept
	header.gameKbFps = ("%.1f"):format(summary.fps or 0)
	header.gameKbInFight = tostring(InCombatLockdown() and true or false)
	r:Verdict(#rows > 0, ("%s: garbage by row logged (%d rows, %.1f KB a second)"):format(key, #rows, summary.kb or 0))
end

-- One minute: the stream and the profiler together.
local function Calibrate(r, key, ask)
	if ns.IsProfiling and ns.IsProfiling() then
		return r:Fail("a CPU recording is already running: stop it first (the Profiler page)")
	end
	local version, build, _, toc = GetBuildInfo()
	local header = { name = key, client = ClientName(), version = tostring(version), build = tostring(build),
		toc = tostring(toc), date = date("%Y-%m-%d %H:%M:%S"), zone = tostring(GetRealZoneText() or ""),
		subzone = tostring(GetSubZoneText() or ""), profile = tostring(ns.ActiveProfile and ns.ActiveProfile() or "?"),
		addons = Addons(), calibration = "game", left_out = "CVAR_UPDATE, CONSOLE_MESSAGE",
		sinceFight = lastFightEnd and ("%.1f"):format(GetTime() - lastFightEnd) or nil,
		-- (Seconds since the login or /reload, for the bench to play the same
		-- moment: the work a login starts later (the profiles' warm-up, 15 s
		-- in) fell inside every replay, 2026-12-02.)
		sinceLogin = ("%.1f"):format(GetTime() - loadedAt),
		chatWindows = Core.ChatWindows() }
	-- (The saved table is the stream's target: its frameMap lands there too.)
	local target = { header = header, lines = {}, frames = {} }
	CinematicDB.simCalibration = CinematicDB.simCalibration or {}
	CinematicDB.simCalibration[key] = target
	-- The game's frames Cinematic fades (its entries): mapped for the bench's
	-- stand-ins, and the game's own calls on them written (Cinematic's left
	-- out: the bench runs those itself).
	local roots = {}
	for _, entry in ipairs(ns.managed or {}) do
		if not entry.removed and type(entry.frame) == "table" and type(entry.frame.GetDebugName) == "function" then
			roots[#roots + 1] = entry.frame
		end
	end
	local cine, frames = 0, 0
	-- (Why CineMode was off, a frame each: ShouldBeCinematic's own code,
	-- ns.cineOffCode. The bench can't know a window you opened; this says
	-- whether that's why the minutes differ.)
	local offCodes = {}
	local fightAt -- (the first fight's start, seconds into the stream)
	local seconds = ns.simCalibrateSeconds or SECONDS
	r:Prompt(ask, ("Recording and profiling: %d seconds"):format(seconds), seconds, nil, key ~= "quest")
	Core.readCombatLog = false
	local stream = Core.StartStream(target, { skip = { CVAR_UPDATE = true, CONSOLE_MESSAGE = true },
		roots = roots, calls = true,
		frame = function(_, at)
			frames = frames + 1
			-- (A second into the first fight: the fight list's rows, and when.)
			if not header.fightRows then
				if not fightAt and InCombatLockdown() then fightAt = at end
				if fightAt and at - fightAt >= 1 then
					header.fightRows, header.fightRowsAt = FightRows(), ("%.2f"):format(at)
				end
			end
			if ns.lastCinematic then
				cine = cine + 1
			else
				local code = tostring(ns.cineOffCode or "?")
				offCodes[code] = (offCodes[code] or 0) + 1
			end
		end })
	ns.StartProfile(seconds + 30, true)
	local stop = GetTime() + seconds
	while GetTime() < stop do
		r:Sleep(1)
	end
	ns.StopProfile()
	Core.StopStream()
	local summary = ns.lastProfile or {}
	local calls = Calls(summary)
	local names = 0
	for _ in pairs(calls) do names = names + 1 end
	header.length = ("%.1f"):format(stream.length or seconds)
	header.events = tostring(stream.events)
	header.fps = ("%.1f"):format(summary.fps or 0)
	header.cineShare = ("%.3f"):format(frames > 0 and cine / frames or 0)
	local offList = {}
	for code, n in pairs(offCodes) do offList[#offList + 1] = ("%s %.0f%%"):format(code, n / frames * 100) end
	table.sort(offList)
	header.cineOff = table.concat(offList, ", ")
	header.gameCalls = calls -- (name -> calls a second, the profiler's)
	-- The profiler's counts too (ns.ProfileCount: "frames pass ran: <why>"...),
	-- a second each: why things ran, to set against the bench's.
	local counts = {}
	for _, line in ipairs(summary.lines or {}) do
		local name, perFrame = tostring(line):match("^count (.-): ([%d.]+) a frame")
		if name then counts[name] = (tonumber(perFrame) or 0) * (summary.fps or 0) end
	end
	header.gameCounts = counts
	header.profileSeconds = ("%.1f"):format(summary.seconds or 0)
	r:Log(("simcal %s|%s s|events %d|fps %s|CineMode %.0f%% of frames (off: %s)|profiler %d names over %s s|profile %s")
		:format(key, header.length, stream.events, header.fps, (tonumber(header.cineShare) or 0) * 100,
			header.cineOff ~= "" and header.cineOff or "never", names, header.profileSeconds, header.profile))
	-- The game's frames and calls: how many mapped (of Cinematic's entries),
	-- the game's calls written, and Cinematic's own left out by who called
	-- (none left out while Cinematic faded frames: the caller check failed).
	local mapped, withEvents, rootsMapped, missed, notSaid = 0, 0, 0, {}, 0
	for _, info in pairs(target.frameMap or {}) do
		mapped = mapped + 1
		if (info.events or "") ~= "" then withEvents = withEvents + 1 end
		if info.eventsNotSaid then notSaid = notSaid + 1 end
	end
	for _, frame in ipairs(roots) do
		local path = stream.paths and stream.paths[frame]
		if path then
			rootsMapped = rootsMapped + 1
		elseif #missed < 5 then
			missed[#missed + 1] = tostring(frame.GetName and frame:GetName() or "?")
		end
	end
	if #missed > 0 then r:Log("simcal frames not mapped (first 5): " .. table.concat(missed, ", ")) end
	local own, ownList = 0, {}
	for name, n in pairs(stream.own) do
		own = own + n
		ownList[#ownList + 1] = name .. " " .. n
	end
	table.sort(ownList)
	local unsure, unsureList = 0, {}
	for name, n in pairs(stream.unsure or {}) do
		unsure = unsure + n
		unsureList[#unsureList + 1] = name .. " " .. n
	end
	table.sort(unsureList)
	header.calls = tostring(stream.calls)
	header.ownCalls = table.concat(ownList, ", ")
	-- (Calls whose caller the game wouldn't say: written marked, "u", and
	-- replayed by the bench as the game's.)
	header.unsureCalls = table.concat(unsureList, ", ")
	header.unsureMarked = "true" -- (older recordings left them out)
	r:Log(("simcal %s caller not said (written marked)|%d: %s"):format(key, unsure, header.unsureCalls))
	r:Log(("simcal %s frames|%d entries|%d mapped|%d with events|%d with events not said (secret)|%d game calls "
		.. "written|%d own left out: %s"):format(key, #roots, mapped, withEvents, notSaid, stream.calls, own,
			header.ownCalls))
	r:Verdict(stream.events > 0 and names > 0, ("%s: %d events recorded, %d profiled names"):format(key, stream.events, names))
	r:Verdict(#roots > 0 and rootsMapped == #roots, ("%s: %d of Cinematic's %d frames mapped (%d with their parents "
		.. "and bars)"):format(key, rootsMapped, #roots, mapped))
	-- (With CineMode up, Cinematic sets its faded frames' alpha every pass:
	-- none told apart then means the caller check failed and its own calls
	-- went in as the game's.)
	local cineUp = (tonumber(header.cineShare) or 0) > 0
	r:Verdict(own > 0 or not cineUp, ("%s: Cinematic's own calls told apart (%d; the game's written: %d)%s")
		:format(key, own, stream.calls, cineUp and "" or ", CineMode never up"))
	GarbageByRow(r, key, header, ask)
end

-- Two tests, one place each (the user, 2026-12-01: going to a city and then
-- finding a place to fight is a lot of work for one run): run each where you
-- are. Each minute is saved under its own key, so one run doesn't touch the
-- other's.
local FILES = { "Dev/SimCalibrateTest.lua", "Tools/sim/recorder/SimCore.lua" }
local function Context()
	return ("calibration: profile %s, CineMode %s"):format(tostring(ns.ActiveProfile and ns.ActiveProfile()),
		tostring(ns.lastCinematic))
end
local function PutBack()
	if Core.Streaming() then Core.StopStream() end
	if ns.IsProfiling and ns.IsProfiling() then ns.StopProfile() end
	return "stream and profiler stopped"
end
-- (One step: Ready where you are, then the minute.)
local function Minute(title, ready, scenario, hands)
	return { { key = "minute", title = title, run = function(r)
		r:WaitFor(ready, { buttons = { "Ready" } })
		Calibrate(r, scenario, hands)
	end } }
end

ns.TestKit.Define({
	name = "simcalfight",
	key = "simCalFightTest",
	title = "Simulation calibration: fight",
	about = "a minute questing and fighting, recorded and profiled together, for the replay bench",
	needs = "mobs to fight nearby, out of a fight at the start",
	cineMode = true, -- (Cinematic as you play it: CineMode left alone)
	gamepad = false, -- (the bench plays mouse and keyboard: the gamepad UI changes what Cinematic does)
	files = FILES,
	context = Context,
	putBack = PutBack,
	steps = Minute("a minute by mobs, fighting a few, recorded and profiled",
		"By mobs to fight, out of a fight, then click Ready: play normally a minute, walk to mobs and fight a few.",
		"quest", "Play normally: walk to mobs and fight a few"),
})

ns.TestKit.Define({
	name = "simcalcity",
	key = "simCalCityTest",
	title = "Simulation calibration: city",
	about = "a minute standing still in a busy city, recorded and profiled together, for the replay bench",
	needs = "a busy city (players and NPCs around), out of a fight",
	cineMode = true,
	gamepad = false, -- (as the fight minute's)
	files = FILES,
	context = Context,
	putBack = PutBack,
	steps = Minute("a minute standing still in a busy city, recorded and profiled",
		"In a busy city (players and NPCs around), out of a fight, then click Ready: stand still a minute.",
		"city", "Hands off: stand still in the city"),
})

-- The standing-still minute of a perf run (/cine debug perf's idle step):
-- the same character and spot, so the bench plays the state the perf run
-- measured (Tools/sim/garbage.lua sets the two side by side). Its own test,
-- saved as "still" (calibrate-still-<client>.lua), not the city's: queued as
-- simcalcity it read as a city test, and ran on another character three
-- times (qf3ba, q3ed2, qf25a, 2026-12-02). The Ready prompt says who and
-- where you are, so a wrong spot shows before the minute.
ns.TestKit.Define({
	name = "simcalstill",
	key = "simCalStillTest",
	title = "Simulation calibration: standing still where the perf run was",
	about = "a minute standing still on the character and at the spot of your last /cine debug perf run, recorded "
		.. "and profiled together, for the replay bench",
	needs = "the character and spot of the perf run it goes with (the queue's note says which), out of a fight",
	cineMode = true,
	gamepad = false, -- (as the other minutes')
	files = FILES,
	context = Context,
	putBack = PutBack,
	steps = { { key = "minute", title = "a minute standing still where the perf run was, recorded and profiled",
		run = function(r)
			local level = UnitLevel("player")
			local class = UnitClass("player")
			r:WaitFor(("On the character and at the spot of the perf run this goes with (the queue's note says which), "
				.. "out of a fight, then click Ready: stand still a minute.\nYou are now: level %s %s in %s."):format(
				tostring(level), tostring(class), tostring(GetRealZoneText() or "?")), { buttons = { "Ready" } })
			Calibrate(r, "still", "Hands off: stand still")
		end } },
})
