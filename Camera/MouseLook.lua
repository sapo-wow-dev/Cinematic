-- Mouse Look (the Controls page's Mouse tab; a player's wish, Discord
-- 2026-12-09, Tools/features/requests.md): a key (CINEMATIC_MOUSELOOK, not
-- bound to start with) turns the camera with the mouse, no button held, till
-- it's pressed again. It's the game's own mouselook (MouselookStart): it stays
-- on by itself, in fights too (rule forever.mouselook.start-stays-on, probe
-- q3ca7). On the Controls page, with the Shoulder Cam on or off (2026-12-22);
-- no Show in row: the key says where (user 2026-12-16).
--   Clicks (mouseLookClicks, "off"; the mock Tools/mouse-gamepad-mock.src.html,
--     the user 2026-12-27: "almost like using gamepad"):
--     "off": no cursor, the left button does nothing (the game's own walks you).
--     "left": the left button talks, loots, uses or attacks, Shift targets.
--     "pad": the right button does, picked by secure code (the right button,
--     below), and the left one targets.
--     With "left" and "pad" the game's own cursor stands in the middle and
--     changes to what it's on (a sword over an enemy): the one cursor.
--   Cursor height (mouseLookHeight, 0: the game's own) and Cursor size
--     (mouseLookBig, off): the game's own settings, held while it's on.
--   Aim help (mouseLookAim, on; with "pad" only): the game's soft targeting
--     while it's on, so a right click off everything uses what's in front.
--   Screen effect (mouseLookEffect, "none"): below.
--   Stay on after a right click (mouseLookComeBack, on): the game ends it as
--     a right click comes up; it starts again the next frame. Off: a right
--     click ends Mouse Look, as the game does. (Not with "pad": there a right
--     click has a job of ours, and never ends it.)
--   Let go for windows, chat and ground spells (mouseLookLetGo, on): the
--     cursor back while a game window, a menu, a popup, the bags or our
--     settings are open, you type, a spell waits for its spot on the ground or
--     the cursor holds something; Mouse Look again as they go.
-- Our cameras take it as you holding the camera while it's on (Camera.lua's
-- MouselookIsYou): with GamePadEnable on, Forever's default, they didn't, and
-- a scene or the AFK camera turning the view would have turned you (q3ca7).
-- cam_mouselook: the rule word (the rule editor's Camera words), true while
-- it's on, so the Vignette or any row can go by it (Frames.lua's facts).
-- Cost: nothing of ours runs while off (with "pad" the game's state driver asks
-- one macro condition five times a second). On: one OnUpdate, IsMouselooking
-- each frame; the let-go looks (a dozen IsShown) every LOOK seconds; no tables,
-- no strings made. The screen effect: drawn as it fades (half a second), then
-- two numbers compared five times a second.
-- /cine debug freelook (Dev/CursorDriverTest.lua) tests it in game;
-- Tools/offline/mouselook.lua offline.
local _, ns = ...
local CreateFrame = ns.TimedFile("Camera/MouseLook.lua")

local DEFAULTS = ns.DEFAULTS
DEFAULTS.mouseLookComeBack = true  -- back after a right click ends it
DEFAULTS.mouseLookLetGo = true     -- the cursor back for windows, chat and ground spells
DEFAULTS.mouseLookClicks = "off"   -- "off", "left" or "pad"
DEFAULTS.mouseLookHeight = 0       -- how high the cursor stands (0-1 of the screen; 0: the game's own setting)
DEFAULTS.mouseLookBig = false      -- the game's cursor two sizes up
DEFAULTS.mouseLookAim = true       -- soft targeting, with "pad"
DEFAULTS.mouseLookEffect = "none"  -- "none", "vignette", "bars", "haze" or "glow"
DEFAULTS.mouseLookVignette = 0.4   -- ...each one's own strength
DEFAULTS.mouseLookBars = 0.3
DEFAULTS.mouseLookHaze = 0.5
DEFAULTS.mouseLookGlow = 0.2

ns.Module("cameras", function() -- (the rest of this file: only with Cameras loaded, Modules.lua)
local L = ns.L

local TAB_KEY = "tabOn:Shoulder Cam/page:mouselook" -- (its tab's own switch, ShoulderCam.lua's tab list)
ns.MOUSE_LOOK_TAB_KEY = TAB_KEY
local LOOK = 0.1 -- seconds between the let-go looks
local RIGHT_UP_HOLD = 0.3 -- a turning that ends this soon after a right click came up: the click's doing

-- wanted: the key turned it on; ours: we hold the game's mouselook now;
-- why: what holds it off now (nil: nothing); rightUpAt: the last right click's end;
-- slowTill: the start's slow turning ends then (nil: not slowed).
local state = { wanted = false, ours = false, why = nil, lookIn = 0, rightUpAt = -math.huge }
local driver = CreateFrame("Frame")
local PANELS = { "left", "center", "right", "doublewide", "fullscreen" }

function ns.MouseLookOn() return state.ours end
function ns.MouseLookWanted() return state.wanted end
function ns.MouseLookWhy() return state.why end
-- The last on/off: when, why (nil: on), whether the game still had it turning then.
function ns.MouseLookLastChange() return state.changedAt, state.changedWhy, state.changedLooking, state.restarts,
	state.restartAt end

-- What the clicks do: "off", "left" or "pad".
local function Mode()
	local mode = ns.db.mouseLookClicks
	return (mode == "left" or mode == "pad") and mode or "off"
end
ns.MouseLookMode = Mode

-- Why it can't be on at all (or nil): Cinematic, Enable Cameras and the Controls page, the tab.
-- (Not the Shoulder Cam since 2026-12-22, the user: Mouse Look has its own page under Controls.)
local function Blocked()
	local db = ns.db
	if not db or not ns.ModuleLoaded("cameras") or ns.IsSuspended() then return "Cinematic stopped" end
	if db[TAB_KEY] == false then return "its tab is off" end
	if ns.Setting(TAB_KEY) == false or ns.Setting("cameraControls") == false then return "Cameras are off" end
end
ns.MouseLookBlocked = Blocked

local function AnyPanel()
	if not GetUIPanel then return false end
	for _, side in ipairs(PANELS) do
		if GetUIPanel(side) then return true end
	end
	return false
end
-- A right-click menu or a dropdown (the older kind too).
local function AnyMenu()
	local menus = _G.Menu
	local manager = menus and menus.GetManager and menus.GetManager()
	if manager and manager.IsAnyMenuOpen and manager:IsAnyMenuOpen() then return true end
	local list = _G.DropDownList1
	return list ~= nil and list:IsShown() or false
end
-- Why the cursor's wanted for now (or nil): Let go for windows, chat and ground spells.
local function LetGo()
	if ns.db.mouseLookLetGo == false then return end
	if ns.IsChatActive and ns.IsChatActive() then return "typing" end
	if SpellIsTargeting() then return "a spell waits for its spot" end
	if GetCursorInfo() ~= nil then return "the cursor holds something" end
	if (StaticPopup_IsAnyDialogShown and StaticPopup_IsAnyDialogShown()) then return "a popup" end
	if ns.MenuWindowOpen() or ns.NPCWindowOpen() or AnyPanel() then return "a window" end
	if AnyMenu() then return "a menu" end
	if IsAnyBagOpen and IsAnyBagOpen() then return "the bags" end
	if ns.SettingsWindowOpen and ns.SettingsWindowOpen() then return "the settings" end
	local editor = _G.CinematicRuleEditor
	if editor and editor:IsShown() then return "the rule editor" end
end
ns.MouseLookLetGoWhy = LetGo

-- The screen effect (mouseLookEffect): one of the Atmosphere pages' own, with a strength of its own, fading in with the
-- key and out with it. Not with each let-go: a window, chat or a menu frees the cursor and leaves it up (the user,
-- 2026-12-27: it went and came back with every NPC's window). With Atmosphere left out too. The pages' own of the same
-- kind up already: only what it lacks is laid over it, so the stronger shows, not both.
local FADE, WATCH = 0.5, 0.2 -- seconds to fade; seconds between looks at the pages' own
local BARS_MOST = 0.2 -- (a bar's share of the screen's height at full strength)
local EFFECT_KEYS = { vignette = "mouseLookVignette", bars = "mouseLookBars", haze = "mouseLookHaze", glow = "mouseLookGlow" }
ns.MOUSE_LOOK_EFFECTS = EFFECT_KEYS

-- One frame's four effects (the screen's, and the tab's picture): fx.Draw(kind, strength, level, w, h, has): kind at
-- strength (0-1), level of the way in, on a frame w x h. has: how much of it shows there already.
function ns.MakeLookEffect(frame)
	local fx = {}
	local haze = frame:CreateTexture(nil, "ARTWORK", nil, 1)
	haze:SetAllPoints()
	haze:SetTexture(ns.TEXTURES .. "Focus")
	local glow = frame:CreateTexture(nil, "ARTWORK", nil, 2)
	glow:SetAllPoints()
	glow:SetColorTexture(1, 1, 1, 1)
	glow:SetBlendMode("ADD")
	local over = CreateFrame("Frame", nil, frame)
	over:SetAllPoints()
	local edges = ns.CreateVignette(over)
	local top, bottom = over:CreateTexture(nil, "OVERLAY"), over:CreateTexture(nil, "OVERLAY")
	for point, bar in pairs({ TOP = top, BOTTOM = bottom }) do
		bar:SetColorTexture(0, 0, 0, 1)
		bar:SetPoint(point .. "LEFT")
		bar:SetPoint(point .. "RIGHT")
	end
	fx.top, fx.edges, fx.haze, fx.glow = top, edges, haze, glow
	local low, high = { 0, 0, 0, 1 }, { 0, 0, 0, 1 } -- (the glow's colors, the inn's own: Atmosphere/Tint.lua)
	-- (Laid over `has`, it comes out as `want`.)
	local function Lacks(want, has) return want > has and (want - has) / (1 - has) or 0 end
	function fx.Draw(kind, strength, level, w, h, has)
		has = has or 0
		local mist = kind == "haze" and Lacks(strength * level, has) or 0
		haze:SetShown(mist > 0)
		haze:SetAlpha(mist)
		local warm = kind == "glow" and math.max(0, strength * level - has) or 0
		glow:SetShown(warm > 0)
		if warm > 0 then
			low[1], low[2], low[3] = warm, 0.62 * warm, 0.23 * warm
			high[1], high[2], high[3] = 0.46 * warm, 0.27 * warm, 0.09 * warm
			ns.TintParts.SetGradient(glow, "VERTICAL", low, high)
		end
		local dark = kind == "vignette" and Lacks(ns.VignetteAlpha(strength) * level, has) or 0
		ns.SetVignette(edges, 0.25, dark, nil, nil, nil, w, h)
		local bar = kind == "bars" and strength * BARS_MOST * h * level or 0
		top:SetShown(bar > 0)
		bottom:SetShown(bar > 0)
		if bar > 0 then
			top:SetHeight(bar)
			bottom:SetHeight(bar)
		end
	end
	return fx
end

local screen = { level = 0, kind = nil, strength = 0, has = 0, wait = 0 }
local function EffectNow()
	local kind = ns.db.mouseLookEffect
	local key = EFFECT_KEYS[kind]
	if not (state.wanted and key) then return nil, 0 end
	return kind, math.max(0, math.min(1, tonumber(ns.db[key]) or DEFAULTS[key]))
end
-- How much of it the Atmosphere pages have up now. (Bars: the taller covers the other.)
local function EffectHas(kind)
	local drawn = ns.tintDrawn
	if kind == "haze" then return ns.FocusAlphaNow and ns.FocusAlphaNow() or 0 end
	if kind == "vignette" then return drawn and drawn.vignette or 0 end
	if kind == "glow" then return drawn and drawn.glow or 0 end
	return 0
end
local function EffectTick(frame, elapsed)
	local kind, strength = EffectNow()
	local want = kind and 1 or 0
	if screen.level == want and want == 1 then
		screen.wait = screen.wait - elapsed
		if screen.wait > 0 then return end
		screen.wait = WATCH
	end
	local level = ns.Approach(screen.level, want, elapsed, FADE)
	if not kind then kind, strength = screen.kind, screen.strength end -- (fading out: as it was)
	local has = EffectHas(kind)
	if level ~= screen.level or kind ~= screen.kind or strength ~= screen.strength or has ~= screen.has then
		screen.level, screen.kind, screen.strength, screen.has = level, kind, strength, has
		local w, h = ns.CoverSize()
		frame.fx.Draw(kind, strength, level * level * (3 - 2 * level), w, h, has)
	end
	if level == 0 then
		frame:Hide()
		ns.SetOnUpdate(frame, nil)
	end
end
-- Mouse Look came on or went off, or its effect changed.
local function EffectKick()
	local frame = screen.frame
	if not frame then
		if not EffectNow() then return end
		frame = CreateFrame("Frame", "CinematicMouseLookEffect", UIParent)
		ns.CoverWorld(frame)
		frame:SetFrameStrata("BACKGROUND")
		frame:SetFrameLevel(1) -- (over the tint, under the letterbox)
		frame:EnableMouse(false)
		ns.AddOverlay(frame)
		frame.fx = ns.MakeLookEffect(frame)
		frame:Hide()
		screen.frame = frame
	end
	screen.wait = 0
	if screen.level == 0 and not EffectNow() then return end
	frame:Show()
	ns.SetOnUpdate(frame, EffectTick)
end
-- (For the test's log: what's up, how far in, its frame.)
function ns.MouseLookEffectNow() return screen.level > 0 and screen.kind or nil, screen.level, screen.frame end

-- The right button, with Clicks on Gamepad: attack a living enemy, else the game's "interact with mouseover" (talk,
-- loot, use). Only secure code can change a binding in a fight, so a state driver switches it there (the game asks its
-- condition five times a second; rule forever.mouselook.right-button-override, run qbb88). While Mouse Look is let go
-- your right button is the game's again; in a fight that can't be told to secure code by us, so the key itself is a
-- secure button too: it turns the right button's job on and off with it, fight or not. (A window opened in a fight
-- leaves it ours till the window or the fight is over.)
-- Aim help: off everything, your target in a fight, then what the game's soft targeting has in front of you: someone or
-- something to use, an enemy; then your target. The turning mouse never touches a nameplate or a name (the game gives no
-- unit there, run qb2a8), so a click on one goes by this too. The left button targets by the same pick, in a fight as
-- well: how you change target there, as the right one stays on yours.
local ATTACK, KEY, TARGET = "CinematicMouseLookAttack", "CinematicMouseLookKey", "CinematicMouseLookTarget"
local AT = "[@mouseover,harm,nodead] attack; use"
local AT_AIM = "[@mouseover,harm,nodead] attack; [@mouseover,exists] use; [combat,@target,harm,nodead] attack; " ..
	"[@softinteract,exists] use; [@softenemy,harm,nodead] attack; [@target,harm,nodead] attack; use"
local BIND = [[
	if not self:GetAttribute("look") then
		self:ClearBindings()
	elseif self:GetAttribute("state-aim") == "attack" then
		self:SetBindingClick(true, "BUTTON2", "CinematicMouseLookAttack")
	else
		self:SetBinding(true, "BUTTON2", "INTERACTMOUSEOVER")
	end
]]
local pad = { at = nil, look = false } -- (at: the condition registered now, nil: none; look: the job's on)

local function MacroButton(name, text)
	local button = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
	button:RegisterForClicks("AnyDown", "AnyUp")
	button:SetAttribute("useOnKeyDown", false)
	button:SetAttribute("type", "macro")
	button:SetAttribute("macrotext", text)
	return button
end
local function PadMake()
	if pad.driver then return end
	local attack = MacroButton(ATTACK, "/target [@mouseover,harm,nodead][combat,@target,harm,nodead]" ..
		"[@softenemy,harm,nodead][@target,harm,nodead]\n/startattack [harm,nodead]")
	MacroButton(TARGET, "/target [@mouseover,exists][@softenemy,harm,nodead][@softinteract,exists]")
	local holder = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
	holder:SetAttribute("bind", BIND)
	holder:SetAttribute("_onstate-aim", [[ self:RunAttribute("bind") ]])
	local key = CreateFrame("Button", KEY, UIParent, "SecureHandlerClickTemplate")
	key:RegisterForClicks("AnyDown")
	key:SetFrameRef("holder", holder)
	key:SetAttribute("_onclick", [[
		local holder = self:GetFrameRef("holder")
		local look = not holder:GetAttribute("look")
		holder:SetAttribute("look", look)
		holder:RunAttribute("bind")
		self:CallMethod("Pressed", look)
	]])
	function key.Pressed(_, look)
		pad.look = look and true or false
		if InCombatLockdown() then
			-- (Refused: the key has turned the button's job on already, so the fight's end takes it back. B238.)
			if not ns.MouseLookSet(pad.look) then ns.MouseLookApply() end
		else
			Cinematic_ToggleMouseLook()
			ns.MouseLookApply() -- (its key switched off, or refused: the button's job as it should be)
		end
	end
	pad.driver, pad.key, pad.attack = holder, key, attack
end
-- The right button's job as it should be now (out of a fight). ready: a fight is starting, on through its let-gos.
local function PadLook(ready)
	if not pad.driver or InCombatLockdown() then return end
	local look = pad.at ~= nil and (state.ours or ready and state.wanted) and true or false
	if look and ns.FishHoldsRight and ns.FishHoldsRight() then look = false end -- (Fishing's right click: cast, reel in)
	if look == pad.look then return end
	pad.look = look
	pad.driver:SetAttribute("look", look)
	pad.driver:Execute([[ self:RunAttribute("bind") ]])
end
-- The key's own presses go to the secure button while it's armed.
local function PadKeys()
	if not pad.key or InCombatLockdown() then return end
	local one, two = nil, nil
	if pad.at and (not Cinematic_KeyOn or Cinematic_KeyOn("CINEMATIC_MOUSELOOK")) then
		one, two = GetBindingKey("CINEMATIC_MOUSELOOK")
	end
	if one == pad.one and two == pad.two then return end
	pad.one, pad.two = one, two
	ClearOverrideBindings(pad.key)
	if one then SetOverrideBindingClick(pad.key, false, one, KEY) end
	if two then SetOverrideBindingClick(pad.key, false, two, KEY) end
end
-- What's registered goes by the settings (Clicks on Gamepad, Aim help): with Mouse Look off too, so the key works in a
-- fight that finds it off.
local function PadWants()
	if Mode() ~= "pad" or ns.GamepadUIOn() or Blocked() then return nil end
	return ns.db.mouseLookAim ~= false and AT_AIM or AT
end
local function PadApply()
	local at = PadWants()
	if at ~= pad.at then
		pad.at = at
		if at then
			PadMake()
			RegisterStateDriver(pad.driver, "aim", at)
			if not pad.watch then
				pad.watch = CreateFrame("Frame")
				pad.watch:SetScript("OnEvent", function(_, event)
					if event == "PLAYER_REGEN_DISABLED" then PadLook(true) else PadKeys() end
				end)
			end
			pad.watch:RegisterEvent("PLAYER_REGEN_DISABLED")
			pad.watch:RegisterEvent("UPDATE_BINDINGS")
		else
			UnregisterStateDriver(pad.driver, "aim")
			pad.watch:UnregisterAllEvents()
		end
		PadKeys()
	end
	PadLook()
end
function ns.MouseLookRight() return pad.look, pad.at, pad.driver end

-- The cursor shows what aim help's right click would do, the pointer being on nothing itself: the sword, or the game's own
-- picture for whoever is picked (speech, a bag, loot, a quest; grey out of reach). The game puts its own back every frame,
-- so ours is set each frame while there's a pick (plain SetCursor holds while the mouse turns the camera, run qb2a8).
-- The pick itself is the state driver's answer, read ten times a second: no conditions worked out here.
-- On someone, their own picture is set the same way, the arrow if they have none: ResetCursor alone could leave our sword
-- up over a friendly NPC (the user, 2026-12-28; run q3800: the unit was there and our pick let go).
local CURSORS, SWORD, USE = "Interface\\Cursor\\", "Interface\\Cursor\\Attack", "Interface\\Cursor\\Interact"
local ARROW = "Interface\\Cursor\\Point"
local aim = { file = nil, probe = nil, files = {} } -- (files: [the game's atlas or file] = its cursor file, false: none)
-- (The game answers with an atlas named after the cursor, or the file's number: these are looked up by it.)
local PICTURES = { "Speak", "Buy", "Quest", "QuestTurnIn", "Trainer", "Taxi", "Innkeeper", "Repair", "RepairNPC", "Mail",
	"LootAll", "PickUp", "Skin", "Mine", "GatherHerbs", "StableMaster", "Inspect", "Point", "Interact" }
local function PictureOf(got)
	local name = type(got) == "string" and got:match("Crosshair_(.-)_%d+$")
	local file = name and CURSORS .. name
	local Id = GetFileIDFromPath
	if Id and type(got) == "number" then
		for _, each in ipairs(PICTURES) do
			for _, path in ipairs({ CURSORS .. each, CURSORS .. "Unable" .. each }) do
				if Id(path) == got then file = path end
			end
		end
	end
	if not (file and Id and Id(file)) then file = false end -- (a missing file would draw a black square)
	ns.Log("cursor", "aim help's cursor: the game says " .. tostring(got) .. ", shown " .. tostring(file))
	return file
end
-- The game's picture for a unit, or `other` where it has none we can draw.
local function UnitFile(unit, other)
	aim.probe = aim.probe or pad.key:CreateTexture()
	aim.probe:SetTexture(nil)
	-- (true: its lesser pictures too, as Visions/QuestGlow.lua asks.)
	local ok = SetUnitCursorTexture and pcall(SetUnitCursorTexture, aim.probe, unit, nil, true)
	local got = ok and (aim.probe:GetAtlas() or aim.probe:GetTexture()) or "nothing"
	if issecretvalue and issecretvalue(got) then return other end
	if aim.files[got] == nil then aim.files[got] = PictureOf(got) end
	return aim.files[got] or other
end
local function AimFile()
	if not (state.ours and pad.look and pad.at == AT_AIM) or ns.cursorHidden then return nil end
	if UnitExists("mouseover") then
		if UnitIsDead("mouseover") then return nil end -- (a body: the game's own, loot or skin)
		return UnitFile("mouseover", UnitCanAttack("player", "mouseover") and SWORD or ARROW)
	end
	if pad.driver:GetAttribute("state-aim") == "attack" then return SWORD end
	if not (UnitExists("softinteract") or UnitIsGameObject and UnitIsGameObject("softinteract")) then return nil end
	return UnitFile("softinteract", USE)
end
local function AimCursor(file)
	if file == nil and aim.file ~= nil and not ns.cursorHidden then
		SetCursor(ARROW) -- (what's left should ResetCursor not take: never our sword)
		ResetCursor()
	end
	aim.file = file
end
function ns.MouseLookAimCursor() return aim.file end

-- Ours or not: the rule word with it (cam_mouselook), the rows asked again.
local function SetOurs(on, why)
	state.why = why
	if state.ours == on then return end
	state.ours = on
	-- (The last change, for /cine debug freelook's log: no table made.)
	state.changedAt, state.changedWhy, state.changedLooking = GetTime(), why, IsMouselooking()
	ns.Log("state", "Mouse Look " .. (on and "on" or ("off: " .. tostring(why))))
	local facts = ns.sharedFacts
	if facts then facts.cam_mouselook = on end
	ns.factsGen = (ns.factsGen or 0) + 1
	if ns.WakeTick then ns.WakeTick("Mouse Look") end
	PadLook()
	if not on then AimCursor(nil) end
end

-- The game moves its centered cursor to the middle as the turning starts, and counts that as the mouse turning you: 58.8
-- degrees from the screen's edge (rule forever.mouselook.centered-start-turns, run qbb88). The turning speeds are held
-- at their least for the start, and yours come back SLOW seconds later.
local YAW, PITCH, WHO, SLOW = "cameraYawMoveSpeed", "cameraPitchMoveSpeed", "mouselook:start", 0.05
local function SpeedsBack()
	if not state.slowTill then return end
	state.slowTill = nil
	ns.ReleaseSpeed(WHO, YAW)
	ns.ReleaseSpeed(WHO, PITCH)
end

local CENTER, HEIGHT, SIZE = "CursorFreelookCentering", "CursorCenteredYPos", "cursorSizePreferred"
local cursor = { center = false, height = 0, big = false }
-- (Two sizes up from yours: -1, the game picks, counts as its smallest, 32. 4 is its biggest.)
local function BigSize()
	local yours = tonumber(ns.db.savedCVars[SIZE] or GetCVar(SIZE)) or 0
	return tostring(math.min(4, math.max(0, yours) + 2))
end

-- After Mouse Look the cursor could be off: over the world a click landed 14 right of the drawn tip and 16 below it, till
-- its size was written (rule forever.mouselook.centered-end-offset, run q92fe). What starts it isn't known: the game's own
-- centered turning alone doesn't (q5e47). So each end writes the next size for a moment, then yours: clean four ways,
-- q5e47. Not a secure setting, so in a fight too. Saved as ours for that moment, so a /reload in it puts yours back.
local fresh = { waiting = false, back = false }
local function FreshBack()
	fresh.back = false
	-- (Turned on again with Large in that moment: that size, yours still kept.)
	if cursor.big then pcall(SetCVar, SIZE, BigSize()) else pcall(ns.RestoreCVar, SIZE) end
end
local function FreshNow()
	fresh.waiting = false
	if state.ours or fresh.back then return end -- (turning again: its own end does it)
	if IsMouselooking() then -- (your right button still turns it: once that ends)
		fresh.waiting = true
		return C_Timer.After(0.1, FreshNow)
	end
	local size = tonumber(GetCVar(SIZE)) or -1
	ns.SaveCVar(SIZE)
	pcall(SetCVar, SIZE, tostring(size > 0 and size - 1 or size + 1))
	fresh.back = true
	C_Timer.After(0.1, FreshBack)
end
local function FreshCursor()
	if fresh.waiting then return end
	fresh.waiting = true
	C_Timer.After(0, FreshNow)
end

local function Stop(why)
	SpeedsBack()
	if state.ours and cursor.center then FreshCursor() end
	if state.ours and IsMouselooking() and not IsMouseButtonDown("RightButton") then MouselookStop() end
	SetOurs(false, why)
end

-- The left button and the cursor (rules forever.mouselook.centered-mouseover and
-- click-interacts). Clicks on Left: the left button does the game's "interact
-- with mouseover" (nothing there: what you face). Not the right click's
-- TURNORACTION: on this button it did nothing (run q435a). Interacting never
-- switched from a targeted enemy (qa058), so Shift + left click has its own
-- job: target what you point at (TARGETMOUSEOVER), which on Gamepad is the
-- left button's alone. Off: one that does nothing (a click on a button of ours
-- with no script): the game's own, added to a turning mouse, walks you (the
-- user, 2026-12-23). These bindings change only out of a fight (rule
-- forever.mouselook.override-binding-fight), so in one everything here stays
-- as it was till it ends. Set with the key, not with each let-go: a let-go in
-- a fight couldn't set them again. Not with the gamepad UI.
local BUTTON, SHIFTED = "BUTTON1", "SHIFT-BUTTON1"
local NOTHING = "CinematicMouseLookNothing"
CreateFrame("Button", NOTHING)
local STILL = "CLICK " .. NOTHING .. ":LeftButton"
local JOBS = { off = { STILL, STILL }, left = { "INTERACTMOUSEOVER", "TARGETMOUSEOVER" },
	pad = { "CLICK " .. TARGET .. ":LeftButton", "CLICK " .. TARGET .. ":LeftButton" } }
local held = nil -- the mode the left button's job is of now, or nil (the game's own)
local clickHeldSaid = false -- (the fight's note said)

-- The game's cursor settings we hold while it's on, yours put back: centered, how high (0: yours), bigger.
local function HoldCursor(cvar, value)
	if value == nil then return ns.RestoreCVar(cvar) end
	ns.SaveCVar(cvar)
	SetCVar(cvar, value)
end
-- How high the cursor stands (0-1): yours here, else the game's setting.
function ns.MouseLookHeight()
	local height = tonumber(ns.db.mouseLookHeight) or 0
	if height > 0 then return height end
	return tonumber(ns.db.savedCVars[HEIGHT] or GetCVar(HEIGHT)) or 0.6
end

-- Aim help's soft targeting. (3: with mouse and keyboard too. Force off: the
-- game would target each enemy you look at by itself. Its icons as your own
-- settings would have them: Camera.lua's fishing reel does the same. Your own
-- range, 10 yards in the game: at 20 it picked an NPC too far to talk to, run
-- qbc3c. WithLocked and MatchLocked: it goes on picking what you face while you have a target; at the game's own 1 and 1
-- it gave nothing, or your target again, and a click on another nameplate did nothing, run qb2a8.)
local AIM = ns.CVarSet("Mouse Look aim help", "Mouse Look, Clicks on Gamepad: a right click uses what's in front of you", {
	secure = true, values = { SoftTargetInteract = "3", SoftTargetInteractArc = "1", SoftTargetEnemy = "3",
		SoftTargetEnemyArc = "1", SoftTargetForce = "0", SoftTargetWithLocked = "2", SoftTargetMatchLocked = "0" } })

local function ClickApply()
	local on = state.wanted and not ns.GamepadUIOn()
	local mode = Mode()
	local want = on and mode or nil
	local center = on and mode ~= "off" or false
	local height = center and (tonumber(ns.db.mouseLookHeight) or 0) or 0
	local big = center and ns.db.mouseLookBig == true or false
	local help = on and mode == "pad" and ns.db.mouseLookAim ~= false or false
	if want == held and center == cursor.center and height == cursor.height and big == cursor.big
		and help == (AIM.active or false) and PadWants() == pad.at then
		driver:UnregisterEvent("PLAYER_REGEN_ENABLED")
		PadLook()
		return
	end
	if InCombatLockdown() then
		driver:RegisterEvent("PLAYER_REGEN_ENABLED")
		-- (Turned off in a fight: the left button keeps our job till it ends, said once. B129.)
		if held and not want and not clickHeldSaid then
			clickHeldSaid = true
			ns.Print(held == "left" and L["The left-click stays on until the fight ends."]
				or L["Your left button is back to normal when the fight ends."])
		end
		return
	end
	clickHeldSaid = false
	driver:UnregisterEvent("PLAYER_REGEN_ENABLED")
	if want ~= held then
		held = want
		local jobs = JOBS[want]
		SetMouselookOverrideBinding(BUTTON, jobs and jobs[1] or nil)
		SetMouselookOverrideBinding(SHIFTED, jobs and jobs[2] or nil)
	end
	if center ~= cursor.center then
		cursor.center = center
		HoldCursor(CENTER, center and "1" or nil)
		if center then
			driver:RegisterEvent("PLAYER_LOGOUT")
		else
			driver:UnregisterEvent("PLAYER_LOGOUT")
			if not state.wanted then driver:UnregisterEvent("GLOBAL_MOUSE_UP") end
		end
	end
	if height ~= cursor.height then
		cursor.height = height
		HoldCursor(HEIGHT, height > 0 and ("%.3f"):format(height) or nil)
		-- (The game counts the cursor there at once, but the one you see stayed where the turning had started: run
		-- q95bd. So the turning starts again, on the next frame.)
		if center and state.ours and IsMouselooking() and not IsMouseButtonDown("RightButton") then
			MouselookStop()
			state.again = true
		end
	end
	if big ~= cursor.big then
		cursor.big = big
		HoldCursor(SIZE, big and BigSize() or nil)
	end
	if help and not AIM.active and ns.OwnSoftIconShows then
		AIM.values.SoftTargetIconInteract = ns.OwnSoftIconShows(false) and "1" or "0"
		AIM.values.SoftTargetIconGameObject = ns.OwnSoftIconShows(true) and "1" or "0"
	end
	-- (The Shoulder Cam's turn to your target raises two of them too: its own let go first, so yours is what's saved.)
	if help and not AIM.active and ns.ShoulderSoftBack then ns.ShoulderSoftBack() end
	ns.ApplyCVarSet(AIM, help)
	PadApply()
end
-- Its settings changed (the tab), with Mouse Look on or off.
function ns.MouseLookApply()
	ClickApply()
	EffectKick()
end
-- (A profile switched, a page reset: what's armed goes by the new settings. Two words compared, else nothing.
-- Told once before the saved settings are there, as the addon loads: PLAYER_LOGIN arms it then, B244.)
ns.Listen("SETTINGS_CHANGED", function()
	if ns.db and PadWants() ~= pad.at then ClickApply() end
end)

local Tick
local function Run(on)
	ns.SetOnUpdate(driver, on and Tick or nil)
	-- (Still centered, as after a key off in a fight: your right-drags are watched till it's back, ClickApply.)
	if on then driver:RegisterEvent("GLOBAL_MOUSE_UP") elseif not cursor.center then driver:UnregisterEvent("GLOBAL_MOUSE_UP") end
end

function ns.MouseLookSet(on, quiet)
	if on then
		local why = Blocked()
		if why then
			if not quiet then ns.Print(L["Mouse Look can't start here: %s."]:format(L[why])) end
			return false
		end
		state.wanted, state.lookIn = true, 0
		ClickApply() -- (before the turning starts: the cursor's place is read then)
		Run(true)
		Tick(driver, 0)
		EffectKick()
		return true
	end
	state.wanted = false
	Run(false)
	Stop("the key")
	ClickApply()
	EffectKick()
	return true
end

function Tick(_, elapsed)
	state.lookIn = state.lookIn - elapsed
	if state.slowTill and GetTime() >= state.slowTill then SpeedsBack() end
	local why = state.why
	if state.lookIn <= 0 then
		state.lookIn = LOOK
		local blocked = Blocked()
		-- (The Shoulder Cam or the tab off, Cinematic stopped: off for good,
		-- the key's to press again.)
		if blocked then return ns.MouseLookSet(false) end
		ClickApply() -- (its settings, or the gamepad UI, changed while on)
		if state.again then
			state.again = nil
			return
		end
		-- (On a flight path it waits: held, our flight camera would take
		-- it for you holding the view and never play.)
		why = (ns.OnTaxi() and "on a flight path") or LetGo()
	end
	local looking = IsMouselooking()
	if why then
		if state.ours or state.why ~= why then Stop(why) end
		return
	end
	if looking then
		if not state.ours then SetOurs(true) end
		if state.lookIn == LOOK then AimCursor(AimFile()) end -- (this frame looked)
		if aim.file then SetCursor(aim.file) end
		return
	end
	-- Not turning, nothing in the way: a click still down is the game's; after it, again.
	if IsMouseButtonDown("RightButton") or IsMouseButtonDown("LeftButton") then return end
	if state.ours and ns.db.mouseLookComeBack == false and Mode() ~= "pad"
		and GetTime() - state.rightUpAt < RIGHT_UP_HOLD then
		return ns.MouseLookSet(false)
	end
	state.again = nil
	if state.ours then -- (the game ended it with nothing of ours in the way: counted for the test's log)
		state.restarts, state.restartAt = (state.restarts or 0) + 1, GetTime()
	end
	if cursor.center and not state.slowTill then
		state.slowTill = GetTime() + SLOW
		ns.SetHeldSpeed(WHO, YAW, 0.1)
		ns.SetHeldSpeed(WHO, PITCH, 0.1)
	end
	MouselookStart()
	SetOurs(IsMouselooking() and true or false, nil)
end

driver:SetScript("OnEvent", function(_, event, button)
	if event == "GLOBAL_MOUSE_UP" then
		if button == "RightButton" then
			state.rightUpAt = GetTime()
			-- (Let go for a window, your own right-drag is centered too, and leaves the cursor off the same.)
			if cursor.center and not state.ours then FreshCursor() end
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		ClickApply()
	else
		SpeedsBack()
		-- (Your cursor settings back: a /reload or logout with it on, or ones a crash left.)
		if event == "PLAYER_LOGOUT" then pcall(ns.ApplyCVarSet, AIM, false) end
		if event == "PLAYER_LOGOUT" or not cursor.center then
			for _, cvar in ipairs({ CENTER, HEIGHT, SIZE }) do
				pcall(ns.RestoreCVar, cvar) -- (a refused SetCVar in a fight must not raise out of a logout)
			end
		end
		if event == "PLAYER_LOGIN" and PadWants() then ns.MouseLookApply() end -- (the key's secure button: made before a fight)
	end
end)
driver:RegisterEvent("PLAYER_LOGIN")

-- The key (Bindings.xml): on or off.
function Cinematic_ToggleMouseLook() -- (the key binding's global)
	if Cinematic_KeyOn and not Cinematic_KeyOn("CINEMATIC_MOUSELOOK") then return end
	ns.MouseLookSet(not state.wanted)
end

-- (Its tab is ControlsPage.lua's.)
end) -- (ns.Module "cameras")
