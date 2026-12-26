-- Cinematic: Quick Cams. One-off camera
-- moves on a key each, or all on one wheel: Spin, Look back, Zoom out,
-- Turnaround (id flyby), Hero shot, Reveal, Side view and
-- Portrait. Each is a small camera script played by
-- CameraScripts.lua (ns.PlayCameraScript), so nothing runs until a key is
-- pressed. Keys are CLICK bindings on this file's buttons, so the player
-- copy's Key Bindings list has none of them. For a controller (and anyone
-- else) each move and the wheel can also be a macro on an action bar.
-- Each move has a spot on the wheel, 1-8 clockwise from the top (0: removed,
-- and then its key and macro do nothing). Each move can have an emote, played
-- as the camera reaches its view. The page's wheel is drawn as the real one.
local ADDON_NAME, ns = ...

local DEFAULTS = {
	quickCams = true,
	quickSpinTime = 6, quickSpinWay = "left",
	quickBackSecs = 0.5, quickBackKey = "both",
	quickOutSecs = 1.5, quickOutYards = 39,
	quickHeroYards = 6, quickHeroOrbit = 12,
	quickRevealTime = 3, quickRevealFar = 20,
	quickSideWay = "right", quickSideSecs = 1, quickSideKey = "both",
	quickPortraitSecs = 1.5, quickPortraitYards = 5,
	-- The wheel left on your screen: off, how clear it rests (%), its size (% of
	-- the art's own), and where you put it (false: the left edge).
	quickHud = false, quickHudOpacity = 45, quickHudSize = 40, quickHudSpot = false,
}
local SPOTS = 8
local MOVES = {
	{ id = "spin", name = "Spin", tip = "One full turn around you.", button = "Spin",
		icon = "Interface\\Icons\\Spell_Nature_EarthBind" },
	{ id = "back", name = "Look back", tip = "Turns to see behind you, then returns.", button = "Back",
		keys = "quickBackKey", icon = "Interface\\Icons\\Ability_Whirlwind" },
	{ id = "flyby", name = "Turnaround", tip = "Slowly turns round, holds, then comes back.", button = "Flyby",
		icon = "Interface\\Icons\\Ability_Vanish" },
	{ id = "out", name = "Zoom out", tip = "Pulls far back, then returns.", button = "Out",
		icon = "Interface\\Icons\\INV_Misc_Spyglass_03" },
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
	DEFAULTS["quickEmote_" .. move.id] = "" -- (its token; "": none)
	move.action = "CLICK CinematicQuick" .. move.button .. ":LeftButton"
	byId[move.id] = move
end
-- What can be a macro: the moves, and the wheel.
local ICONS = {}
for i, move in ipairs(MOVES) do ICONS[i] = move end
ICONS[#ICONS + 1] = { id = "wheel", name = "Wheel", button = "Wheel", icon = "Interface\\Icons\\INV_Misc_Orb_01" }
ICONS[#ICONS + 1] = { id = "stop", name = "Stop", button = "Stop", icon = "Interface\\Icons\\Spell_ChargeNegative",
	action = "CLICK CinematicQuickStop:LeftButton", tip = "Stops the camera where it is." }
-- A cam's name as the player reads it (looked up as it's shown: the language comes after this file). Its macro keeps
-- the English one: a macro already on a bar is found by it.
local function Name(entry) return ns.L[entry.name] end
for key, value in pairs(DEFAULTS) do ns.DEFAULTS[key] = value end
ns.QUICK_CAMS = MOVES
ns.QUICK_WHEEL_ACTION = "CLICK CinematicQuickWheel:LeftButton"
ns.SetPageMaster({ "quickCams" }, "cameraModes")

ns.Module("cameras", function() -- (the rest of this file: only with Cameras loaded, Modules.lua)
local L = ns.L -- (looked up as it's shown: the language comes after this file)

local HOLD = 0.3   -- a key held this long was a peek: letting go returns
local HELD_MOST = 30 -- seconds a held key is believed (a release the game never sends)
-- Seconds each cam holds its view before it goes back by itself.
local HOLDS = { back = 2, side = 2, out = 2.5, flyby = 2, reveal = 1.5, portrait = 2.5 }
local CLOSEST = 5 -- yards: no cam comes closer than this
local TURNAROUND = 3.5 -- seconds each way (how far round: your fly-by's angle)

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
-- A cam's hold: never still, a slow turn on the way its last one went.
local function Drift(secs, way)
	return Step("rotate", { deg = ns.QUICK_DRIFT * secs, secs = secs, way = way, speedUp = "none", slowDown = "none" })
end
-- One after the other, beside whatever else runs together with them.
local function Then(...) return Step("repeat", { times = 1, steps = { ... } }) end

local Setting = function(key) return ns.Setting(key) end

-- The spots ----------------------------------------------------------------------

local function Removed(id) return (tonumber(Setting("quickSlot_" .. id)) or 0) == 0 end

-- The wheel as saved: spot number -> move. Two moves saved on one spot (a
-- profile put together by hand): the later one takes the first free spot.
local function Spots()
	-- (2026-12-21: Zoom out and Turnaround swapped places. A wheel saved with
	-- both on their old spots follows, once: dragged back since, it stays.)
	local db = ns.db
	if db and not db.quickOutSwapped then
		db.quickOutSwapped = true
		if db.quickSlot_out == 3 and db.quickSlot_flyby == 4 then db.quickSlot_out, db.quickSlot_flyby = 4, 3 end
	end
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

-- Emotes -------------------------------------------------------------------------

local EMOTES = { "WAVE", "BOW", "SALUTE", "CHEER", "POINT", "FLEX", "ROAR", "LAUGH", "DANCE", "KNEEL", "SIT" }
-- The ones that go on: stopped, or stood up from, as the cam ends (/dance and
-- /cower loop; the others hold a pose: engine rule retail.emote.loops).
local LASTS = { DANCE = "cancel", COWER = "cancel", SIT = "stand", SLEEP = "stand", LAYDOWN = "stand",
	LIE = "stand", KNEEL = "stand", LEAN = "stand", READ = "stand" }
local EMOTE_INDEX_MOST = 1000 -- (the game's numbering has gaps)

local function EmoteName(token)
	if not token or token == "" then return L["None"] end
	return token:sub(1, 1) .. token:sub(2):lower()
end

-- The token for what was typed ("/flirt", "flirt"), by the game's own emote
-- commands (nil: no such emote). Looked up only as you type one in.
local function TokenFor(text)
	local word = (text or ""):lower():match("^%s*/?(%S+)%s*$")
	if not word then return nil end
	for i = 1, EMOTE_INDEX_MOST do
		local token = _G["EMOTE" .. i .. "_TOKEN"]
		if token then
			if token:lower() == word then return token end
			for n = 1, 20 do
				local command = _G["EMOTE" .. i .. "_CMD" .. n]
				if not command then break end
				if command:lower() == "/" .. word then return token end
			end
		end
	end
	for _, token in ipairs(EMOTES) do
		if token:lower() == word then return token end
	end
	return nil
end
ns.QuickEmoteToken = TokenFor

local emoted -- the emote going that ends with its cam: { script, token, at }
function ns.QuickCamEnded(script)
	local done = emoted
	if not done or done.script ~= script then return end
	emoted = nil
	-- (You've moved since: that ended it.)
	if ns.playerMoving or (ns.movingSince or 0) > done.at then return end
	if LASTS[done.token] == "cancel" then
		if CancelEmote then pcall(CancelEmote) end
	else
		ns.CamEmote("STAND")
	end
end

-- Its emote, `after` seconds in (as the camera reaches its view): only if the
-- cam is still on its way there or holding. Beside the script, not a step of
-- it: a step would stop the camera meanwhile.
local function EmoteAfter(script, token, after)
	local function Do()
		if ns.PlayingCameraScript() ~= script or ns.CameraScriptState().phase ~= "steps" then return end
		if LASTS[token] then emoted = { script = script, token = token, at = GetTime() } end
		ns.CamEmote(token)
	end
	if after <= 0 then Do() else C_Timer.After(after, Do) end
end

-- The moves ----------------------------------------------------------------------

-- The move's steps from your settings now, how long its way back takes,
-- whether that way back zooms, and when it reaches its view (for its emote;
-- nil: at once).
local BUILD = {
	spin = function()
		return { Turn(360, Setting("quickSpinTime"), Setting("quickSpinWay")) }, 1, false
	end,
	back = function(held)
		local secs = Setting("quickBackSecs")
		return { Turn(180, secs, "left"), Drift(held or HOLDS.back, "left") }, secs, false, secs
	end,
	out = function()
		local secs = Setting("quickOutSecs")
		-- (Drifting from the start: the zoom eases out, never to a stop.)
		return { Together(Zoom(Setting("quickOutYards"), secs), Drift(secs + HOLDS.out, "left")) }, secs, true
	end,
	flyby = function()
		local way = math.random(2) == 1 and "left" or "right"
		return { Turn(ns.db.flyByAngle, TURNAROUND, way), Drift(HOLDS.flyby, way) }, TURNAROUND, false, TURNAROUND
	end,
	hero = function()
		-- (It comes in while it circles, and pulls back out before the circle is
		-- done: stopped first and pulled back standing still, it looked odd.)
		local orbit = Setting("quickHeroOrbit")
		local into = math.min(3, orbit / 2)
		local back = math.min(2.5, orbit - into)
		local here = GetCameraZoom and GetCameraZoom() or 0
		return { Together(Turn(360, orbit, "left"), Then(
			Together(Zoom(math.max(CLOSEST, Setting("quickHeroYards")), into), Step("tilt", { deg = 8, secs = into })),
			Step("wait", { secs = orbit - into - back }),
			Together(Zoom(here, back), Step("tilt", { deg = -8, secs = back })))) }, 1.5, true
	end,
	-- (Never zooms in: a fast zoom in slid on into first person, the user's
	-- log 2026-12-20 21:01:46. One pull out from wherever you are: a zoom of
	-- its own first stood still before the turn began, the user 2026-12-21.)
	reveal = function()
		local secs = Setting("quickRevealTime")
		local here = GetCameraZoom and GetCameraZoom() or 0
		return { Together(Zoom(math.max(Setting("quickRevealFar"), here), secs),
			Then(Turn(45, secs, "left"), Drift(HOLDS.reveal, "left"))) }, 1.5, true, secs
	end,
	side = function(held)
		local secs = Setting("quickSideSecs")
		local way = Setting("quickSideWay")
		return { Turn(90, secs, way), Drift(held or HOLDS.side, way) }, secs, false, secs
	end,
	-- (Half a turn from behind you: your face. From elsewhere, the far side of where you were.
	-- Lowered as it turns: from your usual height, looking down, a hat hid the face, run q7e99.)
	portrait = function()
		local secs = Setting("quickPortraitSecs")
		return { Together(Then(Turn(180, secs, "left"), Drift(HOLDS.portrait, "left")),
			Zoom(math.max(CLOSEST, Setting("quickPortraitYards")), secs),
			Step("tilt", { deg = 15, secs = secs })) }, secs, true, secs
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
	if id then return byId[id] and Name(byId[id]) end
	return ns.FlyByRunning() and Name(byId.flyby) or nil
end
ns.QuickCamRunning = Running

-- Stops it dead, the camera left where it is (sent back over a few seconds,
-- it looked as if Stop did nothing; the cam's own key or spot sends it back).
-- False: nothing was running.
local function Stop()
	if not ns.db or not ns.Setting("quickCams") then return false end
	if Playing() then
		ns.StopCameraScript()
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
	local steps, back, zooms, arrives = BUILD[move.id](held)
	local ok, why = ns.PlayCameraScript({ id = "quick_" .. move.id, name = Name(move), steps = steps,
		ending = { Step("putback", { secs = math.max(0.5, back), zoom = zooms and "yes" or "no" }) },
		rules = RULES, quick = true })
	if not ok then ns.Print(("%s: %s"):format(Name(move), tostring(why))) return end
	local token = Setting("quickEmote_" .. move.id)
	local script = ns.PlayingCameraScript()
	if script and type(token) == "string" and token ~= "" then EmoteAfter(script, token, arrives or 0) end
end

-- A cam for the Camera list's demo (CameraDemos.lua), with your settings: no emote (others would see it), and the Settings
-- window, open but invisible meanwhile, doesn't pause it. Gives its script and about how long it takes, or nil and why.
local DEMO_RULES = { window = "ignore", closed = "ignore" }
for key, action in pairs(RULES) do DEMO_RULES[key] = action end
function ns.QuickCamDemo(id)
	local move = byId[id]
	local steps, back, zooms, arrives = BUILD[id]()
	back = math.max(0.5, back)
	local ok, why = ns.PlayCameraScript({ id = "quick_" .. id, name = Name(move), steps = steps,
		ending = { Step("putback", { secs = back, zoom = zooms and "yes" or "no" }) }, rules = DEMO_RULES, quick = true }, true)
	if not ok then return nil, why end
	return ns.PlayingCameraScript(), (arrives or back) + (HOLDS[id] or 0) + back
end
function ns.QuickCamName(id) return Name(byId[id]) end

-- One cam at a time: another one playing (or on its way back), or a fly-by
-- turning, and a press does nothing.
local function Busy(id)
	local playing = Playing()
	if playing then return playing ~= id end
	return ns.FlyByTurning() and true or false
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
end
-- (Once the language is set: Key Bindings' names stay as they're written here.)
ns.OnLanguage(function()
	for _, move in ipairs(MOVES) do _G["BINDING_NAME_" .. move.action] = L["Quick cam: %s"]:format(Name(move)) end
	_G["BINDING_NAME_" .. ns.QUICK_WHEEL_ACTION] = L["Quick cam wheel"]
	_G["BINDING_NAME_CLICK CinematicQuickStop:LeftButton"] = L["Quick cam: %s"]:format(L["Stop"])
end)
KeyButton("CinematicQuickStop", function(down) if down then Stop() end end)

-- Rounded art of our own, for the wheel's Stop and the page (no sharp edges,
-- and Style may be off): a disc's quarters for the corners, three flat bands
-- between them.
local DISC = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\CdmDisc"
local BIG_DISC = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\ActionRoundMask"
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
-- (Our soft ring, its peak 0.7 of its half-width: round the icon at this size.)
local GLOW, GLOW_SIZE = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\ActionRoundProc", SIZE * 1.6
local wheel, face, label, sub, arc, heldSince, picked, armed
local slots, shown = {}, {}

local function Round(frame, texture)
	if not frame.CreateMaskTexture then return end
	local mask = frame:CreateMaskTexture()
	mask:SetAllPoints(texture)
	mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	texture:AddMaskTexture(mask)
end

-- The place in the direction (x, y) from the middle, y up.
local function Toward(x, y)
	local step = 360 / SEGMENTS
	return math.floor(((90 - math.deg(math.atan2(y, x))) % 360 + step / 2) / step) % SEGMENTS + 1
end

-- The move there (nil: an empty place).
local function SlotToward(x, y)
	local index = Toward(x, y)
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
-- cursor, on that button: a click, or the held key let go there, stops.
local STOP_LIVE = { fill = { 0.72, 0.15, 0.1 }, edge = { 1, 0.55, 0.42 }, mark = { 1, 0.95, 0.91 } }
local STOP_IDLE = { fill = { 0.165, 0.145, 0.13 }, edge = { 0.33, 0.29, 0.255 }, mark = { 0.435, 0.4, 0.357 } }
local stop, lastRunning, lastPicked, moved, lastTaken

local function Light(button, live)
	local look = live and STOP_LIVE or STOP_IDLE
	button.live = live
	button.disc:SetVertexColor(unpack(look.fill))
	button.ring:SetVertexColor(unpack(look.edge))
	Tint(button.mark, look.mark)
end

-- The big round Stop on a frame (the wheel's middle, and the page's).
local function StopArt(button)
	button:SetSize(96, 96)
	-- (That disc has a 3 px margin in 128: sized up to draw 96 and 88 across.)
	button.ring = Disc(button, "ARTWORK", 0, 101, STOP_IDLE.edge, BIG_DISC)
	button.ring:SetPoint("CENTER")
	button.disc = Disc(button, "ARTWORK", 1, 93, STOP_IDLE.fill, BIG_DISC)
	button.disc:SetPoint("CENTER")
	-- (The rounded square, on its own frame to draw over the discs.)
	local mark = CreateFrame("Frame", nil, button)
	mark:SetSize(36, 36)
	mark:SetPoint("CENTER")
	button.mark = Shape(mark, 0, 0, 10)
	Light(button, false)
	return button
end

-- The gold ring round the running cam's icon.
local function Glow(parent)
	local glow = parent:CreateTexture(nil, "BACKGROUND")
	glow:SetTexture(GLOW)
	glow:SetSize(GLOW_SIZE, GLOW_SIZE)
	glow:SetPoint("CENTER")
	glow:SetBlendMode("ADD")
	glow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
	glow:Hide()
	return glow
end

-- The game's highlight, at place index (or an icon-sized glow without its art).
local function MakeArc(parent)
	local made = parent:CreateTexture(nil, "BORDER")
	made.art = HasArt(PICK_ART)
	if made.art then
		made:SetAtlas(PICK_ART, true)
	else
		made:SetSize(SIZE * 1.6, SIZE * 1.6)
		made:SetColorTexture(1, 0.82, 0, 0.3)
		Round(parent, made)
	end
	made:Hide()
	return made
end

local function AimArc(made, parent, index)
	made:SetShown(index ~= nil)
	if not index then return end
	local angle = Angle(index)
	local x, y = ARC_RADIUS * math.cos(angle), ARC_RADIUS * math.sin(angle)
	if not made.art then x, y = ns.PadWheel.IconAt(GamePlace(index), FIT) end
	made:ClearAllPoints()
	made:SetPoint("CENTER", parent, "CENTER", x, y)
	if made.art then made:SetRotation(angle - math.rad(270)) end
end

-- The wheel's dark ring, the game's art (or a dark disc). Its width.
local function WheelBack(parent)
	local art = HasArt(BACK_ART)
	local across = art and ns.PadWheel.radius * 2 or (ARC_RADIUS + SIZE) * 2
	local back = parent:CreateTexture(nil, "BACKGROUND")
	if art then
		back:SetPoint("CENTER")
		back:SetAtlas(BACK_ART, true)
	else
		back:SetAllPoints()
		back:SetColorTexture(0, 0, 0, 0.6)
		Round(parent, back)
	end
	return across
end

-- While a cam runs it glows, and the others can't be picked: greyed.
local function Grey()
	local playing = Playing() or (ns.FlyByTurning() and "flyby")
	for i, slot in pairs(slots) do
		local off = shown[i] ~= nil and Busy(shown[i].id)
		slot.off = off
		slot.icon:SetDesaturated(off)
		slot:SetAlpha(off and 0.35 or 1)
		slot.glow:SetShown(shown[i] ~= nil and shown[i].id == playing)
	end
end

local function Middle()
	local running = Running() or false
	local taken = Playing() or (ns.FlyByTurning() and "flyby by hand") or false
	if taken ~= lastTaken then
		lastTaken = taken
		Grey()
	end
	if running == lastRunning and picked == lastPicked then return end
	lastRunning, lastPicked = running, picked
	label:SetText(picked and Name(shown[picked]) or "")
	sub:SetText(picked and L["let go"] or "")
	Light(stop, running and true or false)
	stop:SetShown(not picked)
end

local function OverStop()
	return stop.live and stop:IsShown() and stop:IsMouseOver() and true or false
end

local function Pick(index)
	if index and Busy(shown[index].id) then index = nil end -- (greyed)
	if picked == index then return end
	picked = index
	if index then moved = true end
	Middle()
	AimArc(arc, face, index)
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
	local across = WheelBack(face)
	face:SetSize(across, across) -- (held on screen by it: all of the art)
	face:SetClampedToScreen(true)
	arc = MakeArc(face)
	label = face:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	label:SetPoint("CENTER", 0, 8)
	label:SetWidth(DEAD_ZONE * 2 - 8)
	sub = face:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	sub:SetPoint("CENTER", 0, -14)
	stop = StopArt(CreateFrame("Frame", nil, face))
	stop:SetPoint("CENTER")
	stop:Hide()
	wheel.stop, wheel.slots = stop, slots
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

-- A move's round icon with its glow and name (the wheel's, and the screen's).
local function MakeSlot(parent)
	local slot = CreateFrame("Frame", nil, parent)
	slot:SetSize(SIZE, SIZE)
	slot.icon = slot:CreateTexture(nil, "ARTWORK")
	slot.icon:SetAllPoints()
	slot.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	Round(slot, slot.icon)
	slot.glow = Glow(slot)
	slot.name = slot:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	slot.name:SetSize(80, 40)
	return slot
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
			slot = MakeSlot(face)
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
			slot.name:SetText(Name(shown[i]))
		end
	end
	face:ClearAllPoints()
	if OnPad() then -- (no cursor to open round)
		face:SetPoint("CENTER", ns.ScreenFrame(), "CENTER")
	else
		local x, y = GetCursorPosition()
		local scale = UIParent:GetEffectiveScale()
		face:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
	end
	picked = nil
	arc:Hide()
	lastRunning, lastTaken = nil, nil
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
		if InCombatLockdown() then ns.Print(L["the quick cam wheel can't open in a fight"]) return end
		if Open() then heldSince = GetTime() end
	elseif heldSince then
		local held = GetTime() - heldSince
		heldSince = nil
		-- (Held and let go on the lit Stop stops: it opens under your cursor,
		-- and with the other cams greyed there's nothing to point at first.)
		if picked or (not OnPad() and (moved or held >= TAP) and OverStop()) then Choose(true)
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
	if InCombatLockdown() then ns.Print(L["the quick cam wheel can't open in a fight"]) return end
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
			if not _G.CreateMacro then return false, L["no macros on this client"] end
			if InCombatLockdown() then return false, L["not in a fight"] end
			local ok, index = pcall(_G.CreateMacro, entry.macro, entry.icon:match("[^\\]+$"), entry.body, false)
			if not ok or not index then return false, L["no free macro slot"] end
			return true
		end
	end
	return false, L["no such move"]
end

-- The macro on the cursor, to drop on a bar. False and why: not picked up.
function ns.PickupQuickMacro(id)
	if InCombatLockdown() then return false, L["not in a fight"] end
	local ok, why = ns.MakeQuickMacro(id)
	if not ok then return false, why end
	for _, entry in ipairs(ICONS) do
		if entry.id == id and _G.PickupMacro then
			_G.PickupMacro(entry.macro)
			return true
		end
	end
	return false, L["no macros on this client"]
end

-- The page (Camera > Quick Cams) ------------------------------------------------

local function Seconds(v) return (L["%.1f sec"]):format(v) end
local function Yards(v) return (L["%d yards"]):format(v) end
-- Each cam's own rows, made with the page (by then the language is known).
local function CamSettings()
	local WAYS = { { value = "left", text = L["Left"] }, { value = "right", text = L["Right"] } }
	local KEY_MODES = { { value = "both", text = L["Hold or tap"] }, { value = "tap", text = L["Tap only"] },
		{ value = "hold", text = L["Hold only"] } }
	return {
		spin = { { "slider", "quickSpinTime", L["Time"], 1, 10, 0.5, Seconds }, { "pick", "quickSpinWay", L["Direction"], WAYS } },
		back = { { "slider", "quickBackSecs", L["Time"], 0.5, 3, 0.5, Seconds }, { "pick", "quickBackKey", L["The key"], KEY_MODES } },
		out = { { "slider", "quickOutSecs", L["Time"], 0.5, 5, 0.5, Seconds },
			{ "slider", "quickOutYards", L["Distance"], 10, 39, 1, Yards } },
		flyby = {},
		hero = { { "slider", "quickHeroYards", L["Distance"], 5, 15, 1, Yards },
			{ "slider", "quickHeroOrbit", L["One circle"], 3, 20, 1, Seconds } },
		reveal = { { "slider", "quickRevealTime", L["Time"], 1, 10, 1, Seconds },
			{ "slider", "quickRevealFar", L["Distance"], 10, 39, 1, Yards } },
		side = { { "pick", "quickSideWay", L["Side"], WAYS }, { "slider", "quickSideSecs", L["Time"], 0.5, 3, 0.5, Seconds },
			{ "pick", "quickSideKey", L["The key"], KEY_MODES } },
		portrait = { { "slider", "quickPortraitSecs", L["Time"], 0.5, 5, 0.5, Seconds },
			{ "slider", "quickPortraitYards", L["Distance"], 5, 10, 1, Yards } },
	}
end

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

-- A text kept to its room, on one line: a longer translation ends in "...", never over what's beside it.
local function Keep(text, width)
	text:SetWidth(width)
	text:SetWordWrap(false)
end
local function Pill(parent, width, text, onClick, fill)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(width, 22)
	Rounded(button, 10, fill or FILL)
	button.text = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	button.text:SetPoint("CENTER")
	Keep(button.text, width - 4)
	button.text:SetText(text or "")
	button:SetScript("OnEnter", function(self) self.Colors(fill or FILL, GOLD) end)
	button:SetScript("OnLeave", function(self) self.Colors(fill or FILL, EDGE) end)
	button:SetScript("OnClick", onClick)
	return button
end

-- On your screen ------------------------------------------------------------------

-- The wheel left on the HUD: off until Show on screen is on. It rests at your
-- opacity, goes clear only while the mouse is on it (a running cam shows by its
-- glow and red Stop at that opacity: the player looks at the game), and a click on a
-- slice plays that cam (greyed in a fight: a fight stops a quick cam). Move
-- drags it and resizes it by its dot. Nothing runs while it's hidden; shown,
-- one loop reads the cursor (a few calls a frame) and the cam state four
-- times a second.
local HUD = { slots = {}, shown = {}, tick = 0 }
local HUD_TICK, HUD_FADE = 0.25, 4 -- (seconds between state reads; alpha per second)

local function HudScale() return math.max(0.25, math.min(1, (tonumber(Setting("quickHudSize")) or 40) / 100)) end
local function HudRest() return math.max(0, math.min(1, (tonumber(Setting("quickHudOpacity")) or 45) / 100)) end

-- Where it sits: the saved middle (screen units), else the left edge, mid height
-- (the top right is the minimap and the tracker).
local function HudPlace()
	local f, s = HUD.frame, HudScale()
	f:SetScale(s)
	f:ClearAllPoints()
	local spot = Setting("quickHudSpot")
	if type(spot) == "table" and tonumber(spot.x) and tonumber(spot.y) then
		f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", spot.x / s, spot.y / s)
	else
		f:SetPoint("LEFT", UIParent, "LEFT", 30 / s, 0)
	end
	HUD.handle:SetSize(26 / s, 26 / s)
end

local function HudSaveSpot()
	local f = HUD.frame
	local cx, cy = f:GetCenter()
	if not cx then return end
	local s = f:GetScale()
	ns.GetDB().quickHudSpot = { x = cx * s, y = cy * s }
end

-- Whether the cursor is on the ring, and which place it points at.
local function HudCursor()
	local f = HUD.frame
	local cx, cy = f:GetCenter()
	if not cx then return false end
	local x, y = GetCursorPosition()
	local scale = f:GetEffectiveScale()
	x, y = x / scale - cx, y / scale - cy
	local far = x * x + y * y
	if far > HUD.radius2 then return false end
	if far < DEAD_ZONE * DEAD_ZONE then return true end
	local index = Toward(x, y)
	return true, HUD.shown[index] and index or nil
end

-- The middle: the name pointed at, else Stop.
local function HudMiddle()
	local move = HUD.hot and HUD.shown[HUD.hot]
	HUD.name:SetText(move and Name(move) or "")
	HUD.hub:SetShown(not move)
end

-- The running cam glows and the others grey (all of them in a fight).
local function HudState()
	local f = HUD.frame
	if not f or not f:IsShown() then return end
	local fight = InCombatLockdown() and true or false
	local playing = Playing() or (ns.FlyByTurning() and "flyby") or false
	local running = Running() and true or false
	if fight == HUD.fight and playing == HUD.playing and running == HUD.running then return end
	HUD.fight, HUD.playing, HUD.running = fight, playing, running
	for i, slot in pairs(HUD.slots) do
		local move = HUD.shown[i]
		local off = fight or (move ~= nil and Busy(move.id))
		slot.icon:SetDesaturated(off)
		slot:SetAlpha(off and 0.35 or 1)
		slot.glow:SetShown(move ~= nil and move.id == playing)
	end
	Light(HUD.hub, running)
end

-- The moves on their spots.
local function HudLay()
	local f = HUD.frame
	wipe(HUD.shown)
	for spot, move in pairs(Spots()) do HUD.shown[spot] = move end
	for i = 1, SPOTS do
		local slot = HUD.slots[i]
		if not slot and HUD.shown[i] then
			slot = MakeSlot(f)
			slot.name:Hide() -- (the middle says it)
			HUD.slots[i] = slot
		end
		if slot then slot:SetShown(HUD.shown[i] ~= nil) end
		if HUD.shown[i] then
			slot:ClearAllPoints()
			slot:SetPoint("CENTER", f, "CENTER", ns.PadWheel.IconAt(GamePlace(i), FIT))
			slot.icon:SetTexture(HUD.shown[i].icon)
		end
	end
	HUD.hot, HUD.fight = nil, nil
	AimArc(HUD.arc, f, nil)
	HudMiddle()
	HudState()
end

-- The opacity it eases to: clear with the mouse on it, else the player's own.
-- (Or clear for good, while the pin key has it: Frames.lua, ns.PinIsOn.)
function HUD.Goal(inside) return (inside or ns.PinIsOn and ns.PinIsOn("quickhud")) and 1 or HudRest() end
-- The pin key (Keybinds, Frames) on the wheel: one press keeps it clear, another lets it go.
if ns.RegisterPin then
	ns.RegisterPin("quickhud", ns.L["Quick cams wheel"], function()
		local f = HUD.frame
		return f and f:IsShown() and f or nil
	end)
end

-- The mouse: the frame takes it while the Move button is placing (to drag) and while it shows at all (its
-- slices are clicked: OnMouseUp; B137 had left it off, so no click worked), the middle's Stop only while
-- it shows at all; at opacity 0 neither takes a click meant for what is under it (it eases up as the cursor
-- comes, so the next click lands). Asked only when it changes. (B137.)
local function HudMouse(alpha)
	local drag = HUD.placing and true or false
	local take = drag or alpha > 0
	if HUD.mouseDrag ~= take then
		HUD.mouseDrag = take
		HUD.frame:EnableMouse(take)
	end
	local stop = not drag and alpha > 0
	if HUD.mouseStop ~= stop then
		HUD.mouseStop = stop
		HUD.hub:EnableMouse(stop)
	end
end

local function HudTick(f, elapsed)
	if HUD.placing then
		if f:GetAlpha() ~= 1 then f:SetAlpha(1) end
		return
	end
	local inside, place = HudCursor()
	HUD.over = inside
	if place ~= HUD.hot then
		HUD.hot = place
		AimArc(HUD.arc, f, place)
		HudMiddle()
	end
	HUD.tick = HUD.tick + elapsed
	if HUD.tick >= HUD_TICK then
		HUD.tick = 0
		HudState()
	end
	-- (Eases to where it should be, and stops asking once it is.)
	local goal = HUD.Goal(inside)
	local alpha = f:GetAlpha()
	if alpha ~= goal then
		local step = elapsed * HUD_FADE
		alpha = math.abs(goal - alpha) <= step and goal or alpha + (goal > alpha and step or -step)
		f:SetAlpha(alpha)
	end
	HudMouse(alpha)
end

local function HudEndPlace()
	if not HUD.placing then return end
	HUD.placing = nil
	local f = HUD.frame
	f:SetFrameStrata("MEDIUM")
	HUD.edge:Hide()
	HUD.handle:Hide()
	HUD.bar:Hide()
	HudMouse(f:GetAlpha())
	ns.SetOnUpdate(HUD.handle, nil)
	HudSaveSpot()
	HudPlace()
end
ns.QuickHudEndPlace = HudEndPlace

-- The handle drags the ring's size: where the cursor is from the middle.
local function HudResize()
	local f = HUD.frame
	local cx, cy = f:GetCenter()
	if not cx then return end
	local x, y = GetCursorPosition()
	local e = f:GetEffectiveScale()
	local far = math.sqrt((x - cx * e) ^ 2 + (y - cy * e) ^ 2)
	local percent = far / (HUD.radius2 ^ 0.5) / UIParent:GetEffectiveScale() * 100
	percent = math.max(25, math.min(100, math.floor(percent / 5 + 0.5) * 5))
	if percent ~= tonumber(Setting("quickHudSize")) then
		ns.GetDB().quickHudSize = percent
		HudPlace()
	end
end

local function HudMake()
	local f = CreateFrame("Frame", "CinematicQuickHud", UIParent)
	HUD.frame = f
	f:SetFrameStrata("MEDIUM")
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	local across = WheelBack(f)
	f:SetSize(across, across)
	HUD.radius2 = (across / 2) ^ 2
	f:SetAlpha(HudRest())
	HUD.arc = MakeArc(f)
	-- (Placing: a soft gold ring round the art, the dot, and Done.)
	HUD.edge = f:CreateTexture(nil, "BACKGROUND", nil, -2)
	HUD.edge:SetTexture(GLOW)
	HUD.edge:SetSize(across / 0.7, across / 0.7)
	HUD.edge:SetPoint("CENTER")
	HUD.edge:SetBlendMode("ADD")
	HUD.edge:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
	HUD.edge:Hide()
	HUD.hub = StopArt(CreateFrame("Button", nil, f))
	HUD.hub:SetPoint("CENTER")
	HUD.hub:SetScript("OnClick", function() if not HUD.placing then Stop() end end)
	HUD.name = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	HUD.name:SetPoint("CENTER")
	HUD.name:SetWidth(DEAD_ZONE * 2 - 8)
	HUD.handle = CreateFrame("Button", nil, f)
	HUD.handle:SetFrameLevel(f:GetFrameLevel() + 5)
	HUD.handle:SetPoint("CENTER", f, "CENTER", across / 2 * 0.7071, -across / 2 * 0.7071)
	local dot = HUD.handle:CreateTexture(nil, "ARTWORK")
	dot:SetTexture(BIG_DISC)
	dot:SetAllPoints()
	dot:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
	HUD.handle:Hide()
	HUD.handle:SetScript("OnMouseDown", function(self)
		ns.SetOnUpdate(self, ns.Profiled("Quick cam hud size", HudResize), function() end)
	end)
	HUD.handle:SetScript("OnMouseUp", function(self)
		ns.SetOnUpdate(self, nil)
		HudSaveSpot()
		if ns.quickCamsUI and ns.quickCamsUI.refresh then ns.quickCamsUI.refresh() end
	end)
	HUD.bar = CreateFrame("Frame", nil, UIParent)
	HUD.bar:SetFrameStrata("FULLSCREEN_DIALOG")
	HUD.bar:SetSize(280, 50)
	HUD.bar:SetClampedToScreen(true)
	HUD.bar:SetPoint("BOTTOM", f, "TOP", 0, 6)
	local hint = HUD.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	hint:SetPoint("TOP")
	hint:SetText(L["Drag to move. Drag the dot to resize."])
	local done = Pill(HUD.bar, 70, L["Done"], HudEndPlace)
	done:SetPoint("BOTTOM")
	HUD.bar:Hide()

	f:SetScript("OnDragStart", function(self) if HUD.placing then self:StartMoving() end end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		if not HUD.placing then return end
		HudSaveSpot()
		HudPlace()
	end)
	f:SetScript("OnMouseUp", function(_, button)
		if HUD.placing then
			if button == "RightButton" then -- (back to the corner)
				ns.GetDB().quickHudSpot = false
				HudPlace()
				HudSaveSpot()
			end
			return
		end
		local move = button == "LeftButton" and HUD.hot and HUD.shown[HUD.hot]
		if not move or InCombatLockdown() then return end
		Press(move, true, "tap")
		HUD.tick = HUD_TICK -- (the glow, at the next tick)
	end)
	f:RegisterEvent("PLAYER_REGEN_DISABLED")
	f:RegisterEvent("PLAYER_REGEN_ENABLED")
	f:SetScript("OnEvent", HudState)
	ns.SetOnUpdate(f, ns.Profiled("Quick cam hud", HudTick), function()
		HUD.hot, HUD.over = nil, false
		AimArc(HUD.arc, f, nil)
	end)
end

-- Shows it as the settings say (or hides it), laid out as the wheel is now.
function ns.QuickHudApply()
	if not ns.db then return end
	local want = ns.Setting("quickCams") and ns.Setting("quickHud") and next((Spots())) ~= nil
	if not want then
		if HUD.frame then
			HudEndPlace()
			HUD.frame:Hide()
		end
		return
	end
	if not HUD.frame then HudMake() end
	HudPlace()
	HudLay()
	HUD.frame:Show()
end

-- Move: turns it on if it isn't, then drag it and size it.
function ns.QuickHudPlace()
	if not ns.db then return end
	ns.GetDB().quickHud = true
	ns.QuickHudApply()
	local f = HUD.frame
	if not f then return end
	if type(Setting("quickHudSpot")) ~= "table" then HudSaveSpot() end
	HUD.placing = true
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	HUD.hot = nil
	AimArc(HUD.arc, f, nil)
	HudMiddle()
	HUD.edge:Show()
	HUD.handle:Show()
	HUD.bar:Show()
	HudMouse(1)
end

ns.quickHud = HUD -- (Dev/QuickCamsTest.lua)

local hudBoot = CreateFrame("Frame")
hudBoot:RegisterEvent("PLAYER_ENTERING_WORLD")
hudBoot:SetScript("OnEvent", function() ns.QuickHudApply() end)

local PANEL_W, PANEL_H, WHEEL_H, CAM = 236, 350, 350, 40
local KEY_H = 28 -- (the wheel's key, under the wheel)
local SCALE = 0.75 -- (the page's wheel: the real one, smaller)

function ns.CreateQuickCamsPage(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Quick Cams"])
	title:SetPoint("TOPLEFT", 16, -16)
	local intro = kit.PageIntro(content, title, L["One-off camera moves on a key each, or all on one wheel."])
	local Draw
	kit.PageSwitch(content, "quickCams", L["Enable Page"], L["Turns the quick cams on or off."], intro,
		function() Draw() end)

	local body = CreateFrame("Frame", nil, content)
	body:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -10)
	local help = kit.Label(body, "GameFontDisableSmall", "")
	help:SetPoint("TOPLEFT", 0, 0)

	local face = CreateFrame("Frame", nil, body)
	face:SetScale(SCALE)
	face:SetPoint("TOPLEFT", 0, -20)
	local across = WheelBack(face)
	face:SetSize(across, across)
	-- The highlight on the picked place, and the one under the cursor.
	local pageArc, hoverArc = MakeArc(face), MakeArc(face)
	local marked, hovered, pressed
	body:SetSize(across * SCALE + 10 + PANEL_W, WHEEL_H + 50 + KEY_H)
	local panel = Rounded(CreateFrame("Frame", nil, body), 18, PANEL)
	panel:SetPoint("TOPLEFT", face, "TOPRIGHT", 10, 0)
	panel:SetSize(PANEL_W, PANEL_H)

	-- sel: a move's id, "wheel" or "add" (at: the empty spot clicked).
	-- moving: the move the Move button is placing. dragging: one being dragged.
	-- emoting: the panel lists emotes for sel.
	local sel, addAt, moving, dragging, emoting = MOVES[1].id, nil, nil, nil, false
	local function Select(id, at)
		if id == "stop" then id = "wheel" end -- (one panel for both)
		sel, addAt, moving, emoting = id, at, nil, false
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

	-- The middle: the wheel's Stop; here it opens the wheel's and Stop's keys.
	local hub = StopArt(CreateFrame("Button", nil, face))
	hub:SetPoint("CENTER")
	-- (Red while a cam runs: then it stops it, as the real wheel's does.)
	hub:SetScript("OnClick", function()
		if Running() then Stop() else Select("wheel") end
	end)

	local function KeyText(action)
		local key = GetBindingKey and GetBindingKey(action)
		if not key then return "" end
		return GetBindingText and GetBindingText(key) or key
	end

	-- The eight spots.
	local spots = {}

	-- The place whose slice of the ring is under the cursor, as the real wheel
	-- aims (nil: off the ring, or nothing to click there).
	local function Under()
		if not face:IsMouseOver() then return end
		local cx, cy = face:GetCenter()
		if not cx then return end
		local x, y = GetCursorPosition()
		local scale = face:GetEffectiveScale()
		x, y = x / scale - cx, y / scale - cy
		local far = x * x + y * y
		if far < DEAD_ZONE * DEAD_ZONE or far > across * across / 4 then return end
		local index = Toward(x, y)
		return spots[index]:IsShown() and index or nil
	end

	-- The picked place dims while the cursor points at another.
	local function Dim() pageArc:SetAlpha(hovered and hovered ~= marked and 0.4 or 1) end
	local function Hover(index)
		if index == hovered then return end
		hovered = index
		AimArc(hoverArc, face, index)
		Dim()
	end
	-- As the real wheel: the running cam glows, the others are greyed, the
	-- middle is Stop. Redrawn only as that changes (now: as the page is drawn).
	local taken
	local function State(now)
		local playing = Playing() or (ns.FlyByTurning() and "flyby") or false
		local running = Running() and true or false
		if not now and playing == taken and running == hub.live then return end
		taken = playing
		for _, spot in ipairs(spots) do
			local id = spot.move and spot.move.id
			local off = id and Busy(id) or false
			spot.icon:SetDesaturated(off)
			spot:SetAlpha(off and 0.35 or 1)
			spot.name:SetAlpha(off and 0.35 or 1)
			spot.glow:SetShown(id ~= nil and id == playing)
		end
		Light(hub, running)
		if not running and sel == "wheel" then hub.ring:SetVertexColor(GOLD[1], GOLD[2], GOLD[3]) end
	end
	ns.SetOnUpdate(face, ns.Profiled("Quick cam page wheel", function()
		Hover(Under())
		State()
	end), function() Hover(nil) end)
	face:SetScript("OnHide", function() pressed = nil Hover(nil) end)

	local function Drop(from)
		ghost:Hide()
		dragging = nil
		local to = Under()
		if to then ns.MoveQuickCam(from, to) end
		Select(from)
	end

	-- A whole slice is its spot: click, right-click and drag anywhere on it.
	face:EnableMouse(true)
	face:RegisterForDrag("LeftButton")
	face:SetScript("OnMouseDown", function() pressed = Under() end)
	face:SetScript("OnMouseUp", function(_, button)
		local i = pressed
		pressed = nil
		if i and i == Under() then spots[i]:GetScript("OnClick")(spots[i], button) end
	end)
	face:SetScript("OnDragStart", function()
		local spot = pressed and spots[pressed]
		pressed = nil -- (a drag is no click)
		if spot then spot:GetScript("OnDragStart")(spot) end
	end)
	face:SetScript("OnDragStop", function() if dragging then Drop(dragging) end end)
	for i = 1, SPOTS do
		local spot = CreateFrame("Button", nil, face)
		spot:SetSize(SIZE, SIZE)
		local place = GamePlace(i)
		local text = ns.PadWheel.text[place]
		spot:SetPoint("CENTER", face, "CENTER", ns.PadWheel.IconAt(place, FIT))
		spot.icon = spot:CreateTexture(nil, "ARTWORK")
		spot.icon:SetAllPoints()
		spot.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		Round(spot, spot.icon)
		spot.glow = Glow(spot)
		spot.hole = Disc(spot, "BORDER", 1, SIZE, FILL) -- (an empty spot)
		spot.hole:SetPoint("CENTER")
		spot.plus = kit.Label(spot, "GameFontNormalHuge", "+")
		spot.plus:SetPoint("CENTER")
		-- (Name and key on the face: they stand outside the icon's button.)
		spot.name = kit.Label(face, "GameFontNormalMed3", "")
		-- (East and west a touch farther: the page's words are bigger for their icons.)
		spot.name:SetPoint("CENTER", spot, "CENTER", text[2] == 0 and text[1] * 1.07 or text[1], text[2])
		spot.key = kit.Label(face, "GameFontHighlight", "")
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
				-- (Played as picked, to show it; the running one goes back.)
				if not Busy(self.move.id) then ns.QuickCam(self.move.id, true, true) end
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

	-- Under the wheel, centered on it: the Wheel and Stop icons to drag to a
	-- bar, then the wheel's key (seen whichever cam is picked; a click sets it).
	local under = CreateFrame("Frame", nil, body)
	under:SetPoint("TOP", body, "TOPLEFT", across * SCALE / 2, -(20 + across * SCALE + 6))
	under:SetSize(268, KEY_H) -- (28 + 8 + 28 + 14 + 62 + 8 + 120)
	local barIcons = {}
	for i, entry in ipairs({ ICONS[#ICONS - 1], ICONS[#ICONS] }) do
		local grab = CreateFrame("Button", nil, under)
		grab:SetSize(28, 28)
		grab:SetPoint("TOPLEFT", (i - 1) * 36, 3)
		local ring, icon = Portrait(grab, 24)
		ring:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
		icon:SetTexture(entry.icon)
		grab:RegisterForDrag("LeftButton")
		grab:SetScript("OnDragStart", function()
			local ok, why = ns.PickupQuickMacro(entry.id)
			if not ok then ns.Print((L["macro not made: %s"]):format(tostring(why))) end
			Draw()
		end)
		kit.Tooltip(grab, L["%s: drag to your action bar."]:format(Name(entry)))
		barIcons[entry.id] = grab
	end
	local wheelPill = Rounded(CreateFrame("Frame", nil, under), 10, FILL)
	wheelPill:SetSize(120, 22)
	wheelPill:SetPoint("TOPRIGHT", 0, 0)
	local wheelWord = kit.Label(wheelPill, "GameFontNormalSmall", "")
	wheelWord:SetPoint("CENTER")
	local wheelName = kit.Label(under, "GameFontHighlightSmall", L["Wheel key"])
	wheelName:SetWidth(62)
	wheelName:SetJustifyH("RIGHT")
	wheelName:SetPoint("RIGHT", wheelPill, "LEFT", -8, 0)
	local wheelKey = kit.CreateKeybindButton(under, ns.QUICK_WHEEL_ACTION, 1)
	wheelKey:SetAllPoints(wheelPill)
	wheelKey:SetAlpha(0)
	hooksecurefunc(wheelKey, "SetText", function(_, text)
		-- (The menu's own "Not bound", as words that say what a click does.)
		wheelWord:SetText(text == L["|cff808080Not bound|r"] and L["Set a key"] or text)
	end)

	-- Then the removed moves, and Reset.
	local shelfName = kit.Label(body, "GameFontDisableSmall", L["Removed:"])
	shelfName:SetPoint("TOPLEFT", face, "BOTTOMLEFT", 0, -6 - KEY_H)
	Keep(shelfName, 56)
	local chips = {}
	for i, move in ipairs(MOVES) do
		chips[i] = Pill(body, 84, "+ " .. Name(move), function()
			ns.AddQuickCam(move.id)
			Select(move.id)
		end)
	end
	local reset = Pill(body, 90, L["Reset wheel"], function()
		ns.ResetQuickCams()
		Select(MOVES[1].id)
	end)

	-- The panel: a group per move, one for the wheel, one for adding.
	local heading = kit.Label(panel, "GameFontNormalLarge", "")
	heading:SetPoint("TOPLEFT", 14, -12)
	Keep(heading, PANEL_W - 28)
	local about = kit.Label(panel, "GameFontDisableSmall", "")
	about:SetPoint("TOPLEFT", 14, -32)
	about:SetWidth(PANEL_W - 28)

	-- The icons you drag to a bar (the wheel's panel has Stop's beside it).
	local function Grab(x, id)
		local grab = CreateFrame("Button", nil, panel)
		grab:SetSize(40, 40)
		grab:SetPoint("TOPLEFT", x, -66)
		local ring, icon = Portrait(grab, 36)
		ring:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
		grab:RegisterForDrag("LeftButton")
		grab:SetScript("OnDragStart", function()
			local ok, why = ns.PickupQuickMacro(id or sel)
			if not ok then ns.Print((L["macro not made: %s"]):format(tostring(why))) end
			Draw()
		end)
		return grab, icon
	end
	local grab, grabIcon = Grab(14)
	local grabStop, grabStopIcon = Grab(62, "stop")
	grabStopIcon:SetTexture(ICONS[#ICONS].icon)
	local grabHint = kit.Label(panel, "GameFontDisableSmall", "")

	local groups, picks, emoteRows, keyPills, hudRows = {}, {}, {}, {}, {}
	local settings = CamSettings()
	for _, entry in ipairs(ICONS) do
		-- (Stop's key and macro are rows of the wheel's group, made just before.)
		local stops = entry.id == "stop"
		local group = stops and groups.wheel or CreateFrame("Frame", nil, panel)
		if not stops then
			group:SetPoint("TOPLEFT", 14, -114)
			group:SetSize(PANEL_W - 28, PANEL_H - 124)
		end
		groups[entry.id] = group
		local function Row(text, top)
			local name = kit.Label(group, "GameFontHighlightSmall", text)
			name:SetPoint("TOPLEFT", 0, -top - 5)
			Keep(name, PANEL_W - 28 - 120 - 6)
			return name
		end

		-- The key: the menu's own binding button, unseen over a rounded one.
		local keyTop = stops and 28 or 0
		Row(stops and L["Stop key"] or entry.id == "wheel" and L["Wheel key"] or L["Key"], keyTop)
		local pill = Rounded(CreateFrame("Frame", nil, group), 10, FILL)
		pill:SetSize(120, 22)
		pill:SetPoint("TOPRIGHT", 0, -keyTop)
		local word = kit.Label(pill, "GameFontNormalSmall", "")
		word:SetPoint("CENTER")
		local bind = kit.CreateKeybindButton(group, entry.action or ns.QUICK_WHEEL_ACTION, 1)
		bind:SetAllPoints(pill)
		bind:SetAlpha(0)
		hooksecurefunc(bind, "SetText", function(_, text)
			word:SetText(text)
			local spot = spots[tonumber(ns.Setting("quickSlot_" .. entry.id)) or 0]
			if spot and entry.action then spot.key:SetText(KeyText(entry.action)) end
		end)
		keyPills[entry.id] = bind

		local top = 28
		for _, setting in ipairs(settings[entry.id] or {}) do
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

		-- The wheel left on your screen (its group is the wheel's: this runs once, with Stop's rows).
		if stops then
			kit.RecordKey(content, "quickHud")
			Row(L["On screen"], 56)
			local shownPill = Pill(group, 120, "", function()
				ns.GetDB().quickHud = not ns.Setting("quickHud")
				Draw()
			end)
			shownPill:SetPoint("TOPRIGHT", 0, -56)
			hudRows.pill = shownPill
			local function Changed() ns.QuickHudApply() end
			hudRows.opacity = kit.Slider(group, "quickHudOpacity", L["Opacity"], 0, 100, 5, "%d%%", 1, Changed)
			hudRows.opacity:SetPoint("TOPLEFT", 4, -102)
			hudRows.opacity:SetWidth(PANEL_W - 40)
			hudRows.size = kit.Slider(group, "quickHudSize", L["Size"], 25, 100, 5, "%d%%", 1, Changed)
			hudRows.size:SetPoint("TOPLEFT", 4, -144)
			hudRows.size:SetWidth(PANEL_W - 40)
			hudRows.where = Row(L["Position"], 186)
			hudRows.move = Pill(group, 120, L["Move"], function() ns.QuickHudPlace() Draw() end)
			hudRows.move:SetPoint("TOPRIGHT", 0, -186)
		end

		if byId[entry.id] then
			Row(L["Emote"], top)
			local emote = Pill(group, 120, "", function()
				emoting = true
				Draw()
			end)
			emote:SetPoint("TOPRIGHT", 0, -top)
			emoteRows[#emoteRows + 1] = { pill = emote, id = entry.id }
			kit.RecordKey(content, "quickEmote_" .. entry.id)

			local move = Pill(group, 80, L["Move"], function()
				moving = entry.id
				Draw()
			end)
			move:SetPoint("BOTTOMRIGHT", 0, 28)
			local remove = Pill(group, PANEL_W - 28, L["Remove"], function()
				ns.RemoveQuickCam(entry.id)
				Select("wheel")
			end, RED)
			remove:SetPoint("BOTTOMLEFT", 0, 0)
		end
	end

	-- The emotes to pick from, and a box for any other by its command.
	local emotes = CreateFrame("Frame", nil, panel)
	emotes:SetPoint("TOPLEFT", 14, -66)
	emotes:SetSize(PANEL_W - 28, PANEL_H - 76)
	local function SetEmote(token)
		ns.GetDB()["quickEmote_" .. sel] = token
		emoting = false
		Draw()
	end
	local choices = { "" }
	for _, token in ipairs(EMOTES) do choices[#choices + 1] = token end
	local emotePills, half = {}, (PANEL_W - 36) / 2
	for n, token in ipairs(choices) do
		local one = Pill(emotes, half, EmoteName(token), function() SetEmote(token) end)
		one:SetPoint("TOPLEFT", ((n - 1) % 2) * (half + 8), -math.floor((n - 1) / 2) * 28)
		one.token = token
		emotePills[n] = one
	end
	local otherName = kit.Label(emotes, "GameFontHighlightSmall", L["Other: /"])
	otherName:SetPoint("TOPLEFT", 0, -6 * 28 - 9)
	local other = CreateFrame("EditBox", nil, emotes, "InputBoxTemplate")
	if ns.SkinEditBox then other = ns.SkinEditBox(other) end
	other:SetSize(PANEL_W - 100, 20)
	other:SetPoint("TOPRIGHT", 0, -6 * 28 - 4)
	other:SetAutoFocus(false)
	other:SetScript("OnEnterPressed", function(box)
		local token = TokenFor(box:GetText())
		box:ClearFocus()
		if token then
			box:SetText("")
			SetEmote(token)
		else
			ns.Print((L["no emote called %s"]):format(box:GetText()))
		end
	end)
	other:SetScript("OnEscapePressed", function(box) box:ClearFocus() end)

	local adds = CreateFrame("Frame", nil, panel)
	adds:SetPoint("TOPLEFT", 14, -66)
	adds:SetSize(PANEL_W - 28, PANEL_H - 76)
	local addPills = {}
	for i, move in ipairs(MOVES) do
		addPills[i] = Pill(adds, PANEL_W - 28, Name(move), function()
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
			spot.name:SetText(move and Name(move) or "")
			spot.key:SetText(move and KeyText(move.action) or "")
		end
		marked = nil
		for i = 1, SPOTS do
			if (on[i] and on[i].id == sel) or (sel == "add" and addAt == i) then marked = i end
		end
		AimArc(pageArc, face, marked)
		Dim()
		State(true)
		-- (Only while the Move button is placing one.)
		help:SetText(moving and (L["Pick a spot for %s."]):format(Name(byId[moving])) or "")

		shelfName:SetShown(#gone > 0)
		for i, move in ipairs(MOVES) do
			local chip = chips[i]
			chip:SetShown(Removed(move.id))
			if chip:IsShown() then
				chip:ClearAllPoints()
				-- (Four a line.)
				chip:SetPoint("TOPLEFT", body, "TOPLEFT", 58 + (at % 4) * 90, -(26 + KEY_H + across * SCALE + math.floor(at / 4) * 26))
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

		if not byId[sel] then emoting = false end
		for id, group in pairs(groups) do
			if id ~= "stop" then group:SetShown(id == sel and not emoting) end
		end
		adds:SetShown(sel == "add")
		emotes:SetShown(emoting)
		grab:SetShown(sel ~= "add" and not emoting)
		grabStop:SetShown(sel == "wheel")
		grabHint:SetShown(sel ~= "add" and not emoting)
		grabHint:ClearAllPoints()
		grabHint:SetPoint("LEFT", sel == "wheel" and grabStop or grab, "RIGHT", 8, 0)
		grabHint:SetWidth(sel == "wheel" and 120 or 168) -- (to the panel's edge; a longer one takes a second line)
		grabHint:SetText(sel == "wheel" and L["Drag to your bar"] or L["Drag to your action bar"])
		for _, row in ipairs(emoteRows) do row.pill.text:SetText(EmoteName(ns.Setting("quickEmote_" .. row.id))) end
		if emoting then
			heading:SetText(L["Emote: %s"]:format(Name(byId[sel])))
			about:SetText(L["Plays as the camera gets there."])
			local now = ns.Setting("quickEmote_" .. sel)
			for _, one in ipairs(emotePills) do
				one.text:SetText((one.token == now and "> %s <" or "%s"):format(EmoteName(one.token)))
			end
		elseif sel == "add" then
			heading:SetText(L["Add a cam"])
			about:SetText(L["Pick one for this spot."])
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
					heading:SetText(entry.id == "wheel" and L["Wheel and Stop"] or Name(entry))
					grabIcon:SetTexture(entry.icon)
					about:SetText(entry.tip and L[entry.tip] or L["Hold its key, point at a cam and let go. Tap it to leave the wheel up."])
				end
			end
		end
		for _, pick in ipairs(picks) do
			for _, choice in ipairs(pick.choices) do
				if choice.value == ns.Setting(pick.key) then pick.pill.text:SetText(choice.text) end
			end
		end
		body:SetAlpha(ns.Setting("quickCams") and 1 or 0.4)
		local hudOn = ns.Setting("quickHud") and true or false
		hudRows.pill.text:SetText(hudOn and L["Shown"] or L["Hidden"])
		-- (Only while it's on: nothing to set for a wheel that isn't there.)
		for _, part in ipairs({ hudRows.opacity, hudRows.size, hudRows.where, hudRows.move }) do part:SetShown(hudOn) end
		ns.QuickHudApply()
	end
	ns.quickCamsUI = { face = face, mark = pageArc, hover = hoverArc, spots = spots, hub = hub,grab = grab, panel = panel, keys = keyPills,
		emoteRows = emoteRows, emotes = emotePills, other = other, emoteList = emotes,
		select = Select, draw = function() Draw() end, selected = function() return sel end, -- (Dev/QuickCamsTest.lua)
		wheelKey = wheelKey, wheelWord = wheelWord, barIcons = barIcons, under = under,
		hud = hudRows, refresh = function() kit.Refresh() end }

	kit.OnReset(content, function() Draw() end)
	canvas:SetScript("OnShow", kit.PageShown(function()
		moving, dragging = nil, nil
		ghost:Hide()
		kit.Refresh()
		kit.RefreshKeybinds()
		Draw()
		content:SetHeight(WHEEL_H + 160 + KEY_H)
		kit.FitContentHeight(content)
	end, content))
	canvas:HookScript("OnHide", ns.QuickHudEndPlace) -- (Move ends with the page)
	kit.RegisterSubpage(canvas, "Quick Cams")
end
end) -- (ns.Module "cameras")
