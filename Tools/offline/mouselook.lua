-- Mouse Look (Camera/MouseLook.lua, the Shoulder Cam's Mouse Look tab) on a
-- stand-in game: the key turns the game's mouselook on and off; a right
-- click ends it and it comes back (or, with Stay on after a right click
-- off, Mouse Look ends); a popup, typing, a ground spell, a held item or a
-- flight path lets go and it comes back after; Let go off holds on; the
-- Shoulder Cam or its tab off ends it; a Show in row that leaves the place
-- out holds it off and lets the key do nothing; the rule word cam_mouselook
-- follows it, with the rows' facts moved; our cameras take it as you on the
-- camera with GamePadEnable on; nothing runs while it's off; the buttons'
-- jobs are never touched. What the real game does with these calls is the
-- probe's (rule forever.mouselook.start-stays-on, run q3ca7).
--   python -I Tools/offline/run.py Tools/offline/mouselook.lua [forever|retail] < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local looking, down, popup, typing, targeting, holding, taxi, padOn = false, {}, false, false, false, nil, false, false
local starts, stops, overrides = 0, 0, 0
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	IsMouselooking = function() return looking end
	MouselookStart = function() starts = starts + 1 looking = true end
	MouselookStop = function() stops = stops + 1 looking = false end
	SetMouselookOverrideBinding = function() overrides = overrides + 1 end
	IsMouseButtonDown = function(button) return down[button or "LeftButton"] or false end
	StaticPopup_IsAnyDialogShown = function() return popup end
	SpellIsTargeting = function() return targeting end
	GetCursorInfo = function() return holding end
	IsAnyBagOpen = function() return false end
	GetUIPanel = function() return nil end
	UnitOnTaxi = function() return taxi end
end)
local now = 1000
GetTime = function() return now end
local Bool = GetCVarBool
GetCVarBool = function(name) if name == "GamePadEnable" then return padOn end return Bool(name) end
local printed = {}
ns.Print = function(text) printed[#printed + 1] = tostring(text) end
ns.IsChatActive = function() return typing end
local db = ns.db
db.profileChosen, db.offUntilPicked, db.cameraModes, db.shoulderCam = true, nil, true, true
ns.lastCinematic = true -- (the player plays in CineMode)
db.shoulderCamNoticed = true
db[ns.MOUSE_LOOK_TAB_KEY] = true -- (its tab is off to start since 2026-12-25: controlsstart.lua)

-- The driver's OnUpdate, as MouseLook.lua sets it.
local tick
local SetOnUpdate = ns.SetOnUpdate
ns.SetOnUpdate = function(frame, fn, ...)
	local info = fn and debug.getinfo(fn, "S")
	if fn == nil or (info and info.source:find("MouseLook", 1, true)) then
		if fn ~= nil or tick ~= nil then tick = fn and function(e) fn(frame, e) end or nil end
	end
	return SetOnUpdate(frame, fn, ...)
end
local function Run(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.02
		if tick then tick(0.02) end
	end
end
local function Right()
	down.RightButton = true
	Run(0.1)
	down.RightButton = false
	looking = false -- (the game: a right click's end ends mouselook)
	wow.Fire("GLOBAL_MOUSE_UP", "RightButton")
	Run(0.1)
end
local function Key() Cinematic_ToggleMouseLook() Run(0.05) end
local function Reset()
	if ns.MouseLookWanted() then Key() end
	looking, popup, typing, targeting, holding, taxi = false, false, false, false, nil, false
	db.mouseLookComeBack, db.mouseLookLetGo = true, true
	db[ns.MOUSE_LOOK_TAB_KEY] = true -- (off to start since 2026-12-25)
	db.cameraModes, db.shoulderCam = true, true
	if ns.BumpSettings then ns.BumpSettings() end
end

-- A fresh install: nothing on, nothing running, the key unbound.
Check("defaults: Come back and Let go on; no Show in row (user, 2026-12-16)", ns.DEFAULTS.mouseLookComeBack
	and ns.DEFAULTS.mouseLookLetGo and ns.DEFAULTS.mouseLookAlways == nil and ns.MOUSE_LOOK_ROW == nil)
Check("off: nothing runs and nothing's turning", tick == nil and not looking and not ns.MouseLookOn())
Check("the key's binding is in Bindings.xml and named", io.open("Bindings.xml"):read("*a"):find(
	'name="CINEMATIC_MOUSELOOK"', 1, true) ~= nil and BINDING_NAME_CINEMATIC_MOUSELOOK ~= nil, BINDING_NAME_CINEMATIC_MOUSELOOK)

-- The key on and off.
local gen = ns.factsGen
Key()
Check("key: turning, Mouse Look on", looking and ns.MouseLookOn() and starts == 1, ("looking %s, starts %d"):format(
	tostring(looking), starts))
Check("key: the rows' facts moved", ns.factsGen ~= gen, ns.factsGen)
local facts = ns.RuleFacts(false, false)
Check("cam_mouselook true while on", facts.cam_mouselook == true)
Check("the rule word is a word, named in the Camera picker", ns.RULE_WORDS.cam_mouselook ~= nil)
local named
for _, cam in ipairs(ns.RuleCameraList()) do if cam[1] == "cam_mouselook" then named = cam[2] end end
Check("its name in the picker: Mouse Look", named == "Mouse Look", named)
padOn = true
Run(1.1) -- (Camera.lua reads GamePadEnable once a second)
Check("GamePadEnable on: our cameras take it as you on the camera", ns.IsMouseOnCamera() == true)
Check("...so a camera of ours waits (the AFK camera's holder: you)", ns.CameraHolder("idle") == "you",
	ns.CameraHolder("idle"))
Key()
Check("key again: not turning, off, nothing runs", not looking and not ns.MouseLookOn() and tick == nil)
Check("off: our cameras' holder no longer you", ns.IsMouseOnCamera() == false)
facts = ns.RuleFacts(false, false)
Check("cam_mouselook false while off", facts.cam_mouselook == false)
padOn = false

-- A right click.
Reset()
Key()
starts = 0
Right()
Check("right click: turning again after it (Come back on)", looking and ns.MouseLookOn() and starts == 1, starts)
db.mouseLookComeBack = false
Right()
Check("Come back off: a right click ends Mouse Look", not looking and not ns.MouseLookWanted() and tick == nil)
Reset()
Key()
down.LeftButton = true
Run(0.2)
down.LeftButton = false
Run(0.2)
Check("a left click: still on", looking and ns.MouseLookOn())

-- Letting go.
for _, case in ipairs({ { "a popup", function(v) popup = v end }, { "typing", function(v) typing = v end },
	{ "a ground spell", function(v) targeting = v end }, { "something on the cursor", function(v) holding = v and "item" or nil end },
	{ "a flight path", function(v) taxi = v end } }) do
	Reset()
	Key()
	case[2](true)
	Run(0.2)
	local off = not looking and not ns.MouseLookOn() and ns.MouseLookWanted()
	case[2](false)
	Run(0.2)
	Check(case[1] .. ": lets go, back after", off and looking and ns.MouseLookOn(), ns.MouseLookWhy())
end
Reset()
db.mouseLookLetGo = false
Key()
popup = true
Run(0.2)
Check("Let go off: a popup doesn't stop it", looking and ns.MouseLookOn())

-- What turns it off or holds it.
Reset()
Key()
-- (2026-12-22, the user: Mouse Look works without the Shoulder Cam; the Controls page's switch is what
-- turns it off with the tab on.)
db.shoulderCam = false
Run(0.2)
Check("the Shoulder Cam off: Mouse Look still on", looking and ns.MouseLookWanted())
Reset()
Key()
db.cameraControls = false
Run(0.2)
Check("the Controls page off: Mouse Look off", not looking and not ns.MouseLookWanted() and tick == nil)
db.cameraControls = nil
Reset()
Key()
db[ns.MOUSE_LOOK_TAB_KEY] = false
Run(0.2)
Check("its tab off: Mouse Look off", not looking and not ns.MouseLookWanted())
Reset()

-- (2026-12-23, the user: a left click walked you forward with the box off.)
Check("click box off: the left button is still given a job", overrides > 0, overrides)

-- Left-click what you point at.
local fight, pad, jobs, cvar = false, false, {}, "0"
InCombatLockdown = function() return fight end
ns.GamepadUIOn = function() return pad end
SetMouselookOverrideBinding = function(key, what)
	overrides = overrides + 1
	if not fight then jobs[key] = what end
end
local Get, Set = GetCVar, SetCVar
GetCVar = function(name) if name == "CursorFreelookCentering" then return cvar end return Get(name) end
SetCVar = function(name, value, ...)
	if name == "CursorFreelookCentering" then cvar = tostring(value) return end
	return Set(name, value, ...)
end
local function Clicks()
	return jobs.BUTTON1 == "INTERACTMOUSEOVER" and jobs["SHIFT-BUTTON1"] == "TARGETMOUSEOVER" and cvar == "1"
end
local function Plain() return next(jobs) == nil and cvar == "0" end
local STILL = "CLICK CinematicMouseLookNothing:LeftButton"
local function Still() return jobs.BUTTON1 == STILL and jobs["SHIFT-BUTTON1"] == STILL end
local function Jobs() return tostring(jobs.BUTTON1) .. " " .. tostring(jobs["SHIFT-BUTTON1"]) .. " " .. cvar end
Check("click box: off to start with", ns.DEFAULTS.mouseLookClick == false)
Reset()
db.mouseLookClick = true
Check("box on, Mouse Look off: nothing changed", Plain())
Key()
Check("key on: left click interacts, Shift targets, the pointer centered", Clicks(), Jobs())
popup = true
Run(0.2)
Check("a let-go keeps them (they couldn't be set again in a fight)", Clicks() and not looking)
popup = false
Key()
Check("key off: the buttons and your pointer setting back", Plain(), Jobs())
Key()
db.mouseLookClick = false
Run(0.2)
Check("its box off while on: the left button does nothing, your pointer back", Still() and cvar == "0" and looking, Jobs())
db.mouseLookClick = true
Run(0.2)
Check("...and on again: both set", Clicks())
local before = overrides
fight = true
Key()
Check("key off in a fight: nothing called (blocked there)", overrides == before and Clicks(), overrides - before)
fight = false
wow.Fire("PLAYER_REGEN_ENABLED")
Check("the fight over: both back", Plain(), Jobs())
fight = true
Key()
Check("key on in a fight: turning, no click yet", looking and Plain())
fight = false
wow.Fire("PLAYER_REGEN_ENABLED")
Check("the fight over: the click set", Clicks())
wow.Fire("PLAYER_LOGOUT")
Check("logout or /reload: your pointer setting back", cvar == "0", cvar)
Key()
pad = true
Key()
Check("the gamepad UI on: no click, no setting", looking and Plain())
pad = false
Reset()
db.mouseLookClick = false
Key()
Check("box off: left and Shift + left do nothing, your pointer setting kept", Still() and cvar == "0", Jobs())
Key()
Check("...key off: the game's own buttons", Plain(), Jobs())

-- Mark what you point at.
local unit, same, dead, attack, reaction, object = false, false, false, true, 2, nil
UnitExists = function(u) return u == "mouseover" and unit end
UnitIsUnit = function() return same end
UnitIsDead = function() return dead end
UnitCanAttack = function() return attack end
UnitReaction = function() return reaction end
Enum = Enum or {}
Enum.TooltipDataType = { Unit = 2, Corpse = 3, Object = 4 }
Enum.TooltipDataLineType = { QuestObjective = 8, QuestTitle = 17 }
C_TooltipInfo = C_TooltipInfo or {}
C_TooltipInfo.GetWorldCursor = function() return object end
Check("mark: off to start with", ns.DEFAULTS.mouseLookMark == false)
local function Point(set)
	unit, same, dead, attack, reaction, object = false, false, false, true, 2, nil
	for k, v in pairs(set) do
		if k == "unit" then unit = v elseif k == "same" then same = v elseif k == "dead" then dead = v
		elseif k == "attack" then attack = v elseif k == "reaction" then reaction = v else object = v end
	end
	wow.Fire("UPDATE_MOUSEOVER_UNIT")
	Run(0.5)
	return ns.MouseLookMarked()
end
db.mouseLookMark = true
Check("mark: nothing shown while Mouse Look is off", Point({ unit = true }) == nil)
Key()
Check("mark on, click box off: the pointer centered", cvar == "1", Jobs())
for _, case in ipairs({ { "an enemy", { unit = true }, "enemy" }, { "a neutral", { unit = true, reaction = 4 }, "neutral" },
	{ "a friend", { unit = true, attack = false }, "friend" }, { "a body", { unit = true, dead = true }, "body" },
	{ "your target", { unit = true, same = true } }, { "an object", { object = { type = 4, lines = {} } }, "object" },
	{ "a quest object", { object = { type = 4, lines = { { type = 8 } } } }, "quest" },
	{ "a unit's fading tooltip", { object = { type = 2 } } }, { "nothing", {} } }) do
	local got = Point(case[2])
	Check("mark: " .. case[1] .. " -> " .. tostring(case[3]), got == case[3], got)
end
Point({ unit = true })
unit = false
wow.Fire("UPDATE_MOUSEOVER_UNIT")
Run(0.1)
Check("mark: held a moment after you look away", ns.MouseLookMarked() == "enemy", ns.MouseLookMarked())
Run(0.4)
Check("mark: then gone", ns.MouseLookMarked() == nil)
Point({ unit = true })
popup = true
Run(0.2)
Check("mark: hidden while the cursor is let go", ns.MouseLookMarked() == nil)
popup = false
Run(0.2)
Check("mark: back with Mouse Look", ns.MouseLookMarked() == "enemy", ns.MouseLookMarked())
db.mouseLookMark = false
Run(0.2)
Check("mark: its box off: hidden, your pointer setting back", ns.MouseLookMarked() == nil and cvar == "0", cvar)
db.mouseLookMark = true
Run(0.2)
Key()
Check("mark: key off: gone, nothing runs", ns.MouseLookMarked() == nil and tick == nil and cvar == "0")
db.mouseLookMark = false
Check("nothing runs at the end", tick == nil and not looking)
print(fails == 0 and "ALL PASS" or fails .. " FAILED")
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
