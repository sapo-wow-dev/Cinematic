-- The camera loops at rest, old code against new (dev tool, offline, Lua 5.1
-- via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/camerarestmatrix.lua < /dev/null
-- Since 2026-12-03 (the user: "at rest nothing of Cinematic wakes every
-- frame") three loops rest at rest and are woken by events and hooks:
--   the camera director's guard (Camera/Director.lua): its frame's loop off
--     standing still, a step on a timer QUIET_STEP apart (ns.perfOld.directorSleep:
--     every frame, as before);
--   the Shoulder Cam's driver (Camera/ShoulderCam.lua): its frame hidden while
--     resting, its looks on a timer (ns.perfOld.shoulderSleep);
--   selecting yourself (Camera/ShoulderCam.lua): woken by its frames' hooks and
--     events, a slow look once a second (ns.perfOld.selfSelectHooks: a look
--     every quarter second);
--   the scenes of your own (Camera/CustomTriggers.lua): synced on the settings'
--     bump, not looked at every second (ns.perfOld.triggersTicker).
-- The addon loaded offline twice, the old way (every perfOld flag above) and
-- the new, each on the same clock at 60 frames a second, with real timers and
-- real hooks. Each run counts every loop's runs standing still, then plays
-- every wake path (a camera grab, the mouse let go, moving, a gossip window,
-- the standing-still timer's end, your target, a zoom, your player frame
-- moved, a setting bumped) and notes, at set frames after it, what each loop
-- left (the director's decision, the Shoulder Cam's offset and the cast bar
-- it slides, the self-select button's place, the scenes synced). The new must
-- leave what the old did, no later (FAIL where the new stayed asleep where the
-- old acted), and run far less standing still. Says PASS or FAIL per check,
-- ALL PASS at the end.
-- luacheck: push ignore 111 112 113 121 122 142 143
local FPS = 60
local DT = 1 / FPS

-- One run: the addon loaded with old or new code; gives what it saw.
local function RunMode(mode)
	local clock = 1000
	local zoom = 8
	local target = nil
	local cvars = {}
	local timers, timerSeq = {}, 0
	local counts = {}
	local named = {}
	local driverFrames = {}
	local mouseHeld, looking = false, false
	local earlyBy, wholeMs = 0, false -- (step 25: timers come this early by GetTime, read in whole ms)
	local inFight = false -- (UnitAffectingCombat: step 19's fight)
	local gossipQuests, px, py = 0, 0, 0 -- (steps 22b-22c: the quest giver's quests, where you stand)
	local questFrames = {} -- (QuestCam.lua's loop frame: its wait, close grace and hold; the script watcher's)
	local timerFires = {}
	local function Source()
		for level = 3, 12 do
			local info = debug.getinfo(level, "S")
			if not info then break end
			local src = tostring(info.source):gsub("\\", "/")
			local file = src:match("(Camera/[%w_]+%.lua)") or src:match("(Diagnostics%.lua)") or src:match("(Core%.lua)")
			if file and not src:find("Modules%.lua") then return file end
		end
		return "?"
	end
	local function Install(_, ns)
		if mode == "old" then
			ns.perfOld = { directorSleep = true, shoulderSleep = true, selfSelectHooks = true, triggersTicker = true,
				walkRest = true, directorBusyRest = true }
		end
		GetTime = function() return wholeMs and math.floor(clock * 1000 + 1e-6) / 1000 or clock end
		debugstack = function() return "" end
		GetBindingKey = function() return nil end
		ChatEdit_GetActiveWindow = function() return nil end -- (not typing in chat)
		-- (Not skyriding: a stopped walk stops.)
		C_PlayerInfo = { GetGlidingInfo = function() return false, false, 0 end }
		TargetFrame = false -- (no target frame spot: the stand-in's menu not placed)
		GetCameraZoom = function() return zoom end
		GetCVar = function(name)
			if name == "autoSelfCast" then return "1" end
			return cvars[name] or "0"
		end
		GetCVarBool = function(name) return cvars[name] == "1" end
		SetCVar = function(name, value) cvars[name] = tostring(value) end
		UnitExists = function(unit)
			if unit == "target" then return target ~= nil end
			return unit == "npc" or unit == "player"
		end
		UnitCanAttack = function() return target == "enemy" end
		UnitIsUnit = function(a, b)
			if target ~= "self" then return a == b end
			return a == b or (a == "target" and b == "player") or (a == "player" and b == "target")
		end
		UnitIsDeadOrGhost = function() return false end
		UnitIsDead = function() return false end
		UnitAffectingCombat = function() return inFight end
		UnitGUID = function(unit) return unit == "npc" and "Creature-0-0-0-0-1234-0" or nil end
		UnitOnTaxi = function() return false end
		IsMounted = function() return false end
		IsIndoors = function() return false end
		IsFlying = function() return false end
		IsFalling = function() return false end -- (2026-12-09: the position words' looks go by it)
		GetShapeshiftFormID = function() return nil end
		UnitCastingInfo = function() return nil end
		UnitChannelInfo = function() return nil end
		GetUnitSpeed = function() return 0 end
		GetPlayerFacing = function() return 1 end
		IsMouseButtonDown = function() return mouseHeld end
		IsMouselooking = function() return looking end
		IsModifierKeyDown = function() return false end
		GetCursorPosition = function() return 960, 540 end
		EditModeManagerFrame = nil
		-- (The game's camera grabs and zooms: real functions, so hooks go on them.)
		for _, name in ipairs({ "CameraOrSelectOrMoveStart", "CameraOrSelectOrMoveStop", "TurnOrActionStart",
			"TurnOrActionStop", "MoveViewLeftStart", "MoveViewLeftStop", "MoveViewRightStart", "MoveViewRightStop",
			"MoveViewUpStart", "MoveViewUpStop", "MoveViewDownStart", "MoveViewDownStop", "MoveViewInStart",
			"MoveViewInStop", "MoveViewOutStart", "MoveViewOutStop", "SetView", "ResetView", "MouselookStart",
			"MouselookStop", "TurnLeftStart", "TurnLeftStop", "TurnRightStart", "TurnRightStop",
			-- (Walking by hand and the auto-run keys: Core.lua and the director hook them, 2026-12-04.)
			"MoveForwardStart", "MoveForwardStop", "ToggleAutoRun", "StartAutoRun", "StopAutoRun",
			-- (The walk/run toggle and a strafe key: walking's wakes, 2026-12-08.)
			"ToggleRun", "StrafeLeftStart", "StrafeLeftStop" }) do
			rawset(_G, name, function() end)
		end
		-- (The sheathe key: the director's rest hooks it.)
		rawset(_G, "ToggleSheath", function() end)
		-- (A quest giver, steps 22b-22c: its quests on offer, taking one (QuestCam.lua hooks it as a step
		-- on), where you stand. The rest of C_GossipInfo stays the do-anything stand-in.)
		local stub = C_GossipInfo
		C_GossipInfo = setmetatable({ GetNumAvailableQuests = function() return gossipQuests end,
			GetNumActiveQuests = function() return 0 end, GetOptions = function() return {} end,
			GetAvailableQuests = function() return {} end, GetActiveQuests = function() return {} end },
			{ __index = function() return stub end })
		UnitIsPlayer = function() return false end
		UnitPosition = function() return py, px, 0, 0 end
		rawset(_G, "AcceptQuest", function() end)
		rawset(_G, "CameraZoomIn", function(n) zoom = math.max(0, zoom - (n or 1)) end)
		rawset(_G, "CameraZoomOut", function(n) zoom = zoom + (n or 1) end)
		-- (Real hooks: run after the function or method, as the game's.)
		hooksecurefunc = function(a, b, c)
			local tbl, key, fn = _G, a, b
			if c ~= nil then tbl, key, fn = a, b, c end
			local orig = tbl[key]
			if type(orig) ~= "function" then return end
			rawset(tbl, key, function(...)
				local r1, r2, r3 = orig(...)
				fn(...)
				return r1, r2, r3
			end)
		end
		-- (Real timers, run in time order by the frame loop below.)
		local function Timer(delay, fn, every, times)
			timerSeq = timerSeq + 1
			local t = { at = clock + math.max((delay or 0) - earlyBy, 0), fn = fn, every = every, times = times, seq = timerSeq,
				src = Source() }
			function t.Cancel(self) self.cancelled = true end
			function t.IsCancelled(self) return self.cancelled == true end
			timers[#timers + 1] = t
			return t
		end
		C_Timer = {
			After = function(delay, fn) Timer(delay, fn) end,
			NewTimer = function(delay, fn) return Timer(delay, fn) end,
			NewTicker = function(every, fn, times) return Timer(every, fn, every, times) end,
		}
		-- (Every loop's runs, by its profiled name; the Shoulder Cam's frame.)
		setmetatable(ns, { __newindex = function(t, k, v)
			if k == "Profiled" then
				rawset(t, k, function(name, fn)
					local inner = v(name, fn)
					local function counted(...)
						counts[name] = (counts[name] or 0) + 1
						return inner(...)
					end
					named[counted] = name
					return counted
				end)
			elseif k == "SetOnUpdate" then
				rawset(t, k, function(frame, fn, ...)
					if fn and named[fn] == "Shoulder Cam driver" then driverFrames[#driverFrames + 1] = frame end
					return v(frame, fn, ...)
				end)
			elseif k == "FeatureLoop" then
				rawset(t, k, function(frame, fn, ...)
					if fn and (named[fn] == "Quest cam" or named[fn] == "Camera script watcher") then
						questFrames[#questFrames + 1] = frame
					end
					return v(frame, fn, ...)
				end)
			else
				rawset(t, k, v)
			end
		end })
	end
	local ns, wow = dofile("Tools/offline/load.lua")("forever", "Cinematic.toc", Install)
	setmetatable(ns, nil)
	assert(#driverFrames > 0, "no Shoulder Cam driver frame found")

	-- Stand-ins: your player frame (real points, hookable methods), a cast bar
	-- that follows you, the gossip window.
	local function Region(name, left, bottom, width, height)
		local f = wow.CreateFrame("Frame", name, UIParent)
		local box = { left = left, bottom = bottom, width = width, height = height }
		rawset(f, "box", box)
		rawset(f, "GetLeft", function() return box.left end)
		rawset(f, "GetBottom", function() return box.bottom end)
		rawset(f, "GetRight", function() return box.left + box.width end)
		rawset(f, "GetTop", function() return box.bottom + box.height end)
		rawset(f, "GetWidth", function() return box.width end)
		rawset(f, "GetHeight", function() return box.height end)
		rawset(f, "GetEffectiveScale", function() return 1 end)
		rawset(f, "GetFrameStrata", function() return "LOW" end)
		rawset(f, "GetFrameLevel", function() return 1 end)
		rawset(f, "SetPoint", function(_, _, _, _, x, y) box.left, box.bottom = x or box.left, y or box.bottom end)
		rawset(f, "ClearAllPoints", function() end)
		return f
	end
	local playerFrame = Region("PlayerFrame", 20, 900, 230, 90)
	local petFrame = Region("PetFrame", 60, 850, 120, 40)
	petFrame:Hide()
	rawset(UIParent, "GetEffectiveScale", function() return 1 end)
	rawset(UIParent, "GetWidth", function() return 1920 end)
	rawset(UIParent, "GetHeight", function() return 1080 end)
	rawset(WorldFrame, "GetWidth", function() return 1920 end)
	rawset(WorldFrame, "GetHeight", function() return 1080 end)
	local gossip = wow.CreateFrame("Frame", "GossipFrame", UIParent)
	gossip:Hide()
	-- (The Escape menu: a menu window, no event; the director hooks its OnShow.)
	local menu = wow.CreateFrame("Frame", "GameMenuFrame", UIParent)
	menu:Hide()
	local cast = { name = "PlayerCastingBarFrame", n = 0, pts = {} }
	function cast.GetName(self) return self.name end
	function cast.GetNumPoints(self) return self.n end
	function cast.GetPoint(self, i)
		local p = i <= self.n and self.pts[i]
		if p then return p[1], p[2], p[3], p[4], p[5] end
	end
	function cast.ClearAllPoints(self) self.n = 0 end
	function cast.SetPoint(self, point, to, toPoint, x, y)
		self.n = self.n + 1
		local p = self.pts[self.n] or {}
		self.pts[self.n] = p
		p[1], p[2], p[3], p[4], p[5] = point, to, toPoint, x or 0, y or 0
	end
	function cast.IsProtected() return false end
	function cast.IsShown() return true end
	function cast.IsVisible() return true end
	function cast.GetEffectiveScale() return 1 end
	function cast.GetCenter(self) return 960 + (self.pts[1] and self.pts[1][4] or 0), 300 end
	rawset(_G, "PlayerCastingBarFrame", cast)
	for _, name in ipairs({ "CastingBarFrame", "GamepadPlayerCastingBarFrame", "PersonalResourceDisplayFrame",
		"CinematicPersonalResource", "SwingTimerMainHandFrame", "SwingTimerOffHandFrame", "SwingTimerRangedFrame",
		"CinematicRangeHint", "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer",
		"BuffBarCooldownViewer", "SpellActivationOverlayFrame", "SpellActivationOverlayContainerFrame", "DaylightUIProcs",
		"LossOfControlFrame", "QuestFrame",
		-- (The XP and reputation bars' slots: the loader's stand-in has no children to count, StatusBars.lua's
		-- load error in both runs since its rows, 2026-12-06. Not what this matrix tests: none here.)
		"MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }) do
		rawset(_G, name, false)
	end
	rawset(_G, "EditModeManagerFrame", { IsEditModeActive = function() return false end,
		IsShown = function() return false end, IsVisible = function() return false end,
		HookScript = function(self, script, fn) self[script] = fn end })

	-- The frame loop: due timers (in time order), then the loops' frames.
	local loopFrames = { ns.directorFrame, ns.orbitFrame }
	for _, f in ipairs(driverFrames) do loopFrames[#loopFrames + 1] = f end
	assert(#questFrames == 2, "the Quest cam and script watcher loop frames not both found")
	local timerErrors, timerErrorList = 0, {}
	local function Tick()
		clock = clock + DT
		local due = {}
		for i = #timers, 1, -1 do
			local t = timers[i]
			if t.cancelled then
				table.remove(timers, i)
			elseif t.at <= clock + 1e-9 then
				due[#due + 1] = t
			end
		end
		table.sort(due, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.seq < b.seq end)
		for _, t in ipairs(due) do
			if not t.cancelled then
				timerFires[t.src] = (timerFires[t.src] or 0) + 1
				local ok, err = pcall(t.fn, t)
				if not ok then
					timerErrors = timerErrors + 1
					-- (A timer of the camera files failing is ours: listed with the errors.)
					if t.src:find("^Camera/") then timerErrorList[#timerErrorList + 1] = t.src .. ": " .. tostring(err) end
				end
				if t.every and not t.cancelled then
					if t.times then t.times = t.times - 1 end
					if t.times == nil or t.times > 0 then t.at = t.at + t.every else t.cancelled = true end
				else
					t.cancelled = true
				end
			end
		end
		for _, frame in ipairs(loopFrames) do
			local run = frame and frame:IsShown() and frame:GetScript("OnUpdate")
			if run then run(frame, DT) end
		end
	end
	local function Run(seconds) for _ = 1, math.floor(seconds * FPS + 0.5) do Tick() end end

	-- Settings: the Shoulder Cam on (a camera picked: the director awake),
	-- frames follow you (the cast bar), selecting yourself on, the AFK camera
	-- after 6 s standing still.
	local db = ns.db
	db.cameraModes, db.cameraScenes = true, true
	db.shoulderCamNoticed, db.shoulderCam = true, true
	db.shoulderCamAlways, db.shoulderCamSide, db.shoulderCamSwapTime = true, "right", 1.5
	db.shoulderCamTalkTurn, db.shoulderCamTalkTurnAlways = true, true
	db.shoulderCamTargetTurn, db.shoulderCamTargetTurnAlways = true, true
	db.shoulderCamFrames, db.shoulderCamFollowCast, db.shoulderCamFramesHeight = true, true, 0
	db.shoulderCamFramesStrength, db.shoulderCamBackAfter = 1, 0
	db.shoulderCamFakeSelf = true
	db.idleOrbit, db.idleOrbitDelay = true, 6
	-- (The Calm Timer as a player from before 2026-12-17 has it, 60 s: at the new default, 30 s, its end
	-- (a known wake) falls inside the busy 3 s window and adds a decision to the standing-still timer's.)
	db.calmTime = 60
	cvars.cameraFov, cvars.CameraKeepCharacterCentered = "90", "1"
	cast:ClearAllPoints()
	cast:SetPoint("CENTER", UIParent, "CENTER", 0, -200)
	ns.RowOnNow = function() return true end
	-- (The AFK camera wanted standing still: its row's camera, here.)
	ns.StillRunsAFK = function() return true end
	local offHere = ns.IsCameraOffHere
	ns.IsCameraOffHere = function(key, ...)
		if key == "idle" then return false end
		return offHere(key, ...)
	end
	wow.Fire("PLAYER_ENTERING_WORLD")
	if ns.BumpSettings then ns.BumpSettings() end
	if ns.SetDirectorRunning then ns.SetDirectorRunning(true) end
	ns.ApplyShoulderCam()
	-- (Scenes of your own synced by CustomTriggers.lua's own sync (its ticker
	-- or the bump), counted; the camera rows ask it too, many times a second.)
	local syncs = 0
	local sync = ns.SyncCustomTriggers
	ns.SyncCustomTriggers = function(...)
		local info = debug.getinfo(2, "S")
		if info and tostring(info.source):find("CustomTriggers%.lua") then syncs = syncs + 1 end
		return sync(...)
	end
	-- (The frames' pass, not run here, says its fades are done: ns.Pace's quiet.)
	ns.framesSettled, ns.framesFadeOnly = true, nil
	Run(4) -- (settled: hooks on, the loops resting)

	local out = { mode = mode, notes = {} }
	local function Note(key, value) out[key] = value end
	local function Counts() local c = {} for k, v in pairs(counts) do c[k] = v end return c end
	local function Diff(before, name) return (counts[name] or 0) - (before[name] or 0) end
	local function FiresNow() local c = {} for k, v in pairs(timerFires) do c[k] = v end return c end

	-- 1. Standing still 10 s: every loop's runs.
	ns.stillSince = clock -- (the AFK camera's wait from here: its end below)
	-- (Set with no event here: woken for it, as the game's own setting of it decides (2026-12-09: no step
	-- comes to see it otherwise), and its decision not counted.)
	ns.WakeDirector("test: still")
	Tick()
	local before, firesBefore, syncsBefore = Counts(), FiresNow(), syncs
	local decidesBefore = ns.directorStats.decides
	Run(5)
	Note("still.director", Diff(before, "Camera director guard"))
	Note("still.decides", ns.directorStats.decides - decidesBefore)
	Note("still.driver", Diff(before, "Shoulder Cam driver"))
	Note("still.self", Diff(before, "Shoulder Cam self select") + Diff(before, "Shoulder Cam self select (slow look)")
		+ Diff(before, "Shoulder Cam self select (woken)"))
	Note("still.triggersTimers", (timerFires["Camera/CustomTriggers.lua"] or 0) - (firesBefore["Camera/CustomTriggers.lua"] or 0))
	Note("still.syncs", syncs - syncsBefore)
	Note("still.live", tostring(ns.DirectorLive()))
	Note("still.resting", tostring(ns.DirectorResting and (ns.DirectorResting()) or false))
	Note("still.driverAsleep", tostring(ns.ShoulderDriveState().asleep or false))
	-- (What the director's rest goes by, for a FAIL's reading.)
	local pace = ns.Pace()
	Note("still.why", ("quiet %s moving %s fight %s orbit asleep %s script %s mouse %s settled %s fadeOnly %s chat %s"
		.. " taxi %s"):format(tostring(pace.quiet), tostring(pace.moving), tostring(pace.fight),
		tostring(ns.OrbitAsleep()), tostring(ns.PlayingCameraScript()), tostring(ns.IsMouseOnCamera()),
		tostring(ns.framesSettled), tostring(ns.framesFadeOnly), tostring(ns.IsChatActive and ns.IsChatActive()),
		tostring(ns.OnTaxi())))

	-- 2. The standing-still timer's end (the AFK camera): the frame it's decided.
	local idleAt
	for i = 1, 90 do
		Tick()
		if not idleAt and ns.scene.idle then idleAt = i end
	end
	Note("idle.at", idleAt or "never")
	Note("idle.cam", tostring(ns.scene.cam))
	-- (Back to standing about: the AFK camera's wait afresh.)
	wow.Fire("PLAYER_STARTED_MOVING")
	Run(0.1)
	wow.Fire("PLAYER_STOPPED_MOVING")
	Run(2)

	-- 3. Moving: the frame the director decides it; then stopping.
	local movedAt
	local d0 = ns.directorStats.decides
	wow.Fire("PLAYER_STARTED_MOVING")
	for i = 1, 30 do
		Tick()
		if not movedAt and ns.directorStats.decides > d0 then movedAt = i end
	end
	Note("move.decidedAt", movedAt or "never")
	Note("move.awake", tostring(not (ns.DirectorResting and ns.DirectorResting())))
	wow.Fire("PLAYER_STOPPED_MOVING")
	Run(2)

	-- 3b. Walking 3 s by hand (a movement key held: no auto-run, no travel camera): the guard's runs and the
	-- decisions (2026-12-04: walking rests too, steps WALK_STEP apart; run q3275 had it every frame). Then the
	-- auto-run key while walking: the frame it's decided; and stopping.
	ns.stillSince = clock
	Run(1)
	MoveForwardStart()
	wow.Fire("PLAYER_STARTED_MOVING")
	Run(0.2)
	local walkBefore, walkDecides = Counts(), ns.directorStats.decides
	Run(3)
	Note("walk.director", Diff(walkBefore, "Camera director guard"))
	Note("walk.decides", ns.directorStats.decides - walkDecides)
	Note("walk.resting", tostring(ns.DirectorResting and (ns.DirectorResting()) or false))
	-- (The auto-run key before the forward key's let go: a let-go while moving wakes it too since
	-- 2026-12-08, which would take the auto-run key's place as what started it.)
	ToggleAutoRun()
	MoveForwardStop()
	local autoAt
	local a0 = ns.directorStats.decides
	for i = 1, 30 do
		Tick()
		if not autoAt and ns.directorStats.decides > a0 then autoAt = i end
	end
	Note("walk.autoRunAt", autoAt or "never")
	Note("walk.autoRunning", tostring(ns.IsAutoRunning and ns.IsAutoRunning()))
	Note("walk.travel", tostring(ns.scene.travel))
	local stopAt
	local stop0 = ns.directorStats.decides
	wow.Fire("PLAYER_STOPPED_MOVING")
	for i = 1, 30 do
		Tick()
		if not stopAt and ns.directorStats.decides > stop0 then stopAt = i end
	end
	Note("walk.stopAt", stopAt or "never")
	Note("walk.travelAfter", tostring(ns.scene.travel))
	Run(2)

	-- 3c. What walking's steps caught with no wake before 2026-12-08 (walking rests REST_STEP apart now, the
	-- user: "why not event based?"): each the frame a decision sees it, old against new. (No Walk or Run row
	-- picked here, so no travel scene: the decision is what's timed. The keyless auto-run: the frame a
	-- decision infers it, ns.autoRunning.)
	local function DecidedAt(frames, seen)
		local d0 = ns.directorStats.decides
		for i = 1, frames do
			Tick()
			if ns.directorStats.decides > d0 and (not seen or seen()) then return i end
		end
		return "never"
	end
	local function Inferred() return ns.autoRunning == true end
	local function TravelAt(_, frames) return DecidedAt(frames) end
	local function StopAll()
		MoveForwardStop()
		StrafeLeftStop()
		ns.autoRunning, ns.walking = false, false
		wow.Fire("PLAYER_STOPPED_MOVING")
		Run(2)
	end
	-- (a) Moving with no key held (click to move, a key missed): auto-run from its first second on
	-- (Core.lua's inference), no event then: a step due at that moment now.
	ns.walking = false
	wow.Fire("PLAYER_STARTED_MOVING")
	Run(0.2) -- (the start's own decision first)
	local keyless = DecidedAt(120, Inferred)
	Note("keyless.runAt", type(keyless) == "number" and keyless + 12 or keyless) -- (frames since it started)
	-- (b) The walk/run toggle while auto-running (ToggleRun: ns.walking flipped): the walk camera.
	ToggleRun()
	Note("toggle.walkAt", TravelAt("walk", 60))
	ToggleRun()
	Note("toggle.runAt", TravelAt("run", 60))
	-- (c) A movement key while auto-running ends it: no travel camera.
	MoveForwardStart()
	Note("key.endAt", TravelAt(nil, 60))
	StopAll()
	-- (d) Strafing 1.5 s by hand, then the key let go still moving: auto-run (past its first second).
	StrafeLeftStart()
	wow.Fire("PLAYER_STARTED_MOVING")
	Run(1.5)
	Note("letGo.before", tostring(ns.scene.travel))
	StrafeLeftStop()
	Note("letGo.runAt", DecidedAt(60, Inferred))
	StopAll()
	-- (e) Walking 4 s by hand: decisions, now (REST_STEP apart) and with ns.perfOld.walkTick (WALK_STEP).
	if mode == "new" then
		local function HandWalk(oldWay)
			ns.perfOld = oldWay
			ns.DirectorRouse("test: flags")
			MoveForwardStart()
			wow.Fire("PLAYER_STARTED_MOVING")
			Run(0.3)
			local d = ns.directorStats.decides
			Run(4)
			local n = ns.directorStats.decides - d
			ns.perfOld = nil
			StopAll()
			return n
		end
		Note("handWalk.tick", HandWalk({ walkTick = true }))
		Note("handWalk.timer", HandWalk({ directorWalkTimer = true })) -- (2026-12-08's REST_STEP steps)
		Note("handWalk.new", HandWalk(nil))
	end

	-- 4. A camera grab: the mouse noted held on the frames after, and let go.
	ns.stillSince = clock
	Run(1)
	local held = {}
	mouseHeld = true
	CameraOrSelectOrMoveStart()
	local guardFn = ns.directorFrame:GetScript("OnUpdate") -- (roused by the grab: the guard's loop, for 17)
	local pausedAt
	for i = 1, 20 do
		Tick()
		if not pausedAt and ns.stillPausedBy == "active" then pausedAt = i end
		if i == 1 or i == 5 or i == 20 then held[#held + 1] = ("%d:%s"):format(i, tostring(ns.GetLastCameraInput() == clock)) end
	end
	Note("grab.held", table.concat(held, " "))
	Note("grab.pausedAt", pausedAt or "never")
	-- (Since 2026-12-07 it rests while held (new); awake every frame the old way.)
	Note("grab.awake", tostring(not (ns.DirectorResting and ns.DirectorResting())))
	mouseHeld = false
	local letGoAt = clock
	CameraOrSelectOrMoveStop()
	-- (The let-go is your last input: the old guard's last note, the new Stop hook's stamp.)
	Note("grab.letGoStamp", tostring(ns.GetLastCameraInput() == letGoAt))
	local unpausedAt
	for i = 1, 30 do
		Tick()
		if not unpausedAt and ns.stillPausedBy == nil then unpausedAt = i end
	end
	Note("grab.unpausedAt", unpausedAt or "never")
	Run(1)
	Note("grab.after", tostring(ns.GetLastCameraInput() < clock - 0.5))
	-- 4b. Mouselook held 0.5 s (no button: MouselookStart/Stop): your input now while on, its end stamped.
	Run(1)
	looking = true
	MouselookStart()
	Run(0.5)
	Note("look.held", tostring(ns.GetLastCameraInput() == clock))
	Note("look.awake", tostring(not (ns.DirectorResting and ns.DirectorResting())))
	looking = false
	local lookStop = clock
	MouselookStop()
	Run(0.5)
	Note("look.letGoStamp", tostring(ns.GetLastCameraInput() == lookStop))
	Run(1)

	-- 5. A gossip window: the frame the scene is held for it (the AFK camera's
	-- timer paused: ns.stillPausedBy), and its close.
	ns.stillSince = clock
	Run(1)
	gossip:Show()
	wow.Fire("GOSSIP_SHOW")
	local npcAt
	for i = 1, 30 do
		Tick()
		if not npcAt and ns.stillPausedBy ~= nil then npcAt = i end
	end
	Note("gossip.at", npcAt or "never")
	Note("gossip.by", tostring(ns.stillPausedBy))
	gossip:Hide()
	wow.Fire("GOSSIP_CLOSED")
	local closedAt
	for i = 1, 30 do
		Tick()
		if not closedAt and ns.stillPausedBy == nil then closedAt = i end
	end
	Note("gossip.closedAt", closedAt or "never")
	Run(1)

	-- 6. Your target: yourself (the Shoulder Cam pauses: its offset glides out)
	-- and back; then an enemy (the turn to it).
	local function Num(name) return ("%.2f"):format(tonumber(cvars[name]) or 0) end
	local function Samples(list, after)
		local s = {}
		for i = 1, 240 do
			if after and i == after[1] then after[2]() end
			Tick()
			if list[i] then
				s[#s + 1] = ("%d:%s/%s/%s/%.0f"):format(i, Num("test_cameraOverShoulder"),
					Num("test_cameraTargetFocusInteractStrengthYaw"), Num("test_cameraTargetFocusEnemyStrengthYaw"),
					cast.pts[1] and cast.pts[1][4] or 0)
			end
		end
		return table.concat(s, " ")
	end
	local SAMPLES = { [1] = true, [2] = true, [5] = true, [15] = true, [30] = true, [60] = true, [120] = true, [240] = true }
	Run(3) -- (a long rest first: the driver asleep on its timer)
	Note("target.asleepBefore", tostring(ns.ShoulderDriveState().asleep or false))
	target = "self"
	wow.Fire("PLAYER_TARGET_CHANGED")
	Note("target.self", Samples(SAMPLES, { 120, function() target = nil wow.Fire("PLAYER_TARGET_CHANGED") end }))
	Run(3)
	target = "enemy"
	wow.Fire("PLAYER_TARGET_CHANGED")
	Note("target.enemy", Samples(SAMPLES, { 120, function() target = nil wow.Fire("PLAYER_TARGET_CHANGED") end }))
	Run(3)

	-- 7. A zoom (the mouse wheel: CameraZoomOut), out and back in: the cast bar slides.
	CameraZoomOut(4)
	Note("zoom.out", Samples(SAMPLES))
	CameraZoomIn(4)
	Note("zoom.in", Samples(SAMPLES))
	Note("zoom.driverAsleepAfter", tostring(ns.ShoulderDriveState().asleep or false))
	-- (A zoom by nothing hooked (the game's own, a gamepad's stick) and the
	-- offset set from outside with no event: no wake, seen at the timer's
	-- next look (REST_POLL, 0.5 s) at the latest; the frame it's seen by.)
	Run(3)
	local castBefore = cast.pts[1] and cast.pts[1][4]
	zoom = zoom + 4
	local silentAt
	for i = 1, 60 do
		Tick()
		if not silentAt and (cast.pts[1] and cast.pts[1][4]) ~= castBefore then silentAt = i end
	end
	Note("silent.zoomAt", silentAt or "never")
	zoom = zoom - 4
	Run(3)
	cvars.test_cameraOverShoulder = "0"
	local putBackAt
	for i = 1, 60 do
		Tick()
		if not putBackAt and cvars.test_cameraOverShoulder ~= "0" then putBackAt = i end
	end
	Note("silent.offsetAt", putBackAt or "never")
	Run(3)
	-- (A shoulder swap after a long rest: its glide across from where it rested.)
	Run(3)
	local swap = ns.ShoulderSwapButton
	swap:GetScript("OnClick")(swap)
	Note("swap.across", Samples(SAMPLES))
	swap:GetScript("OnClick")(swap)
	Note("swap.back", Samples(SAMPLES))

	-- 8. Your player frame moved (Edit Mode, an addon): the self-select button
	-- placed on it again. The frame it's there by.
	Run(1)
	local rectBefore = ns.ShoulderFakeSelfState().rect
	playerFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 300, 700)
	local placedAt
	for i = 1, 30 do
		Tick()
		if not placedAt and ns.ShoulderFakeSelfState().rect ~= rectBefore then placedAt = i end
	end
	Note("self.rectBefore", rectBefore)
	Note("self.movedAt", placedAt or "never")
	Note("self.rect", ns.ShoulderFakeSelfState().rect)
	-- (Your pet out: UNIT_PET.)
	petFrame:Show()
	wow.Fire("UNIT_PET", "player")
	local petAt
	local rectPetBefore = ns.ShoulderFakeSelfState().rect
	for i = 1, 30 do
		Tick()
		if not petAt and ns.ShoulderFakeSelfState().rect ~= rectPetBefore then petAt = i end
	end
	Note("self.petAt", petAt or "never")
	Note("self.petRect", ns.ShoulderFakeSelfState().rect)

	-- 9. A setting bumped (a profile loaded): your scenes synced once, by the
	-- second after; a Triggers page edit at once.
	local s0 = syncs
	ns.BumpSettings()
	Run(1.2)
	Note("bump.syncs", syncs - s0)
	s0 = syncs
	ns.CustomTriggersChanged()
	Note("edit.syncs", syncs - s0)

	-- 10. A gamepad set up but not in use (Forever: GamePadEnable 1 with the
	-- gamepad UI off): the camera loops still rest; the game saying the pad
	-- is the input in use (GAME_PAD_ACTIVE_CHANGED) wakes them, and they rest
	-- again once it says not. They never rested on Forever by GamePadEnable
	-- (run q866c, 2026-12-03). Core.lua's ns.PadCameraLive.
	local function Asleep()
		-- (Not the speed watch: its frame isn't run here. tickrestmatrix's bench has it.)
		return ("director %s driver %s"):format(tostring(ns.DirectorResting and (ns.DirectorResting()) or false),
			tostring(ns.ShoulderDriveState().asleep or false))
	end
	cvars.GamePadEnable = "1"
	wow.Fire("CVAR_UPDATE", "GamePadEnable", "1")
	Run(3)
	Note("pad.enabledIdle", Asleep())
	-- (10a, 2026-12-27: plugged in, not in use: its state, a new table each read, isn't read at all, however often
	-- it's asked. In use by the game's word or a gamepad addon: once a frame for each of the two readers.)
	do
		local reads, pushed, realStick, realUp = 0, false, ns.PadStickName, ns.AddonUp
		rawset(_G, "C_GamePad", { GetActiveDeviceID = function() return 1 end, GetDeviceMappedState = function()
			reads = reads + 1
			return { buttons = {}, sticks = { { len = 0 }, { len = pushed and 1 or 0 } } }
		end })
		ns.PadStickName = function(index) return index == 2 and "Right" or "Left" end
		local function ReadsIn(frames)
			local before = reads
			for _ = 1, frames do
				ns.IsMouseOnCamera()
				ns.IsMouseOnCamera()
				ns.PadMovementHeld()
				Tick()
			end
			return reads - before
		end
		pushed = true
		Note("padread.idle", ReadsIn(60))
		Note("padread.idleStick", tostring(ns.PadCameraStick()))
		wow.Fire("GAME_PAD_ACTIVE_CHANGED", true)
		Note("padread.active", ReadsIn(60))
		Note("padread.activeStick", tostring(ns.PadCameraStick()))
		-- (Put down with the stick still pushed: let go, not held for good.)
		wow.Fire("GAME_PAD_ACTIVE_CHANGED", false)
		Tick()
		Note("padread.putDown", ReadsIn(60))
		Note("padread.putDownStick", tostring(ns.PadCameraStick()))
		if mode == "new" then
			ns.AddonUp = function(name) return name == "ConsolePort" end
			wow.Fire("PLAYER_ENTERING_WORLD", false, false)
			Tick()
			Note("padread.addon", ReadsIn(60))
			ns.AddonUp = function() return false end
			wow.Fire("PLAYER_ENTERING_WORLD", false, false)
			Tick()
			Note("padread.addonOff", ReadsIn(60))
			ns.perfOld = { padRead = true }
			Note("padread.oldWay", ReadsIn(60))
			ns.perfOld = nil
		end
		rawset(_G, "C_GamePad", nil)
		ns.PadStickName, ns.AddonUp = realStick, realUp
		Run(3)
	end
	wow.Fire("GAME_PAD_ACTIVE_CHANGED", true)
	Run(1)
	Note("pad.active", Asleep())
	-- (10b, 2026-12-09: the camera stick pushed and let go, the pad in use. The speed watch (Core.lua, not
	-- run here) reads it every frame while the pad is live: ns.IsMouseOnCamera stands in for it, both runs.
	-- The scene's "active" (the standing-still timer paused) the frame it's seen, and let go.)
	local stickPushed = false
	rawset(_G, "C_GamePad", { GetActiveDeviceID = function() return 1 end,
		GetDeviceMappedState = function() return { buttons = {}, sticks = { { len = 0 }, { len = stickPushed and 1 or 0 } } } end })
	local stickName = ns.PadStickName
	ns.PadStickName = function(index) return index == 2 and "Right" or "Left" end
	local function PadFrames(frames, seen)
		for i = 1, frames do
			ns.IsMouseOnCamera()
			Tick()
			if seen() then return i end
		end
		return "never"
	end
	ns.stillSince = clock
	Run(1)
	Note("pad.restingBeforeStick", tostring((ns.DirectorResting())))
	stickPushed = true
	Note("pad.stickAt", PadFrames(60, function() return ns.stillPausedBy == "active" end))
	stickPushed = false
	Note("pad.stickLetGoAt", PadFrames(60, function() return ns.stillPausedBy == nil end))
	Run(0.5)
	Note("pad.restingAfterStick", tostring((ns.DirectorResting())))
	rawset(_G, "C_GamePad", nil)
	ns.PadStickName = stickName
	wow.Fire("GAME_PAD_ACTIVE_CHANGED", false)
	Run(3)
	Note("pad.inactive", Asleep())
	cvars.GamePadEnable = "0"
	wow.Fire("CVAR_UPDATE", "GamePadEnable", "0")
	Run(2)

	-- 11. The rest's pace (2026-12-03): a step REST_STEP (1 s) apart standing
	-- still, QUIET_STEP (0.25 s) the old way (ns.perfOld.directorQuiet); the
	-- old code's guard every frame steps QUIET_STEP apart too. Decisions in 4 s.
	local function DecidesOver(seconds)
		local d = ns.directorStats.decides
		Run(seconds)
		return ns.directorStats.decides - d
	end
	ns.stillSince = clock - 1000 -- (its timer long run out: no step due for it)
	Run(1.5)
	Note("rest.decides", DecidesOver(4))
	if mode == "new" then
		ns.perfOld = { directorQuiet = true }
		ns.DirectorRouse("test: flags")
		Run(1.5)
		Note("rest.quietDecides", DecidesOver(4))
		-- (2026-12-09: the REST_STEP steps standing still back with ns.perfOld.directorRestPoll.)
		ns.perfOld = { directorRestPoll = true }
		ns.DirectorRouse("test: flags")
		Run(1.5)
		Note("rest.pollDecides", DecidesOver(4))
		ns.perfOld = nil
		ns.DirectorRouse("test: flags")
		Run(1.5)
		Note("rest.timerless", tostring(select(2, ns.DirectorResting()) == math.huge))
	end

	-- 12. A menu window (the Escape menu, no event; its OnShow hooked): the
	-- frame the scene is held for it ("window"), and let go as it closes.
	ns.stillSince = clock
	Run(1.3)
	menu:Show()
	if menu:GetScript("OnShow") then menu:GetScript("OnShow")(menu) end
	local menuAt
	for i = 1, 30 do
		Tick()
		if not menuAt and ns.stillPausedBy == "window" then menuAt = i end
	end
	Note("menu.at", menuAt or "never")
	Note("menu.by", tostring(ns.stillPausedBy))
	Run(1.3)
	menu:Hide()
	if menu:GetScript("OnHide") then menu:GetScript("OnHide")(menu) end
	local menuClosedAt
	for i = 1, 30 do
		Tick()
		if not menuClosedAt and ns.stillPausedBy == nil then menuClosedAt = i end
	end
	Note("menu.closedAt", menuClosedAt or "never")
	Run(1)

	-- 13. The Calm Timer's end (a known time): a decision on the frame it
	-- runs out (frames after it). Its time stood in (ns.CalmLeft), a fight's
	-- end wakes it to rest afresh with it known.
	local realCalm = ns.CalmLeft
	local calmEnd = clock + 2.5
	ns.CalmLeft = function()
		local left = calmEnd - GetTime()
		if left > 0 then return left, 10 end
	end
	ns.stillSince = clock - 1000
	wow.Fire("PLAYER_REGEN_ENABLED")
	Run(2.2) -- (its last rest before the end: due then)
	Note("calm.dueWhy", tostring(select(3, ns.DirectorResting())))
	local calmAt, frames, last = nil, 0, ns.directorStats.decides
	for _ = 1, 150 do
		Tick()
		if clock >= calmEnd then
			frames = frames + 1
			if not calmAt and ns.directorStats.decides > last then calmAt = frames end
		end
		last = ns.directorStats.decides
	end
	Note("calm.at", calmAt or "never")
	ns.CalmLeft = realCalm
	Run(1)

	-- 14. The sheathe key (a weapon drawn by it has no event): steps QUIET_STEP
	-- apart for 1.5 s after it, then REST_STEP apart again.
	Run(1.2)
	ToggleSheath()
	Note("sheath.quick", DecidesOver(1.2))
	Run(1)
	Note("sheath.after", DecidesOver(2))

	-- 15. An empowered cast's start (an event since 2026-12-03): woken by it.
	Run(1.5)
	local roused = ns.directorStats.rest.roused
	-- (By any why: the facts watch's hook may rouse it first, 2026-12-09.)
	local function RousedAll() local n = 0 for _, c in pairs(roused) do n = n + c end return n end
	local empower0 = RousedAll()
	wow.Fire("UNIT_SPELLCAST_EMPOWER_START", "player")
	Run(0.1)
	Note("empower.roused", RousedAll() - empower0)

	-- 16. Every start and every frame awake named (the probes for run qa976:
	-- the guard on 36% of frames out of CineMode with no wake noted): what
	-- roused it, by why, and the reasons it stayed awake; every run either
	-- rested or was counted awake.
	local rest = ns.directorStats.rest
	local function Keys(map)
		local list = {}
		for key in pairs(map) do list[#list + 1] = key end
		table.sort(list)
		return table.concat(list, ",")
	end
	Note("probe.roused", Keys(rest.roused))
	Note("probe.awake", Keys(rest.awake))
	local awakeFrames = 0
	for _, n in pairs(rest.awake) do awakeFrames = awakeFrames + n end
	Note("probe.accounted", ("runs %d, rests %d + awake %d"):format(rest.runs, rest.sleeps, awakeFrames))
	Note("probe.balanced", rest.runs == rest.sleeps + awakeFrames)
	Note("probe.strayBefore", rest.stray or 0)
	-- 17. Its script set again by something else while it rests (a stray run):
	-- counted, and taken off at its first look.
	if mode == "new" then
		Run(1.5)
		local director = ns.directorFrame
		local guard = director:GetScript("OnUpdate")
		Note("stray.restingBefore", tostring((ns.DirectorResting())))
		director:SetScript("OnUpdate", guardFn) -- (its own loop, set by something else)
		Run(0.2)
		Note("stray.counted", rest.stray or 0)
		Note("stray.scriptOff", tostring(director:GetScript("OnUpdate") == nil and guard == nil))
	end
	-- 18. A camera script playing, standing still (2026-12-06, /perf q0b21:
	-- "director awake: script" 92 a second): 3 s with the guard awake every
	-- frame as before (ns.perfOld.directorScriptRest), 3 s resting at its
	-- steps' pace: its runs and decisions. Then mouselook starting (steering
	-- needs it): awake that frame and while it's on, resting again after.
	if mode == "new" then
		Run(1.5)
		local zoomStep = ns.NewCameraScriptStep("zoom")
		zoomStep.to, zoomStep.secs, zoomStep.past = 30, 60, "yes"
		local played = ns.PlayCameraScript({ id = "restTest", name = "Rest test", steps = { zoomStep }, ending = {},
			rules = {} })
		Note("script.played", tostring(played))
		local function Window(oldWay)
			ns.perfOld = oldWay and { directorScriptRest = true } or nil
			ns.DirectorRouse("test: flags")
			Run(0.5)
			local b, d = Counts(), ns.directorStats.decides
			Run(3)
			local runs, decides = Diff(b, "Camera director guard"), ns.directorStats.decides - d
			ns.perfOld = nil
			return runs, decides
		end
		local oldRuns, oldDecides = Window(true)
		local newRuns, newDecides = Window(false)
		Note("script.playing", tostring(ns.PlayingCameraScript() ~= nil))
		Note("script.runs", ("old %d, new %d"):format(oldRuns, newRuns))
		Note("script.fewer", newRuns * 4 <= oldRuns)
		Note("script.decides", ("old %d, new %d"):format(oldDecides, newDecides))
		Note("script.samePace", math.abs(newDecides - oldDecides) <= 1)
		Note("script.restingBefore", tostring((ns.DirectorResting())))
		looking = true
		MouselookStart()
		Tick()
		Note("script.lookAwake", tostring(not ns.DirectorResting()))
		Run(0.5)
		Note("script.lookStillAwake", tostring(not ns.DirectorResting()))
		looking = false
		MouselookStop()
		Run(0.5)
		Note("script.restsAfter", tostring((ns.DirectorResting())))
		ns.StopCameraScript()
	end
	-- 19. A busy pace and a fight (2026-12-07, /perf forever-2026-12-07-1153: the guard awake "not quiet" 0.31
	-- and "fight" 0.18 of the frames): 3 s each with the guard awake as before (ns.perfOld.directorBusyRest),
	-- 3 s resting: its runs and decisions. Then a fight seen by UnitAffectingCombat alone (UNIT_FLAGS, no
	-- PLAYER_REGEN_DISABLED): the frame it's decided.
	if mode == "new" then
		Run(1.5)
		local function Window(oldWay, secs)
			ns.perfOld = type(oldWay) == "table" and oldWay or oldWay and { directorBusyRest = true } or nil
			ns.DirectorRouse("test: flags")
			Run(0.5)
			local b, d = Counts(), ns.directorStats.decides
			Run(secs or 3)
			local runs, decides = Diff(b, "Camera director guard"), ns.directorStats.decides - d
			local resting = tostring((ns.DirectorResting()))
			ns.perfOld = nil
			return ("%d/%d/%s"):format(runs, decides, resting), runs, decides
		end
		-- (The pace busy: the frames' pass fading, as after a target change.)
		ns.framesSettled = false
		Note("busy.quiet", tostring(ns.Pace().quiet))
		local oldBusy, oldBusyRuns = Window(true)
		local newBusy, newBusyRuns, newBusyDecides = Window(false)
		ns.framesSettled = true
		Note("busy.runs", ("old %s, new %s (runs/decisions/resting)"):format(oldBusy, newBusy))
		Note("busy.fewer", newBusyRuns * 4 <= oldBusyRuns)
		Note("busy.decides", newBusyDecides)
		Note("busy.resting", newBusy:match("/(%a+)$"))
		Run(1.5)
		-- (A fight: its start's step, then 3 s old way and new.)
		inFight = true
		wow.Fire("PLAYER_REGEN_DISABLED")
		Run(1)
		Note("fight.fight", tostring(ns.Pace().fight))
		-- (Three ways: awake every frame (directorBusyRest), resting with TICK steps (directorFightTick, the
		-- first fight rest), resting with REST_STEP steps (now, 2026-12-07).)
		local oldFight, oldFightRuns = Window(true)
		local tickFight, tickFightRuns, tickFightDecides = Window({ directorFightTick = true })
		local newFight, newFightRuns, newFightDecides = Window({ directorFightRest = true })
		-- (And past its first seconds now: FIGHT_STEP apart, 2026-12-07 (12 s: two steps or three).)
		local longFight, _, longFightDecides = Window(false, 12)
		-- (2026-12-09: no steps at all in a fight now; ns.perfOld.directorFightTimer: FIGHT_STEP apart, as before.)
		local timerFight, _, timerFightDecides = Window({ directorFightTimer = true }, 12)
		Note("fight.timer", timerFight)
		Note("fight.timerDecides", timerFightDecides)
		Note("fight.long", longFight)
		Note("fight.longDecides", longFightDecides)
		Note("fight.runs", ("awake %s, TICK steps %s, REST_STEP %s (runs/decisions/resting)"):format(oldFight, tickFight,
			newFight))
		-- (A fight's first seconds: REST_STEP apart still (the quest camera a fight ends goes on its next step),
		-- then FIGHT_STEP. A fresh fight: decisions over its first 3 s, then the 5 s after.)
		inFight = false
		wow.Fire("PLAYER_REGEN_ENABLED")
		Run(1.5)
		inFight = true
		wow.Fire("PLAYER_REGEN_DISABLED")
		Tick() -- (the fight's start, decided on its first frame: not counted)
		local f0 = ns.directorStats.decides
		Run(3)
		local f1 = ns.directorStats.decides
		Run(5)
		Note("fight.settle", ("%d in its first 3 s, %d in the 5 s after"):format(f1 - f0, ns.directorStats.decides - f1))
		Note("fight.settleFirst", f1 - f0)
		Note("fight.settleAfter", ns.directorStats.decides - f1)
		-- (Walking in a fight: the walk and run cameras can't start in one. 4 s by hand, REST_STEP's old way
		-- (WALK_STEP steps) against now.)
		local function FightWalk(oldWay)
			ns.perfOld = oldWay
			ns.DirectorRouse("test: flags")
			MoveForwardStart()
			wow.Fire("PLAYER_STARTED_MOVING")
			Run(0.3)
			local d = ns.directorStats.decides
			Run(4)
			local n = ns.directorStats.decides - d
			MoveForwardStop()
			wow.Fire("PLAYER_STOPPED_MOVING")
			Run(1)
			ns.perfOld = nil
			return n
		end
		local walkOld, walkNew = FightWalk({ directorFightRest = true }), FightWalk(nil)
		Note("fight.walk", ("old %d, new %d decisions in 4 s"):format(walkOld, walkNew))
		Note("fight.walkFewer", walkNew * 4 <= walkOld)
		-- (Dying in one: decided on its first frame, though steps are FIGHT_STEP apart.)
		Run(6)
		local deadRest, d1, deadAt = tostring((ns.DirectorResting())), ns.directorStats.decides, nil
		wow.Fire("PLAYER_DEAD")
		for i = 1, 30 do
			Tick()
			if not deadAt and ns.directorStats.decides > d1 then deadAt = i end
		end
		Note("fight.deadRest", deadRest)
		Note("fight.deadAt", deadAt or "never")
		wow.Fire("PLAYER_ALIVE")
		Run(1)
		Note("fight.fewer", newFightRuns * 4 <= oldFightRuns and newFightRuns * 4 <= tickFightRuns)
		Note("fight.tickDecides", tickFightDecides)
		Note("fight.decides", newFightDecides)
		Note("fight.resting", newFight:match("/(%a+)$"))
		-- (The fight's end: the Calm Timer's cameras wait calmTime from it, not from a step up to a second
		-- before it. A camera that waits for it stood in; calmTime 2 s. Both ways: TICK steps and now.)
		local waits, calmWas = ns.CameraWaitsForCalm, db.calmTime
		ns.CameraWaitsForCalm = function() return true end
		db.calmTime = 2
		local function CalmFromEnd(oldWay)
			ns.perfOld = oldWay
			ns.DirectorRouse("test: flags")
			inFight = true
			wow.Fire("PLAYER_REGEN_DISABLED")
			Run(2.45) -- (its last step before the end: up to a second back, now)
			inFight = false
			local endedAt = clock
			wow.Fire("PLAYER_REGEN_ENABLED")
			Tick()
			local early = ns.CombatWaitOver("idle", endedAt + 1.9)
			local due = ns.CombatWaitOver("idle", endedAt + 2.1)
			Run(1.5)
			ns.perfOld = nil
			return ("%s/%s"):format(tostring(early), tostring(due))
		end
		Note("calmEnd.tick", CalmFromEnd({ directorFightTick = true }))
		Note("calmEnd.new", CalmFromEnd(nil))
		ns.CameraWaitsForCalm, db.calmTime = waits, calmWas
		inFight = false
		wow.Fire("PLAYER_REGEN_ENABLED")
		Run(1.5)
		-- (UnitAffectingCombat alone: UNIT_FLAGS rouses it, the scene's "fight" seen then.)
		local restingBefore = tostring((ns.DirectorResting()))
		inFight = true
		local d0, flagsAt = ns.directorStats.decides, nil
		wow.Fire("UNIT_FLAGS", "player")
		for i = 1, 30 do
			Tick()
			if not flagsAt and ns.directorStats.decides > d0 then flagsAt = i end
		end
		Note("flags.restingBefore", restingBefore)
		Note("flags.at", flagsAt or "never")
		inFight = false
		wow.Fire("UNIT_FLAGS", "player")
		Run(1)
		-- 20. A camera of ours playing (the AFK camera: the orbit awake, stepping the director every frame
		-- itself). The guard awake beside it the old way (ns.perfOld.directorOrbitRest), standing by on its
		-- timer now: its runs and the decisions over 3 s. Then moving: the orbit falls asleep and rouses it.
		-- (The fights above: the Calm Timer would hold the AFK camera. None here.)
		-- (In CineMode: out of it the AFK scene doesn't move the view, ns.OrbitQuiet. No update tick runs
		-- here to change it back.)
		local orbitCalmWas, cineWas = db.calmTime, ns.lastCinematic
		db.calmTime, ns.lastCinematic = 0, true
		ns.stillSince = clock - 1000
		-- (Set here with no event: CineMode's own start wakes it in the game, ns.RefreshOutsideCine's hook.)
		ns.WakeDirector("test: CineMode")
		Run(1.5)
		Note("orbit.cam", ("%s idle %s paused %s still %s afk %s"):format(tostring(ns.scene.cam), tostring(ns.scene.idle),
			tostring(ns.stillPausedBy), tostring(ns.stillSince and clock - ns.stillSince), tostring(ns.IsEventAFK and ns.IsEventAFK())))
		Note("orbit.awake", tostring(not ns.OrbitAsleep()))
		local oldOrbit, oldOrbitRuns, oldOrbitDecides = Window({ directorOrbitRest = true })
		local newOrbit, newOrbitRuns, newOrbitDecides = Window(false)
		Note("orbit.runs", ("awake %s, new %s (runs/decisions/resting)"):format(oldOrbit, newOrbit))
		Note("orbit.fewer", newOrbitRuns * 4 <= oldOrbitRuns)
		Note("orbit.samePace", math.abs(newOrbitDecides - oldOrbitDecides) <= 2)
		Note("orbit.resting", newOrbit:match("/(%a+)$"))
		Note("orbit.stillAwake", tostring(not ns.OrbitAsleep()))
		local roused = ns.directorStats.rest.roused
		local slept0 = roused["orbit asleep"] or 0
		wow.Fire("PLAYER_STARTED_MOVING")
		Run(0.2)
		wow.Fire("PLAYER_STOPPED_MOVING")
		local asleepAt
		for i = 1, 600 do
			Tick()
			if not asleepAt and ns.OrbitAsleep() then asleepAt = i end
		end
		Note("orbit.asleepAt", asleepAt or "never")
		Note("orbit.roused", (roused["orbit asleep"] or 0) - slept0)
		Note("orbit.restsAfter", tostring((ns.DirectorResting())))
		db.calmTime, ns.lastCinematic = orbitCalmWas, cineWas
		Run(1)
	end

	-- 21-26 (2026-12-09: no step for nothing). Both runs: each the frame it's decided, and the whole scene
	-- it left (SceneSig), old against new.
	local function SceneSig()
		local s = ns.scene
		return ("cam %s idle %s travel %s cozy %s vista %s fish %s tele %s dead %s taxi %s active %s paused %s"):format(
			tostring(s.cam), tostring(s.idle), tostring(s.travel), tostring(s.cozy), tostring(s.vista), tostring(s.fish),
			tostring(s.tele), tostring(s.dead), tostring(s.onTaxi), tostring(s.active), tostring(ns.stillPausedBy))
	end
	local function SeenAt(frames, seen)
		for i = 1, frames do
			Tick()
			if seen() then return i end
		end
		return "never"
	end
	ns.lastCinematic = false
	ns.WakeDirector("test: CineMode")
	Run(1.5)
	-- 21. The Run camera's Wait (runCameraDelay 2 s) while auto-running: the frame the run scene starts.
	-- (Its row stood in: off only by its Wait, CameraOffBesidesRows.)
	local offRun = ns.IsCameraOffHere
	ns.IsCameraOffHere = function(key, ...)
		if key == "run" then return ns.CameraOffBesidesRows("run") end
		return offRun(key, ...)
	end
	db.runCameraDelay = 2
	ns.stillSince = clock
	Run(1)
	ToggleAutoRun()
	wow.Fire("PLAYER_STARTED_MOVING")
	Note("runWait.at", SeenAt(240, function() return ns.scene.travel == "run" end))
	Note("runWait.scene", SceneSig())
	ToggleAutoRun()
	ns.autoRunning = false
	wow.Fire("PLAYER_STOPPED_MOVING")
	Run(2)
	Note("runWait.after", SceneSig())
	ns.IsCameraOffHere, db.runCameraDelay = offRun, 0
	-- 22. Chat Cam (its Test run's made-up conversation): the scene's "chat" from its first line, and over.
	local chatTest = ns.CAMERA_TESTS and ns.CAMERA_TESTS["Chat Cam"]
	local chatOn, chatCamWas = ns.ChatCamActive, db.chatCamera
	db.chatCamera = "chat" -- (its Chat row plays it: ChatCam.lua's RowPlays)
	local chatRowOn = ns.CameraRowOn("Chat")
	ns.SetCameraRowOn("Chat", true)
	ns.stillSince = clock
	Run(1.2)
	local started = chatTest and chatTest.start() or false
	Note("chat.started", tostring(started))
	Note("chat.at", SeenAt(30, function() return ns.stillPausedBy == "chat" end))
	Note("chat.scene", SceneSig())
	Run(0.5)
	if chatTest then chatTest.stop() end
	Note("chat.endAt", SeenAt(90, function() return ns.stillPausedBy ~= "chat" end))
	Note("chat.after", SceneSig())
	ns.ChatCamActive, db.chatCamera = chatOn, chatCamWas
	ns.SetCameraRowOn("Chat", chatRowOn)
	Run(1)
	-- 22b. A quest giver's window, the Quest row's camera played as its script (ns.QuestTalkNow): the
	-- window stays up past its wait (questCamDelay) with no other event; the frame the script starts.
	-- (2026-12-10: ns.QuestCamBusy was defined twice in QuestCam.lua, the later one (the Chat Cam's) won,
	-- so the director rested through the wait: the script started only at the next window, or never.)
	-- (Their loops ticked from here only: the steps before were measured without them.)
	local loopsWere = #loopFrames
	for _, f in ipairs(questFrames) do loopFrames[#loopFrames + 1] = f end
	-- (The new run's fights (19, 20) leave the Calm Timer holding the quest and chat cameras: none here.)
	local talkCalmWas = db.calmTime
	db.calmTime = 0
	local giverNear = ns.QuestGiverNear
	ns.QuestGiverNear = function() return true end -- (another quest giver near: held on after, 22c)
	local function QuestScriptOn() return ns.CameraScriptRunning("Quest") and true or false end
	gossipQuests = 1
	ns.stillSince = clock
	Run(1)
	gossip:Show()
	wow.Fire("GOSSIP_SHOW")
	Note("questWait.at", SeenAt(8 * FPS, QuestScriptOn))
	-- 22c. Held on for the next quest giver: a quest taken, the window closed, its close grace over. Then
	-- walking 12 yards off in 1.5 s (past ZOOM_OUT_DISTANCE, 10): the frame the script ends (QuestCam.lua's
	-- StepHold, no event of its own).
	AcceptQuest()
	gossip:Hide()
	wow.Fire("GOSSIP_CLOSED")
	Run(4)
	Note("questHeld.held", tostring(QuestScriptOn()))
	wow.Fire("PLAYER_STARTED_MOVING")
	local heldEnd
	for i = 1, 4 * FPS do
		if i <= 1.5 * FPS then px = px + 12 / (1.5 * FPS) end
		Tick()
		if not heldEnd and not QuestScriptOn() then heldEnd = i end
	end
	Note("questHeld.endAt", heldEnd or "never")
	wow.Fire("PLAYER_STOPPED_MOVING")
	Run(1)
	gossipQuests, ns.QuestGiverNear = 0, giverNear
	-- 22d. An NPC's line, the Chat row's camera played as its script (the default: "chat" plays as
	-- script:chat). CameraScripts.lua takes the line once its bubble's up, a frame later (ns.WhenBubble,
	-- stood in: next frame): the frame the script starts; then quiet past chatCamQuiet: the frame it's over.
	local whenBubble = ns.WhenBubble
	ns.WhenBubble = function(_, callback) C_Timer.After(0, function() callback(true) end) end
	local chatRowWas = ns.CameraRowOn("Chat")
	ns.SetCameraRowOn("Chat", true)
	Note("chatScript.camera", tostring(ns.TriggerSetting("Chat", "camera")))
	ns.stillSince = clock
	Run(1.2)
	wow.Fire("CHAT_MSG_MONSTER_PARTY", "Well met, traveler.", "Guard")
	local function ChatScriptOn() return ns.CameraScriptRunning("Chat") and true or false end
	Note("chatScript.at", SeenAt(3 * FPS, ChatScriptOn))
	Note("chatScript.endAt", SeenAt(((db.chatCamQuiet or 20) + 3) * FPS, function() return not ChatScriptOn() end))
	ns.WhenBubble = whenBubble
	ns.SetCameraRowOn("Chat", chatRowWas)
	Run(1)
	for i = #loopFrames, loopsWere + 1, -1 do loopFrames[i] = nil end
	db.calmTime = talkCalmWas
	-- 23. A safety stop (ns.Suspend: the orbit and the director off together) and /cine resume: the first
	-- decision after it, the frame.
	ns.suspendQuiet = true
	ns.Suspend("test")
	Run(0.5)
	Note("suspend.running", tostring(ns.DirectorRunning()))
	ns.Resume()
	Note("resume.decidedAt", DecidedAt(90))
	Note("resume.scene", SceneSig())
	ns.suspendQuiet = nil
	Run(1)
	Note("gossipEtc.scene", SceneSig())
	if mode == "new" then
		-- 24. A camera row's rule (the Still row's When): the steps by its words. Standing still 3 s, then
		-- walking 3 s by hand: decisions, and the rest's next step.
		local rules = db.frameRules or {}
		db.frameRules = rules
		local function RuleWindow(text, walk)
			rules["trig:Still"] = text
			ns.BumpSettings()
			ns.DirectorRouse("test: rule")
			if walk then
				MoveForwardStart()
				wow.Fire("PLAYER_STARTED_MOVING")
			end
			Run(0.6)
			local d = ns.directorStats.decides
			Run(3)
			local n = ns.directorStats.decides - d
			local _, dueAt = ns.DirectorResting()
			if walk then
				MoveForwardStop()
				wow.Fire("PLAYER_STOPPED_MOVING")
				Run(1)
			end
			return n, dueAt - clock
		end
		ns.stillSince = clock - 1000
		Note("rule.none", (RuleWindow(nil)))
		Note("rule.unknown", (RuleWindow("sitting")))
		Note("rule.position", (RuleWindow("indoors")))
		Note("rule.positionWalk", (RuleWindow("indoors", true)))
		Note("rule.targetNone", (RuleWindow("hostile")))
		target = "enemy"
		wow.Fire("PLAYER_TARGET_CHANGED")
		Note("rule.targetOn", (RuleWindow("hostile")))
		target = nil
		wow.Fire("PLAYER_TARGET_CHANGED")
		Run(1)
		-- (Your target changing with a rule naming it ("target": evented only, no looks): decided on its
		-- first frame, and once settled.)
		RuleWindow("target")
		local d0 = ns.directorStats.decides
		target = "enemy"
		wow.Fire("PLAYER_TARGET_CHANGED")
		Note("rule.targetEventAt", DecidedAt(30))
		Run(1)
		Note("rule.targetSettled", ns.directorStats.decides - d0)
		target = nil
		wow.Fire("PLAYER_TARGET_CHANGED")
		Run(1.5)
		-- (A burst: ten target changes in 0.3 s (tab-targeting through a pack): the first decided at once,
		-- the rest moving the settle step on, not each a decision. 2026-12-09.)
		d0 = ns.directorStats.decides
		for i = 1, 10 do
			target = (i % 2 == 1) and "enemy" or nil
			wow.Fire("PLAYER_TARGET_CHANGED")
			Run(0.03)
		end
		Run(1.5)
		Note("rule.targetBurst", ns.directorStats.decides - d0)
		target = nil
		wow.Fire("PLAYER_TARGET_CHANGED")
		Run(1.5)
		-- (A stream: a change every 0.2 s for 5 s (casting in a fight): a step a second or so, as the old
		-- poll, and the last change still decided within a second of it (not pushed on for good).)
		d0 = ns.directorStats.decides
		for i = 1, 25 do
			target = (i % 2 == 1) and "enemy" or nil
			wow.Fire("PLAYER_TARGET_CHANGED")
			Run(0.2)
		end
		local streamEnd = ns.directorStats.decides - d0
		Run(1.05)
		Note("rule.targetStream", streamEnd)
		Note("rule.targetStreamAfter", ns.directorStats.decides - d0 - streamEnd)
		target = nil
		wow.Fire("PLAYER_TARGET_CHANGED")
		-- (A rule naming only the place ("city", the user's own rows' kind): casts and target changes
		-- can't change it, so no decision for them; a zone change still decides. The replay bench's
		-- fights woke it on every cast, 2026-12-09.)
		RuleWindow("city")
		local roused = ns.directorStats.rest.roused
		d0 = roused["a rule word's event"] or 0
		for i = 1, 6 do
			target = (i % 2 == 1) and "enemy" or nil
			wow.Fire("PLAYER_TARGET_CHANGED")
			wow.Fire("UNIT_SPELLCAST_START", "player")
			wow.Fire("UNIT_SPELLCAST_STOP", "player")
			Run(0.3)
		end
		Run(1)
		Note("rule.placeOther", (roused["a rule word's event"] or 0) - d0) -- (the casts' own wakes apart)
		target = nil
		wow.Fire("PLAYER_TARGET_CHANGED")
		Run(1)
		d0 = ns.directorStats.decides
		wow.Fire("ZONE_CHANGED_NEW_AREA")
		Run(1)
		Note("rule.placeZone", ns.directorStats.decides - d0)
		-- (And a rule naming "casting": a cast does wake it.)
		RuleWindow("casting")
		d0 = roused["a rule word's event"] or 0
		wow.Fire("UNIT_SPELLCAST_START", "player")
		Run(1)
		Note("rule.castWakes", (roused["a rule word's event"] or 0) - d0)
		-- (The time of day: one step at its next change. 4:00 on the clock: dawn at 5:00, an hour on.)
		local parts = ns.TintParts
		local clockWas = parts and parts.GetClockTime
		if parts then parts.GetClockTime = function() return 4, 0 end end
		local _, nightDue = RuleWindow("night")
		Note("rule.timeDue", ("%.0f"):format(nightDue))
		if parts then parts.GetClockTime = clockWas end
		rules["trig:Still"] = nil
		ns.BumpSettings()
		ns.DirectorRouse("test: rule")
		Run(1)
		-- 25. A trigger of ours held by its Only if (the Still trigger, "sitting": no event): REST_STEP steps
		-- while it holds it, none without it. Standing still past its wait: the trigger named.
		local field, oursId = ns.TriggerField, ns.OursTriggerId
		local cond = nil
		ns.TriggerField = function(id, name, ...)
			if name == "cond" and oursId and id == oursId("Still") then return cond end
			return field(id, name, ...)
		end
		-- (Its row given a camera: a trigger with none is never gated. A step first ends its last episode:
		-- one playing carries on past its Only if.)
		local stillCam = ns.CameraRowValue("Still", "camera")
		ns.SetCameraRowValue("Still", "camera", "afk")
		ns.BumpSettings()
		local function HeldWindow(text)
			cond = text
			ns.triggerLibVersion = (ns.triggerLibVersion or 0) + 1
			wow.Fire("PLAYER_STARTED_MOVING")
			Run(0.2)
			wow.Fire("PLAYER_STOPPED_MOVING")
			Run(0.2)
			ns.stillSince = clock - 1000
			ns.WakeDirector("test: trigger")
			Run(0.6)
			local d = ns.directorStats.decides
			Run(3)
			return ns.directorStats.decides - d
		end
		ns.stillSince = clock - 1000
		Note("held.none", HeldWindow(nil))
		Note("held.unknown", HeldWindow("sitting"))
		local seen = ns.triggerPickSeen
		local still = "not named"
		for i = 1, seen.n do
			if seen[i].key == "Still" then still = ("named, camera %s, ok %s"):format(tostring(seen[i].camera), tostring(seen[i].ok)) end
		end
		Note("held.still", still)
		HeldWindow(nil)
		ns.SetCameraRowValue("Still", "camera", stillCam)
		ns.BumpSettings()
		ns.TriggerField = field
		ns.triggerLibVersion = ns.triggerLibVersion + 1
		Run(1)
	end

	-- 25. Rest timers that come early by GetTime (the engine rule forever.c_timer.early-by-gettime, 2026-12-13):
	-- the director's known moment (the Calm Timer's end, stood in) still decided, whatever else is out. Each
	-- early by 0, 4, 15 and 40 ms, GetTime in whole ms, the end at 8 places in a frame:
	--   alone   its own timer the only one out;
	--   later   one from an earlier rest out too, due long after it (10 s);
	--   sooner  one from an earlier rest out too, due before it.
	-- Noted: how many were decided within 3 frames, the latest, and the most timers the director had out.
	do
		ns.WakeDirector("test: early timers")
		Run(12) -- (the timers of the steps before: gone)
		local realStill, realDelay = ns.stillSince, db.idleOrbitDelay
		local calmAt = 0
		ns.CalmLeft = function()
			local left = calmAt - GetTime()
			if left > 0 then return left, 10 end
		end
		ns.stillSince = clock - 1000
		local function Out()
			local n = 0
			for _, t in ipairs(timers) do
				if not t.cancelled and t.src == "Camera/Director.lua" then n = n + 1 end
			end
			return n
		end
		wholeMs = true
		for _, case in ipairs({ "alone", "later", "sooner" }) do
			local met, latest, most, asked = 0, 0, 0, 0
			for _, early in ipairs({ 0, 0.004, 0.015, 0.04 }) do
				earlyBy = early
				for phase = 0, 7 do
					if case ~= "alone" then
						calmAt = clock + (case == "later" and 10 or 0.6)
						ns.WakeDirector("test: an earlier rest")
						Run(0.2)
					end
					calmAt = clock + 1.2 + phase * DT / 8
					ns.WakeDirector("test: its rest")
					Run(0.1)
					local firesBefore = timerFires["Camera/Director.lua"] or 0
					local frames, at, last = 0, nil, ns.directorStats.decides
					for _ = 1, 120 do
						Tick()
						most = math.max(most, Out())
						if GetTime() >= calmAt then
							frames = frames + 1
							if not at and ns.directorStats.decides > last then at = frames end
						end
						last = ns.directorStats.decides
					end
					asked = math.max(asked, (timerFires["Camera/Director.lua"] or 0) - firesBefore)
					if at and at <= 3 then met = met + 1 end
					latest = math.max(latest, at or 999)
					if case == "later" then Run(10) end
				end
			end
			Note("early." .. case, ("%d of 32 met, the latest at frame %s"):format(met, latest == 999 and "never" or latest))
			Note("early." .. case .. ".met", met)
			Note("early." .. case .. ".most", most)
			Note("early." .. case .. ".fires", asked)
		end
		-- (A wait of 130 s, asked in parts (Director.lua's LONG): no step before its end, one at it.)
		calmAt = clock + 130
		ns.WakeDirector("test: a long wait")
		Run(1)
		local longBefore = ns.directorStats.decides
		Run(128)
		Note("early.longBefore", ns.directorStats.decides - longBefore)
		Run(1.1)
		Note("early.longAt", ns.directorStats.decides - longBefore)
		earlyBy, wholeMs = 0, false
		ns.CalmLeft, ns.stillSince, db.idleOrbitDelay = realCalm, realStill, realDelay
		Run(1)
	end

	out.timerErrors = timerErrors
	out.warnings = #wow.warnings
	-- (Errors the addon caught (they'd stop it for the session): listed.)
	out.errors = {}
	for _, each in ipairs(ns.ErrorList and ns.ErrorList() or {}) do
		out.errors[#out.errors + 1] = tostring(each.message)
	end
	for _, w in ipairs(wow.warnings) do out.errors[#out.errors + 1] = "load: " .. tostring(w) end
	for _, e in ipairs(timerErrorList) do out.errors[#out.errors + 1] = "timer: " .. e end
	return out
end

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local old = RunMode("old")
collectgarbage("collect")
local new = RunMode("new")
collectgarbage("collect")

local function Both(key) return ("old %s, new %s"):format(tostring(old[key]), tostring(new[key])) end
local function Same(name, key) Check(name, old[key] == new[key], Both(key)) end
-- (A frame index: the new no later than the old.)
local function NoLater(name, key)
	local o, n = old[key], new[key]
	Check(name, type(n) == "number" and (type(o) ~= "number" or n <= o), Both(key))
end

-- Standing still.
Check("set up: the director awake (live) in both", old["still.live"] == "true" and new["still.live"] == "true",
	Both("still.live"))
Check("standing still 5 s: the director's guard runs far less (new <= a quarter of old's 300)",
	new["still.director"] * 4 <= old["still.director"], Both("still.director"))
Check("standing still: the director rests on its timer (new) / never (old)",
	new["still.resting"] == "true" and old["still.resting"] == "false", Both("still.resting") .. "; new: "
	.. tostring(new["still.why"]))
-- (Since 2026-12-09 no step standing still with nothing due (REST_STEP before, QUIET_STEP before that).)
Check("standing still 5 s: no director decisions (new 0), every quarter second (old 18-21)",
	new["still.decides"] == 0 and old["still.decides"] >= 18 and old["still.decides"] <= 21, Both("still.decides"))
Check("standing still 5 s: the Shoulder Cam driver runs far less (new <= a quarter of old's)",
	new["still.driver"] * 4 <= old["still.driver"], Both("still.driver"))
Check("standing still: the Shoulder Cam driver asleep on its timer (new) / not (old)",
	new["still.driverAsleep"] == "true" and old["still.driverAsleep"] == "false", Both("still.driverAsleep"))
Check("standing still 5 s: selecting yourself looks far less (new <= half of old's)",
	new["still.self"] * 2 <= old["still.self"], Both("still.self"))
Check("standing still 5 s: no scenes ticker (new) / one a second (old), no syncs in either",
	new["still.triggersTimers"] == 0 and old["still.triggersTimers"] >= 4 and new["still.syncs"] == 0
	and old["still.syncs"] == 0, ("timers %s, syncs %s"):format(Both("still.triggersTimers"), Both("still.syncs")))

-- Wake paths.
NoLater("the standing-still timer's end: the AFK camera decided no later", "idle.at")
Same("the standing-still timer's end: the same camera", "idle.cam")
NoLater("moving: decided no later", "move.decidedAt")
-- (Since 2026-12-04 walking rests too (new): awake every frame the old way. The user's OK, run q3275.)
Check("moving: the director rests between steps (new) / awake every frame (old)",
	new["move.awake"] == "false" and old["move.awake"] == "true", Both("move.awake"))
Check("walking 3 s by hand: the director's guard runs far less (new <= a third of old's)",
	new["walk.director"] * 3 <= old["walk.director"], Both("walk.director"))
-- (Since 2026-12-09 walking has no steps: what they caught woken instead, 3c and 21.)
Check("walking 3 s by hand: no decisions now (new 0)", new["walk.decides"] == 0, Both("walk.decides"))
Check("walking 4 s by hand: none now (0), REST_STEP apart with ns.perfOld.directorWalkTimer (3-5), WALK_STEP with"
	.. " ns.perfOld.walkTick (36-41)",
	new["handWalk.new"] == 0 and type(new["handWalk.timer"]) == "number" and new["handWalk.timer"] >= 3
	and new["handWalk.timer"] <= 5
	and type(new["handWalk.tick"]) == "number" and new["handWalk.tick"] >= 36 and new["handWalk.tick"] <= 41,
	("new %s, walkTimer %s, walkTick %s"):format(tostring(new["handWalk.new"]), tostring(new["handWalk.timer"]),
	tostring(new["handWalk.tick"])))
NoLater("moving with no key: the run camera's scene no later (its first second, then a step due)", "keyless.runAt")
Check("moving with no key: the run scene just after its first second, on the due step (new: frame 61-63)",
	type(new["keyless.runAt"]) == "number" and new["keyless.runAt"] >= 61 and new["keyless.runAt"] <= 63,
	Both("keyless.runAt"))
NoLater("the walk/run toggle while auto-running: the walk scene no later", "toggle.walkAt")
NoLater("toggled back: the run scene no later", "toggle.runAt")
NoLater("a movement key while auto-running: the travel scene ended no later", "key.endAt")
Same("strafing by hand: no travel scene, both", "letGo.before")
NoLater("the strafe key let go still moving: the run scene no later", "letGo.runAt")
Check("walking by hand: resting on its timer (new)", new["walk.resting"] == "true", Both("walk.resting"))
NoLater("the auto-run key while walking: decided no later", "walk.autoRunAt")
Same("the auto-run key: auto-running, both", "walk.autoRunning")
Same("the auto-run key: the same travel scene", "walk.travel")
NoLater("stopping: decided no later", "walk.stopAt")
Same("stopping: the same travel scene after", "walk.travelAfter")
Same("a camera grab: held noted on frames 1, 5, 20", "grab.held")
NoLater("a camera grab: the scene held for it (\"active\") no later", "grab.pausedAt")
Check("a camera grab: the director rests while held (new) / awake every frame (old)",
	new["grab.awake"] == "false" and old["grab.awake"] == "true", Both("grab.awake"))
Check("a camera grab let go: the let-go moment is your last input, both", old["grab.letGoStamp"] == "true"
	and new["grab.letGoStamp"] == "true", Both("grab.letGoStamp"))
NoLater("a camera grab let go: the scene let go no later", "grab.unpausedAt")
Check("mouselook held: your input now while on, both", old["look.held"] == "true" and new["look.held"] == "true",
	Both("look.held"))
Check("mouselook held: the director rests (new)", new["look.awake"] == "false", Both("look.awake"))
Check("mouselook let go: its end is your last input, both", old["look.letGoStamp"] == "true"
	and new["look.letGoStamp"] == "true", Both("look.letGoStamp"))
Same("a camera grab let go: no longer noted", "grab.after")
NoLater("a gossip window: the scene held for it no later", "gossip.at")
Same("a gossip window: held by the same", "gossip.by")
NoLater("a gossip window closed: let go no later", "gossip.closedAt")
Check("before your target changes: the driver asleep on its timer (new)", new["target.asleepBefore"] == "true",
	Both("target.asleepBefore"))
Same("yourself targeted and cleared: the offset, turns and cast bar the same at every sample", "target.self")
Same("an enemy targeted and cleared: the offset, turns and cast bar the same at every sample", "target.enemy")
Same("zoomed out (CameraZoomOut): the same at every sample", "zoom.out")
Same("zoomed back in (CameraZoomIn): the same at every sample", "zoom.in")
Check("zoomed and settled: the driver asleep again (new)", new["zoom.driverAsleepAfter"] == "true",
	Both("zoom.driverAsleepAfter"))
-- (No event: the one known lag, the timer's look. Seen within REST_POLL.)
local function Within(name, key, frames)
	local o, n = old[key], new[key]
	Check(name, type(o) == "number" and type(n) == "number" and n <= frames, Both(key))
end
Within("a zoom with no call to hook: seen within the timer's look (0.5 s, 31 frames)", "silent.zoomAt", 31)
Within("the offset set from outside with no event: put back within the timer's look (0.5 s, 31 frames)",
	"silent.offsetAt", 31)
Same("a shoulder swap after a long rest: glides across the same", "swap.across")
Same("and back: the same", "swap.back")
Same("your player frame: the self-select button's place before", "self.rectBefore")
NoLater("your player frame moved: the button placed again no later", "self.movedAt")
Same("your player frame moved: the same place", "self.rect")
NoLater("your pet out (UNIT_PET): the button's place again no later", "self.petAt")
Same("your pet out: the same place", "self.petRect")
Check("a setting bumped: your scenes synced once, both", old["bump.syncs"] == 1 and new["bump.syncs"] == 1,
	Both("bump.syncs"))
Check("a Triggers page edit: synced at once, both", old["edit.syncs"] >= 1 and new["edit.syncs"] >= 1,
	Both("edit.syncs"))
print(("(timer errors: old %d, new %d; load warnings: old %d, new %d)"):format(old.timerErrors, new.timerErrors,
	old.warnings, new.warnings))
for _, run in ipairs({ old, new }) do
	for _, message in ipairs(run.errors) do print(("  %s error: %s"):format(run.mode, message)) end
end
Check("a gamepad set up, not in use (GamePadEnable 1, no gamepad UI): the camera loops rest (new)",
	new["pad.enabledIdle"] == "director true driver true", Both("pad.enabledIdle"))
-- (Since 2026-12-09 the director rests with the pad in use: its stick rouses it. The driver as before.)
Check("a gamepad set up, not in use: its state never read in 60 frames (new)", new["padread.idle"] == 0
	and new["padread.idleStick"] == "false", Both("padread.idle"))
Check("the pad in use: read as before, its stick seen", new["padread.active"] >= 118 and new["padread.active"] <= 120
	and new["padread.activeStick"] == "true", Both("padread.active"))
Check("the pad put down with its stick pushed: not read, the stick let go (new)", new["padread.putDown"] == 0
	and new["padread.putDownStick"] == "false", Both("padread.putDown"))
Check("ConsolePort loaded, the gamepad UI off: read (new)", (new["padread.addon"] or 0) >= 118 and new["padread.addon"] <= 120
	and new["padread.addonOff"] == 0, Both("padread.addon"))
Check("ns.perfOld.padRead: read every frame again", new["padread.oldWay"] == 120, Both("padread.oldWay"))
Check("the game says the pad's in use: the director rests, the driver awake (new)",
	new["pad.active"] == "director true driver false", Both("pad.active"))
Check("the pad in use: the director resting before the stick, and again after it (new)",
	new["pad.restingBeforeStick"] == "true" and new["pad.restingAfterStick"] == "true",
	("before %s, after %s"):format(tostring(new["pad.restingBeforeStick"]), tostring(new["pad.restingAfterStick"])))
NoLater("the camera stick pushed: the scene's \"active\" seen no later", "pad.stickAt")
Check("the camera stick pushed: seen on its first frame (new)", new["pad.stickAt"] == 1, Both("pad.stickAt"))
NoLater("the camera stick let go: let go no later", "pad.stickLetGoAt")
Check("the pad no longer in use: they rest again (new)",
	new["pad.inactive"] == "director true driver true", Both("pad.inactive"))
-- The rest's pace and what it covers without a step (2026-12-03).
Check("at rest 4 s: no decisions (new 0), QUIET_STEP apart the old way (old 15-17)",
	new["rest.decides"] == 0 and old["rest.decides"] >= 15 and old["rest.decides"] <= 17, Both("rest.decides"))
Check("at rest 4 s with ns.perfOld.directorRestPoll: REST_STEP apart again (3-5)",
	type(new["rest.pollDecides"]) == "number" and new["rest.pollDecides"] >= 3 and new["rest.pollDecides"] <= 5,
	tostring(new["rest.pollDecides"]))
Check("at rest with nothing due: no timer at all (new)", new["rest.timerless"] == "true", tostring(new["rest.timerless"]))
Check("at rest 4 s with ns.perfOld.directorQuiet: QUIET_STEP apart again, as the old (within 1)",
	type(new["rest.quietDecides"]) == "number" and math.abs(new["rest.quietDecides"] - old["rest.decides"]) <= 1,
	("new %s, old pace %s"):format(tostring(new["rest.quietDecides"]), tostring(old["rest.decides"])))
NoLater("a menu window (no event, its OnShow hooked): the scene held for it no later", "menu.at")
Check("a menu window: held on its first frame (new)", new["menu.at"] == 1, Both("menu.at"))
Same("a menu window: held by the same", "menu.by")
NoLater("a menu window closed: let go no later", "menu.closedAt")
Check("a menu window closed: let go on its first frame (new)", new["menu.closedAt"] == 1, Both("menu.closedAt"))
Check("the Calm Timer running: the rest's step due at its end (new)", new["calm.dueWhy"] == "Calm Timer over",
	Both("calm.dueWhy"))
NoLater("the Calm Timer's end: decided no later", "calm.at")
Check("the Calm Timer's end: decided on its first frame (new)", new["calm.at"] == 1, Both("calm.at"))
Check("the sheathe key: steps QUIET_STEP apart for 1.5 s after it (new: 4-5 in 1.2 s)",
	new["sheath.quick"] >= 4 and new["sheath.quick"] <= 5, Both("sheath.quick"))
Check("after the sheathe key's 1.5 s: no steps again (new: 0 in 2 s)", new["sheath.after"] == 0, Both("sheath.after"))
Check("an empowered cast's start: rouses it (new)", new["empower.roused"] == 1, Both("empower.roused"))
-- Every start named, every frame awake named (new).
local function Has(list, key) return ("," .. tostring(list) .. ","):find("," .. key .. ",", 1, true) ~= nil end
-- (The rows here have place ticks only: the facts watch's hook ("a rule word's event") wakes it for none
-- of these (a cast, the fight's end: not a place's), 2026-12-09; its own cases are the rule pacing's below.)
for _, why in ipairs({ "turned on", "camera input", "PLAYER_STARTED_MOVING", "GOSSIP_SHOW", "a window",
	"sheathe key", "CVAR_UPDATE", "GAME_PAD_ACTIVE_CHANGED", "PLAYER_REGEN_ENABLED", "UNIT_SPELLCAST_EMPOWER_START",
	"gamepad stick", "auto-run" }) do
	Check(("a start named: %s"):format(why), Has(new["probe.roused"], why), "new: " .. tostring(new["probe.roused"]))
end
-- ("moving" no longer keeps it awake since 2026-12-04: walking rests.)
-- ("mouse on the camera" no longer keeps it awake since 2026-12-07: it rests while held.)
Check("no frame awake for the mouse on the camera (new)", not Has(new["probe.awake"], "mouse on the camera"),
	"new: " .. tostring(new["probe.awake"]))
-- (No frame awake for the gamepad since 2026-12-09: its stick rouses it.)
Check("no frame awake for the gamepad (new)", not Has(new["probe.awake"], "gamepad"),
	"new: " .. tostring(new["probe.awake"]))
Check("the old way's frames all named \"old pace\"", old["probe.awake"] == "old pace", Both("probe.awake"))
Check("every guard run rested or was counted awake, both", old["probe.balanced"] == true
	and new["probe.balanced"] == true, ("old %s; new %s"):format(tostring(old["probe.accounted"]),
	tostring(new["probe.accounted"])))
Check("no stray runs (its frame running it while it rests), both", old["probe.strayBefore"] == 0
	and new["probe.strayBefore"] == 0, Both("probe.strayBefore"))
Check("its loop set again by something else while resting: counted once and taken off (new)",
	new["stray.restingBefore"] == "true" and new["stray.counted"] == 1 and new["stray.scriptOff"] == "true",
	("resting before %s, counted %s, off after %s"):format(tostring(new["stray.restingBefore"]),
	tostring(new["stray.counted"]), tostring(new["stray.scriptOff"])))
-- A camera script playing (2026-12-06): rests at its steps' pace; mouselook keeps it awake.
Check("a script playing: it played (new)", new["script.played"] == "true" and new["script.playing"] == "true",
	("played %s, still playing %s"):format(tostring(new["script.played"]), tostring(new["script.playing"])))
Check("a script playing 3 s: the guard runs far less than awake every frame (new <= a quarter)",
	new["script.fewer"] == true, tostring(new["script.runs"]))
Check("a script playing 3 s: its decisions at the same pace (within 1)", new["script.samePace"] == true,
	tostring(new["script.decides"]))
Check("a script playing: resting before mouselook", new["script.restingBefore"] == "true",
	tostring(new["script.restingBefore"]))
Check("mouselook starting while it plays: awake that frame, and while it's on",
	new["script.lookAwake"] == "true" and new["script.lookStillAwake"] == "true",
	("frame 1 %s, 0.5 s on %s"):format(tostring(new["script.lookAwake"]), tostring(new["script.lookStillAwake"])))
Check("mouselook let go: resting again", new["script.restsAfter"] == "true", tostring(new["script.restsAfter"]))
-- A busy pace and a fight rest too (2026-12-07).
Check("set up: the pace busy with the frames fading", new["busy.quiet"] == "false", tostring(new["busy.quiet"]))
Check("the pace busy 3 s: resting, the guard's runs far fewer (new <= a quarter of awake)",
	new["busy.fewer"] == true and new["busy.resting"] == "true", tostring(new["busy.runs"]))
-- (At most the standing-still timer's end, a known moment, if the window crosses it.)
Check("the pace busy 3 s: no decisions but the standing-still timer's end (0-1)", type(new["busy.decides"]) == "number"
	and new["busy.decides"] <= 1, tostring(new["busy.decides"]))
Check("set up: in a fight", new["fight.fight"] == "true", tostring(new["fight.fight"]))
Check("a fight 3 s: resting, the guard's runs far fewer (new <= a quarter of awake and of TICK steps)",
	new["fight.fewer"] == true and new["fight.resting"] == "true", tostring(new["fight.runs"]))
Check("a fight 3 s with TICK steps (ns.perfOld.directorFightTick): decisions ten a second (28-31)",
	type(new["fight.tickDecides"]) == "number" and new["fight.tickDecides"] >= 28 and new["fight.tickDecides"] <= 31,
	tostring(new["fight.runs"]))
Check("a fight 3 s, REST_STEP (ns.perfOld.directorFightRest): decisions a second apart (2-4)",
	type(new["fight.decides"]) == "number" and new["fight.decides"] >= 2 and new["fight.decides"] <= 4,
	tostring(new["fight.runs"]))
Check("a fight 12 s: no decisions now (0)", new["fight.longDecides"] == 0, tostring(new["fight.long"]))
Check("a fight past its first seconds, 12 s, with ns.perfOld.directorFightTimer: FIGHT_STEP apart (2-3)",
	type(new["fight.timerDecides"]) == "number" and new["fight.timerDecides"] >= 2 and new["fight.timerDecides"] <= 3,
	tostring(new["fight.timer"]))
-- (Its start decided on its first frame, not counted; then at most the facts' settled step, nothing after.)
Check("a fight's first 3 s: at most one more decision (its rule words settled), none in the 5 s after",
	type(new["fight.settleFirst"]) == "number" and new["fight.settleFirst"] <= 1 and new["fight.settleAfter"] == 0,
	tostring(new["fight.settle"]))
Check("walking in a fight: no WALK_STEP steps (new <= a quarter of the old way's)", new["fight.walkFewer"] == true,
	tostring(new["fight.walk"]))
Check("dying in a fight, resting FIGHT_STEP apart: decided on its first frame",
	new["fight.deadRest"] == "true" and new["fight.deadAt"] == 1, ("resting %s, decided at frame %s"):format(
	tostring(new["fight.deadRest"]), tostring(new["fight.deadAt"])))
Check("a fight's end: the Calm Timer's cameras wait from it, both ways (not over at 1.9 s, over at 2.1)",
	new["calmEnd.tick"] == "false/true" and new["calmEnd.new"] == "false/true",
	("TICK steps %s, new %s"):format(tostring(new["calmEnd.tick"]), tostring(new["calmEnd.new"])))
Check("a fight seen by UnitAffectingCombat alone (UNIT_FLAGS): decided on its first frame from a rest",
	new["flags.restingBefore"] == "true" and new["flags.at"] == 1, ("resting before %s, decided at frame %s"):format(
	tostring(new["flags.restingBefore"]), tostring(new["flags.at"])))
-- A camera of ours playing: the guard stands by while the orbit steps it (2026-12-07).
Check("set up: the AFK camera playing, the orbit awake", new["orbit.awake"] == "true" and new["orbit.stillAwake"] == "true",
	("camera %s, orbit awake %s / after the windows %s"):format(tostring(new["orbit.cam"]), tostring(new["orbit.awake"]),
	tostring(new["orbit.stillAwake"])))
Check("a camera playing 3 s: the guard rests, its runs far fewer (new <= a quarter of awake)",
	new["orbit.fewer"] == true and new["orbit.resting"] == "true", tostring(new["orbit.runs"]))
Check("a camera playing 3 s: the decisions at the same pace (within 2: the orbit steps it)",
	new["orbit.samePace"] == true, tostring(new["orbit.runs"]))
Check("the orbit falling asleep rouses the guard, and it rests again after",
	type(new["orbit.asleepAt"]) == "number" and new["orbit.roused"] >= 1 and new["orbit.restsAfter"] == "true",
	("orbit asleep at frame %s, roused %s, resting after %s"):format(tostring(new["orbit.asleepAt"]),
	tostring(new["orbit.roused"]), tostring(new["orbit.restsAfter"])))
-- No step for nothing (2026-12-09): what the steps caught, each decided no later, the whole scene the same.
Same("the scene after the earlier wake paths, both", "gossipEtc.scene")
Check("set up: the run scene starts after its Wait, both", type(old["runWait.at"]) == "number"
	and type(new["runWait.at"]) == "number", Both("runWait.at"))
NoLater("the Run camera's Wait (2 s) running out while auto-running: the run scene no later", "runWait.at")
Same("the Run camera's Wait: the same scene", "runWait.scene")
Same("stopping after it: the same scene", "runWait.after")
Check("set up: Chat Cam's Test run started, both", old["chat.started"] == "true" and new["chat.started"] == "true",
	Both("chat.started"))
NoLater("Chat Cam's conversation starting: the scene's \"chat\" no later", "chat.at")
Check("Chat Cam's conversation starting: seen on its first frame (new)", new["chat.at"] == 1, Both("chat.at"))
Same("Chat Cam: the same scene", "chat.scene")
NoLater("Chat Cam's conversation over: let go no later", "chat.endAt")
Same("Chat Cam over: the same scene", "chat.after")
Check("set up: the Quest row's script starts after its wait (old)", type(old["questWait.at"]) == "number",
	Both("questWait.at"))
NoLater("a quest giver's window up past its wait, no other event: the Quest script starts no later", "questWait.at")
Check("set up: held on for the next quest giver once the window closed, both", old["questHeld.held"] == "true"
	and new["questHeld.held"] == "true", Both("questHeld.held"))
Check("set up: walking 12 yards off ends the held Quest script (old)", type(old["questHeld.endAt"]) == "number",
	Both("questHeld.endAt"))
NoLater("walking off from a held Quest script: it ends no later", "questHeld.endAt")
Check("set up: the Chat row plays as its script, both", old["chatScript.camera"] == "script:chat"
	and new["chatScript.camera"] == "script:chat", Both("chatScript.camera"))
Check("set up: an NPC's line starts the Chat script (old)", type(old["chatScript.at"]) == "number",
	Both("chatScript.at"))
NoLater("an NPC's line, the Chat row a script: the script starts no later", "chatScript.at")
NoLater("the Chat script's conversation gone quiet: over no later", "chatScript.endAt")
Check("a safety stop: the director off, both", old["suspend.running"] == "false" and new["suspend.running"] == "false",
	Both("suspend.running"))
NoLater("/cine resume after it: decided no later", "resume.decidedAt")
Same("/cine resume: the same scene", "resume.scene")
Check("a camera row's rule: none, no steps standing still (0)", new["rule.none"] == 0, tostring(new["rule.none"]))
Check("a rule word with no known event (sitting): REST_STEP steps, as before (2-4 in 3 s)",
	type(new["rule.unknown"]) == "number" and new["rule.unknown"] >= 2 and new["rule.unknown"] <= 4,
	tostring(new["rule.unknown"]))
Check("a position word (indoors) standing still: no steps (0)", new["rule.position"] == 0, tostring(new["rule.position"]))
Check("a position word walking: WORD_LOOK steps (5-7 in 3 s)", type(new["rule.positionWalk"]) == "number"
	and new["rule.positionWalk"] >= 5 and new["rule.positionWalk"] <= 7, tostring(new["rule.positionWalk"]))
Check("a target word (hostile) with no target: no steps (0)", new["rule.targetNone"] == 0,
	tostring(new["rule.targetNone"]))
Check("a target word with a target: WORD_LOOK steps (5-7 in 3 s)", type(new["rule.targetOn"]) == "number"
	and new["rule.targetOn"] >= 5 and new["rule.targetOn"] <= 7, tostring(new["rule.targetOn"]))
Check("your target changing, a rule naming it: decided on its first frame, then once settled (2 in all)",
	new["rule.targetEventAt"] == 1 and new["rule.targetSettled"] == 2, ("at frame %s, %s decisions"):format(
	tostring(new["rule.targetEventAt"]), tostring(new["rule.targetSettled"])))
Check("ten target changes in 0.3 s: 2-3 decisions, not one each (the first, then once settled)",
	type(new["rule.targetBurst"]) == "number" and new["rule.targetBurst"] >= 2 and new["rule.targetBurst"] <= 3,
	tostring(new["rule.targetBurst"]))
Check("a change every 0.2 s for 5 s: 5-7 decisions (a second apart, as the old poll), not one each",
	type(new["rule.targetStream"]) == "number" and new["rule.targetStream"] >= 5 and new["rule.targetStream"] <= 7,
	tostring(new["rule.targetStream"]))
Check("a rule naming only the place (city): no rule word's wake for casts or target changes (0)",
	new["rule.placeOther"] == 0, tostring(new["rule.placeOther"]))
Check("a rule naming only the place: a zone change decides at once and once settled (2)",
	new["rule.placeZone"] == 2, tostring(new["rule.placeZone"]))
Check("a rule naming \"casting\": a cast wakes it (1)", new["rule.castWakes"] == 1, tostring(new["rule.castWakes"]))
Check("the stream's last change: decided within a second after it (one more step)",
	new["rule.targetStreamAfter"] == 1, tostring(new["rule.targetStreamAfter"]))
Check("the time of day (night) at 4:00: one step at its next change, an hour on (3500-3600 s)",
	tonumber(new["rule.timeDue"]) and tonumber(new["rule.timeDue"]) >= 3500 and tonumber(new["rule.timeDue"]) <= 3600,
	tostring(new["rule.timeDue"]))
Check("set up: the Still trigger named and held by its Only if", tostring(new["held.still"]):find("ok false") ~= nil,
	tostring(new["held.still"]))
Check("a trigger of ours with no Only if: no steps (0)", new["held.none"] == 0, tostring(new["held.none"]))
Check("a trigger of ours held by its Only if (sitting): REST_STEP steps while it holds it (2-4 in 3 s)",
	type(new["held.unknown"]) == "number" and new["held.unknown"] >= 2 and new["held.unknown"] <= 4,
	tostring(new["held.unknown"]))
-- Rest timers that come early by GetTime (step 25).
for _, case in ipairs({ { "alone", "its timer the only one out" }, { "later", "an earlier rest's out, due long after" },
	{ "sooner", "an earlier rest's out, due before" } }) do
	local key = "early." .. case[1]
	Check(("a rest timer up to 40 ms early, %s: every known moment decided within 3 frames (new)"):format(case[2]),
		new[key .. ".met"] == 32, tostring(new[key]))
	-- (Asked again, not multiplied: its own and the earlier rests' out; each fires once and a frame at a
	-- time more while early, 40 ms: 3 frames.)
	Check(("a rest timer early, %s: no timers pile up (3 out, 5 fires at most)"):format(case[2]),
		new[key .. ".most"] <= 3 and new[key .. ".fires"] <= 5,
		("most out %s, fires %s"):format(tostring(new[key .. ".most"]), tostring(new[key .. ".fires"])))
end
Check("a known moment 130 s off: no decision before it, one at it (new)", new["early.longBefore"] == 0
	and new["early.longAt"] == 1, ("%s before, %s after"):format(tostring(new["early.longBefore"]),
	tostring(new["early.longAt"])))
Check("no errors caught in either run (an error stops Cinematic for the session)", #old.errors == 0
	and #new.errors == 0, ("old %d, new %d"):format(#old.errors, #new.errors))
print(fails == 0 and "ALL PASS" or ("FAILED: %d"):format(fails))
-- luacheck: pop
