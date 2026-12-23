-- Mouse Look (the Shoulder Cam page's Mouse Look tab; a player's wish, Discord
-- 2026-12-09, Tools/features/requests.md): a key (CINEMATIC_MOUSELOOK, not
-- bound to start with) hides the cursor and turns the camera with the mouse,
-- no button held, till it's pressed again. It's the game's own mouselook
-- (MouselookStart): it stays on by itself, in fights too (rule
-- forever.mouselook.start-stays-on, probe q3ca7). Only with the Shoulder Cam
-- on and its tab on (no Show in row: the key says where, user 2026-12-16).
-- (Now on the Controls page, with the Shoulder Cam on or off, 2026-12-22.)
--   Stay on after a right click (mouseLookComeBack, on): the game ends it as
--     a right click comes up; it starts again the next frame. Off: a right
--     click ends Mouse Look, as the game does.
--   Let go for windows, chat and ground spells (mouseLookLetGo, on): the
--     cursor back while a game window, a popup, the bags or our settings are
--     open, you type, a spell waits for its spot on the ground or the cursor
--     holds something; Mouse Look again as they go.
--   The buttons keep their own jobs: what they do while turning can't be
--     changed in a fight (rule forever.mouselook.override-binding-fight).
--   Left-click what you point at (mouseLookClick, off): the left button
--     interacts while it's on, and with Shift targets what you point at; set
--     and put back only out of a fight (ClickApply, below).
-- Our cameras take it as you holding the camera while it's on (Camera.lua's
-- MouselookIsYou): with GamePadEnable on, Forever's default, they didn't, and
-- a scene or the AFK camera turning the view would have turned you (q3ca7).
-- cam_mouselook: the rule word (the rule editor's Camera words), true while
-- it's on, so the Vignette or any row can go by it (Frames.lua's facts).
-- Cost: nothing while off (no frame runs, no event but the key). On: one
-- OnUpdate, IsMouselooking each frame; the let-go looks (a dozen IsShown)
-- every LOOK seconds; no tables, no strings made.
-- /cine debug freelook (Dev/CursorDriverTest.lua) tests it in game;
-- Tools/offline/mouselook.lua offline.
local _, ns = ...
local CreateFrame = ns.TimedFile("Camera/MouseLook.lua")

local DEFAULTS = ns.DEFAULTS
DEFAULTS.mouseLookComeBack = true  -- back after a right click ends it
DEFAULTS.mouseLookLetGo = true     -- the cursor back for windows, chat and ground spells
DEFAULTS.mouseLookClick = false    -- a left click uses what you point at

ns.Module("cameras", function() -- (the rest of this file: only with Cameras loaded, Modules.lua)
local L = ns.L

local TAB_KEY = "tabOn:Shoulder Cam/page:mouselook" -- (its tab's own switch, ShoulderCam.lua's tab list)
ns.MOUSE_LOOK_TAB_KEY = TAB_KEY
local LOOK = 0.1 -- seconds between the let-go looks
local RIGHT_UP_HOLD = 0.3 -- a turning that ends this soon after a right click came up: the click's doing

-- wanted: the key turned it on; ours: we hold the game's mouselook now;
-- why: what holds it off now (nil: nothing); rightUpAt: the last right click's end.
local state = { wanted = false, ours = false, why = nil, lookIn = 0, rightUpAt = -math.huge }
local driver = CreateFrame("Frame")
local PANELS = { "left", "center", "right", "doublewide", "fullscreen" }

function ns.MouseLookOn() return state.ours end
function ns.MouseLookWanted() return state.wanted end
function ns.MouseLookWhy() return state.why end
-- The last on/off: when, why (nil: on), whether the game still had it turning then.
function ns.MouseLookLastChange() return state.changedAt, state.changedWhy, state.changedLooking, state.restarts,
	state.restartAt end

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
-- Why the cursor's wanted for now (or nil): Let go for windows, chat and ground spells.
local function LetGo()
	if ns.db.mouseLookLetGo == false then return end
	if ns.IsChatActive and ns.IsChatActive() then return "typing" end
	if SpellIsTargeting() then return "a spell waits for its spot" end
	if GetCursorInfo() ~= nil then return "the cursor holds something" end
	if (StaticPopup_IsAnyDialogShown and StaticPopup_IsAnyDialogShown()) then return "a popup" end
	if ns.MenuWindowOpen() or ns.NPCWindowOpen() or AnyPanel() then return "a window" end
	if IsAnyBagOpen and IsAnyBagOpen() then return "the bags" end
	if ns.SettingsWindowOpen and ns.SettingsWindowOpen() then return "the settings" end
	local editor = _G.CinematicRuleEditor
	if editor and editor:IsShown() then return "the rule editor" end
end
ns.MouseLookLetGoWhy = LetGo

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
end

local function Stop(why)
	if state.ours and IsMouselooking() and not IsMouseButtonDown("RightButton") then MouselookStop() end
	SetOurs(false, why)
end

-- Left-click what you point at (mouseLookClick, off; rules
-- forever.mouselook.centered-mouseover and click-interacts): while the key has
-- Mouse Look on, the left button does the game's "interact with mouseover"
-- (nothing there: what you face), and the game's pointer sits above the
-- middle of the screen (its CursorFreelookCentering, yours put back). Not the
-- right click's TURNORACTION: on this button it did nothing (run q435a).
-- Interacting never switched from a targeted enemy (qa058), so Shift + left
-- click has its own job: target what you point at (TARGETMOUSEOVER). All
-- change only out of a fight, so in one they stay as they were till it ends.
-- Set with the key, not with each let-go: a let-go in a fight couldn't set
-- them again. Not with the gamepad UI.
local CENTER, BUTTON, TARGET = "CursorFreelookCentering", "BUTTON1", "SHIFT-BUTTON1"
local clickOn = false
local clickHeldSaid = false -- (the fight's note said)

local function ClickApply()
	local want = state.wanted and ns.db.mouseLookClick == true and not ns.GamepadUIOn()
	if want == clickOn then
		driver:UnregisterEvent("PLAYER_REGEN_ENABLED")
		return
	end
	if InCombatLockdown() then
		driver:RegisterEvent("PLAYER_REGEN_ENABLED")
		-- (Turned off in a fight: the left button keeps its click till it ends, said once. B129.)
		if clickOn and not want and not clickHeldSaid then
			clickHeldSaid = true
			ns.Print(L["The left-click stays on until the fight ends."])
		end
		return
	end
	clickHeldSaid = false
	clickOn = want
	driver:UnregisterEvent("PLAYER_REGEN_ENABLED")
	SetMouselookOverrideBinding(BUTTON, want and "INTERACTMOUSEOVER" or nil)
	SetMouselookOverrideBinding(TARGET, want and "TARGETMOUSEOVER" or nil)
	if want then
		ns.SaveCVar(CENTER)
		SetCVar(CENTER, "1")
		driver:RegisterEvent("PLAYER_LOGOUT")
	else
		ns.RestoreCVar(CENTER)
		driver:UnregisterEvent("PLAYER_LOGOUT")
	end
end

local Tick
local function Run(on)
	ns.SetOnUpdate(driver, on and Tick or nil)
	if on then driver:RegisterEvent("GLOBAL_MOUSE_UP") else driver:UnregisterEvent("GLOBAL_MOUSE_UP") end
end

function ns.MouseLookSet(on, quiet)
	if on then
		local why = Blocked()
		if why then
			if not quiet then ns.Print(L["Mouse Look can't start here: %s."]:format(L[why])) end
			return false
		end
		state.wanted, state.lookIn = true, 0
		ClickApply() -- (before the turning starts: the pointer's place is read then)
		Run(true)
		Tick(driver, 0)
		return true
	end
	state.wanted = false
	Run(false)
	Stop("the key")
	ClickApply()
	return true
end

function Tick(_, elapsed)
	state.lookIn = state.lookIn - elapsed
	local why = state.why
	if state.lookIn <= 0 then
		state.lookIn = LOOK
		local blocked = Blocked()
		-- (The Shoulder Cam or the tab off, Cinematic stopped: off for good,
		-- the key's to press again.)
		if blocked then return ns.MouseLookSet(false) end
		ClickApply() -- (its box, or the gamepad UI, changed while on)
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
		return
	end
	-- Not turning, nothing in the way: a click still down is the game's; after it, again.
	if IsMouseButtonDown("RightButton") or IsMouseButtonDown("LeftButton") then return end
	if state.ours and ns.db.mouseLookComeBack == false and GetTime() - state.rightUpAt < RIGHT_UP_HOLD then
		return ns.MouseLookSet(false)
	end
	if state.ours then -- (the game ended it with nothing of ours in the way: counted for the test's log)
		state.restarts, state.restartAt = (state.restarts or 0) + 1, GetTime()
	end
	MouselookStart()
	SetOurs(IsMouselooking() and true or false, nil)
end

driver:SetScript("OnEvent", function(_, event, button)
	if event == "GLOBAL_MOUSE_UP" then
		if button == "RightButton" then state.rightUpAt = GetTime() end
	elseif event == "PLAYER_REGEN_ENABLED" then
		ClickApply()
	elseif event == "PLAYER_LOGOUT" or (event == "PLAYER_LOGIN" and not clickOn) then
		-- (Your pointer setting back: a /reload or logout with it on, or one a crash left.)
		pcall(ns.RestoreCVar, CENTER) -- (a refused SetCVar in a fight must not raise out of a logout)
	end
end)
driver:RegisterEvent("PLAYER_LOGIN")

-- The key (Bindings.xml): on or off.
function Cinematic_ToggleMouseLook() -- (the key binding's global)
	ns.MouseLookSet(not state.wanted)
end

-- The Mouse Look tab (ShoulderCam.lua's page builds it in its tab's host).
function ns.BuildShoulderMouseLookTab(host, kit)
	local top = CreateFrame("Frame", nil, host)
	top:SetSize(1, 1)
	top:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 1)
	local stack = kit.Stack(top, "check", true)
	-- (No paragraph under the header: its words are the header's tip, as Wheel Zoom's, the user 2026-12-17.)
	local header = stack:Header(host, L["Mouse Look"])
	local tip = CreateFrame("Frame", nil, host)
	tip:SetAllPoints(header)
	tip:EnableMouse(true)
	kit.Tooltip(tip, L["Hides the cursor and turns the camera with the mouse, with no button held. Press the key again " ..
		"to get the cursor back."])
	-- Its key, the same binding as the Keybinds page's row (set in either, both show it).
	local keyLabel = stack:Add(kit.Label(host, "GameFontHighlight", L["Mouse Look on and off"]), "label")
	keyLabel:SetSize(200, 24)
	local first = kit.CreateKeybindButton(host, "CINEMATIC_MOUSELOOK", 1)
	first:SetPoint("LEFT", keyLabel, "RIGHT", 4, 0)
	local second = kit.CreateKeybindButton(host, "CINEMATIC_MOUSELOOK", 2)
	second:SetPoint("LEFT", first, "RIGHT", 8, 0)

	stack:Header(host, L["While it's on"])
	-- (Named for what you see, user 2026-12-16: the old "Come back" told of the game's
	-- turning ending and ours starting it again a frame later, which no one sees.)
	stack:Add(kit.Check(host, "mouseLookComeBack", L["Stay on after a right click"],
		L["Mouse Look stays on when you right-click. Off: a right click turns it off and brings the cursor back."]),
		"check")
	stack:Add(kit.Check(host, "mouseLookLetGo", L["Let go for windows, chat and ground spells"],
		L["The cursor comes back while a window, a popup or your bags are open, you type, or a spell waits for " ..
		"its spot on the ground, and goes again after."]), "check")
	stack:Add(kit.Check(host, "mouseLookClick", L["Left-click what you point at"],
		L["While Mouse Look is on, a left click talks, loots, uses or attacks what the pointer is on. With nothing " ..
		"there, it uses what you face. Shift and a left click targets it."]), "check")
	ns.mouseLookTab = { first = first, second = second, keyLabel = keyLabel, header = header, tip = tip } -- (the test's r:Overlaps)
end
end) -- (ns.Module "cameras")
