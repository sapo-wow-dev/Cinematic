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
	-- (A frame's SetText hooked as the game does it, for the page's key words;
	-- every other hook left out: the dev files' own need the game.)
	hooksecurefunc = function(of, name, hook)
		if name ~= "SetText" or type(of) ~= "table" then return end
		local old = of.SetText
		of.SetText = function(self, text)
			old(self, text)
			hook(self, text)
		end
	end
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
ns.db.enabled, ns.db.cameraModes = true, true

local function Playing() return ns.QuickCamPlaying() end
local function Press(id, down, wheel) ns.QuickCam(id, down, wheel) end
local function Stop() ns.StopCameraScript() end

Check("eight moves", #ns.QUICK_CAMS == 8, #ns.QUICK_CAMS)
for _, move in ipairs(ns.QUICK_CAMS) do
	Press(move.id, true)
	Check(move.name .. " plays", Playing() == move.id, Playing())
	Stop()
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
Check("no Turnaround over a cam", Playing() == "out", Playing())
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
	local most, spins = Longest(move.id)
	Check(move.name .. " ends by itself", most <= 4 and not spins, most)
end
-- Never still: no cam waits, and a hold drifts the way its turn went.
for _, move in ipairs(ns.QUICK_CAMS) do
	local _, _, script = Longest(move.id)
	local waits = false
	-- (A wait beside a turn isn't still: Hero's pull-back waits for its place
	-- in the circle.)
	local function Look(steps, turning)
		for _, step in ipairs(steps) do
			if step.k == "wait" and not turning then waits = true end
			if step.steps then
				local beside = turning
				if step.k == "together" then
					for _, other in ipairs(step.steps) do beside = beside or other.k == "rotate" end
				end
				Look(step.steps, beside)
			end
		end
	end
	Look(script.steps)
	Check(move.name .. " never waits still", not waits)
end
do
	local _, _, back = Longest("back")
	local turn, drift = back.steps[1], back.steps[2]
	Check("a hold drifts on the way it turned", drift.k == "rotate" and drift.way == turn.way
		and drift.deg == drift.secs * ns.QUICK_DRIFT, drift.way)
end
do
	local _, _, held = Longest("back", true)
	Check("a held key drifts 30 sec at most", held.steps[2].secs == 30, held.steps[2].secs)
end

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
Check("Reveal from close by is the one pull out, turning with it", #reveal.steps == 1
	and reveal.steps[1].k == "together" and reveal.steps[1].steps[1].to == 20, reveal.steps[1].k)
GetCameraZoom = function() return 30 end
_, _, reveal = Longest("reveal")
Check("Reveal from farther out doesn't come in", reveal.steps[1].steps[1].to == 30, reveal.steps[1].steps[1].to)
GetCameraZoom = function() return 10 end
ns.db.quickPortraitYards = 4
local _, _, portrait = Longest("portrait")
Check("nothing closer than 5 yards", portrait.steps[1].steps[2].to == 5, portrait.steps[1].steps[2].to)
Check("Turnaround is a cam of its own now", (select(3, Longest("flyby"))).id == "quick_flyby")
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
Check("moved onto another: they swap", on[3].id == "spin" and on[1].id == "flyby")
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
Check("Turnaround is the fly-by's name", on[3].id == "flyby" and on[3].name == "Turnaround", on[3].name)
Check("Zoom out below it", on[4].id == "out", on[4].id)
ns.db.quickOutSwapped, ns.db.quickSlot_out, ns.db.quickSlot_flyby = nil, 3, 4
on = ns.QuickCamSpots()
Check("a wheel saved the old way swaps", on[3].id == "flyby" and on[4].id == "out", on[3].id)
ns.MoveQuickCam("out", 3)
Check("dragged back, it stays", ns.QuickCamSpots()[3].id == "out")
ns.ResetQuickCams()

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
Check("pushed right: the third move", Playing() == "flyby", Playing())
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
Check("the page made its parts", ui ~= nil and #ui.spots == 8 and ui.makers == nil)
ui.draw()
Check("all eight spots filled", ui.spots[8]:IsShown() and ui.spots[8].move.id == "portrait")
ns.RemoveQuickCam("spin")
ui.draw()
Check("a removed cam: its empty spot offers it", ui.spots[1]:IsShown() and ui.spots[1].move == nil)
local function Fire(frame_, script, ...) frame_:GetScript(script)(frame_, ...) end
Fire(ui.spots[2], "OnClick", "RightButton")
Check("right-click removes", ns.QuickCamSpots()[2] == nil)
ns.ResetQuickCams()

-- The wheel's key, under the wheel.
do
	local get, said = GetBindingKey, nil -- (the offline frames don't keep text)
	ui.wheelWord.SetText = function(_, text) said = text end
	ui.wheelWord.GetText = function() return said end
	GetBindingKey = function() end
	ns.RefreshKeybindsPage()
	Check("no wheel key: it asks for one", ui.wheelWord:GetText() == "Set a key", ui.wheelWord:GetText())
	GetBindingKey = function(action) if action == ns.QUICK_WHEEL_ACTION then return "SHIFT-Q" end end
	local words = GetBindingText
	GetBindingText = function(key) return key end
	ns.RefreshKeybindsPage()
	Check("the wheel's key shows", (ui.wheelWord:GetText() or ""):find("Q", 1, true), ui.wheelWord:GetText())
	ui.select("hero")
	ns.RefreshKeybindsPage()
	Check("...whichever cam is picked", (ui.wheelWord:GetText() or ""):find("Q", 1, true), ui.wheelWord:GetText())
	ui.select("spin")
	GetBindingKey, GetBindingText = get, words
	ns.RefreshKeybindsPage()
end

-- Beside the key: the wheel's and Stop's icons, dragged to a bar.
do
	local pick, held = ns.PickupQuickMacro, {}
	ns.PickupQuickMacro = function(id) held[#held + 1] = id return true end
	for _, id in ipairs({ "wheel", "stop" }) do ui.barIcons[id]:GetScript("OnDragStart")(ui.barIcons[id]) end
	Check("dragged from under the wheel: its macro", table.concat(held, " ") == "wheel stop", table.concat(held, " "))
	ns.PickupQuickMacro = pick
end

-- The page wheel: a whole slice clicks, and the highlight follows the mouse.
do
	ui.select("spin")
	local face, at = ui.face, GetCursorPosition
	face.IsMouseOver = function() return true end
	face.GetCenter = function() return 0, 0 end
	face.GetEffectiveScale = function() return 1 end
	local alpha = 1 -- (the offline frames don't keep it)
	ui.mark.SetAlpha = function(_, value) alpha = value end
	ui.mark.GetAlpha = function() return alpha end
	local function Point(place, far)
		local angle = math.rad(90 - (place - 1) * 45)
		GetCursorPosition = function() return far * math.cos(angle), far * math.sin(angle) end
		face:GetScript("OnUpdate")(face, 0.01)
	end
	Point(3, 175)
	Check("pointing at a slice highlights it", ui.hover:IsShown())
	Check("the picked place dims meanwhile", ui.mark:GetAlpha() < 1, ui.mark:GetAlpha())
	Fire(face, "OnMouseDown", "LeftButton")
	Fire(face, "OnMouseUp", "LeftButton")
	Check("a click out on the slice picks it", ui.selected() == ui.spots[3].move.id, ui.selected())
	Check("...and plays it", Playing() == ui.spots[3].move.id, Playing())
	face:GetScript("OnUpdate")(face, 0.01)
	Check("the playing cam glows on the page", ui.spots[3].glow:IsShown() and not ui.spots[2].glow:IsShown())
	Check("...and the page's middle is a live Stop", ui.hub.live)
	Fire(ui.spots[5], "OnClick", "LeftButton")
	Check("another clicked meanwhile: its settings, not played",
		ui.selected() == ui.spots[5].move.id and Playing() == ui.spots[3].move.id, Playing())
	Fire(ui.hub, "OnClick")
	face:GetScript("OnUpdate")(face, 0.01)
	Check("the middle stops it", Playing() == nil and not ui.hub.live and not ui.spots[3].glow:IsShown(), Playing())
	Fire(ui.hub, "OnClick")
	Check("idle, the middle opens the wheel's settings", ui.selected() == "wheel", ui.selected())
	ui.select(ui.spots[3].move.id)
	Point(3, 175)
	Check("both on one place: not dimmed", ui.mark:GetAlpha() == 1, ui.mark:GetAlpha())
	Point(5, 175)
	Fire(face, "OnMouseDown", "LeftButton")
	Point(6, 175)
	Fire(face, "OnMouseUp", "LeftButton")
	Check("let go on another slice: nothing picked", ui.selected() == ui.spots[3].move.id, ui.selected())
	Point(3, 20)
	Check("the middle: no highlight", not ui.hover:IsShown() and ui.mark:GetAlpha() == 1)
	Point(3, 900)
	Check("off the ring: no highlight", not ui.hover:IsShown())
	local last = ui.spots[8].move.id
	Point(2, 175)
	Fire(face, "OnMouseDown", "LeftButton")
	Fire(face, "OnDragStart")
	Point(8, 175)
	Fire(face, "OnMouseUp", "LeftButton")
	Fire(face, "OnDragStop")
	Check("a slice dragged to another swaps", ns.QuickCamSpots()[2].id == last, ns.QuickCamSpots()[2].id)
	Point(4, 175)
	Fire(face, "OnMouseDown", "RightButton")
	Fire(face, "OnMouseUp", "RightButton")
	Check("right-click on a slice removes", ns.QuickCamSpots()[4] == nil)
	face.IsMouseOver = function() return false end
	face:GetScript("OnUpdate")(face, 0.01)
	Check("mouse off the wheel: no highlight", not ui.hover:IsShown())
	GetCursorPosition = at
	Stop()
	ns.ResetQuickCams()
end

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
ns.ToggleFlyBy()
Check("Fly-by starts", ns.FlyByRunning(), ns.QuickCamRunning())
Check("Fly-by wakes the orbit", not ns.OrbitAsleep())
Check("Stop ends a fly-by", ns.StopQuickCam() and not ns.FlyByRunning())

-- Stop: nothing running, then a move stopped where it is.
Check("nothing running: Stop does nothing", ns.StopQuickCam() == false and ns.QuickCamRunning() == nil)
Press("back", true, true)
Check("a running cam is named", ns.QuickCamRunning() == "Look back", ns.QuickCamRunning())
ended = 0
Check("Stop stops it at once, not sent back", ns.StopQuickCam() and ended == 0 and Playing() == nil, Playing())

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
Check("controller: the stick's click stops it", Playing() == nil and not wheelFrame:IsShown(), Playing())
ns.IsGamePadOn = function() return false end
Stop()

-- The held wheel key let go on the lit Stop, the cursor never moved: stops.
Press("spin", true, true)
wheelFrame.stop.IsMouseOver = function() return true end
ns.QuickWheel(true)
clock = clock + 0.5
ns.QuickWheel(false)
wheelFrame.stop.IsMouseOver = over
Check("held and let go on Stop: stops", not wheelFrame:IsShown() and Playing() == nil, Playing())

-- While a cam runs the wheel greys the others, and they can't be picked.
ns.ResetQuickCams()
Click("CinematicQuickBarWheel")
local slots = wheelFrame.slots
local function Greyed()
	local n = 0
	for i = 1, 8 do
		if slots[i].off then n = n + 1 end
	end
	return n
end
local function Glowing()
	local list = {}
	for i = 1, 8 do
		if slots[i].glow:IsShown() then list[#list + 1] = i end
	end
	return table.concat(list, " ")
end
Check("idle: no cam greyed", Greyed() == 0, Greyed())
Check("idle: no glow", Glowing() == "", Glowing())
Click("CinematicQuickBarWheel")
Press("out", true, true)
Click("CinematicQuickBarWheel")
Check("running: the other seven greyed", Greyed() == 7 and not slots[4].off, Greyed())
Check("running: the playing cam glows", Glowing() == "4", Glowing())
ns.IsGamePadOn = function() return true end
frame:GetScript("OnGamePadStick")(frame, "Camera", 0, 0)
frame:GetScript("OnGamePadStick")(frame, "Camera", 0, 1)
frame:GetScript("OnGamePadStick")(frame, "Camera", 0, 0)
Check("a greyed cam can't be picked", frame:IsShown() and Playing() == "out", Playing())
ns.IsGamePadOn = function() return false end
Click("CinematicQuickWheelCancel")
Stop()

-- Emotes: at the view, only while the cam's still going there, and a held one
-- ends with it.
local said, cancelled = {}, 0
DoEmote = function(token) said[#said + 1] = token end
CancelEmote = function() cancelled = cancelled + 1 end
timers = {}
C_Timer.After = function(secs, fn) timers[#timers + 1] = { secs = secs, fn = fn } end
ns.db.quickEmote_portrait, ns.db.quickEmote_spin, ns.db.quickEmote_side = "WAVE", "DANCE", "KNEEL"
Press("portrait", true, true)
Check("an emote waits for the view", #said == 0 and timers[1] and timers[1].secs == ns.Setting("quickPortraitSecs"),
	#said)
timers[1].fn()
Check("...then plays", said[1] == "WAVE", said[1])
Stop()
Check("a wave needs no ending", #said == 1 and cancelled == 0, #said)
said, timers = {}, {}
Press("portrait", true, true)
Stop()
timers[1].fn()
Check("stopped before the view: no emote", #said == 0, #said)
Press("spin", true, true)
Check("Spin's plays at once", said[1] == "DANCE", said[1])
Stop()
Check("a dance is stopped as the cam ends", cancelled == 1, cancelled)
said, timers = {}, {}
Press("side", true, true)
timers[1].fn()
Stop()
Check("kneeling: stood up as the cam ends", said[1] == "KNEEL" and said[2] == "STAND", table.concat(said, " "))
said, timers = {}, {}
Press("side", true, true)
timers[1].fn()
ns.playerMoving = true
Stop()
ns.playerMoving = false
Check("moved since: left alone", #said == 1, #said)
C_Timer.After = realAfter
EMOTE5_TOKEN, EMOTE5_CMD1, EMOTE5_CMD2 = "FLIRT", "/flirt", "/charm"
Check("a typed command finds its emote", ns.QuickEmoteToken("/charm") == "FLIRT"
	and ns.QuickEmoteToken(" Flirt ") == "FLIRT" and ns.QuickEmoteToken("nothing") == nil)

-- The page: the panel's emote row and list.
ui.select("back")
local row
for _, one in ipairs(ui.emoteRows) do if one.id == "back" then row = one end end
Fire(row.pill, "OnClick")
Check("the emote row opens the list", ui.emoteList:IsShown())
Fire(ui.emotes[2], "OnClick")
Check("picking one saves it and closes", ns.db.quickEmote_back == "WAVE" and not ui.emoteList:IsShown(),
	ns.db.quickEmote_back)

-- The wheel on your screen: off by default, then a ring at your spots; a click
-- on a slice plays that cam; a fight greys it and a click does nothing; Move
-- keeps where it was dragged.
local hudDefaults = ns.DEFAULTS.quickHud == false and ns.DEFAULTS.quickHudOpacity == 45
	and ns.DEFAULTS.quickHudSize == 40 and ns.DEFAULTS.quickHudSpot == false
Check("on screen: off by default, 45% clear, 40% size", hudDefaults)
ns.db.quickCams, ns.db.quickHud = true, false
ns.QuickHudApply()
Check("on screen: off, nothing made", ns.quickHud.frame == nil)
ns.db.quickHudOpacity = 0
ns.db.quickHud = true
ns.QuickHudApply()
ns.quickHud.frame:GetScript("OnUpdate")(ns.quickHud.frame, 0)
Check("on screen: opacity 0 is allowed, the wheel still there to point at", ns.quickHud.frame:IsShown())
ns.db.quickHudOpacity = 45
ns.db.quickHud = false
ui.draw()
local rows = ui.hud
Check("on screen: off, the page shows only the toggle", rows.pill.text:GetText() == "Hidden" and not rows.opacity:IsShown()
	and not rows.size:IsShown() and not rows.where:IsShown() and not rows.move:IsShown())
ns.db.quickHud = true
ui.draw()
Check("on screen: on, the page shows opacity, size and Move", rows.pill.text:GetText() == "Shown" and rows.opacity:IsShown()
	and rows.size:IsShown() and rows.where:IsShown() and rows.move:IsShown())
ns.QuickHudApply()
local hud = ns.quickHud
Check("on screen: on, it shows", hud.frame and hud.frame:IsShown())
local placed = 0
for i = 1, 8 do if hud.shown[i] then placed = placed + 1 end end
Check("on screen: all eight cams on it", placed == 8, placed)
local cx, cy = hud.frame:GetCenter()
ns.db.quickHudOpacity = 45
Check("on screen: mouse off, a cam running, it stays at 45%", hud.Goal(false) == 0.45 and hud.Goal(true) == 1)
ns.db.quickHudOpacity = 0
Check("on screen: opacity 0, mouse off: clear, on it: full", hud.Goal(false) == 0 and hud.Goal(true) == 1)
ns.db.quickHudOpacity = 45
GetCursorPosition = function() return cx, cy + 150 end -- (straight up from the middle)
local tick = hud.frame:GetScript("OnUpdate")
tick(hud.frame, 0.016)
Check("on screen: the top slice is pointed at", hud.hot == 1, hud.hot)
-- (B137 left the frame's mouse off whenever not placing: no OnMouseUp ever came, so no click played a cam.)
Check("on screen: the frame takes the mouse while it shows, or its slices can't be clicked",
	hud.mouseDrag == true and hud.frame:GetAlpha() > 0, tostring(hud.mouseDrag))
GetCursorPosition = function() return cx, cy + 5 end
tick(hud.frame, 0.016)
Check("on screen: the middle points at nothing", hud.hot == nil and hud.over == true, tostring(hud.hot))
GetCursorPosition = function() return cx, cy + 400 end
tick(hud.frame, 0.016)
Check("on screen: off the ring, not over it", hud.hot == nil and hud.over == false)
GetCursorPosition = function() return cx, cy + 150 end
tick(hud.frame, 0.016)
Stop()
hud.frame:GetScript("OnMouseUp")(hud.frame, "LeftButton")
Check("on screen: a click on a slice plays that cam", Playing() == hud.shown[1].id, Playing())
Stop()
InCombatLockdown = function() return true end
hud.frame:GetScript("OnEvent")(hud.frame)
Check("on screen: a fight greys it", hud.fight == true)
hud.frame:GetScript("OnMouseUp")(hud.frame, "LeftButton")
Check("on screen: a click in a fight plays nothing", Playing() == nil, Playing())
InCombatLockdown = function() return false end
hud.frame:GetScript("OnEvent")(hud.frame)
Check("on screen: the fight over, it's back", hud.fight == false)
ns.QuickHudPlace()
Check("on screen: Move is placing, and keeps it on", hud.placing == true and ns.db.quickHud == true)
Check("on screen: Move saves where it is", type(ns.db.quickHudSpot) == "table")
hud.frame:GetScript("OnMouseUp")(hud.frame, "RightButton")
Check("on screen: right-click puts it back in the corner", type(ns.db.quickHudSpot) == "table")
ns.QuickHudEndPlace()
Check("on screen: Done ends placing", hud.placing == nil)
ns.db.quickHud = false
ns.QuickHudApply()
Check("on screen: turned off, it hides", not hud.frame:IsShown())
ns.db.quickHud, ns.db.quickCams = true, false
ns.QuickHudApply()
Check("on screen: the page off, it hides too", not hud.frame:IsShown())
ns.db.quickHud, ns.db.quickCams = false, true

local player = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", Install)
Check("the player copy has it too", player.QuickCam ~= nil and player.CreateQuickCamsPage ~= nil
	and player.DEFAULTS.quickCams == true)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
