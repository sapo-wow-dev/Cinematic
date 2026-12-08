-- The update tick's pace and its mouse probe timed apart (dev tool, offline,
-- Lua 5.1 via Tools/offline/run.py, the replay bench):
--   python -I Tools/offline/run.py Tools/offline/pacesplit.lua < /dev/null
-- 2026-12-08: one window, "tick: pace and mouse probe", held ns.Pace and the
-- mouse probe, so ns.HoverProbe's time sat in it and in its own row: the
-- pace looked costlier than the probe. Now "tick: pace" and "tick: mouse
-- probe" (only when the mouse moved). Checked, with the hover probe made to
-- take PROBE_MS: the old name gone; the pace's row never holds a probe; the
-- mouse probe's row does, and comes no more often than the pace's.
local PROBE_MS = 3
local SCENARIO = "Tools/sim/scenarios/calibrate-quest-forever.lua"

local Bench = dofile("Tools/sim/bench.lua")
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

local failed = 0
local function Check(ok, text, detail)
	print((ok and "PASS " or "FAIL ") .. text .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
	if not ok then failed = failed + 1 end
end

local scenario = dofile(SCENARIO)
local bench = Bench.New({ client = "forever", fps = 30, saved = SavedFile(),
	frameMap = Bench.FrameMap(scenario, "forever"), plateMap = scenario.plateMap })
local ns = bench.ns
bench:Play(scenario)
local dt = 1 / 30
local P = bench.state.player
if P.combat then
	P.combat = false
	bench:Fire("PLAYER_REGEN_ENABLED")
end
for _ = 1, 600 do bench:Step(dt) end
print(("STATE cine=%s faded=%s"):format(tostring(ns.lastCinematic),
	tostring(ns.FadedEntryCount and ns.FadedEntryCount())))

-- (Each ProfileAdd's name: how many, and its longest.)
local added, longest = {}, {}
local ProfileAdd = ns.ProfileAdd
ns.ProfileAdd = function(name, ms, ...)
	added[name] = (added[name] or 0) + 1
	if ms > (longest[name] or 0) then longest[name] = ms end
	return ProfileAdd(name, ms, ...)
end
-- (The hover probe made slow: PROBE_MS each, so whichever row holds it shows it.)
local probes, probe = 0, ns.HoverProbe
ns.HoverProbe = function(...)
	probes = probes + 1
	local stop = os.clock() + PROBE_MS / 1000
	while os.clock() < stop do end -- luacheck: ignore 541
	return probe(...)
end

-- (The bench's debugprofilestop is its own clock, which a busy wait doesn't
-- move: the real one while probing.)
local benchClock = _G.debugprofilestop
_G.debugprofilestop = function() return os.clock() * 1000 end
ns.profiling = true
for i = 1, 8 do
	bench.state.cursor = { (bench.state.cursor[1] or 0) + (i % 2 == 0 and -300 or 300), (bench.state.cursor[2] or 0) + 40 }
	for _ = 1, 10 do bench:Step(dt) end
end
ns.profiling = false
_G.debugprofilestop = benchClock
ns.HoverProbe, ns.ProfileAdd = probe, ProfileAdd

local pace, mouse = added["tick: pace"] or 0, added["tick: mouse probe"] or 0
Check(probes > 0, "the hover probe ran as the mouse moved (CineMode, frames faded)", probes)
Check(added["tick: pace and mouse probe"] == nil, "the old shared row is gone")
Check(pace > 0, "the pace timed", pace)
Check((longest["tick: pace"] or 0) < PROBE_MS, "the pace's row never holds a hover probe",
	("%.2f ms, probe %d ms"):format(longest["tick: pace"] or 0, PROBE_MS))
Check(mouse > 0 and (longest["tick: mouse probe"] or 0) >= PROBE_MS, "the mouse probe's row holds the hover probe",
	("%d, %.2f ms"):format(mouse, longest["tick: mouse probe"] or 0))
Check(mouse <= pace, "the mouse probe timed only when the mouse moved", ("%d of %d"):format(mouse, pace))
print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
os.exit(failed == 0 and 0 or 1)
