-- Cinematic: Quick Cams (dev copy only, CinematicDev.toc). One-off camera
-- moves on a key each, or all on one wheel: Spin, Look back, Zoom out, Fly-by,
-- Hero shot, Reveal and Side view. Each is a small camera script played by
-- CameraScripts.lua (ns.PlayCameraScript), so nothing runs until a key is
-- pressed. Keys are CLICK bindings on this file's buttons, so the player
-- copy's Key Bindings list has none of them. For a controller (and anyone
-- else) each move and the wheel can also be a macro to put on an action bar,
-- and a row of icons can sit on screen, unseen until the mouse is over it.
-- Menu mocks: Tools/quick-cameras-ourmenu-mock.html,
-- Tools/quick-cams-bar-icons-mock.html.
local _, ns = ...

local DEFAULTS = {
	quickCams = true, quickWheelOn = true, quickMovesOn = true,
	quickSpinSecs = 3, quickSpinWay = "left",
	quickBackSecs = 0.5, quickBackKey = "both",
	quickOutSecs = 1.5, quickOutYards = 39,
	quickHeroYards = 6, quickHeroSecs = 20,
	quickRevealSecs = 6, quickRevealYards = 39,
	quickSideWay = "right", quickSideSecs = 1, quickSideKey = "both",
	quickRowOn = false, quickRowSize = 1, quickRowWay = "across", quickRowDrag = false,
}
local MOVES = {
	{ id = "spin", name = "Spin", tip = "One full turn around you.", button = "Spin",
		icon = "Interface\\Icons\\Ability_Whirlwind" },
	{ id = "back", name = "Look back", tip = "Turns to see behind you.", button = "Back", keys = "quickBackKey",
		icon = "Interface\\Icons\\Ability_Rogue_Feint" },
	{ id = "out", name = "Zoom out", tip = "Pulls far back. Press again to return.", button = "Out",
		icon = "Interface\\Icons\\INV_Misc_Spyglass_03" },
	{ id = "flyby", name = "Fly-by", tip = "Slowly looks back, then comes around again.", button = "Flyby",
		icon = "Interface\\Icons\\Ability_Druid_TravelForm" },
	{ id = "hero", name = "Hero shot", tip = "Comes in low and close, then circles you.", button = "Hero",
		icon = "Interface\\Icons\\Ability_Warrior_BattleShout" },
	{ id = "reveal", name = "Reveal", tip = "Starts close, then pulls out to the horizon.", button = "Reveal",
		icon = "Interface\\Icons\\INV_Misc_Map_01" },
	{ id = "side", name = "Side view", tip = "Turns to your side.", button = "Side", keys = "quickSideKey",
		icon = "Interface\\Icons\\Ability_Hunter_Pathfinding" },
}
local byId = {}
for _, move in ipairs(MOVES) do
	DEFAULTS["quickWheel_" .. move.id] = true
	move.action = "CLICK CinematicQuick" .. move.button .. ":LeftButton"
	byId[move.id] = move
end
-- What can be a macro or sit on screen: the moves, and the wheel.
local ICONS = {}
for i, move in ipairs(MOVES) do
	ICONS[i] = move
	DEFAULTS["quickRow_" .. move.id] = true
end
ICONS[#ICONS + 1] = { id = "wheel", name = "Wheel", button = "Wheel", icon = "Interface\\Icons\\INV_Misc_Orb_01" }
DEFAULTS.quickRow_wheel = false
for key, value in pairs(DEFAULTS) do ns.DEFAULTS[key] = value end
ns.QUICK_CAMS = MOVES
ns.QUICK_WHEEL_ACTION = "CLICK CinematicQuickWheel:LeftButton"
ns.SetPageMaster({ "quickCams" }, "cameraModes")
ns.SetPageMaster({ "quickWheelOn", "quickMovesOn", "quickRowOn" }, "quickCams")

ns.Module("cameras", function() -- (the rest of this file: only with Cameras loaded, Modules.lua)

local HOLD = 0.3   -- a key held this long was a peek: letting go returns
local STAY = 3600  -- a move that stays does so until pressed again (an hour at most)

local function Step(kind, fields)
	local step = ns.NewCameraScriptStep(kind)
	for key, value in pairs(fields) do step[key] = value end
	return step
end
local function Turn(deg, secs, way)
	return Step("rotate", { deg = deg, secs = secs, way = way, speedUp = "short", slowDown = "short" })
end
local function Zoom(yards, secs)
	return Step("zoom", { of = "yards", to = yards, secs = secs, past = "yes" })
end
local function Together(...) return Step("together", { steps = { ... } }) end
local function Stay() return Step("wait", { what = "time", secs = STAY }) end

local Setting = function(key) return ns.Setting(key) end

-- The move's steps from your settings now, and how long its way back takes
-- and whether that way back zooms.
local BUILD = {
	spin = function()
		return { Turn(360, Setting("quickSpinSecs"), Setting("quickSpinWay")) }, 1, false
	end,
	back = function()
		local secs = Setting("quickBackSecs")
		return { Turn(180, secs, "left"), Stay() }, secs, false
	end,
	out = function()
		local secs = Setting("quickOutSecs")
		return { Zoom(Setting("quickOutYards"), secs), Stay() }, secs, true
	end,
	hero = function()
		local circle = Setting("quickHeroSecs")
		local speed = 360 / circle
		return { Together(Zoom(Setting("quickHeroYards"), 2), Step("tilt", { deg = 8, secs = 2 })),
			Step("spin", { start = 0, accel = math.max(0.5, speed / 2), max = speed, secs = 0, way = "left" }) },
			1.5, true
	end,
	reveal = function()
		local secs = Setting("quickRevealSecs")
		return { Zoom(3, 0.8), Together(Zoom(Setting("quickRevealYards"), secs), Turn(45, secs, "left"),
			Step("tilt", { deg = 6, secs = secs })), Stay() }, 1.5, true
	end,
	side = function()
		local secs = Setting("quickSideSecs")
		return { Turn(90, secs, Setting("quickSideWay")), Stay() }, secs, false
	end,
}

-- (Walking carries on: these are asked for by key. Your camera input or a
-- fight stops one where it is.)
local RULES = { camera = "stop", fight = "stop", walk = "ignore", zoom = "ignore", ends = "stop" }

local function Playing()
	local script = ns.PlayingCameraScript and ns.PlayingCameraScript()
	local id = script and script.id
	return type(id) == "string" and id:match("^quick_(%a+)$") or nil
end
ns.QuickCamPlaying = Playing

-- Sends the camera back from the quick move playing. False: none is.
local function Return()
	if not Playing() then return false end
	ns.EndCameraScript()
	return true
end

local function Play(move)
	if move.id == "flyby" then
		Cinematic_FlyBy() -- (its own toggle: again stops it)
		return
	end
	local steps, back, zooms = BUILD[move.id]()
	-- (One quick move over another: the new one's way back undoes both.)
	local over = Playing() ~= nil
	local ok, why = ns.PlayCameraScript({ id = "quick_" .. move.id, name = move.name, steps = steps,
		ending = { Step("putback", { secs = math.max(0.5, back), zoom = (zooms or over) and "yes" or "no" }) },
		rules = RULES }, over)
	if not ok then ns.Print(("%s: %s"):format(move.name, tostring(why))) end
end

-- A move asked for. from: nil its key (down and up, the Moves tab's switch),
-- "row" its icon on screen (down and up), "tap" the wheel or a macro (one
-- press: neither can tell when you let go).
local pressedAt = {}
local function Press(move, down, from)
	if not ns.db or not ns.Setting("quickCams") then return end
	if not from and not ns.Setting("quickMovesOn") then return end
	local mode = from ~= "tap" and move.keys and ns.Setting(move.keys) or "tap"
	if not down then
		local at = pressedAt[move.id]
		pressedAt[move.id] = nil
		if at and Playing() == move.id and (mode == "hold" or (mode == "both" and GetTime() - at >= HOLD)) then
			Return()
		end
		return
	end
	if Playing() == move.id then
		pressedAt[move.id] = nil
		Return()
		return
	end
	pressedAt[move.id] = GetTime()
	Play(move)
end
ns.QuickCam = function(id, down, fromWheel) Press(byId[id], down ~= false, fromWheel and "tap" or nil) end

local function KeyButton(name, onClick)
	local button = CreateFrame("Button", name, UIParent)
	button:RegisterForClicks("AnyDown", "AnyUp")
	button:SetScript("OnClick", function(_, _, down) onClick(down) end)
	button:Hide() -- (a binding clicks it hidden too)
	return button
end
for _, move in ipairs(MOVES) do
	KeyButton("CinematicQuick" .. move.button, function(down) Press(move, down) end)
	_G["BINDING_NAME_" .. move.action] = "Quick cam: " .. move.name
end
_G["BINDING_NAME_" .. ns.QUICK_WHEEL_ACTION] = "Quick cam wheel"

-- The wheel ---------------------------------------------------------------------

-- Laid out and aimed like the game's controller wheel: eight places clockwise
-- from the top, its art, its spots for icons and names (ns.PadWheel, shared
-- with the Menu wheel's gamepad look), and on a controller the stick pushed at a move and
-- let go (a click of the stick cancels). Our own frame: the game's own wheel
-- is its menu's, run from its input stack.
local SIZE, DEAD_ZONE, TAP = 46, 70, 0.25
local ARC_RADIUS, SEGMENTS = 150, 8 -- (where the game puts its highlight)
local FIT = 0.45 -- (the game's icons' usual scale: the pull toward the middle)
local PUSH, REST = 0.5, 0.2         -- (stick: picks above, plays below)
local CANCEL_KEY = "PADRSTICK"
local BACK_ART, PICK_ART = "gamepad-radial-menu-wheelbg", "gamepad-radial-menu-selected"
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local wheel, face, label, sub, arc, heldSince, picked, armed
local slots, shown = {}, {}

local function Round(frame, texture)
	if not frame.CreateMaskTexture then return end
	local mask = frame:CreateMaskTexture()
	mask:SetAllPoints(texture)
	mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	texture:AddMaskTexture(mask)
end

-- The move in the direction (x, y) from the middle, y up (nil: an empty place).
local function SlotToward(x, y)
	local step = 360 / SEGMENTS
	local index = math.floor(((90 - math.deg(math.atan2(y, x))) % 360 + step / 2) / step) % SEGMENTS + 1
	return shown[index] and index or nil
end

local function Angle(index) return math.rad(90 - (index - 1) * 360 / SEGMENTS) end

-- Our place (clockwise from the top) as the game numbers it.
local function GamePlace(index) return (3 - index) % SEGMENTS + 1 end

local function SlotAtCursor()
	local x, y = GetCursorPosition()
	local scale = face:GetEffectiveScale()
	local cx, cy = face:GetCenter()
	x, y = x / scale - cx, y / scale - cy
	if x * x + y * y < DEAD_ZONE * DEAD_ZONE then return nil end
	return SlotToward(x, y)
end

-- Whether the camera stick is already pushed as the wheel opens: its first
-- release then belongs to the camera, not to us.
local function StickPushed()
	if not (C_GamePad and C_GamePad.GetDeviceMappedState and ns.PadStickName) then return false end
	local ok, state = pcall(C_GamePad.GetDeviceMappedState, C_GamePad.GetActiveDeviceID
		and C_GamePad.GetActiveDeviceID() or nil)
	if not ok or type(state) ~= "table" or type(state.sticks) ~= "table" then return false end
	for index, stick in ipairs(state.sticks) do
		local name = ns.PadStickName(index)
		if (name == "Right" or name == "Camera") and (stick.len or 0) > REST then return true end
	end
	return false
end

local function OnPad() return ns.IsGamePadOn and ns.IsGamePadOn() and true or false end

local function HasArt(name)
	return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) and true or false
end

local function Pick(index)
	if picked == index then return end
	picked = index
	label:SetText(index and shown[index].name or "Quick cams")
	sub:SetText(index and "let go" or (OnPad() and "push the stick" or "point at a move"))
	arc:SetShown(index ~= nil)
	if not index then return end
	local angle = Angle(index)
	local x, y = ARC_RADIUS * math.cos(angle), ARC_RADIUS * math.sin(angle)
	if not arc.art then x, y = ns.PadWheel.IconAt(GamePlace(index), FIT) end
	arc:ClearAllPoints()
	arc:SetPoint("CENTER", face, "CENTER", x, y)
	if arc.art then arc:SetRotation(angle - math.rad(270)) end
end

local function Close()
	heldSince = nil
	if wheel and wheel:IsShown() then wheel:Hide() end
end

local function Choose()
	local move = picked and shown[picked]
	Close()
	if move then Press(move, true, "tap") end
end

-- The camera stick, while the wheel is up: it aims, and the camera doesn't
-- get it (false: taken, as the game's own stick bindings answer). A move
-- plays as the stick is let go, so it isn't stopped as your camera input.
local function OnStick(_, stick, x, y)
	if stick ~= "Camera" then return true end
	local far = x * x + y * y
	if not armed then
		armed = far < REST * REST
		return true
	end
	if far > PUSH * PUSH then
		Pick(SlotToward(x, y))
	elseif far < REST * REST and picked then
		Choose()
	end
	return false
end

local function Make()
	wheel = CreateFrame("Frame", "CinematicQuickWheelFrame", UIParent)
	wheel:SetAllPoints(UIParent)
	wheel:SetFrameStrata("DIALOG")
	wheel:Hide()
	face = CreateFrame("Frame", nil, wheel)
	local art = HasArt(BACK_ART)
	local across = art and ns.PadWheel.radius * 2 or (ARC_RADIUS + SIZE) * 2
	face:SetSize(across, across) -- (held on screen by it: all of the art)
	face:SetClampedToScreen(true)
	local back = face:CreateTexture(nil, "BACKGROUND")
	if art then
		back:SetPoint("CENTER")
		back:SetAtlas(BACK_ART, true)
	else
		back:SetAllPoints()
		back:SetColorTexture(0, 0, 0, 0.6)
		Round(face, back)
	end
	arc = face:CreateTexture(nil, "BORDER")
	arc.art = HasArt(PICK_ART)
	if arc.art then
		arc:SetAtlas(PICK_ART, true)
	else
		arc:SetSize(SIZE * 1.6, SIZE * 1.6)
		arc:SetColorTexture(1, 0.82, 0, 0.3)
		Round(face, arc)
	end
	arc:Hide()
	label = face:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	label:SetPoint("CENTER", 0, 8)
	label:SetWidth(DEAD_ZONE * 2 - 8)
	sub = face:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	sub:SetPoint("CENTER", 0, -14)
	wheel:SetScript("OnMouseUp", function() if not OnPad() then Pick(SlotAtCursor()) end Choose() end)
	wheel:SetScript("OnGamePadStick", OnStick)
	-- (Only while it's up, so the stick's click stays the game's otherwise.)
	local cancel = CreateFrame("Button", "CinematicQuickWheelCancel", UIParent)
	cancel:RegisterForClicks("AnyDown")
	cancel:SetScript("OnClick", Close)
	cancel:Hide()
	wheel:SetScript("OnHide", function()
		heldSince = nil
		wheel:EnableMouse(false)
		wheel:EnableGamePadStick(false)
		if not InCombatLockdown() then ClearOverrideBindings(wheel) end
		Pick(nil)
	end)
	-- (Before the fight's lockdown, so the stick's click is given back.)
	wheel:RegisterEvent("PLAYER_REGEN_DISABLED")
	wheel:SetScript("OnEvent", Close)
	-- (Follows the cursor only while it's up; the stick tells us itself.)
	ns.SetOnUpdate(wheel, ns.Profiled("Quick cam wheel", function()
		if InCombatLockdown() then Close() return end
		if not OnPad() then Pick(SlotAtCursor()) end
	end), Close)
	ns.OnLoadingScreen(Close)
	ns.AddOverlay(wheel)
	tinsert(UISpecialFrames, "CinematicQuickWheelFrame")
end

-- The moves ticked On the wheel, round the cursor.
local function Open()
	if not wheel then Make() end
	wipe(shown)
	for _, move in ipairs(MOVES) do
		if ns.Setting("quickWheel_" .. move.id) then shown[#shown + 1] = move end
	end
	if #shown == 0 then return false end
	for i = 1, math.max(#shown, #slots) do
		local slot = slots[i]
		if not slot then
			slot = CreateFrame("Frame", nil, face)
			slot:SetSize(SIZE, SIZE)
			slot.icon = slot:CreateTexture(nil, "ARTWORK")
			slot.icon:SetAllPoints()
			slot.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			slot.name = slot:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			slot.name:SetSize(80, 40)
			slots[i] = slot
		end
		slot:SetShown(shown[i] ~= nil)
		if shown[i] then
			local place = GamePlace(i)
			local text = ns.PadWheel.text[place]
			slot:ClearAllPoints()
			slot:SetPoint("CENTER", face, "CENTER", ns.PadWheel.IconAt(place, FIT))
			slot.name:ClearAllPoints()
			slot.name:SetPoint("CENTER", slot, "CENTER", text[1], text[2])
			slot.icon:SetTexture(shown[i].icon)
			slot.name:SetText(shown[i].name)
		end
	end
	face:ClearAllPoints()
	if OnPad() then -- (no cursor to open round)
		face:SetPoint("CENTER", UIParent, "CENTER")
	else
		local x, y = GetCursorPosition()
		local scale = UIParent:GetEffectiveScale()
		face:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
	end
	picked = nil
	arc:Hide()
	label:SetText("Quick cams")
	sub:SetText(OnPad() and "push the stick" or "point at a move")
	wheel:Show()
	if OnPad() then
		armed = not StickPushed()
		wheel:EnableGamePadStick(true)
		SetOverrideBindingClick(wheel, true, CANCEL_KEY, "CinematicQuickWheelCancel")
	end
	return true
end

local function Wheel(down)
	if not ns.db or not ns.Setting("quickCams") or not ns.Setting("quickWheelOn") then return end
	if down then
		if wheel and wheel:IsShown() then Close() return end
		if InCombatLockdown() then ns.Print("the quick cam wheel can't open in a fight") return end
		if Open() then heldSince = GetTime() end
	elseif heldSince then
		local held = GetTime() - heldSince
		heldSince = nil
		if picked then Choose()
		elseif held < TAP then wheel:EnableMouse(not OnPad()) -- (tapped: left up)
		else Close() end
	end
end
ns.QuickWheel = Wheel
KeyButton("CinematicQuickWheel", Wheel)

-- Macros ------------------------------------------------------------------------

-- The wheel from a macro or its icon on screen: one press opens it; a click
-- or the stick let go plays a move, and another press closes it.
local function TapWheel()
	if not ns.db or not ns.Setting("quickCams") or not ns.Setting("quickWheelOn") then return end
	if wheel and wheel:IsShown() then Choose() return end
	if InCombatLockdown() then ns.Print("the quick cam wheel can't open in a fight") return end
	if Open() then wheel:EnableMouse(not OnPad()) end
end

-- A macro's "/click CinematicQuickBar..." arrives as one release (down false).
for _, entry in ipairs(ICONS) do
	local button = CreateFrame("Button", "CinematicQuickBar" .. entry.button, UIParent)
	button:RegisterForClicks("AnyUp")
	button:SetScript("OnClick", function()
		if entry.id == "wheel" then TapWheel() else Press(entry, true, "tap") end
	end)
	button:Hide()
	entry.macro = "QCam " .. entry.name -- (16 letters at most)
	entry.body = "/click CinematicQuickBar" .. entry.button
end

local function HasMacro(entry)
	return _G.GetMacroIndexByName ~= nil and (_G.GetMacroIndexByName(entry.macro) or 0) > 0
end

-- Makes the entry's macro (one of the account's). False and why: not made.
function ns.MakeQuickMacro(id)
	for _, entry in ipairs(ICONS) do
		if entry.id == id then
			if HasMacro(entry) then return true end
			if not _G.CreateMacro then return false, "no macros on this client" end
			if InCombatLockdown() then return false, "not in a fight" end
			local ok, index = pcall(_G.CreateMacro, entry.macro, entry.icon:match("[^\\]+$"), entry.body, false)
			if not ok or not index then return false, "no free macro slot" end
			return true
		end
	end
	return false, "no such move"
end

-- The row on screen --------------------------------------------------------------

local ROW_SIZE, ROW_GAP, ROW_PAD = 34, 5, 6
local row, fighting
local rowButtons = {}

local function RowOn() return ns.db and ns.Setting("quickCams") and ns.Setting("quickRowOn") and true or false end

-- Seen only with the mouse over it, or while you're placing it. (Alpha alone:
-- a hidden frame would get no mouse.)
local function Reveal()
	row:SetAlpha((ns.db.quickRowDrag or row:IsMouseOver()) and 1 or 0)
end

local UpdateRow
local function MakeRow()
	row = CreateFrame("Frame", "CinematicQuickRow", UIParent)
	row:SetMovable(true)
	row:SetClampedToScreen(true)
	row:EnableMouse(true)
	local function Enter(self)
		if not RowOn() then UpdateRow() return end -- (turned off elsewhere: a profile, Cameras)
		Reveal()
		if self.entry then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(self.entry.name)
			GameTooltip:Show()
		end
	end
	local function Leave()
		GameTooltip:Hide()
		Reveal()
	end
	local function DragStart() if ns.db.quickRowDrag then row:StartMoving() end end
	local function DragStop()
		row:StopMovingOrSizing()
		local point, _, relativePoint, x, y = row:GetPoint()
		ns.db.quickRowPoint = { point, relativePoint, x, y }
	end
	row:SetScript("OnEnter", Enter)
	row:SetScript("OnLeave", Leave)
	row:RegisterForDrag("LeftButton")
	row:SetScript("OnDragStart", DragStart)
	row:SetScript("OnDragStop", DragStop)
	for i, entry in ipairs(ICONS) do
		local button = CreateFrame("Button", "CinematicQuickRow" .. entry.button, row)
		button.entry = entry
		button:SetSize(ROW_SIZE, ROW_SIZE)
		local icon = button:CreateTexture(nil, "ARTWORK")
		icon:SetAllPoints()
		icon:SetTexture(entry.icon)
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		-- (Down and up apart: a release off the button still ends a peek.)
		button:SetScript("OnMouseDown", function(_, which)
			if which ~= "LeftButton" or ns.db.quickRowDrag or entry.id == "wheel" then return end
			Press(entry, true, "row")
		end)
		button:SetScript("OnMouseUp", function(_, which)
			if which ~= "LeftButton" or ns.db.quickRowDrag then return end
			if entry.id == "wheel" then TapWheel() else Press(entry, false, "row") end
		end)
		button:SetScript("OnEnter", Enter)
		button:SetScript("OnLeave", Leave)
		button:RegisterForDrag("LeftButton")
		button:SetScript("OnDragStart", DragStart)
		button:SetScript("OnDragStop", DragStop)
		rowButtons[i] = button
	end
	row:RegisterEvent("PLAYER_REGEN_DISABLED")
	row:RegisterEvent("PLAYER_REGEN_ENABLED")
	row:SetScript("OnEvent", function(_, event)
		fighting = event == "PLAYER_REGEN_DISABLED"
		UpdateRow()
	end)
end

-- The row as your settings say it (made the first time it's on).
function UpdateRow()
	if not row then
		if not RowOn() then return end
		MakeRow()
		fighting = InCombatLockdown()
	end
	local down = ns.Setting("quickRowWay") == "down"
	local count = 0
	for i, entry in ipairs(ICONS) do
		local button, on = rowButtons[i], ns.Setting("quickRow_" .. entry.id) and true or false
		button:SetShown(on)
		if on then
			local at = ROW_PAD + count * (ROW_SIZE + ROW_GAP)
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", row, "TOPLEFT", down and ROW_PAD or at, down and -at or -ROW_PAD)
			count = count + 1
		end
	end
	local long = ROW_PAD * 2 + math.max(1, count) * (ROW_SIZE + ROW_GAP) - ROW_GAP
	local short = ROW_PAD * 2 + ROW_SIZE
	row:SetSize(down and short or long, down and long or short)
	row:SetScale(ns.db.quickRowSize or 1)
	row:ClearAllPoints()
	local saved = ns.db.quickRowPoint
	if saved then
		row:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
	else
		row:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 220)
	end
	row:SetShown(RowOn() and count > 0 and not fighting)
	Reveal()
end
ns.UpdateQuickRow = UpdateRow

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_ENTERING_WORLD")
login:SetScript("OnEvent", function()
	if ns.db then ns.db.quickRowDrag = false end -- (placing it ends with the session)
	UpdateRow()
end)

-- The page (Camera > Quick Cams) ------------------------------------------------

local WAYS = { { value = "left", text = "Left" }, { value = "right", text = "Right" } }
local KEY_MODES = { { value = "both", text = "Hold or tap" }, { value = "tap", text = "Tap only" },
	{ value = "hold", text = "Hold only" } }
local function Seconds(v) return ("%.1f sec"):format(v) end
local function Yards(v) return ("%d yards"):format(v) end
local SETTINGS = {
	spin = { { "slider", "quickSpinSecs", "Time", 1, 10, 0.5, Seconds }, { "drop", "quickSpinWay", "Direction", WAYS } },
	back = { { "slider", "quickBackSecs", "Time", 0.5, 3, 0.5, Seconds }, { "drop", "quickBackKey", "The key", KEY_MODES } },
	out = { { "slider", "quickOutSecs", "Time", 0.5, 5, 0.5, Seconds },
		{ "slider", "quickOutYards", "Distance", 10, 39, 1, Yards } },
	flyby = {},
	hero = { { "slider", "quickHeroYards", "Distance", 3, 15, 1, Yards },
		{ "slider", "quickHeroSecs", "One circle", 8, 60, 2, Seconds } },
	reveal = { { "slider", "quickRevealSecs", "Time", 2, 15, 1, Seconds },
		{ "slider", "quickRevealYards", "Distance", 10, 39, 1, Yards } },
	side = { { "drop", "quickSideWay", "Side", WAYS }, { "slider", "quickSideSecs", "Time", 0.5, 3, 0.5, Seconds },
		{ "drop", "quickSideKey", "The key", KEY_MODES } },
}

function ns.CreateQuickCamsPage(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", "Quick Cams")
	title:SetPoint("TOPLEFT", 16, -16)
	local intro = kit.PageIntro(content, title, "One-off camera moves on a key each, or all on one wheel.")
	kit.PageSwitch(content, "quickCams", "Enable Page", "Turns the quick cams on or off.", intro, UpdateRow)

	local tabs, ShowTab, base, panel, tabList
	local bodies, picked, sel = {}, 1, MOVES[1]
	local function Layout()
		local body = bodies[picked]
		ShowTab(picked)
		for i, each in ipairs(bodies) do each:SetShown(i == picked) end
		content:SetHeight(math.max(1, body:GetHeight() + 100))
		kit.FitContentHeight(content)
	end
	panel, tabList, ShowTab, base = ns.FolderTabs(content, {
		{ "Wheel", "All your moves on one key." }, { "Moves", "A key and settings for each move." },
		{ "Action bar", "Icons for your action bar, for a controller too." },
		{ "On screen", "A row of icons on screen." },
	}, function(i) picked = i Layout() end)
	tabs = tabList
	ns.quickCamsTabs = tabList -- (Dev/QuickCamsTest.lua)
	-- (The tabs stand above their base: room for them.)
	base:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", -8, -(ns.FOLDER_TAB_HEIGHT + 14))
	panel:SetPoint("TOPLEFT", base)
	panel:SetPoint("RIGHT", content, "RIGHT", 0, 0)
	panel:SetHeight(1)
	-- (The Action bar tab has no switch: a macro is there once you make it.)
	local SWITCHES = { "quickWheelOn", "quickMovesOn", false, "quickRowOn" }
	for i, height in ipairs({ 320, 430, 300, 200 }) do
		local key = SWITCHES[i]
		if key then
			local holder = CreateFrame("Frame", nil, content)
			holder:SetSize(1, 1)
			kit.PageSwitch(holder, key, "Enable Page", "Turns this tab on or off.", holder,
				key == "quickRowOn" and UpdateRow or nil)
			tabs[i]:SetFlip(key)
		end
		local body = CreateFrame("Frame", nil, content)
		body:SetPoint("TOPLEFT", base, "BOTTOMLEFT", 8, -10)
		body:SetSize(560, height)
		bodies[i] = body
	end

	-- Wheel tab: its key and how it looks.
	local wheelBody = bodies[1]
	local wheelText = kit.Label(wheelBody, "GameFontHighlight", "Wheel key")
	wheelText:SetPoint("TOPLEFT", 0, -6)
	local wheelKey = kit.CreateKeybindButton(wheelBody, ns.QUICK_WHEEL_ACTION, 1)
	wheelKey:SetPoint("TOPLEFT", 200, 0)
	local hint = kit.Label(wheelBody, "GameFontDisableSmall",
		"Hold the key, point at a move and let go. Tap it to leave the wheel up.")
	hint:SetPoint("TOPLEFT", 0, -30)
	local previews = {}
	local function Preview()
		local n = 0
		for i, move in ipairs(MOVES) do
			local icon = previews[i]
			local on = ns.Setting("quickWheel_" .. move.id) and true or false
			icon:SetShown(on)
			if on then
				n = n + 1
				local angle = Angle(n)
				icon:ClearAllPoints()
				icon:SetPoint("CENTER", wheelBody, "TOPLEFT", 200 + 90 * math.cos(angle), -170 + 90 * math.sin(angle))
			end
		end
	end
	for i, move in ipairs(MOVES) do
		previews[i] = wheelBody:CreateTexture(nil, "ARTWORK")
		previews[i]:SetSize(34, 34)
		previews[i]:SetTexture(move.icon)
		previews[i]:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	end

	-- Moves tab: a row each, then the picked one's settings.
	local movesBody = bodies[2]
	local keyHead = kit.Label(movesBody, "GameFontNormalSmall", "Key")
	keyHead:SetPoint("TOPLEFT", 240, 0)
	local wheelHead = kit.Label(movesBody, "GameFontNormalSmall", "On wheel")
	wheelHead:SetPoint("TOPLEFT", 350, 0)
	local heading = kit.Label(movesBody, "GameFontNormal", sel.name)
	heading:SetPoint("TOPLEFT", 0, -240)
	local about = kit.Label(movesBody, "GameFontDisableSmall", sel.tip)
	about:SetPoint("TOPLEFT", 0, -258)
	local groups, marks = {}, {}
	local function Select(move)
		sel = move
		heading:SetText(move.name)
		about:SetText(move.tip)
		for id, group in pairs(groups) do group:SetShown(id == move.id) end
		for id, mark in pairs(marks) do mark:SetShown(id == move.id) end
	end
	for i, move in ipairs(MOVES) do
		local y = -18 - (i - 1) * 28
		local row = CreateFrame("Button", nil, movesBody)
		row:SetPoint("TOPLEFT", 0, y)
		row:SetSize(220, 26)
		local mark = row:CreateTexture(nil, "BACKGROUND")
		mark:SetAllPoints()
		mark:SetColorTexture(1, 1, 1, 0.08)
		marks[move.id] = mark
		local icon = row:CreateTexture(nil, "ARTWORK")
		icon:SetPoint("LEFT", 4, 0)
		icon:SetSize(18, 18)
		icon:SetTexture(move.icon)
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		local text = kit.Label(row, "GameFontHighlight", move.name)
		text:SetPoint("LEFT", icon, "RIGHT", 8, 0)
		row:SetScript("OnClick", function() Select(move) end)
		local key = kit.CreateKeybindButton(movesBody, move.action, 1)
		key:SetSize(120, 22)
		key:SetPoint("TOPLEFT", 225, y - 2)
		local tick = kit.Check(movesBody, "quickWheel_" .. move.id, "", "Shows " .. move.name .. " on the wheel.",
			function(value)
				ns.GetDB()["quickWheel_" .. move.id] = value
				Preview()
			end)
		tick:SetPoint("TOPLEFT", 365, y)

		local group = CreateFrame("Frame", nil, movesBody)
		group:SetPoint("TOPLEFT", 0, -280)
		group:SetSize(560, 150)
		groups[move.id] = group
		local top = 0
		for _, setting in ipairs(SETTINGS[move.id]) do
			if setting[1] == "slider" then
				local slider = kit.Slider(group, setting[2], setting[3], setting[4], setting[5], setting[6], setting[7])
				slider:SetPoint("TOPLEFT", 8, -top - 18)
				top = top + 46
			else
				local name = kit.Label(group, "GameFontHighlight", setting[3])
				name:SetPoint("TOPLEFT", 8, -top - 8)
				local drop = kit.Dropdown(group, setting[2], setting[4], 140)
				if drop then drop:SetPoint("TOPLEFT", 100, -top - 2) end
				top = top + 34
			end
		end
	end
	Select(sel)

	-- Action bar tab: a macro each, made on a click.
	local barBody = bodies[3]
	local barHint = kit.Label(barBody, "GameFontDisableSmall",
		"Add an icon to your bar with the game's own bar editor. Press it to play, again to return.\n"
		.. "Wheel: press it, then click a move, or push the right stick at one and let go.")
	barHint:SetPoint("TOPLEFT", 0, -4)
	barHint:SetJustifyH("LEFT")
	local makers = {}
	local function Makers()
		for i, entry in ipairs(ICONS) do
			local made = HasMacro(entry)
			makers[i]:SetText(made and "Made" or "Make icon")
			makers[i]:SetEnabled(not made)
		end
	end
	for i, entry in ipairs(ICONS) do
		local y = -40 - (i - 1) * 28
		local icon = barBody:CreateTexture(nil, "ARTWORK")
		icon:SetPoint("TOPLEFT", 4, y - 2)
		icon:SetSize(18, 18)
		icon:SetTexture(entry.icon)
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		local name = kit.Label(barBody, "GameFontHighlight", entry.name)
		name:SetPoint("LEFT", icon, "RIGHT", 8, 0)
		local make = ns.PanelButton(barBody)
		make:SetSize(130, 22)
		make:SetPoint("TOPLEFT", 225, y)
		make:SetScript("OnClick", function()
			local ok, why = ns.MakeQuickMacro(entry.id)
			if not ok then ns.Print(("%s icon not made: %s"):format(entry.name, why)) end
			Makers()
		end)
		makers[i] = make
	end
	ns.quickCamsMakers = makers -- (Dev/QuickCamsTest.lua)
	local note = kit.Label(barBody, "GameFontDisableSmall", "Each icon uses one macro slot. Not in a fight.")
	note:SetPoint("TOPLEFT", 0, -270)

	-- On screen tab.
	local screenBody = bodies[4]
	local screenHint = kit.Label(screenBody, "GameFontDisableSmall",
		"Hidden until you mouse over it. Mouse only. Gone in fights.")
	screenHint:SetPoint("TOPLEFT", 0, -4)
	local size = kit.Slider(screenBody, "quickRowSize", "Size", 0.6, 1.6, 0.05,
		function(v) return ("%d%%"):format(v * 100 + 0.5) end, nil, UpdateRow)
	size:SetPoint("TOPLEFT", 8, -40)
	local wayName = kit.Label(screenBody, "GameFontHighlight", "Direction")
	wayName:SetPoint("TOPLEFT", 8, -76)
	local way = kit.Dropdown(screenBody, "quickRowWay",
		{ { value = "across", text = "Side by side" }, { value = "down", text = "Up and down" } }, 140, UpdateRow)
	if way then way:SetPoint("TOPLEFT", 100, -70) end
	local drag = kit.Check(screenBody, "quickRowDrag", "Show it so you can drag it",
		"Keeps the row on screen to drag it where you want it.", function(value)
			ns.GetDB().quickRowDrag = value
			UpdateRow()
		end)
	drag:SetPoint("TOPLEFT", 4, -102)
	local onIt = kit.Label(screenBody, "GameFontHighlight", "Moves on it")
	onIt:SetPoint("TOPLEFT", 8, -146)
	local ticks = {}
	local function Ticks()
		for i, entry in ipairs(ICONS) do
			ticks[i]:SetAlpha(ns.Setting("quickRow_" .. entry.id) and 1 or 0.3)
		end
	end
	for i, entry in ipairs(ICONS) do
		local tick = CreateFrame("Button", nil, screenBody)
		tick:SetSize(28, 28)
		tick:SetPoint("TOPLEFT", 100 + (i - 1) * 34, -138)
		local icon = tick:CreateTexture(nil, "ARTWORK")
		icon:SetAllPoints()
		icon:SetTexture(entry.icon)
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		tick:SetScript("OnClick", function()
			local db = ns.GetDB()
			db["quickRow_" .. entry.id] = not db["quickRow_" .. entry.id]
			Ticks()
			UpdateRow()
		end)
		tick:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(entry.name)
			GameTooltip:Show()
		end)
		tick:SetScript("OnLeave", function() GameTooltip:Hide() end)
		ticks[i] = tick
	end

	canvas:SetScript("OnShow", kit.PageShown(function()
		kit.Refresh()
		kit.RefreshKeybinds()
		Preview()
		Makers()
		Ticks()
		UpdateRow()
		Layout()
	end, content))
	kit.RegisterSubpage(canvas, "Quick Cams", "Quick Cams")
end
end) -- (ns.Module "cameras")
