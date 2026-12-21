-- Cinematic: Quick Cams (dev copy only, CinematicDev.toc). One-off camera
-- moves on a key each, or all on one wheel: Spin, Look back, Zoom out,
-- Turnaround (the fly-by; id flyby), Hero shot, Reveal, Side view and
-- Portrait. Each but Turnaround is a small camera script played by
-- CameraScripts.lua (ns.PlayCameraScript), so nothing runs until a key is
-- pressed. Keys are CLICK bindings on this file's buttons, so the player
-- copy's Key Bindings list has none of them. For a controller (and anyone
-- else) each move and the wheel can also be a macro on an action bar.
-- Each move has a spot on the wheel, 1-8 clockwise from the top (0: removed,
-- and then its key and macro do nothing). Menu mock:
-- Tools/quick-cams-one-page-mock.html.
local _, ns = ...

local DEFAULTS = {
	quickCams = true,
	quickSpinTime = 6, quickSpinWay = "left",
	quickBackSecs = 0.5, quickBackKey = "both",
	quickOutSecs = 1.5, quickOutYards = 39,
	quickHeroYards = 6, quickHeroOrbit = 12,
	quickRevealTime = 3, quickRevealFar = 20,
	quickSideWay = "right", quickSideSecs = 1, quickSideKey = "both",
	quickPortraitSecs = 1.5, quickPortraitYards = 5,
}
local SPOTS = 8
local MOVES = {
	{ id = "spin", name = "Spin", tip = "One full turn around you.", button = "Spin",
		icon = "Interface\\Icons\\Spell_Nature_EarthBind" },
	{ id = "back", name = "Look back", tip = "Turns to see behind you, then returns.", button = "Back",
		keys = "quickBackKey", icon = "Interface\\Icons\\Ability_Whirlwind" },
	{ id = "out", name = "Zoom out", tip = "Pulls far back, then returns.", button = "Out",
		icon = "Interface\\Icons\\INV_Misc_Spyglass_03" },
	{ id = "flyby", name = "Turnaround", tip = "Slowly turns round, holds, then comes back.", button = "Flyby",
		icon = "Interface\\Icons\\Ability_Vanish" },
	{ id = "hero", name = "Hero shot", tip = "Comes in low, circles you once, then returns.", button = "Hero",
		icon = "Interface\\Icons\\INV_Banner_02" },
	{ id = "reveal", name = "Reveal", tip = "Pulls out and turns a little, then returns.", button = "Reveal",
		icon = "Interface\\Icons\\Achievement_Zone_Mulgore_01" },
	{ id = "side", name = "Side view", tip = "Turns to your side, then returns.", button = "Side",
		keys = "quickSideKey", icon = "Interface\\Icons\\Ability_Rogue_Disguise" },
	{ id = "portrait", name = "Portrait", tip = "Turns round to your face, then returns.",
		button = "Portrait", icon = "Interface\\Icons\\Achievement_Character_Human_Female" },
}
local byId = {}
for i, move in ipairs(MOVES) do
	DEFAULTS["quickSlot_" .. move.id] = i
	move.action = "CLICK CinematicQuick" .. move.button .. ":LeftButton"
	byId[move.id] = move
end
-- What can be a macro: the moves, and the wheel.
local ICONS = {}
for i, move in ipairs(MOVES) do ICONS[i] = move end
ICONS[#ICONS + 1] = { id = "wheel", name = "Wheel", button = "Wheel", icon = "Interface\\Icons\\INV_Misc_Orb_01" }
ICONS[#ICONS + 1] = { id = "stop", name = "Stop", button = "Stop", icon = "Interface\\Icons\\Spell_ChargeNegative",
	action = "CLICK CinematicQuickStop:LeftButton", tip = "Stops the cam that's playing." }
for key, value in pairs(DEFAULTS) do ns.DEFAULTS[key] = value end
ns.QUICK_CAMS = MOVES
ns.QUICK_WHEEL_ACTION = "CLICK CinematicQuickWheel:LeftButton"
ns.SetPageMaster({ "quickCams" }, "cameraModes")

ns.Module("cameras", function() -- (the rest of this file: only with Cameras loaded, Modules.lua)

local HOLD = 0.3   -- a key held this long was a peek: letting go returns
local HELD_MOST = 30 -- seconds a held key is believed (a release the game never sends)
-- Seconds each cam holds its view before it goes back by itself.
local HOLDS = { back = 2, side = 2, out = 2.5, reveal = 1.5, portrait = 2.5 }
local NEAR, CLOSEST = 8, 5 -- yards: Reveal pulls out from here at least; no cam comes closer than CLOSEST
-- Turnaround is the fly-by, at a quick cam's pace (your fly-by key keeps yours).
local TURNAROUND = { flyByTurnTime = 3.5, flyByHold = 2, flyByBackTime = 3.5 }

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
local function Wait(secs) return Step("wait", { what = "time", secs = secs }) end

local Setting = function(key) return ns.Setting(key) end

-- The spots ----------------------------------------------------------------------

local function Removed(id) return (tonumber(Setting("quickSlot_" .. id)) or 0) == 0 end

-- The wheel as saved: spot number -> move. Two moves saved on one spot (a
-- profile put together by hand): the later one takes the first free spot.
local function Spots()
	local spots, late = {}, {}
	for _, move in ipairs(MOVES) do
		local at = tonumber(Setting("quickSlot_" .. move.id)) or 0
		if at >= 1 and at <= SPOTS and not spots[at] then spots[at] = move
		elseif at ~= 0 then late[#late + 1] = move end
	end
	for _, move in ipairs(late) do
		for at = 1, SPOTS do
			if not spots[at] then spots[at] = move break end
		end
	end
	return spots
end
ns.QuickCamSpots = Spots

local function Save(spots)
	local db, at = ns.GetDB(), {}
	for spot, move in pairs(spots) do at[move.id] = spot end
	for _, move in ipairs(MOVES) do db["quickSlot_" .. move.id] = at[move.id] or 0 end
end

-- To spot `to`: onto another move, they swap; a removed move comes back (and
-- whatever was there leaves).
function ns.MoveQuickCam(id, to)
	local spots, from = Spots(), nil
	for spot, move in pairs(spots) do
		if move.id == id then from = spot end
	end
	local other = spots[to]
	spots[to] = byId[id]
	if from and from ~= to then spots[from] = other end
	Save(spots)
end

-- Back on the wheel: at `to`, else its own first spot, else the first free one.
function ns.AddQuickCam(id, to)
	local spots = Spots()
	local home = DEFAULTS["quickSlot_" .. id]
	if not to and not spots[home] then to = home end
	for at = 1, SPOTS do
		if not to and not spots[at] then to = at end
	end
	ns.MoveQuickCam(id, to)
end

function ns.RemoveQuickCam(id)
	local spots = Spots()
	for spot, move in pairs(spots) do
		if move.id == id then spots[spot] = nil end
	end
	Save(spots)
end

function ns.ResetQuickCams()
	local db = ns.GetDB()
	for _, move in ipairs(MOVES) do db["quickSlot_" .. move.id] = DEFAULTS["quickSlot_" .. move.id] end
end

-- The move's steps from your settings now, and how long its way back takes
-- and whether that way back zooms.
local BUILD = {
	spin = function()
		return { Turn(360, Setting("quickSpinTime"), Setting("quickSpinWay")) }, 1, false
	end,
	back = function(held)
		local secs = Setting("quickBackSecs")
		return { Turn(180, secs, "left"), Wait(held or HOLDS.back) }, secs, false
	end,
	out = function()
		local secs = Setting("quickOutSecs")
		return { Zoom(Setting("quickOutYards"), secs), Wait(HOLDS.out) }, secs, true
	end,
	hero = function()
		-- (It comes in while it circles: one after the other ran long.)
		return { Together(Zoom(math.max(CLOSEST, Setting("quickHeroYards")), 3), Step("tilt", { deg = 8, secs = 3 }),
			Turn(360, Setting("quickHeroOrbit"), "left")) }, 1.5, true
	end,
	-- (Never zooms in: a fast zoom in slid on into first person, the user's
	-- log 2026-12-20 21:01:46. From close by it pulls out to NEAR first.)
	reveal = function()
		local secs = Setting("quickRevealTime")
		local here = GetCameraZoom and GetCameraZoom() or 0
		local steps = {}
		if here < NEAR then steps[1] = Zoom(NEAR, 0.8) end
		steps[#steps + 1] = Together(Zoom(math.max(Setting("quickRevealFar"), here), secs), Turn(45, secs, "left"))
		steps[#steps + 1] = Wait(HOLDS.reveal)
		return steps, 1.5, true
	end,
	side = function(held)
		local secs = Setting("quickSideSecs")
		return { Turn(90, secs, Setting("quickSideWay")), Wait(held or HOLDS.side) }, secs, false
	end,
	-- (Half a turn from behind you: your face. From elsewhere, the far side of where you were.
	-- Lowered as it turns: from your usual height, looking down, a hat hid the face, run q7e99.)
	portrait = function()
		local secs = Setting("quickPortraitSecs")
		return { Together(Turn(180, secs, "left"), Zoom(math.max(CLOSEST, Setting("quickPortraitYards")), secs),
			Step("tilt", { deg = 15, secs = secs })), Wait(HOLDS.portrait) }, secs, true
	end,
}

-- (Walking carries on: these are asked for by key. Your camera input or a
-- fight stops one where it is. Your scroll too: your zoom wins.)
local RULES = { camera = "stop", fight = "stop", walk = "ignore", zoom = "stop", ends = "stop" }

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

-- The cam running now, by name (nil: none).
local function Running()
	local id = Playing()
	if id then return byId[id] and byId[id].name end
	return ns.FlyByRunning() and byId.flyby.name or nil
end
ns.QuickCamRunning = Running

-- Stops it: sent back the way its key would. Asked again on the way back: left
-- where it is. False: nothing was running.
local asked
local function Stop()
	if not ns.db or not ns.Setting("quickCams") then return false end
	if Playing() then
		local script = ns.PlayingCameraScript()
		if asked == script then ns.StopCameraScript()
		else
			asked = script
			ns.EndCameraScript()
		end
		return true
	end
	if ns.FlyByRunning() then
		ns.ToggleFlyBy()
		return true
	end
	return false
end
ns.StopQuickCam = Stop

-- held: seconds to wait while its key is down (nil: its own hold).
local function Play(move, held)
	if move.id == "flyby" then
		local _, message = ns.ToggleFlyBy(nil, TURNAROUND) -- (again stops it)
		if message then ns.Print(("%s: %s"):format(move.name, message)) end
		return
	end
	local steps, back, zooms = BUILD[move.id](held)
	local ok, why = ns.PlayCameraScript({ id = "quick_" .. move.id, name = move.name, steps = steps,
		ending = { Step("putback", { secs = math.max(0.5, back), zoom = zooms and "yes" or "no" }) },
		rules = RULES, quick = true })
	if not ok then ns.Print(("%s: %s"):format(move.name, tostring(why))) end
end

-- One cam at a time: another one playing (or on its way back), or a fly-by
-- turning, and a press does nothing.
local function Busy(id)
	local playing = Playing()
	if playing then return playing ~= id end
	return id ~= "flyby" and ns.FlyByTurning() and true or false
end

-- A tapped Look back or Side view (its key let go at once): back after its
-- turn and its hold, like a press on the wheel.
local function EndAfter(id, at)
	local script = ns.PlayingCameraScript()
	local turn = Setting(id == "back" and "quickBackSecs" or "quickSideSecs")
	C_Timer.After(math.max(0, turn + HOLDS[id] - (GetTime() - at)), function()
		if ns.PlayingCameraScript() == script then ns.EndCameraScript() end
	end)
end

-- A move asked for. from: nil its key (down and up), "tap" the wheel or a
-- macro (one press: neither can tell when you let go).
local pressedAt = {}
local function Press(move, down, from)
	if not ns.db or not ns.Setting("quickCams") or Removed(move.id) then return end
	local mode = from ~= "tap" and move.keys and ns.Setting(move.keys) or "tap"
	if not down then
		local at = pressedAt[move.id]
		pressedAt[move.id] = nil
		if not at or Playing() ~= move.id then return end
		if mode == "hold" or (mode == "both" and GetTime() - at >= HOLD) then
			Return()
		elseif mode == "both" then
			EndAfter(move.id, at)
		end
		return
	end
	if Playing() == move.id then
		pressedAt[move.id] = nil
		Return()
		return
	end
	if Busy(move.id) then return end
	pressedAt[move.id] = GetTime()
	Play(move, mode ~= "tap" and HELD_MOST or nil)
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
KeyButton("CinematicQuickStop", function(down) if down then Stop() end end)
_G["BINDING_NAME_CLICK CinematicQuickStop:LeftButton"] = "Quick cam: Stop"

-- Rounded art of our own, for the wheel's Stop and the page (no sharp edges,
-- and Style may be off): a disc's quarters for the corners, three flat bands
-- between them.
local DISC = "Interface\\AddOns\\Cinematic\\Textures\\CdmDisc"
local BIG_DISC = "Interface\\AddOns\\Cinematic\\Textures\\ActionRoundMask"
local GOLD, EDGE = { 1, 0.82, 0 }, { 0.36, 0.29, 0.17 }
local FILL, PANEL, RED = { 0.07, 0.05, 0.04 }, { 0.09, 0.07, 0.05 }, { 0.3, 0.08, 0.06 }

local function Shape(frame, sub, inset, radius)
	local parts = {}
	local function Part()
		local part = frame:CreateTexture(nil, "BACKGROUND", nil, sub)
		parts[#parts + 1] = part
		return part
	end
	local function Band(x1, y1, x2, y2, from, to)
		local band = Part()
		band:SetTexture("Interface\\Buttons\\WHITE8X8")
		band:SetPoint("TOPLEFT", frame, from, x1, y1)
		band:SetPoint("BOTTOMRIGHT", frame, to, x2, y2)
	end
	local r, i = radius, inset
	Band(i + r, -i, -i - r, -i - r, "TOPLEFT", "TOPRIGHT")
	Band(i, -i - r, -i, i + r, "TOPLEFT", "BOTTOMRIGHT")
	Band(i + r, i + r, -i - r, i, "BOTTOMLEFT", "BOTTOMRIGHT")
	for _, c in ipairs({ { "TOPLEFT", i, -i, 0, 0.5, 0, 0.5 }, { "TOPRIGHT", -i, -i, 0.5, 1, 0, 0.5 },
		{ "BOTTOMLEFT", i, i, 0, 0.5, 0.5, 1 }, { "BOTTOMRIGHT", -i, i, 0.5, 1, 0.5, 1 } }) do
		local corner = Part()
		corner:SetTexture(DISC)
		corner:SetTexCoord(c[4], c[5], c[6], c[7])
		corner:SetSize(r, r)
		corner:SetPoint(c[1], c[2], c[3])
	end
	return parts
end

local function Tint(parts, color)
	for _, part in ipairs(parts) do part:SetVertexColor(color[1], color[2], color[3], color[4] or 1) end
end

-- A rounded box with a one pixel edge: frame.Colors(fill, edge).
local function Rounded(frame, radius, fill, edge)
	local outer, inner = Shape(frame, -8, 0, radius), Shape(frame, -7, 1, radius - 1)
	function frame.Colors(f, e)
		Tint(inner, f)
		Tint(outer, e or EDGE)
	end
	frame.Colors(fill, edge)
	return frame
end

-- (art: the 128 px disc for a big circle, the 32 px one came out jagged there.)
local function Disc(frame, layer, sub, size, color, art)
	local disc = frame:CreateTexture(nil, layer, nil, sub)
	disc:SetTexture(art or DISC)
	disc:SetSize(size, size)
	disc:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
	return disc
end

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

-- The middle: the move pointed at, else a big Stop button, red while a cam
-- runs and grey when there's nothing to stop. The wheel opens under your
-- cursor, on that button, so it takes a click, or pointing away and back:
-- letting the key go without moving never stops a cam.
local STOP_LIVE = { fill = { 0.72, 0.15, 0.1 }, edge = { 1, 0.55, 0.42 }, mark = { 1, 0.95, 0.91 } }
local STOP_IDLE = { fill = { 0.165, 0.145, 0.13 }, edge = { 0.33, 0.29, 0.255 }, mark = { 0.435, 0.4, 0.357 } }
local stop, lastRunning, lastPicked, moved

local function Light(live)
	local look = live and STOP_LIVE or STOP_IDLE
	stop.live = live
	stop.disc:SetVertexColor(unpack(look.fill))
	stop.ring:SetVertexColor(unpack(look.edge))
	Tint(stop.mark, look.mark)
end

local function Middle()
	local running = Running() or false
	if running == lastRunning and picked == lastPicked then return end
	lastRunning, lastPicked = running, picked
	label:SetText(picked and shown[picked].name or "")
	local taken = picked and running and shown[picked].name ~= running
	sub:SetText(taken and "stop the cam first" or picked and "let go" or "")
	Light(running and true or false)
	stop:SetShown(not picked)
end

local function OverStop()
	return stop.live and stop:IsShown() and stop:IsMouseOver() and true or false
end

local function Pick(index)
	if picked == index then return end
	picked = index
	if index then moved = true end
	Middle()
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

local function Choose(clicked)
	local move = picked and shown[picked]
	local onStop = not move and not OnPad() and (clicked or moved) and OverStop()
	Close()
	if move then Press(move, true, "tap")
	elseif onStop then Stop() end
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
	stop = CreateFrame("Frame", nil, face)
	stop:SetSize(96, 96)
	stop:SetPoint("CENTER")
	stop:Hide()
	-- (That disc has a 3 px margin in 128: sized up to draw 96 and 88 across.)
	stop.ring = Disc(stop, "ARTWORK", 0, 101, STOP_IDLE.edge, BIG_DISC)
	stop.ring:SetPoint("CENTER")
	stop.disc = Disc(stop, "ARTWORK", 1, 93, STOP_IDLE.fill, BIG_DISC)
	stop.disc:SetPoint("CENTER")
	-- (The rounded square, on its own frame to draw over the discs.)
	local mark = CreateFrame("Frame", nil, stop)
	mark:SetSize(36, 36)
	mark:SetPoint("CENTER")
	stop.mark = Shape(mark, 0, 0, 10)
	wheel.stop = stop
	wheel:SetScript("OnMouseUp", function() if not OnPad() then Pick(SlotAtCursor()) end Choose(true) end)
	wheel:SetScript("OnGamePadStick", OnStick)
	-- (Only while it's up, so the stick's click stays the game's otherwise.)
	local cancel = CreateFrame("Button", "CinematicQuickWheelCancel", UIParent)
	cancel:RegisterForClicks("AnyDown")
	-- (On a controller the stick's click stops a running cam as it closes.)
	cancel:SetScript("OnClick", function() Close() Stop() end)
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
		Middle() -- (the cam can end while the wheel is up)
	end), Close)
	ns.OnLoadingScreen(Close)
	ns.AddOverlay(wheel)
	tinsert(UISpecialFrames, "CinematicQuickWheelFrame")
end

-- The moves on their spots, round the cursor.
local function Open()
	if not wheel then Make() end
	wipe(shown)
	for spot, move in pairs(Spots()) do shown[spot] = move end
	if not next(shown) then return false end
	moved = false
	for i = 1, SPOTS do
		local slot = slots[i]
		if not slot and shown[i] then
			slot = CreateFrame("Frame", nil, face)
			slot:SetSize(SIZE, SIZE)
			slot.icon = slot:CreateTexture(nil, "ARTWORK")
			slot.icon:SetAllPoints()
			slot.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			Round(slot, slot.icon)
			slot.name = slot:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			slot.name:SetSize(80, 40)
			slots[i] = slot
		end
		if slot then slot:SetShown(shown[i] ~= nil) end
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
	lastRunning = nil
	Middle()
	wheel:Show()
	if OnPad() then
		armed = not StickPushed()
		wheel:EnableGamePadStick(true)
		SetOverrideBindingClick(wheel, true, CANCEL_KEY, "CinematicQuickWheelCancel")
	end
	return true
end

local function Wheel(down)
	if not ns.db or not ns.Setting("quickCams") then return end
	if down then
		if wheel and wheel:IsShown() then Close() return end
		if InCombatLockdown() then ns.Print("the quick cam wheel can't open in a fight") return end
		if Open() then heldSince = GetTime() end
	elseif heldSince then
		local held = GetTime() - heldSince
		heldSince = nil
		if picked or (moved and not OnPad() and OverStop()) then Choose()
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
	if not ns.db or not ns.Setting("quickCams") then return end
	if wheel and wheel:IsShown() then Choose() return end
	if InCombatLockdown() then ns.Print("the quick cam wheel can't open in a fight") return end
	if Open() then wheel:EnableMouse(not OnPad()) end
end

-- A macro's "/click CinematicQuickBar..." arrives as one release (down false).
for _, entry in ipairs(ICONS) do
	local button = CreateFrame("Button", "CinematicQuickBar" .. entry.button, UIParent)
	button:RegisterForClicks("AnyUp")
	button:SetScript("OnClick", function()
		if entry.id == "wheel" then TapWheel()
		elseif entry.id == "stop" then Stop()
		else Press(entry, true, "tap") end
	end)
	button:Hide()
	entry.macro = "QCam " .. entry.name -- (16 letters at most)
	entry.body = "/click CinematicQuickBar" .. entry.button
end

local function HasMacro(entry)
	return _G.GetMacroIndexByName ~= nil and (tonumber(_G.GetMacroIndexByName(entry.macro)) or 0) > 0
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

-- The macro on the cursor, to drop on a bar. False and why: not picked up.
function ns.PickupQuickMacro(id)
	if InCombatLockdown() then return false, "not in a fight" end
	local ok, why = ns.MakeQuickMacro(id)
	if not ok then return false, why end
	for _, entry in ipairs(ICONS) do
		if entry.id == id and _G.PickupMacro then
			_G.PickupMacro(entry.macro)
			return true
		end
	end
	return false, "no macros on this client"
end

-- The page (Camera > Quick Cams) ------------------------------------------------

local WAYS = { { value = "left", text = "Left" }, { value = "right", text = "Right" } }
local KEY_MODES = { { value = "both", text = "Hold or tap" }, { value = "tap", text = "Tap only" },
	{ value = "hold", text = "Hold only" } }
local function Seconds(v) return ("%.1f sec"):format(v) end
local function Yards(v) return ("%d yards"):format(v) end
local SETTINGS = {
	spin = { { "slider", "quickSpinTime", "Time", 1, 10, 0.5, Seconds }, { "pick", "quickSpinWay", "Direction", WAYS } },
	back = { { "slider", "quickBackSecs", "Time", 0.5, 3, 0.5, Seconds }, { "pick", "quickBackKey", "The key", KEY_MODES } },
	out = { { "slider", "quickOutSecs", "Time", 0.5, 5, 0.5, Seconds },
		{ "slider", "quickOutYards", "Distance", 10, 39, 1, Yards } },
	flyby = {},
	hero = { { "slider", "quickHeroYards", "Distance", 5, 15, 1, Yards },
		{ "slider", "quickHeroOrbit", "One circle", 3, 20, 1, Seconds } },
	reveal = { { "slider", "quickRevealTime", "Time", 1, 10, 1, Seconds },
		{ "slider", "quickRevealFar", "Distance", 10, 39, 1, Yards } },
	side = { { "pick", "quickSideWay", "Side", WAYS }, { "slider", "quickSideSecs", "Time", 0.5, 3, 0.5, Seconds },
		{ "pick", "quickSideKey", "The key", KEY_MODES } },
	portrait = { { "slider", "quickPortraitSecs", "Time", 0.5, 5, 0.5, Seconds },
		{ "slider", "quickPortraitYards", "Distance", 5, 10, 1, Yards } },
}

-- A move's picture, round, in a ring (ring:SetVertexColor marks it).
local function Portrait(frame, size)
	local ring = Disc(frame, "BORDER", 0, size + 4, EDGE)
	ring:SetPoint("CENTER", frame, "TOP", 0, -size / 2 - 2)
	local icon = frame:CreateTexture(nil, "ARTWORK")
	icon:SetSize(size, size)
	icon:SetPoint("CENTER", ring)
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	Round(frame, icon)
	return ring, icon
end

local function Pill(parent, width, text, onClick, fill)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(width, 22)
	Rounded(button, 10, fill or FILL)
	button.text = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	button.text:SetPoint("CENTER")
	button.text:SetText(text or "")
	button:SetScript("OnEnter", function(self) self.Colors(fill or FILL, GOLD) end)
	button:SetScript("OnLeave", function(self) self.Colors(fill or FILL, EDGE) end)
	button:SetScript("OnClick", onClick)
	return button
end

local PANEL_W, PANEL_H, WHEEL_W, WHEEL_H = 236, 350, 330, 350
local RING, CAM = 124, 40

function ns.CreateQuickCamsPage(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", "Quick Cams")
	title:SetPoint("TOPLEFT", 16, -16)
	local intro = kit.PageIntro(content, title, "One-off camera moves on a key each, or all on one wheel.")
	local Draw
	kit.PageSwitch(content, "quickCams", "Enable Page", "Turns the quick cams on or off.", intro,
		function() Draw() end)

	local body = CreateFrame("Frame", nil, content)
	body:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -10)
	body:SetSize(WHEEL_W + 10 + PANEL_W, WHEEL_H + 50)
	local help = kit.Label(body, "GameFontDisableSmall", "")
	help:SetPoint("TOPLEFT", 0, 0)

	local face = CreateFrame("Frame", nil, body)
	face:SetPoint("TOPLEFT", 0, -16)
	face:SetSize(WHEEL_W, WHEEL_H)
	local panel = Rounded(CreateFrame("Frame", nil, body), 18, PANEL)
	panel:SetPoint("TOPLEFT", face, "TOPRIGHT", 10, 0)
	panel:SetSize(PANEL_W, PANEL_H)

	-- sel: a move's id, "wheel" or "add" (at: the empty spot clicked).
	-- moving: the move the Move button is placing. dragging: one being dragged.
	local sel, addAt, moving, dragging = MOVES[1].id, nil, nil, nil
	local function Select(id, at)
		sel, addAt, moving = id, at, nil
		kit.StopListening()
		Draw()
	end

	-- What follows the cursor during a drag (runs only while one is on).
	local ghost = CreateFrame("Frame", nil, body)
	ghost:SetFrameStrata("TOOLTIP")
	ghost.depthSkip = true -- (follows the cursor: not part of the page's height)
	ghost:SetSize(CAM, CAM)
	ghost:Hide()
	local ghostIcon = ghost:CreateTexture(nil, "ARTWORK")
	ghostIcon:SetAllPoints()
	ghostIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	Round(ghost, ghostIcon)
	local function Follow()
		local x, y = GetCursorPosition()
		local scale = ghost:GetEffectiveScale()
		ghost:ClearAllPoints()
		ghost:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
	end
	ns.SetOnUpdate(ghost, ns.Profiled("Quick cam drag", Follow), function() ghost:Hide() end)

	-- The hub: the wheel's own settings.
	local hub = CreateFrame("Button", nil, face)
	hub:SetSize(100, 100)
	hub:SetPoint("CENTER", face, "CENTER", 0, 6)
	-- (That art has a 3 px margin in 128: sized up to draw 100 and 96 across.)
	local hubRing = Disc(hub, "BACKGROUND", 0, 105, EDGE, BIG_DISC)
	hubRing:SetPoint("CENTER")
	Disc(hub, "BACKGROUND", 1, 101, FILL, BIG_DISC):SetPoint("CENTER")
	local hubName = kit.Label(hub, "GameFontNormal", "Wheel")
	hubName:SetPoint("CENTER", 0, 10)
	local hubKey = kit.Label(hub, "GameFontHighlightSmall", "")
	hubKey:SetPoint("CENTER", 0, -10)
	hub:SetScript("OnClick", function() Select("wheel") end)

	-- In the free corner: the Stop action's key and icon.
	local stopper = Pill(face, 64, "Stop key", function() Select("stop") end)
	stopper:SetPoint("TOPRIGHT", face, "TOPRIGHT", 0, 0)

	local function KeyText(action)
		local key = GetBindingKey and GetBindingKey(action)
		if not key then return "no key" end
		return GetBindingText and GetBindingText(key) or key
	end

	local function Drop(from)
		ghost:Hide()
		dragging = nil
		for i, spot in ipairs(ns.quickCamsUI.spots) do
			if spot:IsShown() and spot:IsMouseOver() then
				ns.MoveQuickCam(from, i)
				break
			end
		end
		Select(from)
	end

	-- The eight spots.
	local spots = {}
	for i = 1, SPOTS do
		local spot = CreateFrame("Button", nil, face)
		spot:SetSize(70, CAM + 32)
		local angle = Angle(i)
		spot:SetPoint("TOP", face, "CENTER", RING * math.cos(angle), RING * math.sin(angle) + 6 + CAM / 2)
		spot.ring, spot.icon = Portrait(spot, CAM)
		spot.hole = Disc(spot, "BORDER", 1, CAM, FILL) -- (an empty spot: a ring, not a blob)
		spot.hole:SetPoint("CENTER", spot.ring)
		spot.plus = kit.Label(spot, "GameFontDisableLarge", "+")
		spot.plus:SetPoint("CENTER", spot.ring)
		spot.name = kit.Label(spot, "GameFontHighlightSmall", "")
		spot.name:SetPoint("TOP", spot, "TOP", 0, -CAM - 6)
		spot.key = kit.Label(spot, "GameFontNormalSmall", "")
		spot.key:SetPoint("TOP", spot.name, "BOTTOM", 0, -1)
		spot:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		spot:RegisterForDrag("LeftButton")
		spot:SetScript("OnClick", function(self, button)
			if moving then
				ns.MoveQuickCam(moving, i)
				Select(moving)
			elseif not self.move then
				Select("add", i)
			elseif button == "RightButton" then
				ns.RemoveQuickCam(self.move.id)
				Select("wheel")
			else
				Select(self.move.id)
			end
		end)
		spot:SetScript("OnDragStart", function(self)
			if not self.move then return end
			dragging = self.move.id
			ghostIcon:SetTexture(self.move.icon)
			Follow()
			ghost:Show()
			Draw()
		end)
		spot:SetScript("OnDragStop", function() if dragging then Drop(dragging) end end)
		spots[i] = spot
	end

	-- Under the wheel: the removed moves, and Reset.
	local shelfName = kit.Label(body, "GameFontDisableSmall", "Removed:")
	shelfName:SetPoint("TOPLEFT", face, "BOTTOMLEFT", 0, -6)
	local chips = {}
	for i, move in ipairs(MOVES) do
		chips[i] = Pill(body, 84, "+ " .. move.name, function()
			ns.AddQuickCam(move.id)
			Select(move.id)
		end)
	end
	local reset = Pill(body, 90, "Reset wheel", function()
		ns.ResetQuickCams()
		Select(MOVES[1].id)
	end)

	-- The panel: a group per move, one for the wheel, one for adding.
	local heading = kit.Label(panel, "GameFontNormalLarge", "")
	heading:SetPoint("TOPLEFT", 14, -12)
	local about = kit.Label(panel, "GameFontDisableSmall", "")
	about:SetPoint("TOPLEFT", 14, -32)
	about:SetWidth(PANEL_W - 28)

	-- The icon you drag to a bar.
	local grab = CreateFrame("Button", nil, panel)
	grab:SetSize(40, 40)
	grab:SetPoint("TOPLEFT", 14, -66)
	local grabRing, grabIcon = Portrait(grab, 36)
	grabRing:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
	local grabHint = kit.Label(panel, "GameFontDisableSmall", "Drag to your action bar")
	grabHint:SetPoint("LEFT", grab, "RIGHT", 10, 0)
	grab:RegisterForDrag("LeftButton")
	grab:SetScript("OnDragStart", function()
		local ok, why = ns.PickupQuickMacro(sel)
		if not ok then ns.Print(("macro not made: %s"):format(tostring(why))) end
		Draw()
	end)

	local groups, makers, picks, keyPills = {}, {}, {}, {}
	for _, entry in ipairs(ICONS) do
		local group = CreateFrame("Frame", nil, panel)
		group:SetPoint("TOPLEFT", 14, -114)
		group:SetSize(PANEL_W - 28, PANEL_H - 124)
		groups[entry.id] = group
		local function Row(text, top)
			local name = kit.Label(group, "GameFontHighlightSmall", text)
			name:SetPoint("TOPLEFT", 0, -top - 5)
		end

		-- The key: the menu's own binding button, unseen over a rounded one.
		Row("Key", 0)
		local pill = Rounded(CreateFrame("Frame", nil, group), 10, FILL)
		pill:SetSize(120, 22)
		pill:SetPoint("TOPRIGHT", 0, 0)
		local word = kit.Label(pill, "GameFontNormalSmall", "")
		word:SetPoint("CENTER")
		local bind = kit.CreateKeybindButton(group, entry.action or ns.QUICK_WHEEL_ACTION, 1)
		bind:SetAllPoints(pill)
		bind:SetAlpha(0)
		hooksecurefunc(bind, "SetText", function(_, text)
			word:SetText(text)
			hubKey:SetText(KeyText(ns.QUICK_WHEEL_ACTION))
			local spot = spots[tonumber(ns.Setting("quickSlot_" .. entry.id)) or 0]
			if spot and entry.action then spot.key:SetText(KeyText(entry.action)) end
		end)
		keyPills[entry.id] = bind

		local top = 28
		for _, setting in ipairs(SETTINGS[entry.id] or {}) do
			if setting[1] == "slider" then
				local slider = kit.Slider(group, setting[2], setting[3], setting[4], setting[5], setting[6], setting[7])
				slider:SetPoint("TOPLEFT", 4, -top - 18)
				slider:SetWidth(PANEL_W - 40)
				top = top + 42
			else
				local key, choices = setting[2], setting[4]
				kit.RecordKey(content, key)
				Row(setting[3], top)
				local pick = Pill(group, 120, "", function()
					local now = 1
					for n, choice in ipairs(choices) do
						if choice.value == ns.Setting(key) then now = n end
					end
					ns.GetDB()[key] = choices[now % #choices + 1].value
					Draw()
				end)
				pick:SetPoint("TOPRIGHT", 0, -top)
				picks[#picks + 1] = { pill = pick, key = key, choices = choices }
				top = top + 28
			end
		end

		local make = Pill(group, 120, "Make macro", function()
			local ok, why = ns.MakeQuickMacro(entry.id)
			if not ok then ns.Print(("%s macro not made: %s"):format(entry.name, why)) end
			Draw()
		end)
		make:SetPoint("BOTTOMLEFT", 0, 28)
		make.entry = entry
		makers[#makers + 1] = make
		if byId[entry.id] then
			local move = Pill(group, 80, "Move", function()
				moving = entry.id
				Draw()
			end)
			move:SetPoint("BOTTOMRIGHT", 0, 28)
			local remove = Pill(group, PANEL_W - 28, "Remove", function()
				ns.RemoveQuickCam(entry.id)
				Select("wheel")
			end, RED)
			remove:SetPoint("BOTTOMLEFT", 0, 0)
		end
	end

	local adds = CreateFrame("Frame", nil, panel)
	adds:SetPoint("TOPLEFT", 14, -66)
	adds:SetSize(PANEL_W - 28, PANEL_H - 76)
	local addPills = {}
	for i, move in ipairs(MOVES) do
		addPills[i] = Pill(adds, PANEL_W - 28, move.name, function()
			ns.AddQuickCam(move.id, addAt)
			Select(move.id)
		end)
	end

	for _, move in ipairs(MOVES) do kit.RecordKey(content, "quickSlot_" .. move.id) end

	-- Everything as your settings say it now.
	function Draw()
		if not ns.db then return end
		local on = Spots()
		local gone, at = {}, 0
		for _, move in ipairs(MOVES) do
			if Removed(move.id) then gone[#gone + 1] = move end
		end
		if sel == "add" and #gone == 0 then sel = "wheel" end
		if byId[sel] and Removed(sel) then sel = "wheel" end
		for i, spot in ipairs(spots) do
			local move = on[i]
			spot.move = move
			-- (An empty spot: only while there is something to put on it.)
			spot:SetShown(move ~= nil or #gone > 0 or moving ~= nil or dragging ~= nil)
			spot.icon:SetShown(move ~= nil)
			spot.plus:SetShown(move == nil)
			spot.hole:SetShown(move == nil)
			if move then spot.icon:SetTexture(move.icon) end
			spot.name:SetText(move and move.name or "")
			spot.key:SetText(move and KeyText(move.action) or "")
			local marked = move and move.id == sel or (sel == "add" and addAt == i)
			local ring = marked and GOLD or EDGE
			spot.ring:SetVertexColor(ring[1], ring[2], ring[3])
		end
		local ring = sel == "wheel" and GOLD or EDGE
		hubRing:SetVertexColor(ring[1], ring[2], ring[3])
		hubKey:SetText(KeyText(ns.QUICK_WHEEL_ACTION))
		help:SetText(moving and ("Pick a spot for %s."):format(byId[moving].name)
			or "Click a cam to set it up. Right-click removes it. Drag to move it.")

		shelfName:SetShown(#gone > 0)
		for i, move in ipairs(MOVES) do
			local chip = chips[i]
			chip:SetShown(Removed(move.id))
			if chip:IsShown() then
				chip:ClearAllPoints()
				-- (Four a line.)
				chip:SetPoint("TOPLEFT", face, "BOTTOMLEFT", 58 + (at % 4) * 90, -math.floor(at / 4) * 26)
				at = at + 1
			end
		end
		local changed = false
		for _, move in ipairs(MOVES) do
			if (tonumber(ns.Setting("quickSlot_" .. move.id)) or 0) ~= DEFAULTS["quickSlot_" .. move.id] then changed = true end
		end
		reset:SetShown(changed)
		reset:ClearAllPoints()
		reset:SetPoint("TOPRIGHT", panel, "BOTTOMRIGHT", 0, -6)

		for id, group in pairs(groups) do group:SetShown(id == sel) end
		adds:SetShown(sel == "add")
		grab:SetShown(sel ~= "add")
		grabHint:SetShown(sel ~= "add")
		if sel == "add" then
			heading:SetText("Add a cam")
			about:SetText("Pick one for this spot.")
			local n = 0
			for i, move in ipairs(MOVES) do
				addPills[i]:SetShown(Removed(move.id))
				if Removed(move.id) then
					addPills[i]:SetPoint("TOPLEFT", 0, -n * 28)
					n = n + 1
				end
			end
		else
			for _, entry in ipairs(ICONS) do
				if entry.id == sel then
					heading:SetText(entry.name)
					grabIcon:SetTexture(entry.icon)
					about:SetText(entry.tip or "Hold its key, point at a cam and let go. Tap it to leave the wheel up.")
				end
			end
		end
		for _, pick in ipairs(picks) do
			for _, choice in ipairs(pick.choices) do
				if choice.value == ns.Setting(pick.key) then pick.pill.text:SetText(choice.text) end
			end
		end
		for _, make in ipairs(makers) do
			local made = HasMacro(make.entry)
			make.text:SetText(made and "Macro made" or "Make macro")
			make:SetEnabled(not made)
		end
		body:SetAlpha(ns.Setting("quickCams") and 1 or 0.4)
	end
	ns.quickCamsUI = { spots = spots, hub = hub, stopper = stopper, grab = grab, panel = panel, makers = makers, keys = keyPills,
		select = Select, draw = function() Draw() end } -- (Dev/QuickCamsTest.lua)

	kit.OnReset(content, function() Draw() end)
	canvas:SetScript("OnShow", kit.PageShown(function()
		moving, dragging = nil, nil
		ghost:Hide()
		kit.Refresh()
		kit.RefreshKeybinds()
		Draw()
		content:SetHeight(WHEEL_H + 160)
		kit.FitContentHeight(content)
	end, content))
	kit.RegisterSubpage(canvas, "Quick Cams", "Quick Cams")
end
end) -- (ns.Module "cameras")
