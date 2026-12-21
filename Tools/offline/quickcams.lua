-- Quick Cams (dev copy), offline, Lua 5.1 via Tools/offline/run.py:
--   python -I Tools/offline/run.py Tools/offline/quickcams.lua < /dev/null
-- Each move's key plays its camera script, pressing again sends it back, a
-- held key returns on release, one cam plays at a time, and the
-- player copy has none of it. PASS or FAIL per check.
-- luacheck: ignore 121 122 (stand-ins for the game's globals)

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local client = arg and arg[1] or "forever"
local clock = 100
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	local cvars = { cameraDistanceMaxZoomFactor = "1.9", cameraYawMoveSpeed = "180", cameraPitchMoveSpeed = "90" }
	GetCVar = function(name) return cvars[name] end
	SetCVar = function(name, value) cvars[name] = tostring(value) end
	GetCameraZoom = function() return 10 end
	UnitAffectingCombat = function() return false end
	InCombatLockdown = function() return false end
	IsIndoors = function() return false end
	GetTime = function() return clock end
	GetCursorPosition = function() return 500, 400 end
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
ns.db.enabled, ns.db.cameraModes = true, true

local function Playing() return ns.QuickCamPlaying() end
local function Press(id, down, wheel) ns.QuickCam(id, down, wheel) end
local function Stop() ns.StopCameraScript() end

Check("eight moves", #ns.QUICK_CAMS == 8, #ns.QUICK_CAMS)
for _, move in ipairs(ns.QUICK_CAMS) do
	if move.id ~= "flyby" then
		Press(move.id, true)
		Check(move.name .. " plays", Playing() == move.id, Playing())
		Stop()
	end
	Check(move.name .. " has its button", _G["CinematicQuick" .. move.button] ~= nil)
end

-- Tapped: stays after the key comes up; pressed again: on its way back.
Press("back", true)
clock = clock + 0.1
Press("back", false)
Check("a tap stays", Playing() == "back")
local ended = 0
local real = ns.EndCameraScript
ns.EndCameraScript = function() ended = ended + 1 return real() end
Press("back", true)
Check("pressed again returns", ended == 1, ended)
Press("back", false)
Check("its release does nothing more", ended == 1, ended)
Stop()

-- Held: returns on release.
ended = 0
Press("back", true)
clock = clock + 1
Press("back", false)
Check("a held key returns on release", ended == 1, ended)
Stop()

-- Tap only: a held key stays.
ns.db.quickBackKey = "tap"
ended = 0
Press("back", true)
clock = clock + 1
Press("back", false)
Check("Tap only stays when held", ended == 0 and Playing() == "back", ended)
Stop()
ns.db.quickBackKey = "both"

-- One cam at a time.
Press("out", true)
Press("spin", true)
Check("a second move does nothing", Playing() == "out", Playing())
Press("flyby", true, true)
Check("no fly-by over a cam", not ns.FlyByRunning())
Stop()

-- Every cam ends by itself: no wait longer than its hold; a held key's is
-- capped, and tapped it returns after the hold.
local function Longest(id, held)
	local script
	local realPlay = ns.PlayCameraScript
	ns.PlayCameraScript = function(s, ...) script = s return realPlay(s, ...) end
	Press(id, true, not held)
	ns.PlayCameraScript = realPlay
	local most, spins = 0, false
	for _, step in ipairs(script.steps) do
		if step.k == "wait" then most = math.max(most, step.secs) end
		if step.k == "spin" then spins = true end
	end
	Stop()
	return most, spins, script
end
for _, move in ipairs(ns.QUICK_CAMS) do
	if move.id ~= "flyby" then
		local most, spins = Longest(move.id)
		Check(move.name .. " ends by itself", most <= 4 and not spins, most)
	end
end
Check("a held key waits 30 sec at most", (Longest("back", true)) == 30)

local timers, realAfter = {}, C_Timer.After
C_Timer.After = function(secs, fn) timers[#timers + 1] = { secs = secs, fn = fn } end
ended = 0
Press("back", true)
clock = clock + 0.1
Press("back", false)
Check("a tapped key is sent back after its hold", #timers == 1 and math.abs(timers[1].secs - 2.4) < 0.01,
	timers[1] and timers[1].secs)
timers[1].fn()
Check("...then returns", ended == 1, ended)
Stop()
C_Timer.After = realAfter

-- Reveal: never in (from 10 yards out to 20, no zoom first), never low.
local _, _, reveal = Longest("reveal")
Check("Reveal from 10 yards only pulls out", reveal.steps[1].k == "together" and reveal.steps[1].steps[1].to == 20
	and #reveal.steps[1].steps == 2, reveal.steps[1].k)
GetCameraZoom = function() return 3 end
_, _, reveal = Longest("reveal")
Check("Reveal from close by eases out to 8 first", reveal.steps[1].k == "zoom" and reveal.steps[1].to == 8)
GetCameraZoom = function() return 30 end
_, _, reveal = Longest("reveal")
Check("Reveal from farther out doesn't come in", reveal.steps[1].steps[1].to == 30, reveal.steps[1].steps[1].to)
GetCameraZoom = function() return 10 end
ns.db.quickPortraitYards = 4
local _, _, portrait = Longest("portrait")
Check("nothing closer than 5 yards", portrait.steps[1].steps[2].to == 5, portrait.steps[1].steps[2].to)
ns.db.quickPortraitYards = 5
Check("your scroll ends a cam", reveal.rules.zoom == "stop")
-- (Read back from the running script: once it checked the table handed in,
-- and the clean copy dropped the flag on the way.)
Check("a running cam is marked quick",
	ns.CleanCameraScript(reveal, "quick_reveal").quick == true and reveal.quick == true)

-- A removed move: its key, the wheel's pick and its macro do nothing.
ns.RemoveQuickCam("spin")
Press("spin", true)
Check("removed: its key does nothing", Playing() == nil, Playing())
Press("spin", true, true)
Check("removed: the wheel can't pick it", Playing() == nil and ns.QuickCamSpots()[1] == nil, Playing())
ns.AddQuickCam("spin")
Check("added back to its own spot", ns.QuickCamSpots()[1].id == "spin")
ns.MoveQuickCam("spin", 3)
local on = ns.QuickCamSpots()
Check("moved onto another: they swap", on[3].id == "spin" and on[1].id == "out")
ns.MoveQuickCam("spin", 8)
on = ns.QuickCamSpots()
Check("moved to the last spot: Portrait takes its place", on[8].id == "spin" and on[3].id == "portrait")
ns.RemoveQuickCam("back")
ns.AddQuickCam("back", 3)
Check("added to the spot asked for", ns.QuickCamSpots()[3].id == "back")
ns.db.quickSlot_hero = 3
local count = 0
for _ in pairs(ns.QuickCamSpots()) do count = count + 1 end
Check("two saved on one spot: both still on the wheel", count == 7, count) -- (Portrait left as Look back took its spot)
ns.ResetQuickCams()
on = ns.QuickCamSpots()
Check("reset: the first order, Portrait last", on[1].id == "spin" and on[7].id == "side" and on[8].id == "portrait")
Check("Turnaround is the fly-by's name", on[4].id == "flyby" and on[4].name == "Turnaround", on[4].name)

ns.db.quickCams = false
Press("spin", true, true)
Check("page off: nothing", Playing() == nil, Playing())
ns.db.quickCams = true
ns.db.cameraModes = false
Press("spin", true)
Check("Enable Cameras off: nothing", Playing() == nil, Playing())
ns.db.cameraModes = true

local ok, err = pcall(function() ns.QuickWheel(true) clock = clock + 0.1 ns.QuickWheel(false) end)
Check("the wheel opens and a tap leaves it up", ok and _G.CinematicQuickWheelFrame:IsShown(), err)
ns.QuickWheel(true)
Check("its key again closes it", not _G.CinematicQuickWheelFrame:IsShown())

-- The spots are the game's, clockwise from the top: top, upper right, right.
local function Spot(i, x, y)
	local gotX, gotY = ns.PadWheel.IconAt((3 - i) % 8 + 1, 0.45)
	Check("place " .. i .. " is the game's", math.abs(gotX - x) < 0.5 and math.abs(gotY - y) < 0.5,
		("%.1f, %.1f"):format(gotX, gotY))
end
Spot(1, 0, 127.5)
Spot(2, 96.1, 96.1)
Spot(3, 127.5, 0)

local pageOk, pageErr = pcall(ns.OpenOptions, "Quick Cams")
Check("the page opens", pageOk, pageErr)

-- luacheck: ignore 111 112 113 121 122 (stand-ins for the game's globals, below)
-- A macro's /click arrives as one release on the icon's own button: it plays,
-- again returns, whatever the key mode.
local function Click(name, down)
	local button = _G[name]
	button:GetScript("OnClick")(button, "LeftButton", down and true or false)
end
ended = 0
Click("CinematicQuickBarBack")
Check("a macro plays its move", Playing() == "back", Playing())
clock = clock + 1
Click("CinematicQuickBarBack")
Check("the macro again returns", ended == 1, ended)
Stop()
for _, move in ipairs(ns.QUICK_CAMS) do
	Check(move.name .. " has its macro button", _G["CinematicQuickBar" .. move.button] ~= nil)
end

-- The wheel from a macro: open, then the next press closes or plays.
local frame = _G.CinematicQuickWheelFrame
Click("CinematicQuickBarWheel")
Check("the wheel's macro opens it", frame:IsShown())
Click("CinematicQuickBarWheel")
Check("again with nothing pointed at: closed, nothing played", not frame:IsShown() and Playing() == nil, Playing())

-- With a controller the right stick aims (taken from the camera), and letting
-- it go plays: no second press.
local push = { x = 0, y = 0, len = 0 }
C_GamePad = { GetDeviceMappedState = function() return { sticks = { push } } end }
ns.IsGamePadOn = function() return true end
ns.PadStickName = function() return "Camera" end
local function Stick(name, x, y) return frame:GetScript("OnGamePadStick")(frame, name, x, y) end
Click("CinematicQuickBarWheel")
Check("the left stick is left to you", Stick("Movement", 0, 1) == true and frame:IsShown())
Check("the right stick is taken", Stick("Camera", 0, 1) == false)
Check("still up while it's pushed", frame:IsShown() and Playing() == nil, Playing())
Stick("Camera", 0, 0.3)
Check("half let go: still up", frame:IsShown() and Playing() == nil, Playing())
Stick("Camera", 0, 0)
Check("let go: the top move plays", Playing() == "spin" and not frame:IsShown(), Playing())
Stop()
Click("CinematicQuickBarWheel")
Stick("Camera", 1, 0)
Stick("Camera", 0, 0)
Check("pushed right: the third move", Playing() == "out", Playing())
Stop()
-- An empty place (Portrait removed): letting go there plays nothing.
ns.RemoveQuickCam("portrait")
Click("CinematicQuickBarWheel")
Stick("Camera", -0.7, 0.7)
Stick("Camera", 0, 0)
Check("an empty place: nothing, still up", frame:IsShown() and Playing() == nil, Playing())
Click("CinematicQuickWheelCancel")
Check("the stick's click closes it", not frame:IsShown() and Playing() == nil, Playing())
ns.ResetQuickCams()
-- Pushed already as it opens: that release is the camera's.
push.len = 1
Click("CinematicQuickBarWheel")
Check("a push from before is the camera's", Stick("Camera", 0, 1) == true)
Check("once let go it aims", Stick("Camera", 0, 0) == true and Stick("Camera", 0, 1) == false)
Click("CinematicQuickWheelCancel")
push.len = 0
ns.IsGamePadOn = function() return false end

-- Macros: made once, with the icon's /click.
local macros = {}
GetMacroIndexByName = function(name) return macros[name] and 1 or 0 end
CreateMacro = function(name, icon, body) macros[name] = { icon = icon, body = body } return 1 end
Check("a macro is made", ns.MakeQuickMacro("back") == true and macros["QCam Look back"] ~= nil)
Check("its words and icon", macros["QCam Look back"].body == "/click CinematicQuickBarBack"
	and macros["QCam Look back"].icon == "Ability_Whirlwind", macros["QCam Look back"].icon)
for name in pairs(macros) do Check("name fits: " .. name, #name <= 16) end
InCombatLockdown = function() return true end
local made, why = ns.MakeQuickMacro("out")
Check("none made in a fight", made == false and macros["QCam Zoom out"] == nil, why)
InCombatLockdown = function() return false end
CreateMacro = function() error("full") end
made, why = ns.MakeQuickMacro("spin")
Check("no free slot says so", made == false and why ~= nil, why)

-- A macro picked up for a bar: made first, then on the cursor.
CreateMacro = function(name, icon, body) macros[name] = { icon = icon, body = body } return 1 end
local held
PickupMacro = function(name) held = name end
Check("dragged: the macro is made and held", ns.PickupQuickMacro("out") == true and held == "QCam Zoom out", held)
InCombatLockdown = function() return true end
held = nil
Check("not dragged in a fight", ns.PickupQuickMacro("spin") == false and held == nil, held)
InCombatLockdown = function() return false end

-- The page's own state: the spots, the panel, the wheel's gap.
local ui = ns.quickCamsUI
Check("the page made its parts", ui ~= nil and #ui.spots == 8 and #ui.makers == 10)
ui.draw()
Check("all eight spots filled", ui.spots[8]:IsShown() and ui.spots[8].move.id == "portrait")
ns.RemoveQuickCam("spin")
ui.draw()
Check("a removed cam: its empty spot offers it", ui.spots[1]:IsShown() and ui.spots[1].move == nil)
local function Fire(frame_, script, ...) frame_:GetScript(script)(frame_, ...) end
Fire(ui.spots[2], "OnClick", "RightButton")
Check("right-click removes", ns.QuickCamSpots()[2] == nil)
ns.ResetQuickCams()
for i = 1, 8 do
	local ok2, err2 = pcall(ui.select, ui.spots[i].move and ui.spots[i].move.id or "add", i)
	Check("panel for spot " .. i, ok2, err2)
end
local okWheel, errWheel = pcall(ui.select, "wheel")
Check("panel for the wheel", okWheel, errWheel)

local okStop, errStop = pcall(ui.select, "stop")
Check("panel for Stop", okStop, errStop)

-- Fly-by wakes the sleeping orbit (it's what steps it), and Stop ends it.
IsMouselooking = function() return false end
IsMouseButtonDown = function() return false end
ns.ClearMouseCameraHeld()
ns.orbitFrame:SetScript("OnUpdate", nil)
Press("flyby", true, true)
Check("Fly-by starts", ns.FlyByRunning(), ns.QuickCamRunning())
Check("Fly-by wakes the orbit", not ns.OrbitAsleep())
Check("Turnaround from rest turns at once", ns.yawAxis.moving == true, ns.yawAxis.moving)
Check("Stop ends a fly-by", ns.StopQuickCam() and not ns.FlyByRunning())

-- Stop: nothing running, then a move sent back, then left where it is.
Check("nothing running: Stop does nothing", ns.StopQuickCam() == false and ns.QuickCamRunning() == nil)
Press("back", true, true)
Check("a running cam is named", ns.QuickCamRunning() == "Look back", ns.QuickCamRunning())
ended = 0
Check("Stop sends it back", ns.StopQuickCam() and ended == 1, ended)
ns.StopQuickCam()
Check("Stop again leaves it there", ended == 1 and Playing() == nil, Playing())

-- The wheel's middle: red only while a cam runs, grey else.
local wheelFrame = _G.CinematicQuickWheelFrame
Click("CinematicQuickBarWheel")
Check("idle: the Stop button is grey", wheelFrame.stop:IsShown() and not wheelFrame.stop.live)
Click("CinematicQuickBarWheel")
Press("spin", true, true)
Click("CinematicQuickBarWheel")
Check("running: the Stop button is red", wheelFrame.stop:IsShown() and wheelFrame.stop.live)
local over = wheelFrame.stop.IsMouseOver
wheelFrame.stop.IsMouseOver = function() return true end
GetCursorPosition = function() return 0, 0 end
Click("CinematicQuickBarWheel")
Check("its macro again, not moved: closes, the cam plays on", not wheelFrame:IsShown()
	and ns.QuickCamRunning() == "Spin", ns.QuickCamRunning())
Click("CinematicQuickBarWheel")
wheelFrame:GetScript("OnMouseUp")(wheelFrame)
wheelFrame.stop.IsMouseOver = over
Check("a click on it stops the cam", not wheelFrame:IsShown())
Stop()
ns.IsGamePadOn = function() return true end
Press("back", true, true)
ended = 0
Click("CinematicQuickBarWheel")
Click("CinematicQuickWheelCancel")
Check("controller: the stick's click stops it", ended == 1 and not wheelFrame:IsShown(), ended)
ns.IsGamePadOn = function() return false end
Stop()

local player = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", Install)
Check("the player copy has none of it", player.QuickCam == nil and player.CreateQuickCamsPage == nil
	and player.DEFAULTS.quickCams == nil)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
