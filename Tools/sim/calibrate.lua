-- The replay bench's calibration (Tools/sim-plan.md part 5): each minute the
-- calibration test recorded and profiled together (Dev/SimCalibrateTest.lua,
-- /cine debug simcalfight and simcalcity; converted with python -I Tools/sim/convert.py
-- --calibration into Tools/sim/scenarios/calibrate-*.lua) replayed on the
-- bench with the same saved settings, and each profiled name's runs a second
-- set against the game's profiler's calls a second. Where they differ by more
-- than TOLERANCE, the bench is wrong there: fixed before its engine map is
-- used. From the repo root:
--   python -I Tools/offline/run.py Tools/sim/calibrate.lua [scenario ...] [--saved <CinematicDev.lua>]
-- Writes Tools/sim/calibration/<scenario>.txt and prints the summary.
-- luacheck: push ignore 111 112 113
local TOLERANCE = 0.10 -- (10%: the game and the bench count the same minute)
local LOW = 0.5        -- (under this many calls a second on both sides: too few to weigh)
local WOW = "C:\\Program Files (x86)\\World of Warcraft"
local FOLDERS = { forever = "_forever_", retail = "_retail_", classic_era = "_classic_era_" }

local args = arg or {}
local names, savedArg = {}, nil
local i = 1
while args[i] do
	if args[i] == "--saved" then
		savedArg = args[i + 1]
		i = i + 1
	else
		names[#names + 1] = args[i]
	end
	i = i + 1
end
local DIR, OUT = "Tools/sim/scenarios", "Tools/sim/calibration"
if #names == 0 then
	local list = io.popen('dir /b "' .. DIR:gsub("/", "\\") .. '\\calibrate-*.lua" 2>nul')
	for line in (list and list:lines() or function() end) do
		local name = line:gsub("\r", ""):match("^(.-)%.lua$")
		if name then names[#names + 1] = name end
	end
	if list then list:close() end
end
if #names == 0 then
	print("no calibration scenarios (run /cine debug simcalfight or simcalcity, /reload, then python -I Tools/sim/convert.py "
		.. "--calibration)")
	os.exit(1)
end
table.sort(names)
-- Each scenario in a process of its own: two benches in one Lua state share
-- the stand-in's globals, and the second replay's unit frame hooks counted
-- nothing (calibrate-quest 0 runs with the city first, the game's rate alone;
-- 2026-12-01).
if #names > 1 then
	local failed = false
	for _, name in ipairs(names) do
		local cmd = ('python -I Tools/offline/run.py Tools/sim/calibrate.lua %s%s 2>&1'):format(name,
			savedArg and (' --saved "%s"'):format(savedArg) or "")
		local pipe = io.popen(cmd)
		io.write(pipe:read("*a"))
		local ok = pipe:close()
		if not ok then failed = true end
	end
	if failed then os.exit(1) end
	os.exit(0)
end
os.execute('mkdir "' .. OUT:gsub("/", "\\") .. '" 2>nul')

-- The dev copy's account saved file for a client (its CinematicDB: the settings played with).
local function SavedFile(client)
	if savedArg then return savedArg end
	local folder = FOLDERS[client]
	if not folder then return nil end
	local list = io.popen(('dir /b /s "%s\\%s\\WTF\\Account\\CinematicDev.lua" 2>nul'):format(WOW, folder))
	local found
	for line in (list and list:lines() or function() end) do
		line = line:gsub("\r", "")
		if line:find("\\Account\\[^\\]+\\SavedVariables\\CinematicDev%.lua$") then found = line end
	end
	if list then list:close() end
	return found
end

-- The player's own game settings: the client's Config.wtf, then the account's
-- config-cache.wtf over it (lines SET name "value"), as the game loads them.
-- The game writes them at a /reload or logout, so right after the calibration
-- run they're the ones played with.
local function GameSettings(client, saved)
	local values, files = {}, {}
	local folder = FOLDERS[client]
	if not folder then return values, files end
	local paths = { ("%s\\%s\\WTF\\Config.wtf"):format(WOW, folder) }
	local account = saved and saved:gsub("/", "\\"):match("^(.-\\Account\\[^\\]+)\\")
	if account then paths[#paths + 1] = account .. "\\config-cache.wtf" end
	for _, path in ipairs(paths) do
		local f = io.open(path, "r")
		if f then
			files[#files + 1] = path:match("[^\\]+$")
			for line in f:lines() do
				local name, value = line:match('^SET (%S+) "(.*)"')
				if name then values[name] = value end
			end
			f:close()
		end
	end
	return values, files
end

-- The fight list's rows as the bench's Cinematic answers them: the same
-- questions and format as Dev/SimCalibrateTest.lua's FightRows (keep the two
-- alike): "key=rule,cine,fight,hold;..." with 1, 0, - (no answer), ! (errored).
local function FightRows(ns)
	local function Mark(value)
		if value == nil then return "-" end
		return value and "1" or "0"
	end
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

local Bench = dofile("Tools/sim/bench.lua")
local CodeChange = dofile("Tools/sim/codechange.lua")
local anyOff = false
for _, name in ipairs(names) do
	local scenario = dofile(DIR .. "/" .. name .. ".lua")
	local h = scenario.header or {}
	local client = h.client or "forever"
	local fps = math.floor((tonumber(h.fps) or 60) + 0.5)
	local saved = SavedFile(client)
	local cvars, cvarFiles = GameSettings(client, saved)
	local cvarCount = 0
	for _ in pairs(cvars) do cvarCount = cvarCount + 1 end
	local frameMap, mapFrom = Bench.FrameMap(scenario, client)
	-- (The copy the game ran, by the minute's addons: the dev copy's verbose
	-- logging (ns.isDev) runs work the release copy doesn't, 2026-12-02.)
	local toc = tostring(h.addons or ""):find("CinematicDev", 1, true) and "CinematicDev.toc" or "Cinematic.toc"
	local bench = Bench.New({ client = client, fps = fps, saved = saved, cvars = cvars, frameMap = frameMap,
		plateMap = scenario.plateMap, toc = toc })
	-- (The fight list's rows asked at the moment the game's were, a second
	-- into the first fight: the same questions as Dev/SimCalibrateTest.lua's
	-- FightRows, so where they differ shows.)
	local benchRows
	local rowsAt = tonumber(h.fightRowsAt)
	if rowsAt and h.fightRows then
		local step = bench.Step
		bench.Step = function(self, dt)
			step(self, dt)
			if not benchRows and self.counting and self.now - self.start >= rowsAt then
				benchRows = FightRows(self.ns)
			end
		end
	end
	bench:Play(scenario)
	local seconds = bench:Seconds()
	local game = h.gameCalls or {}
	local rows, all = {}, {}
	for jobName in pairs(game) do all[jobName] = true end
	for jobName, job in pairs(bench.jobs) do
		if game[jobName] or job.runs / seconds >= LOW then all[jobName] = true end
	end
	-- (A job whose file changed since the game loaded it: CHANGED, not weighed.)
	local changes = CodeChange.Load(h)
	local ok, off, low, unnamed, changed = 0, 0, 0, 0, 0
	for jobName in pairs(all) do
		local g = tonumber(game[jobName]) or 0
		local job = bench.jobs[jobName]
		local b = job and job.runs / seconds or 0
		local verdict
		local changedPath, changedWhen
		if changes then changedPath, changedWhen = changes.For(jobName) end
		-- (The bench's own entries for code with no profiler name, an OnUpdate,
		-- handler or timer not inside a section: the game's profiler can't
		-- count those, so they can't be weighed here.)
		-- (And a hook of ours on a game call, the bench's "hook <method> <file>:<line>".)
		local entry = jobName:find("^frame: ") or jobName:find("^event %u") or jobName:find("^timer ")
			or jobName:find("^hook ")
		if g < LOW and b < LOW then
			verdict, low = "low", low + 1
		elseif entry and not game[jobName] then
			verdict, unnamed = "unnamed", unnamed + 1
		elseif changedPath then
			verdict, changed = "CHANGED", changed + 1
		elseif not game[jobName] then
			verdict, off = "BENCH ONLY", off + 1
		elseif b == 0 then
			verdict, off = "GAME ONLY", off + 1
		elseif math.abs(b - g) / g <= TOLERANCE then
			verdict, ok = "ok", ok + 1
		else
			verdict, off = ("OFF %+.0f%%"):format((b - g) / g * 100), off + 1
		end
		rows[#rows + 1] = { jobName, g, b, verdict, changedPath, changedWhen }
	end
	table.sort(rows, function(a, b)
		local x, y = math.max(a[2], a[3]), math.max(b[2], b[3])
		if x ~= y then return x > y end
		return a[1] < b[1]
	end)
	local out = {}
	local function Say(fmt, ...) out[#out + 1] = select("#", ...) > 0 and fmt:format(...) or fmt end
	Say("== calibration: %s | %s | %s s at %d fps | profile %s | saved settings: %s", name, client, tostring(h.length), fps,
		tostring(h.profile), saved or "NONE (a fresh install: not comparable)")
	Say("game settings: %d of yours (%s), the rest the console's defaults", cvarCount,
		#cvarFiles > 0 and table.concat(cvarFiles, ", ") or "none found")
	Say("CineMode: game %.0f%% of frames, bench %.0f%%; the game's off: %s", (tonumber(h.cineShare) or 0) * 100,
		bench.count.frames > 0 and bench.count.cineFrames / bench.count.frames * 100 or 0,
		h.cineOff == nil and "not recorded (an older recording)" or h.cineOff == "" and "never" or h.cineOff)
	if (h.unsureCalls or "") ~= "" then
		Say("the game's calls with their caller not said (a secret stack; recorded: %s): %s",
			h.unsureMarked and "marked, replayed as the game's" or "left out by this older recording", h.unsureCalls)
	end
	Say("names: %d ok (within %d%%), %d off, %d too few to weigh (under %.1f/s both), %d with no profiler name"
		.. " (bench entries the game can't count), %d CHANGED (their code saved since the game loaded it)", ok,
		TOLERANCE * 100, off, low, LOW, unnamed, changed)
	Say("%s", changes and changes.Summary() or "code: the minute has no date: changes since it can't be told")
	local standIns, calls, unmapped = 0, 0, 0
	for _ in pairs(frameMap or {}) do standIns = standIns + 1 end
	for _, n in pairs(bench.count.gameCalls) do calls = calls + n end
	for _ in pairs(bench.count.gameUnmapped) do unmapped = unmapped + 1 end
	local unsure = 0
	for _, n in pairs(bench.count.gameCallsUnsure) do unsure = unsure + n end
	Say("the game's frames: %d stand-ins (%s); the game's calls replayed: %d (%s; %d of them caller not said, "
		.. "replayed as the game's); frames not in the map: %d",
		standIns, mapFrom, calls, calls > 0 and "recorded" or "none in this recording", unsure, unmapped)
	local errors = 0
	for _, n in pairs(bench.count.errors) do errors = errors + n end
	Say("bench errors: %d", errors)
	for text, n in pairs(bench.count.errors) do Say("  x%d %s", n, tostring(text):sub(1, 300)) end
	if h.fightRows then
		-- (Rule, CineMode tick, fight tick, hold: "1", "0", "-" no answer.)
		local gameRows, benchMap, differ = {}, {}, {}
		for key, v in tostring(h.fightRows):gmatch("([^=;]+)=([^;]+)") do gameRows[#gameRows + 1] = { key, v } end
		for key, v in tostring(benchRows or ""):gmatch("([^=;]+)=([^;]+)") do benchMap[key] = v end
		for _, row in ipairs(gameRows) do
			if benchMap[row[1]] ~= row[2] then
				differ[#differ + 1] = ("%s game %s bench %s"):format(row[1], row[2], tostring(benchMap[row[1]]))
			end
		end
		Say("fight list rows at %s s (rule,cine,fight,hold): %d of %d differ%s", tostring(h.fightRowsAt), #differ,
			#gameRows, benchRows and "" or " (the bench never got there)")
		for _, line in ipairs(differ) do Say("  %s", line) end
	end
	Say("%10s %10s  %-12s %s", "game/s", "bench/s", "", "name")
	for _, row in ipairs(rows) do
		if row[4] ~= "low" and row[4] ~= "unnamed" then Say("%10.2f %10.2f  %-12s %s", row[2], row[3], row[4], row[1]) end
	end
	-- The profiler's counts (why things ran), the game's against the bench's.
	local counts, gameCounts = {}, h.gameCounts or {}
	for countName in pairs(gameCounts) do counts[countName] = true end
	for countName in pairs(bench.count.profileCounts or {}) do counts[countName] = true end
	local countRows = {}
	for countName in pairs(counts) do
		countRows[#countRows + 1] = { countName, tonumber(gameCounts[countName]) or 0,
			(bench.count.profileCounts[countName] or 0) / seconds }
	end
	table.sort(countRows, function(a, b)
		local x, y = math.max(a[2], a[3]), math.max(b[2], b[3])
		if x ~= y then return x > y end
		return a[1] < b[1]
	end)
	Say("-- the profiler's counts, a second (why things ran): game, bench%s", next(gameCounts) and ""
		or " (this minute was recorded before the test saved the game's: bench only)")
	for _, row in ipairs(countRows) do Say("%10.2f %10.2f  %s", row[2], row[3], row[1]) end
	Say("-- CHANGED: the row's file saved since the game loaded it (not weighed; record the minute again):")
	for _, row in ipairs(rows) do
		if row[4] == "CHANGED" then Say("CHANGED %s: %s %s", row[1], tostring(row[5]), tostring(row[6])) end
	end
	Say("-- no profiler name (runs a second on the bench; give the code a name to weigh it):")
	for _, row in ipairs(rows) do
		if row[4] == "unnamed" then Say("%10s %10.2f  %s", "", row[3], row[1]) end
	end
	local path = ("%s/%s.txt"):format(OUT, name)
	local f = assert(io.open(path, "w"))
	f:write(table.concat(out, "\n"), "\n")
	f:close()
	for k = 1, 7 do print(out[k]) end
	print("  -> " .. path)
	if off > 0 or errors > 0 then anyOff = true end
end
if anyOff then os.exit(1) end
-- luacheck: pop
