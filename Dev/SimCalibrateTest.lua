-- /cine debug simcalibrate: the replay bench's calibration (Tools/sim-plan.md
-- part 5). Cinematic runs as you play it (CineMode left alone, your own
-- settings), and for one minute at a time the game's events are recorded
-- (the recorder's stream, Tools/sim/recorder/SimCore.lua) while Cinematic's
-- profiler counts every section's calls (ns.StartProfile, quiet). The bench
-- then replays that same minute with the same saved settings, and
-- Tools/sim/calibrate.lua compares its runs a second per job with the
-- profiler's calls a second: where they differ, the bench is wrong and gets
-- fixed before its engine map is used. Steps:
--   1 first   where you are now: a busy city (stand still a minute) or by
--             mobs (play normally a minute), picked by a button
--   2 second  the other place's minute
-- (Either order: a test starts with the place you're in, not a trip.)
-- Each minute is saved in CinematicDB.simCalibration[<step>] (the lines, the
-- frames, a header with the profiler's counts). After the run:
--   python -I Tools/sim/convert.py --calibration
--   python -I Tools/offline/run.py Tools/sim/calibrate.lua
-- CVAR_UPDATE and CONSOLE_MESSAGE are left out of the recording: with
-- Cinematic on, most are its own writes, and the bench sends those itself
-- when Cinematic writes in the replay. Into CinematicDB.simCalibrateTestLog.
-- Dev copy only.
local _, ns = ...

local Core = ns.SimCore
local calibrateFirst -- (which place step 1 took: step 2 takes the other)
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

-- One minute: the stream and the profiler together.
local function Calibrate(r, key, ask)
	if ns.IsProfiling and ns.IsProfiling() then
		return r:Fail("a CPU recording is already running: stop it first (the Profiler page)")
	end
	local version, build, _, toc = GetBuildInfo()
	local header = { name = key, client = ClientName(), version = tostring(version), build = tostring(build),
		toc = tostring(toc), date = date("%Y-%m-%d %H:%M:%S"), zone = tostring(GetRealZoneText() or ""),
		subzone = tostring(GetSubZoneText() or ""), profile = tostring(ns.ActiveProfile and ns.ActiveProfile() or "?"),
		addons = Addons(), calibration = "game", left_out = "CVAR_UPDATE, CONSOLE_MESSAGE" }
	local target = { lines = {}, frames = {} }
	CinematicDB.simCalibration = CinematicDB.simCalibration or {}
	CinematicDB.simCalibration[key] = { header = header, lines = target.lines, frames = target.frames }
	local cine, frames = 0, 0
	local seconds = ns.simCalibrateSeconds or SECONDS
	r:Prompt(ask, ("Recording and profiling: %d seconds"):format(seconds), seconds, nil, key == "city")
	Core.readCombatLog = false
	local stream = Core.StartStream(target, { skip = { CVAR_UPDATE = true, CONSOLE_MESSAGE = true },
		frame = function()
			frames = frames + 1
			if ns.lastCinematic then cine = cine + 1 end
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
	r:Log(("simcal %s|%s s|events %d|fps %s|CineMode %.0f%% of frames|profiler %d names over %s s|profile %s")
		:format(key, header.length, stream.events, header.fps, (tonumber(header.cineShare) or 0) * 100, names,
			header.profileSeconds, header.profile))
	r:Verdict(stream.events > 0 and names > 0, ("%s: %d events recorded, %d profiled names"):format(key, stream.events, names))
end

ns.TestKit.Define({
	name = "simcalibrate",
	key = "simCalibrateTest",
	title = "Simulation calibration",
	about = "a minute standing in a city and a minute questing, recorded and profiled together, for the replay bench",
	needs = "a busy city (stand still a minute) and mobs to fight (a minute), in either order: it starts with where you are",
	cineMode = true, -- (Cinematic as you play it: CineMode left alone)
	gamepad = false, -- (the bench plays mouse and keyboard: the gamepad UI changes what Cinematic does)
	files = { "Dev/SimCalibrateTest.lua", "Tools/sim/recorder/SimCore.lua" },
	context = function()
		return ("calibration: profile %s, CineMode %s"):format(tostring(ns.ActiveProfile and ns.ActiveProfile()),
			tostring(ns.lastCinematic))
	end,
	putBack = function()
		if Core.Streaming() then Core.StopStream() end
		if ns.IsProfiling and ns.IsProfiling() then ns.StopProfile() end
		return "stream and profiler stopped"
	end,
	-- (Where you are first: the minute for that place, then the other. The
	-- user, 2026-12-01: tests sending them to a city, then a fight, then a
	-- city again are annoying; a test starts with the place they're in.)
	steps = {
		{ key = "first", title = "the minute for where you are now (a busy city, or by mobs), recorded and profiled",
			run = function(r)
				local _, which = r:WaitFor("Where are you? In a busy city (players and NPCs around): stand still a "
					.. "minute. By mobs to fight: play normally a minute. Out of a fight, then click where you are.",
					{ buttons = { "In a city", "By mobs" } })
				calibrateFirst = which
				if which == "By mobs" then
					Calibrate(r, "quest", "Play normally: walk to mobs and fight a few")
				else
					Calibrate(r, "city", "Hands off: stand still in the city")
				end
			end },
		{ key = "second", title = "the other minute (the city, or mobs), recorded and profiled", run = function(r)
			if calibrateFirst == "By mobs" then
				r:WaitFor("Now a busy city (players and NPCs around), out of fights, then click Ready: "
					.. "stand still a minute.", { buttons = { "Ready" } })
				Calibrate(r, "city", "Hands off: stand still in the city")
			else
				r:WaitFor("Now somewhere with mobs to fight, out of a fight, then click Ready: play normally "
					.. "a minute, walk to mobs and fight a few.", { buttons = { "Ready" } })
				Calibrate(r, "quest", "Play normally: walk to mobs and fight a few")
			end
		end },
	},
})
