-- Shoulder Cam tests (dev copy only): /cine debug shoulder <what>, each a line
-- or more in the saved log (category "shoulder"), so a run's read from the
-- file after a /reload. Tools/shoulder-test-plan.md has the runs.
--
-- A kit test (Dev/TestKit.lua, at the end of this file): the word typed
-- picks its one step (the kit's box, Skip step and Stop, context line,
-- undo, DONE; the kit's log in CinematicDB.shoulderTestLog, each run's own
-- lines in the main log and its ns.db list as before). Each run's boxes go
-- on the kit's box, its PASS / FAIL lines are the kit's verdicts (a run that
-- judges nothing: a PASS when it ends), its "/reload, then check log" box
-- the kit's DONE, and Stop (or the word typed again) stops it. Steps:
--   1 help (no word): the Shoulder Cam now, and the words
--   2-15 scan, frames, watch, quiet, try, padscan, swingsize (sizes), on,
--     off, left, right, spot, strength, layout: done at once, hands off
--   16 sweep: Start and Say it again buttons (it talks: a click)
--   17 calibrate: the player copy's run from a Calibrate button, judged
--   18-19 cams, prdcheck: hands off
--   20-44 walls, forms, shift, map, zoomcurve, mounts, aimclick, drag,
--     follow, lock, angles, selftarget, selfdodge, durations, partyself,
--     selfwhere, selfframe, standin, selfclicks, fakeselftest, fakeself,
--     today, profiletest, selfpair, selfdump: follow the box
--   45 other: a word another file adds (selffront), handed to its own run
-- Each run's own timers and checks are as they were (below, word by word).
--
-- on, off, left, right, spot <percent>, strength <percent>: set it from chat
--   (kept: the kit doesn't put these back).
-- scan: every camera setting the client has, its default, who you are.
-- frames: where the frames that follow you are anchored, and can they move.
-- watch: (again to stop; stays on over a reload) every change to a camera
--   setting and who made it, the warning popup, mounts and forms, and each
--   session's values at login. For "what keeps writing that?".
-- sweep offsets|zoom|ease|calibrate|height: measures where you really are on screen.
--   It says a line (the game puts your chat bubble right over you), then steps
--   the offset or the zoom and reads the bubble. A bubble doesn't last: when
--   it's gone the sweep waits, and Say it again says another line and goes on.
-- quiet: (stays on over a reload; again and /reload to stop) stops the game
--   hearing the event that brings up the experimental warning, as DynamicCam
--   and DialogueUI do, to see if that keeps it away here. For testing so far.
-- try pitch|head|enemy|interact|walls|off: one of the game's other experimental
--   camera settings on (again: off), for a look. "try off" puts all back.
-- walls: two timed doorway walks (as is, then the wall setting), every frame's
--   distance and offset, then verdicts: "check log".
local _, ns = ...

local SETTLE = 0.6     -- seconds a step waits at least (the game eases over in about 0.3: Run 3)
local STILL = 0.3      -- ...and until the bubble's been still this long (a zoom takes longer)
local SETTLE_MOST = 4  -- ...but never longer than this
local EASE_TIME = 1.2  -- seconds the ease run follows one step for
local SAMPLE = 0.05    -- seconds between bubble reads
-- (Long, in case a longer line's bubble lasts longer: each sweep logs how long it did.)
local LINE = "Testing my camera, please ignore this line of text for a moment. I am measuring where my " ..
	"character sits on the screen while the camera moves over my shoulder, so it needs a bubble that " ..
	"stays up a little while. Thanks for your patience!"
local SHOULDER, CENTERED = "test_cameraOverShoulder", "CameraKeepCharacterCentered"
local REDUCE = "CameraReduceUnexpectedMovement"

local CAMERA_CVARS = { SHOULDER, CENTERED, REDUCE, "test_cameraDynamicPitch", "test_cameraDynamicPitchBaseFovPad",
	"test_cameraDynamicPitchBaseFovPadDownScale", "test_cameraDynamicPitchBaseFovPadFlying",
	"test_cameraDynamicPitchSmartPivotCutoffDist", "test_cameraHeadMovementStrength",
	"test_cameraHeadMovementRangeScale", "test_cameraHeadMovementMovingStrength",
	"test_cameraHeadMovementStandingStrength", "test_cameraHeadMovementMovingDampRate",
	"test_cameraHeadMovementStandingDampRate", "test_cameraHeadMovementFirstPersonDampRate",
	"test_cameraHeadMovementDeadZone", "test_cameraTargetFocusEnemyEnable",
	"test_cameraTargetFocusEnemyStrengthPitch", "test_cameraTargetFocusEnemyStrengthYaw",
	"test_cameraTargetFocusInteractEnable", "test_cameraTargetFocusInteractStrengthPitch",
	"test_cameraTargetFocusInteractStrengthYaw", "cameraFov", "cameraDistanceMaxZoomFactor",
	"cameraZoomSpeed", "cameraSmoothStyle", "cameraPivot", "cameraIndirectVisibility", "cameraIndirectOffset" }
local WATCHED = {}
for _, name in ipairs(CAMERA_CVARS) do WATCHED[name:lower()] = true end

local FOLLOW_FRAMES = { "PlayerCastingBarFrame", "CastingBarFrame", "GamepadPlayerCastingBarFrame",
	"PersonalResourceDisplayFrame", "CinematicPersonalResource" }

local TRIES = {
	pitch = { test_cameraDynamicPitch = "1" }, head = { test_cameraHeadMovementStrength = "1" },
	enemy = { test_cameraTargetFocusEnemyEnable = "1" }, interact = { test_cameraTargetFocusInteractEnable = "1" },
	-- (Walls: the camera may sit this far into what's between you and it before
	-- it's pushed in, so a wall beside you no longer jerks it in and out.)
	walls = { cameraIndirectVisibility = "1", cameraIndirectOffset = "10" },
}

-- The test kit (Dev/TestKit.lua) runs each word as a step of the "shoulder"
-- kit test (at the end of this file). While one runs, the runs here report
-- to it: their boxes go on the kit's box (KitBox), their PASS / FAIL lines
-- become its verdicts (ToKit), and its Stop ends them.
local kitMode -- { run, word, words, seen, verdicts, printed, key, hidden, boxDone }
local kitCalling -- (the kit calling ns.ShoulderTest: kitMode kept)
local Running = {} -- [word] = function() return true while that word's run goes end
local function KitRun()
	local run = kitMode and kitMode.run
	if not run or run.stopped or not (ns.TestKit and ns.TestKit.Running() == run) then return nil end
	return run
end
local function Judge(run, piece)
	local m = kitMode
	if m.seen[piece] then return end
	local fail, pass = piece:find("%f[%w]FAIL%f[%W]"), piece:find("%f[%w]PASS%f[%W]")
	if fail or pass then
		m.seen[piece], m.verdicts = true, m.verdicts + 1
		run:Verdict(not fail, piece)
	elseif piece:find("%f[%w]UNSURE%f[%W]") or piece:find("CAN'T TELL", 1, true) then
		m.seen[piece], m.verdicts = true, m.verdicts + 1
		run:Skip(piece)
	elseif piece:find("VERDICT", 1, true) or piece:lower():find("^verdicts?:") then
		m.seen[piece] = true
		run:Log(piece)
	end
end
-- A run's line: its PASS / FAIL as the kit's verdict (each once), a line of
-- several ("verdicts: a PASS; b FAIL") judged piece by piece.
local function ToKit(text)
	local run = KitRun()
	if not run or type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return end
	local count = 0
	for _, word in ipairs({ "%f[%w]PASS%f[%W]", "%f[%w]FAIL%f[%W]", "%f[%w]UNSURE%f[%W]", "CAN'T TELL" }) do
		count = count + select(2, text:gsub(word, ""))
	end
	local list = (text:gsub("^verdicts?: ", "")) -- (a list of the ones already judged, as they came)
	if count > 1 then
		for piece in (list .. "; "):gmatch("(.-); ") do Judge(run, piece) end
	else
		Judge(run, count == 1 and list or text)
	end
end

local function Log(text)
	ns.Log("shoulder", text)
	ToKit(text)
end
local Forms -- (below)
local function Say(text)
	Log(text)
	ns.Print("shoulder: " .. text)
end
-- (Any of what's read here can be secret on some clients: never compared.)
local function Text(value)
	local ok, text = pcall(tostring, value)
	return ok and text or "secret"
end

-- A run's box: on the kit's box while a kit run goes (a new box a new
-- prompt; the same one with new numbers, a countdown, just its line
-- changed), its last "/reload, then check log" box the kit's DONE instead.
-- After a kit run's end, a late box or hide of its run is dropped (the
-- kit's own box stays); outside the kit, the box as ever.
local function KitBox(head, sub, r, g, b)
	local run = KitRun()
	if not run then
		if kitMode then return end
		return ns.PadTestBox(head, sub, r, g, b)
	end
	local m = kitMode
	head, sub = Text(head), sub ~= nil and Text(sub) or nil
	local all = (head .. " " .. (sub or "")):lower()
	if all:find("/reload", 1, true) or all:find("check log", 1, true) then
		m.boxDone = true
		run:Log(("its last box: %s | %s"):format(head, sub or ""))
		if sub then ToKit(sub) end
		return
	end
	local box = ns.padTestBox
	local key = head .. "\n" .. (sub or ""):gsub("%d+", "#")
	if key ~= m.key or not box then
		m.key = key
		local grey = r and g and b and math.abs(r - g) < 0.05 and math.abs(g - b) < 0.05
		local quiet = all:find("hands off", 1, true) or all:find("just wait", 1, true) or all:find("wait...", 1, true)
		-- ("TARGET THE ENEMY now, then hands off" is your turn: the kit's own
		-- read of the box's words, head and line both.)
		local asks = ns.TestKit.AsksFirst and ns.TestKit.AsksFirst(head .. " " .. (sub or ""))
		run:Prompt(head, sub, nil, nil, (grey or quiet) and not asks and true or nil)
	else
		box.sub:SetText(sub or "")
		if box.Fit then box:Fit() end
		box:Show()
	end
	m.hidden = nil
end
local function KitBoxHide()
	if kitMode and not KitRun() then return end
	if ns.PadTestBoxHide then ns.PadTestBoxHide() end
	-- (Hidden for a run's screenshot: back a second on, if it wasn't shown again.)
	local m = kitMode
	if m then
		m.hidden = true
		C_Timer.After(1, function()
			if kitMode == m and m.hidden and KitRun() and ns.padTestBox then ns.padTestBox:Show() end
		end)
	end
end

-- Who you are now: what the game's offset scales with (race, mount, form).
local function Who()
	local _, race = UnitRace("player")
	local form = GetShapeshiftFormID and GetShapeshiftFormID()
	local mounted = IsMounted and ns.Flag(IsMounted())
	local mount = ""
	if mounted and C_MountJournal and C_MountJournal.GetMountIDs then
		for _, id in ipairs(C_MountJournal.GetMountIDs()) do
			local name, _, _, active = C_MountJournal.GetMountInfoByID(id)
			if ns.Flag(active) then
				mount = " " .. Text(name)
				break
			end
		end
	end
	return ("%s sex %s, form %s, %s%s, indoors %s, in combat %s"):format(Text(race), Text(UnitSex("player")), Text(form),
		mounted and "mounted" or "on foot", mount, Text(IsIndoors and ns.Flag(IsIndoors())), Text(InCombatLockdown()))
end

local function Zoom() return GetCameraZoom and GetCameraZoom() or 0 end
-- A list of verdict lines joined, any secret one (a name in a fight) put in
-- words: table.concat errors on a secret value (partyself, retail 2026-11-20).
function ns.ShoulderTestJoin(list)
	local out = {}
	for i, line in ipairs(list) do
		out[i] = (issecretvalue and issecretvalue(line)) and "(a secret value)" or tostring(line)
	end
	return table.concat(out, "; ")
end

local function Scan()
	Log(("scan: game build %s | %s | zoom %.2f, screen %.0f x %.0f, UI scale %.3f"):format(Text(select(4, GetBuildInfo())),
		Who(), Zoom(), WorldFrame:GetWidth(), WorldFrame:GetHeight(), UIParent:GetEffectiveScale()))
	local missing = {}
	for _, name in ipairs(CAMERA_CVARS) do
		local value = GetCVar(name)
		if value == nil then
			missing[#missing + 1] = name
		else
			local default = C_CVar and C_CVar.GetCVarDefault and C_CVar.GetCVarDefault(name)
			Log(("scan: %s = %s (default %s)"):format(name, Text(value), Text(default)))
		end
	end
	Log("scan: not on this client: " .. (#missing > 0 and table.concat(missing, ", ") or "none"))
	Log(("scan: ResetTestCvars %s, GetCameraZoom %s, C_ChatBubbles %s, warning popup up %s"):format(
		Text(ResetTestCvars ~= nil), Text(GetCameraZoom ~= nil), Text(C_ChatBubbles ~= nil),
		Text(StaticPopup_Visible and StaticPopup_Visible("EXPERIMENTAL_CVAR_WARNING") and true or false)))
	ns.Print(("shoulder scan: %d settings read, %d not here (in the log: /reload to save it)"):format(
		#CAMERA_CVARS - #missing, #missing))
end

-- (frames: also where these are, for the layout's centre stack and what a
-- sliding frame might cover.)
local NEIGHBOURS = { "PlayerFrame", "TargetFrame", "FocusFrame", "EssentialCooldownViewer", "UtilityCooldownViewer",
	"BuffIconCooldownViewer" }
local function Rect(frame)
	local ok, left, bottom, width, height = pcall(frame.GetRect, frame)
	if not ok or type(left) ~= "number" then return "can't read" end
	local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return ("left %.0f bottom %.0f top %.0f width %.0f (UI units)"):format(left * scale, bottom * scale,
		(bottom + height) * scale, width * scale)
end

local function Frames()
	local list = {}
	for _, name in ipairs(FOLLOW_FRAMES) do list[#list + 1] = name end
	for _, name in ipairs(NEIGHBOURS) do list[#list + 1] = name end
	Log(("frames: screen %.0f x %.0f UI units, in combat %s"):format(UIParent:GetWidth(), UIParent:GetHeight(),
		Text(InCombatLockdown())))
	-- (What the follow does with them: the PRD on retail, 2026-11-15.)
	local d = ns.GetShoulderCamDebug and ns.GetShoulderCamDebug() or {}
	Log(("frames: client %s, profile %s, layout %s | offset %s, side %s, zoom %.2f, size %s, view width %.3f | " ..
		"follow %s, slide now %s, wants %s, lift %s | picked %s | moving %s"):format(ns.isRetail and "retail" or "forever",
		Text(ns.ActiveProfile and ns.ActiveProfile()), Text(ns.ActiveLayoutName and ns.ActiveLayoutName()),
		Text(d.shoulder), Text(d.side), Zoom(), Text(d.scale), ns.ShoulderViewWidth and ns.ShoulderViewWidth() or 0,
		Text(d.follow), Text(d.followShift), Text(d.followTarget), Text(d.followLift), Text(d.picked), Text(d.followed)))
	for _, name in ipairs(list) do
		local frame = _G[name]
		if not frame then
			Log(("frames: %s: not on this client"):format(name))
		else
			local parts = {}
			local okCount, count = pcall(frame.GetNumPoints, frame)
			for i = 1, okCount and type(count) == "number" and count or 0 do
				local ok, point, to, toPoint, x, y = pcall(frame.GetPoint, frame, i)
				local toName = ok and to and to.GetName and to:GetName() or (ok and to and "unnamed") or "screen"
				parts[i] = ok and ("%s on %s %s %s,%s"):format(Text(point), Text(toName), Text(toPoint), Text(x), Text(y))
					or "can't read"
			end
			Log(("frames: %s: shown %s, protected %s, scale %s, %s, points: %s"):format(name, Text(ns.Flag(frame:IsShown())),
				Text(ns.Flag(frame:IsProtected())), Text(frame:GetEffectiveScale()), Rect(frame),
				#parts > 0 and table.concat(parts, "; ") or "none"))
		end
	end
	ns.Print("shoulder frames: in the log (/reload to save it)")
end

-- watch: on from the moment the addon's up when it was left on, so a
-- session's first values and the warning at login are caught.
local watcher = CreateFrame("Frame")
watcher:Hide()
local hooked, popupUp
local function Caller()
	local stack = ns.Stack(5, 2, 0)
	return (stack:gsub("\n.*", ""):gsub("^.-AddOns[/\\]", ""):sub(1, 90))
end
local function Hook()
	if hooked then return end
	hooked = true
	local function Heard(how)
		return function(name, value)
			if watcher.on and type(name) == "string" and WATCHED[name:lower()] then
				Log(("watch: %s %s = %s from %s"):format(how, name, Text(value), Caller()))
			end
		end
	end
	hooksecurefunc("SetCVar", Heard("SetCVar"))
	if C_CVar and C_CVar.SetCVar then hooksecurefunc(C_CVar, "SetCVar", Heard("C_CVar.SetCVar")) end
	if ConsoleExec then
		hooksecurefunc("ConsoleExec", function(line)
			if watcher.on and type(line) == "string" and line:lower():find("camera") then
				Log(("watch: ConsoleExec %s from %s"):format(line:sub(1, 80), Caller()))
			end
		end)
	end
	if ResetTestCvars then
		hooksecurefunc("ResetTestCvars", function()
			if watcher.on then Log("watch: ResetTestCvars (the warning's Disable)") end
		end)
	end
end
-- Your target (target changes: "it goes back to the middle when I target myself"),
-- the game's target focus settings, and our Frames follow you slide.
local function TargetNow()
	if not (UnitExists and ns.Flag(UnitExists("target"))) then return "no target" end
	local follow = ns.GetShoulderCamDebug and ns.GetShoulderCamDebug() or {}
	return ("target %s (you %s, friend %s, player %s), focus enemy %s interact %s, reduce movement %s, " ..
		"frames slide %s of %s"):format(Text(UnitName("target")), Text(ns.Flag(UnitIsUnit("target", "player"))),
		Text(ns.Flag(UnitIsFriend("player", "target"))), Text(ns.Flag(UnitIsPlayer("target"))),
		Text(GetCVar("test_cameraTargetFocusEnemyEnable")), Text(GetCVar("test_cameraTargetFocusInteractEnable")),
		Text(GetCVar(REDUCE)), Text(follow.followShift), Text(follow.followTarget))
end
local function Values(when)
	Log(("watch: %s: offset %s, centered %s, switch %s, yours kept %s | %s | %s"):format(when, Text(GetCVar(SHOULDER)),
		Text(GetCVar(CENTERED)), Text(ns.db and ns.db.shoulderCam), Text(ns.db and ns.db.shoulderCamYours ~= nil), Who(),
		TargetNow()))
end
watcher:SetScript("OnEvent", function(self, event, name, value)
	if not self.on then return end
	if event == "CVAR_UPDATE" then
		if type(name) == "string" and WATCHED[name:lower()] then
			Log(("watch: CVAR_UPDATE %s = %s (reads %s)"):format(name, Text(value), Text(GetCVar(name))))
		end
	elseif event == "PLAYER_TARGET_CHANGED" then
		Values(event)
		-- (and once the game's had time to ease the camera over)
		C_Timer.After(1, function() if self.on then Values("1 s after the target change") end end)
	else
		Values(event)
	end
end)
ns.SetOnUpdate(watcher, function(self)
	if not self.on then return end
	local up = StaticPopup_Visible and StaticPopup_Visible("EXPERIMENTAL_CVAR_WARNING") and true or false
	if up ~= popupUp then
		popupUp = up
		Log(("watch: the warning popup %s (offset %s)"):format(up and "is up" or "is gone", Text(GetCVar(SHOULDER))))
	end
end)
local function SetWatch(on)
	watcher.on = on
	if on then
		Hook()
		for _, event in ipairs({ "CVAR_UPDATE", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT",
			"PLAYER_MOUNT_DISPLAY_CHANGED", "UPDATE_SHAPESHIFT_FORM", "PLAYER_TARGET_CHANGED" }) do
			pcall(watcher.RegisterEvent, watcher, event)
		end
		watcher:Show()
	else
		watcher:UnregisterAllEvents()
		watcher:Hide()
	end
end
-- quiet: whether the warning stays away with the game not told to show it.
local WARNING_EVENT = "EXPERIMENTAL_CVAR_CONFIRMATION_NEEDED"
local function SetQuiet(on)
	-- (Since 12.1 the game hears it through GameEvent, not UIParent.)
	local game = _G.GameEvent
	local internal = game and game.UnregisterInternalEvent
	local was = UIParent:IsEventRegistered(WARNING_EVENT)
	local ok, err = true, nil
	if on then
		if internal then ok, err = pcall(internal, WARNING_EVENT) end
		UIParent:UnregisterEvent(WARNING_EVENT)
	elseif not internal then
		UIParent:RegisterEvent(WARNING_EVENT)
	end
	Log(("quiet %s: GameEvent way here %s, UIParent was listening %s, now %s%s"):format(on and "on" or "off",
		Text(internal ~= nil), Text(was), Text(UIParent:IsEventRegistered(WARNING_EVENT)),
		ok and "" or (", error " .. Text(err))))
end
local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:SetScript("OnEvent", function(self)
	if ns.db then
		self:UnregisterAllEvents()
		if ns.db.shoulderTestQuiet then SetQuiet(true) end
		if ns.db.shoulderTestWatch then
			SetWatch(true)
			Values("addon loaded")
		end
	end
end)

-- The text in a bubble, if it can be read.
local function BubbleText(bubble)
	local inside = bubble:GetChildren()
	if not inside or (inside.IsForbidden and inside:IsForbidden()) then return nil end
	if inside.String and inside.String.GetText then return inside.String:GetText() end
	for _, region in ipairs({ inside:GetRegions() }) do
		if region.GetObjectType and region:GetObjectType() == "FontString" then return region:GetText() end
	end
end

-- The bubble over you: its x and y as shares of the screen (-1 to 1 from the
-- middle), or nil and why.
local function BubbleSpot()
	if not (C_ChatBubbles and C_ChatBubbles.GetAllChatBubbles) then return nil, "no bubbles on this client" end
	local okAll, all = pcall(C_ChatBubbles.GetAllChatBubbles, false)
	if not okAll or not all then return nil, "bubbles can't be read here" end
	for _, bubble in ipairs(all) do
		if not (bubble.IsForbidden and bubble:IsForbidden()) then
			local okText, says = pcall(BubbleText, bubble)
			local okSame, same = pcall(function() return type(says) == "string" and says:sub(1, #LINE) == LINE end)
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

-- What the Frames follow you sum says for an offset at this zoom, as a share
-- of the screen (-1 to 1): what a sweep's readings are checked against.
local function WorkedOut(yards)
	return -yards / (math.max(1.5, Zoom()) * ns.ShoulderViewWidth())
end

-- A sweep: steps of { offset, zoom (or nil) }, run in turn while a bubble's up.
local sweep -- { name, steps, at, waited, baseline, held = your settings, readings }
local stepper = CreateFrame("Frame")
stepper:Hide()

-- (tag: a few words after it, so a line said again isn't the same line.)
local function SendLine(tag)
	local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
	if send then send(tag and (LINE .. " " .. tag) or LINE, "SAY") end
end

local function EndSweep()
	stepper:Hide()
	if not sweep then return end
	SetCVar(SHOULDER, sweep.held.offset)
	SetCVar(CENTERED, sweep.held.centered)
	if sweep.held.bubbles then SetCVar("chatBubbles", sweep.held.bubbles) end
	if sweep.held.reduce then SetCVar(REDUCE, sweep.held.reduce) end
	for name, value in pairs(sweep.held.cvars or {}) do SetCVar(name, value) end
	if ns.shoulderCalibrateButton then ns.shoulderCalibrateButton:Hide() end
	-- (Your zoom back as it was.)
	local delta = sweep.held.zoom - Zoom()
	if math.abs(delta) > 0.1 then
		ns.CallCameraFunction(delta > 0 and "CameraZoomOut" or "CameraZoomIn", math.abs(delta))
	end
	ns.shoulderTestHold = nil
	if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	local total, count = 0, 0
	for _, factor in ipairs(sweep.readings) do
		total, count = total + factor, count + 1
	end
	Say(("sweep %s done: %d steps, real/worked-out mean %s | %s (/reload to save it)"):format(sweep.name,
		sweep.at - 1, count > 0 and ("%.2f"):format(total / count) or "none", Who()))
	-- (offsets, off a mount: the mean's the size factor of your model, or of
	-- the form you're in, ShoulderCam.lua.)
	local onFoot = not (IsMounted and ns.Flag(IsMounted()))
	if sweep.name == "offsets" and count >= 3 and onFoot and ns.ShoulderModelKey then
		local key, factor = ns.ShoulderModelKey(), tonumber(("%.2f"):format(total / count))
		ns.db.shoulderCamScales = ns.db.shoulderCamScales or {}
		ns.db.shoulderCamScales[key] = factor
		if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
		Say(("size factor for %s saved: %.2f"):format(key, factor))
	elseif sweep.name == "offsets" then
		Say("size factor not saved: off a mount only, for now")
	end
	if sweep.name == "calibrate" and ns.ShoulderCalibrated then ns.ShoulderCalibrated(sweep) end
	sweep = nil
end

local function BeginStep(step)
	sweep.waited, sweep.last, sweep.lastY, sweep.moved = 0, nil, nil, 0
	SetCVar(SHOULDER, ("%.2f"):format(step[1]))
	-- (height: step[3] the game's tilt settings for this step, kept on till
	-- a later step changes them; held and put back at the end.)
	for name, value in pairs(step[3] or {}) do SetCVar(name, value) end
	if step[2] then
		local delta = step[2] - Zoom()
		if math.abs(delta) > 0.1 then
			ns.CallCameraFunction(delta > 0 and "CameraZoomOut" or "CameraZoomIn", math.abs(delta))
		end
	end
end

local function Reading(step, x, y)
	if step[1] == 0 then sweep.baseline = x end
	local shift = sweep.baseline and x - sweep.baseline
	local want = WorkedOut(step[1])
	local factor = shift and math.abs(want) > 0.001 and shift / want or nil
	if factor then sweep.readings[#sweep.readings + 1] = factor end
	if sweep.name == "height" or sweep.name == "heightup" or sweep.name == "heighttop" then
		-- (y: -1 the bottom, 1 the top; "down" = how far below the screen's
		-- middle, % of half its height. The tilt read back as the game has it.)
		local pitch, pad = GetCVar("test_cameraDynamicPitch"), GetCVar("test_cameraDynamicPitchBaseFovPad")
		Log(("height: step %d: tilt %s pad %s offset %.2f zoom %.2f: bubble y %.3f (%.1f%% down), x %.3f, real/worked-out %s, mounted %s, last moved %.2f s in"):format(
			sweep.at, Text(pitch), Text(pad), step[1], Zoom(), y, -y * 100, x,
			factor and ("%.2f"):format(factor) or "-", tostring(IsMounted and ns.Flag(IsMounted()) or false), sweep.moved))
	end
	Say(("step %d: offset %.2f zoom %.2f: bubble x %.3f y %.3f, shift %s, worked out %.3f, real/worked-out %s, last moved %.2f s in"):format(
		sweep.at, step[1], Zoom(), x, y, shift and ("%.3f"):format(shift) or "?", want,
		factor and ("%.2f"):format(factor) or "?", sweep.moved))
end

ns.SetOnUpdate(stepper, function(_, elapsed)
	if not sweep then
		stepper:Hide()
		return
	end
	sweep.tick = (sweep.tick or 0) + elapsed
	if sweep.tick < SAMPLE then return end
	local dt = sweep.tick
	sweep.tick = 0
	if InCombatLockdown() then
		Say("sweep stopped: a fight started")
		EndSweep()
		return
	end
	local x, y = BubbleSpot()
	sweep.waited = sweep.waited + dt
	if not x then
		if sweep.bubbleAt then
			Log(("sweep: the bubble lasted %.1f s"):format(GetTime() - sweep.bubbleAt))
			sweep.bubbleAt = nil
		end
		if sweep.hadBubble or sweep.waited > 1 then
			sweep.paused = true
			stepper:Hide()
			if sweep.name == "calibrate" and ns.ShoulderCalibrateWait then
				ns.ShoulderCalibrateWait(sweep.at, #sweep.steps, tostring(y))
			else
				Say(("sweep waiting at step %d of %d: %s. %s"):format(sweep.at, #sweep.steps, tostring(y),
					KitRun() and "Click Say it again" or "Type /cine debug shoulder sweep next"))
			end
		end
		return
	end
	sweep.hadBubble = true
	sweep.bubbleAt = sweep.bubbleAt or GetTime()
	if sweep.last and (math.abs(x - sweep.last) > 0.001 or math.abs(y - sweep.lastY) > 0.001) then
		sweep.moved = sweep.waited
	end
	sweep.last, sweep.lastY = x, y
	if sweep.name == "ease" then
		Log(("ease: step %d, %.2f s: bubble x %.4f"):format(sweep.at, sweep.waited, x))
	end
	local settled = sweep.waited >= SETTLE and (sweep.waited - sweep.moved >= STILL or sweep.waited >= SETTLE_MOST)
	if sweep.name == "ease" and sweep.waited >= EASE_TIME or sweep.name ~= "ease" and settled then
		Reading(sweep.steps[sweep.at], x, y)
		sweep.at = sweep.at + 1
		if sweep.steps[sweep.at] then
			BeginStep(sweep.steps[sweep.at])
		else
			EndSweep()
		end
	end
end)

local SWEEPS = {
	offsets = { { 0 }, { 0.5 }, { 1 }, { 1.5 }, { 2 }, { -1 }, { -2 } },
	zoom = { { 0, 15 }, { 1, 15 }, { 1, 12 }, { 1, 8 }, { 1, 6 }, { 1, 5 }, { 1, 4 }, { 1, 3 }, { 1, 2 },
		{ 1, 20 }, { 1, 28 } },
	ease = { { 0 }, { 2 }, { -2 } },
	-- (calibrate: both sides at two zooms, each zoom from its own 0. Small
	-- offsets keep the bubble on screen up close and clear of walls.)
	calibrate = { { 0, 8 }, { 1 }, { 2 }, { 0 }, { -1 }, { -2 }, { 0, 12 }, { 1.5 }, { 2.5 }, { 0 }, { -1.5 }, { -2.5 } },
	-- (height: how low the game's tilt (test_cameraDynamicPitch) puts you on
	-- screen for each pad (BaseFovPad), at three zooms, for a Height on screen
	-- slider. Run q3369 (on foot) settled 0, 0.7 and the side's sum under the
	-- tilt (rule forever.dynamicpitch.pad-curve); this one: the pads between
	-- (is 0.2 the lowest, or do 0.15 and 0.1 sit lower?) and a mount.)
}
do
	local P, PAD = "test_cameraDynamicPitch", "test_cameraDynamicPitchBaseFovPad"
	local steps = {}
	for _, zoom in ipairs({ 8, 4, 15 }) do
		steps[#steps + 1] = { 0, zoom, { [P] = "0", [PAD] = "0.4" } }
		for _, pad in ipairs({ "0.4", "0.3", "0.2", "0.15", "0.1" }) do
			steps[#steps + 1] = { 0, nil, { [P] = "1", [PAD] = pad } }
		end
	end
	SWEEPS.height = steps
	-- (heightup: the pads ABOVE 0.4, for a Vertical offset that sits you
	-- higher than the game does (a player's wish, 2026-12-18). Rule
	-- forever.dynamicpitch.pad-curve has 0.7 only. Per zoom: the tilt off,
	-- then each pad up to 2 (is there a top? does 15 yd ever sit higher than
	-- the tilt off?), then 0.4 and the tilt off again (drift).)
	local up = {}
	for _, zoom in ipairs({ 8, 4, 15 }) do
		up[#up + 1] = { 0, zoom, { [P] = "0", [PAD] = "0.4" } }
		for _, pad in ipairs({ "0.4", "0.55", "0.7", "0.85", "1", "1.25", "1.5", "2" }) do
			up[#up + 1] = { 0, nil, { [P] = "1", [PAD] = pad } }
		end
		up[#up + 1] = { 0, nil, { [P] = "0", [PAD] = "0.4" } }
	end
	SWEEPS.heightup = up
	-- (heighttop: run qf193 found the pad capped at 1 (the game says "Value
	-- out of range (0 - 1)"), 0.85 sitting you higher than the tilt off at 8
	-- and 15 yd and pad 1 back at the tilt off's height. Where between 0.85
	-- and 1 does it turn, and what does 4 yd do (qf193's 4 yd steps ran with
	-- the character moved sideways, x 0.49)? Each zoom: off, the pads, off.)
	local top = {}
	for _, zoom in ipairs({ 8, 4, 12 }) do
		top[#top + 1] = { 0, zoom, { [P] = "0", [PAD] = "0.4" } }
		for _, pad in ipairs({ "0.85", "0.9", "0.95", "0.98", "1" }) do
			top[#top + 1] = { 0, nil, { [P] = "1", [PAD] = pad } }
		end
		top[#top + 1] = { 0, nil, { [P] = "0", [PAD] = "0.4" } }
	end
	SWEEPS.heighttop = top
end

local function Sweep(what)
	if what == "next" then
		if not (sweep and sweep.paused) then
			ns.Print("shoulder sweep: nothing waiting")
			return
		end
		sweep.paused, sweep.hadBubble = nil, nil
		SendLine()
		BeginStep(sweep.steps[sweep.at])
		stepper:Show()
		return
	end
	if what == "stop" then
		EndSweep()
		return
	end
	local steps = SWEEPS[what or ""]
	if not steps then
		ns.Print("shoulder sweep: offsets, zoom, ease, height, next or stop")
		return
	end
	if sweep then EndSweep() end
	if InCombatLockdown() then
		ns.Print("shoulder sweep: not in a fight")
		return
	end
	-- (calibrate: on foot, nothing targeted: yourself targeted, the game puts
	-- you in the middle whatever the offset.)
	if what == "calibrate" then
		if IsMounted and ns.Flag(IsMounted()) then return ns.Print("shoulder calibrate: on foot, please") end
		if UnitExists("target") then return ns.Print("shoulder calibrate: clear your target first (Esc)") end
	end
	-- (Steps past the farthest the camera goes here left out: 15 yards times
	-- cameraDistanceMaxZoomFactor, 1 on Forever.)
	local farthest = 15 * (tonumber(GetCVar("cameraDistanceMaxZoomFactor")) or 1) + 0.5
	local kept = {}
	for _, step in ipairs(steps) do
		if not step[2] or step[2] <= farthest then kept[#kept + 1] = step end
	end
	sweep = { name = what, steps = kept, at = 1, readings = {},
		held = { offset = GetCVar(SHOULDER), centered = GetCVar(CENTERED), zoom = Zoom(),
			bubbles = what == "calibrate" and GetCVar("chatBubbles") or nil,
			reduce = what == "calibrate" and GetCVar(REDUCE) or nil } }
	if what == "height" or what == "heightup" or what == "heighttop" then
		local held = {}
		for _, name in ipairs({ "test_cameraDynamicPitch", "test_cameraDynamicPitchBaseFovPad", "chatBubbles", REDUCE }) do
			held[name] = GetCVar(name)
		end
		sweep.held.cvars = held
		SetCVar("chatBubbles", "1")
		SetCVar(REDUCE, "0") -- (it cancels the offset and the tilt)
	end
	-- (calibrate: bubbles on, and the motion sickness setting that cancels the
	-- offset off, both back after: it works with the Shoulder Cam off too.)
	if what == "calibrate" then
		SetCVar("chatBubbles", "1")
		SetCVar(REDUCE, "0")
	end
	ns.shoulderTestHold = true -- (ShoulderCam.lua keeps its hands off meanwhile)
	SetCVar(CENTERED, "0")
	Log(("sweep %s starting: %s | offset %s, zoom %.2f, cameraFov %s, chatBubbles %s"):format(what, Who(),
		Text(sweep.held.offset), Zoom(), Text(GetCVar("cameraFov")), Text(GetCVar("chatBubbles"))))
	SendLine()
	BeginStep(kept[1])
	stepper:Show()
	if what == "calibrate" then
		KitBox("Calibrating: " .. Who():match("^(%S+ sex %S+)"), "stand still, hands off the camera", 0.7, 0.7, 0.7)
	end
	ns.Print(("shoulder sweep %s: stand still and leave the camera alone"):format(what))
end
ns.ShoulderSweep = Sweep

-- calibrate: the size factor of your race and sex (or the form you're in),
-- in one go, for the built-in table (MEASURED_SCALES, ShoulderCam.lua), so
-- players never need to: the offset sweep's readings at two zooms, both sides,
-- each step's own real/worked-out; the middle one saved (to you at once, and to
-- db.shoulderCalibrations with its spread, client and date, read after a
-- /reload), and called good if they all agree within CALIBRATE_SPREAD. When the
-- bubble runs out, a button says the line again (a click lets an addon talk).
local CALIBRATE_SPREAD = 0.06
function ns.ShoulderCalibrateWait(at, of, why)
	-- (In a kit run, its sweep step's Say it again button does this.)
	if KitRun() then return Log(("calibrate: waiting at step %d of %d (%s)"):format(at, of, why)) end
	local button = ns.shoulderCalibrateButton
	if not button then
		button = CreateFrame("Button", nil, nil, "UIPanelButtonTemplate")
		button:SetFrameStrata("FULLSCREEN_DIALOG")
		button:SetSize(220, 32)
		button:SetText("Say it again and go on")
		button:SetScript("OnClick", function(self)
			self:Hide()
			KitBox("Calibrating", "stand still, hands off the camera", 0.7, 0.7, 0.7)
			Sweep("next")
		end)
		ns.shoulderCalibrateButton = button
	end
	button:ClearAllPoints()
	button:SetPoint("TOP", UIParent, "TOP", 0, -260)
	button:SetScale(UIParent:GetEffectiveScale())
	button:Show()
	KitBox(("Calibrating: step %d of %d"):format(at, of), "the bubble's gone: CLICK the button below to go on",
		0.3, 1, 0.3)
	Log(("calibrate: waiting at step %d of %d (%s)"):format(at, of, why))
end
function ns.ShoulderCalibrated(run)
	local list = {}
	for _, factor in ipairs(run.readings) do list[#list + 1] = factor end
	table.sort(list)
	local key = ns.ShoulderModelKey and ns.ShoulderModelKey() or "?"
	if #list < 6 then
		KitBox("Calibration: not enough readings", ("%d of 8; run it again"):format(#list), 1, 0.3, 0.3)
		Log(("calibrate: %s: only %d readings"):format(key, #list))
		return
	end
	local middle = #list % 2 == 1 and list[(#list + 1) / 2] or (list[#list / 2] + list[#list / 2 + 1]) / 2
	local spread = list[#list] - list[1]
	local good = spread <= CALIBRATE_SPREAD
	local factor = tonumber(("%.2f"):format(middle))
	ns.db.shoulderCamScales = ns.db.shoulderCamScales or {}
	ns.db.shoulderCamScales[key] = factor
	ns.db.shoulderCalibrations = ns.db.shoulderCalibrations or {}
	ns.db.shoulderCalibrations[key] = { factor = factor, spread = tonumber(("%.3f"):format(spread)), readings = #list,
		good = good, client = ns.CLIENT, when = date("%Y-%m-%d %H:%M"), zoom = ("%.1f"):format(run.held.zoom) }
	if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	Log(("calibrate: %s = %.2f (%s: readings %s, spread %.3f) | %s"):format(key, factor, good and "good" or "redo",
		table.concat((function() local t = {} for i, f in ipairs(list) do t[i] = ("%.2f"):format(f) end return t end)(), " "),
		spread, Who()))
	KitBox(("%s: %.2f"):format(key, factor), good and "good: saved. /reload so I can read it, then the next one"
		or ("readings disagree (%.2f apart): run it again somewhere open and flat"):format(spread),
		good and 0.3 or 1, good and 1 or 0.3, good and 0.3 or 0.3)
	C_Timer.After(15, function() if not sweep then KitBoxHide() end end)
end

local function Try(what)
	local db = ns.db
	db.shoulderTestTried = db.shoulderTestTried or {}
	local tried = db.shoulderTestTried
	if what == "off" then
		for cvar, value in pairs(tried) do
			SetCVar(cvar, value)
			Log(("try: %s back to %s"):format(cvar, Text(value)))
		end
		db.shoulderTestTried = nil
		ns.Print("shoulder try: all back")
		return
	end
	local set = TRIES[what or ""]
	if not set then
		ns.Print("shoulder try: pitch, head, enemy, interact, walls or off")
		return
	end
	for cvar, value in pairs(set) do
		if GetCVar(cvar) == nil then
			Say(("try %s: %s isn't on this client"):format(what, cvar))
		elseif tried[cvar] ~= nil then
			SetCVar(cvar, tried[cvar])
			tried[cvar] = nil
			Say(("try %s: off (%s %s)"):format(what, cvar, Text(GetCVar(cvar))))
		else
			tried[cvar] = GetCVar(cvar)
			SetCVar(cvar, value)
			Say(("try %s: on (%s %s, was %s)"):format(what, cvar, Text(GetCVar(cvar)), Text(tried[cvar])))
		end
	end
end

-- walls: one run for "the camera jerks near walls". Two timed walks through a
-- doorway (as it is, then with "try walls" on), every frame's camera distance
-- (GetCameraZoom), offset, indoors and the frames' slide logged when they
-- change, then per walk: the pull-ins (the distance dropping a yard or more in
-- a frame, not by your wheel), offset writes, indoors flips, and verdicts.
-- Puts the wall settings back after. Typed again while running: stops.
local WALL_STEP = 20
local wallRun
local function WallsEnd(why)
	if not wallRun then return end
	wallRun.frame:Hide()
	for cvar, value in pairs(wallRun.kept) do SetCVar(cvar, value) end
	ns.shoulderTestHold = nil
	if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	KitBoxHide()
	Log(("walls: %s; wall settings back (%s)"):format(why, Text(GetCVar("cameraIndirectVisibility"))))
	wallRun = nil
end
local function WallsVerdict()
	local a, b = wallRun.walks[1], wallRun.walks[2]
	for i, w in ipairs(wallRun.walks) do
		Log(("walls: walk %d (%s): %d pull-ins (biggest %.1f yd), %d push-outs, distance %.1f-%.1f yd, " ..
			"%d offset changes, indoors flips %d"):format(i, w.label, w.pullIns, w.biggest, w.pushOuts, w.low,
			w.high, w.offsets, w.flips))
	end
	local sees = (a.pullIns + b.pullIns) > 0
	Log(("walls: VERDICT distance read sees the wall pull-in: %s (%s)"):format(sees and "YES" or "NO",
		sees and "the offset follows every pull-in: smoothing it is ours to do"
		or "the game pulls in out of our sight: only its own settings can help"))
	if a.flips + b.flips == 0 then
		Log("walls: VERDICT indoors never flipped: that doorway counts as outdoors")
	end
	Log("walls: VERDICT the game alone against as built: read off the recording")
	ns.Print("shoulder walls: done, check log (/reload to save it)")
end
local function WallsBegin(index)
	-- (Second run, 2026-11-12: the game's wall setting is on by default and
	-- raising it changed nothing, so the walks now tell the game's own wall
	-- bumps from ours: the first with no offset at all, the second as built.)
	local labels = { "no offset (the game alone)", "as built" }
	if index == 1 then
		ns.shoulderTestHold = true
		SetCVar(SHOULDER, "0")
	else
		ns.shoulderTestHold = nil
		if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	end
	wallRun.walk = { label = labels[index], pullIns = 0, pushOuts = 0, biggest = 0, low = math.huge, high = 0,
		offsets = 0, flips = 0, ends = GetTime() + WALL_STEP }
	wallRun.walks[index] = wallRun.walk
	Log(("walls: walk %d (%s) starts | %s | offset %s, zoom %.2f, cameraIndirectVisibility %s, cameraIndirectOffset %s")
		:format(index, labels[index], Who(), Text(GetCVar(SHOULDER)), Zoom(), Text(GetCVar("cameraIndirectVisibility")),
		Text(GetCVar("cameraIndirectOffset"))))
end
-- forms: one run for "the view bumps as you shift form". You shift in and out
-- once per timing (FORM_TIMINGS: the game alone with the offset at 0, as
-- built, the offset a little after the form's change, and pushed past for a
-- moment), told when by the box, while recording the screen; each timing and
-- every form and model change is logged, and the bump's read off the
-- recording after. Typed again while running: stops.
local FORM_TIMINGS = {
	-- (Second run: small pushes past, into a form only. The first run's
	-- timings and what they did: ShoulderCam.lua, by ns.shoulderSwap.)
	{ "the game alone (offset 0)", off = true },
	{ "as built: 35% past for 0.035 s" },
	{ "no push", boost = 0, boostFor = 0 },
	{ "50% past for 0.02 s", boost = 0.5, boostFor = 0.02 },
	{ "as built again", again = true },
}
local FORM_SETTLE = 2.5 -- seconds between a timing going on (or a shift back) and "shift now"
local formRun
local function FormsEnd(why)
	if not formRun then return end
	formRun.frame:UnregisterAllEvents()
	formRun = nil
	ns.shoulderSwap, ns.shoulderTestHold = nil, nil
	if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	KitBoxHide()
	Log(("forms: %s"):format(why))
end
local function FormsBox()
	local run = formRun
	local timing = FORM_TIMINGS[run.at]
	local head = ("%d/%d  %s"):format(run.at, #FORM_TIMINGS, timing[1])
	if run.phase == "wait" then
		KitBox(head, "wait...", 0.7, 0.7, 0.7)
	elseif run.phase == "in" then
		KitBox(head, "SHIFT INTO YOUR FORM now (cat, bear...: the same one each time; stand still, hands off the camera)", 0.3, 1, 0.3)
	else
		KitBox(head, "count to 2, then SHIFT BACK OUT", 1, 0.82, 0)
	end
end
local function FormsStart(at)
	local run = formRun
	if at > #FORM_TIMINGS then
		FormsEnd("done")
		KitBox("Forms run done", "stop the recording, then /reload", 0.3, 1, 0.3)
		C_Timer.After(8, function() if not formRun then KitBoxHide() end end)
		return
	end
	local timing = FORM_TIMINGS[at]
	run.at, run.phase = at, "wait"
	ns.shoulderSwap = (timing.lead or timing.boost) and timing or nil
	ns.shoulderTestHold = timing.off or nil
	if timing.off then SetCVar(SHOULDER, "0") elseif ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	Log(("forms: timing %d (%s) on | %s | offset %s, zoom %.2f"):format(at, timing[1], Who(), Text(GetCVar(SHOULDER)), Zoom()))
	FormsBox()
	C_Timer.After(FORM_SETTLE, function()
		if formRun ~= run or run.at ~= at then return end
		run.phase = "in"
		FormsBox()
	end)
end
function Forms()
	if formRun then
		FormsEnd("stopped")
		ns.Print("shoulder forms: stopped")
		return
	end
	if GetShapeshiftFormID and GetShapeshiftFormID() then
		ns.Print("shoulder forms: start out of your forms")
		return
	end
	local run = { frame = CreateFrame("Frame") }
	formRun = run
	run.frame:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
	run.frame:RegisterUnitEvent("UNIT_MODEL_CHANGED", "player")
	run.frame:SetScript("OnEvent", function(_, event)
		if formRun ~= run then return end
		local form = GetShapeshiftFormID and GetShapeshiftFormID()
		Log(("forms: timing %d %s, form %s, offset %s"):format(run.at, event, Text(form), Text(GetCVar(SHOULDER))))
		if event ~= "UPDATE_SHAPESHIFT_FORM" then return end
		if form and run.phase == "in" then
			run.phase = "out"
			FormsBox()
		elseif not form and run.phase == "out" then
			local at = run.at
			run.phase = "wait"
			FormsBox()
			C_Timer.After(FORM_SETTLE, function()
				if formRun == run and run.at == at then FormsStart(at + 1) end
			end)
		end
	end)
	ns.Print("shoulder forms: record your screen; type it again to stop")
	FormsStart(1)
end

-- shift: the bump as you shift into a form and back out, measured, no
-- recording: it says a line (the typed command lets it talk), you shift in
-- and out while the bubble's up, and your bubble's spot on screen is logged
-- every frame from each shift till SHIFT_TAIL after the model's changed, with
-- the offset and the events, then a summary each way: where you were before,
-- the furthest out and in on the way, and where you settled. Each run tries
-- the next of SHIFT_TIMINGS (the push into a form, ns.shoulderSwap); typed
-- again mid-run, it stops.
-- (2026-11-14, a Night Elf's cat, as built: out 1 point as the model came,
-- then in 1 point as the push landed: about twice too much. So smaller ones.)
-- (Then, with the cat at 15%: part of the new offset written early, at the
-- form's change, ahead of the model (ShoulderModelScale's early share; into
-- a form only).)
-- (Then, out of the cat: a push past the elf's offset as her model comes
-- back (boostOut). 15% won, 2026-11-14 (ShoulderCam.lua's SWAP_PUSH_OUT_OF).)
-- (Then the bear, 2026-11-14: out, 15% the least again; in, +1.1 out over
-- 2-3 frames after the model came, the push on: stronger ones in.)
local SHIFT_TIMINGS = {
	{ "as built (15% push in, 15% out)" },
	{ "in: 25% past for 0.035 s", boost = 0.25, boostFor = 0.035 },
	{ "in: 35% past for 0.035 s", boost = 0.35, boostFor = 0.035 },
	{ "in: 25% past for 0.07 s", boost = 0.25, boostFor = 0.07 },
	{ "in: 50% past for 0.035 s", boost = 0.5, boostFor = 0.035 },
}
local SHIFT_TAIL = 0.8 -- seconds logged after the model's change
local shiftRun, shiftNext = nil, 1
local function ShiftEnd(why)
	local run = shiftRun
	if not run then return end
	shiftRun = nil
	run.frame:UnregisterAllEvents()
	run.frame:Hide()
	ns.shoulderSwap = nil
	if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	if run.bubbles then SetCVar("chatBubbles", run.bubbles) end
	Log(("shift: %s"):format(why))
	C_Timer.After(20, function() if not shiftRun then KitBoxHide() end end)
end
-- (A frame's middle across the screen, -1 to 1, or nil: hidden, unreadable.)
local function FrameAcross(name)
	local frame = _G[name]
	if not (frame and frame.GetCenter and frame:IsShown()) then return nil end
	local ok, x = pcall(frame.GetCenter, frame)
	if not ok or type(x) ~= "number" then return nil end
	local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return (x * scale / UIParent:GetWidth() - 0.5) * 2
end
local function ShiftSummary(run, leg)
	local list = run.legs[leg]
	if not list or #list == 0 then
		Log(("shift: %s: no bubble readings"):format(leg))
		return
	end
	local before, last = run.before[leg], list[#list].x
	local most, least = -math.huge, math.huge
	for _, row in ipairs(list) do
		most, least = math.max(most, row.x), math.min(least, row.x)
	end
	Log(("shift: %s summary (%s%s): before %s, furthest out %.1f%%, furthest in %.1f%%, settled %.1f%%, %d frames"):format(
		leg, run.timing[1], run.moving and ", moving" or "", before and ("%.1f%%"):format(before * 100) or "?",
		most * 100, least * 100, last * 100, #list))
	-- (Your frames: how far the PRD's middle sat from you, in points of the
	-- screen's half-width, the same as above.)
	local gaps, gapMost, gapLast = 0, 0, nil
	for _, row in ipairs(list) do
		if row.prd then
			gaps, gapMost, gapLast = gaps + 1, math.max(gapMost, math.abs(row.prd)), row.prd
		end
	end
	if gaps > 0 then
		Log(("shift: %s summary, PRD from you: before %s, furthest %.1f, settled %+.1f (%d frames)"):format(leg,
			run.prdBefore and run.prdBefore[leg] and ("%+.1f"):format(run.prdBefore[leg] * 100) or "?",
			gapMost * 100, gapLast * 100, gaps))
	end
end
local Shift
function Shift(at, moving)
	if shiftRun then
		ShiftEnd("stopped")
		ns.Print("shoulder shift: stopped")
		return
	end
	if GetShapeshiftFormID and GetShapeshiftFormID() then
		return ns.Print("shoulder shift: start out of your forms")
	end
	if UnitExists("target") then return ns.Print("shoulder shift: clear your target first (Esc)") end
	shiftNext = SHIFT_TIMINGS[at or 1] and at or 1
	local timing = SHIFT_TIMINGS[shiftNext]
	local run = { timing = timing, legs = { ["in"] = {}, out = {} }, before = {}, prdBefore = {}, moving = moving,
		frame = CreateFrame("Frame") }
	shiftRun = run
	ns.shoulderSwap = (timing.boost or timing.early or timing.boostOut) and timing or nil
	if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	run.bubbles = GetCVar("chatBubbles")
	SetCVar("chatBubbles", "1")
	SendLine(("(run %d)"):format(shiftNext))
	Log(("shift: %s on | %s | offset %s, zoom %.2f, side %s"):format(timing[1], Who(), Text(GetCVar(SHOULDER)), Zoom(),
		Text(ns.db.shoulderCamSide)))
	if moving then
		KitBox("Shift while running", "RUN straight ahead (autorun's fine), then SHIFT INTO YOUR FORM", 0.3, 1, 0.3)
	else
		KitBox(("Shift %d/%d: %s"):format(shiftNext, #SHIFT_TIMINGS, timing[1]),
			"SHIFT INTO YOUR FORM now (stand still, hands off the camera)", 0.3, 1, 0.3)
	end
	local startedAt = GetTime()
	run.frame:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
	run.frame:RegisterUnitEvent("UNIT_MODEL_CHANGED", "player")
	run.frame:SetScript("OnEvent", function(_, event)
		if shiftRun ~= run then return end
		local form = GetShapeshiftFormID and GetShapeshiftFormID()
		local now = GetTime()
		Log(("shift: %s, form %s, offset %s"):format(event, Text(form), Text(GetCVar(SHOULDER))))
		if event == "UPDATE_SHAPESHIFT_FORM" then
			local leg = form and "in" or "out"
			-- (The game says "no form" once more as you shift in: no leg yet.)
			if leg == "out" and run.leg ~= "in" then return end
			if run.leg ~= leg then
				if run.leg and not run.inDone then
					run.inDone = true
					ShiftSummary(run, run.leg)
				end
				run.leg, run.legAt, run.modelAt = leg, now, nil
				local x = BubbleSpot()
				run.before[leg] = x and math.abs(x) or run.lastX
				local prd = FrameAcross("PersonalResourceDisplayFrame")
				run.prdBefore[leg] = x and prd and (prd - x) * (x < 0 and -1 or 1) or nil
			end
		elseif run.leg and not run.modelAt then
			run.modelAt = now
		end
	end)
	ns.SetOnUpdate(run.frame, function()
		if shiftRun ~= run then return end
		local now = GetTime()
		local x, why = BubbleSpot()
		if x then run.lastX = math.abs(x) end
		if not run.leg then
			if now - startedAt > 15 then
				ShiftEnd("no shift in 15 s")
				KitBox("Shift: nothing happened", "type the command again and shift within 15 s", 1, 0.3, 0.3)
			end
			return
		end
		if run.modelAt and now - run.modelAt > SHIFT_TAIL then
			if run.leg == "in" and not run.inDone then
				run.inDone = true
				ShiftSummary(run, "in")
				KitBox(moving and "Shift while running" or ("Shift: %s"):format(timing[1]),
					moving and "keep running, now SHIFT BACK OUT" or "now SHIFT BACK OUT", 1, 0.82, 0)
			elseif run.leg == "out" then
				ShiftSummary(run, "out")
				ShiftEnd("done")
				if moving then
					KitBox("Shift while running done", "stop running; type it again for another, or /reload and say check log",
						0.3, 1, 0.3)
				elseif SHIFT_TIMINGS[shiftNext + 1] then
					-- (Said again too soon, the game blocks an addon's line:
					-- ADDON_ACTION_BLOCKED 1.2 s after a run, 2026-11-14.)
					-- (A button's click got the line blocked, ADDON_ACTION_BLOCKED,
					-- 1.2 and 11 s after a run, 2026-11-14; typed, it's never been.)
					KitBox(("Shift %d/%d done"):format(shiftNext, #SHIFT_TIMINGS),
						("next: TYPE /cine debug shoulder shift %d"):format(shiftNext + 1), 0.3, 1, 0.3)
				else
					KitBox("Shift runs all done", "/reload and say check log", 0.3, 1, 0.3)
				end
			end
			return
		end
		if x then
			local list = run.legs[run.leg]
			-- (Your frames from you, toward your side positive: the PRD's and,
			-- while casting, the cast bar's.)
			local side = x < 0 and -1 or 1
			local prd, cast = FrameAcross("PersonalResourceDisplayFrame"), FrameAcross("PlayerCastingBarFrame")
			local row = { t = now - run.legAt, x = math.abs(x), prd = prd and (prd - x) * side or nil }
			list[#list + 1] = row
			Log(("shift: %s +%.3f s you %.1f%%, offset %s%s | PRD %s, cast %s, slide %s%s"):format(run.leg, now - run.legAt,
				math.abs(x) * 100, Text(GetCVar(SHOULDER)), run.modelAt and "" or ", model not changed yet",
				row.prd and ("%+.1f"):format(row.prd * 100) or "-", cast and ("%+.1f"):format((cast - x) * side * 100) or "-",
				Text((ns.GetShoulderCamDebug and ns.GetShoulderCamDebug() or {}).followShift),
				IsPlayerMoving and IsPlayerMoving() and ", moving" or ""))
		elseif not run.saidGone then
			run.saidGone = true
			Log(("shift: no reading (%s)"):format(tostring(why)))
		end
	end)
	run.frame:Show()
end

local function Walls()
	if wallRun then WallsEnd("stopped") return end
	wallRun = { kept = {}, walks = {}, frame = wallRun and wallRun.frame or CreateFrame("Frame") }
	local run = wallRun
	WallsBegin(1)
	local last = {}
	ns.SetOnUpdate(run.frame, function(_, elapsed)
		if wallRun ~= run then return end
		local walk, now = run.walk, GetTime()
		local left = walk.ends - now
		KitBox(("%d/2: WALK along that wall and past the tree, the same way, a few times"):format(#run.walks),
			("%s - %d s left"):format(walk.label, math.max(0, math.ceil(left))))
		local zoom, offset = Zoom(), Text(GetCVar(SHOULDER))
		local indoors = IsIndoors and ns.Flag(IsIndoors()) or false
		local debug = ns.GetShoulderCamDebug and ns.GetShoulderCamDebug() or {}
		local shift = type(debug.followShift) == "number" and debug.followShift or 0
		local wheel = now - (ns.lastPlayerZoomAt or -math.huge) < 1
		if last.zoom then
			local dz = zoom - last.zoom
			if math.abs(dz) >= 1 and not wheel then
				if dz < 0 then
					walk.pullIns = walk.pullIns + 1
					walk.biggest = math.max(walk.biggest, -dz)
				else
					walk.pushOuts = walk.pushOuts + 1
				end
			end
			if offset ~= last.offset then walk.offsets = walk.offsets + 1 end
			if indoors ~= last.indoors then walk.flips = walk.flips + 1 end
		end
		walk.low, walk.high = math.min(walk.low, zoom), math.max(walk.high, zoom)
		if not last.zoom or math.abs(zoom - last.zoom) >= 0.05 or offset ~= last.offset or indoors ~= last.indoors
			or math.abs(shift - (last.shift or 0)) >= 2 then
			Log(("walls: %5.2f zoom %.2f offset %s indoors %s slide %.0f%s%s"):format(WALL_STEP - left, zoom, offset,
				Text(indoors), shift, wheel and " wheel" or "", elapsed > 0.05 and (" frame %.0f ms"):format(elapsed * 1000) or ""))
			last.zoom, last.offset, last.indoors, last.shift = zoom, offset, indoors, shift
		end
		if left <= 0 then
			last.zoom = nil
			if #run.walks == 1 then
				WallsBegin(2)
			else
				WallsVerdict()
				WallsEnd("done")
			end
		end
	end)
	run.frame:Show()
	ns.Print("shoulder walls: 2 walks of 20 s; type it again to stop")
end

-- cams: one run for "what cameras does the game have, and what does its
-- ActionCam command set". Logs every console setting and command with "cam"
-- in its name (value, default, the game's own help line), then types each
-- ActionCam word (CAM_WORDS) from "off" and logs what changed, and puts every
-- setting back as it was. Nothing to do but wait for the box to say done.
-- (Not "default": on Forever it left unreadable text in five settings, run of
-- 2026-11-11, till the next "off".)
local CAM_WORDS = { "on", "basic", "full", "focusOn", "focusOff", "headMove", "heavyHeadMove", "lowHeadMove",
	"noHeadMove" }
local CAM_WAIT = 0.4 -- seconds for a word's settings to land
local camRun
local function CamNames()
	local names, seen, others = {}, {}, {}
	local list = C_Console and C_Console.GetAllCommands and select(2, pcall(C_Console.GetAllCommands))
		or (_G.ConsoleGetAllCommands and select(2, pcall(_G.ConsoleGetAllCommands)))
	for _, info in ipairs(type(list) == "table" and list or {}) do
		local name = type(info) == "table" and info.command
		if type(name) == "string" and name:lower():find("cam", 1, true) then
			local ok, value = pcall(GetCVar, name)
			if ok and value ~= nil then
				if not seen[name] then seen[name], names[#names + 1] = info, name end
			else
				others[#others + 1] = info
			end
		end
	end
	for _, name in ipairs(CAMERA_CVARS) do
		if not seen[name] and GetCVar(name) ~= nil then seen[name], names[#names + 1] = {}, name end
	end
	table.sort(names)
	return names, seen, others, type(list) == "table" and #list or nil
end
local function CamRead(names)
	local values = {}
	for _, name in ipairs(names) do values[name] = Text(GetCVar(name)) end
	return values
end
local function CamExec(word)
	if not ConsoleExec then return "no ConsoleExec" end
	local ok, err = pcall(ConsoleExec, "ActionCam " .. word)
	return ok and "ran" or ("failed: " .. Text(err))
end
local function CamEnd()
	local run = camRun
	camRun = nil
	local back = 0
	for _, name in ipairs(run.names) do
		if Text(GetCVar(name)) ~= run.start[name] then
			pcall(SetCVar, name, run.start[name])
			back = back + 1
		end
	end
	ns.shoulderTestHold = nil
	if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	Log(("cams: done, %d settings put back"):format(back))
	KitBox("Cams run done", "check log: /reload", 0.3, 1, 0.3)
	C_Timer.After(8, function() if not camRun then KitBoxHide() end end)
end
local function CamStep(at)
	local run = camRun
	local word = CAM_WORDS[at]
	if not word then return CamEnd() end
	KitBox(("Cams %d/%d"):format(at, #CAM_WORDS), "ActionCam " .. word .. " (just wait)", 0.7, 0.7, 0.7)
	local off = CamExec("off")
	C_Timer.After(CAM_WAIT, function()
		if camRun ~= run then return end
		local before = CamRead(run.names)
		local result = CamExec(word)
		C_Timer.After(CAM_WAIT, function()
			if camRun ~= run then return end
			local after, changed = CamRead(run.names), {}
			for _, name in ipairs(run.names) do
				if after[name] ~= before[name] then
					changed[#changed + 1] = ("%s %s -> %s"):format(name, before[name], after[name])
				end
			end
			Log(("cams: ActionCam %s (off %s, it %s): %d changed from off"):format(word, off, result, #changed))
			for _, line in ipairs(changed) do Log("cams:   " .. line) end
			CamStep(at + 1)
		end)
	end)
end
local function Cams()
	if camRun then return ns.Print("shoulder cams: already running") end
	local names, seen, others, total = CamNames()
	Log(("cams: %s | console list %s entries, %d settings and %d commands with 'cam'"):format(Who(), Text(total), #names, #others))
	for _, name in ipairs(names) do
		local default = C_CVar and C_CVar.GetCVarDefault and C_CVar.GetCVarDefault(name)
		Log(("cams: setting %s = %s (default %s) | %s"):format(name, Text(GetCVar(name)), Text(default), Text(seen[name].help)))
	end
	for _, info in ipairs(others) do
		Log(("cams: command %s (type %s) | %s"):format(Text(info.command), Text(info.commandType), Text(info.help)))
	end
	camRun = { names = names, start = CamRead(names) }
	ns.shoulderTestHold = true
	-- (What "off" itself changes from how things are now.)
	local result = CamExec("off")
	C_Timer.After(CAM_WAIT, function()
		local run = camRun
		if not run then return end
		local after, count = CamRead(run.names), 0
		for _, name in ipairs(run.names) do
			if after[name] ~= run.start[name] then
				count = count + 1
				Log(("cams:   off: %s %s -> %s"):format(name, run.start[name], after[name]))
			end
		end
		Log(("cams: ActionCam off (%s): %d changed from how it was"):format(result, count))
		CamStep(1)
	end)
	ns.Print("shoulder cams: running, about 10 s; the warning popup may come up, leave it")
end

-- map: mapping what each of the game's camera settings does. Run 1, "still":
-- you stand still and touch nothing while recording the screen. Per trial
-- (MAP_STILL) the settings named go on over a plain camera (ActionCam off),
-- then the same moves each time: wait, zoom in 3 and back out; then the
-- settings go back. Each
-- trial's start and its zoom every 0.05 s are logged; the view's moves are
-- read off the recording. Typed again while running: stops. What was changed
-- is kept in the saved settings till it's back, so a reload mid-run can't
-- leave it on.
-- (The first run, 2026-11-11: 2 minutes in, at trial 22, the standing-still
-- camera took the view and turned and zoomed through the rest. So while a run
-- is on it holds the view as a camera of its own ("maptest"), and keeps
-- "stood still since" at now. "map still 22" starts at trial 22.
-- And from its first trials the view's tilt wandered off, to the sky by trial
-- 10: the turn and tilt moves went at your full speed (MoveView's number
-- does nothing), 72 and 36 degrees each way, and didn't come back to where
-- they began. The second run held the turn and tilt speed settings at 10 and
-- set the saved view at each trial's start: the turns were as big as before
-- (a speed setting written low is put back as yours by Core.lua's watch,
-- unless held with ns.SetHeldSpeed), and SetView blends over about a second,
-- into the trial. So this run makes no turn or tilt at all, only the zoom
-- (turning's for the walking run, with held speeds), and the saved view
-- (view VIEW_SLOT) is set as each trial's settings go back, with
-- TRIAL_LENGTH - TRIAL_BACK seconds for its blend before the next.)
do
	local VIEW_SLOT = 4
	local P, H, F = "test_cameraDynamicPitch", "test_cameraHeadMovementStrength", "test_cameraTargetFocus"
	local PLAIN = { [SHOULDER] = "0", [P] = "0", [H] = "0", [F .. "EnemyEnable"] = "0", [F .. "InteractEnable"] = "0" }
	local MAP_STILL = {
		{ "plain camera" },
		{ "shoulder 2", { [SHOULDER] = "2" } },
		{ "shoulder 2 + keep character centered", { [SHOULDER] = "2", [CENTERED] = "1" } },
		{ "shoulder 2 + reduce unexpected movement", { [SHOULDER] = "2", [REDUCE] = "1" } },
		{ "tilt", { [P] = "1" } },
		{ "tilt + feet pad 0.2", { [P] = "1", [P .. "BaseFovPad"] = "0.2" } },
		{ "tilt + feet pad 0.7", { [P] = "1", [P .. "BaseFovPad"] = "0.7" } },
		{ "tilt + down scale 1", { [P] = "1", [P .. "BaseFovPadDownScale"] = "1" } },
		{ "tilt + flying pad 0.2", { [P] = "1", [P .. "BaseFovPadFlying"] = "0.2" } },
		{ "tilt + smart pivot cutoff 30", { [P] = "1", [P .. "SmartPivotCutoffDist"] = "30" } },
		{ "tilt + keep character centered", { [P] = "1", [CENTERED] = "1" } },
		{ "head movement 2", { [H] = "2" } },
		{ "head 2 + standing strength 1", { [H] = "2", test_cameraHeadMovementStandingStrength = "1" } },
		{ "head 2 + standing damp rate 1", { [H] = "2", test_cameraHeadMovementStandingDampRate = "1" } },
		{ "head 2 + range scale 20", { [H] = "2", test_cameraHeadMovementRangeScale = "20" } },
		{ "head 2 + dead zone 0.2", { [H] = "2", test_cameraHeadMovementDeadZone = "0.2" } },
		{ "bobbing", { cameraBobbing = "1" } },
		{ "bobbing + smooth speed 0.1", { cameraBobbing = "1", cameraBobbingSmoothSpeed = "0.1" } },
		{ "custom view smoothing", { cameraCustomViewSmoothing = "1" } },
		{ "distance rate x3", { cameraDistanceRateMult = "3" } },
		{ "zoom speed 5", { cameraZoomSpeed = "5" } },
		{ "zoom speed 50", { cameraZoomSpeed = "50" } },
		{ "field of view 60", { cameraFov = "60" } },
		{ "field of view 60, smooth speed 0.05", { cameraFov = "60", cameraFoVSmoothSpeed = "0.05" } },
		{ "ground smooth speed 1", { cameraGroundSmoothSpeed = "1" } },
		{ "yaw smooth speed 20", { cameraYawSmoothSpeed = "20" } },
		{ "yaw smooth min/max 10/30", { cameraYawSmoothMin = "10", cameraYawSmoothMax = "30" } },
		{ "pitch smooth speed 5", { cameraPitchSmoothSpeed = "5" } },
		{ "pitch smooth min/max 10/60", { cameraPitchSmoothMin = "10", cameraPitchSmoothMax = "60" } },
		{ "pivot off", { cameraPivot = "0" } },
		{ "pivot DX max 0.5", { cameraPivotDXMax = "0.5" } },
		{ "pivot DY min 0.5", { cameraPivotDYMin = "0.5" } },
		{ "smooth off", { cameraSmooth = "0" } },
		{ "smooth pitch off", { cameraSmoothPitch = "0" } },
		{ "smooth yaw off", { cameraSmoothYaw = "0" } },
		{ "follow style 1", { cameraSmoothStyle = "1" } },
		{ "follow style 2", { cameraSmoothStyle = "2" } },
		{ "follow style 4", { cameraSmoothStyle = "4" } },
		{ "smooth time min/max 2/2", { cameraSmoothTimeMin = "2", cameraSmoothTimeMax = "2" } },
		{ "tracking style 1", { cameraSmoothTrackingStyle = "1" } },
		{ "target smooth speed 10", { cameraTargetSmoothSpeed = "10" } },
		{ "terrain tilt", { cameraTerrainTilt = "1" } },
		{ "Z smooth 2", { cameraZSmooth = "2" } },
		{ "Z smooth 0", { cameraZSmooth = "0" } },
		{ "action combat camera", { ActionCombatCameraEnable = "1" } },
		{ "follow on stick", { CameraFollowOnStick = "1" } },
		{ "max zoom factor 2.6", { cameraDistanceMaxZoomFactor = "2.6" } },
		{ "plain camera again" },
	}
	-- (Seconds into a trial; each move's the same in every trial.)
	local MOVES = {
		{ 1.0, "CameraZoomIn", 3 }, { 2.0, "CameraZoomOut", 3 },
	}
	local TRIAL_BACK, TRIAL_LENGTH = 3.0, 4.5
	local run
	Running.map = function() return run ~= nil end
	local function Put(values)
		for name, value in pairs(values) do
			if GetCVar(name) ~= nil then pcall(SetCVar, name, value) end
		end
	end
	-- Sets these, remembering (in the saved settings too) what each was.
	local function Change(values)
		local keep = ns.db.shoulderMapKeep or {}
		ns.db.shoulderMapKeep = keep
		for name, value in pairs(values) do
			local now = GetCVar(name)
			if now ~= nil then
				if keep[name] == nil then keep[name] = Text(now) end
				pcall(SetCVar, name, value)
			end
		end
	end
	local function AllBack()
		local keep = ns.db and ns.db.shoulderMapKeep
		if not keep then return 0 end
		local count = 0
		for name, value in pairs(keep) do
			pcall(SetCVar, name, value)
			count = count + 1
		end
		ns.db.shoulderMapKeep = nil
		return count
	end
	local function End(why)
		if not run then return end
		run.ticker:Cancel()
		if run.events then run.events:UnregisterAllEvents() end
		if run.view then ns.CallCameraFunction("SetView", VIEW_SLOT) end
		run = nil
		local count = AllBack()
		ns.shoulderTestHold = nil
		if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
		Log(("map: %s, %d settings back"):format(why, count))
	end
	local function Begin(at)
		local trial = MAP_STILL[at]
		if not trial then
			End("done")
			KitBox("Map run done", "stop the recording, then /reload", 0.3, 1, 0.3)
			C_Timer.After(8, function() if not run then KitBoxHide() end end)
			return
		end
		local missing = {}
		for name in pairs(trial[2] or {}) do
			if GetCVar(name) == nil then missing[#missing + 1] = name end
		end
		run.at, run.began, run.move, run.back, run.zooms = at, GetTime(), 1, false, {}
		Change(trial[2] or {})
		Log(("map: trial %d (%s) starts, zoom %.2f%s"):format(at, trial[1], Zoom(),
			#missing > 0 and (", not on this client: " .. table.concat(missing, ", ")) or ""))
		KitBox(("Map %d/%d  %s"):format(at, #MAP_STILL, trial[1]), "stand still, hands off", 0.7, 0.7, 0.7)
	end
	local function Tick()
		if not run then return end
		ns.stillSince = GetTime()
		if not run.at then return end
		local into = GetTime() - run.began
		while MOVES[run.move] and into >= MOVES[run.move][1] do
			local move = MOVES[run.move]
			ns.CallCameraFunction(move[2], move[3])
			run.move = run.move + 1
		end
		if into >= 1.0 and into < TRIAL_BACK then run.zooms[#run.zooms + 1] = ("%.2f"):format(Zoom()) end
		if not run.back and into >= TRIAL_BACK then
			run.back = true
			Log(("map: trial %d zoom from 1.0 s, every 0.05 s: %s"):format(run.at, table.concat(run.zooms, " ")))
			-- (This trial's settings back to how they were; the plain camera stays.)
			local keep, back = ns.db.shoulderMapKeep or {}, {}
			for name in pairs(MAP_STILL[run.at][2] or {}) do
				back[name] = PLAIN[name] or keep[name]
			end
			Put(back)
			if run.view then ns.CallCameraFunction("SetView", VIEW_SLOT) end
		end
		if into >= TRIAL_LENGTH then Begin(run.at + 1) end
	end
	-- Run 2, "talk": the camera's turn to whoever you talk to
	-- (test_cameraTargetFocusInteract...). You stand near an NPC that opens a
	-- window (a vendor, a quest giver), it well off to one side of the screen,
	-- and right-click it once per trial when the box says; the window's closed
	-- for you TALK_HOLD later, and the view's given TALK_RETURN to come back.
	-- Logged per trial: when the window opened and closed, and the NPC's
	-- nameplate's spot every 0.05 s where the game lets it be read; the turn's
	-- read off the recording.
	local I = F .. "Interact"
	local MAP_TALK = {
		{ "focus off" },
		{ "focus on", { [I .. "Enable"] = "1" } },
		{ "turn strength 0.3", { [I .. "Enable"] = "1", [I .. "StrengthYaw"] = "0.3" } },
		{ "turn strength 2", { [I .. "Enable"] = "1", [I .. "StrengthYaw"] = "2" } },
		{ "tilt strength 0", { [I .. "Enable"] = "1", [I .. "StrengthPitch"] = "0" } },
		{ "tilt strength 2", { [I .. "Enable"] = "1", [I .. "StrengthPitch"] = "2" } },
		{ "target smooth speed 10", { [I .. "Enable"] = "1", cameraTargetSmoothSpeed = "10" } },
		{ "target smooth speed 400", { [I .. "Enable"] = "1", cameraTargetSmoothSpeed = "400" } },
		{ "yaw smooth speed 20", { [I .. "Enable"] = "1", cameraYawSmoothSpeed = "20" } },
		{ "pitch smooth speed 5", { [I .. "Enable"] = "1", cameraPitchSmoothSpeed = "5" } },
		{ "smooth off", { [I .. "Enable"] = "1", cameraSmooth = "0" } },
		{ "follow style 4", { [I .. "Enable"] = "1", cameraSmoothStyle = "4" } },
		{ "with shoulder 2", { [I .. "Enable"] = "1", [SHOULDER] = "2" } },
		{ "focus on again", { [I .. "Enable"] = "1" } },
	}
	-- Run 3, "ramp": whether the turn follows its strength while the window's
	-- already open, so a slow turn can be made by stepping it (the talk run,
	-- 2026-11-11: no speed setting, the turn's always about 0.2 s; strength is
	-- a straight share). step = the strengths jump from 0 to full this long
	-- after the window opens; ramp = they go from 0 to full over this long
	-- (eased); yawOnly = the tilt strength stays 0; enableAt = focus itself
	-- switched on this long after. Each write is logged.
	local MAP_RAMP = {
		{ "focus on, as before", { [I .. "Enable"] = "1" }, hold = 4 },
		{ "0, then full at once after 1.5 s", { [I .. "Enable"] = "1", [I .. "StrengthYaw"] = "0",
			[I .. "StrengthPitch"] = "0" }, step = 1.5, hold = 4 },
		{ "0 to full over 2 s", { [I .. "Enable"] = "1", [I .. "StrengthYaw"] = "0", [I .. "StrengthPitch"] = "0" },
			ramp = 2, hold = 4 },
		{ "0 to full over 2 s, turn only", { [I .. "Enable"] = "1", [I .. "StrengthYaw"] = "0",
			[I .. "StrengthPitch"] = "0" }, ramp = 2, yawOnly = true, hold = 4 },
		{ "focus switched on 1.5 s in", { [I .. "Enable"] = "0" }, enableAt = 1.5, hold = 4 },
	}
	-- Run 4, "back": the way back as the window closes is the game's 0.2 s snap
	-- (2026-11-12: "when you stop talking it's really fast"); once closed the
	-- focus has no one to turn to, so slowing it means the camera itself being
	-- where the focus points before the close. swing = { at, for, degrees a
	-- second, ramp }: camera follow swings it round behind you (ns.CenterCamera,
	-- as the quest cam does: you face whoever you talk to); down = { at, over }:
	-- the strengths eased back to 0 (what a slow way back looks like, if the
	-- close were known ahead). The run closes each window at hold; your facing
	-- is logged at the open, the close and 2.5 s after.
	local SWING = 45 -- degrees a second at most (the quest cam's)
	local MAP_BACK = {
		{ "as built", { [I .. "Enable"] = "1", [I .. "StrengthYaw"] = "0", [I .. "StrengthPitch"] = "0" },
			ramp = 1.5, hold = 4.5 },
		{ "swing behind you, focus kept", { [I .. "Enable"] = "1", [I .. "StrengthYaw"] = "0",
			[I .. "StrengthPitch"] = "0" }, ramp = 1.5, swing = { 1.6, 2.6, SWING, 1 }, hold = 4.5 },
		{ "swing behind you, focus eased off", { [I .. "Enable"] = "1", [I .. "StrengthYaw"] = "0",
			[I .. "StrengthPitch"] = "0" }, ramp = 1.5, swing = { 1.6, 2.6, SWING, 1 }, down = { 1.6, 2.4 }, hold = 4.5 },
		{ "eased back before the close", { [I .. "Enable"] = "1", [I .. "StrengthYaw"] = "0",
			[I .. "StrengthPitch"] = "0" }, ramp = 1.5, down = { 2.5, 1.5 }, hold = 4.5 },
		{ "as built again", { [I .. "Enable"] = "1", [I .. "StrengthYaw"] = "0", [I .. "StrengthPitch"] = "0" },
			ramp = 1.5, hold = 4.5 },
	}
	local function Facing()
		local ok, facing = pcall(GetPlayerFacing)
		local made, text = pcall(string.format, "%.1f", ok and facing and math.deg(facing) or -1)
		return made and text or "secret"
	end
	-- Run 6, "friend" (2026-11-14): can the turn stay on whoever you talk to
	-- once the talk's over? The talk turn is the game's and goes with the talk
	-- (Accept ends it, then the next quest's window opens: the camera goes to
	-- the middle and back). The game's turn to your target (the enemy focus)
	-- stayed turned after a clear on retail, no snap ("enemy" run), but it was
	-- only ever tried on enemies. So, with the NPC targeted: does it turn to a
	-- friendly target at all (3), and does it keep the view on them when the
	-- talk's closed (2, 4) where the talk turn alone snaps back (1)? Both are
	-- eased in over 1.5 s (out of combat it only moves while its strengths
	-- change). Screenshots: at the open, just before the close, 0.4 s and 2 s
	-- after it; read off those.
	local TE = F .. "Enemy"
	local TALK_OFF = { [I .. "Enable"] = "1", [I .. "StrengthYaw"] = "0", [I .. "StrengthPitch"] = "0" }
	local AIM_OFF = { [TE .. "Enable"] = "1", [TE .. "StrengthYaw"] = "0", [TE .. "StrengthPitch"] = "0" }
	local function Both(a, b)
		local both = {}
		for k, v in pairs(a) do both[k] = v end
		for k, v in pairs(b) do both[k] = v end
		return both
	end
	local MAP_FRIEND = {
		{ "talk turn only (as now)", TALK_OFF, ramp = 1.5, hold = 4, shots = true },
		{ "talk turn + target turn", Both(TALK_OFF, AIM_OFF), ramp = 1.5, aimRamp = true, hold = 4, shots = true },
		{ "target turn only", Both({ [I .. "Enable"] = "0" }, AIM_OFF), ramp = 1.5, aimRamp = true, hold = 4,
			shots = true },
		{ "talk turn + target turn again", Both(TALK_OFF, AIM_OFF), ramp = 1.5, aimRamp = true, hold = 4, shots = true },
	}
	-- (Who the target is, against who you talk to, and the turn settings now.)
	local function FriendState()
		local function Read(fn, ...)
			local ok, value = pcall(fn, ...)
			if not ok then return "error" end
			if issecretvalue and issecretvalue(value) then return "secret" end
			return tostring(value)
		end
		return ("target %s (is the NPC %s, attackable %s, friend %s), npc %s | talk focus %s %s/%s, target focus %s %s/%s"):format(
			Read(UnitName, "target"), Read(UnitIsUnit, "target", "npc"), Read(UnitCanAttack, "player", "target"),
			Read(UnitIsFriend, "player", "target"), Read(UnitName, "npc"), Text(GetCVar(I .. "Enable")),
			Text(GetCVar(I .. "StrengthYaw")), Text(GetCVar(I .. "StrengthPitch")), Text(GetCVar(TE .. "Enable")),
			Text(GetCVar(TE .. "StrengthYaw")), Text(GetCVar(TE .. "StrengthPitch")))
	end
	-- A screenshot, the box hidden for it (back 0.2 s on), named in the log by
	-- the file's time (WoWScrnShot_MMDDYY_HHMMSS). Called from our own
	-- function: handed to a timer itself it was refused on Forever.
	local function Shot(what, line)
		KitBoxHide()
		local ok, err = pcall(function() Screenshot() end)
		Log(ok and ("map: screenshot %s at %s | %s"):format(what, date("%m%d%y_%H%M%S"), FriendState())
			or ("map: screenshot %s failed: %s"):format(what, tostring(err)))
		local this = run
		C_Timer.After(0.2, function()
			if run == this and run.at then
				KitBox(("Talk %d/%d  %s"):format(run.at, #run.list, run.list[run.at][1]), line, 1, 0.82, 0)
			end
		end)
	end
	local PITCH_FULL = "0.75" -- (the game's default tilt strength)
	local TALK_SETTLE, TALK_HOLD, TALK_RETURN = 1.5, 2.5, 2.5
	local TALK_EVENTS = { "GOSSIP_SHOW", "MERCHANT_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS",
		"QUEST_COMPLETE", "TRAINER_SHOW" }
	-- (The NPC's nameplate can't be measured on Forever: GetCenter refused, the
	-- talk run. So the turn's read off the recording only.)
	local function TalkClose()
		if C_GossipInfo and C_GossipInfo.CloseGossip then pcall(C_GossipInfo.CloseGossip) end
		for _, name in ipairs({ "CloseMerchant", "CloseQuest", "CloseTrainer" }) do
			if _G[name] then pcall(_G[name]) end
		end
	end
	local function TalkBox(line, r, g, b)
		KitBox(("Talk %d/%d  %s"):format(run.at, #run.list, run.list[run.at][1]), line, r, g, b)
	end
	local function TalkBegin(at)
		local trial = run.list[at]
		if not trial then
			End("done")
			KitBox("Talk run done", "stop the recording, then /reload", 0.3, 1, 0.3)
			C_Timer.After(8, function() if not run then KitBoxHide() end end)
			return
		end
		run.at, run.phase, run.began, run.writes = at, "settle", GetTime(), {}
		run.lastYaw, run.lastPitch, run.enabled, run.swung = nil, nil, nil, nil
		run.shotOpen, run.shotTurned, run.shotClosed, run.shotAfter = nil, nil, nil, nil
		Change(trial[2] or {})
		Log(("map: talk %d (%s) on, zoom %.2f"):format(at, trial[1], Zoom()))
		TalkBox("wait...", 0.7, 0.7, 0.7)
	end
	local function TalkTick()
		if not run then return end
		ns.stillSince = GetTime()
		if not run.at then return end
		local into = GetTime() - run.began
		if run.phase == "settle" and into >= TALK_SETTLE then
			run.phase, run.clickFacing = "click", Facing()
			TalkBox(run.friend and "LEFT-CLICK THE NPC to target them, then RIGHT-CLICK them (then hands off)"
				or "RIGHT-CLICK THE NPC now (then hands off)", 0.3, 1, 0.3)
		elseif run.phase == "open" then
			local trial = run.list[run.at]
			if trial.ramp or trial.step then
				local k
				if trial.ramp then
					k = math.min(1, into / trial.ramp)
					k = k * k * (3 - 2 * k)
				else
					k = into >= trial.step and 1 or 0
				end
				if trial.down and into >= trial.down[1] then
					local d = math.min(1, (into - trial.down[1]) / trial.down[2])
					k = k * (1 - d * d * (3 - 2 * d))
				end
				local yaw = ("%.3f"):format(k)
				local pitch = ("%.3f"):format(trial.yawOnly and 0 or k * tonumber(PITCH_FULL))
				if yaw ~= run.lastYaw or pitch ~= run.lastPitch then
					pcall(SetCVar, I .. "StrengthYaw", yaw)
					pcall(SetCVar, I .. "StrengthPitch", pitch)
					-- (The target turn too, to the same strengths as the talk's.)
					if trial.aimRamp then
						pcall(SetCVar, TE .. "StrengthYaw", yaw)
						pcall(SetCVar, TE .. "StrengthPitch", pitch)
					end
					run.lastYaw, run.lastPitch = yaw, pitch
					run.writes[#run.writes + 1] = ("%.2f:%s/%s"):format(into, yaw, pitch)
				end
			end
			if trial.swing and not run.swung and into >= trial.swing[1] then
				run.swung = true
				ns.CenterCamera(trial.swing[2], trial.swing[3], 0, trial.swing[4])
				run.writes[#run.writes + 1] = ("%.2f:swing"):format(into)
			end
			if trial.enableAt and not run.enabled and into >= trial.enableAt then
				run.enabled = true
				pcall(SetCVar, I .. "Enable", "1")
				run.writes[#run.writes + 1] = ("%.2f:on"):format(into)
			end
			if trial.shots and not run.shotOpen and into >= 0.1 then
				run.shotOpen = true
				Shot(("%d open"):format(run.at), "hands off...")
			end
			if trial.shots and not run.shotTurned and into >= (trial.hold or TALK_HOLD) - 0.3 then
				run.shotTurned = true
				Shot(("%d turned, before the close"):format(run.at), "hands off: the window closes now")
			end
			if into >= (trial.hold or TALK_HOLD) then
				run.phase, run.began = "return", GetTime()
				TalkClose()
				Log(("map: talk %d closed, facing %s; written (s in: turn/tilt strength): %s"):format(run.at, Facing(),
					#run.writes > 0 and table.concat(run.writes, " ") or "nothing"))
				TalkBox("wait...", 0.7, 0.7, 0.7)
			end
		elseif run.phase == "return" then
			local trial = run.list[run.at]
			if trial.shots and not run.shotClosed and into >= 0.4 then
				run.shotClosed = true
				Shot(("%d closed 0.4 s"):format(run.at), "hands off...")
			end
			if trial.shots and not run.shotAfter and into >= 2 then
				run.shotAfter = true
				Shot(("%d closed 2 s"):format(run.at), "hands off...")
			end
			if into >= TALK_RETURN then
				Log(("map: talk %d back, facing %s"):format(run.at, Facing()))
				local keep, back = ns.db.shoulderMapKeep or {}, {}
				for name in pairs(run.list[run.at][2] or {}) do
					back[name] = PLAIN[name] or keep[name]
				end
				Put(back)
				if run.view then ns.CallCameraFunction("SetView", VIEW_SLOT) end
				TalkBegin(run.at + 1)
			end
		end
	end
	local function TalkStart(list, label)
		ns.shoulderTestHold = true
		Change(PLAIN)
		-- (Ramps: the strengths go back too, whichever trial ends the run.)
		Change({ [I .. "StrengthYaw"] = GetCVar(I .. "StrengthYaw"), [I .. "StrengthPitch"] = GetCVar(I .. "StrengthPitch"),
			[TE .. "StrengthYaw"] = GetCVar(TE .. "StrengthYaw"), [TE .. "StrengthPitch"] = GetCVar(TE .. "StrengthPitch") })
		run = { ticker = C_Timer.NewTicker(0.05, TalkTick), view = _G.SaveView and pcall(_G.SaveView, VIEW_SLOT) or false,
			events = CreateFrame("Frame"), list = list }
		for _, event in ipairs(TALK_EVENTS) do pcall(run.events.RegisterEvent, run.events, event) end
		local this = run
		run.events:SetScript("OnEvent", function(_, event)
			if run ~= this or run.phase ~= "click" then return end
			run.phase, run.began = "open", GetTime()
			Log(("map: talk %d opened (%s) by %s, facing %s (at the click %s) | %s"):format(run.at, event,
				Text(UnitName("npc")), Facing(), run.clickFacing or "?", FriendState()))
			TalkBox("hands off...", 1, 0.82, 0)
		end)
		Log(("map: %s run, %d trials | %s | screen %.0f x %.0f, view saved %s, zoom %.2f"):format(label, #list, Who(),
			WorldFrame:GetWidth(), WorldFrame:GetHeight(), Text(run.view), Zoom()))
		ns.Print(("shoulder map: record your screen; %d right-clicks on the NPC, told when; type it again to stop"):format(
			#list))
		C_Timer.After(1, function() if run == this and not run.at then TalkBegin(1) end end)
	end
	-- Run 5, "walk": what the game's settings do while you move (2026-11-12),
	-- over the Shoulder Cam as built. Per trial you're told, by the box: stand,
	-- WALK forward, keep walking and TURN LEFT (hold A), STOP; then its
	-- settings go back to yours. Logged per trial: its start and, every 0.1 s,
	-- your speed and facing (to line the recording up); the view's moves are
	-- read off the recording. A setting this client hasn't got is named in the
	-- trial's start line.
	-- (First run, 2026-11-12, Stormwind streets: trials with the same settings
	-- came out as far apart as any two settings, the walks too uneven (mouse
	-- turns, a turn or none, slopes). So the second: on flat open ground, no
	-- mouse, and as built three times through it, to show how far apart the
	-- same settings come out; a setting counts only if it's further off.)
	local MAP_WALK = {
		{ "as built" },
		{ "follow style 2 (always)", { cameraSmoothStyle = "2" } },
		{ "follow style 4 (smart)", { cameraSmoothStyle = "4" } },
		{ "terrain tilt", { cameraTerrainTilt = "1" } },
		{ "as built (2nd)" },
		{ "tilt (dynamic pitch)", { [P] = "1" } },
		{ "head movement 1", { [H] = "1" } },
		{ "bobbing", { cameraBobbing = "1" } },
		{ "as built (3rd)" },
	}
	-- (Seconds into a trial: what the box says from then.)
	local WALK_STEPS = {
		{ 0, "stand still, hands off the mouse", 0.7, 0.7, 0.7 }, { 1.5, "WALK FORWARD (hold W only)", 0.3, 1, 0.3 },
		{ 4.5, "keep walking + TURN LEFT (W and your turn key, no mouse)", 1, 0.82, 0 }, { 7, "STOP, hands off", 1, 0.3, 0.3 },
	}
	local WALK_LENGTH, WALK_BACK = 10, 8.5
	local function WalkBegin(at)
		local trial = MAP_WALK[at]
		if not trial then
			End("done")
			KitBox("Walk run done", "stop the recording, then /reload", 0.3, 1, 0.3)
			C_Timer.After(8, function() if not run then KitBoxHide() end end)
			return
		end
		local missing = {}
		for name in pairs(trial[2] or {}) do
			if GetCVar(name) == nil then missing[#missing + 1] = name end
		end
		run.at, run.began, run.step, run.track, run.back = at, GetTime(), 0, {}, false
		Change(trial[2] or {})
		Log(("map: walk %d (%s) starts, zoom %.2f, offset %s%s"):format(at, trial[1], Zoom(), Text(GetCVar(SHOULDER)),
			#missing > 0 and (", not on this client: " .. table.concat(missing, ", ")) or ""))
	end
	local function WalkTick()
		if not run then return end
		ns.stillSince = GetTime()
		if not run.at then return end
		local into = GetTime() - run.began
		local step = WALK_STEPS[run.step + 1]
		if step and into >= step[1] then
			run.step = run.step + 1
			KitBox(("Walk %d/%d  %s"):format(run.at, #MAP_WALK, MAP_WALK[run.at][1]), step[2], step[3], step[4], step[5])
			Log(("map: walk %d: %s"):format(run.at, step[2]))
		end
		if into < WALK_BACK and #run.track < into * 10 then
			local ok, speed = pcall(GetUnitSpeed, "player")
			local made, text = pcall(string.format, "%.1f", ok and speed or -1)
			run.track[#run.track + 1] = ("%.1f:%s:%s"):format(into, made and text or "?", Facing())
		end
		if not run.back and into >= WALK_BACK then
			run.back = true
			Log(("map: walk %d track (s in:speed:facing): %s"):format(run.at, table.concat(run.track, " ")))
			local keep, back = ns.db.shoulderMapKeep or {}, {}
			for name in pairs(MAP_WALK[run.at][2] or {}) do back[name] = keep[name] end
			Put(back)
		end
		if into >= WALK_LENGTH then WalkBegin(run.at + 1) end
	end
	local function WalkStart()
		run = { ticker = C_Timer.NewTicker(0.05, WalkTick) }
		Log(("map: walk run, %d trials of %d s | %s | offset %s, zoom %.2f"):format(#MAP_WALK, WALK_LENGTH, Who(),
			Text(GetCVar(SHOULDER)), Zoom()))
		ns.Print(("shoulder map: record your screen; about %d minutes in the open, walk and turn when told; " ..
			"type it again to stop"):format(math.ceil(#MAP_WALK * WALK_LENGTH / 60)))
		local this = run
		C_Timer.After(1, function() if run == this and not run.at then WalkBegin(1) end end)
	end
	-- Run 6, "enemy": the camera's turn to an enemy you target
	-- (test_cameraTargetFocusEnemy..., what "ActionCam full" adds), over the
	-- Shoulder Cam as built. You stand with an enemy well off to one side of
	-- the screen (one that won't attack: a training dummy, or a low one) and
	-- per trial target it when the box says, then clear it (Esc) when told.
	-- ramp = the strengths go 0 to full over this long once targeted (the talk
	-- turn's way); down = { at, over }: eased back to 0 before the clear.
	-- Logged per trial: when it was targeted and cleared, what was written,
	-- your facing; the turn's read off the recording.
	local E = F .. "Enemy"
	local MAP_ENEMY = {
		{ "focus off", { [E .. "Enable"] = "0" } },
		{ "focus on", { [E .. "Enable"] = "1" } },
		{ "turn strength 0.3", { [E .. "Enable"] = "1", [E .. "StrengthYaw"] = "0.3" } },
		{ "tilt strength 0", { [E .. "Enable"] = "1", [E .. "StrengthPitch"] = "0" } },
		{ "eased in over 1.5 s", { [E .. "Enable"] = "1", [E .. "StrengthYaw"] = "0", [E .. "StrengthPitch"] = "0" },
			ramp = 1.5 },
		{ "eased in, eased back before the clear", { [E .. "Enable"] = "1", [E .. "StrengthYaw"] = "0",
			[E .. "StrengthPitch"] = "0" }, ramp = 1.5, down = { 3, 1.5 } },
		{ "focus on again", { [E .. "Enable"] = "1" } },
	}
	local ENEMY_SETTLE, ENEMY_HOLD, ENEMY_RETURN = 2.5, 5, 3 -- seconds: before "target", targeted till "clear", after
	local function EnemyBox(line, r, g, b)
		KitBox(("Enemy %d/%d  %s"):format(run.at, #MAP_ENEMY, MAP_ENEMY[run.at][1]), line, r, g, b)
	end
	local function EnemyBegin(at)
		local trial = MAP_ENEMY[at]
		if not trial then
			End("done")
			KitBox("Enemy run done", "stop the recording, then /reload", 0.3, 1, 0.3)
			C_Timer.After(8, function() if not run then KitBoxHide() end end)
			return
		end
		run.at, run.phase, run.began, run.writes, run.lastYaw, run.lastPitch = at, "settle", GetTime(), {}, nil, nil
		Change(trial[2] or {})
		Log(("map: enemy %d (%s) on, zoom %.2f, offset %s, focus %s turn %s tilt %s"):format(at, trial[1], Zoom(),
			Text(GetCVar(SHOULDER)), Text(GetCVar(E .. "Enable")), Text(GetCVar(E .. "StrengthYaw")),
			Text(GetCVar(E .. "StrengthPitch"))))
		EnemyBox("wait... (no target)", 0.7, 0.7, 0.7)
	end
	local function EnemyTick()
		if not run then return end
		ns.stillSince = GetTime()
		if not run.at then return end
		local into = GetTime() - run.began
		local trial = MAP_ENEMY[run.at]
		if run.phase == "settle" and into >= ENEMY_SETTLE then
			run.phase, run.clickFacing = "target", Facing()
			EnemyBox("TARGET THE ENEMY now (click it or Tab), then hands off", 0.3, 1, 0.3)
		elseif run.phase == "on" then
			if trial.ramp then
				local k = math.min(1, into / trial.ramp)
				k = k * k * (3 - 2 * k)
				if trial.down and into >= trial.down[1] then
					local d = math.min(1, (into - trial.down[1]) / trial.down[2])
					k = k * (1 - d * d * (3 - 2 * d))
				end
				local yaw, pitch = ("%.3f"):format(k * run.fullYaw), ("%.3f"):format(k * run.fullPitch)
				if yaw ~= run.lastYaw or pitch ~= run.lastPitch then
					pcall(SetCVar, E .. "StrengthYaw", yaw)
					pcall(SetCVar, E .. "StrengthPitch", pitch)
					run.lastYaw, run.lastPitch = yaw, pitch
					run.writes[#run.writes + 1] = ("%.2f:%s/%s"):format(into, yaw, pitch)
				end
			end
			if into >= ENEMY_HOLD and not run.told then
				run.told = true
				EnemyBox("CLEAR THE TARGET now (Esc), then hands off", 1, 0.82, 0)
			end
		elseif run.phase == "back" and into >= ENEMY_RETURN then
			Log(("map: enemy %d back, facing %s"):format(run.at, Facing()))
			local keep, back = ns.db.shoulderMapKeep or {}, {}
			for name in pairs(trial[2] or {}) do back[name] = keep[name] end
			Put(back)
			EnemyBegin(run.at + 1)
		end
	end
	local function EnemyStart()
		-- (The strengths go back too, whichever trial ends the run; full = the game's own, read now.)
		Change({ [E .. "Enable"] = GetCVar(E .. "Enable"), [E .. "StrengthYaw"] = GetCVar(E .. "StrengthYaw"),
			[E .. "StrengthPitch"] = GetCVar(E .. "StrengthPitch") })
		run = { ticker = C_Timer.NewTicker(0.05, EnemyTick), events = CreateFrame("Frame"),
			fullYaw = tonumber(GetCVar(E .. "StrengthYaw")) or 1, fullPitch = tonumber(GetCVar(E .. "StrengthPitch")) or 0.75 }
		pcall(run.events.RegisterEvent, run.events, "PLAYER_TARGET_CHANGED")
		local this = run
		run.events:SetScript("OnEvent", function()
			if run ~= this or not run.at then return end
			local has = UnitExists("target") and ns.Flag(UnitCanAttack("player", "target"))
			if has and run.phase == "target" then
				run.phase, run.began, run.told = "on", GetTime(), nil
				Log(("map: enemy %d targeted %s, facing %s (at the box %s)"):format(run.at, Text(UnitName("target")),
					Facing(), run.clickFacing or "?"))
				EnemyBox("hands off...", 1, 0.82, 0)
			elseif not UnitExists("target") and run.phase == "on" then
				Log(("map: enemy %d cleared %.1f s in, facing %s; written (s in: turn/tilt strength): %s"):format(run.at,
					GetTime() - run.began, Facing(), #run.writes > 0 and table.concat(run.writes, " ") or "nothing"))
				run.phase, run.began = "back", GetTime()
				EnemyBox("hands off...", 0.7, 0.7, 0.7)
			end
		end)
		Log(("map: enemy run, %d trials | %s | offset %s, zoom %.2f, the game's strengths turn %s tilt %s"):format(
			#MAP_ENEMY, Who(), Text(GetCVar(SHOULDER)), Zoom(), Text(run.fullYaw), Text(run.fullPitch)))
		ns.Print(("shoulder map: record your screen; %d targets, told when; type it again to stop"):format(#MAP_ENEMY))
		C_Timer.After(1, function() if run == this and not run.at then EnemyBegin(1) end end)
	end
	-- Run 7, "soft" (2026-11-16): Esc clears your target and the game's turn
	-- to it snaps back at once (Forever, user: "it comes back instant"), the
	-- strengths' 1.5 s glide back too late (they glide with no one to turn
	-- to). Clearing a target can't be held (protected), so: does the turn keep
	-- to the soft enemy target (SoftTargetEnemy), the one in front of you the
	-- game picks itself, once the hard one's gone? 1: as now (soft off), 2:
	-- soft on, strengths kept full after Esc (does it stay turned at all?),
	-- 3: soft on, eased back over 1.5 s (does it glide?). The soft target's
	-- logged every 0.1 s after Esc (the same enemy or not), with screenshots
	-- at full, then 0.1, 0.5, 1.0, 1.6 and 3 s after; read off those.
	local SE = "SoftTargetEnemy"
	local SOFT_ON = { [SE] = "3", [SE .. "Arc"] = "2", [SE .. "Range"] = "45" }
	local MAP_SOFT = {
		{ "as now: soft target off, eased back after Esc", { [SE] = "0" }, ease = true },
		{ "soft target on, the turn kept full after Esc", SOFT_ON },
		{ "soft target on, eased back after Esc", SOFT_ON, ease = true },
	}
	local SOFT_RAMP, SOFT_HOLD, SOFT_EASE, SOFT_AFTER = 1.5, 4, 1.5, 3.5
	-- (A second apart: the game names them by the second, so two in one second
	-- were one file, the run of 2026-11-16.)
	local SOFT_SHOTS = { 0.2, 1.2, 2.2, 3.2 }
	local function SoftBox(line, r, g, b)
		KitBox(("Soft %d/%d  %s"):format(run.at, #MAP_SOFT, MAP_SOFT[run.at][1]), line, r, g, b)
	end
	local function Plain(fn, ...)
		local ok, value = pcall(fn, ...)
		if not ok then return nil, "error" end
		if issecretvalue and issecretvalue(value) then return nil, "secret" end
		return value
	end
	-- Who the soft enemy target is now, and whether it's the one you cleared.
	local function SoftNow()
		local exists, why = Plain(UnitExists, "softenemy")
		if why then return "soft " .. why, nil end
		if not exists then return "no soft target", false end
		local guid = Plain(UnitGUID, "softenemy")
		local same = guid and run.guid and guid == run.guid
		if same == nil then same = run.name and Plain(UnitName, "softenemy") == run.name or false end
		return ("soft %s (%s)"):format(Text(Plain(UnitName, "softenemy")), same and "the same one" or "another"), same
	end
	local function SoftStrengths(k)
		k = k * k * (3 - 2 * k)
		local yaw, pitch = ("%.3f"):format(k * run.fullYaw), ("%.3f"):format(k * run.fullPitch)
		if yaw ~= run.lastYaw or pitch ~= run.lastPitch then
			pcall(SetCVar, E .. "StrengthYaw", yaw)
			pcall(SetCVar, E .. "StrengthPitch", pitch)
			run.lastYaw, run.lastPitch = yaw, pitch
		end
	end
	local function SoftShot(what, line)
		KitBoxHide()
		local ok, err = pcall(function() Screenshot() end)
		Log(ok and ("map: soft %d screenshot %s at %s | %s | strengths %s/%s"):format(run.at, what,
			date("%m%d%y_%H%M%S"), (SoftNow()), Text(GetCVar(E .. "StrengthYaw")), Text(GetCVar(E .. "StrengthPitch")))
			or ("map: soft %d screenshot %s failed: %s"):format(run.at, what, tostring(err)))
		local this = run
		C_Timer.After(0.2, function() if run == this and run.at then SoftBox(line, 1, 0.82, 0) end end)
	end
	local function SoftBegin(at)
		local trial = MAP_SOFT[at]
		if not trial then
			local lines = {}
			for i, verdict in ipairs(run.verdicts) do lines[#lines + 1] = ("%d: %s"):format(i, verdict) end
			Log("map: soft verdicts | " .. table.concat(lines, " | "))
			End("done")
			KitBox("Soft run done", "/reload and say check log", 0.3, 1, 0.3)
			C_Timer.After(10, function() if not run then KitBoxHide() end end)
			return
		end
		run.at, run.phase, run.began, run.lastYaw, run.lastPitch = at, "settle", GetTime(), nil, nil
		run.guid, run.name, run.shots, run.kept, run.lost, run.seen = nil, nil, {}, nil, nil, {}
		Put(trial[2])
		SoftStrengths(0)
		Log(("map: soft %d (%s) on | %s %s, arc %s, range %s | focus %s"):format(at, trial[1], SE, Text(GetCVar(SE)),
			Text(GetCVar(SE .. "Arc")), Text(GetCVar(SE .. "Range")), Text(GetCVar(E .. "Enable"))))
		SoftBox("wait... (no target)", 0.7, 0.7, 0.7)
	end
	local function SoftTick()
		if not run then return end
		ns.stillSince = GetTime()
		if not run.at then return end
		local into = GetTime() - run.began
		local trial = MAP_SOFT[run.at]
		if run.phase == "settle" and into >= 2 then
			if UnitExists("target") then
				SoftBox("CLEAR YOUR TARGET first (Esc)", 1, 0.3, 0.3)
			else
				run.phase = "target"
				-- (The view with no turn, to read the others against.)
				SoftShot("before targeting", "TAB to the enemy (well off to one side), then hands off")
			end
		elseif run.phase == "on" then
			SoftStrengths(math.min(1, into / SOFT_RAMP))
			if into >= SOFT_HOLD - 0.5 and not run.shots.full then
				run.shots.full = true
				SoftShot("at full", "hands off...")
			elseif into >= SOFT_HOLD and not run.told then
				run.told = true
				-- (The soft target on it while it's still targeted: without that
				-- there's nothing to test. A sheep, 2026-11-16: never picked.)
				local text, same = SoftNow()
				run.softBefore = same
				Log(("map: soft %d before Esc: %s"):format(run.at, text))
				SoftBox(same == false and trial[2] == SOFT_ON
					and "no soft target on it (try a RED enemy in front of you); PRESS ESC ONCE anyway"
					or "PRESS ESC ONCE now, then hands off", 1, 0.82, 0)
			end
		elseif run.phase == "back" then
			if trial.ease then SoftStrengths(1 - math.min(1, into / SOFT_EASE)) end
			for _, at in ipairs(SOFT_SHOTS) do
				if into >= at and not run.shots[at] then
					run.shots[at] = true
					SoftShot(("%.1f s after Esc"):format(at), "hands off...")
					break
				end
			end
			local slot = math.floor(into * 10)
			if not run.seen[slot] then
				run.seen[slot] = true
				local text, same = SoftNow()
				if same and not run.lost then run.kept = into elseif not same and not run.lost then run.lost = into end
				Log(("map: soft %d +%.1f s: %s | strengths %s/%s"):format(run.at, into, text,
					Text(GetCVar(E .. "StrengthYaw")), Text(GetCVar(E .. "StrengthPitch"))))
			end
			if into >= SOFT_AFTER then
				local verdict = trial[2] == SOFT_ON and not run.softBefore
					and "the soft target never picked it, even targeted: nothing tested (a critter? try a red enemy)"
					or run.kept and not run.lost and "the soft target kept the same enemy the whole time"
					or run.kept and ("the soft target kept the same enemy for %.1f s, then lost it"):format(run.lost)
					or "no soft target on that enemy after Esc"
				run.verdicts[#run.verdicts + 1] = trial[1] .. ": " .. verdict
				Log(("map: soft %d verdict: %s (the camera: read the screenshots)"):format(run.at, verdict))
				SoftBegin(run.at + 1)
			end
		end
	end
	-- from: the trial to start at (soft 3: the eased one only).
	local function SoftStart(from)
		if InCombatLockdown() then return ns.Print("shoulder map: out of a fight, please") end
		ns.shoulderTestHold = true -- (ShoulderCam.lua keeps its hands off the strengths meanwhile)
		-- (All of these go back at the end; full = the game's own strengths, read now.)
		Change({ [E .. "Enable"] = "1", [E .. "StrengthYaw"] = GetCVar(E .. "StrengthYaw"),
			[E .. "StrengthPitch"] = GetCVar(E .. "StrengthPitch"), [SE] = GetCVar(SE) or "0",
			[SE .. "Arc"] = GetCVar(SE .. "Arc") or "0", [SE .. "Range"] = GetCVar(SE .. "Range") or "0" })
		local yours = ns.db.shoulderCamYours or {}
		run = { ticker = C_Timer.NewTicker(0.05, SoftTick), events = CreateFrame("Frame"), verdicts = {},
			fullYaw = tonumber(yours[E .. "StrengthYaw"] or GetCVar(E .. "StrengthYaw")) or 0.5,
			fullPitch = tonumber(yours[E .. "StrengthPitch"] or GetCVar(E .. "StrengthPitch")) or 0.4 }
		-- (The Shoulder Cam keeps its own at 0 while nothing's targeted: the game's full is 0.5/0.4.)
		if run.fullYaw <= 0 then run.fullYaw = 0.5 end
		if run.fullPitch <= 0 then run.fullPitch = 0.4 end
		pcall(run.events.RegisterEvent, run.events, "PLAYER_TARGET_CHANGED")
		local this = run
		run.events:SetScript("OnEvent", function()
			if run ~= this or not run.at then return end
			local has = UnitExists("target") and ns.Flag(UnitCanAttack("player", "target"))
			if has and run.phase == "target" then
				run.phase, run.began, run.told = "on", GetTime(), nil
				run.guid, run.name = Plain(UnitGUID, "target"), Plain(UnitName, "target")
				Log(("map: soft %d targeted %s (guid %s), facing %s | %s"):format(run.at, Text(run.name),
					run.guid and "readable" or "unreadable", Facing(), (SoftNow())))
				SoftBox("hands off...", 1, 0.82, 0)
			elseif not UnitExists("target") and run.phase == "on" then
				Log(("map: soft %d cleared %.1f s in, facing %s | %s"):format(run.at, GetTime() - run.began, Facing(),
					(SoftNow())))
				run.phase, run.began = "back", GetTime()
				SoftBox("hands off...", 0.7, 0.7, 0.7)
			end
		end)
		Log(("map: soft run, %d trials | %s | offset %s, zoom %.2f, full strengths %s/%s"):format(#MAP_SOFT, Who(),
			Text(GetCVar(SHOULDER)), Zoom(), Text(run.fullYaw), Text(run.fullPitch)))
		ns.Print("shoulder map: soft run, 3 targets; do what the box says. Type it again to stop.")
		C_Timer.After(1, function() if run == this and not run.at then SoftBegin(from) end end)
	end
	-- Run 8, "switch" (2026-11-16): from one enemy to another, the game's
	-- turn jumps to the new one at once, a snap (user), the strengths full
	-- through it. A target change can't be held (protected), so: what if the
	-- strengths are dropped at the switch and eased back up? 1: as now (kept
	-- full), 2: to 0, eased up over 1.5 s, 3: to 30%, eased up over 1.5 s.
	-- Two enemies side by side, off to one side (a row of dummies). Screenshots
	-- on the first at full, then 0.2, 1.2, 2.2 and 3.2 s after the switch
	-- (a second apart: named by the second).
	local MAP_SWITCH = {
		{ "as now: kept full at the switch" },
		{ "dropped to 0 at the switch, eased up over 1.5 s", from = 0, ease = 1.5 },
		{ "dropped to 30% at the switch, eased up over 1.5 s", from = 0.3, ease = 1.5 },
		-- (4-6, the same day: 2 and 3 glided, but with a small turn back toward
		-- you first, a dip (user). Shallower drops, judged by eye: "switch 4".
		-- from is the share; the strength's eased from it, so 0.5, 0.6355 and
		-- 0.7555 are 50%, 70% and 85% of the strength.)
		{ "dropped to 50% at the switch, eased up over 1.5 s", from = 0.5, ease = 1.5, eye = true },
		{ "dropped to 70% at the switch, eased up over 1.5 s", from = 0.6355, ease = 1.5, eye = true },
		{ "dropped to 85% at the switch, eased up over 1.5 s", from = 0.7555, ease = 1.5, eye = true },
	}
	local SWITCH_SHOTS = { 0.2, 1.2, 2.2, 3.2 }
	local function SwitchBox(line, r, g, b)
		KitBox(("Switch %d/%d  %s"):format(run.at, #MAP_SWITCH, MAP_SWITCH[run.at][1]), line, r, g, b)
	end
	local function SwitchShot(what, line)
		KitBoxHide()
		local ok, err = pcall(function() Screenshot() end)
		Log(ok and ("map: switch %d screenshot %s at %s | target %s | strengths %s/%s"):format(run.at, what,
			date("%m%d%y_%H%M%S"), Text(Plain(UnitName, "target")), Text(GetCVar(E .. "StrengthYaw")),
			Text(GetCVar(E .. "StrengthPitch")))
			or ("map: switch %d screenshot %s failed: %s"):format(run.at, what, tostring(err)))
		local this = run
		C_Timer.After(0.2, function() if run == this and run.at then SwitchBox(line, 1, 0.82, 0) end end)
	end
	local function SwitchBegin(at)
		if not MAP_SWITCH[at] then
			End("done")
			KitBox("Switch run done", "/reload and say check log", 0.3, 1, 0.3)
			C_Timer.After(10, function() if not run then KitBoxHide() end end)
			return
		end
		run.at, run.phase, run.began, run.lastYaw, run.lastPitch = at, "settle", GetTime(), nil, nil
		run.guid, run.shots, run.told = nil, {}, nil
		SoftStrengths(0)
		Log(("map: switch %d (%s) on"):format(at, MAP_SWITCH[at][1]))
		SwitchBox("wait... (no target)", 0.7, 0.7, 0.7)
	end
	local function SwitchTick()
		if not run then return end
		ns.stillSince = GetTime()
		if not run.at then return end
		local into = GetTime() - run.began
		local trial = MAP_SWITCH[run.at]
		if run.phase == "settle" and into >= 2 then
			if UnitExists("target") then
				SwitchBox("CLEAR YOUR TARGET first (Esc)", 1, 0.3, 0.3)
			else
				run.phase = "first"
				SwitchBox("TAB to the FIRST enemy (off to one side), then hands off", 0.3, 1, 0.3)
			end
		elseif run.phase == "on" then
			SoftStrengths(math.min(1, into / SOFT_RAMP))
			if into >= SOFT_HOLD - 0.5 and not run.shots.full then
				run.shots.full = true
				SwitchShot("on the first at full", "hands off...")
			elseif into >= SOFT_HOLD and not run.told then
				run.told = true
				SwitchBox("TAB ONCE to the NEXT enemy (the one beside it), then hands off", 1, 0.82, 0)
			end
		elseif run.phase == "switched" then
			if trial.ease then
				SoftStrengths(trial.from + (1 - trial.from) * math.min(1, into / trial.ease))
			end
			for _, at in ipairs(SWITCH_SHOTS) do
				if into >= at and not run.shots[at] then
					run.shots[at] = true
					SwitchShot(("%.1f s after the switch"):format(at), "hands off...")
					break
				end
			end
			local slot = math.floor(into * 10)
			if slot % 2 == 0 and not run.shots["s" .. slot] then
				run.shots["s" .. slot] = true
				Log(("map: switch %d +%.1f s: strengths %s/%s"):format(run.at, into, Text(GetCVar(E .. "StrengthYaw")),
					Text(GetCVar(E .. "StrengthPitch"))))
			end
			if into >= 3.5 then
				run.phase, run.began = "clear", GetTime()
				SwitchBox(trial.eye and ("Trial %d: snap, dip or smooth? Remember it, then PRESS ESC"):format(run.at)
					or "PRESS ESC to clear it", 1, 0.82, 0)
			end
		elseif run.phase == "clear" and not UnitExists("target") then
			SoftStrengths(0)
			SwitchBegin(run.at + 1)
		end
	end
	local function SwitchStart(from)
		if InCombatLockdown() then return ns.Print("shoulder map: out of a fight, please") end
		ns.shoulderTestHold = true -- (ShoulderCam.lua keeps its hands off the strengths meanwhile)
		Change({ [E .. "Enable"] = "1", [E .. "StrengthYaw"] = GetCVar(E .. "StrengthYaw"),
			[E .. "StrengthPitch"] = GetCVar(E .. "StrengthPitch") })
		local yours = ns.db.shoulderCamYours or {}
		run = { ticker = C_Timer.NewTicker(0.05, SwitchTick), events = CreateFrame("Frame"),
			fullYaw = tonumber(yours[E .. "StrengthYaw"] or GetCVar(E .. "StrengthYaw")) or 0.5,
			fullPitch = tonumber(yours[E .. "StrengthPitch"] or GetCVar(E .. "StrengthPitch")) or 0.4 }
		if run.fullYaw <= 0 then run.fullYaw = 0.5 end
		if run.fullPitch <= 0 then run.fullPitch = 0.4 end
		pcall(run.events.RegisterEvent, run.events, "PLAYER_TARGET_CHANGED")
		local this = run
		run.events:SetScript("OnEvent", function()
			if run ~= this or not run.at then return end
			local has = UnitExists("target") and ns.Flag(UnitCanAttack("player", "target"))
			if not has then return end
			local guid, name = Plain(UnitGUID, "target"), Plain(UnitName, "target")
			if run.phase == "first" then
				run.phase, run.began, run.guid = "on", GetTime(), guid or name
				Log(("map: switch %d first %s, facing %s"):format(run.at, Text(name), Facing()))
				SwitchBox("hands off...", 1, 0.82, 0)
			elseif run.phase == "on" and run.told and (guid or name) ~= run.guid then
				local trial = MAP_SWITCH[run.at]
				-- (At once, in the same frame as the switch.)
				if trial.ease then SoftStrengths(trial.from) end
				Log(("map: switch %d switched to %s, facing %s; strengths now %s/%s"):format(run.at, Text(name), Facing(),
					Text(GetCVar(E .. "StrengthYaw")), Text(GetCVar(E .. "StrengthPitch"))))
				run.phase, run.began = "switched", GetTime()
			end
		end)
		Log(("map: switch run, %d trials | %s | offset %s, zoom %.2f, full strengths %s/%s"):format(#MAP_SWITCH, Who(),
			Text(GetCVar(SHOULDER)), Zoom(), Text(run.fullYaw), Text(run.fullPitch)))
		ns.Print(("shoulder map: switch run, trials %d-%d; do what the box says. Type it again to stop."):format(from,
			#MAP_SWITCH))
		C_Timer.After(1, function() if run == this and not run.at then SwitchBegin(from) end end)
	end
	function ns.ShoulderMap(which)
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder map: stopped")
		end
		local kind, from = (which or ""):match("^(%S+)%s*(%d*)$")
		if kind == "talk" then return TalkStart(MAP_TALK, "talk") end
		if kind == "ramp" then return TalkStart(MAP_RAMP, "ramp") end
		if kind == "back" then return TalkStart(MAP_BACK, "back") end
		if kind == "friend" then
			TalkStart(MAP_FRIEND, "friend")
			if run then run.friend = true end
			return
		end
		if kind == "walk" then return WalkStart() end
		if kind == "enemy" then return EnemyStart() end
		if kind == "soft" then return SoftStart(math.max(1, math.min(3, tonumber(from) or 1))) end
		if kind == "switch" then return SwitchStart(math.max(1, math.min(#MAP_SWITCH, tonumber(from) or 1))) end
		if kind ~= "still" then
			return ns.Print("shoulder map: still [first trial], talk, ramp, back, friend, walk, enemy, soft, switch")
		end
		from = math.max(1, math.min(#MAP_STILL, tonumber(from) or 1))
		ns.shoulderTestHold = true
		Change(PLAIN)
		run = { ticker = C_Timer.NewTicker(0.05, Tick), view = _G.SaveView and pcall(_G.SaveView, VIEW_SLOT) or false }
		Log(("map: still run, trials %d-%d of %.1f s | %s | screen %.0f x %.0f, view saved %s, zoom %.2f"):format(from,
			#MAP_STILL, TRIAL_LENGTH, Who(), WorldFrame:GetWidth(), WorldFrame:GetHeight(), Text(run.view), Zoom()))
		ns.Print(("shoulder map: record your screen; about %d minutes; type it again to stop"):format(
			math.ceil((#MAP_STILL - from + 1) * TRIAL_LENGTH / 60)))
		local this = run
		C_Timer.After(1, function() if run == this and not run.at then Begin(from) end end)
	end
	if ns.RegisterCamera then ns.RegisterCamera("maptest", function() return run ~= nil end) end
	-- (A reload or logout mid-run: what it changed goes back at the next login.)
	local frame = CreateFrame("Frame")
	frame:RegisterEvent("PLAYER_ENTERING_WORLD")
	frame:SetScript("OnEvent", function()
		local count = AllBack()
		if count > 0 then Log(("map: %d settings from a cut-short run put back"):format(count)) end
	end)
end

-- zoomcurve: one run for "zooming feels like a staircase: you slide right
-- fast, then stop" (2026-11-12) and "cat form needs the bear's treatment".
-- GetCameraZoom gives where the zoom is going, not where the camera is (the
-- still map run: the full 4 yards read 0.05 s after the zoom was asked; the
-- recording took ~0.5 s), so the offset for the new distance goes in at once
-- and the game eases over to it (~0.3 s) ahead of the camera. This measures
-- both curves off a recording, with our own writes held: zooms in and out by
-- 2 and 5 yards, and a 1-yard offset step at a still zoom, all on their own;
-- then you shift into cat form and out, twice, when the box says. Every
-- frame's zoom read is logged for 1.5 s after each zoom; each step's moment
-- and every form and model change too. Typed again while running: stops.
do
	local STEPS = {
		{ 2, "zoom in 2", "CameraZoomIn", 2 }, { 4.5, "zoom out 2", "CameraZoomOut", 2 },
		{ 7, "zoom in 5", "CameraZoomIn", 5 }, { 10, "zoom out 5", "CameraZoomOut", 5 },
		{ 13, "offset +1 yard", offset = 1 }, { 15.5, "offset back", offset = 0 },
	}
	local CAT_AT, CAT_FORM, CAT_TIMES = 18, 1, 2
	local run
	Running.zoomcurve = function() return run ~= nil end
	local function Box(line, r, g, b) KitBox("Zoom curve", line, r, g, b) end
	local function End(why)
		if not run then return end
		run.frame:UnregisterAllEvents()
		run.frame:SetScript("OnUpdate", nil)
		pcall(SetCVar, SHOULDER, run.offset)
		run = nil
		ns.shoulderTestHold = nil
		if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
		Log(("zoomcurve: %s"):format(why))
	end
	local function Tick()
		if not run then return end
		ns.stillSince = GetTime()
		local into = GetTime() - run.began
		local step = STEPS[run.step]
		if step and into >= step[1] then
			run.step = run.step + 1
			if step.offset then
				pcall(SetCVar, SHOULDER, ("%.2f"):format(tonumber(run.offset) + step.offset))
			else
				ns.CallCameraFunction(step[3], step[4])
			end
			run.reads, run.readFrom = {}, GetTime()
			Log(("zoomcurve: %s now (zoom %.2f, offset %s)"):format(step[2], Zoom(), Text(GetCVar(SHOULDER))))
		end
		if run.reads then
			local since = GetTime() - run.readFrom
			if since <= 1.5 then
				run.reads[#run.reads + 1] = ("%.3f:%.2f"):format(since, Zoom())
			else
				Log("zoomcurve:   zoom read each frame: " .. table.concat(run.reads, " "))
				run.reads = nil
			end
		end
		if run.phase == "auto" and into >= CAT_AT then
			run.phase, run.shifts = "in", 0
			Box("SHIFT INTO CAT FORM now (stand still, hands off the camera)", 0.3, 1, 0.3)
		end
	end
	function ns.ShoulderZoomCurve()
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder zoomcurve: stopped")
		end
		local offset = tonumber(GetCVar(SHOULDER)) or 0
		if offset == 0 then return ns.Print("shoulder zoomcurve: turn the Shoulder Cam on first, out of your forms") end
		if GetShapeshiftFormID and GetShapeshiftFormID() then
			return ns.Print("shoulder zoomcurve: start out of your forms")
		end
		ns.shoulderTestHold = true
		run = { frame = CreateFrame("Frame"), began = GetTime(), step = 1, phase = "auto", offset = GetCVar(SHOULDER) }
		run.frame:SetScript("OnUpdate", Tick)
		run.frame:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
		run.frame:RegisterUnitEvent("UNIT_MODEL_CHANGED", "player")
		run.frame:SetScript("OnEvent", function(_, event)
			if not run then return end
			local form = GetShapeshiftFormID and GetShapeshiftFormID()
			Log(("zoomcurve: %s, form %s, offset %s, zoom %.2f"):format(event, Text(form), Text(GetCVar(SHOULDER)), Zoom()))
			if event ~= "UPDATE_SHAPESHIFT_FORM" then return end
			if form == CAT_FORM and run.phase == "in" then
				run.phase = "out"
				Box("count to 2, then SHIFT BACK OUT", 1, 0.82, 0)
			elseif not form and run.phase == "out" then
				run.shifts = run.shifts + 1
				if run.shifts >= CAT_TIMES then
					End("done")
					Box("done: stop the recording, then /reload", 0.3, 1, 0.3)
					C_Timer.After(8, function() if not run then KitBoxHide() end end)
				else
					run.phase = "wait"
					Box("wait...", 0.7, 0.7, 0.7)
					C_Timer.After(2.5, function()
						if run and run.phase == "wait" then
							run.phase = "in"
							Box("SHIFT INTO CAT FORM now (stand still, hands off the camera)", 0.3, 1, 0.3)
						end
					end)
				end
			end
		end)
		Log(("zoomcurve: starts | %s | offset %s, zoom %.2f, cameraZoomSpeed %s, screen %.0f x %.0f"):format(Who(),
			Text(run.offset), Zoom(), Text(GetCVar("cameraZoomSpeed")), WorldFrame:GetWidth(), WorldFrame:GetHeight()))
		Box("hands off: zooms and a sideways step on their own...", 0.7, 0.7, 0.7)
		ns.Print("shoulder zoomcurve: record your screen; about 30 s; type it again to stop")
	end
	if ns.RegisterCamera then ns.RegisterCamera("zoomcurve", function() return run ~= nil end) end
end

-- A ruler over the screen while a run that's read off the recording goes:
-- a line every tenth of the width (brighter at the middle and the quarters),
-- labeled in shares of the half-width (-1 to 1, as the logs give x), so a
-- spot can be read off any frame, however busy. Not under UIParent: CineMode
-- hiding the interface can't take it.
function ns.ShoulderTestGrid(on)
	local grid = ns.shoulderTestGrid
	if not on then
		if grid then grid:Hide() end
		return
	end
	if not grid then
		grid = CreateFrame("Frame")
		grid:SetFrameStrata("FULLSCREEN_DIALOG")
		grid:SetAllPoints(WorldFrame)
		for i = 0, 10 do
			local line = grid:CreateTexture(nil, "OVERLAY")
			local strong = i == 5 and 0.7 or (i == 0 or i == 10) and 0 or (i % 5 == 0 and 0.5) or 0.3
			line:SetColorTexture(1, 1, 1, strong)
			line:SetWidth(i == 5 and 2 or 1)
			line:SetPoint("TOP", grid, "TOPLEFT", grid:GetWidth() * i / 10, 0)
			line:SetPoint("BOTTOM", grid, "BOTTOMLEFT", grid:GetWidth() * i / 10, 0)
			local label = grid:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
			label:SetPoint("BOTTOM", line, "BOTTOM", 0, 6)
			label:SetText(("%+.1f"):format((i - 5) / 5))
			label:SetTextColor(1, 1, 1, 0.8)
		end
		ns.shoulderTestGrid = grid
	end
	grid:Show()
end

-- mounts: one run for "how much does a mount scale the offset". Recording the
-- screen, you stand still; the offset steps 0, +1, 0, -1, 0 on its own on
-- foot, then the box says mount up and the same steps run on the mount, then
-- dismount (and again on another mount, if you like). Every step, mount and
-- model change is logged; the shift's read off the recording after (the same
-- view, so mounted against on foot is the mount's scale). Typed again: stops.
do
	local STEPS = { 0, 1, 0, -1, 0 } -- (small: 2 yards on a big mount hit the hillside, first run)
	local STEP_TIME = 2      -- seconds each offset's held (it eases over in about 0.3)
	local MOUNT_SETTLE = 3   -- seconds after mounting before the steps (the mount-up animation)
	local WAIT_MOST = 40     -- seconds the box waits for a mount before ending the run
	local run
	Running.mounts = function() return run ~= nil end
	local function MountNow()
		if not (C_MountJournal and C_MountJournal.GetMountIDs) then return "?" end
		for _, id in ipairs(C_MountJournal.GetMountIDs()) do
			local name, spell, _, active = C_MountJournal.GetMountInfoByID(id)
			if ns.Flag(active) then
				local display = C_MountJournal.GetMountInfoExtraByID and C_MountJournal.GetMountInfoExtraByID(id)
				return ("%s (mount %s, spell %s, display %s)"):format(Text(name), Text(id), Text(spell), Text(display))
			end
		end
		return "none found"
	end
	local function Mounted() return IsMounted and ns.Flag(IsMounted()) or false end
	local function Box(line, r, g, b)
		KitBox(("Mounts  %s"):format(run.label), line, r, g, b)
	end
	local function End(why)
		if not run then return end
		run.frame:SetScript("OnUpdate", nil)
		run.frame:UnregisterAllEvents()
		SetCVar(SHOULDER, run.held.offset)
		SetCVar(CENTERED, run.held.centered)
		run = nil
		ns.ShoulderTestGrid(false)
		ns.shoulderTestHold = nil
		if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
		Log(("mounts: %s"):format(why))
	end
	local function Finish()
		End("done")
		KitBox("Mounts run done", "stop the recording, then /reload", 0.3, 1, 0.3)
		C_Timer.After(8, function() if not run then KitBoxHide() end end)
	end
	local function Steps(label)
		run.phase, run.step, run.clock, run.label = "steps", 1, 0, label
		SetCVar(SHOULDER, tostring(STEPS[1]))
		Log(("mounts: %s steps start | %s | %s | offset %s, zoom %.2f"):format(label, Who(),
			Mounted() and MountNow() or "on foot", Text(GetCVar(SHOULDER)), Zoom()))
		Box(("hands off: the camera steps sideways on its own (1/%d)"):format(#STEPS), 0.7, 0.7, 0.7)
	end
	local function Tick(_, elapsed)
		run.clock = run.clock + elapsed
		local mounted = Mounted()
		if mounted ~= run.mounted then
			run.mounted = mounted
			Log(("mounts: %s | %s | offset %s, zoom %.2f"):format(mounted and "mounted" or "dismounted",
				mounted and MountNow() or "on foot", Text(GetCVar(SHOULDER)), Zoom()))
			if mounted and (run.phase == "mount" or run.phase == "again") then
				run.rides = run.rides + 1
				run.phase, run.clock = "settle", 0
				Box("stay still, hands off...", 1, 0.82, 0)
			elseif not mounted and run.phase == "dismount" then
				run.phase, run.clock = "again", 0
				Box("MOUNT UP on a DIFFERENT-SIZE mount now, or wait to finish", 0.3, 1, 0.3)
			end
		end
		if run.phase == "steps" and run.clock >= STEP_TIME then
			Log(("mounts: %s step %d held: offset %s, zoom %.2f"):format(run.label, run.step, Text(GetCVar(SHOULDER)), Zoom()))
			run.step, run.clock = run.step + 1, 0
			if STEPS[run.step] then
				SetCVar(SHOULDER, tostring(STEPS[run.step]))
				Box(("hands off: the camera steps sideways on its own (%d/%d)"):format(run.step, #STEPS), 0.7, 0.7, 0.7)
			elseif run.mounted then
				run.phase = "dismount"
				Box("DISMOUNT now", 0.3, 1, 0.3)
			else
				run.phase, run.clock = "mount", 0
				Box("MOUNT UP now (stay on the ground, don't turn)", 0.3, 1, 0.3)
			end
		elseif run.phase == "settle" and run.clock >= MOUNT_SETTLE then
			Steps(("mount %d"):format(run.rides))
		elseif (run.phase == "mount" or run.phase == "again") and run.clock >= WAIT_MOST then
			Finish()
		end
	end
	function ns.ShoulderMounts()
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder mounts: stopped")
		end
		if InCombatLockdown() then return ns.Print("shoulder mounts: not in a fight") end
		if Mounted() then return ns.Print("shoulder mounts: start on foot") end
		run = { frame = CreateFrame("Frame"), rides = 0, mounted = false,
			held = { offset = GetCVar(SHOULDER), centered = GetCVar(CENTERED) } }
		ns.shoulderTestHold = true -- (ShoulderCam.lua keeps its hands off meanwhile)
		SetCVar(CENTERED, "0")
		run.frame:RegisterUnitEvent("UNIT_MODEL_CHANGED", "player")
		run.frame:SetScript("OnEvent", function(_, event)
			if run then Log(("mounts: %s, mounted %s, offset %s"):format(event, Text(Mounted()), Text(GetCVar(SHOULDER)))) end
		end)
		run.frame:SetScript("OnUpdate", Tick)
		Log(("mounts: starts | screen %.0f x %.0f, cameraFov %s, %s %s"):format(WorldFrame:GetWidth(), WorldFrame:GetHeight(),
			Text(GetCVar("cameraFov")), REDUCE, Text(GetCVar(REDUCE))))
		Steps("on foot")
		ns.ShoulderTestGrid(true)
		ns.Print("shoulder mounts: record your screen; type it again to stop")
	end
end

-- aimclick: one run for "how far does Turn to your target turn the camera,
-- by where the target was when you clicked it" (so the frames that follow
-- you can guess the turn from the click). For each spot (AIM_SPOTS) you turn
-- till the dummy sits there, click it, keep hands off while the camera
-- turns, then clear it and keep hands off while it glides back; the cursor
-- at the click, your facing (if the game gives it here) and the turn's share
-- are logged, and the turn's read off the recording after. Typed again: stops.
do
	local AIM_SPOTS = { "FAR LEFT", "LEFT", "MIDDLE", "RIGHT", "FAR RIGHT" }
	local AIM_TURNED = 1   -- seconds after the turn's full before "clear it"
	local AIM_BACK = 1     -- ...and after the glide back's done before the next spot
	local AIM_LOG = 0.1    -- seconds between log lines while it turns
	local run
	Running.aimclick = function() return run ~= nil end
	local function Box(line, r, g, b)
		KitBox(("Aim %d/%d  dummy at the %s"):format(run.at, #AIM_SPOTS, AIM_SPOTS[run.at]), line, r, g, b)
	end
	local function Facing()
		local ok, facing = pcall(GetPlayerFacing)
		if not ok then return "error" end
		local okText, text = pcall(function() return ("%.3f"):format(facing) end)
		return okText and text or Text(facing)
	end
	local function Enemy() return UnitExists("target") and ns.Flag(UnitCanAttack("player", "target")) or false end
	local function Share()
		local debug = ns.GetShoulderCamDebug and ns.GetShoulderCamDebug()
		return debug and debug.aimShare or -1
	end
	local function End(why)
		if not run then return end
		run.frame:SetScript("OnUpdate", nil)
		run.frame:UnregisterAllEvents()
		run = nil
		ns.ShoulderTestGrid(false)
		Log(("aimclick: %s"):format(why))
	end
	local function Place()
		run.phase = "place"
		if Enemy() then
			Box("CLEAR YOUR TARGET first (Esc)", 1, 0.82, 0)
		else
			Box(("TURN till the dummy is at the %s of the screen, then CLICK IT"):format(AIM_SPOTS[run.at]), 0.3, 1, 0.3)
		end
	end
	local function Tick(_, elapsed)
		run.clock, run.logClock = run.clock + elapsed, run.logClock + elapsed
		local share = Share()
		if (run.phase == "turning" or run.phase == "back") and run.logClock >= AIM_LOG then
			run.logClock = 0
			Log(("aimclick: %d %s %.2f s: share %.2f, facing %s, turn %s"):format(run.at, run.phase, run.clock, share,
				Facing(), Text(GetCVar("test_cameraTargetFocusEnemyStrengthYaw"))))
		end
		if run.phase == "turning" then
			if share >= 1 then run.fullFor = run.fullFor + elapsed end
			if run.fullFor >= AIM_TURNED then
				run.phase = "clear"
				Box("CLEAR THE TARGET now (Esc), then hands off", 1, 0.82, 0)
			end
		elseif run.phase == "back" then
			if share <= 0 then run.backFor = run.backFor + elapsed end
			if run.backFor >= AIM_BACK then
				Log(("aimclick: %d back | facing %s"):format(run.at, Facing()))
				run.at = run.at + 1
				if not AIM_SPOTS[run.at] then
					End("done")
					KitBox("Aim run done", "stop the recording, then /reload", 0.3, 1, 0.3)
					C_Timer.After(8, function() if not run then KitBoxHide() end end)
					return
				end
				Place()
			end
		end
	end
	local function OnTarget()
		local enemy = Enemy()
		if run.phase == "place" and enemy then
			local x, y = GetCursorPosition()
			local w, h = UIParent:GetWidth() * UIParent:GetEffectiveScale(), UIParent:GetHeight() * UIParent:GetEffectiveScale()
			local _, instance = IsInInstance()
			Log(("aimclick: %d targeted at the %s | cursor x %.4f, y %.4f (-1 to 1 from the middle), mouse over it %s | " ..
				"facing %s, instance %s, in combat %s | offset %s, zoom %.2f, share %.2f"):format(run.at, AIM_SPOTS[run.at],
				(x / w - 0.5) * 2, (y / h - 0.5) * 2, Text(UnitExists("mouseover") and ns.Flag(UnitIsUnit("mouseover", "target"))),
				Facing(), Text(instance), Text(InCombatLockdown()), Text(GetCVar(SHOULDER)), Zoom(), Share()))
			run.phase, run.clock, run.logClock, run.fullFor = "turning", 0, 0, 0
			Box("hands off (the camera turns)...", 0.7, 0.7, 0.7)
		elseif run.phase == "clear" and not enemy then
			Log(("aimclick: %d cleared | facing %s, share %.2f"):format(run.at, Facing(), Share()))
			run.phase, run.clock, run.logClock, run.backFor = "back", 0, 0, 0
			Box("hands off (the camera glides back)...", 0.7, 0.7, 0.7)
		elseif run.phase == "place" then
			Place()
		end
	end
	function ns.ShoulderAimClick()
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder aimclick: stopped")
		end
		if not (ns.Setting("shoulderCam") and ns.db.shoulderCamTargetTurn) then
			return ns.Print("shoulder aimclick: turn on the Shoulder Cam and Turn to your target first")
		end
		run = { frame = CreateFrame("Frame"), at = 1, clock = 0, logClock = 0 }
		run.frame:RegisterEvent("PLAYER_TARGET_CHANGED")
		run.frame:SetScript("OnEvent", function() if run then OnTarget() end end)
		run.frame:SetScript("OnUpdate", Tick)
		Log(("aimclick: starts | %s | screen %.0f x %.0f, cameraFov %s, turn takes %s s, offset %s, zoom %.2f, facing %s"):format(
			Who(), WorldFrame:GetWidth(), WorldFrame:GetHeight(), Text(GetCVar("cameraFov")), Text(ns.db.shoulderCamTalkTime),
			Text(GetCVar(SHOULDER)), Zoom(), Facing()))
		Place()
		ns.ShoulderTestGrid(true)
		ns.Print("shoulder aimclick: record your screen; type it again to stop")
	end
end

-- drag: one run for "can an addon see how far you turn the camera with the
-- mouse?". You drag the camera (DRAG_STEPS), told which button and how far by
-- the box; every frame a button's down, what the game reports of the mouse
-- (GetCursorDelta, if it's there; the cursor's place) and your facing are
-- added up, and each drag's totals logged as it ends. The right button turns
-- you too, so its facing change says how far a mouse unit turns; the left
-- button's turn is read off the recording. Typed again: stops.
do
	local DRAG_STEPS = {
		{ "RightButton", "a little (about a quarter of the screen)" },
		{ "RightButton", "more (about half the screen)" },
		{ "LeftButton", "a little (about a quarter of the screen)" },
		{ "LeftButton", "more (about half the screen)" },
		{ "LeftButton", "a little the OTHER way" },
	}
	local BUTTON = { RightButton = "RIGHT", LeftButton = "LEFT" }
	local MOUSE_CVARS = { "cameraYawMoveSpeed", "cameraPitchMoveSpeed", "cameraYawSmoothSpeed", "mouseSpeed",
		"cameraSmoothStyle", "mouseInvertYaw", "rawMouseEnable", "enableMouseSpeed" }
	local CursorDelta = _G["GetCursorDelta"] -- (retail; may not be there)
	local run
	Running.drag = function() return run ~= nil end
	local function Box(line, r, g, b)
		KitBox(("Drag %d/%d"):format(run.at, #DRAG_STEPS), line, r, g, b)
	end
	local function Facing()
		local ok, facing = pcall(GetPlayerFacing)
		local okNumber, number = pcall(function() return facing + 0 end)
		return ok and okNumber and number or nil
	end
	local function Delta()
		if not CursorDelta then return nil end
		local ok, x, y = pcall(CursorDelta)
		local okNumber, both = pcall(function() return { x + 0, y + 0 } end)
		return ok and okNumber and both or nil
	end
	local function End(why)
		if not run then return end
		run.frame:SetScript("OnUpdate", nil)
		run = nil
		ns.ShoulderTestGrid(false)
		Log(("drag: %s"):format(why))
	end
	local function Ask()
		local step = DRAG_STEPS[run.at]
		run.drag = nil
		Box(("hold the %s mouse button on the world and DRAG %s to the right, then let go"):format(BUTTON[step[1]],
			step[2]), 0.3, 1, 0.3)
	end
	local function Tick()
		local step = DRAG_STEPS[run.at]
		local down = IsMouseButtonDown(step[1])
		local drag = run.drag
		if down and not drag then
			local x, y = GetCursorPosition()
			drag = { began = GetTime(), facing = Facing(), x = x, y = y, dx = 0, dy = 0, frames = 0, moved = 0,
				mouselook = IsMouselooking and IsMouselooking() and true or false }
			run.drag = drag
			Box("dragging...", 0.7, 0.7, 0.7)
		end
		if drag and down then
			drag.frames = drag.frames + 1
			local delta = Delta()
			if delta then
				drag.dx, drag.dy = drag.dx + delta[1], drag.dy + delta[2]
				if delta[1] ~= 0 or delta[2] ~= 0 then drag.moved = drag.moved + 1 end
			else
				drag.noDelta = true
			end
			if IsMouselooking and IsMouselooking() then drag.mouselook = true end
		elseif drag and not down then
			local x, y = GetCursorPosition()
			local facing = Facing()
			local turned = facing and drag.facing and ((facing - drag.facing + math.pi) % (2 * math.pi) - math.pi)
			Log(("drag: %d %s %s: %.2f s, %d frames | GetCursorDelta %s: x %.2f, y %.2f, moving on %d frames | " ..
				"cursor moved x %.1f, y %.1f | mouselook %s | facing %s -> %s (turned %s rad)"):format(run.at,
				step[1], step[2], GetTime() - drag.began, drag.frames, CursorDelta and (drag.noDelta and "unreadable" or "read") or "missing",
				drag.dx, drag.dy, drag.moved, x - drag.x, y - drag.y, Text(drag.mouselook),
				drag.facing and ("%.3f"):format(drag.facing) or "-", facing and ("%.3f"):format(facing) or "-",
				turned and ("%.3f"):format(turned) or "-"))
			if GetTime() - drag.began < 0.2 then
				Ask() -- (a click, not a drag: again)
				return
			end
			run.at = run.at + 1
			if not DRAG_STEPS[run.at] then
				End("done")
				KitBox("Drag run done", "stop the recording, then /reload", 0.3, 1, 0.3)
				C_Timer.After(8, function() if not run then KitBoxHide() end end)
				return
			end
			Ask()
		end
	end
	function ns.ShoulderDrag()
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder drag: stopped")
		end
		run = { frame = CreateFrame("Frame"), at = 1 }
		local cvars = {}
		for _, name in ipairs(MOUSE_CVARS) do cvars[#cvars + 1] = name .. " " .. Text(GetCVar(name)) end
		Log(("drag: starts | GetCursorDelta %s, IsMouselooking %s | %s | facing %s"):format(
			CursorDelta and "there" or "missing", IsMouselooking and "there" or "missing", table.concat(cvars, ", "),
			Facing() and ("%.3f"):format(Facing()) or "-"))
		run.frame:SetScript("OnUpdate", Tick)
		Ask()
		ns.ShoulderTestGrid(true)
		ns.Print("shoulder drag: record your screen; type it again to stop")
	end
end

-- follow: the one run for Frames follow the turn (ShoulderCam.lua, aim):
-- everything it guesses from and everything that throws it, in one go. Clicks
-- at the edges, then from the middle: turning with keys, strafing, walking,
-- dragging with each mouse button, Tab, the mouse over it after Tab or a
-- drag, a target behind you, and a fight. The box says what to do
-- (FOLLOW_TRIALS); every 0.1 s your facing, where you are, the mouse (buttons,
-- GetCursorDelta, mouselook), the turn, the guess and where the PRD and cast
-- bar really are go into their own saved list (db.shoulderFollowRun, so the
-- log's limit can't cut it), read after a /reload with the recording and its
-- ruler. Turn to your target and Frames follow the turn are on for the run,
-- yours back after. Typed again: stops.
do
	local MIDDLE = "TURN till a dummy is near the MIDDLE of the screen, then CLICK it"
	local HANDS_OFF, BACK = { "wait", 3, "hands off (the camera turns)" }, { "wait", 2.5, "hands off (it glides back)" }
	local CLEAR = { "clear", "CLEAR THE TARGET (Esc)" }
	local FOLLOW_TRIALS = {
		{ "click far left", { { "target", "TURN till a dummy is at the FAR LEFT of the screen, then CLICK it" },
			HANDS_OFF, CLEAR, BACK } },
		{ "click far right", { { "target", "TURN till a dummy is at the FAR RIGHT of the screen, then CLICK it" },
			HANDS_OFF, CLEAR, BACK } },
		{ "turning", { { "target", MIDDLE }, HANDS_OFF, { "do", 2, "TURN LEFT a little: TAP your turn key (an eighth of a turn)" },
			{ "wait", 2.5, "hands off" }, { "do", 2, "TURN RIGHT back: TAP the other turn key" }, { "wait", 2.5, "hands off" },
			CLEAR, BACK } },
		{ "strafing", { { "target", MIDDLE }, HANDS_OFF, { "do", 1.5, "STRAFE LEFT" }, { "wait", 2.5, "hands off" },
			{ "do", 1.5, "STRAFE RIGHT" }, { "wait", 2.5, "hands off" }, CLEAR, BACK } },
		{ "walking", { { "target", MIDDLE }, HANDS_OFF, { "do", 1.5, "WALK FORWARD" }, { "wait", 2.5, "hands off" },
			{ "do", 1.5, "WALK BACKWARD" }, { "wait", 2.5, "hands off" }, CLEAR, BACK } },
		{ "right button", { { "target", MIDDLE }, HANDS_OFF,
			{ "do", 2, "HOLD the RIGHT mouse button and drag a little to the RIGHT, then let go" },
			{ "wait", 2.5, "hands off" }, CLEAR, BACK } },
		{ "left button", { { "target", MIDDLE }, HANDS_OFF,
			{ "do", 2, "HOLD the LEFT mouse button and drag a little to the RIGHT, then let go" },
			{ "wait", 3, "hands off" }, CLEAR, BACK } },
		{ "tab", { { "target", "press TAB to target a dummy (no clicking)" }, HANDS_OFF, CLEAR, BACK } },
		{ "tab hover", { { "target", "press TAB to target a dummy (no clicking)" }, HANDS_OFF,
			{ "do", 2.5, "MOVE your mouse onto the dummy (no clicking) and leave it there" }, { "wait", 2.5, "hands off" },
			CLEAR, BACK } },
		{ "drag hover", { { "target", MIDDLE }, HANDS_OFF,
			{ "do", 2, "HOLD the LEFT mouse button and drag a little to the RIGHT, then let go" },
			{ "wait", 2.5, "hands off" }, { "do", 2.5, "MOVE your mouse onto the dummy (no clicking)" },
			{ "wait", 2.5, "hands off" }, CLEAR, BACK } },
		{ "behind", { { "target", MIDDLE }, HANDS_OFF,
			{ "do", 3, "TURN with your turn key till the dummy is BEHIND you" }, { "wait", 3, "hands off" },
			{ "do", 3, "TURN back till you face it" }, { "wait", 2.5, "hands off" }, CLEAR, BACK } },
		-- (After a right-button turn: does the game's turn toward the target
		-- come back by itself, standing, strafing or turning with the keys?
		-- The follow's let go by then, so the PRD marks your no-turn spot.)
		{ "right after", { { "target", MIDDLE }, HANDS_OFF,
			{ "do", 2, "HOLD the RIGHT mouse button and turn a little to the LEFT, then let go" },
			{ "wait", 4, "hands off" }, { "do", 1.5, "STRAFE LEFT" }, { "wait", 3, "hands off" },
			{ "do", 1.5, "TURN LEFT a little: TAP your turn key" }, { "wait", 3, "hands off" }, CLEAR, BACK } },
		-- (On a gamepad: targeted with its buttons (no click to go by), the
		-- camera stick, then the move stick. Does the game's turn survive the
		-- camera stick, and does walking with the stick turn you?)
		{ "gamepad", { { "target", "TARGET a dummy near the MIDDLE with your GAMEPAD (no mouse)" }, HANDS_OFF,
			{ "do", 2, "TURN THE CAMERA a little LEFT with the RIGHT STICK, then let go" }, { "wait", 4, "hands off" },
			{ "do", 1.5, "WALK FORWARD a little with the LEFT STICK" }, { "wait", 3, "hands off" },
			{ "do", 2, "WALK in a small curve to the LEFT with the LEFT STICK" }, { "wait", 3, "hands off" },
			{ "clear", "CLEAR THE TARGET (Esc, or your gamepad's)" }, BACK } },
		-- (In a fight: the game's enemy focus may act otherwise than out of one,
		-- where every other trial ran. Casting keeps you in it throughout.)
		{ "fight", { { "target", "TURN till a dummy is a little to the RIGHT of the middle, then CLICK it" },
			HANDS_OFF, { "do", 6, "ATTACK IT: cast at it a few times (stand still)" }, { "wait", 3, "hands off" },
			{ "do", 1.5, "STRAFE LEFT (keep casting if you can)" }, { "wait", 3, "hands off" },
			{ "do", 1.5, "STRAFE RIGHT, back" }, { "wait", 3, "hands off" },
			{ "do", 2, "TURN LEFT a little: TAP your turn key" }, { "wait", 3, "hands off" },
			{ "do", 2, "TURN RIGHT back: TAP the other turn key" }, { "wait", 3, "hands off" },
			CLEAR, BACK } },
	}
	-- (Each thing to do is read out first, then done: a "do" step on its own
	-- went by before it could be read, 2026-11-13.)
	for _, trial in ipairs(FOLLOW_TRIALS) do
		local steps = {}
		for _, step in ipairs(trial[2]) do
			if step[1] == "do" then steps[#steps + 1] = { "ready", 3, "NEXT: " .. step[3] } end
			steps[#steps + 1] = step
		end
		trial[2] = steps
	end
	local ALL_TRIALS = FOLLOW_TRIALS
	local SAMPLE_EVERY = 0.1
	local MOST_LINES = 6000
	-- (The gamepad's sticks, by their names (ns.PadStickName, Frames.lua):
	-- "Left 0.00,0.00 Right 0.50,0.00"; "-" with no pad on.)
	local function Pad()
		if not (C_GamePad and C_GamePad.GetDeviceMappedState and GetCVarBool("GamePadEnable")) then return "-" end
		local ok, state = pcall(C_GamePad.GetDeviceMappedState, C_GamePad.GetActiveDeviceID
			and C_GamePad.GetActiveDeviceID() or nil)
		if not ok or type(state) ~= "table" or type(state.sticks) ~= "table" then return "?" end
		local parts = {}
		for index, stick in ipairs(state.sticks) do
			if type(stick) == "table" and type(stick.x) == "number" and type(stick.y) == "number" then
				parts[#parts + 1] = ("%s %.2f,%.2f"):format(ns.PadStickName and ns.PadStickName(index) or index,
					stick.x, stick.y)
			end
		end
		return table.concat(parts, " ")
	end
	local CursorDelta = _G["GetCursorDelta"] -- (retail; may not be there)
	local run
	Running.follow = function() return run ~= nil end
	local function Number(fn, ...)
		local ok, a, b = pcall(fn, ...)
		local okNumber, both = pcall(function() return { a + 0, b ~= nil and b + 0 or nil } end)
		return ok and okNumber and both or nil
	end
	-- (A frame's middle as a share of the half-width, -1 to 1; "-" not shown, "?" unreadable.)
	local function Across(name)
		local frame = _G[name]
		if not (frame and frame.GetCenter and frame:IsShown()) then return "-" end
		local center = Number(frame.GetCenter, frame)
		if not center then return "?" end
		local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
		return ("%.3f"):format((center[1] * scale / UIParent:GetWidth() - 0.5) * 2)
	end
	local function Write(text)
		ToKit(text)
		local lines = ns.db.shoulderFollowRun
		if #lines < MOST_LINES then lines[#lines + 1] = ("%.2f %s"):format(GetTime() - run.began, text) end
	end
	local function Box(line, r, g, b, left)
		KitBox(("Follow %d/%d  %s"):format(run.at, #FOLLOW_TRIALS, FOLLOW_TRIALS[run.at][1]),
			left and ("%s  (%.0f)"):format(line, math.max(0, math.ceil(left))) or line, r, g, b)
	end
	local function Enemy() return UnitExists("target") and ns.Flag(UnitCanAttack("player", "target")) or false end
	local function End(why)
		if not run then return end
		run.frame:SetScript("OnUpdate", nil)
		run.frame:UnregisterAllEvents()
		ns.db.shoulderCamTargetTurn, ns.db.shoulderCamTargetFollow = run.kept[1], run.kept[2]
		Write("end: " .. why)
		Log(("follow: %s, %d lines in db.shoulderFollowRun"):format(why, #ns.db.shoulderFollowRun))
		run = nil
		ns.ShoulderTestGrid(false)
		if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	end
	local function Step()
		local trial = FOLLOW_TRIALS[run.at]
		if not trial then
			End("done")
			KitBox("Follow run done", "stop the recording, then /reload", 0.3, 1, 0.3)
			C_Timer.After(8, function() if not run then KitBoxHide() end end)
			return
		end
		local step = trial[2][run.step]
		if not step then
			run.at, run.step = run.at + 1, 1
			return Step()
		end
		run.clock = 0
		Write(("step: %s %d: %s %s"):format(trial[1], run.step, step[1], step[3] or step[2]))
		if step[1] == "target" then
			if Enemy() then return Box("CLEAR YOUR TARGET first (Esc)", 1, 0.82, 0) end
			Box(step[2], 0.3, 1, 0.3)
		elseif step[1] == "clear" then
			Box(step[2], 1, 0.82, 0)
		elseif step[1] == "do" then
			Box("NOW: " .. step[3], 0.3, 1, 0.3, step[2])
		elseif step[1] == "ready" then
			Box(step[3], 1, 0.82, 0, step[2])
		else
			Box(step[3], 0.7, 0.7, 0.7, step[2])
		end
	end
	local function Next()
		run.step = run.step + 1
		Step()
	end
	local function Tick(_, elapsed)
		run.clock, run.sampleClock = run.clock + elapsed, run.sampleClock + elapsed
		local delta = CursorDelta and Number(CursorDelta)
		if delta then run.dx, run.dy = run.dx + delta[1], run.dy + (delta[2] or 0) end
		local trial = FOLLOW_TRIALS[run.at]
		local step = trial and trial[2][run.step]
		if step and (step[1] == "wait" or step[1] == "do" or step[1] == "ready") then
			if run.clock >= step[2] then return Next() end
			if math.floor(run.clock) ~= math.floor(run.clock - elapsed) then
				local doing, ready = step[1] == "do", step[1] == "ready"
				Box(doing and "NOW: " .. step[3] or step[3], (doing or ready) and (ready and 1 or 0.3) or 0.7, doing and 1 or (ready and 0.82 or 0.7),
					doing and 0.3 or (ready and 0 or 0.7), step[2] - run.clock)
			end
		end
		if run.sampleClock < SAMPLE_EVERY then return end
		run.sampleClock = 0
		local facing = Number(GetPlayerFacing)
		local spot = Number(UnitPosition, "player")
		local cursor = Number(GetCursorPosition)
		local d = ns.GetShoulderCamDebug and ns.GetShoulderCamDebug() or {}
		Write(("s %s | facing %s at %s | L %d R %d look %d delta %s cursor %s | share %.2f click %s now %s slide %.1f | " ..
			"PRD %s cast %s | target %s combat %s | pad %s"):format(trial and trial[1] or "-",
			facing and ("%.3f"):format(facing[1]) or "-", spot and ("%.1f,%.1f"):format(spot[1], spot[2]) or "-",
			IsMouseButtonDown("LeftButton") and 1 or 0, IsMouseButtonDown("RightButton") and 1 or 0,
			IsMouselooking and IsMouselooking() and 1 or 0,
			CursorDelta and (delta and ("%.1f,%.1f"):format(run.dx, run.dy) or "unreadable") or "missing",
			cursor and ("%.0f,%.0f"):format(cursor[1], cursor[2] or 0) or "-", d.aimShare or 0,
			d.aimClickX and ("%.3f"):format(d.aimClickX) or "-", d.aimNowX and ("%.3f"):format(d.aimNowX) or "-",
			d.followShift or 0, Across("PersonalResourceDisplayFrame"), Across("PlayerCastingBarFrame"),
			Enemy() and "enemy" or (UnitExists("target") and "other" or "none"), Text(InCombatLockdown()), Pad()))
	end
	local function OnTarget()
		local trial = FOLLOW_TRIALS[run.at]
		local step = trial and trial[2][run.step]
		local enemy = Enemy()
		Write(("target changed: %s"):format(enemy and "an enemy" or (UnitExists("target") and "not an enemy" or "none")))
		if not step then return end
		if step[1] == "target" and enemy then
			Next()
		elseif step[1] == "target" then
			Step()
		elseif step[1] == "clear" and not enemy then
			Next()
		end
	end
	-- (With a trial's name, or the start of it, only that one: "follow turning".)
	function ns.ShoulderFollow(only)
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder follow: stopped")
		end
		if not (ns.Setting("shoulderCam") and ns.db.shoulderCamFrames) then
			return ns.Print("shoulder follow: turn on the Shoulder Cam and Frames follow you first")
		end
		FOLLOW_TRIALS = ALL_TRIALS
		if only then
			local kept = {}
			for _, trial in ipairs(ALL_TRIALS) do
				if trial[1]:find(only, 1, true) == 1 then kept[#kept + 1] = trial end
			end
			if #kept == 0 then return ns.Print("shoulder follow: no trial called " .. only) end
			FOLLOW_TRIALS = kept
		end
		run = { frame = CreateFrame("Frame"), at = 1, step = 1, clock = 0, sampleClock = 0, began = GetTime(),
			dx = 0, dy = 0, kept = { ns.db.shoulderCamTargetTurn, ns.db.shoulderCamTargetFollow } }
		ns.db.shoulderCamTargetTurn, ns.db.shoulderCamTargetFollow = true, true
		if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
		ns.db.shoulderFollowRun = {}
		local cvars = {}
		for _, name in ipairs({ "cameraYawMoveSpeed", "cameraSmoothStyle", "mouseSpeed", "cameraFov",
			"test_cameraOverShoulder", "test_cameraTargetFocusEnemyStrengthYaw" }) do
			cvars[#cvars + 1] = name .. " " .. Text(GetCVar(name))
		end
		Write(("start | %s | screen %.0f x %.0f, UI %.0f wide | zoom %.2f | GetCursorDelta %s | %s"):format(Who(),
			WorldFrame:GetWidth(), WorldFrame:GetHeight(), UIParent:GetWidth(), Zoom(), CursorDelta and "there" or "missing",
			table.concat(cvars, ", ")))
		Log("follow: starts (lines go into db.shoulderFollowRun)")
		run.frame:RegisterEvent("PLAYER_TARGET_CHANGED")
		run.frame:SetScript("OnEvent", function() if run then OnTarget() end end)
		run.frame:SetScript("OnUpdate", Tick)
		Step()
		ns.ShoulderTestGrid(true)
		ns.Print("shoulder follow: record your screen; about 3 minutes; type it again to stop")
	end
end

-- Lock run (/cine debug shoulder lock): whether the game lets an addon move
-- the player, target and focus frames in a fight (for Frames follow you's
-- ticks). Out of a fight, in one, and after: each frame's first point nudged
-- 20 units right and put back, read back to see if it went, with any
-- ADDON_ACTION_BLOCKED/FORBIDDEN the game sends for it. Lines in
-- db.shoulderLockRun; the verdict in the box.
do
	local LOCK_FRAMES = { "PlayerFrame", "TargetFrame", "FocusFrame" }
	local ALSO = { "PersonalResourceDisplayFrame", "PlayerCastingBarFrame" } -- (read only: protected by a portrait on them?)
	local run
	Running.lock = function() return run ~= nil end
	local function Write(text)
		ToKit(text)
		local lines = ns.db.shoulderLockRun
		if #lines < 400 then lines[#lines + 1] = ("%.2f %s"):format(GetTime() - run.began, text) end
	end
	local function Box(line, r, g, b) KitBox("Lock run", line, r, g, b) end
	local function Protected(frame)
		local ok, protected, explicit = pcall(frame.IsProtected, frame)
		if not ok then return "unreadable" end
		return ("%s%s"):format(Text(ns.Flag(protected)), ns.Flag(explicit) and " (explicit)" or "")
	end
	local function FirstX(frame)
		local ok, point, to, toPoint, x, y = pcall(frame.GetPoint, frame, 1)
		if not ok or type(x) ~= "number" then return nil end
		return point, to, toPoint, x, y
	end
	local function Try(when)
		for _, name in ipairs(LOCK_FRAMES) do
			local frame = _G[name]
			if not (type(frame) == "table" and frame.SetPoint) then
				Write(("%s %s: not on this client"):format(when, name))
			else
				local point, to, toPoint, x, y = FirstX(frame)
				if not point then
					Write(("%s %s: points unreadable, protected %s"):format(when, name, Protected(frame)))
					run.result[when .. name] = "unreadable"
				else
					local set = pcall(frame.SetPoint, frame, point, to or UIParent, toPoint, x + 20, y)
					local _, _, _, after = FirstX(frame)
					local moved = after and math.abs(after - x - 20) < 0.5
					if moved then pcall(frame.SetPoint, frame, point, to or UIParent, toPoint, x, y) end
					local _, _, _, back = FirstX(frame)
					run.result[when .. name] = moved and "moved" or "held"
					Write(("%s %s: protected %s, combat %s, SetPoint call %s, %s (x %.1f -> %s), back %s"):format(when, name,
						Protected(frame), Text(InCombatLockdown()), set and "ran" or "errored", moved and "MOVED" or "did NOT move",
						x, after and ("%.1f"):format(after) or "?", back and ("%.1f"):format(back) or "?"))
				end
			end
		end
		for _, name in ipairs(ALSO) do
			local frame = _G[name]
			if type(frame) == "table" and frame.IsProtected then
				Write(("%s %s (read only): protected %s"):format(when, name, Protected(frame)))
			end
		end
	end
	local function Verdict()
		local parts = {}
		for _, name in ipairs(LOCK_FRAMES) do
			local fight, out = run.result["in a fight" .. name], run.result["out of a fight" .. name]
			parts[#parts + 1] = ("%s: %s"):format(name:gsub("Frame$", ""),
				fight == "held" and "LOCKED in fights" or fight == "moved" and "moves in fights" or "?")
				.. (out == "held" and " (and out of them!)" or "")
		end
		return table.concat(parts, "  |  ")
	end
	local function End(why)
		run.frame:SetScript("OnUpdate", nil)
		run.frame:UnregisterAllEvents()
		Write("end: " .. why)
		Log(("lock: %s, %d lines in db.shoulderLockRun"):format(why, #ns.db.shoulderLockRun))
		run = nil
	end
	local function Tick(_, elapsed)
		run.clock = run.clock + elapsed
		local fighting = InCombatLockdown()
		if run.phase == "out" then
			if fighting then return Box("LEAVE THE FIGHT first, then wait", 1, 0.82, 0) end
			if run.clock < 2 then return end
			Try("out of a fight")
			run.phase, run.clock = "fight", 0
			Box("ATTACK THE TRAINING DUMMY now (target it, keep fighting)", 0.3, 1, 0.3)
		elseif run.phase == "fight" then
			if not fighting then
				run.clock = 0
				if run.waited and GetTime() - run.waited > 120 then
					End("no fight in 2 minutes")
					return Box("No fight in 2 minutes: type the command again to retry", 1, 0.3, 0.3)
				end
				run.waited = run.waited or GetTime()
				return
			end
			if run.clock < 1.5 then return end
			Try("in a fight")
			run.phase, run.clock = "leave", 0
			Box("STOP ATTACKING: walk away and wait for the fight to end", 1, 0.82, 0)
		elseif run.phase == "leave" then
			if fighting then run.clock = 0 return end
			if run.clock < 1.5 then return end
			Try("after the fight")
			local verdict = Verdict()
			Write("verdict: " .. verdict)
			End("done")
			KitBox("Lock run done: check log (/reload)", verdict, 0.3, 1, 0.3)
			C_Timer.After(20, function() if not run then KitBoxHide() end end)
		end
	end
	function ns.ShoulderLock()
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder lock: stopped")
		end
		ns.db.shoulderLockRun = {}
		run = { frame = CreateFrame("Frame"), phase = "out", clock = 0, began = GetTime(), result = {} }
		Write(("start | %s | retail %s"):format(Who(), Text(ns.isRetail)))
		run.frame:RegisterEvent("ADDON_ACTION_BLOCKED")
		run.frame:RegisterEvent("ADDON_ACTION_FORBIDDEN")
		run.frame:SetScript("OnEvent", function(_, event, addon, what)
			if run then Write(("event %s: %s %s"):format(event, Text(addon), Text(what))) end
		end)
		run.frame:SetScript("OnUpdate", Tick)
		Box("hands off: trying them out of a fight...", 0.7, 0.7, 0.7)
		ns.Print("shoulder lock: follow the box; type it again to stop")
	end
end

-- angles: how far the game's turn toward your target goes, by how far round
-- from your facing the target is (the curve the follow's guess needs; at 90
-- degrees it "goes kind of wild", 2026-11-13). You click a dummy ahead, then
-- turn left a little at a time; at each of ANGLE_STEPS the box says HOLD and
-- you stand still while the turn settles. Frames follow the turn is off for
-- the run, so the PRD sits where you'd be with no turn at all: on the
-- recording, how far you are from it is the game's turn. Every 0.1 s the
-- angle, your facing and the PRD go into db.shoulderAngleRun. Typed again: stops.
do
	local ANGLE_STEPS = { 15, 30, 45, 60, 75, 90, 110, 135, 160 }
	local NEAR = 4      -- degrees either side of a step that count as there
	local HOLD = 3      -- seconds held still at each step
	local run
	Running.angles = function() return run ~= nil end
	local function Write(text)
		ToKit(text)
		local lines = ns.db.shoulderAngleRun
		if #lines < 6000 then lines[#lines + 1] = ("%.2f %s"):format(GetTime() - run.began, text) end
	end
	local function Angle()
		local angle = ns.ShoulderAimAngle and ns.ShoulderAimAngle()
		return angle and math.deg(angle)
	end
	local function Across(name)
		local frame = _G[name]
		if not (frame and frame.GetCenter and frame:IsShown()) then return "-" end
		local ok, x = pcall(frame.GetCenter, frame)
		local okNumber, share = pcall(function()
			local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
			return (x * scale / UIParent:GetWidth() - 0.5) * 2
		end)
		return ok and okNumber and ("%.3f"):format(share) or "?"
	end
	local function Box(head, line, r, g, b)
		KitBox(head, line, r, g, b)
	end
	local function End(why)
		if not run then return end
		run.frame:SetScript("OnUpdate", nil)
		run.frame:UnregisterAllEvents()
		ns.db.shoulderCamTargetTurn, ns.db.shoulderCamTargetFollow = run.kept[1], run.kept[2]
		Write("end: " .. why)
		Log(("angles: %s, %d lines in db.shoulderAngleRun"):format(why, #ns.db.shoulderAngleRun))
		run = nil
		ns.ShoulderTestGrid(false)
		if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	end
	local function Tick(_, elapsed)
		run.clock, run.sampleClock = run.clock + elapsed, run.sampleClock + elapsed
		local angle = Angle()
		local want = ANGLE_STEPS[run.at]
		if run.phase == "turn" and angle then
			if math.abs(angle - want) <= NEAR then
				run.phase, run.clock = "hold", 0
				Write(("hold %d: at %.1f degrees"):format(want, angle))
			elseif math.floor(run.clock * 4) ~= math.floor((run.clock - elapsed) * 4) then
				Box(("Angles %d/%d: %d degrees"):format(run.at, #ANGLE_STEPS, want),
					("TURN LEFT slowly (tap your turn key): now %.0f, stop at %d"):format(angle, want), 1, 0.82, 0)
			end
		elseif run.phase == "hold" then
			if not angle or math.abs(angle - want) > NEAR + 2 then
				run.phase = "turn"
				Write(("hold %d: moved off (%.1f)"):format(want, angle or 0))
			elseif run.clock >= HOLD then
				Write(("held %d: at %.1f degrees"):format(want, angle))
				run.at, run.phase, run.clock = run.at + 1, "turn", 0
				if not ANGLE_STEPS[run.at] then
					run.phase = "back"
					Box("Angles: last one", "TURN BACK till you face the dummy, then CLEAR THE TARGET (Esc)", 0.3, 1, 0.3)
				end
			elseif math.floor(run.clock * 4) ~= math.floor((run.clock - elapsed) * 4) then
				Box(("Angles %d/%d: %d degrees"):format(run.at, #ANGLE_STEPS, want),
					("HOLD STILL  (%.0f)"):format(math.ceil(HOLD - run.clock)), 0.3, 1, 0.3)
			end
		end
		if run.sampleClock < 0.1 or run.phase == "click" then return end
		run.sampleClock = 0
		local d = ns.GetShoulderCamDebug and ns.GetShoulderCamDebug() or {}
		Write(("s %s %s | angle %s | PRD %s | share %.2f"):format(run.phase, tostring(want or "-"),
			angle and ("%.1f"):format(angle) or "-", Across("PersonalResourceDisplayFrame"), d.aimShare or 0))
	end
	local function OnTarget()
		local enemy = UnitExists("target") and ns.Flag(UnitCanAttack("player", "target"))
		Write("target changed: " .. (enemy and "an enemy" or "none"))
		if run.phase == "click" and enemy then
			if not Angle() then
				Box("Angles", "CLICK the dummy (not Tab): Esc and click it again", 1, 0.3, 0.3)
				return
			end
			run.phase, run.clock = "turn", 0
		elseif run.phase == "back" and not enemy then
			End("done")
			KitBox("Angles run done", "stop the recording, then /reload", 0.3, 1, 0.3)
			C_Timer.After(8, function() if not run then KitBoxHide() end end)
		end
	end
	function ns.ShoulderAngles()
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder angles: stopped")
		end
		if not (ns.Setting("shoulderCam") and ns.db.shoulderCamFrames) then
			return ns.Print("shoulder angles: turn on the Shoulder Cam and Frames follow you first")
		end
		run = { frame = CreateFrame("Frame"), at = 1, phase = "click", clock = 0, sampleClock = 0, began = GetTime(),
			kept = { ns.db.shoulderCamTargetTurn, ns.db.shoulderCamTargetFollow } }
		ns.db.shoulderCamTargetTurn, ns.db.shoulderCamTargetFollow = true, false
		if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
		ns.db.shoulderAngleRun = {}
		Write(("start | %s | zoom %.2f, offset %s, cameraFov %s"):format(Who(), Zoom(), Text(GetCVar(SHOULDER)),
			Text(GetCVar("cameraFov"))))
		Log("angles: starts (lines go into db.shoulderAngleRun)")
		run.frame:RegisterEvent("PLAYER_TARGET_CHANGED")
		run.frame:SetScript("OnEvent", function() if run then OnTarget() end end)
		run.frame:SetScript("OnUpdate", Tick)
		Box("Angles", "TURN till a dummy is in the MIDDLE of the screen, then CLICK it (stay put after)", 0.3, 1, 0.3)
		ns.ShoulderTestGrid(true)
		ns.Print("shoulder angles: record your screen; about a minute; type it again to stop")
	end
end

-- padscan: every console setting about the gamepad, centering or following,
-- with its value, its default and its help line, and whether the gamepad UI
-- is up: for "Keep Character Centered won't stay off with the gamepad on"
-- (Forever, 2026-11-13: written 0, it reads 1 at once, nothing else writing it).
function ns.ShoulderPadScan()
	local list = C_Console and C_Console.GetAllCommands and select(2, pcall(C_Console.GetAllCommands))
		or (_G.ConsoleGetAllCommands and select(2, pcall(_G.ConsoleGetAllCommands)))
	local found = 0
	Log(("padscan: gamepad UI %s, GamePadEnable %s, CameraKeepCharacterCentered %s"):format(
		Text(ns.IsGamePadOn and ns.IsGamePadOn()), Text(GetCVar("GamePadEnable")), Text(GetCVar("CameraKeepCharacterCentered"))))
	for _, info in ipairs(type(list) == "table" and list or {}) do
		local name = type(info) == "table" and info.command
		local lower = type(name) == "string" and name:lower() or ""
		if lower:find("gamepad", 1, true) or lower:find("center", 1, true) or lower:find("follow", 1, true)
			or lower:find("pad", 1, true) and lower:find("cam", 1, true) then
			local ok, value = pcall(GetCVar, name)
			if ok and value ~= nil then
				found = found + 1
				local default = C_CVar and C_CVar.GetCVarDefault and C_CVar.GetCVarDefault(name)
				Log(("padscan: %s = %s (default %s) %s"):format(name, Text(value), Text(default), Text(info.help)))
			end
		end
	end
	ns.Print(("shoulder padscan: %d settings logged (/reload to save it)"):format(found))
end

-- prdcheck: is the personal resource display under you? You stand still with
-- nothing targeted; the zoom steps through PRD_ZOOMS on its own and holds
-- each, with the Shoulder Cam working as it does in play. Every 0.1 s the
-- offset, zoom, size factor (and where it's from), your spot, the slide and
-- where the PRD and cast bar really are go into db.shoulderPrdRun; you're
-- read off the recording with its ruler. Typed again: stops.
do
	local PRD_ZOOMS = { 6, 9, 12, 15, 4, 8 }
	local PRD_HOLD = 3 -- seconds at each (the zoom's glide and the frames' ease settled)
	local run
	Running.prdcheck = function() return run ~= nil end
	local function Write(text)
		ToKit(text)
		local lines = ns.db.shoulderPrdRun
		if #lines < 4000 then lines[#lines + 1] = ("%.2f %s"):format(GetTime() - run.began, text) end
	end
	local function Across(name)
		local frame = _G[name]
		if not (frame and frame.GetCenter and frame:IsShown()) then return "-" end
		local ok, x = pcall(frame.GetCenter, frame)
		local okNumber, share = pcall(function()
			local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
			return (x * scale / UIParent:GetWidth() - 0.5) * 2
		end)
		return ok and okNumber and ("%.3f"):format(share) or "?"
	end
	local function End(why)
		if not run then return end
		run.frame:SetScript("OnUpdate", nil)
		Write("end: " .. why)
		Log(("prdcheck: %s, %d lines in db.shoulderPrdRun"):format(why, #ns.db.shoulderPrdRun))
		run = nil
		ns.ShoulderTestGrid(false)
	end
	local function ZoomTo(yards)
		local delta = yards - Zoom()
		if math.abs(delta) > 0.1 then
			ns.CallCameraFunction(delta > 0 and "CameraZoomOut" or "CameraZoomIn", math.abs(delta))
		end
	end
	local function Tick(_, elapsed)
		run.clock, run.sampleClock = run.clock + elapsed, run.sampleClock + elapsed
		if run.clock >= PRD_HOLD then
			run.at, run.clock = run.at + 1, 0
			if not PRD_ZOOMS[run.at] then
				End("done")
				KitBox("PRD check done", "stop the recording, then /reload", 0.3, 1, 0.3)
				C_Timer.After(8, function() if not run then KitBoxHide() end end)
				return
			end
			ZoomTo(PRD_ZOOMS[run.at])
			Write(("zoom to %d"):format(PRD_ZOOMS[run.at]))
			KitBox(("PRD check %d/%d: zoom %d"):format(run.at, #PRD_ZOOMS, PRD_ZOOMS[run.at]),
				"hands off, stand still", 0.7, 0.7, 0.7)
		end
		if run.sampleClock < 0.1 then return end
		run.sampleClock = 0
		local d = ns.GetShoulderCamDebug and ns.GetShoulderCamDebug() or {}
		Write(("s %d | offset %s zoom %.2f | scale %.2f (%s) spot %s | slide %.1f target %.1f | PRD %s cast %s"):format(
			run.at, Text(GetCVar(SHOULDER)), Zoom(), d.scale or 0, Text(d.scaleFrom), Text(ns.db.shoulderCamSpot),
			d.followShift or 0, d.followTarget or 0, Across("PersonalResourceDisplayFrame"),
			Across("PlayerCastingBarFrame")))
	end
	function ns.ShoulderPrdCheck()
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder prdcheck: stopped")
		end
		if not (ns.Setting("shoulderCam") and ns.db.shoulderCamFrames) then
			return ns.Print("shoulder prdcheck: turn on the Shoulder Cam and Frames follow you first")
		end
		run = { frame = CreateFrame("Frame"), at = 1, clock = 0, sampleClock = 0, began = GetTime() }
		ns.db.shoulderPrdRun = {}
		Write(("start | %s | screen %.0f x %.0f, UI %.0f wide, view width %.3f | layout %s | side %s"):format(Who(),
			WorldFrame:GetWidth(), WorldFrame:GetHeight(), UIParent:GetWidth(),
			ns.ShoulderViewWidth and ns.ShoulderViewWidth() or 0, Text(ns.db.editModeLayout), Text(ns.db.shoulderCamSide)))
		Log("prdcheck: starts (lines go into db.shoulderPrdRun)")
		ZoomTo(PRD_ZOOMS[1])
		run.frame:SetScript("OnUpdate", Tick)
		KitBox(("PRD check 1/%d: zoom %d"):format(#PRD_ZOOMS, PRD_ZOOMS[1]), "hands off, stand still",
			0.7, 0.7, 0.7)
		ns.ShoulderTestGrid(true)
		ns.Print("shoulder prdcheck: record your screen; about 20 seconds; type it again to stop")
	end
end

-- sizes (swingsize too): what Edit Mode lets the cast bar, personal
-- resource display and swing timers set (width? height? scale?), each
-- setting's name, range and value now, and the frames' real sizes, their
-- bars' too. Into the log; read after a /reload.
function ns.ShoulderSwingSize()
	local systems = Enum.EditModeSystem or {}
	local manager = _G["EditModeSettingDisplayInfoManager"]
	local infos = manager and manager.systemSettingDisplayInfo or {}
	local function Dump(label, system, names)
		ns.Log("shoulder", ("sizes: %s system %s"):format(label, Text(system)))
		for _, info in ipairs(system and infos[system] or {}) do
			ns.Log("shoulder", ("sizes:   setting %s %s | type %s min %s max %s step %s"):format(Text(info.setting),
				Text(info.name), Text(info.type), Text(info.minValue), Text(info.maxValue), Text(info.stepSize)))
		end
		for _, name in ipairs(names) do
			local frame = _G[name]
			if frame then
				local values = {}
				for _, info in ipairs(system and infos[system] or {}) do
					local ok, value = pcall(frame.GetSettingValue, frame, info.setting)
					values[#values + 1] = ("%s=%s"):format(Text(info.setting), ok and Text(value) or "?")
				end
				ns.Log("shoulder", ("sizes:   %s %.1f x %.1f scale %.2f eff %.2f shown %s | %s"):format(name,
					frame:GetWidth(), frame:GetHeight(), frame:GetScale(), frame:GetEffectiveScale(),
					Text(frame:IsShown()), table.concat(values, " ")))
				local function Kids(parent, depth)
					for _, child in ipairs({ parent:GetChildren() }) do
						ns.Log("shoulder", ("sizes:   %s%s %s %.1f x %.1f eff %.2f"):format(("  "):rep(depth),
							Text(child:GetName() or child:GetDebugName()), child:GetObjectType(), child:GetWidth(),
							child:GetHeight(), child:GetEffectiveScale()))
						if depth < 2 then Kids(child, depth + 1) end
					end
				end
				Kids(frame, 1)
			end
		end
	end
	Dump("cast bar", systems.CastBar, { "PlayerCastingBarFrame" })
	Dump("personal resource display", systems.PersonalResourceDisplay, { "PersonalResourceDisplayFrame" })
	Dump("swing timers", systems.SwingTimer, { "SwingTimerMainHandFrame" })
	ns.Log("shoulder", ("sizes: UIParent eff %.2f, layout %s"):format(UIParent:GetEffectiveScale(),
		Text(ns.db.editModeLayout)))
	ns.Print("shoulder sizes: logged; /reload and say check log")
end

-- selftarget: why the camera goes back to the middle with yourself targeted
-- (user, 2026-11-15, Forever: the offset kept, you centered). One run: no
-- target, then yourself targeted with the Shoulder Cam as it plays, then our
-- writes held (shoulderTestHold) and one setting after another tried, each
-- kept on top of the last, HOLD seconds and a screenshot each. The step
-- where you go back aside is the cause. Every camera setting is listed with
-- nothing targeted and with yourself, and any change between them logged;
-- the offset sampled every 0.2 s. Into db.shoulderSelfRun. Typed again: stops.
do
	local HOLD = 3
	local STEPS = {
		{ "rewrite: the offset written again", function(v) return { [SHOULDER] = ("%.2f"):format(v + 0.01) } end },
		{ "enemy focus off", function() return { test_cameraTargetFocusEnemyEnable = "0" } end },
		{ "interact focus off", function() return { test_cameraTargetFocusInteractEnable = "0" } end },
		{ "centering off again", function() return { [CENTERED] = "0", [REDUCE] = "0" } end },
		{ "dynamic pitch off", function() return { test_cameraDynamicPitch = "0" } end },
		{ "head movement off", function() return { test_cameraHeadMovementStrength = "0" } end },
		{ "offset doubled", function(v) return { [SHOULDER] = ("%.2f"):format(v * 2) } end },
	}
	local run
	Running.selftarget = function() return run ~= nil end
	local function Write(text)
		ToKit(text)
		local lines = ns.db.shoulderSelfRun
		if #lines < 4000 then lines[#lines + 1] = ("%.2f %s"):format(GetTime() - run.began, text) end
	end
	local function Self() return UnitExists("target") and ns.Flag(UnitIsUnit("target", "player")) end
	-- (Every console setting with "camera" or "focus" in its name.)
	local function Snapshot()
		local all = {}
		local list = C_Console and C_Console.GetAllCommands and select(2, pcall(C_Console.GetAllCommands))
		for _, info in ipairs(type(list) == "table" and list or {}) do
			local name = type(info) == "table" and info.command
			local lower = type(name) == "string" and name:lower() or ""
			if lower:find("camera", 1, true) or lower:find("focus", 1, true) then
				local ok, value = pcall(GetCVar, name)
				if ok and value ~= nil then all[name] = Text(value) end
			end
		end
		for _, name in ipairs(CAMERA_CVARS) do all[name] = Text(GetCVar(name)) end
		return all
	end
	local function Shot(what)
		KitBoxHide()
		C_Timer.After(0.1, function()
			local ok = pcall(function() Screenshot() end)
			Write(("screenshot %s at %s: %s"):format(what, date("%m%d%y_%H%M%S"), ok and "taken" or "failed"))
		end)
	end
	local function End(why)
		if not run then return end
		run.frame:SetScript("OnUpdate", nil)
		run.frame:UnregisterAllEvents()
		for name, value in pairs(run.kept or {}) do SetCVar(name, value) end
		ns.shoulderTestHold = nil
		Write("end: " .. why)
		Log(("selftarget: %s, %d lines in db.shoulderSelfRun"):format(why, #ns.db.shoulderSelfRun))
		run = nil
		if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	end
	local function Box(head, line, r, g, b) KitBox(head, line, r or 1, g or 0.82, b or 0) end
	local function Try(i)
		local step = STEPS[i]
		local sets = step[2](tonumber(GetCVar(SHOULDER)) or 0)
		local said = {}
		for name, value in pairs(sets) do
			if run.kept[name] == nil then run.kept[name] = GetCVar(name) end
			SetCVar(name, value)
			said[#said + 1] = ("%s %s -> %s (reads %s)"):format(name, Text(run.kept[name]), value, Text(GetCVar(name)))
		end
		Write(("step %d %s: %s"):format(i, step[1], table.concat(said, ", ")))
		Box(("Self target %d/%d: %s"):format(i, #STEPS, step[1]), "hands off, keep yourself targeted", 0.7, 0.7, 0.7)
	end
	local function Tick(_, elapsed)
		run.clock, run.sampleClock = run.clock + elapsed, run.sampleClock + elapsed
		if run.sampleClock >= 0.2 then
			run.sampleClock = 0
			Write(("s %s | offset %s centered %s | zoom %.2f | self %s"):format(run.phase, Text(GetCVar(SHOULDER)),
				Text(GetCVar(CENTERED)), Zoom(), Text(Self())))
		end
		-- (Nothing targeted: read at once, half a second in, so targeting
		-- yourself straight after can't leave it waiting: the first run, 2026-11-15.)
		if run.phase == "none" then
			if UnitExists("target") then run.clock = 0 return end
			if run.clock < 0.5 then return end
			run.none = Snapshot()
			Shot("1 nothing targeted")
			run.phase, run.clock = "wantSelf", 0
			C_Timer.After(0.5, function() if run then Box("Self target", "TARGET YOURSELF (F1), then hands off") end end)
		elseif run.phase == "wantSelf" then
			if not Self() then run.clock = 0 return end
			if run.clock < HOLD then return end
			local now = Snapshot()
			local changed = 0
			for name, value in pairs(now) do
				if run.none[name] ~= value then
					changed = changed + 1
					Write(("changed with yourself targeted: %s %s -> %s"):format(name, Text(run.none[name]), value))
				end
			end
			Write(("%d camera settings changed with yourself targeted"):format(changed))
			Shot("2 yourself, as it plays")
			run.phase, run.clock, run.at = "steps", 0, 1
			ns.shoulderTestHold = true
			C_Timer.After(0.5, function() if run then Try(1) end end)
			run.clock = -0.5
		elseif run.phase == "steps" then
			if not Self() then
				Box("Self target", "TARGET YOURSELF again (F1)", 1, 0.3, 0.3)
				run.clock = 0
				return
			end
			if run.clock < HOLD then return end
			Shot(("%d %s"):format(run.at + 2, STEPS[run.at][1]))
			run.at, run.clock = run.at + 1, -0.5
			if not STEPS[run.at] then
				run.phase, run.clock = "clear", 0
				for name, value in pairs(run.kept) do SetCVar(name, value) end
				run.kept = {}
				ns.shoulderTestHold = nil
				if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
				C_Timer.After(0.5, function() if run then Box("Self target", "CLEAR YOUR TARGET (Esc)") end end)
				return
			end
			local at = run.at
			C_Timer.After(0.5, function() if run and run.at == at then Try(at) end end)
		elseif run.phase == "clear" then
			if UnitExists("target") then run.clock = 0 return end
			if run.clock < HOLD then return end
			Shot(("%d cleared again"):format(#STEPS + 3))
			End("done")
			C_Timer.After(0.5, function()
				KitBox("Self target run done", "/reload, then say check log", 0.3, 1, 0.3)
				C_Timer.After(15, function() if not run then KitBoxHide() end end)
			end)
		end
	end
	function ns.ShoulderSelfTarget()
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder selftarget: stopped")
		end
		if not ns.Setting("shoulderCam") then
			return ns.Print("shoulder selftarget: turn on the Shoulder Cam first")
		end
		ns.db.shoulderSelfRun = {}
		run = { frame = CreateFrame("Frame"), phase = "none", clock = 0, sampleClock = 0, began = GetTime(), kept = {} }
		Write(("start | %s | zoom %.2f | side %s | talk turn %s, target turn %s, frames %s | paused %s"):format(Who(),
			Zoom(), Text(ns.db.shoulderCamSide), Text(ns.db.shoulderCamTalkTurn), Text(ns.db.shoulderCamTargetTurn),
			Text(ns.db.shoulderCamFrames), Text(ns.GetShoulderCamDebug and ns.GetShoulderCamDebug().paused)))
		run.frame:RegisterEvent("PLAYER_TARGET_CHANGED")
		run.frame:SetScript("OnEvent", function()
			if run then Write("target changed: " .. (Self() and "yourself" or UnitExists("target") and "other" or "none")) end
		end)
		run.frame:SetScript("OnUpdate", Tick)
		Box("Self target", "CLEAR YOUR TARGET (Esc), stand still, WAIT for the next box")
		ns.Print("shoulder selftarget: follow the box, about 40 seconds; type it again to stop")
	end
end

-- selfdodge: the settings the selftarget run (2026-11-15) didn't try, to find
-- one that keeps you over the shoulder with yourself targeted (a player asked,
-- 2026-11-20). Turning the camera can't do it: the game's camera always looks
-- at you, so only the offset puts you aside. One run: nothing targeted (a
-- screenshot of where you should be), then yourself targeted, then each step
-- ALONE from your own settings (put back between steps), HOLD seconds and a
-- screenshot each, the step's CVars read back. Then the target cleared, your
-- settings back. The screenshot where you're aside again names the setting;
-- run on both clients. Into db.shoulderSelfDodge; a /reload mid-run puts your
-- camera settings back (db.shoulderSelfDodgeKept). Typed again: stops.
do
	local HOLD = 3
	local FOCUS0 = { test_cameraTargetFocusEnemyStrengthPitch = "0", test_cameraTargetFocusEnemyStrengthYaw = "0",
		test_cameraTargetFocusInteractStrengthPitch = "0", test_cameraTargetFocusInteractStrengthYaw = "0" }
	local STEPS = {
		{ "left shoulder (offset the other way)", function(v) return { [SHOULDER] = ("%.2f"):format(-math.abs(v)) } end },
		{ "target focus strengths 0", function() return FOCUS0 end },
		{ "smooth style 0 (never follow)", function() return { cameraSmoothStyle = "0" } end },
		{ "camera pivot off", function() return { cameraPivot = "0" } end },
		{ "ActionCam on run again, then the offset", function(v) return { [SHOULDER] = ("%.2f"):format(v) } end, "on" },
		{ "ActionCam off, then the offset alone", function(v) return { [SHOULDER] = ("%.2f"):format(v) } end, "off" },
	}
	local run
	Running.selfdodge = function() return run ~= nil end
	local function Write(text)
		ToKit(text)
		local lines = ns.db.shoulderSelfDodge
		if #lines < 4000 then lines[#lines + 1] = ("%.2f %s"):format(GetTime() - run.began, text) end
	end
	local function Self() return UnitExists("target") and ns.Flag(UnitIsUnit("target", "player")) end
	local function Box(head, line, r, g, b) KitBox(head, line, r or 1, g or 0.82, b or 0) end
	local function Shot(what)
		KitBoxHide()
		C_Timer.After(0.1, function()
			local ok = pcall(function() Screenshot() end)
			if run then Write(("screenshot %s at %s: %s"):format(what, date("%m%d%y_%H%M%S"), ok and "taken" or "failed")) end
		end)
	end
	-- (Every camera setting back as it was at the start; how many differed.)
	local function PutBack(kept)
		local back = 0
		for name, value in pairs(kept or {}) do
			if Text(GetCVar(name)) ~= value then
				pcall(SetCVar, name, value)
				back = back + 1
			end
		end
		return back
	end
	local restorer = CreateFrame("Frame")
	restorer:RegisterEvent("PLAYER_ENTERING_WORLD")
	restorer:SetScript("OnEvent", function(self)
		self:UnregisterAllEvents()
		local kept = ns.db and ns.db.shoulderSelfDodgeKept
		if kept then
			ns.db.shoulderSelfDodgeKept = nil
			Log(("selfdodge: cut short by a reload, %d camera settings put back"):format(PutBack(kept)))
		end
	end)
	local function End(why)
		if not run then return end
		run.frame:SetScript("OnUpdate", nil)
		run.frame:UnregisterAllEvents()
		local back = PutBack(run.kept)
		ns.db.shoulderSelfDodgeKept = nil
		ns.shoulderTestHold = nil
		Write(("end: %s, %d settings put back"):format(why, back))
		Log(("selfdodge: %s, %d lines in db.shoulderSelfDodge"):format(why, #ns.db.shoulderSelfDodge))
		run = nil
		if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	end
	local function Try(i)
		local step = STEPS[i]
		PutBack(run.kept)
		local said = {}
		if step[3] then said[#said + 1] = ("ActionCam %s %s"):format(step[3], CamExec(step[3])) end
		for name, value in pairs(step[2](run.offset)) do
			if GetCVar(name) == nil then
				said[#said + 1] = name .. " missing on this client"
			else
				pcall(SetCVar, name, value)
				said[#said + 1] = ("%s %s -> %s (reads %s)"):format(name, Text(run.kept[name]), value, Text(GetCVar(name)))
			end
		end
		Write(("step %d %s: %s"):format(i, step[1], table.concat(said, ", ")))
		Box(("Self dodge %d/%d: %s"):format(i, #STEPS, step[1]), "hands off, keep yourself targeted", 0.7, 0.7, 0.7)
	end
	local function Tick(_, elapsed)
		run.clock, run.sampleClock = run.clock + elapsed, run.sampleClock + elapsed
		if run.sampleClock >= 0.2 then
			run.sampleClock = 0
			Write(("s %s | offset %s centered %s | zoom %.2f | self %s"):format(run.phase, Text(GetCVar(SHOULDER)),
				Text(GetCVar(CENTERED)), Zoom(), Text(Self())))
		end
		if run.phase == "none" then
			if UnitExists("target") then run.clock = 0 return end
			if run.clock < HOLD then return end
			run.offset = tonumber(GetCVar(SHOULDER)) or 0
			Write(("nothing targeted: offset %.2f, zoom %.2f"):format(run.offset, Zoom()))
			Shot("1 nothing targeted (where you should be)")
			run.phase, run.clock = "wantSelf", 0
			C_Timer.After(0.5, function() if run then Box("Self dodge", "TARGET YOURSELF (F1), then hands off") end end)
		elseif run.phase == "wantSelf" then
			if not Self() then run.clock = 0 return end
			if run.clock < HOLD then return end
			Shot("2 yourself, as it plays (centered)")
			run.phase, run.at = "steps", 1
			ns.shoulderTestHold = true
			C_Timer.After(0.5, function() if run then Try(1) end end)
			run.clock = -0.5
		elseif run.phase == "steps" then
			if not Self() then
				Box("Self dodge", "TARGET YOURSELF again (F1)", 1, 0.3, 0.3)
				run.clock = 0
				return
			end
			if run.clock < HOLD then return end
			Shot(("%d %s"):format(run.at + 2, STEPS[run.at][1]))
			run.at, run.clock = run.at + 1, -0.5
			if not STEPS[run.at] then
				-- (After the last step's screenshot, not before it.)
				run.phase, run.clock = "clear", -HOLD
				C_Timer.After(0.5, function()
					if not run then return end
					Write(("steps done, %d settings put back"):format(PutBack(run.kept)))
					ns.shoulderTestHold = nil
					if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
					Box("Self dodge", "CLEAR YOUR TARGET (Esc)")
				end)
				return
			end
			local at = run.at
			C_Timer.After(0.5, function() if run and run.at == at then Try(at) end end)
		elseif run.phase == "clear" then
			if UnitExists("target") then run.clock = 0 return end
			if run.clock < HOLD then return end
			Shot(("%d cleared again"):format(#STEPS + 3))
			run.phase = "ending"
			C_Timer.After(0.5, function()
				End("done")
				KitBox("Self dodge run done", "/reload, then say check log", 0.3, 1, 0.3)
				C_Timer.After(15, function() if not run then KitBoxHide() end end)
			end)
		end
	end
	function ns.ShoulderSelfDodge()
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder selfdodge: stopped")
		end
		if not ns.Setting("shoulderCam") then
			return ns.Print("shoulder selfdodge: turn on the Shoulder Cam first")
		end
		ns.db.shoulderSelfDodge = {}
		local kept = {}
		for _, name in ipairs(CAMERA_CVARS) do
			local value = GetCVar(name)
			if value ~= nil then kept[name] = Text(value) end
		end
		ns.db.shoulderSelfDodgeKept = kept
		run = { frame = CreateFrame("Frame"), phase = "none", clock = 0, sampleClock = 0, began = GetTime(), kept = kept }
		Write(("start | %s | %s | zoom %.2f | side %s | paused %s"):format(ns.isRetail and "retail" or "Forever", Who(),
			Zoom(), Text(ns.db.shoulderCamSide), Text(ns.GetShoulderCamDebug and ns.GetShoulderCamDebug().paused)))
		run.frame:RegisterEvent("PLAYER_TARGET_CHANGED")
		run.frame:SetScript("OnEvent", function()
			if run then Write("target changed: " .. (Self() and "yourself" or UnitExists("target") and "other" or "none")) end
		end)
		run.frame:SetScript("OnUpdate", Tick)
		Box("Self dodge", "CLEAR YOUR TARGET (Esc), stand still, WAIT for the next box")
		ns.Print("shoulder selfdodge: follow the box, about 40 seconds; type it again to stop")
	end
end

-- durations: which way can the stand-in target frame of you (Keep the
-- shoulder when selecting yourself) show its buffs' time left, as the game's
-- target frame does with a swirl ("durations next?", user 2026-11-20)? In
-- fights a buff's times are secret. Three ways, each on a test icon of its
-- own over the middle of the screen, from one of your timed buffs (the game's
-- buff icon's own buttonInfo):
--   A swirl, the icon's end time and length (SetCooldownFromExpirationTime;
--     SetCooldown(end - length) where that's missing, which can't do secrets);
--   B swirl, the game's duration object for the buff (C_UnitAuras.
--     GetAuraDuration + SetCooldownFromDurationObject, as the Cooldown
--     Manager's spell swirls in Frames.lua);
--   C the countdown text, copied from the game's buff icon (as Frames.lua's
--     buff copies do).
-- Out of a fight, then in one (pet tanking): each set, refreshed twice a
-- second for 5 s, every call's error logged, what's readable back logged, a
-- screenshot each. Into db.shoulderDurations.
do
	local SHOW = 5
	local run
	Running.durations = function() return run ~= nil end
	local function Write(text)
		ToKit(text)
		local lines = ns.db.shoulderDurations
		if issecretvalue and issecretvalue(text) then text = "(a line with a secret value in it)" end
		if #lines < 4000 then lines[#lines + 1] = ("%.2f %s"):format(GetTime() - run.began, text) end
	end
	local function Verdict(text)
		if issecretvalue and issecretvalue(text) then text = "(a verdict with a secret value in it)" end
		run.verdicts[#run.verdicts + 1] = text
		Write(text)
	end
	local function Box(head, line) KitBox(head, line, 1, 0.82, 0) end
	local function Secret(v) return issecretvalue and issecretvalue(v) or false end
	local function Show(v) return Secret(v) and "secret" or Text(v) end
	local function Shot(what)
		KitBoxHide()
		C_Timer.After(0.1, function()
			local ok = pcall(function() Screenshot() end)
			if run then Write(("screenshot %s at %s: %s"):format(what, date("%m%d%y_%H%M%S"), ok and "taken" or "failed")) end
		end)
	end
	local IconFor
	-- (The first with a length whose icon is on your buff bar: in a fight its
	-- live end time, secret, is what's tried; else the first with a length.)
	local function FirstTimedAura()
		local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
		if not get then return nil end
		local first
		for i = 1, 40 do
			local ok, data = pcall(get, "player", i, "HELPFUL")
			if not (ok and type(data) == "table") then break end
			local length, ends = data.duration, data.expirationTime
			if type(length) == "number" and not Secret(length) and length > 0 and type(ends) == "number"
				and not Secret(ends) and ends > 0 then
				if IconFor(ends) then return data end
				first = first or data
			end
		end
		return first
	end
	function IconFor(ends)
		local icons = type(_G.BuffFrame) == "table" and _G.BuffFrame.auraFrames
		for i = 1, type(icons) == "table" and #icons or 0 do
			local info = type(icons[i].buttonInfo) == "table" and icons[i].buttonInfo
			local at = info and info.expirationTime
			if type(at) == "number" and not Secret(at) and math.abs(at - ends) < 0.05 and type(icons[i].Icon) == "table" then
				return icons[i]
			end
		end
	end
	local function Keys(t)
		local names = {}
		for key, value in pairs(t) do names[#names + 1] = Text(key) .. "=" .. Show(value) end
		table.sort(names)
		return table.concat(names, ", ")
	end
	local LABELS = { A = "end time + length", B = "duration object", C = "countdown text" }
	local function MakeIcon(key, x)
		local f = CreateFrame("Frame", nil, UIParent)
		f:SetSize(40, 40)
		f:SetPoint("CENTER", UIParent, "CENTER", x, 220)
		f:SetFrameStrata("DIALOG")
		f.Icon = f:CreateTexture(nil, "ARTWORK")
		f.Icon:SetAllPoints()
		f.Label = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		f.Label:SetPoint("BOTTOM", f, "TOP", 0, 4)
		f.Label:SetText(key .. ": " .. LABELS[key])
		if key == "C" then
			f.Text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			f.Text:SetPoint("TOP", f, "BOTTOM", 0, -2)
		else
			f.Swirl = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
			f.Swirl:SetAllPoints()
		end
		f:Hide()
		return f
	end
	local function Try(label, fn, ...)
		local ok, err = pcall(fn, ...)
		if not ok then Write(("%s: ERROR %s"):format(label, Text(err))) end
		return ok, err
	end
	-- One look at all three: set from the game's button now.
	local function Apply(where)
		local button = run.button
		local raw = button and type(button.buttonInfo) == "table" and button.buttonInfo or {}
		-- (The icon's live end time, secret in a fight; else the one kept. The
		-- length and id from the aura list, kept from before the fight.)
		local info = { expirationTime = raw.expirationTime, duration = raw.duration, auraInstanceID = raw.auraInstanceID }
		if info.expirationTime == nil then info.expirationTime = run.ends end
		if info.duration == nil then info.duration = run.duration end
		if info.auraInstanceID == nil then info.auraInstanceID = run.auraID end
		local result = run.results[where]
		for _, key in ipairs({ "A", "B", "C" }) do
			local f = run.icons[key]
			if button then pcall(function() f.Icon:SetTexture(button.Icon:GetTexture()) end) end
			f:Show()
			if key == "A" then
				local swirl = f.Swirl
				if swirl.SetCooldownFromExpirationTime then
					result.A = Try("A " .. where, swirl.SetCooldownFromExpirationTime, swirl, info.expirationTime, info.duration)
						and (result.A ~= false) or false
				else
					result.A = Try("A " .. where .. " (SetCooldown)", function()
						swirl:SetCooldown(info.expirationTime - info.duration, info.duration)
					end) and (result.A ~= false) or false
				end
			elseif key == "B" then
				local swirl = f.Swirl
				local get = C_UnitAuras and C_UnitAuras.GetAuraDuration
				if not (get and swirl.SetCooldownFromDurationObject) then
					result.B = "missing"
				else
					-- (The id alone, as the game's usage line says; the unit and the id
					-- if that's refused.)
					local ok, length = pcall(get, info.auraInstanceID)
					if not ok or length == nil then
						Write(("B %s GetAuraDuration(id): %s"):format(where, ok and "nothing" or ("ERROR " .. Text(length))))
						ok, length = Try("B " .. where .. " GetAuraDuration(player, id)", get, "player", info.auraInstanceID)
					end
					if ok and length ~= nil then
						result.B = Try("B " .. where .. " SetCooldownFromDurationObject", swirl.SetCooldownFromDurationObject,
							swirl, length, true) and (result.B ~= false) or false
					else
						result.B = false
					end
				end
			elseif button then
				local ok = Try("C " .. where, function() f.Text:SetText(button.Duration:GetText()) end)
				result.C = ok and (result.C ~= false) or false
			else
				result.C = "missing"
			end
		end
	end
	local function ReadBack(where)
		for _, key in ipairs({ "A", "B" }) do
			local swirl = run.icons[key].Swirl
			local ok, start, length = pcall(swirl.GetCooldownTimes, swirl)
			Write(("%s %s: swirl shown %s, its times %s / %s"):format(key, where, Show(swirl:IsShown()),
				ok and Show(start) or "error", ok and Show(length) or "error"))
		end
		local ok, text = pcall(function() return run.icons.C.Text:GetText() end)
		Write(("C %s: text %s"):format(where, ok and Show(text) or "error"))
	end
	local function End(why)
		if not run then return end
		run.frame:SetScript("OnUpdate", nil)
		for _, f in pairs(run.icons or {}) do f:Hide() end
		Write("end: " .. why)
		Write("verdicts: " .. ns.ShoulderTestJoin(run.verdicts))
		Log(("durations: %s, %d lines in db.shoulderDurations"):format(why, #ns.db.shoulderDurations))
		run = nil
	end
	local function Judge(where)
		local r = run.results[where]
		for _, key in ipairs({ "A", "B", "C" }) do
			local v = r[key]
			Verdict(("%s %s %s: %s"):format(key, LABELS[key], where, v == true and "PASS (no error; see the screenshot)"
				or v == "missing" and "MISSING (no such call here, or no icon to copy)" or "FAIL (it errored: see above)"))
		end
	end
	local function Tick(_, elapsed)
		run.clock, run.tick = run.clock + elapsed, run.tick + elapsed
		if run.phase == "pick" then
			-- (Every buff icon, once: what retail's info holds; the first two
			-- runs guessed wrong about it, twice.)
			if not run.iconsLogged then
				run.iconsLogged = true
				local icons = type(_G.BuffFrame) == "table" and _G.BuffFrame.auraFrames
				for i = 1, type(icons) == "table" and #icons or 0 do
					local button = icons[i]
					local ok, shown = pcall(function() return button:IsShown() end)
					if ok and shown == true then
						local okD, dShown = pcall(function() return button.Duration and button.Duration:IsShown() end)
						Write(("icon %d: countdown shown %s, info %s"):format(i, Text(okD and dShown),
							type(button.buttonInfo) == "table" and Keys(button.buttonInfo) or "none"))
					end
				end
			end
			-- (The buff from the game's aura list, plain out of a fight: the
			-- first with a length.)
			local aura = FirstTimedAura()
			if not aura then
				if run.clock > 30 then
					Verdict("pick SKIPPED: no buff with a length in your aura list in 30 s")
					return End("no timed buff")
				end
				return
			end
			run.duration, run.auraID, run.ends = aura.duration, aura.auraInstanceID, aura.expirationTime
			run.button = IconFor(aura.expirationTime)
			Write(("timed buff %s: end %s, length %s, aura id %s; its icon on your buff bar %s"):format(Show(aura.name),
				Show(aura.expirationTime), Show(aura.duration), Show(aura.auraInstanceID),
				run.button and ("found, its text " .. Show(run.button.Duration and run.button.Duration:GetText()))
				or "not found (C skipped)"))
			Write(("calls here: SetCooldownFromExpirationTime %s, SetCooldownFromDurationObject %s, GetAuraDuration %s"):format(
				Text(run.icons.A.Swirl.SetCooldownFromExpirationTime ~= nil),
				Text(run.icons.A.Swirl.SetCooldownFromDurationObject ~= nil),
				Text(C_UnitAuras and C_UnitAuras.GetAuraDuration ~= nil)))
			run.phase, run.clock, run.tick = "out", 0, 1
			Box("Durations 1/2: out of a fight", "hands off: three test icons over the middle")
		elseif run.phase == "out" or run.phase == "in" then
			if run.tick >= 0.5 then
				run.tick = 0
				Apply(run.phase)
			end
			if run.clock < SHOW then return end
			ReadBack(run.phase)
			Shot(run.phase == "out" and "1 out of a fight" or "2 in a fight")
			Judge(run.phase)
			if run.phase == "in" then
				run.phase = "done" -- (judged once: the ticks till the end must not again)
				return C_Timer.After(0.5, function()
					if not run then return end
					End("done")
					KitBox("Durations run done", "/reload, then say check log", 0.3, 1, 0.3)
					C_Timer.After(15, function() if not run then KitBoxHide() end end)
				end)
			end
			for _, f in pairs(run.icons) do f:Hide() end
			run.phase, run.clock = "wantFight", 0
			C_Timer.After(0.5, function()
				if run then Box("Durations 2/2: in a fight", "START A FIGHT and let your pet tank it") end
			end)
		elseif run.phase == "wantFight" then
			if not InCombatLockdown() then run.clock = 0 return end
			if run.clock < 1 then return end
			-- (The same icon as before the fight: kept.)
			Write("in the fight")
			run.phase, run.clock, run.tick = "in", 0, 1
			Box("Durations 2/2: in a fight", "hands off: the three test icons again")
		end
	end
	function ns.ShoulderDurations()
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder durations: stopped")
		end
		if InCombatLockdown() then return ns.Print("shoulder durations: out of combat, please") end
		ns.db.shoulderDurations = {}
		run = { frame = CreateFrame("Frame"), began = GetTime(), clock = 0, tick = 0, verdicts = {}, phase = "pick",
			results = { out = {}, ["in"] = {} } }
		run.icons = { A = MakeIcon("A", -80), B = MakeIcon("B", 0), C = MakeIcon("C", 80) }
		Write(("start | %s | %s"):format(ns.isRetail and "retail" or "Forever", Who()))
		run.frame:SetScript("OnUpdate", Tick)
		Box("Durations", "looking for a buff with a timer on you (cast one if you have none)")
		ns.Print("shoulder durations: follow the box, a fight at the end; type it again to stop")
	end
end

-- partyself: selecting yourself in the party or raid frames clears your
-- target instead, as Keep the shoulder when selecting yourself does for your
-- player frame (2026-11-20). Built from this probe's first run (retail
-- follower dungeon: a click on you cleared your target in a fight, no frame
-- changed who it shows): it now tests the real option, on for the run and
-- put back after; the option sets the frame up itself (ShoulderCam.lua's
-- SyncParty). The game's compact frames can't change who they show in a fight (that's protected: it waits for the fight's end), so the
-- frame showing you is found out of fights and its left-click set to clear
-- your target, the way click-cast addons set up unit frames (its attributes:
-- *type1 macro, *macrotext1 /cleartarget). One run, in a group, out of a fight
-- to start:
--   scan:   every party and raid frame shown, its unit, whether it's you, and
--           the game's settings that decide whether you're in them;
--   self:   an NPC targeted, you left-click yourself in the frames: target
--           cleared, not you;
--   other:  you left-click someone else in them: they're targeted, as ever;
--   menu:   you right-click yourself: your menu, not targeted;
--   fight:  in a fight, you left-click yourself: cleared; any frame changing
--           who it shows mid-fight is logged (it shouldn't).
-- The frame's own attributes are put back at the end (after the fight, if in
-- one). Into db.shoulderPartySelf.
do
	local run
	Running.partyself = function() return run ~= nil end
	local function Write(text)
		ToKit(text)
		local lines = ns.db.shoulderPartySelf
		-- (A line made of a secret value (a name in a fight) is secret too: it
		-- saved as nil, the retail partyself run 2026-11-20.)
		if issecretvalue and issecretvalue(text) then text = "(a line with a secret value in it)" end
		if #lines < 4000 then lines[#lines + 1] = ("%.2f %s"):format(GetTime() - run.began, text) end
	end
	local function Self() return UnitExists("target") and ns.Flag(UnitIsUnit("target", "player")) end
	-- (No names: in an instance they can be secret, and a verdict made of one
	-- can't be read back; the second retail run's menu verdict was lost so.)
	local function TargetText()
		return Self() and "you" or UnitExists("target") and "someone else" or "none"
	end
	local function Box(head, line) KitBox(head, line, 1, 0.82, 0) end
	local function Verdict(text)
		-- (Never a secret value in the list: joined at the end, it errored.)
		if issecretvalue and issecretvalue(text) then text = "(a verdict with a secret value in it)" end
		run.verdicts[#run.verdicts + 1] = text
		Write(text)
	end
	local function MenuOpen()
		local ok, open = pcall(function()
			local manager = _G.Menu and _G.Menu.GetManager and _G.Menu.GetManager()
			if manager and manager.GetOpenMenu then return manager:GetOpenMenu() ~= nil end
			local list = _G.DropDownList1
			return type(list) == "table" and list:IsShown() or false
		end)
		return ok and Text(open) or "unknown"
	end
	-- (Every party and raid frame there could be: the raid-style party frames,
	-- the raid frames ungrouped and by group, the old-style party frames.)
	local function Candidates()
		local list = {}
		for i = 1, 5 do list[#list + 1] = _G["CompactPartyFrameMember" .. i] end
		for i = 1, 40 do list[#list + 1] = _G["CompactRaidFrame" .. i] end
		for g = 1, 8 do
			for m = 1, 5 do list[#list + 1] = _G["CompactRaidGroup" .. g .. "Member" .. m] end
		end
		local party = _G.PartyFrame
		for i = 1, 4 do
			local member = type(party) == "table" and party["MemberFrame" .. i]
			list[#list + 1] = member or nil
		end
		return list
	end
	local function UnitOf(frame)
		local ok, unit = pcall(frame.GetAttribute, frame, "unit")
		unit = ok and unit or frame.unit or frame.displayedUnit
		return type(unit) == "string" and unit or nil
	end
	local function NameOf(frame)
		local ok, name = pcall(frame.GetDebugName, frame)
		return ok and Text(name) or Text(frame.GetName and frame:GetName())
	end
	-- (The frames shown now: name, unit, you or not.)
	local function Scan(label)
		local shown, mine = {}, nil
		for _, frame in ipairs(Candidates()) do
			if type(frame) == "table" and frame.IsVisible then
				local ok, visible = pcall(frame.IsVisible, frame)
				if ok and visible == true then
					local unit = UnitOf(frame)
					local isMe = unit and ns.Flag(UnitIsUnit(unit, "player")) and true or false
					shown[#shown + 1] = ("%s=%s%s"):format(NameOf(frame), Text(unit), isMe and " (you)" or "")
					if isMe and not mine then mine = frame end
				end
			end
		end
		Write(("%s: %d shown: %s"):format(label, #shown, #shown > 0 and table.concat(shown, ", ") or "none"))
		return mine, shown
	end
	local KEYS = { "*type1", "*macrotext1", "type1", "macrotext1" }
	-- (The frame's click setup now, for the log.)
	local function Setup(frame)
		local said = {}
		for _, key in ipairs(KEYS) do said[#said + 1] = key .. " " .. Text(frame:GetAttribute(key)) end
		return table.concat(said, ", ")
	end
	local function Covered(name)
		for _, each in ipairs(ns.ShoulderSelfPartyFrames and ns.ShoulderSelfPartyFrames() or {}) do
			if each == name then return true end
		end
		return false
	end
	local function End(why)
		if not run then return end
		run.frame:SetScript("OnUpdate", nil)
		run.frame:UnregisterAllEvents()
		-- (Your option back; the option puts the frame back itself, after the
		-- fight if in one.)
		ns.db.shoulderCamFakeSelf = run.yours
		Write(("end: %s, your option back to %s"):format(why, Text(run.yours)))
		Write("verdicts: " .. ns.ShoulderTestJoin(run.verdicts))
		Log(("partyself: %s, %d lines in db.shoulderPartySelf"):format(why, #ns.db.shoulderPartySelf))
		run = nil
	end
	local function Done(line)
		End("done")
		KitBox("Party self run done", line or "/reload, then say check log", 0.3, 1, 0.3)
		C_Timer.After(15, function() if not run then KitBoxHide() end end)
	end
	-- (A click on any party or raid frame, which and how: hooked once each, out of fights.)
	local hooked = {}
	local function HookClicks()
		for _, frame in ipairs(Candidates()) do
			if type(frame) == "table" and frame.HookScript and not hooked[frame] then
				hooked[frame] = true
				pcall(frame.HookScript, frame, "OnClick", function(self, button)
					if run and run.OnClick then run.OnClick(self, button) end
				end)
			end
		end
	end
	local STEPS = {
		{ "self", "LEFT-CLICK YOURSELF in the party or raid frames", "LeftButton", true },
		{ "other", "LEFT-CLICK SOMEONE ELSE in the party or raid frames", "LeftButton", false },
		{ "menu", "RIGHT-CLICK YOURSELF in the party or raid frames (then Esc)", "RightButton", true },
		{ "fight", "IN THE FIGHT: LEFT-CLICK YOURSELF in the party or raid frames", "LeftButton", true },
	}
	local Next
	local function Tick(_, elapsed)
		run.clock = run.clock + elapsed
		-- (In a fight: any frame whose unit changes is logged; it shouldn't.)
		if InCombatLockdown() then
			run.watch = run.watch or {}
			for _, frame in ipairs(Candidates()) do
				if type(frame) == "table" and frame.GetAttribute then
					local unit = UnitOf(frame)
					if run.watch[frame] ~= nil and run.watch[frame] ~= (unit or false) then
						Write(("in the fight, %s now shows %s (was %s)"):format(NameOf(frame), Text(unit), Text(run.watch[frame])))
						run.moved = true
					end
					run.watch[frame] = unit or false
				end
			end
		else
			run.watch = nil
		end
		local step = STEPS[run.at]
		if run.phase == "arming" then
			if not Covered(run.mine) and run.clock < 5 then return end
			Verdict(("armed %s: the option set up %s (%s)"):format(Covered(run.mine) and "PASS" or "FAIL", run.mine,
				Setup(_G[run.mine] or {})))
			if not Covered(run.mine) then return Done() end
			return Next()
		elseif run.phase == "wantTarget" then
			if not (UnitExists("target") and not Self()) then run.clock = 0 return end
			if run.clock < 1 then return end
			run.phase, run.clock, run.click = "wantClick", 0, nil
			run.before = UnitName("target")
			run.OnClick = function(frame, button)
				if run.click or button ~= step[3] then return end
				local unit = UnitOf(frame)
				run.click = { at = run.clock, frame = NameOf(frame), unit = unit,
					isMe = unit and ns.Flag(UnitIsUnit(unit, "player")) and true or false }
				Write(("%s: click %s on %s (%s%s), target before: someone else"):format(step[1], button, run.click.frame,
					Text(unit), run.click.isMe and ", you" or ""))
			end
			Box(("Party self %d/%d: %s"):format(run.at, #STEPS, step[1]), step[2])
		elseif run.phase == "wantClick" then
			if not run.click then
				if step[4] and Self() then run.click = { at = run.clock, frame = "?", isMe = true, game = true } end
				return
			end
			if run.clock - run.click.at < 1.2 then return end
			run.OnClick = nil
			local c, you = run.click, Self()
			local verdict
			if step[1] == "other" then
				verdict = (not c.isMe and UnitExists("target") and not you) and "PASS" or "FAIL"
				verdict = ("%s: target %s (clicked %s)"):format(verdict, TargetText(), Text(c.unit))
			elseif step[1] == "menu" then
				local open = MenuOpen()
				verdict = ("%s: menu open %s, target %s"):format((open == "true" and not you) and "PASS" or "FAIL", open,
					TargetText())
			else
				local stand = ns.ShoulderSelfTargetFrame and ns.ShoulderSelfTargetFrame()
				local up = stand and stand:IsShown() and true or false
				verdict = ("%s: target %s, the target frame of you up %s (clicked %s%s)"):format(
					(c.isMe and not UnitExists("target") and up) and "PASS"
					or (not c.isMe and "UNSURE: that wasn't you") or "FAIL", TargetText(), Text(up), Text(c.unit),
					step[1] == "fight" and (", in a fight " .. Text(InCombatLockdown())) or "")
			end
			Verdict(step[1] .. " " .. verdict)
			run.phase = "between"
			C_Timer.After(0.8, function() if run then Next() end end)
		elseif run.phase == "wantFight" then
			if not InCombatLockdown() then
				if run.clock > 90 then
					Verdict("fight SKIPPED (no fight within 90 s)")
					return Done()
				end
				return
			end
			if run.clock < 1 then return end
			run.phase, run.clock = "wantTarget", 0
			Box(("Party self %d/%d: %s"):format(run.at, #STEPS, step[1]), "TARGET THE MOB you're fighting (Tab)")
		end
	end
	function Next()
		run.at, run.clock = run.at + 1, 0
		local step = STEPS[run.at]
		if not step then
			if run.moved == nil then Verdict("frames in the fight PASS: none changed who it shows")
			else Verdict("frames in the fight FAIL: one changed who it shows mid-fight (see above)") end
			return Done()
		end
		if step[1] == "fight" then
			run.phase = "wantFight"
			Box(("Party self %d/%d: a fight"):format(run.at, #STEPS), "START A FIGHT (let your pet or the group tank)")
			return
		end
		run.phase = "wantTarget"
		Box(("Party self %d/%d: %s"):format(run.at, #STEPS, step[1]), "TARGET ANY NPC OR CREATURE (Tab or click it)")
	end
	function ns.ShoulderPartySelf()
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder partyself: stopped")
		end
		if InCombatLockdown() then return ns.Print("shoulder partyself: out of combat, please") end
		ns.db.shoulderPartySelf = {}
		run = { frame = CreateFrame("Frame"), began = GetTime(), clock = 0, verdicts = {}, at = 0 }
		Write(("start | %s | %s | in a group %s, in a raid %s | raid-style party frames %s, show yourself in them %s"):format(
			ns.isRetail and "retail" or "Forever", Who(), Text(IsInGroup and IsInGroup()), Text(IsInRaid and IsInRaid()),
			Text(GetCVar("useCompactPartyFrames")), Text(GetCVar("raidOptionShowSelf") or GetCVar("raidFramesDisplayPlayer"))))
		local mine = Scan("frames")
		if not mine then
			Verdict("scan UNSURE: no party or raid frame shows you (in a group? raid-style party frames on, showing yourself?)")
			return Done("No frame of you: see the log. /reload, then say check log")
		end
		Verdict(("scan PASS: you're %s (%s)"):format(NameOf(mine), Text(UnitOf(mine))))
		HookClicks()
		-- (The real option, on for the run.)
		run.yours, run.mine = ns.db.shoulderCamFakeSelf, NameOf(mine)
		ns.db.shoulderCamFakeSelf = true
		Write(("before: %s (%s)"):format(run.mine, Setup(mine)))
		run.phase = "arming"
		run.frame:RegisterEvent("PLAYER_TARGET_CHANGED")
		run.frame:SetScript("OnEvent", function()
			if run then Write(("target changed: %s; in a fight %s"):format(TargetText(), Text(InCombatLockdown()))) end
		end)
		run.frame:SetScript("OnUpdate", Tick)
		Box("Party self", "hands off, turning the option on")
		ns.Print("shoulder partyself: follow the box, a fight at the end; type it again to stop")
	end
end

-- selfwhere: why, turned on with no /reload, Keep the shoulder when selecting
-- yourself sometimes leaves its button off your player frame (user
-- 2026-11-20: ticked at 15:17:48 with Settings open, six clicks on the frame
-- selected you, fine after a /reload; the log had the button and the frame's
-- reported place both at 901,295 while the screenshot drew the frame at the
-- bottom left). One run: the option turned off, then on again as ticking it
-- does (no reload), then three left-clicks on your player frame where you see
-- it, an NPC targeted before each. At each click: the mouse's place, what's
-- under it, the frame's reported place, its art's (what's drawn), our
-- button's, whether the mouse is over each by the game's own test, the
-- frame's anchor, scale, alpha, CineMode's shrink and park, Frames follow you;
-- then whether you were selected. The frame's reported place is also logged
-- each time it changes. Run it once before a /reload, once after: what
-- differs names the cause. Then the right-click on the target frame of you
-- (user 2026-11-20: a right-click there opened your menu): you select
-- yourself, the stand-in comes up, you right-click it; what's under the
-- mouse, which frame shows (ours or the game's), your target, the camera's
-- offset and whether a menu opened are logged. It should give your menu, as
-- the game's frame of you does (its own secure button), with you not targeted
-- and the camera kept. Into db.shoulderSelfWhere; your option put back.
do
	local CLICKS = 3
	local menuHooked
	local run
	Running.selfwhere = function() return run ~= nil end
	local function Write(text)
		ToKit(text)
		local lines = ns.db.shoulderSelfWhere
		-- (A line made of a secret value (a name in a fight) is secret too: it
		-- saved as nil, the retail partyself run 2026-11-20.)
		if issecretvalue and issecretvalue(text) then text = "(a line with a secret value in it)" end
		if #lines < 4000 then lines[#lines + 1] = ("%.2f %s"):format(GetTime() - run.began, text) end
	end
	local function Self() return UnitExists("target") and ns.Flag(UnitIsUnit("target", "player")) end
	local function Other() return UnitExists("target") and not Self() end
	local function Box(head, line) KitBox(head, line, 1, 0.82, 0) end
	-- (A region's place in UIParent units: left, bottom, width, height; or nil.)
	local function Place(region)
		if type(region) ~= "table" or not region.GetLeft then return nil end
		local ok, l, b, w, h = pcall(function() return region:GetLeft(), region:GetBottom(), region:GetWidth(), region:GetHeight() end)
		if not (ok and l and b) then return nil end
		local scale = region:GetEffectiveScale() / UIParent:GetEffectiveScale()
		return { l * scale, b * scale, w * scale, h * scale }
	end
	local function Show(p) return p and ("%.0f,%.0f %.0fx%.0f"):format(p[1], p[2], p[3], p[4]) or "none" end
	local function Inside(p, x, y) return p and x >= p[1] and x <= p[1] + p[3] and y >= p[2] and y <= p[2] + p[4] or false end
	local function Under()
		local names = {}
		local foci = GetMouseFoci and GetMouseFoci()
		if type(foci) ~= "table" or foci.GetObjectType then foci = { foci } end
		for _, frame in ipairs(foci) do
			names[#names + 1] = Text(frame.GetDebugName and frame:GetDebugName() or frame.GetName and frame:GetName())
		end
		return #names > 0 and table.concat(names, ", ") or "the world"
	end
	local function Art(frame)
		local holder = type(frame) == "table" and frame.PlayerFrameContainer
		return type(holder) == "table" and holder.FrameTexture or nil
	end
	local function Entry(frame)
		for _, each in ipairs(type(ns.managed) == "table" and ns.managed or {}) do
			if each.frame == frame then return each end
		end
	end
	-- (Everything about where your player frame is, and our button.)
	local function State()
		local frame, state = _G.PlayerFrame, ns.ShoulderFakeSelfState and ns.ShoulderFakeSelfState() or {}
		local point, rel, relPoint, x, y = frame:GetPoint(1)
		local entry = Entry(frame)
		local debug = ns.GetShoulderCamDebug and ns.GetShoulderCamDebug() or {}
		return ("frame %s (art %s), anchor %s %s %s %.1f %.1f, scale %.2f, alpha %.2f, shown %s; fade entry: alpha %s,"
			.. " shrunk %s, parked %s, saved %s; follow %s shift %s, followed %s; our button %s (%s, want %s)"):format(
			Show(Place(frame)), Show(Place(Art(frame))), Text(point),
			Text(type(rel) == "table" and rel.GetName and rel:GetName() or rel), Text(relPoint), tonumber(x) or 0,
			tonumber(y) or 0, frame:GetScale(), frame:GetAlpha(), Text(frame:IsShown()),
			Text(entry and entry.alpha), Text(entry and entry.shrunk), Text(entry and entry.parkedFullSize),
			Text(entry and entry.savedRect and entry.savedRect[1] and ("%.0f,%.0f"):format(entry.savedRect[1], entry.savedRect[2])),
			Text(debug.follow), Text(debug.followShift and ("%.1f"):format(debug.followShift)), Text(debug.followed),
			Show(Place(state.button)), Text(state.rect), Text(state.want))
	end
	local function End(why)
		if not run then return end
		run.frame:SetScript("OnUpdate", nil)
		run.frame:UnregisterAllEvents()
		ns.db.shoulderCamFakeSelf = run.yours
		Write(("end: %s, your option back to %s"):format(why, Text(run.yours)))
		Write("verdicts: " .. ns.ShoulderTestJoin(run.verdicts))
		Log(("selfwhere: %s, %d lines in db.shoulderSelfWhere"):format(why, #ns.db.shoulderSelfWhere))
		run = nil
	end
	-- (The game's right-click menu open now: whichever of these the client has.)
	local function MenuOpen()
		local ok, open = pcall(function()
			local manager = _G.Menu and _G.Menu.GetManager and _G.Menu.GetManager()
			if manager and manager.GetOpenMenu then return manager:GetOpenMenu() ~= nil end
			local list = _G.DropDownList1
			return type(list) == "table" and list:IsShown() or false
		end)
		return ok and Text(open) or "unknown"
	end
	local function Stand() return ns.ShoulderSelfTargetFrame and ns.ShoulderSelfTargetFrame() end
	local function Offset() return tonumber(GetCVar(SHOULDER)) or 0 end
	local function OnRightClick()
		local stand, real = Stand(), _G.TargetFrame
		local standUp = stand and stand:IsShown() and true or false
		local realUp = type(real) == "table" and real:IsVisible() and true or false
		local menu = ns.ShoulderSelfTargetMenu and ns.ShoulderSelfTargetMenu()
		local menuUp = menu and menu:IsVisible() and true or false
		run.right = { at = run.clock, standUp = standUp, offset = Offset(),
			overStand = standUp and ns.Flag(stand:IsMouseOver()) or false,
			overReal = realUp and ns.Flag(real:IsMouseOver()) or false,
			overMenu = menuUp and ns.Flag(menu:IsMouseOver()) or false }
		Write(("right-click: under the mouse %s; stand-in up %s (mouse over it %s), its menu button up %s (mouse over"
			.. " it %s, at %s), the game's target frame shown %s (mouse over it %s), target %s, offset %.2f, menu open %s"):format(
			Under(), Text(standUp), Text(run.right.overStand), Text(menuUp), Text(run.right.overMenu),
			Show(Place(menu)), Text(realUp), Text(run.right.overReal),
			Self() and "you" or UnitExists("target") and Text(UnitName("target")) or "none", run.right.offset, MenuOpen()))
	end
	local function OnMouseDown(button)
		if run and run.phase == "wantRight" and button == "RightButton" and not run.right then
			local stand = Stand()
			if not (stand and stand:IsShown()) then
				Write(("right-click with the stand-in down (target %s): not counted; under the mouse %s"):format(
					Self() and "you" or UnitExists("target") and Text(UnitName("target")) or "none", Under()))
				return
			end
			return OnRightClick()
		end
		if not (run and run.phase == "wantClick" and button == "LeftButton") or run.click then return end
		local scale = UIParent:GetEffectiveScale()
		local x, y = GetCursorPosition()
		x, y = x / scale, y / scale
		local frame = _G.PlayerFrame
		local state = ns.ShoulderFakeSelfState and ns.ShoulderFakeSelfState() or {}
		local framePlace, artPlace, ourPlace = Place(frame), Place(Art(frame)), Place(state.button)
		run.click = { at = run.clock, inFrame = Inside(framePlace, x, y), inArt = Inside(artPlace, x, y),
			inOurs = Inside(ourPlace, x, y), overFrame = ns.Flag(frame:IsMouseOver()),
			overOurs = state.button and ns.Flag(state.button:IsMouseOver()) or false }
		Write(("click %d: mouse %.0f,%.0f, under it %s; inside the frame's place %s, its art's %s, our button's %s;"
			.. " the game says over the frame %s, over our button %s"):format(run.n, x, y, Under(),
			Text(run.click.inFrame), Text(run.click.inArt), Text(run.click.inOurs), Text(run.click.overFrame),
			Text(run.click.overOurs)))
		Write(("click %d: %s"):format(run.n, State()))
	end
	local function Tick(_, elapsed)
		run.clock = run.clock + elapsed
		-- (The frame's reported place, each time it changes.)
		local now = Show(Place(_G.PlayerFrame)) .. " / ours " .. Show(Place((ns.ShoulderFakeSelfState
			and ns.ShoulderFakeSelfState() or {}).button))
		if now ~= run.lastPlace then
			run.lastPlace = now
			Write("places now: frame " .. now)
		end
		if run.phase == "off" then
			if run.clock < 1 then return end
			ns.db.shoulderCamFakeSelf = true
			Write("option on again (no reload)")
			run.phase, run.clock = "arming", 0
		elseif run.phase == "arming" then
			if run.clock < 1.5 then return end
			Write("armed: " .. State())
			run.phase, run.clock = "wantOther", 0
			Box(("Self where %d/%d"):format(run.n, CLICKS), "TARGET ANY NPC OR CREATURE (Tab or click it)")
		elseif run.phase == "wantOther" then
			if not Other() then run.clock = 0 return end
			if run.clock < 1 then return end
			run.phase, run.clock, run.click = "wantClick", 0, nil
			Write(("click %d: asking, target %s"):format(run.n, Text(UnitName("target"))))
			Box(("Self where %d/%d"):format(run.n, CLICKS), "LEFT-CLICK YOUR PLAYER FRAME, where you see it")
		elseif run.phase == "wantClick" then
			if not run.click then return end
			if run.clock - run.click.at < 1.2 then return end
			local you, cleared = Self(), not UnitExists("target")
			local c = run.click
			local why = c.overFrame and not c.inFrame and "the frame's drawn away from its reported place"
				or c.inOurs and not c.overOurs and "the mouse was in our button's place but the game says not over it"
				or not c.inOurs and "our button isn't where you clicked" or "-"
			run.verdicts[#run.verdicts + 1] = ("click %d %s (%s)"):format(run.n, you and "FAIL: you" or cleared
				and "PASS: cleared" or "?: target kept", why)
			Write(run.verdicts[#run.verdicts])
			run.n = run.n + 1
			if run.n > CLICKS then
				run.phase, run.clock, run.right = "wantStand", 0, nil
				Box("Self where: right-click", "PRESS YOUR TARGET SELF KEY, or LEFT-CLICK YOUR PLAYER FRAME")
				return
			end
			run.phase, run.clock = "wantOther", 0
			Box(("Self where %d/%d"):format(run.n, CLICKS), "TARGET ANY NPC OR CREATURE (Tab or click it)")
		elseif run.phase == "wantStand" then
			local stand = Stand()
			if Self() then
				run.verdicts[#run.verdicts + 1] = "select FAIL: you got targeted (no stand-in)"
				Write(run.verdicts[#run.verdicts] .. ": " .. State())
				End("done")
				KitBox("Self where run done", "CLEAR YOUR TARGET (Esc), /reload, then say check log", 0.3, 1, 0.3)
				return
			end
			if not (stand and stand:IsShown()) then run.clock = 0 return end
			if run.clock < 1 then return end
			local p = Place(stand)
			local copies, game = 0, 0
			if ns.ShoulderSelfTargetAuras then copies, game = ns.ShoulderSelfTargetAuras() end
			copies, game = tonumber(copies) or 0, tonumber(game) or 0
			Write(("stand-in up at %s, offset %.2f; buffs: %d icons under it, %d shown by the game%s"):format(Show(p),
				Offset(), copies, game, InCombatLockdown() and " (in a fight)" or ""))
			if run.fight and not run.buffsSaid then
				run.buffsSaid = true
				run.verdicts[#run.verdicts + 1] = ("buffs in the fight %s: %d icons, %d shown by the game"):format(
					copies == game and "PASS" or "FAIL", copies, game)
			end
			run.phase, run.clock = "wantRight", 0
			Box("Self where: right-click", "RIGHT-CLICK THE TARGET FRAME OF YOU")
		elseif run.phase == "wantRight" then
			if not run.right then
				local stand = Stand()
				if not (stand and stand:IsShown()) then
					Write(("the stand-in went down before the right-click: target %s"):format(
						Self() and "you" or UnitExists("target") and Text(UnitName("target")) or "none"))
					run.phase, run.clock = "wantStand", 0
					Box("Self where", "SELECT YOURSELF AGAIN (key or click your frame), then RIGHT-CLICK the target frame of you")
				end
				return
			end
			if run.clock - run.right.at < 1.5 then return end
			local menu, you = MenuOpen(), Self()
			local r = run.right
			-- (Your menu, as the game's frame of you gives; you not targeted, the
			-- camera kept over your shoulder.)
			local kept = math.abs(Offset()) >= math.abs(r.offset) * 0.5
			local verdict = (menu == "true" and not you and kept) and "PASS: your menu, not targeted, camera kept"
				or ("FAIL:%s%s%s"):format(menu ~= "true" and " no menu" or "", you and " you got targeted" or "",
					kept and "" or " the camera came off your shoulder")
			local where = r.overMenu and "on its menu button" or r.overStand and "on the stand-in"
				or r.overReal and "on the game's target frame" or "off them all"
			run.verdicts[#run.verdicts + 1] = ("right-click %s (%s; stand-in was up %s; offset %.2f -> %.2f)"):format(
				verdict, where, Text(r.standUp), r.offset, Offset())
			Write(run.verdicts[#run.verdicts])
			-- (Fight mode: then selected again mid-fight: it stays up, as the
			-- game keeps you targeted.)
			if run.fight then
				run.phase, run.clock = "wantAgain", 0
				run.selectsAt = ns.ShoulderSelfTargetSelects and ns.ShoulderSelfTargetSelects() or 0
				Box("Self where: in the fight", "CLOSE THE MENU (Esc), then SELECT YOURSELF TWICE MORE (key or click your frame)")
				return
			end
			End("done")
			KitBox("Self where run done", "CLOSE ANY MENU (Esc), /reload, then say check log", 0.3, 1, 0.3)
			C_Timer.After(15, function() if not run then KitBoxHide() end end)
		elseif run.phase == "wantFight" then
			if not InCombatLockdown() then run.clock = 0 return end
			if run.clock < 1 then return end
			Write("in the fight: " .. State())
			run.phase, run.clock = "wantStand", 0
			Box("Self where: in the fight", "PRESS YOUR TARGET SELF KEY, or LEFT-CLICK YOUR PLAYER FRAME")
		elseif run.phase == "wantAgain" then
			local stand = Stand()
			local menu = ns.ShoulderSelfTargetMenu and ns.ShoulderSelfTargetMenu()
			local selects = (ns.ShoulderSelfTargetSelects and ns.ShoulderSelfTargetSelects() or 0) - (run.selectsAt or 0)
			if selects < 2 then return end
			if not run.againAt then run.againAt = run.clock end
			if run.clock - run.againAt < 1 then return end
			local standUp = stand and stand:IsShown() or false
			local menuUp = menu and menu:IsShown() or false
			local fighting = InCombatLockdown() and true or false
			run.verdicts[#run.verdicts + 1] = ("selected again %s (stand-in %s, its menu button %s, after %d selects; in the fight %s)"):format(
				(standUp and menuUp) and "PASS" or "FAIL", standUp and "up" or "DOWN", menuUp and "up" or "AWAY", selects, Text(fighting))
			Write(run.verdicts[#run.verdicts])
			End("done")
			KitBox("Self where run done", "/reload, then say check log", 0.3, 1, 0.3)
			C_Timer.After(15, function() if not run then KitBoxHide() end end)
		end
	end
	-- mode: "fight" for the right-click in a fight (selfwhere fight): no
	-- turning the option off and on (not allowed in fights), no left-clicks;
	-- you start a fight, select yourself, right-click, select yourself again.
	function ns.ShoulderSelfWhere(mode)
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder selfwhere: stopped")
		end
		if InCombatLockdown() then return ns.Print("shoulder selfwhere: out of combat, please") end
		if not ns.Setting("shoulderCam") then return ns.Print("shoulder selfwhere: turn on the Shoulder Cam first") end
		ns.db.shoulderSelfWhere = {}
		run = { frame = CreateFrame("Frame"), began = GetTime(), clock = 0, verdicts = {}, phase = "off", n = 1,
			yours = ns.db.shoulderCamFakeSelf, fight = mode == "fight" }
		Write(("start | %s | %s | your option %s | CineMode %s | Settings open %s"):format(
			ns.isRetail and "retail" or "Forever", Who(), Text(run.yours), Text(ns.lastCinematic and true or false),
			Text(type(_G.SettingsPanel) == "table" and _G.SettingsPanel:IsShown())))
		Write("before: " .. State())
		if run.fight then
			ns.db.shoulderCamFakeSelf = true
			run.phase = "wantFight"
			Write("fight mode: the option on, waiting for a fight")
		else
			ns.db.shoulderCamFakeSelf = false
			Write("option off")
		end
		run.frame:RegisterEvent("GLOBAL_MOUSE_DOWN")
		run.frame:RegisterEvent("PLAYER_TARGET_CHANGED")
		run.frame:SetScript("OnEvent", function(_, event, button)
			if event == "PLAYER_TARGET_CHANGED" then
				-- (Who's targeted now, and whether the mouse was on something: a
				-- fight's mob can be targeted for you, the first fight run.)
				if run then Write(("target changed: %s; in a fight %s, under the mouse %s"):format(
					Self() and "you" or UnitExists("target") and Text(UnitName("target")) or "none",
					Text(InCombatLockdown()), Under())) end
				return
			end
			OnMouseDown(button)
		end)
		run.frame:SetScript("OnUpdate", Tick)
		-- (Whether the menu button's click ran at all: the first run's right-click
		-- was on it and opened no menu.)
		local menu = ns.ShoulderSelfTargetMenu and ns.ShoulderSelfTargetMenu()
		if menu and not menuHooked then
			menuHooked = true
			menu:HookScript("OnClick", function(_, button, down)
				if run then Write(("menu button's click ran: %s %s, menu open %s"):format(Text(button),
					down and "down" or "up", MenuOpen())) end
			end)
		end
		if run.fight then
			Box("Self where: fight", "START A FIGHT (attack a mob or a training dummy)")
			ns.Print("shoulder selfwhere fight: follow the box; type it again to stop")
			return
		end
		Box("Self where", "hands off: turning the option off and on again")
		ns.Print("shoulder selfwhere: follow the box, three clicks then a right-click; type it again to stop")
	end
end

-- selfframe: the stand-in target frame (Keep the shoulder when selecting
-- yourself, ShoulderCam.lua), the option on for the run and put back after:
--   up:    a mob targeted, you select yourself: your target cleared, the
--          stand-in up with your name and level (screenshot);
--   real:  the option off for a moment, you target yourself for real: the
--          game's own frame of you (screenshot), its art's place and size
--          against the stand-in's (within 2 px: PASS); then part by part with
--          Preview Match's reader and comparer (ns.UnitMatchRead/Compare,
--          Dev/PreviewMatchUnits.lua: art, portrait, bars, name, level), and
--          the two it doesn't read: the name strip's color, and the first
--          buff icon's place, size and border (from the art's top-left);
--   down:  the option back on, a mob targeted: the stand-in's down;
--   fight: (one test for both, user 2026-11-20) you start a fight (a pet
--          tanking: a mob hitting you makes the game target it), select
--          yourself: the stand-in up mid-fight, as many buff and debuff icons
--          under it as the game shows (screenshot); you right-click it: your
--          menu, not targeted, the camera kept; you select yourself again: it
--          and its menu button away, still mid-fight. A mob targeted before
--          the right-click (the stand-in down): asked again;
--   esc:   still in the fight, you select yourself and press Esc: the
--          stand-in and its menu button away, as Esc clears the game's target
--          of you (whether the game's own Esc menu opened is logged).
-- Every target change is logged. Into db.shoulderSelfFrame.
do
	local run, menuHooked
	Running.selfframe = function() return run ~= nil end
	local function Write(text)
		ToKit(text)
		local lines = ns.db.shoulderSelfFrame
		-- (A line made of a secret value (a name in a fight) is secret too: it
		-- saved as nil, the retail partyself run 2026-11-20.)
		if issecretvalue and issecretvalue(text) then text = "(a line with a secret value in it)" end
		if #lines < 4000 then lines[#lines + 1] = ("%.2f %s"):format(GetTime() - run.began, text) end
	end
	local function Self() return UnitExists("target") and ns.Flag(UnitIsUnit("target", "player")) end
	local function Other() return UnitExists("target") and not Self() end
	local function Box(head, line) KitBox(head, line, 1, 0.82, 0) end
	local function Verdict(text)
		-- (Never a secret value in the list: joined at the end, it errored.)
		if issecretvalue and issecretvalue(text) then text = "(a verdict with a secret value in it)" end
		run.verdicts[#run.verdicts + 1] = text
		Write(text)
	end
	local function Shot(what)
		KitBoxHide()
		C_Timer.After(0.1, function()
			local ok = pcall(function() Screenshot() end)
			if run then Write(("screenshot %s at %s: %s"):format(what, date("%m%d%y_%H%M%S"), ok and "taken" or "failed")) end
		end)
	end
	-- (A region's screen rect, in pixels of the UI: left, top, width, height.)
	local function Screen(region)
		if not (region and region.GetLeft and region:GetLeft()) then return nil end
		local scale = region:GetEffectiveScale()
		return region:GetLeft() * scale, region:GetTop() * scale, region:GetWidth() * scale, region:GetHeight() * scale
	end
	-- (Your theme back, where the run put one on: out of a fight only, a theme
	-- can't move frames in one.)
	local function ThemeBack(kept)
		if not (kept and ns.RestoreStyleSnapshot) then return end
		local function Put()
			ns.RestoreStyleSnapshot(kept)
			Log("selfframe: your theme back to " .. Text(kept.styleTheme))
		end
		if not InCombatLockdown() then return Put() end
		local wait = CreateFrame("Frame")
		wait:RegisterEvent("PLAYER_REGEN_ENABLED")
		wait:SetScript("OnEvent", function(self)
			self:UnregisterAllEvents()
			Put()
		end)
	end
	local function End(why)
		if not run then return end
		run.frame:SetScript("OnUpdate", nil)
		run.frame:UnregisterAllEvents()
		ns.db.shoulderCamFakeSelf = run.yours
		Write(("end: %s, your option back to %s%s"):format(why, Text(run.yours),
			run.themeKept and (", your theme back to " .. Text(run.themeKept.styleTheme) .. " once out of the fight") or ""))
		ThemeBack(run.themeKept)
		Write("verdicts: " .. ns.ShoulderTestJoin(run.verdicts))
		Log(("selfframe: %s, %d lines in db.shoulderSelfFrame"):format(why, #ns.db.shoulderSelfFrame))
		run = nil
	end
	-- (The game's right-click menu open now: whichever of these the client has.)
	local function MenuOpen()
		local ok, open = pcall(function()
			local manager = _G.Menu and _G.Menu.GetManager and _G.Menu.GetManager()
			if manager and manager.GetOpenMenu then return manager:GetOpenMenu() ~= nil end
			local list = _G.DropDownList1
			return type(list) == "table" and list:IsShown() or false
		end)
		return ok and Text(open) or "unknown"
	end
	local function Offset() return tonumber(GetCVar(SHOULDER)) or 0 end
	-- (A plain number, or nil: secret, or not one.)
	local function Num(v)
		if issecretvalue and issecretvalue(v) then return nil end
		return type(v) == "number" and v or nil
	end
	-- (A region's place from an art's top-left, in screen pixels: x right, y
	-- down, w, h; nil if any of it can't be read.)
	local function From(region, art)
		local ok, l, t, w, h, al, at, s, as = pcall(function()
			return region:GetLeft(), region:GetTop(), region:GetWidth(), region:GetHeight(), art:GetLeft(), art:GetTop(),
				region:GetEffectiveScale(), art:GetEffectiveScale()
		end)
		if not ok then return nil end
		l, t, w, h, al, at, s, as = Num(l), Num(t), Num(w), Num(h), Num(al), Num(at), Num(s), Num(as)
		if not (l and t and w and h and al and at and s and as) then return nil end
		return { l * s - al * as, at * as - t * s, w * s, h * s }
	end
	local function Art(frame)
		local holder = type(frame) == "table" and type(frame.TargetFrameContainer) == "table" and frame.TargetFrameContainer
		return holder and holder.FrameTexture or nil
	end
	local function StripColor(frame)
		local content = type(frame) == "table" and type(frame.TargetFrameContent) == "table" and frame.TargetFrameContent
		local main = content and type(content.TargetFrameContentMain) == "table" and content.TargetFrameContentMain
		local strip = main and main.ReputationColor
		if type(strip) ~= "table" or not strip.GetVertexColor then return nil end
		local ok, r, g, b = pcall(strip.GetVertexColor, strip)
		r, g, b = ok and Num(r), ok and Num(g), ok and Num(b)
		return r and g and b and { r, g, b } or nil
	end
	-- (The top-left of a frame's shown aura icons (anything with an Icon
	-- texture): the game's in its aura pools, else among its children; ours
	-- are the stand-in's children.)
	local function FirstIcon(frame)
		local list = {}
		local function Add(button)
			local ok, shown = pcall(function() return button:IsVisible() end)
			if ok and shown == true and type(button.Icon) == "table" then list[#list + 1] = button end
		end
		local pools = type(frame) == "table" and frame.auraPools
		if type(pools) == "table" and pools.EnumerateActive then
			pcall(function() for button in pools:EnumerateActive() do Add(button) end end)
		end
		if #list == 0 and type(frame) == "table" and frame.GetChildren then
			for _, child in ipairs({ frame:GetChildren() }) do Add(child) end
		end
		local best, bl, bt
		for _, button in ipairs(list) do
			local ok, l, t = pcall(function() return button:GetLeft(), button:GetTop() end)
			l, t = ok and Num(l), ok and Num(t)
			if l and t and (not best or t > bt + 1 or (math.abs(t - bt) <= 1 and l < bl)) then best, bl, bt = button, l, t end
		end
		return best
	end
	local function Border(button)
		for _, key in ipairs({ "Border", "DebuffBorder" }) do
			local part = type(button) == "table" and button[key]
			if type(part) == "table" and part.IsShown then
				local ok, shown = pcall(part.IsShown, part)
				if ok and shown == true then return key end
			end
		end
		return "none"
	end
	-- (What the two match reads leave out, for one frame.)
	local function Extras(frame)
		local art = Art(frame)
		local icon = FirstIcon(frame)
		return { strip = StripColor(frame), icon = icon and art and From(icon, art) or nil,
			border = icon and Border(icon) or "no icon" }
	end
	local function ShowRect(p) return p and ("%.1f,%.1f %.1fx%.1f"):format(p[1], p[2], p[3], p[4]) or "unreadable" end
	-- (The mana bar, from the art's top-left: the bar, its fill, its mask; your
	-- mana now. The game's drew set in one run and full width the next: "mana
	-- frame looks off", user 2026-11-20.)
	local function PowerLine(frame)
		local art, bar = Art(frame), type(frame) == "table" and frame.manabar
		if not (art and type(bar) == "table") then return "no mana bar" end
		local ok, fill = pcall(bar.GetStatusBarTexture, bar)
		local mask = type(bar.ManaBarMask) == "table" and bar.ManaBarMask or nil
		local now, most = UnitPower("player"), UnitPowerMax("player")
		local function Plain(v) return Num(v) and ("%d"):format(v) or "secret" end
		return ("bar %s, fill %s, mask %s, mana %s of %s, Style unit frames %s"):format(ShowRect(From(bar, art)),
			ok and fill and ShowRect(From(fill, art)) or "none", mask and ShowRect(From(mask, art)) or "none",
			Plain(now), Plain(most), Text(ns.StyleOn and ns.StyleOn("ufStyle")))
	end
	local function ShowColor(c) return c and ("%.2f/%.2f/%.2f"):format(c[1], c[2], c[3]) or "unreadable" end
	local function TargetText()
		return Self() and "you" or UnitExists("target") and Text(UnitName("target")) or "none"
	end
	local function Buffs(label)
		if not ns.ShoulderSelfTargetAuras then return end
		local copies, game = ns.ShoulderSelfTargetAuras()
		copies, game = tonumber(copies) or 0, tonumber(game) or 0
		-- (And their time left: a swirl, or the countdown text where the game
		-- hides a buff's times, a buff gained in the fight.)
		local swirls, texts, none = 0, 0, 0
		if ns.ShoulderSelfTargetTimers then swirls, texts, none = ns.ShoulderSelfTargetTimers() end
		Verdict(("%s %s: %d icons under it, %d shown by the game; time left: %s swirls, %s plain (times hidden), %s with none"):format(
			label, copies == game and "PASS" or "FAIL", copies, game, Text(swirls), Text(texts), Text(none)))
	end
	-- (Its icons as the game's target frame draws them: the sweep reversed,
	-- a border on debuffs only, your auras' order, yours 21 and others' 17
	-- (out of fights, where whose can be read), no blank one. The parts
	-- probe's differences, fixed 2026-11-20.)
	local function BuffLook(label)
		if not ns.ShoulderSelfTargetAuraCopies then return Verdict(label .. " SKIPPED: no icon copies to read") end
		local copies, count = ns.ShoulderSelfTargetAuraCopies()
		local problems, sizes = {}, {}
		local last = {}
		local read = C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
		-- (Where it sorts by the game's rule: cast by you, could cast, then
		-- the order you got them; out of fights only, where that can be read.)
		local function Key(id)
			if not (read and Num(id)) or InCombatLockdown() then return nil end
			local ok, data = pcall(read, "player", id)
			if not (ok and type(data) == "table") then return nil end
			local source = data.sourceUnit
			if source ~= nil and (issecretvalue and issecretvalue(source)) then return nil end
			local byYou = source ~= nil and ns.Flag(UnitIsUnit("player", source)) or false
			return { byYou = byYou, canApply = data.canApplyAura == true, id = id }
		end
		local function Before(a, b)
			if a.byYou ~= b.byYou then return a.byYou end
			if a.canApply ~= b.canApply then return a.canApply end
			return a.id < b.id
		end
		for i = 1, count do
			local c = copies[i]
			local kind = c.harmful and "debuff" or "buff"
			local info = c.source and type(c.source.buttonInfo) == "table" and c.source.buttonInfo or {}
			if c.timer == "swirl" and c.Swirl.GetReverse and not c.Swirl:GetReverse() then
				problems[#problems + 1] = ("icon %d's sweep forward"):format(i)
			end
			if kind == "buff" and c.Border:IsShown() then problems[#problems + 1] = ("buff %d has a border"):format(i) end
			-- (A debuff's: the target frame's thin one where its type can be read,
			-- not the buff bar's squeezed, 2026-12-13.)
			if kind == "debuff" and c.Border:IsShown() and c.borderKind == nil and not InCombatLockdown() then
				problems[#problems + 1] = ("debuff %d has the buff bar's border"):format(i)
			end
			local okBlank, blank = pcall(function() return c.Icon:GetTexture() == nil end)
			if okBlank and blank then problems[#problems + 1] = ("icon %d blank"):format(i) end
			local key = Key(info.auraInstanceID)
			if key then
				if last[kind] and Before(key, last[kind]) then
					problems[#problems + 1] = ("%s %d out of the game's order"):format(kind, i)
				end
				last[kind] = key
			end
			local w = c:GetWidth()
			sizes[#sizes + 1] = Num(w) and ("%d"):format(math.floor(w + 0.5)) or "?"
			if read and Num(info.auraInstanceID) and not InCombatLockdown() then
				local ok, data = pcall(read, "player", info.auraInstanceID)
				-- (Big when you or your pet cast it, as the game's: by its caster.)
				local source = ok and type(data) == "table" and data.sourceUnit
				local yours
				if source == nil or source == false then
					yours = ok and type(data) == "table" and false or nil
				elseif not (issecretvalue and issecretvalue(source)) then
					local owns = UnitIsOwnerOrControllerOfUnit
					yours = ns.Flag(UnitIsUnit("player", source))
						or ns.Flag((owns or UnitIsUnit)(owns and "player" or "pet", source)) or false
				end
				if type(yours) == "boolean" and Num(w) and math.abs(w - (yours and 21 or 17)) > 0.5 then
					problems[#problems + 1] = ("icon %d is %s, not %d (%s)"):format(i, sizes[#sizes], yours and 21 or 17,
						yours and "yours" or "someone else's")
				end
			end
		end
		Verdict(("%s %s: %d icons, sizes %s%s"):format(label, #problems == 0 and "PASS" or "FAIL", count,
			table.concat(sizes, ","), #problems > 0 and (" | " .. table.concat(problems, "; ")) or ""))
	end
	-- (What a theme makes of the frame: its level ring's width and its bridge
	-- from the bars to the portrait; ours unlike the game's in the parts probe.)
	-- (Where its level ring sits on the portrait, and how far its level is
	-- from the ring's middle: ours went on the other corner, the level beside
	-- it, the 2026-11-21 run.)
	local function Badge(frame)
		local ok, side, off = pcall(function()
			local main = frame.TargetFrameContent and frame.TargetFrameContent.TargetFrameContentMain
			local ring, text = main and main.LevelBackgroundCircle, main and main.LevelText
			if not (ring and text and ns.Flag(ring:IsVisible())) then return nil end
			local rx, ry = ring:GetCenter()
			local px = frame.portrait and frame.portrait:GetCenter()
			local tx, ty = text:GetCenter()
			local wide = text:GetStringWidth()
			local justify = text:GetJustifyH()
			local words = justify == "RIGHT" and text:GetRight() - wide / 2 or justify == "LEFT" and text:GetLeft() + wide / 2 or tx
			if not (Num(rx) and Num(ry) and Num(px) and Num(words) and Num(ty)) then return nil end
			return rx > px and "right" or "left", math.max(math.abs(words - rx), math.abs(ty - ry))
		end)
		if not ok then return nil, nil end
		return side, off
	end
	local function ThemeParts(frame)
		if type(frame) ~= "table" then return nil, nil end
		local ok, ring, bridge = pcall(function()
			local main = frame.TargetFrameContent and frame.TargetFrameContent.TargetFrameContentMain
			local circle = main and main.LevelBackgroundCircle
			local ringW = circle and ns.Flag(circle:IsVisible()) and circle:GetWidth() or nil
			local wide
			for _, child in ipairs({ frame:GetChildren() }) do
				if child.braceTop and ns.Flag(child:IsShown()) then wide = child:GetWidth() end
			end
			return ringW, wide
		end)
		if not ok then return nil, nil end
		return Num(ring) and ring or nil, Num(bridge) and bridge or nil
	end
	local function Width(v) return v and ("%.1f"):format(v) or "none" end
	-- (The game's tooltip now: whose, and the unit it's of.)
	local function TipNow()
		local tip = _G.GameTooltip
		local ok, shown, owner, unit, lines = pcall(function()
			return tip:IsShown(), tip:GetOwner(), select(2, tip:GetUnit()), tip:NumLines()
		end)
		if not (ok and shown == true) then return nil end
		return owner, unit, lines
	end
	-- (A right-click while the fight step waits for one: counted only on the
	-- stand-in while it's up.)
	local function OnRightClick()
		local stand = ns.ShoulderSelfTargetFrame and ns.ShoulderSelfTargetFrame()
		if not (stand and stand:IsShown()) then
			Write(("right-click with the stand-in down (target %s): not counted"):format(TargetText()))
			return
		end
		local menu = ns.ShoulderSelfTargetMenu and ns.ShoulderSelfTargetMenu()
		-- (Only one on it: a right-click elsewhere, turning the camera, was
		-- counted and judged before the real one came, Fel run 2026-11-20.)
		local overMenu = menu and menu:IsVisible() and ns.Flag(menu:IsMouseOver()) or false
		if not (overMenu or ns.Flag(stand:IsMouseOver())) then
			Write(("right-click away from the stand-in (target %s): not counted"):format(TargetText()))
			return
		end
		run.right = { at = run.clock, offset = Offset(),
			overMenu = menu and menu:IsVisible() and ns.Flag(menu:IsMouseOver()) or false }
		Write(("right-click: on its menu button %s, target %s, offset %.2f"):format(Text(run.right.overMenu),
			TargetText(), run.right.offset))
	end
	local function Tick(_, elapsed)
		run.clock = run.clock + elapsed
		local stand = ns.ShoulderSelfTargetFrame and ns.ShoulderSelfTargetFrame()
		if run.phase == "arming" then
			if run.clock < 1 then return end
			run.phase, run.clock = "wantOther", 0
			Box("Self frame 1/6: up", "TARGET ANY NPC OR CREATURE (Tab or click it)")
		elseif run.phase == "wantOther" then
			if not Other() then run.clock = 0 return end
			if run.clock < 1 then return end
			run.phase, run.clock = "wantSelect", 0
			Box("Self frame 1/6: up", "PRESS YOUR TARGET SELF KEY, or LEFT-CLICK YOUR PLAYER FRAME")
		elseif run.phase == "wantSelect" then
			if not (stand and stand:IsShown()) then
				if Self() then
					Verdict("up FAIL: you got targeted (the option didn't take the select)")
					return End("targeted")
				end
				return
			end
			if run.clock < 1.5 then return end
			local l, t, w, h = Screen(stand)
			run.stand = { l, t, w, h }
			run.standLook = run.Look(stand)
			Write("stand-in look: " .. run.standLook)
			-- (Read now, while it's up: Preview Match's record, and the rest.)
			if ns.UnitMatchRead then
				local ok, read = pcall(ns.UnitMatchRead, stand, "TARGET")
				run.standRead = ok and type(read) == "table" and read or { unread = "read error: " .. Text(read) }
			end
			run.standExtras = Extras(stand)
			Write(("stand-in name strip %s, first icon %s, its border %s"):format(ShowColor(run.standExtras.strip),
				ShowRect(run.standExtras.icon), run.standExtras.border))
			Write("stand-in mana: " .. PowerLine(stand))
			-- (Shown isn't seen: at alpha 0 it's up and invisible, the second
			-- run 2026-11-20 - it had your faded player frame's alpha then.)
			local entryAlpha = "none"
			for _, each in ipairs(ns.managed or {}) do
				if each.frame == _G.TargetFrame then entryAlpha = Text(each.alpha) end
			end
			local seen = stand:IsVisible() and stand:GetEffectiveAlpha()
			Write(("stand-in at %.1f,%.1f %.1fx%.1f, alpha %.2f, effective %.2f; your target frame's fade %s,"
				.. " your player frame's alpha %.2f, CineMode %s"):format(l or -1, t or -1, w or -1, h or -1,
				stand:GetAlpha(), seen or 0, entryAlpha, _G.PlayerFrame and _G.PlayerFrame:GetAlpha() or -1,
				Text(ns.lastCinematic and true or false)))
			-- (Your buffs and debuffs under it: as many as the game's icons show.)
			if ns.ShoulderSelfTargetAuras then
				local copies, game = ns.ShoulderSelfTargetAuras()
				copies, game = tonumber(copies) or 0, tonumber(game) or 0
				local swirls, texts, none = 0, 0, 0
				if ns.ShoulderSelfTargetTimers then swirls, texts, none = ns.ShoulderSelfTargetTimers() end
				Verdict(("buffs %s: %d icons under it, %d shown by the game; time left: %s swirls, %s plain (times hidden), %s with none"):format(
					copies == game and "PASS" or "FAIL", copies, game, Text(swirls), Text(texts), Text(none)))
			end
			Verdict(("up %s: target %s, stand-in %s"):format(not UnitExists("target") and (seen or 0) > 0.5 and "PASS" or "FAIL",
				UnitExists("target") and Text(UnitName("target")) or "cleared",
				(seen or 0) > 0.5 and "seen" or ("not seen (effective alpha %.2f)"):format(seen or 0)))
			Shot("1 the stand-in target frame of you")
			C_Timer.After(0.4, function()
				if run then Write(("after the screenshot: stand-in effective alpha %.2f"):format(
					stand:IsVisible() and stand:GetEffectiveAlpha() or 0)) end
			end)
			BuffLook("buff look")
			run.standTheme = { ThemeParts(stand) }
			run.standBadge = { Badge(stand) }
			Write(("stand-in theme parts: level ring %s, bridge %s"):format(Width(run.standTheme[1]), Width(run.standTheme[2])))
			run.phase, run.clock, run.hoverAt = "wantTipBuff", 0, nil
			C_Timer.After(0.6, function()
				if run then Box("Self frame 1/6: a buff's tooltip", "HOVER A BUFF ICON UNDER IT for a second") end
			end)
		elseif run.phase == "wantTipBuff" or run.phase == "wantTipFrame" then
			-- (Ours on hover, as the game's: a buff's tooltip, then yours on the
			-- frame. Judged a second after the mouse is on it; a FAIL, not a wait,
			-- when no tooltip came in 3 s with the mouse there.)
			local buffStep = run.phase == "wantTipBuff"
			local menu = ns.ShoulderSelfTargetMenu and ns.ShoulderSelfTargetMenu()
			local over
			if buffStep then
				local copies, count = ns.ShoulderSelfTargetAuraCopies()
				for i = 1, count do
					if copies[i] and ns.Flag(copies[i]:IsMouseOver()) then over = copies[i] end
				end
			elseif menu and ns.Flag(menu:IsMouseOver()) then
				over = menu
			end
			if not over then run.hoverAt = nil return end
			run.hoverAt = run.hoverAt or run.clock
			local owner, unit, lines = TipNow()
			local good = owner == over and (buffStep and Num(lines) and lines > 0
				or not buffStep and unit ~= nil and ns.Flag(UnitIsUnit(unit, "player")))
			if not good and run.clock - run.hoverAt < 3 then return end
			if good and run.clock - run.hoverAt < 1 then return end
			if buffStep then
				local how, _, _, _, tries = ns.ShoulderSelfTargetTip()
				Verdict(("buff tooltip %s: by %s, %s lines (%s)"):format(good and "PASS" or "FAIL: none in 3 s", Text(how),
					Text(lines), Text(tries)))
				Shot("1b a buff's tooltip")
				run.phase, run.clock, run.hoverAt = "wantTipFrame", 0, nil
				C_Timer.After(0.6, function()
					if run then Box("Self frame 1/6: your tooltip", "HOVER ITS HEALTH BAR for a second") end
				end)
				return
			end
			Verdict(("your tooltip on it %s: %s"):format(good and "PASS" or "FAIL: none in 3 s",
				owner == over and "on it, of you" or "not on it"))
			-- (And the bars' numbers while the mouse is on it, as the game's.)
			if ns.ShoulderSelfTargetNumbers then
				local up, text = ns.ShoulderSelfTargetNumbers()
				Verdict(("health numbers on hover %s: %s"):format(up and "PASS" or "FAIL", up and ((issecretvalue and issecretvalue(text)) and "its text hidden" or Text(text)) or "none shown"))
			end
			Shot("1c your tooltip")
			run.phase, run.clock = "wantReal", 0
			C_Timer.After(0.6, function()
				if not run then return end
				ns.db.shoulderCamFakeSelf = false
				Write("option off for the real look")
				Box("Self frame 2/6: the real one", "TARGET YOURSELF (your key, or click your frame)")
			end)
		elseif run.phase == "wantReal" then
			if not Self() then run.clock = 0 return end
			if run.clock < 1.5 then return end
			local container = _G.TargetFrame and _G.TargetFrame.TargetFrameContainer
			local l, t, w, h = Screen(container and container.FrameTexture)
			Write(("the game's art at %.1f,%.1f %.1fx%.1f"):format(l or -1, t or -1, w or -1, h or -1))
			local s = run.stand
			local close = l and s[1] and math.abs(l - s[1]) <= 2 and math.abs(t - s[2]) <= 2
				and math.abs(w - s[3]) <= 2 and math.abs(h - s[4]) <= 2
			local realLook = run.Look(_G.TargetFrame)
			Write("the game's look: " .. realLook)
			Verdict(("look %s: %s"):format(realLook == run.standLook and "PASS (as your theme dresses your target frame)"
				or "DIFFERS", realLook == run.standLook and "same bars, color and name font"
				or ("stand-in " .. run.standLook .. " | game " .. realLook)))
			Verdict(("place %s: off by %s"):format(close and "PASS" or "FAIL", l and s[1]
				and ("%.1f,%.1f size %.1fx%.1f"):format(s[1] - l, s[2] - t, s[3] - w, s[4] - h) or "unknown"))
			-- Part by part (Preview Match): the game's as the real one, ours as
			-- the copy, "TARGET" so a level's and power bar's color count.
			if ns.UnitMatchRead and ns.UnitMatchCompare and run.standRead then
				local okRead, real = pcall(ns.UnitMatchRead, _G.TargetFrame, "TARGET")
				if not okRead then real = { unread = "read error: " .. Text(real) } end
				local okCompare, findings = pcall(ns.UnitMatchCompare, real, run.standRead, "TARGET")
				if not okCompare or type(findings) ~= "table" or type(real) ~= "table" then
					Verdict("parts UNSURE: compare error " .. Text(findings))
				else
					local checks, notes = findings.checks, findings.notes
					findings.checks, findings.notes = nil, nil
					for _, line in ipairs(findings) do Write("parts: " .. Text(line)) end
					for _, line in ipairs(type(notes) == "table" and notes or {}) do Write("parts (note): " .. Text(line)) end
					local unreadable = real.unread or run.standRead.unread
					Verdict(unreadable and ("parts UNSURE: can't read (%s)"):format(Text(unreadable))
						or ("parts %s: %d differences in %s checks"):format(#findings == 0 and "PASS" or "DIFFER",
							#findings, Text(checks)))
				end
			end
			-- The two it doesn't read: the name strip's color, the first icon.
			local realExtras = Extras(_G.TargetFrame)
			Write("the game's mana: " .. PowerLine(_G.TargetFrame))
			Write(("the game's name strip %s, first icon %s, its border %s"):format(ShowColor(realExtras.strip),
				ShowRect(realExtras.icon), realExtras.border))
			local a, b = realExtras.strip, run.standExtras and run.standExtras.strip
			local stripSame = a and b and math.abs(a[1] - b[1]) < 0.05 and math.abs(a[2] - b[2]) < 0.05
				and math.abs(a[3] - b[3]) < 0.05
			Verdict(("name strip %s: game %s, stand-in %s"):format(not (a and b) and "UNSURE" or stripSame and "PASS"
				or "DIFFERS", ShowColor(a), ShowColor(b)))
			local ri, si = realExtras.icon, run.standExtras and run.standExtras.icon
			local iconSame = ri and si and math.abs(ri[1] - si[1]) <= 1.5 and math.abs(ri[2] - si[2]) <= 1.5
				and math.abs(ri[3] - si[3]) <= 1.5
			Verdict(("first icon %s: game %s, stand-in %s%s; border game %s, stand-in %s"):format(
				not (ri and si) and "UNSURE" or iconSame and "PASS" or "DIFFERS", ShowRect(ri), ShowRect(si),
				ri and si and (" (off by %.1f,%.1f size %.1f)"):format(si[1] - ri[1], si[2] - ri[2], si[3] - ri[3]) or "",
				realExtras.border, run.standExtras and run.standExtras.border or "?"))
			-- (A theme's level ring and bridge: ours as the game's frame's.)
			local ring, bridge = ThemeParts(_G.TargetFrame)
			local mine = run.standTheme or {}
			local ringSame = (ring == nil and mine[1] == nil) or (ring and mine[1] and math.abs(ring - mine[1]) <= 1.5)
			local bridgeSame = (bridge == nil and mine[2] == nil) or (bridge and mine[2] and math.abs(bridge - mine[2]) <= 3)
			Verdict(("theme parts %s (theme %s): level ring game %s, ours %s; bridge game %s, ours %s"):format(
				(ringSame and bridgeSame) and "PASS" or "DIFFER", Text(ns.db.styleTheme), Width(ring), Width(mine[1]),
				Width(bridge), Width(mine[2])))
			local side, off = Badge(_G.TargetFrame)
			local ourSide, ourOff = (run.standBadge or {})[1], (run.standBadge or {})[2]
			Verdict(("level badge %s: ring on the portrait's %s corner (ours %s), level off its middle by %s (ours %s)"):format(
				(side == ourSide and (ourOff == nil or ourOff <= 2)) and "PASS" or "DIFFER", Text(side), Text(ourSide),
				off and ("%.1f"):format(off) or "none", ourOff and ("%.1f"):format(ourOff) or "none"))
			Shot("2 the game's own target frame of you")
			run.phase, run.clock = "wantDown", 0
			C_Timer.After(0.6, function()
				if not run then return end
				ns.db.shoulderCamFakeSelf = true
				Write("option back on")
				Box("Self frame 3/6: down", "CLEAR YOUR TARGET (Esc), then TARGET ANY NPC (Tab)")
			end)
		elseif run.phase == "wantDown" then
			if not Other() then run.clock = 0 return end
			if run.clock < 1 then return end
			Verdict(("down %s: a mob targeted, stand-in %s"):format(stand and stand:IsShown() and "FAIL" or "PASS",
				stand and stand:IsShown() and "still up" or "down"))
			run.phase, run.clock = "wantFight", 0
			Box("Self frame 4/6: a fight", "START A FIGHT and let your pet tank it (a mob hitting you targets it)")
		elseif run.phase == "wantFight" then
			if not InCombatLockdown() then run.clock = 0 return end
			if run.clock < 1 then return end
			Write("in the fight")
			run.phase, run.clock = "wantFightSelect", 0
			-- (A buff gained in the fight: its times can be hidden, the case its
			-- timer falls back to text for.)
			Box("Self frame 4/6: a fight", "CAST A BUFF WITH A TIMER on yourself, THEN LEFT-CLICK YOUR PLAYER FRAME")
		elseif run.phase == "wantFightSelect" then
			if not (stand and stand:IsShown()) then run.clock = 0 return end
			if run.clock < 1 then return end
			Write(("stand-in up, in a fight %s, offset %.2f"):format(Text(InCombatLockdown()), Offset()))
			if not run.fightBuffs then
				run.fightBuffs = true
				Buffs("buffs in the fight")
				Shot("3 the stand-in in the fight")
				BuffLook("buff look in the fight")
			end
			run.phase, run.clock, run.right = "wantRight", 0, nil
			C_Timer.After(0.3, function()
				if run then Box("Self frame 5/6: right-click", "RIGHT-CLICK THE TARGET FRAME OF YOU") end
			end)
		elseif run.phase == "wantRight" then
			if not run.right then
				if not (stand and stand:IsShown()) then
					Write(("the stand-in went down before the right-click: target %s"):format(TargetText()))
					run.phase, run.clock = "wantFightSelect", 0
					Box("Self frame 5/6: right-click", "SELECT YOURSELF AGAIN, then RIGHT-CLICK the target frame of you")
				end
				return
			end
			if run.clock - run.right.at < 1.5 then return end
			local menu, you = MenuOpen(), Self()
			local kept = math.abs(Offset()) >= math.abs(run.right.offset) * 0.5
			Verdict(("right-click %s (on its menu button %s, in a fight %s)"):format(
				(menu == "true" and not you and kept) and "PASS: your menu, not targeted, camera kept"
				or ("FAIL:%s%s%s"):format(menu ~= "true" and " no menu" or "", you and " you got targeted" or "",
					kept and "" or " the camera came off your shoulder"),
				Text(run.right.overMenu), Text(InCombatLockdown())))
			run.phase, run.clock = "wantAway", 0
			run.selectsAt = ns.ShoulderSelfTargetSelects and ns.ShoulderSelfTargetSelects() or 0
			Box("Self frame 5/6: again", "CLOSE THE MENU (Esc), then SELECT YOURSELF TWICE MORE (key or click your frame)")
		elseif run.phase == "wantAway" then
			-- (Selected again it stays up, both of it, as the game keeps you
			-- targeted: it toggled out of step with its menu button, so it
			-- blinked and came up with no Esc, user report 2026-11-21.)
			local menu = ns.ShoulderSelfTargetMenu and ns.ShoulderSelfTargetMenu()
			local selects = (ns.ShoulderSelfTargetSelects and ns.ShoulderSelfTargetSelects() or 0) - (run.selectsAt or 0)
			if selects < 2 then return end
			if not run.awayAt then run.awayAt = run.clock end
			if run.clock - run.awayAt < 1 then return end
			local standUp = stand and stand:IsShown() or false
			local menuUp = menu and menu:IsShown() or false
			local fighting = InCombatLockdown() and true or false
			Verdict(("selected again %s (stand-in %s, its menu button %s, after %d selects; in the fight %s)"):format(
				(standUp and menuUp) and "PASS" or "FAIL", standUp and "up" or "DOWN", menuUp and "up" or "AWAY", selects,
				Text(fighting)))
			run.phase, run.clock = "wantEscUp", 0
			Box("Self frame 6/6: Esc", "PRESS ESC (select yourself first if it's not up)")
		elseif run.phase == "wantEscUp" then
			if not (stand and stand:IsShown()) then run.clock = 0 return end
			if run.clock < 0.5 then return end
			run.phase, run.clock = "wantEsc", 0
			Write("stand-in up for the Esc step")
			Box("Self frame 6/6: Esc", "PRESS ESC")
		elseif run.phase == "wantEsc" then
			local menu = ns.ShoulderSelfTargetMenu and ns.ShoulderSelfTargetMenu()
			local standUp = stand and stand:IsShown() or false
			if standUp and run.clock < 15 then return end
			if not run.escAt then run.escAt = run.clock end
			if run.clock - run.escAt < 0.5 then return end
			local menuUp = menu and menu:IsShown() or false
			local gameMenu = type(_G.GameMenuFrame) == "table" and _G.GameMenuFrame:IsShown() or false
			Verdict(("esc %s (stand-in %s, its menu button %s, target %s, the game's Esc menu opened %s, in a fight %s)"):format(
				(not standUp and not menuUp) and "PASS" or "FAIL: still up after 15 s", standUp and "still up" or "down",
				menuUp and "still up" or "away", TargetText(), Text(gameMenu), Text(InCombatLockdown())))
			End("done")
			KitBox("Self frame run done", "/reload, then say check log", 0.3, 1, 0.3)
			C_Timer.After(15, function() if not run then KitBoxHide() end end)
		end
	end
	function ns.ShoulderSelfFrame()
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder selfframe: stopped")
		end
		if InCombatLockdown() then return ns.Print("shoulder selfframe: out of combat, please") end
		if not ns.Setting("shoulderCam") then return ns.Print("shoulder selfframe: turn on the Shoulder Cam first") end
		ns.db.shoulderSelfFrame = {}
		run = { frame = CreateFrame("Frame"), began = GetTime(), clock = 0, verdicts = {}, phase = "arming",
			yours = ns.db.shoulderCamFakeSelf }
		-- (What Style dresses on a target frame: the health bar's art and color,
		-- the power bar's art, the name's font and size.)
		function run.Look(frame)
			local function Bar(bar)
				if type(bar) ~= "table" or not bar.GetStatusBarTexture then return "none" end
				local fill = bar:GetStatusBarTexture()
				local art = fill and (fill:GetAtlas() or fill:GetTexture())
				local r, g, b = bar:GetStatusBarColor()
				return ("%s %.2f/%.2f/%.2f"):format(Text(art), r or -1, g or -1, b or -1)
			end
			local font, size = "none", 0
			local name = type(frame) == "table" and frame.name
			if type(name) == "table" and name.GetFont then font, size = name:GetFont() end
			return ("health %s, power %s, name %s %s"):format(Bar(frame and frame.healthbar),
				Bar(frame and frame.manabar):gsub(" [%d%.%-]+/[%d%.%-]+/[%d%.%-]+$", ""), Text(font), Text(size))
		end
		ns.db.shoulderCamFakeSelf = true
		Write(("start | %s | %s | your option %s | your Style: unit frames %s, theme %s"):format(
			ns.isRetail and "retail" or "Forever", Who(), Text(run.yours),
			Text(ns.StyleOn and ns.StyleOn("ufStyle")), Text(ns.db.styleTheme)))
		-- (A theme on for the run: its level badge and bridge are half of what
		-- it checks. Yours if you have one; else Fel Pact, put back at the end,
		-- with no Undo entry.)
		if (ns.db.styleTheme or "game") == "game" and ns.ApplyStyleTheme and ns.StyleSnapshot then
			run.themeKept = ns.StyleSnapshot()
			ns.ApplyStyleTheme("fel", true)
			Write("theme for the run: fel (Fel Pact), yours put back at the end")
		end
		run.frame:SetScript("OnUpdate", Tick)
		run.frame:RegisterEvent("GLOBAL_MOUSE_DOWN")
		run.frame:RegisterEvent("PLAYER_TARGET_CHANGED")
		run.frame:SetScript("OnEvent", function(_, event, button)
			if not run then return end
			if event == "PLAYER_TARGET_CHANGED" then
				Write(("target changed: %s; in a fight %s"):format(TargetText(), Text(InCombatLockdown())))
			elseif button == "RightButton" and run.phase == "wantRight" and not run.right then
				OnRightClick()
			end
		end)
		-- (Whether the menu button's click ran: hooked out of fights, once.)
		local menu = ns.ShoulderSelfTargetMenu and ns.ShoulderSelfTargetMenu()
		if menu and not menuHooked then
			menuHooked = true
			menu:HookScript("OnClick", function(_, button, down)
				if run then Write(("menu button's click ran: %s %s, menu open %s"):format(Text(button),
					down and "down" or "up", MenuOpen())) end
			end)
		end
		Box("Self frame", "hands off, turning the option on")
		ns.Print("shoulder selfframe: follow the box, a fight at the end; type it again to stop")
	end
end

-- standin: can the game's own target frame template show you, for a stand-in
-- target frame when Keep the shoulder when selecting yourself clears your
-- target (user 2026-11-20: "the target frame no longer appears")? One run:
--   build:  a frame from TargetFrameTemplate, set up for "player" the way the
--           game sets up the focus frame (its OnLoad with the unit), at your
--           target frame's spot; each step's error logged;
--   look:   nothing targeted, the copy up: its name, level, health, power
--           and auras read, a screenshot;
--   cast:   a spell cast: whether its power bar moved (the game's code keeps
--           it up to date) - skips itself after 20 s;
--   real:   the option off for a moment, you target yourself for real: a
--           screenshot of the game's own frame of you, to compare.
-- The copy's hidden and its events dropped at the end (a frame can't be
-- deleted: built once, used again on the next run); your option put back.
-- Into db.shoulderStandIn.
do
	local CAST_WAIT = 20
	local run, copy
	Running.standin = function() return run ~= nil end
	local function Write(text)
		ToKit(text)
		local lines = ns.db.shoulderStandIn
		if #lines < 4000 then lines[#lines + 1] = ("%.2f %s"):format(GetTime() - run.began, text) end
	end
	local function Self() return UnitExists("target") and ns.Flag(UnitIsUnit("target", "player")) end
	local function Box(head, line) KitBox(head, line, 1, 0.82, 0) end
	local function Shot(what)
		KitBoxHide()
		C_Timer.After(0.1, function()
			local ok = pcall(function() Screenshot() end)
			if run then Write(("screenshot %s at %s: %s"):format(what, date("%m%d%y_%H%M%S"), ok and "taken" or "failed")) end
		end)
	end
	local function Try(what, fn, ...)
		local ok, err = pcall(fn, ...)
		Write(("%s: %s"):format(what, ok and "ok" or ("ERROR " .. Text(err))))
		return ok
	end
	local function Call(frame, method, ...)
		if type(frame) ~= "table" then return "n/a" end
		local fn = frame[method]
		if type(fn) ~= "function" then return "n/a" end
		local ok, a, b = pcall(fn, frame, ...)
		if not ok then return "error" end
		-- (A secret number made into text is secret too: it can't be logged.)
		local function Plain(v) return issecretvalue and issecretvalue(v) and "secret" or Text(v) end
		return Plain(a) .. (b ~= nil and ("/" .. Plain(b)) or "")
	end
	-- (What the copy shows now: its parts as the focus frame has them.)
	local function Read(label)
		local content = copy.TargetFrameContent
		local main = type(content) == "table" and content.TargetFrameContentMain
		local auras = "n/a"
		if type(copy.auraPools) == "table" and copy.auraPools.EnumerateActive then
			local n = 0
			pcall(function() for _ in copy.auraPools:EnumerateActive() do n = n + 1 end end)
			auras = tostring(n)
		end
		local mine = 0
		if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
			for i = 1, 40 do
				local ok, data = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
				if not (ok and data) then break end
				mine = i
			end
		end
		Write(("%s: shown %s, unit %s, name %s, level %s, health %s of %s, power %s of %s, portrait %s, auras shown %s (you have %d buffs)"):format(
			label, Call(copy, "IsVisible"), Text(copy.unit or copy:GetAttribute("unit")), Call(copy.name, "GetText"),
			Call(type(main) == "table" and main.LevelText, "GetText"), Call(copy.healthbar, "GetValue"),
			Call(copy.healthbar, "GetMinMaxValues"), Call(copy.manabar, "GetValue"), Call(copy.manabar, "GetMinMaxValues"),
			Call(copy.portrait, "GetTexture"), auras, mine))
	end
	local function TearDown()
		if not copy then return end
		if InCombatLockdown() then
			local wait = CreateFrame("Frame")
			wait:RegisterEvent("PLAYER_REGEN_ENABLED")
			wait:SetScript("OnEvent", function(self) self:UnregisterAllEvents() TearDown() end)
			return
		end
		if _G.UnregisterUnitWatch then pcall(_G.UnregisterUnitWatch, copy) end
		pcall(copy.UnregisterAllEvents, copy)
		pcall(copy.Hide, copy)
	end
	local function End(why)
		if not run then return end
		run.frame:SetScript("OnUpdate", nil)
		run.frame:UnregisterAllEvents()
		TearDown()
		ns.db.shoulderCamFakeSelf = run.yours
		Write(("end: %s, the copy hidden, your option back to %s"):format(why, Text(run.yours)))
		Write("verdicts: " .. ns.ShoulderTestJoin(run.verdicts))
		Log(("standin: %s, %d lines in db.shoulderStandIn"):format(why, #ns.db.shoulderStandIn))
		run = nil
	end
	local function Verdict(text)
		-- (Never a secret value in the list: joined at the end, it errored.)
		if issecretvalue and issecretvalue(text) then text = "(a verdict with a secret value in it)" end
		run.verdicts[#run.verdicts + 1] = text
		Write(text)
	end
	local function Build()
		local target = _G.TargetFrame
		if not copy then
			local ok = Try("make from TargetFrameTemplate", function()
				copy = CreateFrame("Button", "CinematicStandInProbe", UIParent, "TargetFrameTemplate")
			end)
			if not ok or not copy then return false end
		end
		-- (The focus frame: TargetFrameTemplate, its OnLoad given its unit.)
		local loaded = copy.OnLoad and Try("set up for you (OnLoad player)", copy.OnLoad, copy, "player") or false
		if not copy.OnLoad then Write("set up: the template has no OnLoad") end
		local l, b = target and target:GetLeft(), target and target:GetBottom()
		if l then
			local scale = target:GetEffectiveScale() / UIParent:GetEffectiveScale()
			copy:ClearAllPoints()
			copy:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l * scale, b * scale)
			local size = tonumber((target:GetScale())) or 1
			copy:SetScale(size)
			Write(("placed at your target frame's spot %.0f,%.0f, scale %.2f"):format(l * scale, b * scale, size))
		else
			copy:ClearAllPoints()
			copy:SetPoint("CENTER", UIParent, "CENTER", 250, -150)
			Write("your target frame has no spot (never shown?): placed right of the middle")
		end
		if copy.Update then Try("update", copy.Update, copy) end
		Try("show", copy.Show, copy)
		return loaded
	end
	local Tick
	function Tick(_, elapsed)
		run.clock = run.clock + elapsed
		if run.phase == "look" then
			if UnitExists("target") then run.clock = 0 return end
			if run.clock < 1.5 then return end
			Read("look")
			local ok = Call(copy, "IsVisible") == "true" and Call(copy.name, "GetText") == Text(UnitName("player"))
			Verdict(("look %s: the copy shows you"):format(ok and "PASS" or "FAIL"))
			Shot("1 the copy of your target frame, showing you")
			run.phase, run.clock = "wantCast", 0
			run.powerBefore = Call(copy.manabar, "GetValue")
			C_Timer.After(0.5, function() if run then Box("Stand-in 2/3: cast", "CAST ANY SPELL THAT COSTS MANA OR ENERGY (skips in 20 s)") end end)
		elseif run.phase == "wantCast" then
			if run.castAt and run.clock - run.castAt >= 1.5 then
				local after = Call(copy.manabar, "GetValue")
				Read("after the cast")
				Verdict(("cast %s: power bar %s -> %s"):format(after ~= run.powerBefore and "PASS (it moved)" or "FAIL (it didn't move)",
					run.powerBefore, after))
			elseif run.clock < CAST_WAIT then
				return
			else
				Verdict("cast SKIPPED (nothing cast)")
			end
			run.phase, run.clock = "wantSelf", 0
			TearDown()
			ns.db.shoulderCamFakeSelf = false
			Write("the copy hidden; your option off for the real look")
			C_Timer.After(0.6, function()
				if run then Box("Stand-in 3/3: the real one", "TARGET YOURSELF (your key, or click your frame)") end
			end)
		elseif run.phase == "wantSelf" then
			if not Self() then run.clock = 0 return end
			if run.clock < 1.5 then return end
			Shot("2 the game's own target frame of you")
			run.phase = "ending"
			C_Timer.After(0.5, function()
				if not run then return end
				End("done")
				KitBox("Stand-in run done", "CLEAR YOUR TARGET (Esc), /reload, then say check log", 0.3, 1, 0.3)
				C_Timer.After(15, function() if not run then KitBoxHide() end end)
			end)
		end
	end
	function ns.ShoulderStandIn()
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder standin: stopped")
		end
		if InCombatLockdown() then return ns.Print("shoulder standin: out of combat, please") end
		ns.db.shoulderStandIn = {}
		run = { frame = CreateFrame("Frame"), began = GetTime(), clock = 0, verdicts = {}, phase = "build",
			yours = ns.db.shoulderCamFakeSelf }
		Write(("start | %s | %s | your option %s"):format(ns.isRetail and "retail" or "Forever", Who(), Text(run.yours)))
		local built = Build()
		Verdict(("build %s"):format(built and "PASS" or "FAIL"))
		-- (Built but its set-up errored: the copy runs the game's code tainted,
		-- and on Forever every health or mana update errors on their secret
		-- numbers, 237 in seconds, the first run 2026-11-20. Stop at once.)
		if not (copy and built) then return End("the copy couldn't be set up") end
		run.frame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
		run.frame:SetScript("OnEvent", function()
			if run and run.phase == "wantCast" and not run.castAt then
				run.castAt = run.clock
				Write("cast seen")
			end
		end)
		run.phase = "look"
		run.frame:SetScript("OnUpdate", Tick)
		Box("Stand-in 1/3: look", "CLEAR YOUR TARGET (Esc), hands off, WAIT for the next box")
		ns.Print("shoulder standin: follow the box, about 30 seconds; type it again to stop")
	end
end

-- selfclicks: a left-click on your player frame, with Keep the shoulder when
-- selecting yourself on, after a right-click on it (user 2026-11-20: then it
-- selected you). One run in CineMode (put back after): right-click your frame
-- (your menu from our button; the target kept), then a left-click (target
-- cleared, not you), twice. Every mouse event on our button and your player
-- frame is logged (down, up, click, which button, where our button was), with
-- the button's mouse settings, what's under the mouse and whether a menu is open.
do
	local run
	Running.selfclicks = function() return run ~= nil end
	local function Write(text)
		ToKit(text)
		local lines = ns.db.shoulderSelfClicks
		if #lines < 4000 then lines[#lines + 1] = ("%.2f %s"):format(GetTime() - run.began, text) end
	end
	local function Self() return UnitExists("target") and ns.Flag(UnitIsUnit("target", "player")) end
	local function Other() return UnitExists("target") and not Self() end
	local function Box(head, line) KitBox(head, line, 1, 0.82, 0) end
	local function Built(button)
		button:RegisterForClicks(GetCVarBool("ActionButtonUseKeyDown") and "AnyDown" or "AnyUp")
	end
	-- (The click setups and CineMode all passed. What failed: a right-click
	-- on your frame first, let through to it, then left-clicks, "right click
	-- the panel and then left click the frame it doesn't work", user
	-- 2026-11-20. So: that, twice. [2]: "right" or "left".)
	local SETUPS = {
		{ "right-click", "right" }, { "left-click after it", "left" },
		{ "right-click again", "right" }, { "left-click after it again", "left" },
	}
	-- (The game's right-click menu open now: whichever of these the client has.)
	local function MenuOpen()
		local ok, open = pcall(function()
			local manager = _G.Menu and _G.Menu.GetManager and _G.Menu.GetManager()
			if manager and manager.GetOpenMenu then return manager:GetOpenMenu() ~= nil end
			local list = _G.DropDownList1
			return list and list:IsShown() or false
		end)
		return ok and Text(open) or "unknown"
	end
	local function Under()
		local names = {}
		-- (GetMouseFoci gives a list: wrapped again, it read "nil", the first run.)
		local foci = GetMouseFoci and GetMouseFoci()
		if type(foci) ~= "table" or foci.GetObjectType then foci = { foci } end
		for _, frame in ipairs(foci) do
			names[#names + 1] = Text(frame.GetDebugName and frame:GetDebugName() or frame.GetName and frame:GetName())
		end
		return #names > 0 and table.concat(names, ", ") or "the world"
	end
	local function Settings(button)
		local function Ask(name, ...)
			local fn = button[name]
			if not fn then return "n/a" end
			local ok, a, b, c, d = pcall(fn, button, ...)
			return ok and Text(a) .. (b ~= nil and "," .. Text(b) or "") .. (c ~= nil and "," .. Text(c) or "")
				.. (d ~= nil and "," .. Text(d) or "") or "error"
		end
		return ("mouse %s, clicks %s, motion %s, pass %s, level %s"):format(Ask("IsMouseEnabled"),
			Ask("IsMouseClickEnabled"), Ask("IsMouseMotionEnabled"), Ask("GetPassThroughButtons"), Ask("GetFrameLevel"))
	end
	local function End(why)
		if not run then return end
		run.frame:SetScript("OnUpdate", nil)
		if run.button and not InCombatLockdown() then Built(run.button) end
		if run.cine ~= nil and (ns.lastCinematic and true or false) ~= run.cine and Cinematic_ToggleCineMode then
			pcall(Cinematic_ToggleCineMode)
		end
		Write(("end: %s, button back as built, CineMode back %s"):format(why, Text(run.cine)))
		Write("verdicts: " .. ns.ShoulderTestJoin(run.verdicts))
		Log(("selfclicks: %s, %d lines in db.shoulderSelfClicks"):format(why, #ns.db.shoulderSelfClicks))
		run = nil
	end
	local Next
	local function Tick(_, elapsed)
		run.clock = run.clock + elapsed
		local setup = SETUPS[run.at]
		local rect = ns.ShoulderFakeSelfState and ns.ShoulderFakeSelfState().rect or ""
		if run.phase == "wantOther" then
			if not Other() then run.clock = 0 return end
			if run.clock < 1 then return end
			run.phase, run.clock, run.down, run.before = "wantClick", 0, nil, UnitName("target")
			Write(("%s: target %s, our button at %s, under the mouse %s, asking"):format(setup[1], Text(run.before),
				Text(rect), Under()))
			Box(("Self clicks %d/%d: %s"):format(run.at, #SETUPS, setup[1]), setup[2] == "right"
				and "RIGHT-CLICK YOUR PLAYER FRAME (your menu should open)" or "LEFT-CLICK YOUR PLAYER FRAME")
		elseif run.phase == "wantClick" then
			if not run.down then
				if Self() then run.down = { who = "game", at = run.clock } end
				return
			end
			if run.clock - run.down.at < 1.5 then return end
			local result
			if setup[2] == "right" then
				local kept = Other() and Text(UnitName("target")) == Text(run.before)
				result = ("%s: on %s, target kept %s, menu open %s"):format(
					run.down.who == "ours" and kept and "PASS" or "FAIL", run.down.who, Text(kept), MenuOpen())
			else
				result = (Self() and "FAIL: you" or UnitExists("target") and "FAIL: still " .. Text(UnitName("target"))
					or "PASS: cleared") .. ", on " .. run.down.who
			end
			run.verdicts[#run.verdicts + 1] = setup[1] .. " " .. result
			Write(("%s: %s"):format(setup[1], result))
			run.phase = "between"
			if setup[2] == "right" then
				Box(("Self clicks %d/%d: %s"):format(run.at, #SETUPS, setup[1]), "CLOSE THE MENU (Esc)")
				C_Timer.After(2.5, function() if run then Next() end end)
			else
				C_Timer.After(0.5, function() if run then Next() end end)
			end
		end
	end
	function Next()
		run.at, run.clock = run.at + 1, 0
		local setup = SETUPS[run.at]
		if not setup then
			End("done")
			KitBox("Self clicks run done", "/reload, then say check log", 0.3, 1, 0.3)
			C_Timer.After(15, function() if not run then KitBoxHide() end end)
			return
		end
		if InCombatLockdown() then return End("a fight started") end
		Write(("step %s: %s"):format(setup[1], Settings(run.button)))
		run.phase = "wantOther"
		Box(("Self clicks %d/%d: %s"):format(run.at, #SETUPS, setup[1]), "TARGET ANY NPC OR CREATURE (Tab or click it)")
	end
	local hooked
	function ns.ShoulderSelfClicks()
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder selfclicks: stopped")
		end
		if InCombatLockdown() then return ns.Print("shoulder selfclicks: out of combat, please") end
		local state = ns.ShoulderFakeSelfState and ns.ShoulderFakeSelfState()
		if not (state and state.want and state.covered) then
			return ns.Print("shoulder selfclicks: tick Keep the shoulder when selecting yourself first (Shoulder Cam on, player frame shown)")
		end
		ns.db.shoulderSelfClicks = {}
		run = { frame = CreateFrame("Frame"), began = GetTime(), clock = 0, at = 0, verdicts = {}, button = state.button }
		Write(("start | %s | ActionButtonUseKeyDown %s | built: %s"):format(Who(), Text(GetCVar("ActionButtonUseKeyDown")),
			Settings(run.button)))
		if not hooked then
			hooked = true
			local function Watch(frame, label)
				for _, script in ipairs({ "OnMouseDown", "OnMouseUp" }) do
					pcall(frame.HookScript, frame, script, function(_, mouse)
						if run and script == "OnMouseDown" and run.phase == "wantClick" and not run.down then
							run.down = { who = label == "ours" and "ours" or "PlayerFrame", mouse = mouse, at = run.clock }
						end
						if run then Write(("%s %s %s, target %s, our button at %s"):format(label, script, Text(mouse),
							Self() and "you" or UnitExists("target") and "other" or "none",
							Text(ns.ShoulderFakeSelfState and ns.ShoulderFakeSelfState().rect))) end
					end)
				end
				pcall(frame.HookScript, frame, "OnClick", function(_, mouse, down)
					if run then Write(("%s OnClick %s %s, target %s"):format(label, Text(mouse), down and "down" or "up",
						Self() and "you" or UnitExists("target") and "other" or "none")) end
				end)
			end
			Watch(run.button, "ours")
			Watch(_G.PlayerFrame, "PlayerFrame")
			local events = CreateFrame("Frame")
			events:RegisterEvent("PLAYER_TARGET_CHANGED")
			events:SetScript("OnEvent", function()
				if run then Write("target changed: " .. (Self() and "you" or UnitExists("target") and "other" or "none")
					.. "; under the mouse " .. Under()) end
			end)
		end
		-- (In CineMode, as it failed: your frame faded, shrunk and parked off
		-- the screen till hovered, Frames.lua. Put back as it was at the end.)
		run.cine = ns.lastCinematic and true or false
		if not run.cine and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
		Write(("CineMode %s (was %s); hover your frame, then click quickly"):format(Text(ns.lastCinematic and true or false),
			Text(run.cine)))
		run.frame:SetScript("OnUpdate", Tick)
		Next()
		ns.Print("shoulder selfclicks: follow the box, four clicks; type it again to stop")
	end
end

-- fakeselftest: the real option (Keep the shoulder when selecting yourself,
-- ShoulderCam.lua), on for the run and put back after. Steps, each with its
-- own verdict, into db.shoulderFakeSelfTest:
--   armed:  your Target Self keys go to our button, your frame covered (read);
--   key:    an NPC targeted, Target Self pressed: target cleared, not you, the
--           offset kept (screenshot);
--   frame:  the same with a left-click on your player frame (yellow box);
--   menu:   a right-click on it reaches your frame (its menu), target kept;
--   off:    the option off: your keys are the game's again, the button gone.
do
	local run
	Running.fakeselftest = function() return run ~= nil end
	local function Write(text)
		ToKit(text)
		local lines = ns.db.shoulderFakeSelfTest
		if #lines < 4000 then lines[#lines + 1] = ("%.2f %s"):format(GetTime() - run.began, text) end
	end
	local function Self() return UnitExists("target") and ns.Flag(UnitIsUnit("target", "player")) end
	local function Other() return UnitExists("target") and not Self() end
	local function Box(head, line, r, g, b) KitBox(head, line, r or 1, g or 0.82, b or 0) end
	local function Verdict(text)
		-- (Never a secret value in the list: joined at the end, it errored.)
		if issecretvalue and issecretvalue(text) then text = "(a verdict with a secret value in it)" end
		run.verdicts[#run.verdicts + 1] = text
		Write(text)
	end
	local function Shot(what)
		KitBoxHide()
		C_Timer.After(0.1, function()
			local ok = pcall(function() Screenshot() end)
			if run then Write(("screenshot %s at %s: %s"):format(what, date("%m%d%y_%H%M%S"), ok and "taken" or "failed")) end
		end)
	end
	local CLICK = "CLICK CinematicShoulderSelfButton:LeftButton"
	local function KeysAre(action)
		local keys = { GetBindingKey("TARGETSELF") }
		local all = #keys > 0
		for _, key in ipairs(keys) do
			if GetBindingAction(key, true) ~= action then all = false end
		end
		return all, keys
	end
	local function End(why)
		if not run then return end
		run.frame:SetScript("OnUpdate", nil)
		run.frame:UnregisterAllEvents()
		if run.mark then run.mark:Hide() end
		ns.db.shoulderCamFakeSelf = run.yours
		Write(("end: %s, your setting back to %s"):format(why, Text(run.yours)))
		Write(("verdicts: %s"):format(ns.ShoulderTestJoin(run.verdicts)))
		Log(("fakeselftest: %s, %d lines in db.shoulderFakeSelfTest"):format(why, #ns.db.shoulderFakeSelfTest))
		run = nil
	end
	local function Done()
		End("done")
		KitBox("Fake self test done", "/reload, then say check log", 0.3, 1, 0.3)
		C_Timer.After(15, function() if not run then KitBoxHide() end end)
	end
	local STEPS = { "key", "frame", "menu" }
	local ASK = { key = "PRESS YOUR TARGET SELF KEY (%s)", frame = "LEFT-CLICK YOUR PLAYER FRAME (the yellow box)",
		menu = "RIGHT-CLICK YOUR PLAYER FRAME (the yellow box), then Esc" }
	local Next
	local function Tick(_, elapsed)
		run.clock = run.clock + elapsed
		local step = STEPS[run.at]
		if run.phase == "arming" then
			if run.clock < 1 then return end
			local state = ns.ShoulderFakeSelfState and ns.ShoulderFakeSelfState() or {}
			local bound, keys = KeysAre(CLICK)
			run.keys = keys
			Write(("armed: want %s (%s), keys %s, frame covered %s, other clicks pass through %s"):format(Text(state.want),
				Text(state.why), Text(state.keys), Text(state.covered), Text(state.passThrough)))
			Verdict(("armed %s: keys to our button %s, frame covered %s"):format(
				state.want and (bound or #keys == 0) and state.covered and "PASS" or "FAIL", Text(bound), Text(state.covered)))
			local button = state.button
			if button and not run.hooked then
				run.hooked = true
				button:HookScript("OnClick", function(_, mouse) if run and run.OnClick then run.OnClick("ours", mouse) end end)
				_G.PlayerFrame:HookScript("OnClick", function(_, mouse) if run and run.OnClick then run.OnClick("frame", mouse) end end)
				run.mark = button:CreateTexture(nil, "OVERLAY")
				run.mark:SetAllPoints()
				run.mark:SetColorTexture(1, 0.82, 0, 0.35)
			end
			if run.mark then run.mark:Show() end
			if not state.want then return End("not armed") end
			Next()
		elseif run.phase == "wantOther" then
			if not Other() then run.clock = 0 return end
			if run.clock < 1 then return end
			if step == "key" and #run.keys == 0 then
				Verdict("key SKIPPED (no Target Self key)")
				return Next()
			end
			run.phase, run.clock, run.got, run.before = "wantPress", 0, nil, UnitName("target")
			run.OnClick = function(who, mouse)
				if run.got then return end
				run.got = { who = who, mouse = mouse, at = run.clock }
				Write(("%s: click on %s (%s)"):format(step, who, Text(mouse)))
			end
			Write(("%s: target %s, asking"):format(step, Text(run.before)))
			Box(("Fake self test %d/%d: %s"):format(run.at, #STEPS, step), ASK[step]:format(table.concat(run.keys, " or ")))
		elseif run.phase == "wantPress" then
			if not run.got then
				if Self() then run.got = { who = "game", at = run.clock } end
				return
			end
			if run.clock - run.got.at < (step == "menu" and 2 or 1.2) then return end
			run.OnClick = nil
			local offset = tonumber(GetCVar(SHOULDER)) or 0
			if step == "menu" then
				local kept = Other() and Text(UnitName("target")) == Text(run.before)
				-- (Ours, since 2026-11-20: our button opens your menu itself, no
				-- click reaches your frame (ShoulderCam.lua). This still wanted
				-- "frame", the qeaa3 run 2026-12-01: ours, target kept.)
				Verdict(("menu %s: right-click reached %s, target kept %s"):format(
					run.got.who == "ours" and kept and "PASS" or "FAIL", run.got.who, Text(kept)))
			else
				local ok = not UnitExists("target") and run.got.who == "ours" and math.abs(offset) >= math.abs(run.offset) * 0.5
				Verdict(("%s %s: click on %s, target %s, offset %.2f (start %.2f)"):format(step, ok and "PASS" or "FAIL",
					run.got.who, UnitExists("target") and Text(UnitName("target")) or "cleared", offset, run.offset))
				Shot(("%d %s"):format(run.at, step))
			end
			run.phase = "between"
			C_Timer.After(0.6, function() if run then Next() end end)
		elseif run.phase == "off" then
			if run.clock < 1 then return end
			local state = ns.ShoulderFakeSelfState and ns.ShoulderFakeSelfState() or {}
			local back = KeysAre("TARGETSELF")
			Verdict(("off %s: keys the game's %s, frame covered %s"):format(
				(back or #run.keys == 0) and not state.covered and "PASS" or "FAIL", Text(back), Text(state.covered)))
			Done()
		end
	end
	function Next()
		run.at, run.clock = run.at + 1, 0
		if STEPS[run.at] then
			run.phase = "wantOther"
			Box(("Fake self test %d/%d: %s"):format(run.at, #STEPS, STEPS[run.at]), "TARGET ANY NPC OR CREATURE (Tab or click it)")
		else
			if run.mark then run.mark:Hide() end
			run.phase = "off"
			ns.db.shoulderCamFakeSelf = false
			Write("option off")
			Box("Fake self test: off", "hands off, checking your keys are back")
		end
	end
	function ns.ShoulderFakeSelfTest()
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder fakeselftest: stopped")
		end
		if InCombatLockdown() then return ns.Print("shoulder fakeselftest: out of combat, please") end
		if not ns.Setting("shoulderCam") then return ns.Print("shoulder fakeselftest: turn on the Shoulder Cam first") end
		ns.db.shoulderFakeSelfTest = {}
		run = { frame = CreateFrame("Frame"), phase = "arming", clock = 0, began = GetTime(), at = 0, verdicts = {},
			yours = ns.db.shoulderCamFakeSelf, offset = tonumber(GetCVar(SHOULDER)) or 0 }
		ns.db.shoulderCamFakeSelf = true
		Write(("start | %s | %s | offset %.2f | your setting %s | autoSelfCast %s"):format(ns.isRetail and "retail" or "Forever",
			Who(), run.offset, Text(run.yours), Text(GetCVar("autoSelfCast"))))
		run.frame:SetScript("OnUpdate", Tick)
		Box("Fake self test", "hands off, turning the option on")
		ns.Print("shoulder fakeselftest: follow the box, about a minute; type it again to stop")
	end
end

-- fakeself: can "selecting yourself" clear your target instead, so the game
-- never centers you (it does with yourself targeted: selfdodge, 2026-11-20)?
-- A secure button (macro /cleartarget) pinned over your player frame, and the
-- Target Self keys bound to it while the run's on. Steps, each with its own
-- verdict and a screenshot, into db.shoulderFakeSelf:
--   key:   an NPC targeted, Target Self pressed: target gone, not you, the
--          offset kept (the screenshot: you still aside);
--   frame: an NPC targeted, your player frame clicked: the same;
--   cast:  nothing targeted, a heal or buff cast: who the game aimed it at
--          (UNIT_SPELLCAST_SENT), and whether your auras changed (auto self-cast).
-- The self-cast settings are logged at the start. Button and keys go at the
-- end (after the fight, if in one); a /reload drops both by itself. Typed
-- again: stops.
do
	local CAST_WAIT = 25 -- seconds the cast step waits before it skips itself
	local SELF_CVARS = { "autoSelfCast", "enableAutoSelfCast", "ActionButtonUseKeyDown", "SoftTargetFriend",
		"SoftTargetEnemy", "SoftTargetInteract" }
	local run, button
	Running.fakeself = function() return run ~= nil end
	local function Write(text)
		ToKit(text)
		local lines = ns.db.shoulderFakeSelf
		if #lines < 4000 then lines[#lines + 1] = ("%.2f %s"):format(GetTime() - run.began, text) end
	end
	local function Self() return UnitExists("target") and ns.Flag(UnitIsUnit("target", "player")) end
	local function Other() return UnitExists("target") and not Self() end
	local function Box(head, line, r, g, b) KitBox(head, line, r or 1, g or 0.82, b or 0) end
	local function Shot(what)
		KitBoxHide()
		C_Timer.After(0.1, function()
			local ok = pcall(function() Screenshot() end)
			if run then Write(("screenshot %s at %s: %s"):format(what, date("%m%d%y_%H%M%S"), ok and "taken" or "failed")) end
		end)
	end
	local function Keys()
		local keys = {}
		for _, key in ipairs({ GetBindingKey("TARGETSELF") }) do keys[#keys + 1] = key end
		return keys
	end
	local function PlayerFrameShown()
		return _G.PlayerFrame and _G.PlayerFrame:IsVisible() and _G.PlayerFrame:GetLeft() and true or false
	end
	-- (Out of combat only. Pinned to the screen where your player frame is,
	-- not anchored to it: hung on a protected frame, it locks it: protected-anchor-lock.)
	local function Arm()
		if not button then
			button = CreateFrame("Button", "CinematicFakeSelfButton", UIParent, "SecureActionButtonTemplate")
			button:SetAttribute("type", "macro")
			button:SetAttribute("macrotext", "/cleartarget")
			button:RegisterForClicks("AnyUp", "AnyDown")
			-- (A yellow box where to click: your frame can be faded or hidden,
			-- "hard to see my profile": the second run, 2026-11-20.)
			local mark = button:CreateTexture(nil, "OVERLAY")
			mark:SetAllPoints()
			mark:SetColorTexture(1, 0.82, 0, 0.35)
			button:HookScript("OnClick", function(_, mouse, down)
				if run and run.OnClick then run.OnClick(mouse, down) end
			end)
		end
		local pinned = "no player frame on screen"
		if PlayerFrameShown() then
			local scale = _G.PlayerFrame:GetEffectiveScale() / UIParent:GetEffectiveScale()
			button:ClearAllPoints()
			button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", _G.PlayerFrame:GetLeft() * scale, _G.PlayerFrame:GetBottom() * scale)
			button:SetSize(_G.PlayerFrame:GetWidth() * scale, _G.PlayerFrame:GetHeight() * scale)
			button:SetFrameStrata(_G.PlayerFrame:GetFrameStrata())
			button:SetFrameLevel(_G.PlayerFrame:GetFrameLevel() + 50)
			button:Show()
			ns.hoverStandIn[button] = _G.PlayerFrame -- (its hover brings your faded frame up: Frames.lua)
			pinned = ("pinned over the player frame, %.0f x %.0f"):format(button:GetWidth(), button:GetHeight())
		else
			button:Hide()
		end
		local keys = Keys()
		for _, key in ipairs(keys) do SetOverrideBindingClick(button, true, key, button:GetName()) end
		return pinned, keys
	end
	local function Disarm()
		if not button then return true end
		if InCombatLockdown() then return false end
		ClearOverrideBindings(button)
		button:Hide()
		ns.hoverStandIn[button] = nil
		return true
	end
	local waiter = CreateFrame("Frame")
	waiter:SetScript("OnEvent", function(self)
		if Disarm() then
			self:UnregisterAllEvents()
			ns.Log("shoulder", "fakeself: button and keys taken away after the fight")
		end
	end)
	local function End(why)
		if not run then return end
		run.frame:SetScript("OnUpdate", nil)
		run.frame:UnregisterAllEvents()
		local gone = Disarm()
		if not gone then waiter:RegisterEvent("PLAYER_REGEN_ENABLED") end
		Write(("end: %s, button and keys %s"):format(why, gone and "taken away" or "taken away after the fight"))
		Write(("verdicts: %s"):format(ns.ShoulderTestJoin(run.verdicts)))
		Log(("fakeself: %s, %d lines in db.shoulderFakeSelf"):format(why, #ns.db.shoulderFakeSelf))
		run = nil
	end
	local Next
	-- (A press: watched 1.5 s, the verdict at the end.)
	local function Pressed(name, mouse, down)
		if run.pressedAt then
			Write(("%s: click again (%s %s), counted once"):format(name, Text(mouse), down and "down" or "up"))
			return
		end
		run.pressedAt = run.clock
		Write(("%s: our button clicked (%s %s)"):format(name, Text(mouse), down and "down" or "up"))
	end
	local function Watch(name)
		run.OnClick = function(mouse, down) Pressed(name, mouse, down) end
	end
	local function Verdict(name)
		local cleared, self = not UnitExists("target"), Self()
		local offset = tonumber(GetCVar(SHOULDER)) or 0
		local ok = cleared and not self and math.abs(offset) >= math.abs(run.offset) * 0.5
		local text = ("%s %s: target %s, yourself %s, offset %.2f (start %.2f)"):format(name, ok and "PASS" or "FAIL",
			cleared and "cleared" or Text(UnitName("target")), Text(self), offset, run.offset)
		run.verdicts[#run.verdicts + 1] = text
		Write(text)
	end
	local STEPS
	STEPS = {
		{ "key", function()
			if #run.keys == 0 then
				Write("key: no key bound to Target Self, skipped")
				run.verdicts[#run.verdicts + 1] = "key SKIPPED (no Target Self key)"
				return false
			end
			Watch("key")
			return "PRESS YOUR TARGET SELF KEY (" .. table.concat(run.keys, " or ") .. ")"
		end },
		{ "frame", function()
			if not PlayerFrameShown() then
				Write("frame: no player frame on screen, skipped")
				run.verdicts[#run.verdicts + 1] = "frame SKIPPED (no player frame)"
				return false
			end
			Watch("frame")
			return "LEFT-CLICK YOUR OWN PLAYER FRAME (the yellow box)"
		end },
	}
	local function Tick(_, elapsed)
		run.clock, run.sampleClock = run.clock + elapsed, run.sampleClock + elapsed
		if run.sampleClock >= 0.2 then
			run.sampleClock = 0
			Write(("s %s | offset %s | target %s | self %s | combat %s"):format(run.phase, Text(GetCVar(SHOULDER)),
				Text(UnitExists("target")), Text(Self()), Text(InCombatLockdown())))
		end
		local step = STEPS[run.at]
		if run.phase == "wantOther" then
			if not Other() then run.clock = 0 return end
			if run.clock < 1 then return end
			local ask = step[2]()
			if not ask then return Next() end
			run.phase, run.clock, run.pressedAt = "wantPress", 0, nil
			Write(("%s: target %s, asking"):format(step[1], Text(UnitName("target"))))
			Box(("Fake self %d/3: %s"):format(run.at, step[1]), ask)
		elseif run.phase == "wantPress" then
			if not run.pressedAt then
				-- (The game's own Target Self got through: the override didn't take.)
				if Self() then
					run.pressedAt = run.clock
					Write(step[1] .. ": you're targeted, our button wasn't clicked")
				end
				return
			end
			if run.clock - run.pressedAt < 1.2 then return end
			run.OnClick = nil
			Verdict(step[1])
			Shot(("%d %s: after the press"):format(run.at, step[1]))
			run.phase = "between"
			C_Timer.After(0.6, function() if run then Next() end end)
		elseif run.phase == "wantNone" then
			if UnitExists("target") then run.clock = 0 return end
			if run.clock < 1 then return end
			run.phase, run.clock, run.cast = "wantCast", 0, nil
			run.aurasChanged = 0
			Write("cast: nothing targeted, asking")
		elseif run.phase == "wantCast" then
			local left = CAST_WAIT - run.clock
			if run.cast and run.cast.done and run.clock - run.cast.done >= 1 then
				local text = ("cast %s: %s, aimed at %s (you: %s), your auras changed %d times after"):format(
					run.cast.ok and "DONE" or "FAILED", Text(run.cast.spell), Text(run.cast.at), Text(run.cast.atYou),
					run.aurasChanged)
				run.verdicts[#run.verdicts + 1] = text
				Write(text)
				run.phase = "between"
				C_Timer.After(0.3, function() if run then End("done") end end)
				C_Timer.After(0.8, function()
					KitBox("Fake self run done", "/reload, then say check log", 0.3, 1, 0.3)
					C_Timer.After(15, function() if not run then KitBoxHide() end end)
				end)
				return
			end
			if left <= 0 and not run.cast then
				run.verdicts[#run.verdicts + 1] = "cast SKIPPED (nothing cast in time)"
				Write("cast: nothing cast, skipped")
				run.phase = "between"
				End("done")
				KitBox("Fake self run done", "/reload, then say check log", 0.3, 1, 0.3)
				C_Timer.After(15, function() if not run then KitBoxHide() end end)
				return
			end
			if not run.cast then
				Box("Fake self 3/3: cast", "CAST A SPELL YOU CAN PUT ON OTHERS (heal, Unending Breath...), nothing targeted (skips in " .. math.ceil(left) .. " s)")
			end
		end
	end
	function Next()
		run.at = run.at + 1
		run.clock = 0
		if STEPS[run.at] then
			run.phase = "wantOther"
			Box(("Fake self %d/3: %s"):format(run.at, STEPS[run.at][1]), "TARGET ANY NPC OR CREATURE (Tab or click it)")
		else
			run.phase = "wantNone"
			Box("Fake self 3/3: cast", "CLEAR YOUR TARGET (Esc)")
		end
	end
	function ns.ShoulderFakeSelf()
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder fakeself: stopped")
		end
		if InCombatLockdown() then
			return ns.Print("shoulder fakeself: out of combat, please (the button can't be set up in a fight)")
		end
		if not ns.Setting("shoulderCam") then
			return ns.Print("shoulder fakeself: turn on the Shoulder Cam first")
		end
		ns.db.shoulderFakeSelf = {}
		run = { frame = CreateFrame("Frame"), phase = "start", clock = 0, sampleClock = 0, began = GetTime(), at = 0,
			verdicts = {}, offset = tonumber(GetCVar(SHOULDER)) or 0 }
		local pinned, keys = Arm()
		run.keys = keys
		Write(("start | %s | %s | offset %.2f | side %s | button %s | Target Self keys %s"):format(
			ns.isRetail and "retail" or "Forever", Who(), run.offset, Text(ns.db.shoulderCamSide), pinned,
			#keys > 0 and table.concat(keys, ", ") or "none"))
		local said = {}
		for _, name in ipairs(SELF_CVARS) do said[#said + 1] = name .. " " .. Text(GetCVar(name)) end
		local modified = _G.GetModifiedClick and select(2, pcall(_G.GetModifiedClick, "SELFCAST"))
		said[#said + 1] = "self-cast key " .. Text(modified)
		Write("self-cast settings: " .. table.concat(said, ", "))
		run.frame:RegisterEvent("PLAYER_TARGET_CHANGED")
		run.frame:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
		run.frame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
		run.frame:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
		run.frame:RegisterUnitEvent("UNIT_AURA", "player")
		run.frame:SetScript("OnEvent", function(_, event, _, a, _, d)
			if not run then return end
			if event == "PLAYER_TARGET_CHANGED" then
				Write("target changed: " .. (Self() and "yourself" or UnitExists("target") and "other" or "none"))
			elseif run.phase ~= "wantCast" then
				return
			elseif event == "UNIT_SPELLCAST_SENT" then
				-- (unit, target name, castGUID, spellID; the name can be secret)
				local name = C_Spell and C_Spell.GetSpellName and select(2, pcall(C_Spell.GetSpellName, d))
				-- (The name comes with your realm: "Sapo Druid" or "Sapo-Druid".)
				local me, said = Text(UnitName("player")), Text(a)
				local atYou = said == "" and "no name given" or said == me or said:sub(1, #me + 1) == me .. " "
					or said:sub(1, #me + 1) == me .. "-"
				run.cast = { spell = name or d, at = Text(a) == "" and "(none named)" or a, atYou = atYou }
				Write(("cast sent: %s at %s"):format(Text(run.cast.spell), Text(run.cast.at)))
			elseif event == "UNIT_SPELLCAST_SUCCEEDED" and run.cast then
				run.cast.ok, run.cast.done = true, run.clock
				Write("cast succeeded")
			-- (A failed line can follow a success in the same frame, a second
			-- press of the key: the first run, 2026-11-20. The success stands.)
			elseif event == "UNIT_SPELLCAST_FAILED" and run.cast and not run.cast.ok then
				run.cast.ok, run.cast.done = false, run.clock
				Write("cast failed")
			elseif event == "UNIT_AURA" and run.cast then
				run.aurasChanged = run.aurasChanged + 1
			end
		end)
		run.frame:SetScript("OnUpdate", Tick)
		Next()
		ns.Print("shoulder fakeself: follow the box, about a minute; type it again to stop")
	end
end

-- today: one run over the Shoulder Cam changes of 2026-11-15, each with its
-- own verdict and screenshots, into db.shoulderTodayRun:
--   swap:   the swap key pressed for you: the offset glides across over
--           Swap takes (not the game's 0.3 s snap), the frames' height kept up
--           all the way (at the middle the offset's 0); then back;
--   self:   yourself targeted, then cleared: the offset starts near 0 and
--           glides back out over Back from targeting yourself;
--   spot:   Side on screen at 35% then 20% at zoom 8: the offset is what the
--           spot asks for (it stopped at 1.5 yards before, so past ~14% did nothing);
--   indoor: in and out of a building: out and back in over Off and on again takes;
--   quest:  talking to a quest giver: with Quest camera unticked, the camera
--           goes behind you over its 2 s and comes back as it ends.
-- A step waiting on you gives up after 60 s (CAN'T TELL) and the run goes on.
-- Your spot, side and zoom are put back. Typed again: stops.
do
	local WAIT = 60
	local run
	Running.today = function() return run ~= nil end
	local function Write(text)
		ToKit(text)
		local lines = ns.db.shoulderTodayRun
		if #lines < 8000 then lines[#lines + 1] = ("%.2f %s"):format(GetTime() - run.began, text) end
	end
	local function Verdict(name, ok, detail)
		Write(("VERDICT %s: %s%s"):format(name, ok == nil and "CAN'T TELL" or (ok and "PASS" or "FAIL"),
			detail and (" (" .. detail .. ")") or ""))
		run.verdicts[#run.verdicts + 1] = ok == nil and "?" or (ok and "ok" or "X")
	end
	local function Box(head, line, r, g, b)
		run.boxShown = { head, line, r or 1, g or 0.82, b or 0 }
		KitBox(head, line, r or 1, g or 0.82, b or 0)
	end
	local function Shot(what)
		KitBoxHide()
		C_Timer.After(0.05, function()
			if not run then return end
			local ok = pcall(function() Screenshot() end)
			Write(("screenshot %s at %s: %s"):format(what, date("%m%d%y_%H%M%S"), ok and "taken" or "failed"))
			C_Timer.After(0.3, function()
				if run and run.boxShown then KitBox(unpack(run.boxShown)) end
			end)
		end)
	end
	local function Offset() return tonumber(GetCVar(SHOULDER)) or 0 end
	local function Self() return UnitExists("target") and ns.Flag(UnitIsUnit("target", "player")) end
	local function Debug() return ns.GetShoulderCamDebug and ns.GetShoulderCamDebug() or {} end
	local function ZoomTo(yards)
		local delta = yards - Zoom()
		if math.abs(delta) > 0.1 then
			ns.CallCameraFunction(delta > 0 and "CameraZoomOut" or "CameraZoomIn", math.abs(delta))
		end
	end
	-- A watch over the offset from a moment on: the last time it moved (by
	-- 0.02 or more, a write's step) and its smallest and largest size.
	local function Watch()
		local value = Offset()
		return { from = GetTime(), first = value, last = value, movedAt = nil, least = math.abs(value),
			most = math.abs(value), samples = 0, between = 0 }
	end
	local function Follow(w, low, high)
		local value = Offset()
		if math.abs(value - w.last) >= 0.02 then w.movedAt = GetTime() end
		w.last = value
		w.least, w.most = math.min(w.least, math.abs(value)), math.max(w.most, math.abs(value))
		w.samples = w.samples + 1
		if low and high and math.abs(value) > low and math.abs(value) < high then w.between = w.between + 1 end
	end
	local function Took(w) return w.movedAt and (w.movedAt - w.from) or 0 end
	local function Near(a, b, by) return math.abs(a - b) <= by end

	-- The steps, in turn. Each: start(s), tick(s, elapsed) returning true when done.
	local STEPS = {}
	STEPS[1] = { name = "swap",
		start = function(s)
			Box("Today 1/5: swap", "hands off, stand still, nothing targeted", 0.7, 0.7, 0.7)
			s.phase = "ready"
		end,
		tick = function(s)
			if s.phase == "ready" then
				local d = Debug()
				if UnitExists("target") or d.paused ~= "no" or math.abs(Offset()) < 0.3 then
					if s.clock > WAIT then
						Verdict("swap glides", nil, ("never ready: paused %s, offset %.2f"):format(Text(d.paused), Offset()))
						return true
					end
					if s.clock > 2 then Box("Today 1/5: swap", "CLEAR YOUR TARGET, outdoors, on foot, Shoulder Cam on") end
					return
				end
				s.want = tonumber(ns.db.shoulderCamSwapTime) or 0
				s.size, s.side = math.abs(Offset()), ns.db.shoulderCamSide
				Write(("swap: offset %.2f, side %s, Swap takes %.1f, lift %.2f"):format(Offset(), Text(s.side), s.want,
					d.followLift or 0))
				s.w, s.lowLift = Watch(), d.followLift or 0
				s.liftWas = s.lowLift
				ns.ShoulderSwapButton:Click()
				s.phase, s.at, s.shot = "going", 0, false
			elseif s.phase == "going" or s.phase == "back" then
				s.at = s.at + s.dt
				Follow(s.w, 0.05, s.size * 0.9)
				local lift = Debug().followLift or 0
				s.lowLift = math.min(s.lowLift, lift)
				if s.sample <= 0 then
					s.sample = 0.05
					Write(("swap %s: %.2f s offset %.2f lift %.2f"):format(s.phase, s.at, Offset(), lift))
				end
				if s.phase == "going" and not s.shot and s.at >= s.want / 2 then
					s.shot = true
					Shot("1 mid swap")
				end
				if s.at < s.want + 1.5 then return end
				if s.phase == "going" then
					-- (s.side: the side before: flipped, the offset's on the other one.)
					local took, flipped = Took(s.w), Offset() * (s.side == "left" and 1 or -1) > 0
					local okTime = s.want > 0 and Near(took, s.want, 0.45)
					Verdict("swap glides", flipped and okTime and s.w.between >= 5,
						("took %.2f s for %.1f, %d samples between, flipped %s, size %.2f -> %.2f"):format(took, s.want,
						s.w.between, Text(flipped), s.size, math.abs(Offset())))
					-- (No lift to keep with Frames follow you off: can't tell.)
					local kept
					if s.liftWas >= 0.95 then kept = s.lowLift >= 0.95 end
					Verdict("swap keeps the height", kept, ("lift %.2f before, lowest %.2f"):format(s.liftWas, s.lowLift))
					Shot("2 swapped")
					s.w = Watch()
					ns.ShoulderSwapButton:Click()
					s.phase, s.at = "back", 0
					return
				end
				Write(("swap back: took %.2f s, side %s"):format(Took(s.w), Text(ns.db.shoulderCamSide)))
				return true
			end
		end }
	STEPS[2] = { name = "self",
		start = function(s)
			s.want = tonumber(ns.db.shoulderCamSelfTime) or 1
			s.steady = math.abs(Offset())
			Box("Today 2/5: yourself", "TARGET YOURSELF (F1), then wait for the next box")
			s.phase = "target"
		end,
		tick = function(s)
			if s.phase == "target" then
				if not Self() then
					if s.clock > WAIT then Verdict("self glides back", nil, "never targeted yourself") return true end
					return
				end
				s.phase, s.at = "held", 0
				Write(("self: targeted, offset %.2f, paused %s"):format(Offset(), Text(Debug().paused)))
			elseif s.phase == "held" then
				s.at = s.at + s.dt
				if s.at < 2.5 then return end
				Write(("self: after 2.5 s offset %.2f, paused %s"):format(Offset(), Text(Debug().paused)))
				Box("Today 2/5: yourself", "CLEAR YOUR TARGET (Esc)")
				s.phase = "clear"
			elseif s.phase == "clear" then
				if UnitExists("target") then
					if s.clock > WAIT * 2 then Verdict("self glides back", nil, "target never cleared") return true end
					return
				end
				s.start, s.w, s.at, s.phase = math.abs(Offset()), Watch(), 0, "back"
				Box("Today 2/5: yourself", "hands off", 0.7, 0.7, 0.7)
			elseif s.phase == "back" then
				s.at = s.at + s.dt
				Follow(s.w)
				if s.sample <= 0 then
					s.sample = 0.05
					Write(("self back: %.2f s offset %.2f"):format(s.at, Offset()))
				end
				if not s.shot and s.at >= 0.3 then s.shot = true Shot("3 self, 0.3 s after clearing") end
				if s.at < s.want + 1.5 then return end
				local took = Took(s.w)
				Verdict("self glides back", s.start < s.steady * 0.3 and Near(took, s.want, 0.4),
					("started at %.2f of %.2f, took %.2f s for %.1f"):format(s.start, s.steady, took, s.want))
				Shot("4 self, back")
				return true
			end
		end }
	STEPS[3] = { name = "spot",
		start = function(s)
			s.keptSpot, s.keptZoom = ns.db.shoulderCamSpot, Zoom()
			Box("Today 3/5: spot", "hands off, nothing targeted (the zoom moves by itself)", 0.7, 0.7, 0.7)
			ZoomTo(8)
			s.phase, s.at, s.i = "spot", 0, 1
			s.spots = { 0.35, 0.20 }
			ns.db.shoulderCamSpot = s.spots[1]
		end,
		tick = function(s)
			s.at = s.at + s.dt
			if s.at < 2.5 then return end
			local spot = s.spots[s.i]
			local d = Debug()
			local view = ns.ShoulderViewWidth and ns.ShoulderViewWidth() or 1
			local want = spot * math.min(Zoom() * view, ns.SHOULDER_SPOT_HOLD or 7.5) / (d.scale or 1)
			local fits
			if d.paused == "no" then fits = Near(math.abs(Offset()), want, want * 0.06) end
			Verdict(("spot %d%%"):format(spot * 100), fits,
				("offset %.2f, wanted %.2f (zoom %.2f, view width %.3f, size %.2f, paused %s)"):format(math.abs(Offset()),
				want, Zoom(), view, d.scale or 0, Text(d.paused)))
			Shot(("%d spot %d%%"):format(4 + s.i, spot * 100))
			s.i, s.at = s.i + 1, 0
			if s.spots[s.i] then
				ns.db.shoulderCamSpot = s.spots[s.i]
				return
			end
			ns.db.shoulderCamSpot = s.keptSpot
			ZoomTo(s.keptZoom)
			return true
		end }
	-- (Indoors and the quest camera: a pause starting, then ending. kind:
	-- PauseReason's word; want: the seconds it should take.)
	local function PauseStep(index, name, kind, want, go, back)
		return { name = name,
			start = function(s)
				s.want = want()
				Box(("Today %d/5: %s"):format(index, name), go .. "  (or wait 60 s to skip)")
				s.phase = "wait"
			end,
			tick = function(s)
				local paused = Debug().paused
				-- (Our cameras play as their scripts: "script:quest" is the quest camera too.)
				if paused == "script:" .. kind then paused = kind end
				if s.phase == "wait" then
					if paused ~= kind then
						if s.clock > WAIT then Verdict(name .. " out", nil, "never paused for " .. kind) return true end
						return
					end
					s.w, s.at, s.phase = Watch(), 0, "out"
					s.size = math.abs(s.w.first)
					Write(("%s: paused, offset %.2f, wants %.1f s"):format(name, Offset(), s.want))
				elseif s.phase == "out" or s.phase == "in" then
					s.at = s.at + s.dt
					Follow(s.w)
					if s.sample <= 0 then
						s.sample = 0.05
						Write(("%s %s: %.2f s offset %.2f paused %s"):format(name, s.phase, s.at, Offset(), Text(paused)))
					end
					if not s.shot and s.at >= s.want / 2 then
						s.shot = true
						Shot(("%s %s, halfway"):format(name, s.phase))
					end
					if s.phase == "out" then
						if paused ~= kind and s.at < s.want then
							Write(name .. ": pause ended early")
						end
						if s.at < s.want + 1 then return end
						local took = Took(s.w)
						Verdict(name .. " out", s.size > 0.3 and Near(took, s.want, math.max(0.4, s.want * 0.25))
							and math.abs(Offset()) < 0.05,
							("took %.2f s for %.1f, from %.2f to %.2f"):format(took, s.want, s.size, math.abs(Offset())))
						Box(("Today %d/5: %s"):format(index, name), back)
						s.phase = "end"
					end
				end
				if s.phase == "end" then
					if paused == kind then
						if s.clock > WAIT * 3 then Verdict(name .. " back in", nil, "never ended") return true end
						return
					end
					Box(("Today %d/5: %s"):format(index, name), "hands off", 0.7, 0.7, 0.7)
					s.w, s.at, s.phase, s.shot = Watch(), 0, "in", false
				elseif s.phase == "in" and s.at >= s.want + 1 then
					local took = Took(s.w)
					Verdict(name .. " back in", math.abs(Offset()) > 0.3 and Near(took, s.want, math.max(0.4, s.want * 0.25)),
						("took %.2f s for %.1f, now %.2f"):format(took, s.want, math.abs(Offset())))
					return true
				end
			end }
	end
	STEPS[4] = PauseStep(4, "indoors", "indoors", function() return tonumber(ns.db.shoulderCamPauseTime) or 1.5 end,
		"WALK INTO A BUILDING (an inn), then stand still", "WALK BACK OUTSIDE, then stand still")
	STEPS[5] = PauseStep(5, "quest", "quest", function() return tonumber(ns.db.shoulderCamTimeQuest) or 2 end,
		"TALK TO A QUEST GIVER (open a quest)", "CLOSE THE QUEST WINDOW")

	local function End(why)
		if not run then return end
		run.frame:SetScript("OnUpdate", nil)
		ns.db.shoulderCamSide = run.kept.side
		ns.db.shoulderCamSpot = run.kept.spot
		Write(("end: %s | verdicts %s"):format(why, table.concat(run.verdicts, " ")))
		Log(("today: %s, %d lines in db.shoulderTodayRun"):format(why, #ns.db.shoulderTodayRun))
		run = nil
		if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	end
	local function Begin(i)
		local step = STEPS[i]
		run.step = { clock = 0, sample = 0, dt = 0 }
		run.at = i
		Write(("step %d %s"):format(i, step.name))
		step.start(run.step)
	end
	local function Tick(_, elapsed)
		local s = run.step
		s.clock, s.dt, s.sample = s.clock + elapsed, elapsed, s.sample - elapsed
		if STEPS[run.at].tick(s) then
			if STEPS[run.at + 1] and not run.only then
				Begin(run.at + 1)
			else
				local verdicts = table.concat(run.verdicts, " ")
				End("done")
				KitBox("Today run done: /reload, then say check log", verdicts, 0.3, 1, 0.3)
				C_Timer.After(20, function() if not run then KitBoxHide() end end)
			end
		end
	end
	-- (only: a step's name, "quest"..., to run just that one.)
	function ns.ShoulderToday(only)
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder today: stopped")
		end
		if not ns.Setting("shoulderCam") then
			return ns.Print("shoulder today: turn on the Shoulder Cam first")
		end
		ns.db.shoulderTodayRun = {}
		run = { frame = CreateFrame("Frame"), began = GetTime(), verdicts = {},
			kept = { side = ns.db.shoulderCamSide, spot = ns.db.shoulderCamSpot } }
		Write(("start | %s | zoom %.2f | side %s, spot %s | swap %s, self %s, pause %s, quest allowed %s time %s | " ..
			"frames %s, screen %.0f x %.0f"):format(Who(), Zoom(), Text(ns.db.shoulderCamSide), Text(ns.db.shoulderCamSpot),
			Text(ns.db.shoulderCamSwapTime), Text(ns.db.shoulderCamSelfTime), Text(ns.db.shoulderCamPauseTime),
			Text(ns.db.shoulderCamAllowQuest), Text(ns.db.shoulderCamTimeQuest), Text(ns.db.shoulderCamFrames),
			WorldFrame:GetWidth(), WorldFrame:GetHeight()))
		local first = 1
		for i, step in ipairs(STEPS) do
			if step.name == only then first, run.only = i, true end
		end
		run.frame:SetScript("OnUpdate", Tick)
		Begin(first)
		ns.Print("shoulder today: outdoors in a town, on foot; follow the box, a few minutes; type it again to stop")
	end
end

-- profiletest: one run over the Shoulder Cam welcome level (2026-11-15),
-- verdicts and screenshots into db.shoulderProfileRun:
--   cinema: the welcome window opened and its Cinema card clicked, what it
--           leaves noted (layout, camera settings) for the end;
--   demo:   See it first's Shoulder Cam test (as its button runs it): in over
--           your shoulder, a swap, back out; the setting never on, no question;
--   pick:   the Shoulder Cam card clicked: the Shoulder Cam and Frames follow
--           you on, no question, the personal resource display on and up in
--           fights and with an enemy, your portrait not; Forever: its layout;
--   fight:  you fight something: the personal resource display up, your
--           portrait down;
--   back:   Cinema again: the Shoulder Cam off, the camera settings and
--           layout as Cinema had them. Then the profile you started on.
-- A step waiting on you gives up after 2 minutes (CAN'T TELL). Typed again: stops.
do
	local WAIT = 120
	local run
	Running.profiletest = function() return run ~= nil end
	local function Write(text)
		ToKit(text)
		local lines = ns.db.shoulderProfileRun
		if #lines < 6000 then lines[#lines + 1] = ("%.2f %s"):format(GetTime() - run.began, text) end
	end
	local function Verdict(name, ok, detail)
		Write(("VERDICT %s: %s%s"):format(name, ok == nil and "CAN'T TELL" or (ok and "PASS" or "FAIL"),
			detail and (" (" .. detail .. ")") or ""))
		run.verdicts[#run.verdicts + 1] = ok == nil and "?" or (ok and "ok" or "X")
	end
	local function Box(head, line, r, g, b)
		run.boxShown = { head, line, r or 1, g or 0.82, b or 0 }
		KitBox(head, line, r or 1, g or 0.82, b or 0)
	end
	local function Shot(what)
		KitBoxHide()
		C_Timer.After(0.05, function()
			if not run then return end
			local ok = pcall(function() Screenshot() end)
			Write(("screenshot %s at %s: %s"):format(what, date("%m%d%y_%H%M%S"), ok and "taken" or "failed"))
			C_Timer.After(0.3, function() if run and run.boxShown then KitBox(unpack(run.boxShown)) end end)
		end)
	end
	local function Offset() return tonumber(GetCVar(SHOULDER)) or 0 end
	local function Alpha(name)
		local frame = _G[name]
		if not frame then return "none" end
		local okShown, shown = pcall(frame.IsVisible, frame)
		local okAlpha, alpha = pcall(frame.GetEffectiveAlpha, frame)
		if not (okShown and okAlpha) then return "?" end
		if shown ~= true then return "hidden" end
		if issecretvalue and issecretvalue(alpha) then return "secret" end
		-- (Nothing given back, the PRD in a fight on Forever: the first run, 2026-11-15.)
		return type(alpha) == "number" and ("%.2f"):format(alpha) or "?"
	end
	local function Seen(name)
		local value = Alpha(name)
		return tonumber(value) and tonumber(value) > 0.5
	end
	local function Popup()
		return StaticPopup_Visible and StaticPopup_Visible("CINEMATIC_SHOULDER_NOTICE") and true or false
	end
	local CAMERA_SETTINGS = { SHOULDER, CENTERED, REDUCE, "test_cameraTargetFocusInteractEnable",
		"test_cameraTargetFocusEnemyEnable" }
	local function Camera()
		local values = {}
		for _, name in ipairs(CAMERA_SETTINGS) do values[name] = Text(GetCVar(name)) end
		return values
	end
	local function CameraText(values)
		local parts = {}
		for _, name in ipairs(CAMERA_SETTINGS) do parts[#parts + 1] = name .. " " .. Text(values[name]) end
		return table.concat(parts, ", ")
	end
	local function State(label)
		local db = ns.db
		local d = ns.GetShoulderCamDebug and ns.GetShoulderCamDebug() or {}
		Write(("%s: profile %s, layout %s (own %s), shoulderCam %s, noticed %s, popup %s, paused %s | prdOn %s, " ..
			"combat prd %s player %s, enemy prd %s player %s, frames %s | %s"):format(label, Text(ns.ActiveProfile()),
			Text(ns.ActiveLayoutName and ns.ActiveLayoutName()), Text(ns.chardb and ns.chardb.layoutOwn),
			Text(db.shoulderCam), Text(db.shoulderCamNoticed), Text(Popup()), Text(d.paused), Text(db.prdOn),
			Text(db.combatShow and db.combatShow.prd), Text(db.combatShow and db.combatShow.player),
			Text(db.enemyShow and db.enemyShow.prd), Text(db.enemyShow and db.enemyShow.player),
			Text(db.shoulderCamFrames), CameraText(Camera())))
	end
	local function Card(profile)
		for i, level in ipairs(ns.WELCOME_LEVELS) do
			if level.profile == profile then return ns.WelcomeCards()[i] end
		end
	end
	local function Click(profile)
		local card = Card(profile)
		if not card then return false end
		card:Click()
		Write("clicked the " .. profile .. " card")
		return true
	end

	local STEPS = {}
	STEPS[1] = { name = "cinema",
		start = function(s)
			ns.ShowWelcome()
			s.clicked = Click("Cinema")
			Box("Profile 1/5: Cinema", "hands off: the welcome window tries Cinema", 0.7, 0.7, 0.7)
		end,
		tick = function(s)
			if not s.clicked then Verdict("cinema card", false, (ns.WelcomeForever and ns.WelcomeForever.Default) and "no Cinema card: the new welcome window (Forever, retail) has switches, no profile cards (welcomewin tests its Shoulder Cam)" or "no Cinema card") return true end
			if s.clock < 4 then return end
			State("cinema")
			run.cinema = { layout = ns.ActiveLayoutName and ns.ActiveLayoutName(), camera = Camera(),
				shoulderCam = ns.db.shoulderCam }
			Verdict("cinema picked", ns.ActiveProfile() == "Cinema", Text(ns.ActiveProfile()))
			Shot("1 cinema")
			return true
		end }
	STEPS[2] = { name = "demo",
		start = function(s)
			s.wasOn, s.most, s.signs, s.samples = ns.db.shoulderCam, 0, {}, 0
			ns.ShowMe("shoulder", nil, true)
			s.started = ns.ShowMeRunning and ns.ShowMeRunning("shoulder")
			Write(("demo: started %s, blocked %s"):format(Text(s.started), Text(ns.ShowMeBlocked("shoulder", true))))
			Box("Profile 2/5: the test", "hands off: See it first's Shoulder Cam test plays", 0.7, 0.7, 0.7)
		end,
		tick = function(s)
			if not s.started then Verdict("demo runs", nil, "didn't start") return true end
			local value = Offset()
			s.most = math.max(s.most, math.abs(value))
			if math.abs(value) > 0.3 then s.signs[value > 0 and "right" or "left"] = true end
			s.popup = s.popup or Popup()
			s.settingOn = s.settingOn or ns.db.shoulderCam ~= s.wasOn
			if s.sample <= 0 then
				s.sample = 0.1
				Write(("demo: %.1f s offset %s"):format(s.clock, Text(GetCVar(SHOULDER))))
			end
			if not s.shot and s.clock >= 1.5 then s.shot = true Shot("2 demo, over the shoulder") end
			if (ns.ShowMeRunning and ns.ShowMeRunning("shoulder")) and s.clock < 14 then
				s.endedAt = nil
				return
			end
			if s.clock < 2 then return end
			-- (Settled: with the Shoulder Cam on there, it glides back to your side.)
			s.endedAt = s.endedAt or s.clock
			if s.clock - s.endedAt < 2.5 then return end
			Verdict("demo over the shoulder and swapped", s.most > 0.3 and s.signs.left and s.signs.right and true or false,
				("largest %.2f, sides %s%s"):format(s.most, s.signs.left and "left " or "", s.signs.right and "right" or ""))
			local before = tonumber(run.cinema.camera[SHOULDER]) or 0
			Verdict("demo back as before, nothing saved", math.abs(Offset() - before) < 0.05 and not s.settingOn
				and not s.popup, ("offset now %s (before %.2f), setting changed %s, question shown %s"):format(
				Text(GetCVar(SHOULDER)), before, Text(s.settingOn), Text(s.popup)))
			local now, same = Camera(), true
			for _, name in ipairs(CAMERA_SETTINGS) do
				if now[name] ~= run.cinema.camera[name] then same = false end
			end
			Verdict("demo gives the camera back", same, CameraText(now))
			return true
		end }
	STEPS[3] = { name = "pick",
		start = function(s)
			s.clicked = Click("Shoulder Cam")
			Box("Profile 3/5: Shoulder Cam", "hands off: the welcome window tries Shoulder Cam (a reload offer? say no)",
				0.7, 0.7, 0.7)
		end,
		tick = function(s)
			if not s.clicked then Verdict("shoulder card", false, (ns.WelcomeForever and ns.WelcomeForever.Default) and "no Shoulder Cam card: the new welcome window (Forever, retail) has none" or "no Shoulder Cam card") return true end
			s.popup = s.popup or Popup()
			if s.clock < 5 then return end
			State("shoulder")
			local db = ns.db
			Verdict("shoulder picked, no question", ns.ActiveProfile() == "Shoulder Cam" and db.shoulderCam == true
				and db.shoulderCamNoticed == true and not s.popup,
				("profile %s, shoulderCam %s, noticed %s, question %s"):format(Text(ns.ActiveProfile()),
				Text(db.shoulderCam), Text(db.shoulderCamNoticed), Text(s.popup)))
			Verdict("PRD in fights, portrait not", db.prdOn == true and db.combatShow.prd == true
				and db.combatShow.player == false and db.enemyShow.prd == true and db.enemyShow.player == false
				and db.shoulderCamFrames == true)
			local layout = ns.ActiveLayoutName and ns.ActiveLayoutName()
			if ns.isRetail then
				Verdict("retail keeps your layout", layout == run.cinema.layout or layout == (ns.chardb and ns.chardb.layoutOwn),
					("now %s, Cinema's %s"):format(Text(layout), Text(run.cinema.layout)))
			else
				Verdict("Forever: the Shoulder Cam layout", layout == "Shoulder Cam", Text(layout))
			end
			local d = ns.GetShoulderCamDebug and ns.GetShoulderCamDebug() or {}
			if d.paused == "no" then
				Verdict("over your shoulder now", math.abs(Offset()) > 0.3, Text(GetCVar(SHOULDER)))
			else
				Verdict("over your shoulder now", nil, "paused: " .. Text(d.paused))
			end
			Shot("3 shoulder cam picked")
			return true
		end }
	STEPS[4] = { name = "fight",
		start = function()
			Box("Profile 4/5: a fight", "CLOSE the welcome window (X), then ATTACK something and keep fighting")
		end,
		tick = function(s)
			if not InCombatLockdown() then
				if s.clock > WAIT then Verdict("fight", nil, "no fight in 2 minutes") return true end
				s.fightAt = nil
				return
			end
			s.fightAt = s.fightAt or s.clock
			if s.clock - s.fightAt < 3 then return end
			local prd = Alpha("PersonalResourceDisplayFrame")
			local player = Alpha("PlayerFrame")
			Write(("fight: PRD %s, our health bar %s, player frame %s, CineMode %s"):format(prd,
				Alpha("CinematicPersonalResource"), player, Text(ns.cinematic)))
			local prdUp = Seen("PersonalResourceDisplayFrame") or Seen("CinematicPersonalResource")
			Verdict("fight: PRD up, portrait down", prdUp and not Seen("PlayerFrame"),
				("PRD %s, player frame %s"):format(prd, player))
			Shot("4 in a fight")
			return true
		end }
	STEPS[5] = { name = "back",
		start = function()
			Box("Profile 5/5: back to Cinema", "STOP fighting and wait for the fight to end")
		end,
		tick = function(s)
			if not s.switched then
				if InCombatLockdown() then
					if s.clock > WAIT then Verdict("back to Cinema", nil, "the fight never ended") return true end
					s.calmAt = nil
					return
				end
				s.calmAt = s.calmAt or s.clock
				if s.clock - s.calmAt < 2 then return end
				ns.SetProfile("Cinema")
				s.switched, s.at = true, s.clock
				Box("Profile 5/5: back to Cinema", "hands off (a reload offer? say no)", 0.7, 0.7, 0.7)
				return
			end
			if s.clock - s.at < 5 then return end
			State("back")
			local now, same = Camera(), true
			for _, name in ipairs(CAMERA_SETTINGS) do
				if now[name] ~= run.cinema.camera[name] then same = false end
			end
			-- (Your Cinema may have the Shoulder Cam on too: as it had it.)
			Verdict("back: Shoulder Cam and camera as Cinema had them", ns.db.shoulderCam == run.cinema.shoulderCam and same,
				("shoulderCam %s | now %s | Cinema %s"):format(Text(ns.db.shoulderCam), CameraText(now),
				CameraText(run.cinema.camera)))
			local layout = ns.ActiveLayoutName and ns.ActiveLayoutName()
			Verdict("back: Cinema's layout", layout == run.cinema.layout,
				("now %s, Cinema's %s"):format(Text(layout), Text(run.cinema.layout)))
			Shot("5 back on cinema")
			return true
		end }

	local function End(why)
		if not run then return end
		run.frame:SetScript("OnUpdate", nil)
		Write(("end: %s | verdicts %s"):format(why, table.concat(run.verdicts, " ")))
		Log(("profiletest: %s, %d lines in db.shoulderProfileRun"):format(why, #ns.db.shoulderProfileRun))
		local startedOn = run.startedOn
		run = nil
		-- (The profile you were on, back.)
		if startedOn and ns.ActiveProfile() ~= startedOn and not InCombatLockdown() then ns.SetProfile(startedOn) end
	end
	local function Begin(i)
		run.step, run.at = { clock = 0, sample = 0 }, i
		Write(("step %d %s"):format(i, STEPS[i].name))
		STEPS[i].start(run.step)
	end
	local function Tick(_, elapsed)
		local s = run.step
		s.clock, s.sample = s.clock + elapsed, s.sample - elapsed
		if STEPS[run.at].tick(s) then
			if STEPS[run.at + 1] then
				Begin(run.at + 1)
			else
				local verdicts = table.concat(run.verdicts, " ")
				End("done")
				KitBox("Profile run done: /reload, then say check log", verdicts, 0.3, 1, 0.3)
				C_Timer.After(20, function() if not run then KitBoxHide() end end)
			end
		end
	end
	function ns.ShoulderProfileTest()
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder profiletest: stopped")
		end
		if InCombatLockdown() then return ns.Print("shoulder profiletest: not in a fight") end
		ns.db.shoulderProfileRun = {}
		run = { frame = CreateFrame("Frame"), began = GetTime(), verdicts = {}, startedOn = ns.ActiveProfile() }
		Write(("start | %s | client %s | profile %s, layout %s (own %s), noticed %s | %s"):format(Who(),
			ns.isRetail and "retail" or "forever", Text(ns.ActiveProfile()),
			Text(ns.ActiveLayoutName and ns.ActiveLayoutName()), Text(ns.chardb and ns.chardb.layoutOwn),
			Text(ns.db.shoulderCamNoticed), CameraText(Camera())))
		run.frame:SetScript("OnUpdate", Tick)
		Begin(1)
		ns.Print("shoulder profiletest: outdoors, on foot, near something to fight; follow the box; type it again to stop")
	end
end

-- selfpair: the stand-in and the game's target frame of you side by side,
-- in every theme, hands off once you've targeted yourself. For each theme a
-- shot as drawn and one with the bars' numbers on (the game's status text,
-- put back after). Each shot's two rects in screen pixels into
-- db.shoulderSelfPair; Tools/selfpair.py crops and compares them, so every
-- difference shows in one run, not one a run (the user, 2026-11-21: "a test
-- that will not need to be ran 100 times"). The rule checks of selfframe
-- check what I wrote down; this checks against the game itself.
do
	local run
	local driver = CreateFrame("Frame")
	Running.selfpair = function() return run ~= nil end
	local function Write(text)
		ToKit(text)
		local lines = ns.db.shoulderSelfPair
		if issecretvalue and issecretvalue(text) then text = "(a line with a secret value in it)" end
		if #lines < 8000 then lines[#lines + 1] = ("%.2f %s"):format(GetTime() - run.began, text) end
	end
	-- (Each step in the test kit's lasting box on its dark panel, with its
	-- timers: this step, the run, and a countdown on hands-off parts. It was
	-- bare text over the world, gone in 4 s, hard to read on rough ground,
	-- with no idea how long was left, the user, 2026-11-21.)
	local function Prompt(text, seconds)
		ns.Print("Self pair: " .. text)
		-- (A step for you: a sound, so the change from hands-off is heard. Run
		-- 10's clicks step waited 2.5 minutes with no press at all.)
		if not seconds and PlaySound then pcall(PlaySound, type(SOUNDKIT) == "table" and SOUNDKIT.READY_CHECK or 8960) end
		ns.debugNoCopyWindow = true
		run.stepBegan, run.expectEnd = GetTime(), seconds and (GetTime() + seconds) or nil
		if ns.PadTestBox then
			KitBox("Self pair: " .. text, seconds and "Hands off: the test does this part."
				or "No time limit. /cine debug shoulder selfpair again stops it.", 1, 0.82, 0)
		elseif ns.TestPrompt then
			ns.TestPrompt("Self pair: " .. text, 3600)
		end
	end
	local function Plain(...)
		for i = 1, select("#", ...) do
			local v = select(i, ...)
			if type(v) ~= "number" or (issecretvalue and issecretvalue(v)) then return false end
		end
		return true
	end
	local function Art()
		local frame = _G.TargetFrame
		local container = frame and type(frame.TargetFrameContainer) == "table" and frame.TargetFrameContainer
		return container and container.FrameTexture or frame
	end
	-- (A region's rect in screenshot pixels: left, top from the screen's top,
	-- width, height; and pixels per unit of it.)
	local function Pixels(region)
		if not (region and region.GetLeft) then return nil end
		local ok, l, t, w, h = pcall(function() return region:GetLeft(), region:GetTop(), region:GetWidth(), region:GetHeight() end)
		if not (ok and Plain(l, t, w, h)) then return nil end
		local _, high = GetPhysicalScreenSize()
		local k = region:GetEffectiveScale() * high / 768
		return ("%.0f,%.0f,%.0f,%.0f"):format(l * k, high - t * k, w * k, h * k), k
	end
	local function Targeted()
		return UnitExists("target") and ns.Flag(UnitIsUnit("target", "player")) == true
	end
	-- (No AFK camera mid-run: standing through the hands-off parts started it,
	-- which paused Keep the shoulder, and the clicks step's first 36 s of
	-- clicks just targeted you, run 8. Its still timer kept fresh, as
	-- Camera.lua does before a cast, each frame of the run.)
	local function Fresh() if ns.stillSince then ns.stillSince = GetTime() end end
	local function Wait(seconds)
		local untill = GetTime() + seconds
		while GetTime() < untill do Fresh() coroutine.yield() end
	end
	-- (Probes: a region's place and size in its own units; a name strip's
	-- state; a bar's numbers shown or not. The run of 2026-11-21 left these
	-- to guess: ours a little higher, Codex's strip, the numbers late.)
	local function Rect(region)
		if not region then return "none" end
		local ok, l, t, w, h = pcall(function() return region:GetLeft(), region:GetTop(), region:GetWidth(), region:GetHeight() end)
		if not ok then return "error" end
		if not Plain(l, t, w, h) then return "unreadable" end
		return ("%.1f,%.1f %.1fx%.1f"):format(l, t, w, h)
	end
	local function Strip(frame)
		if not (frame and ns.UnitNameStrip) then return "no reader" end
		local ok, strip, kept, tint = pcall(ns.UnitNameStrip, frame)
		if not (ok and strip) then return "none" end
		local okColor, r, g, b = pcall(strip.GetVertexColor, strip)
		local okAlpha, alpha = pcall(strip.GetAlpha, strip)
		return ("shown %s alpha %s color %s held %s tint %s"):format(Text(ns.Flag(strip:IsShown())),
			(okAlpha and Plain(alpha)) and ("%.2f"):format(alpha) or "unreadable",
			(okColor and Plain(r, g, b)) and ("%.2f/%.2f/%.2f"):format(r, g, b) or "unreadable",
			Text(kept), tint and "yes" or "no")
	end
	local function TextShown(bar)
		local text = type(bar) == "table" and (bar.TextString or bar.cineNumbers)
		if type(text) ~= "table" then return "none" end
		local ok, shown = pcall(text.IsShown, text)
		return ok and Text(ns.Flag(shown)) or "error"
	end
	local function Probe(theme)
		local frame, ours = _G.TargetFrame, ns.ShoulderSelfTargetFrame and ns.ShoulderSelfTargetFrame()
		local function Table(v) return type(v) == "table" and v or nil end
		local content = frame and Table(frame.TargetFrameContent)
		local context = content and Table(content.TargetFrameContentContextual)
		local copies = ns.ShoulderSelfTargetAuraCopies and ns.ShoulderSelfTargetAuraCopies() or {}
		Write(("geometry %s: art %s, target frame %s, its auras %s, ours %s, our first icon %s, strata game %s ours %s"):format(
			theme, Rect(Art()), Rect(frame), Rect(context and Table(context.Auras)), Rect(ours), Rect(copies[1]),
			Text(frame and frame:GetFrameStrata()), Text(ours and ours:GetFrameStrata())))
		Write(("strip %s: game %s | ours %s"):format(theme, Strip(frame), Strip(ours)))
		-- (Each bar's numbers from its bar's middle, and their alpha: ours sat 2
		-- px low on the game's look, and went unseen with Codex, run 4.)
		local function Off(bar)
			local text = type(bar) == "table" and bar.TextString
			if type(text) ~= "table" then return "none" end
			local ok, tx, ty, bx, by, a = pcall(function()
				local x, y = text:GetCenter()
				local u, v = bar:GetCenter()
				return x, y, u, v, text:GetAlpha()
			end)
			if not (ok and Plain(tx, ty, bx, by, a)) then return "unreadable" end
			return ("%+.1f,%+.1f alpha %.2f"):format(tx - bx, ty - by, a)
		end
		Write(("numbers spot %s: game health %s, power %s | ours health %s, power %s | buffs on top %s, lift %s"):format(theme,
			Off(frame and frame.healthbar), Off(frame and frame.manabar), Off(ours and ours.healthbar), Off(ours and ours.manabar),
			Text(frame and frame.buffsOnTop), Text(ns.UnitAuraLiftNow and ns.UnitAuraLiftNow(frame))))
		local db = ns.db
		Write(("settings %s: layout %s, shape %s, border %s, name back %s, unit frames %s"):format(theme,
			Text(ns.ThemeLayout and ns.ThemeLayout()), Text(db.ufShape), Text(db.ufBorder), Text(db.ufNameBack),
			Text(ns.StyleOn and ns.StyleOn("ufStyle"))))
	end
	local function Numbers(theme)
		local frame, ours = _G.TargetFrame, ns.ShoulderSelfTargetFrame and ns.ShoulderSelfTargetFrame()
		local health = ours and ns.ShoulderSelfTargetNumbers and select(1, ns.ShoulderSelfTargetNumbers())
		Write(("numbers %s: game health text %s, power text %s | ours %s (status text %s, shown as %s)"):format(theme,
			TextShown(frame and frame.healthbar), TextShown(frame and frame.manabar), Text(health),
			Text(GetCVar("statusText")), Text(GetCVar("statusTextDisplay"))))
	end
	-- (A plain backdrop behind both frames: the world behind them differed,
	-- ours lower down, and buried the real differences in noise.)
	local back -- (made once, the first run)
	-- (Whether an action bar sits where ours would go, off down from the art,
	-- its buffs' rows too: ours under the bars couldn't be compared, q0022,
	-- 2026-12-13. Screen pixels, as each bar has its own scale.)
	local function BarsAt(art, h, off)
		local k = art:GetEffectiveScale()
		local l, r, t = art:GetLeft(), art:GetRight(), art:GetTop()
		if not Plain(l, r, t) then return false end
		local high, low = (t + off) * k, (t + off - h - 75) * k
		for _, name in ipairs({ "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBar5",
			"MultiBar6", "MultiBar7", "StanceBar", "PetActionBar" }) do
			local bar = _G[name]
			if type(bar) == "table" and bar.GetLeft and ns.Flag(bar:IsShown()) then
				local bk = bar:GetEffectiveScale()
				local bl, br, bt, bb = bar:GetLeft(), bar:GetRight(), bar:GetTop(), bar:GetBottom()
				if Plain(bl, br, bt, bb) and bl * bk < r * k and br * bk > l * k and bb * bk < high and bt * bk > low then
					return true
				end
			end
		end
		return false
	end
	local function Backdrop(art, h)
		if not back then
			back = CreateFrame("Frame", nil, UIParent)
			local fill = back:CreateTexture(nil, "BACKGROUND")
			fill:SetAllPoints()
			fill:SetColorTexture(0.32, 0.32, 0.34, 1)
		end
		run.backdrop = back
		back:SetFrameStrata("BACKGROUND")
		back:SetFrameLevel(0)
		back:SetScale(art:GetEffectiveScale() / UIParent:GetEffectiveScale())
		-- (Room over each for buffs on top: two rows, 21 + 3 + 21, and a bit.)
		local low = run.down < 0 and (-run.down + h + 75) or (h + 75)
		local high = run.down < 0 and 75 or (run.down + 75)
		back:ClearAllPoints()
		back:SetPoint("TOPLEFT", art, "TOPLEFT", -25, high)
		back:SetSize(art:GetWidth() + 50, high + low)
		back:Show()
	end
	-- Every part of both frames, at every shot: shown, alpha, place and size
	-- from its frame art's top-left (art units), font, texture, color alpha,
	-- and whether Style (st) or the Show-in rows (rw, the alpha they'd put
	-- back) hold it. And every call that hides one, with where it came from,
	-- all run long. Runs 3 and 4 each lacked the one probe their answer
	-- needed (the user, 2026-11-21: "make it probe everything"); a difference
	-- the compare finds now has its cause in the same log.
	local PARTS = {
		{ "art", { "TargetFrameContainer.FrameTexture" } },
		{ "portrait", { "TargetFrameContainer.Portrait", "portrait" } },
		{ "portrait mask", { "TargetFrameContainer.PortraitMask" } },
		{ "strip", { "TargetFrameContent.TargetFrameContentMain.ReputationColor" } },
		{ "name", { "TargetFrameContent.TargetFrameContentMain.Name", "name" } },
		{ "level", { "TargetFrameContent.TargetFrameContentMain.LevelText" } },
		{ "level ring", { "TargetFrameContent.TargetFrameContentMain.LevelBackgroundCircle" } },
		{ "pvp", { "TargetFrameContent.TargetFrameContentContextual.PvpBackgroundIcon",
			"TargetFrameContent.TargetFrameContentContextual.PvpIcon" } },
		{ "health", { "healthbar" } },
		{ "power", { "manabar" } },
		{ "health text", { "healthbar.TextString" } },
		{ "power text", { "manabar.TextString" } },
	}
	local function Field(root, path)
		local at = root
		for key in path:gmatch("[^%.]+") do
			if type(at) ~= "table" then return nil end
			at = rawget(at, key) or (type(at[key]) == "table" and at[key]) or nil
		end
		return type(at) == "table" and at or nil
	end
	local function Part(frame, paths)
		if type(frame) ~= "table" then return nil end
		for _, path in ipairs(paths) do
			local region = Field(frame, path)
			if region and region.GetObjectType then return region end
		end
	end
	local function Num(v, f) return Plain(v) and (f or "%.2f"):format(v) or "?" end
	local function Info(region, art)
		if not region then return "none" end
		local out = {}
		-- (A secret value as "secret": one in the line broke the whole run, its
		-- join errored, the side-by-side run 12: the health text's anchor.)
		local function Put(k, v)
			local text = (issecretvalue and issecretvalue(v)) and "secret" or tostring(v)
			if issecretvalue and issecretvalue(text) then text = "secret" end
			out[#out + 1] = k .. "=" .. text
		end
		local ok = pcall(function()
			Put("shown", ns.Flag(region:IsShown()) and 1 or 0)
			Put("vis", ns.Flag(region:IsVisible()) and 1 or 0)
			Put("a", Num(region:GetAlpha()))
			if region.GetEffectiveAlpha then Put("ea", Num(region:GetEffectiveAlpha())) end
			local l, t, w, h = region:GetLeft(), region:GetTop(), region:GetWidth(), region:GetHeight()
			local al, at = art and art:GetLeft(), art and art:GetTop()
			if Plain(l, t, w, h) and al and Plain(al, at) then
				local rs = region.GetEffectiveScale and region:GetEffectiveScale() or art:GetEffectiveScale()
				local as = art:GetEffectiveScale()
				Put("x", ("%.1f"):format((l * rs - al * as) / as))
				Put("y", ("%.1f"):format((at * as - t * rs) / as))
				Put("w", ("%.1f"):format(w * rs / as))
				Put("h", ("%.1f"):format(h * rs / as))
			end
			-- (Where a text's words start, from the art's left: its box can be
			-- any width, ours none at all, so the box's edge says nothing.)
			local isText = region.GetObjectType and region:GetObjectType() == "FontString"
			if isText and region.GetStringWidth and Plain(l, w) and art and Plain(art:GetLeft()) then
				local sw, justify = region:GetStringWidth(), region:GetJustifyH()
				if Plain(sw) then
					local rs = region.GetEffectiveScale and region:GetEffectiveScale() or art:GetEffectiveScale()
					local as = art:GetEffectiveScale()
					local start = justify == "LEFT" and l or justify == "RIGHT" and (l + w - sw) or (l + (w - sw) / 2)
					Put("tx", ("%.1f"):format((start * rs - art:GetLeft() * as) / as))
					Put("tw", ("%.1f"):format(sw * rs / as))
				end
			end
			-- (Its drawn height, for the tool's "looks right" check: the mana
			-- numbers stood taller than their bar on both frames, so matching
			-- the game passed them, the user, 2026-11-21. Read even where its
			-- place is secret.)
			if isText and region.GetStringHeight and art then
				local okH, sh = pcall(region.GetStringHeight, region)
				local rs = region.GetEffectiveScale and region:GetEffectiveScale() or art:GetEffectiveScale()
				if okH and Plain(sh) then Put("th", ("%.1f"):format(sh * rs / art:GetEffectiveScale())) end
			end
			-- (A text's anchor: its place is secret with health on it, run 10.)
			if isText and region.GetPoint then
				local okP, point, to, relative, ax, ay = pcall(region.GetPoint, region, 1)
				if okP and point then
					local okN, toName = pcall(function() return type(to) == "table" and to.GetDebugName and to:GetDebugName() or tostring(to) end)
					toName = okN and type(toName) == "string" and toName or "?"
					local function Word(v) return (issecretvalue and issecretvalue(v)) and "secret" or tostring(v) end
					local short = (issecretvalue and issecretvalue(toName)) and "secret" or (toName:match("([^%.]+)$") or "?")
					Put("anchor", ("%s>%s:%s@%s,%s"):format(Word(point), short, Word(relative), Num(ax, "%.1f"), Num(ay, "%.1f")))
				end
			end
			if region.GetFont then
				local file, size = region:GetFont()
				Put("size", Num(size, "%.1f"))
				Put("font", type(file) == "string" and (file:match("([^\\/]+)$") or file) or "?")
				local _, _, _, ca = region:GetTextColor()
				Put("ca", Num(ca))
			elseif region.GetVertexColor then
				local _, _, _, ca = region:GetVertexColor()
				Put("ca", Num(ca))
				local atlas = region.GetAtlas and region:GetAtlas()
				local tex = (type(atlas) == "string" and atlas ~= "" and atlas) or region:GetTexture()
				if type(tex) == "string" then tex = tex:match("([^\\/]+)$") or tex end
				Put("tex", (type(tex) == "string" or Plain(tex)) and tex or "?")
			end
			-- (Its stacking, against its frame art's: drawn under the art, ours
			-- went dull, run 5.)
			if region.GetDrawLayer then
				local layer, sub = region:GetDrawLayer()
				Put("layer", tostring(layer) .. (sub and (":" .. sub) or ""))
			end
			if region.GetBlendMode then Put("blend", tostring(region:GetBlendMode())) end
			-- (A frame's own level, a texture's or text's frame's: a bar read
			-- its parent's, and looked under the art when it wasn't, run 8.)
			local own = region.IsObjectType and region:IsObjectType("Frame") and region
			local parent = own or (region.GetParent and region:GetParent())
			local artParent = art and art.GetParent and art:GetParent()
			if parent and artParent and parent.GetFrameLevel then
				Put("lvl", parent:GetFrameLevel() - artParent:GetFrameLevel())
			end
			Put("st", ns.UnitStyleHeld and ns.UnitStyleHeld(region) and 1 or 0)
			local held = ns.unitPartsHidden and ns.unitPartsHidden[region]
			Put("rw", held and Num(held) or "-")
		end)
		if not ok then Put("error", 1) end
		return table.concat(out, " ")
	end
	local traceCounts, traced, traceTotal = {}, {}, 0
	local function Trace(label, call, detail)
		if not run or traceTotal >= 600 then return end
		traceCounts[label] = (traceCounts[label] or 0) + 1
		if traceCounts[label] > 4 then return end
		traceTotal = traceTotal + 1
		-- (ns.Stack: "" where the game hides it, inside its own secret work on
		-- its target frame; read straight it errored, q0022, 2026-12-13.)
		local stack = ns.Stack(4, 6, 0)
		if stack == "" then stack = "a hidden caller" end
		stack = stack:gsub("Interface/AddOns/", ""):gsub("\n", " < ")
		Write(("trace %s %s %s(%s) from %s"):format(run.theme or "?", label, call, detail, stack))
	end
	local function HookParts()
		local frames = { { "game", _G.TargetFrame }, { "ours", ns.ShoulderSelfTargetFrame and ns.ShoulderSelfTargetFrame() } }
		for _, each in ipairs(frames) do
			for _, part in ipairs(PARTS) do
				local region = Part(each[2], part[2])
				if region and not traced[region] then
					traced[region] = true
					local label = each[1] .. " " .. part[1]
					hooksecurefunc(region, "SetAlpha", function(_, a) if Plain(a) and a < 0.05 then Trace(label, "SetAlpha", a) end end)
					if region.Hide then hooksecurefunc(region, "Hide", function() Trace(label, "Hide", "") end) end
					if region.SetShown then
						hooksecurefunc(region, "SetShown", function(_, on) if on == false then Trace(label, "SetShown", "false") end end)
					end
					if region.SetVertexColor then
						hooksecurefunc(region, "SetVertexColor", function(_, _, _, _, a) if Plain(a) and a < 0.05 then Trace(label, "SetVertexColor", "alpha " .. a) end end)
					end
					if region.SetTextColor then
						hooksecurefunc(region, "SetTextColor", function(_, _, _, _, a) if Plain(a) and a < 0.05 then Trace(label, "SetTextColor", "alpha " .. a) end end)
					end
					-- (Who moves the level and the name: ours' level sat 2.5 units
					-- off the game's in Codex only, run 9.)
					if (part[1] == "level" or part[1] == "name") and region.SetPoint then
						hooksecurefunc(region, "SetPoint", function(_, point, to, relative, x, y)
							local toName = type(to) == "table" and (to.GetDebugName and to:GetDebugName() or "a frame") or tostring(to)
							Trace(label, "SetPoint", ("%s %s %s %s,%s"):format(tostring(point), toName, tostring(relative), tostring(x), tostring(y)))
						end)
					end
				end
			end
		end
	end
	-- (Every part in the target frame's contextual layer by its name, shown
	-- ones only: the game's PvP flag wasn't its PvpIcon, run 14; once a theme.)
	local function Contextual(shot, label, frame, art)
		local content = type(frame) == "table" and type(frame.TargetFrameContent) == "table" and frame.TargetFrameContent
		local context = content and type(content.TargetFrameContentContextual) == "table" and content.TargetFrameContentContextual
		if not context then return end
		local names = {}
		for key, value in pairs(context) do
			if type(key) == "string" and type(value) == "table" and value.GetObjectType and value.IsShown then names[#names + 1] = key end
		end
		table.sort(names)
		for _, key in ipairs(names) do
			local region = context[key]
			local okS, shown = pcall(region.IsVisible, region)
			if okS and ns.Flag(shown) then
				Write(("context %s %s %s | %s"):format(shot, label, key, Info(region, art)))
			end
		end
	end
	local function ProbeAll(shot)
		local game, ours = _G.TargetFrame, ns.ShoulderSelfTargetFrame and ns.ShoulderSelfTargetFrame()
		local gameArt, oursArt = Part(game, PARTS[1][2]), Part(ours, PARTS[1][2])
		if run.contextFor ~= run.theme then
			run.contextFor = run.theme
			-- (Guarded: a probe must never stop the run, run 12.)
			pcall(Contextual, shot, "game", game, gameArt)
			pcall(Contextual, shot, "ours", ours, oursArt)
		end
		for _, part in ipairs(PARTS) do
			Write(("part %s %s | game %s | ours %s"):format(shot, part[1], Info(Part(game, part[2]), gameArt),
				Info(Part(ours, part[2]), oursArt)))
		end
		-- (Each theme's trace count starts again with its first shot.)
		wipe(traceCounts)
	end
	local function OnTop() return _G.TargetFrame and _G.TargetFrame.buffsOnTop == true end
	local function Shot(theme, kind)
		-- (Its buffs over the frame or under it: Tools/selfpair.py crops by it.)
		if OnTop() then kind = "ontop-" .. kind end
		local game = Pixels(Art())
		local ours, k = Pixels(ns.ShoulderSelfTargetFrame and ns.ShoulderSelfTargetFrame())
		local name = date("%m%d%y_%H%M%S")
		HookParts()
		ProbeAll(name)
		local ok = pcall(function() Screenshot() end)
		run.shots = run.shots + 1
		Write(("shot %s theme %s kind %s game %s ours %s px %.4f%s"):format(name, theme, kind, game or "none",
			ours or "none", k or 0, ok and "" or " (screenshot failed)"))
	end
	local function Body()
		if not Targeted() then
			Prompt("target yourself (your Target Self key, F1)")
			Write("waiting for you to target yourself")
			while not Targeted() do coroutine.yield() end
		end
		Wait(0.6)
		-- (Ours under the game's, or over it with no room under: clear of its
		-- buff rows either way.)
		local art = Art()
		local h, bottom = art:GetHeight(), art:GetBottom()
		run.down = (Plain(h, bottom) and bottom > h + 160) and -(h + 80) or (h + 80)
		if run.down < 0 and BarsAt(art, h, run.down) and not BarsAt(art, h, h + 80) then
			local top, screen = art:GetTop(), UIParent:GetTop()
			if Plain(top, screen) and (top + h + 155) * art:GetEffectiveScale() < screen * UIParent:GetEffectiveScale() then
				run.down = h + 80
			end
		end
		-- (A whole number of screen pixels apart: 148 units were 177.6 px, half
		-- a pixel off in every compare, the run of 2026-11-21.)
		local _, high = GetPhysicalScreenSize()
		local k = art:GetEffectiveScale() * high / 768
		run.down = (run.down < 0 and -1 or 1) * math.floor(math.abs(run.down) * k + 0.5) / k
		Backdrop(art, h)
		local themes = ns.StyleThemeList()
		-- ("selfpair quick": the game's own look and one themed look only, no
		-- Codex passes: a check of one fix in seconds, not the whole sweep.)
		if run.quick then
			local keep = {}
			for _, theme in ipairs(themes) do
				if theme.key == "game" or theme.key == "fel" then keep[#keep + 1] = theme end
			end
			themes = keep
		end
		Write(("themes %d, ours %s the game's by %.0f"):format(#themes, run.down < 0 and "under" or "over", math.abs(run.down)))
		Prompt(("hands off: %d themes"):format(#themes), #themes * 5.6 + 4.5)
		Wait(4.5)
		for _, theme in ipairs(themes) do
			if InCombatLockdown() then return "a fight started (themes can't change in one)" end
			if not Targeted() then
				Prompt("target yourself again")
				while not Targeted() do coroutine.yield() end
				Wait(0.6)
			end
			run.theme = theme.key
			ns.ApplyStyleTheme(theme.key, true)
			SetCVar("statusText", "0")
			Wait(0.8)
			if not ns.ShoulderSelfTargetBeside(run.down) then Write("theme " .. theme.key .. ": ours didn't come up") end
			Wait(0.8)
			Probe(theme.key)
			Shot(theme.key, "plain")
			Wait(1.0)
			SetCVar("statusText", "1")
			Wait(1.0)
			ns.ShoulderSelfTargetBeside(run.down)
			Wait(0.8)
			Numbers(theme.key)
			Shot(theme.key, "numbers")
			Wait(1.0)
		end
		-- (Codex again, straight after the game's own look: its name strip and
		-- numbers were hidden on the game's frame after Reel. Left over from the
		-- theme before, or Codex's own? What holds each part, both times.)
		if InCombatLockdown() then return "a fight started (themes can't change in one)" end
		-- (Buffs on Top the other way, three themes, then back: you flip it in
		-- Edit Mode. The user asked, 2026-11-21: "have you considered buffs on
		-- top?" The test flipping it itself (the frame's buffsOnTop, then its
		-- aura layout) tainted the target frame: the game's layout then
		-- compared its secret row count and errored (TargetFrame.lua:577, run
		-- 6, rule forever.targetframe.buffsontop-addon-taint). Edit Mode only.)
		local function Settled(want)
			local edit = _G.EditModeManagerFrame
			return OnTop() == want and not (edit and edit:IsShown()) and Targeted()
		end
		local start = OnTop()
		local function Ask(want)
			Prompt(("Press Open Edit Mode (or Esc > Edit Mode), click your Target Frame, %s Buffs on Top, close Edit Mode (target yourself again if it's gone)"):format(
				want and "tick" or "untick"))
			-- (A button opens Edit Mode with your click: nothing tainted, rule
			-- forever.targetframe.buffsontop-addon-taint.)
			-- (In a kit run, on its row with Skip step and Stop.)
			if KitRun() then KitRun():Buttons({ { kind = "editmode" } })
			elseif ns.TestKit and ns.TestKit.ShowButtons then ns.TestKit.ShowButtons({ { kind = "editmode" } }) end
			Write(("asked: Buffs on Top %s"):format(want and "on" or "off"))
			while not Settled(want) do
				if InCombatLockdown() then return false end
				coroutine.yield()
			end
			if KitRun() then KitRun():Buttons()
			elseif ns.TestKit and ns.TestKit.HideButtons then ns.TestKit.HideButtons() end
			Write(("Buffs on Top %s now"):format(want and "on" or "off"))
			Wait(1.0)
			return true
		end
		-- (Opt-in, "selfpair ontop": two trips to Edit Mode each run, for a
		-- layout measured in runs 4-6; only needed when that code changes.
		-- The user, 2026-11-21.)
		if not run.ontop then
			Write(("Buffs on Top the other way: skipped (as you have it: %s; /cine debug shoulder selfpair ontop checks both)"):format(
				start and "on" or "off"))
		end
		if run.ontop and not Ask(not start) then return "a fight started (themes can't change in one)" end
		if run.ontop then Prompt("hands off: three themes the other way", 3 * 2.8) end
		for _, key in ipairs(run.ontop and { "game", "fel", "slate" } or {}) do
			run.theme = key .. "-flipped"
			ns.ApplyStyleTheme(key, true)
			SetCVar("statusText", "0")
			Wait(0.8)
			ns.ShoulderSelfTargetBeside(run.down)
			Wait(0.8)
			Probe(key .. "-flipped")
			Shot(key, "plain")
			Wait(1.0)
		end
		if run.ontop and not Ask(start) then return "a fight started (themes can't change in one)" end
		if run.quick then
			Write("codex passes: skipped (quick)")
			if not run.clicks then
				Write("clicks: skipped (/cine debug shoulder selfpair clicks checks them)")
				return "done"
			end
		end
		if not run.quick then Prompt("hands off: Codex twice", 2 * 4.5) end
		for _, pass in ipairs(run.quick and {} or { { "reel", "codex", "afterreel" }, { "game", "codex", "aftergame" } }) do
			ns.ApplyStyleTheme(pass[1], true)
			SetCVar("statusText", "1")
			Wait(1.0)
			run.theme = "codex-" .. pass[3]
			ns.ApplyStyleTheme(pass[2], true)
			Wait(1.0)
			ns.ShoulderSelfTargetBeside(run.down)
			Wait(0.8)
			Probe("codex-" .. pass[3])
			Numbers("codex-" .. pass[3])
			for _, part in ipairs({ "NameBack", "Numbers" }) do
				local ok, lines = pcall(ns.UnitPartDebug or function() return {} end, part)
				for _, line in ipairs(ok and lines or { "error: " .. tostring(lines) }) do
					if line:find("^TargetFrame") or line:find("^apply") then Write(("parts codex-%s %s: %s"):format(pass[3], part, line)) end
				end
			end
			Shot("codex", pass[3])
			Wait(1.0)
		end
		-- (Opt-in, "selfpair clicks": passed in runs 7-10 and 15; the user,
		-- 2026-11-21: "we dont need to test all the time".)
		if not run.clicks then
			Write("clicks: skipped (/cine debug shoulder selfpair clicks checks them)")
			return "done"
		end
		-- (Clicking yourself on and on, the option on: it and its menu button
		-- stay up, as the game keeps you targeted; Esc puts both away. They
		-- toggled out of step: it blinked, and came up with no Esc, the
		-- user's report, 2026-11-21.)
		pcall(ns.ShoulderSelfTargetBeside, nil)
		if run.backdrop then run.backdrop:Hide() end
		ns.ApplyStyleTheme(run.kept and run.kept.styleTheme or "game", true)
		ns.db.shoulderCamFakeSelf = true
		-- (Shoulder Cam everywhere for the step, put back at the end: indoors
		-- it was off, so the option paused and the step couldn't start, run 13.)
		if run.alwaysWas == nil then run.alwaysWas = ns.db.shoulderCamAlways == true end
		ns.db.shoulderCamAlways = true
		-- (And on through every event camera: the cozy camera at a fire paused
		-- it, run 14, as the AFK camera had, run 8. Each put back at the end.)
		run.allowWas = run.allowWas or {}
		for _, key in ipairs({ "shoulderCamAllowVista", "shoulderCamAllowFish", "shoulderCamAllowCozy", "shoulderCamAllowAFK",
			"shoulderCamAllowTele", "shoulderCamAllowYours", "shoulderCamAllowWalk", "shoulderCamAllowRun",
			"shoulderCamAllowQuest", "shoulderCamAllowChat" }) do
			if run.allowWas[key] == nil then run.allowWas[key] = ns.db[key] == true end
			ns.db[key] = true
		end
		Wait(1.5)
		if InCombatLockdown() then return "a fight started" end
		-- (Waits till the option's on; still paused after a moment: why, in the box.)
		local function OptionOn()
			local state = ns.ShoulderFakeSelfState and ns.ShoulderFakeSelfState() or {}
			return state.want, state.why
		end
		local on, why = OptionOn()
		if not on then
			Write("clicks: the option's paused (" .. Text(why) .. "), waiting")
			Prompt(("Keep the shoulder is paused (%s): stand up, dismount or step outside till this goes on"):format(Text(why)))
			while not OptionOn() do
				if InCombatLockdown() then return "a fight started" end
				coroutine.yield()
			end
			Wait(0.5)
		end
		local menu = ns.ShoulderSelfTargetMenu and ns.ShoulderSelfTargetMenu()
		local stand = ns.ShoulderSelfTargetFrame and ns.ShoulderSelfTargetFrame()
		local from = ns.ShoulderSelfTargetSelects and ns.ShoulderSelfTargetSelects() or 0
		Prompt("LEFT-CLICK YOUR PLAYER FRAME 5 TIMES (slowly)")
		local option = ns.ShoulderFakeSelfState and ns.ShoulderFakeSelfState() or {}
		Write(("clicks: asked for 5 selects (the option %s: %s)"):format(option.want and "on" or "NOT ON", Text(option.why)))
		-- (Every press in this step: what's under the mouse, our button's state,
		-- your target. Run 9's first counted select came 2 minutes after the
		-- ask, the option on, with no trace of the clicks before: you were
		-- already targeted, so one on the game's frame changes nothing.)
		local presses = CreateFrame("Frame")
		local pressCount = 0
		presses:RegisterEvent("GLOBAL_MOUSE_DOWN")
		presses:SetScript("OnEvent", function(_, _, button)
			if not run or pressCount >= 30 then return end
			pressCount = pressCount + 1
			local state = ns.ShoulderFakeSelfState and ns.ShoulderFakeSelfState() or {}
			local fake = state.button
			local focus = ns.MouseFocus and ns.MouseFocus()
			local name = focus and (focus.GetDebugName and focus:GetDebugName() or focus.GetName and focus:GetName())
			Write(("clicks: press %d %s on %s | our button %s, under the mouse %s, at %s | option %s (%s) | target %s"):format(
				pressCount, tostring(button), Text(name or "the world"), fake and (fake:IsShown() and "shown" or "hidden") or "none",
				Text(fake and ns.Flag(fake:IsMouseOver())), Text(state.rect), Text(state.want), Text(state.why),
				UnitExists("target") and (ns.Flag(UnitIsUnit("target", "player")) and "you" or "someone") or "none"))
		end)
		local blinks, seen = 0, from
		while (ns.ShoulderSelfTargetSelects() - from) < 5 do
			if InCombatLockdown() then return "a fight started" end
			local now = ns.ShoulderSelfTargetSelects()
			if now ~= seen then
				seen = now
				Wait(0.4)
				local up = stand and stand:IsShown() or false
				local menuUp = menu and menu:IsShown() or false
				Write(("clicks: select %d: ours %s, its menu button %s"):format(now - from, up and "up" or "DOWN",
					menuUp and "up" or "AWAY"))
				if not (up and menuUp) then blinks = blinks + 1 end
			end
			coroutine.yield()
		end
		Wait(0.6)
		presses:UnregisterAllEvents()
		stand = ns.ShoulderSelfTargetFrame and ns.ShoulderSelfTargetFrame()
		Write(("clicks %s: 5 selects, %d with it or its menu button away; %d presses in the step"):format(
			blinks == 0 and "PASS" or "FAIL", blinks, pressCount))
		Prompt("PRESS ESC")
		while stand and stand:IsShown() and menu and menu:IsShown() do
			if InCombatLockdown() then return "a fight started" end
			coroutine.yield()
		end
		Wait(0.6)
		local up = stand and stand:IsShown() or false
		local menuUp = menu and menu:IsShown() or false
		local gameMenu = type(_G.GameMenuFrame) == "table" and _G.GameMenuFrame:IsShown() or false
		Write(("esc %s: ours %s, its menu button %s, the game's Esc menu %s"):format((not up and not menuUp) and "PASS" or "FAIL",
			up and "STILL UP" or "away", menuUp and "STILL UP" or "away", gameMenu and "opened too" or "not opened"))
		return "done"
	end
	local function End(why)
		if not run then return end
		local ended = run
		pcall(ns.ShoulderSelfTargetBeside, nil)
		if ended.alwaysWas ~= nil then ns.db.shoulderCamAlways = ended.alwaysWas end
		for key, was in pairs(ended.allowWas or {}) do ns.db[key] = was end
		if ns.ShoulderSelfTargetIconCrop then ns.ShoulderSelfTargetIconCrop(nil) end
		if ended.backdrop then ended.backdrop:Hide() end
		SetCVar("statusText", ended.statusText or "0")
		ns.db.shoulderCamFakeSelf = ended.option
		local function Back()
			if ns.RestoreStyleSnapshot and ended.kept then ns.RestoreStyleSnapshot(ended.kept) end
		end
		if InCombatLockdown() then
			local wait = CreateFrame("Frame")
			wait:RegisterEvent("PLAYER_REGEN_ENABLED")
			wait:SetScript("OnEvent", function(self) self:UnregisterAllEvents() Back() end)
		else
			Back()
		end
		Write(("end: %s, %d shots; your option back to %s, status text back to %s, your theme back to %s"):format(
			why, ended.shots, Text(ended.option), Text(ended.statusText), Text(ended.kept and ended.kept.styleTheme)))
		ns.SetOnUpdate(driver, nil)
		run = nil
		Log(("selfpair: %s, %d lines in db.shoulderSelfPair"):format(why, #ns.db.shoulderSelfPair))
		local took = type(ns.PadTestTime) == "function" and ns.PadTestTime(GetTime() - ended.began) or "?"
		if not kitMode and ns.PadTestBoxClock then ns.PadTestBoxClock(function() return "took " .. took end) end
		local good = why == "done"
		if ns.PadTestBox then
			KitBox(("Self pair %s (%s)"):format(good and "DONE" or "stopped", why), "/reload, then say \"check log\".",
				good and 0.3 or 1, good and 1 or 0.6, 0.3)
			C_Timer.After(60, function() if not run and ns.PadTestBoxHide then KitBoxHide() end end)
		else
			ns.Print(("Self pair: done (%s). /reload, then tell Claude 'check log'"):format(why))
		end
	end
	function ns.ShoulderSelfPair(rest)
		if run then return End("stopped") end
		if InCombatLockdown() then
			ns.Print("shoulder selfpair: out of a fight only (themes can't change in one)")
			return
		end
		if not (ns.ShoulderSelfTargetBeside and ns.StyleThemeList and ns.ApplyStyleTheme and ns.StyleSnapshot) then
			ns.Print("shoulder selfpair: this copy has no side-by-side mode or no themes")
			return
		end
		ns.db.shoulderSelfPair = {}
		run = { began = GetTime(), option = ns.db.shoulderCamFakeSelf, statusText = GetCVar("statusText"),
			kept = ns.StyleSnapshot(), shots = 0, ontop = type(rest) == "string" and rest:lower():find("ontop") ~= nil,
			clicks = type(rest) == "string" and rest:lower():find("clicks") ~= nil,
			quick = type(rest) == "string" and rest:lower():find("quick") ~= nil }
		local timed = run
		-- (In a kit run, the kit's own timers stay.)
		if not KitRun() and ns.PadTestBoxClock and type(ns.TestKit) == "table" and ns.TestKit.Clock then
			ns.PadTestBoxClock(function() return ns.TestKit.Clock(timed) end)
		end
		-- (The option off: your Target Self key targets you, the game's frame up.)
		ns.db.shoulderCamFakeSelf = false
		local wide, high = GetPhysicalScreenSize()
		Write(("start | %s | screen %dx%d | your theme %s | status text %s, shown as %s | your option %s | Buffs on Top %s, both ways %s"):format(
			ns.isRetail and "retail" or "Forever", wide, high, Text(ns.db.styleTheme), Text(GetCVar("statusText")),
			Text(GetCVar("statusTextDisplay")), Text(run.option), Text(OnTop()), run.ontop and "yes" or "no (add ontop)") .. (run.clicks and " | clicks yes" or " | clicks no (add clicks)"))
		local co = coroutine.create(Body)
		ns.SetOnUpdate(driver, function()
			if not run then return end
			Fresh()
			local ok, result = coroutine.resume(co)
			if not ok then
				Write("error: " .. tostring(result))
				return End("error")
			end
			if coroutine.status(co) == "dead" then End(result or "done") end
		end)
	end
end

-- selfdump: every part of the game's target frame of you, and of ours (Keep
-- the shoulder when selecting yourself), read the same way, for a diff
-- offline ("think of all possible parts of the unit frame. plan it out", user
-- 2026-11-20). Read only. Nothing is picked from a list of parts: each frame
-- is walked, every child frame and region, shown or not, each a line: its
-- path, type, shown, alpha, layer, place in the frame's own units, points, and
-- what its type has (art, color, font, bar, swirl settings, mouse, scripts,
-- plain fields). Plus your auras in the game's order, the settings that
-- change the frame (CVars), and what a hover shows (a buff, the frame). The
-- game's frame out of a fight (the option can't be turned off in one); ours
-- out of a fight and in one. Into db.shoulderSelfDump.
do
	local MOST_LINES, MOST_PER_DUMP, MOST_DEPTH = 9000, 1800, 12
	local run
	local function Secret(v) return issecretvalue and issecretvalue(v) or false end
	Running.selfdump = function() return run ~= nil end
	local function Write(text)
		ToKit(text)
		local lines = ns.db.shoulderSelfDump
		if Secret(text) then text = "(a line with a secret value in it)" end
		if #lines < MOST_LINES then lines[#lines + 1] = ("%.2f %s"):format(GetTime() - run.began, text) end
	end
	local function Box(head, line) KitBox(head, line, 1, 0.82, 0) end
	-- (Any value as text: a secret one says so, numbers to two places.)
	local function V(v)
		if Secret(v) then return "secret" end
		if type(v) == "number" then
			if v == math.floor(v) then return tostring(v) end
			return ("%.2f"):format(v)
		end
		if type(v) == "table" or type(v) == "userdata" then
			local ok, name = pcall(function() return v.GetName and v:GetName() end)
			return ok and type(name) == "string" and not Secret(name) and name or type(v)
		end
		return Text(v)
	end
	-- (A method's results, nil where it's missing or errors.)
	local function Ask(obj, method, ...)
		local ok, fn = pcall(function() return obj[method] end)
		if not (ok and type(fn) == "function") then return nil end
		local out = { pcall(fn, obj, ...) }
		if not out[1] then return nil end
		return unpack(out, 2, table.maxn(out))
	end
	local function List(...)
		local out = {}
		for i = 1, select("#", ...) do out[#out + 1] = V((select(i, ...))) end
		return table.concat(out, "/")
	end
	local function Plain(v) return type(v) == "number" and not Secret(v) end
	-- Its place in the walked frame's own units, from its top-left.
	local function Rect(obj, root)
		local l, t, w, h = Ask(obj, "GetLeft"), Ask(obj, "GetTop"), Ask(obj, "GetWidth"), Ask(obj, "GetHeight")
		local s = Ask(obj, "GetEffectiveScale") or (Ask(obj, "GetParent") and Ask(Ask(obj, "GetParent"), "GetEffectiveScale"))
		if not (Plain(l) and Plain(t) and Plain(w) and Plain(h) and Plain(s) and root.s) then
			return ("rect ?(%s)"):format(List(l, t, w, h))
		end
		return ("rect %.1f,%.1f %.1fx%.1f"):format((l * s - root.l) / root.s, (root.t - t * s) / root.s, w * s / root.s,
			h * s / root.s)
	end
	local function Points(obj)
		local out = {}
		-- (How many can be secret: the game's frame on Forever, the first run.)
		local count = Ask(obj, "GetNumPoints")
		if not Plain(count) then return "points " .. V(count) end
		for i = 1, count do
			local point, to, toPoint, x, y = Ask(obj, "GetPoint", i)
			local name = to and (run.pathOf[to] or V(to)) or "screen"
			out[#out + 1] = ("%s>%s:%s %s,%s"):format(V(point), name, V(toPoint), V(x), V(y))
		end
		return #out > 0 and ("points " .. table.concat(out, "; ")) or "no points"
	end
	-- (Its own plain fields: a button's aura id, its unit, the frame's Edit Mode
	-- choices. A small table of plain fields too, one level: buttonInfo.)
	local function Fields(obj)
		local out, tables = {}, 0
		local ok = pcall(function()
			for key, value in pairs(obj) do
				if type(key) == "string" and #out < 30 then
					local kind = type(value)
					if kind == "number" or kind == "string" or kind == "boolean" then
						out[#out + 1] = key .. "=" .. V(value)
					elseif kind == "table" and tables < 6 and not (value.GetObjectType) then
						local inner, n = {}, 0
						for k2, v2 in pairs(value) do
							n = n + 1
							if n > 20 then inner = nil break end
							local k2t = type(v2)
							if type(k2) == "string" and (k2t == "number" or k2t == "string" or k2t == "boolean") then
								inner[#inner + 1] = k2 .. "=" .. V(v2)
							end
						end
						if inner and #inner > 0 then
							table.sort(inner)
							tables = tables + 1
							out[#out + 1] = key .. "={" .. table.concat(inner, ",") .. "}"
						end
					end
				end
			end
		end)
		if not ok or #out == 0 then return nil end
		table.sort(out)
		return "fields " .. table.concat(out, " ")
	end
	local function Art(texture)
		if not texture then return "none" end
		local atlas, file = Ask(texture, "GetAtlas"), Ask(texture, "GetTexture")
		return ("atlas %s file %s coords %s color %s desat %s blend %s masks %s"):format(V(atlas), V(file),
			List(Ask(texture, "GetTexCoord")), List(Ask(texture, "GetVertexColor")), V(Ask(texture, "IsDesaturated")),
			V(Ask(texture, "GetBlendMode")), V(Ask(texture, "GetNumMaskTextures")))
	end
	local function Line(obj, path, root, depth)
		local kind = Ask(obj, "GetObjectType") or "?"
		local parts = { ("%s %s %s"):format(path, kind, depth > 0 and "" or "(root)"),
			("shown %s visible %s alpha %s"):format(V(Ask(obj, "IsShown")), V(Ask(obj, "IsVisible")), V(Ask(obj, "GetAlpha"))) }
		if Ask(obj, "GetDrawLayer") then
			parts[#parts + 1] = "layer " .. List(Ask(obj, "GetDrawLayer"))
		else
			parts[#parts + 1] = ("strata %s level %s scale %s"):format(V(Ask(obj, "GetFrameStrata")),
				V(Ask(obj, "GetFrameLevel")), V(Ask(obj, "GetScale")))
		end
		parts[#parts + 1] = Rect(obj, root)
		parts[#parts + 1] = Points(obj)
		if kind == "Texture" or kind == "MaskTexture" or kind == "Line" then
			parts[#parts + 1] = Art(obj)
		elseif kind == "FontString" then
			local file, size, flags = Ask(obj, "GetFont")
			parts[#parts + 1] = ("text %s font %s %s %s justify %s/%s color %s shadow %s %s scale %s wrap %s"):format(
				V(Ask(obj, "GetText")), V(file), V(size), V(flags), V(Ask(obj, "GetJustifyH")), V(Ask(obj, "GetJustifyV")),
				List(Ask(obj, "GetTextColor")), List(Ask(obj, "GetShadowOffset")), List(Ask(obj, "GetShadowColor")),
				V(Ask(obj, "GetTextScale")), V(Ask(obj, "CanWordWrap")))
		end
		if kind == "StatusBar" then
			parts[#parts + 1] = ("bar %s color %s range %s value %s orient %s reverse %s"):format(
				Art(Ask(obj, "GetStatusBarTexture")), List(Ask(obj, "GetStatusBarColor")), List(Ask(obj, "GetMinMaxValues")),
				V(Ask(obj, "GetValue")), V(Ask(obj, "GetOrientation")), V(Ask(obj, "GetReverseFill")))
		elseif kind == "Cooldown" then
			parts[#parts + 1] = ("swirl reverse %s edge %s swipe %s bling %s times %s numbers hidden %s edge scale %s rotation %s aura time %s"):format(
				V(Ask(obj, "GetReverse")), V(Ask(obj, "GetDrawEdge")), V(Ask(obj, "GetDrawSwipe")), V(Ask(obj, "GetDrawBling")),
				List(Ask(obj, "GetCooldownTimes")), V(Ask(obj, "GetHideCountdownNumbers")), V(Ask(obj, "GetEdgeScale")),
				V(Ask(obj, "GetRotation")), V(Ask(obj, "GetUseAuraDisplayTime")))
		end
		if kind ~= "Texture" and kind ~= "MaskTexture" and kind ~= "FontString" and kind ~= "Line" then
			local scripts = {}
			for _, name in ipairs({ "OnEnter", "OnLeave", "OnClick", "OnMouseDown", "OnMouseUp", "OnUpdate", "OnShow" }) do
				if Ask(obj, "HasScript", name) and Ask(obj, "GetScript", name) then scripts[#scripts + 1] = name end
			end
			parts[#parts + 1] = ("mouse %s click %s motion %s scripts %s"):format(V(Ask(obj, "IsMouseEnabled")),
				V(Ask(obj, "IsMouseClickEnabled")), V(Ask(obj, "IsMouseMotionEnabled")),
				#scripts > 0 and table.concat(scripts, ",") or "none")
			local unit, kindAttr = Ask(obj, "GetAttribute", "unit"), Ask(obj, "GetAttribute", "type")
			if unit or kindAttr then parts[#parts + 1] = ("attributes unit %s type %s"):format(V(unit), V(kindAttr)) end
		end
		parts[#parts + 1] = Fields(obj)
		return table.concat(parts, " | ")
	end
	-- (A child's name in its parent: its key there, else its global name less
	-- the parent's, else its type and place.)
	local function KeyIn(parent, child)
		local found
		pcall(function()
			for key, value in pairs(parent) do
				if value == child and type(key) == "string" then found = key return end
			end
		end)
		return found
	end
	local function Walk(obj, path, root, depth, count)
		if run.seen[obj] or count.n >= MOST_PER_DUMP then return end
		run.seen[obj] = true
		run.pathOf[obj] = path
		count.n = count.n + 1
		-- (One part's read failing is a line of its own, not the end of the run.)
		local ok, line = pcall(Line, obj, path, root, depth)
		Write(ok and line or (path .. " | read error: " .. V(line)))
		if depth >= MOST_DEPTH then return end
		-- (A container that won't list its parts says so: Forever's target
		-- frame's buff icons sit in one, the first run 2026-11-20.)
		local regions, children = {}, {}
		for _, pair in ipairs({ { "GetRegions", regions }, { "GetChildren", children } }) do
			local okFn, fn = pcall(function() return obj[pair[1]] end)
			if okFn and type(fn) == "function" then
				local got = { pcall(fn, obj) }
				if not got[1] then
					Write(("%s %s: error %s"):format(path, pair[1], V(got[2])))
				else
					for i = 2, table.maxn(got) do
						if Secret(got[i]) then Write(("%s %s: a secret one"):format(path, pair[1]))
						elseif got[i] ~= nil then pair[2][#pair[2] + 1] = got[i] end
					end
				end
			end
		end
		for i, child in ipairs(regions) do
			local name = KeyIn(obj, child) or V(child)
			if name == "userdata" or name == "table" then name = (Ask(child, "GetObjectType") or "region") .. i end
			Walk(child, path .. "." .. name, root, depth + 1, count)
		end
		for i, child in ipairs(children) do
			local name = KeyIn(obj, child) or V(child)
			if name == "userdata" or name == "table" then name = (Ask(child, "GetObjectType") or "frame") .. "#" .. i end
			Walk(child, path .. "." .. name, root, depth + 1, count)
		end
	end
	-- One whole frame and the ones beside it, the first one's top-left the 0,0.
	local function Dump(label, names)
		run.seen, run.pathOf = {}, {}
		Write(("== dump %s: in a fight %s, target %s"):format(label, V(InCombatLockdown()),
			UnitExists("target") and (ns.Flag(UnitIsUnit("target", "player")) and "you" or "another") or "none"))
		local first = _G[names[1]]
		local l, t, s = first and Ask(first, "GetLeft"), first and Ask(first, "GetTop"), first and Ask(first, "GetEffectiveScale")
		local w, h = first and Ask(first, "GetWidth"), first and Ask(first, "GetHeight")
		local root = (Plain(l) and Plain(t) and Plain(s)) and { l = l * s, t = t * s, s = s } or { l = 0, t = 0, s = 1 }
		root.w, root.h = Plain(w) and w * s or nil, Plain(h) and h * s or nil
		run.root = root
		Write(("%s's top-left on screen %s,%s, scale %s"):format(names[1], V(l), V(t), V(s)))
		for _, name in ipairs(names) do
			local frame = _G[name]
			if frame then
				local count = { n = 0 }
				Walk(frame, name, root, 0, count)
				Write(("-- %s: %d parts%s"):format(name, count.n, count.n >= MOST_PER_DUMP and " (cut at the most)" or ""))
			else
				Write(("-- %s: none"):format(name))
			end
		end
	end
	-- Your auras as the game lists them (the target frame's order).
	local function Auras(label)
		local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
		if not get then return Write(label .. " auras: no GetAuraDataByIndex") end
		for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
			for i = 1, 40 do
				local ok, a = pcall(get, "player", i, filter)
				if not ok then Write(("%s %s %d: error %s"):format(label, filter, i, V(a))) break end
				if type(a) ~= "table" then break end
				Write(("%s %s %d: id %s spell %s icon %s stacks %s length %s ends %s from %s yours %s dispel %s steal %s boss %s"):format(
					label, filter, i, V(a.auraInstanceID), V(a.spellId), V(a.icon), V(a.applications), V(a.duration),
					V(a.expirationTime), V(a.sourceUnit), V(a.isFromPlayerOrPlayerPet), V(a.dispelName), V(a.isStealable),
					V(a.isBossAura)))
			end
		end
	end
	local CVARS = { "statusText", "statusTextDisplay", "showTargetOfTarget", "showTargetCastbar", "showVKeyCastbar",
		"buffDurations", "noBuffDebuffFilterOnTarget", "showDispelDebuffs", "showCastableBuffs", "threatShowNumeric",
		"threatWarning", "autoSelfCast", "UnitNamePlayerPVPTitle", "showAllEnemyDebuffs" }
	local function Settings()
		local out = {}
		for _, name in ipairs(CVARS) do
			local ok, value = pcall(GetCVar, name)
			out[#out + 1] = name .. "=" .. (ok and V(value) or "none")
		end
		Write("settings: " .. table.concat(out, " "))
		local frame = _G.TargetFrame
		Write(("target frame: buffs on top %s, scale %s, Edit Mode frame size %s"):format(V(frame and frame.buffsOnTop),
			V(frame and Ask(frame, "GetScale")),
			V(frame and frame.GetSettingValue and Ask(frame, "GetSettingValue", 3))))
	end
	-- What a hover shows: the tooltip now, its owner, its place by the owner.
	local function TipLine()
		local tip = _G.GameTooltip
		if not (tip and tip:IsShown()) then return "no tooltip" end
		local owner = Ask(tip, "GetOwner")
		local _, unit = Ask(tip, "GetUnit")
		local left = _G.GameTooltipTextLeft1
		return ("tooltip: owner %s, lines %s, unit %s, first line %s, anchor %s, its %s"):format(
			owner and (run.pathOf[owner] or V(owner)) or "none", V(Ask(tip, "NumLines")),
			unit and (ns.Flag(UnitIsUnit(unit, "player")) and "you" or "another") or "none",
			left and V(Ask(left, "GetText")) or "?", V(Ask(tip, "GetAnchorType")), Points(tip))
	end
	-- (A buff icon of the frame: a small frame with an Icon, walked in the dump.)
	local function AuraLike(f)
		if not (run.pathOf[f] and type(f) == "table") then return false end
		local ok, like = pcall(function()
			local w, seen = Ask(f, "GetWidth"), Ask(f, "IsVisible")
			return type(f.Icon) == "table" and Plain(w) and w < 40 and not Secret(seen) and seen == true
		end)
		return ok and like == true
	end
	-- (The cursor over the frame or the buff rows under it, in the frame's own
	-- units from its top-left; nil where it can't be told. The last run took
	-- your buff bar's tooltip, top right of the screen, for the frame's.)
	local BUFF_ROOM = 150
	local function Cursor()
		local r = run.root
		if not (r and r.w and r.h and GetCursorPosition) then return nil end
		local x, y = GetCursorPosition()
		if not (Plain(x) and Plain(y)) then return nil end
		x, y = (x - r.l) / r.s, (r.t - y) / r.s
		return x, y, x >= -10 and x <= r.w / r.s + 10 and y >= -10 and y <= r.h / r.s + BUFF_ROOM
	end
	-- (The buff rows: under the bars, from this far down the frame. The
	-- cursor alone counts there: the game's buff tooltip isn't GameTooltip,
	-- which still held your own, the 18:50 run, user's screenshot.)
	local BUFF_TOP = 80
	local function Hovered(root)
		local _, cy, near = Cursor()
		if near == false then return nil end
		for f in pairs(run.pathOf) do
			if AuraLike(f) and ns.Flag(Ask(f, "IsMouseOver")) then return f end
		end
		if near and cy >= BUFF_TOP then return "cursor" end
		-- (Or the game's tooltip up for something that isn't the frame's unit:
		-- a buff in a container that won't list its icons.)
		-- (Any tooltip up that isn't a unit's counts: its owner may not be
		-- readable at all. "tooltip" stands in for an owner that isn't.)
		local tip = _G.GameTooltip
		local okShown, shown = pcall(function() return tip and tip:IsShown() end)
		if not (okShown and shown == true) then return nil end
		local okUnit, unit = pcall(function() return select(2, tip:GetUnit()) end)
		if okUnit and unit ~= nil then return nil end
		local okOwner, who = pcall(function()
			local owner = tip:GetOwner()
			if owner == nil or Secret(owner) or owner == root then return nil end
			return owner
		end)
		return okOwner and who or "tooltip"
	end
	-- (The hovered icon read whole, through its tooltip's owner, and what the
	-- mouse is over.)
	-- (Every tooltip shown now, whichever the game used: its name, owner, first line.)
	local function Tooltips(label)
		local out = {}
		pcall(function()
			local f = EnumerateFrames()
			while f do
				local ok, kind, shown = pcall(function() return f:GetObjectType(), f:IsShown() end)
				if ok and kind == "GameTooltip" and shown == true then
					local okName, name = pcall(f.GetName, f)
					local okOwner, owner = pcall(f.GetOwner, f)
					local region = okName and type(name) == "string" and _G[name .. "TextLeft1"]
					local okText, first = pcall(function() return region and region:GetText() end)
					out[#out + 1] = ("%s (owner %s, first line %s)"):format(okName and V(name) or "?",
						not okOwner and "error" or Secret(owner) and "secret" or owner and (run.pathOf[owner] or V(owner)) or "none",
						okText and V(first) or "?")
				end
				f = EnumerateFrames(f)
			end
		end)
		Write(("%s: tooltips shown: %s"):format(label, #out > 0 and table.concat(out, "; ") or "none"))
	end
	local function ReadHovered(label, buff)
		Tooltips(label)
		if buff == "cursor" then return Write(label .. ": the buff under the cursor (its icon can't be listed)") end
		if buff == "tooltip" then return Write(label .. ": the tooltip's owner can't be read") end
		if run.pathOf[buff] and not run.readHovered then return end
		Write(("== %s: the hovered buff, read through its tooltip"):format(label))
		run.pathOf[buff] = run.pathOf[buff] or "hovered"
		run.seen[buff] = nil
		local count = { n = 0 }
		Walk(buff, run.pathOf[buff], run.root or { l = 0, t = 0, s = 1 }, 1, count)
		local foci = {}
		local okFoci = pcall(function()
			local list = _G.GetMouseFoci and { _G.GetMouseFoci() } or { _G.GetMouseFocus and _G.GetMouseFocus() }
			for _, f in ipairs(type(list[1]) == "table" and list[1].GetObjectType == nil and list[1] or list) do
				foci[#foci + 1] = run.pathOf[f] or V(f)
			end
		end)
		Write(("%s: the mouse is over %s"):format(label, okFoci and table.concat(foci, ", ") or "unreadable"))
	end
	local STEPS = 7
	local function Next(phase, step, head, line)
		run.phase, run.clock, run.hover = phase, 0, nil
		run.hoverHead = ("%d/%d: %s"):format(step, STEPS, line)
		C_Timer.After(0.4, function() if run then Box(("Self frame parts %d/%d: %s"):format(step, STEPS, head), line) end end)
	end
	local function End(why)
		if not run then return end
		run.frame:SetScript("OnUpdate", nil)
		ns.db.shoulderCamFakeSelf = run.yours
		Write(("end: %s, your option back to %s"):format(why, V(run.yours)))
		Log(("selfdump: %s, %d lines in db.shoulderSelfDump"):format(why, #ns.db.shoulderSelfDump))
		run = nil
	end
	local function Shot(what)
		KitBoxHide()
		C_Timer.After(0.1, function()
			local ok = pcall(function() Screenshot() end)
			if run then Write(("screenshot %s at %s: %s"):format(what, date("%m%d%y_%H%M%S"), ok and "taken" or "failed")) end
		end)
	end
	local function Self() return UnitExists("target") and ns.Flag(UnitIsUnit("target", "player")) end
	local GAME = { "TargetFrame", "TargetFrameToT", "TargetFrameSpellBar", "TargetFrameNumericalThreat" }
	local OURS = { "CinematicShoulderSelfTarget", "CinematicShoulderSelfTargetMenu" }
	-- (What the hover step sees, on screen and in the log each second: the
	-- step waited on a hover it never saw, twice, and nothing said why.)
	local function Seen(label, root, h)
		local cx, cy, near = Cursor()
		local tip = _G.GameTooltip
		local okShown, shown = pcall(function() return tip:IsShown() end)
		local what = "none"
		if okShown and shown == true then
			local okUnit, unit = pcall(function() return select(2, tip:GetUnit()) end)
			local okOwner, owner = pcall(function() return tip:GetOwner() end)
			local left = _G.GameTooltipTextLeft1
			local okText, first = pcall(function() return left:GetText() end)
			what = ("%s, owner %s, unit %s"):format(okText and V(first) or "?",
				not okOwner and "error" or Secret(owner) and "secret" or owner == root and "the frame"
				or owner and (run.pathOf[owner] or V(owner)) or "none",
				not okUnit and "error" or Secret(unit) and "secret" or V(unit))
		end
		local line = ("cursor %s,%s (under the frame %s) | tooltip %s | buff %s"):format(V(cx and math.floor(cx)),
			V(cy and math.floor(cy)), V(near), what, h.buffDone and "done" or "waiting")
		if run.clock - (h.shownAt or -1) >= 1 then
			h.shownAt = run.clock
			Write(label .. " hover: " .. line)
		end
		KitBox(run.hoverHead or "hover", line, 1, 0.82, 0)
	end
	-- A hover step: one of its buffs a second, then the frame itself a second.
	local function Hover(label, root, after)
		run.hover = run.hover or { buffAt = nil, frameAt = nil }
		local h = run.hover
		pcall(Seen, label, root, h)
		local buff = Hovered(root)
		if buff and not h.buffDone then
			h.buffAt = h.buffAt or run.clock
			if run.clock - h.buffAt >= 1 then
				h.buffDone = true
				local ok, tip = pcall(TipLine)
				local cx, cy = Cursor()
				Write(("%s hover a buff (%s), the cursor at %s,%s of the frame: %s"):format(label,
					buff == "cursor" and "by the cursor" or buff == "tooltip" and "its owner unreadable" or run.pathOf[buff]
					or "not in the dump", V(cx), V(cy),
					ok and tip or ("tooltip read error " .. V(tip))))
				if ns.ShoulderSelfTargetTip and root == ns.ShoulderSelfTargetFrame() then
					local how, _, _, _, tries = ns.ShoulderSelfTargetTip()
					Write(("%s: our tooltip shown by %s (%s)"):format(label, V(how), V(tries)))
				end
				run.readHovered = type(buff) ~= "string" and not run.pathOf[buff]
				pcall(ReadHovered, label, buff)
				run.readHovered = nil
				Shot(label .. " buff tooltip")
			end
		elseif not buff then
			h.buffAt = nil
		end
		local onFrame = not buff and root and ns.Flag(Ask(root, "IsMouseOver"))
		if onFrame and h.buffDone and not h.frameDone then
			h.frameAt = h.frameAt or run.clock
			if run.clock - h.frameAt >= 1 then
				h.frameDone = true
				local ok, tip = pcall(TipLine)
				Write(("%s hover the frame: %s"):format(label, ok and tip or ("tooltip read error " .. V(tip))))
				Shot(label .. " frame tooltip")
			end
		elseif not onFrame then
			h.frameAt = nil
		end
		-- (The buff alone: the frame's own tooltip was read in the 18:42 run,
		-- and asking for both confused the step, user 2026-11-20.)
		if h.buffDone then after() end
	end
	local Step
	-- (An error ends the run with a line, not again every frame: the first
	-- run errored 82 times.)
	local function Tick(_, elapsed)
		run.clock = run.clock + elapsed
		local ok, err = pcall(Step)
		if not ok and run then
			Write("error: " .. V(err))
			End("error")
			KitBox("Self frame parts stopped", "an error: say check log", 1, 0.3, 0.3)
		end
	end
	function Step()
		local stand = ns.ShoulderSelfTargetFrame and ns.ShoulderSelfTargetFrame()
		if run.phase == "wantGame" then
			if not Self() then run.clock = 0 return end
			if run.clock < 1.5 then return end
			Settings()
			Auras("your auras")
			Dump("the game's, out of a fight", GAME)
			Shot("1 the game's target frame of you")
			Next("hoverGame", 2, "hover", "HOVER A BUFF ICON UNDER THE FRAME for a second")
		elseif run.phase == "hoverGame" then
			Hover("the game's", _G.TargetFrame, function()
				ns.db.shoulderCamFakeSelf = true
				Write("option on for ours")
				Next("wantOurs", 3, "ours", "TARGET ANY NPC (Tab), then SELECT YOURSELF (key or click your frame)")
			end)
		elseif run.phase == "wantOurs" then
			if not (stand and stand:IsShown()) then run.clock = 0 return end
			if run.clock < 1.5 then return end
			Dump("ours, out of a fight", OURS)
			Shot("2 ours")
			Next("hoverOurs", 4, "hover", "HOVER A BUFF ICON UNDER THE FRAME for a second")
		elseif run.phase == "hoverOurs" then
			Hover("ours", stand, function()
				Next("wantFight", 5, "a fight", "START A FIGHT and let your pet tank it (a mob hitting you targets it)")
			end)
		elseif run.phase == "wantFight" then
			if not InCombatLockdown() then run.clock = 0 return end
			if run.clock < 1 then return end
			Write("in the fight")
			Next("wantFightOurs", 6, "ours in the fight", "SELECT YOURSELF (key or click your frame)")
		elseif run.phase == "wantFightOurs" then
			if not (stand and stand:IsShown()) then run.clock = 0 return end
			if run.clock < 1.5 then return end
			Auras("your auras in the fight")
			Dump("ours, in a fight", OURS)
			Shot("3 ours in the fight")
			Next("hoverFight", 7, "hover in the fight", "HOVER A BUFF ICON UNDER THE FRAME for a second")
		elseif run.phase == "hoverFight" then
			if not (stand and stand:IsShown()) then
				Write("ours went down before the hover (a target?)")
				return Next("wantFightOurs", 6, "ours in the fight", "SELECT YOURSELF AGAIN")
			end
			Hover("ours in the fight", stand, function()
				End("done")
				KitBox("Self frame parts done", "/reload, then say check log", 0.3, 1, 0.3)
				C_Timer.After(15, function() if not run then KitBoxHide() end end)
			end)
		end
	end
	function ns.ShoulderSelfDump()
		if run then
			End("stopped")
			KitBoxHide()
			return ns.Print("shoulder selfdump: stopped")
		end
		if InCombatLockdown() then return ns.Print("shoulder selfdump: out of combat, please") end
		if not ns.Setting("shoulderCam") then return ns.Print("shoulder selfdump: turn on the Shoulder Cam first") end
		ns.db.shoulderSelfDump = {}
		run = { frame = CreateFrame("Frame"), began = GetTime(), clock = 0, yours = ns.db.shoulderCamFakeSelf,
			seen = {}, pathOf = {} }
		Write(("start | %s | %s | your option %s | Style unit frames %s, theme %s | CineMode %s"):format(
			ns.isRetail and "retail" or "Forever", Who(), V(run.yours), V(ns.StyleOn and ns.StyleOn("ufStyle")),
			V(ns.db.styleTheme), V(ns.lastCinematic and true or false)))
		ns.db.shoulderCamFakeSelf = false
		Write("option off for the game's")
		run.frame:SetScript("OnUpdate", Tick)
		Next("wantGame", 1, "the game's", "TARGET YOURSELF (key or click your frame)")
		ns.Print("shoulder selfdump: read only; follow the box, a fight at the end; type it again to stop")
	end
end

local function Set(key, value)
	ns.db[key] = value
	if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	if ns.RefreshOptions then ns.RefreshOptions() end
	ns.Print(("shoulder: %s %s; offset now %s"):format(key, tostring(value), Text(GetCVar(SHOULDER))))
end

-- /cine debug shoulder <what>: the kit test's steps call it (below); the
-- Shoulder Cam sim (Tools/shoulder-sim/sim.lua) and ShoulderSelfFrontTest.lua's
-- word too. Called from outside a kit run, a kit run's leftovers are let go.
function ns.ShoulderTest(arg)
	if not kitCalling then kitMode = nil end
	local what, rest = (arg or ""):match("^(%S*)%s*(.-)%s*$")
	rest = rest ~= "" and rest or nil
	if what == "scan" then Scan()
	elseif what == "frames" then Frames()
	elseif what == "watch" then
		ns.db.shoulderTestWatch = not ns.db.shoulderTestWatch or nil
		SetWatch(ns.db.shoulderTestWatch and true or false)
		if watcher.on then Values("watch on") end
		ns.Print(("shoulder watch %s (stays over a reload; /reload saves the log)"):format(watcher.on and "on" or "off"))
	elseif what == "quiet" then
		ns.db.shoulderTestQuiet = not ns.db.shoulderTestQuiet or nil
		SetQuiet(ns.db.shoulderTestQuiet and true or false)
		ns.Print(("shoulder quiet %s (stays over a reload; off takes a /reload)"):format(ns.db.shoulderTestQuiet and "on" or "off"))
	elseif what == "sweep" then Sweep(rest)
	-- (The player copy's now, ShoulderCalibrate.lua: typed, so no popup.)
	elseif what == "calibrate" then
		local why = ns.ShoulderCalibrateCantStart and ns.ShoulderCalibrateCantStart()
		if why then ns.Print(why) elseif ns.ShoulderCalibrateStart then ns.ShoulderCalibrateStart() end
	elseif what == "try" then Try(rest)
	elseif what == "walls" then Walls()
	elseif what == "forms" then Forms()
	elseif what == "shift" then
		if rest == "move" then Shift(1, true) else Shift(tonumber(rest) or 1) end
	elseif what == "cams" then Cams()
	elseif what == "map" then ns.ShoulderMap(rest)
	elseif what == "zoomcurve" then ns.ShoulderZoomCurve()
	elseif what == "mounts" then ns.ShoulderMounts()
	elseif what == "aimclick" then ns.ShoulderAimClick()
	elseif what == "drag" then ns.ShoulderDrag()
	elseif what == "follow" then ns.ShoulderFollow(rest)
	elseif what == "angles" then ns.ShoulderAngles()
	elseif what == "padscan" then ns.ShoulderPadScan()
	elseif what == "prdcheck" then ns.ShoulderPrdCheck()
	elseif what == "swingsize" or what == "sizes" then ns.ShoulderSwingSize()
	elseif what == "lock" then ns.ShoulderLock()
	elseif what == "selftarget" then ns.ShoulderSelfTarget()
	elseif what == "selfdodge" then ns.ShoulderSelfDodge()
	elseif what == "fakeself" then ns.ShoulderFakeSelf()
	elseif what == "fakeselftest" then ns.ShoulderFakeSelfTest()
	elseif what == "selfclicks" then ns.ShoulderSelfClicks()
	elseif what == "standin" then ns.ShoulderStandIn()
	elseif what == "selfframe" then ns.ShoulderSelfFrame()
	elseif what == "selfdump" then ns.ShoulderSelfDump()
	elseif what == "selfpair" then ns.ShoulderSelfPair(rest)
	elseif what == "selfwhere" then ns.ShoulderSelfWhere(rest)
	elseif what == "partyself" then ns.ShoulderPartySelf()
	elseif what == "durations" then ns.ShoulderDurations()
	elseif what == "today" then ns.ShoulderToday(rest)
	elseif what == "profiletest" then ns.ShoulderProfileTest()
	elseif what == "on" then Set("shoulderCam", true)
	elseif what == "off" then Set("shoulderCam", false)
	elseif what == "left" or what == "right" then Set("shoulderCamSide", what)
	elseif what == "spot" and tonumber(rest) then Set("shoulderCamSpot", tonumber(rest) / 100)
	elseif what == "strength" and tonumber(rest) then Set("shoulderCamFramesStrength", tonumber(rest) / 100)
	-- (The Cinematic layout, Layouts.lua: made, or made again from the code, and switched to; offers the reload.
	-- The Shoulder Cam's own isn't made any more, 2026-12-13.)
	elseif what == "layout" then ns.RegenerateLayout(ns.LAYOUT_NAME)
	else
		ns.Print("shoulder: scan, frames, watch, quiet, sweep offsets|zoom|ease|height|next|stop, try pitch|head|enemy|interact|walls|off, walls, forms, shift [n|move], cams, map still|talk|ramp|back|walk|enemy, zoomcurve, mounts, aimclick, drag, follow [trial], angles, padscan, prdcheck, calibrate, lock, selftarget, selfdodge, fakeself, fakeselftest, selfclicks, standin, selfframe, selfdump, selfwhere, partyself, durations, today, profiletest, " ..
			"on, off, left, right, spot <percent>, strength <percent>, layout")
	end
end

-- The kit test: /cine debug shoulder <word> [its words] -------------------------

-- (The runs kept in this file's locals, for the steps' waits.)
Running.sweep = function() return sweep ~= nil end
Running.walls = function() return wallRun ~= nil end
Running.forms = function() return formRun ~= nil end
Running.shift = function() return shiftRun ~= nil end
Running.cams = function() return camRun ~= nil end
Running.calibrate = function() return ns.ShoulderCalibrateRunning and ns.ShoulderCalibrateRunning() or false end
-- (A run that its word typed again doesn't stop: how it's stopped.)
local KIT_STOPS = {
	sweep = function() Sweep("stop") end,
	cams = function() if camRun then CamEnd() end end,
	calibrate = function() if ns.ShoulderCalibrateStop then ns.ShoulderCalibrateStop() end end,
}
-- (Settings the test runs change and put back themselves: saved in the
-- kit's undo too, so a run cut off by a /reload still gets them back. Not
-- for on, off, left, right, spot, strength: setting them is the point.)
local KIT_KEEP = { "shoulderCam", "shoulderCamFakeSelf", "shoulderCamAlways", "shoulderCamSpot", "shoulderCamSide",
	"shoulderCamTargetTurn", "shoulderCamTargetFollow" }
local KIT_SETS = { on = true, off = true, left = true, right = true, spot = true, strength = true, layout = true,
	watch = true, quiet = true, try = true }

-- The words typed after "shoulder" (after a kit reload, or a step run by
-- number, the step's own word).
local function KitWords(r, word)
	local words = ((r.arg or ""):gsub("%f[%w]full%f[%W]", "")):match("^%s*(.-)%s*$")
	if not words:match("^%a") then return word end
	return words
end

-- ns.ShoulderTest from the kit: its chat lines kept (why a run didn't start).
local function KitDispatch(words)
	local printed, base = {}, ns.Print
	kitCalling = true
	ns.Print = function(text, ...)
		printed[#printed + 1] = Text(text)
		return base(text, ...)
	end
	local ok, err = pcall(ns.ShoulderTest, words)
	ns.Print, kitCalling = base, nil
	if kitMode then kitMode.printed = printed end
	return ok, err, printed
end

local function KitStart(r, word)
	local words = KitWords(r, word)
	kitMode = { run = r, word = word, words = words, seen = {}, verdicts = 0, printed = {} }
	if not KIT_SETS[word] then
		for _, key in ipairs(KIT_KEEP) do r:Set(key, ns.db[key]) end
	end
	r:Log("runs: /cine debug shoulder " .. words)
	return words
end

local function KitSaid(r, printed)
	for _, line in ipairs(printed or {}) do r:Log("said: " .. line) end
	return printed and printed[#printed] or "nothing said"
end

-- Its run till it ends (or its last box comes), then a PASS if it judged
-- nothing itself: its lines are in the log (/cine log shoulder) and its
-- own ns.db list.
local function KitWait(r, word)
	local running = Running[word]
	if not running then return end
	r:WaitFor(nil, { check = function() return not running() or kitMode.boxDone end })
	if kitMode.verdicts == 0 then r:Pass(word .. ": its run ended; its lines are in the log (/cine log shoulder)") end
end

-- One word's run: started, waited on, judged by its own lines.
local function KitMode(r, word)
	local words = KitStart(r, word)
	local ok, err, printed = KitDispatch(words)
	local last = KitSaid(r, printed)
	if not ok then return r:Fail("it errored: " .. Text(err)) end
	local running = Running[word]
	if not running then return r:Pass(("done: %s"):format(last)) end
	if not running() then
		-- (A run that ended as it started, its last box up: "no frame of you".)
		if not kitMode.boxDone then return r:Fail(("it didn't start: %s"):format(last)) end
		if kitMode.verdicts == 0 then r:Pass(word .. ": its run ended as it started; its lines are in the log") end
		return
	end
	KitWait(r, word)
end

-- sweep offsets|zoom|ease|calibrate|height: it says a line in /say, which the game
-- takes from a click only: started by the Start button, and the Say it
-- again button when a bubble runs out (was "sweep next").
-- (fixed: the sweep's name for a step of its own, heightsweep: the queue
-- passes step words only, so "sweep height" can't be queued.)
local function KitSweep(r, fixed)
	local words = KitStart(r, "sweep")
	if fixed then
		words = "sweep " .. fixed
		r:Log("runs: /cine debug shoulder " .. words)
	end
	local what = words:match("^sweep%s+(%S+)")
	if not SWEEPS[what or ""] then
		return r:Fail("which sweep? /cine debug shoulder sweep offsets, zoom, ease, calibrate or height")
	end
	local printed
	r:Click(("Click Start: it says a line in /say and runs the %s sweep while the bubble's up. Then stand still and leave the camera alone.")
		:format(what), function() printed = select(3, KitDispatch(words)) end, "Start")
	local last = KitSaid(r, printed)
	if not sweep then return r:Fail(("it didn't start: %s"):format(last)) end
	while sweep do
		if sweep.paused then
			r:Click("The bubble's gone: click Say it again to go on (stand still, leave the camera alone).",
				function() Sweep("next") end, "Say it again")
		else
			r:Sleep(0.2)
		end
	end
	if kitMode.verdicts == 0 then r:Pass(("the %s sweep ended: its readings are in the log"):format(what)) end
end

-- calibrate: the player copy (Camera/ShoulderCalibrate.lua) from its
-- button, a click (it talks); what it saved judged.
-- height: Height on screen (shoulderCamHeight) as the page sets it, hands
-- off: 100% writes the tilt at pad 0.2, 50% pad 0.3, 0% and the Shoulder Cam
-- off give your own two values back; a shot at 15 yards with it at 100%, for
-- the frames under you (they only follow sideways) against where you now sit.
local function KitHeight(r)
	KitStart(r, "height")
	local P, PAD = "test_cameraDynamicPitch", "test_cameraDynamicPitchBaseFovPad"
	local function Num(cvar) return tonumber(GetCVar(cvar)) end
	if not ns.Setting("shoulderCam") then r:Set("shoulderCam", true) end
	local function Apply(value)
		r:Set("shoulderCamHeight", value)
		ns.ApplyShoulderCam()
		r:Sleep(0.3)
	end
	-- (Yours read at 0%: with the slider already up, the live values are
	-- Cinematic's own; q1e1e, 2026-12-09, took 1/0.2 for yours and failed
	-- the code that rightly gave back 0/0.4.)
	Apply(0)
	local wasP, wasPad = Num(P), Num(PAD)
	r:Log(("yours (at 0%%): tilt %s pad %s"):format(Text(wasP), Text(wasPad)))
	Apply(1)
	local paused = ns.ShoulderPauseReason and ns.ShoulderPauseReason()
	if paused then return r:Skip(("the Shoulder Cam is paused here (%s): outdoors, please"):format(Text(paused))) end
	r:Verdict(Num(P) == 1 and Num(PAD) == 0.2, ("100%%: tilt %s pad %s (want 1, 0.2)"):format(Text(Num(P)), Text(Num(PAD))))
	local zoom = Zoom()
	if math.abs(15 - zoom) > 0.1 then ns.CallCameraFunction(zoom < 15 and "CameraZoomOut" or "CameraZoomIn", math.abs(15 - zoom)) end
	r:Sleep(1.5)
	r:Shot(("Height on screen 100%% at %.1f yards: you, and the frames under you"):format(Zoom()))
	Apply(0.5)
	r:Verdict(Num(P) == 1 and Num(PAD) == 0.3, ("50%%: tilt %s pad %s (want 1, 0.3)"):format(Text(Num(P)), Text(Num(PAD))))
	-- (Under 0, higher than the game puts you, 2026-12-18: the pad from this
	-- zoom's tilt-off pad up to 0.85 at -100%, rule forever.dynamicpitch.pad-high-cap.)
	Apply(-1)
	r:Verdict(Num(P) == 1 and Num(PAD) == 0.85, ("-100%%: tilt %s pad %s (want 1, 0.85)"):format(Text(Num(P)), Text(Num(PAD))))
	r:Sleep(1)
	r:Shot(("Vertical offset -100%% at %.1f yards: higher than the game puts you"):format(Zoom()))
	Apply(-0.5)
	local wantHalf = tonumber(ns.ShoulderTilt.Pad(-0.5, 1, Zoom()))
	r:Verdict(Num(P) == 1 and wantHalf and math.abs((Num(PAD) or 0) - wantHalf) < 0.003 and wantHalf < 0.85,
		("-50%%: tilt %s pad %s (want 1, %s)"):format(Text(Num(P)), Text(Num(PAD)), Text(wantHalf)))
	Apply(0)
	r:Verdict(Num(P) == wasP and Num(PAD) == wasPad, ("0%%: tilt %s pad %s (want yours back: %s, %s)"):format(
		Text(Num(P)), Text(Num(PAD)), Text(wasP), Text(wasPad)))
	Apply(1)
	r:Set("shoulderCam", false)
	ns.ApplyShoulderCam()
	r:Sleep(0.3)
	r:Verdict(Num(P) == wasP and Num(PAD) == wasPad, ("Shoulder Cam off at 100%%: tilt %s pad %s (want yours back: %s, %s)"):format(
		Text(Num(P)), Text(Num(PAD)), Text(wasP), Text(wasPad)))
	local back = zoom - Zoom()
	if math.abs(back) > 0.1 then ns.CallCameraFunction(back > 0 and "CameraZoomOut" or "CameraZoomIn", math.abs(back)) end
end

-- heightzoom: "zooming in and out with Height on screen on feels terrible
-- ... like a ladder or zig zag" (user, 2026-12-09, as the sideways
-- staircase was before ZOOM_EASE). Where you are on screen, every frame, as
-- the camera zooms in and out a notch at a time (as a mouse wheel does),
-- read off your chat bubble: three passes, Height on screen off, on (the
-- Shoulder Cam as players have it), and on with Cinematic's own offset held
-- still (the game's tilt alone, to tell its curve from our sideways follow).
-- Each pass: from 12 yards, 5 notches of 1.5 yards in, 0.1 s apart, a rest,
-- the same out. Each leg's ups and downs (a turn against the zoom's way,
-- a stall: a frame that hardly moves between two that do) counted, x and y.
local HZ_NOTCH, HZ_NOTCHES, HZ_GAP, HZ_REST = 1.5, 5, 0.1, 1.2
local hzSampler -- (the pass's frame reader: Stop mid-pass ends it and lets go of the offset)
Running.heightzoom = function() return hzSampler ~= nil end
KIT_STOPS.heightzoom = function()
	if hzSampler then hzSampler:SetScript("OnUpdate", nil) end
	hzSampler, ns.shoulderTestHold = nil, nil
end
-- zoomsmooth (mode "smooth"): two ways round the jumps (rule
-- forever.dynamicpitch.zoom-snap; a tilt write glides, write-glide, so it
-- can't be cancelled): with the tilt on, the same notches as they are, each
-- notch split into 10 small zooms one a frame (as Cinematic could zoom for
-- the wheel: many small jumps, each 1/10 the size), and the plain notches
-- with cameraDistanceRateMult 3 (the camera glides 3x as fast, so it keeps
-- up with the tilt's jump; rule: 0.17 s in).
local function KitHeightZoom(r, mode)
	KitStart(r, mode == "smooth" and "zoomsmooth" or mode == "wheel" and "wheelzoom" or "heightzoom")
	if not ns.Setting("shoulderCam") then r:Set("shoulderCam", true) end
	r:Set("shoulderCamHeight", 0)
	SetCVar("chatBubbles", "1")
	SetCVar(REDUCE, "0")
	ns.ApplyShoulderCam()
	r:Sleep(0.3)
	local paused = ns.ShoulderPauseReason and ns.ShoulderPauseReason()
	if paused then return r:Skip(("the Shoulder Cam is paused here (%s): outdoors, please"):format(Text(paused))) end
	r:Log(("cameraZoomSpeed %s, cameraPitchSmoothSpeed %s (default %s), mounted %s"):format(Text(GetCVar("cameraZoomSpeed")),
		Text(GetCVar("cameraPitchSmoothSpeed")), Text(GetCVarDefault and GetCVarDefault("cameraPitchSmoothSpeed")),
		Text(IsMounted and ns.Flag(IsMounted()))))
	local function ZoomTo(yards)
		local d = yards - Zoom()
		if math.abs(d) > 0.1 then ns.CallCameraFunction(d > 0 and "CameraZoomOut" or "CameraZoomIn", math.abs(d)) end
		r:Sleep(1.2)
	end
	-- One leg's samples { t, zoom, x, y } on one axis: frames going against
	-- the leg's own overall way, and stalls.
	local function Judge(samples, from, to, axis)
		local first, last = samples[from], samples[to]
		if not (first and last) then return "no samples" end
		local way = last[axis] - first[axis]
		local turns, stalls, moves, prev, biggest = 0, 0, 0, nil, 0
		for i = from + 1, to do
			local d = samples[i][axis] - samples[i - 1][axis]
			biggest = math.max(biggest, math.abs(d))
			if math.abs(d) > 0.002 then
				moves = moves + 1
				if way ~= 0 and (d > 0) ~= (way > 0) then turns = turns + 1 end
				if prev == "still" and moves > 1 then stalls = stalls + 1 end
				prev = "move"
			elseif prev == "move" then
				prev = "still"
			end
		end
		return ("%+.3f over %d frames, %d moving, %d turn(s) back, %d stall(s), biggest frame %.3f"):format(way, to - from + 1,
			moves, turns, stalls, biggest), biggest
	end
	local function Pass(label, height, hold, opts)
		opts = opts or {}
		r:Set("shoulderCamHeight", height)
		ns.ApplyShoulderCam()
		local rateWas = GetCVar("cameraDistanceRateMult")
		if opts.rate then SetCVar("cameraDistanceRateMult", tostring(opts.rate)) end
		ZoomTo(12)
		if hold then ns.shoulderTestHold = true end
		local samples, began, legAt = {}, GetTime(), {}
		hzSampler = hzSampler or CreateFrame("Frame")
		local sampler = hzSampler
		sampler:SetScript("OnUpdate", function()
			ns.stillSince = GetTime()
			local x, y = BubbleSpot()
			-- (5th: the smooth wheel's slide steps so far, Core.lua: which
			-- frames it ran in twice or not at all, run q4b81.)
			local calls = ns.SmoothZoomState and select(5, ns.SmoothZoomState()) or 0
			if x then samples[#samples + 1] = { GetTime() - began, Zoom(), x, y, calls } end
		end)
		local function Notches(fn)
			legAt[#legAt + 1] = #samples + 1
			local zoomFrom = Zoom()
			for _ = 1, HZ_NOTCHES do
				if opts.wheel then
					ns.SmoothZoomClick(fn) -- (as the wheel's key does: Core.lua's zoom keys)
					r:Sleep(opts.gap or HZ_GAP)
				elseif opts.split then
					for _ = 1, opts.split do
						ns.CallCameraFunction(fn, HZ_NOTCH / opts.split)
						r:Sleep(0) -- (the next frame)
					end
				else
					ns.CallCameraFunction(fn, opts.notch or HZ_NOTCH)
					r:Sleep(HZ_GAP)
				end
			end
			r:Sleep(HZ_REST)
			legAt[#legAt + 1] = #samples
			opts.moved = opts.moved or {}
			opts.moved[#opts.moved + 1] = Zoom() - zoomFrom
		end
		Notches("CameraZoomIn")
		Notches("CameraZoomOut")
		KIT_STOPS.heightzoom()
		if opts.rate then SetCVar("cameraDistanceRateMult", rateWas) end
		ns.ApplyShoulderCam()
		r:Log(("heightzoom %s: tilt %s pad %s offset %s, %d samples"):format(label, Text(GetCVar("test_cameraDynamicPitch")),
			Text(GetCVar("test_cameraDynamicPitchBaseFovPad")), Text(GetCVar(SHOULDER)), #samples))
		opts.biggest, opts.zoomStep, opts.frames = 0, 0, 0
		for i = 2, #samples do opts.zoomStep = math.max(opts.zoomStep, math.abs(samples[i][2] - samples[i - 1][2])) end
		for leg = 1, 2 do
			local from, to = legAt[leg * 2 - 1], legAt[leg * 2]
			-- (Frames from the leg's first to its zoom's last change: how long a
			-- scroll takes, the user's "sluggish", 2026-12-10. Most of both legs.)
			local lastMove = from
			for i = (from or 1) + 1, to or 0 do
				if samples[i] and samples[i - 1] and samples[i][2] ~= samples[i - 1][2] then lastMove = i end
			end
			opts.frames = math.max(opts.frames, lastMove - (from or lastMove))
			local yText, yBig = Judge(samples, from, to, 4)
			opts.biggest = math.max(opts.biggest, yBig or 0)
			r:Log(("  %s %s (zoom moved %+.2f): y %s; x %s"):format(label, leg == 1 and "in" or "out", opts.moved[leg] or 0,
				yText, (Judge(samples, from, to, 3))))
		end
		local line = {}
		for i, s in ipairs(samples) do
			line[#line + 1] = ("%.3f:%.2f:%.3f:%.3f:%d"):format(s[1], s[2], s[3], s[4], s[5] or 0)
			if #line == 40 or i == #samples then
				r:Log(("  %s frames (t:zoom:x:y:slides) %s"):format(label, table.concat(line, " ")))
				line = {}
			end
		end
		return #samples
	end
	local function Say()
		r:Click("Click Start: it says a line in /say, then zooms in and out on its own twice. Stand still, hands off.",
			function() SendLine("zoom") end, "Start")
		r:Sleep(0.8)
		return BubbleSpot() ~= nil
	end
	if not Say() then return r:Fail("no bubble of yours to read (chat bubbles on?)") end
	if mode == "wheel" then
		r:Set("shoulderCamHeight", 1)
		ns.ApplyShoulderCam()
		local armed = ns.SmoothZoomState and ns.SmoothZoomState()
		local keys = { GetBindingKey("CAMERAZOOMIN") }
		local wheelKey
		for _, key in ipairs(keys) do if key:find("MOUSEWHEEL", 1, true) then wheelKey = key end end
		r:Log(("zoom in keys: %s; Cinematic's keys: %s"):format(table.concat(keys, ", "), Text(armed)))
		if not wheelKey then return r:Skip("no mouse wheel bound to Zoom In here: nothing for it to take") end
		r:Verdict(armed == "wheel" and GetBindingAction(wheelKey, true) == "CLICK CinematicZoomKeyIn:LeftButton",
			("100%%: your wheel (%s) goes to Cinematic's smooth zoom (%s, binds to %s)"):format(wheelKey, Text(armed),
			Text(GetBindingAction(wheelKey, true))))
		local game = { notch = 1 } -- (a wheel notch is 1 yard: the game's binding, CameraZoomIn(1.0))
		Pass("game notches", 1, false, game)
		-- (wheel = true: run qbc26 left it out and ran plain 1.5 yard notches,
		-- 7.5 yards for 5 and the jumps with them, as the smooth wheel.)
		local wheel = { wheel = true }
		Pass("smooth wheel", 1, false, wheel)
		r:Verdict(wheel.biggest < 0.03 and wheel.biggest < game.biggest / 2,
			("smooth wheel: biggest one-frame move %.3f (the game's own notches %.3f; want under 0.03 and half)")
			:format(wheel.biggest, game.biggest))
		-- (A fast scroll, notches 0.03 s apart. Since 2026-12-10 a tenth a
		-- frame per notch still to go, so it ends 10 frames after the last
		-- notch: one tenth a frame whatever was queued took 50 frames for 5,
		-- "sluggish" (the user). Steps of whole tenths still: never a 0.2 on a
		-- notch's frame alone, run q28fa's jitter.)
		r:Click("Click Say it again: a fast scroll in and out (stand still, hands off).",
			function() SendLine("zoom fast") end, "Say it again")
		r:Sleep(0.8)
		local fast = { wheel = true, gap = 0.03 }
		if BubbleSpot() then Pass("fast wheel", 1, false, fast) end
		r:Verdict(fast.frames and fast.frames > 0 and fast.frames <= 25,
			("fast scroll of %d notches: done in %s frames (want 25 or fewer; one tenth a frame took 50+), zoom a frame up to %s, the game's own notches %d frames")
			:format(HZ_NOTCHES, tostring(fast.frames), fast.zoomStep and ("%.2f"):format(fast.zoomStep) or "not read", game.frames or -1))
		r:Verdict((fast.biggest or 1) < game.biggest / 2, ("fast scroll: biggest one-frame move of your height %s (the game's own notches %.3f; want under half)")
			:format(fast.biggest and ("%.3f"):format(fast.biggest) or "not read", game.biggest))
		r:Verdict(math.abs((wheel.moved[1] or 0) - (game.moved[1] or 0)) < 0.3,
			("the same distance as the game's: in %+.2f vs %+.2f, out %+.2f vs %+.2f yards (want within 0.3)")
			:format(wheel.moved[1] or 0, game.moved[1] or 0, wheel.moved[2] or 0, game.moved[2] or 0))
		-- Your own scroll, through the binding (the one real action).
		-- (Out notches counted too: the distance is in less out.)
		local clicked, outs = 0, 0
		local button, outButton = _G.CinematicZoomKeyIn, _G.CinematicZoomKeyOut
		if button then button:HookScript("OnClick", function() clicked = clicked + 1 end) end
		if outButton then outButton:HookScript("OnClick", function() outs = outs + 1 end) end
		local zoomWas = Zoom()
		local asked = GetTime()
		r:WaitFor("Scroll your mouse wheel IN a few notches now.", { seconds = 20, check = function()
			return GetTime() - asked > 20 or (clicked > 0 and select(3, ns.SmoothZoomState()) == 0)
		end })
		-- (Its slide and any notch still coming done, then a yard a notch: run
		-- qbc26 read 0.7 for 1, too soon or short, not known which.)
		r:Sleep(1.5)
		local moved = zoomWas - Zoom()
		-- (Added up as the game does, in less out: run q33b2's 13 in moved
		-- 6.46 when a stray out dropped the rest of a slide, since changed.)
		r:Verdict(clicked > 0 and math.abs(moved - (clicked - outs)) < 0.2,
			("your scroll went through Cinematic's smooth zoom: %d in, %d out, %.2f -> %.2f yards (moved %.2f, want %d)")
			:format(clicked, outs, zoomWas, Zoom(), moved, clicked - outs))
		r:Set("shoulderCamHeight", 0)
		ns.ApplyShoulderCam()
		armed = ns.SmoothZoomState()
		r:Verdict(not armed and GetBindingAction(wheelKey, true) == "CAMERAZOOMIN",
			("0%%: your wheel is the game's zoom again (%s, binds to %s)"):format(Text(armed), Text(GetBindingAction(wheelKey, true))))
		ZoomTo(12)
		return
	end
	if mode == "smooth" then
		r:Log(("cameraDistanceRateMult %s"):format(Text(GetCVar("cameraDistanceRateMult"))))
		local plain = Pass("notches", 1)
		local split = Pass("split 10", 1, false, { split = 10 })
		r:Click("Click Say it again: one more zoom in and out (stand still, hands off).",
			function() SendLine("zoom again") end, "Say it again")
		r:Sleep(0.8)
		local fast = BubbleSpot() and Pass("rate 3", 1, false, { rate = 3 }) or 0
		ZoomTo(12)
		return r:Verdict(plain > 20 and split > 20 and fast > 20,
			("frames read: notches %d, split 10 %d, rate 3 %d (the ups and downs above)"):format(plain, split, fast))
	end
	local off = Pass("off", 0)
	local on = Pass("on", 1)
	r:Click("Click Say it again: one more zoom in and out (stand still, hands off).",
		function() SendLine("zoom again") end, "Say it again")
	r:Sleep(0.8)
	local held = BubbleSpot() and Pass("on, offset held", 1, true) or 0
	ZoomTo(12)
	r:Verdict(off > 20 and on > 20 and held > 20, ("frames read: off %d, on %d, on with the offset held %d (the ups and downs above)")
		:format(off, on, held))
end

-- padstep: does a tilt write land in one frame or glide? (heightzoom, run
-- q0036: the tilt jumps at each zoom notch; to cancel that from Lua, a pad
-- written each frame would have to land in the frame it's written.) At a
-- still 8 yards, Cinematic's writes held, your bubble read every frame for
-- 1.2 s after each of: pad 0.4 -> 0.2, 0.2 -> 0.4, the tilt off, the tilt on
-- (that last pair: would turning it off while you zoom glide or jump?).
local function KitPadStep(r)
	KitStart(r, "padstep")
	local P, PAD = "test_cameraDynamicPitch", "test_cameraDynamicPitchBaseFovPad"
	if not ns.Setting("shoulderCam") then r:Set("shoulderCam", true) end
	r:Set("shoulderCamHeight", 0)
	SetCVar("chatBubbles", "1")
	SetCVar(REDUCE, "0")
	ns.ApplyShoulderCam()
	r:Sleep(0.3)
	local paused = ns.ShoulderPauseReason and ns.ShoulderPauseReason()
	if paused then return r:Skip(("the Shoulder Cam is paused here (%s): outdoors, please"):format(Text(paused))) end
	local zoom = Zoom()
	if math.abs(8 - zoom) > 0.1 then ns.CallCameraFunction(zoom < 8 and "CameraZoomOut" or "CameraZoomIn", math.abs(8 - zoom)) end
	ns.shoulderTestHold = true
	SetCVar(P, "1")
	SetCVar(PAD, "0.4")
	r:Sleep(1.2)
	r:Click("Click Start: it says a line in /say, then changes the tilt four times on its own. Stand still, hands off.",
		function() SendLine("tilt") end, "Start")
	r:Sleep(0.6)
	if not BubbleSpot() then
		ns.shoulderTestHold = nil
		return r:Fail("no bubble of yours to read (chat bubbles on?)")
	end
	local CHANGES = { { "pad 0.4 -> 0.2", PAD, "0.2" }, { "pad 0.2 -> 0.4", PAD, "0.4" },
		{ "tilt off", P, "0" }, { "tilt on", P, "1" } }
	local landed = {}
	hzSampler = hzSampler or CreateFrame("Frame")
	for _, change in ipairs(CHANGES) do
		local samples, began = {}, GetTime()
		hzSampler:SetScript("OnUpdate", function()
			ns.stillSince = GetTime()
			local x, y = BubbleSpot()
			if x then samples[#samples + 1] = { GetTime() - began, y } end
		end)
		local _, before = BubbleSpot()
		SetCVar(change[2], change[3])
		r:Sleep(1.2)
		hzSampler:SetScript("OnUpdate", nil)
		-- The move's share done by the first frame read after the write, and
		-- the time to 90% of it.
		local last = samples[#samples]
		local total = last and before and (last[2] - before) or 0
		local first = samples[1]
		local share = (first and math.abs(total) > 0.005) and (first[2] - before) / total or nil
		local at90
		for _, s in ipairs(samples) do
			if math.abs(total) > 0.005 and (s[2] - before) / total >= 0.9 then at90 = s[1] break end
		end
		landed[#landed + 1] = ("%s: %+.3f, %s at the first frame, 90%% by %s s"):format(change[1], total,
			share and ("%d%%"):format(share * 100) or "-", at90 and ("%.2f"):format(at90) or "-")
		local line = {}
		for i, s in ipairs(samples) do
			line[#line + 1] = ("%.3f:%.3f"):format(s[1], s[2])
			if #line == 40 or i == #samples then
				r:Log(("  %s frames (t:y) %s"):format(change[1], table.concat(line, " ")))
				line = {}
			end
		end
		r:Log(("padstep %s (before %s, %d frames)"):format(landed[#landed], Text(before), #samples))
	end
	KIT_STOPS.heightzoom()
	ns.ApplyShoulderCam()
	local back = zoom - Zoom()
	if math.abs(back) > 0.1 then ns.CallCameraFunction(back > 0 and "CameraZoomOut" or "CameraZoomIn", math.abs(back)) end
	r:Verdict(#landed == #CHANGES, "tilt writes traced: " .. table.concat(landed, "; "))
end

-- zoomstep: what a small CameraZoomIn really moves (wheelzoom, run qbc26:
-- 50 zooms of 0.1 a frame moved 7.5 yards, not 5; one real notch through
-- them 0.7; q6780: 50 of 0.15 moved 7.0, not 7.5). GetCameraZoom before and
-- 1 s after: single calls of 0.05 to 1 at a still 10 yards; then 10 x 0.1 a
-- frame apart, 10 x 0.1 in one frame, and 5 x 0.2 a frame apart. No bubble.
local function KitZoomStep(r)
	KitStart(r, "zoomstep")
	local function To(yards)
		local d = yards - Zoom()
		if math.abs(d) > 0.05 then ns.CallCameraFunction(d > 0 and "CameraZoomOut" or "CameraZoomIn", math.abs(d)) end
		r:Sleep(1)
	end
	r:Log(("cameraZoomSpeed %s, cameraDistanceRateMult %s"):format(Text(GetCVar("cameraZoomSpeed")),
		Text(GetCVar("cameraDistanceRateMult"))))
	local lines = {}
	local function Try(label, calls, amount, sameFrame)
		To(10)
		local from = Zoom()
		for i = 1, calls do
			CameraZoomIn(amount)
			if not sameFrame and i < calls then r:Sleep(0) end
		end
		local right = Zoom()
		r:Sleep(1)
		local moved = from - Zoom()
		lines[#lines + 1] = ("%s: asked %.2f, moved %.3f (%.3f a call; read at once %.3f)"):format(label, calls * amount, moved,
			moved / calls, from - right)
		r:Log("zoomstep " .. lines[#lines])
	end
	for _, amount in ipairs({ 0.05, 0.1, 0.15, 0.2, 0.25, 0.5, 1 }) do Try(("one of %.2f"):format(amount), 1, amount) end
	Try("10 x 0.1, a frame apart", 10, 0.1)
	Try("10 x 0.1, one frame", 10, 0.1, true)
	Try("5 x 0.2, a frame apart", 5, 0.2)
	Try("6 x 0.1667, a frame apart", 6, 1 / 6)
	To(12)
	r:Pass("measured: " .. table.concat(lines, "; "))
end

local function KitCalibrate(r)
	KitStart(r, "calibrate")
	local why = ns.ShoulderCalibrateCantStart and ns.ShoulderCalibrateCantStart()
	if why then return r:Fail("it can't start: " .. Text(why)) end
	if not ns.ShoulderCalibrateStart then return r:Fail("no Calibrate run on this copy") end
	local key = ns.ShoulderModelKey and ns.ShoulderModelKey() or "?"
	local was = ns.db.shoulderCalibrations and ns.db.shoulderCalibrations[key]
	was = was and was.when
	local ok, err = r:Click("Click Calibrate: it says lines in /say. Then stand still for about 10 s and leave the camera alone.",
		function() ns.ShoulderCalibrateStart() end, "Calibrate")
	if not ok then return r:Fail("it didn't start: " .. Text(err)) end
	r:Sleep(0.5)
	if not Running.calibrate() then return r:Fail("the run didn't start (/cine log shoulder)") end
	r:WaitFor(nil, { check = function() return not Running.calibrate() end })
	local c = ns.db.shoulderCalibrations and ns.db.shoulderCalibrations[key]
	if not c then return r:Fail("nothing saved for " .. Text(key) .. " (stopped? /cine log shoulder)") end
	if was and c.when == was then r:Log("(saved in the same minute as the one before: can't tell it's new)") end
	r:Log(("result: %s = %.2f, spread %.3f, %d readings, zoom %s"):format(key, c.factor or 0, c.spread or 0,
		c.readings or 0, Text(c.zoom)))
	r:Verdict(c.good == true, ("readings agree (spread %.3f, good under %.2f)"):format(c.spread or 0, CALIBRATE_SPREAD))
end

-- No word: what the Shoulder Cam's doing, and the words.
local function KitHelp(r)
	local d = ns.GetShoulderCamDebug and ns.GetShoulderCamDebug() or {}
	r:Fields("Shoulder Cam", {
		setting = function() return d.setting end, applied = function() return d.applied end,
		side = function() return d.side end, spot = function() return d.spot end, paused = function() return d.paused end,
		offset = function() return GetCVar(SHOULDER) end, centered = function() return GetCVar(CENTERED) end,
		follow = function() return d.follow end, model = function() return d.model end, size = function() return d.scale end,
		zoom = function() return Zoom() end })
	kitMode = { run = r, word = "help", words = "", seen = {}, verdicts = 0, printed = {} }
	local _, _, printed = KitDispatch("")
	KitSaid(r, printed)
	r:Pass("which run: /cine debug shoulder <word>, the words above")
end

-- selfbadge: the stand-in target frame of you with a theme's level badge:
-- its level in its ring's middle as it comes up, and again after its own
-- code puts the ring and level back on the game's spots (Respot does, as it
-- reads the game's frame again). The level sat off the ring, user 2026-12-01.
-- No action: up with no target (the side-by-side test's call).
local function KitSelfBadge(r)
	local function Num(v)
		if issecretvalue and issecretvalue(v) then return nil end
		return type(v) == "number" and v or nil
	end
	if InCombatLockdown() then r:WaitFor("Leave the fight first.", { events = { "PLAYER_REGEN_ENABLED" } }) end
	if not (ns.ShoulderSelfTargetBeside and ns.ShoulderSelfTargetFrame and ns.RefreshUnitStyle) then
		return r:Fail("no stand-in calls on this copy")
	end
	local kept
	if (ns.db.styleTheme or "game") == "game" and ns.ApplyStyleTheme and ns.StyleSnapshot then
		kept = ns.StyleSnapshot()
		ns.ApplyStyleTheme("fel", true)
		r:Log("theme for the run: fel (Fel Pact), yours put back at the end")
	else
		r:Log("theme: " .. Text(ns.db.styleTheme) .. ", shape " .. Text(ns.db.ufShape))
	end
	local function Done()
		ns.ShoulderSelfTargetBeside(nil)
		if kept and ns.RestoreStyleSnapshot then ns.RestoreStyleSnapshot(kept) end
	end
	if not ns.ShoulderSelfTargetBeside(0) then
		Done()
		return r:Fail("the stand-in didn't come up (/cine log shoulder)")
	end
	r:Sleep(0.8) -- (the style's settling pass is at 0.4)
	local f = ns.ShoulderSelfTargetFrame()
	local main = f and f.TargetFrameContent and f.TargetFrameContent.TargetFrameContentMain
	local ring, text = main and main.LevelBackgroundCircle, main and main.LevelText
	if not (ring and text) then
		Done()
		return r:Fail("the stand-in has no level ring or level")
	end
	-- (How far the level's words are from the ring's middle, across and up.)
	local function Off(label)
		local rx, ry = ring:GetCenter()
		local tx, ty = text:GetCenter()
		local wide, justify = text:GetStringWidth(), text:GetJustifyH()
		local words = justify == "RIGHT" and text:GetRight() and text:GetRight() - wide / 2
			or justify == "LEFT" and text:GetLeft() and text:GetLeft() + wide / 2 or tx
		if not (Num(rx) and Num(ry) and Num(words) and Num(ty)) then
			r:Log(label .. ": unreadable")
			return nil
		end
		local point, rel, relPoint, x, y = text:GetPoint(1)
		local file, size = text:GetFont()
		r:Log(("%s: ring %.1fx%.1f at %.1f,%.1f; level %q at %.1f,%.1f (words %.1f wide, justify %s, font %s %.1f), off %.1f across %.1f up; level's point %s on %s %s %s,%s; ring shown %s"):format(
			label, ring:GetWidth(), ring:GetHeight(), rx, ry, Text(text:GetText()), words, ty, wide, Text(justify),
			Text(file and file:match("[^\\/]+$")), size or 0, words - rx, ty - ry, Text(point),
			rel == f.portrait and "the portrait" or rel == f and "the frame" or Text(rel and rel.GetName and rel:GetName()),
			Text(relPoint), Text(x and ("%.1f"):format(x)), Text(y and ("%.1f"):format(y)), Text(ns.Flag(ring:IsVisible()))))
		return math.max(math.abs(words - rx), math.abs(ty - ry)), ring:GetWidth()
	end
	local off1, ringW = Off("as it came up")
	r:Verdict(off1 ~= nil and off1 <= 1, ("as it comes up, the level's in its ring's middle (off by %s, 1 at most)"):format(
		off1 and ("%.1f"):format(off1) or "?"))
	r:Shot("the stand-in as it came up", { behind = f })
	-- (As Respot puts them back: the ring at its full size on the frame, the
	-- level by its right side on the frame, both on the game's spots.)
	local left, top = ring:GetLeft(), ring:GetTop()
	local fl, ft = f:GetLeft(), f:GetTop()
	if not (Num(left) and Num(top) and Num(fl) and Num(ft) and Num(ringW)) then
		Done()
		return r:Fail("the ring's place can't be read")
	end
	local scale = f:GetEffectiveScale() / ring:GetEffectiveScale()
	ring:ClearAllPoints()
	ring:SetSize(ringW / 0.62, ring:GetHeight() / 0.62)
	ring:SetPoint("TOPLEFT", f, "TOPLEFT", (left - fl) / scale - 6, (top - ft) / scale + 4)
	text:ClearAllPoints()
	text:SetPoint("RIGHT", f, "TOPLEFT", (left - fl) / scale + 8, (top - ft) / scale - 4)
	local off2 = Off("put back on the game's spots by its frame")
	r:Log(("(before the fix it stayed like this: off by %s)"):format(off2 and ("%.1f"):format(off2) or "?"))
	ns.RefreshUnitStyle(true)
	r:Sleep(0.3)
	local off3, ringW3 = Off("after the style's next pass")
	r:Verdict(off3 ~= nil and off3 <= 1, ("after its frame moved them, the level's back in its ring's middle (off by %s)"):format(
		off3 and ("%.1f"):format(off3) or "?"))
	r:Verdict(ringW3 ~= nil and math.abs(ringW3 - ringW) <= 0.5, ("the ring's its badge size again (%.1f, was %.1f)"):format(
		ringW3 or 0, ringW))
	r:Shot("the stand-in after its frame moved the badge", { behind = f })
	Done()
end

-- badgespot: where the theme's level badge sits on the portrait, the
-- stand-in of you against the game's target frame (any target: the badge's
-- place doesn't hang on who). Yours sat further in, under the face; your
-- pet's on the portrait's corner, user's screenshots 2026-12-01. Your own
-- theme, as it is. One action: target an NPC or your pet.
local function KitBadgeSpot(r)
	local function Num(v)
		if issecretvalue and issecretvalue(v) then return nil end
		return type(v) == "number" and v or nil
	end
	if InCombatLockdown() then r:WaitFor("Leave the fight first.", { events = { "PLAYER_REGEN_ENABLED" } }) end
	if not (ns.ShoulderSelfTargetBeside and ns.ShoulderSelfTargetFrame and ns.RefreshUnitStyle) then
		return r:Fail("no stand-in calls on this copy")
	end
	r:Log(("theme %s, shape %s, layout %s"):format(Text(ns.db.styleTheme), Text(ns.db.ufShape),
		Text(ns.UnitThemeLayout and ns.UnitThemeLayout())))
	r:WaitFor("Target your pet or any NPC (not yourself), then leave it targeted.", { check = function()
		return UnitExists("target") and not ns.Flag(UnitIsUnit("target", "player")) or nil
	end })
	r:Sleep(0.6)
	local game = _G.TargetFrame
	local art = game and game.TargetFrameContainer and game.TargetFrameContainer.FrameTexture
	local h = art and Num(art:GetHeight()) or 100
	local bottom = art and Num(art:GetBottom()) or 400
	if not ns.ShoulderSelfTargetBeside(bottom > h + 160 and -(h + 80) or (h + 80)) then
		ns.ShoulderSelfTargetBeside(nil)
		return r:Fail("the stand-in didn't come up (/cine log shoulder)")
	end
	r:Sleep(0.8) -- (the style's settling pass is at 0.4)
	local ours = ns.ShoulderSelfTargetFrame()
	-- (The ring's middle from the portrait's outer bottom corner, in parts of
	-- the portrait's width, as ns.ThemeBadgeSpot has it; and every size read.)
	local function Geo(label, frame)
		local main = frame and frame.TargetFrameContent and frame.TargetFrameContent.TargetFrameContentMain
		local ring, text, portrait = main and main.LevelBackgroundCircle, main and main.LevelText, frame and frame.portrait
		if not (ring and portrait) then
			r:Log(label .. ": no ring or portrait")
			return nil
		end
		local s = portrait:GetEffectiveScale() / frame:GetEffectiveScale()
		local pl, pr, pb, pt = portrait:GetLeft(), portrait:GetRight(), portrait:GetBottom(), portrait:GetTop()
		local rx, ry = ring:GetCenter()
		local fx = frame.healthbar and frame.healthbar:GetCenter()
		if not (Num(pl) and Num(pr) and Num(pb) and Num(pt) and Num(rx) and Num(ry)) then
			r:Log(label .. ": unreadable")
			return nil
		end
		local px = (pl + pr) / 2
		local flip = Num(fx) and px > fx
		local wide = pr - pl
		local across = flip and (pr - rx * ring:GetEffectiveScale() / portrait:GetEffectiveScale()) or
			(rx * ring:GetEffectiveScale() / portrait:GetEffectiveScale() - pl)
		local rs = ring:GetEffectiveScale() / portrait:GetEffectiveScale()
		local up = ry * rs - pb
		local point, rel, relPoint, x, y = ring:GetPoint(1)
		local tx, ty
		if text then tx, ty = text:GetCenter() end
		r:Log(("%s: portrait %.1fx%.1f (scale %.3f), ring %.1f wide, ring middle %.1f in, %.1f up from the outer bottom corner = %.3f, %.3f of the portrait; flipped %s; ring's point %s on %s %s %s,%s; level at %s,%s (ring %.1f,%.1f)"):format(
			label, wide, pt - pb, s, ring:GetWidth() * rs, across, up, across / wide, up / wide, Text(flip), Text(point),
			rel == portrait and "the portrait" or rel == frame and "the frame" or Text(rel and rel.GetName and rel:GetName() or rel),
			Text(relPoint), Text(x and ("%.1f"):format(x)), Text(y and ("%.1f"):format(y)),
			Text(tx and ("%.1f"):format(tx)), Text(ty and ("%.1f"):format(ty)), rx, ry))
		for _, name in ipairs({ "holder", "TargetFrameContainer" }) do
			local part = frame[name]
			if part and part.GetSize then
				r:Log(("%s %s: %.1fx%.1f"):format(label, name, part:GetWidth() or 0, part:GetHeight() or 0))
			end
		end
		local off = Num(tx) and Num(ty) and math.max(math.abs(tx - rx), math.abs(ty - ry)) or nil
		return { across / wide, up / wide, ring:GetWidth() * rs / wide, wide, off }
	end
	local g, o = Geo("game", game), Geo("ours", ours)
	if g and o then
		r:Verdict(math.abs(g[1] - o[1]) <= 0.02 and math.abs(g[2] - o[2]) <= 0.02,
			("the ring on the same spot of the portrait: game %.3f in, %.3f up; ours %.3f in, %.3f up"):format(g[1], g[2], o[1], o[2]))
		r:Verdict(math.abs(g[3] - o[3]) <= 0.02, ("the ring the same size for its portrait: game %.3f, ours %.3f (portraits %.1f, %.1f)"):format(
			g[3], o[3], g[4], o[4]))
		r:Verdict(math.abs(g[4] - o[4]) <= 1, ("the portraits the same size: game %.1f, ours %.1f"):format(g[4], o[4]))
		-- (The game's level is 0.5 under its ring's middle: ours as close, the
		-- 2026-12-01 run had it 0.9 to the right.)
		r:Verdict(g[5] ~= nil and o[5] ~= nil and math.abs(g[5] - o[5]) <= 0.3,
			("the level as far from its ring's middle: game %s, ours %s"):format(Text(g[5] and ("%.1f"):format(g[5])),
			Text(o[5] and ("%.1f"):format(o[5]))))
	else
		r:Fail("a frame couldn't be measured")
	end
	r:Shot("the game's target frame and the stand-in", { behind = { game, ours } })
	ns.ShoulderSelfTargetBeside(nil)
end

-- petclick: with Keep the shoulder when selecting yourself on, your pet
-- frame takes the mouse: "i cant click my pet frame with this setting on",
-- user 2026-12-01. Our select button covers your player frame, and the pet
-- frame is the player frame's child. Logs both places and their overlap,
-- then what's under your mouse on the pet frame. One action: hover it.
local function KitPetClick(r)
	if InCombatLockdown() then r:WaitFor("Leave the fight first.", { events = { "PLAYER_REGEN_ENABLED" } }) end
	local pet = _G.PetFrame
	if not UnitExists("pet") then
		r:WaitFor("Call your pet (it needs to be out for this test).", { check = function() return UnitExists("pet") or nil end })
		r:Sleep(0.6)
	end
	if not ns.Setting("shoulderCam") then r:Set("shoulderCam", true) end
	r:Set("shoulderCamFakeSelf", true)
	local state
	for _ = 1, 25 do
		state = ns.ShoulderFakeSelfState and ns.ShoulderFakeSelfState() or {}
		if state.want and state.covered then break end
		r:Sleep(0.2)
	end
	local button = state.button
	if not (button and button:IsShown()) then return r:Fail("our select button isn't up: " .. Text(state.why)) end
	local function Box(label, f)
		if not (f and f.GetLeft and f:GetLeft()) then
			r:Log(label .. ": no place")
			return nil
		end
		local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
		local box = { f:GetLeft() * k, f:GetBottom() * k, f:GetRight() * k, f:GetTop() * k }
		local hl, hr, ht, hb = 0, 0, 0, 0
		if f.GetHitRectInsets then hl, hr, ht, hb = f:GetHitRectInsets() end
		r:Log(("%s: left %.1f bottom %.1f right %.1f top %.1f; strata %s level %s; shown %s, mouse %s, hit insets %s %s %s %s, parent %s"):format(
			label, box[1], box[2], box[3], box[4], Text(f:GetFrameStrata()), Text(f:GetFrameLevel()), Text(f:IsVisible()),
			Text(f.IsMouseEnabled and f:IsMouseEnabled()), Text(hl), Text(hr), Text(ht), Text(hb),
			Text(f:GetParent() and f:GetParent():GetName())))
		return box
	end
	local p, f = Box("PetFrame", pet), Box("PlayerFrame", _G.PlayerFrame)
	-- (The pet frame's hit box: where it takes clicks.)
	local hit
	if p then
		local l, rr, t, bb = pet:GetHitRectInsets()
		local k = pet:GetEffectiveScale() / UIParent:GetEffectiveScale()
		hit = { p[1] + l * k, p[2] + bb * k, p[3] - rr * k, p[4] - t * k }
	end
	local function Overlap(a, c)
		return math.max(0, math.min(a[3], c[3]) - math.max(a[1], c[1])) * math.max(0, math.min(a[4], c[4]) - math.max(a[2], c[2]))
	end
	-- (Every piece of ours shown: none on the pet's hit box, and with it they
	-- fill your frame's box, no gap a click would select you through.)
	local shown, area, underOurs = 0, 0, 0
	local b = Box("our select button (piece 1)", button)
	for i, piece in ipairs(state.pieces or { button }) do
		if piece:IsShown() then
			local box = i == 1 and b or Box("our select button (piece " .. i .. ")", piece)
			if box then
				shown = shown + 1
				area = area + (box[3] - box[1]) * (box[4] - box[2])
				if hit then underOurs = underOurs + Overlap(box, hit) end
			end
		end
	end
	if f and hit then
		local frameArea = (f[3] - f[1]) * (f[4] - f[2])
		local petIn = Overlap(f, hit)
		r:Log(("pieces shown %d, covering %.0f; your frame's box %.0f, the pet's hit box in it %.0f"):format(shown, area,
			frameArea, petIn))
		r:Verdict(underOurs < 1, ("none of ours on your pet frame's hit box (%.0f under ours)"):format(underOurs))
		r:Verdict(math.abs(area + petIn - frameArea) < 2, ("ours and the pet's hit box fill your frame's box (%.0f + %.0f of %.0f)"):format(
			area, petIn, frameArea))
	end
	r:Shot("your player and pet frames", { behind = { _G.PlayerFrame, pet } })
	local function Under()
		local focus = ns.MouseFocus()
		local name = focus and (focus.GetName and focus:GetName() or (focus == button and "our select button") or tostring(focus))
		return focus, Text(name)
	end
	-- (What of the pet frame takes the mouse: its own hit box is only its
	-- portrait (insets 7/66/6/7); its bars and name may be frames of their own.)
	local function Kids(parent, depth)
		for _, kid in ipairs({ parent:GetChildren() }) do
			if kid:IsVisible() and kid.IsMouseEnabled and kid:IsMouseEnabled() then
				local k = kid:GetEffectiveScale() / UIParent:GetEffectiveScale()
				r:Log(("pet frame part taking the mouse: %s, %.1f %.1f %.1f %.1f, level %s"):format(
					Text(kid.GetDebugName and kid:GetDebugName() or kid:GetName()), (kid:GetLeft() or 0) * k,
					(kid:GetBottom() or 0) * k, (kid:GetRight() or 0) * k, (kid:GetTop() or 0) * k, Text(kid:GetFrameLevel())))
			end
			if depth < 4 then Kids(kid, depth + 1) end
		end
	end
	Kids(pet, 1)
	local function Where()
		local x, y = GetCursorPosition()
		local s = UIParent:GetEffectiveScale()
		return x / s, y / s
	end
	local function OnPet(focus)
		for _ = 1, 8 do
			if not focus then return false end
			if focus == pet then return true end
			focus = focus.GetParent and focus:GetParent()
		end
		return false
	end
	-- (The part that was under ours: the pet frame inside your frame's box.
	-- Held still, then asked of the game too, with the setting off for a
	-- moment, the mouse where it is: what the game gives that spot is what
	-- ours must give it.)
	local still, lastX, lastY = 0, nil, nil
	r:WaitFor("Move the mouse onto your PET frame's NAME (its top half) and hold it STILL for 2 seconds.", { check = function()
		local x, y = Where()
		local inside = p and f and x >= p[1] and x <= p[3] and y >= p[2] and y <= p[4]
			and x >= f[1] and x <= f[3] and y >= f[2] and y <= f[4]
		if inside and lastX and math.abs(x - lastX) < 0.5 and math.abs(y - lastY) < 0.5 then
			still = still + 1
		else
			still = 0
		end
		lastX, lastY = x, y
		return inside and still >= 8 or nil
	end })
	local x1, y1 = Where()
	local focusOn, nameOn = Under()
	r:Set("shoulderCamFakeSelf", false)
	r:Sleep(0.7)
	local x2, y2 = Where()
	local focusOff, nameOff = Under()
	r:Set("shoulderCamFakeSelf", true)
	r:Log(("mouse at %.1f,%.1f (then %.1f,%.1f): with the setting on, on %s; off (the game's), on %s; in the pet's own hit box %s"):format(
		x1, y1, x2, y2, nameOn, nameOff, Text(hit and x1 >= hit[1] and x1 <= hit[3] and y1 >= hit[2] and y1 <= hit[4])))
	if math.abs(x1 - x2) > 1 or math.abs(y1 - y2) > 1 then return r:Fail("the mouse moved between the two reads: run it again") end
	if OnPet(focusOff) then
		r:Verdict(OnPet(focusOn), ("the game gives that spot to your pet frame (%s), and so do we (%s)"):format(nameOff, nameOn))
	else
		r:Verdict(focusOn ~= focusOff, ("the game gives that spot to %s, not your pet frame; ours (%s) keeps selecting yourself off it"):format(
			nameOff, nameOn))
	end
end

local KIT_NEEDS = "what the word's run says: most want the Shoulder Cam on, out of a fight, on foot (its box says)"
-- formhold: your form read held while you stay in it. Run q0c16 (2026-12-02,
-- a druid in Cat Form, perf step 9): at a shoulder swap the game's form read
-- went to none with no model change ("no model event in 0.4 s, going by form
-- nil"), so the Shoulder Cam sized you as your caster form (offset 1.70, not
-- 0.92) for about 6 s; meanwhile Cat Form casts failed with "You are in
-- shapeshift form". Why: not known. This watches it: in your form, standing
-- still, every change of the form reads, the form's buff, Prowl, the
-- Shoulder Cam's form and size, the offset, Cat Form casts, Cinematic's Prowl
-- button and the game's error lines, through what q0c16 did then (a swap and
-- back, the part timings).
local FORM_BUFFS = { [1] = 768, [16] = 2645, [5] = 5487, [8] = 9634 } -- (form id -> its buff: cat, ghost wolf, bear, dire bear)
local function KitFormHold(r)
	local function FormId()
		local ok, id = pcall(GetShapeshiftFormID)
		return ok and id or nil
	end
	-- (Already in it: no box. Else the one ask.)
	local inForm = (FormId() ~= nil and FORM_BUFFS[FormId()] ~= nil)
		or r:WaitFor("Shift into Cat Form (or Ghost Wolf), out of a fight, and stand still.", {
			check = function() return FormId() ~= nil and FORM_BUFFS[FormId()] ~= nil end })
	if not inForm then return r:Skip("not in Cat Form or Ghost Wolf") end
	local form = FormId()
	local buff = FORM_BUFFS[form]
	-- (The fix for q0c16's loss, 2026-12-02: a form read lost with the form's
	-- buff on keeps your size. It goes by the game naming that buff plainly;
	-- if it doesn't here, the fix does nothing: checked first.)
	if ns.ShoulderFormBuffOn then
		r:Verdict(ns.ShoulderFormBuffOn(form) == true, ("the Shoulder Cam reads your form's buff plainly (form %s, buff %s): %s")
			:format(Text(form), Text(buff), tostring(ns.ShoulderFormBuffOn(form))))
	end
	local function Buffed()
		local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, buff)
		return ok and aura ~= nil
	end
	local function Prowling()
		local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, 5215)
		return ok and aura ~= nil
	end
	-- (The reads without the offset: run q6235's swap glide wrote a line a
	-- frame and filled the log; the offset's logged with each line, and its
	-- glides summed up apart.)
	local function Reads()
		local okIndex, index = pcall(GetShapeshiftForm)
		local key = ns.ShoulderModelKey and ns.ShoulderModelKey() or "?"
		local scale = ns.ShoulderModelScale and ns.ShoulderModelScale() or 0
		return ("form id %s, form index %s, buff %s, prowl %s | Shoulder Cam %s, size %.2f"):format(
			Text(FormId()), okIndex and Text(index) or "?", tostring(Buffed()), tostring(Prowling()), Text(key), scale or 0)
	end
	local function State() return ("%s, offset %s"):format(Reads(), Text(GetCVar("test_cameraOverShoulder"))) end
	local start, last = GetTime(), nil
	local lost, keyLost, lines, offsetSteps = 0, 0, 0, 0
	local missingSince, modelSince, counted, misreads = nil, nil, false, 0
	local casts, clicks = 0, 0 -- (in the key window: whether the presses were tried)
	local lastOffset = GetCVar("test_cameraOverShoulder")
	local function Line(text)
		lines = lines + 1
		if lines <= 120 then r:Log(("  +%.2f s %s"):format(GetTime() - start, text)) end
	end
	local watch = CreateFrame("Frame")
	watch:SetScript("OnUpdate", function()
		local now = Reads()
		if now ~= last then
			last = now
			Line(State())
		end
		local offset = GetCVar("test_cameraOverShoulder")
		if offset ~= lastOffset then offsetSteps, lastOffset = offsetSteps + 1, offset end
		-- (A misread: no form read while the form's buff is on, past 0.3 s with
		-- no model change. A real leave reads none ~0.13 s before the buff
		-- goes and the model changes by 0.16 s: run qbd4c.)
		if FormId() == nil and Buffed() then
			missingSince = missingSince or GetTime()
			if not counted and GetTime() - missingSince > 0.3 and not modelSince then
				counted = true
				misreads = misreads + 1
				Line(("MISREAD: no form read for %.2f s with the form's buff on and no model change | %s"):format(
					GetTime() - missingSince, State()))
			end
		else
			missingSince, modelSince, counted = nil, nil, false
		end
		if FormId() ~= form and Buffed() then lost = lost + 1 end
		local key = ns.ShoulderModelKey and ns.ShoulderModelKey() or ""
		if Buffed() and not tostring(key):find("form" .. form .. "$") and not tostring(key):find("^mount") then
			keyLost = keyLost + 1
		end
	end)
	for _, event in ipairs({ "UPDATE_SHAPESHIFT_FORM", "UPDATE_SHAPESHIFT_FORMS", "UI_ERROR_MESSAGE" }) do
		pcall(watch.RegisterEvent, watch, event)
	end
	for _, event in ipairs({ "UNIT_MODEL_CHANGED", "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED",
		"UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_FAILED_QUIET" }) do
		pcall(watch.RegisterUnitEvent, watch, event, "player")
	end
	watch:SetScript("OnEvent", function(_, event, ...)
		local args = { ... }
		local what = ""
		if event:find("^UNIT_SPELLCAST") then
			if r.formHoldKeys and event == "UNIT_SPELLCAST_SENT" then casts = casts + 1 end
			local spell = select(event == "UNIT_SPELLCAST_SENT" and 4 or 3, ...)
			local okName, name = pcall(function() return C_Spell and C_Spell.GetSpellName(spell) or GetSpellInfo(spell) end)
			what = (" %s (%s)"):format(okName and Text(name) or "?", Text(spell))
		elseif event == "UI_ERROR_MESSAGE" then
			what = " " .. Text(args[2])
		elseif event == "UNIT_MODEL_CHANGED" and missingSince then
			modelSince = GetTime()
		end
		Line(("event %s%s | %s"):format(event, what, State()))
	end)
	-- (Cinematic's Prowl button, QoL/Druid.lua: a click logged.)
	local prowlButton = _G.CinematicDruidProwlButton
	if prowlButton and not prowlButton.cinematicFormHoldHooked then
		prowlButton.cinematicFormHoldHooked = true
		prowlButton:HookScript("PreClick", function(_, button, down)
			if r.formHoldWatching then Line(("Cinematic's Prowl button clicked (%s, down %s)"):format(Text(button), Text(down))) end
			if r.formHoldKeys then clicks = clicks + 1 end
		end)
	end
	r.formHoldWatching = true
	Line("start: " .. State())
	r:Sleep(3)
	-- (What run q0c16 did when it went: a shoulder swap and back, then the part timings.)
	local swap = ns.ShoulderSwapButton
	if swap then
		Line("shoulder swap")
		swap:Click()
		r:Sleep(3)
		Line("shoulder swap back")
		swap:Click()
		r:Sleep(3)
	end
	if ns.ShoulderTimingParts then
		Line("the part timings, each once")
		for _, part in ipairs(ns.ShoulderTimingParts()) do pcall(part[2]) end
	end
	r:Sleep(3)
	Line(("after the swaps: %d offset steps so far | %s"):format(offsetSteps, State()))
	-- (Run q0c16 had Cat Form cast, and failing "You are in shapeshift form",
	-- while the read was off: what Cinematic's druid Prowl key does if the
	-- game says no form in Cat Form ([noform:3] !Cat Form). So that key, by
	-- its own binding: run qbd4c asked for "your Cat Form key", which took
	-- you out and in, real changes all.)
	local slot = ns.DruidProwlSlot and ns.DruidProwlSlot()
	local key = (slot and GetBindingKey(slot)) or GetBindingKey("CLICK CinematicDruidProwlButton:LeftButton")
	Line(("the druid Prowl key: %s (slot %s)"):format(Text(key), Text(slot)))
	r:Prompt(key and ("Staying in Cat Form, press %s (Cinematic's druid Prowl key) 3 or 4 times in the next 10 seconds."):format(key)
		or "Staying in Cat Form, press the key you use for Prowl 3 or 4 times in the next 10 seconds.", nil, 10)
	Line("your key presses: 10 s")
	r.formHoldKeys = true
	r:Sleep(10)
	r.formHoldKeys = nil
	r:Sleep(2)
	r.formHoldWatching = nil
	watch:SetScript("OnUpdate", nil)
	watch:UnregisterAllEvents()
	watch:SetScript("OnEvent", nil)
	r:Log(("%d change lines (%s logged), %d offset steps"):format(lines, lines > 120 and "the first 120" or "all",
		offsetSteps))
	-- (Judged whether or not you left the form on the way: a real leave and
	-- its way back aren't misreads. lost and keyLost count those moments too,
	-- so they're logged, not judged.)
	r:Log(("frames the form read differed with the buff on: %d; frames the Shoulder Cam's form differed: %d (real "
		.. "changes included)"):format(lost, keyLost))
	-- (A pass that can't fail is no pass: run q10ba's 10 s saw no press, cast
	-- or click at all, and passed. With none seen in the window, it's said.)
	if casts == 0 and clicks == 0 then
		return r:Skip(("no cast and no click of Cinematic's Prowl button seen while it asked for the key: the presses "
			.. "weren't tried (misreads %d)"):format(misreads))
	end
	r:Verdict(misreads == 0, ("no misread of your form (no form read past 0.3 s with its buff on and no model change): "
		.. "%d (casts seen %d, Prowl button clicks %d)"):format(misreads, casts, clicks))
end

local kitDef = ns.TestKit and ns.TestKit.Define({
	name = "shoulder",
	key = "shoulderTest",
	title = "Shoulder Cam tests",
	about = "the Shoulder Cam's runs, one per word: /cine debug shoulder scan, sweep offsets, selfframe... (its own lines in /cine log shoulder)",
	needs = KIT_NEEDS,
	settings = KIT_KEEP,
	cvars = { SHOULDER, CENTERED, REDUCE, "cameraFov", "chatBubbles", "cameraDistanceRateMult",
		"test_cameraDynamicPitch", "test_cameraDynamicPitchBaseFovPad" },
	context = function()
		local d = ns.GetShoulderCamDebug and ns.GetShoulderCamDebug() or {}
		return ("shoulder: %s | setting %s, applied %s, side %s, spot %s, follow %s, zoom %.1f"):format(Who(),
			Text(d.setting), Text(d.applied), Text(d.side), Text(d.spot), Text(d.follow), tonumber(Zoom()) or 0)
	end,
	-- Only the step of the word typed (after a reload or by number: those steps).
	-- (Two or more step words, "height heightsweep": each of them, in order;
	-- only the first ran till q1e1e, 2026-12-09, its sweep never started.)
	setup = function(run)
		local words = ((run.arg or ""):gsub("%f[%w]full%f[%W]", ""))
		local steps = run.def.steps
		local picked = {}
		for w in words:gmatch("%a+") do
			local n = run.def.stepOf[w]
			if n and steps[n].key == w then picked[#picked + 1] = { step = steps[n], number = n } end
		end
		if #picked > 1 then
			table.sort(picked, function(a, b) return a.number < b.number end)
			run.steps = picked
			return
		end
		local word = words:match("^%s*(%a+)")
		local number
		if word then
			number = run.def.stepOf[word] or run.def.stepOf.other
		elseif not (run.arg or ""):find("%d") then
			number = 1
		end
		if number then run.steps = { { step = steps[number], number = number } } end
	end,
	-- Stop, Skip step or the word typed again: a run still going stopped,
	-- its own put-back done (the kit's box stays; its late boxes dropped).
	finish = function()
		local m = kitMode
		if not m or m.boxDone then return end
		local running = Running[m.word]
		if not (running and running()) then return end
		local ok, err = pcall(KIT_STOPS[m.word] or function() KitDispatch(m.words) end)
		if not ok then ns.Log("shoulder", "kit stop failed: " .. Text(err)) end
	end,
	putBack = function()
		if ns.ApplyShoulderCam then pcall(ns.ApplyShoulderCam) end
		return "the Shoulder Cam applied again"
	end,
	steps = {
		{ key = "help", title = "the Shoulder Cam now, and the words", handsOff = true, run = KitHelp },
		{ key = "scan", title = "every camera setting, its default, who you are", handsOff = true,
			run = function(r) KitMode(r, "scan") end },
		{ key = "frames", title = "where the frames that follow you are anchored", handsOff = true,
			run = function(r) KitMode(r, "frames") end },
		{ key = "watch", title = "camera setting changes watched (on or off; stays over a reload)", handsOff = true,
			run = function(r) KitMode(r, "watch") end },
		{ key = "quiet", title = "the experimental warning's event kept from the game (on or off)", handsOff = true,
			run = function(r) KitMode(r, "quiet") end },
		{ key = "try", title = "one of the game's experimental camera settings on or off", handsOff = true,
			run = function(r) KitMode(r, "try") end },
		{ key = "padscan", title = "every gamepad, centering or following setting", handsOff = true,
			run = function(r) KitMode(r, "padscan") end },
		{ key = "swingsize", title = "the swing timer's sizes (also: sizes)", handsOff = true,
			run = function(r) KitMode(r, "swingsize") end },
		{ key = "on", title = "the Shoulder Cam on", handsOff = true, run = function(r) KitMode(r, "on") end },
		{ key = "off", title = "the Shoulder Cam off", handsOff = true, run = function(r) KitMode(r, "off") end },
		{ key = "left", title = "over the left shoulder", handsOff = true, run = function(r) KitMode(r, "left") end },
		{ key = "right", title = "over the right shoulder", handsOff = true, run = function(r) KitMode(r, "right") end },
		{ key = "spot", title = "Side on screen, spot <percent>", handsOff = true, run = function(r) KitMode(r, "spot") end },
		{ key = "strength", title = "Frames follow strength, strength <percent>", handsOff = true,
			run = function(r) KitMode(r, "strength") end },
		{ key = "layout", title = "the Shoulder Cam layout made again and switched to", handsOff = true,
			run = function(r) KitMode(r, "layout") end },
		{ key = "sweep", title = "where you really are on screen, read off your chat bubble", run = KitSweep },
		{ key = "calibrate", title = "your model's size factor, the player copy's Calibrate run", run = KitCalibrate },
		{ key = "height", title = "Height on screen: the tilt it writes at 100% and 50%, yours back at 0% and Shoulder Cam off, a shot",
			handsOff = true, run = KitHeight },
		{ key = "heightsweep", title = "how low the game's camera tilt puts you on screen, per strength and zoom (sweep height)",
			say = "Stand still on a ground mount somewhere open and flat, nothing targeted.",
			run = function(r) KitSweep(r, "height") end },
		{ key = "heightupsweep", title = "how high the game's camera tilt can put you on screen: pads 0.4 to 2, per zoom (sweep heightup)",
			say = "Stand still on a ground mount somewhere open and flat, nothing targeted.",
			run = function(r) KitSweep(r, "heightup") end },
		{ key = "heighttopsweep", title = "where the game's camera tilt turns near its top pad (0.85 to 1) at 8, 4 and 12 yards (sweep heighttop)",
			say = "Stand still on a ground mount somewhere open and flat, nothing targeted.",
			run = function(r) KitSweep(r, "heighttop") end },
		{ key = "heightzoom", title = "where you are on screen each frame as you zoom, Height on screen off, on, and on with the offset held",
			say = "Stand still somewhere open and flat, on a ground mount if you can, nothing targeted.",
			run = KitHeightZoom },
		{ key = "zoomsmooth", title = "zooming with Height on screen: notches, each notch in 10 small zooms, and a faster camera",
			say = "Stand still somewhere open and flat, nothing targeted.", run = function(r) KitHeightZoom(r, "smooth") end },
		{ key = "wheelzoom", title = "Height on screen's smooth wheel: your wheel goes to it, each notch slides, the same distance, back at 0%",
			say = "Stand still somewhere open and flat, nothing targeted. One scroll of your wheel when the box asks.",
			run = function(r) KitHeightZoom(r, "wheel") end },
		{ key = "zoomstep", title = "what a small zoom really moves: single calls 0.05-1 yard, and runs of small ones",
			handsOff = true, run = KitZoomStep },
		{ key = "padstep", title = "a tilt write at a still zoom, each frame: lands at once or glides",
			say = "Stand still somewhere open and flat, nothing targeted.", run = KitPadStep },
		{ key = "cams", title = "every camera setting and each ActionCam word's changes", handsOff = true,
			run = function(r) KitMode(r, "cams") end },
		{ key = "prdcheck", title = "the personal resource display under you at each zoom", handsOff = true,
			run = function(r) KitMode(r, "prdcheck") end },
		{ key = "walls", title = "two timed doorway walks, as is and with the wall setting",
			say = "Walk where the box says (two timed walks).", run = function(r) KitMode(r, "walls") end },
		{ key = "forms", title = "the view's bump as you shift form",
			say = "Shift in and out of your form when the box says.", run = function(r) KitMode(r, "forms") end },
		{ key = "formhold", title = "your form read held while you stay in it (Cat Form, Ghost Wolf): run q0c16's loss",
			say = "Shift into Cat Form (or Ghost Wolf) when the box says, then stand still.", run = KitFormHold },
		{ key = "shift", title = "one shift timing measured (shift [n|move])",
			say = "Shift into your form and back out when the box says.", run = function(r) KitMode(r, "shift") end },
		{ key = "map", title = "what a camera setting does (map still|talk|ramp|back|walk|enemy|soft|switch)",
			say = "Do what the box says (record your screen).", run = function(r) KitMode(r, "map") end },
		{ key = "zoomcurve", title = "zooming with the Shoulder Cam, step by step",
			say = "Record your screen; do what the box says.", run = function(r) KitMode(r, "zoomcurve") end },
		{ key = "mounts", title = "how much a mount scales the offset",
			say = "Mount and dismount when the box says.", run = function(r) KitMode(r, "mounts") end },
		{ key = "aimclick", title = "how far Turn to your target turns the camera",
			say = "Click the dummy when the box says.", run = function(r) KitMode(r, "aimclick") end },
		{ key = "drag", title = "your camera turns, seen by an addon",
			say = "Drag the camera when the box says.", run = function(r) KitMode(r, "drag") end },
		{ key = "follow", title = "Frames follow the turn (follow [trial])",
			say = "Do what the box says (record your screen).", run = function(r) KitMode(r, "follow") end },
		{ key = "lock", title = "which unit frames lock in fights",
			say = "Fight the training dummy when the box says.", run = function(r) KitMode(r, "lock") end },
		{ key = "angles", title = "how far the turn toward your target goes",
			say = "Click the dummy when the box says.", run = function(r) KitMode(r, "angles") end },
		{ key = "selftarget", title = "why the camera goes to the middle with yourself targeted",
			say = "Target yourself and clear it when the box says.", run = function(r) KitMode(r, "selftarget") end },
		{ key = "selfdodge", title = "the settings selftarget didn't try",
			say = "Target yourself and clear it when the box says.", run = function(r) KitMode(r, "selfdodge") end },
		{ key = "durations", title = "the stand-in's buff and debuff timers, out of and in a fight",
			say = "Do what the box says (a fight at the end).", run = function(r) KitMode(r, "durations") end },
		{ key = "partyself", title = "selecting yourself in the party and raid frames",
			say = "Click in the party frames when the box says (a fight at the end).",
			run = function(r) KitMode(r, "partyself") end },
		{ key = "selfwhere", title = "Keep the shoulder when selecting yourself, turned on with no reload (selfwhere [fight])",
			say = "Click your frame when the box says.", run = function(r) KitMode(r, "selfwhere") end },
		{ key = "selfframe", title = "the stand-in target frame of you",
			say = "Select yourself when the box says (a fight at the end).", run = function(r) KitMode(r, "selfframe") end },
		{ key = "selfbadge", title = "the stand-in's level in its theme badge's middle, also after it's moved",
			handsOff = true, run = KitSelfBadge },
		{ key = "badgespot", title = "the stand-in's level badge on the portrait's same spot as the game's target frame",
			say = "Target your pet or any NPC when the box says.", run = KitBadgeSpot },
		{ key = "petclick", title = "your pet frame takes the mouse with Keep the shoulder when selecting yourself on",
			say = "Hover your pet frame when the box says.", run = KitPetClick },
		{ key = "standin", title = "the game's target frame template showing you",
			say = "Do what the box says.", run = function(r) KitMode(r, "standin") end },
		{ key = "selfclicks", title = "clicks on your player frame in CineMode",
			say = "Click your player frame when the box says.", run = function(r)
				r.cineAllowed = true -- (it turns CineMode on itself, and back)
				KitMode(r, "selfclicks")
			end },
		{ key = "fakeselftest", title = "Keep the shoulder when selecting yourself: keys, frame, menu, off",
			say = "Press Target Self or click your frame when the box says.", run = function(r) KitMode(r, "fakeselftest") end },
		{ key = "fakeself", title = "selecting yourself clearing your target instead",
			say = "Press Target Self or click your frame when the box says.", run = function(r) KitMode(r, "fakeself") end },
		{ key = "today", title = "the Shoulder Cam changes of 2026-11-15 (today [part])",
			say = "Outdoors in a town, on foot: do what the box says.", run = function(r) KitMode(r, "today") end },
		{ key = "profiletest", title = "the Shoulder Cam welcome level",
			say = "Outdoors, on foot, near something to fight: do what the box says.",
			run = function(r) KitMode(r, "profiletest") end },
		{ key = "selfpair", title = "the stand-in and the game's target frame of you side by side (selfpair [ontop] [clicks] [quick])",
			say = "Select yourself when the box says.", run = function(r) KitMode(r, "selfpair") end },
		{ key = "selfdump", title = "every part of the game's target frame of you, and of ours",
			say = "Select yourself when the box says (a fight at the end).", run = function(r) KitMode(r, "selfdump") end },
		-- (A word another file adds to ns.ShoulderTest, ShoulderSelfFrontTest.lua's
		-- selffront: its own run and box, not followed here.)
		{ key = "other", title = "a word another file adds (selffront)", handsOff = true, run = function(r)
			local words = KitStart(r, "other")
			local ok, err, printed = KitDispatch(words)
			local last = KitSaid(r, printed)
			if not ok then return r:Fail("it errored: " .. Text(err)) end
			if last:find("^shoulder: scan, frames") then return r:Fail("not a word it knows: " .. words) end
			r:Pass(("handed to its own run (its own box): %s"):format(last))
		end },
	},
})
if kitDef then
	kitDef.stepOf = {}
	for i, step in ipairs(kitDef.steps) do kitDef.stepOf[step.key] = i end
	kitDef.stepOf.sizes = kitDef.stepOf.swingsize
end

-- A form's size, measured: the player copy's Calibrate run (Camera/
-- ShoulderCalibrate.lua) in that form, then the Shoulder Cam going by it.
-- Its number goes in MEASURED_SCALES: Ghost Wolf (16) as "form16" (one wolf,
-- every race), Travel Form (3) as "<Race>-form3" (druid forms per race).
-- (Gamepad off: the Calibrate button is clicked with the mouse.)
-- (Each Define written out with its name: Tools/kit-names.py and the queue
-- find a test by TestKit.Define({ name = ...)
local FORM_CAL_CVARS = { "test_cameraOverShoulder", "CameraKeepCharacterCentered", "chatBubbles", "cameraFov" }
local function FormCalContext()
	local key = ns.ShoulderModelKey and ns.ShoulderModelKey() or "?"
	local scale, from = 0, "?"
	if ns.ShoulderModelScale then scale, from = ns.ShoulderModelScale() end
	return ("key %s, size %.2f (%s), zoom %.1f"):format(tostring(key), scale or 0, tostring(from), GetCameraZoom() or 0)
end
local function FormCalSteps(spec)
	local form, shown = spec.form, spec.formName
	return {
		{ key = "form", title = "in " .. shown, run = function(r)
			local function InForm()
				local _, now = ns.ShoulderModelKey()
				return now == form
			end
			if not InForm() then
				r:WaitFor(spec.ask, { check = InForm })
			end
			r:Sleep(1) -- (the model in: ModelForm's wait)
			local key = ns.ShoulderModelKey()
			local scale, from = ns.ShoulderModelScale()
			r.wolf = { key = key, before = scale }
			r:Log(("before: key %s, size %.2f (%s), form read %s"):format(tostring(key), scale, tostring(from),
				tostring(GetShapeshiftFormID and GetShapeshiftFormID())))
			r:Verdict(tostring(key):find("%-form" .. form .. "$") ~= nil, ("the key is %s's: %s"):format(shown, tostring(key)))
		end },
		{ key = "calibrate", title = "the Calibrate run", run = function(r)
			local function Why() return ns.ShoulderCalibrateCantStart() end
			if Why() then
				r:WaitFor(("Can't start yet: %s"):format(Why()), { check = function() return not Why() end })
			end
			-- (Run 1, 2026-11-24: "im in ghost wolf and it stuck": "(about 10 s)"
			-- read as it starting on its own; the button was never clicked.)
			-- (Runs 1-2: no click reached it, by the queue's 6-button row. A second
			-- in: where the button is, whether it's on screen and on top, a shot;
			-- a press on it logged before its click, so a lost click shows.)
			C_Timer.After(1, function()
				local b = r.buttons and r.buttons.Calibrate
				if not b then return r:Log("calibrate button: none in the row") end
				local l, bt, w, h = b:GetRect()
				local sw, sh = UIParent:GetWidth() * UIParent:GetEffectiveScale(), UIParent:GetHeight() * UIParent:GetEffectiveScale()
				local s = b:GetEffectiveScale()
				local on = l and l * s >= 0 and bt * s >= 0 and (l + w) * s <= sw and (bt + h) * s <= sh
				local focus = GetMouseFoci and GetMouseFoci() or { GetMouseFocus and GetMouseFocus() }
				r:Log(("calibrate button: shown %s, enabled %s, mouse %s, rect %s,%s %sx%s x%.2f, screen %.0fx%.0f, on screen %s, strata %s level %s, mouse over %s")
					:format(tostring(b:IsVisible()), tostring(b:IsEnabled()), tostring(b:IsMouseEnabled()), tostring(l), tostring(bt),
					tostring(w), tostring(h), s, sw, sh, tostring(on), b:GetFrameStrata(), b:GetFrameLevel(),
					tostring(focus and focus[1] and (focus[1]:GetName() or focus[1]:GetObjectType()))))
				if not b.cineCalWatched then
					b.cineCalWatched = true
					b:HookScript("OnMouseDown", function(_, button) r:Log("calibrate button: pressed " .. tostring(button)) end)
				end
				pcall(Screenshot)
				r:Log("calibrate button: screenshot WoWScrnShot_" .. date("%m%d%y_%H%M%S"))
			end)
			local ok, err = r:Click("CLICK the Calibrate button below to start (it can't start on its own). "
				.. "Then stand still for 10 s, hands off the camera.",
				function() ns.ShoulderCalibrateStart() end, "Calibrate")
			if not ok then return r:Fail("didn't start: " .. tostring(err)) end
			r:Sleep(0.5)
			if not ns.ShoulderCalibrateRunning() then return r:Fail("the run didn't start (/cine log shoulder)") end
			-- (Its own box asks for a click if a bubble ends early.)
			r:WaitFor(nil, { check = function() return not ns.ShoulderCalibrateRunning() end })
			local key = r.wolf and r.wolf.key or ns.ShoulderModelKey()
			local c = ns.db.shoulderCalibrations and ns.db.shoulderCalibrations[key]
			if not c then return r:Fail("nothing saved for " .. tostring(key) .. " (stopped? /cine log shoulder)") end
			r:Log(("result: %s = %.2f, spread %.3f, %d readings, zoom %s"):format(key, c.factor, c.spread or 0,
				c.readings or 0, tostring(c.zoom)))
			r:Verdict(c.good == true, ("readings agree (spread %.3f, good under 0.06)"):format(c.spread or 0))
			local scale, from = ns.ShoulderModelScale()
			r:Verdict(not c.good or (math.abs(scale - c.factor) < 0.005 and from == "measured here"),
				("the Shoulder Cam goes by it now: %.2f (%s)"):format(scale, tostring(from)))
			r:Shot(shown:lower() .. " after calibrate")
		end },
	}
end
if ns.TestKit then
	ns.TestKit.Define({ name = "ghostwolfcal", key = "ghostWolfCalTest", title = "Ghost Wolf calibration",
		about = "the Shoulder Cam's size for Ghost Wolf: a Calibrate run in the form, saved and in use",
		needs = "a shaman with Ghost Wolf, outdoors on open flat ground, out of combat, somewhere quiet (it says lines in /say)",
		gamepad = false, cvars = FORM_CAL_CVARS, context = FormCalContext,
		steps = FormCalSteps({ form = 16, formName = "Ghost Wolf",
			ask = "Shift into GHOST WOLF on open flat ground (clear your target with Esc)." }) })
	-- (Travel Form, 3: on the ground, standing; not measured for any race yet,
	-- so it went by the race's on-foot size, 2026-12-02.)
	ns.TestKit.Define({ name = "travelformcal", key = "travelFormCalTest", title = "Travel Form calibration",
		about = "the Shoulder Cam's size for Travel Form: a Calibrate run in the form, saved and in use",
		needs = "a druid with Travel Form, outdoors on open flat dry ground, out of combat, somewhere quiet (it says lines in /say)",
		gamepad = false, cvars = FORM_CAL_CVARS, context = FormCalContext,
		steps = FormCalSteps({ form = 3, formName = "Travel Form",
			ask = "Shift into TRAVEL FORM on open flat DRY ground and stay on the ground (clear your target with Esc)." }) })
end

-- The Calibrate run's "Say it again and go on" path, as a player met it
-- (Discord 2026-12-07, "couldnt complete calibrating": stuck at step 11 of
-- 12 with Settings open on the Calibrate tab). No saved run had ever reached
-- that button: every one finished inside one bubble. Here the bubble's lost
-- on purpose at step 11 (ns.shoulderCalibrateLoseAt), then the game's own
-- button is clicked. Its own Define: the shoulder kit has no gamepad gate.
if ns.TestKit then
	local LOSE_AT = 11
	local function GoOnButton() return ns.shoulderCalibrateGoOn end
	local function Paused()
		local b = GoOnButton()
		return b and b:IsShown() and true or false
	end
	-- (The Calibrate folder tab (Options.lua's FolderTabs: a Button with a
	-- .label), found in Settings and clicked. Not the tab's own Calibrate
	-- button: that one has no .label. Once, test only.)
	local function PickCalibrateTab(root)
		local want = ns.L["Calibrate"]
		local function Walk(frame, depth)
			if depth > 14 or not frame:IsVisible() then return end
			local label = frame.label
			if type(label) == "table" and label.GetText and label:GetText() == want and frame:GetScript("OnClick") then
				return frame, frame:GetScript("OnClick")
			end
			for _, child in ipairs({ frame:GetChildren() }) do
				local found, click = Walk(child, depth + 1)
				if found then return found, click end
			end
		end
		return Walk(root, 0)
	end
	ns.TestKit.Define({ name = "shouldercalgoon", key = "shoulderCalGoOnTest", title = "Calibrate: Say it again and go on",
		about = "the Calibrate run from Settings' Calibrate tab, its bubble lost at step 11: the game's Say it again and go on button, then the run to its end and saved",
		needs = "on foot, outdoors on open flat ground, out of a fight, nothing targeted, somewhere quiet (it says lines in /say)",
		gamepad = false, cvars = { "test_cameraOverShoulder", "CameraKeepCharacterCentered", "chatBubbles", "cameraFov",
			"CameraReduceUnexpectedMovement" },
		settings = { "shoulderCamScales", "shoulderCalibrations" },
		context = FormCalContext,
		putBack = function()
			ns.shoulderCalibrateLoseAt = nil
			if ns.ShoulderCalibrateStop then pcall(ns.ShoulderCalibrateStop) end
			ns.TestKit.CloseSettings()
			return "the lost-bubble hook cleared, a run left going stopped, Settings closed"
		end,
		steps = {
			{ key = "goon", title = "lost at step 11, Say it again clicked, the run ends and saves", run = function(r)
				local function Why() return ns.ShoulderCalibrateCantStart and ns.ShoulderCalibrateCantStart() end
				-- (Run q51bd: Cameras left out at the time (loadCameras false, set by
				-- another queued test), read as "no Calibrate run on this copy".)
				if ns.ModuleLoaded and not ns.ModuleLoaded("cameras") then
					return r:Skip(("Cameras aren't loaded (Load Cameras is %s now): tick it, /reload, Requeue")
						:format(ns.db and ns.db.loadCameras == false and "off" or "on, but not loaded until a /reload"))
				end
				if not ns.ShoulderCalibrateStart then return r:Fail("no Calibrate run on this copy") end
				if Why() then
					r:WaitFor(("Can't start yet: %s"):format(tostring(Why())), { check = function() return not Why() end })
				end
				-- (Settings open on the Calibrate tab, as in the player's shot.)
				local _, said = pcall(ns.FindSetting, "shoulderCamSide")
				r:Log(("settings: /cine find shoulderCamSide said %s"):format(tostring(said)))
				r:Sleep(1)
				local tab, click
				if SettingsPanel then tab, click = PickCalibrateTab(SettingsPanel) end
				if tab and click then
					local okTab, err = pcall(click, tab, "LeftButton")
					r:Log(("settings: Calibrate tab clicked: %s"):format(okTab and "ok" or tostring(err)))
				else
					r:Log("settings: the Calibrate tab wasn't found (Settings stay on the Shoulder Cam page)")
				end
				r:Sleep(0.5)
				-- (What the game did with each line: said, or blocked.)
				local says, blocked = 0, {}
				local me = UnitGUID("player")
				local watch = CreateFrame("Frame")
				watch:RegisterEvent("CHAT_MSG_SAY")
				watch:RegisterEvent("ADDON_ACTION_BLOCKED")
				watch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
				watch:SetScript("OnEvent", function(_, event, a1, a2, ...)
					if event == "CHAT_MSG_SAY" then
						local guid = select(10, ...)
						if not (issecretvalue and issecretvalue(guid)) and guid == me then
							says = says + 1
							r:Log(("  said in /say (%d) at %.1f"):format(says, GetTime()))
						end
					elseif a1 == "Cinematic" then
						blocked[#blocked + 1] = ("%s %s"):format(event, tostring(a2))
					end
				end)
				ns.shoulderCalibrateLoseAt = LOSE_AT
				local ok, err = r:Click("CLICK Calibrate below: it says a line in /say. Then stand still, hands off the camera.",
					function() ns.ShoulderCalibrateStart() end, "Calibrate")
				if not ok then watch:UnregisterAllEvents() return r:Fail("didn't start: " .. tostring(err)) end
				r:Sleep(0.5)
				if not ns.ShoulderCalibrateRunning() then
					watch:UnregisterAllEvents()
					return r:Fail("the run didn't start (/cine log shoulder)")
				end
				r:WaitFor("Stand still, hands off: it pauses on its own at step 11.", { handsOff = true,
					check = function() return Paused() or not ns.ShoulderCalibrateRunning() end })
				r:Verdict(Paused(), ("it paused at step %d with the Say it again button up"):format(LOSE_AT))
				if not Paused() then
					watch:UnregisterAllEvents()
					return
				end
				local b = GoOnButton()
				local l, bt, w, h = b:GetRect()
				local s = b:GetEffectiveScale()
				local sw, sh = GetPhysicalScreenSize()
				local focus = GetMouseFoci and GetMouseFoci() or { GetMouseFocus and GetMouseFocus() }
				r:Log(("button: shown %s, enabled %s, mouse %s, rect %s,%s %sx%s x%.2f, screen %sx%s, strata %s level %s, parent %s, mouse over %s")
					:format(tostring(b:IsVisible()), tostring(b:IsEnabled()), tostring(b:IsMouseEnabled()), tostring(l),
					tostring(bt), tostring(w), tostring(h), s, tostring(sw), tostring(sh), b:GetFrameStrata(),
					b:GetFrameLevel(), tostring(b:GetParent() and (b:GetParent():GetName() or "a frame")),
					tostring(focus and focus[1] and (focus[1]:GetName() or focus[1]:GetObjectType()))))
				if not b.cineGoOnWatched then
					b.cineGoOnWatched = true
					b:HookScript("OnMouseDown", function(_, button) r:Log("button: pressed " .. tostring(button)) end)
				end
				r:Shot("paused at step 11")
				local before = says
				-- (No prompt of ours: run q1a98, the kit's box grew over the game's
				-- button. The game's own box, still up, says to click it.)
				r:WaitFor(nil, { check = function() return not Paused() or not ns.ShoulderCalibrateRunning() end })
				r:Verdict(ns.ShoulderCalibrateRunning() or says > before, "the click went on (the run didn't stop)")
				r:WaitFor("Stand still, hands off: the last steps.", { handsOff = true,
					check = function() return not ns.ShoulderCalibrateRunning() or Paused() end })
				if Paused() then
					r:Log("it paused again after the click (no bubble came back): stopping it")
					r:Shot("paused again")
					ns.ShoulderCalibrateStop()
				end
				r:Sleep(1)
				watch:UnregisterAllEvents()
				ns.shoulderCalibrateLoseAt = nil
				r:Verdict(says > before, ("the line was said again after the click (said %d times in all, %d after)")
					:format(says, says - before))
				r:Verdict(#blocked == 0, ("nothing of ours blocked: %s"):format(#blocked == 0 and "none" or table.concat(blocked, "; ")))
				local key = ns.ShoulderModelKey and ns.ShoulderModelKey() or "?"
				local c = ns.db.shoulderCalibrations and ns.db.shoulderCalibrations[key]
				r:Verdict(c ~= nil and (c.readings or 0) >= 6, ("the run ended and saved %s: %s"):format(tostring(key),
					c and ("%.2f, spread %.3f, %d readings, %s"):format(c.factor or 0, c.spread or 0, c.readings or 0,
						c.good and "good" or "not used") or "nothing"))
				r:Shot("after calibrate", { behind = SettingsPanel })
			end },
			-- (Run q2079: the game's Say it again button's click was blocked
			-- (ADDON_ACTION_BLOCKED UNKNOWN() at the send) though the Calibrate
			-- click's line went out 22 s before. Which is it: a second line at
			-- all, the same text again, or that button (parentless, hidden before
			-- the send)? Four clicks, each one line, each judged by its own
			-- CHAT_MSG_SAY back or block.)
			{ key = "sayprobe", title = "which clicks may say a line: a second one, the same text, the game's kind of button", run = function(r)
				if not ns.ShoulderCalibrateLine then return r:Fail("no ns.ShoulderCalibrateLine (Cameras loaded? /reload)") end
				local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
				local same = ns.ShoulderCalibrateLine()
				local says, blocks = 0, 0
				local me = UnitGUID("player")
				local watch = CreateFrame("Frame")
				watch:RegisterEvent("CHAT_MSG_SAY")
				watch:RegisterEvent("ADDON_ACTION_BLOCKED")
				watch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
				watch:SetScript("OnEvent", function(_, event, a1, _, ...)
					if event == "CHAT_MSG_SAY" then
						local guid = select(10, ...)
						if not (issecretvalue and issecretvalue(guid)) and guid == me then says = says + 1 end
					elseif a1 == "Cinematic" or a1 == "CinematicDev" then
						blocks = blocks + 1
					end
				end)
				local results = {}
				local function Judge(name)
					r:Sleep(3)
					local said, blocked = says, blocks
					says, blocks = 0, 0
					local verdict = said > 0 and "SAID" or blocked > 0 and "BLOCKED" or "neither (no line back, no block)"
					results[#results + 1] = ("%s: %s"):format(name, verdict)
					r:Log(("probe %s: %s (said %d, blocked %d)"):format(name, verdict, said, blocked))
				end
				r:Click("1 of 4: CLICK Say below (the calibration line, from this box's button).",
					function() send(same, "SAY") end, "Say")
				Judge("1 box button, calibration line")
				r:Click("2 of 4: CLICK Say again below (the SAME line again, from this box's button).",
					function() send(same, "SAY") end, "Say again")
				Judge("2 box button, same line again")
				r:Click("3 of 4: CLICK Say other below (a DIFFERENT short line, from this box's button).",
					function() send("Calibrating my camera, one more line.", "SAY") end, "Say other")
				Judge("3 box button, other line")
				-- (The game's kind: parentless, made at the pause, hidden, then the send.)
				local clicked
				local b = CreateFrame("Button", nil, nil, "UIPanelButtonTemplate")
				b:SetFrameStrata("FULLSCREEN_DIALOG")
				b:SetSize(240, 32)
				b:SetText("Probe: say it")
				b:SetPoint("CENTER", UIParent, "CENTER", 0, -120) -- (q38d0: at the top, under the box, unseen)
				b:SetScale(UIParent:GetEffectiveScale())
				b:SetScript("OnClick", function(self)
					self:Hide()
					clicked = true
					send("Calibrating my camera, the last line.", "SAY")
				end)
				b:Show()
				r:WaitFor("4 of 4: CLICK \"Probe: say it\" just BELOW the middle of the screen (built like the game's Say it again button).",
					{ check = function() return clicked end })
				b:Hide()
				Judge("4 parentless button, hidden first, other line")
				watch:UnregisterAllEvents()
				r:Log("probes: " .. table.concat(results, "; "))
				r:Verdict(#results == 4, "all four probes ran: " .. table.concat(results, "; "))
			end },
		},
	})
end

-- (The fix it pins: a mount's sides by their own sizes, ShoulderCam.lua's
-- ScaleOf and MOUNT_SIDE_ESTIMATE, and the Calibrate run saving each side;
-- offline, Tools/offline/shouldermountsides.lua. Here: where you really sit
-- on a mount, both sides on one bubble, with the estimates and then with the
-- sizes a Calibrate run measured. Clicks: Say, Calibrate, Say (2026-12-03,
-- the user: "can this test be better automated"; it was a click per reading
-- and one on foot, and the on-foot reading matched its worked-out 0.094 to
-- 0.095, so it's dropped). Mounting: yours, or a Summon click (a probe).)
-- shouldermount: a player (Discord, 2026-12-02) set the Shoulder Cam's Show in
-- rule to "not indoors" (no "not mounted", no "instance") and still sat right
-- behind their mount. With that rule a mount isn't a pause, so the offset
-- should be written; whether you're really off to the side is read off your
-- chat bubble (as the sweeps do), on foot and then on the mount, both sides.
-- Mounts nobody measured go by your on-foot size (ScaleOf), and the game
-- moves a mount far less to one side than the other on retail
-- (retail.overshoulder.mounted-sides): the readings say how far that goes here.
if ns.TestKit then
	local function ShoulderNow()
		local d = ns.GetShoulderCamDebug and ns.GetShoulderCamDebug() or {}
		-- (Centered or Reduce unexpected movement at 1 cancel the offset:
		-- forever.overshoulder.centering-cancels; read on the mount too.)
		return d, ("paused %s, offset %s, centered %s, reduce %s, side %s, spot %s, key %s, size %.2f (%s), zoom %.1f, mounted %s, indoors %s"):format(
			Text(d.paused), Text(d.shoulder), Text(d.centered), Text(GetCVar("CameraReduceUnexpectedMovement")),
			Text(d.side), Text(d.spot), Text(d.model), tonumber(d.scale) or 0,
			Text(d.scaleFrom), GetCameraZoom() or 0, tostring(IsMounted and ns.Flag(IsMounted()) or false),
			tostring(IsIndoors and ns.Flag(IsIndoors()) or false))
	end
	-- Your bubble's x (-1 to 1 from the middle) after a click says the line,
	-- or nil and why. tag: so a line said again is a new bubble.
	local function BubbleX(r, label, tag)
		local ok, err = r:Click(("CLICK Say: it says one line in /say so your spot on screen can be read (%s). Stand still, hands off the camera.")
			:format(label), function() SendLine(tag) end, "Say")
		if not ok then return nil, "the line wasn't said: " .. Text(err) end
		r:Sleep(1.5) -- (the offset eased over long since; the bubble up and still)
		return BubbleSpot()
	end
	-- Where the Shoulder Cam means you to sit now (-1 to 1): the offset written
	-- times the size it went by for that side, as a share of the screen. A
	-- size that's right puts the bubble there.
	local function Meant()
		local offset = tonumber(GetCVar(SHOULDER)) or 0
		return WorkedOut(offset) * ns.ShoulderModelScale(offset < 0 and "left" or "right"), offset
	end
	-- Both sides on one bubble (one click): right, then the left at once
	-- (swap time 0: the game's own 0.3 s ease), then right again. Each
	-- reading: the bubble against Meant. Returns { right = ratio, left = ratio }.
	local function BothSides(r, label, tag)
		local function SetSide(side)
			r:Set("shoulderCamSide", side)
			if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
		end
		SetSide("right")
		r:Sleep(1)
		local ratios = {}
		local x, why = BubbleX(r, label .. ", both sides", tag)
		for _, side in ipairs({ "right", "left" }) do
			if side == "left" then
				SetSide("left")
				r:Sleep(1)
				x, why = BubbleSpot()
			end
			local meant, offset = Meant()
			local ratio = x and math.abs(meant) > 0.005 and math.abs(x) / math.abs(meant) or nil
			ratios[side] = ratio
			r:Log(("%s, %s: bubble x %s, meant %.3f (offset %.2f, size %.2f %s): x%s"):format(label, side,
				x and ("%.3f"):format(x) or Text(why), meant, offset, ns.ShoulderModelScale(side),
				Text(select(2, ns.ShoulderModelScale(side))), ratio and ("%.2f"):format(ratio) or "?"))
			r:Shot(("%s %s"):format(label, side))
		end
		SetSide("right")
		return ratios
	end
	ns.TestKit.Define({ name = "shouldermount", key = "shoulderMountTest", title = "Shoulder Cam on a mount",
		about = "on a mount, each side by its own size (estimated, then a Calibrate run): where you sit read off your chat bubble (not in a garrison: those steps skipped)",
		needs = "outdoors (a garrison's fine, but where you sit is only read outside one), flat open ground, out of a fight, a ground mount, somewhere quiet (it says lines in /say)",
		gamepad = false, cvars = FORM_CAL_CVARS,
		settings = { "shoulderCam", "shoulderCamAlways", "shoulderCamSide", "frameRules", "shoulderCamSwapTime",
			"shoulderCamScales", "shoulderCalibrations" },
		context = function() return select(2, ShoulderNow()) end,
		steps = {
			{ key = "setup", title = "the player's rule set; outdoors (a garrison's fine)", run = function(r)
				local rules = {}
				for k, v in pairs(ns.db.frameRules or {}) do rules[k] = v end
				rules["shoulder:cam"] = "not indoors"
				r:Set("frameRules", rules)
				r:Set("shoulderCamAlways", false)
				r:Set("shoulderCam", true)
				SetCVar("chatBubbles", "1")
				if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
				-- (Bubbles only outside an instance: the game locks them to addons
				-- there, and a garrison is one. Run q581a, retail 2026-12-03, in Frostwall:
				-- "no bubble of yours up" at every reading, so nothing was measured.)
				-- (Swaps at once, so both sides fit on one bubble; the sizes as
				-- copies, so a Calibrate run here is put back after.)
				r:Set("shoulderCamSwapTime", 0)
				local scales, cals = {}, {}
				for k, v in pairs(ns.db.shoulderCamScales or {}) do scales[k] = v end
				for k, v in pairs(ns.db.shoulderCalibrations or {}) do cals[k] = v end
				r:Set("shoulderCamScales", scales)
				r:Set("shoulderCalibrations", cals)
				-- (2026-12-03, the user: the test shouldn't need you out of the
				-- garrison. Nothing reads where you sit in one: bubbles are locked
				-- (q581a) and retail has no nameplate of yours to read (run qbffd,
				-- outside, nameplateShowSelf 1: "no nameplate of yours" at all four
				-- readings; its display is an Edit Mode frame, fixed on screen,
				-- Frames.lua). So in one the steps that read it are skipped, the
				-- rest run.)
				local function Ready()
					return not (IsIndoors and ns.Flag(IsIndoors())) and not UnitExists("target")
				end
				if not Ready() then
					r:WaitFor("Stand OUTDOORS (your garrison's fine) on open flat ground; clear your target (Esc).",
						{ check = Ready })
				end
				r.inside = IsInInstance and ns.Flag(IsInInstance()) or false
				r:Log(("in an instance (a garrison is one): %s%s"):format(tostring(r.inside),
					r.inside and ": where you sit can't be read here, those steps are skipped" or ""))
				r:Pass("outdoors, nothing targeted")
			end },
			-- (Mounting: yours, or the Summon button: whether an addon may summon
			-- a mount from a click is probed here, C_MountJournal.SummonByID(0),
			-- a random favorite. Not known before this run.)
			{ key = "mount", title = "on a ground mount (yours, or the Summon button: a probe)", run = function(r)
				local function Mounted() return IsMounted and ns.Flag(IsMounted()) or false end
				-- (Run q3fa3, retail 2026-12-03: mounted by hand, then Summon
				-- clicked 3 s later (its button still up through the Sleep);
				-- SummonByID(0) took no error and, mounted, got you off: "the mount
				-- read: nil", the run stopped. So Summon does nothing while you're
				-- mounted, and a mount lost before it's read asks again.)
				local function Summon()
					if Mounted() then
						r:Log("summon: already mounted, not summoned (it would get you off)")
						return
					end
					r.summonClicked = true
					r:Probe("C_MountJournal.SummonByID(0) from a click, on foot", function()
						return C_MountJournal.SummonByID(0)
					end)
					C_Timer.After(3, function()
						r:Log(("summon probe: 3 s after the click, mounted %s, casting %s"):format(tostring(Mounted()),
							Text(UnitCastingInfo and UnitCastingInfo("player"))))
					end)
				end
				local mount
				for _ = 1, 3 do
					if not Mounted() then
						r:WaitFor("MOUNT UP on a ground mount and stay on the ground (or click Summon: a random favorite).", {
							check = Mounted, buttons = { { label = "Summon", click = Summon } } })
					end
					if IsFlying and ns.Flag(IsFlying()) then
						r:WaitFor("LAND: stay on the ground.", { check = function() return not ns.Flag(IsFlying()) end })
					end
					r:Sleep(4) -- (the mount-up and its size in)
					mount = Mounted() and ns.ShoulderMountNow and ns.ShoulderMountNow()
					if mount then break end
					r:Log("off the mount before it was read: asked again")
				end
				r.mount = mount
				r:Require(mount ~= nil, "the mount read: " .. Text(mount))
				-- (Its own measurements off for the run (the copies put back after):
				-- the estimates first.)
				local key = ("mount%d"):format(mount)
				for _, k in ipairs({ key, key .. "-right", key .. "-left" }) do ns.db.shoulderCamScales[k] = nil end
				ns.db.shoulderCalibrations[key] = nil
				if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
				r:Sleep(1)
				local d = ShoulderNow()
				r:Verdict(d.paused == "no", "on the mount it's not paused (the rule has no \"not mounted\"): " .. Text(d.paused))
			end },
			-- (The estimates, 2026-12-03: right 0.25, left 2, from q3713's War
			-- Wolf. Another mount may differ: judged loosely, 0.6 to 1.6.)
			{ key = "estimates", title = "with the estimated sizes: where you sit, both sides (one click)", run = function(r)
				for _, side in ipairs({ "right", "left" }) do
					local scale, from = ns.ShoulderModelScale(side)
					r:Verdict(tostring(from):find("estimated") ~= nil and scale == ns.SHOULDER_MOUNT_SIDE_ESTIMATE[side],
						("%s side by its estimate: %.2f (%s)"):format(side, scale, Text(from)))
				end
				if r.inside then return r:Skip("in a garrison or instance: where you sit can't be read here") end
				local ratios = BothSides(r, "estimated", "e")
				-- (Run qd6a3, mount 317: right x1.98, left x2.48; its real sizes
				-- 0.50 and 5.02 against War Wolf's 0.21 and 2.1. Mounts differ
				-- too much for one estimate to fit; the estimates lean low, so a
				-- mount not measured sits too far out, never behind (the
				-- player's case). So: off to the side (0.6) and not wildly out (3).)
				for _, side in ipairs({ "right", "left" }) do
					local ratio = ratios[side]
					r:Verdict(ratio and ratio >= 0.6 and ratio <= 3,
						("estimated, %s: you sit x%s of where it means you to (0.6 to 3: off to the side, not behind)"):format(side,
						ratio and ("%.2f"):format(ratio) or "?"))
				end
			end },
			-- (The Calibrate tab's run on the mount, saving each side: the code of
			-- 2026-12-02, not run in game before this.)
			{ key = "calibrate", title = "the Calibrate run on the mount: each side saved and used (one click)", run = function(r)
				local why = ns.ShoulderCalibrateCantStart and ns.ShoulderCalibrateCantStart()
				if r.inside then
					-- (Calibrate reads bubbles: in a garrison or instance it says
					-- why it can't start, and the step's skipped.)
					r:Verdict(why ~= nil, "Calibrate says why it can't run here: " .. Text(why))
					return r:Skip("in a garrison or instance: Calibrate can't run here")
				end
				if why then r:WaitFor(("Can't calibrate yet: %s"):format(why), { check = function()
					return not ns.ShoulderCalibrateCantStart() end }) end
				local ok, err = r:Click("CLICK Calibrate: it says lines in /say. Stand still about 10 s, hands off the camera.",
					function() ns.ShoulderCalibrateStart() end, "Calibrate")
				if not ok then return r:Fail("didn't start: " .. Text(err)) end
				r:Sleep(0.5)
				r:Require(ns.ShoulderCalibrateRunning(), "the run started")
				r:WaitFor(nil, { check = function() return not ns.ShoulderCalibrateRunning() end })
				local key = ("mount%d"):format(r.mount)
				local c = ns.db.shoulderCalibrations[key]
				r:Require(c and type(c.sides) == "table", "saved per side for " .. key)
				for _, side in ipairs({ "right", "left" }) do
					local s = c.sides[side]
					r:Log(("calibrated %s: %s"):format(side, s and ("%.2f, spread %.3f, %d readings, %s"):format(s.factor,
						s.spread or 0, s.readings or 0, s.good and "good" or "redo") or "none"))
					r:Verdict(s and s.good, ("the %s side's readings agree"):format(side))
					local scale, from = ns.ShoulderModelScale(side)
					r:Verdict(not (s and s.good) or (math.abs(scale - s.factor) < 0.005 and from == ("measured here, %s side"):format(side)),
						("the %s side goes by it now: %.2f (%s)"):format(side, scale, Text(from)))
				end
				r:Log(("share line: %s"):format(Text(ns.ShoulderCalibrationLine and ns.ShoulderCalibrationLine())))
			end },
			{ key = "measured", title = "with the measured sizes: where you sit, both sides (one click)", run = function(r)
				if r.inside then return r:Skip("in a garrison or instance: where you sit can't be read here") end
				r:Sleep(1.5) -- (back in after the run)
				local ratios = BothSides(r, "measured", "m")
				for _, side in ipairs({ "right", "left" }) do
					local ratio = ratios[side]
					r:Verdict(ratio and ratio >= 0.8 and ratio <= 1.25,
						("measured, %s: you sit x%s of where it means you to (0.8 to 1.25)"):format(side,
						ratio and ("%.2f"):format(ratio) or "?"))
				end
			end },
		},
	})
end

-- Your tooltip on the self-target stand-in (CinematicShoulderSelfButton,
-- Keep the shoulder when selecting yourself): it sits over your player
-- frame, and with no OnEnter of its own your portrait showed no tooltip (the
-- mousewords run qf726, Forever 2026-11-24: mouseover you, focus our button,
-- no GameTooltip). First hands off: its hover and leave run by the test, and
-- its secure click attributes checked unchanged; then ONE real hover on your
-- portrait: your tooltip, on our button, of you. Offline: selfbuttontip.lua.
if ns.TestKit then ns.TestKit.Define({
	name = "selfbuttontip",
	key = "selfButtonTipTest",
	title = "Self-target stand-in tooltip",
	about = "hovering your portrait with Shoulder Cam's self-target stand-in on shows your tooltip",
	needs = "out of combat, your player frame on screen",
	settings = { "shoulderCam", "shoulderCamFakeSelf" },
	cvars = { "autoSelfCast" },
	context = function()
		local state = ns.ShoulderFakeSelfState and ns.ShoulderFakeSelfState() or {}
		return ("stand-in want %s (%s), covered %s, rect %s"):format(tostring(state.want), tostring(state.why),
			tostring(state.covered), tostring(state.rect))
	end,
	steps = {
		{ key = "placed", title = "the stand-in over your frame, hover run by the test", run = function(r)
			if InCombatLockdown() then
				r:WaitFor("Leave the fight first.", { events = { "PLAYER_REGEN_ENABLED" } })
			end
			if not ns.Setting("shoulderCam") then r:Set("shoulderCam", true) end
			r:Set("shoulderCamFakeSelf", true)
			local state
			for _ = 1, 25 do
				state = ns.ShoulderFakeSelfState()
				if state.want and state.covered then break end
				r:Sleep(0.2)
			end
			r:Log(("state: want %s (%s), covered %s, rect %s"):format(tostring(state.want), tostring(state.why),
				tostring(state.covered), tostring(state.rect)))
			if not (state.want and state.covered) then
				return r:Fail("the stand-in isn't over your frame: " .. tostring(state.why))
			end
			local button = state.button
			r.tipButton = button
			local attrs = {}
			for _, key in ipairs({ "*type1", "*macrotext1", "unit", "*type2" }) do attrs[key] = button:GetAttribute(key) end
			r:Log(("attributes before: type1 %s, macrotext1 %s, unit %s, type2 %s, protected %s"):format(tostring(attrs["*type1"]),
				tostring(attrs["*macrotext1"]), tostring(attrs.unit), tostring(attrs["*type2"]), tostring(button:IsProtected())))
			local enter, leave = button:GetScript("OnEnter"), button:GetScript("OnLeave")
			r:Verdict(type(enter) == "function" and type(leave) == "function", "the stand-in has OnEnter and OnLeave")
			if not (enter and leave) then return end
			local tip = GameTooltip
			local ok, err = pcall(enter, button)
			local unit = select(2, tip:GetUnit())
			r:Verdict(ok and tip:IsShown() and tip:GetOwner() == button and unit ~= nil and ns.Flag(UnitIsUnit(unit, "player")),
				("its hover shows your tooltip (ok %s %s, shown %s, ours %s)"):format(tostring(ok), tostring(err),
				tostring(tip:IsShown()), tostring(tip:GetOwner() == button)))
			pcall(leave, button)
			r:Verdict(not (tip:IsShown() and tip:GetOwner() == button), "its leave puts it away")
			local same = true
			for key, was in pairs(attrs) do if button:GetAttribute(key) ~= was then same = false end end
			r:Verdict(same and button:IsProtected(), "its secure click attributes unchanged, still protected")
		end },
		{ key = "hover", title = "a real hover on your portrait", run = function(r)
			local button = r.tipButton or (ns.ShoulderFakeSelfState and ns.ShoulderFakeSelfState().button)
			if not (button and button:IsShown()) then return r:Skip("no stand-in up (the step before)") end
			r:WaitFor("Move the mouse onto your own portrait (your player frame) and hold it there.",
				{ check = function() return ns.MouseFocus() == button or nil end })
			r:Sleep(0.6)
			local tip = GameTooltip
			local unit = select(2, tip:GetUnit())
			r:Log(("mouse on %s, mouseover you %s, tooltip shown %s, alpha %.2f, owner ours %s"):format(
				tostring(ns.MouseFocus() == button and "the stand-in" or "something else"),
				tostring(ns.Flag(UnitIsUnit("mouseover", "player"))), tostring(tip:IsShown()), tip:GetAlpha() or 0,
				tostring(tip:GetOwner() == button)))
			r:Verdict(tip:IsShown() and (tip:GetAlpha() or 0) > 0.5 and tip:GetOwner() == button and unit ~= nil
				and ns.Flag(UnitIsUnit(unit, "player")), "your tooltip shows over your portrait, of you")
			r:Shot("your tooltip on the stand-in", { behind = tip })
		end },
	},
}) end

-- shoulderglide (2026-12-09): the talk turn and the enemy turn glide, no
-- steps. v2.1.45-48 wrote their strengths in 20 steps of 0.05 and a player
-- saw the turn to an NPC "stutter steps very badly" (the game's focus
-- follows the strength ~0.1-0.2 s behind, the "ramp" map run). An addon
-- can't read where the camera looks (only GetPlayerFacing), so: every
-- strength the Shoulder Cam writes is logged with its time and cost (a
-- wrapper on ns.NoteOwnCameraWrite, which Write calls right before its
-- SetCVar, and a post-hook on SetCVar), judged against the smooth curve,
-- and you say what you saw. Ledger Tools/tests/shoulder-turn-glide.md.
do
	local TURN_CVARS = {
		test_cameraTargetFocusInteractStrengthYaw = { "talk", 1 },
		test_cameraTargetFocusEnemyStrengthYaw = { "enemy", 0.5 },
	}
	local PITCH_CVARS = { test_cameraTargetFocusInteractStrengthPitch = true, test_cameraTargetFocusEnemyStrengthPitch = true }
	local rec -- { writes = { { t, cvar, value, ms } }, pending = { cvar, value, at } }
	local hooked
	local function Hook()
		if hooked then return end
		hooked = true
		hooksecurefunc("SetCVar", function(cvar)
			local p = rec and rec.pending
			if p and p.cvar == cvar then
				p.ms = debugprofilestop() - p.at
				rec.pending = nil
			end
		end)
	end
	local function Start()
		Hook()
		rec = { writes = {}, frames = 0, began = GetTime() }
		local note = ns.NoteOwnCameraWrite
		rec.note = note
		ns.NoteOwnCameraWrite = function(cvar, value, ...)
			if rec and (TURN_CVARS[cvar] or PITCH_CVARS[cvar]) then
				local w = { t = GetTime(), cvar = cvar, value = tonumber(value) or -1 }
				rec.writes[#rec.writes + 1] = w
				rec.pending = { cvar = cvar, at = debugprofilestop(), w = w }
				w.p = rec.pending
			end
			if note then return note(cvar, value, ...) end
		end
	end
	local function Stop()
		if rec and rec.note ~= nil then ns.NoteOwnCameraWrite = rec.note end
		local was = rec
		rec = nil
		return was
	end
	-- One ease (in or back) of one turn: its writes, the biggest change in
	-- one write as a share of full, writes a second against the frame rate.
	-- part "in": up to its first write at full; "back": from its last one
	-- at full (a talk's close is held while it glides back, so the window's
	-- MERCHANT_CLOSED comes after the glide: run q3348 judged an empty
	-- "back" from it).
	local function Judge(r, label, from, to, cvar, part)
		local kind, full = TURN_CVARS[cvar][1], TURN_CVARS[cvar][2]
		local list, all, ms = {}, 0, 0
		for _, w in ipairs(from.writes) do
			if w.t >= to[1] and w.t <= to[2] then
				all = all + 1
				ms = ms + (w.p and w.p.ms or 0)
				if w.cvar == cvar then list[#list + 1] = w end
			end
		end
		if part then
			local first, last
			for i, w in ipairs(list) do
				if w.value >= full - 0.0015 then first, last = first or i, i end
			end
			if first then
				local cut = {}
				for i = part == "in" and 1 or last, part == "in" and first or #list do cut[#cut + 1] = list[i] end
				list = cut
			end
		end
		if #list < 2 then
			r:Fail(("%s: %d writes of %s seen: the turn didn't run (check the Shoulder Cam is on and the turn here)"):format(
				label, #list, cvar))
			return
		end
		local jump, jumpAt, longest = 0, 0, 0
		for i = 2, #list do
			local d = math.abs(list[i].value - list[i - 1].value) / full
			if d > jump then jump, jumpAt = d, list[i].t - list[1].t end
			longest = math.max(longest, list[i].t - list[i - 1].t)
		end
		local span = list[#list].t - list[1].t
		local shown = {}
		local every = math.max(1, math.floor(#list / 12))
		for i = 1, #list, every do shown[#shown + 1] = ("%.2f:%.3f"):format(list[i].t - list[1].t, list[i].value) end
		r:Log(("ANSWER %s (%s turn): %d writes of its turn strength over %.2f s (%.0f a second at %.0f fps), %d of all "
			.. "four strengths costing %.2f ms in all (%.3f ms a write); biggest change in one write %.3f of full at %.2f s, "
			.. "longest gap %.3f s; from %.3f to %.3f | %s"):format(label, kind, #list, span, span > 0 and #list / span or 0,
			GetFramerate() or 0, all, ms, all > 0 and ms / all or 0, jump, jumpAt, longest, list[1].value,
			list[#list].value, table.concat(shown, " ")))
		r:Verdict(jump <= 0.04, ("%s: no step: the biggest change in one write is %.3f of full (20 steps were 0.05)"):format(
			label, jump))
		r:Verdict(#list >= 30, ("%s: written along the curve, not in steps: %d writes (20 steps gave at most 20)"):format(
			label, #list))
	end
	local function Ask(r, what)
		local _, answer = r:WaitFor(("Did the %s glide smoothly, both ways (no jumps or stutter)?"):format(what),
			{ buttons = { "Smooth both ways", "Jumped turning in", "Jumped turning back" } })
		r:Log(("you saw (%s): %s"):format(what, tostring(answer)))
		r:Verdict(answer == "Smooth both ways", ("%s: you saw it glide (%s)"):format(what, tostring(answer)))
	end
	local OPEN = { "MERCHANT_SHOW", "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "TRAINER_SHOW",
		"PLAYER_INTERACTION_MANAGER_FRAME_SHOW" }
	local CLOSE = { "MERCHANT_CLOSED", "GOSSIP_CLOSED", "QUEST_FINISHED", "TRAINER_CLOSED",
		"PLAYER_INTERACTION_MANAGER_FRAME_HIDE" }
	local function Debug() return ns.GetShoulderCamDebug and ns.GetShoulderCamDebug() or {} end
	local function Enemy()
		return UnitExists("target") and ns.Flag(UnitCanAttack("player", "target"))
			and not ns.Flag(UnitIsDeadOrGhost("target")) or false
	end
	ns.TestKit.Define({ name = "shoulderglide", key = "shoulderGlideTest", title = "Shoulder Cam turns glide",
		about = "the turn to an NPC you talk to and to an enemy you target glide, no steps: every strength written, and what you saw",
		needs = "on foot, out of a fight, a vendor (or any NPC with a window) and an enemy mob near",
		gamepad = false, files = { "Camera/ShoulderCam.lua" },
		cvars = { "test_cameraOverShoulder", "test_cameraTargetFocusInteractEnable", "test_cameraTargetFocusEnemyEnable" },
		settings = { "shoulderCam", "shoulderCamAlways", "shoulderCamTalkTurn", "shoulderCamTalkTurnAlways",
			"shoulderCamTalkIn", "shoulderCamTalkOut", "shoulderCamTargetTurn", "shoulderCamTargetTurnAlways",
			"shoulderCamTalkTime", "shoulderCamTargetBack" },
		context = function()
			local d = Debug()
			return ("shoulder %s applied %s paused %s | talk turn %s, target turn %s | strength curve at 0.5: %s"):format(
				Text(d.setting), Text(d.applied), Text(d.paused), Text(d.talkTurn), Text(d.targetTurn),
				Text(ns.ShoulderTurnStrength and ns.ShoulderTurnStrength(0.5)))
		end,
		putBack = function()
			Stop()
			if ns.ApplyShoulderCam then pcall(ns.ApplyShoulderCam) end
			return "the strength log stopped, the Shoulder Cam applied again"
		end,
		steps = {
			{ key = "setup", title = "Shoulder Cam on, both turns on everywhere, 3 s each way", handsOff = true,
				run = function(r)
					if not (ns.ShoulderCamUnlocked and ns.ShoulderCamUnlocked()) then
						return r:Skip("the Shoulder Cam isn't unlocked on this client (its experimental agree)")
					end
					r:Set("shoulderCam", true)
					r:Set("shoulderCamAlways", true)
					r:Set("shoulderCamTalkTurn", true)
					r:Set("shoulderCamTalkTurnAlways", true)
					r:Set("shoulderCamTargetTurn", true)
					r:Set("shoulderCamTargetTurnAlways", true)
					for _, key in ipairs({ "shoulderCamTalkIn", "shoulderCamTalkOut", "shoulderCamTalkTime",
						"shoulderCamTargetBack" }) do
						r:Set(key, 3)
					end
					if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
					r:Sleep(1)
					local curve = {}
					for i = 0, 10 do curve[#curve + 1] = ("%.3f"):format(ns.ShoulderTurnStrength(i / 10)) end
					r:Log("the strength curve at 0, 0.1 ... 1: " .. table.concat(curve, " "))
					local d = Debug()
					r:Verdict(d.applied and d.paused == "no", ("the Shoulder Cam is on and not paused (applied %s, paused %s)"):format(
						Text(d.applied), Text(d.paused)))
					-- (Steps would put 0.45 at 0.45 or 0.5: the curve's own value is 0.425.)
					r:Verdict(math.abs(ns.ShoulderTurnStrength(0.45) - 0.42525) < 0.0005, ("the strength is the smooth curve "
						.. "(0.45 -> %.4f, 20 steps gave 0.45)"):format(ns.ShoulderTurnStrength(0.45)))
				end },
			{ key = "talk", title = "the turn to a vendor and back", run = function(r)
				if InCombatLockdown() then r:WaitFor("Leave the fight first.", { events = { "PLAYER_REGEN_ENABLED" } }) end
				Start()
				r:WaitFor("Right-click a vendor (any NPC with a window), well off to one side of the screen. Then hands off.",
					{ events = OPEN })
				local opened = GetTime()
				r:Prompt("Hands off: watch the camera turn to them (4 s).", nil, 5, nil, true)
				r:Sleep(4)
				r:Log(("4 s after the window opened: talk share %s, its strength %s"):format(Text(Debug().talkShare),
					Text(Debug().focusYaw)))
				r:WaitFor("Now close the window (Esc or its X), then hands off: watch it glide back.", { events = CLOSE })
				local closed = GetTime()
				r:Prompt("Hands off: the glide back (4 s).", nil, 5, nil, true)
				r:Sleep(4.5)
				local got = Stop()
				r:Log(("talk: %d strength writes in all; back at %s"):format(#got.writes, Text(Debug().focusYaw)))
				Judge(r, "turn to the vendor", got, { opened - 0.2, closed + 4.5 }, "test_cameraTargetFocusInteractStrengthYaw", "in")
				Judge(r, "glide back from the vendor", got, { opened - 0.2, closed + 4.5 }, "test_cameraTargetFocusInteractStrengthYaw",
					"back")
				Ask(r, "turn to the vendor")
			end },
			{ key = "enemy", title = "the turn to an enemy you target and back", run = function(r)
				if InCombatLockdown() then r:WaitFor("Leave the fight first.", { events = { "PLAYER_REGEN_ENABLED" } }) end
				if Enemy() then r:WaitFor("Clear your target (Esc) first.", { check = function() return not Enemy() end }) end
				r:Sleep(1)
				Start()
				r:WaitFor("Target an enemy mob (click it, or Tab) well off to one side of the screen. Don't attack. Then hands off.",
					{ check = Enemy })
				local targeted = GetTime()
				r:Prompt("Hands off: watch the camera turn to it (4 s).", nil, 5, nil, true)
				r:Sleep(4)
				r:Log(("4 s after targeting: aim share %s, its strength %s"):format(Text(Debug().aimShare),
					Text(Debug().enemyYaw)))
				r:WaitFor("Now clear your target (Esc), then hands off: watch it glide back.",
					{ check = function() return not Enemy() end })
				local cleared = GetTime()
				r:Prompt("Hands off: the glide back (4 s).", nil, 5, nil, true)
				r:Sleep(4.5)
				local got = Stop()
				Judge(r, "turn to the enemy", got, { targeted - 0.2, cleared }, "test_cameraTargetFocusEnemyStrengthYaw")
				Judge(r, "glide back from the enemy", got, { cleared, cleared + 4.5 }, "test_cameraTargetFocusEnemyStrengthYaw")
				Ask(r, "turn to the enemy")
			end },
		},
	})
end

-- /cine debug shoulderpage: the Shoulder Cam page as rebuilt on 2026-12-09
-- (the user: offsets first, Turning its own tab, "changing the offset doesnt
-- seem to always work right away"). Nothing to do: it runs and says DONE.
--   1 setup    the Shoulder Cam on everywhere, not paused, settled
--   2 lag      the old way (the setting saved alone): how long the offset
--              took to be written; the slider now: written the same frame,
--              for Horizontal offset and Vertical offset both
--   3 page     the one page (2026-12-25, Camera/ShoulderPage.lua): every row
--              opened in turn, its controls there with nothing over them, a
--              shot each; you dragged in the picture: saved, and the game's
--              offset and tilt follow at once
--   4 turning  the Turning tab: the turn settings on it, none on the Shoulder
--              Cam's page; what each setting is off with; a shot
--   5 pause    Vertical offset 100%, the Shoulder Cam paused by its Show in
--              row (a rule with nothing ticked) and back: each frame's tilt,
--              pad and offset. The tilt eases out with the offset and is
--              turned off only once the offset's all the way out, its last
--              pad the tilt-off pad for the zoom (the checkup of a606a8f4:
--              given back at once before); back in from that pad. Then you
--              say if you slid down and up smoothly (one click).
--   6 camera   Vertical offset 100%, CineMode on and the idle camera after
--              3 s standing still, its Cameras tick off: the tilt given back
--              at once (the checkup of 20c59257), the offset still easing
--              out; back in eased after. Stand still for it.
-- Settings, the row's rule and the camera's CVars put back after. Offline:
-- Tools/offline/shoulderpage.lua, Tools/offline/shoulderheight.lua.
if ns.TestKit then
	local OFFSET, PITCH, PAD = "test_cameraOverShoulder", "test_cameraDynamicPitch", "test_cameraDynamicPitchBaseFovPad"
	local function Debug() return ns.GetShoulderCamDebug and ns.GetShoulderCamDebug() or {} end
	local function Find(root, key)
		local function Walk(frame, depth)
			if depth > 30 then return nil end
			if frame.settingKey == key then return frame end
			for _, child in ipairs({ frame:GetChildren() }) do
				local hit = Walk(child, depth + 1)
				if hit then return hit end
			end
		end
		return root and Walk(root, 0)
	end
	local function Top(f) return math.floor((f:GetTop() or 0) + 0.5) end
	-- (controls: the Controls page's tab, Turning, Sway, Mouse or Wheel, 2026-12-22; else the Shoulder Cam's row, nil: none open.)
	local function Open(r, tab, controls)
		local ok, err = pcall(ns.OpenOptions, controls and "Controls" or "Shoulder Cam")
		r:Sleep(0.6)
		local page = controls and ns.controlsPage or ns.shoulderCamPage
		if not (ok and page) then
			r:Fail("the page didn't open: " .. Text(err or "no ns.shoulderCamPage / ns.controlsPage"))
			return nil
		end
		page.Pick(tab)
		r:Sleep(0.4)
		return page, controls and page.hosts[tab] or page.content
	end
	-- Frames until the CVar reads other than before (nil: not within seconds).
	local function Until(r, cvar, before, seconds)
		local from, frames = GetTime(), 0
		while GetCVar(cvar) == before and GetTime() - from < seconds do
			r:Sleep(0)
			frames = frames + 1
		end
		if GetCVar(cvar) == before then return nil end
		return GetTime() - from, frames
	end
	local TURNING = { "shoulderCamEscTarget", "shoulderCamTalkIn", "shoulderCamTalkOut", "shoulderCamTalkTime",
		"shoulderCamTargetBack", "shoulderCamSoftGlide" }
	local SHOULDER_ROW = "shoulder:cam" -- (ShoulderCam.lua's ROW_KEY, its Show in row)
	-- Each frame for seconds: the tilt, its pad, the offset, how far in.
	local function Record(r, seconds)
		local rows, from = {}, GetTime()
		while GetTime() - from < seconds do
			rows[#rows + 1] = { t = GetTime() - from, pitch = GetCVar(PITCH), pad = GetCVar(PAD),
				offset = tonumber(GetCVar(OFFSET)) or 0, share = ns.ShoulderBlendShare and ns.ShoulderBlendShare() or -1,
				zoom = GetCameraZoom and GetCameraZoom() or -1 }
			r:Sleep(0)
		end
		return rows
	end
	-- (Zoom too since run qc39d: "jumped as it started" with the pad moving
	-- 0.001-0.005 a write; a zoom moves the tilt at once, rule
	-- forever.dynamicpitch.zoom-snap.)
	local function Shown(rows)
		local out, every = {}, math.max(1, math.floor(#rows / 16))
		for i = 1, #rows, every do
			local row = rows[i]
			out[#out + 1] = ("%.2f:%s/%s/%.2f/%.2f/z%.2f"):format(row.t, row.pitch, row.pad, row.offset, row.share,
				row.zoom or -1)
		end
		return table.concat(out, " ")
	end
	-- The biggest frame-to-frame change of each column in rows[from..to]
	-- (every frame, not Shown's sample: a one-frame jump hides between those).
	local function Biggest(rows, from, to)
		local big = { pad = 0, offset = 0, zoom = 0 }
		local at = {}
		for i = math.max(2, from or 2), math.min(#rows, to or #rows) do
			local a, b = rows[i - 1], rows[i]
			for _, key in ipairs({ "pad", "offset", "zoom" }) do
				local d = math.abs((tonumber(b[key]) or 0) - (tonumber(a[key]) or 0))
				if d > big[key] then big[key], at[key] = d, b.t end
			end
		end
		return ("biggest one-frame change: pad %.3f at %s, offset %.3f at %s, zoom %.3f at %s"):format(big.pad,
			at.pad and ("%.2f"):format(at.pad) or "-", big.offset, at.offset and ("%.2f"):format(at.offset) or "-",
			big.zoom, at.zoom and ("%.2f"):format(at.zoom) or "-")
	end
	-- Our cameras' zoom asks, counted while asks.on (hooked once: the
	-- 2026-12-10 fix asks every frame, in hundredths, while the tilt's on,
	-- Core.lua ns.ZoomAsk; before, one bigger ask each 0.1 s).
	local asks = { on = false, n = 0, yards = 0, most = 0 }
	local function CountAsk(n)
		if not asks.on then return end
		n = tonumber(n) or 1
		asks.n, asks.yards, asks.most = asks.n + 1, asks.yards + n, math.max(asks.most, n)
	end
	local function CountAsks(on)
		if not asks.hooked then
			asks.hooked = true
			hooksecurefunc("CameraZoomIn", CountAsk)
			hooksecurefunc("CameraZoomOut", CountAsk)
		end
		if on then asks.n, asks.yards, asks.most = 0, 0, 0 end
		asks.on = on
		return ("%d zoom asks, %.2f yards in all, the biggest %.3f"):format(asks.n, asks.yards, asks.most)
	end
	-- (Run q7ecd, 2026-12-10: in Stormwind, outdoors by the game's word, the
	-- Shoulder Cam was paused "indoors" (under a roof) for the camera step's
	-- first two passes; every check failed on a camera that never had the
	-- tilt, and the user pressed Show again twice. Each tilt step now waits,
	-- asking, till nothing pauses it.)
	local function WaitUnpaused(r)
		ns.ApplyShoulderCam()
		r:Sleep(0.5)
		local paused = Debug().paused
		if paused == "no" then return end
		r:Log(("the Shoulder Cam paused here (%s): asked to move"):format(Text(paused)))
		r:WaitFor(("The Shoulder Cam is paused here (%s). Step out from under any roof, into the open, "
			.. "then stand still."):format(Text(paused)), { check = function() return Debug().paused == "no" end })
		r:Sleep(1)
	end
	-- Your bubble's height each frame for seconds after fn(): the frames
	-- logged (t:y), and the move: total, the furthest the other way (a dip
	-- and back), the time to 90%. (The Shoulder Cam's writes held by the caller.)
	local function Trace(r, label, fn, seconds)
		local samples, began = {}, GetTime()
		hzSampler = hzSampler or CreateFrame("Frame")
		hzSampler:SetScript("OnUpdate", function()
			ns.stillSince = GetTime()
			-- (Only a number: run q80c4's bubble faded mid-probe and BubbleSpot's
			-- "no bubble of yours up" went into the sums.)
			local x, y = BubbleSpot()
			if x then samples[#samples + 1] = { GetTime() - began, y } end
		end)
		local bx, before = BubbleSpot()
		if not bx then before = nil end
		fn()
		r:Sleep(seconds or 1.2)
		hzSampler:SetScript("OnUpdate", nil)
		local last = samples[#samples]
		local total = (last and before) and last[2] - before or 0
		local against, at90 = 0, nil
		for _, s in ipairs(samples) do
			local d = s[2] - (before or s[2])
			if total ~= 0 and d * total < 0 then against = math.max(against, math.abs(d)) end
			if math.abs(total) > 0.005 and d / total >= 0.9 and not at90 then at90 = s[1] end
		end
		local line = {}
		for i, s in ipairs(samples) do
			line[#line + 1] = ("%.3f:%.3f"):format(s[1], s[2])
			if #line == 40 or i == #samples then
				r:Log(("  %s frames (t:y) %s"):format(label, table.concat(line, " ")))
				line = {}
			end
		end
		local text = ("%s: %+.3f, %.3f the other way first, 90%% by %s s (%d frames, before %s)"):format(label, total, against,
			at90 and ("%.2f"):format(at90) or "-", #samples, Text(before))
		r:Log("trace " .. text)
		-- (snap: the first frame's move; biggest: the biggest frame-to-frame
		-- move after it. Run qdaeb's pitch with the tilt on: 0.124 -> 0.446 in
		-- its first frame, then ~0.003 a frame: tiltpitch asks whether every
		-- move's start does that.)
		-- (samples[1] is read in fn's own frame, before anything moved: the
		-- move's first frame is samples[2]. Run q89ff compared samples[1] and
		-- read +0.000 for every one.)
		local snap = (samples[2] and samples[1]) and samples[2][2] - samples[1][2] or 0
		local biggest = 0
		for i = 2, #samples do biggest = math.max(biggest, math.abs(samples[i][2] - samples[i - 1][2])) end
		return { total = total, against = against, at90 = at90, frames = #samples, text = text, samples = samples,
			before = before, snap = snap, biggest = biggest, lastAt = last and last[1] or 0 }
	end

	ns.TestKit.Define({ name = "shoulderpage", key = "shoulderPageTest", title = "Shoulder Cam page: its rows, its picture, Calibrate",
		about = "the one-page Shoulder Cam menu and its offsets applied as you drag, and a form's own offsets on the Calibrate grid, nothing to do",
		needs = "on foot, out of a fight", gamepad = false,
		files = { "Camera/ShoulderCam.lua", "Camera/ShoulderPage.lua", "Camera/ControlsPage.lua", "Camera/ShoulderCalibrate.lua", "UI/CardKit.lua", "Options.lua" },
		cvars = { OFFSET, PITCH, PAD, "CameraKeepCharacterCentered", "CameraReduceUnexpectedMovement" },
		settings = { "shoulderCam", "shoulderCamAlways", "shoulderCamSpot", "shoulderCamHeight", "shoulderCamSide",
			"shoulderCamSpotFar", "shoulderCamForms", "shoulderCalibrations", "shoulderCamScales",
			"shoulderCamAllowAFK", "idleOrbitDelay", "eventStillCamera", "shoulderCamFrames", "shoulderCamFollowCast",
			"shoulderCamFramesHeight", "shoulderCamFramesStrength", "shoulderCamFramesFloor", "shoulderCamFollowPRD",
			"shoulderCamFollowCastAcross", "shoulderCamFollowCastHeight", "shoulderCamFollowPRDAcross", "shoulderCamFollowPRDHeight",
			"shoulderCamFramesAcross", "tabOn:Shoulder Cam/page:wheelzoom", "wheelZoomStep", "wheelZoomGlide", "wheelZoomFast",
			"wheelZoomFastStep", "wheelZoomRate", "cameraModes", "cameraControls", "tabOn:Shoulder Cam/page:turning",
			"tabOn:Shoulder Cam/page:mouselook", "shoulderCamTalkTurn", "mouseLookMark", "wheelZoomAction" },
		context = function()
			local d = Debug()
			return ("shoulder %s applied %s paused %s | spot %s height %s side %s | %s %s, pad %s"):format(
				Text(d.setting), Text(d.applied), Text(d.paused), Text(ns.db.shoulderCamSpot),
				Text(ns.db.shoulderCamHeight), Text(ns.db.shoulderCamSide), OFFSET, Text(GetCVar(OFFSET)), Text(GetCVar(PAD)))
		end,
		putBack = function(extra)
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			-- (The Show in row's rule the pause step set: yours back. "<nil>": the kit's mark for none.)
			local rule = extra and extra["rule:" .. SHOULDER_ROW]
			if rule ~= nil then
				ns.db.frameRules = ns.db.frameRules or {}
				ns.db.frameRules[SHOULDER_ROW] = rule ~= "<nil>" and rule or nil
			end
			-- (zoomglide's held zoom speed, if it was stopped midway: yours back.)
			if ns.ReleaseSpeed then pcall(ns.ReleaseSpeed, "test:zoomglide", "cameraZoomSpeed") end
			if ns.ReleaseSpeed then pcall(ns.ReleaseSpeed, "test:movespeed", "cameraZoomSpeed") end
			if _G.MoveViewOutStop then pcall(_G.MoveViewOutStop) pcall(_G.MoveViewInStop) end
			-- (The camera speeds tiltpitch set, and the chat bubbles tiltprobe,
			-- tiltpitch and zoomglide turned on: yours back.)
			for _, name in ipairs({ "cameraPitchMoveSpeed", "cameraYawMoveSpeed", "chatBubbles", "cameraDistanceRateMult", "cameraZoomSpeed" }) do
				local was = extra and extra["cvar:" .. name]
				if was ~= nil and was ~= "<nil>" then SetCVar(name, was) end
			end
			-- (A tilt step stopped midway left its hold on until /reload.)
			if extra and extra.hold ~= nil then ns.shoulderTestHold = nil end
			-- (A step that drives the camera, stopped midway: not left moving.)
			if _G.MoveViewOutStop and _G.MoveViewInStop then _G.MoveViewOutStop() _G.MoveViewInStop() end
			if ns.ApplyShoulderCam then pcall(ns.ApplyShoulderCam) end
			return "the settings closed, the row's rule back, the camera speeds and chat bubbles back, the Shoulder Cam applied again"
		end,
		steps = {
			{ key = "setup", title = "the Shoulder Cam on everywhere, not paused, settled", handsOff = true, run = function(r)
				if not (ns.ShoulderCamUnlocked and ns.ShoulderCamUnlocked()) then
					return r:Skip("the Shoulder Cam isn't unlocked on this client (its experimental agree)")
				end
				if InCombatLockdown() then r:WaitFor("Leave the fight first.", { events = { "PLAYER_REGEN_ENABLED" } }) end
				-- (Armed whatever the player's own state: Enable Cameras, outside CineMode, its Show in row's rule. RangeHintTest's follow step.)
				r:Set("cameraModes", true)
				r:Set("outsideCineCameras", true)
				r:Set("shoulderCamNoticed", true)
				ns.db.frameRules = ns.db.frameRules or {}
				r:Keep("rule:" .. SHOULDER_ROW, ns.db.frameRules[SHOULDER_ROW])
				ns.db.frameRules[SHOULDER_ROW] = nil
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamSide", "right")
				r:Set("shoulderCamSpot", 0.2)
				r:Set("shoulderCamHeight", 0)
				ns.ApplyShoulderCam()
				r:Sleep(2.5) -- (eased in and settled: the driver rests)
				local d = Debug()
				r:Verdict(d.applied and d.paused == "no", ("on and not paused (applied %s, paused %s, %s %s)"):format(
					Text(d.applied), Text(d.paused), OFFSET, Text(GetCVar(OFFSET))))
			end },
			{ key = "lag", title = "the offset sliders, written the same frame", handsOff = true, run = function(r)
				if Debug().paused ~= "no" then return r:Fail("paused: " .. Text(Debug().paused)) end
				-- (30% to start from, applied and arrived. A setting saved alone is no control: our loop sleeps at rest
				-- (drive.asleep), so whether it sees it depends on the moment: q5a1f yes in 3 frames, q7515 not in 7 s.)
				local before = GetCVar(OFFSET)
				ns.db.shoulderCamSpot = 0.3
				ns.ApplyShoulderCam()
				r:Verdict(Until(r, OFFSET, before, 2) ~= nil, "30% applied: the camera moves there")
				r:Sleep(2.5)
				-- The page's slider (its OnValueChanged).
				local page, host = Open(r)
				if not page then return end
				local spot, height = Find(host, "shoulderCamSpot"), Find(host, "shoulderCamHeight")
				if not (spot and height) then return r:Fail("no Horizontal or Vertical offset slider on the page") end
				r:Sleep(2.5) -- (settled again after the page opened)
				before = GetCVar(OFFSET)
				spot:SetValue(20) -- (20%, back from 30)
				local now = GetCVar(OFFSET)
				r:Verdict(now ~= before and math.abs(ns.db.shoulderCamSpot - 0.2) < 0.001,
					("Horizontal offset: written the same frame (%s -> %s, setting %s)"):format(before, now,
					Text(ns.db.shoulderCamSpot)))
				local pitch, pad = GetCVar(PITCH), GetCVar(PAD)
				-- (A slider going under 0 counts from its own left end: 150 is 50%, 100 is 0%. q5a1f set -50% and -100%.)
				height:SetValue(150)
				r:Verdict(GetCVar(PITCH) == "1" and GetCVar(PAD) == "0.30",
					("Vertical offset 50%%: the tilt written the same frame (%s %s -> %s, pad %s -> %s)"):format(PITCH,
					Text(pitch), Text(GetCVar(PITCH)), Text(pad), Text(GetCVar(PAD))))
				height:SetValue(100)
				r:Verdict(GetCVar(PAD) ~= "0.30" and ns.db.shoulderCamHeight == 0, ("Vertical offset 0%%: the tilt given back the same frame (pad %s, setting %s)"):format(
					Text(GetCVar(PAD)), Text(ns.db.shoulderCamHeight)))
			end },
			{ key = "page", title = "the one page: each row opened, nothing over its controls; you dragged in the picture", handsOff = true,
				run = function(r)
				for _, key in ipairs({ "shoulderCamSpot", "shoulderCamHeight", "shoulderCamSide", "shoulderCamSpotFar", "shoulderCamFrames" }) do
					r:Set(key, ns.db[key])
				end
				ns.db.shoulderCamFrames = true
				-- (The offsets a new player has: you're seen where they'd see you.)
				ns.db.shoulderCamSide, ns.db.shoulderCamSpot, ns.db.shoulderCamHeight = "right", 0.2, 0.25
				ns.ApplyShoulderCam()
				local page = Open(r)
				if not page then return end
				local P, view, panel = page.P, page.view, SettingsPanel or UIParent
				r:Verdict(page.content:GetEffectiveAlpha() > 0.9 and P.On(), ("the page usable, nothing over it (alpha %.2f)"):format(
					page.content:GetEffectiveAlpha()))
				-- (Scrolled so frame sits in the middle of the rows' window: checked and shot where a player sees it.)
				local scroll = page.canvas.scroll
				local function Reach(frame)
					local top, bottom, at = scroll:GetTop(), scroll:GetBottom(), frame:GetTop()
					local want = scroll:GetVerticalScroll() + ((top + bottom) / 2 - at)
					scroll:SetVerticalScroll(math.max(0, math.min(scroll:GetVerticalScrollRange(), want)))
					r:Sleep(0.1)
				end
				-- (Each row, and what's seen in it. forms: the grid's own checks.)
				local ROWS = {
					{ nil, "as it opens", { "shoulderCamSpot", "shoulderCamHeight", "shoulderCamSide", "shoulderCamFrames" } },
					{ "hud", "Follow HUD", { "shoulderCamFollowCast", "shoulderCamFollowPRD", "shoulderCamFramesHeight", "shoulderCamFramesAcross" } },
					{ "far", "Zoomed out", { "shoulderCamSpotFar", "shoulderCamSpotFarAt" } },
					{ "cams", "Stays on during", { "shoulderCamAllowVista", "shoulderCamAllowYours" } },
					{ "self", "Selecting yourself", { "shoulderCamFakeSelf", "shoulderCamSelfTime" } },
					{ "time", "Timing", { "shoulderCamSwapTime", "shoulderCamPauseTime", "shoulderCamBackAfter" } },
					{ "cal", "Calibrate", {} },
				}
				for _, each in ipairs(ROWS) do
					page.Pick(each[1])
					r:Sleep(0.4)
					local bad = {}
					for _, key in ipairs(each[3]) do
						local control = P.controls[key]
						if not (control and control:IsVisible()) then bad[#bad + 1] = key .. " not shown"
						else
							Reach(control)
							local hits = r:Overlaps(control, panel)
							if #hits > 0 then bad[#bad + 1] = key .. " under " .. table.concat(hits, ", ") end
							if control:GetRight() > panel:GetRight() then bad[#bad + 1] = key .. " past the window's edge" end
						end
					end
					r:Verdict(#bad == 0, each[2] .. ": its controls there, nothing over them " .. table.concat(bad, " | "))
					if each[1] then Reach(page.rows[each[1]]) end
					r:Shot("Shoulder Cam page: " .. each[2], { behind = panel })
				end
				scroll:SetVerticalScroll(0)
				-- You in the picture: there, and dragged (its own Grab and DragTo, what the mouse does).
				page.Pick(nil)
				r:Sleep(1)
				local x, y = view.Now()
				r:Log(("in the picture: you at %s, %s; model file %s"):format(Text(x), Text(y), Text(view.you:GetModelFileID())))
				r:Verdict(view.you:IsVisible() and view.you:GetModelFileID() ~= nil, "your character is drawn in the picture")
				r:Verdict(type(x) == "number" and x < 0, "over the right shoulder you stand left of the middle")
				r:Sleep(1.5) -- (the driver at rest)
				local offset, pad = GetCVar(OFFSET), GetCVar(PAD)
				view.Grab(x, y)
				view.DragTo(-x * 2, y + 15)
				local saidSide, saidSpot, saidHeight = ns.db.shoulderCamSide, ns.db.shoulderCamSpot, ns.db.shoulderCamHeight
				local pad1 = GetCVar(PAD)
				view.Drop()
				r:Log(("dragged right and down: %s %s%% %s%%, pad %s -> %s"):format(Text(saidSide), Text(saidSpot * 100), Text(saidHeight * 100),
					Text(pad), Text(pad1)))
				r:Verdict(saidSide == "left" and saidSpot > 0.2 and saidHeight > 0.25, "dragged past the middle and lower: the left shoulder, further out, lower")
				r:Verdict(pad1 ~= pad, "the game's tilt moved with it at once")
				r:Verdict(math.abs(P.controls.shoulderCamSpot:GetValue() - saidSpot * 100) < 0.6, "Horizontal offset's slider follows the drag")
				r:Sleep((tonumber(ns.db.shoulderCamSwapTime) or 1) + 2)
				local now = GetCVar(OFFSET)
				r:Verdict((tonumber(now) or 0) * (tonumber(offset) or 0) < 0, ("the camera went to the other shoulder (%s -> %s)"):format(Text(offset), Text(now)))
				r:Shot("Shoulder Cam page: dragged to the left shoulder", { behind = panel })
			end },
			{ key = "turning", title = "the Turning tab, and what each setting is off with", handsOff = true, run = function(r)
				for _, key in ipairs({ "cameraModes", "cameraControls", "tabOn:Shoulder Cam/page:turning", "shoulderCamTalkTurn" }) do
					r:Set(key, true) -- (off, the picture is at rest)
				end
				local page, host = Open(r, ns.controlsPage and ns.controlsPage.TURNING_TAB or 1, true)
				if not page then return end
				local panel = SettingsPanel or UIParent
				local shown, clear, misplaced = 0, 0, {}
				for _, key in ipairs(TURNING) do
					-- (Under its line, one open at a time.)
					page.turning.Pick((key == "shoulderCamTalkTime" or key == "shoulderCamTargetBack" or key == "shoulderCamSoftGlide")
						and "enemy" or "talk")
					r:Sleep(0.1)
					local control = Find(host, key)
					if control and control:IsVisible() then
						shown = shown + 1
						if #r:Overlaps(control, panel) == 0 then clear = clear + 1 end
					end
					if ns.shoulderCamPage and Find(ns.shoulderCamPage.content, key) then misplaced[#misplaced + 1] = key end
				end
				r:Verdict(shown == #TURNING and clear == shown, ("Turning tab: %d of %d turn settings shown, %d with nothing over them"):format(
					shown, #TURNING, clear))
				r:Verdict(#misplaced == 0, "none on the Shoulder Cam's page " .. table.concat(misplaced, ", "))
				local function Under(key) return Text(ns.PageSwitchOf(key)) end
				r:Log(("switches: TalkIn under %s, AllowVista under %s, Spot under %s"):format(Under("shoulderCamTalkIn"),
					Under("shoulderCamAllowVista"), Under("shoulderCamSpot")))
				r:Verdict(Under("shoulderCamTalkIn") == "tabOn:Shoulder Cam/page:turning"
					and Under("shoulderCamAllowVista") == "shoulderCam"
					and Under("shoulderCamSpot") == "shoulderCam",
					"Turning's settings off with its own tab, the Shoulder Cam's with its page")
				page.turning.picture.Stop()
				page.turning.Pick(nil)
				r:Shot("Turning tab", { behind = panel })
				page.turning.Pick("talk")
				page.turning.picture.Play()
				r:Sleep((tonumber(ns.db.shoulderCamTalkIn) or 3) + 0.8)
				r:Verdict(page.turning.chip.said == ns.L["Talking"], "the picture turned to the innkeeper (chip: " .. Text(page.turning.chip.said) .. ")")
				-- (The innkeeper's by her creature id: no model means the picture is empty there.)
				local function Has(model) return model.GetModelFileID and model:GetModelFileID() end
				local view = page.turning.view
				r:Verdict(Has(view.friend.model) ~= nil and Has(view.foe.model) ~= nil and Has(view.you) ~= nil,
					("models: innkeeper %s, gnoll %s, you %s"):format(Text(Has(view.friend.model)), Text(Has(view.foe.model)), Text(Has(view.you))))
				r:Shot("Turning tab, NPCs open, turned to the innkeeper", { behind = panel })
			end },
			-- (2026-12-25: Sway, Mouse and Wheel as one page each. Sway isn't turned on here: that needs a reload.)
			{ key = "controlstabs", title = "the Sway, Mouse and Wheel tabs: the picture plays, everything out clear", handsOff = true,
				run = function(r)
				for _, key in ipairs({ "cameraModes", "cameraControls", "tabOn:Shoulder Cam/page:mouselook",
					"tabOn:Shoulder Cam/page:wheelzoom", "mouseLookMark" }) do
					r:Set(key, true)
				end
				r:Set("wheelZoomAction", false)
				local page = Open(r, ns.controlsPage and ns.controlsPage.HEAD_SWAY_TAB or 2, true)
				if not page then return end
				local panel = SettingsPanel or UIParent
				local function Over(T, what)
					local hits = {}
					for _, card in ipairs(T.P.cards) do
						for _, row in ipairs(card.lines) do
							local control = row.slider or row.switch or row.picks
							if control and control:IsVisible() then
								local over = r:Overlaps(control, panel)
								-- (A long page's last rows are under the window's bottom until you scroll, run q8eeb.)
								for i = #over, 1, -1 do
									if over[i]:find("past the edge", 1, true) then table.remove(over, i) end
								end
								if #over > 0 then hits[#hits + 1] = Text(row.label) .. ": " .. table.concat(over, ", ") end
							end
						end
					end
					r:Verdict(#hits == 0, what .. ": nothing over its controls " .. table.concat(hits, "; "))
				end
				local function File(model) return Text(model.GetModelFileID and model:GetModelFileID()) end
				for _, case in ipairs({ { "Sway", ns.headSwayTab, page.HEAD_SWAY_TAB }, { "Mouse", ns.mouseLookTab, page.MOUSE_LOOK_TAB },
					{ "Wheel", ns.wheelZoomTab, page.WHEEL_ZOOM_TAB } }) do
					local name, T = case[1], case[2]
					page.Pick(case[3])
					r:Sleep(1.2)
					local on = T.P.On()
					r:Verdict(T.picture.Playing() == on, ("%s: %s, its picture %s (chip: %s)"):format(name, on and "on" or "off",
						T.picture.Playing() and "plays" or "is at rest", Text(T.chip.said)))
					r:Log(("%s: you %s, innkeeper %s, gnoll %s"):format(name, File(T.view.you), T.view.friend and File(T.view.friend.model) or "-",
						T.view.foe and File(T.view.foe.model) or "-"))
					r:Shot(name .. " tab, playing", { behind = panel })
					T.picture.Stop()
					T.P.moreOpen = true
					T.P.Layout()
					r:Sleep(0.3)
					Over(T, name .. ", + More open")
					r:Shot(name .. " tab, + More open", { behind = panel })
					T.P.moreOpen = false
					T.P.Layout()
				end
				local wheel = ns.wheelZoomTab
				wheel.pick.buttons[2]:Click()
				r:Sleep(0.4)
				r:Verdict(ns.db.wheelZoomAction == true and wheel.line:IsVisible() and not wheel.step:GetParent():IsVisible(),
					("Action picked: its places on a line (saved %s, line %s, Each notch %s)"):format(Text(ns.db.wheelZoomAction),
					Text(wheel.line:IsVisible()), Text(wheel.step:GetParent():IsVisible())))
				wheel.picture.Stop()
				Over(wheel, "Wheel, Action")
				r:Shot("Wheel tab, Action", { behind = panel })
				ns.TestKit.CloseSettings()
				r:Sleep(0.3)
			end },
			-- (2026-12-10: a form's own Horizontal and Vertical offsets on the
			-- Calibrate grid, clicked as a player does; your measurements
			-- and own offsets set aside as copies, so its Reset can't lose them.)
			{ key = "forms", title = "the Calibrate grid: your form's own offsets, right-click and Reset", handsOff = true,
				run = function(r)
				local function Copy(t)
					local out = {}
					for k, v in pairs(type(t) == "table" and t or {}) do out[k] = v end
					return out
				end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamSide", "right")
				r:Set("shoulderCamSpot", 0.2)
				r:Set("shoulderCamSpotFar", nil)
				r:Set("shoulderCamHeight", 0.25)
				r:Set("shoulderCamForms", {})
				r:Set("shoulderCalibrations", Copy(ns.db.shoulderCalibrations))
				r:Set("shoulderCamScales", Copy(ns.db.shoulderCamScales))
				ns.ApplyShoulderCam()
				local page = Open(r, "cal")
				if not page then return end
				r:Sleep(2.5) -- (settled: the driver rests)
				local key = ns.ShoulderModelKey()
				local offset0, pad0 = tonumber(GetCVar(OFFSET)) or 0, GetCVar(PAD)
				local row = ns.shoulderCalibrateRows and ns.shoulderCalibrateRows[1]
				if not (row and row:IsVisible() and row.h and row.v) then return r:Fail("no grid row shown under Calibrate") end
				-- (A box typed as a player does: focus, the text, its own Enter.)
				local function Type(box, text)
					box:SetFocus()
					box:SetText(text)
					box:GetScript("OnEnterPressed")(box)
				end
				r:Verdict(row.key == key and row.mark:IsShown() and row.h:GetText() == "20" and not row.h.own
					and row.v:GetText() == "25" and row.reset:IsShown() == (ns.db.shoulderCalibrations[key] ~= nil),
					("first row: the form you're in (%s, %s), the page's 20 and 25 in grey (%s, %s), Reset only if measured (%s)")
					:format(Text(row.key), Text(key), Text(row.h:GetText()), Text(row.v:GetText()),
					Text(row.reset:IsShown())))
				-- (The "%" beside each offset box, not in it: the user, 2026-12-11.)
				r:Verdict(row.h.unit and row.h.unit:IsVisible() and row.h.unit:GetText() == "%"
					and row.v.unit and row.v.unit:IsVisible() and row.h.unit:GetLeft() >= row.h:GetRight()
					and row.v.unit:GetRight() <= row.reset:GetLeft(),
					"a % label after each offset box, before Reset")
				r:Log(("before: %s %.3f, pad %s"):format(OFFSET, offset0, Text(pad0)))
				Type(row.h, "30")
				r:Sleep(2.5)
				local own = ns.db.shoulderCamForms and ns.db.shoulderCamForms[key]
				local offset1 = tonumber(GetCVar(OFFSET)) or 0
				r:Verdict(own and own.spot == 0.3 and row.h.own and row.h:GetText() == "30"
					and math.abs(offset1 - offset0 * 1.5) < math.max(0.05, offset0 * 0.03),
					("typed 30 in Horizontal: its own (%s, box %s), the offset %.3f -> %.3f (x1.5 = %.3f)"):format(
					Text(own and own.spot), Text(row.h:GetText()), offset0, offset1, offset0 * 1.5))
				Type(row.v, "30%")
				r:Sleep(1)
				r:Verdict(own and own.height == 0.3 and GetCVar(PAD) ~= pad0,
					("typed 30%% in Vertical: its own (%s), pad %s -> %s"):format(Text(own and own.height), Text(pad0), Text(GetCVar(PAD))))
				Type(row.v, "500")
				r:Verdict(own.height == 0.3 and row.v:GetText() == "30",
					("500 in Vertical not taken (past 100%%): still %s, box %s"):format(Text(own.height), Text(row.v:GetText())))
				-- (Scrolled to: the grid opens under the rows' window.)
				local scroll = ns.shoulderCamPage.canvas.scroll
				scroll:SetVerticalScroll(math.max(0, math.min(scroll:GetVerticalScrollRange(),
					scroll:GetVerticalScroll() + (scroll:GetTop() + scroll:GetBottom()) / 2 - row:GetTop())))
				r:Sleep(0.2)
				r:Shot("Calibrate grid: own offsets", { behind = SettingsPanel or UIParent })
				local hits = r:Overlaps(row, SettingsPanel or UIParent)
				r:Verdict(#hits == 0 and row:GetRight() <= (SettingsPanel or UIParent):GetRight(),
					"the row inside the window, nothing over it " .. table.concat(hits, ", "))
				Type(row.h, "")
				r:Sleep(2.5)
				local offset2 = tonumber(GetCVar(OFFSET)) or 0
				r:Verdict(own.spot == nil and not row.h.own and row.h:GetText() == "20"
					and math.abs(offset2 - offset0) < math.max(0.05, offset0 * 0.03),
					("Horizontal emptied: back to the page's 20%% (%s), offset %.3f (%.3f)"):format(
					Text(row.h:GetText()), offset2, offset0))
				r:Verdict(row.reset:IsShown(), "Reset shown while Vertical is its own")
				row.reset:Click()
				r:Sleep(1)
				r:Verdict(ns.db.shoulderCamForms[key] == nil and GetCVar(PAD) == pad0 and not row.reset:IsShown(),
					("Reset: the row's own offsets gone (%s), pad %s again (%s)"):format(Text(ns.db.shoulderCamForms[key]),
					Text(GetCVar(PAD)), Text(pad0)))
				-- The Size box (2026-12-10): typed with 4 decimals and Enter, as a
				-- player does (its own OnEnterPressed), then emptied.
				r:Sleep(2)
				local box = row.sizeBox
				if not (box and box:IsVisible()) then return r:Fail("no Size box on the first row") end
				local scale0 = ns.ShoulderModelScale(ns.db.shoulderCamSide == "left" and "left" or "right")
				local offsetS = tonumber(GetCVar(OFFSET)) or 0
				local typed = scale0 * 2 > 10 and scale0 / 2 or scale0 * 2
				local text = ("%.4f"):format(typed)
				box:SetFocus()
				box:SetText(text)
				box:GetScript("OnEnterPressed")(box)
				r:Sleep(2.5)
				local scale1, from1 = ns.ShoulderModelScale(ns.db.shoulderCamSide == "left" and "left" or "right")
				local offsetT = tonumber(GetCVar(OFFSET)) or 0
				local want = offsetS * scale0 / scale1
				r:Verdict(math.abs(scale1 - tonumber(text)) < 1e-6 and tostring(from1):find("^edited here") ~= nil
					and math.abs(offsetT - want) < math.max(0.05, want * 0.03) and row.sure:GetText():find(ns.L["Edited"], 1, true) ~= nil,
					("typed %s: size %s (%s), offset %.3f -> %.3f (want %.3f), Result %s, box %s"):format(text, Text(scale1),
					Text(from1), offsetS, offsetT, want, Text(row.sure:GetText()), Text(box:GetText())))
				r:Shot("Calibrate grid: typed size", { behind = SettingsPanel or UIParent })
				box:SetFocus()
				box:SetText("")
				box:GetScript("OnEnterPressed")(box)
				r:Sleep(2.5)
				local scale2 = ns.ShoulderModelScale(ns.db.shoulderCamSide == "left" and "left" or "right")
				r:Verdict(math.abs(scale2 - scale0) < 1e-6 and ns.db.shoulderCamForms[key] == nil
					and math.abs((tonumber(GetCVar(OFFSET)) or 0) - offsetS) < math.max(0.05, offsetS * 0.03),
					("emptied: size %s again (%s), offset %s (%.3f)"):format(Text(scale2), Text(scale0), Text(GetCVar(OFFSET)), offsetS))
			end },
			{ key = "pause", title = "Vertical offset 100%: paused by Show in and back, the tilt eased with the offset",
				run = function(r)
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				local tilt = ns.ShoulderTilt
				if not tilt then return r:Fail("no ns.ShoulderTilt: the tilt's ease isn't in this build") end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamHeight", 1)
				ns.ApplyShoulderCam()
				r:Sleep(3)
				local zoom = GetCameraZoom and GetCameraZoom() or 8
				local offPad = tilt.OffPad(zoom)
				r:Verdict(GetCVar(PITCH) == "1" and GetCVar(PAD) == "0.20" and Debug().paused == "no",
					("on at 100%%: tilt %s pad %s, paused %s (zoom %.1f, its off pad %.3f)"):format(Text(GetCVar(PITCH)),
					Text(GetCVar(PAD)), Text(Debug().paused), zoom, offPad))
				-- Paused by its row: Always off, a rule with nothing ticked.
				ns.db.frameRules = ns.db.frameRules or {}
				r:Keep("rule:" .. SHOULDER_ROW, ns.db.frameRules[SHOULDER_ROW])
				ns.db.frameRules[SHOULDER_ROW] = ""
				r:Set("shoulderCamAlways", false)
				ns.ApplyShoulderCam()
				local out = Record(r, (tonumber(ns.db.shoulderCamPauseTime) or 1.5) + 1.5)
				r:Log(("pause reason %s | going out (t:pitch/pad/offset/share): %s"):format(Text(Debug().paused), Shown(out)))
				local offAt, lastPad, early, rising = nil, nil, false, true
				for i, row in ipairs(out) do
					if row.pitch ~= "1" and not offAt then
						offAt = row.t
						if math.abs(row.offset) > 0.02 then early = true end
					end
					if row.pitch == "1" then
						local pad = tonumber(row.pad) or 0
						if lastPad and pad < lastPad - 1e-6 then rising = false end
						lastPad = pad
					end
					if i == 1 and row.pitch ~= "1" then early = true end
				end
				r:Verdict(Debug().paused == "show in", "paused by its Show in row (" .. Text(Debug().paused) .. ")")
				r:Verdict(offAt ~= nil and not early, ("the tilt off only once the offset's all the way out (off at %s s)")
					:format(offAt and ("%.2f"):format(offAt) or "never"))
				r:Verdict(rising and lastPad and math.abs(lastPad - offPad) < 0.011,
					("its pad only rose, last %.2f before off, the off pad %.3f"):format(lastPad or -1, offPad))
				-- Back: Always on again.
				r:Set("shoulderCamAlways", true)
				ns.ApplyShoulderCam()
				local back = Record(r, (tonumber(ns.db.shoulderCamPauseTime) or 1.5) + 1.5)
				r:Log(("coming back (t:pitch/pad/offset/share): %s"):format(Shown(back)))
				local firstPad, falling, prev = nil, true, nil
				for _, row in ipairs(back) do
					if row.pitch == "1" then
						local pad = tonumber(row.pad) or 0
						firstPad = firstPad or pad
						if prev and pad > prev + 1e-6 then falling = false end
						prev = pad
					end
				end
				r:Verdict(firstPad and math.abs(firstPad - offPad) < 0.03 and falling and GetCVar(PAD) == "0.20",
					("back in: on at pad %s (off pad %.3f), only falling, ending at %s"):format(Text(firstPad), offPad,
					Text(GetCVar(PAD))))
				local _, answer = r:WaitFor("That was the Shoulder Cam pausing and coming back: did you slide up and "
					.. "down smoothly with the side offset, with no jump at the start or the end?",
					{ buttons = { "Smooth", "Jumped going out", "Jumped coming back", "Didn't see" } })
				r:Log("you saw: " .. Text(answer))
				r:Verdict(answer == "Smooth", "you saw it smooth (" .. Text(answer) .. ")")
			end },
			-- (One of our cameras pausing it eases the tilt out with the offset
			-- over the camera's time (the user, 2026-12-10: "when starting a cam
			-- the new vertical offset is not smooth"; the checkup of 20c59257 had
			-- it given back at once; only the death camera still does,
			-- drive.tilt.Cuts). The idle camera, as a player gets it:
			-- CineMode on, standing still past Stand still's delay (3 s for the
			-- step), its Cameras tick off. Run q292c played the run camera by
			-- hand instead: Run on its page isn't "one of ours" (PlayingCameraKey
			-- counts a trigger's only), so it never paused.)
			{ key = "camera", title = "Vertical offset 100%: the idle camera pauses it, the tilt eased out with the offset",
				proven = "shoulderpage q7ecd (2026-12-10, the per-frame pad): pass 3's checks all PASS, the pad 0.20 -> 0.208 "
					.. "in thousandths and back, you saw it Smooth",
				run = function(r)
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				if not (ns.ShoulderTilt and ns.ShoulderTilt.Cuts) then
					return r:Fail("no ns.ShoulderTilt.Cuts: the fix isn't in this build")
				end
				-- (Show again, the user 2026-12-10: "add a button to rerun the
				-- movement, sometimes I miss it". The whole camera start and end
				-- again, checked each time; 5 times at most.)
				for pass = 1, 5 do
					if pass > 1 then r:Log(("shown again (%d)"):format(pass)) end
					r:Set("shoulderCam", true)
					r:Set("shoulderCamAlways", true)
					r:Set("shoulderCamHeight", 1)
					r:Set("shoulderCamAllowAFK", false)
					r:Set("idleOrbitDelay", 3)
					-- (Stand still plays no camera to start with (Camera.lua's EVENTS): the
					-- idle one picked for the step, as a player picks it on its row. Run
					-- q8f2d left it at none and nothing came.)
					r:Set("eventStillCamera", "afk")
					if ns.CameraRowsChanged then ns.CameraRowsChanged() end
					WaitUnpaused(r)
					-- (Till the way in's done, 8 s at most: the step before left it off,
					-- and run q5c34's fixed 3 s caught it at pad 0.54, still easing in.)
					local inFrom = GetTime()
					repeat r:Sleep(0.25) until GetCVar(PAD) == "0.20" or GetTime() - inFrom > 8
					r:Log(("all the way in after %.1f s"):format(GetTime() - inFrom))
					local zoom = GetCameraZoom and GetCameraZoom() or 8
					local offPad = ns.ShoulderTilt.OffPad(zoom)
					r:Verdict(GetCVar(PITCH) == "1" and GetCVar(PAD) == "0.20" and Debug().paused == "no",
						("on at 100%%: tilt %s pad %s, paused %s"):format(Text(GetCVar(PITCH)), Text(GetCVar(PAD)),
						Text(Debug().paused)))
					r.def.cineMode = true
					-- (The kit keeps the standing-still timer fresh each second so no
					-- AFK camera starts in a test (TestKit.lua KeepCineOff): let go for
					-- this step, which wants it. Runs q8f2d, qaeda and qfd59 found it
					-- held under 1 s.)
					r.afkAllowed = true
					if not (ns.IsCineModeOn and ns.IsCineModeOn()) and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
					r:Log(("CineMode %s; Stand still's camera %s, runs the idle camera %s, it's off here %s"):format(
						Text(ns.IsCineModeOn and ns.IsCineModeOn()), Text(ns.TriggerSetting and ns.TriggerSetting("Still", "camera")),
						Text(ns.StillRunsAFK and ns.StillRunsAFK()),
						Text(ns.IsCameraOffHere and ns.IsCameraOffHere("idle"))))
					-- (The delay changed while the director may rest on a timer set from
					-- the old one: woken, as a settings change does, Director.lua.)
					if ns.DirectorSettingsChanged then ns.DirectorSettingsChanged() end
					-- Each frame till the idle camera's on and 1.5 s more (12 s at most).
					-- (On: the scene event's camera, "script:afk" in the dev copy, where
					-- ns.activeCam stays nil: offline probe 2026-12-10. And once a second,
					-- what holds the standing-still timer: runs q8f2d and qaeda never
					-- started it and said nothing of why.)
					local rows, from, camAt, said = {}, GetTime(), nil, -1
					while GetTime() - from < 12 and not (camAt and GetTime() - camAt > 1.5) do
						local t = GetTime() - from
						local event, camera = nil, nil
						if ns.ActiveEvent then event, camera = ns.ActiveEvent() end
						rows[#rows + 1] = { t = t, pitch = GetCVar(PITCH), pad = GetCVar(PAD), cam = camera,
							offset = tonumber(GetCVar(OFFSET)) or 0, share = ns.ShoulderBlendShare and ns.ShoulderBlendShare() or -1,
							zoom = GetCameraZoom and GetCameraZoom() or -1 }
						if not camAt and camera then camAt = GetTime() end
						if math.floor(t) > said then
							said = math.floor(t)
							local script = ns.PlayingCameraScript and ns.PlayingCameraScript()
							r:Log(("  %d s: still for %s (held by %s), event %s/%s, playing %s, activeCam %s, windows hold %s, "
								.. "moving %s, Shoulder Cam paused %s"):format(said,
								ns.stillSince and ("%.1f s"):format(GetTime() - ns.stillSince) or "none", Text(ns.stillPausedBy),
								Text(event), Text(camera), Text(script and script.id), Text(ns.activeCam),
								Text(ns.WindowPausesCams and ns.WindowPausesCams()), Text(ns.playerMoving), Text(Debug().paused)))
						end
						r:Sleep(0)
					end
					local reason = Debug().paused
					local start
					for i, row in ipairs(rows) do if row.cam then start = i break end end
					local window = {}
					for i = math.max(1, (start or 1) - 3), #rows do window[#window + 1] = rows[i] end
					r:Log(("pause reason %s, playing %s, the idle camera from %s s | (t:pitch/pad/offset/share/zoom): %s"):format(
						Text(reason), Text(ns.activeCam), start and ("%.2f"):format(rows[start].t) or "never", Shown(window)))
					if not start then
						if ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
						r.def.cineMode = nil
						return r:Fail("the idle camera never came on in 12 s (the line above says why it may not)")
					end
					r:Log("camera start, " .. Biggest(rows, start - 3, #rows))
					-- (Eased: the pad only rises while the tilt's on, in several steps,
					-- and it goes off, if it does in the window, only with the offset
					-- nearly out.)
					local offAt, offsetThen, rising, steps, prevPad = nil, nil, true, 0, nil
					for i = start, #rows do
						local row = rows[i]
						if row.pitch == "1" and not offAt then
							local pad = tonumber(row.pad) or 0
							if prevPad and pad < prevPad - 1e-6 then rising = false end
							if prevPad and pad > prevPad + 1e-6 then steps = steps + 1 end
							prevPad = pad
						end
						if row.pitch ~= "1" and not offAt then offAt, offsetThen = row.t - rows[start].t, row.offset end
					end
					r:Verdict(reason ~= "no" and not ns.ShoulderTilt.Cuts(reason), ("paused by our camera (%s), not one that cuts")
						:format(Text(reason)))
					-- (2 steps: the idle camera's own time is long, run q5c34 had the
					-- offset 87% in 1.5 s after it started, the pad 0.20 -> 0.22.)
					r:Verdict(rising and steps >= 2 and (not offAt or offAt > 0.35), ("the tilt eased out: the pad rose in %d "
						.. "steps to %s, off %s s after the camera"):format(steps, Text(prevPad),
						offAt and ("%.2f"):format(offAt) or "not yet"))
					r:Verdict(not offAt or math.abs(offsetThen or 1) < 0.3, ("off only with the offset nearly out (%s)")
						:format(Text(offsetThen)))
					-- (Thousandths since run qbef3's "small steps": the game keeps
					-- them as written, and the pad moves between hundredths.)
					local fine = nil
					for i = start, #rows do
						local text = rows[i].pad
						if type(text) == "string" and text:match("^%d%.%d%d%d$") then fine = text break end
					end
					r:Verdict(fine ~= nil, ("the pad read back in thousandths while easing (%s)"):format(Text(fine)))
					-- The camera ended: CineMode off (as the kit has it), the delay back.
					if ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
					r.def.cineMode = nil
					-- (The standing-still timer held fresh again, so a Show again
					-- starts the camera after its 3 s, not at once.)
					r.afkAllowed = nil
					if ns.StopCameraScript then ns.StopCameraScript() end
					r:Set("eventStillCamera", "none")
					r:Set("idleOrbitDelay", 120)
					if ns.CameraRowsChanged then ns.CameraRowsChanged() end
					local back = Record(r, (tonumber(ns.db.shoulderCamPauseTime) or 1.5) + 3)
					r:Log(("camera done (t:pitch/pad/offset/share/zoom): %s"):format(Shown(back)))
					r:Log("camera done, " .. Biggest(back))
					-- (A hundredth up is the pad's step, the zoom coming back as the
					-- camera ends: run qe773, 0.23 then 0.24 at the same share, then down.)
					local firstPad, falling, prev = nil, true, nil
					for _, row in ipairs(back) do
						if row.pitch == "1" then
							local pad = tonumber(row.pad) or 0
							firstPad = firstPad or pad
							if prev and pad > prev + 0.015 then falling = false end
							prev = pad
						end
					end
					-- (Not cut, so back in from where the ease out got to (the last pad
					-- with the camera on), not from the off pad: run q5c34, 0.22 then.)
					r:Verdict(firstPad and prevPad and math.abs(firstPad - prevPad) < 0.03 and falling and GetCVar(PAD) == "0.20",
						("the camera done: back in from pad %s (%s as it ended; off pad %.3f), only falling, ending at %s"):format(
						Text(firstPad), Text(prevPad), offPad, Text(GetCVar(PAD))))
					-- (Asked once CineMode's off, so the question shows. Show again
					-- replaces Didn't see: missed it, watch it once more.)
					-- (Start, during and end apart since 2026-12-10's jitter fixes: the
					-- user's "jumped as it started" (qc39d, q942a) and "a lot more
					-- jittery" with Vertical offset on.)
					local _, answer = r:WaitFor("That was the idle camera starting and ending: did you slide up and down "
						.. "smoothly with the side offset, as it started, while it played and as it ended?",
						{ buttons = { "Smooth", "Jumped as it started", "Jittery while it played", "Jumped as it ended",
							"Show again" } })
					r:Log("you saw: " .. Text(answer))
					if answer ~= "Show again" or pass == 5 then
						r:Verdict(answer == "Smooth", "you saw it smooth (" .. Text(answer) .. ")")
						break
					end
				end
			end },
			-- (2026-12-10, "the cameras feel a lot more jittery with Vertical
			-- offset on": in the Shoulder Cam sim (camall) our cameras' zoom,
			-- asked in steps 0.1 s apart, moved the tilt at once each time (rule
			-- forever.dynamicpitch.zoom-snap) and the pad, written each 0.2 s,
			-- glided back: a sawtooth on the way back. Now asked every frame in
			-- hundredths while the tilt's on (Core.lua ns.ZoomAsk), the pad
			-- written each frame as it eases, and kept at the tilt-off pad while
			-- paused. /sit's Vista camera, ended by walking (its zoom back): the
			-- one real action.)
			{ key = "vista", title = "Vertical offset 100%: /sit's Vista camera, walked out of: its zoom back each frame",
				proven = "shoulderpage q80c4 (2026-12-10): you saw it Smooth; the zoom back asked in all 218 frames, 0.09 at most, "
					.. "back to 4.97 from 4.97; its 'back in' check failed only on the 7 s window (pad 0.247 still falling), since waited for",
				needs = "on foot, out of a fight, room to sit", run = function(r)
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				if not (ns.ZoomAsk and ns.SmoothZoomOn) then return r:Fail("no ns.ZoomAsk: the fix isn't in this build") end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamHeight", 1)
				r:Set("eventSitCamera", "vista")
				r:Set("shoulderCamAllowVista", false)
				if ns.CameraRowsChanged then ns.CameraRowsChanged() end
				WaitUnpaused(r)
				local inFrom = GetTime()
				repeat r:Sleep(0.25) until GetCVar(PAD) == "0.20" or GetTime() - inFrom > 8
				local zoomBefore = Zoom()
				r.def.cineMode = true
				if not (ns.IsCineModeOn and ns.IsCineModeOn()) and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
				-- Rows each frame: the tilt, pad, offset, share, zoom, and whether
				-- the zoom's asked each frame (s) and our camera's on (c).
				local rows, from = {}, GetTime()
				-- (A row before each check: run q7ecd's Vista camera started in the
				-- frame /sit went, so the first check stopped it with no row taken.)
				local function Take(seconds, stop)
					local t0 = GetTime()
					repeat
						local _, camera = nil, nil
						if ns.ActiveEvent then _, camera = ns.ActiveEvent() end
						rows[#rows + 1] = { t = GetTime() - from, pitch = GetCVar(PITCH), pad = GetCVar(PAD),
							offset = tonumber(GetCVar(OFFSET)) or 0, share = ns.ShoulderBlendShare and ns.ShoulderBlendShare() or -1,
							zoom = Zoom(), cam = camera, smooth = ns.SmoothZoomOn() and true or false, paused = Debug().paused }
						if stop and stop() then return end
						r:Sleep(0)
					until GetTime() - t0 >= seconds
				end
				local function On() return Debug().paused ~= "no" end
				Take(0.3) -- (a few rows before the camera)
				local ok, err = pcall(DoEmote, "SIT")
				Take(3, On)
				if not On() then
					r:Log(("DoEmote from the step: %s %s; asked by a click"):format(Text(ok), Text(err)))
					r:Click("Click Sit: you sit down and the Vista camera starts. Then hands off till asked.",
						function() DoEmote("SIT") end, "Sit")
					Take(3, On)
				end
				local startAt = #rows
				for i, row in ipairs(rows) do
					if row.paused ~= "no" then startAt = i break end
				end
				if not On() then
					if ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
					r.def.cineMode = nil
					return r:Fail(("the Vista camera never paused the Shoulder Cam (paused %s, camera %s)"):format(
						Text(Debug().paused), Text(rows[#rows] and rows[#rows].cam)))
				end
				Take(5)
				local playedTo = #rows
				r:Log(("Vista on (paused %s, camera %s) | the start and while it played (t:pitch/pad/offset/share/zoom): %s")
					:format(Text(rows[startAt].paused), Text(rows[startAt].cam), Shown(rows)))
				r:Log("Vista start and while it played, " .. Biggest(rows, math.max(1, startAt - 3), playedTo))
				CountAsks(true)
				r:WaitFor("Walk forward one step (W), then stand still: the Vista camera ends and goes back.",
					{ events = { "PLAYER_STARTED_MOVING" } })
				local walkedAt = #rows + 1
				-- (Till the way back's done, 15 s at most: run q80c4's 7 s caught
				-- it at pad 0.247, still falling to 0.20 with the offset coming in.)
				Take(15, function() return GetCVar(PAD) == "0.20" and Debug().paused == "no" end)
				local counted = CountAsks(false)
				local back = {}
				for i = walkedAt, #rows do back[#back + 1] = rows[i] end
				local smoothRows, firstOn = 0, nil
				for i, row in ipairs(back) do
					if row.smooth then smoothRows = smoothRows + 1 end
					if row.pitch == "1" and not firstOn then firstOn = i end
				end
				r:Log(("the way back (t:pitch/pad/offset/share/zoom): %s"):format(Shown(back)))
				r:Log(("the way back: %s; the zoom asked each frame (tilt on) in %d of %d frames; %s"):format(
					Biggest(back), smoothRows, #back, counted))
				-- (Every frame's zoom, for the sim's replay: t:zoom.)
				local zline = {}
				for i, row in ipairs(back) do
					zline[#zline + 1] = ("%.3f:%.3f"):format(row.t, row.zoom)
					if #zline == 40 or i == #back then
						r:Log("  way back zoom frames (t:zoom) " .. table.concat(zline, " "))
						zline = {}
					end
				end
				if ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
				r.def.cineMode = nil
				r:Verdict(rows[startAt].paused ~= "no" and not ns.ShoulderTilt.Cuts(rows[startAt].paused),
					("paused by the Vista camera (%s), not one that cuts"):format(Text(rows[startAt].paused)))
				r:Verdict(Debug().paused == "no" and GetCVar(PITCH) == "1" and GetCVar(PAD) == "0.20",
					("back in after it: paused %s, tilt %s, pad %s"):format(Text(Debug().paused), Text(GetCVar(PITCH)),
					Text(GetCVar(PAD))))
				-- (Its zoom back: within 0.3 of where it started, and never short
				-- of it by a stalled ask (a hundredth that landed short).)
				r:Verdict(math.abs(Zoom() - zoomBefore) < 0.3, ("the zoom back where it was: %.2f (before %.2f)")
					:format(Zoom(), zoomBefore))
				r:Verdict(asks.n == 0 or asks.most <= 0.25, ("the zoom asked in small steps on the way back (%s)"):format(counted))
				local _, answer = r:WaitFor("That was the Vista camera starting, playing and going back as you walked: did "
					.. "you move smoothly up and down?", { buttons = { "Smooth", "Jumped as it started",
					"Jittery while it played", "Jittery going back", "Didn't see" } })
				r:Log("you saw: " .. Text(answer))
				r:Verdict(answer == "Smooth", "you saw it smooth (" .. Text(answer) .. ")")
			end },
			-- (The Shoulder Cam sim's open questions, 2026-12-10, at a still 8
			-- yards, Cinematic's writes held, your bubble read each frame: does
			-- the pad move you with the tilt off (the pause keeps it at the
			-- tilt-off pad now)? Does a pad written in the frame the tilt comes
			-- on glide from the one before (the sim's 40-76 px dip; C in the
			-- ledger)? Does the tilt add to the camera's own pitch? And do our
			-- zoom asks in hundredths a frame land in full (rule split-zoom-
			-- smooth: a single 0.05 came up 0.04)?)
			{ key = "tiltprobe", title = "the tilt's open questions: the pad with the tilt off, tilt and pad together, the pitch, hundredth zooms",
				proven = "shoulderpage q80c4 + qdaeb (2026-12-10): rules forever.dynamicpitch.pad-inert-tilt-off, "
					.. "tilt-and-pad-one-frame, follows-pitch, forever.camera.zoom-ask-fiftieths",
				run = function(r)
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamHeight", 0)
				r:Keep("cvar:chatBubbles", GetCVar("chatBubbles")) -- (yours back: putBack)
				SetCVar("chatBubbles", "1")
				WaitUnpaused(r)
				local zoom = Zoom()
				if math.abs(8 - zoom) > 0.1 then ns.CallCameraFunction(zoom < 8 and "CameraZoomOut" or "CameraZoomIn", math.abs(8 - zoom)) end
				r:Sleep(1.5)
				local offPad = ("%.3f"):format(ns.ShoulderTilt.OffPad(Zoom()))
				ns.shoulderTestHold = true
				r:Keep("hold", true)
				SetCVar(PITCH, "0")
				SetCVar(PAD, "0.4")
				r:Sleep(1)
				-- (Your bubble lasts about 12 s: run q80c4's faded before the last
				-- trace. Said again by a click when it's gone.)
				local said = 0
				local function Bubble(text)
					if BubbleSpot() then return true end
					said = said + 1
					r:Click(text or "Click Say again: your line faded. Then hands off.",
						function() SendLine("tilt probe") end, said == 1 and "Start" or "Say again")
					r:Sleep(0.6)
					return BubbleSpot() and true or false
				end
				if not Bubble("Click Start: it says a line in /say, then moves the camera on its own for about 20 seconds. "
					.. "Stand still, hands off.") then
					ns.shoulderTestHold = nil
					return r:Fail("no bubble of yours to read (chat bubbles on?)")
				end
				r:Log(("zoom %.2f, its tilt-off pad %s, cameraPitchMoveSpeed %s, cameraZoomSpeed %s"):format(Zoom(), offPad,
					Text(GetCVar("cameraPitchMoveSpeed")), Text(GetCVar("cameraZoomSpeed"))))
				local traced = {}
				if not r:Proven("q80c4: the pad with the tilt off moved you 0.000; the tilt on with the pad in one frame "
					.. "+0.042 in 0.31 s, the pad there first +0.038 in 0.31 s (rules pad-inert-tilt-off, tilt-and-pad-one-frame)") then
					-- 1. The pad with the tilt off.
					local a = Trace(r, "tilt off, pad 0.4 -> 0.2", function() SetCVar(PAD, "0.2") end)
					r:Log(("ANSWER the pad moves you with the tilt off: %s (%+.3f of half the screen)"):format(
						math.abs(a.total) > 0.01 and "YES" or "no", a.total))
					-- 2. The tilt on with the pad in the same frame, from 0.4.
					SetCVar(PAD, "0.4")
					r:Sleep(1.2)
					local b = Trace(r, "tilt on + pad " .. offPad .. " in one frame, from 0.4", function()
						SetCVar(PITCH, "1")
						SetCVar(PAD, offPad)
					end)
					-- 3. The same with the pad there first (the pause's kept pad).
					SetCVar(PITCH, "0")
					r:Sleep(1.2)
					Bubble()
					local c = Trace(r, "tilt on, the pad " .. offPad .. " there already", function() SetCVar(PITCH, "1") end)
					r:Log(("ANSWER a pad written with the tilt on glides from the one before: %s (from 0.4: %.3f the other way, "
						.. "%+.3f in all; pad there first: %.3f, %+.3f)"):format(b.against > math.max(0.01, c.against * 2) and "YES"
						or "no", b.against, b.total, c.against, c.total))
					traced[#traced + 1], traced[#traced + 2], traced[#traced + 3] = a, b, c
				end
				-- 4. The pitch: 0.5 s down, then back up, with the tilt on (pad 0.2) and off.
				local pitch = {}
				for _, tilt in ipairs({ "1", "0" }) do
					SetCVar(PITCH, tilt)
					SetCVar(PAD, "0.2")
					r:Sleep(0.8)
					Bubble()
					pitch[tilt] = Trace(r, "pitch down 0.5 s, tilt " .. tilt, function()
						ns.CallCameraFunction("MoveViewDownStart", 0.5)
						C_Timer.After(0.5, function() ns.CallCameraFunction("MoveViewDownStop") end)
					end, 1.5)
					ns.CallCameraFunction("MoveViewUpStart", 0.5)
					r:Sleep(0.5)
					ns.CallCameraFunction("MoveViewUpStop")
					r:Sleep(0.6)
					traced[#traced + 1] = pitch[tilt]
				end
				r:Log(("ANSWER the tilt adds to the camera's pitch: %s (moved %+.3f with the tilt on, %+.3f off)"):format(
					math.abs(pitch["1"].total - pitch["0"].total) > 0.02 and "YES" or "no", pitch["1"].total, pitch["0"].total))
				KIT_STOPS.heightzoom()
				r:Keep("hold", nil)
				ns.ApplyShoulderCam()
				-- 5. Zoom asks a frame: 50 x 0.02, 20 x 0.05, 100 x 0.01, 10 x 0.1 out, and back in alike.
				local landed = {}
				for _, each in ipairs({ { 0.02, 50 }, { 0.05, 20 }, { 0.01, 100 }, { 0.1, 10 } }) do
					for _, way in ipairs({ "CameraZoomOut", "CameraZoomIn" }) do
						local z0 = Zoom()
						for _ = 1, each[2] do
							ns.CallCameraFunction(way, each[1])
							r:Sleep(0)
						end
						r:Sleep(1.2)
						landed[#landed + 1] = ("%s %d x %.2f: %+.3f (want %+.2f)"):format(way == "CameraZoomOut" and "out" or "in",
							each[2], each[1], Zoom() - z0, (way == "CameraZoomOut" and 1 or -1) * each[1] * each[2])
					end
				end
				r:Log("ANSWER zoom asks a frame landed: " .. table.concat(landed, "; "))
				local enough, texts = true, {}
				for _, t in ipairs(traced) do
					enough = enough and t.frames > 20
					texts[#texts + 1] = t.text
				end
				r:Verdict(enough, "traced: " .. table.concat(texts, " | "))
			end },
			-- (2026-12-11, the Shoulder Cam sim's pitch term: run qdaeb measured one
			-- pitch move (0.5 s down at 8 yards, pad 0.2): +0.425 with the tilt on,
			-- -0.174 off, and with the tilt on 0.32 of it in the move's first frame.
			-- How it scales with the angle, the pad and the zoom, and whether every
			-- move's start snaps like that (a turn too, an eased start, a speed
			-- change mid-move: our cameras restart a move up to 20 times a second,
			-- Camera.lua MoveAxis) is what this step reads. Your bubble each frame,
			-- Cinematic's writes held, speeds set to 50 a second (yours back after).)
			{ key = "tiltpitch", title = "the tilt and the camera's pitch: angles, pads, zooms, a turn, eased starts",
				run = function(r)
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamHeight", 0)
				r:Keep("cvar:chatBubbles", GetCVar("chatBubbles")) -- (yours back: putBack)
				SetCVar("chatBubbles", "1")
				WaitUnpaused(r)
				local zoomWas = Zoom()
				local speedsWere = {}
				for _, name in ipairs({ "cameraPitchMoveSpeed", "cameraYawMoveSpeed" }) do
					speedsWere[name] = GetCVar(name)
					r:Keep("cvar:" .. name, speedsWere[name])
					SetCVar(name, "50")
				end
				r:Log(("zoom %.2f, speeds were pitch %s yaw %s, set 50"):format(zoomWas, Text(speedsWere.cameraPitchMoveSpeed),
					Text(speedsWere.cameraYawMoveSpeed)))
				ns.shoulderTestHold = true
				r:Keep("hold", true)
				local function ToZoom(want)
					local z = Zoom()
					if math.abs(want - z) > 0.1 then
						ns.CallCameraFunction(z < want and "CameraZoomOut" or "CameraZoomIn", math.abs(want - z))
					end
					r:Sleep(1.8)
					return Zoom()
				end
				-- Your bubble, said again by a click when it's gone or won't last the
				-- next need seconds (it lasts ~12 s: run q80c4; 10 kept as safe).
				local said, saidAt, lives = 0, nil, {}
				local function Fresh(need)
					local up = BubbleSpot() ~= nil
					if up and saidAt and GetTime() - saidAt + need <= 10 then return true end
					if not up and saidAt then lives[#lives + 1] = ("%.1f"):format(GetTime() - saidAt) end
					said = said + 1
					r:Click(said == 1 and "Click Start: it says a line in /say, then moves the camera on its own for about two "
						.. "minutes, asking you to click Say again now and then. Stand still, hands off the mouse."
						or "Click Say again: your line is fading. Then hands off.",
						function() SendLine("tilt pitch " .. said) end, said == 1 and "Start" or "Say again")
					r:Sleep(0.6)
					saidAt = GetTime() - 0.6
					return BubbleSpot() ~= nil
				end
				-- One move: a start (and a stop after secs) on its axis at 25 a second.
				local function Plain(start, stop, secs)
					return function()
						ns.CallCameraFunction(start, 0.5)
						C_Timer.After(secs, function() ns.CallCameraFunction(stop) end)
					end
				end
				-- Eased as our cameras do (Camera.lua MoveAxis): a sin^2 swell over
				-- secs, peak 25 a second, the start called again each 0.05 s.
				local function Eased(start, stop, secs)
					return function()
						local began = GetTime()
						local ticker
						ticker = C_Timer.NewTicker(0.05, function()
							local t = GetTime() - began
							if t >= secs then
								ticker:Cancel()
								ns.CallCameraFunction(stop)
								return
							end
							ns.CallCameraFunction(start, math.max(0.01, 0.5 * math.sin(math.pi * t / secs) ^ 2))
						end)
						ns.CallCameraFunction(start, 0.01)
					end
				end
				-- A speed change mid-move: 12.5 a second, then 25 from 0.25 s, no stop.
				local function Restart(start, stop)
					return function()
						ns.CallCameraFunction(start, 0.25)
						C_Timer.After(0.25, function() ns.CallCameraFunction(start, 0.5) end)
						C_Timer.After(0.5, function() ns.CallCameraFunction(stop) end)
					end
				end
				local D, U = { "MoveViewDownStart", "MoveViewDownStop" }, { "MoveViewUpStart", "MoveViewUpStop" }
				local L, R = { "MoveViewLeftStart", "MoveViewLeftStop" }, { "MoveViewRightStart", "MoveViewRightStop" }
				-- Each: label, the move, its trace's seconds. Each pair goes and comes back.
				local MOVES = {
					{ "down 3.75 deg", Plain(D[1], D[2], 0.15), 0.7 }, { "up 3.75 deg", Plain(U[1], U[2], 0.15), 0.7 },
					{ "down 12.5 deg", Plain(D[1], D[2], 0.5), 1.0 }, { "up 12.5 deg", Plain(U[1], U[2], 0.5), 1.0 },
					{ "down eased ~10 deg", Eased(D[1], D[2], 0.8), 1.3 }, { "up 10 deg", Plain(U[1], U[2], 0.4), 0.9 },
					{ "down 9.4 deg, speed changed", Restart(D[1], D[2]), 1.0 }, { "up 9.4 deg", Plain(U[1], U[2], 0.375), 0.9 },
					{ "turn left eased ~10 deg", Eased(L[1], L[2], 0.8), 1.3 }, { "turn right 10 deg", Plain(R[1], R[2], 0.4), 0.9 },
				}
				local MODES = { { "tilt off", "0", "0.2" }, { "pad 0.2", "1", "0.2" }, { "pad 0.4", "1", "0.4" } }
				local results, enough = {}, true
				local function One(zoomLabel, mode, move)
					if not Fresh(move[3] + 0.5) then return end
					-- (Run q89ff: you had to move mid-run, and a trace taken while you
					-- walked is your walk, not the tilt. Read each frame, marked, left out.)
					local walked = false
					local watch = C_Timer.NewTicker(0.05, function()
						if (GetUnitSpeed and (GetUnitSpeed("player") or 0) > 0) or (IsFalling and IsFalling()) then walked = true end
					end)
					local t = Trace(r, ("%s, %s: %s"):format(zoomLabel, mode[1], move[1]), move[2], move[3])
					watch:Cancel()
					if walked then
						r:Log("  MOVED: you moved during this one: left out")
						enough = false
						r:Sleep(0.4)
						return
					end
					-- (Cut short by the bubble going: not traced again, as the move went
					-- and the next one brings it back; counted, so the verdict says so.)
					local cut = t.lastAt < move[3] - 0.15
					if cut then r:Log(("  cut at %.2f s: the bubble went"):format(t.lastAt)) end
					enough = enough and t.frames > 20 and not cut
					local line = ("%s | %s | %s: total %+.3f, first frame %+.3f, biggest frame after %.3f, before %s"):format(
						zoomLabel, mode[1], move[1], t.total, t.snap, t.biggest, Text(t.before))
					results[#results + 1] = line
					r:Log("PITCH " .. line)
					r:Sleep(0.4)
				end
				-- First run qdaeb's own again (8 yards, pad 0.2, 12.5 down and back).
				local z8 = ("zoom %.2f"):format(ToZoom(8))
				SetCVar(PITCH, "1")
				SetCVar(PAD, "0.2")
				r:Sleep(0.8)
				One(z8, MODES[2], MOVES[3])
				One(z8, MODES[2], MOVES[4])
				for _, want in ipairs({ 5, 15 }) do
					local zl = ("zoom %.2f"):format(ToZoom(want))
					for _, mode in ipairs(MODES) do
						SetCVar(PITCH, mode[2])
						SetCVar(PAD, mode[3])
						r:Sleep(0.8)
						for _, move in ipairs(MOVES) do One(zl, mode, move) end
					end
				end
				KIT_STOPS.heightzoom()
				r:Keep("hold", nil)
				ToZoom(zoomWas)
				for name, was in pairs(speedsWere) do if was then SetCVar(name, was) end end
				ns.ApplyShoulderCam()
				r:Log(("bubble lasted (s): %s; said %d time(s)"):format(#lives > 0 and table.concat(lives, " ") or "-", said))
				r:Verdict(enough and #results == 2 + 2 * #MODES * #MOVES,
					("traced %d of %d moves, each over 20 frames: %s"):format(#results, 2 + 2 * #MODES * #MOVES, tostring(enough)))
			end },
			-- (2026-12-11, the Shoulder Cam sim's camall: the Hearthstone's Tele
			-- camera with Vertical offset on, its zoom asked a fiftieth a frame
			-- with the zoom speed 1.3x the path's + 0.3, landed each fiftieth in a
			-- frame and stood still between: a 1.4 px 25 Hz stair as it slowed.
			-- A try, the speed at the path's own so the camera glides through them,
			-- ran as run qafb4: GetCameraZoom still moved whole fiftieths in one
			-- frame at 0.3-0.6 yd/s (26% still frames), so it was taken out. Not
			-- known: whether that's the camera or GetCameraZoom showing the goal.
			-- Played by hand, hands off, from 8 yards: the zoom each frame, how
			-- often it stands still while the path still moves, and your eye.)
			{ key = "telezoom", title = "Vertical offset 100%: the Tele camera's zoom in glides, no stair as it slows",
				run = function(r)
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				if not (ns.PlayCameraScript and ns.SmoothZoomOn) then return r:Fail("no ns.PlayCameraScript / ns.SmoothZoomOn") end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamHeight", 1)
				r:Set("teleZoom", true)
				r:Set("teleZoomClose", 4)
				WaitUnpaused(r)
				local zoom = Zoom()
				if math.abs(8 - zoom) > 0.1 then ns.CallCameraFunction(zoom < 8 and "CameraZoomOut" or "CameraZoomIn", math.abs(8 - zoom)) end
				local inFrom = GetTime()
				repeat r:Sleep(0.25) until (GetCVar(PAD) == "0.20" and Debug().paused == "no") or GetTime() - inFrom > 8
				r:Sleep(1)
				-- (The script itself, as our cameras get it: run q21da passed its
				-- name, "script:tele", and PlayCameraScript's Start indexed nil.)
				local tele = ns.CameraScriptToPlay and ns.CameraScriptToPlay("tele")
				if not tele then return r:Fail("no Tele camera script (ns.CameraScriptToPlay)") end
				local played, why = ns.PlayCameraScript(tele)
				if not played then return r:Fail("the Tele camera didn't play: " .. Text(why)) end
				local rows, from = {}, GetTime()
				repeat
					rows[#rows + 1] = { GetTime() - from, Zoom(), tonumber(GetCVar("cameraZoomSpeed")) or -1,
						ns.SmoothZoomOn() and 1 or 0, GetCVar(PITCH) }
					r:Sleep(0)
				until GetTime() - from >= 10.5
				-- (Its end: stopped as you'd end it, the camera's way back.)
				if ns.StopCameraScript then ns.StopCameraScript() end
				local line = {}
				for i, row in ipairs(rows) do
					line[#line + 1] = ("%.3f:%.3f/%.2f/%d/%s"):format(row[1], row[2], row[3], row[4], row[5])
					if #line == 30 or i == #rows then
						r:Log("  tele frames (t:zoom/zoom speed/asked a frame/tilt) " .. table.concat(line, " "))
						line = {}
					end
				end
				-- From 3 s to its end (the zoom slowing, the sim's stair): frames the
				-- camera stood still between two that moved, with the tilt on and asks a frame.
				local stood, moving, biggest = 0, 0, 0
				for i = 2, #rows - 1 do
					local a, b, c = rows[i - 1], rows[i], rows[i + 1]
					if b[1] >= 3 and b[4] == 1 and b[5] == "1" then
						local d = math.abs(b[2] - a[2])
						biggest = math.max(biggest, d)
						if d < 0.001 and math.abs(c[2] - b[2]) >= 0.001 and i > 2 and math.abs(a[2] - rows[i - 2][2]) >= 0.001 then
							stood = stood + 1
						elseif d >= 0.001 then
							moving = moving + 1
						end
					end
				end
				r:Log(("ANSWER the Tele zoom from 3 s, tilt on: moved in %d frames, stood still between moves in %d, "
					.. "biggest frame %.3f yd, ended at %.2f"):format(moving, stood, biggest, rows[#rows][2]))
				-- (The sim's stand-in, played the same way: 49% still before the fix,
				-- 9% with it; 25% between them.)
				r:Verdict(moving > 20 and stood <= (moving + stood) * 0.25,
					("the zoom glides as it slows: still between moves in %d of %d frames (25%% allowed; the sim: 49%% "
					.. "before the fix, 9%% with it)"):format(stood, moving + stood))
				r:Sleep(2)
				local _, said = r:WaitFor("That was the Tele camera's zoom in, with Vertical offset on: did you slide "
					.. "smoothly, or jitter or step as it slowed?", { buttons = { "Smooth", "Jittery as it slowed", "Show again" } })
				if said == "Show again" then
					-- (Run qafb4: "nothing happened this time", and nothing logged why.
					-- From 8 yards again, as the first play, and what it says.)
					local z = Zoom()
					if math.abs(8 - z) > 0.1 then ns.CallCameraFunction(z < 8 and "CameraZoomOut" or "CameraZoomIn", math.abs(8 - z)) end
					r:Sleep(2)
					local again, whyNot = ns.PlayCameraScript(ns.CameraScriptToPlay("tele"))
					r:Log(("Show again: played %s (%s), zoom %.2f, playing now %s"):format(Text(again), Text(whyNot), Zoom(),
						Text(ns.PlayingCameraScript and ns.PlayingCameraScript())))
					r:Sleep(10.5)
					if ns.StopCameraScript then ns.StopCameraScript() end
					r:Sleep(2)
					_, said = r:WaitFor("And this time?", { buttons = { "Smooth", "Jittery as it slowed" } })
				end
				r:Log("you saw: " .. Text(said))
				r:Verdict(said == "Smooth", ("you saw it smooth (%s)"):format(Text(said)))
			end },
			-- (2026-12-11, run qafb4: with cameraZoomSpeed held at 0.3-0.6,
			-- GetCameraZoom still moved each 0.02 ask in one frame. Is that the
			-- camera landing it at once, or GetCameraZoom showing the goal while
			-- the camera glides? Your bubble's height (the camera's own place:
			-- the tilt OFF here, so the tilt's snap to the goal, rule zoom-snap,
			-- isn't in it) and GetCameraZoom each frame, at 5-6 yards where 0.1
			-- yd is ~4 px: one 1.0 ask and ten 0.1 asks 0.2 s apart, each at
			-- zoom speed 0.5 and 20. Hands off but one click to say the line.)
			-- (2026-12-17, Tools/wheel-zoom-plan.md: the Wheel Zoom tab. Its tab and
			-- settings on screen, scripted notches as the wheel's key sends them
			-- (each notch's yards, the glide's time, a fast scroll's extra, the
			-- other way mid-glide, Glide 0), then your own scroll, then the tab
			-- off. Offline: Tools/offline/wheelzoom.lua.)
			{ key = "wheeltab", title = "the Wheel Zoom tab: each notch's yards, the glide, a fast scroll, your own scroll",
				run = function(r)
				local TAB = ns.WHEEL_ZOOM_TAB_KEY
				if not (TAB and ns.WantWheelZoom and ns.SmoothZoomClick) then return r:Fail("no Wheel Zoom in this build") end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamHeight", 0)
				r:Set(TAB, true)
				r:Set("wheelZoomStep", 1)
				r:Set("wheelZoomGlide", 0.15)
				r:Set("wheelZoomFast", true)
				r:Set("wheelZoomFastStep", 2)
				ns.ApplyShoulderCam()
				WaitUnpaused(r)
				ns.ApplyShoulderCam()
				local keys = { GetBindingKey("CAMERAZOOMIN") }
				local wheelKey
				for _, key in ipairs(keys) do if key:find("MOUSEWHEEL", 1, true) then wheelKey = key end end
				local armed, _, _, _, _, wheel = ns.SmoothZoomState()
				r:Log(("zoom in keys: %s; Cinematic's keys %s, Wheel Zoom %s"):format(table.concat(keys, ", "), Text(armed), Text(wheel)))
				if not wheelKey then return r:Skip("no mouse wheel bound to Zoom In here: nothing for it to take") end
				r:Verdict(armed == "wheel" and wheel == true and GetBindingAction(wheelKey, true) == "CLICK CinematicZoomKeyIn:LeftButton",
					("tab on: your wheel (%s) goes to Wheel Zoom (binds to %s)"):format(wheelKey, Text(GetBindingAction(wheelKey, true))))
				-- The tab on screen.
				local page, host = Open(r, ns.controlsPage and ns.controlsPage.WHEEL_ZOOM_TAB or 4, true)
				if not page then return end
				local panel = SettingsPanel or UIParent
				local wzt = ns.wheelZoomTab
				-- (Extra under its line, Camera speed under + More.)
				wzt.P.moreOpen = true
				wzt.P.Open(wzt.fast:GetParent(), true)
				r:Sleep(0.2)
				local shown, clear, hit = 0, 0, {}
				for _, key in ipairs({ "wheelZoomStep", "wheelZoomGlide", "wheelZoomRate", "wheelZoomFast", "wheelZoomFastStep" }) do
					local control = Find(host, key)
					if control and control:IsVisible() then
						shown = shown + 1
						local hits = r:Overlaps(control, panel)
						if #hits == 0 then clear = clear + 1 else hit[#hit + 1] = key .. ": " .. table.concat(hits, ", ") end
					end
				end
				r:Verdict(shown == 5 and clear == 5, ("Wheel Zoom tab: %d of 5 settings shown, %d with nothing over them %s")
					:format(shown, clear, table.concat(hit, " | ")))
				-- (2026-12-18, the user: every slider reaches Off at 0, and goes higher. The
				-- real sliders' own ranges and what their words say at the least and top.)
				local tops = { wheelZoomStep = 10, wheelZoomGlide = 1, wheelZoomRate = 5, wheelZoomFastStep = 10 }
				for _, key in ipairs({ "wheelZoomStep", "wheelZoomGlide", "wheelZoomRate", "wheelZoomFastStep" }) do
					local control = Find(host, key)
					local lo, hi
					if control then lo, hi = control:GetMinMaxValues() end
					local was = ns.db[key]
					ns.db[key] = 0
					if control then control:Refresh() end
					local zero = control and control.title and control.title:GetText() or ""
					ns.db[key] = tops[key]
					if control then control:Refresh() end
					local top = control and control.title and control.title:GetText() or ""
					ns.db[key] = was
					if control then control:Refresh() end
					r:Verdict(lo == 0 and hi == tops[key] and zero:find(ns.L["Off"], 1, true) ~= nil and top:find(ns.L["Off"], 1, true) == nil,
						("%s: slider runs %s to %s (want 0 to %s), at 0 it reads %s, at the top %s"):format(key, Text(lo), Text(hi),
						tops[key], Text(zero), Text(top)))
				end
				-- (The wheel over the picture: the picture zooms, the camera doesn't.)
				wzt.picture.Stop()
				r:Sleep(0.8)
				local cameraWas, pictureWas = Zoom(), wzt.zoom.yards
				wzt.picture:GetScript("OnMouseWheel")(wzt.picture, -1)
				r:Sleep(0.8)
				r:Verdict(math.abs(Zoom() - cameraWas) < 0.05 and wzt.zoom.yards - pictureWas > 0.8,
					("a notch over the picture: the picture %.1f -> %.1f yd, the camera still (%.2f -> %.2f)"):format(pictureWas,
					wzt.zoom.yards, cameraWas, Zoom()))
				r:Shot("Wheel Zoom tab, all of it open", { behind = panel })
				ns.TestKit.CloseSettings()
				-- Scripted notches (as the wheel's key sends them), from 12 yards.
				local function To(yards)
					local z = Zoom()
					if math.abs(yards - z) > 0.05 then
						ns.CallCameraFunction(z < yards and "CameraZoomOut" or "CameraZoomIn", math.abs(yards - z))
					end
					r:Sleep(1.5)
				end
				-- Notches now, then frames till the zoom's still for 0.4 s: yards moved (out +), seconds to its last change.
				local function Measure(label, names, gap)
					To(12)
					local from, began = Zoom(), GetTime()
					for i, name in ipairs(names) do
						if i > 1 and gap then r:Sleep(gap) end
						ns.SmoothZoomClick(name)
					end
					local last, lastAt = Zoom(), GetTime()
					while GetTime() - lastAt < 0.4 and GetTime() - began < 5 do
						r:Sleep(0)
						if math.abs(Zoom() - last) > 1e-4 then last, lastAt = Zoom(), GetTime() end
					end
					local moved, took = Zoom() - from, lastAt - began
					r:Log(("%s: %.2f -> %.2f, moved %+.2f in %.3f s"):format(label, from, Zoom(), moved, took))
					return moved, took
				end
				local moved, took = Measure("one notch in", { "CameraZoomIn" })
				r:Verdict(math.abs(moved + 1) < 0.1 and took < 0.4,
					("one notch: 1 yard in (%+.2f), glided in %.2f s (Glide 0.15; want under 0.4)"):format(moved, took))
				moved = Measure("three notches at once", { "CameraZoomIn", "CameraZoomIn", "CameraZoomIn" })
				r:Verdict(math.abs(moved + 7) < 0.2, ("a fast scroll, 3 notches at once: 1 + 3 + 3 = 7 yards in (%+.2f)"):format(moved))
				-- (B89, 2026-12-17: the extra goes by the time between notches, 0.25 s,
				-- not by what's left to glide.)
				moved = Measure("2 notches 0.1 s apart", { "CameraZoomIn", "CameraZoomIn" }, 0.1)
				r:Verdict(math.abs(moved + 4) < 0.2, ("2 notches 0.1 s apart: 1 + 3 = 4 yards in (%+.2f)"):format(moved))
				moved = Measure("2 notches 0.2 s apart", { "CameraZoomIn", "CameraZoomIn" }, 0.2)
				r:Verdict(math.abs(moved + 4) < 0.2, ("2 notches 0.2 s apart (the glide long done, as a normal scroll): 1 + 3 = 4 yards in (%+.2f)"):format(moved))
				moved = Measure("2 notches 0.4 s apart", { "CameraZoomIn", "CameraZoomIn" }, 0.4)
				r:Verdict(math.abs(moved + 2) < 0.2, ("2 notches 0.4 s apart: slow, 2 yards, no extra (%+.2f)"):format(moved))
				r:Set("wheelZoomStep", 0.5)
				moved = Measure("Each notch 0.5", { "CameraZoomOut" })
				r:Verdict(math.abs(moved - 0.5) < 0.08, ("Each notch 0.5: half a yard out (%+.2f)"):format(moved))
				r:Set("wheelZoomStep", 0)
				moved = Measure("Each notch Off", { "CameraZoomOut" })
				r:Verdict(math.abs(moved - 1) < 0.1, ("Each notch Off: the game's own 1 yard out (%+.2f)"):format(moved))
				r:Set("wheelZoomStep", 1)
				moved = Measure("in, then out 0.05 s later", { "CameraZoomIn", "CameraZoomOut" }, 0.05)
				r:Verdict(moved > 0.3 and moved < 1.05,
					("the other way mid-glide: the rest of the in dropped, then 1 yard out (%+.2f in all; want +0.3 to +1)"):format(moved))
				r:Set("wheelZoomGlide", 0)
				moved = Measure("Glide 0", { "CameraZoomIn" })
				r:Verdict(math.abs(moved + 1) < 0.1, ("Glide 0: 1 yard in, the game's own zoom (%+.2f)"):format(moved))
				moved = Measure("Glide 0, 2 notches 0.1 s apart", { "CameraZoomIn", "CameraZoomIn" }, 0.1)
				r:Verdict(math.abs(moved + 4) < 0.2, ("Glide 0, 2 notches 0.1 s apart: the extra shows too, 4 yards in (%+.2f; B89 never did)"):format(moved))
				r:Set("wheelZoomGlide", 0.15)
				-- Camera speed (2026-12-18, B89): the game's camera rate held around
				-- your scroll, yours back after. (How much sooner the camera arrives at
				-- 3 is the wheelspeed step's, runs q0612, qbb01, qa299.)
				local rateWas = GetCVar("cameraDistanceRateMult")
				if rateWas == nil then
					r:Log("Camera speed: no cameraDistanceRateMult on this client, skipped")
				else
					r:Keep("cvar:cameraDistanceRateMult", rateWas)
					SetCVar("cameraDistanceRateMult", "1")
					r:Set("wheelZoomRate", 1)
					To(12)
					ns.SmoothZoomClick("CameraZoomIn")
					r:Sleep(0.3)
					r:Verdict(tonumber(GetCVar("cameraDistanceRateMult")) == 1,
						("Camera speed 1: the rate left alone after a notch (%s)"):format(Text(GetCVar("cameraDistanceRateMult"))))
					r:Set("wheelZoomRate", 3)
					To(12)
					ns.SmoothZoomClick("CameraZoomIn")
					r:Sleep(0.1)
					local during = tonumber(GetCVar("cameraDistanceRateMult"))
					r:Sleep(1.2)
					local after = tonumber(GetCVar("cameraDistanceRateMult"))
					r:Verdict(during == 3 and after == 1,
						("Camera speed 3: the rate is 3 as the notch glides (%s), yours (1) back 1.3 s after (%s)")
						:format(Text(during), Text(after)))
					local held = ns.db.heldSpeeds and ns.db.heldSpeeds.cameraDistanceRateMult
					r:Verdict(held == nil, ("...and nothing left held (%s)"):format(Text(held)))
					r:Set("wheelZoomRate", 1)
				end
				-- Your own scroll, through the binding (the one real action): every
				-- click's time, the yards that should have come (Each notch, plus the
				-- extra when it came under 0.25 s after the last one the same way), and
				-- the yards that did. B89's feel check, 2026-12-17.
				To(14)
				local clicks = {}
				local inButton, outButton = _G.CinematicZoomKeyIn, _G.CinematicZoomKeyOut
				local hooked = ns.wheelFeelClicks == nil
				ns.wheelFeelClicks = clicks
				if hooked then
					if inButton then inButton:HookScript("OnClick", function() local c = ns.wheelFeelClicks if c then c[#c + 1] = { GetTime(), true } end end) end
					if outButton then outButton:HookScript("OnClick", function() local c = ns.wheelFeelClicks if c then c[#c + 1] = { GetTime(), false } end end) end
				end
				local zoomWas, asked = Zoom(), GetTime()
				r:WaitFor("Scroll your mouse wheel IN about 4 notches, quickly, as you normally zoom. Then wait.", { seconds = 25, check = function()
					local now, last = GetTime(), clicks[#clicks]
					return now - asked > 25 or (last ~= nil and now - last[1] > 1.2 and select(3, ns.SmoothZoomState()) == 0)
				end })
				r:Sleep(0.5)
				local went, want, quick, prev = zoomWas - Zoom(), 0, 0, nil
				local gaps = {}
				for i, c in ipairs(clicks) do
					local extra = prev and prev[2] == c[2] and c[1] - prev[1] < 0.25
					if extra then quick = quick + 1 end
					if prev then gaps[#gaps + 1] = ("%.0f"):format((c[1] - prev[1]) * 1000) end
					want = want + (c[2] and 1 or -1) * (1 + (extra and 2 or 0))
					prev = c
					if i > 12 then break end
				end
				want = math.min(want, zoomWas) -- (never in past 0)
				r:Log(("your scroll: %d notches, gaps in ms: %s; %d within 0.25 s"):format(#clicks, table.concat(gaps, " "), quick))
				r:Verdict(#clicks > 0 and math.abs(went - want) < 0.4 and select(3, ns.SmoothZoomState()) == 0,
					("your scroll through Wheel Zoom: %d notches, %d of them quick, %.2f -> %.2f yards (went %.2f in, wanted %.2f)")
					:format(#clicks, quick, zoomWas, Zoom(), went, want))
				-- The tab off: the game's wheel.
				r:Set(TAB, false)
				ns.ApplyShoulderCam()
				armed, _, _, _, _, wheel = ns.SmoothZoomState()
				r:Verdict(not armed and not wheel and GetBindingAction(wheelKey, true) == "CAMERAZOOMIN",
					("tab off: your wheel is the game's zoom again (%s, binds to %s)"):format(Text(armed),
					Text(GetBindingAction(wheelKey, true))))
				To(12)
			end },
			-- (2026-12-22, a player: "Mounting up turns the scroll speed off", and Camera
			-- speed in 0.1 steps (1.2x, 1.3x). Cause read in the code: Wheel Zoom follows the
			-- Shoulder Cam's pause (ApplyShoulderCam: WantWheelZoom(not paused ...)), and a
			-- row still on "not mounted" pauses it on a mount. Here the pause is made by the
			-- row (Always off, a rule with nothing ticked: the same "show in" pause a mount
			-- gives), no mount needed. Nothing to do by hand.)
			{ key = "wheelpause", title = "Wheel Zoom and Camera speed stay on while the Shoulder Cam is paused (a mount), speed steps of 0.1",
				run = function(r)
				local TAB = ns.WHEEL_ZOOM_TAB_KEY
				if not (TAB and ns.WantWheelZoom and ns.SmoothZoomClick and ns.SmoothZoomState) then return r:Fail("no Wheel Zoom in this build") end
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				-- (Runs q876d, q9a81, qa990: the kit leaves CineMode off, ns.Setting("shoulderCam")
				-- is false outside it (applied false), so ApplyShoulderCam took the Wheel Zoom off:
				-- not our bug, a test one. The player plays in CineMode: on, as the other steps.)
				r.cineAllowed = true
				if ns.IsCineModeOn and not ns.IsCineModeOn() and Cinematic_ToggleCineMode then
					pcall(Cinematic_ToggleCineMode)
					r:Sleep(0.8)
				end
				r:Log(("CineMode on: %s"):format(Text(ns.IsCineModeOn and ns.IsCineModeOn())))
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamHeight", 0)
				r:Set(TAB, true)
				r:Set("wheelZoomStep", 1)
				r:Set("wheelZoomGlide", 0.15)
				r:Set("wheelZoomRate", 1.2)
				r:Set("wheelZoomAction", false) -- (q6e24: the rate read 4, the Action card's speed: the Smooth card's here)
				ns.db.frameRules = ns.db.frameRules or {}
				r:Keep("rule:" .. SHOULDER_ROW, ns.db.frameRules[SHOULDER_ROW])
				ns.ApplyShoulderCam()
				WaitUnpaused(r)
				ns.ApplyShoulderCam()
				local wheel
				-- (Run q876d: wheel false here although nothing was paused. Everything that
				-- can hold ApplyShoulderCam's wheel line back, read.)
				r:Log(("why: paused %s, shoulderTestHold %s, noticed %s, tab %s, shoulderCam %s, always %s, zoomBypass %s, DialogueUI %s"):format(
					Text(Debug().paused), Text(ns.shoulderTestHold), Text(ns.db.shoulderCamNoticed), Text(ns.db[TAB]),
					Text(ns.db.shoulderCam), Text(ns.db.shoulderCamAlways), Text(ns.zoomBypass),
					Text(ns.DialogueUICameraOn and ns.DialogueUICameraOn())))
				-- (Second look, q9a81: all those read plain and it was still false. Set it by hand
				-- and watch whether a poll takes it back, and whether the line even runs.)
				local probe = {}
				ns.WantWheelZoom(true)
				probe[#probe + 1] = select(6, ns.SmoothZoomState())
				r:Sleep(0.6)
				probe[#probe + 1] = select(6, ns.SmoothZoomState())
				ns.ApplyShoulderCam()
				probe[#probe + 1] = select(6, ns.SmoothZoomState())
				r:Log(("wheel by hand: set %s, 0.6 s on %s, after an Apply %s; applied %s, ShoulderOn paused %s"):format(
					Text(probe[1]), Text(probe[2]), Text(probe[3]), Text(Debug().applied), Text(Debug().paused)))
				ns.WantWheelZoom(false)
				ns.ApplyShoulderCam()
				wheel = select(6, ns.SmoothZoomState())
				r:Verdict(wheel == true, ("not paused: Wheel Zoom is on (%s)"):format(Text(wheel)))
				-- Camera speed 1.2 in 0.1 steps: the slider's step and what it reads.
				local page, host = Open(r, ns.controlsPage and ns.controlsPage.WHEEL_ZOOM_TAB or 4, true)
				if not page then return end
				local control = Find(host, "wheelZoomRate")
				local step = control and control.GetValueStep and control:GetValueStep()
				local was = ns.db.wheelZoomRate
				ns.db.wheelZoomRate = 1.2
				if control then control:Refresh() end
				local words = control and control.title and control.title:GetText() or ""
				ns.db.wheelZoomRate = was
				if control then control:Refresh() end
				r:Verdict(step ~= nil and step <= 0.1001 and words:find("1.2", 1, true) ~= nil and words:find(ns.L["Off"], 1, true) == nil,
					("Camera speed slider: step %s (want 0.1), at 1.2 it reads %s"):format(Text(step), Text(words)))
				ns.TestKit.CloseSettings()
				-- A notch at 1.2 while not paused: the rate is held at 1.2, yours back after.
				local rateWas = GetCVar("cameraDistanceRateMult")
				if rateWas == nil then return r:Skip("no cameraDistanceRateMult on this client") end
				r:Keep("cvar:cameraDistanceRateMult", rateWas)
				SetCVar("cameraDistanceRateMult", "1")
				local function NotchRate()
					local z = Zoom()
					if z < 6 then ns.CallCameraFunction("CameraZoomOut", 12 - z) r:Sleep(1.5) end
					ns.SmoothZoomClick("CameraZoomIn")
					r:Sleep(0.1)
					local during = tonumber(GetCVar("cameraDistanceRateMult"))
					r:Sleep(1.3)
					return during, tonumber(GetCVar("cameraDistanceRateMult"))
				end
				local during, after = NotchRate()
				r:Verdict(during ~= nil and math.abs(during - 1.2) < 0.01 and after == 1,
					("not paused, Camera speed 1.2: the rate is 1.2 during the notch (%s), yours (1) back after (%s)"):format(Text(during), Text(after)))
				-- Paused by the row, as a mount does it under the old rule.
				ns.db.frameRules[SHOULDER_ROW] = ""
				r:Set("shoulderCamAlways", false)
				ns.ApplyShoulderCam()
				r:Sleep(0.6)
				ns.ApplyShoulderCam()
				local paused = Debug().paused
				_, _, _, _, _, wheel = ns.SmoothZoomState()
				r:Verdict(paused == "show in", ("the Shoulder Cam is paused by its row (%s)"):format(Text(paused)))
				r:Verdict(wheel == true, ("PAUSED: Wheel Zoom still on (%s; before the fix it went off with the pause)"):format(Text(wheel)))
				during, after = NotchRate()
				r:Verdict(during ~= nil and math.abs(during - 1.2) < 0.01 and after == 1,
					("PAUSED: Camera speed 1.2 still works, rate during the notch %s, after %s"):format(Text(during), Text(after)))
				-- Put back.
				r:Set("shoulderCamAlways", true)
				ns.db.frameRules[SHOULDER_ROW] = nil
				ns.ApplyShoulderCam()
			end },
			-- (2026-12-22, the Controls page: Turning, Mouse Look and Wheel Zoom run with the
			-- Shoulder Cam OFF, CineMode on as the player plays. Wheel: armed, a notch at 1.2 holds
			-- the rate; how it glides is only logged (WantSmoothZoom's tilt gate: not known).
			-- Mouse Look: not blocked. Turning: the enemy turn's CVar on with no offset written,
			-- and given back when its tab goes off. Settings and CVars put back.)
			{ key = "controlsalone", title = "Controls with the Shoulder Cam off: Wheel Zoom, Mouse Look and Turning still run",
				run = function(r)
				local TAB, TURN = ns.WHEEL_ZOOM_TAB_KEY, ns.TURNING_TAB_KEY
				if not (TAB and TURN and ns.WantWheelZoom and ns.SmoothZoomClick and ns.SmoothZoomState and ns.WheelZoomWanted) then
					return r:Fail("no Controls page code in this build")
				end
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				r.cineAllowed = true
				if ns.IsCineModeOn and not ns.IsCineModeOn() and Cinematic_ToggleCineMode then
					pcall(Cinematic_ToggleCineMode)
					r:Sleep(0.8)
				end
				r:Set("shoulderCam", false)
				r:Set("cameraControls", true)
				r:Set("shoulderCamNoticed", true)
				r:Set(TAB, true)
				r:Set(TURN, true)
				r:Set("wheelZoomStep", 1)
				r:Set("wheelZoomGlide", 0.15)
				r:Set("wheelZoomRate", 1.2)
				r:Set("wheelZoomAction", false)
				r:Set("shoulderCamTargetTurn", true)
				r:Set("shoulderCamTalkTurn", false)
				r:Keep("cvar:test_cameraTargetFocusEnemyEnable", GetCVar("test_cameraTargetFocusEnemyEnable"))
				r:Keep("cvar:test_cameraOverShoulder", GetCVar("test_cameraOverShoulder"))
				local shoulderWas = GetCVar("test_cameraOverShoulder")
				ns.ApplyShoulderCam()
				r:Sleep(0.6)
				ns.ApplyShoulderCam()
				-- Wheel.
				local wheel = select(6, ns.SmoothZoomState())
				r:Verdict(wheel == true, ("Shoulder Cam off: Wheel Zoom armed (%s, wanted %s)"):format(Text(wheel), Text(ns.WheelZoomWanted())))
				local rateWas = GetCVar("cameraDistanceRateMult")
				if rateWas ~= nil then
					r:Keep("cvar:cameraDistanceRateMult", rateWas)
					SetCVar("cameraDistanceRateMult", "1")
					local z = Zoom()
					if z < 6 then ns.CallCameraFunction("CameraZoomOut", 12 - z) r:Sleep(1.5) end
					local from = Zoom()
					ns.SmoothZoomClick("CameraZoomIn")
					r:Sleep(0.1)
					local during = tonumber(GetCVar("cameraDistanceRateMult"))
					local samples = {}
					for _ = 1, 8 do
						r:Sleep(0.1)
						samples[#samples + 1] = ("%.2f"):format(Zoom())
					end
					r:Sleep(0.6)
					r:Verdict(during ~= nil and math.abs(during - 1.2) < 0.01 and tonumber(GetCVar("cameraDistanceRateMult")) == 1,
						("Shoulder Cam off, Camera speed 1.2: rate %s during the notch, yours back after"):format(Text(during)))
					r:Log(("glide with the Shoulder Cam off (Glide 0.15): zoom from %.2f, every 0.1 s: %s; then %.2f"):format(
						from, table.concat(samples, " "), Zoom()))
				end
				-- Mouse Look.
				local blocked = ns.MouseLookBlocked and ns.MouseLookBlocked()
				r:Verdict(blocked == nil or blocked == false, ("Shoulder Cam off: Mouse Look not blocked (%s)"):format(Text(blocked)))
				-- Turning.
				local d = Debug()
				r:Verdict(d.turnAlone == true and GetCVar("test_cameraTargetFocusEnemyEnable") == "1",
					("Shoulder Cam off: the enemy turn runs on its own (turnAlone %s, enable %s)"):format(
						Text(d.turnAlone), Text(GetCVar("test_cameraTargetFocusEnemyEnable"))))
				-- (run qcbfe: the offset read 1.70 before the Shoulder Cam went off, then 0, the game's own, as it
				-- gave it back: a test mistake; no offset written is 0 here.)
				r:Verdict(tonumber(GetCVar("test_cameraOverShoulder")) == 0,
					("...and no offset written (%s; %s before it went off)"):format(Text(GetCVar("test_cameraOverShoulder")), Text(shoulderWas)))
				r:Set(TURN, false)
				ns.ApplyShoulderCam()
				r:Sleep(0.6)
				r:Verdict(Debug().turnAlone ~= true, ("its tab off: the turn stops (turnAlone %s, enable %s)"):format(
					Text(Debug().turnAlone), Text(GetCVar("test_cameraTargetFocusEnemyEnable"))))
				r:Set(TURN, true)
				ns.ApplyShoulderCam()
			end },
			-- (2026-12-22: Turning on its own asks the experimental notice once. Cancel turns the
			-- Turning tab off and leaves the Shoulder Cam alone; Accept starts the turn. The
			-- answers are the popup's own handlers, as its buttons call them.)
			{ key = "turningnotice", title = "Turning on its own asks the notice: Cancel turns Turning off, Accept starts it",
				run = function(r)
				local TURN = ns.TURNING_TAB_KEY
				local POP = "CINEMATIC_TURNING_NOTICE"
				if not TURN then return r:Fail("no Turning tab key in this build") end
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				r.cineAllowed = true
				if ns.IsCineModeOn and not ns.IsCineModeOn() and Cinematic_ToggleCineMode then
					pcall(Cinematic_ToggleCineMode)
					r:Sleep(0.8)
				end
				r:Set("shoulderCam", false)
				r:Set("cameraControls", true)
				r:Set("shoulderCamNoticed", false)
				r:Set(TURN, true)
				r:Set("shoulderCamTargetTurn", true)
				r:Set("shoulderCamTalkTurn", false)
				r:Keep("cvar:test_cameraTargetFocusEnemyEnable", GetCVar("test_cameraTargetFocusEnemyEnable"))
				local function Shown() return StaticPopup_Visible and StaticPopup_Visible(POP) and true or false end
				ns.ApplyShoulderCam()
				r:Sleep(0.5)
				r:Verdict(Shown() and not Debug().turnAlone and GetCVar("test_cameraTargetFocusEnemyEnable") == "0",
					("the notice is up, nothing running till it's answered (popup %s, turnAlone %s, enable %s)"):format(
						Text(Shown()), Text(Debug().turnAlone), Text(GetCVar("test_cameraTargetFocusEnemyEnable"))))
				r:Shot("the Turning notice")
				ns.ApplyShoulderCam()
				ns.ApplyShoulderCam()
				r:Verdict(Shown(), "asked once: still the one popup after more applies")
				StaticPopupDialogs[POP].OnCancel()
				ns.HidePopup(POP)
				r:Sleep(0.4)
				r:Verdict(ns.db[TURN] == false and ns.db.shoulderCam == false and ns.db.shoulderCamNoticed ~= true and not Shown(),
					("Cancel: the Turning tab is off (%s), the Shoulder Cam as it was (%s), not noticed (%s)"):format(
						Text(ns.db[TURN]), Text(ns.db.shoulderCam), Text(ns.db.shoulderCamNoticed)))
				ns.ApplyShoulderCam()
				r:Sleep(0.4)
				r:Verdict(not Shown(), "...and it doesn't come back with the tab off")
				r:Set(TURN, true)
				ns.ApplyShoulderCam()
				r:Sleep(0.5)
				r:Verdict(Shown(), "the tab back on: asked again")
				StaticPopupDialogs[POP].OnAccept()
				ns.HidePopup(POP)
				r:Sleep(0.6)
				r:Verdict(ns.db.shoulderCamNoticed == true and Debug().turnAlone == true
					and GetCVar("test_cameraTargetFocusEnemyEnable") == "1",
					("Accept: noticed, the turn runs (turnAlone %s, enable %s)"):format(
						Text(Debug().turnAlone), Text(GetCVar("test_cameraTargetFocusEnemyEnable"))))
				r:Set("shoulderCamNoticed", true)
				ns.ApplyShoulderCam()
			end },
			-- (2026-12-22: the menu as shown. General's Quick Cams and Controls bands, a Controls row's
			-- click opening the Controls page on its tab, and the Controls page itself: shots,
			-- nothing over anything.)
			{ key = "controlsmenu", title = "General's Quick Cams and Controls bands, and the Controls page, as shown", seconds = 4,
				run = function(r)
				if ns.TestKit.CloseSettings and SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				r.cineAllowed = true
				r:Set("cameraControls", true)
				pcall(ns.OpenOptions, "Cameras")
				r:Sleep(0.8)
				local canvas = ns.settingsCanvases and ns.settingsCanvases["Cameras"]
				local tiles = canvas and canvas.cameraTailTiles
				if not tiles then return r:Fail("General has no cameraTailTiles") end
				local names = {}
				for _, tile in ipairs(tiles) do
					if tile:IsShown() then names[#names + 1] = tile.name:GetText() end
				end
				r:Verdict(table.concat(names, ", ") == "Quick Cams, Turning, Head Sway, Mouse Look, Wheel Zoom",
					("General's rows: %s"):format(table.concat(names, ", ")))
				local panel = SettingsPanel or UIParent
				for _, tile in ipairs(tiles) do
					if tile:IsShown() then
						local hits = r:Overlaps(tile, panel)
						r:Verdict(hits and #hits == 0, ("%s: nothing over it"):format(tile.name:GetText()))
					end
				end
				r:Shot("General: Quick Cams and Controls bands", { behind = SettingsPanel })
				-- A Controls row: its click opens the Controls page on its tab (Wheel Zoom: the fourth).
				local wheel
				for _, tile in ipairs(tiles) do
					if tile:IsShown() and tile.name:GetText() == "Wheel Zoom" then wheel = tile end
				end
				if not wheel then return r:Fail("no Wheel Zoom row") end
				wheel:GetScript("OnClick")(wheel, "LeftButton")
				r:Sleep(0.8)
				local page = ns.controlsPage
				r:Verdict(page and page.canvas:IsVisible() and page.hosts[page.WHEEL_ZOOM_TAB]:IsVisible(),
					"its click: the Controls page on its Wheel tab")
				r:Shot("Controls page, Wheel tab", { behind = SettingsPanel })
				if page then
					page.Pick(page.TURNING_TAB)
					r:Sleep(0.5)
					r:Shot("Controls page, Turning tab", { behind = SettingsPanel })
				end
				ns.TestKit.CloseSettings()
			end },
			-- (2026-12-18, a player: "Speed remains slow", Extra each notch only drags
			-- one notch out. Wheel Zoom sets yards and glide time; what we don't
			-- know is how long a notch really takes to ARRIVE, the game's own against
			-- ours, and whether the game's rate (cameraDistanceRateMult 1 and 3) or
			-- ours decides it. Also whether GetCameraZoom is the camera (rules
			-- getcamerazoom-is-end and small-zoom-lands-at-once disagree): the first
			-- two traces read your chat bubble's height too. One click for the say.)
			{ key = "wheelspeed", title = "Wheel Zoom: how long a notch takes to arrive, the game's own against ours, at distance rate 1, 3, 5, 8 and 12",
				run = function(r)
				local TAB = ns.WHEEL_ZOOM_TAB_KEY
				if not (TAB and ns.WantWheelZoom and ns.SmoothZoomClick and ns.CallCameraFunction) then return r:Fail("no Wheel Zoom in this build") end
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamHeight", 0)
				r:Set(TAB, true)
				r:Set("wheelZoomStep", 1)
				r:Set("wheelZoomGlide", 0.15)
				r:Set("wheelZoomFast", true)
				r:Set("wheelZoomFastStep", 2)
				local rateWas = GetCVar("cameraDistanceRateMult")
				r:Keep("cvar:cameraDistanceRateMult", rateWas)
				r:Keep("cvar:chatBubbles", GetCVar("chatBubbles"))
				SetCVar("chatBubbles", "1")
				ns.ApplyShoulderCam()
				WaitUnpaused(r)
				ns.ApplyShoulderCam()
				local _, _, _, _, _, wheel = ns.SmoothZoomState()
				if not wheel then return r:Fail("Wheel Zoom isn't on after its tab was set") end
				ns.shoulderTestHold = true
				r:Keep("hold", true)
				SetCVar(PITCH, "0")
				local zoomWas = Zoom()
				r:Log(("cameraZoomSpeed %s, cameraDistanceRateMult %s (yours, put back), cameraDistanceMaxZoomFactor %s"):format(
					Text(GetCVar("cameraZoomSpeed")), Text(GetCVar("cameraDistanceRateMult")), Text(GetCVar("cameraDistanceMaxZoomFactor"))))
				local function To(yards)
					local z = Zoom()
					if math.abs(yards - z) > 0.05 then
						ns.CallCameraFunction(z < yards and "CameraZoomOut" or "CameraZoomIn", math.abs(yards - z))
					end
					r:Sleep(1.6)
				end
				local said, saidAt = 0, nil
				local function Fresh(need)
					if BubbleSpot() and saidAt and GetTime() - saidAt + need <= 10 then return true end
					said = said + 1
					r:Click("Click Start: it says a line in /say, then zooms the camera out a few times on its own for about "
						.. "a minute. Stand still, hands off.", function() SendLine("wheel speed " .. said) end, "Start")
					r:Sleep(0.6)
					saidAt = GetTime() - 0.6
					return BubbleSpot() ~= nil
				end
				local results = {}
				-- One trace from 6 yards: asks at the times given (seconds after the first), then frames
				-- for secs: GetCameraZoom (and your bubble's height when bubble) each frame.
				local function Trace(label, rate, asks, secs, bubble)
					SetCVar("cameraDistanceRateMult", tostring(rate))
					To(6)
					if bubble and not Fresh(secs + 0.5) then bubble = false end
					local rows, began, done = {}, GetTime(), 0
					local sampler = CreateFrame("Frame")
					sampler:SetScript("OnUpdate", function()
						local t = GetTime() - began
						while done < #asks and t >= asks[done + 1][1] do
							done = done + 1
							asks[done][2]()
						end
						local y
						if bubble then local _, by = BubbleSpot() y = ns.TestSteps and ns.TestSteps.Num(by) or nil end
						rows[#rows + 1] = { t, Zoom(), y }
					end)
					r:Sleep(secs)
					sampler:SetScript("OnUpdate", nil)
					-- Per column (2 = GetCameraZoom, 3 = bubble height): total move, when 10 / 50 / 90 % were there, when it last moved.
					local function Read(col, still)
						if #rows < 3 or rows[1][col] == nil then return nil end
						local first, last = rows[1][col], rows[#rows][col]
						local total = last - first
						local out = { total = total, frames = 0 }
						for i = 2, #rows do
							if rows[i][col] == nil or rows[i - 1][col] == nil then return nil end
							if math.abs(rows[i][col] - rows[i - 1][col]) >= still then out.frames = out.frames + 1; out.last = rows[i][1] end
							if math.abs(total) > still then
								local f = (rows[i][col] - first) / total
								if not out.t10 and f >= 0.1 then out.t10 = rows[i][1] end
								if not out.t50 and f >= 0.5 then out.t50 = rows[i][1] end
								if not out.t90 and f >= 0.9 then out.t90 = rows[i][1] end
							end
						end
						return out
					end
					local function Fmt(v) return v and ("%.3f"):format(v) or "-" end
					local z, y = Read(2, 0.003), bubble and Read(3, 1 / 720) or nil
					r:Log(("SPEED rate %s | %s | GetCameraZoom %+.2f yd: 10%% %s 50%% %s 90%% %s last move %s, %s frames moved, %d frames%s"):format(
						tostring(rate), label, z and z.total or 0, Fmt(z and z.t10), Fmt(z and z.t50), Fmt(z and z.t90),
						Fmt(z and z.last), z and z.frames or "-", #rows,
						y and (" | bubble height %+.4f: 50%% %s 90%% %s last move %s"):format(y.total, Fmt(y.t50), Fmt(y.t90), Fmt(y.last)) or ""))
					results[#results + 1] = { label = label, rate = rate, z = z, y = y, frames = #rows }
				end
				local function Own(yards) return function() ns.CallCameraFunction("CameraZoomOut", yards) end end
				local function Notch() ns.SmoothZoomClick("CameraZoomOut") end
				-- The bubble traces first (a line lasts about 10 s): the game's own 3 yards and ours, rate 1.
				Trace("game's own, 3 yards", 1, { { 0, Own(3) } }, 2.0, true)
				Trace("Wheel Zoom, 3 notches 0.08 s apart (7 yd)", 1, { { 0, Notch }, { 0.08, Notch }, { 0.16, Notch } }, 2.4, true)
				-- (2026-12-18, the user: widen Camera speed. How high does the game take
				-- cameraDistanceRateMult and does a higher one keep arriving sooner? Rates
				-- 1 and 3 were measured by q0612 / qbb01, so the rest of the old list (the
				-- Case loops, Glide 0.05, Glide 0) is left out. For each rate: what
				-- GetCVar says right after SetCVar and 0.3 s later, the game's own 3 yd
				-- by the bubble, and ours (Each notch 3, Camera speed = the rate, the
				-- CVar written by the notch itself, read back 0.1 s into the trace).)
				ns.rateReads = {}
				for _, rate in ipairs({ 1, 3, 5, 8, 12 }) do
					SetCVar("cameraDistanceRateMult", tostring(rate))
					local right = GetCVar("cameraDistanceRateMult")
					r:Sleep(0.3)
					r:Log(("RATEREAD set %s: GetCVar right after %s, 0.3 s after %s"):format(rate, Text(right), Text(GetCVar("cameraDistanceRateMult"))))
					Trace("game's own, 3 yards", rate, { { 0, Own(3) } }, 2.0, true)
					r:Set("wheelZoomStep", 3)
					r:Set("wheelZoomRate", rate)
					Trace("Wheel Zoom, 1 notch, Each notch 3, Camera speed", 1, { { 0, Notch }, { 0.1, function()
						ns.rateReads[rate] = tonumber(GetCVar("cameraDistanceRateMult"))
						r:Log(("RATEREAD Camera speed %s: the notch's own write reads back %s 0.1 s in"):format(rate, Text(GetCVar("cameraDistanceRateMult"))))
					end } }, 2.0, true)
					results[#results].rate = rate
					r:Set("wheelZoomStep", 1)
					r:Set("wheelZoomRate", 1)
					r:Sleep(0.7) -- (the hold ends, the CVar is yours again)
				end
				SetCVar("cameraDistanceRateMult", tostring(rateWas or "1"))
				r:Keep("hold", nil)
				ns.shoulderTestHold = nil
				To(zoomWas)
				ns.ApplyShoulderCam()
				-- The answers, as one line each so the log is short to read.
				local function Find(label, rate)
					for _, x in ipairs(results) do if x.label == label and x.rate == rate and x.z then return x end end
				end
				local function T(x, col)
					local c = x and (col == "y" and x.y or x.z)
					return c and c.t90 and ("%.2f"):format(c.t90) or "-"
				end
				for _, rate in ipairs({ 1, 3, 5, 8, 12 }) do
					local g, w = Find("game's own, 3 yards", rate), Find("Wheel Zoom, 1 notch, Each notch 3, Camera speed", rate)
					r:Log(("ANSWER rate %s: 90%% arrival, the game's own 3 yd: bubble %s s, GetCameraZoom %s s; ours, a 3 yd notch: bubble %s s, GetCameraZoom %s s; the CVar read back %s")
						:format(rate, T(g, "y"), T(g), T(w, "y"), T(w), Text(ns.rateReads[rate])))
				end
				local enough = #results == 12
				for _, x in ipairs(results) do enough = enough and x.frames > 20 and x.z ~= nil and math.abs(x.z.total) > 0.3 end
				r:Verdict(enough, ("traced %d of 12 zooms, each over 20 frames and moving more than 0.3 yd"):format(#results))
			end },
			-- (2026-12-20, a retail player: Camera speed 5 looks like Off on a long
			-- zoom, DynamicCam far quicker. wheelspeed timed 3 yards on Forever
			-- only. Here: one 15 yard zoom by the bubble, out and in, at distance
			-- rate 1, 3 and 5 with the zoom speed yours, then 50; and our own
			-- quick notches at Camera speed 5.)
			{ key = "longzoom", title = "Camera speed on a long zoom: 15 yards at distance rate 1, 3, 5, then at zoom speed 50",
				run = function(r)
				local TAB = ns.WHEEL_ZOOM_TAB_KEY
				if not (TAB and ns.WantWheelZoom and ns.SmoothZoomClick and ns.CallCameraFunction) then return r:Fail("no Wheel Zoom in this build") end
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamHeight", 0)
				r:Set(TAB, true)
				r:Set("wheelZoomStep", 3)
				r:Set("wheelZoomFast", false)
				r:Set("wheelZoomGlide", 0.15)
				-- (The kit runs with CineMode off: the Cameras allowed outside it,
				-- or Wheel Zoom stays unarmed. Run qa52a.)
				r:Set("outsideCineCameras", true)
				r:Set("outsideCineShoulder", true)
				local rateWas, speedWas = GetCVar("cameraDistanceRateMult"), GetCVar("cameraZoomSpeed")
				r:Keep("cvar:cameraDistanceRateMult", rateWas)
				r:Keep("cvar:cameraZoomSpeed", speedWas)
				r:Keep("cvar:chatBubbles", GetCVar("chatBubbles"))
				SetCVar("chatBubbles", "1")
				ns.ApplyShoulderCam()
				WaitUnpaused(r)
				ns.ApplyShoulderCam()
				local _, _, _, _, _, wheel = ns.SmoothZoomState()
				ns.shoulderTestHold = true
				r:Keep("hold", true)
				SetCVar(PITCH, "0")
				local zoomWas = Zoom()
				r:Log(("LONG start: zoom %.2f, cameraZoomSpeed %s, rate %s, max factor %s, Wheel Zoom armed %s, another addon's zoom %s"):format(
					zoomWas, Text(speedWas), Text(rateWas), Text(GetCVar("cameraDistanceMaxZoomFactor")), Text(wheel), Text(ns.zoomBypass)))
				local said, saidAt = 0, nil
				local traced = 0
				local function Trace(label, rate, speed, from, asks)
					SetCVar("cameraZoomSpeed", tostring(speed))
					SetCVar("cameraDistanceRateMult", "5") -- (there quickly)
					local z = Zoom()
					if math.abs(from - z) > 0.05 then
						ns.CallCameraFunction(z < from and "CameraZoomOut" or "CameraZoomIn", math.abs(from - z))
					end
					r:Sleep(2.0)
					SetCVar("cameraDistanceRateMult", tostring(rate))
					if not (BubbleSpot() and saidAt and GetTime() - saidAt < 6) then
						said = said + 1
						r:Click("Click Start: it says a line in /say, then zooms the camera far out and back on its own. Stand still, hands off.",
							function() SendLine("long zoom " .. said) end, "Start")
						r:Sleep(0.6)
						saidAt = GetTime() - 0.6
					end
					local rows, began, done = {}, GetTime(), 0
					local sampler = CreateFrame("Frame")
					sampler:SetScript("OnUpdate", function()
						local t = GetTime() - began
						while done < #asks and t >= asks[done + 1][1] do
							done = done + 1
							asks[done][2]()
						end
						local _, y = BubbleSpot()
						rows[#rows + 1] = { t, Zoom(), ns.TestSteps.Num(y) }
					end)
					r:Sleep(3.0)
					sampler:SetScript("OnUpdate", nil)
					local first, last = rows[1] and rows[1][3], rows[#rows] and rows[#rows][3]
					if not (first and last) then return r:Log("LONG " .. label .. ": no bubble read") end
					local total, t50, t90, moved, path = last - first, nil, nil, nil, {}
					local nextAt = 0
					for i = 2, #rows do
						local y, was = rows[i][3], rows[i - 1][3]
						if not (y and was) then return r:Log("LONG " .. label .. ": the bubble was lost midway") end
						if math.abs(y - was) >= 1 / 720 then moved = rows[i][1] end
						local f = math.abs(total) > 0.001 and (y - first) / total or 0
						if not t50 and f >= 0.5 then t50 = rows[i][1] end
						if not t90 and f >= 0.9 then t90 = rows[i][1] end
						if rows[i][1] >= nextAt then
							path[#path + 1] = ("%.0f"):format(f * 100)
							nextAt = nextAt + 0.1
						end
					end
					traced = traced + 1
					r:Log(("LONG rate %s speed %s | %s | zoom %.1f -> %.1f | bubble %+.4f: 50%% %s 90%% %s last move %s | %% every 0.1 s: %s"):format(
						rate, speed, label, rows[1][2], rows[#rows][2], total, t50 and ("%.2f"):format(t50) or "-",
						t90 and ("%.2f"):format(t90) or "-", moved and ("%.2f"):format(moved) or "-", table.concat(path, " ")))
				end
				local function Own(name, yards) return function() ns.CallCameraFunction(name, yards) end end
				local function Notch() ns.SmoothZoomClick("CameraZoomOut") end
				local yours = tonumber(speedWas) or 20
				for _, speed in ipairs({ yours, 50 }) do
					for _, rate in ipairs({ 1, 3, 5 }) do
						Trace("game's own, 15 yards out", rate, speed, 4, { { 0, Own("CameraZoomOut", 15) } })
					end
					Trace("game's own, 15 yards in", 5, speed, 19, { { 0, Own("CameraZoomIn", 15) } })
					Trace("game's own, 15 yards in", 1, speed, 19, { { 0, Own("CameraZoomIn", 15) } })
				end
				r:Set("wheelZoomRate", 5)
				local notches = {}
				for i = 1, 5 do notches[i] = { (i - 1) * 0.06, Notch } end
				Trace("Wheel Zoom, 5 quick notches of 3, Camera speed 5", 1, yours, 4, notches)
				r:Set("wheelZoomRate", 1)
				SetCVar("cameraZoomSpeed", tostring(speedWas))
				SetCVar("cameraDistanceRateMult", tostring(rateWas))
				r:Keep("hold", nil)
				ns.shoulderTestHold = nil
				local z = Zoom()
				if math.abs(zoomWas - z) > 0.05 then
					ns.CallCameraFunction(z < zoomWas and "CameraZoomOut" or "CameraZoomIn", math.abs(zoomWas - z))
				end
				ns.ApplyShoulderCam()
				r:Verdict(traced == 11, ("traced %d of 11 long zooms by the bubble"):format(traced))
			end },
			-- (2026-12-20, the same player's clip measured: ours moves at a steady
			-- pace far under one big zoom, so the pace looks set by yards a notch,
			-- not by Camera speed. Never timed: a 1 yard notch of ours. Here: real
			-- notches (the wheel's own path), 1 and 3 yards, a steady scroll and a
			-- quick flick, at Camera speed 1 and 5, and the game's own scroll.)
			{ key = "notchspeed", title = "Camera speed on real notches: 1 and 3 yards, a steady scroll, a flick, at 1 and 5",
				run = function(r)
				local TAB = ns.WHEEL_ZOOM_TAB_KEY
				if not (TAB and ns.WantWheelZoom and ns.SmoothZoomClick and ns.CallCameraFunction) then return r:Fail("no Wheel Zoom in this build") end
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamHeight", 0)
				r:Set(TAB, true)
				r:Set("wheelZoomGlide", 0.15)
				r:Set("wheelZoomFastStep", 2)
				-- (The kit runs with CineMode off: the Cameras allowed outside it.)
				r:Set("outsideCineCameras", true)
				r:Set("outsideCineShoulder", true)
				local rateWas = GetCVar("cameraDistanceRateMult")
				r:Keep("cvar:cameraDistanceRateMult", rateWas)
				r:Keep("cvar:chatBubbles", GetCVar("chatBubbles"))
				SetCVar("chatBubbles", "1")
				ns.ApplyShoulderCam()
				WaitUnpaused(r)
				-- (Run qde3b, Forever: unarmed and nothing said why. What
				-- ApplyShoulderCam asks, the hold as found, the pause both ways.)
				local held, asks, want = ns.shoulderTestHold, {}, ns.WantWheelZoom
				ns.WantWheelZoom = function(v) asks[#asks + 1] = tostring(v) return want(v) end
				ns.ApplyShoulderCam()
				ns.WantWheelZoom = want
				local _, _, _, _, _, wheel = ns.SmoothZoomState()
				local db = ns.GetDB()
				r:Log(("NOTCH arm: armed %s | asked %s | hold as found %s | DialogueUI camera %s | kept pause %s, fresh %s | switch %s noticed %s always %s tab %s | another addon's zoom %s"):format(
					Text(wheel), #asks > 0 and table.concat(asks, ",") or "never", Text(held),
					Text(ns.DialogueUICameraOn and ns.DialogueUICameraOn()), Text(ns.ShoulderPauseReason()), Text(Debug().paused),
					Text(db.shoulderCam), Text(db.shoulderCamNoticed), Text(db.shoulderCamAlways), Text(db[TAB]), Text(ns.zoomBypass)))
				r:Verdict(wheel == true, ("Wheel Zoom armed by the Shoulder Cam itself: %s"):format(Text(wheel)))
				ns.shoulderTestHold = true
				r:Keep("hold", true)
				-- (Unarmed: armed by hand, so the notches are still timed. The
				-- hold keeps ApplyShoulderCam from undoing it.)
				if wheel ~= true then
					want(true)
					local _, _, _, _, _, forced = ns.SmoothZoomState()
					r:Log(("NOTCH arm: forced on by the test, now %s"):format(Text(forced)))
				end
				SetCVar(PITCH, "0")
				local zoomWas = Zoom()
				r:Log(("NOTCH start: zoom %.2f, cameraZoomSpeed %s, rate %s"):format(zoomWas, Text(GetCVar("cameraZoomSpeed")), Text(rateWas)))
				local said, saidAt = 0, nil
				local function Fresh(need)
					if BubbleSpot() and saidAt and GetTime() - saidAt + need <= 10 then return end
					said = said + 1
					r:Click(said == 1 and "Click Start: it says a line in /say, then zooms the camera in and out on its own. Stand still, hands off."
						or "Click Say again: your line is fading. Then hands off.",
						function() SendLine("notch speed " .. said) end, said == 1 and "Start" or "Say again")
					r:Sleep(0.6)
					saidAt = GetTime() - 0.6
				end
				local traced = 0
				local function Trace(label, step, fast, rate, count, gap, notch)
					r:Set("wheelZoomStep", step)
					r:Set("wheelZoomFast", fast)
					r:Set("wheelZoomRate", rate)
					SetCVar("cameraDistanceRateMult", "5") -- (there quickly)
					local z = Zoom()
					if math.abs(4 - z) > 0.05 then
						ns.CallCameraFunction(z < 4 and "CameraZoomOut" or "CameraZoomIn", math.abs(4 - z))
					end
					r:Sleep(1.2)
					SetCVar("cameraDistanceRateMult", "1") -- (ours raises it itself at Camera speed 5)
					local seconds = (count - 1) * gap + 1.2
					Fresh(seconds)
					local rows, began, done, asked = {}, GetTime(), 0, 0
					local sampler = CreateFrame("Frame")
					sampler:SetScript("OnUpdate", function()
						local t = GetTime() - began
						while done < count and t >= done * gap do
							done = done + 1
							notch()
							asked = t
						end
						local _, y = BubbleSpot()
						rows[#rows + 1] = { t, Zoom(), ns.TestSteps.Num(y), GetCVar("cameraDistanceRateMult") }
					end)
					r:Sleep(seconds)
					sampler:SetScript("OnUpdate", nil)
					local first, last = rows[1] and rows[1][3], rows[#rows] and rows[#rows][3]
					if not (first and last) then return r:Log("NOTCH " .. label .. ": no bubble read") end
					local total, t50, t90, moved, path, zpath, top = last - first, nil, nil, nil, {}, {}, 1
					local nextAt = 0
					for i = 2, #rows do
						local y, was = rows[i][3], rows[i - 1][3]
						if not (y and was) then return r:Log("NOTCH " .. label .. ": the bubble was lost midway") end
						top = math.max(top, tonumber(rows[i][4]) or 1)
						if math.abs(y - was) >= 1 / 720 then moved = rows[i][1] end
						local f = math.abs(total) > 0.001 and (y - first) / total or 0
						if not t50 and f >= 0.5 then t50 = rows[i][1] end
						if not t90 and f >= 0.9 then t90 = rows[i][1] end
						if rows[i][1] >= nextAt then
							path[#path + 1] = ("%.0f"):format(f * 100)
							zpath[#zpath + 1] = ("%.1f"):format(rows[i][2])
							nextAt = nextAt + 0.1
						end
					end
					traced = traced + 1
					r:Log(("NOTCH %s | rate %s | zoom %.1f -> %.1f | rate seen %s | bubble %+.4f: 50%% %s 90%% %s last move %s, last notch %.2f | %% every 0.1 s: %s | GetCameraZoom: %s"):format(
						label, rate, rows[1][2], rows[#rows][2], top, total, t50 and ("%.2f"):format(t50) or "-",
						t90 and ("%.2f"):format(t90) or "-", moved and ("%.2f"):format(moved) or "-", asked,
						table.concat(path, " "), table.concat(zpath, " ")))
				end
				local function Notch() ns.SmoothZoomClick("CameraZoomOut") end
				for _, rate in ipairs({ 1, 5 }) do
					Trace("one notch of 1", 1, false, rate, 1, 0, Notch)
					Trace("one notch of 3", 3, false, rate, 1, 0, Notch)
					Trace("steady scroll, 8 notches of 1, 0.2 s apart", 1, false, rate, 8, 0.2, Notch)
					Trace("flick, 5 notches, default 1 + 2 fast, 0.06 s apart", 1, true, rate, 5, 0.06, Notch)
					-- (5 reach the far end either way: 3 show Camera speed's reach.)
					Trace("flick, 3 notches, default 1 + 2 fast, 0.06 s apart", 1, true, rate, 3, 0.06, Notch)
				end
				Trace("the game's own, 8 scrolls of 1, 0.2 s apart", 1, false, 1, 8, 0.2,
					function() ns.CallCameraFunction("CameraZoomOut", 1) end)
				SetCVar("cameraDistanceRateMult", tostring(rateWas))
				r:Keep("hold", nil)
				ns.shoulderTestHold = nil
				local z = Zoom()
				if math.abs(zoomWas - z) > 0.05 then
					ns.CallCameraFunction(z < zoomWas and "CameraZoomOut" or "CameraZoomIn", math.abs(zoomWas - z))
				end
				if wheel ~= true then ns.WantWheelZoom(false) end -- (forced above: as it was)
				ns.ApplyShoulderCam()
				r:Verdict(traced == 11, ("traced %d of 11 scrolls by the bubble"):format(traced))
			end },
			-- (2026-12-21, the user: "his zoom is like a crazy fast dolly". DynamicCam
			-- sets the camera's speed each frame (MoveViewOutStart / InStart), done
			-- in 0.1 s; ours names a goal the game eases to. Our tries at it ran to
			-- the farthest zoom (runs qbb01, qa299). Which way of stopping lands on
			-- the goal, and how fast is the camera? Bubble = the camera,
			-- GetCameraZoom a frame at a time = what the game thinks.)
			{ key = "dolly", title = "a dolly zoom: the camera driven each frame, ways to stop it on the mark",
				run = function(r)
				local OutStart, OutStop = _G.MoveViewOutStart, _G.MoveViewOutStop
				local InStart, InStop = _G.MoveViewInStart, _G.MoveViewInStop
				if not (OutStart and OutStop and InStart and InStop and ns.CallCameraFunction) then return r:Fail("no MoveViewOutStart here") end
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamHeight", 0)
				r:Set("outsideCineCameras", true)
				r:Set("outsideCineShoulder", true)
				local rateWas, speedWas = GetCVar("cameraDistanceRateMult"), GetCVar("cameraZoomSpeed")
				r:Keep("cvar:cameraDistanceRateMult", rateWas)
				r:Keep("cvar:cameraZoomSpeed", speedWas)
				r:Keep("cvar:chatBubbles", GetCVar("chatBubbles"))
				SetCVar("chatBubbles", "1")
				ns.ApplyShoulderCam()
				WaitUnpaused(r)
				ns.shoulderTestHold = true
				r:Keep("hold", true)
				SetCVar(PITCH, "0")
				local zoomWas = Zoom()
				local function Halt() OutStart(0) InStart(0) InStop() OutStop() end
				-- (The goal put at yards: the game's own zoom, which also takes
				-- the camera off whatever MoveView left it aiming at.)
				local function Goal(yards)
					local d = yards - Zoom()
					if math.abs(d) >= 0.01 then
						ns.CallCameraFunction(d > 0 and "CameraZoomOut" or "CameraZoomIn", math.abs(d))
					else
						ns.CallCameraFunction("CameraZoomOut", 0.02)
						ns.CallCameraFunction("CameraZoomIn", 0.02)
					end
				end
				local said, saidAt = 0, nil
				local function Fresh(need)
					if BubbleSpot() and saidAt and GetTime() - saidAt + need <= 10 then return end
					said = said + 1
					r:Click(said == 1 and "Click Start: it says a line in /say, then zooms the camera in and out on its own for about "
						.. "half a minute. Stand still, hands off." or "Click Say again: your line is fading. Then hands off.",
						function() SendLine("dolly " .. said) end, said == 1 and "Start" or "Say again")
					r:Sleep(0.6)
					saidAt = GetTime() - 0.6
				end
				local DUR, traced, wanted = 0.12, 0, 0
				-- The ways. Each: what a frame does, from the first (t since it,
				-- from and to the yards asked). Speed as DynamicCam's shape, fast
				-- then easing to 0 (OutQuad), a share of cameraZoomSpeed.
				local function Drive(t, from, to)
					local share = 2 * math.abs(to - from) * math.max(0, 1 - t / DUR) / DUR / (tonumber(GetCVar("cameraZoomSpeed")) or 20)
					if to > from then OutStart(share) else InStart(share) end
				end
				local ways = {
					{ "goal only (the game's ease, as Glide Off)", function(_, _, to, s)
						if not s.done then s.done = true Goal(to) end
					end },
					{ "driven, then stopped", function(t, from, to, s)
						if t < DUR then Drive(t, from, to) elseif not s.done then s.done = true Halt() end
					end },
					{ "driven, stopped, goal set", function(t, from, to, s)
						if t < DUR then Drive(t, from, to) elseif not s.done then s.done = true Halt() Goal(to) end
					end },
					{ "driven, goal set each frame", function(t, from, to, s)
						if t < DUR then Drive(t, from, to) Goal(to) elseif not s.done then s.done = true Halt() Goal(to) end
					end },
					{ "goal and drive at once, stopped at the end", function(t, from, to, s)
						if not s.asked then s.asked = true Goal(to) end
						if t < DUR then Drive(t, from, to) elseif not s.done then s.done = true Halt() Goal(to) end
					end },
					{ "stopped the frame GetCameraZoom reaches the goal", function(t, from, to, s)
						if s.done then return end
						if t > 0 and ((to > from and Zoom() >= to) or (to < from and Zoom() <= to)) or t >= DUR then
							s.done = true Halt() Goal(to)
						else Drive(t, from, to) end
					end },
				}
				local function Trace(way, rate, zoomSpeed, from, to)
					wanted = wanted + 1
					Halt()
					SetCVar("cameraDistanceRateMult", "5")
					SetCVar("cameraZoomSpeed", "20")
					Goal(from)
					r:Sleep(1.1)
					SetCVar("cameraDistanceRateMult", tostring(rate))
					SetCVar("cameraZoomSpeed", tostring(zoomSpeed))
					Fresh(1.3)
					local label = ("%s | rate %s speed %s | %d -> %d"):format(way[1], rate, zoomSpeed, from, to)
					local rows, state, began = {}, {}, GetTime()
					local sampler = CreateFrame("Frame")
					sampler:SetScript("OnUpdate", function()
						local t = GetTime() - began
						way[2](t, from, to, state)
						local _, y = BubbleSpot()
						rows[#rows + 1] = { t, Zoom(), ns.TestSteps.Num(y) }
					end)
					r:Sleep(1.2)
					sampler:SetScript("OnUpdate", nil)
					Halt()
					local first, last = rows[1] and rows[1][3], rows[#rows] and rows[#rows][3]
					if not (first and last) then return r:Log("DOLLY " .. label .. ": no bubble read") end
					local total, t50, t90, moved, far = last - first, nil, nil, nil, 0
					local path, goals = {}, {}
					local nextAt = 0
					for i = 2, #rows do
						local y, was = rows[i][3], rows[i - 1][3]
						if not (y and was) then return r:Log("DOLLY " .. label .. ": the bubble was lost midway") end
						if math.abs(y - was) >= 1 / 720 then moved = rows[i][1] end
						local f = math.abs(total) > 0.001 and (y - first) / total or 0
						far = math.max(far, f)
						if not t50 and f >= 0.5 then t50 = rows[i][1] end
						if not t90 and f >= 0.9 then t90 = rows[i][1] end
						if rows[i][1] >= nextAt then
							path[#path + 1] = ("%.0f"):format(f * 100)
							nextAt = nextAt + 0.05
						end
						if i <= 12 then goals[#goals + 1] = ("%.1f"):format(rows[i][2]) end
					end
					traced = traced + 1
					r:Log(("DOLLY %s | ended at goal %.2f | bubble %+.4f: 50%% %s 90%% %s last move %s, most %.0f%% | %% every 0.05 s: %s | goal first frames: %s"):format(
						label, rows[#rows][2], total, t50 and ("%.2f"):format(t50) or "-", t90 and ("%.2f"):format(t90) or "-",
						moved and ("%.2f"):format(moved) or "-", far * 100, table.concat(path, " "), table.concat(goals, " ")))
				end
				for _, way in ipairs(ways) do
					Trace(way, 1, 20, 5, 13)
					Trace(way, 5, 20, 5, 13)
				end
				-- (In, and the game's top zoom speed, for every driven way.)
				for i = 2, #ways do
					Trace(ways[i], 5, 20, 13, 5)
					Trace(ways[i], 5, 50, 5, 13)
				end
				SetCVar("cameraDistanceRateMult", "5")
				SetCVar("cameraZoomSpeed", "20")
				Goal(zoomWas)
				r:Sleep(1)
				SetCVar("cameraDistanceRateMult", tostring(rateWas))
				SetCVar("cameraZoomSpeed", tostring(speedWas))
				r:Keep("hold", nil)
				ns.shoulderTestHold = nil
				ns.ApplyShoulderCam()
				r:Verdict(traced == wanted, ("traced %d of %d zooms by the bubble"):format(traced, wanted))
			end },
			-- (Run qe12c: a drive is a dolly only when GetCameraZoom follows it;
			-- mostly it reads the farthest / nearest on the first frame. What is
			-- called just before the drive decides? No bubble: no clicks.)
			{ key = "dollyarm", title = "a dolly zoom: what makes the game follow a driven camera",
				run = function(r)
				local OutStart, OutStop = _G.MoveViewOutStart, _G.MoveViewOutStop
				local InStart, InStop = _G.MoveViewInStart, _G.MoveViewInStop
				if not (OutStart and OutStop and InStart and InStop and ns.CallCameraFunction) then return r:Fail("no MoveViewOutStart here") end
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("outsideCineCameras", true)
				r:Set("outsideCineShoulder", true)
				local rateWas, speedWas = GetCVar("cameraDistanceRateMult"), GetCVar("cameraZoomSpeed")
				r:Keep("cvar:cameraDistanceRateMult", rateWas)
				r:Keep("cvar:cameraZoomSpeed", speedWas)
				ns.ApplyShoulderCam()
				WaitUnpaused(r)
				ns.shoulderTestHold = true
				r:Keep("hold", true)
				local zoomWas = Zoom()
				local function Halt() OutStart(0) InStart(0) InStop() OutStop() end
				local function Goal(yards)
					local d = yards - Zoom()
					if math.abs(d) >= 0.01 then
						ns.CallCameraFunction(d > 0 and "CameraZoomOut" or "CameraZoomIn", math.abs(d))
					else
						ns.CallCameraFunction("CameraZoomOut", 0.02)
						ns.CallCameraFunction("CameraZoomIn", 0.02)
					end
				end
				local DUR = 0.12
				-- What happens on the frame before the drive (pre), and on the
				-- drive's first frame (first).
				local ways = {
					{ "nothing before" },
					{ "halt the frame before", pre = function() Halt() end },
					{ "halt in the same frame", first = function() Halt() end },
					{ "drive at 0 the frame before", pre = function(out) if out then OutStart(0) else InStart(0) end end },
					{ "start and stop the frame before", pre = function(out)
						if out then OutStart(0.01) OutStop() else InStart(0.01) InStop() end
					end },
				}
				local followed = {}
				for round = 1, 3 do
					for _, way in ipairs(ways) do
						for _, leg in ipairs({ { 5, 13 }, { 13, 5 } }) do
							local from, to = leg[1], leg[2]
							local out = to > from
							Halt()
							SetCVar("cameraDistanceRateMult", "5")
							SetCVar("cameraZoomSpeed", "20")
							Goal(from)
							r:Sleep(1.1)
							local start = Zoom()
							local frame, done, began, rows, stopAt = 0, false, nil, {}, nil
							local sampler = CreateFrame("Frame")
							sampler:SetScript("OnUpdate", function(_, elapsed)
								frame = frame + 1
								if frame == 1 then
									if way.pre then way.pre(out) end
									return
								end
								began = began or GetTime()
								local t, now = GetTime() - began, Zoom()
								if #rows < 8 then rows[#rows + 1] = ("%.1f/%.0f"):format(now, elapsed * 1000) end
								if done then return end
								if frame == 2 and way.first then way.first() end
								if (frame > 2 and ((out and now >= to) or (not out and now <= to))) or t >= DUR then
									done, stopAt = true, now
									Halt()
									Goal(to)
								else
									local share = 2 * math.abs(to - from) * math.max(0, 1 - t / DUR) / DUR / 20
									if out then OutStart(share) else InStart(share) end
								end
							end)
							r:Sleep(0.8)
							sampler:SetScript("OnUpdate", nil)
							Halt()
							-- (Followed: the third frame's read is between the
							-- start and the goal, not at either end of the range.)
							local third = tonumber((rows[3] or ""):match("^[%d.]+"))
							local ok = third and third > 1 and third < 14.5 and math.abs(third - from) > 0.2 and math.abs(third - to) > 0.05 and true or false
							followed[way[1]] = (followed[way[1]] or 0) + (ok and 1 or 0)
							r:Log(("ARM round %d | %s | %d -> %d | from %.2f, %s, stopped at %s, ended %.2f | zoom/frame ms: %s"):format(
								round, way[1], from, to, start, ok and "FOLLOWED" or "not followed",
								stopAt and ("%.2f"):format(stopAt) or "-", Zoom(), table.concat(rows, " ")))
						end
					end
				end
				for _, way in ipairs(ways) do r:Log(("ANSWER %s: followed %d of 6"):format(way[1], followed[way[1]] or 0)) end
				SetCVar("cameraDistanceRateMult", "5")
				Goal(zoomWas)
				r:Sleep(1)
				SetCVar("cameraDistanceRateMult", tostring(rateWas))
				SetCVar("cameraZoomSpeed", tostring(speedWas))
				r:Keep("hold", nil)
				ns.shoulderTestHold = nil
				ns.ApplyShoulderCam()
				r:Verdict(true, "30 drives logged")
			end },
			-- (The dolly built into Wheel Zoom, Core.lua zoomKeys.Dolly: real
			-- notches. GetCameraZoom follows a driven camera, so no bubble and no
			-- clicks. Is it followed, does it land, how fast, does it stop?)
			{ key = "dollywheel", title = "Wheel Zoom's dolly on real notches: lands, stops, turns, goes farther",
				run = function(r)
				local TAB = ns.WHEEL_ZOOM_TAB_KEY
				if not (TAB and ns.WheelDolly and ns.WantWheelZoom and ns.SmoothZoomClick and ns.CallCameraFunction) then return r:Fail("no dolly in this build") end
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamHeight", 0)
				r:Set(TAB, true)
				r:Set("wheelZoomGlide", 0.15)
				r:Set("wheelZoomFast", true)
				r:Set("wheelZoomFastStep", 2)
				r:Set("outsideCineCameras", true)
				r:Set("outsideCineShoulder", true)
				local rateWas, speedWas = GetCVar("cameraDistanceRateMult"), GetCVar("cameraZoomSpeed")
				r:Keep("cvar:cameraDistanceRateMult", rateWas)
				ns.ApplyShoulderCam()
				WaitUnpaused(r)
				local _, _, _, _, _, wheel = ns.SmoothZoomState()
				r:Verdict(wheel == true, ("Wheel Zoom armed: %s"):format(Text(wheel)))
				if wheel ~= true then return end
				ns.shoulderTestHold = true
				r:Keep("hold", true)
				local zoomWas = Zoom()
				local function Case(label, rate, step, from, notches, gap, dolly)
					r:Set("wheelZoomStep", step)
					r:Set("wheelZoomRate", rate)
					SetCVar("cameraDistanceRateMult", "5")
					local d = from - Zoom()
					if math.abs(d) >= 0.01 then ns.CallCameraFunction(d > 0 and "CameraZoomOut" or "CameraZoomIn", math.abs(d)) end
					r:Sleep(1.2)
					SetCVar("cameraDistanceRateMult", tostring(rateWas or "1"))
					local start, rows, done, began, goal = Zoom(), {}, 0, nil, nil
					local sampler = CreateFrame("Frame")
					sampler:SetScript("OnUpdate", function()
						began = began or GetTime()
						local t = GetTime() - began
						while done < #notches and t >= done * gap do
							done = done + 1
							ns.SmoothZoomClick(notches[done] == "out" and "CameraZoomOut" or "CameraZoomIn")
							goal = ns.WheelDolly() or goal
						end
						rows[#rows + 1] = { t, Zoom() }
					end)
					r:Sleep(#notches * gap + 1.2)
					sampler:SetScript("OnUpdate", nil)
					local ended = Zoom()
					local moved, at90, lastMove, path, nextAt = 0, nil, nil, {}, 0
					for i = 2, #rows do
						local t, z = rows[i][1], rows[i][2]
						if math.abs(z - rows[i - 1][2]) > 0.02 then moved, lastMove = moved + 1, t end
						if not at90 and math.abs(ended - start) > 0.1 and (z - start) / (ended - start) >= 0.9 then at90 = t end
						if t >= nextAt and #path < 16 then path[#path + 1] = ("%.1f"):format(z) nextAt = nextAt + 0.03 end
					end
					r:Log(("WHEEL %s | rate %s step %s | %.2f -> goal %s, ended %.2f | 90%% %s last move %s, %d frames moved | every 0.03 s: %s"):format(
						label, rate, step, start, goal and ("%.2f"):format(goal) or "-", ended,
						at90 and ("%.2f"):format(at90) or "-", lastMove and ("%.2f"):format(lastMove) or "-", moved, table.concat(path, " ")))
					if dolly then
						r:Verdict(goal ~= nil and moved >= 3 and math.abs(ended - goal) < 0.3 and (lastMove or 9) < #notches * gap + 0.45,
							("%s: driven %d frames, ended %.2f for %s, stopped by %s s"):format(label, moved, ended,
								goal and ("%.2f"):format(goal) or "no goal", lastMove and ("%.2f"):format(lastMove) or "-"))
					end
				end
				Case("one notch out", 5, 8, 5, { "out" }, 0.06, true)
				Case("one notch in", 5, 8, 13, { "in" }, 0.06, true)
				Case("one notch out, speed 2", 2, 8, 5, { "out" }, 0.06, true)
				Case("one small notch", 5, 1, 5, { "out" }, 0.06, true)
				Case("3 quick notches out", 5, 1, 4, { "out", "out", "out" }, 0.06, true)
				Case("5 quick notches out", 5, 1, 4, { "out", "out", "out", "out", "out" }, 0.05, true)
				Case("3 quick notches in from far", 5, 1, 15, { "in", "in", "in" }, 0.06, true)
				Case("8 steady notches out", 5, 1, 3, { "out", "out", "out", "out", "out", "out", "out", "out" }, 0.2, true)
				Case("out, then in at once", 5, 6, 8, { "out", "in" }, 0.05, true)
				Case("in to first person", 5, 8, 4, { "in" }, 0.06, true)
				Case("out of first person", 5, 4, 0, { "out" }, 0.06, false)
				Case("Camera speed 1 (no dolly)", 1, 8, 5, { "out" }, 0.06, false)
				-- (Glide Off drives too: the user's own settings, 2026-12-21.)
				r:Set("wheelZoomGlide", 0)
				Case("Glide Off, one notch out", 5, 8, 5, { "out" }, 0.06, true)
				Case("Glide Off, 3 quick notches in", 5, 1, 15, { "in", "in", "in" }, 0.06, true)
				SetCVar("cameraDistanceRateMult", "5")
				local d = zoomWas - Zoom()
				if math.abs(d) >= 0.01 then ns.CallCameraFunction(d > 0 and "CameraZoomOut" or "CameraZoomIn", math.abs(d)) end
				r:Sleep(1)
				SetCVar("cameraDistanceRateMult", tostring(rateWas or "1"))
				r:Keep("hold", nil)
				ns.shoulderTestHold = nil
				ns.ApplyShoulderCam()
				r:Verdict(GetCVar("cameraZoomSpeed") == speedWas, ("cameraZoomSpeed untouched: %s -> %s"):format(Text(speedWas), Text(GetCVar("cameraZoomSpeed"))))
			end },
			-- (Action, 2026-12-21: real notches go stop to stop, one a pause; and
			-- its page, shot.)
			{ key = "actionzoom", title = "Wheel Zoom Action: one stop a scroll, the pause, turning back, its page",
				run = function(r)
				local TAB = ns.WHEEL_ZOOM_TAB_KEY
				if not (TAB and ns.WHEEL_ZOOM_STOPS and ns.SmoothZoomClick and ns.CallCameraFunction) then return r:Fail("no Action zoom in this build") end
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				for key, value in pairs({ shoulderCam = true, shoulderCamAlways = true, shoulderCamHeight = 0, [TAB] = true,
					wheelZoomAction = true, wheelZoomPause = 1, wheelZoomActionSpeed = 4, wheelZoomBehind = 5,
					wheelZoomMedium = 12, wheelZoomFar = 22, wheelZoomSkipFirst = false, wheelZoomSkipBehind = false,
					wheelZoomSkipMedium = false, wheelZoomSkipFar = false, wheelZoomSkipMax = false,
					outsideCineCameras = true, outsideCineShoulder = true }) do
					r:Set(key, value)
				end
				local rateWas = GetCVar("cameraDistanceRateMult")
				r:Keep("cvar:cameraDistanceRateMult", rateWas)
				-- (Room for every stop: with the game's farthest at 15 yd, Far's 22
				-- is the farthest, run q6913.)
				-- (An earlier test's camera can still hold the farthest raised, and
				-- gives yours back when it lets go, over ours: run q518d, Quick
				-- Cams'. Waited out first.)
				for _ = 1, 60 do
					if not select(2, ns.ZoomMaxHolds()) then break end
					r:Sleep(0.5)
				end
				local maxWas = GetCVar("cameraDistanceMaxZoomFactor")
				r:Keep("cvar:cameraDistanceMaxZoomFactor", maxWas)
				SetCVar("cameraDistanceMaxZoomFactor", "2.6")
				ns.ApplyShoulderCam()
				WaitUnpaused(r)
				local _, _, _, _, _, wheel = ns.SmoothZoomState()
				r:Verdict(wheel == true, ("Wheel Zoom armed: %s"):format(Text(wheel)))
				if wheel ~= true then return end
				ns.shoulderTestHold = true
				r:Keep("hold", true)
				local zoomWas = Zoom()
				local function To(yards)
					SetCVar("cameraDistanceRateMult", "5")
					local d = yards - Zoom()
					if math.abs(d) >= 0.01 then ns.CallCameraFunction(d > 0 and "CameraZoomOut" or "CameraZoomIn", math.abs(d)) end
					r:Sleep(1.6) -- (past the pause too)
					SetCVar("cameraDistanceRateMult", tostring(rateWas or "1"))
				end
				local function Scroll(label, way, notches, want, wait)
					local start = Zoom()
					for _ = 1, notches do
						ns.SmoothZoomClick(way == "out" and "CameraZoomOut" or "CameraZoomIn")
						r:Sleep(0.04)
					end
					r:Sleep(wait or 0.8)
					r:Verdict(math.abs(Zoom() - want) < 0.4, ("ACTION %s | %d notch %s from %.2f: at %.2f, for %.1f"):format(
						label, notches, way, start, Zoom(), want))
				end
				To(12)
				Scroll("one notch", "out", 1, 22)
				To(5)
				-- (The pause runs from the notch that moved, 1 s: the next scroll comes 0.3 s
				-- after the flick's 0.3 s, well inside it.)
				Scroll("a wild flick moves one stop", "out", 8, 12, 0.3)
				Scroll("still in the pause", "out", 1, 12, 0.3)
				r:Sleep(1.2)
				Scroll("after the pause", "out", 1, 22)
				-- A steady scroll, a notch every 0.4 s for 2.4 s: one stop a pause,
				-- at 0 and 1.2 s, so two stops (the user, 2026-12-21).
				To(5)
				local steadyFrom = Zoom()
				for _ = 1, 6 do
					ns.SmoothZoomClick("CameraZoomOut")
					r:Sleep(0.4)
				end
				r:Sleep(0.4)
				r:Verdict(math.abs(Zoom() - 22) < 0.4, ("ACTION steady scroll, 6 notches 0.4 s apart | from %.2f: at %.2f, for 22.0 (two stops)"):format(
					steadyFrom, Zoom()))
				-- (Short, 0.3 s, from the notch that moved: two notches 0.1 s
				-- apart are one stop.)
				r:Set("wheelZoomPause", 0.3)
				To(5)
				local from = Zoom()
				for _ = 1, 2 do
					ns.SmoothZoomClick("CameraZoomOut")
					r:Sleep(0.1)
				end
				r:Sleep(0.6)
				r:Verdict(math.abs(Zoom() - 12) < 0.4, ("ACTION short pause, 2 notches 0.1 s apart | from %.2f: at %.2f, for 12.0"):format(
					from, Zoom()))
				Scroll("0.6 s after, short pause", "out", 1, 22)
				r:Set("wheelZoomPause", 1)
				Scroll("the other way at once", "in", 1, 12)
				To(5)
				Scroll("in to first person", "in", 1, 0, 1.2)
				r:Sleep(1)
				Scroll("out of first person", "out", 1, 5, 1.2)
				local far = 15 * (tonumber(GetCVar("cameraDistanceMaxZoomFactor")) or 1)
				To(22)
				Scroll("Far to the farthest", "out", 1, far)
				To(zoomWas)
				r:Keep("hold", nil)
				ns.shoulderTestHold = nil
				ns.ApplyShoulderCam()
				ns.OpenOptions("Controls")
				r:Sleep(0.5)
				local page = ns.controlsPage
				if not page then return r:Fail("no Controls page") end
				page.Pick(page.WHEEL_ZOOM_TAB)
				r:Sleep(0.5)
				local tab = ns.wheelZoomTab
				tab.picture.Stop() -- (at rest it follows the camera)
				r:Verdict(tab.line:IsVisible() and not tab.step:IsVisible(), "Action picked: its settings only on the page")
				r:Shot("Wheel tab, Action", { behind = SettingsPanel })
				-- (The stop the camera is on has a gold ring, 2026-12-23, a player-side report: from
				-- first person out one scroll to 5 yd it stayed white. With the page open, the camera's
				-- reads every 0.2 s against which ring is gold, for each stop.)
				local stopLine = tab.line
				if not stopLine then return r:Fail("no stop line on the page") end
				local function GoldAt()
					local at = {}
					for i, dot in ipairs(stopLine.dots) do
						local cr, cg, cb = dot.ring:GetVertexColor()
						if cr and cr > 0.95 and cg < 0.85 and cb < 0.3 then at[#at + 1] = i end
					end
					return #at == 0 and "none" or table.concat(at, ",")
				end
				ns.shoulderTestHold = true
				r:Keep("hold", true)
				local zoomOpen = Zoom()
				for _, case in ipairs({ { "Behind", 5, 2 }, { "Medium", 12, 3 } }) do
					To(case[2])
					r:Sleep(0.6)
					r:Verdict(GoldAt() == tostring(case[3]), ("GOLD %s | camera at %.2f: gold ring %s, for %d"):format(case[1], Zoom(), GoldAt(), case[3]))
				end
				To(5)
				ns.SmoothZoomClick("CameraZoomIn") -- (to first person)
				r:Sleep(1.4)
				local reads = {}
				ns.SmoothZoomClick("CameraZoomOut") -- (out of first person, to Behind)
				for _ = 1, 8 do
					r:Sleep(0.2)
					reads[#reads + 1] = ("%.2f:%s"):format(Zoom(), GoldAt())
				end
				r:Sleep(0.5)
				r:Verdict(GoldAt() == "2", ("GOLD out of first person | camera at %.2f, gold ring %s, for 2 | reads %s"):format(
					Zoom(), GoldAt(), table.concat(reads, " ")))
				r:Shot("Wheel tab, out of first person", { behind = SettingsPanel })
				To(zoomOpen)
				r:Keep("hold", nil)
				ns.shoulderTestHold = nil
				tab.pause:SetValue(0.8)
				r:Sleep(0.3)
				r:Verdict(math.abs(ns.db.wheelZoomPause - 0.8) < 1e-6 and (tab.pause.title:GetText() or ""):find("0.8", 1, true) ~= nil,
					("ACTION pause | moved to 0.8: saved %s, shows %s"):format(Text(ns.db.wheelZoomPause), Text(tab.pause.title:GetText())))
				r:Set("wheelZoomPause", 1)
				tab.pause:Refresh()
				tab.pick.buttons[1]:Click()
				r:Sleep(0.3)
				r:Verdict(ns.db.wheelZoomAction == false and tab.step:IsVisible() and not tab.line:IsVisible(), "Smooth picked: its settings only")
				r:Shot("Wheel tab, Smooth", { behind = SettingsPanel })
				ns.TestKit.CloseSettings()
				SetCVar("cameraDistanceMaxZoomFactor", tostring(maxWas))
			end },
			-- (Run q12bf: a drive toward first person ended at 0.76. The dolly's,
			-- or does the game's own zoom stop there too? And what gets it in?)
			{ key = "dollyfloor", title = "the closest zoom: the game's own against a drive, and what gets on into first person",
				run = function(r)
				local OutStart, OutStop = _G.MoveViewOutStart, _G.MoveViewOutStop
				local InStart, InStop = _G.MoveViewInStart, _G.MoveViewInStop
				if not (OutStart and OutStop and InStart and InStop and ns.CallCameraFunction) then return r:Fail("no MoveViewInStart here") end
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				local rateWas = GetCVar("cameraDistanceRateMult")
				r:Keep("cvar:cameraDistanceRateMult", rateWas)
				SetCVar("cameraDistanceRateMult", "5")
				ns.shoulderTestHold = true
				r:Keep("hold", true)
				local zoomWas = Zoom()
				local function Halt() OutStart(0) InStart(0) InStop() OutStop() end
				local function Ask(fn, yards) if yards > 0 then ns.CallCameraFunction(fn, yards) end end
				local function Read(label)
					r:Sleep(0.6)
					r:Log(("FLOOR %s | GetCameraZoom %.3f"):format(label, Zoom()))
				end
				-- stop: the drive ends as the zoom gets to this (yards).
				local function Drive(stop, after)
					Halt()
					Ask("CameraZoomOut", 4 - Zoom())
					Ask("CameraZoomIn", Zoom() - 4)
					r:Sleep(0.8)
					local frame, done, began = 0, false, nil
					local sampler = CreateFrame("Frame")
					sampler:SetScript("OnUpdate", function()
						frame = frame + 1
						if done then return end
						if frame == 1 then return InStart(0) end
						began = began or GetTime()
						local t = GetTime() - began
						if (frame > 2 and Zoom() <= stop) or t >= 0.15 then
							done = true
							Halt()
							after()
						else
							InStart(2 * 4 * (1 - t / 0.15) / 0.15 / (tonumber(GetCVar("cameraZoomSpeed")) or 20))
						end
					end)
					r:Sleep(0.6)
					sampler:SetScript("OnUpdate", nil)
					Halt()
				end
				for round = 1, 2 do
					Halt()
					Ask("CameraZoomOut", 4 - Zoom())
					Ask("CameraZoomIn", Zoom() - 4)
					Read(("round %d from"):format(round))
					ns.CallCameraFunction("CameraZoomIn", 4)
					Read(("round %d game's own, 4 yd in"):format(round))
					ns.CallCameraFunction("CameraZoomIn", 1)
					Read(("round %d game's own, 1 more"):format(round))
					Drive(0, function() Ask("CameraZoomIn", Zoom()) end)
					Read(("round %d drive to 0, then the rest asked (as built)"):format(round))
					ns.CallCameraFunction("CameraZoomIn", 5)
					Read(("round %d ...then 5 more asked"):format(round))
					Drive(0, function() Ask("CameraZoomIn", 5) end)
					Read(("round %d drive to 0, then 5 asked at once"):format(round))
					Drive(1.5, function() Ask("CameraZoomIn", Zoom()) end)
					Read(("round %d drive to 1.5 only, then the rest asked"):format(round))
					Drive(1.5, function() Ask("CameraZoomIn", 5) end)
					Read(("round %d drive to 1.5 only, then 5 asked"):format(round))
				end
				Halt()
				Ask("CameraZoomOut", zoomWas - Zoom())
				Ask("CameraZoomIn", Zoom() - zoomWas)
				r:Sleep(0.8)
				SetCVar("cameraDistanceRateMult", tostring(rateWas))
				r:Keep("hold", nil)
				ns.shoulderTestHold = nil
				ns.ApplyShoulderCam()
				r:Verdict(true, "the closest zoom logged, both rounds")
			end },
			-- (Run qa7bf: a test's drive got into first person, Wheel Zoom's
			-- own stopped at 0.76 (q12bf). The real notch, the Shoulder Cam on
			-- and off, and what gets it in from there.)
			{ key = "dollystuck", title = "Wheel Zoom into first person: the real notch, Shoulder Cam on and off",
				run = function(r)
				local TAB = ns.WHEEL_ZOOM_TAB_KEY
				if not (TAB and ns.WheelDolly and ns.WantWheelZoom and ns.SmoothZoomClick and ns.CallCameraFunction) then return r:Fail("no dolly in this build") end
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamHeight", 0)
				r:Set(TAB, true)
				r:Set("wheelZoomGlide", 0.15)
				r:Set("wheelZoomStep", 8)
				r:Set("wheelZoomRate", 5)
				r:Set("outsideCineCameras", true)
				r:Set("outsideCineShoulder", true)
				local rateWas = GetCVar("cameraDistanceRateMult")
				r:Keep("cvar:cameraDistanceRateMult", rateWas)
				ns.ApplyShoulderCam()
				WaitUnpaused(r)
				if select(6, ns.SmoothZoomState()) ~= true then return r:Fail("Wheel Zoom not armed") end
				ns.shoulderTestHold = true
				r:Keep("hold", true)
				local zoomWas = Zoom()
				local function To(yards)
					local d = yards - Zoom()
					if math.abs(d) >= 0.01 then ns.CallCameraFunction(d > 0 and "CameraZoomOut" or "CameraZoomIn", math.abs(d)) end
					r:Sleep(1)
				end
				local function Offset(on)
					SetCVar("test_cameraOverShoulder", on and "1.7" or "0")
				end
				local offsetWas = GetCVar("test_cameraOverShoulder")
				for _, on in ipairs({ true, false }) do
					for _, from in ipairs({ 4, 12 }) do
						Offset(on)
						To(from)
						ns.SmoothZoomClick("CameraZoomIn")
						if from > 9 then r:Sleep(0.05) ns.SmoothZoomClick("CameraZoomIn") end
						r:Sleep(0.8)
						local line = { ("STUCK offset %s from %d | after the notch %.3f"):format(on and "on" or "off", from, Zoom()) }
						local function Try(label, fn)
							if Zoom() < 0.01 then return end
							fn()
							r:Sleep(0.6)
							line[#line + 1] = ("%s -> %.3f"):format(label, Zoom())
						end
						Try("the same asked again", function() CameraZoomIn(Zoom()) end)
						Try("5 asked", function() CameraZoomIn(5) end)
						Try("out 0.5 then 5 in", function() CameraZoomOut(0.5) CameraZoomIn(5) end)
						Try("our own call, 5 in", function() ns.CallCameraFunction("CameraZoomIn", 5) end)
						r:Log(table.concat(line, " | "))
					end
				end
				SetCVar("test_cameraOverShoulder", offsetWas)
				SetCVar("cameraDistanceRateMult", "5")
				To(zoomWas)
				SetCVar("cameraDistanceRateMult", tostring(rateWas))
				r:Keep("hold", nil)
				ns.shoulderTestHold = nil
				ns.ApplyShoulderCam()
				r:Verdict(true, "four flicks into first person logged")
			end },
			-- (2026-12-18, the DynamicCam audit: its Reactive Zoom drives the camera
			-- with MoveViewOutStart / InStart (a speed, as a share of cameraZoomSpeed)
			-- each frame, not with a goal from CameraZoomIn/Out, so it isn't under the
			-- game's own ~0.4 s ease that wheelspeed (q0612) saw under ours. Does
			-- the camera really arrive sooner that way, on Forever, and does
			-- cameraDistanceRateMult 3 or cameraZoomSpeed 50 matter? Bubble height =
			-- the camera; GetCameraZoom alone for the rest. Two clicks for the says.)
			{ key = "movespeed", title = "zoom by MoveViewOutStart (DynamicCam's way): how fast the camera arrives, against the game's own",
				run = function(r)
				local MoveViewOutStart, MoveViewOutStop = _G.MoveViewOutStart, _G.MoveViewOutStop
				local MoveViewInStart, MoveViewInStop = _G.MoveViewInStart, _G.MoveViewInStop
				if not (MoveViewOutStart and MoveViewOutStop and MoveViewInStart and MoveViewInStop and ns.CallCameraFunction
					and ns.SetHeldSpeed and ns.ReleaseSpeed) then return r:Fail("no MoveViewOutStart / ns.SetHeldSpeed here") end
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamHeight", 0)
				local rateWas = GetCVar("cameraDistanceRateMult")
				r:Keep("cvar:cameraDistanceRateMult", rateWas)
				r:Keep("cvar:chatBubbles", GetCVar("chatBubbles"))
				SetCVar("chatBubbles", "1")
				ns.ApplyShoulderCam()
				WaitUnpaused(r)
				ns.shoulderTestHold = true
				r:Keep("hold", true)
				SetCVar(PITCH, "0")
				local zoomWas = Zoom()
				local WHO, SPEED = "test:movespeed", "cameraZoomSpeed"
				ns.SetHeldSpeed(WHO, SPEED, 20)
				r:Log(("cameraZoomSpeed held at 20 for the run (yours put back), cameraDistanceRateMult %s (yours, put back), max zoom factor %s")
					:format(Text(rateWas), Text(GetCVar("cameraDistanceMaxZoomFactor"))))
				local function Halt() MoveViewOutStart(0) MoveViewInStart(0) MoveViewInStop() MoveViewOutStop() end
				local function To(yards)
					local z = Zoom()
					Halt()
					if math.abs(yards - z) > 0.05 then
						ns.CallCameraFunction(z < yards and "CameraZoomOut" or "CameraZoomIn", math.abs(yards - z))
					end
					r:Sleep(1.3)
				end
				local said, saidAt = 0, nil
				local function Fresh(need)
					if BubbleSpot() and saidAt and GetTime() - saidAt + need <= 10 then return true end
					said = said + 1
					r:Click(said == 1 and "Click Start: it says a line in /say, then zooms the camera in and out on its own for about "
						.. "a minute. Stand still, hands off." or "Click Say again: your line is fading. Then hands off.",
						function() SendLine("move speed " .. said) end, said == 1 and "Start" or "Say again")
					r:Sleep(0.6)
					saidAt = GetTime() - 0.6
					return BubbleSpot() ~= nil
				end
				local results = {}
				-- frame(t): what each frame does from the first (t seconds after it). From 6 yards, out unless way == "in".
				-- (Post-mortem 2026-12-18, runs qbb01/qa299: the stop calls didn't stop it, nine
				-- traces ran the camera to the farthest zoom. One MoveView trace that moved more
				-- than 3 yards (the most asked) ends the MoveView traces: logged, the rest skipped.)
				local runaway = false
				local function Trace(label, rate, speed, frame, secs, bubble)
					if runaway and label:find("MoveView", 1, true) then
						return r:Log(("MOVE skipped (a MoveView trace ran away): %s"):format(label))
					end
					SetCVar("cameraDistanceRateMult", tostring(rate))
					ns.SetHeldSpeed(WHO, SPEED, speed)
					To(6)
					if bubble and not Fresh(secs + 0.5) then bubble = false end
					local rows, began = {}, GetTime()
					local sampler = CreateFrame("Frame")
					sampler:SetScript("OnUpdate", function()
						local t = GetTime() - began
						frame(t)
						local y
						if bubble then local _, by = BubbleSpot() y = ns.TestSteps and ns.TestSteps.Num(by) or nil end
						rows[#rows + 1] = { t, Zoom(), y }
					end)
					r:Sleep(secs)
					sampler:SetScript("OnUpdate", nil)
					Halt()
					local function Read(col, still)
						if #rows < 3 or rows[1][col] == nil then return nil end
						local first, last = rows[1][col], rows[#rows][col]
						local total = last - first
						local out = { total = total, frames = 0 }
						for i = 2, #rows do
							if rows[i][col] == nil or rows[i - 1][col] == nil then return nil end
							if math.abs(rows[i][col] - rows[i - 1][col]) >= still then out.frames = out.frames + 1; out.last = rows[i][1] end
							if math.abs(total) > still then
								local f = (rows[i][col] - first) / total
								if not out.t10 and f >= 0.1 then out.t10 = rows[i][1] end
								if not out.t50 and f >= 0.5 then out.t50 = rows[i][1] end
								if not out.t90 and f >= 0.9 then out.t90 = rows[i][1] end
							end
						end
						return out
					end
					local function Fmt(v) return v and ("%.3f"):format(v) or "-" end
					local z, y = Read(2, 0.003), bubble and Read(3, 1 / 720) or nil
					r:Log(("MOVE rate %s speed %s | %s | GetCameraZoom %+.2f yd: 10%% %s 50%% %s 90%% %s last move %s, %s frames moved, %d frames%s"):format(
						tostring(rate), tostring(speed), label, z and z.total or 0, Fmt(z and z.t10), Fmt(z and z.t50), Fmt(z and z.t90),
						Fmt(z and z.last), z and z.frames or "-", #rows,
						y and (" | bubble height %+.4f: 10%% %s 50%% %s 90%% %s last move %s"):format(y.total, Fmt(y.t10), Fmt(y.t50), Fmt(y.t90), Fmt(y.last)) or ""))
					results[#results + 1] = { label = label, rate = rate, speed = speed, z = z, y = y, frames = #rows }
					if z and label:find("MoveView", 1, true) and math.abs(z.total) > 3 then
						runaway = true
						r:Log(("MOVE runaway: %s moved %+.2f yd (asked at most 3): the other MoveView traces are skipped"):format(label, z.total))
					end
				end
				-- A constant move: yards over dur seconds (the speed asked as a share of cameraZoomSpeed, as DynamicCam asks it), then stopped.
				local function Const(yards, dur, out)
					local started, stopped = false, false
					return function(t)
						if t < dur and not started then
							started = true
							local share = yards / dur / (tonumber(GetCVar(SPEED)) or 20)
							if out then MoveViewOutStart(share) else MoveViewInStart(share) end
						elseif t >= dur and not stopped then
							stopped = true
							Halt()
						end
					end
				end
				-- DynamicCam's shape: OutQuad over dur, its speed (the slope) set each frame as a share of cameraZoomSpeed.
				local function Quad(yards, dur)
					local stopped = false
					return function(t)
						if t < dur then
							MoveViewOutStart(2 * yards * (1 - t / dur) / dur / (tonumber(GetCVar(SPEED)) or 20))
						elseif not stopped then
							stopped = true
							Halt()
						end
					end
				end
				local function Own(yards) local done = false return function() if not done then done = true ns.CallCameraFunction("CameraZoomOut", yards) end end end
				-- First line: three bubble traces at rate 1.
				Trace("MoveViewOutStart constant, 2 yd over 0.1 s", 1, 20, Const(2, 0.1, true), 1.6, true)
				Trace("MoveViewOutStart OutQuad, 2 yd over 0.1 s (DynamicCam's)", 1, 20, Quad(2, 0.1), 1.6, true)
				Trace("game's own CameraZoomOut 1 yd", 1, 20, Own(1), 1.6, true)
				-- Second line: rate 3.
				Trace("game's own CameraZoomOut 1 yd", 3, 20, Own(1), 1.6, true)
				Trace("MoveViewOutStart OutQuad, 2 yd over 0.1 s (DynamicCam's)", 3, 20, Quad(2, 0.1), 1.6, true)
				Trace("MoveViewOutStart constant, 2 yd over 0.1 s", 3, 20, Const(2, 0.1, true), 1.6, true)
				-- GetCameraZoom only: other sizes, the way in, and cameraZoomSpeed 50.
				Trace("MoveViewOutStart constant, 1 yd over 0.1 s", 1, 20, Const(1, 0.1, true), 1.4, false)
				Trace("MoveViewOutStart constant, 3 yd over 0.1 s", 1, 20, Const(3, 0.1, true), 1.4, false)
				Trace("MoveViewOutStart constant, 2 yd over 0.2 s", 1, 20, Const(2, 0.2, true), 1.4, false)
				Trace("MoveViewOutStart constant, 2 yd over 0.1 s", 1, 50, Const(2, 0.1, true), 1.4, false)
				Trace("MoveViewOutStart OutQuad, 2 yd over 0.1 s (DynamicCam's)", 1, 50, Quad(2, 0.1), 1.4, false)
				SetCVar("cameraDistanceRateMult", tostring(rateWas or "1"))
				ns.ReleaseSpeed(WHO, SPEED)
				r:Keep("hold", nil)
				ns.shoulderTestHold = nil
				To(zoomWas)
				ns.ApplyShoulderCam()
				local function Last(label, rate, speed)
					for _, x in ipairs(results) do
						if x.label == label and x.rate == rate and x.speed == speed and x.y then return x.y.last, x.y.t90, x.z and x.z.total end
					end
				end
				local function S(v) return v and ("%.2f s"):format(v) or "-" end
				local ml, m90, mz = Last("MoveViewOutStart constant, 2 yd over 0.1 s", 1, 20)
				local ql, q90, qz = Last("MoveViewOutStart OutQuad, 2 yd over 0.1 s (DynamicCam's)", 1, 20)
				local gl, g90, gz = Last("game's own CameraZoomOut 1 yd", 1, 20)
				r:Log(("ANSWER the camera by your bubble at rate 1: MoveView constant 2 yd (went %s) 90%% by %s, stopped %s | OutQuad 2 yd (went %s) 90%% by %s, stopped %s | game's own 1 yd (went %s) 90%% by %s, stopped %s")
					:format(mz and ("%+.2f"):format(mz) or "-", S(m90), S(ml), qz and ("%+.2f"):format(qz) or "-", S(q90), S(ql),
					gz and ("%+.2f"):format(gz) or "-", S(g90), S(gl)))
				local enough = (#results == 11 or runaway)
				for _, x in ipairs(results) do enough = enough and x.frames > 20 and x.z ~= nil end
				r:Verdict(enough, ("traced %d of 11 zooms, each over 20 frames and moving more than 0.3 yd"):format(#results))
			end },
			{ key = "zoomglide", title = "zoom asks: does the camera glide at the zoom speed, or only GetCameraZoom step?",
				run = function(r)
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				if not (ns.SetHeldSpeed and ns.ReleaseSpeed) then return r:Fail("no ns.SetHeldSpeed / ns.ReleaseSpeed") end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamHeight", 0)
				r:Keep("cvar:chatBubbles", GetCVar("chatBubbles")) -- (yours back: putBack)
				SetCVar("chatBubbles", "1")
				WaitUnpaused(r)
				local zoomWas = Zoom()
				ns.shoulderTestHold = true
				r:Keep("hold", true)
				SetCVar(PITCH, "0")
				local WHO, SPEED = "test:zoomglide", "cameraZoomSpeed"
				local function ToZoom(want)
					ns.SetHeldSpeed(WHO, SPEED, 20)
					local z = Zoom()
					if math.abs(want - z) > 0.05 then
						ns.CallCameraFunction(z < want and "CameraZoomOut" or "CameraZoomIn", math.abs(want - z))
					end
					r:Sleep(1.2)
				end
				ToZoom(6)
				local said, saidAt = 0, nil
				local function Fresh(need)
					if BubbleSpot() and saidAt and GetTime() - saidAt + need <= 10 then return true end
					said = said + 1
					r:Click(said == 1 and "Click Start: it says a line in /say, then zooms the camera in and out on its own "
						.. "for about 15 seconds. Stand still, hands off." or "Click Say again: your line is fading. Then hands off.",
						function() SendLine("zoom glide " .. said) end, said == 1 and "Start" or "Say again")
					r:Sleep(0.6)
					saidAt = GetTime() - 0.6
					return BubbleSpot() ~= nil
				end
				-- One trace: the speed held, then asks (n of size, every gap s, way),
				-- your bubble's y, GetCameraZoom and the speed read back each frame.
				local found = {}
				local function Glide(label, speed, n, size, gap, way, secs)
					if not Fresh(secs + 0.5) then return r:Log(label .. ": no bubble to read") end
					ns.SetHeldSpeed(WHO, SPEED, speed)
					r:Sleep(0.3)
					local rows, began, asked = {}, GetTime(), 0
					local sampler = CreateFrame("Frame")
					sampler:SetScript("OnUpdate", function()
						local t = GetTime() - began
						if asked < n and t >= asked * gap then
							asked = asked + 1
							ns.CallCameraFunction(way, size)
						end
						local _, y = BubbleSpot()
						if type(y) == "number" then rows[#rows + 1] = { t, y, Zoom(), tonumber(GetCVar(SPEED)) or -1 } end
					end)
					r:Sleep(secs)
					sampler:SetScript("OnUpdate", nil)
					local line = {}
					for i, row in ipairs(rows) do
						line[#line + 1] = ("%.3f:%.4f/%.3f/%.2f"):format(row[1], row[2], row[3], row[4])
						if #line == 30 or i == #rows then
							r:Log(("  %s frames (t:y/zoom/speed) %s"):format(label, table.concat(line, " ")))
							line = {}
						end
					end
					-- Each: when 90% of its move was there, and in how many frames it
					-- moved (y: a pixel's worth, 1/720; zoom: a thousandth).
					local function Read(col, still)
						if #rows < 3 then return nil end
						local total = rows[#rows][col] - rows[1][col]
						local at90, movedIn = nil, 0
						for i = 2, #rows do
							if not at90 and math.abs(total) > 1e-6 and (rows[i][col] - rows[1][col]) / total >= 0.9 then at90 = rows[i][1] end
							if math.abs(rows[i][col] - rows[i - 1][col]) >= still then movedIn = movedIn + 1 end
						end
						return { total = total, at90 = at90, movedIn = movedIn }
					end
					local y, z = Read(2, 1 / 720), Read(3, 0.001)
					local text = ("%s: %d frames; your height %+.4f, 90%% by %s s, moved in %s frames | GetCameraZoom %+.3f, "
						.. "90%% by %s s, moved in %s frames"):format(label, #rows, y and y.total or 0,
						y and y.at90 and ("%.2f"):format(y.at90) or "-", y and y.movedIn or "-", z and z.total or 0,
						z and z.at90 and ("%.2f"):format(z.at90) or "-", z and z.movedIn or "-")
					r:Log("GLIDE " .. text)
					found[#found + 1] = { label = label, y = y, z = z, frames = #rows }
					r:Sleep(0.4)
				end
				Glide("one 1.0 in, speed 0.5", 0.5, 1, 1.0, 0, "CameraZoomIn", 2.8)
				Glide("ten 0.1 out 0.2 s apart, speed 0.5", 0.5, 10, 0.1, 0.2, "CameraZoomOut", 2.6)
				Glide("ten 0.1 in 0.2 s apart, speed 20", 20, 10, 0.1, 0.2, "CameraZoomIn", 2.6)
				Glide("one 1.0 out, speed 20", 20, 1, 1.0, 0, "CameraZoomOut", 1.2)
				ns.ReleaseSpeed(WHO, SPEED)
				r:Keep("hold", nil)
				ns.shoulderTestHold = nil
				local z = Zoom()
				if math.abs(zoomWas - z) > 0.1 then ns.CallCameraFunction(z < zoomWas and "CameraZoomOut" or "CameraZoomIn", math.abs(zoomWas - z)) end
				ns.ApplyShoulderCam()
				-- The answer, from the one 1.0 ask at 0.5 (a 2 s glide if the speed holds):
				local one = found[1]
				if one and one.y and one.z and one.y.at90 and one.z.at90 then
					local glides = one.y.at90 > 1.0
					r:Log(("ANSWER at zoom speed 0.5, one 1.0 ask: your height 90%% by %.2f s, GetCameraZoom by %.2f s: the camera "
						.. "%s; GetCameraZoom %s"):format(one.y.at90, one.z.at90, glides and "GLIDES at the speed" or "lands it at once",
						math.abs(one.z.at90 - one.y.at90) < 0.2 and "follows the camera" or "does NOT follow the camera (the goal?)"))
				end
				local enough = #found == 4
				for _, f in ipairs(found) do enough = enough and f.frames > 20 end
				r:Verdict(enough, ("traced %d of 4 zooms, each over 20 frames"):format(#found))
			end },
			-- (2026-12-11, run q2a1d: a 0.1 zoom ask lands at once whatever
			-- cameraZoomSpeed, a 1.0 at 0.5 glides (rule forever.camera.small-zoom-
			-- lands-at-once). Where does gliding start, by size or by the time the
			-- speed would take? And an ask made mid-glide: at once, or joined to
			-- the glide? GetCameraZoom each frame (it follows the camera, q2a1d):
			-- single asks at speed 0.5 and 2, back and forth round 6 yards.)
			{ key = "zoomsize", title = "zoom asks: from what size the camera glides, and an ask mid-glide",
				handsOff = true, run = function(r)
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				if not (ns.SetHeldSpeed and ns.ReleaseSpeed) then return r:Fail("no ns.SetHeldSpeed / ns.ReleaseSpeed") end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamHeight", 0)
				WaitUnpaused(r)
				local zoomWas = Zoom()
				ns.shoulderTestHold = true
				r:Keep("hold", true)
				local WHO, SPEED = "test:zoomglide", "cameraZoomSpeed" -- (putBack lets this one go)
				ns.SetHeldSpeed(WHO, SPEED, 20)
				do
					local z = Zoom()
					if math.abs(6 - z) > 0.05 then ns.CallCameraFunction(z < 6 and "CameraZoomOut" or "CameraZoomIn", math.abs(6 - z)) end
					r:Sleep(1)
				end
				local results, way = {}, "CameraZoomIn"
				-- One ask (and an extra one at extraAt s, if given), GetCameraZoom each
				-- frame till it's been still 0.3 s (5 s at most).
				local function One(speed, size, extraAt, extra)
					ns.SetHeldSpeed(WHO, SPEED, speed)
					r:Sleep(0.3)
					local rows, began, extraSent = {}, GetTime(), false
					local z0 = Zoom()
					ns.CallCameraFunction(way, size)
					local sampler = CreateFrame("Frame")
					sampler:SetScript("OnUpdate", function()
						local t = GetTime() - began
						if extraAt and not extraSent and t >= extraAt then
							extraSent = true
							rows.extraFrom = #rows + 1
							ns.CallCameraFunction(way, extra)
						end
						rows[#rows + 1] = { t, Zoom() }
					end)
					local stillSince = GetTime()
					local last = Zoom()
					repeat
						r:Sleep(0)
						local z = Zoom()
						if math.abs(z - last) > 0.0005 then stillSince, last = GetTime(), z end
					until (GetTime() - stillSince >= 0.3 and (not extraAt or extraSent)) or GetTime() - began > 5
					sampler:SetScript("OnUpdate", nil)
					local total = math.abs(rows[#rows][2] - z0)
					local biggest, moved, at90, prev = 0, 0, nil, z0
					for _, row in ipairs(rows) do
						local d = math.abs(row[2] - prev)
						if d > 0.0005 then moved = moved + 1 end
						biggest = math.max(biggest, d)
						if not at90 and total > 0 and math.abs(row[2] - z0) >= 0.9 * total then at90 = row[1] end
						prev = row[2]
					end
					-- (The extra ask mid-glide: the biggest one-frame move from its frame on.)
					local extraJump = 0
					if rows.extraFrom then
						for i = math.max(2, rows.extraFrom), math.min(#rows, rows.extraFrom + 3) do
							extraJump = math.max(extraJump, math.abs(rows[i][2] - rows[i - 1][2]))
						end
					end
					local line = {}
					for i, row in ipairs(rows) do
						if i % 2 == 1 or i == #rows then line[#line + 1] = ("%.3f:%.3f"):format(row[1], row[2]) end
					end
					local label = ("speed %.1f, ask %.2f%s"):format(speed, size, extraAt and (" + %.2f at %.1f s"):format(extra, extraAt) or "")
					r:Log(("  %s frames (t:zoom, every 2nd) %s"):format(label, table.concat(line, " ")))
					local atOnce = biggest >= 0.9 * size
					local text = ("%s: moved %.3f in %d frames, biggest frame %.3f (%s), 90%% by %s s%s"):format(label, total, moved,
						biggest, atOnce and "AT ONCE" or "glides", at90 and ("%.2f"):format(at90) or "-",
						extraAt and (", the extra's biggest frame %.3f (%s)"):format(extraJump, extraJump >= 0.9 * extra and "at once"
						or "joined the glide") or "")
					r:Log("SIZE " .. text)
					results[#results + 1] = { frames = #rows, text = text }
					way = way == "CameraZoomIn" and "CameraZoomOut" or "CameraZoomIn"
					r:Sleep(0.3)
				end
				for _, size in ipairs({ 0.12, 0.16, 0.2, 0.3, 0.5, 0.7 }) do One(0.5, size) end
				for _, size in ipairs({ 0.2, 0.5, 1.0, 2.0 }) do One(2, size) end
				One(0.5, 1.0, 0.5, 0.1)
				One(0.5, 1.0)
				ns.ReleaseSpeed(WHO, SPEED)
				r:Keep("hold", nil)
				ns.shoulderTestHold = nil
				local z = Zoom()
				if math.abs(zoomWas - z) > 0.1 then ns.CallCameraFunction(z < zoomWas and "CameraZoomOut" or "CameraZoomIn", math.abs(zoomWas - z)) end
				ns.ApplyShoulderCam()
				local enough = #results == 12
				for _, res in ipairs(results) do enough = enough and res.frames > 5 end
				r:Verdict(enough, ("traced %d of 12 asks"):format(#results))
			end },
			-- (2026-12-10, the user: the Follow HUD's 330 was set with no tilt,
			-- "follow, with floor": Frames follow you takes the frames down with
			-- the tilt's drop (rule forever.dynamicpitch.pad-curve), no lower than
			-- the action bars' top plus Lowest point ("a floor setting that
			-- defaults to action bars top"; a fixed 80 left the PRD over your
			-- legs at 25%, run qec03). At 0%, 25%, 100%, and 100% with +100; then
			-- the slider on the Follow HUD tab.)
			{ key = "follow", title = "Frames follow you: the frames down with Vertical offset, no lower than the floor",
				handsOff = true, run = function(r)
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				local tilt = ns.ShoulderTilt
				if not (tilt and tilt.Lift) then return r:Fail("no ns.ShoulderTilt.Lift: the drop isn't in this build") end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamFrames", true)
				r:Set("shoulderCamFollowCast", true)
				r:Set("shoulderCamFramesHeight", 0)
				r:Set("shoulderCamFramesStrength", 1)
				-- (The frame that moves: the cast bar, or what it hangs on up to the
				-- screen. Run qec03: it hung on the PRD, its own y never changed.)
				local bar = _G.PlayerCastingBarFrame
				local function BarY()
					local frame = bar
					for _ = 1, 6 do
						local ok, _, to, _, _, y = pcall(frame.GetPoint, frame, 1)
						if not ok or type(y) ~= "number" or (issecretvalue and issecretvalue(y)) then return nil end
						if not to or to == UIParent or type(to) ~= "table" or not to.GetPoint then
							return y, (frame.GetName and frame:GetName()) or "?"
						end
						frame = to
					end
				end
				-- (The lowest of the cast bar and what it hangs on, shown: UIParent's units.)
				local function Lowest()
					local low, frame = nil, bar
					for _ = 1, 6 do
						if not frame then break end
						if frame.IsVisible and frame:IsVisible() then
							local bottom = tilt.Edge(frame, false)
							if bottom and (not low or bottom < low) then low = bottom end
						end
						local ok, _, to = pcall(frame.GetPoint, frame, 1)
						if not ok or not to or to == UIParent or type(to) ~= "table" or not to.GetPoint then break end
						frame = to
					end
					return low
				end
				-- One Vertical offset and Lowest point, settled: the drop either all of
				-- the tilt's, or stopped at the floor; never under it.
				local ys, tilts = {}, {}
				local function Look(height, gap, label)
					r:Set("shoulderCamHeight", height)
					r:Set("shoulderCamFramesFloor", gap)
					ns.ApplyShoulderCam()
					r:Sleep(3) -- (the tilt eased in and settled, the frames eased after it)
					local zoom = GetCameraZoom and GetCameraZoom() or 8
					local d = Debug()
					local want = tilt.Lift(zoom, 1)
					local floorY = tilt.BarsTop() + gap
					-- (The follower's own lowest followed frame, as its floor reads it;
					-- run qcb55 read only the cast bar's chain and missed one 32 lower.)
					local low = d.followLowest or (bar and Lowest())
					local y, mover
					if bar then y, mover = BarY() end
					r:Log(("ANSWER %s: zoom %.1f, pad %s, tilt k %s, the frames' drop %s (the tilt's %.1f, the rule's %.1f%% of half "
						.. "the screen; UI %.0f tall), the bars' top %.1f, the floor %.1f, the lowest frame (%s)'s bottom %s, the "
						.. "mover %s's y %s (its own scale)"):format(label, zoom, Text(GetCVar(PAD)), Text(tilt.k), Text(d.followTilt), want,
						tilt.Drop(height, zoom), UIParent:GetHeight(), tilt.BarsTop(), floorY, Text(d.followLowestName), Text(low),
						Text(mover), Text(y)))
					local drop = type(d.followTilt) == "number" and d.followTilt or nil
					local full = drop and math.abs(drop - want) < 1
					local atFloor = drop and drop > want and low and math.abs(low - floorY) < 2
					r:Verdict(drop and (full or atFloor) and (drop >= 0 or not low or low >= floorY - 2),
						("%s: the drop %s, %s, the lowest frame at %s, the floor %.1f"):format(label, Text(drop),
						full and "all of the tilt's" or atFloor and "stopped at the floor" or ("neither (the tilt's %.1f)"):format(want),
						Text(low), floorY))
					r:Shot(("%s, Frames follow you"):format(label))
					return low, drop, low, floorY
				end
				-- (ys: the lowest frame's bottom, UIParent's units, as the drop is; the
				-- mover's own point is in its own scale, 1.25x here, run qcb55.)
				for _, height in ipairs({ 0, 0.25, 1 }) do
					ys[height], tilts[height] = Look(height, 0, ("Vertical offset %d%%"):format(height * 100))
				end
				if ys[0] and ys[1] then
					r:Verdict(math.abs((ys[1] - ys[0]) - (tilts[1] - tilts[0])) < 1.5,
						("the frames moved by the drop: %.1f at 100%% against 0%%, the drop %.1f"):format(ys[1] - ys[0],
						tilts[1] - tilts[0]))
				else
					r:Log("the lowest frame not readable here: the moving checked on the drop alone")
				end
				-- Lowest point +100 at 100%: the frames stop 100 higher.
				local _, _, low, floorY = Look(1, 100, "Vertical offset 100%, Lowest point +100")
				r:Verdict(low and (low >= floorY - 2), ("Lowest point +100: the lowest frame %s, at or over %.1f"):format(Text(low),
					floorY))
				-- Its slider on the Shoulder Cam tab, under Vertical offset (mock C, 2026-12-11:
				-- on the Follow HUD tab under Follow strength before), nothing over it.
				local page, host = Open(r, 1)
				if not page then return end
				local slider, vertical = Find(host, "shoulderCamFramesFloor"), Find(host, "shoulderCamHeight")
				local panel = SettingsPanel or UIParent
				r:Verdict(slider and slider:IsVisible() and vertical and Top(slider) < Top(vertical)
					and #r:Overlaps(slider, panel) == 0, ("Lowest point shown under Vertical offset, nothing over it (%s)")
					:format(slider and table.concat(r:Overlaps(slider, panel), ", ") or "not found"))
				r:Shot("Shoulder Cam tab: Lowest point under Vertical offset", { behind = panel })
				ns.TestKit.CloseSettings()
			end },
			-- (2026-12-11, the user picked mock A: each Follow HUD row has its own
			-- Up/down and Left/right; Left/right flips with the shoulder; "all elements
			-- should be based off a default anchor point not each other": a frame's
			-- own values move only it, and the PRD no longer lines up under the cast
			-- bar. Offline: shoulderfollowmatrix.lua's own-place cells. Here: the real
			-- cast bar and PRD, whatever hangs on what on this client, then the row.)
			{ key = "ownplace", title = "Follow HUD rows: each frame's own Up/down and Left/right, from its own place",
				handsOff = true, run = function(r)
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				local function First(names)
					for _, name in ipairs(names) do
						local f = _G[name]
						if type(f) == "table" and f.GetCenter and f.GetNumPoints and f:GetNumPoints() > 0 then return f, name end
					end
				end
				local bar, barName = First({ "PlayerCastingBarFrame", "CastingBarFrame", "GamepadPlayerCastingBarFrame" })
				local prd, prdName = First({ "PersonalResourceDisplayFrame", "CinematicPersonalResource" })
				if not bar then return r:Fail("no cast bar with a place on this client") end
				for _, key in ipairs({ "shoulderCamFollowCastAcross", "shoulderCamFollowCastHeight", "shoulderCamFollowPRDAcross",
					"shoulderCamFollowPRDHeight" }) do r:Set(key, 0) end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				r:Set("shoulderCamFrames", true)
				r:Set("shoulderCamFollowCast", true)
				r:Set("shoulderCamFollowPRD", true)
				r:Set("shoulderCamFramesHeight", 0)
				r:Set("shoulderCamFramesStrength", 1)
				r:Set("shoulderCamHeight", 0) -- (no Vertical offset drop: the heights are the rows' alone)
				r:Set("shoulderCamSide", "right")
				ns.ApplyShoulderCam()
				r:Sleep(3)
				-- (Middles in UIParent's units, from the screen's middle across.)
				local function At(f)
					if not f then return nil end
					local x, y = f:GetCenter()
					if type(x) ~= "number" or (issecretvalue and (issecretvalue(x) or issecretvalue(y))) then return nil end
					local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
					return x * s - UIParent:GetWidth() / 2, y * s
				end
				local function Say(label)
					local bx, by = At(bar)
					local px, py = At(prd)
					r:Log(("ANSWER %s: %s at %s,%s; %s at %s,%s"):format(label, barName, Text(bx), Text(by), Text(prdName),
						Text(px), Text(py)))
					if ns.ShoulderFollowDebug then
						for _, line in ipairs((ns.ShoulderFollowDebug())) do r:Log(label .. ":   " .. line) end
					end
					return bx, by, px, py
				end
				local function Near(a, b, want) return a and b and math.abs((a - b) - want) < 3 end
				-- (The driver's rest, for run qcba4's stall: 4 s with no look after r:Set while settled.)
				local function Drive(label)
					local s = ns.ShoulderDriveState and ns.ShoulderDriveState()
					if not s then return r:Log("DRIVE " .. label .. ": no ns.ShoulderDriveState") end
					r:Log(("DRIVE %s: follow %s resting %s asleep %s shown %s dueAt-now %s nextLook-now %s steady %s restLooked %s "
						.. "zoomSame %s padOn %s"):format(label, Text(s.follow), Text(s.resting), Text(s.asleep), Text(s.shown),
						Text(s.dueAt and s.dueAt - s.now), Text(s.nextLook and s.nextLook - s.now), Text(s.steady),
						Text(s.restLooked), Text(s.zoomSame), Text(s.padOn)))
				end
				-- (Moved as a player does: the row's slider on the Follow HUD tab, its own
				-- change script and all (it wakes the follower since qcba4), the window then
				-- closed. least: the slider's lowest, its own scale running from 0.)
				local function Slide(moves)
					local page, host = Open(r, 3)
					if not page then return false end
					for _, move in ipairs(moves) do
						local control = Find(host, move[1])
						if not control then
							ns.TestKit.CloseSettings()
							r:Fail("no slider for " .. move[1] .. " on the Follow HUD tab")
							return false
						end
						control:SetValue(move[2] - move[3])
					end
					ns.TestKit.CloseSettings()
					return true
				end
				-- Probe (log only): a row changed with no wake, settled, the driver's rest every half second.
				Drive("settled, before")
				local probeAt = At(bar)
				r:Set("shoulderCamFollowCastAcross", 100)
				local lookedAt
				for i = 1, 6 do
					r:Sleep(0.5)
					Drive(("r:Set +100, %.1f s"):format(i * 0.5))
					local x = At(bar)
					if not lookedAt and x and probeAt and math.abs(x - probeAt) > 1 then lookedAt = i * 0.5 end
				end
				r:Log(("ANSWER probe: a row set with no wake moved the cast bar %s"):format(lookedAt and ("after %.1f s"):format(lookedAt)
					or "not in 3 s"))
				if not Slide({ { "shoulderCamFollowCastAcross", 0, -300 } }) then return end
				r:Sleep(1.5)
				local bx0, by0, px0, py0 = Say("right shoulder, all 0")
				-- The cast bar's own Left/right +100 and Up/down +40: it alone moves.
				if not Slide({ { "shoulderCamFollowCastAcross", 100, -300 }, { "shoulderCamFollowCastHeight", 40, -300 } }) then return end
				r:Sleep(1.5)
				local bx1, by1, px1, py1 = Say("cast bar +100 across, +40 up")
				r:Verdict(Near(bx1, bx0, 100) and Near(by1, by0, 40), ("the cast bar 100 right and 40 up (%s, %s)")
					:format(Text(bx1 and bx0 and bx1 - bx0), Text(by1 and by0 and by1 - by0)))
				if prd then
					r:Verdict(Near(px1, px0, 0) and Near(py1, py0, 0), ("the PRD stays on its own place (%s, %s)")
						:format(Text(px1 and px0 and px1 - px0), Text(py1 and py0 and py1 - py0)))
					-- The PRD's own Left/right -60: it alone moves; the cast bar stays.
					if not Slide({ { "shoulderCamFollowPRDAcross", -60, -300 } }) then return end
					r:Sleep(1.5)
					local bx2, by2, px2 = Say("PRD -60 across")
					r:Verdict(Near(px2, px1, -60), ("the PRD 60 left (%s)"):format(Text(px2 and px1 and px2 - px1)))
					r:Verdict(Near(bx2, bx1, 0) and Near(by2, by1, 0), ("the cast bar stays where its own values put it (%s, %s)")
						:format(Text(bx2 and bx1 and bx2 - bx1), Text(by2 and by1 and by2 - by1)))
					-- All frames' Left/right +30 (mock C, 2026-12-11): every frame 30 right, once
					-- (one hung on another gets it through that one, not twice).
					if not Slide({ { "shoulderCamFramesAcross", 30, -200 } }) then return end
					r:Sleep(1.5)
					local bx3, _, px3 = Say("All frames +30 across")
					r:Verdict(Near(bx3, bx2, 30) and Near(px3, px2, 30), ("All frames: the cast bar and the PRD each 30 right (%s, %s)")
						:format(Text(bx3 and bx2 and bx3 - bx2), Text(px3 and px2 and px3 - px2)))
					if not Slide({ { "shoulderCamFramesAcross", 0, -200 } }) then return end
				else
					r:Log("no PRD with a place here: its checks left out")
				end
				-- Left shoulder: the cast bar's Left/right +100 is 100 LEFT of its place there.
				r:Set("shoulderCamSide", "left")
				ns.ApplyShoulderCam()
				r:Sleep(3.5) -- (the swap, 1.5 s by default, and the ease after)
				local bxL1 = Say("left shoulder, cast bar +100")
				-- (Through the slider too: r:Set here, no wake, moved nothing in 1.5 s in
				-- run q8ec9 while the probe's r:Set moved in 0.5 s: the resting driver's
				-- pick-up of an unwoken change varies, not known why.)
				if not Slide({ { "shoulderCamFollowCastAcross", 0, -300 } }) then return end
				r:Sleep(1.5)
				local bxL0 = Say("left shoulder, cast bar 0")
				r:Verdict(Near(bxL1, bxL0, -100), ("left shoulder: Left/right +100 is 100 to the left (%s)")
					:format(Text(bxL1 and bxL0 and bxL1 - bxL0)))
				r:Set("shoulderCamSide", "right")
				ns.ApplyShoulderCam()
				-- Follow HUD's Move on the cast bar: its own Up/down and Left/right, nothing over them.
				local page = Open(r, "hud")
				if not page then return end
				page.Frame("shoulderCamFollowCast")
				r:Sleep(0.3)
				local panel, controls = SettingsPanel or UIParent, page.P.controls
				for _, name in ipairs({ "shoulderCamFollowCastHeight", "shoulderCamFollowCastAcross" }) do
					local control = controls[name]
					local hits = control and control:IsVisible() and r:Overlaps(control, panel) or { "not shown" }
					r:Verdict(#hits == 0, name .. " shown, nothing over it " .. table.concat(hits, ", "))
				end
				r:Verdict(not controls.shoulderCamFramesHeight:IsVisible(), "All frames' sliders away while Cast bar is picked")
				r:Shot("Follow HUD: Cast bar's own place", { behind = panel })
				ns.TestKit.CloseSettings()
			end },
			-- (The user, 2026-12-10, "Fix 1": walking out a door turning the
			-- view, the way back in stopped and went on up to three times (log
			-- 11:44:31-37, "coming back in waits: you're moving the camera").
			-- It waits for you now only after one of our cameras. Paused by its
			-- Show in row as indoors is (and Back after's wait, yours), then back
			-- while you really turn the camera: it comes all the way in with no
			-- hold. Offline: shoulderdrivematrix.lua's two "back in" lines.)
			{ key = "turnback", title = "paused by Show in, back in while you turn the camera: no stop on the way", run = function(r)
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				local function Turning() return ns.IsMouseOnCamera and ns.IsMouseOnCamera() or false end
				r:Set("shoulderCam", true)
				r:Set("shoulderCamAlways", true)
				ns.ApplyShoulderCam()
				r:Sleep(2)
				ns.db.frameRules = ns.db.frameRules or {}
				r:Keep("rule:" .. SHOULDER_ROW, ns.db.frameRules[SHOULDER_ROW])
				ns.db.frameRules[SHOULDER_ROW] = ""
				r:Set("shoulderCamAlways", false)
				ns.ApplyShoulderCam()
				local pauseTime = tonumber(ns.db.shoulderCamPauseTime) or 1.5
				r:Sleep(pauseTime + 1)
				r:Verdict(Debug().paused == "show in" and (ns.ShoulderBlendShare() or 1) <= 0,
					("paused by its Show in row, all the way out (%s, share %.2f)"):format(Text(Debug().paused),
					ns.ShoulderBlendShare() or -1))
				-- The one real action: turning the camera with the mouse, held
				-- all through the way back in.
				r:WaitFor("HOLD the RIGHT mouse button on the world and keep turning slowly. KEEP HOLDING till the box says let go.",
					{ check = Turning })
				r:Set("shoulderCamAlways", true)
				ns.ApplyShoulderCam()
				local backAfter = math.max(0, tonumber(ns.db.shoulderCamBackAfter) or 0)
				r:Prompt("Keep HOLDING and turning slowly: it's coming back over your shoulder.", nil,
					backAfter + pauseTime + 2)
				-- (stop: the longest time the share sat still once moving and
				-- before all the way in, read off the share itself, 2026-12-10:
				-- the hold for your mouse, and its debug field, are gone. Over
				-- the driver's 0.2 s POLL is a stop.)
				local from, rows, turned, inAt, inTurning, cameFrom = GetTime(), 0, 0, nil, nil, nil
				local lastShare, stillFrom, stop = nil, nil, 0
				while GetTime() - from < backAfter + pauseTime + 2 do
					r:Sleep(0)
					rows = rows + 1
					local d, turning, share = Debug(), Turning(), ns.ShoulderBlendShare() or 0
					cameFrom = d.backFrom or cameFrom
					if turning then turned = turned + 1 end
					if not inAt and share >= 0.999 then
						inAt, inTurning = GetTime() - from, turning
					end
					if not inAt and share > 0 then
						if share ~= lastShare then stillFrom = GetTime() end
						stop = math.max(stop, GetTime() - (stillFrom or GetTime()))
					end
					lastShare = share
				end
				r:Prompt("Let go now.", nil, 2, nil, true)
				r:Log(("back in: %d frames, you turning in %d, longest stop on the way %.2f s, all the way in at %s s (Back "
					.. "after %.1f, Pause time %.1f), you turning then %s, came back from %s"):format(rows, turned, stop,
					inAt and ("%.2f"):format(inAt) or "never", backAfter, pauseTime, Text(inTurning), Text(cameFrom)))
				r:Require(turned >= rows * 0.8, ("you turned the camera through the way back in (%d of %d frames)"):format(turned,
					rows))
				r:Verdict(stop <= 0.3, ("the way back in never stopped for you (longest still %.2f s)"):format(stop))
				r:Verdict(inAt and inAt <= backAfter + pauseTime + 1 and inTurning,
					("all the way in while you turned, by Back after + Pause time + 1 s (%s s)"):format(inAt
					and ("%.2f"):format(inAt) or "never"))
			end },
		},
	})
end

-- /cine debug shoulderclose: where you sit on screen up close. A player
-- (2026-12-10): "Wish it would keep the camera over the shoulder when you
-- zoom in a bit ... Right now it just keeps my character dead center."
-- SpotYards eased the offset to the middle closer than 4 yards (SPOT_EASE,
-- 1 to 4); run q4b28 measured that against an ease of 0 to 1 yard, which
-- held your spot, and it's been the Shoulder Cam's own since 2026-12-10. So
-- now: the Shoulder Cam as is (now) against the old 1 to 4 (old, set by
-- ns.ShoulderTestEase), off your chat bubble. The bubble tracks you only
-- from 2.5 yards out and never after first person (rule
-- forever.chatbubble.close-zoom-unreadable, run q59ff), so it's read at 5 to
-- 2.5 yards and 2 yards and in are screenshots. Both eases read at each
-- stop, back to back, so one bubble does a whole step.
--   1 stops   at 5, 4, 3.5, 3 and 2.5 yards: your x, now and old, the
--             offset written, the pause reason; then shots at 2.5, 2 and
--             1.5 yards, now only (old's: run q4b28) (hands off)
--   2 sweep   now and old: 5 to 1.5 yards in 0.5 yard notches and
--             back, each frame's x (2.5 yards and out judged): a jump?
-- Two clicks (Say it, once a step); again only if the bubble runs out.
-- (Proven in run q59ff: offset 0 reads x 0.000 from 8 to 2.5 yards, so the
-- middle is 0 and its pass is left out.)
-- Cost: test only; the player copy's one change is two field reads in
-- SpotYards.
do
	local STOPS = { 5, 4, 3.5, 3, 2.5 }
	local SHOTS = { 2.5, 2, 1.5 }
	local READABLE = 2.4 -- yards: the bubble's reads closer than this aren't you
	local EASES = {
		{ key = "now", label = "now (eased under 1 yard)", shots = true },
		-- (Its shots proven in run q4b28: in the middle at 2 and 1.5 yards.)
		{ key = "old", label = "the old ease (1-4 yards)", from = 1, to = 4 },
	}
	local sampler
	local function Release()
		if sampler then sampler:SetScript("OnUpdate", nil) end
		if ns.ShoulderTestEase then ns.ShoulderTestEase() end
	end
	local function ZoomTo(r, yards)
		local d = yards - Zoom()
		if math.abs(d) > 0.05 then ns.CallCameraFunction(d > 0 and "CameraZoomOut" or "CameraZoomIn", math.abs(d)) end
		r:Sleep(1.0) -- (the glide, and SeenZoom's ease after it)
	end
	local function Ease(r, ease)
		ns.ShoulderTestEase(ease.from, ease.to)
		ns.ApplyShoulderCam()
		r:Sleep(0.5) -- (the game crosses an offset change in about 0.3 s; 5 stops x 2 fit one ~13 s bubble)
	end
	-- Five frames' bubble read, averaged; nil and why.
	local function Read(r)
		local sx, sy, n, why = 0, 0, 0, nil
		for _ = 1, 5 do
			local x, y = BubbleSpot()
			if x then sx, sy, n = sx + x, sy + y, n + 1 else why = y end
			r:Sleep(0)
		end
		if n == 0 then return nil, why end
		return sx / n, sy / n
	end
	local function SayIt(r, text)
		r:Click(text, function() SendLine("close") end, "Say it")
		r:Sleep(0.8)
		return BubbleSpot() ~= nil
	end
	local function Prepare(r)
		r:Set("shoulderCam", true)
		r:Set("shoulderCamAlways", true)
		r:Set("shoulderCamHeight", 0)
		r:Set("shoulderCamSpotFar", false)
		SetCVar("chatBubbles", "1")
		Release()
		ns.ApplyShoulderCam()
		r:Sleep(0.5)
		local paused = ns.ShoulderPauseReason and ns.ShoulderPauseReason()
		if paused then
			r:Skip(("the Shoulder Cam is paused here (%s): outdoors, on foot, please"):format(Text(paused)))
			return false
		end
		ZoomTo(r, 5)
		return true
	end
	local function Stops(r)
		if not Prepare(r) then return end
		if not SayIt(r, "Click Say it: it says a line in /say, then zooms in and out on its own. Stand still, hands off.") then
			return r:Fail("no bubble of yours to read (chat bubbles on?)")
		end
		local found, lastY = { now = {}, old = {} }, {}
		for _, stop in ipairs(STOPS) do
			ZoomTo(r, stop)
			for _, ease in ipairs(EASES) do
				Ease(r, ease)
				local x, y = Read(r)
				if not x then
					if not SayIt(r, "The bubble ran out: click Say it again (stand still, hands off).") then
						return r:Fail("the bubble couldn't be said again")
					end
					x, y = Read(r)
				end
				-- (Zooming in only lifts your head up the screen: a bubble lower
				-- than at the stop before has left you, your head off the top.
				-- Run q20d7, a level 37 druid: y 0.81 at 3 yards, then -0.10 at
				-- 2.5 with x +0.23/+0.33, for both eases; q4b28's rogue held
				-- to 2.5. So where it leaves you differs per character.)
				local before = lastY[ease.key]
				local left = x and before and y < before - 0.1
				local row = { x = not left and x or nil, offset = GetCVar(SHOULDER), zoom = Zoom(),
					paused = ns.ShoulderPauseReason and ns.ShoulderPauseReason() }
				found[ease.key][stop] = row
				if x and not left then lastY[ease.key] = y end
				r:Log(("close %s @%.1f: zoom %.2f x %s y %s offset %s paused %s%s"):format(ease.key, stop, row.zoom,
					x and ("%+.3f"):format(x) or "none (" .. Text(y) .. ")", x and ("%+.3f"):format(y) or "-",
					Text(row.offset), Text(row.paused), left and " | left out: the bubble fell, not following you" or ""))
			end
		end
		local pausedAt = {}
		for key, rows in pairs(found) do
			for stop, row in pairs(rows) do
				if row.paused then pausedAt[#pausedAt + 1] = key .. "@" .. stop .. ":" .. Text(row.paused) end
			end
		end
		r:Verdict(#pausedAt == 0, ("never paused at any stop (%s)"):format(#pausedAt == 0 and "none" or table.concat(pausedAt, ", ")))
		-- Off the middle (x 0) as a share of the 5 yard spot.
		local share = {}
		for _, ease in ipairs(EASES) do
			local rows, parts = found[ease.key], {}
			local far = rows[5] and rows[5].x and math.abs(rows[5].x)
			for _, stop in ipairs(STOPS) do
				local row = rows[stop]
				share[ease.key .. stop] = far and far > 0.02 and row and row.x and math.abs(row.x) / far or nil
				parts[#parts + 1] = ("%.1f:%s"):format(stop, Text(share[ease.key .. stop] and ("%.2f"):format(share[ease.key .. stop])))
			end
			r:Log(("close %s: off the middle as a share of 5 yards' %s (zoom:share) %s"):format(ease.key, Text(far and ("%.3f"):format(far)),
				table.concat(parts, " ")))
		end
		-- (Judged at 3 yards, read by every character so far, and 2.5 where
		-- the bubble still followed you there.)
		local now25, old25 = share["now2.5"], share["old2.5"]
		r:Verdict(share.now3 and share.now3 > 0.85 and (not now25 or now25 > 0.85),
			("now: your spot held at 3 yards (%s) and 2.5 (%s) (want over 0.85; run q4b28's 0-1 ease 1.05, 1.07)")
			:format(Text(share.now3), now25 and Text(now25) or "not read"))
		r:Verdict(share.old3 and share.old3 < 0.9 and (not old25 or old25 < 0.7),
			("old: toward the middle by 3 yards (%s) and 2.5 (%s), the player's report (run q4b28: 0.78, 0.54)")
			:format(Text(share.old3), old25 and Text(old25) or "not read"))
		-- Closer in: the bubble doesn't follow you there, so shots.
		-- (Their own hands-off box: run q4b28's shots kept the last "the
		-- bubble ran out" box up, YOUR TURN, and you clicked Say it twice.)
		r:Prompt("Screenshots at 2.5, 2 and 1.5 yards.", "Hands off, nothing to click.", nil, nil, true)
		for _, ease in ipairs(EASES) do
			if ease.shots then Ease(r, ease) end
			for _, yards in ipairs(ease.shots and SHOTS or {}) do
				ZoomTo(r, yards)
				r:Shot(("%s at %.1f yards (offset %s)"):format(ease.label, yards, Text(GetCVar(SHOULDER))))
			end
		end
		Release()
		ns.ApplyShoulderCam()
		ZoomTo(r, 8)
	end
	local function Sweep(r)
		if not Prepare(r) then return end
		if not SayIt(r, "Click Say it: a line in /say, then it zooms in and out twice on its own. Stand still, hands off.") then
			return r:Fail("no bubble of yours to read (chat bubbles on?)")
		end
		local biggest = {}
		for _, ease in ipairs(EASES) do
			Ease(r, ease)
			ZoomTo(r, 5)
			if not BubbleSpot() and not SayIt(r, "The bubble ran out: click Say it again (stand still, hands off).") then
				return r:Fail("the bubble couldn't be said again")
			end
			local samples, began = {}, GetTime()
			sampler = sampler or CreateFrame("Frame")
			sampler:SetScript("OnUpdate", function()
				local x = BubbleSpot()
				samples[#samples + 1] = { GetTime() - began, Zoom(), x, GetCVar(SHOULDER) }
			end)
			for _, fn in ipairs({ "CameraZoomIn", "CameraZoomOut" }) do
				for _ = 1, 7 do -- (5 to 1.5 yards: never first person, which spoils the bubble)
					ns.CallCameraFunction(fn, 0.5)
					r:Sleep(0.15)
				end
				r:Sleep(1.0)
			end
			sampler:SetScript("OnUpdate", nil)
			local big, at, read, low = 0, "-", 0, math.huge
			for i = 2, #samples do
				local a, b = samples[i - 1], samples[i]
				low = math.min(low, b[2])
				if a[3] and b[3] and a[2] >= READABLE and b[2] >= READABLE then
					read = read + 1
					local d = math.abs(b[3] - a[3])
					if d > big then big, at = d, ("%.2f s at %.2f yards"):format(b[1], b[2]) end
				end
			end
			biggest[ease.key] = big
			r:Log(("close sweep %s: %d frames, %d judged (2.5 yards and out), closest %.2f yards, biggest one-frame x move %.3f (%s)")
				:format(ease.key, #samples, read, low, big, at))
			local line = {}
			for i, s in ipairs(samples) do
				line[#line + 1] = ("%.2f:%.2f:%s:%s"):format(s[1], s[2], s[3] and ("%.3f"):format(s[3]) or "-", Text(s[4]))
				if #line == 40 or i == #samples then
					r:Log(("  %s frames (t:zoom:x:offset) %s"):format(ease.key, table.concat(line, " ")))
					line = {}
				end
			end
		end
		Release()
		ns.ApplyShoulderCam()
		ZoomTo(r, 8)
		r:Verdict(biggest.now and biggest.now < 0.05,
			("now: no jump zooming 5 to 1.5 yards and back (biggest frame %s, old %s; want under 0.05)")
			:format(Text(biggest.now), Text(biggest.old)))
	end
	if ns.TestKit and ns.TestKit.Define then
		ns.TestKit.Define({ name = "shoulderclose", key = "shoulderCloseTest", title = "Shoulder Cam up close",
			about = "where you sit on screen from 5 yards in: now (eased to the middle under 1 yard) against the old ease under 4 yards",
			needs = "outdoors, on foot, out of a fight, standing still somewhere open and flat, nothing targeted",
			gamepad = false, files = { "Camera/ShoulderCam.lua" },
			cvars = { SHOULDER, CENTERED, REDUCE, "chatBubbles", "cameraFov" },
			settings = { "shoulderCam", "shoulderCamAlways", "shoulderCamHeight", "shoulderCamSpotFar" },
			context = function()
				return ("zoom %.1f, spot %s, side %s, paused %s, view width %s"):format(Zoom(), Text(ns.db.shoulderCamSpot),
					Text(ns.db.shoulderCamSide), Text(ns.ShoulderPauseReason and ns.ShoulderPauseReason()),
					Text(ns.ShoulderViewWidth and ns.ShoulderViewWidth()))
			end,
			putBack = function()
				Release()
				if ns.ApplyShoulderCam then pcall(ns.ApplyShoulderCam) end
				return "the ease and the offset back to the Shoulder Cam's own"
			end,
			steps = {
				{ key = "stops", title = "your spot at 5 to 2.5 yards, now and old; shots of now at 2.5, 2 and 1.5",
					say = "Stand still outdoors, on foot, nothing targeted. Click Say it when asked.", run = Stops },
				{ key = "sweep", title = "zooming 5 to 1.5 yards and back, each frame: now and old",
					say = "Stand still, nothing targeted. Click Say it when asked.", run = Sweep },
			},
		})
	end
end

-- /cine debug headsway (2026-12-11, a player's wish for "head tracking" /
-- head sway, as DynamicCam's Head Tracking): what the game's
-- test_cameraHeadMovement settings do over the Shoulder Cam as built, on
-- Forever and retail. Plates can't be measured (memory plate-screen-position), so your
-- own /say bubble, which tracks your head, is the marker: while you /dance,
-- how far it moves on screen with head movement off and on (on, the camera
-- follows your head, so a real effect shows as a different move). Then one
-- run forward, head off then on, judged by eye (the walk map's recordings
-- couldn't tell, rule forever.camera.walking-cvars-no-steady).
do
	local HEAD = "test_cameraHeadMovementStrength"
	local HEAD_CVARS = { HEAD, "test_cameraHeadMovementRangeScale", "test_cameraHeadMovementMovingStrength",
		"test_cameraHeadMovementStandingStrength", "test_cameraHeadMovementMovingDampRate",
		"test_cameraHeadMovementStandingDampRate", "test_cameraHeadMovementFirstPersonDampRate",
		"test_cameraHeadMovementDeadZone" }
	-- The head settings as they were, put back after each step. Kept in
	-- CinematicDB so the reload step (3) still puts them back after it.
	local swaySampler
	local function Hold()
		if CinematicDB.headSwayHeld then return end
		local held = {}
		for _, name in ipairs(HEAD_CVARS) do held[name] = GetCVar(name) end
		CinematicDB.headSwayHeld = held
	end
	local function GiveBackHead()
		if swaySampler then swaySampler:SetScript("OnUpdate", nil) end
		local held = CinematicDB.headSwayHeld
		if not held then return end
		for name, value in pairs(held) do SetCVar(name, value) end
		CinematicDB.headSwayHeld = nil
	end
	-- The strongest head movement: every knob up, the dead zone gone.
	local STRONGEST = { [HEAD] = "2", test_cameraHeadMovementMovingStrength = "1",
		test_cameraHeadMovementStandingStrength = "1", test_cameraHeadMovementRangeScale = "20",
		test_cameraHeadMovementDeadZone = "0" }
	local function Stand()
		if CancelEmote then pcall(CancelEmote) end
		C_Timer.After(0.5, function() pcall(DoEmote, "STAND") end)
	end
	-- One trial: the head setting, then the bubble read every frame for
	-- `seconds`; its x/y range and mean frame-to-frame move logged.
	local function Trial(r, label, value, seconds)
		if value then SetCVar(HEAD, value) end -- (nil: as it is, the feature's own run)
		r:Sleep(0.6) -- (the camera settles into the new setting)
		local samples, began = {}, GetTime()
		swaySampler = swaySampler or CreateFrame("Frame")
		swaySampler:SetScript("OnUpdate", function()
			ns.stillSince = GetTime()
			local x, y = BubbleSpot()
			if x then samples[#samples + 1] = { GetTime() - began, x, y } end
		end)
		r:Sleep(seconds)
		swaySampler:SetScript("OnUpdate", nil)
		if #samples < 10 then
			r:Log(("sway %s: only %d frames read (the bubble went?)"):format(label, #samples))
			return nil
		end
		local lx, hx, ly, hy, step = math.huge, -math.huge, math.huge, -math.huge, 0
		for i, s in ipairs(samples) do
			lx, hx, ly, hy = math.min(lx, s[2]), math.max(hx, s[2]), math.min(ly, s[3]), math.max(hy, s[3])
			if i > 1 then
				local a = samples[i - 1]
				step = step + math.abs(s[2] - a[2]) + math.abs(s[3] - a[3])
			end
		end
		step = step / (#samples - 1)
		r:Log(("ANSWER sway %s (%s %s): %d frames, x range %.3f, y range %.3f, mean frame move %.4f (shares of the screen)")
			:format(label, HEAD, value or ("as loaded, " .. Text(GetCVar(HEAD))), #samples, hx - lx, hy - ly, step))
		local line = {}
		for i, s in ipairs(samples) do
			line[#line + 1] = ("%.2f:%.3f:%.3f"):format(s[1], s[2], s[3])
			if #line == 40 or i == #samples then
				r:Log(("  %s frames (t:x:y) %s"):format(label, table.concat(line, " ")))
				line = {}
			end
		end
		return { x = hx - lx, y = hy - ly, step = step }
	end
	local function Dance(r)
		local paused = ns.ShoulderPauseReason and ns.ShoulderPauseReason()
		r:Log(("Shoulder Cam paused: %s, offset %s, centered %s, zoom %.2f"):format(Text(paused),
			Text(GetCVar(SHOULDER)), Text(GetCVar(CENTERED)), Zoom()))
		local zoom = Zoom()
		if math.abs(6 - zoom) > 0.1 then ns.CallCameraFunction(zoom < 6 and "CameraZoomOut" or "CameraZoomIn", math.abs(6 - zoom)) end
		Hold()
		SetCVar(HEAD, "0")
		r:Sleep(1)
		local got = {}
		-- Two bubbles, the order flipped in the second, so a drift in the
		-- dance doesn't read as the setting.
		for round, order in ipairs({ { { "off", "0" }, { "strong", "2" } }, { { "strong 2nd", "2" }, { "off 2nd", "0" } } }) do
			r:Click(("Click %s: it says a line in /say and you /dance. Stand still, hands off the mouse and keys.")
				:format(round == 1 and "Start" or "Say it again"), function()
				SendLine("sway " .. round)
				pcall(DoEmote, "DANCE")
			end, round == 1 and "Start" or "Say it")
			r:Sleep(0.6)
			if not BubbleSpot() then
				Stand()
				GiveBackHead()
				return r:Fail("no bubble of yours to read (chat bubbles on?)")
			end
			for _, trial in ipairs(order) do got[trial[1]] = Trial(r, trial[1], trial[2], 2.2) end
			Stand()
			r:Sleep(1.5)
		end
		GiveBackHead()
		local off = got.off and got["off 2nd"]
		local on = got.strong and got["strong 2nd"]
		if not (off and on) then return r:Fail("a trial had no bubble to read") end
		local offMove = (got.off.step + got["off 2nd"].step) / 2
		local onMove = (got.strong.step + got["strong 2nd"].step) / 2
		local spread = math.abs(got.off.step - got["off 2nd"].step) + math.abs(got.strong.step - got["strong 2nd"].step)
		r:Log(("ANSWER head movement while dancing: mean frame move off %.4f, strong %.4f (same-setting spread %.4f)")
			:format(offMove, onMove, spread))
		r:Verdict(true, ("head movement %s what the dance does on screen (off %.4f vs strong %.4f, spread %.4f)")
			:format(math.abs(onMove - offMove) > spread and "changes" or "does not clearly change", offMove, onMove, spread))
	end
	local function Run(r)
		Hold()
		SetCVar(HEAD, "0")
		-- (Run qf975: the user didn't know what to look for. Say it up front:
		-- the ground and horizon, not your character.)
		r:WaitFor("Run straight forward on open flat ground (hold W, no mouse) for about 12 seconds; the box says when to stop. "
			.. "Watch the ground and the horizon, not your character: do they bob or sway with your steps?",
			{ check = function() return (GetUnitSpeed("player") or 0) > 0 end })
		r:Prompt("Keep running: head movement OFF", "watch the ground and horizon: this is the steady half", 5)
		r:Sleep(5)
		-- (Run qf975's dance showed no change at strength 2 with the knobs at
		-- their defaults: the on half now pushes the moving knobs too, the
		-- strongest it can be, to see if it does anything at all.)
		for name, value in pairs(STRONGEST) do SetCVar(name, value) end
		r:Prompt("Keep running: head movement ON (strongest)", "do the ground and horizon bob or sway more now?", 5)
		r:Sleep(5)
		local speed = GetUnitSpeed("player") or 0
		GiveBackHead()
		r:Log(("run: speed at the end %.1f (0 = you stopped before the end)"):format(speed))
		local _, said = r:WaitFor("Stop. Did the view sway or bob more in the second half (head movement on)?",
			{ buttons = { "More sway with it on", "Looked the same", "Calmer with it on", "Not sure" } })
		r:Log(("ANSWER run by eye: %s"):format(Text(said)))
		r:Verdict(said ~= nil, ("run by eye: %s"):format(Text(said)))
	end
	-- Steps 3 and 4 (2026-12-11, after runs qf975 + qf711 saw nothing on
	-- Forever): DynamicCam's options say its Dead Zone needs a /reload to come
	-- into effect, so maybe the head settings are read at load only. Set at
	-- their strongest, reload, then the same bubble read and a run by eye.
	-- (Run q6901: after the reload every head setting was back at its default:
	-- the game doesn't keep test_camera settings over a reload. DynamicCam
	-- writes them as it loads, so step 3 leaves a flag and they're written
	-- here, at this addon's load, as early as an addon can.)
	local ADDON = (...)
	local atLoad = CreateFrame("Frame")
	atLoad:RegisterEvent("ADDON_LOADED")
	atLoad:SetScript("OnEvent", function(self, _, name)
		if name ~= ADDON then return end
		self:UnregisterAllEvents()
		if not (CinematicDB and CinematicDB.headSwayAtLoad) then return end
		for cvar, value in pairs(STRONGEST) do SetCVar(cvar, value) end
		CinematicDB.headSwayAtLoad = GetCVar(HEAD) -- (what it read back, for step 4's log)
	end)
	local function ReloadSet(r)
		Hold()
		CinematicDB.headSwayAtLoad = true
		for name, value in pairs(STRONGEST) do SetCVar(name, value) end
		local line = {}
		for _, name in ipairs(HEAD_CVARS) do line[#line + 1] = ("%s=%s"):format(name, Text(GetCVar(name))) end
		r:Log("set before the reload: " .. table.concat(line, " "))
		r:WaitFor("Head movement is set to its strongest. Click Reload: the test goes on after it.",
			{ check = function() return false end, buttons = { { kind = "reload" } } })
	end
	local function AfterReload(r)
		local line = {}
		for _, name in ipairs(HEAD_CVARS) do line[#line + 1] = ("%s=%s"):format(name, Text(GetCVar(name))) end
		r:Log("after the reload: " .. table.concat(line, " ") .. (CinematicDB.headSwayHeld and "" or " (nothing held: step 3 didn't run)")
			.. (", written at load: %s"):format(Text(CinematicDB.headSwayAtLoad)))
		CinematicDB.headSwayAtLoad = nil
		-- (Whatever load did, the rest runs at the strongest: a value read
		-- live then counts too.)
		for name, value in pairs(STRONGEST) do SetCVar(name, value) end
		local zoom = Zoom()
		if math.abs(6 - zoom) > 0.1 then ns.CallCameraFunction(zoom < 6 and "CameraZoomOut" or "CameraZoomIn", math.abs(6 - zoom)) end
		r:Sleep(1)
		r:Click("Click Start: it says a line in /say and you /dance. Stand still, hands off the mouse and keys.", function()
			SendLine("sway reload")
			pcall(DoEmote, "DANCE")
		end, "Start")
		r:Sleep(0.6)
		local got = BubbleSpot() and Trial(r, "strongest after reload", "2", 4.4)
		Stand()
		if got then
			-- (Run qf975, head off: mean frame move 0.0007 / 0.0005, x range 0.127 / 0.042.)
			r:Log(("ANSWER dance after the reload, strongest: mean frame move %.4f, x range %.3f, y range %.3f "
				.. "(head off in run qf975: 0.0005-0.0007, x 0.04-0.13, y 0.02-0.03)"):format(got.step, got.x, got.y))
		else
			r:Log("dance after the reload: no bubble to read (chat bubbles on?)")
		end
		r:Sleep(1.5)
		r:WaitFor("Now run straight forward on open flat ground (hold W, no mouse) for about 6 seconds. Watch the ground and "
			.. "the horizon, not your character.", { check = function() return (GetUnitSpeed("player") or 0) > 0 end })
		r:Prompt("Keep running: head movement ON (strongest, after a reload)", "do the ground and horizon bob or sway with your steps?", 6)
		r:Sleep(6)
		local _, said = r:WaitFor("Stop. Compared with how running normally looks, did the view bob or sway with your steps?",
			{ buttons = { "Yes, it swayed", "Looked like normal", "Not sure" } })
		r:Log(("ANSWER run after the reload by eye: %s"):format(Text(said)))
		GiveBackHead()
		r:Log("head settings put back")
		r:Verdict(said ~= nil or got ~= nil, ("after the reload: dance %s, run by eye %s"):format(
			got and ("%.4f a frame"):format(got.step) or "not read", Text(said)))
	end
	-- Steps 5 and 6 (2026-12-11): the Head Sway tab as built (Camera/ShoulderCam.lua,
	-- Tools/head-sway-plan.md). Its settings set, the tab looked at, a reload;
	-- then the CVars read (written at load from the settings) and the dance
	-- read at Strength 4 against qa6f5's 2 (0.0010 a frame, x 0.20: does more
	-- than 2 sway more?), then 0 written live (does it turn off without a
	-- reload?). (Offline: Tools/offline/headsway.lua.)
	local function FeatureTab(r)
		r:Set("cameraModes", true)
		r:Set("shoulderCam", true)
		-- (Off to start: turned on below as a right-click on the tab does,
		-- since its box went, 2026-12-11.)
		r:Set("tabOn:Shoulder Cam/page:headsway", false)
		for _, pair in ipairs(ns.HEAD_SWAY_CVARS or {}) do r:Set(pair[1], ns.DEFAULTS[pair[1]]) end
		r:Set("headSwayStrength", 4)
		local ok, err = pcall(ns.OpenOptions, "Controls")
		r:Sleep(0.6)
		local page = ns.controlsPage
		if not (ok and page and page.HEAD_SWAY_TAB) then
			return r:Fail("the Controls page or its Head Sway tab didn't open: " .. Text(err or "no tab"))
		end
		page.Pick(page.HEAD_SWAY_TAB)
		r:Sleep(0.4)
		local host = page.hosts[page.HEAD_SWAY_TAB]
		-- The tab's switch is its on/off (no box): the reload line follows it,
		-- off then on by the right-click's own path (ns.FlipSettingKey).
		local function LineFollows(when)
			local tab, owed = ns.headSwayTab, ns.HeadSwayReloadOwed()
			r:Verdict(tab ~= nil and tab.button:IsShown() == owed and tab.dot:IsShown() == owed,
				("%s: the Reload button and the tab's dot follow (owed %s, button %s, dot %s)"):format(when, Text(owed),
				Text(tab and tab.button:IsShown()), Text(tab and tab.dot:IsShown())))
		end
		LineFollows("tab off")
		local flipped = ns.FlipSettingKey(ns.HEAD_SWAY_TAB_KEY)
		r:Sleep(0.2)
		r:Verdict(flipped == true and ns.GetDB()[ns.HEAD_SWAY_TAB_KEY] == true,
			("the tab's right-click path turns it on (flipped %s, now %s)"):format(Text(flipped),
			Text(ns.GetDB()[ns.HEAD_SWAY_TAB_KEY])))
		LineFollows("tab on")
		local function Find(root, key)
			local function Walk(frame, depth)
				if depth > 30 then return nil end
				if frame.settingKey == key then return frame end
				for _, child in ipairs({ frame:GetChildren() }) do
					local hit = Walk(child, depth + 1)
					if hit then return hit end
				end
			end
			return root and Walk(root, 0)
		end
		local panel = SettingsPanel or host
		local missing, crowded = {}, {}
		local keys = {}
		ns.headSwayTab.P.moreOpen = true -- (five of them under + More)
		ns.headSwayTab.P.Layout()
		r:Sleep(0.2)
		r:Verdict(Find(host, "headSway") == nil, "no Head Sway box on the tab (the tab's switch is its on/off)")
		for _, pair in ipairs(ns.HEAD_SWAY_CVARS) do keys[#keys + 1] = pair[1] end
		for _, key in ipairs(keys) do
			local control = Find(host, key)
			if not control then
				missing[#missing + 1] = key
			elseif not control:IsVisible() then
				missing[#missing + 1] = key .. " (hidden)"
			else
				local hits = r:Overlaps(control, panel)
				if #hits > 0 then crowded[#crowded + 1] = key .. ": " .. table.concat(hits, ", ") end
			end
		end
		local tab = ns.headSwayTab
		ns.CheckHeadSwayReload() -- (owed here: the button shows)
		if not tab.button:IsVisible() then missing[#missing + 1] = "Reload button (hidden)" end
		r:Verdict(#missing == 0, "every Head Sway control on the tab" .. (#missing > 0 and (": missing " .. table.concat(missing, ", ")) or ""))
		r:Verdict(#crowded == 0, "nothing on the tab overlaps" .. (#crowded > 0 and (": " .. table.concat(crowded, "; ")) or ""))
		r:Verdict(ns.HeadSwayReloadOwed and ns.HeadSwayReloadOwed() == true,
			("the reload is owed after turning it on (loaded as %s)"):format(Text(ns.HeadSwayLoadedState and ns.HeadSwayLoadedState())))
		r:Shot("the Head Sway tab, on, Strength 4, Reload to apply showing", { behind = host })
		r:WaitFor("Head Sway is on at Strength 4. Click Reload: the test goes on after it.",
			{ check = function() return false end, buttons = { { kind = "reload" } } })
	end
	local function FeatureApplied(r)
		local wrong, line = {}, {}
		for _, pair in ipairs(ns.HEAD_SWAY_CVARS or {}) do
			local now, want = tonumber(GetCVar(pair[2])), tonumber(ns.db[pair[1]])
			line[#line + 1] = ("%s=%s"):format(pair[2], Text(GetCVar(pair[2])))
			if not (now and want and math.abs(now - want) < 1e-3) then wrong[#wrong + 1] = pair[1] end
		end
		r:Log("after the reload: " .. table.concat(line, " ") .. ", loaded as " .. Text(ns.HeadSwayLoadedState()))
		r:Verdict(#wrong == 0, "every head movement setting written at load from the tab's settings"
			.. (#wrong > 0 and (": wrong " .. table.concat(wrong, ", ")) or ""))
		r:Verdict(ns.HeadSwayReloadOwed() == false, "no reload owed after the reload")
		local zoom = Zoom()
		if math.abs(6 - zoom) > 0.1 then ns.CallCameraFunction(zoom < 6 and "CameraZoomOut" or "CameraZoomIn", math.abs(6 - zoom)) end
		r:Sleep(1)
		r:Click("Click Start: it says a line in /say and you /dance. Stand still, hands off the mouse and keys.", function()
			SendLine("sway tab")
			pcall(DoEmote, "DANCE")
		end, "Start")
		r:Sleep(0.6)
		if not BubbleSpot() then
			Stand()
			return r:Fail("no bubble of yours to read (chat bubbles on?)")
		end
		local four = Trial(r, "Strength 4 from the tab", nil, 2.2)
		local zero = Trial(r, "0 written live", "0", 2.2)
		Stand()
		if four and zero then
			r:Log(("ANSWER Strength 4 (at load): mean frame move %.4f, x range %.3f; 2 in run qa6f5: 0.0010, x 0.20; "
				.. "then 0 written live: %.4f, x %.3f (off in qf975: 0.0005-0.0007, x 0.04-0.13)")
				:format(four.step, four.x, zero.step, zero.x))
		end
		-- (Run q4292: a bubble that never moved, 0.0000 both times, passed: no
		-- dance was read.)
		r:Verdict(four ~= nil and zero ~= nil and four.step > 0 and zero.step > 0,
			("dance read (a still bubble fails: no dance): Strength 4 %s, then 0 live %s"):format(
			four and ("%.4f"):format(four.step) or "-", zero and ("%.4f"):format(zero.step) or "-"))
		-- (The test's settings go back at the end; the game keeps what load
		-- wrote till the next reload.)
	end
	-- Steps 7 and 8 (2026-12-11, after q5f46: loaded on, 0 written live took
	-- effect at once): do live RAISES take effect too, once it's loaded on?
	-- If so the tab's sliders could apply as dragged. Loaded at Strength 1,
	-- then 4 written live, then 1 again, read in the dance (two bubbles,
	-- the order flipped in the second as in step 1).
	-- (A setup step: Head Sway on at `strength`, then Reload. Steps 7 and 9.)
	local function LoadAt(strength)
		return function(r)
			r:Set("cameraModes", true)
			r:Set("shoulderCam", true)
			r:Set("tabOn:Shoulder Cam/page:headsway", true)
			for _, pair in ipairs(ns.HEAD_SWAY_CVARS or {}) do r:Set(pair[1], ns.DEFAULTS[pair[1]]) end
			r:Set("headSwayStrength", strength)
			r:Log(("set: Head Sway on at Strength %d, loaded now as %s"):format(strength, Text(ns.HeadSwayLoadedState())))
			r:WaitFor(("Head Sway is set on at Strength %d. Click Reload: the test goes on after it."):format(strength),
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end
	end
	local LiveSetup = LoadAt(1)
	local function LiveRaise(r)
		r:Log(("after the reload: %s = %s, loaded as %s"):format(HEAD, Text(GetCVar(HEAD)), Text(ns.HeadSwayLoadedState())))
		if tonumber(GetCVar(HEAD)) ~= 1 then return r:Fail("not loaded at Strength 1: step 7 didn't run first?") end
		local zoom = Zoom()
		if math.abs(6 - zoom) > 0.1 then ns.CallCameraFunction(zoom < 6 and "CameraZoomOut" or "CameraZoomIn", math.abs(6 - zoom)) end
		r:Sleep(1)
		local got = {}
		for round, order in ipairs({ { { "1 as loaded", nil }, { "4 live", "4" } }, { { "4 live 2nd", "4" }, { "1 live", "1" } } }) do
			r:Click(("Click %s: it says a line in /say and you /dance. Stand still, hands off the mouse and keys.")
				:format(round == 1 and "Start" or "Say it again"), function()
				SendLine("live " .. round)
				pcall(DoEmote, "DANCE")
			end, round == 1 and "Start" or "Say it")
			r:Sleep(0.6)
			if not BubbleSpot() then
				Stand()
				return r:Fail("no bubble of yours to read (chat bubbles on?)")
			end
			for _, trial in ipairs(order) do got[trial[1]] = Trial(r, trial[1], trial[2], 2.2) end
			Stand()
			r:Sleep(1.5)
		end
		local one, fourA, fourB, oneLive = got["1 as loaded"], got["4 live"], got["4 live 2nd"], got["1 live"]
		if not (one and fourA and fourB and oneLive) then return r:Fail("a trial had no bubble to read") end
		local low = (one.step + oneLive.step) / 2
		local high = (fourA.step + fourB.step) / 2
		local spread = math.abs(one.step - oneLive.step) + math.abs(fourA.step - fourB.step)
		r:Log(("ANSWER live raise, loaded at 1: mean frame move at 1 %.4f (as loaded %.4f, live %.4f), at 4 live %.4f "
			.. "(%.4f, %.4f), same-setting spread %.4f; 4 at load in q5f46: 0.0029"):format(low, one.step, oneLive.step, high,
			fourA.step, fourB.step, spread))
		r:Verdict(true, ("a live raise %s (at 1 %.4f, 4 live %.4f, spread %.4f)"):format(
			high - low > spread and "takes effect" or "does not clearly take effect", low, high, spread))
	end
	-- Steps 9 and 10 (2026-12-11, for a Show in row on the Head Sway tab):
	-- loaded on at 4, 0 written live turns it off (q5f46), but does the
	-- loaded value written back live turn it ON again? A Show in row needs
	-- both. Two bubbles, the order flipped in the second: 4 as loaded then 0
	-- live; then 0 live again then 4 written back live.
	local BackSetup = LoadAt(4)
	local function BackOn(r)
		r:Log(("after the reload: %s = %s, loaded as %s"):format(HEAD, Text(GetCVar(HEAD)), Text(ns.HeadSwayLoadedState())))
		if tonumber(GetCVar(HEAD)) ~= 4 then return r:Fail("not loaded at Strength 4: step backsetup didn't run first?") end
		local zoom = Zoom()
		if math.abs(6 - zoom) > 0.1 then ns.CallCameraFunction(zoom < 6 and "CameraZoomOut" or "CameraZoomIn", math.abs(6 - zoom)) end
		r:Sleep(1)
		local got = {}
		for round, order in ipairs({ { { "4 as loaded", nil }, { "0 live", "0" } }, { { "0 live 2nd", "0" }, { "4 back live", "4" } } }) do
			r:Click(("Click %s: it says a line in /say and you /dance. Stand still, hands off the mouse and keys.")
				:format(round == 1 and "Start" or "Say it again"), function()
				SendLine("back " .. round)
				pcall(DoEmote, "DANCE")
			end, round == 1 and "Start" or "Say it")
			r:Sleep(0.6)
			if not BubbleSpot() then
				Stand()
				return r:Fail("no bubble of yours to read (chat bubbles on?)")
			end
			for _, trial in ipairs(order) do got[trial[1]] = Trial(r, trial[1], trial[2], 2.2) end
			Stand()
			r:Sleep(1.5)
		end
		local loaded, zeroA, zeroB, back = got["4 as loaded"], got["0 live"], got["0 live 2nd"], got["4 back live"]
		if not (loaded and zeroA and zeroB and back) then return r:Fail("a trial had no bubble to read") end
		local zero = (zeroA.step + zeroB.step) / 2
		local spread = math.abs(zeroA.step - zeroB.step)
		-- Back on = clearly over off (more than the off pair's spread) and at
		-- least half the way to as loaded.
		local on = back.step - zero > spread and back.step - zero >= (loaded.step - zero) / 2
		r:Log(("ANSWER back on live, loaded at 4: as loaded %.4f (x %.3f), 0 live %.4f / %.4f (x %.3f / %.3f), "
			.. "4 written back live %.4f (x %.3f), off spread %.4f; 4 at load in q5f46: 0.0029, off 0.0005-0.0007")
			:format(loaded.step, loaded.x, zeroA.step, zeroB.step, zeroA.x, zeroB.x, back.step, back.x, spread))
		r:Verdict(true, ("the loaded value written back live %s (as loaded %.4f, off %.4f, back %.4f)"):format(
			on and "turns it back on" or "does not clearly turn it back on", loaded.step, zero, back.step))
	end
	-- Step 11 (2026-12-16, a player's wish: turn Head Sway off by zone, e.g.
	-- housing; Tools/tests/head-sway.md). Only "off" works live and it never
	-- comes back (q24dd: 0 live, then 4 written back live, stayed off). Two
	-- things nobody has tried, for a zone rule that needs no reload: (1) a tiny
	-- but NONZERO Strength live, then 4 back (is the one-way only about 0?);
	-- (2) the other knob the dance reads, Standing Strength: 0 live, then its
	-- loaded value back. Loaded at 4 (backsetup first). Three bubbles of two
	-- trials, 0 last as the off reference, since 0 can't be undone.
	local STAND = "test_cameraHeadMovementStandingStrength"
	local function Partial(r)
		r:Log(("after the reload: %s = %s, %s = %s, loaded as %s"):format(HEAD, Text(GetCVar(HEAD)), STAND,
			Text(GetCVar(STAND)), Text(ns.HeadSwayLoadedState())))
		if tonumber(GetCVar(HEAD)) ~= 4 then return r:Fail("not loaded at Strength 4: step backsetup didn't run first?") end
		local zoom = Zoom()
		if math.abs(6 - zoom) > 0.1 then ns.CallCameraFunction(zoom < 6 and "CameraZoomOut" or "CameraZoomIn", math.abs(6 - zoom)) end
		Hold()
		local standLoaded = GetCVar(STAND)
		r:Sleep(1)
		local plan = {
			{ { "loaded", "4 as loaded", function() end },
				{ "tiny", "Strength 0.01 live", function() SetCVar(HEAD, "0.01") end } },
			{ { "back", "Strength 4 back after 0.01", function() SetCVar(HEAD, "4") end },
				{ "stand0", "Standing 0 live", function() SetCVar(STAND, "0") end } },
			{ { "standback", "Standing back live", function() SetCVar(STAND, standLoaded) end },
				{ "off", "Strength 0 live (off reference)", function() SetCVar(HEAD, "0") end } },
		}
		local got = {}
		for round, pair in ipairs(plan) do
			r:Click(("Click %s: it says a line in /say and you /dance. Stand still, hands off the mouse and keys.")
				:format(round == 1 and "Start" or "Say it again"), function()
				SendLine("partial " .. round)
				pcall(DoEmote, "DANCE")
			end, round == 1 and "Start" or "Say it")
			r:Sleep(0.6)
			if not BubbleSpot() then
				Stand()
				GiveBackHead()
				return r:Fail("no bubble of yours to read (chat bubbles on?)")
			end
			for _, trial in ipairs(pair) do
				trial[3]()
				got[trial[1]] = Trial(r, trial[2], nil, 2.2)
			end
			Stand()
			r:Sleep(1.5)
		end
		GiveBackHead()
		for _, key in ipairs({ "loaded", "tiny", "back", "stand0", "standback", "off" }) do
			if not got[key] then return r:Fail("a trial had no bubble to read: " .. key) end
		end
		local span = got.loaded.step - got.off.step
		-- (Loaded 0.0029 / 0.0012 against off 0.0002-0.0007 in earlier runs: under
		-- 0.0008 apart, nothing here could be told from off.)
		if span < 0.0008 then
			return r:Fail(("loaded %.4f a frame is not clearly over off %.4f: this run can't tell on from off"):format(
				got.loaded.step, got.off.step))
		end
		local function Level(key)
			local level = (got[key].step - got.off.step) / span
			return level, level >= 0.6 and "on" or level <= 0.3 and "off" or "partway"
		end
		local parts = {}
		for _, key in ipairs({ "tiny", "back", "stand0", "standback" }) do
			local level, word = Level(key)
			parts[#parts + 1] = ("%s %s (%.2f of loaded)"):format(key, word, level)
		end
		r:Log(("ANSWER partial live: loaded %.4f, off ref %.4f; %s; frame moves: tiny %.4f, back %.4f, stand0 %.4f, standback %.4f")
			:format(got.loaded.step, got.off.step, table.concat(parts, ", "), got.tiny.step, got.back.step,
			got.stand0.step, got.standback.step))
		r:Verdict(true, table.concat(parts, ", "))
	end
	-- Step 12 (2026-12-16, after q2998: 0.01 live turns sway off and the loaded
	-- value back on): does a LOADING SCREEN (a hearth, a portal: a new zone, a
	-- house) keep what was written live? Neither the game's console export nor
	-- our CVar list say (the settings are engine CVars with no Lua). Loaded at
	-- 4 (backsetup first), 0.01 written, one real action (the player's own
	-- hearth or portal: protected, we can't cast it), then every head setting
	-- read back and one dance bubble of two trials: as it was left, then 4
	-- written back. A zone rule needs: left = off (kept), 4 back = on.
	local worlds = 0
	local worldWatch = CreateFrame("Frame")
	worldWatch:RegisterEvent("PLAYER_ENTERING_WORLD")
	worldWatch:SetScript("OnEvent", function() worlds = worlds + 1 end)
	local function Where()
		local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
		return ("%s / %s (map %s)"):format(Text(GetRealZoneText and GetRealZoneText()),
			Text(GetSubZoneText and GetSubZoneText()), Text(map))
	end
	local function HeadLine()
		local line = {}
		for _, name in ipairs(HEAD_CVARS) do line[#line + 1] = ("%s=%s"):format((name:gsub("^test_cameraHeadMovement", "")), Text(GetCVar(name))) end
		return table.concat(line, " ")
	end
	local function Hearth(r)
		r:Log(("after the reload: %s, loaded as %s"):format(HeadLine(), Text(ns.HeadSwayLoadedState())))
		if tonumber(GetCVar(HEAD)) ~= 4 then return r:Fail("not loaded at Strength 4: step backsetup didn't run first?") end
		Hold()
		SetCVar(HEAD, "0.01")
		r:Sleep(0.3)
		local before, beforeLine, beforeVals = Where(), HeadLine(), {}
		for _, name in ipairs(HEAD_CVARS) do beforeVals[name] = GetCVar(name) end
		r:Log(("before the loading screen: %s, %s"):format(before, beforeLine))
		local seen = worlds
		r:WaitFor("Head Sway is set off (Strength 0.01 live). Use your Hearthstone, or any portal or teleport that gives a "
			.. "loading screen. The test goes on after you arrive.", { check = function() return worlds > seen end })
		r:Sleep(4)
		local after, afterLine = Where(), HeadLine()
		r:Log(("after the loading screen (%d world load(s)): %s, %s"):format(worlds - seen, after, afterLine))
		local changed = {}
		for _, name in ipairs(HEAD_CVARS) do
			if GetCVar(name) ~= beforeVals[name] then changed[#changed + 1] = name end
		end
		r:Log(("ANSWER loading screen, settings read back: %s (%s -> %s)"):format(
			#changed == 0 and "none changed" or ("changed: " .. table.concat(changed, ", ")), before, after))
		local zoom = Zoom()
		if math.abs(6 - zoom) > 0.1 then ns.CallCameraFunction(zoom < 6 and "CameraZoomOut" or "CameraZoomIn", math.abs(6 - zoom)) end
		r:Sleep(1)
		r:Click("Click Start: it says a line in /say and you /dance. Stand still, hands off the mouse and keys.", function()
			SendLine("hearth")
			pcall(DoEmote, "DANCE")
		end, "Start")
		r:Sleep(0.6)
		if not BubbleSpot() then
			Stand()
			GiveBackHead()
			return r:Fail("no bubble of yours to read (chat bubbles on?)")
		end
		local left = Trial(r, "as left after the loading screen", nil, 2.2)
		local back = Trial(r, "Strength 4 written back", "4", 2.2)
		Stand()
		GiveBackHead()
		if not (left and back) then return r:Fail("a trial had no bubble to read") end
		local gap = back.step - left.step
		-- (0.0008: the gap between 4 and 0.01 in run q2998 was 0.0035.)
		local word = gap > 0.0008 and "kept off across the loading screen, and 4 written back turned it on"
			or -gap > 0.0008 and "read ABOVE 4 written back: it was on after the loading screen"
			or "no clear difference between as left and 4 written back"
		r:Log(("ANSWER hearth: as left %.4f (x %.3f), 4 written back %.4f (x %.3f); q2998: off 0.0003, on 0.0038"):format(
			left.step, left.x, back.step, back.x))
		r:Verdict(true, ("%s (left %.4f, back %.4f; settings %s)"):format(word, left.step, back.step,
			#changed == 0 and "unchanged" or "changed: " .. table.concat(changed, ", ")))
	end
	-- The reload ask (2026-12-11, the user: "let people know it will require
	-- a reload better", the box "on Reload or close"): a change on the tab
	-- shows what waits (the line, the tab's gold dot, the slider's "in use"),
	-- no box at the change; its Reload button opens our one box (not a popup
	-- of its own); the settings closed with a change waiting bring the box up,
	-- once. Hands off, no reload. (Offline: Tools/offline/headsway.lua.)
	local function ReloadAsk(r)
		r:Set("cameraModes", true)
		r:Set("shoulderCam", true)
		local BOX = ns.MODULES_RELOAD_POPUP
		local loaded = ns.HeadSwayLoadedState and ns.HeadSwayLoadedState()
		if loaded == "dynamiccam" then return r:Skip("DynamicCam has head sway this load: nothing to ask") end
		if not ns.HeadSwayReloadOwed then return r:Fail("no ns.HeadSwayReloadOwed in this build") end
		local ok, err = pcall(ns.OpenOptions, "Controls")
		r:Sleep(0.6)
		local page = ns.controlsPage
		if not (ok and page and page.HEAD_SWAY_TAB) then
			return r:Fail("the Controls page or its Head Sway tab didn't open: " .. Text(err or "no tab"))
		end
		page.Pick(page.HEAD_SWAY_TAB)
		r:Sleep(0.4)
		local host, tab = page.hosts[page.HEAD_SWAY_TAB], ns.headSwayTab
		if not (tab and tab.dot and tab.button) then return r:Fail("the tab's button or dot weren't made") end
		if ns.PopupVisible(BOX) then ns.HidePopup(BOX) end
		-- One change: Strength a step from what this load wrote (on), or the tab
		-- turned on (loaded off). Through the slider, as a drag is.
		local function Slider(key)
			local function Walk(frame, depth)
				if depth > 30 then return nil end
				if frame.settingKey == key then return frame end
				for _, child in ipairs({ frame:GetChildren() }) do
					local hit = Walk(child, depth + 1)
					if hit then return hit end
				end
			end
			return Walk(host, 0)
		end
		if loaded == "on" then
			r:Set("tabOn:Shoulder Cam/page:headsway", true)
			local slider = Slider("headSwayStrength")
			local was = ns.HeadSwayLoadedValue("headSwayStrength") or 2
			if not slider then return r:Fail("no Strength slider on the tab") end
			r:Set("headSwayStrength", was) -- (kept to put back)
			slider:SetValue(was >= 4.5 and was - 0.5 or was + 0.5)
		else
			r:Set("tabOn:Shoulder Cam/page:headsway", false)
			ns.FlipSettingKey(ns.HEAD_SWAY_TAB_KEY)
		end
		r:Sleep(0.3)
		r:Log(("loaded as %s; button %s, dot %s; reasons %s"):format(Text(loaded), Text(tab.button:IsShown()),
			Text(tab.dot:IsShown()), Text(ns.ReloadReasons())))
		r:Verdict(tab.button:IsShown() and tab.dot:IsShown(), "a change: the picture's Reload button and the tab's dot show")
		r:Verdict(not ns.PopupVisible(BOX) and not ns.PopupVisible("CINEMATIC_RELOAD_NOW"), "...no box at the change")
		r:Shot("the Head Sway tab with a change waiting: button, dot", { behind = host })
		-- Its button: our one box.
		tab.button:Click()
		r:Sleep(0.4)
		r:Verdict(ns.PopupVisible(BOX) and not ns.PopupVisible("CINEMATIC_RELOAD_NOW"),
			"Reload to apply: our one Reload box, not a popup of its own")
		r:Shot("the box after Reload to apply")
		ns.HidePopup(BOX) -- (Later)
		r:Sleep(0.3)
		-- Another change, then the settings closed: the box.
		if loaded == "on" then
			local slider = Slider("headSwayStrength")
			if slider then slider:SetValue(slider:GetValue() + (slider:GetValue() >= 4.5 and -0.2 or 0.2)) end
		else
			ns.FlipSettingKey(ns.HEAD_SWAY_TAB_KEY) -- (off: nothing owed)
			r:Sleep(0.2)
			ns.FlipSettingKey(ns.HEAD_SWAY_TAB_KEY) -- (on again: owed anew)
		end
		r:Sleep(0.3)
		ns.TestKit.CloseSettings()
		r:Sleep(0.6)
		r:Verdict(ns.PopupVisible(BOX) ~= nil, "the settings closed with a change waiting: the box comes up")
		r:Shot("the box as the settings closed")
		ns.HidePopup(BOX)
		r:Sleep(0.3)
		-- Opened and closed again with nothing new: not asked twice.
		pcall(ns.OpenOptions, "Controls")
		r:Sleep(0.6)
		ns.TestKit.CloseSettings()
		r:Sleep(0.6)
		r:Verdict(not ns.PopupVisible(BOX), "closed again with nothing new: no box")
		-- Put back: nothing owed, the reason gone.
		r:Set("tabOn:Shoulder Cam/page:headsway", loaded == "on")
		if loaded == "on" then r:Set("headSwayStrength", ns.HeadSwayLoadedValue("headSwayStrength")) end
		ns.CheckHeadSwayReload()
		r:Verdict(ns.HeadSwayReloadOwed() == false and ns.ReloadReasons() == nil,
			"put back as loaded: nothing owed, no reason left (" .. Text(ns.ReloadReasons()) .. ")")
		if ns.PopupVisible(BOX) then ns.HidePopup(BOX) end
	end
	if ns.TestKit and ns.TestKit.Define then
		ns.TestKit.Define({ name = "headsway", key = "headSwayTest", title = "Head movement (head sway)",
			about = "the game's head movement settings over the Shoulder Cam: dancing (bubble read) and one run by eye",
			needs = "outdoors, on foot, out of a fight, open flat ground ahead, nothing targeted",
			gamepad = false, files = { "Camera/ShoulderCam.lua" },
			cvars = { SHOULDER, CENTERED, REDUCE, "chatBubbles", "cameraFov", HEAD },
			consoleWords = { "HeadMovement" },
			settings = { "shoulderCam", "cameraModes", "headSwayStrength", "headSwayMoving", "headSwayStanding",
				"headSwayRange", "headSwayDeadZone", "headSwayMovingDamp", "headSwayStandingDamp", "headSwayFirstDamp",
				"tabOn:Shoulder Cam/page:headsway" },
			context = function()
				return ("zoom %.1f, paused %s"):format(Zoom(), Text(ns.ShoulderPauseReason and ns.ShoulderPauseReason()))
			end,
			putBack = function()
				GiveBackHead()
				CinematicDB.headSwayAtLoad = nil
				return "the head movement settings back as they were"
			end,
			steps = {
				{ key = "dance", title = "your bubble while you dance, head movement off and strong",
					say = "Stand still outdoors, on foot, nothing targeted. Click Start when asked.", run = Dance },
				{ key = "run", title = "one run forward, head movement off then on, by eye",
					say = "Open flat ground ahead. Run when asked.", run = Run },
				{ key = "reload", title = "head movement at its strongest, then a reload",
					say = "Click Reload when asked.", run = ReloadSet },
				{ key = "afterreload", title = "after the reload: your bubble while you dance, then a run by eye",
					say = "Stand still outdoors, on foot, nothing targeted. Click Start when asked.", run = AfterReload },
				{ key = "tab", title = "the Head Sway tab: on, Strength 4, its controls, the reload owed, then Reload",
					say = "Hands off. Click Reload when asked.", run = FeatureTab },
				{ key = "applied", title = "after the reload: the settings written at load, your bubble at Strength 4, then 0 live",
					say = "Stand still outdoors, on foot, nothing targeted. Click Start when asked.", run = FeatureApplied },
				{ key = "livesetup", title = "Head Sway on at Strength 1, then Reload",
					say = "Hands off. Click Reload when asked.", run = LiveSetup },
				{ key = "liveraise", title = "loaded at 1: your bubble at 1, then 4 written live, then 1 again",
					say = "Stand still outdoors, on foot, nothing targeted. Click Start when asked.", run = LiveRaise },
				{ key = "backsetup", title = "Head Sway on at Strength 4, then Reload",
					say = "Hands off. Click Reload when asked.", run = BackSetup },
				{ key = "backon", title = "loaded at 4: your bubble at 4, then 0 live, then 4 written back live",
					say = "Stand still outdoors, on foot, nothing targeted. Click Start when asked.", run = BackOn },
				{ key = "partial", title = "loaded at 4: your bubble at 4, Strength 0.01 live, 4 back, Standing 0 live and back, then 0 for reference",
						say = "Stand still outdoors, on foot, nothing targeted. Click Start when asked.", run = Partial },
					{ key = "hearth", title = "loaded at 4: Strength 0.01 live, your hearth or portal, then the settings read back and your bubble as left and with 4 written back",
						say = "Have your Hearthstone or a portal ready. Click Start when asked.", run = Hearth },
					{ key = "reloadask", title = "the reload ask: a change's line, dot and in use, its button's box, the box as the settings close",
					say = "Hands off.", handsOff = true, run = ReloadAsk },
			},
		})
	end
end

-- /cine debug shouldergate (2026-12-18, the Overview audit; fix 04acef5f): the Shoulder Cam starts by itself
-- after a /reload with the Cameras heading on CineMode. Step 1 sets that up and asks for the Reload; a frame made as
-- this file loads (before the settings, at login) times what comes next into CinematicDB.shoulderGateTimes, step 2
-- (picked up 2 s after the reload) reads it: when CineMode came on (ns.lastCinematic), when ApplyShoulderCam took
-- the camera on (shoulderCamYours made), when the offset first read over 0.05. Pass: on within 1 s of CineMode, the
-- offset within 3 s. Before the fix the first wait for an unrelated event (a target, a zone, a fight).
do
	local gate = { OFFSET = "test_cameraOverShoulder" }
	-- (Saved variables load AFTER this file runs, so the arm flag is read in the first frame, never here: the first
	-- run, qf7be, looked here, saw nothing, made no watcher and step 2 skipped. 2026-12-18.)
	local from = GetTime()
	local watch = CreateFrame("Frame")
	watch:SetScript("OnUpdate", function(self)
		if not (CinematicDB and CinematicDB.shoulderGateArmed == true) then
			self:SetScript("OnUpdate", nil) -- not armed: the frame does nothing more
			return
		end
		local times = CinematicDB.shoulderGateTimes
		if type(times) ~= "table" or times.first == nil then
			times = {}
			CinematicDB.shoulderGateTimes = times
		end
		local at = GetTime() - from
		if times.first == nil then
			times.first = at
			times.cineAtFirstFrame = ns.lastCinematic and true or false
			times.modeOn = ns.IsCineModeOn and ns.IsCineModeOn() and true or false
		end
		if times.cine == nil and ns.lastCinematic then times.cine = at end
		if times.applied == nil and ns.db and ns.db.shoulderCamYours ~= nil then times.applied = at end
		local value = tonumber(GetCVar(gate.OFFSET))
		if times.offset == nil and value and value > 0.05 then times.offset, times.value = at, value end
		if times.offset or at > 45 then
			times.pause = ns.ShoulderPauseReason and ns.ShoulderPauseReason() or nil
			times.done, times.last = true, at
			self:SetScript("OnUpdate", nil)
		end
	end)
	-- Steps ease and fight (B165, 2026-12-25): the offset every frame while CineMode ends or comes back.
	-- Before the fix it went from full to 0 in one frame, both ways.
	local recorder = CreateFrame("Frame")
	function gate.Stop() recorder:SetScript("OnUpdate", nil) end
	function gate.Record()
		local rows = {}
		gate.rows = rows
		recorder:SetScript("OnUpdate", function()
			if #rows < 60000 then rows[#rows + 1] = { GetTime(), tonumber(GetCVar(gate.OFFSET)) or 0 } end
		end)
	end
	-- to: 0 the middle, 1 over your shoulder. The glide: from the last frame at the start value to the first at the end.
	function gate.Judge(r, what, to)
		gate.Stop()
		local rows, full, biggest = gate.rows, 0, 0
		for i, row in ipairs(rows) do
			full = math.max(full, math.abs(row[2]))
			if i > 1 then biggest = math.max(biggest, math.abs(row[2] - rows[i - 1][2])) end
		end
		local first, last
		for _, row in ipairs(rows) do
			local share = full > 0 and math.abs(row[2]) / full or 0
			if to == 0 then share = 1 - share end
			if share <= 0.02 then first, last = row[1], nil elseif share >= 0.98 and not last then last = row[1] end
		end
		local took = first and last and last - first
		r:Log(("%s: %d frames, full offset %.2f, biggest step in a frame %.2f, glide %s, Off and on again takes %s"):format(what,
			#rows, full, biggest, took and ("%.2f s"):format(took) or "none", tostring(ns.db.shoulderCamPauseTime)))
		r:Verdict(full > 0.2 and biggest <= full * 0.3 and took ~= nil and took >= 0.8 and took <= 2.5,
			("%s: the camera glides, no jump (%s, biggest step %.2f of %.2f)"):format(what,
				took and ("%.2f s"):format(took) or "no glide seen", biggest, full))
	end
	function gate.Ready(r)
		for key, value in pairs({ shoulderCam = true, shoulderCamNoticed = true, cameraModes = true, outsideCineCameras = false,
			outsideCineShoulder = true, shoulderCamPauseTime = 1.5, shoulderCamTalkTurn = false, shoulderCamTargetTurn = false }) do
			r:Set(key, value)
		end
		if not ns.TestSteps.Need(r, "outOfFight") or not ns.TestSteps.Cine(r, true) then return false end
		ns.ApplyShoulderCam()
		-- (Run qc14f: a plain WaitFor hung here, its check already true as it asked; then yourself targeted
		-- held the camera in the middle and the box never said so. Now: at once when it's on, else why not.)
		gate.Till(r, 6, gate.Over)
		return r:NeedsOn("the camera over your shoulder", gate.Over)
	end
	local WHY = { yourself = "you have yourself targeted: press Escape to clear it", indoors = "you're indoors: go outside",
		mounted = "you're mounted: get off" }
	function gate.Over()
		local paused = ns.ShoulderPauseReason()
		if not ns.lastCinematic then return false, "CineMode is off" end
		if paused then return false, WHY[paused] or ("paused: " .. tostring(paused)) end
		return ns.ShoulderBlendShare() >= 1, "still gliding in"
	end
	-- (Looks, never a WaitFor: already so is fine.)
	function gate.Till(r, seconds, fn)
		local till = GetTime() + seconds
		while not fn() and GetTime() < till do r:Sleep(0.1) end
		return fn()
	end
	if ns.TestKit and ns.TestKit.Define then
		ns.TestKit.Define({ name = "shouldergate", key = "shoulderGateTest", title = "Shoulder Cam starts after a reload",
			about = "the Shoulder Cam with the Cameras heading on CineMode: after a /reload it starts as CineMode comes on, not at the next target, zone or fight",
			needs = "outdoors, on foot, out of a fight; CineMode comes on by itself after the reload (Start in CineMode); one click: Reload",
			gamepad = false, cineMode = true, files = { "Camera/ShoulderCam.lua", "Core.lua" },
			cvars = { gate.OFFSET, "CameraReduceUnexpectedMovement" },
			settings = { "shoulderCam", "shoulderCamNoticed", "cameraModes", "outsideCineCameras", "outsideCineShoulder",
				"shoulderCamPauseTime", "shoulderCamTalkTurn", "shoulderCamTargetTurn", "stayInCombat", "exitByRow",
				"calmTime", "calmEndsAtFull" },
			context = function()
				return ("shoulder %s, paused %s, CineMode on %s, lit %s, Cameras heading tick %s"):format(
					tostring(ns.Setting("shoulderCam")), tostring(ns.ShoulderPauseReason and ns.ShoulderPauseReason()),
					tostring(ns.IsCineModeOn and ns.IsCineModeOn()), tostring(ns.lastCinematic), tostring(ns.db.outsideCineCameras))
			end,
			putBack = function()
				CinematicDB.shoulderGateArmed, CinematicDB.shoulderGateTimes = nil, nil
				gate.Stop()
				if ns.ApplyShoulderCam then pcall(ns.ApplyShoulderCam) end
				return "the Shoulder Cam's settings back to yours"
			end,
			steps = {
				{ key = "arm", title = "Shoulder Cam on, the Cameras heading on CineMode, then the Reload",
					run = function(r)
						r:Log(("before the reload: paused %s, CineMode on %s, lit %s"):format(tostring(ns.ShoulderPauseReason and ns.ShoulderPauseReason()),
							tostring(ns.IsCineModeOn and ns.IsCineModeOn()), tostring(ns.lastCinematic)))
						r:Set("shoulderCam", true)
						r:Set("shoulderCamNoticed", true)
						r:Set("cameraModes", true)
						r:Set("outsideCineCameras", false) -- (the heading on CineMode: the gate closed out of CineMode)
						r:Set("outsideCineShoulder", true)
						CinematicDB.shoulderGateTimes = nil
						CinematicDB.shoulderGateArmed = true
						r:WaitFor("Stand outdoors, out of a fight, then click Reload. After it, hands off: it watches the camera start.",
							{ check = function() return false end, buttons = { { kind = "reload" } } })
					end },
				{ key = "watch", title = "the first 45 s after the reload: when CineMode came on and when the camera started",
					say = "Hands off.", handsOff = true,
					run = function(r)
						local t = CinematicDB.shoulderGateTimes
						if not (CinematicDB.shoulderGateArmed and t) then
							return r:Skip("no reload from step 1 came first (nothing was timed)")
						end
						r:WaitFor("Hands off: timing the Shoulder Cam after the reload", { handsOff = true, check = function() return t.done end })
						CinematicDB.shoulderGateArmed = nil
						local function S(v) return v and ("%.2f s"):format(v) or "never" end
						r:Log(("timeline from the file loading: first frame %s (CineMode lit already %s, mode on %s), CineMode lit %s, camera on (ApplyShoulderCam took it) %s, offset over 0.05 %s (%s), paused now %s")
							:format(S(t.first), tostring(t.cineAtFirstFrame), tostring(t.modeOn), S(t.cine), S(t.applied), S(t.offset),
								tostring(t.value), tostring(t.pause)))
						if not t.cine then
							return r:Skip("CineMode never lit within 45 s of the reload: not tested (it wasn't in CineMode)")
						end
						if t.applied and t.applied < t.cine then
							return r:Skip(("the camera was on before CineMode lit (%s, then %s): the gate wasn't closed"):format(S(t.applied), S(t.cine)))
						end
						if t.pause and not t.offset then
							return r:Skip("paused: " .. tostring(t.pause) .. " (stand outdoors, on foot)")
						end
						r:Verdict(t.applied ~= nil and t.applied - t.cine <= 1,
							("the camera took itself on within 1 s of CineMode lighting (lit %s, on %s)"):format(S(t.cine), S(t.applied)))
						r:Verdict(t.offset ~= nil and t.offset - t.cine <= 3,
							("the offset over 0.05 within 3 s of CineMode lighting (lit %s, offset %s)"):format(S(t.cine), S(t.offset)))
					end },
				{ key = "ease", title = "CineMode off and on: the camera glides out and back in (B165)",
					say = "Hands off.", handsOff = true,
					run = function(r)
						if not gate.Ready(r) then return end
						gate.Record()
						ns.TestSteps.Cine(r, false, { settle = 3 })
						gate.Judge(r, "CineMode switched off", 0)
						local d = ns.GetShoulderCamDebug()
						r:Verdict(not d.applied and (tonumber(GetCVar(gate.OFFSET)) or 0) == 0,
							("out of CineMode it's all given back (applied %s, offset %s, centered %s)"):format(tostring(d.applied),
								tostring(GetCVar(gate.OFFSET)), tostring(d.centered)))
						gate.Record()
						ns.TestSteps.Cine(r, true, { settle = 3 })
						gate.Judge(r, "CineMode switched on", 1)
					end },
				{ key = "fight", title = "a real fight: the camera glides to the middle, and back after (B165)",
					say = "One mob or a training dummy near you.",
					run = function(r)
						if not gate.Ready(r) then return end
						r:Set("stayInCombat", false)
						r:Set("exitByRow", false)
						r:Set("calmEndsAtFull", false)
						r:Set("calmTime", 3) -- (back in soon after the fight, to time that too)
						gate.Record()
						if not ns.TestSteps.Need(r, "fight", { ask = "Hit one mob or dummy and watch the camera glide to the middle." }) then
							gate.Stop()
							return r:Skip("no fight")
						end
						r:Sleep(4)
						gate.Judge(r, "a fight started", 0)
						gate.Record() -- (from here: the fight may end while the question's up)
						local _, felt = r:WaitFor("As the fight started, how did the camera go to the middle?",
							{ check = function() return false end, buttons = { "Smooth glide", "It snapped" } })
						r:Verdict(felt == "Smooth glide", "you said: " .. tostring(felt))
						if not ns.TestSteps.Need(r, "outOfFight", { ask = "End the fight, then hands off: the camera glides back." }) then
							gate.Stop()
							return r:Skip("the fight never ended")
						end
						r:Prompt("Hands off: CineMode and the camera come back.", nil, nil, nil, true)
						if not gate.Till(r, 40, gate.Over) then
							gate.Stop()
							return r:Skip("the camera wasn't back 40 s after the fight: " .. tostring(select(2, gate.Over())))
						end
						r:Sleep(0.5)
						gate.Judge(r, "the fight over", 1)
					end },
			},
		})
	end
end

-- (2026-12-20, the same player, DynamicCam OFF ("I turned off all other mods"),
-- Camera speed 5 still like Off. Wheel Zoom is armed only when the Shoulder Cam
-- is on, its notice answered, the camera not paused and the Wheel tab on, and
-- the tab says none of it. One step: each of those states in turn, then the
-- state as found, with what the wheel's keys really are: no timing needed, an
-- unarmed wheel is the game's own zoom, measured in qd322.)
do
	local base = ns.TestKit and ns.TestKit.Has("shoulderpage")
	if base then
		ns.TestKit.Define({ name = "wheelzonearm", key = "wheelZoneArmTest", title = "Wheel Zoom armed or not: every state that leaves it off",
			about = "which Shoulder Cam states leave Camera speed 5 unarmed, and what the wheel's keys are in each",
			needs = "on foot, out of a fight, target nothing", gamepad = false,
			files = base.files, cvars = base.cvars, settings = base.settings, context = base.context, putBack = base.putBack,
			steps = {
				{ key = "armstates", title = "Wheel Zoom armed or not in each state", run = function(r)
					local TAB = ns.WHEEL_ZOOM_TAB_KEY
					if not (TAB and ns.WantWheelZoom and ns.SmoothZoomState and ns.ShoulderPauseReason) then return r:Fail("no Wheel Zoom in this build") end
					if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
					local function Key()
						local ok, action = pcall(GetBindingAction, "MOUSEWHEELUP", true)
						return ok and Text(action) or "?"
					end
					local function Read(label)
						ns.ApplyShoulderCam()
						r:Sleep(0.7)
						local armed, smooth, _, _, _, wheel = ns.SmoothZoomState()
						local db = ns.GetDB()
						r:Log(("ARM %s | wheel armed %s, keys armed %s, smooth %s | pause %s | shoulderCam %s noticed %s always %s tab %s rate %s | another addon's zoom %s | wheel-up key %s | indoors %s mounted %s"):format(
							label, Text(wheel), Text(armed), Text(smooth), Text(ns.ShoulderPauseReason()),
							Text(db.shoulderCam), Text(db.shoulderCamNoticed), Text(db.shoulderCamAlways), Text(db[TAB]),
							Text(db.wheelZoomRate), Text(ns.zoomBypass), Key(),
							Text(IsIndoors and ns.Flag(IsIndoors())), Text(IsMounted and ns.Flag(IsMounted()))))
						return wheel
					end
					-- (As found: your own settings, nothing changed.)
					local found = Read("as found")
					-- (Everything on, outdoors-proof: Always ticks the Show in row.)
					r:Set("shoulderCam", true)
					r:Set("shoulderCamNoticed", true)
					r:Set("shoulderCamAlways", true)
					r:Set(TAB, true)
					r:Set("wheelZoomRate", 5)
					r:Set("outsideCineCameras", true)
					r:Set("outsideCineShoulder", true)
					local on = Read("all on")
					r:Verdict(on == true, "armed with the Shoulder Cam, the notice, Always and the Wheel tab all on")
					-- (Run qa52a, Forever: unarmed with CineMode off and Cameras'
					-- Allow outside CineMode unticked, the default for new installs.
					-- The kit keeps CineMode off.)
					r:Set("outsideCineCameras", false)
					local outside = Read("CineMode off, Cameras not allowed outside CineMode")
					r:Verdict(outside ~= true, ("not armed with CineMode off and Cameras held to CineMode: %s"):format(Text(outside)))
					r:Set("outsideCineCameras", true)
					Read("Cameras allowed outside CineMode again")
					r:Set("shoulderCam", false)
					local off = Read("Shoulder Cam switch off")
					r:Set("shoulderCam", true)
					r:Set(TAB, false)
					local tabOff = Read("Wheel tab off")
					r:Set(TAB, true)
					r:Set("shoulderCamNoticed", false)
					local notice = Read("notice unanswered")
					if ns.ShoulderCamAgree then ns.ShoulderCamAgree() end
					r:Set("shoulderCamNoticed", true)
					r:Set("shoulderCamAlways", false)
					local rule = Read("Always off: your Show in rule here")
					r:Set("shoulderCamAlways", true)
					Read("back all on")
					r:Verdict(off ~= true and tabOff ~= true, ("not armed with the switch off (%s) or the tab off (%s)"):format(Text(off), Text(tabOff)))
					r:Log(("ARM summary: as found %s | notice unanswered %s | Show in rule here %s (self-target needs a protected call: not tried)"):format(
						Text(found), Text(notice), Text(rule)))
				end },
			},
		})
	end
end

-- (2026-12-20, a retail player: Camera speed 5 looks like Off, DynamicCam far
-- quicker. qbc91 ran shoulderpage longzoom to see it with DynamicCam on, but
-- it was never loaded (addons 1: CinematicDev): the run answered nothing.
-- This one lists addons = { "DynamicCam" }, so the kit turns it on itself and
-- stops with one line when it can't. The one step is shoulderpage's longzoom,
-- the same code, taken from that test; everything else is shoulderpage's too.)
do
	local base = ns.TestKit and ns.TestKit.Has("shoulderpage")
	local step
	if base then
		for _, each in ipairs(base.steps) do
			if each.key == "longzoom" then step = each end
		end
	end
	if step then
		ns.TestKit.Define({ name = "wheelzoomdc", key = "wheelZoomDcTest", title = "Wheel Zoom Camera speed with DynamicCam loaded",
			about = "the long zoom timing with DynamicCam loaded: Wheel Zoom armed or standing aside, and how fast quick notches arrive",
			needs = "on foot, out of a fight", gamepad = false, addons = { "DynamicCam" },
			files = base.files, cvars = base.cvars, settings = base.settings, context = base.context, putBack = base.putBack,
			steps = { step,
				-- (2026-12-20: the Wheel Zoom tab with DynamicCam loaded: the note says whose
				-- zoom it is, the sliders are grey, nothing covers anything, a shot of it.)
				{ key = "asidenote", title = "the Wheel Zoom tab with DynamicCam loaded: whose zoom it is and the grey sliders", run = function(r)
					local TAB = ns.WHEEL_ZOOM_TAB_KEY
					if not TAB then return r:Fail("no Wheel Zoom in this build") end
					if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
					r:Set("shoulderCam", true)
					r:Set(TAB, true)
					r:Set("wheelZoomRate", 5)
					r:Verdict(ns.FeatureYieldedTo("shoulderCam") == "DynamicCam",
						("the Shoulder Cam stands aside for %s"):format(Text(ns.FeatureYieldedTo("shoulderCam"))))
					ns.ApplyShoulderCam()
					local ok, err = pcall(ns.OpenOptions, "Controls")
					r:Sleep(0.6)
					local page = ns.controlsPage
					if not (ok and page) then return r:Fail("the Controls page didn't open: " .. Text(err or "no page")) end
					local tab = ns.controlsPage.WHEEL_ZOOM_TAB or 4
					page.Pick(tab)
					r:Sleep(0.6)
					local wzt = ns.wheelZoomTab or {}
					local note = wzt.chip
					wzt.P.moreOpen = true
					wzt.P.Open(wzt.fast:GetParent(), true)
					r:Sleep(0.3)
					r:Verdict(note:IsVisible() and Text(note.said):find("DynamicCam", 1, true) ~= nil,
						("the picture names DynamicCam: %s"):format(Text(note.said)))
					local panel = SettingsPanel or UIParent
					local grey, covered = 0, {}
					for _, key in ipairs({ "step", "glide", "rate", "fast", "extra" }) do
						local control = wzt[key]
						if control and control:IsVisible() then
							-- (A slider greyed by kit.GreyUnless dims its frame: alpha under 1 or a disabled look.)
							if (control:GetAlpha() or 1) < 0.95 or (control.IsEnabled and not control:IsEnabled()) then grey = grey + 1 end
							local hits = r:Overlaps(control, panel)
							if #hits > 0 then covered[#covered + 1] = key .. ": " .. table.concat(hits, ", ") end
						end
					end
					if note then
						local hits = r:Overlaps(note, panel)
						if #hits > 0 then covered[#covered + 1] = "note: " .. table.concat(hits, ", ") end
					end
					r:Verdict(grey == 5, ("%d of 5 settings are greyed"):format(grey))
					r:Verdict(#covered == 0, ("nothing over the note or the settings %s"):format(table.concat(covered, " | ")))
					r:Shot("Wheel Zoom tab with DynamicCam loaded", { behind = panel })
					ns.TestKit.CloseSettings()
				end },
			},
		})
	end
end
