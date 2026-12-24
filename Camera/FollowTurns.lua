-- Follow Turns (the Controls page's Follow tab; the user, 2026-12-23: "add this
-- as a standalone feature", "the Follow tab is just one tab"): your view holds
-- while you turn with a key, then glides round behind your new facing, WHERE NO
-- CAMERA OF OURS IS IN CHARGE: standing, walking by hand, mounted, in a town.
--   The Auto-run Cam and the RP Walk Cam keep their own Follow your turns, as
--   they always had (Camera.lua's UpdateTurnFollow for their own code, and the
--   built-in scripts' Follow step, CameraScripts.lua's MovingCamera): their
--   switches (runSwingBehind / walkSwingBehind), their Wait (runGlideDelay /
--   walkGlideDelay) and their rows on the Cameras page decide them, and this tab
--   has no say there. While one of them (or any other camera of ours) has the
--   view, this feature stays out.
--   The tab (ships off, nothing runs till its switch is turned on): its switch; a picture of the view; one Show in
--   row (Always ticked, no rule); Glide back: Wait in seconds (0 = glides at once) and Speed in
--   degrees per second, a Quicker after a big turn switch (off), Quicker while
--   steering a lot (on); the Recenter key. Mock: Tools/follow-turns-apple-mock.html.
-- Cost: ns.FollowAnywhereOn runs only while a turn key is down or the view is
-- still gliding (Camera.lua asks while its orbit is awake for it), the row read
-- at most 4 times a second (rules aren't cheap); the glide is the orbit's own
-- turn follow, nothing new per frame. The picture's refresh runs only while the
-- tab is on screen. No tables or strings made while a turn is followed.
local _, ns = ...
local CreateFrame = ns.TimedFile("Camera/FollowTurns.lua")

local TAB_KEY = "tabOn:Shoulder Cam/page:followturns"
ns.FOLLOW_TURNS_TAB_KEY = TAB_KEY
ns.FOLLOW_TURNS_ROW = "camera:followanywhere"

local DEFAULTS = ns.DEFAULTS
DEFAULTS[TAB_KEY] = false        -- (the tab ships off: the user, 2026-12-24; its switch turns it on)
DEFAULTS.followAnyAlways = true  -- ...its Show in row's Always (ticked: the tab ships off, so a tab turned on follows; the user, 2026-12-24)
DEFAULTS.followAnyWait = 0       -- ...seconds the view holds after you stop turning (0 = glides at once)
DEFAULTS.followAnySpeed = 40     -- ...degrees per second the glide moves at most
DEFAULTS.followAnyCorners = false -- ...quicker the bigger the turn
DEFAULTS.followAnySteer = true   -- ...quicker while steering a lot (several turns in a row)

ns.CINE_SHOW_SETTING[ns.FOLLOW_TURNS_ROW] = "followAnyAlways"

-- Real values (the user, 2026-12-24: "make them their actual values"): Wait in seconds, Speed in degrees per second.
-- (Saved before that: Wait -5..5 steps, Speed -5..5 steps. A Wait under 0 reads as 0, a Speed under the least as the
-- default, so a stale number never makes a stuck or a crawling view.)
local WAIT_MIN, WAIT_MAX, WAIT_STEP = 0, 5, 0.1
local SPEED_MIN, SPEED_MAX, SPEED_STEP, SPEED_DEFAULT = 10, 120, 5, 40

ns.Module("cameras", function() -- (the rest of this file: only with Cameras loaded, Modules.lua)
local L = ns.L

-- The glide's numbers, by who asks: "any" is this feature's; "run" and "walk" are
-- the two cameras', which keep what they always had (no settings of this tab).
function ns.FollowTurnsSpeed(cam)
	if cam ~= "any" then return 1 end
	local db = ns.db
	local v = tonumber(db and db.followAnySpeed) or SPEED_DEFAULT
	if v < SPEED_MIN then v = SPEED_DEFAULT end
	return math.min(v, SPEED_MAX) / SPEED_DEFAULT -- (the glide's own numbers are for the default: a multiple of them)
end
function ns.FollowTurnsSteer(cam)
	if cam ~= "any" then return true end
	local db = ns.db
	return not db or db.followAnySteer ~= false
end
function ns.FollowTurnsCorners(cam)
	if cam == "any" then
		local db = ns.db
		return db and db.followAnyCorners and true or false
	end
	return cam ~= "walk" -- (Auto-run on, RP Walk off, as before)
end
-- Seconds the view holds after you stop turning, Anywhere.
function ns.FollowAnywhereWait()
	local db = ns.db
	return math.min(math.max(tonumber(db and db.followAnyWait) or 0, WAIT_MIN), WAIT_MAX)
end
-- The two cameras follow as their own settings say (this tab never gated them).
function ns.FollowTurnsOn() return true end

-- Whether the standalone glide may run now: the tab's switch (and the Controls
-- page's), then the Show in row, kept a quarter of a second.
local read = { at = -1, on = false }
function ns.FollowAnywhereOn()
	local db = ns.db
	if not db or db[TAB_KEY] == false or ns.Setting(TAB_KEY) == false or ns.Setting("cameraControls") == false then
		return false
	end
	local now = GetTime()
	if now - read.at >= 0.25 then
		read.at = now
		local ok, on = pcall(ns.RowOnNow, ns.FOLLOW_TURNS_ROW, db.followAnyAlways, true)
		read.on = ok and on and true or false
	end
	return read.on
end
-- (Its row's Always or rule changed on the page: read again at once.)
function ns.FollowTurnsAsk() read.at = -1 end

-- What the chip says: who is driving the view now (a word, nil for Off).
local function Status()
	local db = ns.db
	if not db or db[TAB_KEY] == false or ns.Setting("cameraControls") == false then return "off" end
	local cam = ns.activeCam
	if cam == "run" or (ns.PlayingCameraKey and ns.PlayingCameraKey(true) == "run") then return "run" end
	if cam == "walk" or (ns.PlayingCameraKey and ns.PlayingCameraKey(true) == "walk") then return "walk" end
	if cam ~= nil then return "other" end
	return ns.FollowAnywhereOn() and "follow" or "idle"
end

-- The game's default view (behind you, level) in saved view slot 5, blended in about a second, then your distance put
-- back: /cine behind's way, the one that works standing still. cameraViewBlendStyle 0 makes SetView do nothing and 2 is
-- instant, so it is 1 for the blend (your own put back after).
ns.VIEW_BLEND_CVARS = ns.CVarSet("Recenter blend", "a smooth view change for the Recenter key",
	{ values = { cameraViewBlendStyle = "1" } })
local VIEW_SLOT, VIEW_SETTLE = 5, 1.6
local viewUntil = 0
function ns.ViewBehind()
	if not (ResetView and SetView) then return end
	local now = GetTime()
	if now < viewUntil then return end -- (the last one is still blending)
	viewUntil = now + VIEW_SETTLE
	local zoom = GetCameraZoom and GetCameraZoom()
	ns.ApplyCVarSet(ns.VIEW_BLEND_CVARS, true)
	ns.CallCameraFunction("ResetView", VIEW_SLOT)
	ns.CallCameraFunction("SetView", VIEW_SLOT)
	C_Timer.After(VIEW_SETTLE, function()
		local diff = zoom and GetCameraZoom and zoom - GetCameraZoom()
		if diff and math.abs(diff) > 0.1 then
			ns.CallCameraFunction(diff > 0 and "CameraZoomOut" or "CameraZoomIn", math.abs(diff))
		end
		ns.ApplyCVarSet(ns.VIEW_BLEND_CVARS, false)
	end)
end

-- Recenter (a key, and a button on the tab): the view glides back behind you now, whoever has it
-- (the orbit's own follow and a camera's script follow both skip their Wait).
function Cinematic_FollowRecenter()
	if ns.FollowRecenter then ns.FollowRecenter() end
end

-- Where the view is now, from behind you (degrees, left positive): the camera's script follow
-- while Auto-run or RP Walk has it, the orbit's turn follow otherwise.
local function PreviewOffset(state)
	if state == "off" or state == "idle" then return 0 end
	if state == "run" or state == "walk" then
		local f = ns.GetFollowerDebug and ns.GetFollowerDebug()
		return f and f.offset or 0
	end
	return ns.GetTurnOffset and ns.GetTurnOffset() or 0
end

local DISC = ns.HELP_DISC
local WHITE = "Interface\\Buttons\\WHITE8X8"
local GREY = { 0.56, 0.56, 0.58 }

-- The tab (ShoulderCam.lua's page builds it in its tab's host), in the Apple look the user OK'd
-- (Tools/follow-turns-apple-mock.html): a title, one picture of where the view is, then a rounded
-- card for each group: Show in, Glide back, Key. Small grey captions, no paragraph text.
function ns.BuildFollowTurnsTab(host, kit)
	local LOOK = ns.LOOK_C
	local CARD_W, INSET = 470, 14
	local top = CreateFrame("Frame", nil, host)
	top:SetSize(1, 1)
	top:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 1)
	local stack = kit.Stack(top, "check", true)
	-- (No paragraph under it: its words are the title's tip, as Wheel Zoom's.)
	local header = stack:Header(host, L["Follow Turns"])
	header:SetFontObject("GameFontNormalLarge")
	header:SetTextColor(1, 1, 1)
	local tip = CreateFrame("Frame", nil, host)
	tip:SetAllPoints(header)
	tip:EnableMouse(true)
	kit.Tooltip(tip, L["The camera holds still while you turn with a key, then glides back behind you."])
	local function On() return ns.PageSetting(TAB_KEY) and true or false end

	-- A small grey caption over a card (made by stack:Header: the page's search and layout know it).
	local function Caption(text)
		local cap = stack:Header(host, text)
		cap:SetFontObject("GameFontNormalSmall")
		cap:SetTextColor(GREY[1], GREY[2], GREY[3])
		return cap
	end
	-- A rounded card behind what the stack lays between two spacers.
	local function Spacer()
		local gap = CreateFrame("Frame", nil, host)
		gap:SetSize(1, 6)
		return gap
	end
	local function Card(first, last)
		local card = CreateFrame("Frame", nil, host)
		card:SetFrameLevel(host:GetFrameLevel())
		card:SetPoint("TOPLEFT", first, "TOPLEFT", 0, 0)
		card:SetPoint("BOTTOMLEFT", last, "BOTTOMLEFT", 0, 0)
		card:SetWidth(CARD_W)
		ns.RoundBox(card, LOOK.RAISED, LOOK.EDGE, 10)
		return card
	end

	-- The picture: you (gold, a nose at the front), the ring the view sits on, the view (blue) joined
	-- to you by a line, and where behind you is (a grey dot). Its word at the top left says who has it.
	local hero = CreateFrame("Frame", nil, host)
	hero:SetSize(CARD_W, 196)
	ns.RoundBox(hero, LOOK.RAISED, LOOK.EDGE, 10)
	local R, CY = 52, 14
	local function Part(w, h, r, g, b, a, tex)
		local t = hero:CreateTexture(nil, "ARTWORK")
		t:SetTexture(tex or DISC)
		t:SetSize(w, h)
		t:SetVertexColor(r, g, b, a or 1)
		return t
	end
	local ring = Part(R * 2 + 4, R * 2 + 4, 1, 1, 1, 0.07)
	ring:SetPoint("CENTER", hero, "CENTER", 0, CY)
	local behind = Part(8, 8, 0.42, 0.42, 0.44)
	behind:SetPoint("CENTER", hero, "CENTER", 0, CY - R)
	local line = Part(3, R, 0.44, 0.83, 1, 0.9, WHITE)
	local cam = Part(18, 18, 0.44, 0.83, 1)
	local you = Part(16, 16, 1, 0.82, 0)
	you:SetPoint("CENTER", hero, "CENTER", 0, CY)
	local nose = Part(7, 7, 1, 0.82, 0)
	nose:SetPoint("CENTER", hero, "CENTER", 0, CY + 12)
	local dot = Part(9, 9, GREY[1], GREY[2], GREY[3])
	dot:SetPoint("TOPLEFT", hero, "TOPLEFT", 16, -16)
	local word = kit.Label(hero, "GameFontHighlightSmall", "")
	word:SetPoint("LEFT", dot, "RIGHT", 6, 0)

	local WORDS = { off = L["Off"], idle = L["Idle"], follow = L["Following"], run = L["Auto-run Cam in charge"],
		walk = L["RP Walk Cam in charge"], other = L["Another camera in charge"] }
	local DOT = { off = GREY, idle = GREY, follow = { 0.2, 0.78, 0.35 }, run = { 1, 0.82, 0 }, walk = { 1, 0.82, 0 },
		other = { 1, 0.82, 0 } }
	local shown, shownOff = nil, nil
	local function Paint(state, off)
		if state ~= shown then
			shown = state
			word:SetText(WORDS[state] or "")
			local c = DOT[state] or GREY
			dot:SetVertexColor(c[1], c[2], c[3], 1)
		end
		off = math.floor(off * 2 + 0.5) / 2 -- (half degrees: nothing moves for less)
		if off == shownOff then return end
		shownOff = off
		local rad = math.rad(off)
		local x, y = -R * math.sin(rad), CY - R * math.cos(rad)
		cam:ClearAllPoints()
		cam:SetPoint("CENTER", hero, "CENTER", x, y)
		line:ClearAllPoints()
		line:SetPoint("CENTER", hero, "CENTER", x / 2, (y + CY) / 2)
		if line.SetRotation then line:SetRotation(math.pi - rad) end
	end
	-- (Only while the tab is on screen: a hidden frame's OnUpdate doesn't run. Ten a second.)
	local since = 0
	hero:SetScript("OnUpdate", function(_, elapsed)
		since = since + elapsed
		if since < 0.1 then return end
		since = 0
		local state = Status()
		Paint(state, PreviewOffset(state))
	end)
	hero:SetScript("OnShow", function() since = 1 end)
	local state0 = Status()
	Paint(state0, PreviewOffset(state0))
	-- Recenter, under the picture: the same as its key.
	local recenter = ns.PanelButton(hero)
	recenter:SetSize(110, 22)
	recenter:SetText(L["Recenter"])
	recenter:SetPoint("BOTTOM", hero, "BOTTOM", 0, 10)
	recenter:SetScript("OnClick", function() Cinematic_FollowRecenter() end)
	kit.Tooltip(recenter, L["Glides the view back behind you now, without waiting."])
	stack:Add(hero, "label")

	-- Show in: the real table, in a card (its Combat and Location rules edit as everywhere).
	local showHeader = Caption(L["Show in"])
	local showRow = ns.ShowTable(host, showHeader, {
		opts = { anyFight = true }, underHeader = true, layout = ns.GRID_PLACE_COMBAT_EDIT_LAYOUT,
		{ key = ns.FOLLOW_TURNS_ROW, label = L["Follow Turns"], alwaysKey = "followAnyAlways",
			alwaysOn = function() return ns.GetDB().followAnyAlways end,
			setAlways = function(value) ns.GetDB().followAnyAlways = value ns.FollowTurnsAsk() end,
			alwaysTip = L["Follows your turns everywhere no camera of ours is in charge, so the other columns don't matter."],
			apply = ns.FollowTurnsAsk,
			tip = L["Where the view follows your turns when neither the Auto-run Cam nor the RP Walk Cam has it."] },
	}, "Shoulder Cam")
	stack:Continue(showRow, "label")
	local showCard = CreateFrame("Frame", nil, host)
	showCard:SetFrameLevel(host:GetFrameLevel())
	showCard:SetPoint("TOPLEFT", showHeader, "BOTTOMLEFT", -6, -4)
	showCard:SetPoint("BOTTOMLEFT", showRow, "BOTTOMLEFT", -6, -8)
	showCard:SetWidth(CARD_W + 6)
	ns.RoundBox(showCard, LOOK.RAISED, LOOK.EDGE, 10)

	-- Glide back: a card of Wait, Speed and the two switches, inset a step from its edge.
	Caption(L["Glide back"])
	local glideTop = stack:Add(Spacer(), "label")
	local wait = stack:Add(kit.Slider(host, "followAnyWait", L["Wait"], WAIT_MIN, WAIT_MAX, WAIT_STEP, "%.1f s"), "slider", INSET)
	kit.Tooltip(wait, L["Seconds the view holds after you stop turning before it glides back. 0 glides at once."])
	kit.GreyUnless(wait, On)
	local speed = stack:Add(kit.Slider(host, "followAnySpeed", L["Speed"], SPEED_MIN, SPEED_MAX, SPEED_STEP, "%d\194\176/s"), "slider", INSET)
	kit.Tooltip(speed, L["The most degrees per second it glides back behind you."])
	kit.GreyUnless(speed, On)

	-- A row: its label, the control at the right (a switch, or a key).
	local function RowSlot()
		local slot = CreateFrame("Frame", nil, host)
		slot:SetSize(CARD_W - INSET * 2, 24)
		return slot
	end
	local function SwitchRow(key, label, tipText)
		local slot = RowSlot()
		local name = kit.Label(slot, "GameFontHighlight", label)
		name:SetPoint("LEFT", slot, "LEFT", 0, 0)
		local sw = CreateFrame("Button", nil, slot)
		ns.MakeSwitchLook(sw, 36, 18)
		sw:SetPoint("RIGHT", slot, "RIGHT", 0, 0)
		kit.RecordKey(host, key)
		sw.settingKey, sw.searchLabel = key, label
		local function Value()
			local db = ns.GetDB()
			if db[key] == nil then return ns.DEFAULTS[key] and true or false end
			return db[key] and true or false
		end
		function sw:Refresh() ns.PaintSwitchLook(self, Value(), not On()) end
		sw:SetScript("OnClick", function()
			if not On() then return end
			ns.GetDB()[key] = not Value()
			if ns.BumpSettings then ns.BumpSettings() end
			kit.Refresh()
		end)
		kit.Tooltip(sw, tipText)
		kit.AddControl(sw)
		stack:Add(slot, "label", INSET)
		return { slot = slot, label = name, switch = sw }
	end
	local corners = SwitchRow("followAnyCorners", L["Quicker after a big turn"],
		L["The bigger the turn, the quicker it swings round with you."])
	local steer = SwitchRow("followAnySteer", L["Quicker while steering a lot"],
		L["Several turns in a row glide back sooner and quicker."])
	local glideEnd = stack:Add(Spacer(), "label")
	local glideCard = Card(glideTop, glideEnd)

	-- Key: Recenter's, the same one the game's Key Bindings list holds.
	Caption(L["Key"])
	local keyTop = stack:Add(Spacer(), "label")
	local keySlot = RowSlot()
	local keyName = kit.Label(keySlot, "GameFontHighlight", L["Recenter"])
	keyName:SetPoint("LEFT", keySlot, "LEFT", 0, 0)
	local keyButton = ns.CreateKeybindButton and ns.CreateKeybindButton(keySlot, "CINEMATIC_FOLLOW_RECENTER", 1)
	if keyButton then
		keyButton:SetPoint("RIGHT", keySlot, "RIGHT", 0, 0)
		keyButton:SetSize(130, 22)
	end
	stack:Add(keySlot, "label", INSET)
	local keyEnd = stack:Add(Spacer(), "label")
	local keyCard = Card(keyTop, keyEnd)
	if ns.RefreshKeybindsPage then keySlot:SetScript("OnShow", ns.RefreshKeybindsPage) end

	ns.followTurnsTab = { header = header, tip = tip, hero = hero, word = word, cam = cam, recenter = recenter, row = showRow,
		wait = wait, speed = speed, corners = corners, steer = steer, key = keyButton, cards = { showCard, glideCard, keyCard },
		Status = Status, Paint = Paint } -- (the tests)
end
end) -- (ns.Module "cameras")
