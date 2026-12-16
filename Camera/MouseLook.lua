-- Mouse Look (the Shoulder Cam page's Mouse Look tab; a player's wish, Discord
-- 2026-12-09, Tools/features/requests.md): a key (CINEMATIC_MOUSELOOK, not
-- bound to start with) hides the cursor and turns the camera with the mouse,
-- no button held, till it's pressed again. It's the game's own mouselook
-- (MouselookStart): it stays on by itself, in fights too (rule
-- forever.mouselook.start-stays-on, probe q3ca7). Only with the Shoulder Cam
-- on and its tab on, where its Show in row says (Always to start with).
--   Come back after a right click (mouseLookComeBack, on): the game ends it as
--     a right click comes up; it starts again the next frame. Off: a right
--     click ends Mouse Look, as the game does.
--   Let go for windows, chat and ground spells (mouseLookLetGo, on): the
--     cursor back while a game window, a popup, the bags or our settings are
--     open, you type, a spell waits for its spot on the ground or the cursor
--     holds something; Mouse Look again as they go.
--   The buttons keep their own jobs: what they do while turning can't be
--     changed in a fight (rule forever.mouselook.override-binding-fight).
-- Our cameras take it as you holding the camera while it's on (Camera.lua's
-- MouselookIsYou): with GamePadEnable on, Forever's default, they didn't, and
-- a scene or the AFK camera turning the view would have turned you (q3ca7).
-- cam_mouselook: the rule word (the rule editor's Camera words), true while
-- it's on, so the Vignette or any row can go by it (Frames.lua's facts).
-- Cost: nothing while off (no frame runs, no event but the key). On: one
-- OnUpdate, IsMouselooking each frame; the place and let-go looks (a row's
-- answer, a dozen IsShown) every LOOK seconds; no tables, no strings made.
-- /cine debug freelook (Dev/CursorDriverTest.lua) tests it in game;
-- Tools/offline/mouselook.lua offline.
local _, ns = ...
local CreateFrame = ns.TimedFile("Camera/MouseLook.lua")

local DEFAULTS = ns.DEFAULTS
DEFAULTS.mouseLookAlways = true    -- its Show in row's Always: wherever the Shoulder Cam is
DEFAULTS.mouseLookComeBack = true  -- back after a right click ends it
DEFAULTS.mouseLookLetGo = true     -- the cursor back for windows, chat and ground spells

ns.Module("cameras", function() -- (the rest of this file: only with Cameras loaded, Modules.lua)
local L = ns.L

local ROW_KEY = "shoulder:mouselook"
ns.CINE_SHOW_SETTING[ROW_KEY] = "mouseLookAlways"
local TAB_KEY = "tabOn:Shoulder Cam/page:mouselook" -- (its tab's own switch, ShoulderCam.lua's tab list)
ns.MOUSE_LOOK_ROW, ns.MOUSE_LOOK_TAB_KEY = ROW_KEY, TAB_KEY
local LOOK = 0.1 -- seconds between the place and let-go looks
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

-- Why it can't be on at all here (or nil). The key, the tab, the Shoulder Cam, its row.
local function Blocked()
	local db = ns.db
	if not db or not ns.ModuleLoaded("cameras") or ns.IsSuspended() then return "Cinematic stopped" end
	if not ns.ShoulderCamOn() then return "the Shoulder Cam is off" end
	if db[TAB_KEY] == false then return "its tab is off" end
	local ok, here = pcall(ns.RowOnNow, ROW_KEY, db.mouseLookAlways ~= false, true)
	if ok and not here then return "its Show in row is off here" end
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
		Run(true)
		Tick(driver, 0)
		return true
	end
	state.wanted = false
	Run(false)
	Stop("the key")
	return true
end

function Tick(_, elapsed)
	state.lookIn = state.lookIn - elapsed
	local why = state.why
	if state.lookIn <= 0 then
		state.lookIn = LOOK
		local blocked = Blocked()
		-- (The Shoulder Cam or the tab off, Cinematic stopped: off for good,
		-- the key's to press again. A place its row leaves out only waits.)
		if blocked and blocked ~= "its Show in row is off here" then
			return ns.MouseLookSet(false)
		end
		-- (On a flight path it waits too: held, our flight camera would take
		-- it for you holding the view and never play.)
		why = blocked or (ns.OnTaxi() and "on a flight path") or LetGo()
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
	if event == "GLOBAL_MOUSE_UP" and button == "RightButton" then state.rightUpAt = GetTime() end
end)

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
	stack:Header(host, L["Mouse Look"])
	stack:Note(host, L["Hides the cursor and turns the camera with the mouse, with no button held. Press the key again " ..
		"to get the cursor back."], 440)
	-- Its key, the same binding as the Keybinds page's row (set in either, both show it).
	local keyLabel = stack:Add(kit.Label(host, "GameFontHighlight", L["Mouse Look on and off"]), "label")
	keyLabel:SetSize(200, 24)
	local first = kit.CreateKeybindButton(host, "CINEMATIC_MOUSELOOK", 1)
	first:SetPoint("LEFT", keyLabel, "RIGHT", 4, 0)
	local second = kit.CreateKeybindButton(host, "CINEMATIC_MOUSELOOK", 2)
	second:SetPoint("LEFT", first, "RIGHT", 8, 0)

	local rowHeader = stack:Header(host, L["Where it stays on"])
	local row = ns.ShowTable(host, rowHeader, {
		opts = { anyFight = true }, underHeader = true, layout = ns.GRID_PLACE_COMBAT_EDIT_LAYOUT, labelWidth = 200,
		{ key = ROW_KEY, label = L["Mouse Look"], alwaysKey = "mouseLookAlways",
			alwaysOn = function() return ns.GetDB().mouseLookAlways end,
			setAlways = function(value) ns.GetDB().mouseLookAlways = value end,
			alwaysTip = L["Wherever the Shoulder Cam is, so the other columns don't matter."],
			tip = L["Where Mouse Look stays on. Outside these places the key does nothing, and Mouse Look lets go " ..
				"until you're back in one."] },
	}, "Shoulder Cam")
	stack:Continue(row, "label")

	stack:Header(host, L["While it's on"])
	stack:Add(kit.Check(host, "mouseLookComeBack", L["Come back after a right click"],
		L["A right click ends the game's mouse turning. This starts it again as you let go."]), "check")
	stack:Add(kit.Check(host, "mouseLookLetGo", L["Let go for windows, chat and ground spells"],
		L["The cursor comes back while a window, a popup or your bags are open, you type, or a spell waits for " ..
		"its spot on the ground, and goes again after."]), "check")
	ns.mouseLookTab = { first = first, second = second, row = row, keyLabel = keyLabel } -- (the test's r:Overlaps)
end
end) -- (ns.Module "cameras")
