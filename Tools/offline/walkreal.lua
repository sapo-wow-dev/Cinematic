-- /cine debug perf walkreal (Dev/PerfTest.lua) alone, on the stand-in
-- (offline, Lua 5.1 via run.py), with pretend time:
--   python -I Tools/offline/run.py Tools/offline/walkreal.lua [forever|retail] < /dev/null
-- /perf 2026-12-05 ("How can the addon be 5-6% CPU when im just walking
-- around?"): two plain recordings, standing then walking for real, every part
-- and count by how much it grew. Checked: the walk seen in every frame of its
-- window and none of the first, the figures and the parts' table logged, the
-- result saved, the watch stopped, the Profiler page's last recording left as
-- it was; and no walk in 60 s fails the step, not hangs it.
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
InCombatLockdown = function() return false end
UnitAffectingCombat = function() return false end
local walking = false
IsPlayerMoving = function() return walking end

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

-- Each 0.05 s: timers due, then the profiler's and the kit's frames' OnUpdate
-- (the step's watch among them). walkAfter: the walk starts that long after its
-- ask shows, and stops at "Stop: done" (nil: no walk).
local updating, listedAt = {}, -1
local function Run(walkAfter, seconds)
	local asked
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
		-- (The step's watch is made mid-step: read each frame, not only from the list.)
		local watch = ns.perfWalkWatch
		local watchRead = watch and watch:GetScript("OnUpdate")
		if watchRead then pcall(watchRead, watch, 0.05) end
		for _, frame in ipairs(updating) do
			local script = frame._scripts.OnUpdate
			if frame ~= watch and script and (not frame.IsShown or frame:IsShown()) then pcall(script, frame, 0.05) end
		end
		local log = CinematicDB and CinematicDB.perfTestLog
		if not asked and Has(log, "Your turn: walk %(hold W") then asked = now end
		if asked and walkAfter and not walking and now - asked >= walkAfter and not Has(log, "Stop: done") then
			walking = true
		end
		if walking and Has(log, "Stop: done") then walking = false end
		if Has(log, "DONE: ") then break end
	end
	walking = false
	return CinematicDB.perfTestLog
end

-- 1. The walk 2 s after its ask, through its window.
local before = ns.lastProfile
CinematicDB.perfResults = nil
ns.HandleSlash("debug perf walkreal")
local log = Run(2, 400)
local done = Has(log, "DONE: ")
Check("finished DONE", done ~= nil, done)
if not done then for i = math.max(1, #(log or {}) - 12), #(log or {}) do print("  log: " .. tostring(log[i])) end end
Check("walked through its window", Has(log, "verdict PASS walkreal: you walked through the window %(100%%") ~= nil,
	Has(log, "walked through the window"))
Check("stood still through the first", Has(log, "verdict PASS walkreal: you stood still through the first window %(0%%")
	~= nil, Has(log, "stood still through"))
Check("each window's figures logged", Has(log, "a standing still 10 s at ") ~= nil and Has(log, "b walking 10 s at ") ~= nil,
	Has(log, "standing still 10 s"))
Check("the game's figures side by side", Has(log, "ANSWER us %(the game's profiler%): standing ") ~= nil)
Check("parts by how much they grew", Has(log, "ANSWER parts by how much they grew") ~= nil
	and Has(log, "ANSWER sections in all grew ") ~= nil)
Check("counts that grew", Has(log, "ANSWER counts that grew") ~= nil)
-- (q3c55: the minimap's parts counted and one walk timed, each root.)
Check("the minimap's parts walk logged", Has(log, "detached parts walk of Minimap: %d+ parts visited") ~= nil,
	Has(log, "detached parts walk"))
-- (qcdb4: standing cost more than walking; what made each window's cost logged.)
Check("the biggest parts in either window", Has(log, "ANSWER the biggest parts in either window") ~= nil
	and Has(log, "ANSWER the most garbage in either window") ~= nil)
Check("no FAIL verdict", not Has(log, "verdict FAIL"), Has(log, "verdict FAIL"))
Check("no Lua error", not Has(log, "Lua error"), Has(log, "Lua error"))
local result = CinematicDB.perfResults and CinematicDB.perfResults.walkreal
Check("result saved", result ~= nil and result.client == client and result.walk and result.still and result.top ~= nil,
	result and result.label)
Check("its watch stopped", ns.perfWalkWatch == nil)
Check("the Profiler page's last recording left as it was", ns.lastProfile == before)

-- 2. No walk: the step fails after 60 s, it doesn't wait for ever.
CinematicDB.perfTestLog = {}
ns.HandleSlash("debug perf walkreal")
log = Run(nil, 400)
Check("no walk: finished DONE", Has(log, "DONE: ") ~= nil, Has(log, "DONE: "))
if not Has(log, "DONE: ") then for i = math.max(1, #(log or {}) - 12), #(log or {}) do print("  log: " .. tostring(log[i])) end end
Check("no walk: failed as no walk", Has(log, "verdict FAIL walkreal: you walked %(IsPlayerMoving%) within 60 s") ~= nil,
	Has(log, "verdict FAIL"))
Check("no walk: its watch stopped", ns.perfWalkWatch == nil)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
