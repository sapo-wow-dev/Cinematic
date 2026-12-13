-- /cine debug calmend 2 (Dev/VitalsRecoverTest.lua's timer step) through the
-- test kit, offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/directortimerkit.lua < /dev/null
-- Pretend time at 60 frames a second, GetTime in whole ms, every timer 4 ms
-- before its time (the engine rule forever.c_timer.early-by-gettime): the step
-- ends, every known moment is decided, and it counts the early ones. PASS or
-- FAIL per check. (Every state of the director itself: camerarestmatrix.lua step 25.)
-- luacheck: push ignore 111 112 113 121 122 212
local clock, timers, frames = 1000, {}, {}
local EARLY = 0.004
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	GetTime = function() return math.floor(clock * 1000 + 1e-6) / 1000 end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitOnTaxi = function() return false end
	GetFramerate = function() return 60 end
	GetUnitSpeed = function() return 0 end
	IsMouselooking = function() return false end
	IsMouseButtonDown = function() return false end
	ChatEdit_GetActiveWindow = function() return nil end
end)
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = clock + math.max(delay - EARLY, 0), fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { Cancel = function(self) self.cancelled = true end }
	local function Again()
		if t.cancelled then return end
		fn(t)
		C_Timer.After(every, Again)
	end
	C_Timer.After(every, Again)
	return t
end
local create = CreateFrame
CreateFrame = function(...)
	local frame = create(...)
	frames[#frames + 1] = frame
	return frame
end
-- luacheck: pop
local function Frame()
	clock = clock + 1 / 60
	local due = {}
	for i = #timers, 1, -1 do
		if timers[i].at <= clock + 1e-9 then due[#due + 1] = table.remove(timers, i) end
	end
	for i = #due, 1, -1 do due[i].fn() end
	local step = ns.directorFrame:GetScript("OnUpdate")
	if step then step(ns.directorFrame, 1 / 60) end
	for _, frame in ipairs(frames) do
		local run = frame:IsShown() and frame:GetScript("OnUpdate")
		if run then run(frame, 1 / 60) end
	end
end
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

ns.framesSettled, ns.framesFadeOnly = true, nil
ns.TestKitRun("calmend 2")
for _ = 1, 60 * 60 do Frame() end
local log = CinematicDB.calmEndTestLog or {}
local function Line(words)
	for _, line in ipairs(log) do if line:find(words, 1, true) then return line end end
end
local met = Line("every known moment decided within 0.15 s")
Check("every known moment decided", met and met:find("PASS", 1, true) and met:find("12 of 12", 1, true), met)
local early = Line("ANSWER the director's timers early")
Check("the director's early timers counted", early and not early:find("early 0,", 1, true), early)
local own = Line("ANSWER the test's own timers")
Check("the test's own timers all came, some early", own and own:find("120 of 120 came", 1, true)
	and not own:find(" 0 early", 1, true), own)
Check("no FAIL in the log", not Line("FAIL "), Line("FAIL "))
if fails > 0 then for _, line in ipairs(log) do print("  " .. line) end end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
