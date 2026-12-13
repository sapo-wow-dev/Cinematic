-- The minimap dot sweep's start spread over frames (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/sweepbegin.lua < /dev/null
-- /perf 2026-12-04, recording qd592: muting the minimap's children as a sweep
-- began took 4.3-4.7 ms every sweep (each 4 s), and with the known spots a
-- 5.5-7.1 ms frame. Now (UI/NodeSweep.lua cursor.Begin) the muting stops
-- for the frame once cursor.BEGIN_MS is used and goes on next frame, and the
-- known spots have a frame of their own. Checked, 400 mouse-taking children
-- on the minimap and a pretend clock (each look at it 0.01 ms on):
--   1. the muting spread: no frame mutes past its share, all muted at the end;
--   2. cut off half way (the minimap coming up): every child muted so far
--      gets its mouse back, none left muted;
--   3. a sweep to its end: every child's mouse back as it was.
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212
local clock = 0
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	GetBuildInfo = function() return "1.60.1", "71139", "", 16001 end
	C_QuestLog = C_QuestLog or {}
	C_QuestLog.GetQuestsOnMap = C_QuestLog.GetQuestsOnMap or function() return {} end
	Minimap.AdjustPointsOffset = Minimap.AdjustPointsOffset or function() end
	Minimap.SetIconScale = Minimap.SetIconScale or function() end
end)
debugprofilestop = function() clock = clock + 0.01 return clock end
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- 400 children taking clicks and motion, each counting how often it was set.
local kids = {}
for i = 1, 400 do
	local kid = CreateFrame("Frame", nil, Minimap)
	kid._click, kid._motion = true, i % 2 == 0
	kid.IsMouseClickEnabled = function(self) return self._click end
	kid.IsMouseMotionEnabled = function(self) return self._motion end
	kid.SetMouseClickEnabled = function(self, on) self._click = on end
	kid.SetMouseMotionEnabled = function(self, on) self._motion = on end
	kids[i] = kid
end
local function Muted()
	local n = 0
	for _, kid in ipairs(kids) do if not kid._click then n = n + 1 end end
	return n
end
local function AllBack()
	for i, kid in ipairs(kids) do
		if kid._click ~= true or kid._motion ~= (i % 2 == 0) then return false, i end
	end
	return true
end
-- luacheck: push ignore 121 122
Minimap.GetLeft = function() return 100 end
Minimap.GetBottom = function() return 100 end
Minimap.GetWidth = function() return 198 end
Minimap.GetEffectiveScale = function() return 1 end
Minimap.GetNumPoints = function() return 1 end
Minimap.GetPoint = function() return "TOPRIGHT", UIParent, "TOPRIGHT", 0, 0 end
GetCursorPosition = function() return 500, 500 end
-- luacheck: pop

local driver = ns.cursorSweepDriver
local step = driver and driver:GetScript("OnUpdate")
Check("the sweep's driver and test start are there", step ~= nil and ns.StartCursorSweepForTest ~= nil)
if not step then print(fails .. " FAILED") return end
local function Frame()
	if driver:IsShown() then step(driver, 0.016) end
end

-- 1. The muting spread over frames, each within its share.
local share = ns.cursorSweepBeginMs or 1.5
ns.StartCursorSweepForTest(false)
local frames, worst, before = 0, 0, 0
while Muted() < #kids and frames < 50 do
	local at = clock
	Frame()
	frames = frames + 1
	worst = math.max(worst, clock - at)
	if Muted() == before then break end
	before = Muted()
end
Check("1. all 400 muted", Muted() == #kids, Muted())
Check("1. over more than one frame", frames > 1, frames)
-- (Its share and a few looks past it: the last child's checks before it stops.)
Check("1. no frame's muting far past its share", worst <= share + 0.2, ("%.2f ms"):format(worst))
for _ = 1, 400 do Frame() end -- (to its end, or stopped)
local ok, which = AllBack()
Check("3. after the sweep: every child's mouse back", ok, which)
local busy, job = ns.MinimapSweepBusy()
Check("3. the sweep over", not busy and not job, tostring(busy) .. " " .. tostring(job))

-- 2. Cut off half way through the muting.
ns.StartCursorSweepForTest(false)
Frame()
local part = Muted()
Check("2. half way: some muted, not all", part > 0 and part < #kids, part)
ns.EndCursorSweep("cut off for the test")
ok, which = AllBack()
Check("2. cut off: every child's mouse back at once", ok, which)
for _ = 1, 20 do Frame() end
ok, which = AllBack()
Check("2. and still back after the job's next frames (none muted later)", ok, which)
busy, job = ns.MinimapSweepBusy()
Check("2. the sweep over", not busy and not job, tostring(busy) .. " " .. tostring(job))

-- 4. The garbage of a sweep's start (2026-12-04, druid run qa815: the sweep
-- was 73-107 KB a second, half of ours, with Find Minerals on): a table per
-- child for its children (most have none) and one per child muted, each
-- sweep. Now a childless child makes none, and the lists are kept between
-- sweeps. Two sweeps' muting measured with the collector stopped, the second's
-- (the kept lists filled once).
local function BeginKb()
	ns.StartCursorSweepForTest(false)
	collectgarbage("collect")
	collectgarbage("stop")
	local kb0 = collectgarbage("count")
	for _ = 1, 50 do
		Frame()
		if Muted() == #kids then break end
	end
	local made = collectgarbage("count") - kb0
	collectgarbage("restart")
	ns.EndCursorSweep("measured")
	for _ = 1, 5 do Frame() end
	return made
end
BeginKb()
local kb = BeginKb()
print(("   a sweep's start with 400 childless children: %.1f KB"):format(kb))
-- (Measured: the old way 113.9 KB, now 15.9 KB; what stays is the minimap's
-- own list of its 400 children, the job's coroutine and its points.)
Check("4. a sweep's start makes under 20 KB with 400 children (was 113.9)", kb < 20, ("%.1f KB"):format(kb))
ok, which = AllBack()
Check("4. after both: every child's mouse back", ok, which)

-- 5. The next sweep from the minimap's own timer (cursor.ArmDue), not a
-- whole frames pass woken every 4 s to start it (3.1-3.2 ms each, three
-- passes in four standing still: druid run qa815, 2026-12-04). The pass
-- asked once (cursor.dueSweep); then, no pass: the timer starts a sweep
-- each cursor.EVERY seconds; not asked at the last pass, none.
-- (field: one it has, as other files have a local "cursor" too, 7f3d3b93.)
local function Local(name, kind, field)
	local seen = {}
	local function Walk(fn, depth)
		if type(fn) ~= "function" or seen[fn] or depth > 4 then return end
		seen[fn] = true
		for i = 1, 60 do
			local upName, value = debug.getupvalue(fn, i)
			if not upName then break end
			if upName == name and type(value) == kind and (not field or value[field] ~= nil) then return value end
			local found = Walk(value, depth + 1)
			if found then return found end
		end
	end
	for _, value in pairs(ns) do
		local found = Walk(value, 0)
		if found then return found end
	end
end
local cursor = Local("cursor", "table", "ArmDue")
Check("5. the sweep's state is reachable", cursor and cursor.ArmDue and cursor.RunDue)
if cursor then
	-- luacheck: push ignore 111 112 113 121 122
	local now, timers, started, early = 5000, {}, 0, 0
	GetTime = function() return now end
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + seconds - early, fn = fn } end
	cursor.On = function() return true end
	cursor.NotReady = function() return nil end
	local wakes = 0
	ns.WakeFramesAt = function(_, why) if why == "end: minimap cursor sweep due" then wakes = wakes + 1 end end
	-- luacheck: pop
	local function TimersOnly(seconds)
		for _ = 1, math.floor(seconds * 10 + 0.5) do
			now = now + 0.1
			local due = timers
			timers = {}
			for _, timer in ipairs(due) do
				if timer.at <= now + 1e-9 then timer.fn() else timers[#timers + 1] = timer end
			end
			local before = ns.MinimapSweepBusy()
			for _ = 1, 3 do Frame() end -- (a sweep a few frames, then cut off)
			if before or ns.MinimapSweepBusy() then started = started + 1 end
			ns.EndCursorSweep("measured")
			for _ = 1, 3 do Frame() end
		end
	end
	cursor.dueSweep = true
	cursor.ArmDue(now + 0.5)
	TimersOnly(12.4)
	Check("5. no pass: the timer starts a sweep each 4 s (3 in 12.4 s)", started == 4 or started == 3, started .. " started")
	Check("5. no pass booked for the next sweep", wakes == 0, wakes .. " booked")
	-- (The timer come 40 ms before its time by GetTime, the engine rule forever.c_timer.early-by-gettime:
	-- asked again, not let go. 2026-12-13.)
	for _ = 1, 60 do now = now + 0.1 end
	timers, started, early = {}, 0, 0.05
	cursor.dueAt, cursor.timers = nil, 0
	cursor.ArmDue(now + 0.54)
	TimersOnly(12.4)
	Check("5. its timer 40 ms early: the sweeps still come (3-4 in 12.4 s)", started >= 3 and started <= 4, started .. " started")
	Check("5. its timer 40 ms early: no timers pile up (1 out)", #timers == 1, #timers .. " out")
	early = 0
	ns.DotNameUnasked(now) -- (a pass that didn't ask)
	started = 0
	TimersOnly(9)
	Check("5. the last pass didn't ask: no sweep from the timer", started == 0, started .. " started")
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
