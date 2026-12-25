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
--     and put back only out of a fight (ClickApply, below). Off, the left
--     button does nothing while it's on: the game's own job walks you.
--   Mark what you point at (mouseLookMark, off): a small mark by the pointer
--     on a unit that isn't your target, a body or an object (the mark, below).
-- Our cameras take it as you holding the camera while it's on (Camera.lua's
-- MouselookIsYou): with GamePadEnable on, Forever's default, they didn't, and
-- a scene or the AFK camera turning the view would have turned you (q3ca7).
-- cam_mouselook: the rule word (the rule editor's Camera words), true while
-- it's on, so the Vignette or any row can go by it (Frames.lua's facts).
-- Cost: nothing while off (no frame runs, no event but the key). On: one
-- OnUpdate, IsMouselooking each frame; the let-go looks (a dozen IsShown)
-- every LOOK seconds; no tables, no strings made. With the mark: three
-- events, and a look at what's pointed at when one comes and every LOOK
-- seconds while the mark shows (over an object the game makes a table).
-- /cine debug freelook (Dev/CursorDriverTest.lua) tests it in game;
-- Tools/offline/mouselook.lua offline.
local addonName, ns = ...
local CreateFrame = ns.TimedFile("Camera/MouseLook.lua")

local DEFAULTS = ns.DEFAULTS
DEFAULTS.mouseLookComeBack = true  -- back after a right click ends it
DEFAULTS.mouseLookLetGo = true     -- the cursor back for windows, chat and ground spells
DEFAULTS.mouseLookClick = false    -- a left click uses what you point at
DEFAULTS.mouseLookMark = false     -- a mark by the pointer on what isn't your target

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

-- The mark (Mark what you point at): what's under the centered pointer and
-- isn't your target, shown by the pointer. A unit by the mouseover unit, an
-- object by the game's own world tooltip data (C_TooltipInfo.GetWorldCursor:
-- the tooltip's frame stays up a second or two after you look away). Looked
-- at when the game says it changed, and while the mark shows; it stays
-- MARK_HOLD after the last sighting (the mouseover unit blinks on a moving
-- mob). A secret answer: no mark.
local MARK_HOLD = 0.25
local MARK_EVENTS = { "UPDATE_MOUSEOVER_UNIT", "WORLD_CURSOR_TOOLTIP_UPDATE", "PLAYER_TARGET_CHANGED" }
local MARKS = { -- { art, r, g, b }
	enemy = { "PointRing", 1, 0.29, 0.24 }, neutral = { "PointRing", 1, 0.85, 0.2 },
	friend = { "PointRing", 0.31, 0.88, 0.35 }, body = { "PointThing", 0.95, 0.95, 0.95 },
	object = { "PointThing", 0.95, 0.95, 0.95 }, quest = { "PointThing", 1, 0.82, 0 },
}
local TEXTURES = "Interface\\AddOns\\" .. addonName .. "\\Textures\\"
local mark = { shown = nil, seenAt = 0, dirty = false, listening = false, frame = nil }

local function Plain(value) return not (issecretvalue and issecretvalue(value)) end

local function Pointed()
	if UnitExists("mouseover") then
		local same = UnitIsUnit("mouseover", "target")
		if not Plain(same) or same then return nil end
		local dead = UnitIsDead("mouseover")
		if Plain(dead) and dead then return "body" end
		local attack = UnitCanAttack("player", "mouseover")
		if not Plain(attack) then return nil end
		if not attack then return "friend" end
		local reaction = UnitReaction("mouseover", "player")
		return Plain(reaction) and reaction == 4 and "neutral" or "enemy"
	end
	local get = C_TooltipInfo and C_TooltipInfo.GetWorldCursor
	local data = get and get()
	local kinds = Enum and Enum.TooltipDataType
	if not (data and kinds and Plain(data.type)) then return nil end
	if data.type ~= kinds.Object and data.type ~= kinds.Corpse then return nil end
	local lines = Enum.TooltipDataLineType
	for _, line in ipairs(lines and data.lines or {}) do
		local kind = line.type
		if Plain(kind) and (kind == lines.QuestObjective or kind == lines.QuestTitle) then return "quest" end
	end
	return "object"
end
ns.MouseLookPointed = Pointed

local function MarkHide()
	mark.shown = nil
	if mark.frame then mark.frame:Hide() end
end

local function MarkShow(kind)
	local frame = mark.frame
	if not frame then
		frame = CreateFrame("Frame", nil, UIParent)
		frame:SetSize(24, 24)
		frame:SetFrameStrata("TOOLTIP")
		frame.art = frame:CreateTexture(nil, "OVERLAY")
		frame.art:SetAllPoints()
		mark.frame = frame
		ns.mouseLookMarkFrame = frame -- (the test's shot and check)
	end
	if not frame:IsShown() or not mark.shown then
		-- (Beside the game's pointer: the screen's middle, CursorCenteredYPos up.)
		local up = tonumber(GetCVar("CursorCenteredYPos")) or 0.6
		frame:ClearAllPoints()
		frame:SetPoint("CENTER", UIParent, "BOTTOM", 28, UIParent:GetHeight() * up - 8)
	end
	if mark.shown ~= kind then
		local look = MARKS[kind]
		frame.art:SetTexture(TEXTURES .. look[1])
		frame.art:SetVertexColor(look[2], look[3], look[4])
		mark.shown = kind
	end
	frame:Show()
end

-- Listening only while the key has Mouse Look on and the mark is ticked.
local function MarkListen(on)
	if on == mark.listening then return end
	mark.listening = on
	for _, event in ipairs(MARK_EVENTS) do
		pcall(on and driver.RegisterEvent or driver.UnregisterEvent, driver, event) -- (an event a client lacks errors)
	end
	mark.dirty = on
	if not on then MarkHide() end
end

local function MarkLook()
	mark.dirty = false
	local kind = Pointed()
	if kind then
		mark.seenAt = GetTime()
		MarkShow(kind)
	elseif mark.shown and GetTime() - mark.seenAt >= MARK_HOLD then
		MarkHide()
	elseif mark.shown then
		mark.dirty = true -- (held a moment: looked again)
	end
end
function ns.MouseLookMarked() return mark.shown end

-- Ours or not: the rule word with it (cam_mouselook), the rows asked again.
local function SetOurs(on, why)
	state.why = why
	if state.ours == on then return end
	state.ours = on
	if on then mark.dirty = mark.listening else MarkHide() end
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
-- With the box off the left button still gets a job, one that does nothing (a
-- click on a button of ours with no script): the game's own, added to a
-- turning mouse, walks you (the user, 2026-12-23).
local CENTER, BUTTON, TARGET = "CursorFreelookCentering", "BUTTON1", "SHIFT-BUTTON1"
local NOTHING = "CinematicMouseLookNothing"
CreateFrame("Button", NOTHING)
local STILL = "CLICK " .. NOTHING .. ":LeftButton"
local held = nil -- what the left button does now: "use", "still", or nil (the game's own)
local centered = false
local clickHeldSaid = false -- (the fight's note said)

local function ClickApply()
	local on = state.wanted and not ns.GamepadUIOn()
	local use = ns.db.mouseLookClick == true
	local want = on and (use and "use" or "still") or nil
	local center = on and (use or ns.db.mouseLookMark == true) or false
	MarkListen(on and ns.db.mouseLookMark == true or false)
	if want == held and center == centered then
		driver:UnregisterEvent("PLAYER_REGEN_ENABLED")
		return
	end
	if InCombatLockdown() then
		driver:RegisterEvent("PLAYER_REGEN_ENABLED")
		-- (Turned off in a fight: the left button keeps our job till it ends, said once. B129.)
		if held and not want and not clickHeldSaid then
			clickHeldSaid = true
			ns.Print(held == "use" and L["The left-click stays on until the fight ends."]
				or L["Your left button is back to normal when the fight ends."])
		end
		return
	end
	clickHeldSaid = false
	driver:UnregisterEvent("PLAYER_REGEN_ENABLED")
	if want ~= held then
		held = want
		SetMouselookOverrideBinding(BUTTON, want and (want == "use" and "INTERACTMOUSEOVER" or STILL) or nil)
		SetMouselookOverrideBinding(TARGET, want and (want == "use" and "TARGETMOUSEOVER" or STILL) or nil)
	end
	if center ~= centered then
		centered = center
		if center then
			ns.SaveCVar(CENTER)
			SetCVar(CENTER, "1")
			driver:RegisterEvent("PLAYER_LOGOUT")
		else
			ns.RestoreCVar(CENTER)
			driver:UnregisterEvent("PLAYER_LOGOUT")
		end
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
	local looked = state.lookIn <= 0
	-- (Under the mark's events, or while it shows.)
	if mark.listening and state.ours and (mark.dirty or (looked and mark.shown)) then MarkLook() end
	if looked then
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
	if event == "UPDATE_MOUSEOVER_UNIT" or event == "WORLD_CURSOR_TOOLTIP_UPDATE" or event == "PLAYER_TARGET_CHANGED" then
		mark.dirty = true -- (looked at on the next frame: one look for a burst)
	elseif event == "GLOBAL_MOUSE_UP" then
		if button == "RightButton" then state.rightUpAt = GetTime() end
	elseif event == "PLAYER_REGEN_ENABLED" then
		ClickApply()
	elseif event == "PLAYER_LOGOUT" or (event == "PLAYER_LOGIN" and not centered) then
		-- (Your pointer setting back: a /reload or logout with it on, or one a crash left.)
		pcall(ns.RestoreCVar, CENTER) -- (a refused SetCVar in a fight must not raise out of a logout)
	end
end)
driver:RegisterEvent("PLAYER_LOGIN")

-- The key (Bindings.xml): on or off.
function Cinematic_ToggleMouseLook() -- (the key binding's global)
	ns.MouseLookSet(not state.wanted)
end

-- The Mouse Look tab (ShoulderCam.lua's page builds it in its tab's host): a
-- picture of the pointer and its mark, then three rounded groups of rows with
-- the menus' on/off switch (the user, 2026-12-23, mock Tools/mouse-page-mock.html:
-- "think apple"). Made once, with the page; nothing runs while it's shut.
local TAB_W, ROW_H, STAGE_H = 560, 34, 140
function ns.BuildShoulderMouseLookTab(host, kit)
	-- (Load Style off: neither its colors nor its rounded box is there. The same colors, a flat box, as Follow Turns' tab.)
	local C = ns.LOOK_C or { GROUND = { 0.07, 0.07, 0.08 }, RAISED = { 0.11, 0.11, 0.12 },
		EDGE = { 0.24, 0.24, 0.26, 0.8 }, DIM = { 0.5, 0.5, 0.52 } }
	local function RoundBox(frame, fill, edge, corner)
		if ns.RoundBox then return ns.RoundBox(frame, fill, edge, corner) end
		local flat = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
		flat:SetAllPoints()
		flat:SetColorTexture(fill[1], fill[2], fill[3], 1)
	end
	local top = CreateFrame("Frame", nil, host)
	top:SetSize(1, 1)
	top:SetPoint("TOPLEFT", host, "TOPLEFT", 0, -10)

	local stage = CreateFrame("Frame", nil, host)
	stage:SetSize(TAB_W, STAGE_H)
	stage:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, 0)
	RoundBox(stage, C.GROUND, C.EDGE, 8)
	-- (The pointer is the game's own picture of it; the mark, the real one.)
	local pointer = stage:CreateTexture(nil, "ARTWORK")
	pointer:SetSize(28, 28)
	pointer:SetPoint("TOPLEFT", stage, "TOP", -14, -28)
	pointer:SetTexture("Interface\\Cursor\\Point")
	local art = stage:CreateTexture(nil, "OVERLAY")
	art:SetSize(24, 24)
	art:SetPoint("CENTER", stage, "TOP", 28, -50)
	local name = stage:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	name:SetPoint("TOP", stage, "TOP", 0, -76)
	name.searchSkip = true

	local KINDS = { -- what the picture can point at: its mark, its name, the name's color
		enemy = { "enemy", L["Enemy"], 1, 0.38, 0.33 }, friend = { "friend", L["Friendly"], 0.43, 0.92, 0.47 },
		object = { "object", L["Object"], 1, 0.82, 0 }, target = { nil, L["Your target"], 1, 0.38, 0.33 },
	}
	local picked = "enemy"
	local function Paint()
		local kind = KINDS[picked]
		local look = kind[1] and ns.db.mouseLookMark == true and MARKS[kind[1]]
		art:SetShown(look and true or false)
		if look then
			art:SetTexture(TEXTURES .. look[1])
			art:SetVertexColor(look[2], look[3], look[4])
		end
		name:SetText(kind[2])
		name:SetTextColor(kind[3], kind[4], kind[5])
	end
	local choices = {}
	for _, key in ipairs({ "enemy", "friend", "object", "target" }) do
		choices[#choices + 1] = { value = key, text = KINDS[key][2] }
	end
	local pick = ns.Segments(host, { noSettingId = true, get = function() return picked end,
		set = function(value) picked = value Paint() end }, choices, 120)
	pick:SetPoint("BOTTOM", stage, "BOTTOM", 0, 8)
	pick:SetFrameLevel(stage:GetFrameLevel() + 2)

	-- A group: its small heading, then a rounded box of rows.
	local function Group(title, under, rows)
		local head = kit.Header(host, title, under)
		head:ClearAllPoints()
		head:SetPoint("TOPLEFT", under, "BOTTOMLEFT", 12, -14)
		head:SetTextColor(C.DIM[1] + 0.12, C.DIM[2] + 0.12, C.DIM[3] + 0.12)
		local box = CreateFrame("Frame", nil, host)
		box:SetSize(TAB_W, rows * ROW_H)
		box:SetPoint("TOPLEFT", head, "BOTTOMLEFT", -12, -5)
		RoundBox(box, C.RAISED, C.EDGE, 8)
		for i = 2, rows do
			local line = box:CreateTexture(nil, "ARTWORK")
			line:SetColorTexture(C.EDGE[1], C.EDGE[2], C.EDGE[3], 0.6)
			line:SetPoint("TOPLEFT", box, "TOPLEFT", 1, -(i - 1) * ROW_H)
			line:SetSize(TAB_W - 2, 1)
		end
		return box, head
	end
	-- A row: its name at the left, its switch at the right. The page's own
	-- checkbox underneath (search, /cine find, profiles and Reset page go by
	-- it), its box unseen, the switch drawn over it; a click anywhere on the
	-- row is its click.
	local function Row(box, i, key, label, tip)
		local middle = -(i - 1) * ROW_H - ROW_H / 2
		local check = kit.Check(host, key, label, tip)
		check:SetSize(32, 16)
		check:ClearAllPoints()
		check:SetPoint("RIGHT", box, "TOPRIGHT", -12, middle)
		check:SetFrameLevel(box:GetFrameLevel() + 3)
		check:SetHitRectInsets(-(TAB_W - 24 - 32), 0, -9, -9)
		for _, region in ipairs({ check:GetRegions() }) do
			if region:IsObjectType("Texture") then region:SetAlpha(0) end
		end
		local text = check.labelText
		text:ClearAllPoints()
		text:SetPoint("LEFT", box, "TOPLEFT", 12, middle)
		check.searchEdges = { top = check, bottom = check, left = text, right = check }
		local face = CreateFrame("Frame", nil, check)
		face:SetPoint("CENTER")
		face:SetFrameLevel(check:GetFrameLevel() + 2)
		ns.MakeSwitchLook(face)
		local function Face() ns.PaintSwitchLook(face, check:GetChecked() and true or false) Paint() end
		hooksecurefunc(check, "SetChecked", Face)
		check:HookScript("PostClick", Face)
		check.face = face
		Face()
		return check
	end

	local keyBox, keyHead = Group(L["Mouse Look"], stage, 1)
	local tip = CreateFrame("Frame", nil, host)
	tip:SetAllPoints(keyHead)
	tip:EnableMouse(true)
	kit.Tooltip(tip, L["Hides the cursor and turns the camera with the mouse, with no button held. Press the key again " ..
		"to get the cursor back."])
	-- Its key, the same binding as the Keybinds page's row (set in either, both show it).
	local keyLabel = kit.Label(keyBox, "GameFontHighlight", L["On and off"])
	keyLabel:SetPoint("LEFT", keyBox, "LEFT", 12, 0)
	local second = kit.CreateKeybindButton(host, "CINEMATIC_MOUSELOOK", 2)
	second:SetPoint("RIGHT", keyBox, "RIGHT", -10, 0)
	local first = kit.CreateKeybindButton(host, "CINEMATIC_MOUSELOOK", 1)
	first:SetPoint("RIGHT", second, "LEFT", -8, 0)
	first:SetFrameLevel(keyBox:GetFrameLevel() + 3)
	second:SetFrameLevel(keyBox:GetFrameLevel() + 3)

	local pointBox = Group(L["Pointer"], keyBox, 2)
	Row(pointBox, 1, "mouseLookClick", L["Left-click what you point at"],
		L["A left click talks, loots, uses or attacks what the pointer is on, and with Shift targets it. " ..
		"Off: the left button does nothing while Mouse Look is on."])
	Row(pointBox, 2, "mouseLookMark", L["Mark what you point at"],
		L["A small mark by the pointer on what isn't your target: red, yellow or green for a unit, white for a " ..
		"body or an object, gold for a quest object."])

	local cursorBox = Group(L["Cursor"], pointBox, 2)
	-- (Named for what you see, user 2026-12-16: the old "Come back" told of the game's
	-- turning ending and ours starting it again a frame later, which no one sees.)
	Row(cursorBox, 1, "mouseLookComeBack", L["Stay on after a right click"],
		L["Mouse Look stays on when you right-click. Off: a right click turns it off and brings the cursor back."])
	Row(cursorBox, 2, "mouseLookLetGo", L["Let go for windows, chat and ground spells"],
		L["The cursor comes back while a window, a popup or your bags are open, you type, or a spell waits for " ..
		"its spot on the ground, and goes again after."])
	Paint()
	pick.Refresh()
	ns.mouseLookTab = { first = first, second = second, keyLabel = keyLabel, header = keyHead, tip = tip,
		stage = stage, pick = pick, art = art } -- (the test's r:Overlaps)
end
end) -- (ns.Module "cameras")
