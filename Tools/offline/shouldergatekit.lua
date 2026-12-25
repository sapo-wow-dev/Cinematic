-- /cine debug shouldergate's steps ease and fight, rehearsed (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/shouldergatekit.lua [forever|retail] < /dev/null
-- Run qc14f (2026-12-25) hung on both steps' first wait and checked nothing: never rehearsed. Here the real test runs
-- through the kit with the real Shoulder Cam loop, 30 frames a second, in each case below. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local cvars, clock, fight, target = {}, 1000, false, nil
local timers, named, driver = {}, {}, nil
local function Install(_, ns)
	-- (The camera's and the tests' timers only: others need what this doesn't set up.)
	local function Timer(delay, fn, every)
		local from = type(fn) == "function" and debug.getinfo(fn, "S").source or ""
		if not (from:find("Camera[/\\]") or from:find("Dev[/\\]")) then
			return { Cancel = function() end, IsCancelled = function() return true end }
		end
		local t = { at = clock + (delay or 0), fn = fn, every = every }
		function t.Cancel(self) self.cancelled = true end
		function t.IsCancelled(self) return self.cancelled == true end
		timers[#timers + 1] = t
		return t
	end
	C_Timer = { After = function(d, fn) Timer(d, fn) end, NewTimer = function(d, fn) return Timer(d, fn) end,
		NewTicker = function(d, fn) return Timer(d, fn, d) end }
	GetTime = function() return clock end
	GetCVar = function(name) return cvars[name] or "0" end
	SetCVar = function(name, value) cvars[name] = tostring(value) end
	GetCameraZoom = function() return 8 end
	InCombatLockdown = function() return fight end
	UnitExists = function(unit) return unit == "player" or (unit == "target" and target ~= nil) end
	UnitIsUnit = function(a, b) return a == b or (target == "self" and (a == "target" or b == "target")) end
	UnitIsDead = function() return false end
	UnitOnTaxi, IsMounted, IsIndoors = UnitIsDead, UnitIsDead, UnitIsDead
	UnitCastingInfo = function() return nil end
	Screenshot = function() end
	setmetatable(ns, { __newindex = function(t, k, v)
		if k == "Profiled" then
			rawset(t, k, function(name, fn) local wrapped = v(name, fn) named[wrapped] = name return wrapped end)
		elseif k == "SetOnUpdate" then
			rawset(t, k, function(frame, fn, ...)
				if fn and named[fn] == "Shoulder Cam driver" then driver = frame end
				return v(frame, fn, ...)
			end)
		else
			rawset(t, k, v)
		end
	end })
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
assert(driver, "no Shoulder Cam driver found")
local db = ns.db
ns.RowOnNow = function() return true end
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
local cine = true
local calmUntil = 0
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
-- (The tick's part: CineMode lit or not, and what's held to it told, as Core.lua does.)
local function Lit()
	if fight then calmUntil = clock + (db.calmTime or 0) end
	local on = cine and (db.stayInCombat or (not fight and clock >= calmUntil))
	if on ~= ns.lastCinematic then
		ns.lastCinematic = on
		ns.RefreshOutsideCine()
	end
end
local hurried -- (called each frame: the player's part)
local function Frames(seconds)
	for _ = 1, seconds * 30 do
		clock = clock + 1 / 30
		Lit()
		for i = #timers, 1, -1 do if timers[i].cancelled then table.remove(timers, i) end end
		local due = {}
		for _, t in ipairs(timers) do if t.at <= clock then due[#due + 1] = t end end
		for _, t in ipairs(due) do
			if not t.cancelled then
				if t.every then t.at = t.at + t.every else t.cancelled = true end
				t.fn(t)
			end
		end
		for _, frame in ipairs(wow.frames) do
			local run = frame.GetScript and frame:IsShown() and frame:GetScript("OnUpdate")
			if run and (frame == driver or debug.getinfo(run, "S").source:find("ShoulderCamTest", 1, true)) then
				run(frame, 1 / 30)
			end
		end
		if hurried then hurried() end
	end
end
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Log() return CinematicDB.shoulderGateTestLog or {} end
local function Has(words)
	for _, line in ipairs(Log()) do if line:find(words, 1, true) then return line end end
end
local function Count(words)
	local n = 0
	for _, line in ipairs(Log()) do if line:find(words, 1, true) then n = n + 1 end end
	return n
end
local function Play(player)
	fight, target, cine, calmUntil = false, nil, true, 0
	cvars.CameraKeepCharacterCentered = "1"
	db.shoulderCam, db.shoulderCamNoticed, db.cameraModes, db.outsideCineCameras = true, true, true, false
	ns.SetModuleWanted("cameras", true)
	hurried = nil
	Frames(5) -- (settled over your shoulder, as qc14f found it)
	hurried = player
	ns.TestKitRun("shouldergate ease fight")
	local ended
	for _ = 1, 75 do -- (150 s at most, stopped as it ends)
		Frames(2)
		ended = Has("DONE: ")
		if ended then break end
	end
	hurried = nil
	if not ended then
		for i = math.max(1, #Log() - 5), #Log() do print("    " .. tostring(Log()[i])) end
		ns.TestKitRun("shouldergate")
		Frames(2)
	end
	return ended
end
-- (The player: fights when asked, answers, ends the fight, before the answer or after.)
local function Player(early)
	local asked
	return function()
		local run = ns.TestKit.Running()
		if not run or not run.waiting then return end
		if Has("asked: Hit one mob") and not asked then
			fight, asked = true, clock
			wow.Fire("PLAYER_REGEN_DISABLED")
		elseif asked and Has("how did the camera go") and asked ~= true then
			if early then
				if fight then fight = false wow.Fire("PLAYER_REGEN_ENABLED") early = clock end
				if type(early) == "number" and clock - early < 8 then return end
			end
			asked = true
			run.waiting.answer("button", "Smooth glide")
		elseif asked == true and fight and Has("End the fight") then
			fight = false
			wow.Fire("PLAYER_REGEN_ENABLED")
		end
	end
end

local ended = Play(Player())
Check("already over your shoulder: the run ends by itself", ended ~= nil and Count("verdict SKIP") == 0, ended)
Check("...no fail, no Lua error", Count("verdict FAIL") == 0 and not Has("Lua error"), Has("verdict FAIL") or Has("Lua error"))
Check("...all six verdicts", Has("DONE: 6 pass, 0 fail, 0 skip") ~= nil, ended)

ended = Play(Player(true))
Check("the fight ends while the question's up: all six verdicts", Has("DONE: 6 pass, 0 fail, 0 skip") ~= nil,
	Has("verdict FAIL") or Has("verdict SKIP") or ended)

local play, from = Player(), nil
ended = Play(function()
	-- (Yourself targeted as it starts, cleared 20 s later.)
	if not from then from, target = clock, "self" wow.Fire("PLAYER_TARGET_CHANGED") end
	if target and clock - from >= 20 then target = nil wow.Fire("PLAYER_TARGET_CHANGED") end
	play()
end)
Check("yourself targeted: it says so and goes on once cleared", ended ~= nil and Has("yourself targeted") ~= nil
	and Has("DONE: 6 pass, 0 fail, 0 skip") ~= nil, Has("yourself targeted") or Has("verdict FAIL") or ended)

local held = ns.ShoulderCineHeld
ns.ShoulderCineHeld = function() return false end -- (the old way out: at once)
ended = Play(Player())
ns.ShoulderCineHeld = held
Check("the old snap: the test fails it", ended ~= nil and Count("verdict FAIL") >= 2, Has("verdict FAIL"))
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
