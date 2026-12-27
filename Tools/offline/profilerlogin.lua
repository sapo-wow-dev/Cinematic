-- /cine profiler login: the next load recorded from its first frame (ProfilerPage.lua), offline:
--   python -I Tools/offline/run.py Tools/offline/profilerlogin.lua [forever|retail] < /dev/null
-- Armed, the load starts it once (60 s, or as typed) without making the settings pages first; its
-- seconds count from the first frame, not the loading screen; stop cancels it. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local function Up(fn, wanted)
	for i = 1, 200 do
		local name, value = debug.getupvalue(fn, i)
		if not name then return nil end
		if name == wanted then return value end
	end
end
local said = {}
ns.Print = function(text) said[#said + 1] = tostring(text) end
local function Said(words)
	for _, text in ipairs(said) do if text:find(words, 1, true) then return true end end
	return false
end
local now = 1000
GetTime = function() return now end
CinematicDB = CinematicDB or {}
local watcher = Up(ns.StartProfile, "watcher")
local starter
for _, frame in ipairs(wow.frames) do
	local fn = frame._scripts and frame._scripts.OnEvent
	if fn and Up(fn, "LOGIN_SECONDS") then starter = frame end
end
if not (watcher and starter) then
	print("FAIL the recording's frame and the load's frame are found")
	os.exit(1)
end
local function Load()
	starter:RegisterEvent("PLAYER_ENTERING_WORLD") -- (as the file does at each load)
	wow.Fire("PLAYER_ENTERING_WORLD", false, true)
end
local function Frame(seconds)
	now = now + seconds
	watcher._scripts.OnUpdate(watcher, seconds)
end
local function Left() return math.floor((ns.ProfileTimeLeft() or -1) + 0.5) end

Load()
Check(not ns.IsProfiling(), "a load with nothing armed records nothing")
Check(not starter:IsEventRegistered("PLAYER_ENTERING_WORLD"), "and lets go of its event")

local db = ns.GetDB()
db.profilerPage = false
ns.ProfilerCommand("login")
Check(CinematicDB.profilerLogin and CinematicDB.profilerLogin.seconds == 60, "armed for 60 s")
Check(not ns.IsProfiling(), "arming starts nothing now")
Check(Said("next /reload or login is recorded for 60 seconds"), "chat says so")
local waiting = 0
for _, entry in ipairs(ns.lazySettingsPages or {}) do if not entry.made then waiting = waiting + 1 end end
Load()
Check(waiting > 0 and ns.IsProfiling(), ("the load starts it at once, %d settings pages still waiting"):format(waiting))
Check(CinematicDB.profilerLogin == nil, "armed for one load only")
Check(ns.GetDB().profilerPage == true, "the page is on, so the recording is saved")
Frame(25) -- (the loading screen)
Check(Left() == 60, ("a 25 s loading screen takes nothing off: %d s left"):format(Left()))
Frame(59)
Check(ns.IsProfiling(), "still recording at 59 s")
Frame(2)
Check(not ns.IsProfiling(), "ended after 60 s")
Check(ns.lastProfile and ns.lastProfile.atLogin == true, "the saved recording says it was a login's")
Load()
Check(not ns.IsProfiling(), "the load after records nothing")

ns.ProfilerCommand("login 90 deep")
local armed = CinematicDB.profilerLogin
Check(armed and armed.seconds == 90 and armed.deep, "login 90 deep: both kept")
said = {}
ns.ProfilerCommand("stop")
Check(CinematicDB.profilerLogin == nil and Said("canceled") and not Said("No recording"), "stop cancels it and says so")
Load()
Check(not ns.IsProfiling(), "canceled: the load records nothing")

-- (A plain recording: its end as before, and not marked.)
ns.StartProfile(30, true)
Frame(10)
Check(Left() == 20, ("a plain one counts from its start: %d s left"):format(Left()))
ns.StopProfile()
Check(ns.lastProfile and ns.lastProfile.atLogin == nil, "and isn't marked as a login's")
-- luacheck: pop
print(failed == 0 and "ALL PASS" or failed .. " FAILED")
os.exit(failed == 0 and 0 or 1)
