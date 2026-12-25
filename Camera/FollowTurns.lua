-- Follow Turns (the Controls page's Follow Turns tab; the user, 2026-12-23: "add this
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

-- The glide's numbers, by who asks: "any" is this feature's; "run" and "walk" are
-- the two cameras', which keep what they always had (no settings of this tab).
function ns.FollowTurnsSpeed(cam)
	if cam ~= "any" then return 1 end
	local db = ns.db
	local v = tonumber(db and db.followAnySpeed) or SPEED_DEFAULT
	if v < SPEED_MIN then v = SPEED_DEFAULT end
	return math.min(v, SPEED_MAX) / SPEED_DEFAULT -- (the glide's own numbers are for the default: a multiple of them)
end
-- Smoothness, the Speed as the page shows it: seconds (CameraFollower.lua). A Speed saved past the slider's ends
-- reads as the seconds it really takes, and stays till the slider is moved.
local function Smoothness() return ns.FollowTurnsSeconds(ns.FollowTurnsSpeed("any")) end
local function SetSmoothness(seconds)
	local speed = SPEED_DEFAULT
	-- (The default's own seconds, 1.5: the default itself, not a hair off it.)
	if math.abs(seconds - ns.FollowTurnsSeconds(1)) >= SMOOTH_STEP / 2 then
		speed = ns.FollowTurnsSpeedFor(seconds, SPEED_MIN / SPEED_DEFAULT, SPEED_MAX / SPEED_DEFAULT) * SPEED_DEFAULT
	end
	ns.GetDB().followAnySpeed = speed
end
ns.FollowTurnsSmoothness, ns.SetFollowTurnsSmoothness = Smoothness, SetSmoothness -- (the tests)
function ns.FollowTurnsSteer(cam)
	if cam ~= "any" then return true end
	local db = ns.db
	return not db or db.followAnySteer ~= false
end
function ns.FollowTurnsCorners(cam)
	if cam == "any" then
		local db = ns.db
		return not db or db.followAnyCorners ~= false
	end
	return cam ~= "walk" -- (Auto-run on, RP Walk off, as before)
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
	local cam = ns.activeCam
	if cam == "run" or (ns.PlayingCameraKey and ns.PlayingCameraKey(true) == "run") then return "run" end
	if cam == "walk" or (ns.PlayingCameraKey and ns.PlayingCameraKey(true) == "walk") then return "walk" end
	if cam ~= nil then return "other" end
	return ns.FollowAnywhereOn() and "follow" or "idle"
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
-- (Tools/follow-turns-smooth-mock.html): a title, a card with one picture of where the view is and
-- Smoothness under it, then a rounded card each: Show in, Moving. Small grey captions, no paragraph text.
function ns.BuildFollowTurnsTab(host, kit)
	-- (Load Style off: neither its colors nor its rounded box is there. The same colors, a flat box.)
	local LOOK = ns.LOOK_C or { RAISED = { 0.11, 0.11, 0.12 }, EDGE = { 0.24, 0.24, 0.26, 0.8 } }
	local function RoundBox(frame, fill, edge, corner)
		if ns.RoundBox then return ns.RoundBox(frame, fill, edge, corner) end
		local flat = frame.roundFlat
		if not flat then
			flat = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
			flat:SetAllPoints()
			frame.roundFlat = flat -- (a key is painted again as it goes down: one texture, not one a time)
		end
		flat:SetColorTexture(fill[1], fill[2], fill[3], 1)
	end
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
		RoundBox(card, LOOK.RAISED, LOOK.EDGE, 10)
		return card
	end

	-- A row: its label, the control at the right (a switch, or a key).
	local function RowSlot()
		local slot = CreateFrame("Frame", nil, host)
		slot:SetSize(CARD_W - INSET * 2, 24)
		return slot
	end
	-- (blocked: a function, true while another setting greys this switch too.)
	local function SwitchRow(key, label, tipText, blocked)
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
		local function Dim() return not On() or (blocked and blocked() or false) end
		function sw:Refresh()
			ns.PaintSwitchLook(self, Value(), Dim())
			name:SetAlpha(Dim() and 0.45 or 1)
		end
		sw:SetScript("OnClick", function()
			if Dim() then return end
			ns.GetDB()[key] = not Value()
			if ns.BumpSettings then ns.BumpSettings() end
			kit.Refresh()
		end)
		kit.Tooltip(sw, tipText)
		kit.AddControl(sw)
		stack:Add(slot, "label", INSET)
		return { slot = slot, label = name, switch = sw }
	end

	-- Follow while moving needs the game's Camera Following Style on Never adjust camera (or Respect
	-- Blizzard setting off, which lets CineMode hold that): the message over the tab says so when it can't.
	-- (The Respect switch was in a card with it till 2026-12-24, the user: moved down to Moving, all it matters for.)
	local warnSlot = CreateFrame("Frame", nil, host)
	warnSlot:SetSize(CARD_W, 6)
	local warnBox = CreateFrame("Frame", nil, warnSlot)
	warnBox:SetPoint("TOPLEFT", warnSlot, "TOPLEFT", 0, -6)
	warnBox:SetWidth(CARD_W)
	RoundBox(warnBox, { 0.17, 0.09, 0.075 }, { 0.48, 0.2, 0.15, 0.9 }, 8)
	local warnText = kit.Label(warnBox, "GameFontHighlightSmall", L["Follow while moving can't work. Set Camera Following Style to Never adjust camera in the game's options, or turn off Respect Blizzard setting."])
	warnText:SetTextColor(1, 0.71, 0.64)
	warnText:SetPoint("TOPLEFT", warnBox, "TOPLEFT", 10, -8)
	warnText:SetWidth(CARD_W - 20)
	warnText:SetJustifyH("LEFT")
	warnText.searchSkip = true
	warnBox:Hide()
	local warnShown, warnHeight = false, 0
	warnSlot.Refresh = function()
		local show = ns.FollowMovingState(true) == "blocked"
		if show then
			local h = math.ceil(warnText:GetStringHeight()) + 16
			if h ~= warnHeight then
				warnHeight = h
				warnBox:SetHeight(h)
			end
		end
		if show ~= warnShown then
			warnShown = show
			warnBox:SetShown(show)
			warnSlot:SetHeight(show and (warnHeight + 12) or 6)
		elseif show then
			warnSlot:SetHeight(warnHeight + 12)
		end
	end
	kit.AddControl(warnSlot)
	stack:Add(warnSlot, "label")

	-- The picture (Tools/follow-turns-keys-mock.html), seen from above: you (gold, a nose at the front) turn, the view
	-- (blue, joined to you by a line) sits on the ring, and a grey dot is where behind you is. Its word at the top left
	-- says who has the view. The arrow keys at the right say it's keyboard turning: left and right light while they turn
	-- you, up and down never do. (Till 2026-12-25 you stood still in it and the view swung off, to the wrong side.)
	local hero = CreateFrame("Frame", nil, host)
	hero:SetSize(CARD_W, 150)
	local R, CY = 52, 0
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
	local line = Part(3, R, 0.44, 0.83, 1, 0.9, WHITE)
	local cam = Part(18, 18, 0.44, 0.83, 1)
	local body = Part(16, 16, 1, 0.82, 0)
	body:SetPoint("CENTER", hero, "CENTER", 0, CY)
	local nose = Part(7, 7, 1, 0.82, 0)
	local dot = Part(9, 9, GREY[1], GREY[2], GREY[3])
	dot:SetPoint("TOPLEFT", hero, "TOPLEFT", 16, -16)
	local word = kit.Label(hero, "GameFontHighlightSmall", "")
	word:SetPoint("LEFT", dot, "RIGHT", 6, 0)

	local keys = CreateFrame("Frame", nil, hero)
	keys:SetSize(96, 63)
	keys:SetPoint("TOPLEFT", hero, "TOPLEFT", 335, -44)
	local KEY, KEY_EDGE, KEY_ARROW = { 0.15, 0.15, 0.16 }, { 0.35, 0.35, 0.37 }, { 0.72, 0.72, 0.74 }
	local REST, REST_EDGE, REST_ARROW = { 0.125, 0.125, 0.135 }, { 0.24, 0.24, 0.26 }, { 0.4, 0.4, 0.42 }
	local LIT, LIT_EDGE, LIT_ARROW = { 0.29, 0.24, 0.05 }, { 1, 0.82, 0 }, { 1, 0.82, 0 }
	local function Key(x, y, turn, fill, edge, tint)
		local key = CreateFrame("Frame", nil, keys)
		key:SetSize(30, 30)
		key:SetPoint("TOPLEFT", keys, "TOPLEFT", x, y)
		RoundBox(key, fill, edge, 7)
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
		RoundBox(key, lit and LIT or KEY, lit and LIT_EDGE or KEY_EDGE, 7)
		local tint = lit and LIT_ARROW or KEY_ARROW
		key.arrow:SetVertexColor(tint[1], tint[2], tint[3])
	end

	local WORDS = { off = L["Off"], idle = L["Idle"], follow = L["Following"], run = L["Auto-run Cam in charge"],
		walk = L["RP Walk Cam in charge"], other = L["Another camera in charge"] }
	local DOT = { off = GREY, idle = GREY, follow = { 0.2, 0.78, 0.35 }, run = { 1, 0.82, 0 }, walk = { 1, 0.82, 0 },
		other = { 1, 0.82, 0 } }
	local shown, shownOff, shownYou = nil, nil, nil
	-- you: which way you look in the picture (degrees, left positive, 0 up); off: the view from behind you, the same way.
	local function Paint(state, off, you)
		if state ~= shown then
			shown = state
			word:SetText(WORDS[state] or "")
			local c = DOT[state] or GREY
			dot:SetVertexColor(c[1], c[2], c[3], 1)
			keys:SetAlpha(state == "off" and 0.45 or 1)
		end
		off, you = math.floor(off * 2 + 0.5) / 2, math.floor(you * 2 + 0.5) / 2 -- (half degrees: nothing moves for less)
		if you ~= shownYou then
			local rad = math.rad(you)
			local x, y = math.sin(rad), math.cos(rad)
			nose:SetPoint("CENTER", hero, "CENTER", -12 * x, CY + 12 * y)
			behind:SetPoint("CENTER", hero, "CENTER", R * x, CY - R * y)
		elseif off == shownOff then
			return
		end
		shownOff, shownYou = off, you
		local rad = math.rad(you + off)
		local x, y = R * math.sin(rad), CY - R * math.cos(rad)
		cam:SetPoint("CENTER", hero, "CENTER", x, y)
		line:SetPoint("CENTER", hero, "CENTER", x / 2, (y + CY) / 2)
		if line.SetRotation then line:SetRotation(rad) end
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
	-- A frame of it.
	local function Play(elapsed)
		elapsed = math.min(elapsed, 0.1)
		if play.wait > 0 then
			play.wait = play.wait - elapsed
			return
		end
		local turning = play.left > 0
		local done = ns.FollowTurnsTry(play, elapsed, ns.FollowTurnsSpeed("any"))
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
	end)
	state = Status()
	Paint(state, PreviewOffset(state), 0)
	stack:Add(hero, "label")
	local smooth = kit.Slider(host, { key = "followAnySpeed", get = Smoothness, set = SetSmoothness }, L["Smoothness"],
		SMOOTH_MIN, SMOOTH_MAX, SMOOTH_STEP, "%.1f s", nil, function()
			Stop()
			play.wanted = true
		end)
	stack:Add(smooth, "slider", INSET)
	kit.Tooltip(smooth, L["Seconds the view takes to come round behind you after a 180. More is softer."])
	kit.GreyUnless(smooth, On)
	-- (Reset page: the Speed it saves, and the settings that had a control here till 2026-12-24.)
	for _, key in ipairs({ "followAnySpeed", "followAnyWait", "followAnyChase", "followAnyDrift", "followAnyCorners",
		"followAnySteer" }) do
		kit.RecordKey(host, key)
	end
	local heroEnd = stack:Add(Spacer(), "label")
	local heroCard = Card(hero, heroEnd)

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
	RoundBox(showCard, LOOK.RAISED, LOOK.EDGE, 10)

	-- Moving: Follow while moving, and the game's Camera Following Style as it is now (read only; green
	-- where it works, yellow while this switch is off, red where it can't).
	Caption(L["Moving"])
	local movingTop = stack:Add(Spacer(), "label")
	local follow = SwitchRow("followMoveOn", L["Follow while moving"],
		L["The game's own camera follow swings the view behind you while you move."],
		function() return ns.FollowMovingState(true) == "blocked" end)
	local styleSlot = RowSlot()
	local styleName = kit.Label(styleSlot, "GameFontHighlight", L["Camera Following Style"])
	styleName:SetPoint("LEFT", styleSlot, "LEFT", 0, 0)
	local styleValue = kit.Label(styleSlot, "GameFontHighlight", "")
	styleValue:SetPoint("RIGHT", styleSlot, "RIGHT", 0, 0)
	styleValue.searchSkip = true
	local styleTip = CreateFrame("Frame", nil, styleSlot)
	styleTip:SetAllPoints()
	styleTip:EnableMouse(true)
	kit.Tooltip(styleTip, L["Your Camera Following Style in the game's options. Follow while moving needs Never adjust camera."])
	local STYLE_WORDS = { ["0"] = _G.CAMERA_NEVER or "Never adjust camera", ["1"] = _G.CAMERA_SMART or "Only horizontal when moving",
		["2"] = _G.CAMERA_ALWAYS or "Always adjust camera", ["4"] = _G.CAMERA_SMARTER or "Only when moving" }
	local TONES = { works = { 0.25, 0.88, 0.25 }, blocked = { 1, 0.38, 0.25 }, idle = { 1, 0.82, 0 }, off = { 1, 0.82, 0 } }
	styleSlot.Refresh = function()
		local state = ns.FollowMovingState(true)
		local tone = TONES[state]
		styleValue:SetText(STYLE_WORDS[ns.YourFollowStyle()] or L["Custom"])
		styleValue:SetTextColor(tone[1], tone[2], tone[3])
		styleName:SetAlpha(On() and 1 or 0.45)
	end
	kit.AddControl(styleSlot)
	stack:Add(styleSlot, "label", INSET)
	local respect = SwitchRow("followMoveRespect", L["Respect Blizzard setting"],
		L["Keeps your Camera Following Style as it is. Off lets Cinematic change it while Follow while moving is on."],
		function() return ns.YourFollowStyle() == "0" end)
	local movingEnd = stack:Add(Spacer(), "label")
	local movingCard = Card(movingTop, movingEnd)

	ns.followTurnsTab = { respect = respect, follow = follow, warn = warnSlot, warnBox = warnBox, style = styleSlot,
		styleValue = styleValue, movingCard = movingCard, header = header, tip = tip, hero = hero, word = word, cam = cam, row = showRow,
		smooth = smooth, play = play, keyLeft = keyLeft, keyRight = keyRight, nose = nose, cards = { heroCard, showCard },
		Status = Status, Paint = Paint } -- (the tests)
end
end) -- (ns.Module "cameras")
