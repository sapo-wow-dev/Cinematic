-- Cinematic: Quick Cams (dev copy only, CinematicDev.toc). One-off camera
-- moves on a key each, or all on one wheel: Spin, Look back, Zoom out, Fly-by,
-- Hero shot, Reveal and Side view. Each is a small camera script played by
-- CameraScripts.lua (ns.PlayCameraScript), so nothing runs until a key is
-- pressed. Keys are CLICK bindings on this file's buttons, so the player
-- copy's Key Bindings list has none of them. Menu mock:
-- Tools/quick-cameras-ourmenu-mock.html.
local _, ns = ...

local DEFAULTS = {
	quickCams = true, quickWheelOn = true, quickMovesOn = true,
	quickSpinSecs = 3, quickSpinWay = "left",
	quickBackSecs = 0.5, quickBackKey = "both",
	quickOutSecs = 1.5, quickOutYards = 39,
	quickHeroYards = 6, quickHeroSecs = 20,
	quickRevealSecs = 6, quickRevealYards = 39,
	quickSideWay = "right", quickSideSecs = 1, quickSideKey = "both",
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
for key, value in pairs(DEFAULTS) do ns.DEFAULTS[key] = value end
ns.QUICK_CAMS = MOVES
ns.QUICK_WHEEL_ACTION = "CLICK CinematicQuickWheel:LeftButton"
ns.SetPageMaster({ "quickCams" }, "cameraModes")
ns.SetPageMaster({ "quickWheelOn", "quickMovesOn" }, "quickCams")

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

-- A move asked for by its key (down and up) or the wheel.
local pressedAt = {}
local function Press(move, down, fromWheel)
	if not ns.db or not ns.Setting("quickCams") then return end
	if not fromWheel and not ns.Setting("quickMovesOn") then return end
	local mode = not fromWheel and move.keys and ns.Setting(move.keys) or "tap"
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
ns.QuickCam = function(id, down, fromWheel) Press(byId[id], down ~= false, fromWheel) end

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

local RADIUS, SIZE, DEAD_ZONE, TAP = 96, 46, 52, 0.25
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local wheel, face, label, heldSince, picked
local slots, shown = {}, {}

local function Round(frame, texture)
	if not frame.CreateMaskTexture then return end
	local mask = frame:CreateMaskTexture()
	mask:SetAllPoints(texture)
	mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	texture:AddMaskTexture(mask)
end

local function SlotAtCursor()
	local x, y = GetCursorPosition()
	local scale = face:GetEffectiveScale()
	local cx, cy = face:GetCenter()
	x, y = x / scale - cx, y / scale - cy
	if x * x + y * y < DEAD_ZONE * DEAD_ZONE or #shown == 0 then return nil end
	local step = 360 / #shown
	return math.floor(((90 - math.deg(math.atan2(y, x))) % 360 + step / 2) / step) % #shown + 1
end

local function Pick(index)
	if picked == index then return end
	if picked and slots[picked] then slots[picked]:SetSize(SIZE, SIZE) end
	picked = index
	if index then slots[index]:SetSize(SIZE * 1.25, SIZE * 1.25) end
	label:SetText(index and shown[index].name or "Quick cams")
end

local function Close()
	heldSince = nil
	if wheel and wheel:IsShown() then wheel:Hide() end
end

local function Choose()
	local move = picked and shown[picked]
	Close()
	if move then Press(move, true, true) end
end

local function Make()
	wheel = CreateFrame("Frame", "CinematicQuickWheelFrame", UIParent)
	wheel:SetAllPoints(UIParent)
	wheel:SetFrameStrata("DIALOG")
	wheel:Hide()
	face = CreateFrame("Frame", nil, wheel)
	face:SetSize((RADIUS + SIZE) * 2, (RADIUS + SIZE) * 2)
	local disc = face:CreateTexture(nil, "BACKGROUND")
	disc:SetAllPoints()
	disc:SetColorTexture(0, 0, 0, 0.55)
	Round(face, disc)
	label = face:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	label:SetPoint("CENTER")
	label:SetWidth(DEAD_ZONE * 2 - 8)
	wheel:SetScript("OnMouseUp", function() Pick(SlotAtCursor()) Choose() end)
	wheel:SetScript("OnHide", function()
		heldSince = nil
		wheel:EnableMouse(false)
		Pick(nil)
	end)
	-- (Follows the cursor only while it's up.)
	ns.SetOnUpdate(wheel, ns.Profiled("Quick cam wheel", function()
		if InCombatLockdown() then Close() return end
		Pick(SlotAtCursor())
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
			slot.icon = slot:CreateTexture(nil, "ARTWORK")
			slot.icon:SetAllPoints()
			slot.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			slots[i] = slot
		end
		slot:SetShown(shown[i] ~= nil)
		if shown[i] then
			local angle = math.rad(90 - (i - 1) * 360 / #shown)
			slot:SetSize(SIZE, SIZE)
			slot:ClearAllPoints()
			slot:SetPoint("CENTER", face, "CENTER", RADIUS * math.cos(angle), RADIUS * math.sin(angle))
			slot.icon:SetTexture(shown[i].icon)
		end
	end
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	face:ClearAllPoints()
	face:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
	picked = nil
	label:SetText("Quick cams")
	wheel:Show()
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
		elseif held < TAP then wheel:EnableMouse(true) -- (tapped: up to click)
		else Close() end
	end
end
ns.QuickWheel = Wheel
KeyButton("CinematicQuickWheel", Wheel)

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
	kit.PageSwitch(content, "quickCams", "Enable Page", "Turns the quick cam keys on or off.", intro)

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
	}, function(i) picked = i Layout() end)
	tabs = tabList
	ns.quickCamsTabs = tabList -- (Dev/QuickCamsTest.lua)
	-- (The tabs stand above their base: room for them.)
	base:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", -8, -(ns.FOLDER_TAB_HEIGHT + 14))
	panel:SetPoint("TOPLEFT", base)
	panel:SetPoint("RIGHT", content, "RIGHT", 0, 0)
	panel:SetHeight(1)
	for i, key in ipairs({ "quickWheelOn", "quickMovesOn" }) do
		local holder = CreateFrame("Frame", nil, content)
		holder:SetSize(1, 1)
		kit.PageSwitch(holder, key, "Enable Page", "Turns this tab's keys on or off.", holder)
		tabs[i]:SetFlip(key)
		local body = CreateFrame("Frame", nil, content)
		body:SetPoint("TOPLEFT", base, "BOTTOMLEFT", 8, -10)
		body:SetSize(560, i == 1 and 320 or 430)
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
		local count, n = 0, 0
		for _, move in ipairs(MOVES) do
			if ns.Setting("quickWheel_" .. move.id) then count = count + 1 end
		end
		for i, move in ipairs(MOVES) do
			local icon = previews[i]
			local on = ns.Setting("quickWheel_" .. move.id) and true or false
			icon:SetShown(on)
			if on then
				local angle = math.rad(90 - n * 360 / count)
				n = n + 1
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

	canvas:SetScript("OnShow", kit.PageShown(function()
		kit.Refresh()
		kit.RefreshKeybinds()
		Preview()
		Layout()
	end, content))
	kit.RegisterSubpage(canvas, "Quick Cams", "Quick Cams")
end
end) -- (ns.Module "cameras")
