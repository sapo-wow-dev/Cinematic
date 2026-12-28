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
local menu = false
local starts, stops, overrides = 0, 0, 0
local attributes = setmetatable({}, { __mode = "k" }) -- (the secure frames' own: the snippets run below)
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function(stand)
	stand.Methods.SetAttribute = function(self, name, value)
		attributes[self] = attributes[self] or {}
		attributes[self][name] = value
	end
	stand.Methods.GetAttribute = function(self, name) return attributes[self] and attributes[self][name] end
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
	Menu = { GetManager = function() return { IsAnyMenuOpen = function() return menu end } end }
	DropDownList1 = { IsShown = function() return false end }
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
	-- (Not the screen effect's own: Fade runs it.)
	if frame:GetName() ~= "CinematicMouseLookEffect" and (fn == nil or info.source:find("MouseLook", 1, true)) then
		if fn ~= nil or tick ~= nil then tick = fn and function(e) fn(frame, e) end or nil end
	end
	return SetOnUpdate(frame, fn, ...)
end
local timers = {}
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
local function Run(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.02
		for i = #timers, 1, -1 do
			local timer = timers[i]
			if timer.at <= now then table.remove(timers, i) timer.fn() end
		end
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
	{ "a flight path", function(v) taxi = v end }, { "a right-click menu", function(v) menu = v end } }) do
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
Check("Clicks off: the left button is still given a job", overrides > 0, overrides)

-- The clicks, the cursor and the right button.
local fight, pad = false, false
local jobs, cvars, override, registered = {}, {}, {}, nil
local YOURS = { CursorFreelookCentering = "0", CursorCenteredYPos = "0.58333", cursorSizePreferred = "-1",
	cameraYawMoveSpeed = "180", cameraPitchMoveSpeed = "90", SoftTargetInteract = "1", SoftTargetInteractRange = "10",
	SoftTargetInteractArc = "0", SoftTargetEnemy = "1", SoftTargetEnemyArc = "2", SoftTargetForce = "1",
	SoftTargetWithLocked = "1", SoftTargetMatchLocked = "1",
	SoftTargetIconInteract = "1", SoftTargetIconGameObject = "0" }
for name, value in pairs(YOURS) do cvars[name] = value end
InCombatLockdown = function() return fight end
ns.GamepadUIOn = function() return pad end
SetMouselookOverrideBinding = function(key, what)
	overrides = overrides + 1
	if not fight then jobs[key] = what end
end
local Get, Set = GetCVar, SetCVar
GetCVar = function(name) return cvars[name] or Get(name) end
SetCVar = function(name, value, ...)
	if YOURS[name] then
		assert(not (fight and name:find("^SoftTarget")), "a soft target setting written in a fight")
		cvars[name] = tostring(value)
		return
	end
	return Set(name, value, ...)
end
local function AllYours()
	for name, value in pairs(YOURS) do
		if tonumber(cvars[name]) ~= tonumber(value) then return false, name .. " " .. cvars[name] end
	end
	return true
end
-- A little secure environment: the snippets as the game would run them, fight or not.
local handles = setmetatable({}, { __mode = "k" })
local refs = {}
local function RunSnippet(frame, body)
	local handle = handles[frame]
	if not handle then
		handle = {
			GetAttribute = function(_, name) return frame:GetAttribute(name) end,
			SetAttribute = function(_, name, value) frame:SetAttribute(name, value) end,
			RunAttribute = function(_, name) RunSnippet(frame, frame:GetAttribute(name)) end,
			ClearBindings = function() override.BUTTON2 = nil end,
			SetBindingClick = function(_, _, key, name) override[key] = "CLICK " .. name end,
			SetBinding = function(_, _, key, what) override[key] = what end,
			GetFrameRef = function(_, name) return handles[refs[frame][name]] end,
			CallMethod = function(_, name, ...) frame[name](frame, ...) end,
		}
		handles[frame] = handle
	end
	local env = { self = handle }
	if body then setfenv(assert(loadstring(body)), env)() end
end
wow.Methods.Execute = function(self, body)
	assert(not fight, "Execute in a fight")
	RunSnippet(self, body)
end
wow.Methods.SetFrameRef = function(self, name, frame)
	refs[self] = refs[self] or {}
	refs[self][name] = frame
	RunSnippet(frame, nil)
end
local keys = { "NUMPAD5" }
GetBindingKey = function(name) if name == "CINEMATIC_MOUSELOOK" then return unpack(keys) end end
-- (Each frame's own, as the game keeps them: other parts of the addon clear theirs as a fight starts.)
local owner = {}
SetOverrideBindingClick = function(frame, _, key, name)
	assert(not fight, "a binding set in a fight")
	override[key], owner[key] = "CLICK " .. name, frame
end
ClearOverrideBindings = function(frame)
	for key, of in pairs(owner) do if of == frame then override[key], owner[key] = nil, nil end end
end
RegisterStateDriver = function(frame, _, condition) registered = { frame = frame, condition = condition } end
UnregisterStateDriver = function() registered = nil end
-- What the pointer's on now, as the game's state driver would say it.
local function On(what)
	local frame = registered.frame
	frame:SetAttribute("state-aim", what)
	RunSnippet(frame, frame:GetAttribute("_onstate-aim"))
end
-- Your key: the secure button's while it's armed, else the plain binding.
local function Press()
	if override.NUMPAD5 then
		RunSnippet(_G.CinematicMouseLookKey, _G.CinematicMouseLookKey:GetAttribute("_onclick"))
	else
		Cinematic_ToggleMouseLook()
	end
	Run(0.2)
end
local STILL = "CLICK CinematicMouseLookNothing:LeftButton"
local function Jobs() return ("%s, %s, centering %s, right %s"):format(tostring(jobs.BUTTON1), tostring(jobs["SHIFT-BUTTON1"]),
	cvars.CursorFreelookCentering, tostring(override.BUTTON2)) end
local function Are(left, shift, center)
	return jobs.BUTTON1 == left and jobs["SHIFT-BUTTON1"] == shift and cvars.CursorFreelookCentering == center
end
local function LeftJobs() return Are("INTERACTMOUSEOVER", "TARGETMOUSEOVER", "1") end
local function PadJobs()
	return Are("CLICK CinematicMouseLookTarget:LeftButton", "CLICK CinematicMouseLookTarget:LeftButton", "1")
end
local function Plain() return Are(nil, nil, "0") and override.BUTTON2 == nil end
Check("Clicks: Off to start with, no height, size or effect", ns.DEFAULTS.mouseLookClicks == "off"
	and ns.DEFAULTS.mouseLookHeight == 0 and ns.DEFAULTS.mouseLookBig == false and ns.DEFAULTS.mouseLookEffect == "none")
Reset()
Key()
Check("Off: left and Shift + left do nothing, no cursor of ours", Are(STILL, STILL, "0"), Jobs())
Key()
db.mouseLookClicks = "left"
ns.MouseLookApply()
Check("Left, Mouse Look off: nothing changed", Plain() and AllYours(), Jobs())
Key()
Check("Left: left click interacts, Shift targets, the cursor centered, no right button of ours", LeftJobs()
	and registered == nil and override.BUTTON2 == nil, Jobs())
popup = true
Run(0.2)
Check("a let-go keeps them (they couldn't be set again in a fight)", LeftJobs() and not looking)
popup = false
Key()
Check("key off: the buttons and your settings back", Plain() and AllYours(), Jobs())
Key()
db.mouseLookClicks = "off"
Run(0.2)
Check("Off while on: the left button does nothing, your cursor back", Are(STILL, STILL, "0") and looking, Jobs())
db.mouseLookClicks = "left"
Run(0.2)
Check("...and Left again: both set", LeftJobs())
local before = overrides
fight = true
Key()
Check("key off in a fight: nothing called (blocked there)", overrides == before and LeftJobs(), overrides - before)
fight = false
wow.Fire("PLAYER_REGEN_ENABLED")
Check("the fight over: both back", Plain(), Jobs())
fight = true
Key()
Check("key on in a fight: turning, no click yet", looking and Plain())
fight = false
wow.Fire("PLAYER_REGEN_ENABLED")
Check("the fight over: the click set", LeftJobs())

-- The start: slowed for a moment, never left slow.
Reset()
Cinematic_ToggleMouseLook()
Check("the start: both turning speeds held low", cvars.cameraYawMoveSpeed == "0.10" and cvars.cameraPitchMoveSpeed == "0.10",
	cvars.cameraYawMoveSpeed)
Run(0.1)
Check("...yours 0.1 s later", tonumber(cvars.cameraYawMoveSpeed) == 180 and tonumber(cvars.cameraPitchMoveSpeed) == 90,
	cvars.cameraYawMoveSpeed)
Key()
Cinematic_ToggleMouseLook()
Cinematic_ToggleMouseLook()
Check("on and off at once: your speeds back", tonumber(cvars.cameraYawMoveSpeed) == 180, cvars.cameraYawMoveSpeed)

-- Height and size.
Key()
Check("height: yours untouched till it's moved", cvars.CursorCenteredYPos == "0.58333" and ns.MouseLookHeight() == 0.58333)
db.mouseLookHeight, db.mouseLookBig = 0.45, true
Run(0.2)
Check("height and Large: set while it's on", cvars.CursorCenteredYPos == "0.450" and cvars.cursorSizePreferred == "2",
	cvars.CursorCenteredYPos .. " " .. cvars.cursorSizePreferred)
db.mouseLookHeight = 0.7
starts, stops = 0, 0
Run(0.2)
Check("a new height: the turning started again once, there (the cursor you see moves only then)", starts == 1 and stops == 1
	and looking and ns.MouseLookOn(), starts .. " " .. stops)
Run(0.3)
Check("...only once, your turning speed back", starts == 1 and tonumber(cvars.cameraYawMoveSpeed) == 180, starts)
Check("the slider moved: the cursor with it", cvars.CursorCenteredYPos == "0.700" and ns.MouseLookHeight() == 0.7)
wow.Fire("PLAYER_LOGOUT")
Check("logout or /reload: all your settings back", AllYours())
Reset()
Run(0.2) -- (the cursor made anew: another size for 0.1 s, "fresh" below)
Check("key off: all your settings back", AllYours())
db.mouseLookHeight, db.mouseLookBig = 0, false

-- The cursor made anew after a centered turning (run q92fe: clicks on the world landed beside the drawn tip till the size
-- was written). sizes: each size written, in order.
do
	local sizes, SetWas = {}, SetCVar
	SetCVar = function(name, value, ...)
		if name == "cursorSizePreferred" then sizes[#sizes + 1] = tostring(value) end
		return SetWas(name, value, ...)
	end
	local function Sizes() local all = table.concat(sizes, " ") sizes = {} return all end
	db.mouseLookClicks = "left"
	Run(0.5)
	Key()
	Run(0.3)
	sizes = {}
	Run(1)
	Check("fresh: nothing written while it turns", Sizes() == "")
	Key()
	Run(0.3)
	local all = Sizes()
	Check("fresh: key off: another size, then yours, nothing kept", all == "0 -1" and AllYours()
		and db.savedCVars.cursorSizePreferred == nil, all)
	Key()
	popup = true
	Run(0.4)
	all = Sizes()
	Check("fresh: let go for a window: the same", all == "0 -1", all)
	looking = true
	down.RightButton = true
	Run(0.2)
	Check("fresh: your own right-drag then: nothing while it's held", Sizes() == "")
	down.RightButton, looking = false, false
	wow.Fire("GLOBAL_MOUSE_UP", "RightButton")
	Run(0.3)
	all = Sizes()
	Check("fresh: ...and again as it ends", all == "0 -1", all)
	popup = false
	Run(0.2)
	fight = true
	Key()
	Run(0.3)
	all = Sizes()
	Check("fresh: key off in a fight: the same", all == "0 -1", all)
	fight = false
	wow.Fire("PLAYER_REGEN_ENABLED")
	Run(0.3)
	Sizes()
	db.mouseLookBig = true
	Key()
	popup = true
	Run(0.4)
	all = Sizes()
	Check("fresh: Large, let go: Large again after, yours still kept", all == "2 1 2" and db.savedCVars.cursorSizePreferred == "-1", all)
	popup = false
	Run(0.2)
	-- (Off and on again inside the moment.)
	Cinematic_ToggleMouseLook()
	Run(0.05)
	Cinematic_ToggleMouseLook()
	Run(0.4)
	Check("fresh: off and on at once: Large, yours still kept", cvars.cursorSizePreferred == "2"
		and db.savedCVars.cursorSizePreferred == "-1", cvars.cursorSizePreferred)
	db.mouseLookBig = false
	Key()
	Run(0.4)
	Check("fresh: all yours at the end", AllYours() and db.savedCVars.cursorSizePreferred == nil)
	Sizes()
	db.mouseLookClicks = "off"
	Key()
	Key()
	Run(0.3)
	Check("fresh: Clicks off never centers: no size written", Sizes() == "")
	SetCVar = SetWas
end

-- Gamepad.
db.mouseLookClicks = "pad"
ns.MouseLookApply()
Check("Gamepad, Mouse Look off: the driver and your key armed, the right button yours", registered ~= nil
	and override.NUMPAD5 == "CLICK CinematicMouseLookKey" and Plain(), Jobs())
Check("aim help in its condition, enemies first", registered and registered.condition:find("^%[@mouseover,harm,nodead%] attack")
	and registered.condition:find("@softinteract", 1, true) ~= nil)
On("use")
Check("...the pointer moving over things: still yours", override.BUTTON2 == nil)
Press()
Check("on: the left button targets, the right one interacts", PadJobs() and override.BUTTON2 == "INTERACTMOUSEOVER", Jobs())
Check("aim help: soft targeting on", cvars.SoftTargetInteract == "3" and cvars.SoftTargetEnemy == "3" and cvars.SoftTargetForce == "0"
	and cvars.SoftTargetInteractRange == "10")
Check("...and it goes on with a target held (qb2a8: a nameplate clicked did nothing)", cvars.SoftTargetWithLocked == "2"
	and cvars.SoftTargetMatchLocked == "0")
Check("in a fight your target first, out of one what you face", _G.CinematicMouseLookAttack:GetAttribute("macrotext"):find(
	"[combat,@target,harm,nodead][@softenemy,harm,nodead][@target,harm,nodead]", 1, true) ~= nil)
Check("the left button targets what you face, off everything", _G.CinematicMouseLookTarget:GetAttribute("macrotext")
	== "/target [@mouseover,exists][@softenemy,harm,nodead][@softinteract,exists]")
-- The cursor by the pick (the user, 2026-12-27: "a system that has the cursor change depending on what you target").
do
	local units, atlas, drawn, resets, sets = {}, nil, nil, 0, 0
	local foe, dead, CanWas, DeadWas = false, false, UnitCanAttack, UnitIsDead
	UnitCanAttack, UnitIsDead = function() return foe end, function() return dead end
	local Exists, Set, Back, Pic = UnitExists, SetCursor, ResetCursor, SetUnitCursorTexture
	UnitExists = function(unit) return units[unit] or false end
	UnitIsGameObject = function() return false end
	SetCursor = function(file) drawn, sets = file, sets + 1 end
	ResetCursor = function() drawn, resets = nil, resets + 1 end
	local number, ids = nil, 0
	SetUnitCursorTexture = function(texture)
		texture.GetAtlas, texture.GetTexture = function() return atlas end, function() return number end
		return true
	end
	GetFileIDFromPath = function(file)
		ids = ids + 1
		return file:find("Buy", 1, true) and 77 or not file:find("Odd", 1, true) and 1 or nil
	end
	On("use")
	Run(0.3)
	sets, resets = 0, 0
	Run(0.3)
	Check("cursor: nothing picked, the game's own", drawn == nil and sets == 0 and ns.MouseLookAimCursor() == nil)
	On("attack")
	sets = 0
	Run(0.2)
	Check("cursor: an enemy picked, the sword, set each frame", drawn == "Interface\\Cursor\\Attack" and sets >= 5, sets)
	units.mouseover = true
	Run(0.2)
	-- (The user, 2026-12-28: the sword stayed over a friendly NPC, ResetCursor alone not taking it. So the picture is ours
	-- there too, set each frame: this one has none, the arrow.)
	Check("cursor: on a friend with no picture, the arrow, not the sword", drawn == "Interface\\Cursor\\Point" and resets == 0, drawn)
	sets = 0
	Run(0.2)
	Check("cursor: ...set each frame", sets >= 2, sets)
	atlas = "Cursor Crosshair_Buy_64"
	Run(0.2)
	Check("cursor: on a friend with one, theirs", drawn == "Interface\\Cursor\\Buy", drawn)
	atlas, foe = nil, true
	Run(0.2)
	Check("cursor: on an enemy, the sword", drawn == "Interface\\Cursor\\Attack", drawn)
	dead = true
	Run(0.2)
	Check("cursor: on a body, the game's own", drawn == nil and resets == 1, drawn)
	-- (A game whose ResetCursor takes nothing: off everyone with no pick, the arrow is left, never the sword.)
	foe, dead, units.mouseover = false, false, nil
	Run(0.2)
	local Real = ResetCursor
	ResetCursor = function() end
	On("use")
	Run(0.2)
	Check("cursor: a dead ResetCursor leaves the arrow", drawn == "Interface\\Cursor\\Point", drawn)
	ResetCursor = Real
	units.mouseover, units.softinteract, atlas = nil, true, "Cursor Crosshair_Speak_64"
	On("use")
	Run(0.2)
	Check("cursor: someone to talk to, speech", drawn == "Interface\\Cursor\\Speak", drawn)
	atlas = "Cursor Crosshair_Odd_64"
	Run(0.2)
	Check("cursor: a picture this client lacks, the gear", drawn == "Interface\\Cursor\\Interact", drawn)
	atlas, number = nil, 77
	Run(0.2)
	Check("cursor: the game gives a file's number, its picture", (drawn or ""):find("Buy$") ~= nil, drawn)
	ids = 0
	Run(0.5)
	Check("cursor: ...looked up once", ids == 0, ids)
	popup = true
	Run(0.2)
	Check("cursor: a window open, the game's own", drawn == nil and not looking)
	popup = false
	Run(0.3)
	ns.cursorHidden, resets, sets = true, 0, 0
	Run(0.2)
	Check("cursor: gone by Cursor Hide, left alone", resets == 0 and sets <= 5 and ns.MouseLookAimCursor() == nil, sets)
	ns.cursorHidden = false
	Run(0.2)
	db.mouseLookAim = false
	Run(0.2)
	Check("cursor: Aim help off, the game's own", drawn == nil)
	db.mouseLookAim = true
	units = {}
	Run(0.2)
	UnitExists, SetCursor, ResetCursor, SetUnitCursorTexture = Exists, Set, Back, Pic
	UnitCanAttack, UnitIsDead = CanWas, DeadWas
end
On("attack")
Check("over an enemy: the right button attacks", override.BUTTON2 == "CLICK CinematicMouseLookAttack", override.BUTTON2)
db.mouseLookComeBack = false
Right()
Check("Stay on after a right click off: Gamepad stays on all the same", looking and ns.MouseLookWanted())
popup = true
Run(0.2)
Check("a window: the right button yours", override.BUTTON2 == nil and not looking)
popup = false
Run(0.2)
Check("...closed: ours again, as the pointer says", override.BUTTON2 == "CLICK CinematicMouseLookAttack" and looking)
local fishing = true
ns.FishHoldsRight = function() return fishing end
Run(0.2)
Check("fishing holds the right button: ours lets go", override.BUTTON2 == nil)
fishing = false
Run(0.2)
Check("...and has it again", override.BUTTON2 ~= nil)
wow.Fire("PLAYER_REGEN_DISABLED")
fight = true
On("use")
Check("in a fight: the driver switches it", override.BUTTON2 == "INTERACTMOUSEOVER")
Press()
Check("your key in a fight: off, the right button yours at once", override.BUTTON2 == nil and not looking
	and not ns.MouseLookWanted(), Jobs())
Press()
Check("...and on again, with its job", override.BUTTON2 == "INTERACTMOUSEOVER" and looking)
Press()
fight = false
wow.Fire("PLAYER_REGEN_ENABLED")
Run(0.2)
Check("the fight over, off: everything yours", Plain() and AllYours(), Jobs())
-- (A window open as the fight starts: the job's back for when it closes, no way to give it mid-fight.)
Press()
popup = true
Run(0.2)
wow.Fire("PLAYER_REGEN_DISABLED")
fight = true
popup = false
Run(0.2)
Check("a window closed mid-fight: the right button has its job", override.BUTTON2 ~= nil and looking, Jobs())
fight = false
wow.Fire("PLAYER_REGEN_ENABLED")
db.mouseLookAim = false
Run(0.2)
Check("aim help off: your soft targeting back, only the pointer counts", cvars.SoftTargetInteract == "1"
	and registered.condition == "[@mouseover,harm,nodead] attack; use")
db.mouseLookAim = true
keys = { "F8" }
wow.Fire("UPDATE_BINDINGS")
Check("the key changed: the new one armed, the old one let go", override.F8 ~= nil and override.NUMPAD5 == nil)
keys = { "NUMPAD5" }
wow.Fire("UPDATE_BINDINGS")
pad = true
Run(0.2)
Check("the gamepad UI on: nothing of ours, still turning", looking and Plain() and registered == nil and override.NUMPAD5 == nil,
	Jobs())
pad = false
Run(0.2)
Check("...off again: ours", PadJobs() and registered ~= nil)
db.mouseLookClicks = "off"
Run(0.2)
Key()
db.mouseLookClicks = "pad"
ns.BumpSettings()
Check("a profile with Gamepad, Mouse Look off: armed at once", registered ~= nil and override.NUMPAD5 ~= nil and Plain())
db.mouseLookClicks = "off"
ns.BumpSettings()
Check("back to Off: the driver and the key let go", registered == nil and override.NUMPAD5 == nil and override.BUTTON2 == nil)
Reset()

-- Cameras held to CineMode (Allow outside CineMode off): armed as it comes on, let go as it goes.
db.mouseLookClicks, db.outsideCineCameras, ns.lastCinematic = "pad", false, false
ns.RefreshOutsideCine()
Check("CineMode off, cameras held to it: nothing armed", registered == nil and override.NUMPAD5 == nil)
ns.lastCinematic = true
ns.RefreshOutsideCine()
Check("CineMode on: the right button and the key armed, before any press", registered ~= nil and override.NUMPAD5 ~= nil)
db.mouseLookClicks, db.outsideCineCameras = "off", true
ns.MouseLookApply()

-- The screen effect.
local drawn, level, frame
local function Effect() drawn, level, frame = ns.MouseLookEffectNow() return drawn end
local function Fade(seconds) -- (its own OnUpdate: not the driver's)
	for _ = 1, seconds / 0.05 do
		local _, _, f = ns.MouseLookEffectNow()
		local fn = f and f:IsShown() and f:GetScript("OnUpdate")
		if fn then fn(f, 0.05) end
	end
end
Key()
Check("effect: None makes no frame", select(3, ns.MouseLookEffectNow()) == nil)
for _, kind in ipairs({ "vignette", "bars", "haze", "glow" }) do
	db.mouseLookEffect = kind
	ns.MouseLookApply()
	Fade(1)
	Check("effect: " .. kind .. " all the way in", Effect() == kind and level == 1 and frame:IsShown(), level)
end
-- (The user, 2026-12-27: "screen effect breaks when you open a panel with the npc". It went with each let-go.)
popup = true
Run(0.2)
Fade(1)
Check("effect: a window open, the turning let go: still all the way in", not looking and Effect() == "glow" and level == 1
	and frame:IsShown(), level)
popup = false
Run(0.2)
Check("effect: the window closed: turning again, never faded", looking and Effect() == "glow" and level == 1, level)
popup = true
Run(0.2)
Key()
Fade(1)
Check("effect: the key off with a window open: gone", Effect() == nil and not frame:IsShown(), level)
Key()
Fade(1)
Check("effect: the key on with a window open: in, before any turning", not looking and Effect() == "glow" and level == 1, level)
popup = false
Run(0.2)
Key()
Fade(1)
Check("effect: gone after the key, nothing left running", Effect() == nil and not frame:IsShown()
	and frame:GetScript("OnUpdate") == nil, level)
db.mouseLookEffect = "none"
Check("nothing runs at the end", tick == nil and not looking and Plain() and AllYours())
print(fails == 0 and "ALL PASS" or fails .. " FAILED")
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
