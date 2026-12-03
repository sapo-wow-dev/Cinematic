-- Cinematic's garbage and time by job on the replay bench, set against a game
-- run's (/cine debug perf's idle step, Dev/PerfTest.lua: "garbage by row",
-- collection paused, and "the game's profiler" ms a frame). So a question
-- about what Cinematic costs standing still can be weighed offline first.
-- From the repo root:
--   python -I Tools/offline/run.py Tools/sim/garbage.lua <scenario> [--log <game log>] [--saved <file>]
--     [--settle <s>] [--fps <n>] [--top <n>]
-- <scenario>: Tools/sim/scenarios/<name>.lua (or a path, or a synthetic one:
-- idle, city, fight). --log: a test log
-- (Tools/tests/logs/...testQueue_<id>Log-*.txt) with the perf idle step.
-- --saved: the dev copy's SavedVariables (CinematicDev.lua), the settings
-- played with (default: Forever's, found as the calibration finds it; "none"
-- a fresh install).
-- The bench plays with Cinematic's profiling on, as the game's rows were
-- taken. Each row is a job with its parts' garbage (the game's profiler
-- rows are). A game "loop <file>:<line>" row is the bench's frame loop made
-- at that line. Within 2x per call: "ok"; else the ratio, bench over game.
-- Time: the bench's os.clock per frame, the bench's own counting and the
-- stand-in's answers left out. Not calibrated to the game's milliseconds:
-- the order only (the game's order beside it).
-- luacheck: push ignore 111 112 113
local args = arg or {}
local name, logPath, saved, settle, fps, top, toc
local i = 1
while args[i] do
	local a = args[i]
	if a == "--log" then logPath, i = args[i + 1], i + 1
	elseif a == "--saved" then saved, i = args[i + 1], i + 1
	elseif a == "--settle" then settle, i = tonumber(args[i + 1]), i + 1
	elseif a == "--fps" then fps, i = tonumber(args[i + 1]), i + 1
	elseif a == "--top" then top, i = tonumber(args[i + 1]), i + 1
	elseif a == "--toc" then toc, i = args[i + 1], i + 1
	else name = a end
	i = i + 1
end
top = top or 25
if not name then
	print("usage: garbage.lua <scenario> [--log <game log>] [--saved <file>] [--settle <s>] [--fps <n>] [--top <n>]")
	os.exit(1)
end

-- The game's rows from a perf log: garbage by row (KB a second, calls a
-- frame, KB a call) and the profiler's ms a frame (the first idle block, in
-- CineMode). nil when the log has none.
local function ReadLog(path)
	local f = io.open(path, "r")
	if not f then return nil, "no such log: " .. tostring(path) end
	local game = { kb = {}, ms = {}, order = {} }
	local block
	for line in f:lines() do
		local text = line:gsub("\r", ""):gsub("^%d+:%d+:%d+%s?", "")
		if text:find("garbage by row", 1, true) then
			block = "kb"
			game.kbHeader = text:match("^%s*(.-)$")
			game.fps = tonumber(text:match("at ([%d.]+) fps"))
		elseif text:find("the game's profiler, us", 1, true) and not game.msHeader then
			block = "ms"
			game.msHeader = text:match("^%s*(.-)$")
		elseif text:find("the profiler off: our garbage", 1, true) then
			game.offKb = tonumber(text:match("our garbage ([%d.]+) KB"))
		else
			-- (The name up to the numbers: a part's name can hold a colon,
			-- "minimap reveal: quest areas look".)
			local row, rest = text:match("^%s+>?%s*(.-): ([%d.]+ KB a second.*)$")
			if not row then row, rest = text:match("^%s+>?%s*(.-): ([%d.]+ ms a frame.*)$") end
			if not row then rest = text:match("^%s+>?%s*.-: (.+)$") end
			local parent = rest and rest:match("%(under (.-)%)$")
			if block == "kb" and rest and rest:find("KB a call", 1, true) then
				local kbs, perFrame, kbCall = rest:match("^([%d.]+) KB a second, ([%d.]+) calls a frame, ([%d.]+) KB a call")
				if kbs then
					game.kb[row] = { kbs = tonumber(kbs), perFrame = tonumber(perFrame), kbCall = tonumber(kbCall),
						parent = parent }
					game.order[#game.order + 1] = row
				end
			elseif block == "ms" and rest and rest:find("ms a frame", 1, true) then
				local ms = rest:match("^([%d.]+) ms a frame")
				if ms and game.ms[row] == nil then game.ms[row] = tonumber(ms) end
			elseif not text:find("^%s") then
				block = nil
			elseif block == "ms" and not rest then
				block = nil
			end
		end
	end
	f:close()
	if not next(game.kb) and not next(game.ms) then return nil, "no perf idle rows in " .. path end
	return game
end

-- The dev copy's saved file on the recording's client (as
-- Tools/sim/calibrate.lua finds it). (Forever's for every client till
-- 2026-12-03: a retail minute played Forever's jumpWatchOn = false, and the
-- game's 17.7 KB/s "loop JumpWatch.lua:238" row ran 0 on the bench.)
local FOLDERS = { forever = "_forever_", retail = "_retail_", classic_era = "_classic_era_" }
local function SavedFile(client)
	local list = io.popen(('dir /b /s "C:\\Program Files (x86)\\World of Warcraft\\%s\\WTF\\Account\\CinematicDev.lua" 2>nul')
		:format(FOLDERS[client] or FOLDERS.forever))
	local found
	for line in (list and list:lines() or function() end) do
		line = line:gsub("\r", "")
		if line:find("\\Account\\[^\\]+\\SavedVariables\\CinematicDev%.lua$") then found = line end
	end
	if list then list:close() end
	return found
end

local game, why
if logPath then
	game, why = ReadLog(logPath)
	if not game then
		print(why)
		os.exit(1)
	end
end
local path = name:find("%.lua$") and name or ("Tools/sim/scenarios/" .. name .. ".lua")
local scenario
local file = io.open(path, "r")
if file then
	file:close()
	scenario = dofile(path)
else
	-- (A synthetic one by name, as run.lua takes: idle, city, fight.)
	local Synthetic = dofile("Tools/sim/synthetic.lua")
	if not Synthetic[name] then
		print("no scenario " .. name)
		os.exit(1)
	end
	scenario = Synthetic[name]()
end
local h = scenario.header or {}
local client = h.client or "forever"
-- (--saved none: a fresh install, as the offline test plays it.)
if saved == "none" then saved = nil else saved = saved or SavedFile(client) end
-- (No log: the game's rows the calibration minute itself measured, right after
-- it, doing the same (header.gameKb, Dev/SimCalibrateTest.lua): the same place
-- and moment as the recording.)
if not game and type(h.gameKb) == "table" and next(h.gameKb) then
	local gfps = tonumber(h.gameKbFps) or tonumber(h.fps) or 60
	game = { kb = {}, ms = {}, order = {}, fps = gfps,
		kbHeader = ("the minute's own garbage by row (%s fps, in a fight at its end: %s)"):format(tostring(h.gameKbFps),
			tostring(h.gameKbInFight)) }
	for rowName, v in pairs(h.gameKb) do
		local kbs, perFrame = tonumber(v[1]) or 0, tonumber(v[2]) or 0
		game.kb[rowName] = { kbs = kbs, perFrame = perFrame,
			kbCall = perFrame > 0 and kbs / (perFrame * gfps) or 0, parent = v[3] }
		game.order[#game.order + 1] = rowName
		-- (The rows' total, as the log's "KB a second in the rows": the top
		-- rows only, a row under another counted in it.)
		if not v[3] then game.rowsKb = (game.rowsKb or 0) + kbs end
	end
	table.sort(game.order, function(a, b) return game.kb[a].kbs > game.kb[b].kbs end)
end
fps = fps or math.floor((tonumber(h.fps) or (game and game.fps) or 60) + 0.5)
local Bench = dofile("Tools/sim/bench.lua")
local frameMap, mapFrom = Bench.FrameMap(scenario, client)
-- (The copy the game ran: the dev copy's verbose logging (ns.isDev) makes
-- garbage the release's doesn't, a trace line every power tick after a
-- cast: "Personal mana cost events" read 1.13 KB a call in the game's fight
-- minute, 0.06 on the release copy, 2026-12-02. --toc overrides.)
toc = toc or (tostring(h.addons or ""):find("CinematicDev", 1, true) and "CinematicDev.toc" or "Cinematic.toc")
local bench = Bench.New({ client = client, fps = fps, saved = saved, frameMap = frameMap, plateMap = scenario.plateMap,
	toc = toc })
bench:Play(scenario, { settle = settle })
local rows = bench:JobRows()
local byName = {}
for _, row in ipairs(rows) do byName[row.name] = row end

-- The bench's row for a game row's name: the same name, or for "loop
-- <file>:<line>" the frame loop made at that line ("frame: SetOnUpdate
-- Visions/QuestGlow.lua:1274").
local function BenchRow(gameName)
	if byName[gameName] then return byName[gameName] end
	local place = gameName:match("^loop (.+)$")
	if place then
		for _, row in ipairs(rows) do
			if row.name:find("^frame: ") and (row.name:sub(-#place - 1) == "/" .. place
				or row.name:sub(-#place - 1) == " " .. place) then
				return row
			end
		end
	end
end

local out = {}
local function Say(fmt, ...) out[#out + 1] = select("#", ...) > 0 and fmt:format(...) or fmt end
Say("== garbage by job: %s | %s | %s | %.0f s at %d fps | saved settings: %s | frame map: %s", tostring(h.name or name),
	client, toc, bench:Seconds(), fps, saved or "NONE (a fresh install)", mapFrom)
Say("the bench's state: quest log %d entries (%d tracked), auras %s, plates up at the end %d",
	#(scenario.questLog or {}), (function()
		local n = 0
		for _, e in ipairs(scenario.questLog or {}) do if e.watchType ~= nil and not e.isHeader then n = n + 1 end end
		return n
	end)(), scenario.auras and "recorded" or "none (not recorded)", (function()
		local n = 0
		for _ in pairs(bench.plates) do n = n + 1 end
		return n
	end)())
local total = 0
for _, job in pairs(bench.jobs) do
	if job.entry then total = total + job.kbAll end
end
Say("bench: %.1f KB a second in all (Cinematic's profiling on)%s", total / bench:Seconds(),
	game and ("; game: %s KB a second in the rows%s"):format(tostring(game.kbHeader and game.kbHeader:match(
		"([%d.]+) KB a second in the rows") or (game.rowsKb and ("%.1f"):format(game.rowsKb)) or "?"), game.offKb and (", %.1f with the profiler off"):format(game.offKb) or "")
		or "")
if game then
	Say("game: %s", tostring(game.kbHeader))
	Say("")
	Say("-- the game's rows (garbage by row), the bench's beside them: KB a call within 2x is ok")
	Say("%9s %9s %10s %10s %8s %8s %-9s  %s", "game KB/s", "bench", "game KB/c", "bench", "game c/f", "bench", "per call",
		"row")
	-- (A row whose file changed since the game loaded it: CHANGED, not weighed.)
	local changes = dofile("Tools/sim/codechange.lua").Load(h)
	Say("%s", changes and changes.Summary() or "code: the minute has no date: changes since it can't be told")
	local ok, off, changedRows = 0, 0, {}
	for _, rowName in ipairs(game.order) do
		local g = game.kb[rowName]
		local b = BenchRow(rowName)
		local verdict
		local changedPath, changedWhen
		if changes then changedPath, changedWhen = changes.For(rowName) end
		if changedPath then
			verdict = "CHANGED"
			changedRows[#changedRows + 1] = ("CHANGED %s: %s %s"):format(rowName, changedPath, changedWhen)
		elseif not b then
			verdict, off = "NO RUN", off + 1
		elseif g.kbCall <= 0 and b.kbCall <= 0 then
			verdict, ok = "ok", ok + 1
		else
			local ratio = b.kbCall / math.max(g.kbCall, 1e-6)
			if ratio >= 0.5 and ratio <= 2 then
				verdict, ok = "ok", ok + 1
			else
				verdict, off = ("x%.2f"):format(ratio), off + 1
			end
		end
		Say("%9.2f %9.2f %10.3f %10.3f %8.2f %8.2f %-9s  %s%s", g.kbs, b and b.kbs or 0, g.kbCall, b and b.kbCall or 0,
			g.perFrame, b and b.perFrame or 0, verdict, rowName, g.parent and (" (under " .. g.parent .. ")") or "")
	end
	Say("%d of %d rows within 2x a call%s", ok, ok + off,
		#changedRows > 0 and (", %d CHANGED (not weighed)"):format(#changedRows) or "")
	for _, line in ipairs(changedRows) do Say("%s", line) end
	if next(game.ms) then
		Say("")
		Say("-- time: the game's ms a frame and its order; the bench's os.clock ms a frame and its order (NOT calibrated)")
		local list = {}
		for rowName, ms in pairs(game.ms) do list[#list + 1] = { rowName, ms } end
		table.sort(list, function(a, b) return a[2] > b[2] end)
		local benchOrder = {}
		local sortedBench = {}
		for _, row in ipairs(rows) do sortedBench[#sortedBench + 1] = row end
		table.sort(sortedBench, function(a, b) return a.ms > b.ms end)
		for k, row in ipairs(sortedBench) do benchOrder[row.name] = k end
		Say("%8s %5s %9s %6s %6s  %s", "game ms", "rank", "bench ms", "rank", "time%", "row")
		for k, e in ipairs(list) do
			if k > top then break end
			local b = BenchRow(e[1])
			Say("%8.4f %5d %9.4f %6s %5.1f%%  %s", e[2], k, b and b.ms or 0, b and tostring(benchOrder[b.name]) or "-",
				b and b.share * 100 or 0, e[1])
		end
	end
	Say("")
	Say("-- the bench's biggest rows the game's list doesn't have")
	local shown = 0
	for _, row in ipairs(rows) do
		local inGame = false
		for _, rowName in ipairs(game.order) do
			if BenchRow(rowName) == row then inGame = true break end
		end
		if not inGame and not row.name:find("^frame: ") and not row.name:find("^event ") and not row.name:find("^timer ") then
			shown = shown + 1
			if shown > 10 then break end
			Say("%9.2f KB/s %8.3f KB a call %6.2f calls a frame  %s", row.kbs, row.kbCall, row.perFrame, row.name)
		end
	end
else
	Say("")
	Say("%8s %9s %8s %9s %6s  %s", "KB/s", "KB/call", "calls/fr", "bench ms", "time%", "job")
	for k, row in ipairs(rows) do
		if k > top then break end
		Say("%8.2f %9.3f %8.2f %9.4f %5.1f%%  %s%s", row.kbs, row.kbCall, row.perFrame, row.ms, row.share * 100, row.name,
			row.parent and (" (under " .. row.parent .. ")") or "")
	end
end
print(table.concat(out, "\n"))
-- luacheck: pop
