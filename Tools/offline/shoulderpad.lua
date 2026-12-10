-- /cine debug shoulderpad (Dev/ShoulderPadTest.lua) offline, Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/shoulderpad.lua < /dev/null
-- A stand-in of the game's temp CVar layer (Blizzard_Gamepad/Core.lua's
-- SetTempCVar over what SetCVar stores): way A (our temp 0) and way B
-- (the temp taken away, SetCVar 0) each read 0 and pass, the 10 s watch
-- runs, step 2 asks and takes the Yes, and the game's state is back after:
-- temp 1 over the player's own stored value, the offset as it was. Then
-- a game that refuses addon temps (SetTempCVar errors): way A FAILs, B passes.
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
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

local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
local now = 100
local timers = {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
local tickers = {}
local pollAt, driving
IsMounted = function() return false end -- (on foot, as the test needs)
IsIndoors = function() return false end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
		-- (The driver's look every POLL (0.2 s), its frame's OnUpdate in the
		-- game: stood in for while the Shoulder Cam's on. In game the wake
		-- is CVAR_UPDATE, which the game sends on a temp write, q223d.)
		pollAt = (pollAt or 0) + 0.1
		if pollAt >= 0.2 and driving then
			pollAt = 0
			ns.ApplyShoulderCam()
		end
	end
end
Screenshot = function() end
ns.IsCineModeOn = function() return false end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
InCombatLockdown = function() return false end
GetCameraZoom = function() return 12 end
_G.InputUtil = { IsGamepadUIEnabled = function() return true end }
_G.C_InputInterfaceStyle = { GetCurrentStyle = function() return 1 end }
ns.IsGamePadOn = function() return true end

-- The temp layer: GetCVar reads the temp when there is one.
local stored = { CameraKeepCharacterCentered = "0", test_cameraOverShoulder = "0.4",
	CameraReduceUnexpectedMovement = "1", cameraFov = "90" }
local temp = { CameraKeepCharacterCentered = "1", CameraReduceUnexpectedMovement = "0" }
local refuseTemp = false
GetCVar = function(name)
	if temp[name] ~= nil then return temp[name] end
	return stored[name]
end
SetCVar = function(name, value) stored[name] = tostring(value) end
C_CVar.GetCVar = GetCVar
C_CVar.SetCVar = SetCVar
C_CVar.SetTempCVar = function(name, value)
	if refuseTemp then error("blocked: an addon may not") end
	temp[name] = tostring(value)
end
C_CVar.RemoveTempCVar = function(name) temp[name] = nil end
C_CVar.GetCVarDefault = function() return "1" end
C_CVar.GetCVarInfo = function(name) return GetCVar(name), "1", true, false, false, false, false end
-- (A plain post-hook, so the watch sees the stand-in's calls.)
hooksecurefunc = function(a, b, c)
	local t, name, post = _G, a, b
	if type(a) == "table" then t, name, post = a, b, c end
	local orig = t[name]
	t[name] = function(...)
		local r1 = orig(...)
		post(...)
		return r1
	end
end

local function RunIt()
	ns.HandleSlash("debug shoulderpad 1 2") -- (proven: by number, as a full run takes them)
	Advance(30)
	local run = ns.TestKit.Running()
	local yes = run and run.buttons and run.buttons["Yes, off to a side"]
	if yes then yes:GetScript("OnClick")(yes, "LeftButton") end
	Advance(10)
	return CinematicDB.shoulderPadTestLog
end

local log = RunIt()
Check("way A passes on a game that takes addon temps", Has(log, "PASS temp: way A: SetTempCVar") ~= nil)
Check("way A held 10 s", Has(log, "PASS temp: way A: still 0 after 10 s") ~= nil)
Check("way B passes", Has(log, "PASS temp: way B: RemoveTempCVar") ~= nil)
Check("the watch logged the test's own calls", Has(log, "by this test") ~= nil, Has(log, "watched"))
Check("your stored value never written before way B read it", Has(log, "stored value under it reads 0") ~= nil,
	Has(log, "stored value"))
Check("step 2 asked and took the Yes", Has(log, "you said: Yes, off to a side") ~= nil
	and Has(log, "PASS seen: way A: the offset shows on screen") ~= nil)
Check("the run ended", Has(log, "DONE: ") ~= nil, Has(log, "DONE"))
Check("put back: the game's temp 1", temp.CameraKeepCharacterCentered == "1", temp.CameraKeepCharacterCentered)
Check("put back: your stored 0 under it", stored.CameraKeepCharacterCentered == "0", stored.CameraKeepCharacterCentered)
Check("put back: the offset as it was", stored.test_cameraOverShoulder == "0.4", stored.test_cameraOverShoulder)
Check("the hold let go", ns.shoulderTestHold == nil)

-- A game that refuses addon temps: A fails, B still tried.
if ns.TestKit.Running() then ns.HandleSlash("debug shoulderpad") end
refuseTemp = true
stored.CameraKeepCharacterCentered = "1"
log = RunIt()
Check("refused: way A FAILs with the error", Has(log, "FAIL temp: way A: SetTempCVar") ~= nil
	and Has(log, "way A SetTempCVar 0: ERROR") ~= nil, Has(log, "way A"))
Check("refused: way B still passes", Has(log, "PASS temp: way B: RemoveTempCVar") ~= nil)
Check("refused: your stored 1 read before any write", Has(log, "stored value under it reads 1") ~= nil,
	Has(log, "stored value"))
Check("refused: step 2 uses way B", Has(log, "way B on, offset 1.5") ~= nil, Has(log, "on, offset"))
Check("refused: your stored 1 back", stored.CameraKeepCharacterCentered == "1", stored.CameraKeepCharacterCentered)
Check("refused: the put-back says a /reload sets the temp again", Has(log, "a /reload sets it again") ~= nil)

-- The build (Camera/ShoulderCam.lua padHold, way A), driven straight.
if ns.TestKit.Running() then ns.HandleSlash("debug shoulderpad 1 2") end
refuseTemp = false
Enum = Enum or {}
Enum.InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 }
local style = 1
_G.C_InputInterfaceStyle = { GetCurrentStyle = function() return style end }
stored.CameraKeepCharacterCentered = "1" -- (the player's own: centering on)
temp.CameraKeepCharacterCentered = "1"   -- (the game's, gamepad UI on)
-- (ns.Setting keeps what it read: bumped, as r:Set does.)
local function Cam(on)
	ns.db.shoulderCam = on
	ns.BumpSettings()
end
ns.db.shoulderCamNoticed = true
ns.db.outsideCineCameras, ns.db.outsideCineShoulder = true, true -- (CineMode's off here, as in a test)
ns.db.cameraModes = true -- (Enable Cameras: off in the stand-in's settings)
Cam(true)
ns.ApplyShoulderCam()
Check("built, pad UI: on holds our temp 0", temp.CameraKeepCharacterCentered == "0" and ns.ShoulderPadHeld(),
	temp.CameraKeepCharacterCentered)
Check("built, pad UI: your stored value untouched", stored.CameraKeepCharacterCentered == "1",
	stored.CameraKeepCharacterCentered)
temp.CameraKeepCharacterCentered = "1" -- (the game again, as at a load)
ns.ApplyShoulderCam()
Check("built, pad UI: the game's 1 again taken back", temp.CameraKeepCharacterCentered == "0")
local sets = 0
local realSet = C_CVar.SetTempCVar
C_CVar.SetTempCVar = function(...) sets = sets + 1 return realSet(...) end
for _ = 1, 5 do ns.ApplyShoulderCam() end
C_CVar.SetTempCVar = realSet
Check("built, pad UI: held, no SetTempCVar per look", sets == 0, sets)
Cam(false)
ns.ApplyShoulderCam()
Check("built, pad UI: off gives the game its temp 1", temp.CameraKeepCharacterCentered == "1"
	and not ns.ShoulderPadHeld(), temp.CameraKeepCharacterCentered)
Check("built, pad UI: off, your stored value still untouched", stored.CameraKeepCharacterCentered == "1")
-- Switched to mouse and keyboard while on: the game's RemoveTempCVar took ours.
Cam(true)
ns.ApplyShoulderCam()
style, temp.CameraKeepCharacterCentered = 0, nil
ns.ApplyShoulderCam()
Check("built, switched to mouse: written 0 as ever, not held", stored.CameraKeepCharacterCentered == "0"
	and not ns.ShoulderPadHeld(), stored.CameraKeepCharacterCentered)
-- Back into the gamepad UI: the game's temp 1; ours over it, your 1 back under it.
style, temp.CameraKeepCharacterCentered = 1, "1"
ns.ApplyShoulderCam()
Check("built, back to the pad UI: ours held, your 1 back under it", temp.CameraKeepCharacterCentered == "0"
	and stored.CameraKeepCharacterCentered == "1", ("temp %s stored %s"):format(tostring(temp.CameraKeepCharacterCentered),
	tostring(stored.CameraKeepCharacterCentered)))
-- The kit's own step 3 (built), on that: hands off, three passes, put back.
Cam(false)
ns.ApplyShoulderCam()
ns.db.cameraModes, ns.db.outsideCineCameras, ns.db.outsideCineShoulder = false, false, false
ns.BumpSettings()
driving = true
ns.HandleSlash("debug shoulderpad 3")
Advance(20)
driving = false
local built = CinematicDB.shoulderPadTestLog
Check("kit step 3: on held, retaken, off given back", Has(built, "PASS built: on: centering reads 0, ours held") ~= nil
	and Has(built, "PASS built: ours back over it") ~= nil and Has(built, "PASS built: off: the game's temp 1 back") ~= nil,
	Has(built, "DONE"))
-- (Not the offset: it eases in on the driver's per-frame OnUpdate, not stood
-- in for here. The in-game run's step 3 checks it.)
if ns.TestKit.Running() then ns.HandleSlash("debug shoulderpad 3") end
Check("kit step 3: settings put back after", ns.db.cameraModes == false and ns.db.shoulderCam == false
	and temp.CameraKeepCharacterCentered == "1" and not ns.ShoulderPadHeld(),
	("cameraModes %s shoulderCam %s temp %s"):format(tostring(ns.db.cameraModes), tostring(ns.db.shoulderCam),
	tostring(temp.CameraKeepCharacterCentered)))
ns.db.cameraModes, ns.db.outsideCineCameras, ns.db.outsideCineShoulder = true, true, true

-- Refused (a game that won't take addon temps): logged, nothing breaks, not held.
Cam(false)
ns.ApplyShoulderCam()
refuseTemp = true
Cam(true)
local okApply = pcall(ns.ApplyShoulderCam)
Check("built, refused: no error, not held", okApply and not ns.ShoulderPadHeld())
refuseTemp = false
Cam(false)
ns.ApplyShoulderCam()
-- Retail: never.
ns.isRetail = true
Cam(true)
temp.CameraKeepCharacterCentered = "1"
ns.ApplyShoulderCam()
Check("built, retail: no temp of ours", temp.CameraKeepCharacterCentered == "1" and not ns.ShoulderPadHeld())
ns.isRetail = false
Cam(false)
ns.ApplyShoulderCam()

if fails > 0 then for _, l in ipairs(CinematicDB.shoulderPadTestLog or {}) do print("  | " .. l) end end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
-- luacheck: pop
