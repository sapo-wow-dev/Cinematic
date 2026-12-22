-- Shoulder Cam calibration (the Calibrate tab on the Shoulder Cam page): how
-- far an offset moves YOUR model on screen, measured, for the race, sex and
-- form you are now, or the mount you're on (keyed mount<ID>, whoever rides
-- it). A model's size factor (ShoulderCam.lua, MEASURED_SCALES)
-- is built in for every race and sex and the forms measured so far; one that
-- looks wrong, or a form nobody's measured yet, is measured here.
--
-- How: it says a line in /say (the game puts your chat bubble right over
-- you), then steps the shoulder offset (both sides, at 8 and 12 yards, each
-- zoom from its own 0) and reads where the bubble moved each time, against
-- where the offset should have put a Dwarf. The middle of those readings is
-- your factor, called good if they all agree within SPREAD. While it runs
-- the Shoulder Cam keeps its hands off (ns.shoulderTestHold); after, your
-- offset, Keep Character Centered, chat bubbles, the motion sickness option
-- and your zoom are put back.
-- A bubble lasts ~5 s: when it's gone, a button says the line again (only a
-- click or a typed command lets an addon talk; a timer's line is blocked).
--
-- Saved for you at once (db.shoulderCamScales[key], over the built-in one),
-- with its details in db.shoulderCalibrations[key] (spread, readings, date):
-- the tab lists those, each with a Reset, and Share puts them on one line to
-- paste to us, so the built-in table can have them for everyone.
-- (Moved here from the dev copy's ShoulderCamTest.lua, 2026-11-14; its
-- /cine debug shoulder calibrate runs this.)
local ADDON_NAME, ns = ...
local CreateFrame, _, C_Timer = ns.TimedFile("Camera/ShoulderCalibrate.lua")
ns.Module("cameras", function() -- (the rest of this file: only with Cameras loaded, Modules.lua)
local L = ns.L

local SHOULDER, CENTERED = "test_cameraOverShoulder", "CameraKeepCharacterCentered"
local REDUCE = "CameraReduceUnexpectedMovement"
local SETTLE = 0.6     -- seconds a step waits at least (the game eases over in about 0.3)
local STILL = 0.3      -- ...and until the bubble's been still this long (a zoom takes longer)
local SETTLE_MOST = 4  -- ...but never longer than this
local SAMPLE = 0.05    -- seconds between bubble reads
local SPREAD = 0.06    -- the most the readings may differ for a good run
local STEPS = { { 0, 8 }, { 1 }, { 2 }, { 0 }, { -1 }, { -2 }, { 0, 12 }, { 1.5 }, { 2.5 }, { 0 }, { -1.5 }, { -2.5 } }

-- (Translated: said aloud, so in your language. Matched by its start.)
local function Line()
	return L["Calibrating my camera, please ignore this line for a moment: I'm measuring where my character " ..
		"sits on the screen as the camera moves over my shoulder. Thanks for your patience!"]
end

local function Log(text) if ns.Log then ns.Log("shoulder", "calibrate: " .. text) end end
local function Zoom() return GetCameraZoom and GetCameraZoom() or 0 end

-- Form names for the tab and the shared line (GetShapeshiftFormID's).
local FORM_NAMES = { [1] = "Cat Form", [2] = "Tree of Life", [3] = "Travel Form", [4] = "Aquatic Form",
	[5] = "Bear Form", [8] = "Dire Bear Form", [16] = "Ghost Wolf", [27] = "Swift Flight Form",
	[29] = "Flight Form", [31] = "Moonkin Form", [35] = "Moonkin Form" }
local SEX_NAMES = { ["2"] = "Male", ["3"] = "Female" }
-- (Race tokens that don't read as their name; the rest get a space before
-- each capital: NightElf -> Night Elf.)
local RACE_NAMES = { Scourge = "Undead" }
local function RaceName(token)
	return L[RACE_NAMES[token] or (token:gsub("(%l)(%u)", "%1 %2"))]
end

-- A key (Race-sex or Race-sex-formN) said for people: "Night Elf Female, Cat
-- Form", or in two parts (who, then the form or "On foot") for the table.
local function MountName(id)
	local ok, name = pcall(function() return C_MountJournal.GetMountInfoByID(id) end)
	return ok and type(name) == "string" and name or (L["Mount %s"]):format(id)
end
local function KeyParts(key)
	local mount = tonumber(tostring(key):match("^mount(%d+)$"))
	if mount then return MountName(mount), L["Mount"] end
	local race, sex, form = tostring(key):match("^(.-)%-(%d)%-form(%d+)$")
	if not race then race, sex = tostring(key):match("^(.-)%-(%d)$") end
	if not race then return tostring(key), "" end
	local who = ("%s %s"):format(RaceName(race), L[SEX_NAMES[sex] or "?"] or "?")
	if not form then return who, L["On foot"] end
	local name = FORM_NAMES[tonumber(form)]
	return who, name and L[name] or (L["Form %s"]):format(form)
end
function ns.ShoulderKeyName(key)
	local who, what = KeyParts(key)
	return what ~= "" and ("%s, %s"):format(who, what) or who
end

-- The bubble over you: its x and y as shares of the screen (-1 to 1 from the
-- middle), or nil and why.
local function BubbleText(bubble)
	local inside = bubble:GetChildren()
	if not inside or not ns.Reachable(inside) then return nil end
	if inside.String and inside.String.GetText then return inside.String:GetText() end
	for _, region in ipairs({ inside:GetRegions() }) do
		if region.GetObjectType and region:GetObjectType() == "FontString" then return region:GetText() end
	end
end
local function BubbleSpot()
	if not (C_ChatBubbles and C_ChatBubbles.GetAllChatBubbles) then return nil, "no bubbles on this client" end
	local okAll, all = pcall(C_ChatBubbles.GetAllChatBubbles, false)
	if not okAll or not all then return nil, "bubbles can't be read here" end
	local line = Line()
	for _, bubble in ipairs(all) do
		if ns.Reachable(bubble) then
			local okText, says = pcall(BubbleText, bubble)
			local okSame, same = pcall(function()
				return type(says) == "string" and says:sub(1, 40) == line:sub(1, 40) -- utf8: ascii (both cut the same way, only compared)
			end)
			if okText and okSame and same then
				local ok, x, y = pcall(bubble.GetCenter, bubble)
				if ok and type(x) == "number" and type(y) == "number" then
					local scale = bubble:GetEffectiveScale() / WorldFrame:GetEffectiveScale()
					return (x * scale / WorldFrame:GetWidth() - 0.5) * 2, (y * scale / WorldFrame:GetHeight() - 0.5) * 2
				end
				return nil, "the bubble can't be measured here"
			end
		end
	end
	return nil, "no bubble of yours up"
end
ns.ShoulderBubbleSpot = BubbleSpot
ns.ShoulderCalibrateLine = Line -- (the dev test's say probes)

local function SendLine()
	local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
	if send then send(Line(), "SAY") end
end

-- Where the offset puts a Dwarf at this zoom, as a share of the screen.
local function WorkedOut(yards)
	return -yards / (math.max(1.5, Zoom()) * ns.ShoulderViewWidth())
end

local run -- { key, steps, at, waited, baseline, held, readings }
local stepper = CreateFrame("Frame")
stepper:Hide()

local function Changed()
	if ns.ShoulderCalibrateChanged then ns.ShoulderCalibrateChanged() end
end

-- What a run changed, put back. (Also saved, db.shoulderCalibrateHeld, so a
-- reload or logout mid-run puts it back at the next login: chat bubbles,
-- Keep Character Centered and the motion sickness option would otherwise
-- stay as the run had them.)
local function PutBackHeld(held)
	if held.offset then SetCVar(SHOULDER, held.offset) end
	if held.centered then SetCVar(CENTERED, held.centered) end
	if held.bubbles then SetCVar("chatBubbles", held.bubbles) end
	if held.reduce then SetCVar(REDUCE, held.reduce) end
	if held.pad and ns.PadLays(CENTERED) then ns.LayPadTemp(CENTERED, held.pad) end
end

-- The middle of a list of readings, how far apart they are, and how many.
local SIDE_LEAST = 3 -- readings a mount's side needs (each zoom gives two)
local function Middle(readings)
	local list = {}
	for _, factor in ipairs(readings or {}) do list[#list + 1] = factor end
	if #list == 0 then return nil, nil, 0 end
	table.sort(list)
	local middle = #list % 2 == 1 and list[(#list + 1) / 2] or (list[#list / 2] + list[#list / 2 + 1]) / 2
	return middle, list[#list] - list[1], #list
end
-- A mount's side is good with enough readings that agree. (SPREAD is for a
-- size near 1; a mount's left side is ~5 on retail's mount 317 (run qd6a3:
-- 5.02, spread 0.129, 2.6%, as steady as its right side's 0.50/0.015), so
-- past 1 the spread allowed grows with the size.)
function ns.ShoulderSideGood(middle, spread, count)
	return count >= SIDE_LEAST and spread <= SPREAD * math.max(1, middle)
end
-- A mount's two sizes for people: "Right 0.31 / Left 1.02".
local function SidesText(sides)
	local parts = {}
	if sides.right then parts[#parts + 1] = ("%s %.2f"):format(L["Right"], sides.right.factor) end
	if sides.left then parts[#parts + 1] = ("%s %.2f"):format(L["Left"], sides.left.factor) end
	return table.concat(parts, " / ")
end
ns.ShoulderSidesText = SidesText

local function Finish(why)
	stepper:Hide()
	if not run then return end
	local held = run.held
	PutBackHeld(held)
	if ns.db then ns.db.shoulderCalibrateHeld = nil end
	if ns.shoulderCalibrateGoOn then ns.shoulderCalibrateGoOn:Hide() end
	local delta = held.zoom - Zoom()
	if math.abs(delta) > 0.1 and ns.CallCameraFunction then
		ns.CallCameraFunction(delta > 0 and "CameraZoomOut" or "CameraZoomIn", math.abs(delta))
	end
	ns.shoulderTestHold = nil
	local done = run
	run = nil
	if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	if why then
		Log(why)
		ns.PadTestBox(L["Calibration stopped"], why, 1, 0.3, 0.3)
		C_Timer.After(8, function() if not run then ns.PadTestBoxHide() end end)
		Changed()
		return
	end
	-- The middle reading, called good if they all agree.
	local list = {}
	for _, factor in ipairs(done.readings) do list[#list + 1] = factor end
	table.sort(list)
	-- (On a mount: each side on its own, its sides differ (ShoulderCam.lua,
	-- MOUNT_SIDE_ESTIMATE): one middle of both was never good, so never used.)
	if done.rider then
		local sides, both, shownSides = {}, true, {}
		for _, side in ipairs({ "right", "left" }) do
			local middle, spread, count = Middle(done.sides[side])
			if middle then
				local good = ns.ShoulderSideGood(middle, spread, count)
				sides[side] = { factor = tonumber(("%.2f"):format(middle)), spread = tonumber(("%.3f"):format(spread)),
					readings = count, good = good }
				shownSides[#shownSides + 1] = ("%s %.2f (%s, spread %.3f, %d)"):format(side, middle,
					good and "good" or "redo", spread, count)
			end
			both = both and sides[side] ~= nil and sides[side].good
		end
		if not (sides.right or sides.left) then
			Log(("%s: no readings"):format(done.key))
			ns.PadTestBox(L["Calibration: not enough readings"], L["Try again somewhere open and flat."], 1, 0.3, 0.3)
			C_Timer.After(10, function() if not run then ns.PadTestBoxHide() end end)
			Changed()
			return
		end
		local db = ns.db
		db.shoulderCalibrations = db.shoulderCalibrations or {}
		db.shoulderCamScales = db.shoulderCamScales or {}
		local first = sides.right or sides.left
		db.shoulderCalibrations[done.key] = { factor = first.factor, spread = first.spread, readings = #list, good = both,
			sides = sides, client = ns.CLIENT, when = date("%Y-%m-%d %H:%M"), zoom = ("%.1f"):format(done.held.zoom),
			rider = done.rider }
		-- (Each side used once it's good; the whole mount's old one dropped.)
		db.shoulderCamScales[done.key] = nil
		for side, c in pairs(sides) do
			db.shoulderCamScales[("%s-%s"):format(done.key, side)] = c.good and c.factor or nil
		end
		if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
		Log(("%s: %s"):format(done.key, table.concat(shownSides, ", ")))
		ns.PadTestBox(("%s: %s"):format(ns.ShoulderKeyName(done.key), SidesText(sides)),
			both and L["Saved, and in use now. Share it from the Calibrate tab."]
				or L["One side's readings disagree: try again somewhere open and flat."],
			both and 0.3 or 1, both and 1 or 0.3, 0.3)
		C_Timer.After(12, function() if not run then ns.PadTestBoxHide() end end)
		Changed()
		return
	end
	if #list < 6 then
		Log(("%s: only %d readings"):format(done.key, #list))
		ns.PadTestBox(L["Calibration: not enough readings"], L["Try again somewhere open and flat."], 1, 0.3, 0.3)
		C_Timer.After(10, function() if not run then ns.PadTestBoxHide() end end)
		Changed()
		return
	end
	local middle = #list % 2 == 1 and list[(#list + 1) / 2] or (list[#list / 2] + list[#list / 2 + 1]) / 2
	local spread = list[#list] - list[1]
	local good = spread <= SPREAD
	local factor = tonumber(("%.2f"):format(middle))
	local db = ns.db
	db.shoulderCalibrations = db.shoulderCalibrations or {}
	db.shoulderCalibrations[done.key] = { factor = factor, spread = tonumber(("%.3f"):format(spread)), readings = #list,
		good = good, client = ns.CLIENT, when = date("%Y-%m-%d %H:%M"), zoom = ("%.1f"):format(done.held.zoom),
		rider = done.rider }
	-- (Used only when good: a doubtful one is kept to look at, not to go by.)
	if good then
		db.shoulderCamScales = db.shoulderCamScales or {}
		db.shoulderCamScales[done.key] = factor
	end
	if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	local shown = {}
	for i, f in ipairs(list) do shown[i] = ("%.2f"):format(f) end
	Log(("%s = %.2f (%s: readings %s, spread %.3f)"):format(done.key, factor, good and "good" or "redo",
		table.concat(shown, " "), spread))
	ns.PadTestBox(("%s: %.2f"):format(ns.ShoulderKeyName(done.key), factor),
		good and L["Saved, and in use now. Share it from the Calibrate tab."]
			or (L["The readings disagree (%.2f apart): try again somewhere open and flat."]):format(spread),
		good and 0.3 or 1, good and 1 or 0.3, 0.3)
	C_Timer.After(12, function() if not run then ns.PadTestBoxHide() end end)
	Changed()
end

local function BeginStep(step)
	run.waited, run.last, run.moved = 0, nil, 0
	SetCVar(SHOULDER, ("%.2f"):format(step[1]))
	if step[2] then
		local delta = step[2] - Zoom()
		if math.abs(delta) > 0.1 and ns.CallCameraFunction then
			ns.CallCameraFunction(delta > 0 and "CameraZoomOut" or "CameraZoomIn", math.abs(delta))
		end
	end
end

local function Box()
	ns.PadTestBox((L["Calibrating: step %d of %d"]):format(run.at, #run.steps),
		L["Stand still and leave the camera alone."], 0.7, 0.7, 0.7)
end

-- The bubble's gone mid-run: a button to say the line again and go on.
local function Wait(why)
	run.paused = true
	stepper:Hide()
	local button = ns.shoulderCalibrateGoOn
	if not button then
		button = CreateFrame("Button", nil, nil, "UIPanelButtonTemplate")
		button:SetFrameStrata("FULLSCREEN_DIALOG")
		button:SetSize(240, 32)
		button:SetScript("OnClick", function(self)
			if not (run and run.paused) then return self:Hide() end
			-- (The line first, the button hidden after: hidden first, the game
			-- blocked the send (ADDON_ACTION_BLOCKED UNKNOWN(), run q2079), while
			-- the test box's buttons said it again and again (q38d0).)
			SendLine()
			self:Hide()
			run.paused, run.hadBubble = nil, nil
			Log(("said again at step %d of %d"):format(run.at, #run.steps))
			Box()
			BeginStep(run.steps[run.at])
			stepper:Show()
		end)
		ns.shoulderCalibrateGoOn = button
	end
	button:SetText(L["Say it again and go on"])
	button:ClearAllPoints()
	button:SetPoint("TOP", UIParent, "TOP", 0, -260)
	button:SetScale(UIParent:GetEffectiveScale())
	button:Show()
	ns.PadTestBox((L["Calibrating: step %d of %d"]):format(run.at, #run.steps),
		L["The bubble's gone: click the button below to go on."], 0.3, 1, 0.3)
	Log(("waiting at step %d of %d (%s)"):format(run.at, #run.steps, tostring(why)))
end

ns.SetOnUpdate(stepper, function(_, elapsed)
	if not run then
		stepper:Hide()
		return
	end
	run.tick = (run.tick or 0) + elapsed
	if run.tick < SAMPLE then return end
	local dt = run.tick
	run.tick = 0
	if InCombatLockdown() then return Finish(L["A fight started."]) end
	if UnitExists("target") then return Finish(L["You picked a target: clear it (Esc) and start again."]) end
	-- (Dev: a test loses the bubble at this step once, to run the Say it again
	-- path, ShoulderCamTest.lua's shouldercalgoon; nil for players.)
	if ns.shoulderCalibrateLoseAt == run.at and not run.lost then
		run.lost = true
		return Wait("lost on purpose (test)")
	end
	local x, why = BubbleSpot()
	run.waited = run.waited + dt
	if not x then
		if run.hadBubble or run.waited > 1.5 then Wait(why) end
		return
	end
	run.hadBubble = true
	if run.last and math.abs(x - run.last) > 0.001 then run.moved = run.waited end
	run.last = x
	if run.waited >= SETTLE and (run.waited - run.moved >= STILL or run.waited >= SETTLE_MOST) then
		local step = run.steps[run.at]
		if step[1] == 0 then run.baseline = x end
		local shift = run.baseline and x - run.baseline
		local want = WorkedOut(step[1])
		local factor = shift and math.abs(want) > 0.001 and shift / want or nil
		if factor then
			run.readings[#run.readings + 1] = factor
			local side = run.sides[step[1] < 0 and "left" or "right"]
			side[#side + 1] = factor
		end
		Log(("step %d: offset %.2f zoom %.2f: bubble x %.3f, real/worked-out %s"):format(run.at, step[1], Zoom(), x,
			factor and ("%.2f"):format(factor) or "?"))
		run.at = run.at + 1
		if run.steps[run.at] then
			Box()
			BeginStep(run.steps[run.at])
		else
			Finish()
		end
	end
end)

-- Why it can't start now, or nil.
local function CantStart()
	if run then return L["It's already running."] end
	if InCombatLockdown() then return L["Not in a fight."] end
	-- (On a mount it measures the mount: standing, on the ground.)
	if IsMounted and ns.Flag(IsMounted()) then
		if IsFlying and ns.Flag(IsFlying()) then return L["Land first: stand still on the ground."] end
		if not (ns.ShoulderMountNow and ns.ShoulderMountNow()) then return L["This mount can't be read here."] end
	end
	if UnitExists("target") then return L["Clear your target first (Esc)."] end
	if not (C_ChatBubbles and C_ChatBubbles.GetAllChatBubbles) then return L["This client can't read chat bubbles."] end
	-- (Chat bubbles in dungeons, raids and battlegrounds are locked to addons.)
	if IsInInstance and ns.Flag(IsInInstance()) then return L["Not in a dungeon, raid or battleground."] end
end
ns.ShoulderCalibrateCantStart = CantStart

-- Starts it (from a click: the line needs one).
local function Start()
	local why = CantStart()
	if why then
		ns.Print(why)
		return
	end
	-- (Steps past the farthest the camera goes here left out.)
	local farthest = 15 * (tonumber(GetCVar("cameraDistanceMaxZoomFactor")) or 1) + 0.5
	local steps = {}
	for _, step in ipairs(STEPS) do
		if not step[2] or step[2] <= farthest then steps[#steps + 1] = step end
	end
	local key, _, foot, mount = "?", nil, nil, nil
	if ns.ShoulderModelKey then key, _, foot, mount = ns.ShoulderModelKey() end
	-- (WoW Forever's gamepad UI on: the game's own centering lies over yours,
	-- so ours is laid over that, and yours isn't touched. Core.lua's PAD_LAID.)
	local pad = ns.PadLays(CENTERED)
	run = { key = key, rider = mount and foot or nil, steps = steps, at = 1, readings = {}, sides = { left = {}, right = {} },
		held = { offset = GetCVar(SHOULDER), centered = not pad and GetCVar(CENTERED) or nil, zoom = Zoom(),
			bubbles = GetCVar("chatBubbles"), reduce = not pad and GetCVar(REDUCE) or nil,
			pad = pad and GetCVar(CENTERED) or nil } }
	local saved = {}
	for k, v in pairs(run.held) do saved[k] = v end
	saved.pad = nil -- (a reload brings the game's own back)
	ns.db.shoulderCalibrateHeld = saved
	SetCVar("chatBubbles", "1")
	if pad then
		ns.LayPadTemp(CENTERED, "0") -- (Reduce: the gamepad UI's is 0 already)
	else
		SetCVar(REDUCE, "0")
		SetCVar(CENTERED, "0")
	end
	ns.shoulderTestHold = true
	Log(("%s starting: offset %s, zoom %.2f, cameraFov %s"):format(key, tostring(run.held.offset), Zoom(),
		tostring(GetCVar("cameraFov"))))
	SendLine()
	Box()
	BeginStep(steps[1])
	stepper:Show()
	Changed()
end

-- A run cut off by a reload or logout: what it changed back at the next
-- login, then the Shoulder Cam's own settings over it again.
local leftover = CreateFrame("Frame")
leftover:RegisterEvent("PLAYER_ENTERING_WORLD")
leftover:SetScript("OnEvent", function(self)
	self:UnregisterAllEvents()
	local held = ns.db and ns.db.shoulderCalibrateHeld
	if type(held) ~= "table" then return end
	ns.db.shoulderCalibrateHeld = nil
	PutBackHeld(held)
	Log("a run was cut off: chat bubbles, Keep Character Centered and the motion sickness option put back")
	if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
end)

-- Logging out mid-run: back now, so they're never left as the run had them
-- by Cinematic not loading again. (One the Shoulder Cam had written before the
-- run: its own note of yours, not what the run found. One the game refuses
-- stays in the note, for the next login; the rest still go back.)
ns.OnLogout(function()
	local held = ns.db and ns.db.shoulderCalibrateHeld
	if type(held) ~= "table" then return end
	local yours = ns.db.shoulderCamYours or {}
	local back = { [SHOULDER] = yours[SHOULDER] or held.offset, [CENTERED] = yours[CENTERED] or held.centered,
		chatBubbles = held.bubbles, [REDUCE] = yours[REDUCE] or held.reduce }
	if ns.GiveBackNoted(back) then
		ns.db.shoulderCalibrateHeld = nil
	else
		held.offset, held.centered, held.bubbles, held.reduce = back[SHOULDER], back[CENTERED], back.chatBubbles, back[REDUCE]
	end
end)

function ns.ShoulderCalibrateStop()
	if run then Finish(L["Stopped."]) end
end

-- The button's click: the warning first, its Yes starts it.
function ns.ShoulderCalibrateAsk()
	local why = CantStart()
	if why then
		ns.Print(why)
		return
	end
	if not StaticPopupDialogs.CINEMATIC_SHOULDER_CALIBRATE then
		StaticPopupDialogs.CINEMATIC_SHOULDER_CALIBRATE = {
			text = L["Calibrate the Shoulder Cam for %s?\n\nIt says a line in /say a few times (everyone near you " ..
				"sees it), so somewhere quiet is best. Stand still on open, flat ground and leave the camera " ..
				"alone for about 10 seconds."],
			button1 = YES or L["Yes"], button2 = NO or L["No"],
			OnAccept = function() Start() end,
			timeout = 0, whileDead = false, hideOnEscape = true,
		}
	end
	local key = ns.ShoulderModelKey and ns.ShoulderModelKey() or "?"
	ns.ShowPopup("CINEMATIC_SHOULDER_CALIBRATE", ns.ShoulderKeyName(key))
end
-- (The dev command: typed, so it can talk without the popup's click.)
ns.ShoulderCalibrateStart = Start
-- (Whether a run's going: the kit test waits on it.)
function ns.ShoulderCalibrateRunning() return run ~= nil end

-- Your measurements on one line, to paste to us:
-- CINECAL1 <client> <version> <key>=<factor>/<spread>/<readings>[/redo][/rider] ...
-- (A mount's key is mount<ID>; its rider, Race-sex, is put last.)
function ns.ShoulderCalibrationLine()
	local list = ns.db and ns.db.shoulderCalibrations or {}
	local keys = {}
	for key in pairs(list) do keys[#keys + 1] = key end
	table.sort(keys)
	local parts = {}
	for _, key in ipairs(keys) do
		local c = list[key]
		-- (A mount measured per side: mount<ID>-right=... and mount<ID>-left=...)
		if type(c) == "table" and type(c.sides) == "table" then
			for _, side in ipairs({ "right", "left" }) do
				local s = c.sides[side]
				if type(s) == "table" and s.factor then
					parts[#parts + 1] = ("%s-%s=%.2f/%.3f/%d%s%s"):format(key, side, s.factor, s.spread or 0, s.readings or 0,
						s.good and "" or "/redo", type(c.rider) == "string" and ("/" .. c.rider) or "")
				end
			end
		elseif type(c) == "table" and c.factor then
			parts[#parts + 1] = ("%s=%.2f/%.3f/%d%s%s"):format(key, c.factor, c.spread or 0, c.readings or 0,
				c.good and "" or "/redo", type(c.rider) == "string" and ("/" .. c.rider) or "")
		end
	end
	if #parts == 0 then return nil end
	local getMeta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
	local version = getMeta and getMeta(ADDON_NAME, "Version") or "?"
	return ("CINECAL1 %s %s %s %s"):format(ns.CLIENT or "?", tostring(version), date("%Y-%m-%d"), table.concat(parts, " "))
end

-- A row reset: its measurement off (the built-in one, or the race's, goes
-- back in use) and its own offsets with it (the page's sliders again: the
-- user, 2026-12-10, "Reset clears the whole row").
function ns.ShoulderCalibrationReset(key)
	local db = ns.db
	if db.shoulderCalibrations then db.shoulderCalibrations[key] = nil end
	if db.shoulderCamScales then
		db.shoulderCamScales[key] = nil
		db.shoulderCamScales[key .. "-right"], db.shoulderCamScales[key .. "-left"] = nil, nil -- (a mount's sides)
	end
	if db.shoulderCamForms then db.shoulderCamForms[key] = nil end
	if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	Log(("%s reset"):format(key))
	Changed()
end

-- A form's own Horizontal (which "spot", 5-40%) or Vertical ("height",
-- -100 to 100%) offset, over the page's slider (ns.ShoulderFormOffsets reads it),
-- or its typed size ("size"; a mount's per side, "right" and "left": ScaleOf
-- reads it); value nil: back to the page's, or the measured or built-in size.
-- An entry left empty goes.
-- ({ least, most, decimals kept }: each typed, an offset as a share to 4
-- places (27.25% = 0.2725), a size to 4 places.)
local FORM_RANGE = { spot = { 0.05, 0.4, 4 }, height = { -1, 1, 4 }, size = { 0.05, 10, 4 }, right = { 0.05, 10, 4 },
	left = { 0.05, 10, 4 } }
function ns.ShoulderFormOffsetSet(key, which, value)
	local db, range = ns.db, FORM_RANGE[which]
	if not (db and range and key) then return end
	db.shoulderCamForms = db.shoulderCamForms or {}
	local own = db.shoulderCamForms[key] or {}
	if value then
		local places = 10 ^ range[3]
		value = math.floor(math.max(range[1], math.min(range[2], value)) * places + 0.5) / places
	end
	own[which] = value
	db.shoulderCamForms[key] = next(own) and own or nil
	if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	Log(("%s own %s %s"):format(key, which, tostring(value or "page's")))
	Changed()
end

-- The Calibrate tab: built by the Shoulder Cam page (ShoulderCam.lua).
function ns.BuildShoulderCalibrateTab(host, kit)
	local top = CreateFrame("Frame", nil, host)
	top:SetSize(1, 1)
	top:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 1)
	local stack = kit.Stack(top, "check")
	stack:Header(host, L["Calibrate"])
	stack:Note(host, L["If your character sits too far to the side or too close to the middle, calibrate it. Do it on " ..
		"foot, in each form and on each mount. Share sends us your numbers so everyone gets them. Type in a row's " ..
		"boxes to give that form its own size and offsets."], 440)
	local now = stack:Add(kit.Label(host, "GameFontNormal", ""), "label")
	now:SetWidth(440)
	now:SetJustifyH("LEFT")
	local go = CreateFrame("Button", nil, host, "UIPanelButtonTemplate")
	go:SetSize(150, 24)
	go:SetText(L["Calibrate"])
	if ns.SkinButton then ns.SkinButton(go) end
	stack:Add(go, "label")
	go:SetScript("OnClick", function()
		if run then ns.ShoulderCalibrateStop() else ns.ShoulderCalibrateAsk() end
	end)
	kit.Tooltip(go, L["Measures your current form or mount; stand still for 10 seconds while it says a line in /say."])
	local share = CreateFrame("Button", nil, host, "UIPanelButtonTemplate")
	share:SetSize(150, 24)
	share:SetText(L["Share"])
	if ns.SkinButton then ns.SkinButton(share) end
	share:SetPoint("LEFT", go, "RIGHT", 10, 0)
	share:SetScript("OnClick", function()
		local line = ns.ShoulderCalibrationLine()
		if line and ns.ShowCameraShare then ns.ShowCameraShare(line, L["Your Shoulder Cam measurements"]) end
	end)
	kit.Tooltip(share, L["Your measurements on one line: copy it and paste it to us on Discord or GitHub."])
	-- (Follow strength: a calibration of where you are on screen, so here, by the
	-- measuring: on the Follow HUD tab till mock C, the user 2026-12-11. Above Your
	-- forms, whose rows grow as forms are measured.)
	stack:Header(host, L["Follow HUD"])
	local strength = stack:Add(kit.Slider(host, "shoulderCamFramesStrength", L["Follow strength"], 0, 200, 5,
		"%d%%", 100, function() if ns.ShoulderFollowWake then ns.ShoulderFollowWake() end end), "slider")
	kit.Tooltip(strength, L["How far the frames slide; adjust it if they land short of you or past you."])
	kit.GreyUnless(strength, function() return ns.PageSetting("shoulderCam") and ns.GetDB().shoulderCamFrames end)

	stack:Header(host, L["Your forms"])
	-- (A table: who, form, size, how sure, its own Horizontal and Vertical
	-- offsets, and a Reset each. Columns' x from the row's left. The date
	-- went into Result's tooltip for the offsets' room: the Menu Lab had the
	-- table 77 past the page's edge with it.)
	-- (Size: a mount's side letter, then a box wide enough for "1.2346".)
	local COLS = { who = 0, what = 120, size = 206, sure = 290, h = 358, v = 448, reset = 540 }
	local WIDE = 596
	local head = CreateFrame("Frame", nil, host)
	head:SetSize(WIDE, 16)
	stack:Add(head, "label")
	local function HeadText(text, x)
		local label = head:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		label:SetPoint("LEFT", head, "LEFT", x, 0)
		label:SetText(text)
	end
	HeadText(L["Character"], COLS.who)
	HeadText(L["Form"], COLS.what)
	HeadText(L["Size"], COLS.size)
	HeadText(L["Result"], COLS.sure)
	HeadText(L["Horizontal"], COLS.h)
	HeadText(L["Vertical"], COLS.v)
	local rows = {}
	-- A number with as many decimals as it has, up to 4: 0.87, 1.2346, 2.
	local function Places(value)
		local text = ("%.4f"):format(value):gsub("0+$", ""):gsub("%.$", "")
		return text
	end
	-- One kind of box for a row's numbers, the size and both offsets (the
	-- user, 2026-12-10: "the same edit box as size"): type, then Enter uses
	-- it; empty and Enter: back to the page's offset, or the measured or
	-- built-in size; Escape or a click away: shown as saved again. White:
	-- this form's own (or measured); grey: followed. which: the field, or a
	-- function giving it (a mount's size: your side's). percent: typed and
	-- shown as a percent, kept as a share; the "%" a label after the box, not
	-- in it (the user, 2026-12-11).
	local function SizeField(row) return row.sizeWhich end -- ("size", or a mount's "right" or "left")
	local function NumberBox(row, x, which, least, most, percent, title, tip)
		local box = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
		if ns.SkinEditBox then ns.SkinEditBox(box) end
		box:SetSize(56, 18)
		box:SetPoint("LEFT", row, "LEFT", x, 0)
		box:SetAutoFocus(false)
		box:SetMaxLetters(8)
		box:SetScript("OnEnterPressed", function(self)
			local text = (self:GetText() or ""):gsub(",", "."):gsub("[%s%%]", "")
			local value = tonumber(text)
			local field = type(which) == "function" and which(row) or which
			if text == "" then
				ns.ShoulderFormOffsetSet(row.key, field, nil)
			elseif value and value >= least and value <= most then
				ns.ShoulderFormOffsetSet(row.key, field, percent and value / 100 or value)
			else
				Log(("%s %s %q not taken (%s to %s)"):format(tostring(row.key), tostring(field), text, least, most))
			end
			self:ClearFocus()
		end)
		if percent then
			box.unit = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			box.unit:SetPoint("LEFT", box, "RIGHT", 3, 0)
			box.unit:SetText("%")
		end
		box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
		box:SetScript("OnEditFocusLost", Changed) -- (shown as saved again)
		box:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(title, 1, 0.82, 0)
			GameTooltip:AddLine(tip, 1, 1, 1, true)
			if which == SizeField and row.sidesText then GameTooltip:AddLine(row.sidesText, 0.6, 0.6, 0.6, true) end
			GameTooltip:Show()
		end)
		box:SetScript("OnLeave", GameTooltip_Hide)
		-- value: shown (nil: none); own: this form's own or measured (white).
		-- (Not while you type in it: a form change mid-word keeps your word.)
		function box.Fill(value, own)
			box.own = own and true or false
			if box:HasFocus() then return end
			box:SetText(value and Places(percent and value * 100 or value) or "")
			box:SetCursorPosition(0)
			local shade = own and 1 or 0.62
			box:SetTextColor(shade, shade, shade)
		end
		return box
	end
	local function Cell(row, x, width, font)
		local text = row:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
		text:SetPoint("LEFT", row, "LEFT", x, 0)
		text:SetWidth(width)
		text:SetJustifyH("LEFT")
		text:SetWordWrap(false)
		return text
	end
	local function Row(i)
		if rows[i] then return rows[i] end
		local row = CreateFrame("Frame", nil, host)
		row:SetSize(WIDE, 22)
		row:SetPoint("TOPLEFT", i == 1 and head or rows[i - 1], "BOTTOMLEFT", 0, i == 1 and -4 or 0)
		-- (Every other row a faint band, for the eye along it.)
		if i % 2 == 0 then
			local band = row:CreateTexture(nil, "BACKGROUND")
			band:SetAllPoints()
			band:SetColorTexture(1, 1, 1, 0.04)
		end
		row.who = Cell(row, COLS.who + 2, COLS.what - COLS.who - 6)
		row.what = Cell(row, COLS.what, COLS.size - COLS.what - 6)
		-- The size, typed (the user, 2026-12-10: up to 4 decimals). A mount's
		-- for the side your camera's on now (R or L before it): its sides differ.
		row.side = Cell(row, COLS.size, 12, "GameFontNormalSmall")
		row.sizeBox = NumberBox(row, COLS.size + 18, SizeField, 0.05, 10, false, L["Size"],
			L["Type a size from 0.05 to 10, up to 4 decimals, then press Enter. Empty: the measured or built-in one again."])
		row.sure = Cell(row, COLS.sure, COLS.h - COLS.sure - 6, "GameFontHighlightSmall")
		-- (This form's own offsets, as a share of the screen, over the page's
		-- sliders: the same ranges as theirs.)
		row.h = NumberBox(row, COLS.h + 6, "spot", 5, 40, true, L["Horizontal"],
			L["This form's own Horizontal offset, 5 to 40%, then press Enter. Empty: the Shoulder Cam page's again."])
		row.v = NumberBox(row, COLS.v + 6, "height", -100, 100, true, L["Vertical"],
			L["This form's own Vertical offset, -100 to 100%, then press Enter. Empty: the Shoulder Cam page's again."])
		-- (When it was measured: Result's tooltip.)
		row.sureHit = CreateFrame("Frame", nil, row)
		row.sureHit:SetPoint("LEFT", row, "LEFT", COLS.sure, 0)
		row.sureHit:SetSize(COLS.h - COLS.sure - 6, 18)
		row.sureHit:EnableMouse(true)
		row.sureHit:SetScript("OnEnter", function(self)
			if not row.when then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText((L["Measured %s"]):format(row.when), 1, 1, 1)
			GameTooltip:Show()
		end)
		row.sureHit:SetScript("OnLeave", GameTooltip_Hide)
		row.reset = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
		row.reset:SetSize(56, 18)
		row.reset:SetPoint("LEFT", row, "LEFT", COLS.reset, 0)
		row.reset:SetText(L["Reset"])
		if ns.SkinButton then ns.SkinButton(row.reset) end
		row.reset:SetScript("OnClick", function() ns.ShoulderCalibrationReset(row.key) end)
		kit.Tooltip(row.reset, L["Clears this row: the built-in size and the page's offsets again."])
		-- (The form you're in now: a faint gold band, over the stripe.)
		row.mark = row:CreateTexture(nil, "BACKGROUND", nil, 1)
		row.mark:SetAllPoints()
		row.mark:SetColorTexture(1, 0.82, 0, 0.08)
		rows[i] = row
		return row
	end
	ns.shoulderCalibrateRows = rows -- (the kit test reads the grid as shown)

	-- Where the size in use came from, short, for a row not measured here.
	local function FromWord(from)
		from = tostring(from)
		if from:find("^built in") then return ("|cff9d9d9d%s|r"):format(L["Built in"]) end
		if from:find("^estimated") then return ("|cff9d9d9d%s|r"):format(L["Estimated"]) end
		return "|cff9d9d9d-|r"
	end

	local function Refresh()
		local key = ns.ShoulderModelKey and ns.ShoulderModelKey() or "?"
		local scale, from = 1, "?"
		-- (Your side's: a mount's sides differ.)
		local side = ns.db and ns.db.shoulderCamSide == "left" and "left" or "right"
		if ns.ShoulderModelScale then scale, from = ns.ShoulderModelScale(side) end
		now:SetText((L["You now: |cffffffff%s|r, size |cffffffff%s|r |cff9d9d9d(%s)|r"]):format(
			ns.ShoulderKeyName(key), Places(scale), tostring(from)))
		go:SetText(run and L["Stop"] or L["Calibrate"])
		local db = ns.db or {}
		local list = db.shoulderCalibrations or {}
		local forms = db.shoulderCamForms or {}
		local pageSpot, pageHeight = tonumber(db.shoulderCamSpot) or 0.2, tonumber(db.shoulderCamHeight) or 0
		-- (Rows: the form you're in now first, always, so it can get its own
		-- offsets unmeasured; then every measured form and every form with
		-- its own offsets, sorted.)
		local keys, seen = { key }, { [key] = true }
		local rest = {}
		for k in pairs(list) do if not seen[k] then seen[k] = true; rest[#rest + 1] = k end end
		for k in pairs(forms) do if not seen[k] then seen[k] = true; rest[#rest + 1] = k end end
		table.sort(rest)
		for _, k in ipairs(rest) do keys[#keys + 1] = k end
		local measured = 0
		for i, k in ipairs(keys) do
			local c, own = list[k], forms[k]
			local row = Row(i)
			row.key = k
			row.who:SetText((KeyParts(k)))
			row.what:SetText(select(2, KeyParts(k)))
			own = type(own) == "table" and own or nil
			-- (The size's box: a mount's for your side now, R or L before it.)
			local mount = k:find("^mount%d+$") ~= nil
			row.sizeWhich = mount and side or "size"
			row.side:SetText(mount and (side == "left" and L["L"] or L["R"]) or "")
			local typed = own and tonumber(own[row.sizeWhich])
			local size, sizeOwn
			row.sidesText = type(c) == "table" and type(c.sides) == "table" and SidesText(c.sides) or nil
			if type(c) == "table" then
				measured = measured + 1
				local sideOf = mount and type(c.sides) == "table" and c.sides[side]
				-- (A mount measured with sides: your side's, none if it has
				-- none; a form, or a mount measured before mounts had sides:
				-- its one factor, as ScaleOf uses. Fix card
				-- 2026-12-10-calibrate-size-old-mount.md.)
				local factor
				if mount and type(c.sides) == "table" then
					factor = sideOf and sideOf.factor
				else
					factor = c.factor
				end
				size, sizeOwn = tonumber(factor), true
				-- (A mount per side: a good side's used even when the other isn't.)
				local some = type(c.sides) == "table" and ((c.sides.right and c.sides.right.good) or (c.sides.left and c.sides.left.good))
				row.sure:SetText(c.good and ("|cff60e060%s|r"):format(L["Good"])
					or some and ("|cffffd040%s|r"):format(L["One side"])
					or ("|cffff8040%s|r"):format(L["Not used"]))
				row.when = tostring(c.when or ""):match("^%S+")
			elseif k == key then
				-- (Not measured: the size in use now, and where it's from.)
				size = scale
				row.sure:SetText(FromWord(from))
				row.when = nil
			else
				-- (Not measured and not the form you're in: its size isn't
				-- worked out here, so none shown.)
				size = nil
				row.sure:SetText("|cff9d9d9d-|r")
				row.when = nil
			end
			if typed then
				size, sizeOwn = typed, true
				row.sure:SetText(("|cffffd040%s|r"):format(L["Edited"]))
			end
			row.sizeBox.Fill(size, sizeOwn)
			local ownSpot, ownHeight = own and tonumber(own.spot), own and tonumber(own.height)
			row.h.Fill(ownSpot or pageSpot, ownSpot ~= nil)
			row.v.Fill(ownHeight or pageHeight, ownHeight ~= nil)
			row.reset:SetShown(type(c) == "table" or own ~= nil)
			row.mark:SetShown(k == key)
			row:Show()
		end
		for i = #keys + 1, #rows do rows[i]:Hide() end
		share:SetEnabled(measured > 0)
	end
	kit.AddControl({ debugName = "shoulder calibrate tab", owner = host, Refresh = Refresh })
	ns.ShoulderCalibrateChanged = function() if host:IsVisible() then Refresh() end end
	-- (Shifting form with the tab open: "You now" follows.)
	local watch = CreateFrame("Frame", nil, host)
	watch:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
	watch:RegisterUnitEvent("UNIT_MODEL_CHANGED", "player")
	watch:RegisterEvent("PLAYER_MOUNT_DISPLAY_CHANGED")
	watch:SetScript("OnEvent", function() if host:IsVisible() then C_Timer.After(0.3, Refresh) end end)
	host:HookScript("OnShow", Refresh)
end
end) -- (ns.Module "cameras")
