-- Follow Turns (the Controls page's Follow Turns tab; the user, 2026-12-23: "add this
-- as a standalone feature", "the Follow tab is just one tab"): your view holds
-- while you turn with a key, then glides round behind your new facing: standing,
-- walking by hand, mounted, in a town, and during the Auto-run Cam and the RP Walk
-- Cam (the user, 2026-12-25: their own Follow your turns switches and Waits went;
-- a player with this off has no glide there now, their setting stays).
--   While any other camera of ours has the view, this feature stays out.
--   The tab (ships off, nothing runs till its switch is turned on): its switch; a picture of the view with one
--   slider under it, Smoothness (it plays a 180 as you let go of it); one Show in row (Always ticked, no rule);
--   Moving. Mock: Tools/follow-turns-smooth-mock.html. Smoothness is followAnySpeed, shown as the seconds a 180
--   takes to come round: the same saved number as the Speed it replaced (2026-12-24), so nobody's feel moved.
--   Wait, Follow while turning, Drift back and the two Quicker switches lost their controls that day: a value a
--   player saved still counts, and Reset page puts it back to the default.
--   (A Recenter key was tried and removed 2026-12-24: after a mouse turn the
--   angle is unknown, so it could not glide; the game's follow swing does nothing standing still.)
--   The glide itself is CameraFollower.lua's (one follower, a spring; since 2026-12-24).
-- Cost: ns.FollowAnywhereOn runs only while a turn key is down or the view is
-- still gliding (CameraFollower.lua asks), the row read at most 4 times a second
-- (rules aren't cheap). The picture's refresh runs only while the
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
DEFAULTS.followAnyCorners = true  -- ...quicker the bigger the turn (on: the user, 2026-12-24; the tab ships off, so no saved value to keep)
DEFAULTS.followAnySteer = true   -- ...quicker while steering a lot (several turns in a row)

DEFAULTS.followAnyChase = 30     -- ...degrees off at which the view follows with the key still down (0 = Off: it holds till you stop; the user, 2026-12-24: 30. Nobody has it yet: no saved value to keep)

DEFAULTS.followAnyDrift = 3      -- ...seconds after a fight before a view it left off behind you drifts back (0 = Off; the user, 2026-12-24: on. Nobody has it yet)

DEFAULTS.followMoveOn = true      -- ...Follow while moving (the game's own follow swings the view behind you while you move; needs Camera Following Style on Never adjust camera. Nobody has it yet)
DEFAULTS.followMoveRespect = true -- ...Respect Blizzard setting (the user, 2026-12-24: on): your Camera Following Style stays; off lets CineMode hold Never adjust camera

DEFAULTS.followMoveHold = true    -- ...Camera comes back: a view you drag while running comes back When you stop (the user, 2026-12-27: "make this default. even for existing players": new, so nobody has a saved value) or Right away (false)
DEFAULTS.followMoveKeys = true    -- ...and over it, When you turn: a view you drag stays till you turn with a key (the user, 2026-12-28: on by default, existing players too; Right away, followMoveHold off, wins)

ns.CINE_SHOW_SETTING[ns.FOLLOW_TURNS_ROW] = "followAnyAlways"

-- Real values (the user, 2026-12-24: "make them their actual values"): Wait in seconds, Speed in degrees per second.
-- (Saved before that: Wait -5..5 steps, Speed -5..5 steps. A Wait under 0 reads as 0, a Speed under the least as the
-- default, so a stale number never makes a stuck or a crawling view.)
local WAIT_MIN, WAIT_MAX = 0, 5
local SPEED_MIN, SPEED_MAX, SPEED_DEFAULT = 10, 120, 40
local SMOOTH_MIN, SMOOTH_MAX, SMOOTH_STEP = 0.7, 4, 0.1 -- (Smoothness, in seconds: Speeds 70 to about 17)
local CHASE_MIN, CHASE_MAX = 5, 180 -- (Follow while turning: 0 is Off)
local DRIFT_MAX = 10 -- (Drift back: 0 is Off)

ns.Module("cameras", function() -- (the rest of this file: only with Cameras loaded, Modules.lua)
local L = ns.L

-- The glide's numbers.
function ns.FollowTurnsSpeed()
	local db = ns.db
	local v = tonumber(db and db.followAnySpeed) or SPEED_DEFAULT
	if v < SPEED_MIN then v = SPEED_DEFAULT end
	return math.min(v, SPEED_MAX) / SPEED_DEFAULT -- (the glide's own numbers are for the default: a multiple of them)
end
-- Smoothness, the Speed as the page shows it: seconds (CameraFollower.lua). A Speed saved past the slider's ends
-- reads as the seconds it really takes, and stays till the slider is moved.
local function Smoothness() return ns.FollowTurnsSeconds(ns.FollowTurnsSpeed()) end
local function SetSmoothness(seconds)
	local speed = SPEED_DEFAULT
	-- (The default's own seconds, 1.5: the default itself, not a hair off it.)
	if math.abs(seconds - ns.FollowTurnsSeconds(1)) >= SMOOTH_STEP / 2 then
		speed = ns.FollowTurnsSpeedFor(seconds, SPEED_MIN / SPEED_DEFAULT, SPEED_MAX / SPEED_DEFAULT) * SPEED_DEFAULT
	end
	ns.GetDB().followAnySpeed = speed
end
ns.FollowTurnsSmoothness, ns.SetFollowTurnsSmoothness = Smoothness, SetSmoothness -- (the tests)
function ns.FollowTurnsSteer()
	local db = ns.db
	return not db or db.followAnySteer ~= false
end
function ns.FollowTurnsCorners()
	local db = ns.db
	return not db or db.followAnyCorners ~= false
end
-- Seconds the view holds after you stop turning, Anywhere.
function ns.FollowAnywhereWait()
	local db = ns.db
	return math.min(math.max(tonumber(db and db.followAnyWait) or 0, WAIT_MIN), WAIT_MAX)
end
-- Degrees off behind you at which the view starts following while the key is still down, Anywhere
-- (0: Off, it holds till you stop turning). Only the number: the tab's switch and row are asked by FollowAnywhereOn.
function ns.FollowTurnsChase()
	local db = ns.db
	local v = tonumber(db and db.followAnyChase) or DEFAULTS.followAnyChase
	if v <= 0 then return 0 end
	return math.min(math.max(v, CHASE_MIN), CHASE_MAX)
end
-- Seconds after a fight before the view it left off behind you drifts back (0: Off, it stays). Read once a fight.
function ns.FollowTurnsDrift()
	local db = ns.db
	local v = tonumber(db and db.followAnyDrift) or DEFAULTS.followAnyDrift
	return math.min(math.max(v, 0), DRIFT_MAX)
end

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

-- Follow while moving, from the tab, its switches and the game's Camera Following Style (the user,
-- 2026-12-24: it can't work unless that is Never adjust camera: the player's, or ours held in CineMode
-- when Respect Blizzard setting is off). "off" the tab is off; "idle" Follow while moving is off;
-- "blocked" another style with Respect on (nothing runs: the message on the tab says so); "works" it may run.
-- One read of the setting; asked about 10 times a second at most (Camera.lua's MoveFollowCheck), with the tab off one compare.
-- page: the tab's own reading (the window opens out of CineMode: as its greying, not asking Allow outside CineMode).
-- Your own Camera Following Style, also while one of ours is held over it (this feature's, a glide's, a flight's).
function ns.YourFollowStyle()
	local saved = ns.db and ns.db.savedCVars
	return tostring(saved and saved.cameraSmoothStyle or GetCVar("cameraSmoothStyle"))
end
function ns.FollowMovingState(page)
	local db = ns.db
	local Ask = page and ns.PageSetting or ns.Setting
	if not db or db[TAB_KEY] == false or Ask(TAB_KEY) == false or Ask("cameraControls") == false then
		return "off"
	end
	if db.followMoveOn == false then return "idle" end
	if db.followMoveRespect ~= false and ns.YourFollowStyle() ~= "0" then return "blocked" end
	return "works"
end

-- What the chip says: who is driving the view now (a word, nil for Off).
local function Status()
	local db = ns.db
	if not db or db[TAB_KEY] == false or ns.Setting("cameraControls") == false then return "off" end
	if ns.FollowTurnsStaysOut() then return "other" end
	return ns.FollowAnywhereOn() and "follow" or "idle"
end

-- Where the view is now, from behind you (degrees, left positive).
local function PreviewOffset(state)
	if state == "off" or state == "idle" then return 0 end
	return ns.GetTurnOffset and ns.GetTurnOffset() or 0
end

local DISC = ns.HELP_DISC

-- The tab (ShoulderCam.lua's page builds it in its tab's host), as the Controls page's others (ControlsPage.lua,
-- 2026-12-25, the user: "feels odd to not have one when the rest do"): a picture, then its lines in two cards.
function ns.BuildFollowTurnsTab(host, kit)
	if not ns.ControlsView then return end
	local page = ns.controlsPage
	local function On() return ns.PageSetting(TAB_KEY) and true or false end
	local PaintStyle -- (the style line's color, once it's made: the lines paint theirs grey)
	local P = ns.CardPage(kit, page.canvas, host, { key = TAB_KEY, tab = page.content,
		paint = function() if PaintStyle then PaintStyle() end end })

	-- The picture: you from behind, the place all round you. You turn, the view holds, then it comes round behind you
	-- (the forest goes by). The chip says who has the view. The arrow keys say it's keyboard turning: left and right
	-- light while they turn you, up and down never do. (Seen from above, a gold and a blue dot, till 2026-12-25.)
	local PER_DEGREE = ns.ControlsRound / 360
	local view, Demo, DemoOver
	P.Picture({ height = ns.ControlsHeight, scene = "forest", key = "controls_followturns", name = L["Follow Turns"],
		tip = L["The camera holds still while you turn with a key, then glides back behind you."],
		seconds = function() return 30 end, -- (its own end comes first)
		draw = function(_, t)
			if t then return Demo and Demo() end
			if DemoOver then DemoOver() end
		end,
		made = function(picture)
			view = ns.ControlsView(picture)
			view.You(0, 0, 128)
		end })
	local picture = P.pictureFrame
	local chip = ns.ControlsChip(picture)
	local hero = CreateFrame("Frame", nil, picture) -- (what runs it)
	hero:SetAllPoints()

	local keys = CreateFrame("Frame", nil, hero)
	keys:SetSize(96, 63)
	keys:SetPoint("BOTTOMRIGHT", hero, "BOTTOMRIGHT", -14, 14)
	keys:SetFrameLevel(picture.fx:GetFrameLevel() + 30)
	local KEY, KEY_EDGE, KEY_ARROW = { 0.15, 0.15, 0.16 }, { 0.35, 0.35, 0.37 }, { 0.72, 0.72, 0.74 }
	local REST, REST_EDGE, REST_ARROW = { 0.125, 0.125, 0.135 }, { 0.24, 0.24, 0.26 }, { 0.4, 0.4, 0.42 }
	local LIT, LIT_EDGE, LIT_ARROW = { 0.29, 0.24, 0.05 }, { 1, 0.82, 0 }, { 1, 0.82, 0 }
	local function Key(x, y, turn, fill, edge, tint)
		local key = CreateFrame("Frame", nil, keys)
		key:SetSize(30, 30)
		key:SetPoint("TOPLEFT", keys, "TOPLEFT", x, y)
		ns.CardBox(key, fill, edge, 7)
		local arrow = key:CreateTexture(nil, "ARTWORK")
		arrow:SetTexture((DISC:gsub("HelpDisc$", "ListArrow"))) -- (the left list's arrow, its gold taken out)
		arrow:SetDesaturated(true)
		arrow:SetSize(20, 20)
		arrow:SetPoint("CENTER")
		arrow:SetRotation(turn)
		arrow:SetVertexColor(tint[1], tint[2], tint[3])
		key.arrow, key.lit = arrow, false
		return key
	end
	local keyLeft = Key(0, -33, math.pi, KEY, KEY_EDGE, KEY_ARROW)
	local keyRight = Key(66, -33, 0, KEY, KEY_EDGE, KEY_ARROW)
	Key(33, 0, math.pi / 2, REST, REST_EDGE, REST_ARROW)
	Key(33, -33, -math.pi / 2, REST, REST_EDGE, REST_ARROW)
	local function Light(key, lit)
		if key.lit == lit then return end
		key.lit = lit
		ns.CardBox(key, lit and LIT or KEY, lit and LIT_EDGE or KEY_EDGE, 7)
		local tint = lit and LIT_ARROW or KEY_ARROW
		key.arrow:SetVertexColor(tint[1], tint[2], tint[3])
	end

	local WORDS = { off = L["Off"], idle = L["Idle"], follow = L["Following"], other = L["Another camera in charge"] }
	local shown, shownOff, shownYou = nil, nil, nil
	-- you: which way you look in the picture (degrees, left positive, 0 as it opens); off: the view from behind you, the same way.
	local function Paint(state, off, you)
		if state ~= shown then
			shown = state
			chip.Say(WORDS[state])
			local dim = state == "off" and 0.45 or 1
			keys:SetAlpha(dim)
			picture.fx:SetAlpha(dim)
		end
		off, you = math.floor(off * 2 + 0.5) / 2, math.floor(you * 2 + 0.5) / 2 -- (half degrees: nothing moves for less)
		if off == shownOff and you == shownYou then return end
		if off ~= shownOff then view.you:SetFacing(math.pi - math.rad(off)) end -- (your back while it's behind you)
		shownOff, shownYou = off, you
		view.Put(-(you + off) * PER_DEGREE, 0)
	end
	-- The turns it plays: opened (or the tab's switch turned on), a corner left, then one right, so both keys show and you
	-- end as you began; Smoothness let go, a 180 at the new setting, the other way each time. Else it's your own view.
	-- to: which way you look once the turn is done. again: the corner right is still to come, rest: how
	-- long the view has been all but home before it. wait: seconds before a turn.
	local play = { off = 0, v = 0, left = 0, way = -1, to = 0, wait = 0, rest = 0, again = false, corners = false, wanted = false, on = false }
	local you, facing = 0, nil -- (your own turns, from ns.FacingDegrees: added on to where the picture looks)
	local function Turn(way, degrees, wait)
		play.way, play.left, play.to, play.wait, play.on = way, degrees, you + way * degrees, wait, true
	end
	local function Stop()
		if play.on then you = play.corners and 0 or play.to end -- (cut short: as it would have ended, never at an odd angle)
		play.on, play.again, play.corners, facing = false, false, false, nil
	end
	local function Corners()
		you, play.off, play.v, play.rest, play.again, play.corners = 0, 0, 0, 0, true, true
		Turn(1, 90, 0.5)
	end
	-- (The eye: the same two turns again; the still picture asked for mid-way ends them.)
	local eyed = false
	function Demo()
		if not eyed then
			eyed = true
			Corners()
		end
		return not play.on
	end
	function DemoOver()
		if not eyed then return end
		eyed = false
		Stop()
	end
	-- A frame of it.
	local function Play(elapsed)
		elapsed = math.min(elapsed, 0.1)
		if play.wait > 0 then
			play.wait = play.wait - elapsed
			return
		end
		local turning = play.left > 0
		local done = ns.FollowTurnsTry(play, elapsed, ns.FollowTurnsSpeed())
		you = play.to - play.way * play.left
		Light(keyLeft, turning and play.way > 0)
		Light(keyRight, turning and play.way < 0)
		Paint(shown, play.off, you)
		if play.again then -- (the corner right: a moment after the view is all but home, its last bit still gliding)
			if not turning and math.abs(play.off) < 2 then play.rest = play.rest + elapsed end
			if play.rest >= 0.6 then
				play.again = false
				Turn(-1, 90, 0)
			end
		elseif done then
			Stop()
		end
	end
	-- Only while the tab is on screen: a hidden frame's OnUpdate doesn't run. At rest ten looks a second; every frame while
	-- a turn plays, a turn key of yours is down or the view is off behind you (one facing read, the follower's angle).
	local since, state, wasOn = 0, nil, false
	hero:SetScript("OnUpdate", function(_, elapsed)
		local left, right = ns.TurnKeysDown()
		if play.wanted and not IsMouseButtonDown("LeftButton") then
			play.wanted = false
			if On() then
				play.off, play.v = 0, 0
				Turn(-play.way, 180, 0.15)
			end
		end
		if play.on then
			if left or right or not On() then Stop() else return Play(elapsed) end -- (your own turn takes over)
		end
		since = since + elapsed
		local moving = left or right or shownOff ~= 0
		if since < 0.1 and not moving then return end
		if since >= 0.1 then
			since, state = 0, Status()
			local on = On() and state ~= "off"
			if on and not wasOn then
				wasOn = true
				Paint(state, 0, 0)
				return Corners()
			end
			wasOn = on
		end
		local now = ns.FacingDegrees()
		if now and facing then you = (you + (now - facing + 180) % 360 - 180) % 360 end
		facing = now
		Light(keyLeft, left and state ~= "off" or false)
		Light(keyRight, right and state ~= "off" or false)
		Paint(state, PreviewOffset(state), you)
	end)
	hero:SetScript("OnShow", function()
		Stop()
		since, play.wanted, you, wasOn = 1, false, 0, false
		shownOff = nil -- (the model faces as it's set again)
	end)
	state = Status()
	Paint(state, PreviewOffset(state), 0)

	-- Follow while moving needs the game's Camera Following Style on Never adjust camera (or Respect
	-- Blizzard setting off, which lets CineMode hold that): the first line says so when it can't.
	-- (The Respect switch was in a card with it till 2026-12-24, the user: moved down to Moving, all it matters for.)
	local card = P.Card()
	local warn = CreateFrame("Frame", nil, card.frame)
	local warnBox = CreateFrame("Frame", nil, warn)
	warnBox:SetPoint("TOPLEFT", warn, "TOPLEFT", 6, -4)
	warnBox:SetWidth(ns.CARD_WIDTH - 20)
	ns.CardBox(warnBox, { 0.17, 0.09, 0.075 }, { 0.48, 0.2, 0.15, 0.9 }, 8)
	local warnText = kit.Label(warnBox, "GameFontHighlightSmall", L["Follow while moving can't work. Set Camera Following Style to Never adjust camera in the game's options, or turn off Respect Blizzard setting."])
	warnText:SetTextColor(1, 0.71, 0.64)
	warnText:SetPoint("TOPLEFT", warnBox, "TOPLEFT", 10, -8)
	warnText:SetWidth(ns.CARD_WIDTH - 40)
	warnText:SetJustifyH("LEFT")
	warnText.searchSkip = true
	function warn.when() return ns.FollowMovingState(true) == "blocked" end
	function warn.fit()
		local h = math.ceil(warnText:GetStringHeight()) + 16
		warnBox:SetHeight(h)
		return h + 10
	end
	card:Part(warn)

	local smooth = card:Line(L["Smoothness"], { slider = { key = "followAnySpeed", get = Smoothness, set = SetSmoothness,
		min = SMOOTH_MIN, max = SMOOTH_MAX, step = SMOOTH_STEP,
		fmt = function(value) return L["%.1f sec"]:format(value) end,
		tip = L["Seconds the view takes to come round behind you after a 180. More is softer."],
		changed = function()
			Stop()
			play.wanted = true
		end } }).slider
	kit.GreyUnless(smooth, On)
	-- (Reset page: the Speed it saves, and the settings that had a control here till 2026-12-24.)
	for _, key in ipairs({ "followAnySpeed", "followAnyWait", "followAnyChase", "followAnyDrift", "followAnyCorners",
		"followAnySteer" }) do
		kit.RecordKey(host, key)
	end
	-- Show in: the real table (its Combat and Location rules edit as everywhere).
	local showRow = card:ShowIn({ opts = { anyFight = true }, layout = ns.GRID_PLACE_COMBAT_EDIT_LAYOUT,
		{ key = ns.FOLLOW_TURNS_ROW, label = L["Follow Turns"], shownAs = L["Show in"], alwaysKey = "followAnyAlways",
			alwaysOn = function() return ns.GetDB().followAnyAlways end,
			setAlways = function(value) ns.GetDB().followAnyAlways = value ns.FollowTurnsAsk() end,
			alwaysTip = L["Follows your turns everywhere no other camera of ours is in charge, so the other columns don't matter."],
			apply = ns.FollowTurnsAsk,
			tip = L["Where the view follows your turns, during the Auto-run Cam and the RP Walk Cam too."] },
	}, "Shoulder Cam")

	-- Follow while moving, and the game's Camera Following Style as it is now (read only; green where it works,
	-- yellow while this switch is off, red where it can't).
	local moving = P.Card({ gap = 12 })
	-- (blocked: true while another setting greys this switch too.)
	local function SwitchLine(key, label, tip, blocked)
		local row = moving:Line(label, { switch = { key = key, tip = tip } })
		kit.GreyUnless(row.switch, function() return On() and not blocked() end)
		return { slot = row, switch = row.switch }
	end
	local follow = SwitchLine("followMoveOn", L["Follow while moving"],
		L["The game's own camera follow swings the view behind you while you move."],
		function() return ns.FollowMovingState(true) == "blocked" end)
	-- (Mock: Tools/follow-turns-hold-mock.src.html, look A. A wait in seconds can't be done: rule forever.camera.follow-swings-after-drag.)
	local back = moving:Line(L["Camera comes back"], { picks = { key = "followMoveHold",
		get = function()
			local db = ns.db
			return not db.followMoveHold and "now" or db.followMoveKeys and "turn" or "stop"
		end,
		set = function(value)
			local db = ns.GetDB()
			db.followMoveHold, db.followMoveKeys = value ~= "now", value ~= "stop"
		end, choices = {
		{ "now", L["Right away"], L["The view swings back behind you as soon as you let go of the mouse."] },
		{ "stop", L["When you stop"], L["The view stays where you put it until you stop, then swings back behind you as you set off again."] },
		{ "turn", L["When you turn"], L["The view stays where you put it until you turn with a key, then swings back behind you as you set off."] },
	} } })
	kit.RecordKey(host, "followMoveKeys") -- (Reset page)
	kit.GreyUnless(back.picks, function(db)
		return On() and db.followMoveOn ~= false and ns.FollowMovingState(true) ~= "blocked"
	end)
	local STYLE_WORDS = { ["0"] = _G.CAMERA_NEVER or "Never adjust camera", ["1"] = _G.CAMERA_SMART or "Only horizontal when moving",
		["2"] = _G.CAMERA_ALWAYS or "Always adjust camera", ["4"] = _G.CAMERA_SMARTER or "Only when moving" }
	local TONES = { works = { 0.25, 0.88, 0.25 }, blocked = { 1, 0.38, 0.25 }, idle = { 1, 0.82, 0 }, off = { 1, 0.82, 0 } }
	local style = moving:Line(L["Camera Following Style"], { value = function()
		return STYLE_WORDS[ns.YourFollowStyle()] or L["Custom"]
	end })
	local styleTip = CreateFrame("Frame", nil, style)
	styleTip:SetAllPoints()
	styleTip:EnableMouse(true)
	kit.Tooltip(styleTip, L["Your Camera Following Style in the game's options. Follow while moving needs Never adjust camera."])
	function PaintStyle()
		local tone = TONES[ns.FollowMovingState(true)]
		style.value:SetTextColor(tone[1], tone[2], tone[3])
	end
	local respect = SwitchLine("followMoveRespect", L["Respect Blizzard setting"],
		L["Keeps your Camera Following Style as it is. Off lets Cinematic change it while Follow while moving is on."],
		function() return ns.YourFollowStyle() == "0" end)
	host:HookScript("OnShow", P.Layout)
	P.Done("Follow Turns")

	ns.followTurnsTab = { P = P, picture = picture, view = view, chip = chip, respect = respect, follow = follow, back = back, warn = warn,
		style = style, moving = moving, hero = hero, row = showRow, smooth = smooth, play = play, keyLeft = keyLeft,
		keyRight = keyRight, Status = Status, Paint = Paint,
		Seen = function() return shownYou, shownOff end } -- (the tests)
end
end) -- (ns.Module "cameras")
