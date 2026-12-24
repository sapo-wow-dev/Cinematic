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
--   The tab: its switch; one Show in row (starts off: Always unticked, no rule);
--   one Glide back set: Wait and Speed in steps (0 = Default), a Quicker after a
--   big turn switch (off), Quicker while steering a lot (on); a status chip on
--   top that says what is driving now. No key, no preview picture yet (the mock
--   had one: Tools/follow-turns-anywhere-mock.html).
-- Cost: ns.FollowAnywhereOn runs only while a turn key is down or the view is
-- still gliding (Camera.lua asks while its orbit is awake for it), the row read
-- at most 4 times a second (rules aren't cheap); the glide is the orbit's own
-- turn follow, nothing new per frame. The chip's refresh runs only while the
-- tab is on screen. No tables or strings made while a turn is followed.
local _, ns = ...
local CreateFrame = ns.TimedFile("Camera/FollowTurns.lua")

local TAB_KEY = "tabOn:Shoulder Cam/page:followturns"
ns.FOLLOW_TURNS_TAB_KEY = TAB_KEY
ns.FOLLOW_TURNS_ROW = "camera:followanywhere"

local DEFAULTS = ns.DEFAULTS
DEFAULTS[TAB_KEY] = true         -- (a tab's switch is on to start: the lazy page defaults list it too)
DEFAULTS.followAnyAlways = false -- ...its Show in row's Always (off, and no rule: it ships off)
DEFAULTS.followAnyWait = 0       -- ...steps sooner (-) or later (+) than 1 second
DEFAULTS.followAnySpeed = 0      -- ...steps slower (-) or faster (+)
DEFAULTS.followAnyCorners = false -- ...quicker the bigger the turn
DEFAULTS.followAnySteer = true   -- ...quicker while steering a lot (several turns in a row)

ns.CINE_SHOW_SETTING[ns.FOLLOW_TURNS_ROW] = "followAnyAlways"

local WAIT_BASE, WAIT_FACTOR = 1.0, 1.4 -- seconds at Default, and each step's factor
local SPEED_FACTOR = 1.25               -- each Speed step

ns.Module("cameras", function() -- (the rest of this file: only with Cameras loaded, Modules.lua)
local L = ns.L

-- The glide's numbers, by who asks: "any" is this feature's; "run" and "walk" are
-- the two cameras', which keep what they always had (no settings of this tab).
function ns.FollowTurnsSpeed(cam)
	if cam ~= "any" then return 1 end
	local db = ns.db
	return SPEED_FACTOR ^ (tonumber(db and db.followAnySpeed) or 0)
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
	return WAIT_BASE * WAIT_FACTOR ^ (tonumber(db and db.followAnyWait) or 0)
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

local function Steps(value)
	return value == 0 and L["Default"] or ("%+d"):format(value)
end

-- The tab (ShoulderCam.lua's page builds it in its tab's host): the status chip,
-- the Show in row, then Wait, Speed and two switches.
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

	-- The chip: green while it follows, the cameras' gold when one of them has the view.
	local chip = CreateFrame("Frame", nil, host)
	chip:SetSize(440, 30)
	local word = kit.Label(chip, "GameFontHighlight", "")
	word:SetPoint("LEFT", chip, "LEFT", 14, 0)
	local LOOK = ns.LOOK_C
	local WORDS = { off = L["Off"], idle = L["Idle"], follow = L["Following"], run = L["Auto-run Cam in charge"],
		walk = L["RP Walk Cam in charge"], other = L["Another camera in charge"] }
	local EDGE = { follow = { 0.37, 0.81, 0.42, 0.85 }, run = { 1, 0.82, 0, 0.6 }, walk = { 1, 0.82, 0, 0.6 },
		other = { 1, 0.82, 0, 0.6 } }
	local shown, since = nil, 0
	local function Paint(state)
		if state == shown then return end
		shown = state
		word:SetText(WORDS[state] or "")
		ns.RoundBox(chip, LOOK.RAISED, EDGE[state] or LOOK.EDGE, 8)
	end
	-- (Only while the tab is on screen: a hidden frame's OnUpdate doesn't run.)
	chip:SetScript("OnUpdate", function(_, elapsed)
		since = since + elapsed
		if since < 0.25 then return end
		since = 0
		Paint(Status())
	end)
	chip:SetScript("OnShow", function() since = 1 end)
	Paint(Status())
	stack:Add(chip, "label")

	local showHeader = stack:Header(host, L["Show in"])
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

	stack:Header(host, L["Glide back"])
	local wait = stack:Add(kit.Slider(host, "followAnyWait", L["Wait"], -5, 5, 1, Steps), "slider")
	kit.Tooltip(wait, L["How long the view holds after you stop turning before it glides back."])
	kit.GreyUnless(wait, On)
	local speed = stack:Add(kit.Slider(host, "followAnySpeed", L["Speed"], -5, 5, 1, Steps), "slider")
	kit.Tooltip(speed, L["How quickly it glides back behind you. Each step is a quarter more or less."])
	kit.GreyUnless(speed, On)

	-- A switch row: its label, the addon's switch at the right.
	local function SwitchRow(key, label, tipText)
		local slot = CreateFrame("Frame", nil, host)
		slot:SetSize(440, 24)
		local name = kit.Label(slot, "GameFontHighlight", label)
		name:SetPoint("LEFT", slot, "LEFT", 0, 0)
		local sw = CreateFrame("Button", nil, slot)
		ns.MakeSwitchLook(sw, 36, 18)
		sw:SetPoint("RIGHT", slot, "RIGHT", -8, 0)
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
		stack:Add(slot, "label")
		return { slot = slot, label = name, switch = sw }
	end
	local corners = SwitchRow("followAnyCorners", L["Quicker after a big turn"],
		L["The bigger the turn, the quicker it swings round with you."])
	local steer = SwitchRow("followAnySteer", L["Quicker while steering a lot"],
		L["Several turns in a row glide back sooner and quicker."])

	ns.followTurnsTab = { header = header, tip = tip, chip = chip, row = showRow, wait = wait, speed = speed,
		corners = corners, steer = steer, Status = Status } -- (the tests)
end
end) -- (ns.Module "cameras")
