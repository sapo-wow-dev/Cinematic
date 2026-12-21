-- Quick Cams (dev copy), offline, Lua 5.1 via Tools/offline/run.py:
--   python -I Tools/offline/run.py Tools/offline/quickcams.lua < /dev/null
-- Each move's key plays its camera script, pressing again sends it back, a
-- held key returns on release, one move over another replaces it, and the
-- player copy has none of it. PASS or FAIL per check.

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

Check("seven moves", #ns.QUICK_CAMS == 7, #ns.QUICK_CAMS)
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

-- One over another.
Press("out", true)
Press("spin", true)
Check("a second move replaces the first", Playing() == "spin", Playing())
Stop()

-- The switches.
ns.db.quickMovesOn = false
Press("spin", true)
Check("Moves tab off: its keys do nothing", Playing() == nil, Playing())
Press("spin", true, true)
Check("Moves tab off: the wheel still picks", Playing() == "spin", Playing())
Stop()
ns.db.quickMovesOn = true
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
-- again returns, whatever the key mode and with the Moves tab off.
local function Click(name, down)
	local button = _G[name]
	button:GetScript("OnClick")(button, "LeftButton", down and true or false)
end
ns.db.quickMovesOn = false
ended = 0
Click("CinematicQuickBarBack")
Check("a macro plays its move (Moves tab off)", Playing() == "back", Playing())
clock = clock + 1
Click("CinematicQuickBarBack")
Check("the macro again returns", ended == 1, ended)
Stop()
ns.db.quickMovesOn = true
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
-- The eighth place is empty: letting go there plays nothing.
Click("CinematicQuickBarWheel")
Stick("Camera", -0.7, 0.7)
Stick("Camera", 0, 0)
Check("an empty place: nothing, still up", frame:IsShown() and Playing() == nil, Playing())
Click("CinematicQuickWheelCancel")
Check("the stick's click closes it", not frame:IsShown() and Playing() == nil, Playing())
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
	and macros["QCam Look back"].icon == "Ability_Rogue_Feint", macros["QCam Look back"].icon)
for name in pairs(macros) do Check("name fits: " .. name, #name <= 16) end
InCombatLockdown = function() return true end
local made, why = ns.MakeQuickMacro("out")
Check("none made in a fight", made == false and macros["QCam Zoom out"] == nil, why)
InCombatLockdown = function() return false end
CreateMacro = function() error("full") end
made, why = ns.MakeQuickMacro("spin")
Check("no free slot says so", made == false and why ~= nil, why)

-- The row on screen: off by default; on, unseen till the mouse is over it.
Check("row off: not made", rawget(_G, "CinematicQuickRow") == nil)
ns.db.quickRowOn = true
ns.UpdateQuickRow()
local row = _G.CinematicQuickRow
-- (The stand-in's GetAlpha keeps nothing: keep it here.)
local alpha
row.SetAlpha = function(_, a) alpha = a end
ns.UpdateQuickRow()
Check("row on: up and unseen", row:IsShown() and alpha == 0, alpha)
Check("seven moves on it, not the wheel", _G.CinematicQuickRowSpin:IsShown() and not _G.CinematicQuickRowWheel:IsShown())
local over = true
row.IsMouseOver = function() return over end
local function Fire(frame_, script, ...) frame_:GetScript(script)(frame_, ...) end
Fire(row, "OnEnter")
Check("mouse over: seen", alpha == 1, alpha)
over = false
Fire(row, "OnLeave")
Check("mouse off: unseen", alpha == 0, alpha)
ns.db.quickMovesOn = false
ended = 0
local back = _G.CinematicQuickRowBack
Fire(back, "OnMouseDown", "LeftButton")
Check("its icon plays (Moves tab off)", Playing() == "back", Playing())
clock = clock + 1
Fire(back, "OnMouseUp", "LeftButton")
Check("held on the icon: returns on release", ended == 1, ended)
Stop()
ns.db.quickMovesOn = true
ns.db.quickRowDrag = true
ns.UpdateQuickRow()
Check("placing it: seen", alpha == 1, alpha)
Fire(back, "OnMouseDown", "LeftButton")
Fire(back, "OnMouseUp", "LeftButton")
Check("placing it: a click plays nothing", Playing() == nil, Playing())
ns.db.quickRowDrag = false
Fire(row, "OnEvent", "PLAYER_REGEN_DISABLED")
Check("a fight hides it", not row:IsShown())
Fire(row, "OnEvent", "PLAYER_REGEN_ENABLED")
Check("back after it", row:IsShown())
ns.db.quickCams = false
Fire(row, "OnEnter")
Check("page off: gone at the next mouse over", not row:IsShown())
ns.db.quickCams = true
ns.db.quickRowOn = false
ns.UpdateQuickRow()
Check("row off: hidden", not row:IsShown())

local player = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", Install)
Check("the player copy has none of it", player.QuickCam == nil and player.CreateQuickCamsPage == nil
	and player.DEFAULTS.quickCams == nil)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
