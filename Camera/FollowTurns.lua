-- Follow Turns (the Controls page's Follow tab; the user, 2026-12-23, mock
-- Tools/follow-turns-menu-mock.html: "think apple"): the Auto-run Cam and the
-- RP Walk Cam hold the view while you turn with a key, then glide it round
-- behind your new facing (Camera.lua's UpdateTurnFollow, and the built-in
-- cameras' Follow your turns step, CameraScripts.lua's MovingCamera). Before
-- this tab it had no menu of its own: runSwingBehind / walkSwingBehind and
-- their GlideDelay were set only on the cameras' script pages, and they still
-- gate it (a player's own off there stays off: no migration, no value moves).
--   The tab's switch: on and off for both cameras (on to start).
--   Show in (one row, camera:followturns): its rule starts "cam_run or
--     cam_walk" (the two camera words), Always, or a rule of the player's own.
--   Wait / Speed (followTurnWait, followTurnSpeed, 0 = each camera's own): five
--     steps either way, each 1.25 times the last, around the camera's own
--     numbers (auto-run's quick, RP walk's gentle).
--   Quicker while steering a lot (followTurnSteer, on).
--   A key (CINEMATIC_FOLLOWTURNS, not bound to start with): the tab's switch.
-- No preview picture of the glide yet (the mock had one).
-- Cost: ns.FollowTurnsOn runs only while a travel camera follows a turn: the
-- Show in row asked at most 4 times a second, as Turn to NPCs' (rules aren't
-- cheap); ns.FollowTurnsFactors two powers, no tables, no strings. The tab:
-- built once with the page, nothing runs while it's shut.
local _, ns = ...
local CreateFrame = ns.TimedFile("Camera/FollowTurns.lua")

local TAB_KEY = "tabOn:Shoulder Cam/page:followturns"
ns.FOLLOW_TURNS_TAB_KEY = TAB_KEY
ns.FOLLOW_TURNS_ROW = "camera:followturns"

local DEFAULTS = ns.DEFAULTS
DEFAULTS[TAB_KEY] = true     -- (a tab's switch is on to start: the lazy page defaults list it too)
DEFAULTS.followTurnAlways = false -- ...its Show in row's Always (off: the row's rule decides)
DEFAULTS.followTurnWait = 0   -- ...steps shorter (-) or longer (+) before the glide back, around each camera's own
DEFAULTS.followTurnSpeed = 0  -- ...steps slower or faster, the glide back
DEFAULTS.followTurnSteer = true -- ...quicker while steering a lot (several turns in a row)

-- Its Show in row: the two cameras' words to start with, so it's what it was
-- (the cameras are the only places it ever ran).
ns.CINE_SHOW_SETTING[ns.FOLLOW_TURNS_ROW] = "followTurnAlways"
ns.RULE_DEFAULTS[ns.FOLLOW_TURNS_ROW] = "cam_run or cam_walk"

ns.Module("cameras", function() -- (the rest of this file: only with Cameras loaded, Modules.lua)
local L = ns.L

local STEP_FACTOR = 1.25
-- The glide's own numbers, scaled by the two sliders: Wait (how long before
-- it glides back) and Speed (how quickly it does). Two numbers, 1 at 0.
function ns.FollowTurnsFactors()
	local db = ns.db
	return STEP_FACTOR ^ (tonumber(db and db.followTurnWait) or 0), STEP_FACTOR ^ (tonumber(db and db.followTurnSpeed) or 0)
end
-- Quicker while steering a lot: on unless set off.
function ns.FollowTurnsSteer()
	local db = ns.db
	return not db or db.followTurnSteer ~= false
end

-- Whether the glide may run now: the tab's switch (and the Controls page's),
-- then the Show in row, kept a quarter of a second.
local read = { at = -1, on = true }
function ns.FollowTurnsOn()
	local db = ns.db
	if not db or db[TAB_KEY] == false or ns.Setting(TAB_KEY) == false or ns.Setting("cameraControls") == false then
		return false
	end
	local now = GetTime()
	if now - read.at >= 0.25 then
		read.at = now
		local ok, on = pcall(ns.RowOnNow, ns.FOLLOW_TURNS_ROW, db.followTurnAlways, true)
		read.on = not ok or on and true or false
	end
	return read.on
end
-- (Its row's Always or rule changed on the page: read again at once.)
function ns.FollowTurnsAsk() read.at = -1 end

-- The key (Bindings.xml): the tab's switch, on or off.
function Cinematic_ToggleFollowTurns() -- luacheck: ignore 111 (the key binding's global)
	local db = ns.db
	if not db then return end
	db[TAB_KEY] = db[TAB_KEY] == false
	read.at = -1
	if ns.BumpSettings then ns.BumpSettings() end
	ns.Print((db[TAB_KEY] and L["%s on"] or L["%s off"]):format(L["Follow Turns"]))
	if ns.RefreshOptions then ns.RefreshOptions() end
end

-- The tab (ShoulderCam.lua's page builds it in its tab's host): the Show in
-- row, Wait and Speed, the steering tick, the key.
local function Steps(value)
	return value == 0 and L["Default"] or ("%+d"):format(value)
end
function ns.BuildFollowTurnsTab(host, kit)
	local top = CreateFrame("Frame", nil, host)
	top:SetSize(1, 1)
	top:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 1)
	local stack = kit.Stack(top, "check", true)
	-- (No paragraph under it: its words are the header's tip, as Wheel Zoom's.)
	local header = stack:Header(host, L["Follow Turns"])
	local tip = CreateFrame("Frame", nil, host)
	tip:SetAllPoints(header)
	tip:EnableMouse(true)
	kit.Tooltip(tip, L["The camera holds still while you turn with a key, then glides back behind you."])
	local function On() return ns.PageSetting(TAB_KEY) and true or false end

	local showHeader = stack:Header(host, L["Show in"])
	local showRow = ns.ShowTable(host, showHeader, {
		opts = { anyFight = true }, underHeader = true, layout = ns.GRID_PLACE_COMBAT_EDIT_LAYOUT,
		{ key = ns.FOLLOW_TURNS_ROW, label = L["Follow Turns"], alwaysKey = "followTurnAlways",
			alwaysOn = function() return ns.GetDB().followTurnAlways end,
			setAlways = function(value) ns.GetDB().followTurnAlways = value ns.FollowTurnsAsk() end,
			alwaysTip = L["Follows your turns on every camera that does, so the other columns don't matter."],
			apply = ns.FollowTurnsAsk,
			tip = L["Where the Auto-run Cam and the RP Walk Cam follow your turns."] },
	}, "Shoulder Cam")
	stack:Continue(showRow, "label")

	stack:Header(host, L["Glide back"])
	local wait = stack:Add(kit.Slider(host, "followTurnWait", L["Wait"], -5, 5, 1, Steps), "slider")
	kit.Tooltip(wait, L["How long the view holds after you stop turning before it glides back. Each step is a quarter more or less."])
	kit.GreyUnless(wait, On)
	local speed = stack:Add(kit.Slider(host, "followTurnSpeed", L["Speed"], -5, 5, 1, Steps), "slider")
	kit.Tooltip(speed, L["How quickly it glides back behind you. Each step is a quarter more or less."])
	kit.GreyUnless(speed, On)
	local steer = stack:Add(kit.Check(host, "followTurnSteer", L["Quicker while steering a lot"],
		L["Several turns in a row glide back sooner and quicker."]), "check")
	kit.GreyUnless(steer, On)

	stack:Header(host, L["Key"])
	local slot = CreateFrame("Frame", nil, host)
	slot:SetSize(440, 24)
	local keyLabel = kit.Label(slot, "GameFontHighlight", L["On and off"])
	keyLabel:SetPoint("LEFT", slot, "LEFT", 0, 0)
	local second = kit.CreateKeybindButton(host, "CINEMATIC_FOLLOWTURNS", 2)
	second:SetPoint("RIGHT", slot, "RIGHT", 0, 0)
	local first = kit.CreateKeybindButton(host, "CINEMATIC_FOLLOWTURNS", 1)
	first:SetPoint("RIGHT", second, "LEFT", -8, 0)
	stack:Add(slot, "label")
	ns.followTurnsTab = { header = header, tip = tip, wait = wait, speed = speed, steer = steer, first = first,
		second = second, keyLabel = keyLabel, row = showRow } -- (the tests)
end
end) -- (ns.Module "cameras")
