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
--   Glide back, one set for each camera on two folder tabs (the user, 2026-12-23: "a slow
--     and fast"): Auto-run and RP Walk. Wait is the camera's own GlideDelay
--     (runGlideDelay / walkGlideDelay, seconds, as before); Speed is five steps
--     either way (followRunSpeed / followWalkSpeed, 0 = the camera's own pace, each
--     step 1.25 times the last); Quicker after a big turn (followRunCorners on,
--     followWalkCorners off: what each camera did before); Quicker while steering a
--     lot (followRunSteer / followWalkSteer, on).
--   A key (CINEMATIC_FOLLOWTURNS, not bound to start with): the tab's switch.
-- No preview picture of the glide yet (the mock had one).
-- Cost: ns.FollowTurnsOn runs only while a travel camera follows a turn: the
-- Show in row asked at most 4 times a second, as Turn to NPCs' (rules aren't
-- cheap); ns.FollowTurnsSpeed a power, no tables, no strings. The tab:
-- built once with the page, nothing runs while it's shut.
local _, ns = ...
local CreateFrame = ns.TimedFile("Camera/FollowTurns.lua")

local TAB_KEY = "tabOn:Shoulder Cam/page:followturns"
local CAM_TAB = "tabOn:Shoulder Cam/followtabs:" -- ..."run" or "walk": each camera's switch
ns.FOLLOW_TURNS_TAB_KEY = TAB_KEY
ns.FOLLOW_TURNS_ROW = "camera:followturns"

local DEFAULTS = ns.DEFAULTS
DEFAULTS[TAB_KEY] = true     -- (a tab's switch is on to start: the lazy page defaults list it too)
DEFAULTS.followTurnAlways = false -- ...its Show in row's Always (off: the row's rule decides)
-- (Per camera: "Run" the Auto-run Cam, "Walk" the RP Walk Cam. What each did before this tab.)
DEFAULTS.followRunSpeed, DEFAULTS.followWalkSpeed = 0, 0 -- ...steps slower (-) or faster (+) than the camera's own glide
DEFAULTS.followRunCorners, DEFAULTS.followWalkCorners = true, false -- ...quicker the bigger the turn
DEFAULTS.followRunSteer, DEFAULTS.followWalkSteer = true, true -- ...quicker while steering a lot (several turns in a row)

-- Its Show in row: the two cameras' words to start with, so it's what it was
-- (the cameras are the only places it ever ran).
ns.CINE_SHOW_SETTING[ns.FOLLOW_TURNS_ROW] = "followTurnAlways"
ns.RULE_DEFAULTS[ns.FOLLOW_TURNS_ROW] = "cam_run or cam_walk"

ns.Module("cameras", function() -- (the rest of this file: only with Cameras loaded, Modules.lua)
local L = ns.L

local STEP_FACTOR = 1.25
-- The glide's own pace for a camera ("run" or "walk"), scaled by its Speed
-- steps: 1 at 0.
local function Key(cam, what) return "follow" .. (cam == "walk" and "Walk" or "Run") .. what end
function ns.FollowTurnsSpeed(cam)
	local db = ns.db
	return STEP_FACTOR ^ (tonumber(db and db[Key(cam, "Speed")]) or 0)
end
-- Quicker while steering a lot: on unless set off.
function ns.FollowTurnsSteer(cam)
	local db = ns.db
	return not db or db[Key(cam, "Steer")] ~= false
end
-- Quicker the bigger the turn: the Auto-run Cam's on, the RP Walk Cam's off, to start.
function ns.FollowTurnsCorners(cam)
	local db = ns.db
	local value = db and db[Key(cam, "Corners")]
	if value == nil then return cam ~= "walk" end
	return value and true or false
end

-- Whether the glide may run now: the tab's switch (and the Controls page's),
-- then the Show in row, kept a quarter of a second.
local read = { at = -1, on = true }
function ns.FollowTurnsOn(cam)
	local db = ns.db
	if not db or db[TAB_KEY] == false or ns.Setting(TAB_KEY) == false or ns.Setting("cameraControls") == false then
		return false
	end
	-- (This camera's own tab switch under Glide back, when asked for one.)
	if cam and (ns.Setting(CAM_TAB .. cam) == false) then return false end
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
-- row, a Wait, Speed and two switches for each camera, the key.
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

	local glideHeader = stack:Header(host, L["Glide back"])
	-- (Two folder tabs under it, one camera each; the Key rows below wait for their box: a spacer as tall.)
	local BOX_HEIGHT = 150
	local spacer = CreateFrame("Frame", nil, host)
	spacer:SetSize(440, ns.FOLDER_TAB_HEIGHT + 14 + BOX_HEIGHT + 8)
	stack:Add(spacer, "label")
	local hosts, _, _, _, _, panel = ns.PageTabsBelow(host, glideHeader, {
		{ L["Auto-run"], L["How the Auto-run Cam glides back behind you after a turn."], switchId = "run" },
		{ L["RP Walk"], L["How the RP Walk Cam glides back behind you after a turn."], switchId = "walk" },
	}, "Shoulder Cam/followtabs")
	panel:SetHeight(BOX_HEIGHT)
	panel:SetPoint("RIGHT", host:GetParent() or host, "RIGHT", -16, 0) -- (the tab's host is 1 wide: the box runs to the page's edge, inside the Follow box)
	local controls = {}
	-- A switch row: its label, the addon's switch at the right.
	local function SwitchRow(under, stk, key, label, tip)
		local slot = CreateFrame("Frame", nil, under)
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
		kit.Tooltip(sw, tip)
		kit.AddControl(sw)
		stk:Add(slot, "label")
		return { slot = slot, label = name, switch = sw }
	end
	local function CameraTab(under, cam, camName, delayKey)
		local top2 = CreateFrame("Frame", nil, under)
		top2:SetSize(1, 1)
		top2:SetPoint("TOPLEFT", under, "TOPLEFT", 0, 1)
		local stk = kit.Stack(top2, "check", true)
		local wait = stk:Add(kit.Slider(under, delayKey, L["Wait"], 0, 5, 0.1, L["%.1f sec"]), "slider")
		kit.Tooltip(wait, L["How long the view holds after you stop turning before it glides back."])
		kit.GreyUnless(wait, On)
		local speed = stk:Add(kit.Slider(under, "follow" .. camName .. "Speed", L["Speed"], -5, 5, 1, Steps), "slider")
		kit.Tooltip(speed, L["How quickly it glides back behind you. Each step is a quarter more or less."])
		kit.GreyUnless(speed, On)
		local corners = SwitchRow(under, stk, "follow" .. camName .. "Corners", L["Quicker after a big turn"],
			L["The bigger the turn, the quicker it swings round with you."])
		local steer = SwitchRow(under, stk, "follow" .. camName .. "Steer", L["Quicker while steering a lot"],
			L["Several turns in a row glide back sooner and quicker."])
		controls[cam] = { wait = wait, speed = speed, corners = corners, steer = steer }
	end
	CameraTab(hosts[1], "run", "Run", "runGlideDelay")
	CameraTab(hosts[2], "walk", "Walk", "walkGlideDelay")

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
	ns.followTurnsTab = { header = header, tip = tip, run = controls.run, walk = controls.walk, first = first,
		second = second, keyLabel = keyLabel, row = showRow, hosts = hosts } -- (the tests)
end
end) -- (ns.Module "cameras")
