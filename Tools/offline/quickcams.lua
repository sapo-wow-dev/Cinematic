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

local pageOk, pageErr = pcall(ns.OpenOptions, "Quick Cams")
Check("the page opens", pageOk, pageErr)

local player = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", Install)
Check("the player copy has none of it", player.QuickCam == nil and player.CreateQuickCamsPage == nil
	and player.DEFAULTS.quickCams == nil)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
