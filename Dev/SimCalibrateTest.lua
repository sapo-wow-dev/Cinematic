-- /cine debug simcalfight, simcalcity, simcalstill and simcalturn (at the end): the replay bench's calibration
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
-- perf run. Each minute is saved in CinematicCalibrationDB.simCalibration["quest",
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

-- The minutes' own saved file: the addon CinematicCalibration (Tools/sim/
-- calibstore, load on demand), loaded only when a calibration test asks for
-- it. In CinematicDB they were 19-21 MB of the dev copy's memory in every
-- session (2026-12-03, Forever: 26.3 MB CinematicDB). Its table, or nil with
-- why (not installed: Tools/sim/recorder/install.py --addon calibration).
local STORE = "CinematicCalibration"
function ns.SimCalibrationMinutes()
	local A = C_AddOns
	if not (A and A.IsAddOnLoaded and A.IsAddOnLoaded(STORE)) then
		if not (A and A.LoadAddOn) then return nil, "no C_AddOns.LoadAddOn" end
		if A.EnableAddOn then A.EnableAddOn(STORE) end
		local ok, why = A.LoadAddOn(STORE)
		if not ok then
			return nil, ("%s didn't load (%s): python -I Tools/sim/recorder/install.py --addon calibration, "
				.. "then restart the game"):format(STORE, tostring(why))
		end
	end
	-- (rawget: a first load has no saved table yet; it's made here and saved.)
	local db = rawget(_G, "CinematicCalibrationDB")
	if type(db) ~= "table" then
		db = {}
		_G.CinematicCalibrationDB = db
	end
	db.simCalibration = db.simCalibration or {}
	return db.simCalibration
end

-- (Before 2026-12-03 the minutes sat in CinematicDB.simCalibration: moved to
-- the store once, at the first login with it installed, and the move noted in
-- CinematicDB.simCalibrationMoved. Not installed: left where they are.)
function ns.SimCalibrationMove()
	local old = CinematicDB and CinematicDB.simCalibration
	if type(old) ~= "table" then return end
	local minutes, why = ns.SimCalibrationMinutes()
	if not minutes then
		CinematicDB.simCalibrationMoved = "not moved: " .. tostring(why)
		return
	end
	local moved, kept = 0, 0
	for key, minute in pairs(old) do
		if minutes[key] == nil then
			minutes[key], moved = minute, moved + 1
		else
			kept = kept + 1 -- (the store's own, newer)
		end
	end
	CinematicDB.simCalibration = nil
	CinematicDB.simCalibrationMoved = ("%s: %d minutes moved to %s, %d already there"):format(
		date("%Y-%m-%d %H:%M"), moved, STORE, kept)
end
local moveWatch = CreateFrame("Frame")
moveWatch:RegisterEvent("PLAYER_LOGIN")
moveWatch:SetScript("OnEvent", function(self)
	self:UnregisterAllEvents()
	ns.SimCalibrationMove()
end)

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
	-- (The top 30 logged; every row kept in the header. Kept to 30 too, a
	-- row under the 30th, Plates refresh step on here-1203-0629, was known
	-- only as "under 0.56 KB a second" and the bench's couldn't be weighed.)
	for i = 1, #rows do
		local row = rows[i]
		if i <= 30 then
			local perCall = row.calls > 0 and (summary.fps or 0) > 0 and row.kb / (row.calls * summary.fps) or 0
			r:Log(("  %s%s: %.2f KB a second, %.2f calls a frame, %.3f KB a call%s"):format(row.parent and "> " or "",
				row.name, row.kb, row.calls, perCall, row.parent and (" (under " .. row.parent .. ")") or ""))
		end
		kept[row.name] = { ("%.3f"):format(row.kb), ("%.3f"):format(row.calls), row.parent }
	end
	header.gameKb = kept
	header.gameKbFps = ("%.1f"):format(summary.fps or 0)
	header.gameKbInFight = tostring(InCombatLockdown() and true or false)
	r:Verdict(#rows > 0, ("%s: garbage by row logged (%d rows, %.1f KB a second)"):format(key, #rows, summary.kb or 0))
end

-- The nameplate settings as the minute starts, and Cinematic's friendly player plates rule (Effects.lua's
-- FRIEND_PLAYER_CVARS: in CineMode their plates are on only where a row can show them). A minute in Stormwind with
-- 100 players around held 5 to 11 plates (q6fe3, q1fca, 2026-12-03) and nothing said why. "-": the client hasn't
-- the setting.
local PLATE_SETTINGS = { "nameplateShowAll", "nameplateShowEnemies", "nameplateShowEnemyPlayers", "nameplateShowFriends",
	"nameplateShowFriendlyPlayers", "nameplateShowFriendlyNPCs", "nameplateShowOnlyNameForFriendlyPlayerUnits",
	"nameplateMaxDistance", "nameplatePlayerMaxDistance", "nameplateShowOffscreen" }
local function PlateSettings()
	local list = {}
	for _, name in ipairs(PLATE_SETTINGS) do
		local ok, value = pcall(GetCVar, name)
		list[#list + 1] = name .. "=" .. ((ok and value ~= nil) and tostring(value) or "-")
	end
	local rule = ns.plates and ns.plates.FRIEND_PLAYER_CVARS
	list[#list + 1] = "friendly player plates rule " .. (rule == nil and "none" or (rule.active and "on" or "off"))
	return table.concat(list, ", ")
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
		chatWindows = Core.ChatWindows(), plateSettings = PlateSettings(),
		-- (The plate setup, Dev/TestKit.lua's: these minutes play as you play, so "yours", logged; the
		-- bench's tools never set unlike setups side by side. Class: the settings differ by character.)
		plateSetup = "yours", class = select(2, UnitClass("player")) }
	r:Log(("simcal %s plate settings|%s"):format(key, header.plateSettings))
	if r.PlateSetup then r:PlateSetup("yours") end
	-- (The saved table is the stream's target: its frameMap lands there too.)
	local target = { header = header, lines = {}, frames = {} }
	local minutes, why = ns.SimCalibrationMinutes()
	if not minutes then return r:Fail("the minutes' saved file: " .. tostring(why)) end
	minutes[key] = target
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

-- simcalturn: the replay bench's turning minute and what our calls cost the
-- game (2026-12-02, "Turn lag in Stormwind": turning among ~40 plates made
-- them come and go 35-72 a second, qfb78, and no recording had that; the
-- bench counted our calls into the game but not what each costs it). Two
-- steps, one place (Stormwind, 20+ plates up), hands off after Ready:
--  costs: standing still, each call kind alone on probe text and squares the
--    test puts on the plates (Cinematic's own plate parts left alone: its
--    hooks would be timed too), one call a probe a frame, each a real change
--    (two values in turn). Its direct ms (debugprofilestop around the calls,
--    the loop's own taken off) and its frame ms (frames with the calls
--    against frames without, half-second blocks in pairs: the work the game
--    does later in the frame, text laid out again, points worked out). And
--    the Lua speed probe (Tools/sim/recorder/SimCore.lua LUA_PROBE), so the
--    bench's Lua time becomes the game's ms. Into Tools/sim/callcost.lua.
--  minute: the camera turned by the test in short bursts (2.5 s at 0.75 of its
--    speed, 1.5 s still, left then right; the user gets sick from long
--    turning) while a 40 s minute is recorded and profiled (Calibrate, saved
--    as "turn": calibrate-turn-forever.lua), then 15 s more turning profiled
--    with the stream off: the game's rows (ms a frame, calls, worst, KB) kept
--    in the minute's header (gameMs), for Tools/offline/simturn.lua to hold
--    the bench's rows within 2x of.
local TURN = { speed = 0.75, burst = 2.5, pause = 1.5, seconds = 40, profiled = 15, plates = 20 }
local COST = { perPlate = 8, maxPlates = 25, block = 0.5, pairs = 8, warm = 0.3 }

-- The camera's turning bursts, from a frame of its own.
local turner = CreateFrame("Frame")
turner:Hide()
local turning = { busy = false, nextAt = 0, way = "left", bursts = 0 }
-- (Pressed for you: the recording writes them as the game's, Core.asPlayer.)
local function AsPlayer(fn, ...)
	Core.asPlayer = true
	pcall(fn, ...)
	Core.asPlayer = false
end
local function TurnStopNow()
	AsPlayer(MoveViewLeftStop)
	AsPlayer(MoveViewRightStop)
	turning.busy = false
end
turner:SetScript("OnUpdate", function()
	local now = GetTime()
	if now < turning.nextAt then return end
	if turning.busy then
		TurnStopNow()
		turning.nextAt = now + TURN.pause
	else
		if turning.way == "left" then AsPlayer(MoveViewLeftStart, TURN.speed) else AsPlayer(MoveViewRightStart, TURN.speed) end
		turning.way = turning.way == "left" and "right" or "left"
		turning.busy, turning.nextAt = true, now + TURN.burst
		turning.bursts = turning.bursts + 1
	end
end)
local function Turner(on)
	if on then
		turning.nextAt, turning.bursts = 0, 0
		turner:Show()
	else
		turner:Hide()
		TurnStopNow()
	end
end

-- Plates coming and going, counted while a window wants them.
local plateCount = { n = 0, on = false }
local plateWatch = CreateFrame("Frame")
plateWatch:RegisterEvent("NAME_PLATE_UNIT_ADDED")
plateWatch:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
plateWatch:SetScript("OnEvent", function()
	if plateCount.on then plateCount.n = plateCount.n + 1 end
end)
local function PlatesUp()
	local ok, list = pcall(C_NamePlate.GetNamePlates)
	return ok and type(list) == "table" and #list or 0
end

-- The probes: COST.perPlate texts and squares on each plate up (made once a
-- plate frame, kept for the next run: the game's plate frames are pooled).
local probeMade = setmetatable({}, { __mode = "k" })
local TEX_A, TEX_B = "Interface\\Buttons\\WHITE8X8", "Interface\\Buttons\\UI-Quickslot2"
local function BaseFont() return _G.SystemFont_NamePlate or _G.GameFontNormalSmall end
-- (The frame reads' texts: the test's own, off the plates.)
local readHolder
local function ReadText()
	if not readHolder then
		readHolder = CreateFrame("Frame", nil, UIParent)
		readHolder:SetSize(1, 1)
		readHolder:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -100, 100)
	end
	local fs = readHolder:CreateFontString(nil, "OVERLAY")
	fs:SetPoint("CENTER", readHolder, "CENTER", 0, 0)
	return fs
end
local function ProbeReset(p)
	p.fs:SetFontObject(BaseFont())
	p.fs:SetText(p.textA)
	p.fs:ClearAllPoints()
	p.fs:SetPoint("BOTTOM", p.parent, "TOP", 0, p.y)
	p.fs:SetAlpha(1)
	p.fs:Show()
	p.tx:SetSize(8, 8)
	p.tx:SetVertexColor(1, 1, 1)
	p.tx:SetTexture(TEX_A)
	p.tx:Show()
end
local function Probes()
	local list = {}
	local ok, plates = pcall(C_NamePlate.GetNamePlates)
	if not ok or type(plates) ~= "table" then return list end
	for i = 1, math.min(#plates, COST.maxPlates) do
		local plate = plates[i]
		local parent = type(plate) == "table" and (plate.UnitFrame or plate)
		local okMade, made = pcall(function()
			if not probeMade[parent] then
				local set = {}
				for j = 1, COST.perPlate do
					local p = { parent = parent, y = 4 + j * 9, unit = ns.TestSteps.UnitOf(plate) or "player",
						fs = parent:CreateFontString(nil, "OVERLAY"), tx = parent:CreateTexture(nil, "OVERLAY"),
						rfs = ReadText() }
					p.textA = "probe " .. j
					p.textB = "probe " .. j .. "."
					p.tx:SetPoint("RIGHT", p.fs, "LEFT", -2, 0)
					set[j] = p
				end
				probeMade[parent] = set
			end
			return probeMade[parent]
		end)
		if okMade and made then
			for _, p in ipairs(made) do
				p.unit = ns.TestSteps.UnitOf(plate) or p.unit
				if pcall(ProbeReset, p) then
					p.font, p.size, p.flags = p.fs:GetFont()
					p.size = p.size or 10
					list[#list + 1] = p
				end
			end
		end
	end
	return list
end
local function ProbesAway(list)
	for _, p in ipairs(list or {}) do
		pcall(ProbeReset, p)
		p.fs:Hide()
		p.tx:Hide()
	end
end

-- Each kind: a call a probe a frame, the value it sets flipped each frame.
-- (pair: measured with that kind's call in it, its cost taken off after;
-- also: the same number for its other half, Show/Hide in turn.)
local KINDS = {
	{ key = "SetFont", call = function(p, flip) p.fs:SetFont(p.font, flip and p.size + 1 or p.size, p.flags) end },
	{ key = "SetFontObject", call = function(p, flip)
		p.fs:SetFontObject(flip and _G.GameFontNormal or BaseFont())
	end },
	{ key = "SetText", call = function(p, flip) p.fs:SetText(flip and p.textB or p.textA) end },
	{ key = "SetPoint", call = function(p, flip) p.fs:SetPoint("BOTTOM", p.parent, "TOP", 0, p.y + (flip and 1 or 0)) end },
	{ key = "ClearAllPoints", pair = "SetPoint", call = function(p, flip)
		p.fs:ClearAllPoints()
		p.fs:SetPoint("BOTTOM", p.parent, "TOP", 0, p.y + (flip and 1 or 0))
	end },
	{ key = "Show", also = "Hide", call = function(p, flip) if flip then p.tx:Hide() else p.tx:Show() end end },
	{ key = "SetAlpha", call = function(p, flip) p.fs:SetAlpha(flip and 0.6 or 0.7) end },
	{ key = "SetVertexColor", call = function(p, flip) p.tx:SetVertexColor(1, flip and 0.5 or 0.6, 0) end },
	{ key = "SetSize", call = function(p, flip) p.tx:SetSize(flip and 9 or 8, 8) end },
	{ key = "SetTexture", call = function(p, flip) p.tx:SetTexture(flip and TEX_B or TEX_A) end },
	-- (Read off a text of the test's own on UIParent: on a plate the game refuses it, "Can't
	-- measure restricted regions", 168 errors in run q6f36 and CineMode stopped by the safety.)
	{ key = "frame", read = true, call = function(p) p.rfs:GetPoint(1) end },
	{ key = "game", read = true, call = function(p) UnitName(p.unit) end },
}
local NOTHING = function() end

-- The frames' driver: each frame's length goes to the block the frame before
-- was in (its calls made then, the game's later work in that frame).
local driver = CreateFrame("Frame")
driver:Hide()
local drive = { block = nil, prev = nil, flip = false, probes = {}, call = NOTHING }
driver:SetScript("OnUpdate", function(_, elapsed)
	local prev = drive.prev
	if prev then prev.frames[#prev.frames + 1] = elapsed * 1000 end
	local b = drive.block
	drive.prev = b
	if not b or not b.on then return end
	drive.flip = not drive.flip
	local call, flip, probes = drive.call, drive.flip, drive.probes
	local t0 = debugprofilestop()
	for i = 1, #probes do call(probes[i], flip) end
	b.direct = b.direct + (debugprofilestop() - t0)
	b.calls = b.calls + #probes
end)

local function Mean(list)
	local sum, n = 0, 0
	for i = 1, #list do
		sum, n = sum + list[i], n + 1
	end
	return n > 0 and sum / n or nil
end

-- The loop's own ms a call (a call doing nothing), taken off every direct.
local function LoopMs(probes)
	local t0 = debugprofilestop()
	for _ = 1, 20 do
		for i = 1, #probes do NOTHING(probes[i], true) end
	end
	return (debugprofilestop() - t0) / math.max(1, 20 * #probes)
end

-- One kind: pairs of half-second blocks with and without its calls, the
-- order turned each pair (a drift in the frame's length cancels out).
local function MeasureKind(r, kind, probes, loopMs)
	drive.call, drive.probes = kind.call, probes
	local blocks = {}
	local function Block(on, seconds, keep)
		local b = { on = on, frames = {}, direct = 0, calls = 0 }
		if keep ~= false then blocks[#blocks + 1] = b end
		drive.block = b
		r:Sleep(seconds)
	end
	Block(true, COST.warm, false) -- (textures loaded, fonts cached: not counted)
	for i = 1, COST.pairs do
		Block(i % 2 == 0, COST.block)
		Block(i % 2 == 1, COST.block)
	end
	drive.block = nil
	r:Sleep(0.1) -- (the last block's last frame in)
	for _, p in ipairs(probes) do pcall(ProbeReset, p) end
	local direct, calls, diffs = 0, 0, {}
	for i = 1, #blocks, 2 do
		local a, b = blocks[i], blocks[i + 1]
		local on, off = a.on and a or b, a.on and b or a
		direct, calls = direct + on.direct, calls + on.calls
		local mOn, mOff = Mean(on.frames), Mean(off.frames)
		if mOn and mOff then diffs[#diffs + 1] = mOn - mOff end
	end
	table.sort(diffs)
	local median = diffs[math.max(1, math.ceil(#diffs / 2))] or 0
	local mean = Mean(diffs) or 0
	local var = 0
	for _, d in ipairs(diffs) do var = var + (d - mean) ^ 2 end
	local se = #diffs > 1 and math.sqrt(var / (#diffs - 1) / #diffs) or math.huge
	local perFrame = math.max(1, #probes)
	return { direct = calls > 0 and math.max(0, direct / calls - loopMs) or nil,
		frame = median / perFrame, under = 2 * se / perFrame, told = median > 2 * se, pairs = #diffs }
end

local function Count(t)
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end

local function Costs(r)
	local up = PlatesUp()
	local probes = Probes()
	if #probes == 0 then return r:Fail(("no probes made: %d plates up"):format(up)) end
	-- The Lua speed probe: the fastest of 7 runs (other work only slows one;
	-- the bench takes its fastest too).
	local runs = {}
	for i = 1, 7 do runs[i] = Core.LuaProbe() end
	table.sort(runs)
	local luaMs = runs[1]
	r:Log(("simcal lua probe|%.3f ms a run (n %d; runs %.3f to %.3f)"):format(luaMs, Core.LUA_PROBE_N, runs[1], runs[7]))
	-- (No pcall around it: a step's Sleep can't yield through one. An error
	-- ends the step, and the test's put back (TurnPutBack) stops the driver,
	-- restarts the collector and puts the probes away.)
	collectgarbage("collect")
	collectgarbage("stop")
	drive.active = probes
	driver:Show()
	local loopMs = LoopMs(probes)
	local results = {}
	for _, kind in ipairs(KINDS) do
		if InCombatLockdown() then break end
		results[kind.key] = MeasureKind(r, kind, probes, loopMs)
	end
	driver:Hide()
	drive.block, drive.prev, drive.active = nil, nil, nil
	collectgarbage("restart")
	ProbesAway(probes)
	-- (A pair's: its partner's cost taken off.)
	for _, kind in ipairs(KINDS) do
		local m, partner = results[kind.key], kind.pair and results[kind.pair]
		if m and partner then
			m.direct = m.direct and partner.direct and math.max(0, m.direct - partner.direct) or m.direct
			m.frame = m.frame - (partner.frame or 0)
		end
	end
	local costs = { luaProbeMs = luaMs, luaProbeN = Core.LUA_PROBE_N, probes = #probes, plates = up,
		fps = ("%.0f"):format(tonumber(GetFramerate()) or 0), calls = {}, reads = {} }
	for _, kind in ipairs(KINDS) do
		local m = results[kind.key]
		if m then
			-- (The frame's own told apart only past twice its spread, and never
			-- under the call's direct part, which is inside it.)
			local frame = (m.told and m.frame >= (m.direct or 0)) and m.frame or nil
			local entry = { direct = m.direct, frame = frame, under = not frame and m.under or nil }
			if kind.read then costs.reads[kind.key] = entry else costs.calls[kind.key] = entry end
			if kind.also then costs.calls[kind.also] = entry end
			r:Log(("simcal cost|%s%s|direct %.5f ms|frame %s|spread %.5f ms a call|%d probes, %d pairs"):format(
				kind.read and "read " or "", kind.key .. (kind.also and ("/" .. kind.also) or ""), m.direct or -1,
				frame and ("%.5f ms"):format(frame) or ("under (%.5f)"):format(m.frame), m.under, #probes, m.pairs))
		end
	end
	CinematicDB.simCalCosts = costs
	r:Verdict(Count(costs.calls) >= 10 and costs.reads.game ~= nil, ("costs: %d call kinds and %d reads measured on %d "
		.. "probes (%d plates up)"):format(Count(costs.calls), Count(costs.reads), #probes, up))
	return costs
end

-- The profiled turning window after the minute (the stream off): the game's
-- rows into the minute's header.
local function TurningRows(r, header, profiled)
	profiled = profiled or TURN.profiled
	local before = ns.lastProfile
	local frames, ours = {}, {}
	local meter = CreateFrame("Frame")
	meter:SetScript("OnUpdate", function(_, elapsed)
		frames[#frames + 1] = elapsed * 1000
		local metric = ns.ProfileGameMetric
		ours[#ours + 1] = metric and metric("addon", "LastTime") or 0
	end)
	plateCount.n, plateCount.on = 0, true
	local started = GetTime()
	ns.StartProfile(profiled + 15, true, false)
	r:Sleep(profiled)
	local log, print = ns.Log, ns.Print
	ns.Log = function(category, ...) if category ~= "cpu" then return log(category, ...) end end
	ns.Print = function() end
	pcall(ns.StopProfile)
	ns.Log, ns.Print = log, print
	meter:SetScript("OnUpdate", nil)
	plateCount.on = false
	local seconds = math.max(0.1, GetTime() - started)
	local summary = ns.lastProfile or {}
	ns.lastProfile = before
	local rows = {}
	for _, row in ipairs(summary.sections or {}) do
		rows[row.name] = { ("%.4f"):format(row.ms or 0), ("%.3f"):format(row.calls or 0), ("%.3f"):format(row.worst or 0),
			("%.2f"):format(row.kb or 0) }
		for _, child in ipairs(row.children or {}) do
			rows[child.name] = { ("%.4f"):format(child.ms or 0), ("%.3f"):format(child.calls or 0),
				("%.3f"):format(child.worst or 0), ("%.2f"):format(child.kb or 0), row.name }
		end
	end
	header.gameMs = rows
	header.gameMsFps = ("%.1f"):format(summary.fps or 0)
	header.gameMsTotal = ("%.4f"):format(summary.total or 0)
	header.gameMsUs = ("%.4f"):format(Mean(ours) or 0)
	header.gameMsFrame = ("%.2f"):format(Mean(frames) or 0)
	header.gameMsPlates = ("%.1f"):format(plateCount.n / seconds)
	header.gameMsSeconds = ("%.1f"):format(seconds)
	-- (Spikes, 2026-12-04, the user: "on my druid in the open world is still spikes": the game's worst frame
	-- and its frames over 16 and 33 ms in the window, ours over 5 ms (the profiler's), and its lines naming
	-- each over-5 ms frame's owner, slowest first.)
	local worst, over16, over33 = 0, 0, 0
	for _, ms in ipairs(frames) do
		if ms > worst then worst = ms end
		if ms > 16.7 then over16 = over16 + 1 end
		if ms > 33.4 then over33 = over33 + 1 end
	end
	local spikes = summary.spikes or {}
	header.gameFrames = ("worst frame %.1f ms, %d of %d frames over 16.7 ms, %d over 33.4; ours over 5 ms %s, "
		.. "our worst %.2f ms"):format(worst, over16, #frames, over33, tostring(spikes[5] or "?"), tonumber(summary.worst) or 0)
	local spikeLines, inSpikes = {}, false
	for _, line in ipairs(summary.lines or {}) do
		line = tostring(line)
		if line:find("^frames over") then inSpikes = true
		elseif not line:find("^    ") then inSpikes = false end
		if inSpikes and #spikeLines < 16 then spikeLines[#spikeLines + 1] = line end
	end
	header.gameSpikeLines = spikeLines
	-- (The minimap sweep's counts a frame in the window: it names the dots Find Minerals and the like show.)
	local sweep = {}
	for name, n in pairs(summary.counts or {}) do
		if tostring(name):find("^minimap") then sweep[#sweep + 1] = ("%s %.3f"):format(name, n) end
	end
	table.sort(sweep)
	header.gameSweep = table.concat(sweep, ", ")
	r:Log(("simcal turn profiled|%.1f s|%s fps|frame %s ms|us %s ms a frame (the game's)|rows %s ms a frame|plates "
		.. "came or went %s a second"):format(seconds, header.gameMsFps, header.gameMsFrame, header.gameMsUs,
		header.gameMsTotal, header.gameMsPlates))
	local list = {}
	for name, v in pairs(rows) do list[#list + 1] = { name, tonumber(v[1]) or 0, v } end
	table.sort(list, function(a, b) return a[2] > b[2] end)
	for i = 1, math.min(20, #list) do
		local v = list[i][3]
		r:Log(("  %s%s: %s ms a frame, %s calls a frame, worst %s ms, %s KB a second"):format(v[5] and "> " or "",
			list[i][1], v[1], v[2], v[3], v[4]))
	end
	r:Verdict(#list > 0, ("turning profiled: %d rows kept in the minute's header"):format(#list))
end

-- The walking and turning minute (2026-12-03, the user: "do we have a simulation for moving and spinning the
-- camera in a city?": the turn minute stands still, city-walk-forever doesn't turn). An addon can't walk you
-- (MoveForwardStart is only the game's key bindings' and move pad's), so you press auto-run and the step starts
-- when you move; then the camera turns as in the turn minute. Shorter than it (a street's long enough at run
-- speed: ~7 yards a second). Saved as "walkturn" (calibrate-walkturn-<client>.lua), the turn minute left as it
-- is. What it held is sampled twice a second (moving, yards covered, plates up) into its header, so a stop
-- against a wall shows.
local WALK = { seconds = 30, garbage = 10, profiled = 10, every = 0.5 }
local walk = {}
local function WalkSample()
	local s = walk.samples
	if not s then return end
	s.n = s.n + 1
	local okMoving, moving = pcall(IsPlayerMoving)
	if okMoving and moving then s.moving = s.moving + 1 end
	if IsResting and IsResting() then s.resting = s.resting + 1 end
	if IsMounted and IsMounted() then s.mounted = s.mounted + 1 end
	local up = PlatesUp()
	s.plates, s.platesMax = s.plates + up, math.max(s.platesMax, up)
	local okPos, y, x = pcall(UnitPosition, "player")
	if okPos and type(y) == "number" and type(x) == "number" then
		if s.y then
			local step = math.sqrt((y - s.y) ^ 2 + (x - s.x) ^ 2)
			s.yards = s.yards + step
			if step < 0.5 then s.stalled = s.stalled + 1 end
		end
		s.y, s.x = y, x
	else
		s.noPosition = true
	end
end
local function WalkWatch(on)
	if walk.ticker then walk.ticker:Cancel() end
	walk.ticker = nil
	if on then
		walk.samples = { n = 0, moving = 0, resting = 0, mounted = 0, plates = 0, platesMax = 0, yards = 0, stalled = 0 }
		walk.ticker = C_Timer.NewTicker(WALK.every, WalkSample)
	end
end

local function TurnPutBack()
	Turner(false)
	WalkWatch(false)
	driver:Hide()
	drive.block, drive.prev = nil, nil
	if drive.active then
		ProbesAway(drive.active)
		drive.active = nil
	end
	collectgarbage("restart")
	plateCount.on = false
	local held = ns.simCalibrateSecondsTurn
	if held then
		ns.simCalibrateSeconds, ns.simCalibrateSecondsTurn = held.was, nil
		if held.walk then ns.simCalibrateGarbageSeconds = held.garbage end
	end
	return PutBack() .. "; camera stopped, probes away"
end

local turnCosts -- (the costs step's, put in the minute's header)
-- Standing, then running, on one street (2026-12-04, the user: "standing still the cpu will be about 3%, when i
-- start moving it will jump to like 10%"). No recording held both in one place with the code as it is: the bench's
-- walk minute (walkturn) is a city's turning walk from before the walking pace change, its still one in the
-- Wetlands. Each half: a minute recorded (STREET.seconds) and its garbage window, then STREET.profiled seconds
-- profiled (the game's ms a frame by row, gameMs); no camera turning, so the halves differ only by your moving.
-- Saved as "streetstill" and "streetwalk"; the rows that moved most logged side by side.
local STREET = { seconds = 20, garbage = 5, profiled = 10 }
function STREET.Half()
	return (ns.simCalibrateSeconds or STREET.seconds) + (ns.simCalibrateGarbageSeconds or STREET.garbage)
		+ STREET.profiled
end
-- The minimap tracking on now (Find Minerals, Find Herbs...: the minimap sweep names their dots), by name.
local function TrackingNow()
	local list = {}
	if C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetTrackingInfo then
		local okN, n = pcall(C_Minimap.GetNumTrackingTypes)
		for i = 1, (okN and tonumber(n)) or 0 do
			local ok, info = pcall(C_Minimap.GetTrackingInfo, i)
			if ok and type(info) == "table" and info.active then list[#list + 1] = tostring(info.name) end
		end
	elseif GetTrackingTexture then
		local ok, texture = pcall(GetTrackingTexture)
		if ok and texture then list[#list + 1] = "texture " .. tostring(texture) end
	end
	return #list > 0 and table.concat(list, ", ") or "none"
end
local function StreetHalf(r, key, ask, wantMoving)
	local was, wasGarbage = ns.simCalibrateSeconds, ns.simCalibrateGarbageSeconds
	-- (TurnPutBack puts these back after an error, as for the walk step.)
	ns.simCalibrateSecondsTurn = { was = was, garbage = wasGarbage, walk = true }
	ns.simCalibrateSeconds = was or STREET.seconds
	ns.simCalibrateGarbageSeconds = wasGarbage or STREET.garbage
	plateCount.n, plateCount.on = 0, true
	local started = GetTime()
	WalkWatch(true)
	Calibrate(r, key, ask)
	plateCount.on = false
	local rate = plateCount.n / math.max(0.1, GetTime() - started)
	ns.simCalibrateSeconds, ns.simCalibrateSecondsTurn = was, nil
	ns.simCalibrateGarbageSeconds = wasGarbage
	local minutes = ns.SimCalibrationMinutes()
	local header = minutes and minutes[key] and minutes[key].header
	if not header then
		WalkWatch(false)
		r:Fail(key .. ": nothing saved")
		return nil
	end
	if tostring(header.cineOff or ""):find("error", 1, true) then
		r:Fail(("%s: CineMode was off for an error (%s): the minute isn't the game's usual"):format(key,
			tostring(header.cineOff)))
	end
	r:Prompt(ask, "profiled", STREET.profiled, nil, true)
	TurningRows(r, header, STREET.profiled)
	WalkWatch(false)
	local s = walk.samples
	local n = math.max(1, s.n)
	local tags = {}
	if s.resting / n > 0.5 then tags[#tags + 1] = "city" end
	if s.platesMax >= 20 then tags[#tags + 1] = "crowd" end
	if s.mounted / n > 0.5 then tags[#tags + 1] = "mounted" end
	tags[#tags + 1] = wantMoving and "moving" or "still"
	header.situation = table.concat(tags, ",")
	header.walking = ("moving %d%% of samples, %.0f yards, stalled %d%% (under 0.5 yd a sample)%s"):format(
		100 * s.moving / n, s.yards, 100 * s.stalled / n, s.noPosition and ", no position (UnitPosition)" or "")
	header.platesUp = ("%.1f avg, %d max"):format(s.plates / n, s.platesMax)
	header.plateEvents = ("%.1f"):format(rate)
	header.tracking = TrackingNow()
	local costs = turnCosts or CinematicDB.simCalCosts
	if costs then header.callCosts = costs end
	r:Log(("simcal %s tracking|%s|minimap sweep a frame: %s"):format(key, header.tracking,
		header.gameSweep ~= "" and tostring(header.gameSweep) or "none counted"))
	r:Log(("simcal %s game frames|%s"):format(key, tostring(header.gameFrames)))
	-- (Why the frames pass ran, a second, and the sweeps the minimap's own timer started: the 2026-12-04
	-- druid run had three passes in four woken by the minimap, read then from the saved minute by hand.)
	local ran = {}
	for name, perSecond in pairs(header.gameCounts or {}) do
		local why = name:match("^frames pass ran: (.+)$") or (name:find("^minimap sweep: started by") and name)
			or (name:find("^minimap quest look: ") and name)
		if why then ran[#ran + 1] = ("%s %.2f"):format(why, perSecond) end
	end
	table.sort(ran)
	r:Log(("simcal %s pass|ran a second by why: %s"):format(key, #ran > 0 and table.concat(ran, ", ") or "none"))
	for _, line in ipairs(header.gameSpikeLines or {}) do r:Log(("simcal %s spikes|%s"):format(key, line)) end
	r:Log(("simcal %s|situation %s|%s|plates %s, came or went %.1f a second|us %s ms a frame at %s fps (frame %s ms)")
		:format(key, header.situation, header.walking, header.platesUp, rate, tostring(header.gameMsUs),
		tostring(header.gameMsFps), tostring(header.gameMsFrame)))
	if wantMoving then
		r:Verdict(s.moving / n >= 0.7 and s.stalled / n < 0.3, ("%s: moving %d%%, stalled %d%% (70%%+ and under 30%% "
			.. "wanted: a long street)"):format(key, 100 * s.moving / n, 100 * s.stalled / n))
	else
		r:Verdict(s.moving / n < 0.1, ("%s: still, moving %d%% of samples (under 10%% wanted)"):format(key,
			100 * s.moving / n))
	end
	return header
end
-- The two halves' profiled rows side by side: the game's ms a frame and its share of the frame, then the rows
-- whose ms a frame moved most.
local function StreetCompare(r, still, moving)
	local function Share(h)
		local us, frame = tonumber(h.gameMsUs) or 0, tonumber(h.gameMsFrame) or 0
		return frame > 0 and 100 * us / frame or 0
	end
	r:Log(("simcal stillwalk|still: us %s ms a frame, %.1f%% of the frame at %s fps|moving: us %s ms a frame, %.1f%% "
		.. "of the frame at %s fps|rows: still %s, moving %s ms a frame"):format(tostring(still.gameMsUs), Share(still),
		tostring(still.gameMsFps), tostring(moving.gameMsUs), Share(moving), tostring(moving.gameMsFps),
		tostring(still.gameMsTotal), tostring(moving.gameMsTotal)))
	r:Log(("simcal stillwalk game frames|still: %s|moving: %s"):format(tostring(still.gameFrames), tostring(moving.gameFrames)))
	local a, b, list = still.gameMs or {}, moving.gameMs or {}, {}
	local seen = {}
	for _, t in ipairs({ a, b }) do
		for name in pairs(t) do
			if not seen[name] then
				seen[name] = true
				local x, y = tonumber(a[name] and a[name][1]) or 0, tonumber(b[name] and b[name][1]) or 0
				list[#list + 1] = { name = name, still = x, moving = y, d = y - x,
					calls = (a[name] and a[name][2] or "0") .. " -> " .. (b[name] and b[name][2] or "0"),
					parent = (b[name] and b[name][5]) or (a[name] and a[name][5]) }
			end
		end
	end
	table.sort(list, function(x, y)
		if math.abs(x.d) ~= math.abs(y.d) then return math.abs(x.d) > math.abs(y.d) end
		return x.name < y.name
	end)
	for i = 1, math.min(25, #list) do
		local v = list[i]
		r:Log(("  %s%s: %.4f -> %.4f ms a frame (%+.4f), calls a frame %s"):format(v.parent and "> " or "", v.name,
			v.still, v.moving, v.d, v.calls))
	end
	r:Verdict(#list > 0, ("stillwalk: %d rows set side by side"):format(#list))
end

ns.TestKit.Define({
	name = "simcalturn",
	key = "simCalTurnTest",
	title = "Simulation calibration: turning in a crowd, and what our calls cost the game",
	about = "what each of our calls into the game costs it (probes on the plates, standing still), then a minute "
		.. "recorded and profiled while the test turns the camera in short bursts, for the replay bench",
	-- (Any busy spot: the test counts the plates itself. Pinned to Stormwind in the queue, 2026-12-03, the user: "this
	-- test requiring stormwind is bad".)
	needs = "a busy spot with 20+ nameplates up (any city), out of a fight; the walk step: a long road (a city street or "
		.. "the open world), your plate settings and tracking as you play, you press auto-run",
	cineMode = true,
	gamepad = false, -- (as the other minutes')
	files = FILES,
	context = Context,
	putBack = TurnPutBack,
	steps = {
		{ key = "costs", title = "what our calls cost the game: each alone on probes on the plates, standing still",
			run = function(r)
				r:WaitFor(("Among 20+ nameplates (a busy spot, any city), out of a fight, then click Ready: hands off "
					.. "about 3 minutes. First about 2 minutes standing still (small test texts and squares flicker on the "
					.. "plates), then the test turns the camera itself in short bursts (2.5 s, then 1.5 s still).\n"
					.. "Plates up now: %d."):format(PlatesUp()), { buttons = { "Ready" } })
				-- (Too few plates up: asked again with the count, not a silent wait that went
				-- on anyway. Run q6f36 went on with 6 up after 20 s, 18 Ready clicks unanswered.)
				local need = ns.simCalTurnPlates or TURN.plates
				while PlatesUp() < need do
					r:WaitFor(("Only %d nameplates up: this needs %d+. Move to a busier spot (a city's "
						.. "bank or auction house), then click Ready."):format(PlatesUp(), need), { buttons = { "Ready" } })
				end
				r:Log(("simcal turn place|%s|%s|plates up %d|fps %.0f"):format(tostring(GetRealZoneText() or "?"),
					tostring(GetSubZoneText() or ""), PlatesUp(), tonumber(GetFramerate()) or 0))
				r:Prompt("Hands off: measuring what our calls cost the game", "test texts flicker on the plates",
					#KINDS * (COST.pairs * COST.block * 2 + COST.warm + 0.2) + 2, nil, true)
				turnCosts = Costs(r)
			end },
		{ key = "minute", title = "turning in short bursts: a 40 s minute recorded and profiled, then 15 s profiled",
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: turning is measured out of one") end
				ns.simCalibrateSecondsTurn = { was = ns.simCalibrateSeconds }
				ns.simCalibrateSeconds = ns.simCalibrateSeconds or TURN.seconds
				plateCount.n, plateCount.on = 0, true
				local started = GetTime()
				Turner(true)
				-- (No pcall: its Sleeps can't yield through one. On an error the put
				-- back stops the camera and puts the minute's length back.)
				Calibrate(r, "turn", "Hands off: the test turns the camera in short bursts")
				plateCount.on = false
				local rate = plateCount.n / math.max(0.1, GetTime() - started)
				ns.simCalibrateSeconds, ns.simCalibrateSecondsTurn = ns.simCalibrateSecondsTurn.was, nil
				local minutes = ns.SimCalibrationMinutes()
				local target = minutes and minutes.turn
				local header = target and target.header
				if not header then
					Turner(false)
					return r:Fail("minute: nothing saved")
				end
				header.turning = ("bursts of %.1f s at %.2f, %.1f s still between, left then right; %d bursts"):format(
					TURN.burst, TURN.speed, TURN.pause, turning.bursts)
				header.plateEvents = ("%.1f"):format(rate)
				-- (CineMode stopped by the safety after an error: not the game the minute should hold.
				-- Run q6f36's minute ran with it off for that, 100% of its frames.)
				if tostring(header.cineOff or ""):find("error", 1, true) then
					r:Fail(("minute: CineMode was off for an error (%s): the minute isn't the game's usual"):format(
						tostring(header.cineOff)))
				end
				r:Prompt("Hands off: the test turns the camera in short bursts", "turning, profiled", TURN.profiled, nil, true)
				TurningRows(r, header)
				Turner(false)
				local costs = turnCosts or CinematicDB.simCalCosts
				if costs then header.callCosts = costs end
				r:Log(("simcal turn|plates came or went %.1f a second over the minute and its garbage window|%d bursts")
					:format(rate, turning.bursts))
				-- (ns.simCalTurnPlates: the offline proof's pretend world, 2 a second.)
				local need = ns.simCalTurnPlates or TURN.plates
				r:Verdict(rate >= need, ("plates came or went %.1f a second while turning (a crowd's: %d+)"):format(rate,
					need))
			end },
		{ key = "walk", title = ("walking and turning: you auto-run along a street, the test turns the camera; a %d s "
			.. "minute recorded and profiled, then %d s profiled"):format(WALK.seconds, WALK.profiled),
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: walking and turning is measured out of one") end
				r:WaitFor(("Face down a long street among nameplates (any city), out of a fight, then PRESS auto-run: "
					.. "the test starts when you move. Hands off the camera then, about %d s: the test turns it itself in "
					.. "short bursts (%.1f s, then %.1f s still). Walking pace is fine (a short street); steer with the "
					.. "turn keys if a wall comes. Recorded as you play: your nameplate settings as they are.\n"
					.. "Plates up now: %d."):format(WALK.seconds + WALK.garbage + WALK.profiled, TURN.burst, TURN.pause,
					PlatesUp()), { check = function()
					return IsPlayerMoving() and "moving"
				end })
				r:Log(("simcal walk place|%s|%s|plates up %d|fps %.0f"):format(tostring(GetRealZoneText() or "?"),
					tostring(GetSubZoneText() or ""), PlatesUp(), tonumber(GetFramerate()) or 0))
				local was, wasGarbage = ns.simCalibrateSeconds, ns.simCalibrateGarbageSeconds
				ns.simCalibrateSecondsTurn = { was = was, garbage = wasGarbage, walk = true }
				ns.simCalibrateSeconds = was or WALK.seconds
				ns.simCalibrateGarbageSeconds = wasGarbage or WALK.garbage
				plateCount.n, plateCount.on = 0, true
				local started = GetTime()
				WalkWatch(true)
				Turner(true)
				-- (No pcall: its Sleeps can't yield through one. The put back stops the camera and the sampler.)
				Calibrate(r, "walkturn", "Hands off: auto-running, the test turns the camera in short bursts")
				plateCount.on = false
				local rate = plateCount.n / math.max(0.1, GetTime() - started)
				ns.simCalibrateSeconds, ns.simCalibrateSecondsTurn = was, nil
				ns.simCalibrateGarbageSeconds = wasGarbage
				local minutes = ns.SimCalibrationMinutes()
				local header = minutes and minutes.walkturn and minutes.walkturn.header
				if not header then
					Turner(false)
					WalkWatch(false)
					return r:Fail("walk: nothing saved")
				end
				if tostring(header.cineOff or ""):find("error", 1, true) then
					r:Fail(("walk: CineMode was off for an error (%s): the minute isn't the game's usual"):format(
						tostring(header.cineOff)))
				end
				r:Prompt("Hands off: auto-running, the test turns the camera in short bursts", "turning, profiled",
					WALK.profiled, nil, true)
				TurningRows(r, header, WALK.profiled)
				Turner(false)
				WalkWatch(false)
				-- (What the walk held, the minute and the profiled window both: the samples are stopped now.)
				local s = walk.samples
				local n = math.max(1, s.n)
				local tags = {}
				if s.resting / n > 0.5 then tags[#tags + 1] = "city" end
				if s.platesMax >= 20 then tags[#tags + 1] = "crowd" end
				if s.moving / n > 0.3 then tags[#tags + 1] = "moving" end
				if s.mounted / n > 0.5 then tags[#tags + 1] = "mounted" end
				tags[#tags + 1] = "turning"
				header.situation = table.concat(tags, ",")
				header.turning = ("bursts of %.1f s at %.2f, %.1f s still between, left then right, while auto-running; "
					.. "%d bursts"):format(TURN.burst, TURN.speed, TURN.pause, turning.bursts)
				header.walking = ("moving %d%% of samples, %.0f yards (%.1f a second), stalled %d%% (under 0.5 yd a "
					.. "sample)%s"):format(100 * s.moving / n, s.yards, s.yards / math.max(0.1, GetTime() - started),
					100 * s.stalled / n, s.noPosition and ", no position (UnitPosition)" or "")
				header.platesUp = ("%.1f avg, %d max"):format(s.plates / n, s.platesMax)
				header.plateEvents = ("%.1f"):format(rate)
				local costs = turnCosts or CinematicDB.simCalCosts
				if costs then header.callCosts = costs end
				r:Log(("simcal walk|situation %s|%s|plates %s, came or went %.1f a second|%d bursts"):format(
					header.situation, header.walking, header.platesUp, rate, turning.bursts))
				-- (Moving most of the minute: a run into a wall at once is turning standing still, the turn minute's.)
				r:Verdict(s.moving / n >= 0.7 and s.stalled / n < 0.3, ("walking: moving %d%% of the minute, stalled %d%%"
					.. " (70%%+ and under 30%% wanted: a long street)"):format(100 * s.moving / n, 100 * s.stalled / n))
				-- (Logged, not a verdict: the minute is as you play. In CineMode friendly players' plates are on
				-- only where a row shows them, so 100 players around gave 5 to 11 plates, q1fca; the settings
				-- say which. The user, 2026-12-03: record it as played.)
				header.plateSettingsEnd = PlateSettings()
				r:Log(("simcal walk plates|came or went %.1f a second (a crowd's: %d+)|%s|at the end: %s"):format(rate,
					ns.simCalTurnPlates or TURN.plates, header.platesUp, header.plateSettingsEnd))
				r:WaitFor("Done: STOP auto-run.", { check = function() return not IsPlayerMoving() and "stopped" end })
			end },
		{ key = "stillwalk", title = ("standing, then running, on one street: each half a %d s minute recorded, "
			.. "then %d s profiled (no camera turning), the game's ms set side by side"):format(STREET.seconds,
			STREET.profiled),
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: standing and running are measured out of one") end
				r:WaitFor(("Stand at the start of a long road (a city street among nameplates, or the open world: "
					.. "as you play, your tracking on), out of a fight, facing down it, then click Ready. Hands off about %d s standing still. Then the test asks you to PRESS "
					.. "auto-run: about %d s running (steer with the turn keys if a wall comes; the test doesn't turn "
					.. "the camera in this one).\nPlates up now: %d."):format(STREET.Half(), STREET.Half(), PlatesUp()),
					{ buttons = { "Ready" } })
				r:Log(("simcal stillwalk place|%s|%s|plates up %d|fps %.0f"):format(tostring(GetRealZoneText() or "?"),
					tostring(GetSubZoneText() or ""), PlatesUp(), tonumber(GetFramerate()) or 0))
				local still = StreetHalf(r, "streetstill", "Hands off: standing still", false)
				if not still then return end
				r:WaitFor("Now PRESS auto-run: the test starts when you move (hands off the camera).",
					{ check = function() return IsPlayerMoving() and "moving" end })
				local moving = StreetHalf(r, "streetwalk", "Hands off: auto-running", true)
				if not moving then return end
				StreetCompare(r, still, moving)
				r:WaitFor("Done: STOP auto-run.", { check = function() return not IsPlayerMoving() and "stopped" end })
			end },
	},
})

-- simhere: the replay bench's recording of whatever is going on where you
-- are (2026-12-02, "Simulator: bench first": the user, after ~8 Stormwind
-- runs for one bug, "why is it so hard to save that data in a simulation").
-- One run, anywhere, hands off after Ready: a minute recorded and profiled
-- (Calibrate), its first half as you stand (or ride, or fight), its second
-- half with the test turning the camera in short bursts (the turning minute's,
-- TURN), then the garbage by row. Saved as a new minute each run
-- (CinematicCalibrationDB.simCalibration["here-<month><day>-<hour><minute>"], the three
-- newest kept), so each new situation is one recording and nothing earlier is
-- overwritten. The header says what the minute held (header.situation: the
-- tags Tools/sim/ask.py picks recordings by: city, crowd, fight, moving,
-- mounted, flying, taxi, group, instance, still, turning), so a question
-- finds its recording or says which is missing. After a run:
--   python -I Tools/sim/convert.py --calibration    (calibrate-here-...-<client>.lua)
-- First step: what the game runs when frames come into view and go (OnShow,
-- OnHide through the parents), set against the bench's stand-in
-- (Tools/sim/blizzard/scripts.lua; Tools/offline/simscripts.lua plays the same
-- probe there).
local HERE = { seconds = 60, turnAt = 30, keep = 3 }

-- The probe: three frames in a line (P > C > G), each step's scripts in order.
-- The same function runs on the bench (Tools/offline/simscripts.lua).
function ns.SimScriptsProbe()
	local seq = {}
	local P = CreateFrame("Frame", nil, UIParent)
	P:Hide()
	local C = CreateFrame("Frame", nil, P)
	local G = CreateFrame("Frame", nil, C)
	for _, pair in ipairs({ { "P", P }, { "C", C }, { "G", G } }) do
		local name = pair[1]
		pair[2]:SetScript("OnShow", function() seq[#seq + 1] = name .. "+" end)
		pair[2]:SetScript("OnHide", function() seq[#seq + 1] = name .. "-" end)
	end
	local steps = {
		{ "C:Hide under hidden P", function() C:Hide() end },
		{ "C:Show under hidden P", function() C:Show() end },
		{ "P:Show", function() P:Show() end },
		{ "P:Show again", function() P:Show() end },
		{ "C:Hide", function() C:Hide() end },
		{ "C:SetShown(true)", function() C:SetShown(true) end },
		{ "P:Hide", function() P:Hide() end },
		{ "P:SetShown(true)", function() P:SetShown(true) end },
		{ "C:IsVisible", function() seq[#seq + 1] = tostring(C:IsVisible()) end },
		{ "P:Hide, C:IsVisible", function() P:Hide(); seq[#seq + 1] = tostring(C:IsVisible()) end },
	}
	local out = {}
	for _, step in ipairs(steps) do
		seq = {}
		step[2]()
		out[#out + 1] = step[1] .. "=" .. table.concat(seq, " ")
	end
	for _, f in ipairs({ P, C, G }) do
		f:SetScript("OnShow", nil)
		f:SetScript("OnHide", nil)
	end
	return table.concat(out, "; ")
end

-- What the minute held, sampled twice a second.
local here = { on = false }
local hereWatch = CreateFrame("Frame")
hereWatch:Hide()
hereWatch:SetScript("OnUpdate", function(_, elapsed)
	here.since = (here.since or 0) + elapsed
	if here.since < 0.5 then return end
	here.since = 0
	local s = here.samples
	s.n = s.n + 1
	local function Yes(fn, ...)
		if type(fn) ~= "function" then return false end
		local ok, v = pcall(fn, ...)
		return ok and v == true
	end
	local half = GetTime() - here.started < HERE.turnAt and "first" or "second"
	if Yes(IsPlayerMoving) then s.moving[half] = s.moving[half] + 1 end
	s[half] = s[half] + 1
	if Yes(IsMounted) then s.mounted = s.mounted + 1 end
	if Yes(IsFlying) then s.flying = s.flying + 1 end
	if Yes(UnitOnTaxi, "player") then s.taxi = s.taxi + 1 end
	if InCombatLockdown() then s.fight = s.fight + 1 end
	if Yes(IsResting) then s.resting = s.resting + 1 end
	local up = PlatesUp()
	s.plates = s.plates + up
	s.platesMax = math.max(s.platesMax, up)
end)

local function Situation(header, s, rate)
	local n = math.max(1, s.n)
	local tags = {}
	local function Tag(on, name) if on then tags[#tags + 1] = name end end
	local inInstance, kind = IsInInstance()
	Tag(s.resting / n > 0.5, "city")
	Tag(s.platesMax >= 20, "crowd")
	Tag(s.fight > 0, "fight")
	Tag((s.moving.first + s.moving.second) / n > 0.3, "moving")
	Tag(s.moving.first / math.max(1, s.first) < 0.1 and s.taxi == 0, "still")
	Tag(s.mounted / n > 0.5, "mounted")
	Tag(s.flying / n > 0.3, "flying")
	Tag(s.taxi > 0, "taxi")
	Tag((tonumber(GetNumGroupMembers and GetNumGroupMembers()) or 0) > 0, "group")
	Tag(inInstance == true, "instance")
	Tag(inInstance == true and kind == "party", "dungeon")
	Tag(inInstance == true and kind == "raid", "raid")
	Tag(true, "turning")
	header.situation = table.concat(tags, ",")
	header.phases = ("still or as you were 0-%d s, the camera turned in short bursts %d-%d s"):format(HERE.turnAt,
		HERE.turnAt, HERE.seconds)
	header.platesUp = ("%.1f avg, %d max"):format(s.plates / n, s.platesMax)
	header.plateEvents = ("%.1f"):format(rate)
	header.level = tostring(UnitLevel("player"))
	header.class = tostring(select(2, UnitClass("player")))
	header.instance = tostring(kind or "none")
	return header.situation
end

-- (The three newest here-minutes kept: each is a few MB in the saved file.)
local function TrimHere(r)
	local list, minutes = {}, ns.SimCalibrationMinutes() or {}
	for key in pairs(minutes) do
		if type(key) == "string" and key:find("^here%-") then list[#list + 1] = key end
	end
	table.sort(list)
	for i = 1, #list - HERE.keep do
		minutes[list[i]] = nil
		r:Log("simhere dropped an older minute from the saved file: " .. list[i])
	end
end

-- The frames pass's "death and minimap" part (Frames.lua, from its ev3 mark
-- to tick3) taken apart: each call in it, once a frame for PARTS.frames
-- frames with the collector paused, its KB and ms a call. The bench's row was
-- 0 KB against the game's 5.07 a call (here-1203-0524) and which call makes
-- it wasn't known. ns.IsHuntingPrey looks once a second: "forced" looks every
-- call (its widget walk's own cost), "paced" as the pass asks. ChatCamImmersive
-- and IsMinimapKeptInZone are kept for the frame (ns.OncePerFrame): the first
-- call a frame does the work, whoever makes it. The settings that let the
-- pass reach each part logged with them (its "or" stops at the first yes).
local PARTS = { frames = 90 }
local function PartList()
	local function Sets()
		local manager = C_UIWidgetManager
		local n = 0
		for _, call in ipairs(Core.WIDGET_SETS or {}) do
			local okSet, setID = pcall(manager and manager[call] or function() end)
			if okSet and type(setID) == "number" then
				local ok, list = pcall(manager.GetAllWidgetsBySetID, setID)
				n = n + (ok and type(list) == "table" and #list or 0)
			end
		end
		return n
	end
	return {
		{ "DeathCinematicWanted", function() return ns.DeathCinematicWanted and ns.DeathCinematicWanted() end },
		{ "ChatCamImmersive (once a frame)", function() return ns.ChatCamImmersive and ns.ChatCamImmersive() end },
		{ "EditModeActive", function() return ns.EditModeActive and ns.EditModeActive() end },
		{ "IsIndoors", function() return IsIndoors and ns.Flag(IsIndoors()) end },
		{ "HasTrackedQuest", function() return ns.HasTrackedQuest and ns.HasTrackedQuest() end },
		{ "IsHuntingPrey forced", function() return ns.IsHuntingPrey and ns.IsHuntingPrey(GetTime(), true) end },
		{ "IsHuntingPrey paced", function() return ns.IsHuntingPrey and ns.IsHuntingPrey(GetTime()) end },
		{ "IsMinimapKeptInZone (once a frame)", function() return ns.IsMinimapKeptInZone and ns.IsMinimapKeptInZone() end },
		{ "AlwaysTickOn minimap", function() return ns.AlwaysTickOn and ns.AlwaysTickOn("minimap") end },
		{ "AlwaysTickOn waypoint", function() return ns.AlwaysTickOn and ns.AlwaysTickOn("waypoint") end },
		{ "GetAllWidgetsBySetID, the 4 sets (game call)", Sets },
		{ "GetActivePreyQuest (game call)", function()
			return C_QuestLog and C_QuestLog.GetActivePreyQuest and C_QuestLog.GetActivePreyQuest()
		end },
	}
end
local partsDriver = CreateFrame("Frame")
partsDriver:Hide()
partsDriver:SetScript("OnUpdate", function()
	local p = PARTS.run
	if not p or p.frames >= PARTS.frames then return end
	p.frames = p.frames + 1
	for _, part in ipairs(p.list) do
		local kb0, t0 = collectgarbage("count"), debugprofilestop()
		local ok, answer = pcall(part[2])
		local ms, kb = debugprofilestop() - t0, collectgarbage("count") - kb0
		local m = p.results[part[1]]
		m.kb, m.ms, m.calls = m.kb + kb, m.ms + ms, m.calls + 1
		m.answer = ok and tostring(answer) or ("error " .. tostring(answer):sub(1, 80))
	end
end)

local function DeathMinimapParts(r)
	local list, results = PartList(), {}
	for _, part in ipairs(list) do results[part[1]] = { kb = 0, ms = 0, calls = 0 } end
	PARTS.run = { list = list, results = results, frames = 0 }
	collectgarbage("collect")
	collectgarbage("stop")
	partsDriver:Show()
	r:Sleep(PARTS.frames / 30 + 0.5)
	local waited = 0
	while PARTS.run.frames < PARTS.frames and waited < 10 do
		r:Sleep(0.5)
		waited = waited + 0.5
	end
	partsDriver:Hide()
	collectgarbage("restart")
	local frames = PARTS.run.frames
	PARTS.run = nil
	local db = ns.db or {}
	r:Log(("simhere parts settings|minimapIndoors %s|minimapKeepQuest %s (for %s min)|minimapKeepPrey %s|minimapKeepZones "
		.. "%s|deathKeepGroups %s|HasPreyHunts %s|frames %d"):format(tostring(db.minimapIndoors),
		tostring(db.minimapKeepQuest), tostring(db.minimapKeepQuestFor), tostring(db.minimapKeepPrey),
		tostring(db.minimapKeepZones), tostring(db.deathKeepGroups ~= nil), tostring(ns.HasPreyHunts and ns.HasPreyHunts()),
		frames))
	local logged = 0
	for _, part in ipairs(list) do
		local m = results[part[1]]
		if m.calls > 0 then
			logged = logged + 1
			r:Log(("simhere part|%s|%.3f KB a call|%.4f ms a call|%d calls|answer %s"):format(part[1], m.kb / m.calls,
				m.ms / m.calls, m.calls, m.answer))
		end
	end
	r:Verdict(logged == #list, ("death and minimap: %d of %d parts timed over %d frames"):format(logged, #list, frames))
end

local function HerePutBack()
	hereWatch:Hide()
	here.on, here.token = false, nil
	partsDriver:Hide()
	PARTS.run = nil
	return TurnPutBack()
end

ns.TestKit.Define({
	name = "simhere",
	key = "simHereTest",
	title = "Simulation recording: here, whatever is going on",
	about = "a minute of whatever is going on where you are, recorded and profiled together for the replay bench "
		.. "(the first half as you stand, the second with the test turning the camera in short bursts), saved as a "
		.. "new minute; first what the game runs as frames come into view and go, last the frames pass's death and "
		.. "minimap part's calls timed one by one",
	needs = "nothing: anywhere, any character (the queue's note says which situation is wanted)",
	cineMode = true,
	gamepad = false, -- (as the other minutes')
	files = { "Dev/SimCalibrateTest.lua", "Tools/sim/recorder/SimCore.lua" },
	context = Context,
	putBack = HerePutBack,
	steps = {
		{ key = "scripts", title = "what the game runs as frames come into view and go (OnShow, OnHide, IsVisible)",
			run = function(r)
				local ok, line = pcall(ns.SimScriptsProbe)
				r:Log("simhere scripts|" .. tostring(line))
				-- (The frames the recorder maps besides Cinematic's: which this client has.)
				local have, lack = {}, {}
				for _, path in ipairs(Core.EXTRA_ROOTS or {}) do
					local list = Core.Resolve(path) and have or lack
					list[#list + 1] = path
				end
				r:Log(("simhere extra frames|have: %s|lack: %s"):format(table.concat(have, ", "), table.concat(lack, ", ")))
				r:Verdict(ok, "OnShow and OnHide order logged (the bench's stand-in is set against it offline)")
			end },
		{ key = "minute", title = "a minute of whatever is going on: half as you are, half turning in short bursts",
			run = function(r)
				r:WaitFor(("Wherever the situation is (the queue's note says which), then click Ready: hands off about "
					.. "90 s. The first %d s as you are (stand, ride or fight: the recording takes what happens), then "
					.. "the test turns the camera itself in short bursts (%.1f s, then %.1f s still).\nYou are now: level "
					.. "%s %s in %s, %d nameplates up."):format(HERE.turnAt, TURN.burst, TURN.pause,
					tostring(UnitLevel("player")), tostring(UnitClass("player")), tostring(GetRealZoneText() or "?"),
					PlatesUp()), { buttons = { "Ready" } })
				local key = "here-" .. date("%m%d-%H%M")
				local was = ns.simCalibrateSeconds
				ns.simCalibrateSeconds = ns.simCalibrateSeconds or HERE.seconds
				here.samples = { n = 0, first = 0, second = 0, moving = { first = 0, second = 0 }, mounted = 0,
					flying = 0, taxi = 0, fight = 0, resting = 0, plates = 0, platesMax = 0 }
				here.started, here.since, here.on = GetTime(), 0, true
				plateCount.n, plateCount.on = 0, true
				hereWatch:Show()
				-- (The camera turned from half way: a timer, as Calibrate's loop only sleeps.)
				local token = {}
				here.token = token
				local turnAt = math.min(HERE.turnAt, ns.simCalibrateSeconds / 2)
				C_Timer.After(turnAt, function()
					if here.token ~= token then return end
					if Core.StreamMark then Core.StreamMark("turning starts") end
					Turner(true)
				end)
				Calibrate(r, key, "Hands off: as you are, then the test turns the camera in short bursts")
				Turner(false)
				hereWatch:Hide()
				here.on, here.token = false, nil
				plateCount.on = false
				ns.simCalibrateSeconds = was
				local minutes = ns.SimCalibrationMinutes()
				local target = minutes and minutes[key]
				local header = target and target.header
				if not header then return r:Fail("minute: nothing saved") end
				local rate = plateCount.n / math.max(0.1, GetTime() - here.started)
				local tags = Situation(header, here.samples, rate)
				header.turning = ("from %d s: bursts of %.1f s at %.2f, %.1f s still between; %d bursts"):format(turnAt,
					TURN.burst, TURN.speed, TURN.pause, turning.bursts)
				TrimHere(r)
				r:Log(("simhere|%s|situation %s|plates %s, came or went %s a second|%s"):format(key, tags,
					header.platesUp, header.plateEvents, header.turning))
				r:Verdict(true, ("saved as %s (%s): python -I Tools/sim/convert.py --calibration"):format(key, tags))
			end },
		{ key = "parts", title = "the frames pass's death and minimap part taken apart: each call's KB and ms, as you are",
			seconds = 5, run = DeathMinimapParts },
	},
})
