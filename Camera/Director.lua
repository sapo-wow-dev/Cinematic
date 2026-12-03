local _, ns = ...
local CreateFrame, hooksecurefunc, C_Timer = ns.TimedFile("Camera/Director.lua") -- luacheck: ignore 211
ns.Module("cameras", function() -- (the rest of this file: only with Cameras loaded, Modules.lua)

-- The camera director: the one place that works out the scene the cameras
-- go by (ns.DecideScene, Camera.lua: standing still, an event, travel,
-- death...), about 10 times a second and at once when something it goes by
-- changes, instead of every frame. The orbit reads ns.scene
-- (Tools/camera-director-plan.md).
--
-- "At once": a few cheap things are looked at every frame (moving, taxi,
-- turning or the mouse on the camera, CineMode, a fight, the emote, a
-- camera started or stopped by hand, the quest and chat cameras, a script),
-- and some events wake it (AFK, casts, auras, death, logging out). Anything
-- else (a window opening, the standing-still timer running out) is seen on
-- the next tick, at most 0.1 s later.

local TICK = 0.1 -- seconds between decisions with nothing changed

local frame = CreateFrame("Frame")
ns.directorFrame = frame
local sinceTick = math.huge -- (first step decides)
local stepAt = -1 -- the frame (GetTime) it last stepped in
local wake -- why it's to decide on its next step, or nil
local seen = {} -- what it last saw of the cheap things above
local stats = { decides = 0, wakes = 0, ticks = 0, tickChanges = 0, since = GetTime() }
ns.directorStats = stats

-- Something the scene goes by changed: decided on the next step (this
-- frame's, for the orbit).
function ns.WakeDirector(why)
	wake = wake or why or "?"
	-- (Asleep, Enable Cameras off: asked whether it's wanted again, a kept answer.)
	if ns.SyncDirector and not ns.DirectorLive() then ns.SyncDirector() end
end
-- A scene or trigger setting changed (ns.CameraRowsChanged): what's kept per
-- decision (ns.ActiveEvent, ns.PerDecision's) is worked out afresh as next
-- asked, and the scene on the next step.
function ns.DirectorSettingsChanged()
	ns.directorGen = (ns.directorGen or 0) + 1
	if ns.AnyCameraWantedAgain then ns.AnyCameraWantedAgain() end -- (Enable Cameras may have changed too)
	ns.WakeDirector("settings")
	if ns.WakeScriptWatcher then ns.WakeScriptWatcher() end
end

local function Changed(key, value)
	if seen[key] ~= value then
		seen[key] = value
		return true
	end
	return false
end

-- The cheap things, looked at every frame: the first changed one, or nil.
-- (Look is made once: a closure made each frame was garbage every frame.)
local why
local function Look(key, value)
	if Changed(key, value) and not why then why = key end
end
local function WhatChanged()
	why = nil
	Look("cinematic", ns.lastCinematic or false)
	Look("moving", ns.playerMoving or false)
	Look("taxi", ns.OnTaxi() and true or false)
	Look("active", ns.IsPlayerActive() and true or false)
	Look("fight", (InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))) and true or false)
	Look("emote", ns.EmoteEventNow() or false)
	Look("manual", ns.manualCam or false)
	Look("stopped", ns.stoppedCam or false)
	Look("still", ns.stillSince or false) -- (set from elsewhere: a loading screen, a test)
	Look("quest", (ns.QuestCamActive and ns.QuestCamActive()) and true or false)
	Look("chat", (ns.ChatCamActive and ns.ChatCamActive()) and true or false)
	Look("questtalk", (ns.QuestTalkNow and ns.QuestTalkNow()) or false) -- (quest camera scripts)
	Look("skyride", (ns.SkyridingNow and ns.SkyridingNow()) and true or false) -- (the Skyriding Cam)
	Look("glide", (ns.GlidingSpeed and ns.GlidingSpeed() ~= nil) and true or false) -- (taking off, landing)
	Look("script", (ns.PlayingCameraKey and ns.PlayingCameraKey(true)) or false)
	Look("test", ns.testTravel or ns.cameraTesting or false)
	local changed = why
	why = nil
	return changed
end

ns.directorGen = 0 -- decisions so far: ns.ActiveEvent works itself out again on each
local function Decide(why, onTick)
	local before = ns.scene.cam
	ns.directorGen = ns.directorGen + 1
	local scene = ns.DecideScene(ns.lastCinematic, GetTime(), ns.OnTaxi(), ns.IsPlayerActive())
	-- (The camera script watcher sleeps between decisions: woken for this one.
	-- The campfire's loop sleeps too: woken as the camera changes, for the
	-- cozy camera's start.)
	if ns.WakeScriptWatcher then ns.WakeScriptWatcher() end
	if scene.cam ~= before and ns.WakeCampfireLoop then ns.WakeCampfireLoop() end
	-- (And the resting Shoulder Cam: a camera starting pauses it at once.)
	if scene.cam ~= before and ns.ShoulderRestWake then ns.ShoulderRestWake() end
	stats.decides = stats.decides + 1
	seen.still = ns.stillSince or false -- (its own change isn't news)
	-- (A new camera, or none: on the Why window's Recent tab, with what started it.)
	if scene.cam ~= before and ns.WhyCameraChanged then ns.WhyCameraChanged(before, scene.cam) end
	if onTick then
		stats.ticks = stats.ticks + 1
		-- A change only a tick saw: nothing woke it, up to 0.1 s late.
		if scene.cam ~= before then
			stats.tickChanges = stats.tickChanges + 1
			if ns.directorDebug then
				ns.Print(("director: %s -> %s on a tick (nothing woke it)"):format(tostring(before), tostring(scene.cam)))
			end
			ns.Log("director", ("%s -> %s on a tick"):format(tostring(before), tostring(scene.cam)))
		end
	else
		stats.wakes = stats.wakes + 1
		if ns.directorDebug and scene.cam ~= before then
			ns.Print(("director: %s -> %s (%s)"):format(tostring(before), tostring(scene.cam), why))
		end
	end
	-- (Awake for something started by hand, now over, with nothing picked:
	-- asleep again. A kept answer first: picked, nothing more is asked.)
	if ns.AnyCameraWanted and not ns.AnyCameraWanted() and ns.DirectorLive() and not ns.DirectorStartedByHand() then
		ns.SyncDirector()
	end
	return scene
end

-- One step: at most once a frame, from the director's own frame or the
-- orbit, whichever runs first. Gives the scene.
function ns.DirectorStep()
	local now = GetTime()
	if stepAt == now then
		return ns.scene
	end
	local elapsed = stepAt >= 0 and now - stepAt or 0
	stepAt = now
	sinceTick = sinceTick + elapsed
	local why = WhatChanged() or wake
	wake = nil
	local scene = ns.scene
	if why then
		sinceTick = 0
		scene = Decide(why, false)
	elseif sinceTick >= TICK then
		sinceTick = 0
		scene = Decide("tick", true)
	end
	-- The orbit asleep (Camera.lua): woken once a camera of its may have
	-- something to do; meanwhile the mouse held on the camera is noted for it.
	if ns.OrbitAsleep() then
		ns.NoteHeldCameraInput()
		-- (Steering with the mouse while a travel camera plays as its script:
		-- the script's turns go by it.)
		if ns.PlayingCameraScript() ~= nil then ns.UpdateMouseSteer() end
		if not ns.OrbitQuiet(scene) then
			ns.WakeOrbit()
			if ns.directorDebug then ns.Print("director: orbit awake (" .. tostring(why or "tick") .. ")") end
		end
	end
	return scene
end
ns.DirectorStep = ns.Profiled("Camera director", ns.DirectorStep)

-- (Its frame runs with the addon: Core.lua starts and stops it with the
-- orbit's, ns.SetDirectorRunning.)
-- With the orbit asleep (no camera of ours moving the view) and no script
-- steering with the mouse, its own frame steps it IDLE_STEP apart rather
-- than every frame: what it looks at changes far slower than a frame, and a
-- wake (an event: a fight, death, a cast, an aura...) still steps it on the
-- next frame. Awake, the orbit steps it every frame itself. With nothing at
-- all happening (ns.Pace, Core.lua: the same answer the update tick goes by),
-- QUIET_STEP apart: 30 looks a second at the cheap things and a scene 10
-- times a second for nothing, standing still with no camera of ours moving
-- the view; a camera starting a moment later is never noticed (2026-11-20).
-- A fight starting steps it at once. The mouse held on the camera is still
-- noted every frame (a cheap look): a short drag would be missed.
local IDLE_STEP = 1 / 30 -- seconds
local QUIET_STEP = 0.25 -- seconds
local sinceStep = 0
local function OnUpdate(_, elapsed)
	sinceStep = sinceStep + (elapsed or 0)
	local pace = ns.Pace and ns.Pace()
	-- (Walking and fights: IDLE_STEP as ever. ns.Pace counts a walk and a fight
	-- quiet for the update tick since 2026-12-03, pace.moving and pace.fight;
	-- the walk, run and fight cameras go by them here.)
	if sinceStep < (pace and pace.quiet and not pace.moving and not pace.fight and QUIET_STEP or IDLE_STEP) and not wake
		and not (pace and pace.fightStarted) and ns.OrbitAsleep() and ns.PlayingCameraScript() == nil then
		ns.NoteHeldCameraInput()
		return
	end
	sinceStep = 0
	ns.DirectorStep()
end
-- (Timed: the every-frame look before a step. 2026-11-28 profiler audit.)
OnUpdate = ns.Profiled("Camera director guard", OnUpdate)
-- On but unchanged costs nothing (the user, 2026-12-03; Tools/inert-plan.md):
-- with Enable Cameras off (or the Cameras hub above it), no camera, scene,
-- trigger or script of ours can start (ns.CameraOffBesidesRows,
-- ns.TriggerRowNow, the script watcher all say so), so nothing reads the
-- scene: the director sleeps, its frame and wake events off. Its last
-- decision is made with the cameras off, so what it left (ns.activeCam) is
-- what it'd keep deciding. ns.AnyCameraWanted: that answer, kept
-- (ns.SettingsGate, Core.lua); every setting it goes by is a switch.
-- (When unsure: wanted.)
-- Enable Cameras on with nothing under it picked is off too (the user's "on
-- but nothing picked = off"): every trigger's rows (Scenes and Triggers
-- pages, your own triggers too) ticked off or set to no camera, no music
-- and no CineMode (ns.TriggerAnyRow); every camera the director decides
-- (death, flight, walk, run, AFK, cozy, vista, fish, tele, quest, chat) goes
-- by those rows (ns.CameraRowsOff, ns.ActiveEvent), and a script plays only
-- from a row or by hand. The Shoulder Cam, the Skyriding Cam and the login
-- zoom count as picked (the director's scene isn't proven unused by them).
-- Started by hand (a key, the camera wheel, a Test button, a script played
-- by hand) or sitting down: woken for it, ns.DirectorStartedByHand below.
local function CamerasPicked()
	if ns.PageOn ~= nil and not ns.PageOn("cameraModes") then return false end
	local db = ns.db
	if not db or not ns.CAMERA_TRIGGERS or not ns.TriggerAnyRow or not ns.PageOn then return true end
	if ns.Setting("shoulderCam") or ns.Setting("loginZoom") or (ns.isRetail and ns.Setting("skyrideCam")) then
		return true
	end
	for _, trigger in ipairs(ns.CAMERA_TRIGGERS) do
		local key = trigger.key
		if ns.TriggerAnyRow(key) or ns.TriggerAnyRow(key, "music") or ns.TriggerAnyRow(key, "cine") then
			return true
		end
	end
	return false
end
local AnyCameraWanted, AnyCameraWantedAgain = ns.SettingsGate(function()
	-- (An error in it: wanted.)
	local ok, picked = pcall(CamerasPicked)
	return not ok or picked
end)
ns.AnyCameraWanted, ns.AnyCameraWantedAgain = AnyCameraWanted, AnyCameraWantedAgain
-- What keeps it awake with nothing picked: a camera started by hand (its key
-- or the camera wheel: ns.manualCam; the death test), a camera's Test
-- button, a script playing, or an emote (sitting, a seat...): the scene's
-- bookkeeping ends it as you move or turn (ns.IsSitting: the campfire card,
-- the rules' "sitting"). Asked only as it may sleep or wake, not each frame.
function ns.DirectorStartedByHand()
	return ns.manualCam ~= nil or GetTime() < (ns.deathTestUntil or 0) or ns.cameraTesting or ns.testTravel ~= nil
		or (ns.PlayingCameraScript ~= nil and ns.PlayingCameraScript() ~= nil)
		or (ns.EmoteEventNow ~= nil and ns.EmoteEventNow() ~= nil)
end
-- (Plain flags: asked several times a frame. running: the addon's, Core.lua;
-- live: running and wanted, the frame and its events on.)
local running, live = false, false
-- (Running: on, deciding while awake; its answers kept per decision either
-- way, asleep ones held till it wakes or a setting changes. Live: awake.)
function ns.DirectorRunning()
	return running
end
function ns.DirectorLive()
	return live
end
local WAKE_EVENTS, UNIT_WAKE_EVENTS
-- (Asleep but running: dying and coming back are still decided, a frame
-- later (the game's own handlers first), for what reads ns.scene.dead (the
-- frames' pass, Frames.lua). Rare events: no cost.)
local ASLEEP_EVENTS = { PLAYER_DEAD = true, PLAYER_ALIVE = true, PLAYER_UNGHOST = true }
local function SetLive(on)
	if on == live then return end
	live = on
	-- (Going to sleep: one last decision, with nothing picked now. The
	-- standing-still timer then starts afresh as it wakes: one kept while
	-- asleep would start the AFK camera at once.)
	if not on and running then
		Decide("asleep", false)
		ns.stillSince = nil
	end
	frame:SetScript("OnUpdate", on and OnUpdate or nil)
	for _, event in ipairs(WAKE_EVENTS) do
		if on or (running and ASLEEP_EVENTS[event]) then pcall(frame.RegisterEvent, frame, event)
		else frame:UnregisterEvent(event) end
	end
	for _, event in ipairs(UNIT_WAKE_EVENTS) do
		if on then pcall(frame.RegisterUnitEvent, frame, event, "player") else frame:UnregisterEvent(event) end
	end
	-- (With the director off the script watcher works the trigger out each
	-- frame itself, so it's woken to run; on, it sleeps between decisions.)
	if ns.WakeScriptWatcher then ns.WakeScriptWatcher() end
end
-- (Asked again as the settings change: ns.BumpSettings, a scene or trigger
-- row (ns.DirectorSettingsChanged), a wake from elsewhere while asleep.)
local HookHandStarts
function ns.SyncDirector()
	SetLive(running and (AnyCameraWanted() or ns.DirectorStartedByHand()))
	-- (Asleep with Enable Cameras on: a start by hand can come. Off, none
	-- starts anything: no hooks.)
	if running and not live and ns.PageOn and ns.PageOn("cameraModes") then HookHandStarts() end
end
-- (Started by hand with nothing picked: Core.lua's key and wheel start, a
-- Test button, a script played: woken at once. Hooked the first time it
-- sleeps with Enable Cameras on (all loaded by then), never otherwise.)
local handHooked = false
HookHandStarts = function()
	if handHooked then return end
	handHooked = true
	local function Sync() ns.SyncDirector() end
	if Cinematic_StartCam then hooksecurefunc("Cinematic_StartCam", Sync) end
	if ns.CameraTestStart then hooksecurefunc(ns, "CameraTestStart", Sync) end
	if ns.PlayCameraScript then hooksecurefunc(ns, "PlayCameraScript", Sync) end
end
-- (An emote, sitting or a seat noted while asleep: Camera.lua.)
function ns.DirectorNoteEmote()
	if running and not live then ns.SyncDirector() end
end
function ns.SetDirectorRunning(on)
	on = on and true or false
	if on and not running then
		-- (Counted from here for /cine debug director, not from loading in.)
		stats.decides, stats.wakes, stats.ticks, stats.tickChanges, stats.since = 0, 0, 0, 0, GetTime()
	end
	local was = running
	running = on
	ns.SyncDirector()
	-- (Asleep either way: only the asleep events change.)
	if not live and was ~= on then
		for event in pairs(ASLEEP_EVENTS) do
			if on then pcall(frame.RegisterEvent, frame, event) else frame:UnregisterEvent(event) end
		end
	end
end
-- (A settings change: the answers kept per decision afresh too, asleep or not.)
ns.Listen("SETTINGS_CHANGED", function()
	ns.directorGen = ns.directorGen + 1
	ns.SyncDirector()
end)

WAKE_EVENTS = {
	"PLAYER_FLAGS_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
	"PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
	"PLAYER_CAMPING", "PLAYER_QUITING", "LOGOUT_CANCEL",
	"PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "LOADING_SCREEN_DISABLED",
	"PLAYER_MOUNT_DISPLAY_CHANGED",
}
UNIT_WAKE_EVENTS = {
	"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_START",
	"UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_AURA",
}
-- (Registered while it runs and is wanted: SetLive above. Asleep, the
-- asleep events' decision a frame later: one function, no closure.)
local function AsleepDecide()
	if running and not live then Decide("asleep", false) end
end
frame:SetScript("OnEvent", function(_, event)
	if live then
		ns.WakeDirector(event)
	elseif C_Timer and C_Timer.After then
		C_Timer.After(0, AsleepDecide)
	end
end)

-- Worked out once per decision (once a frame while it isn't running):
-- questions about the scene that are asked every frame. fn(key) by its key.
function ns.PerDecision(fn)
	local gen, at, answers = -1, -1, {}
	return function(key)
		local now = GetTime()
		local fresh
		if running then fresh = gen == ns.directorGen else fresh = at == now end
		if not fresh then
			gen, at = ns.directorGen, now
			wipe(answers)
		end
		local answer = answers[key]
		if answer == nil then
			answer = fn(key) and true or false
			answers[key] = answer
		end
		return answer
	end
end
-- (The orbit's mouse steering asked it every frame: 0.1 ms in a profile.)
ns.CameraPlaysHere = ns.PerDecision(ns.CameraPlaysHere)

-- fn() worked out once per decision too (once a frame while it isn't
-- running), its answer kept whatever it is (nil included).
local function PerDecisionValue(fn)
	local gen, at, value = -1, -1, nil
	return function()
		local now = GetTime()
		-- (A settings change, ns.DirectorSettingsChanged, counts as a new
		-- decision either way.)
		local fresh = gen == ns.directorGen and (running or at == now)
		if not fresh then
			gen, at = ns.directorGen, now
			value = fn()
		end
		return value
	end
end
-- (Asked every tick: the music asks which camera mode it is, and the CineMode
-- check whether a camera trigger starts CineMode. What they go by changes
-- only as the scene does.)
ns.CameraMode = PerDecisionValue(ns.CameraMode)
ns.TriggerStartsCine = PerDecisionValue(ns.TriggerStartsCine)

-- /cine debug cvarcost: what one camera speed write costs, as camera scripts
-- make them (ns.SetHeldSpeed: 1.8 ms each in a profile, restyling bars and
-- text). Writes it 20 times (your own value back after), counting the style
-- calls it sets off, and logs the first caller's stack to see whose they are.
function ns.DebugCVarCost()
	local cvar = "cameraYawMoveSpeed"
	local yours = GetCVar(cvar)
	if not yours or InCombatLockdown() then ns.Print("cvarcost: not now (in a fight, or no such setting)") return end
	local names = { "DressStyleEdges", "SetBarTexture", "OutlinedFlags", "StyleFontFile", "SetTextShadow", "RefreshPlate" }
	local kept, counts, stack = {}, {}, nil
	for _, name in ipairs(names) do
		local fn = ns[name]
		if type(fn) == "function" then
			kept[name], counts[name] = fn, 0
			ns[name] = function(...)
				counts[name] = counts[name] + 1
				if not stack then stack = ns.Stack(3, 12, 0) end
				return fn(...)
			end
		end
	end
	local start = debugprofilestop and debugprofilestop() or 0
	for i = 1, 20 do
		SetCVar(cvar, (tonumber(yours) or 180) + (i % 2 == 1 and 1 or 0))
	end
	SetCVar(cvar, yours)
	local ms = (debugprofilestop and debugprofilestop() or 0) - start
	for name, fn in pairs(kept) do ns[name] = fn end
	local parts = {}
	for _, name in ipairs(names) do
		if counts[name] then parts[#parts + 1] = name .. " " .. counts[name] end
	end
	local line = ("cvarcost: 21 writes of %s took %.2f ms (%.3f each); style calls: %s"):format(cvar, ms, ms / 21,
		table.concat(parts, ", "))
	ns.Print(line)
	ns.Log("cvarcost", line)
	ns.Log("cvarcost", "first style call from: " .. (tostring(stack):gsub("%c+", " | ")))
end

-- /cine debug director: its counts, and each scene change in chat (again to stop).
function ns.DirectorDebug()
	ns.directorDebug = not ns.directorDebug
	local secs = math.max(1, GetTime() - stats.since)
	ns.Print(("director: %d decisions in %.0f s (%.1f a second): %d woken, %d ticks; %d scene changes only a tick saw. Scene now: %s. Changes in chat %s"):format(
		stats.decides, secs, stats.decides / secs, stats.wakes, stats.ticks, stats.tickChanges,
		tostring(ns.scene.cam), ns.directorDebug and "on (again to stop)" or "off"))
	ns.Print(("director: the orbit is %s (woken %d times)"):format(ns.OrbitAsleep() and "asleep" or "awake",
		ns.orbitSleeps or 0))
end
end) -- (ns.Module "cameras")
