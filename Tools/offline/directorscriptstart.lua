-- The camera director told as a camera script starts (Camera/CameraScripts.lua's Start), offline, Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/directorscriptstart.lua [forever|retail] < /dev/null
-- The user's log, 2026-12-28 17:01:51: an NPC talked nearby, the Chat camera turned and zoomed in, and the Shoulder Cam
-- slid them back to the middle only 4.25 s later. The director decides, the scripts' watcher starts the script after
-- that, and nothing told the director: resting with no timer, ns.activeCam stayed nil till something else woke it.
-- Checked, standing still, a line said by an NPC, on a clock with real timers, the real director and watcher (either
-- one's frame first): the camera playing is known within 2 frames of its start, the Shoulder Cam pauses with it, one
-- decision more and its pace as before, the director rests again, and the log names who's talking and each turn after
-- them. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local FPS = 60
local DT = 1 / FPS
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

-- (old: the start's wake left out, as before the fix. Then any other wake, as in the user's log.)
local function Case(order, key, old)
	local clock, timers, seq = 1000, {}, 0
	local function Install()
		GetTime = function() return clock end
		debugstack = function() return "" end
		IsMouselooking = function() return false end
		IsMouseButtonDown = function() return false end
		UnitAffectingCombat = function() return false end
		InCombatLockdown = function() return false end
		UnitOnTaxi = function() return false end
		IsMounted = function() return false end
		IsIndoors = function() return false end
		UnitIsDead = function() return false end
		UnitIsDeadOrGhost = function() return false end
		UnitIsUnit = function() return false end
		UnitName = function() return nil end
		GetCameraZoom = function() return 6 end
		local function Timer(delay, fn, every)
			seq = seq + 1
			local t = { at = clock + math.max(delay or 0, 0), fn = fn, every = every, seq = seq }
			function t.Cancel(self) self.cancelled = true end
			function t.IsCancelled(self) return self.cancelled == true end
			timers[#timers + 1] = t
			return t
		end
		C_Timer = {
			After = function(delay, fn) Timer(delay, fn) end,
			NewTimer = function(delay, fn) return Timer(delay, fn) end,
			NewTicker = function(every, fn) return Timer(every, fn, every) end,
		}
	end
	local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", Install)
	local watcher = ns.cameraScriptWatcher
	local frames = order == "director first" and { ns.directorFrame, ns.orbitFrame, watcher }
		or { watcher, ns.directorFrame, ns.orbitFrame }
	local function Tick()
		clock = clock + DT
		local due = {}
		for i = #timers, 1, -1 do
			local t = timers[i]
			if t.cancelled then table.remove(timers, i)
			elseif t.at <= clock + 1e-9 then due[#due + 1] = t end
		end
		table.sort(due, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.seq < b.seq end)
		for _, t in ipairs(due) do
			if not t.cancelled then
				pcall(t.fn, t)
				if t.every and not t.cancelled then t.at = t.at + t.every else t.cancelled = true end
			end
		end
		for i = 1, 3 do
			local frame = frames[i]
			local run = frame and frame:IsShown() and frame:GetScript("OnUpdate")
			if run then run(frame, DT) end
		end
	end
	local function Run(seconds) for _ = 1, math.floor(seconds * FPS + 0.5) do Tick() end end

	local db = ns.db
	db.enabled, db.cameraModes, db.cameraScenes = true, true, true
	db.shoulderCam, db.shoulderCamAlways, db.shoulderCamAllowChat = true, true, false
	db.idleOrbitDelay = 600 -- (no AFK camera of its own in here)
	-- (Only the chat rows on, wherever you are; the game draws a bubble for each line at once.)
	local setting = ns.TriggerSetting
	ns.TriggerSetting = function(trigger, what, ...)
		if what == "camera" then return trigger == key and "script:chat" or "none" end
		return setting(trigger, what, ...)
	end
	for _, name in ipairs({ "ActiveEvent", "CustomKeyScene", "CustomInteractScene", "CustomTravelScene", "SkyridingNow",
		"OnTaxi", "DeathCinematicWanted", "IsRPWalking", "IsAutoRunning", "QuestTalkNow" }) do
		ns[name] = function() return nil end
	end
	ns.WhenBubble = function(_, fn) fn(true) end
	local logged = {}
	local log = ns.Log
	ns.Log = function(category, text) logged[#logged + 1] = tostring(text) return log(category, text) end

	if old then
		local wakeDirector = ns.WakeDirector
		ns.WakeDirector = function(why) if why ~= "a camera script started" then return wakeDirector(why) end end
	end

	wow.Fire("PLAYER_ENTERING_WORLD")
	ns.playerMoving = false
	if ns.BumpSettings then ns.BumpSettings() end
	ns.DirectorSettingsChanged()
	ns.SetDirectorRunning(true)
	ns.SyncFeatureLoops()
	Run(8)
	local what = client .. ", " .. key .. ", " .. order .. ": "
	Check(ns.DirectorResting() and ns.PlayingCameraScript() == nil and ns.activeCam == nil,
		what .. "at rest first, no camera playing")

	if key == "Chat" then wow.Fire("GOSSIP_SHOW") wow.Fire("GOSSIP_CLOSED") Run(1) end
	Check(ns.GetShoulderCamDebug().paused == "no", what .. "the Shoulder Cam on before it ("
		.. tostring(ns.GetShoulderCamDebug().paused) .. ")")
	local shoulderWoken, shoulderWake = 0, ns.ShoulderRestWake
	ns.ShoulderRestWake = function() shoulderWoken = shoulderWoken + 1 return shoulderWake() end
	local decides = ns.directorStats.decides
	wow.Fire("CHAT_MSG_MONSTER_SAY", "Fresh bread, still warm!", "Test Baker")
	local startedIn, seenIn = nil, nil
	for i = 1, 6 * FPS do
		Tick()
		if not startedIn and ns.PlayingCameraScript() ~= nil then startedIn = i end
		if startedIn and not seenIn and ns.activeCam == "chatcam" then seenIn = i break end
	end
	if old then
		Check(startedIn ~= nil and seenIn == nil, what .. "without the wake: the camera plays, not noticed in 6 s")
		ns.WakeDirector("something else")
		Run(0.1)
		Check(ns.activeCam == "chatcam", what .. "without the wake: noticed only as something else wakes it")
		local from = ns.directorStats.decides
		Run(2)
		ns.SetDirectorRunning(false)
		return ns.directorStats.decides - from
	end
	Check(startedIn ~= nil, what .. "the line starts the Chat camera (frame " .. tostring(startedIn) .. ")")
	Check(seenIn ~= nil and seenIn - startedIn <= 2, what .. "the director knows within 2 frames ("
		.. (seenIn and ("%d frames, %.2f s"):format(seenIn - startedIn, (seenIn - startedIn) * DT) or "not in 6 s") .. ")")
	local rest = ns.directorStats.decides
	Check(rest - decides <= 3, what .. "one decision for the line, one for the start (" .. (rest - decides) .. ")")
	Check(shoulderWoken == 1 and ns.GetShoulderCamDebug().paused == "chatcam", what
		.. ("the Shoulder Cam woken with it, and paused for it (woken %d, %s)"):format(shoulderWoken,
			tostring(ns.GetShoulderCamDebug().paused)))
	Run(0.1)
	local from = ns.directorStats.decides
	Run(2)
	local pace = ns.directorStats.decides - from
	local named
	for _, text in ipairs(logged) do
		if text:find("camera mode: chat camera", 1, true) then named = text end
	end
	Check(named ~= nil and named:find("speaker Test Baker", 1, true) ~= nil, what .. "the log names who's talking ("
		.. tostring(named) .. ")")
	Check(ns.DirectorResting(), what .. "the director rests again, the camera still playing")
	-- (They walk off the framing for 2 s once it's in: the turn after them is one line as it starts, one as it ends.)
	local off = 0
	ns.ChatBubbleAngle = function() return off end
	Run(10)
	logged = {}
	off = 15
	Run(2)
	off = 0
	Run(4)
	local starts, ends = 0, 0
	for _, text in ipairs(logged) do
		if text:find("Test Baker's off the framing, turning after them", 1, true) then starts = starts + 1 end
		if text:find("kept up with them, [+-]%d+ degrees") then ends = ends + 1 end
	end
	Check(starts == 1 and ends == 1, what .. ("a turn after them is logged once each way (%d, %d)"):format(starts, ends))
	ns.SetDirectorRunning(false)
	return pace
end
for _, key in ipairs({ "ChatNearby", "Chat" }) do
	for _, order in ipairs({ "director first", "watcher first" }) do
		local before, now = Case(order, key, true), Case(order, key)
		Check(now <= before + 1, ("%s, %s, %s: the director's pace while it plays is as before (%d in 2 s, was %d)"):format(client,
			key, order, now, before))
	end
end
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
if failed > 0 then os.exit(1) end
-- luacheck: pop
