-- The Profiler's on-screen readout (ProfilerPage.lua: Show on screen), offline,
-- Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/profilerreadout.lua [forever|retail] < /dev/null
-- The page's once-a-second sampler run with made-up game figures: the readout
-- shows only with the page on and its switch on, says All addons as the game's
-- AddOn list works it out (overall / app) and Cinematic as the page's Now
-- (addon / app), hides when the page goes off, keeps where it was dragged, and
-- costs little garbage a tick. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local tickers = {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	C_Timer.NewTicker = function(every, fn)
		tickers[#tickers + 1] = { every = every, fn = fn }
		return { Cancel = function() end }
	end
end)
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local sample
for _, ticker in ipairs(tickers) do
	local info = debug.getinfo(ticker.fn, "S")
	if ticker.every == 1 and info.source:find("ProfilerPage") then sample = ticker.fn end
end
Check(sample ~= nil, "found the page's once-a-second sampler")
if not sample then
	print("1 FAILED")
	return
end
-- The game's figures, ms a frame: the frame 10, every addon 0.2, Cinematic 0.04.
local figures = { app = 10, overall = 0.2, addon = 0.04 }
C_AddOnProfiler = {
	GetAddOnMetric = function() return figures.addon end,
	GetOverallMetric = function() return figures.overall end,
	GetApplicationMetric = function() return figures.app end,
}
if type(Enum) ~= "table" then Enum = {} end
rawset(Enum, "AddOnProfilerMetric", { LastTime = 1, RecentAverageTime = 2, PeakTime = 3, SessionAverageTime = 4 })
-- luacheck: pop
local db = ns.GetDB()
local function Readout() return rawget(_G, "CinematicCPUReadout") end
local function Shown() local r = Readout() return r ~= nil and r:IsShown() == true end

Check(db.profilerReadout == false and db.profilerReadoutAt == false, "off to start with, no place saved")
db.profilerPage, db.profilerReadout = false, true
sample()
Check(not Shown(), "page off, readout switch on: not shown (the page's switch gates it)")
Check(Readout() == nil, "...and not even made")
db.profilerPage, db.profilerReadout = true, false
sample()
Check(not Shown(), "page on, readout switch off: not shown")
db.profilerReadout = true
sample()
Check(Shown(), "page on, readout switch on: shown")
local text = Readout() and Readout().text:GetText() or ""
Check(text:find("All addons |cffffd1002.0%|r", 1, true) ~= nil, "All addons 2.0% (overall / app): " .. text)
Check(text:find("Cinematic |cffffd1000.4%|r", 1, true) ~= nil, "Cinematic 0.4% (addon / app): " .. text)
figures.overall, figures.addon = 0.5, 0.1
sample()
text = Readout().text:GetText() or ""
Check(text:find("5.0%", 1, true) and text:find("1.0%", 1, true), "the next second's figures: " .. text)
-- A figure that makes no sense (Cinematic more than the frame): kept as it was.
figures.addon = 20
sample()
Check(Readout().text:GetText() == text, "a figure out of step (after a loading screen) leaves the last line")
figures.addon = 0.1
-- The switches turning it off: at once, not the next second.
db.profilerReadout = false
ns.ProfilerReadoutShow()
Check(not Shown(), "readout switch off: hidden at once")
db.profilerReadout = true
ns.ProfilerReadoutShow()
Check(Shown(), "back on: shown at once")
db.profilerPage = false
sample()
Check(not Shown(), "page off: hidden at the next sample")
db.profilerPage = true
sample()
-- Dragged: where it was let go is kept, and used from then on.
local readout = Readout()
readout._scripts.OnDragStop(readout)
local at = db.profilerReadoutAt
Check(type(at) == "table" and at.x == 0 and at.y == 20, ("dragged: kept at %s, %s"):format(tostring(at and at.x),
	tostring(at and at.y)))
-- Garbage a second, the readout on against off (the sampler's own push is in both).
local function KB(on, ticks)
	db.profilerReadout = on
	sample()
	collectgarbage("collect")
	collectgarbage("stop")
	local before = collectgarbage("count")
	for _ = 1, ticks do sample() end
	local made = collectgarbage("count") - before
	collectgarbage("restart")
	return made / ticks
end
local off, on = KB(false, 200), KB(true, 200)
print(("(a sample: %.3f KB with the readout off, %.3f KB on)"):format(off, on))
Check(on - off < 0.5, ("the readout adds %.3f KB a second (under 0.5)"):format(on - off))
-- What you did each second (2026-12-06, /perf: "why does it jump moving and
-- turning in a city?"): standing 0, moved 1, turned the camera 2, jumped 4,
-- added up, saved with each sample, and the digest's CineMode line by each.
do
	local looking = false
	-- (A clock that moves a second a sample: the stand-in's GetTime stays at 0,
	-- so a camera input never made (ns.GetLastCameraInput 0) read as one since
	-- the last sample, 0 >= 0, and every second as turned.)
	local clock = 100
	GetTime = function() return clock end -- luacheck: ignore 121
	local sample = function() clock = clock + 1 return sample() end
	IsMouselooking = function() return looking end -- luacheck: ignore 121
	ns.lastCinematic, ns.playerMoving = true, false
	sample() -- (marks cleared)
	sample() -- standing
	wow.Fire("PLAYER_STARTED_MOVING")
	sample() -- moved
	wow.Fire("PLAYER_STOPPED_MOVING")
	ns.playerMoving = false
	looking = true
	sample() -- turned (the mouse turning the camera)
	looking = false
	local jumps = type(JumpOrAscendStart) == "function"
	if jumps then JumpOrAscendStart() end
	sample() -- jumped (the game's hooked jump), or standing with no jump in the stand-in
	-- (The stand-in's addon count is a stub: none, for the save's addon list.)
	if C_AddOns then C_AddOns.GetNumAddOns = function() return 0 end end -- luacheck: ignore 122
	GetNumAddOns = function() return 0 end -- luacheck: ignore 121
	wow.Fire("PLAYER_LOGOUT")
	for _, w in ipairs(wow.warnings) do if w:find("LOGOUT") then print("  warn " .. w) end end
	local saved = CinematicDB and CinematicDB.profiler
	local doing = saved and saved.samples and saved.samples.doing or {}
	local n = #doing
	local got = ("%s,%s,%s,%s"):format(tostring(doing[n - 3]), tostring(doing[n - 2]), tostring(doing[n - 1]), tostring(doing[n]))
	local want = jumps and "0,1,2,4" or "0,1,2,0"
	Check(got == want, ("each second's doing saved: standing, moved, turned, jumped = %s (want %s)"):format(got, want))
	local digest = saved and table.concat(saved.digest or {}, " | ") or ""
	Check(digest:find("CineMode moving:", 1, true) ~= nil and digest:find("CineMode turning:", 1, true) ~= nil,
		"the digest has a CineMode line by what you did")
end
-- Where each second was (2026-12-07, "standing in stormwind cpu usage used to
-- be really low": the saved seconds couldn't say where). The zone read on the
-- game's zone events, saved as an index into the saved zones list; a restored
-- session's seconds keep their zone names when the new session's list differs.
do
	local zone = "Stormwind City"
	GetRealZoneText = function() return zone end -- luacheck: ignore 121
	wow.Fire("ZONE_CHANGED_NEW_AREA")
	sample()
	sample()
	zone = "Elwynn Forest"
	wow.Fire("ZONE_CHANGED_NEW_AREA")
	sample()
	wow.Fire("PLAYER_LOGOUT")
	local saved = CinematicDB and CinematicDB.profiler or {}
	local zones, list = saved.samples and saved.samples.zone or {}, saved.zones or {}
	local n = #zones
	local got = ("%s,%s,%s"):format(tostring(list[zones[n - 2]]), tostring(list[zones[n - 1]]), tostring(list[zones[n]]))
	Check(got == "Stormwind City,Stormwind City,Elwynn Forest", "each second's zone saved: " .. got)
	Check(type(saved.savedAt) == "number", "the save's time kept for analyze.py's day line: " .. tostring(saved.savedAt))
	-- (A zone made per sample would be garbage a second: the zone is a number copied.)
	local before = #list
	for _ = 1, 20 do sample() end
	Check(#(CinematicDB.profiler.zones or {}) == before, "no new zone names while standing in one zone")
	-- The next session's list starts in another order: the restored seconds' names stay.
	local restoredZones = { "Elwynn Forest", "Stormwind City" }
	local restoredIndex = {}
	for i = 1, n do restoredIndex[i] = list[zones[i]] == "Stormwind City" and 2 or (list[zones[i]] and 1 or 0) end
	saved.zones, saved.samples.zone = restoredZones, restoredIndex
	wow.Fire("PLAYER_LOGOUT")
	local again = CinematicDB.profiler
	local z2, l2 = again.samples.zone, again.zones
	local m = #z2
	local tail = ("%s,%s"):format(tostring(l2[z2[m - 1]]), tostring(l2[z2[m]]))
	Check(tail == "Elwynn Forest,Elwynn Forest", "the samples' zones saved again unchanged: " .. tail)
end
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
