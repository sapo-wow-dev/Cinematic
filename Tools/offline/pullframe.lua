-- /cine debug perf pullframe (Dev/PerfTest.lua) alone, on the stand-in
-- (offline, Lua 5.1 via run.py), with pretend time:
--   python -I Tools/offline/run.py Tools/offline/pullframe.lua [forever|retail] < /dev/null
-- /perf 2026-12-04, the two left open: the session's worst frame read with the
-- time since load, then a recording that runs BEFORE the pull (the playfight
-- steps start with the fight and missed its frame). Checked: the peak line
-- (or "isn't on this client"), the recording started out of a fight, the pull
-- placed in it and its end after, the fight start's parts found, the step
-- finished with no FAIL; and no pull in 25 s fails the step, not hangs it.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
io.stdout:setvbuf("no")
local now = 100
local timers = {}
local function Timer(delay, fn, every)
	local t = { at = now + (delay or 0), fn = fn, every = every }
	t.Cancel = function() t.cancelled = true end
	t.IsCancelled = function() return t.cancelled end
	timers[#timers + 1] = t
	return t
end
local wowRef
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(wow)
	wowRef = wow
	debugprofilestop = function() return os.clock() * 1000 end
end)
GetTime = function() return now end
GetFramerate = function() return 60 end
C_Timer = C_Timer or {}
C_Timer.After = function(delay, fn) Timer(delay, fn) end
C_Timer.NewTimer = function(delay, fn) return Timer(delay, fn) end
C_Timer.NewTicker = function(delay, fn) return Timer(delay, fn, delay) end
Screenshot = function() end
local fighting = false
InCombatLockdown = function() return fighting end
UnitAffectingCombat = function() return fighting end

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(log, pattern)
	for _, line in ipairs(log or {}) do
		if line:find(pattern) then return line end
	end
end

-- Each 0.05 s: timers due, then every shown frame's OnUpdate (the profiler's
-- watcher among them). pullAt: the pull fired that long after its ask shows.
local updating, listedAt = {}, -1
local function Run(pullAfter, seconds)
	local asked, pulled, ended
	local stop = now + seconds
	while now < stop do
		now = now + 0.05
		local due = {}
		for i = #timers, 1, -1 do
			local t = timers[i]
			if t.cancelled then table.remove(timers, i)
			elseif t.at <= now then
				if t.every then t.at = now + t.every else table.remove(timers, i) end
				due[#due + 1] = t
			end
		end
		for i = #due, 1, -1 do if not due[i].cancelled then due[i].fn(due[i]) end end
		-- (Only the profiler's and the test kit's frames' OnUpdate, listed once a
		-- second: the whole addon's tick each step took minutes on the stand-in.)
		if now >= listedAt + 1 then
			listedAt = now
			wipe(updating)
			local madeBy = wowRef.loadCost and wowRef.loadCost.madeBy or {}
			for _, frame in ipairs(wowRef.frames) do
				local file = madeBy[frame]
				if frame._scripts and frame._scripts.OnUpdate and (file == "Profiler.lua" or file == nil
					or file == "(made later)" or tostring(file):find("^Dev/")) then
					updating[#updating + 1] = frame
				end
			end
		end
		for _, frame in ipairs(updating) do
			local script = frame._scripts.OnUpdate
			if script and (not frame.IsShown or frame:IsShown()) then pcall(script, frame, 0.05) end
		end
		local log = CinematicDB and CinematicDB.perfTestLog
		if not asked and Has(log, "pull one mob and kill it") then asked = now end
		if asked and pullAfter and not pulled and now - asked >= pullAfter then
			pulled = now
			-- (As the game: the event first, the lock on after it. Set on first,
			-- it hid the step reading the lock at the event, qe8a8 2026-12-04.)
			wowRef.Fire("PLAYER_REGEN_DISABLED")
			fighting = true
		end
		if pulled and not ended and now - pulled >= 4 then
			ended = now
			fighting = false
			wowRef.Fire("PLAYER_REGEN_ENABLED")
		end
		if Has(log, "DONE: ") then break end
	end
	return CinematicDB.perfTestLog
end

-- 1. A pull 3 s after the ask, killed 4 s later.
ns.HandleSlash("debug perf pullframe")
local log = Run(3, 400)
local done = Has(log, "DONE: ")
Check("finished DONE", done ~= nil, done)
if not done then for i = math.max(1, #(log or {}) - 12), #(log or {}) do print("  log: " .. tostring(log[i])) end end
Check("the peak read, or said missing", Has(log, "ANSWER peak since load %(%d+ s since the UI loaded%)") ~= nil
	or Has(log, "peak: the game's profiler isn't on this client") ~= nil, Has(log, "peak"))
Check("recorded out of a fight", Has(log, "recording 45 s: .-in combat false") ~= nil, Has(log, "recording 45 s"))
Check("the pull placed, its end after", Has(log, "pull at [%d.]+ s of the recording, its end [%d.]+ s after") ~= nil,
	Has(log, "pull at"))
Check("the answer line", Has(log, "ANSWER CVar write lines %d+, fight start lines %d+") ~= nil, Has(log, "CVar write lines"))
Check("no FAIL verdict", not Has(log, "verdict FAIL"), Has(log, "verdict FAIL"))
-- (The rows' choices apart from their writes: "fight start: names written".)
Check("the names' writes timed apart", Has(log, "fight start: names written") ~= nil, Has(log, "names written"))

-- 2. No pull: the step fails after 25 s, it doesn't wait for ever.
CinematicDB.perfTestLog = {}
ns.HandleSlash("debug perf pullframe")
log = Run(nil, 400)
Check("no pull: finished DONE", Has(log, "DONE: ") ~= nil, Has(log, "DONE: "))
if not Has(log, "DONE: ") then for i = math.max(1, #(log or {}) - 12), #(log or {}) do print("  log: " .. tostring(log[i])) end end
Check("no pull: failed as no pull", Has(log, "verdict FAIL .-no pull in the recording's first 25 s") ~= nil,
	Has(log, "verdict FAIL"))

-- 3. sweepframe (the minimap dot sweep's pieces, qeb73): runs to its end, no
-- Lua error (the stand-in has no cursor sweep: a skip, or its verdict).
CinematicDB.perfTestLog = {}
ns.HandleSlash("debug perf sweepframe")
log = Run(nil, 200)
Check("sweepframe: finished DONE", Has(log, "DONE: ") ~= nil, Has(log, "DONE: "))
Check("sweepframe: no Lua error", not Has(log, "Lua error"), Has(log, "Lua error"))

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
