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
-- the next tick, at most 0.1 s later. (At rest its frame's loop is off, a
-- step on a timer only at a known moment or for what has no wake (Watched,
-- 2026-12-09), and what it watched every frame brings it back: the guard's
-- rest, below, 2026-12-03.)

local TICK = 0.1 -- seconds between decisions with nothing changed

local frame = CreateFrame("Frame")
ns.directorFrame = frame
local sinceTick = math.huge -- (first step decides)
local stepAt = -1 -- the frame (GetTime) it last stepped in
local wake -- why it's to decide on its next step, or nil
-- (Steps from the rest's timer: a millisecond short counts, below. 0 on its frame's loop, as before.)
local timerSlack = 0
local seen = {} -- what it last saw of the cheap things above
local stats = { decides = 0, wakes = 0, ticks = 0, tickChanges = 0, since = GetTime() }
-- (The guard's rest, counted for the perf bench and the offline tests: its
-- runs (timer steps among them), rests, what woke it from one (roused, by
-- why), and each frame it stayed awake, by the first reason it couldn't rest
-- (awake). Fixed strings as keys: nothing made once each is in.)
stats.rest = { runs = 0, timerSteps = 0, sleeps = 0, roused = {}, awake = {} }
ns.directorStats = stats
local Rouse -- (its frame's update loop back from a rest: below)
local rulesStamp = 0 -- (settings changed: the camera rows' rule words looked at again, RulePoll)

-- Something the scene goes by changed: decided on the next step (this
-- frame's, for the orbit).
function ns.WakeDirector(why)
	wake = wake or why or "?"
	-- (Asleep, Enable Cameras off: asked whether it's wanted again, a kept answer.)
	if ns.SyncDirector and not ns.DirectorLive() then ns.SyncDirector() end
	-- (Resting between steps on a timer: its frame's loop back for it. 2026-12-03.)
	if Rouse then Rouse(why or "?") end
end
-- A scene or trigger setting changed (ns.CameraRowsChanged): what's kept per
-- decision (ns.ActiveEvent, ns.PerDecision's) is worked out afresh as next
-- asked, and the scene on the next step.
function ns.DirectorSettingsChanged()
	ns.directorGen = (ns.directorGen or 0) + 1
	rulesStamp = rulesStamp + 1
	if ns.AnyCameraWantedAgain then ns.AnyCameraWantedAgain() end -- (Enable Cameras may have changed too)
	ns.WakeDirector("settings")
	if ns.WakeScriptWatcher then ns.WakeScriptWatcher("settings") end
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

-- (The kit test's measure of the looks above, which the orbit runs every frame while it's awake
-- (2026-12-09, left as they are): ms a call over n calls. Their values unchanged, nothing's news.
-- Dev only: it needs this file's WhatChanged, so it stays here, made only in the dev copy.)
if ns.isDev then
	function ns.DirectorLooksCost(n)
		if not debugprofilestop then return nil end
		local start = debugprofilestop()
		for _ = 1, n do WhatChanged() end
		return (debugprofilestop() - start) / n
	end
end

ns.directorGen = 0 -- decisions so far: ns.ActiveEvent works itself out again on each
local function Decide(why, onTick)
	local before = ns.scene.cam
	ns.directorGen = ns.directorGen + 1
	local scene = ns.DecideScene(ns.lastCinematic, GetTime(), ns.OnTaxi(), ns.IsPlayerActive())
	-- (The camera script watcher sleeps between decisions: told of this one,
	-- woken if its trigger changed (CameraScripts.lua). The campfire's loop
	-- sleeps too: woken as the camera changes, for the cozy camera's start.)
	if ns.ScriptWatcherDecided then ns.ScriptWatcherDecided()
	elseif ns.WakeScriptWatcher then ns.WakeScriptWatcher("a decision") end
	if scene.cam ~= before and ns.WakeCampfireLoop then ns.WakeCampfireLoop() end
	-- (And the resting Shoulder Cam: a camera starting pauses it at once.)
	if scene.cam ~= before and ns.ShoulderRestWake then ns.ShoulderRestWake() end
	stats.decides = stats.decides + 1
	stats.lastWhy = why -- (for the offline tests and /cine debug director: what the last decision was for)
	seen.still = ns.stillSince or false -- (its own change isn't news)
	-- (A new camera, or none: on the Why window's Recent tab, with what started it.)
	if scene.cam ~= before and ns.WhyCameraChanged then ns.WhyCameraChanged(before, scene.cam) end
	if onTick then
		stats.ticks = stats.ticks + 1
		-- A change only a tick saw: nothing woke it, up to 0.1 s late.
		if scene.cam ~= before then
			stats.tickChanges = stats.tickChanges + 1
			-- (In a CPU recording too: whether the rest's slow steps ever catch a camera no wake
			-- announced, in a fight or out. 2026-12-07, with a fight's steps a second apart.)
			if ns.profiling and ns.ProfileCount then
				ns.ProfileCount((InCombatLockdown() or ns.Flag(UnitAffectingCombat("player")))
					and "director: camera changed on a tick (fight)" or "director: camera changed on a tick")
			end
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
	-- (A millisecond short counts on the rest's timer (timerSlack): steps TICK apart there added up to 0.0999..., so only
	-- every other one decided, a fight's decisions halved. Offline matrix, 2026-12-07.)
	elseif sinceTick >= TICK - timerSlack then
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
-- Walking with no Walk or Run camera picked (their rows: camera, music or
-- CineMode): a step TICK apart, as a tick would see it anyway, not 30 a
-- second. Walking cost the guard and its steps 0.067 ms a frame, 0.043
-- standing still (bench perf otherloops, run qa69e 2026-12-03). With the
-- orbit awake it steps the director every frame itself, as before.
-- (ns.perfOld.walkStep: the old way, for the bench.)
local WALK_STEP = TICK
local WalkCamsWanted = ns.SettingsGate(function()
	local any = ns.TriggerAnyRow
	if not any then return true end
	for _, key in ipairs({ "Walk", "Run" }) do
		if any(key) or any(key, "music") or any(key, "cine") then return true end
	end
	return false
end)
ns.DirectorWalkCamsWanted = WalkCamsWanted -- (the perf bench's otherloops step)
-- (Walking with a Walk or Run camera picked too, since 2026-12-04: those cameras play only while
-- auto-running or auto-walking, and once one plays the orbit is awake and steps the director every frame
-- itself; the auto-run keys rouse it at once (HookWakes). Until then it decided 30 times a second the
-- whole walk for an auto-run inferred with no key, which a step TICK apart sees up to 0.1 s later: in
-- Stormwind, 0.05 ms a frame of decisions and 0.07 of its guard, run q3275. ns.perfOld.walkRest: as before.)
-- (Resting, walking now steps REST_STEP apart, not WALK_STEP: Sleep, 2026-12-08. WALK_STEP stays the
-- pace awake, and a script's.)
local function StepWait(pace)
	if not pace or pace.fight then return IDLE_STEP end
	if pace.moving then
		if ns.perfOld and ns.perfOld.walkStep then return IDLE_STEP end
		if ns.perfOld and ns.perfOld.walkRest then return WalkCamsWanted() and IDLE_STEP or WALK_STEP end
		return WALK_STEP
	end
	return pace.quiet and QUIET_STEP or IDLE_STEP
end
local sinceStep = 0
-- Resting between steps (the user, 2026-12-03: "at rest nothing of
-- Cinematic wakes every frame"): standing still with nothing going on
-- (ns.Pace quiet, not walking or in a fight), the orbit asleep, no script
-- steered with the mouse (one playing rests too, at its steps' pace, since
-- 2026-12-06), nothing woken, no gamepad on and no camera input held, its frame's
-- update loop is taken off and the next step comes on a game timer QUIET_STEP
-- on, as the guard would have stepped it (so each decision is the one the
-- frame's loop made, at the same time). Between steps the guard looked
-- every frame only for what's below, each of which now brings the loop back
-- at once (Rouse):
--   a wake (ns.WakeDirector: its events, a scene of yours, a setting): Rouse;
--   the mouse held on the camera (ns.NoteHeldCameraInput reads the camera
--     grab, CameraOrSelectOrMove/TurnOrAction, and mouselook): their Start and
--     Stop hooked, MouselookStart/Stop too, and PLAYER_STARTED/STOPPED_LOOKING
--     and _TURNING; while held it rests too since 2026-12-07 (the hold read as
--     asked, ns.GetLastCameraInput; the let-go stamped by those hooks), it no
--     longer stays awake noting it every frame (the keyboard's MoveView*
--     moves it never read: Camera.lua notes those itself);
--   the gamepad's camera stick (no event): with a gamepad on
--     (GamePadEnable, read once a second and on CVAR_UPDATE) it never rests;
--   walking or a fight starting (pace.moving, pace.fight): PLAYER_STARTED_MOVING,
--     PLAYER_REGEN_DISABLED (a wake event already), UNIT_FLAGS; a fight rests
--     too since 2026-12-07, its steps REST_STEP apart its first FIGHT_SETTLE
--     seconds, FIGHT_STEP after, walking or not;
--   the pace busy (ns.Pace not quiet): rests too since 2026-12-07 (RestNo);
--   the orbit waking or a script starting: the orbit steps the director every
--     frame itself while awake; ns.PlayCameraScript hooked.
-- And what the steps decide by that has an event now decides at once
-- (it waited for the next step before): an NPC's window (gossip, quest,
-- vendor, flight master, a book), CineMode starting or ending, a camera
-- started or stopped by hand, an emote. The standing-still timer's end brings
-- a step at that moment.
-- What the steps looked for every QUIET_STEP with no event (2026-12-03,
-- checked in the game's own UI source, Forever):
--   a menu window (the Escape menu, options, spellbook, map...: no event,
--     the game shows them from its own code): their OnShow and OnHide hooked
--     (Core.lua's windows, ns.WINDOWS, with the Escape menu and the barber's
--     chair), those loaded later as their addon loads (ADDON_LOADED);
--   a cast's end: UNIT_SPELLCAST_STOP and the rest were wake events already;
--     an empowered cast's start and end (retail and Forever) added;
--   the Calm Timer's end (cameras that wait for it): a known time, a step
--     then (ns.CalmLeft), and its early end (calmEndsAtFull) a wake;
--   the sheathe key (a weapon drawn by it starts the cozy camera; drawn has
--     no event, and counts only within SHEATH_WINDOW of the key): steps
--     QUIET_STEP apart that long after the key;
--   the camera input pause running out: no decision goes by it (only the
--     orbit, awake, UpdateOrbit's IsAdjustingCamera): nothing to time.
-- What's left with no wake of its own: the words of the camera rows' and
-- held triggers' rules that have none, each looked at only as often as it
-- can change (RulePoll, below: position words while moving, weather
-- outdoors, the time of day at its next change, any other REST_STEP apart).
-- Chat Cam's conversation starting or ending wakes it (ChatCam.lua).
-- (ns.perfOld.directorSleep: every frame, as before, for the bench.
-- ns.perfOld.directorQuiet: a step QUIET_STEP apart at rest, as before.)
local REST_STEP = 1 -- seconds
-- (A fight past its first FIGHT_SETTLE seconds: a step FIGHT_STEP apart. No camera can start in a fight
-- (the orbit's want needs no InCombatLockdown, Camera.lua; scripts refuse, CameraScripts.lua), and what
-- changes the scene in one has a wake (death, casts, auras, moving, mouselook, Chat Cam, the fight's
-- end). Its first seconds keep REST_STEP: the quest camera a fight ends (QuestCam.lua) goes on its next
-- step, after the fight's start decided. Replay bench 2026-12-07, calibrate-quest-forever (15% of its
-- frames in a fight): no step ever changed the camera ("director: camera changed on a tick" 0).
-- ns.perfOld.directorFightRest: REST_STEP the whole fight, and walking in one WALK_STEP, as before.)
local FIGHT_STEP, FIGHT_SETTLE = 5, 3
local SHEATH_WINDOW = 1.5 -- seconds (Camera.lua's WeaponCozy: drawn within 1.5 s of the key)
local sleep = { frameOn = false, sleptAt = 0, dueAt = 0, dueWhy = nil, quickUntil = 0, padOn = false,
	padAt = -math.huge, hooked = false, free = {} }
-- (Whether a gamepad's on: only for ns.perfOld.directorPadAwake, awake every
-- frame with one, as before 2026-12-09; it rests now, its stick rousing it,
-- RestNo. Read once a second.)
local function PadInUse(now)
	if now - sleep.padAt >= 1 then
		sleep.padAt = now
		-- (Not GamePadEnable itself: 1 on Forever with the gamepad UI off. Core.lua.)
		sleep.padOn = ns.PadCameraLive and ns.PadCameraLive() and true or false
	end
	return sleep.padOn
end
-- Why it can't rest now (the first reason, a fixed string), or nil: it may.
-- (Each frame it stays awake is counted by it, stats.rest.awake, and in a CPU
-- recording "director awake: <why>": run qa976 had the guard on 36% of the
-- frames out of CineMode with no wake noted, cause not known.)
local function RestNo(pace, now)
	if ns.perfOld and ns.perfOld.directorSleep then return "old pace" end
	if wake then return "woken" end
	if not pace then return "no pace" end
	-- (A fight, a busy pace and the mouse on the camera rest too, since 2026-12-07 (the user: "it should be
	-- event-based"; /perf forever-2026-12-07-1153: awake "not quiet" 0.31 a frame, "mouse on the camera"
	-- 0.23, "fight" 0.18, the guard 0.038 ms a frame). None of the pace's busy reasons is a scene input
	-- without a wake of its own (fades, the settle after a target, a tooltip, a modifier key, chat typing:
	-- the scene never reads them; taxi, death and a fight's start wake it; Chat Cam's conversation wakes it,
	-- ChatCam.lua). In a fight its steps come REST_STEP apart, then FIGHT_STEP, on the timer (Sleep);
	-- UNIT_FLAGS rouses it for a fight seen by UnitAffectingCombat alone. Held on the camera, nothing is
	-- noted every frame: ns.GetLastCameraInput reads the hold as asked, the let-go is stamped by its hooks
	-- (Camera.lua). ns.perfOld.directorBusyRest: awake for each, as before.)
	local busyOld = ns.perfOld and ns.perfOld.directorBusyRest
	if pace.fight and busyOld then return "fight" end
	-- (Walking rests too, its steps WALK_STEP apart on the timer (Sleep): what the guard looked at every
	-- frame while walking has a rouse of its own (stopping, the mouse on the camera, the auto-run keys,
	-- a fight, a wake). 2026-12-04, run q3275: awake every frame of a walk, 0.07 ms a frame in Stormwind.
	-- ns.perfOld.walkRest or .walkStep: awake every frame walking, as before.)
	if pace.moving and ns.perfOld and (ns.perfOld.walkRest or ns.perfOld.walkStep) then return "moving" end
	if not pace.quiet and busyOld then return "not quiet" end
	if not ns.DirectorLive() then return "not live" end
	-- (The orbit awake (a camera of ours moving the view): it steps the director every frame itself
	-- (ns.UpdateOrbit: ns.UpdateMouseSteer, then ns.DirectorStep), so the guard rests, a step a second
	-- on its timer in case the orbit stops some other way, and its falling asleep rouses it at once
	-- (ns.DirectorOrbitSlept, Camera.lua). It stayed awake every frame alongside, doing nothing the
	-- orbit's step didn't. Not while suspended: the orbit's Step returns early then. 2026-12-07.
	-- ns.perfOld.directorOrbitRest: awake beside the orbit, as before.)
	if not ns.OrbitAsleep() then
		if (ns.perfOld and ns.perfOld.directorOrbitRest) or (ns.IsSuspended and ns.IsSuspended()) then
			return "orbit awake"
		end
		return nil
	end
	-- (A script playing rests too, since 2026-12-06 (/perf: "director awake:
	-- script" 92 a second on the run camera, q0b21): its every-frame look
	-- between steps was only the mouse steering (ns.UpdateMouseSteer), and
	-- steering needs mouselook, whose start rouses it (MouselookStart,
	-- TurnOrActionStart, PLAYER_STARTED_LOOKING), as do the auto-run keys and
	-- the left button (CameraOrSelectOrMoveStart). Awake while mouselooking or
	-- steering, read every frame as before. Its steps keep their pace: Sleep.
	-- ns.perfOld.directorScriptRest: awake every frame a script plays, as before.)
	if ns.PlayingCameraScript() ~= nil then
		if ns.perfOld and ns.perfOld.directorScriptRest then return "script" end
		if ns.mouseSteering or (IsMouselooking and IsMouselooking()) then return "script steering" end
	end
	-- (A gamepad on rests too since 2026-12-09: its camera stick pushed or let go rouses it (Camera.lua's
	-- PadState, read every frame by the speed watch while the pad is live). ns.perfOld.directorPadAwake:
	-- awake every frame with one on, as before.)
	if ns.perfOld and ns.perfOld.directorPadAwake and PadInUse(now) then return "gamepad" end
	if busyOld and ns.IsMouseOnCamera and ns.IsMouseOnCamera() then return "mouse on the camera" end
	return nil
end
-- ("director awake: <why>", made once a reason.)
local AWAKE_LABEL = setmetatable({}, { __index = function(labels, why)
	local label = "director awake: " .. tostring(why)
	labels[why] = label
	return label
end })
local OnUpdate, TimerStep, HookWakes
-- (Since 2026-12-09 (the user: "never wakes for nothing") no step comes on a timer at all unless
-- something with no wake of its own needs one: Watched. Walking, a fight, standing still and the orbit
-- awake no longer step a second apart (or FIGHT_STEP); a step comes only at a known moment (the
-- standing-still timer's end, the Calm Timer's, auto-run with no key, a Walk or Run camera's Wait, a
-- trigger's wait or cooldown, a rule word's event settled) or for the watches below. Replay bench
-- 2026-12-08: "director: camera changed on a tick" 0 in all 22 recordings with the saved settings.)
-- (ns.perfOld.<flag>: the old steps back, for the bench: directorWalkTimer walking, directorFightTimer in
-- a fight, directorOrbitBackup with the orbit awake, directorRestPoll standing still.)
local function OldTimer(pace, orbitSteps)
	local o = ns.perfOld
	if not o then return false end
	if orbitSteps then return o.directorOrbitBackup end
	if pace and pace.fight then return o.directorFightTimer or o.directorFightRest end
	if pace and pace.moving then return o.directorWalkTimer end
	return o.directorRestPoll
end
local RulePoll -- (below: the rule words' looks)
-- What still needs a step with no wake, the seconds between them (math.huge: nothing):
--   a quest giver's conversation (QuestCam.lua's wait, close grace and ease back: no wake), REST_STEP;
--   the Skyriding Cam on and moving or gliding (its up and down times), REST_STEP;
--   a camera row's or trigger's rule words with no event (RulePoll).
local function Watched(pace, now)
	local wait = math.huge
	if ns.QuestTalkBusy and ns.QuestTalkBusy() then wait = REST_STEP end
	if ns.SkyrideCamOn and ns.SkyrideCamOn() and ((pace and pace.moving) or (ns.GlidingSpeed and ns.GlidingSpeed())) then
		wait = REST_STEP
	end
	local rule = RulePoll(pace, now)
	if rule < wait then wait = rule end
	return wait
end
-- The rest's timer. It can come before its time by GetTime (the engine rule forever.c_timer.early-by-gettime,
-- 2026-12-13): let go then, as an earlier rest's is, its step never came, the standing-still camera's start
-- or the Calm Timer's end missed till something else woke it. So each timer has a function of its own (sleep.timer:
-- this rest's), and this rest's, come early, is asked again for what's left (TimerStep). Not counted out, as the
-- Shoulder Cam's (drive.TimerStep): its waits are a second at most, here an earlier rest's may be due an hour on,
-- and held the count up till then.
-- Cost: a rest, one taken off a list and put back, nothing made once there's one for each timer out at once (LONG:
-- a longer wait in parts, so an hour's don't gather there). Once a minute of a wait that long, a compare.
local LONG = 60 -- seconds
local function AskStep(wait)
	local free = sleep.free
	local fire = free[#free]
	if fire then
		free[#free] = nil
	else
		fire = function()
			free[#free + 1] = fire
			if sleep.timer ~= fire then return end -- (an earlier rest's)
			sleep.timer = nil
			TimerStep()
		end
	end
	if wait > LONG then wait = LONG end
	sleep.timer, sleep.comesAt = fire, GetTime() + wait
	C_Timer.After(wait, fire)
end
-- The guard's frame loop off till the next step, on a timer.
local function Sleep(now)
	if sleep.frameOn then
		sleep.frameOn = false
		frame:SetScript("OnUpdate", nil)
	end
	sleep.sleptAt = now
	stats.rest.sleeps = stats.rest.sleeps + 1
	local old = ns.perfOld and ns.perfOld.directorQuiet
	local wait = (old or now < sleep.quickUntil) and QUIET_STEP or REST_STEP
	-- (Walking: a step WALK_STEP apart, as its loop stepped it awake. ns.Pace is kept for the frame.
	-- A fight standing still: REST_STEP, as at rest, since 2026-12-07. No camera starts on a fight (the
	-- trigger rows, CameraRows.lua); what starts in one has a wake (death, casts, auras, windows, the
	-- fight's end); its TICK steps re-decided ~9.5 times a second, ~0.2 ms each, 0.020 ms a frame in
	-- /perf forever-2026-12-07-1233 (98% fight). The one thing they kept fresh, the fight's last moment
	-- for the Calm Timer's cameras, is stamped at its end now (Camera.lua ns.DecideScene).
	-- ns.perfOld.directorFightTick: TICK apart, as the first rest in a fight.)
	local pace = ns.Pace and ns.Pace()
	local fightTick = pace and pace.fight and ns.perfOld and ns.perfOld.directorFightTick
	local fightRest = pace and pace.fight and not fightTick and not (ns.perfOld and ns.perfOld.directorFightRest)
	if pace and pace.fight then
		sleep.fightAt = sleep.fightAt or now
	else
		sleep.fightAt = nil
	end
	-- (Walking: REST_STEP apart as standing still, since 2026-12-08 (the user: "why not event based?").
	-- What the WALK_STEP steps watched for each has its own wake now: the auto-run keys, the walk/run
	-- toggle (ToggleRun), a movement key or the mouse buttons pressed or let go while moving, and the
	-- moment moving with no key held turns into auto-run (a step due then, below). /perf
	-- forever-2026-12-08: walking in a city, ~7 decisions a second, 0.072 ms a frame, none changing the
	-- camera. ns.perfOld.walkTick: WALK_STEP apart, as before.)
	local walkTick = pace and pace.moving and ns.perfOld and ns.perfOld.walkTick
	if fightRest then
		-- (Walking in one too: the walk and run cameras can't start in a fight.)
		if not old and now >= sleep.quickUntil and now - sleep.fightAt >= FIGHT_SETTLE then wait = FIGHT_STEP end
	elseif (walkTick or fightTick) and wait > WALK_STEP then
		wait = WALK_STEP
	end
	-- (The orbit awake steps it every frame: the timer's step a second only stands by. 2026-12-07.)
	local orbitSteps = not ns.OrbitAsleep()
	if orbitSteps then wait = REST_STEP end
	-- (No step for nothing, 2026-12-09: only what's watched, and the known moments below.)
	sleep.gateDue = nil -- (RulePoll's, this rest's)
	if not old and not walkTick and not fightTick and now >= sleep.quickUntil and not OldTimer(pace, orbitSteps) then
		wait = Watched(pace, now)
	end
	-- (A script playing: its steps as its loop stepped them awake, StepWait.)
	if ns.PlayingCameraScript() ~= nil and not orbitSteps then
		local step = StepWait(pace)
		if wait > step then wait = step end
	end
	wait = wait - sinceStep
	-- (The standing-still timer's end, if it comes first: a step then.)
	local still, delay = ns.stillSince, ns.db and ns.db.idleOrbitDelay
	sleep.dueWhy = nil
	-- (Not in a fight: the AFK camera can't start in one; the fight's end decides at once.)
	if still and type(delay) == "number" and not fightRest then
		-- (A millisecond past it: the timer may come up to half of one early (TimerStep), which decided it
		-- not yet over and stepped again a frame later. Offline matrix, 2026-12-09.)
		local left = still + delay + 0.001 - now
		if left > 0.001 and left < wait then wait, sleep.dueWhy = left, "standing still" end
	end
	-- (The Calm Timer's end: a step just after it, for the cameras that wait for it.)
	local calm = not old and ns.CalmLeft and ns.CalmLeft()
	if calm and calm > 0 and calm + 0.01 < wait then wait, sleep.dueWhy = calm + 0.01, "Calm Timer over" end
	-- (A Chat camera's conversation over, chatCamQuiet after its last line: a step just after. More lines
	-- since: that step finds it still on, and the next rest is till the new end. 2026-12-13.)
	local chat = ns.ScriptChatLeft and ns.ScriptChatLeft()
	if chat and chat > 0 and chat + 0.01 < wait then wait, sleep.dueWhy = chat + 0.01, "chat over" end
	-- (Moving with no key held: a step just after it turns into auto-run (Core.lua ns.AutoRunInferAt),
	-- for the run camera. Not in a fight: no camera starts in one.)
	if pace and pace.moving and not fightRest and not walkTick and ns.AutoRunInferAt then
		local at = ns.AutoRunInferAt()
		local left = at and at + 0.01 - now
		if left and left > 0 and left < wait then wait, sleep.dueWhy = left, "auto-run (no key)" end
	end
	-- (A rule's word[secs:n] coming true (autorun[secs:15]): a step just after, no event fires then.)
	local heldAt = ns.HeldWordDue and ns.HeldWordDue()
	local heldLeft = heldAt and heldAt + 0.01 - now
	if heldLeft and heldLeft > 0 and heldLeft < wait then wait, sleep.dueWhy = heldLeft, "a word's [secs] over" end
	-- (A Walk or Run camera's Wait (walkCameraDelay, runCameraDelay) running out while you travel: a step
	-- just after. Walking stepped a second apart before 2026-12-09 and saw it then.)
	local travelSince, db = ns.travelSince, ns.db
	if pace and pace.moving and not fightRest and travelSince and db then
		local walkDelay, walkSince = db.walkCameraDelay, travelSince.walk
		if type(walkDelay) == "number" and walkDelay > 0 and walkSince then
			local left = walkSince + walkDelay + 0.01 - now
			if left > 0 and left < wait then wait, sleep.dueWhy = left, "travel wait over" end
		end
		local runDelay, runSince = db.runCameraDelay, travelSince.run
		if type(runDelay) == "number" and runDelay > 0 and runSince then
			local left = runSince + runDelay + 0.01 - now
			if left > 0 and left < wait then wait, sleep.dueWhy = left, "travel wait over" end
		end
	end
	-- (A trigger of ours held by its wait or cooldown: a step as it runs out. Its Only if: RulePoll.)
	local gate = sleep.gateDue
	if gate and gate > 0 and gate + 0.01 < wait then wait, sleep.dueWhy = gate + 0.01, "trigger wait over" end
	-- (A rule word's event: the game's answer may come a moment after it (the facts' settle, 0.5 s), and
	-- a camera row's answer is kept NOW_HOLD: a step once it's settled. ns.DirectorFactsEvent.)
	local settle = sleep.settleAt
	if settle and settle <= now + 0.002 then -- (the timer may come up to half a millisecond early: TimerStep)
		-- (Taken: the events since it, one more, REST_STEP on at the soonest: a stream of them a step a
		-- second, as the old poll, never pushed on for good.)
		local nxt = sleep.settleNext
		sleep.settleNext = nil
		settle = nxt and math.max(nxt, now + REST_STEP) or nil
		sleep.settleAt = settle
	end
	if settle then
		local left = settle - now
		if left < wait then wait, sleep.dueWhy = left, "rule word settled" end
	end
	if wait == math.huge then
		-- (Nothing to step for: no timer. A wake, a rouse or the next rest's own sum brings the next step.)
		sleep.dueAt, sleep.timer = math.huge, nil
		stats.rest.timerless = (stats.rest.timerless or 0) + 1
	else
		if wait < 0.001 then wait = 0.001 end
		sleep.dueAt = now + wait
		AskStep(wait)
	end
	if not sleep.hooked then HookWakes() end
end
-- (A start noted: counted, and in a CPU recording, "loop woke: Camera director <- why".)
local function NoteStart(why)
	local roused = stats.rest.roused
	roused[why] = (roused[why] or 0) + 1
	if ns.NoteLoopWake then ns.NoteLoopWake("Camera director", why) end
end
-- (Awake again: its frame's loop back, the time asleep counted toward the step.)
local function Awake(why)
	if sleep.frameOn then return end
	sleep.frameOn = true
	frame:SetScript("OnUpdate", OnUpdate)
	NoteStart(why)
end
-- (Its first frame back steps it: something it watched changed (moving, the
-- mouse on the camera, a wake), which waited for the step's pace before, up
-- to a frame or two late after a rest. padOnly: a setting or the gamepad,
-- which only the rest goes by: no step for it.)
Rouse = function(why, padOnly)
	if sleep.frameOn or not ns.DirectorLive() then return end
	local now = GetTime()
	sinceStep = sinceStep + (now - sleep.sleptAt)
	sleep.sleptAt = now
	if not padOnly then sleep.stepNow = true end
	Awake(why)
end
OnUpdate = function(_, elapsed)
	sinceStep = sinceStep + (elapsed or 0)
	local pace = ns.Pace and ns.Pace()
	-- (Fights: IDLE_STEP as ever. ns.Pace counts a walk and a fight quiet for
	-- the update tick since 2026-12-03, pace.moving and pace.fight; the walk,
	-- run and fight cameras go by them here. The wait asked only once a short
	-- step's gone by.)
	-- (A camera script playing, the orbit asleep: stepped at the same pace, its
	-- mouse steering read every frame between, which is all its every-frame
	-- step was for. 2026-12-05 walkreal: 17 steps a second on the run camera,
	-- every frame on a long auto-run. ns.perfOld.directorScriptStep: as before.)
	local playing = ns.PlayingCameraScript() ~= nil
	-- (A millisecond short counts, as the tick's: a rest timer due WALK_STEP on found 0.0999... and
	-- waited a frame more. 2026-12-07.)
	-- (Only on the timer: on its frame's loop a millisecond short changed how often it decided awake,
	-- the replay bench's calls into the game with it, 2026-12-07.)
	local wait = StepWait(pace)
	if (sinceStep < IDLE_STEP - timerSlack or sinceStep < wait - timerSlack) and not wake and not sleep.stepNow
		and not (pace and pace.fightStarted) and ns.OrbitAsleep()
		and not (playing and ns.perfOld and ns.perfOld.directorScriptStep) then
		ns.NoteHeldCameraInput()
		if playing then ns.UpdateMouseSteer() end
	else
		sinceStep, sleep.stepNow = 0, false
		ns.DirectorStep()
	end
	-- (Rest till the next step, or stay on every frame, counted by why.)
	local rest = stats.rest
	rest.runs = rest.runs + 1
	-- (Run by its frame while it thinks it rests: its script set again by
	-- something else. Counted, and taken off as it rests.)
	local stray = not sleep.frameOn and not sleep.inTimer
	if stray then rest.stray = (rest.stray or 0) + 1 end
	local now = GetTime()
	local no = RestNo(pace, now)
	if not no then
		if stray then frame:SetScript("OnUpdate", nil) end
		Sleep(now)
		return
	end
	rest.awake[no] = (rest.awake[no] or 0) + 1
	if ns.profiling and ns.ProfileCount then ns.ProfileCount(AWAKE_LABEL[no]) end
	Awake(no)
end
-- (Timed: the every-frame look before a step. 2026-11-28 profiler audit.
-- Its steps on the rest timer too, called from TimerStep.)
OnUpdate = ns.Profiled("Camera director guard", OnUpdate)
TimerStep = function()
	if sleep.frameOn or not ns.DirectorLive() then return end
	local now = GetTime()
	if now < sleep.dueAt - 0.0005 then
		-- (Early, or a LONG part of the wait done: asked again for the rest of it. How many, and by how much at
		-- most: for /cine debug calmend 2.)
		local early, rest = sleep.comesAt - now, stats.rest
		if early > 0.0005 then
			rest.early = (rest.early or 0) + 1
			if early > (rest.earliest or 0) then rest.earliest = early end
		end
		return AskStep(math.max(sleep.dueAt - now, 0.001))
	end
	local elapsed = now - sleep.sleptAt
	sleep.sleptAt = now
	stats.rest.timerSteps = stats.rest.timerSteps + 1
	-- (Due at a known moment (the standing-still timer's end, the Calm Timer's): decided now.)
	if sleep.dueWhy then
		wake = wake or sleep.dueWhy
		sleep.dueWhy = nil
	end
	sleep.inTimer, timerSlack = true, 0.001
	OnUpdate(frame, elapsed)
	sleep.inTimer, timerSlack = false, 0
end
-- What brings it back (above), hooked and registered the first time it rests
-- (everything's loaded by then). One function each, made once.
-- (Moving: both mouse buttons held or let go moves you by hand or stops it (Core.lua's AnyMovementKey),
-- a decision at once since walking rests a second apart. 2026-12-08.)
local function RouseInput()
	if ns.playerMoving and ns.DirectorLive() then ns.WakeDirector("camera input while moving") return end
	Rouse("camera input")
end
-- (Mouselook's start and end: the hold noted, the let-go stamped (Camera.lua), as the guard noted it
-- every frame before it rested while held. The mouse buttons' own hooks are Camera.lua's. 2026-12-07.)
local function MouselookStarted()
	if ns.NoteHeldCameraInput then ns.NoteHeldCameraInput() end
	Rouse("camera input")
end
local function MouselookEnded()
	if ns.CameraHeldLetGo then ns.CameraHeldLetGo() end
	Rouse("camera input")
end
-- (The auto-run keys: a walk or run camera may start (Core.lua's own hooks set ns.autoRunning first,
-- hooked before these). 2026-12-04, with walking at rest.)
-- A wake, not a rouse: auto-run isn't among what a step looks at (WhatChanged), so a rouse stepped it
-- without a decision, up to 0.1 s late (the offline matrix, frame 8 against the old way's 1).
local function RouseAutoRun() if ns.DirectorLive() then ns.WakeDirector("auto-run") end end
-- (Walking rests REST_STEP apart since 2026-12-08: what its WALK_STEP steps caught, a decision at once.
-- The walk/run toggle (Core.lua's ToggleRun hook flips ns.walking first: the walk or run camera). A
-- movement key pressed or let go while moving (moving by hand or not, auto-run ended by a key: Core.lua's
-- hooks first). The turn keys count only while mouselooking, where they strafe (Core.lua's KeyCounts):
-- a keyboard turner's turns while auto-running decide nothing. Per key press, not per frame.)
local function WakeWalkToggle() if ns.DirectorLive() then ns.WakeDirector("walk or run") end end
local function WakeMoveKey()
	if ns.playerMoving and ns.DirectorLive() then ns.WakeDirector("movement key") end
end
local function WakeStrafeKey()
	if ns.playerMoving and IsMouselooking and ns.Flag(IsMouselooking()) and ns.DirectorLive() then
		ns.WakeDirector("movement key")
	end
end
local MOVE_KEYS = { "MoveForward", "MoveBackward", "StrafeLeft", "StrafeRight", "MoveAndSteer" }
local TURN_KEYS = { "TurnLeft", "TurnRight" }
local function WakeHandStart() ns.WakeDirector("a camera started or stopped") end
local function WakeCineMode() if ns.DirectorLive() then ns.WakeDirector("CineMode") end end
-- (Not the keyboard's MoveView* moves: the guard never read them (Camera.lua's
-- own hooks note them as camera input), and our own cameras call them many
-- times a second, each a wake for nothing.)
local INPUT_HOOKS = { "CameraOrSelectOrMoveStart", "CameraOrSelectOrMoveStop", "TurnOrActionStart",
	"TurnOrActionStop" }
-- (Brings the loop back: it looks at the pace, the mouse and the pad itself.)
local ROUSE_EVENTS = { "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING", "PLAYER_STARTED_LOOKING",
	"PLAYER_STOPPED_LOOKING", "PLAYER_STARTED_TURNING", "PLAYER_STOPPED_TURNING", "CVAR_UPDATE",
	"GAME_PAD_ACTIVE_CHANGED", "GAME_PAD_CONNECTED", "GAME_PAD_DISCONNECTED" }
-- (A decision at once: the NPC windows (Core.lua's NPC_WINDOWS: ns.NPCWindowOpen),
-- the quest and chat cameras' windows, a movie.)
local WAKE_NOW_EVENTS = { "GOSSIP_SHOW", "GOSSIP_CLOSED", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS",
	"QUEST_COMPLETE", "QUEST_FINISHED", "MERCHANT_SHOW", "MERCHANT_CLOSED", "TAXIMAP_OPENED", "TAXIMAP_CLOSED",
	"ITEM_TEXT_BEGIN", "ITEM_TEXT_CLOSED", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
	"PLAYER_INTERACTION_MANAGER_FRAME_HIDE", "CINEMATIC_START", "CINEMATIC_STOP", "PLAY_MOVIE", "STOP_MOVIE" }
local wakeNow = {}
for _, event in ipairs(WAKE_NOW_EVENTS) do wakeNow[event] = true end
-- (Menu windows: no event; their OnShow and OnHide hooked, each once, those
-- not made yet as their addon loads. A decision at once, as for an NPC's.)
local WINDOW_EXTRA = { "GameMenuFrame", "BarberShopFrame" } -- (pause the cameras, not in ns.WINDOWS)
local windowHooked = {}
local function WakeWindow() if ns.DirectorLive() then ns.WakeDirector("a window") end end
local function HookWindow(name)
	if windowHooked[name] then return end
	local window = _G[name]
	if type(window) ~= "table" or type(window.HookScript) ~= "function" then return end
	windowHooked[name] = true
	pcall(window.HookScript, window, "OnShow", WakeWindow)
	pcall(window.HookScript, window, "OnHide", WakeWindow)
end
local function HookWindows()
	for name in pairs(ns.WINDOWS or {}) do HookWindow(name) end
	for _, name in ipairs(WINDOW_EXTRA) do HookWindow(name) end
end
-- (The sheathe key: steps QUIET_STEP apart while a weapon drawn by it counts.)
local function SheathKey()
	sleep.quickUntil = GetTime() + SHEATH_WINDOW
	Rouse("sheathe key")
end
-- (The Calm Timer cut short, calmEndsAtFull: decided now. Registered once.)
if ns.OnCalmEnd then
	ns.OnCalmEnd(function() if ns.DirectorLive() then ns.WakeDirector("Calm Timer over") end end)
end
local sleepEvents = CreateFrame("Frame")
sleepEvents:SetScript("OnEvent", function(_, event, name)
	if event == "ADDON_LOADED" then
		HookWindows()
		return
	end
	-- (A camera's own write (a speed, the Shoulder Cam's): not the pad's, no
	-- rouse. ns.IsOwnCameraWrite, Core.lua.)
	if event == "CVAR_UPDATE" and ns.IsOwnCameraWrite and ns.IsOwnCameraWrite(name) then return end
	local padOnly = event == "CVAR_UPDATE" or event:find("^GAME_PAD") ~= nil
	if padOnly then sleep.padAt = -math.huge end
	if event == "PLAYER_STARTED_LOOKING" then
		MouselookStarted()
	elseif event == "PLAYER_STOPPED_LOOKING" then
		MouselookEnded()
	elseif wakeNow[event] then
		if ns.DirectorLive() then ns.WakeDirector(event) end
	else
		Rouse(event, padOnly)
	end
end)
HookWakes = function()
	sleep.hooked = true
	for _, name in ipairs(INPUT_HOOKS) do
		if type(_G[name]) == "function" then hooksecurefunc(name, RouseInput) end
	end
	if type(_G.MouselookStart) == "function" then hooksecurefunc("MouselookStart", MouselookStarted) end
	if type(_G.MouselookStop) == "function" then hooksecurefunc("MouselookStop", MouselookEnded) end
	for _, event in ipairs(ROUSE_EVENTS) do pcall(sleepEvents.RegisterEvent, sleepEvents, event) end
	-- (A fight seen by UnitAffectingCombat alone, no PLAYER_REGEN_DISABLED: its step at once, now that a
	-- fight rests. Your own flags only. 2026-12-07.)
	pcall(sleepEvents.RegisterUnitEvent, sleepEvents, "UNIT_FLAGS", "player")
	for _, event in ipairs(WAKE_NOW_EVENTS) do pcall(sleepEvents.RegisterEvent, sleepEvents, event) end
	pcall(sleepEvents.RegisterEvent, sleepEvents, "ADDON_LOADED")
	HookWindows()
	if type(_G.ToggleSheath) == "function" then hooksecurefunc("ToggleSheath", SheathKey) end
	for _, name in ipairs({ "ToggleAutoRun", "StartAutoRun", "StopAutoRun" }) do
		if type(_G[name]) == "function" then hooksecurefunc(name, RouseAutoRun) end
	end
	-- (The gamepad's left stick click, Frames.lua, toggles it through this.)
	if type(ns.OnAutoRunToggle) == "function" then hooksecurefunc(ns, "OnAutoRunToggle", RouseAutoRun) end
	if type(_G.ToggleRun) == "function" then hooksecurefunc("ToggleRun", WakeWalkToggle) end
	for _, list in ipairs({ MOVE_KEYS, TURN_KEYS }) do
		local wake = list == MOVE_KEYS and WakeMoveKey or WakeStrafeKey
		for _, key in ipairs(list) do
			for _, edge in ipairs({ "Start", "Stop" }) do
				if type(_G[key .. edge]) == "function" then hooksecurefunc(key .. edge, wake) end
			end
		end
	end
	if Cinematic_StartCam then hooksecurefunc("Cinematic_StartCam", WakeHandStart) end
	for _, name in ipairs({ "StopCamera", "CameraTestStart", "PlayCameraScript" }) do
		if type(ns[name]) == "function" then hooksecurefunc(ns, name, WakeHandStart) end
	end
	if type(ns.RefreshOutsideCine) == "function" then hooksecurefunc(ns, "RefreshOutsideCine", WakeCineMode) end
end
-- The rule words' looks (2026-12-09): a camera row's When (its rule, or its ticks as one) and a trigger's
-- Only if while it holds the trigger back are what's left that can change the scene with no wake. Each
-- word goes by the frames pass's lists (Frames.lua's ns.ruleWordKinds), with no step for the rest:
--   ours (combat, calm, a camera, taxi...): the fight's events, the Calm Timer's end, our decisions;
--   evented (the place, group, flags, class...) and your target or focus changing: the facts' own events
--     wake it (ns.DirectorFactsEvent), and a step once their answers have settled;
--   position words (indoors, swimming, falling...): WORD_LOOK apart, only while moving or falling;
--   your target's (its distance, its kind) or focus's: WORD_LOOK apart, only with one; the rows' enemy
--     and friendly ticks REST_STEP apart with a target (its death, its faction: no wake);
--   the mouse words: UPDATE_MOUSEOVER_UNIT wakes it, REST_STEP apart while a unit's under the mouse (its
--     leaving: not known to fire);
--   weather: WEATHER_STEP apart outdoors (WEATHER_CHANGED wakes it too; whether it covers intensity is
--     not known);
--   the time of day: one step at its next change (REST_STEP apart in that last minute: the clock reads
--     minutes);
--   any other word (zone:, aura:, the tooltip words, windows...): REST_STEP apart, as before.
-- The rows' words kept per settings change; a trigger's Only if read at each rest while it holds one.
local WORD_LOOK, WEATHER_STEP = 0.5, 5 -- seconds
local OURS_WORDS = { combat = true, nocombat = true, calm = true, camera = true, always = true, never = true,
	taxi = true, entering = true, leaving = true }
local WEATHER_WORDS = { rain = true, snow = true, sandstorm = true, weather = true, storm = true }
local TIME_WORDS = { dawn = true, day = true, dusk = true, night = true }
local NEED_KEYS = { "any", "events", "unknown", "moving", "target", "targetTick", "targetEv", "focus", "mouse",
	"weather", "time" }
local DAY_BOUNDS = { 300, 480, 1050, 1290, 1740 } -- (Core.lua's ns.TimeOfDayWord, in minutes; 1740: dawn tomorrow)
local textNeeds = {} -- (rule text -> what it needs: kept, texts are few)
local rowNeed, heldNeed = { stamp = -1, words = {} }, { words = {} } -- (words: the evented ones named)
local function Classify(word, need)
	if OURS_WORDS[word] then return end
	if ns.RULE_CAMERAS then
		for _, cam in ipairs(ns.RULE_CAMERAS) do if cam[1] == word then return end end
	end
	need.any = true
	local kinds, hover = ns.ruleWordKinds, ns.hoverState
	if word == "enemy" or word == "friendly" then need.targetTick, need.events, need.targetEv = true, true, true
	elseif word == "target" then need.events, need.targetEv = true, true
	elseif kinds and kinds.evented[word] then
		need.events = true
		-- (Which: an event fact's event wakes it only for its own words, ns.DirectorFactsEvent.)
		need.words = need.words or {}
		need.words[word] = true
	elseif kinds and kinds.moving[word] then need.moving = true
	elseif (kinds and kinds.target[word]) or word:find("^target") then need.target, need.events, need.targetEv = true, true, true
	elseif word:find("^focus") then need.focus, need.events = true, true
	elseif word ~= "hoverframe" and hover and hover.isField and hover.isField[word] then need.mouse = true
	elseif WEATHER_WORDS[word] then need.weather, need.events = true, true
	elseif TIME_WORDS[word] then need.time = true
	else need.unknown = true end
end
local function TextNeed(text)
	local need = textNeeds[text]
	if need then return need end
	need = {}
	local words = ns.RuleWords and ns.RuleWords(text)
	if words then
		for word in pairs(words) do Classify(word, need) end
	elseif type(text) == "string" and text:find("%S") and text ~= "always" and text ~= "never" then
		need.any, need.unknown = true, true -- (can't be read: looked at as before)
	end
	textNeeds[text] = need
	return need
end
local function Merge(into, need)
	for _, key in ipairs(NEED_KEYS) do
		if need[key] then into[key] = true end
	end
	if need.words then
		for word in pairs(need.words) do into.words[word] = true end
	end
end
local function Clear(need)
	for _, key in ipairs(NEED_KEYS) do need[key] = nil end
	for word in pairs(need.words) do need.words[word] = nil end
end
local function AddRowText(text) Merge(rowNeed, TextNeed(text)) end
local function AddHeldText(text) Merge(heldNeed, TextNeed(text)) end
local function RowNeed()
	local lib = ns.triggerLibVersion or 0
	if rowNeed.stamp == rulesStamp and rowNeed.lib == lib then return rowNeed end
	Clear(rowNeed)
	rowNeed.stamp, rowNeed.lib = rulesStamp, lib
	if ns.CameraRowWhenTexts then
		local ok = pcall(ns.CameraRowWhenTexts, AddRowText)
		if not ok then rowNeed.any, rowNeed.unknown = true, true end -- (when unsure: as before)
	end
	return rowNeed
end
local function TimeOfDayLeft()
	local clock = ns.TintParts and ns.TintParts.GetClockTime
	if not clock then return REST_STEP end
	local hour, minute = clock()
	local at = (tonumber(hour) or 12) * 60 + (tonumber(minute) or 0)
	for _, bound in ipairs(DAY_BOUNDS) do
		if bound > at then
			local mins = bound - at
			return mins > 1 and (mins - 1) * 60 or REST_STEP
		end
	end
	return REST_STEP
end
local function NeedWait(need, pace)
	if not need.any then return math.huge end
	local wait = need.unknown and REST_STEP or math.huge
	if need.moving and ((pace and pace.moving) or (IsFalling and ns.Flag(IsFalling()))) and WORD_LOOK < wait then
		wait = WORD_LOOK
	end
	if (need.target or need.targetTick) and ns.Flag(UnitExists("target")) then
		local look = need.target and WORD_LOOK or REST_STEP
		if look < wait then wait = look end
	end
	if need.focus and ns.Flag(UnitExists("focus")) and WORD_LOOK < wait then wait = WORD_LOOK end
	if need.mouse and ns.Flag(UnitExists("mouseover")) and REST_STEP < wait then wait = REST_STEP end
	if need.weather and IsOutdoors and ns.Flag(IsOutdoors()) and WEATHER_STEP < wait then wait = WEATHER_STEP end
	if need.time then
		local left = TimeOfDayLeft()
		if left < wait then wait = left end
	end
	return wait
end
RulePoll = function(pace, now)
	Clear(heldNeed)
	sleep.gateDue = ns.TriggerGateWatch and ns.TriggerGateWatch(now, AddHeldText) or nil
	sleep.heldEvents = heldNeed.events or false
	local rows = RowNeed()
	-- (The mouse words' event: registered while a row's rule or a held
	-- trigger's Only if names one, in this one place. A held one let go left
	-- it registered for the session (RowNeed only unregistered it on a
	-- settings change): the checkup 2026-12-09. Written only on a change.)
	local mouse = (rows.mouse or heldNeed.mouse) and true or false
	if mouse ~= sleep.mouseEvent then
		sleep.mouseEvent = mouse
		if mouse then pcall(sleepEvents.RegisterEvent, sleepEvents, "UPDATE_MOUSEOVER_UNIT")
		else pcall(sleepEvents.UnregisterEvent, sleepEvents, "UPDATE_MOUSEOVER_UNIT") end
	end
	local wait = NeedWait(rows, pace)
	local held = NeedWait(heldNeed, pace)
	if held < wait then wait = held end
	return wait
end
wakeNow.UPDATE_MOUSEOVER_UNIT = true -- (registered only while a rule names a mouse word: RulePoll)
-- A rule word's event (Frames.lua's facts watch: the target, the place, the group, weather, a cast...):
-- with a camera row's or a held trigger's rule naming a word it can change, a decision now and once
-- settled. (Which it can change: an event fact's (generic false) its entries' words; the facts watch's
-- own a cast's only "casting"; its others any (the target's, the place's, the group's...: kept wide).
-- The replay bench's fights: every cast woke it for rules naming only the place, 2026-12-09.)
local CAST_EVENTS = { UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_CHANNEL_START = true,
	UNIT_SPELLCAST_CHANNEL_STOP = true, UNIT_SPELLCAST_INTERRUPTED = true, UNIT_SPELLCAST_FAILED = true }
local function Named(word) return rowNeed.words[word] or heldNeed.words[word] end
local function EventMatters(event, generic)
	if generic then
		if CAST_EVENTS[event] then return Named("casting") and true or false end
		if event == "PLAYER_TARGET_CHANGED" then return (rowNeed.targetEv or heldNeed.targetEv) and true or false end
		if event == "PLAYER_FOCUS_CHANGED" then return (rowNeed.focus or heldNeed.focus) and true or false end
		if event == "WEATHER_CHANGED" then return (rowNeed.weather or heldNeed.weather) and true or false end
		return true
	end
	local facts = ns.eventFacts and ns.eventFacts.byEvent[event]
	if not facts then return true end -- (not known: as before)
	for _, entry in ipairs(facts) do
		for _, field in ipairs(entry.fields or {}) do
			if Named(field) then return true end
		end
	end
	return false
end
function ns.DirectorFactsEvent(event, generic)
	if not ns.DirectorLive() or (ns.perfOld and ns.perfOld.directorRestPoll) then return end
	if not (RowNeed().events or sleep.heldEvents) then return end
	if event and not EventMatters(event, generic) then return end
	-- (No more steps than the old 1 s poll, and none later: the first after a quiet second decides at
	-- once and once settled; one coming while a settle step waits gets one more after it (Sleep), and
	-- one within a second of the last at-once decision a settle step a second after that. Bursts and
	-- streams (casting, tab-targeting: the replay bench's fights) a step a second, not one each.
	-- 2026-12-09.)
	local now = GetTime()
	local settled = now + 0.51
	local due = sleep.settleAt
	if due and due > now then
		if settled > due and settled > (sleep.settleNext or 0) then sleep.settleNext = settled end
		return
	end
	local woke = sleep.factsWokeAt
	if woke and now - woke < REST_STEP then
		due = math.max(settled, woke + REST_STEP)
		sleep.settleAt = due
		-- (Its loop back only if its rest's timer is due later, for the rest's sum to take it in.)
		if (sleep.dueAt or 0) > due and Rouse then Rouse("a rule word's event") end
		return
	end
	sleep.factsWokeAt, sleep.settleAt = now, settled
	ns.WakeDirector("a rule word's event")
end
-- The gamepad's camera stick pushed or let go (Camera.lua's PadState): a step at once, so the scene's
-- "active" is seen as the guard saw it awake every frame before 2026-12-09.
function ns.DirectorPadStick()
	if Rouse and not (ns.perfOld and ns.perfOld.directorPadAwake) then Rouse("gamepad stick") end
end
-- (The orbit gone to sleep (Camera.lua): the guard back at once, as it stood by on its timer while the
-- orbit stepped it. 2026-12-07.)
function ns.DirectorOrbitSlept()
	if Rouse then Rouse("orbit asleep") end
end
-- (The offline test: its loop back with no decision, after it changes ns.perfOld mid-rest.)
function ns.DirectorRouse(why) if Rouse then Rouse(why or "test") end end
-- (The offline test: whether it rests now, and its timer's next step.)
function ns.DirectorResting() return ns.DirectorLive() and not sleep.frameOn, sleep.dueAt, sleep.dueWhy end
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
-- (And a fight's end, decided only when a decision saw the fight
-- (ns.decideFightSeen: it went to sleep in one): the Calm Timer's cameras
-- wait from that end, not from whenever it next wakes. The checkup
-- 2026-12-09, fix card Tools/audits/2026-12-09-director-fight-end.md.)
local ASLEEP_EVENTS = { PLAYER_DEAD = true, PLAYER_ALIVE = true, PLAYER_UNGHOST = true, PLAYER_REGEN_ENABLED = true }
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
	sleep.frameOn = on -- (woken or put to sleep: not resting on its timer either way)
	-- (Its loop started here too: noted, as a wake from a rest is. It wasn't:
	-- a guard on since then looked like one running for no reason, run qa976.)
	if on then NoteStart("turned on") end
	for _, event in ipairs(WAKE_EVENTS) do
		if on or (running and ASLEEP_EVENTS[event]) then pcall(frame.RegisterEvent, frame, event)
		else frame:UnregisterEvent(event) end
	end
	for _, event in ipairs(UNIT_WAKE_EVENTS) do
		-- (pcall both ways: the empowered cast's events aren't on every client.)
		if on then pcall(frame.RegisterUnitEvent, frame, event, "player") else pcall(frame.UnregisterEvent, frame, event) end
	end
	-- (With the director off the script watcher works the trigger out each
	-- frame itself, so it's woken to run; on, it sleeps between decisions.)
	if ns.WakeScriptWatcher then ns.WakeScriptWatcher(on and "director on" or "director off") end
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
	if running and not live then ns.SyncDirector()
	-- (Awake but resting between steps: decided at once. 2026-12-03.)
	elseif live and not (ns.perfOld and ns.perfOld.directorSleep) then ns.WakeDirector("emote") end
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
	rulesStamp = rulesStamp + 1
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
	-- (An empowered cast is a channel with events of its own: its start and end
	-- woke nothing, seen on the next step. 2026-12-03.)
	"UNIT_SPELLCAST_EMPOWER_START", "UNIT_SPELLCAST_EMPOWER_STOP",
}
-- (Registered while it runs and is wanted: SetLive above. Asleep, the
-- asleep events' decision a frame later: one function, no closure.)
local function AsleepDecide()
	if running and not live then Decide("asleep", false) end
end
frame:SetScript("OnEvent", function(_, event)
	if live then
		ns.WakeDirector(event)
	elseif C_Timer and C_Timer.After and (event ~= "PLAYER_REGEN_ENABLED" or ns.decideFightSeen) then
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
