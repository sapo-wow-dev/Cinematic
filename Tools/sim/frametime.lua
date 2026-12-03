-- Cinematic's milliseconds a frame on the replay bench, in the game's
-- milliseconds, set against the game's profiled rows. The bench's Lua time
-- (os.clock) times how much slower the game's Lua is (the Lua speed probe,
-- Tools/sim/recorder/SimCore.lua, timed in both), plus the game's own time in
-- the calls and reads each job made (Tools/sim/callcost.lua, direct): what
-- the game's profiler counts in a row. And the game's work for our calls a
-- second (each call's frame cost: text laid out again and the like).
-- From the repo root:
--   python -I Tools/offline/run.py Tools/sim/frametime.lua <scenario> [--log <game log>] [--saved <file>|none]
--     [--top <n>]
-- <scenario>: Tools/sim/scenarios/<name>.lua or a path. The game's rows: the
-- recording's own (header.gameMs: /cine debug simcalturn's profiled turning
-- window, right after its minute), or with --log a perf log's "turning,
-- profiled" block (/cine debug perf step 16, Dev/PerfTest.lua: qfb78).
-- Within 2x a frame: "ok"; else the ratio, bench over game. The bench plays
-- with Cinematic's profiling on, as the game's rows were taken, and the saved
-- settings (as garbage.lua finds them). Worst single calls aren't compared:
-- the bench's os.clock ticks a millisecond on Windows, coarser than a call.
-- luacheck: push ignore 111 112 113
local args = arg or {}
local name, logPath, saved, top
local i = 1
while args[i] do
	local a = args[i]
	if a == "--log" then logPath, i = args[i + 1], i + 1
	elseif a == "--saved" then saved, i = args[i + 1], i + 1
	elseif a == "--top" then top, i = tonumber(args[i + 1]), i + 1
	else name = a end
	i = i + 1
end
top = top or 20
if not name then
	print("usage: frametime.lua <scenario> [--log <game log>] [--saved <file>|none] [--top <n>]")
	os.exit(1)
end

-- The game's rows: name -> { ms, calls, worst, kb, parent }, the order, us
-- (the game's own ms a frame for Cinematic), fps, plates a second.
local function FromHeader(h)
	if type(h.gameMs) ~= "table" or not next(h.gameMs) then return nil end
	local game = { rows = {}, order = {}, us = tonumber(h.gameMsUs), fps = tonumber(h.gameMsFps),
		plates = tonumber(h.gameMsPlates), total = tonumber(h.gameMsTotal),
		from = ("the recording's own profiled turning window (%s s at %s fps)"):format(tostring(h.gameMsSeconds),
			tostring(h.gameMsFps)) }
	for rowName, v in pairs(h.gameMs) do
		game.rows[rowName] = { ms = tonumber(v[1]) or 0, calls = tonumber(v[2]) or 0, worst = tonumber(v[3]) or 0,
			kb = tonumber(v[4]) or 0, parent = v[5] }
		game.order[#game.order + 1] = rowName
	end
	return game
end
local function FromLog(path)
	local f = io.open(path, "r")
	if not f then return nil, "no such log: " .. tostring(path) end
	local game = { rows = {}, order = {}, from = path }
	local on, parent = false, nil
	for line in f:lines() do
		local text = line:gsub("\r", ""):gsub("^%d+:%d+:%d+%s?", "")
		-- (The plate setup each window ran with: Dev/TestKit.lua's r:PlateSetup.)
		local setup = text:match("; plate setup (%a+)$")
		if setup then game.setups = game.setups or {} game.setups[setup] = true end
		if text:find("turning, profiled (its own cost in", 1, true) then
			game.us = tonumber(text:match("; us ([%d.]+) ms a frame"))
			game.plates = tonumber(text:match("plates come or gone ([%d.]+) a second"))
		elseif text:find("turning, profiled: ", 1, true) and text:find("ms a frame in the rows", 1, true) then
			on = true
			game.total = tonumber(text:match("profiled: ([%d.]+) ms a frame"))
			game.fps = tonumber(text:match("at ([%d.]+) fps"))
		elseif on then
			local child, rowName, ms, calls, worst, kb = text:match(
				"^%s+(>?)%s*(.-): ([%d.]+) ms a frame, ([%d.]+) calls a frame, worst ([%d.]+) ms, ([%d.]+) KB a second")
			if rowName then
				if child == "" then parent = rowName end
				game.rows[rowName] = { ms = tonumber(ms), calls = tonumber(calls), worst = tonumber(worst), kb = tonumber(kb),
					parent = child ~= "" and parent or nil }
				game.order[#game.order + 1] = rowName
			else
				on = false
			end
		end
	end
	f:close()
	if not next(game.rows) then return nil, "no \"turning, profiled\" rows in " .. path end
	return game
end

-- The dev copy's saved file on the recording's client (Tools/sim/saved.lua).
local SavedFile = dofile("Tools/sim/saved.lua")

local path = name:find("%.lua$") and name or ("Tools/sim/scenarios/" .. name .. ".lua")
local file = io.open(path, "r")
if not file then
	print("no scenario " .. path)
	os.exit(1)
end
file:close()
local scenario = dofile(path)
local h = scenario.header or {}
local game, why
if logPath then
	game, why = FromLog(logPath)
else
	game = FromHeader(h)
	why = "the recording has no profiled rows (header.gameMs: /cine debug simcalturn's)"
end
-- The plate setup: the game's rows and the recording's must be the same one
-- (crowd or yours), or the plates a second they ran with aren't (2026-12-03:
-- qcc8b 40 plates vs q9e16 2, set against one recording). A recording made
-- before headers said (no plateSetup) or a log before its lines did: said so.
do
	local mine = h.plateSetup
	local theirs = game and game.setups and next(game.setups)
	if game and game.setups and next(game.setups, theirs) then
		print("PLATE SETUPS MIXED in " .. tostring(logPath) .. ": not compared")
		os.exit(2)
	end
	if logPath then
		if mine and theirs and mine ~= theirs then
			print(("PLATE SETUPS DIFFER: the recording's %s, the log's %s: not compared (make both with one)"):format(mine,
				theirs))
			os.exit(2)
		end
		print(("plate setup: the recording's %s, the log's %s%s"):format(tostring(mine or "not saved"),
			tostring(theirs or "not logged"), (mine and theirs) and "" or " (NOT CHECKED: one of them doesn't say)"))
	else
		print("plate setup: " .. tostring(mine or "not saved (a recording from before 2026-12-03)")
			.. (h.plateSettings and (" (" .. tostring(h.plateSettings) .. ")") or ""))
	end
end
local client = h.client or "forever"
if saved == "none" then saved = nil else saved = saved or SavedFile(client) end
local Bench = dofile("Tools/sim/bench.lua")
local frameMap = Bench.FrameMap(scenario, client)
local bench = Bench.New({ client = client, fps = math.floor((tonumber(h.fps) or 60) + 0.5), saved = saved,
	frameMap = frameMap, plateMap = scenario.plateMap })
-- (The bench's Lua pace timed before the play and after, their mean the
-- scale's: a pace that changes during the play moves it too. Bench.LuaScale.)
Bench.TimeLuaProbe()
bench:Play(scenario, {})
Bench.TimeLuaProbe()
local rows = bench:JobRows()
local byName = {}
for _, row in ipairs(rows) do byName[row.name] = row end

-- The bench's row for a game row: the same name; a "loop <file>:<line>" the
-- bench's loop in that file nearest that line (lines move as code changes).
local function BenchRow(gameName)
	if byName[gameName] then return byName[gameName] end
	local file, line = gameName:match("^loop (.-):(%d+)$")
	if not file then return nil end
	local best, bestGap
	for _, row in ipairs(rows) do
		local bfile, bline = row.name:match("^loop (.-):(%d+)$")
		if not bfile then bfile, bline = row.name:match("^frame: SetOnUpdate (.-):(%d+)$") end
		if bfile and (bfile == file or bfile:sub(-#file - 1) == "/" .. file) then
			local gap = math.abs(tonumber(bline) - tonumber(line))
			if not bestGap or gap < bestGap then best, bestGap = row, gap end
		end
	end
	return best
end

local out = {}
local function Say(fmt, ...) out[#out + 1] = select("#", ...) > 0 and fmt:format(...) or fmt end
local seconds = bench:Seconds()
local cost = Bench.CallCost()
local scale, benchProbe, how = Bench.LuaScale(cost)
local plates = ((bench.count.events.NAME_PLATE_UNIT_ADDED or 0) + (bench.count.events.NAME_PLATE_UNIT_REMOVED or 0))
	/ math.max(seconds, 1e-6)
Say("== frame time: %s | %s | %.0f s, %d frames | saved settings: %s", tostring(h.name or name), client, seconds,
	bench.count.frames, saved or "NONE (a fresh install)")
Say("costs: %s", cost and cost.measured and ("Tools/sim/callcost.lua, " .. tostring(cost.measured))
	or "NOT MEASURED (Tools/sim/callcost.lua; /cine debug simcalturn): no ms to give")
if how == "fitted" then
	Say("lua: the probe fitted at %.2f ms a run (callcost.lua luaProbeFitMs: %s; the game's own run %.2f), the "
		.. "bench's %.2f: the bench's Lua time x%.3f", cost.luaProbeFitMs, tostring(cost.luaProbeFitFrom),
		tonumber(cost.luaProbeMs) or 0, benchProbe or 0, scale or 0)
else
	Say("lua: the game's %.2f ms a probe run, the bench's %.2f: the bench's Lua time x%.3f", tonumber(cost and
		cost.luaProbeMs) or 0, benchProbe or 0, scale or 0)
end
do
	local times = Bench.LuaProbeTimes()
	Say("  (the bench's probe, the mean of its runs before the play and after: %.2f and %.2f ms)", times[1] or 0,
		times[2] or 0)
end
do
	local leak = bench:StandInLeak()
	Say("the stand-in's own Lua a call, taken off the jobs: %.3f us a call, %.3f a game read, %.3f a frame read",
		leak.call * 1e6, leak.read * 1e6, leak.frame * 1e6)
end
Say("plates came or went: bench %.1f a second%s", plates, game and game.plates and (", game %.1f"):format(game.plates) or "")
local us, lua = 0, 0
for _, job in pairs(bench.jobs) do
	if job.runs > 0 and job.entry then
		us = us + (bench:EstimateMs(job) or 0)
		local leak, calls = bench:StandInLeak(), 0
		for _, n in pairs(job.callsAll or {}) do calls = calls + n end
		lua = lua + math.max(0, job.cpuAll - calls * leak.call - (job.readsAll or 0) * leak.read
			- (job.frameReadsAll or 0) * leak.frame)
	end
end
local work = bench:GameWork()
Say("us, estimated: %.3f ms a frame (our Lua %.3f, the calls' and reads' own the rest)%s", us,
	lua * 1000 * (scale or 0) / math.max(bench.count.frames, 1),
	game and game.us and ("; game %.3f (its own measure), %s"):format(game.us,
		(function()
			local r = us / math.max(game.us, 1e-6)
			return (r >= 0.5 and r <= 2) and "ok" or ("x%.2f"):format(r)
		end)()) or "")
-- The probe ms that makes the bench's us the game's: the game's us less the
-- calls' and reads' own, over the bench's Lua a frame, times the bench's
-- probe run (callcost.lua luaProbeFitMs is fitted from this line, the middle
-- of a few runs).
if game and game.us and scale and benchProbe and lua > 0 then
	local rawMs = lua * 1000 / math.max(bench.count.frames, 1)
	local rest = us - rawMs * scale
	local fit = (game.us - rest) / rawMs
	Say("fits: luaProbeFitMs %.2f would give the game's us (the bench's Lua time x%.3f; bench Lua %.4f ms a frame, "
		.. "the calls' and reads' own %.4f, the bench's probe %.2f ms)", fit * benchProbe, fit, rawMs, rest, benchProbe)
end
Say("the game's work for our calls: %.3f ms a second, %.4f ms a frame", work.total,
	work.total * seconds / math.max(bench.count.frames, 1))
-- (The play's errors: a row that errors on the stand-in counts wrong, and Cinematic's
-- safety may stop it for the rest. Unsaid, a stop on the turning minute went unseen.)
local errs = {}
for text, n in pairs(bench.count.errors or {}) do errs[#errs + 1] = { text = text, n = n } end
table.sort(errs, function(a, b) return a.n > b.n end)
Say("errors on the bench: %s", #errs == 0 and "none" or tostring(#errs) .. " kind(s)")
for i = 1, math.min(#errs, 8) do Say("  x%d %s", errs[i].n, errs[i].text) end
if not game then
	Say("game: none (%s)", tostring(why))
else
	Say("game: %s", game.from)
	Say("")
	Say("-- the game's rows, the bench's estimate beside them: ms a frame within 2x is ok; KB a second likewise")
	Say("%8s %8s %-7s %8s %8s %-7s %8s %8s  %s", "game ms", "bench", "ms", "game KB", "bench", "KB", "game c/f",
		"bench", "row")
	table.sort(game.order, function(a, b) return game.rows[a].ms > game.rows[b].ms end)
	local function Verdict(g, b)
		if g <= 0 and b <= 0 then return "ok" end
		local r = b / math.max(g, 1e-6)
		return (r >= 0.5 and r <= 2) and "ok" or ("x%.2f"):format(r)
	end
	for k, rowName in ipairs(game.order) do
		if k > top then break end
		local g = game.rows[rowName]
		local b = BenchRow(rowName)
		local bms = b and b.estMs
		Say("%8.4f %8s %-7s %8.2f %8.2f %-7s %8.2f %8.2f  %s%s%s", g.ms, bms and ("%.4f"):format(bms) or "-",
			not b and "NO RUN" or (bms and Verdict(g.ms, bms) or "-"), g.kb, b and b.kbs or 0,
			b and Verdict(g.kb, b.kbs) or "NO RUN", g.calls, b and b.perFrame or 0, g.parent and "> " or "", rowName,
			b and b.name ~= rowName and (" (bench: " .. b.name .. ")") or "")
	end
end
print(table.concat(out, "\n"))
-- luacheck: pop
