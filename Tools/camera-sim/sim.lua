-- Camera simulator (dev tool, offline): plays made-up moments (a Hearthstone
-- cast, /sit, a flight, your mouse on the camera mid-scene, a lost mouse
-- release, a loading screen...) through the addon's real camera code on
-- world.lua's stand-in, and checks each for what a player would call a camera
-- bug:
--   your speed settings not put back, the camera still turning after a scene,
--   a scene that never starts or starts over and over, our moves sent while
--   you hold the camera, a whip (a fast turn or zoom of ours), Lua errors.
--
--   python -I Tools/offline/run.py Tools/camera-sim/sim.lua [client] [scenario|all|fuzz] [seed] [count]
--
-- client: forever (default) or retail. Prints one line per scenario and the
-- failures; "-v" as scenario prints a scenario's log (sim.lua forever -v:sit).
-- luacheck: ignore 111 112 113 121 122
local client, which, seedArg, countArg = ...
client = client or "forever"
which = which or "all"
local verbose = which:match("^%-v:(.+)$")
if verbose then which = verbose end

local WORLD = "Tools/camera-sim/world.lua"
local results = {}

-- The globals as they were before the first world, put back before each: a
-- world left its own behind (settings, frames, hooks on the game's functions),
-- the next one was built on them, and each kept the last's 60 MB alive, past
-- run.py's 3 GB limit.
local globals = {}
for k, v in pairs(_G) do globals[k] = v end
local function CleanGlobals()
	setmetatable(_G, nil)
	local added = {}
	for k in pairs(_G) do
		if globals[k] == nil then added[#added + 1] = k end
	end
	for _, k in ipairs(added) do rawset(_G, k, nil) end
	for k, v in pairs(globals) do rawset(_G, k, v) end
	collectgarbage()
end

-- One run: a fresh world, the scenario, then nothing for a while and the checks.
local function Play(name, opts, body)
	CleanGlobals()
	local W = dofile(WORLD)(client, opts)
	local ns, cam, me = W.ns, W.cam, W.me
	ns.db.cameraModes = true
	-- (The stand-in is a fresh install, never in CineMode, and a fresh install
	-- holds the cameras to CineMode: every scene held back, none started.)
	ns.db.outsideCineCameras = true
	-- (The Tele camera is Teleport Vision's since 2026-12-24: its page off, as on a fresh install, no cast plays it.)
	ns.db.teleportVision = true
	ns.db.deathScreen = true -- (the Death camera is Death Vision's since 2026-12-25: its page's switch, off on a fresh install)
	ns.db.questCamNotDaily = false -- (the stand-in can't say what's a daily)
	if opts.settings then opts.settings(ns.db, ns) end
	if ns.CameraRowsChanged then ns.CameraRowsChanged() end
	local fails, notes = {}, {}
	local function Fail(text) fails[#fails + 1] = ("%.2f %s"):format(W.now - 1000, text) end
	local T = { W = W, ns = ns, cam = cam, me = me, Fail = Fail, notes = notes }
	-- Every frame: ours turning the view while you've held it a moment, and whips.
	local holdSince, lastZoom = nil, cam.zoom
	local stats = { fightFrames = 0, maxTurn = 0, maxZoomRate = 0, yourScrollAt = -math.huge }
	T.stats = stats
	W.AfterTick = function()
		local holding = W.Holding()
		if holding then holdSince = holdSince or W.now else holdSince = nil end
		local ourTurn = math.abs(W.OurTurn())
		local ourTilt = math.abs(cam.pitchRate * (tonumber(W.cvars.cameraPitchMoveSpeed) or 0))
		-- (Meant to: Follow Turns taking back what it flipped while you steer, B216. FlipCameraYaw alone, no move of a camera's.)
		local back = cam.yawRate == 0 and ourTilt == 0 and ns.FollowTurnsLost and select(5, ns.FollowTurnsLost())
		if holding and W.now - holdSince > 0.45 and (ourTurn > 0.01 or ourTilt > 0.01) and not back then
			stats.fightFrames = stats.fightFrames + 1
			if not stats.fightAt then stats.fightAt = W.now - 1000 end
		end
		if ourTurn > stats.maxTurn then stats.maxTurn, stats.maxTurnAt = ourTurn, W.now - 1000 end
		if ourTilt > (stats.maxTilt or 0) then stats.maxTilt, stats.maxTiltAt = ourTilt, W.now - 1000 end
		local zoomRate = math.abs(cam.zoom - lastZoom) / W.TICK
		if W.now - stats.yourScrollAt > 3 and zoomRate > stats.maxZoomRate then
			stats.maxZoomRate, stats.maxZoomAt = zoomRate, W.now - 1000
		end
		lastZoom = cam.zoom
	end
	-- (A loading screen's seconds went by in one go: not a zoom snap.)
	W.AfterLoading = function() lastZoom = cam.zoom end
	local scroll = W.Scroll
	W.Scroll = function(yards) stats.yourScrollAt = W.now return scroll(yards) end
	function T.Count(pattern)
		local n = 0
		for _, line in ipairs(W.log) do if line.text:find(pattern) then n = n + 1 end end
		return n
	end
	function T.Playing()
		local run = ns.PlayingCameraScript and ns.PlayingCameraScript()
		return run and (type(run) == "table" and (run.name or (run.script and run.script.name)) or tostring(run)) or nil
	end
	-- Runs until a script named like `pattern` plays (or secs pass): how long it took, or nil.
	function T.WaitFor(pattern, secs)
		local t0 = W.now
		local before = T.Count("camera script " .. pattern .. " started")
		while W.now - t0 < secs do
			W.Tick()
			if T.Count("camera script " .. pattern .. " started") > before then return W.now - t0 end
		end
		return nil
	end
	function T.Expect(cond, text) if not cond then Fail(text) end end
	-- A fault we know of and haven't fixed: shown as KNOWN, not failed. Once none of a scenario's shows up any more the
	-- scenario fails till they're made Expects, so a fix is pinned.
	local gaps, gapsAsked = {}, 0
	function T.Gap(cond, text)
		gapsAsked = gapsAsked + 1
		if not cond then gaps[#gaps + 1] = text end
	end

	W.Run(2)
	local startZoom = cam.zoom
	T.startZoom = startZoom
	local ok, err = pcall(body, T)
	if not ok then Fail("scenario error: " .. tostring(err)) end

	-- Everything let go, then quiet.
	if me.left then W.Let("left") end
	if me.right then W.Let("right") end
	for k in pairs(me.pad) do me.pad[k] = nil end
	cam.yourYawRate = 0
	if me.cast then W.CastEnd("stop") end
	if me.combat then W.Fight(false) end
	if me.afk then W.AFK(false) end
	if me.taxi then W.Taxi(false) end
	if me.dead or me.ghost then me.dead, me.ghost = false, false W.Fire("PLAYER_ALIVE") W.Fire("PLAYER_UNGHOST") end
	if not opts.keepStill then
		W.Move(true) W.Run(1.5) W.Move(false)
	end
	W.Run(opts.settle or 40)

	-- The checks.
	if not opts.noCvarCheck then
		for key, yours in pairs(W.YOURS) do
			if key:find("^camera") and key:find("Speed") and tonumber(W.cvars[key]) ~= tonumber(yours) then
				Fail(("your %s left at %s (yours %s)"):format(key, tostring(W.cvars[key]), yours))
			end
		end
	end
	if W.OurTurn() ~= 0 or cam.pitchRate ~= 0 then
		Fail(("the camera is still turning after it all (turn %s, tilt %s)"):format(cam.yawRate, cam.pitchRate))
	end
	if T.Playing() and not opts.playingAtEnd then Fail("a script is still playing: " .. tostring(T.Playing())) end
	local holder = ns.CameraHolder and ns.CameraHolder(nil)
	if holder and not opts.playingAtEnd then Fail("the camera lock is still held by " .. tostring(holder)) end
	if math.abs(cam.goal - cam.zoom) > 0.05 then Fail("a zoom is still under way at the end") end
	if not opts.zoomMoves and math.abs(cam.zoom - startZoom) > 0.75 then
		Fail(("zoom left at %.1f (started at %.1f)"):format(cam.zoom, startZoom))
	end
	if stats.fightFrames > 0 then
		Fail(("ours kept turning the view for %d frames while you held the camera (first at %.2f)"):format(
			stats.fightFrames, stats.fightAt))
	end
	if stats.maxTurn > (opts.maxTurn or 100) then
		Fail(("a whip: ours turned at %.0f deg/s (at %.2f)"):format(stats.maxTurn, stats.maxTurnAt))
	end
	if (stats.maxTilt or 0) > (opts.maxTilt or 60) then
		Fail(("a whip: ours tilted at %.0f deg/s (at %.2f)"):format(stats.maxTilt, stats.maxTiltAt))
	end
	if stats.maxZoomRate > (opts.maxZoomRate or 12) then
		Fail(("a zoom snap: %.0f yards/s with no scroll of yours (at %.2f)"):format(stats.maxZoomRate, stats.maxZoomAt))
	end
	local starts = T.Count("camera script .- started")
	if starts > (opts.maxStarts or 6) then Fail(("scripts started %d times"):format(starts)) end
	for _, line in ipairs(W.log) do
		if line.kind == "safety" then Fail("safety: " .. line.text) end
		if line.kind == "ERROR" and line.text:find("Camera") then Fail("error: " .. line.text:match("^[^\n]*")) end
	end
	for _, key in ipairs(W.errors) do
		if key:find("Camera") or key:find("Director") or key:find("QuestCam") or key:find("ChatCam")
			or key:find("Triggers") or key:find("Skyride") or key:find("ZoomGuard") or key:find("Core%.lua") then
			Fail(("Lua error x%d: %s"):format(W.errors[key].n, key))
		end
	end
	if gapsAsked > 0 and #gaps == 0 then Fail("its known gap is gone: make its T.Gap a T.Expect") end
	results[#results + 1] = { name = name, fails = fails, gaps = gaps, notes = notes, starts = starts, stats = stats }
	if verbose then
		for _, line in ipairs(W.log) do
			if line.kind ~= "manacost" and line.kind ~= "style" then
				print(("  %7.2f %s: %s"):format(line.t, line.kind, (line.text:gsub("\n.*", ""))))
			end
		end
		print(("  zoom %.2f yaw %.1f pitch %.1f; sends %d zoomSends %d; max turn %.0f tilt %.0f zoom %.1f"):format(
			cam.zoom, cam.yaw, cam.pitch, cam.sends, cam.zoomSends, stats.maxTurn, stats.maxTilt or 0, stats.maxZoomRate))
	end
	return fails
end

local HEARTH = 8690
local S = {}
local order = {}
local function Scenario(name, opts, body)
	if not body then opts, body = {}, opts end
	-- (The Tele camera's own way back is quick by design: half a second, teleZoomBackTime.)
	if name:find("hearth") then opts.maxTurn, opts.maxTilt, opts.maxZoomRate = opts.maxTurn or 400, 200, 60 end
	S[name] = { opts = opts, body = body }
	order[#order + 1] = name
end

-- A window the cameras wait for (the Escape menu).
local function Window(_, on)
	if on then GameMenuFrame:Show() else GameMenuFrame:Hide() end
end

Scenario("hearth", function(T)
	local W = T.W
	W.Cast(HEARTH, 10)
	local took = T.WaitFor("Tele camera", 3)
	T.Expect(took, "the Tele camera never started on a Hearthstone cast")
	T.notes[#T.notes + 1] = took and ("started %.2fs after the cast"):format(took)
	W.Run(10 - (took or 3))
	T.Expect(T.Count("Tele camera ended") == 0, "the Tele camera ended before the cast did")
	W.CastEnd("done")
	W.Loading()
end)

-- Whose cast plays the Tele camera (2026-12-24: Teleport Vision's page has it, not a scene): its two switches, a player
-- from before the page (through the update's own step), and the built-in profiles with cameras.
local function HearthWho(label, plays, settings)
	Scenario("hearth, " .. label, { settle = 5, settings = settings }, function(T)
		T.W.Cast(HEARTH, 10)
		local took = T.WaitFor("Tele camera", 3)
		T.Expect((took ~= nil) == plays, plays and "the Tele camera never started" or "the Tele camera played, though it's off")
		T.W.Run(1)
		T.W.CastEnd("stop")
	end)
end
HearthWho("Teleport Vision off: no camera", false, function(db) db.teleportVision = false end)
HearthWho("Teleport Vision's Camera off: no camera", false, function(db) db.teleportVisionCamera = false end)
HearthWho("a player from before, Teleport Vision off, keeps the camera", true, function(db, ns)
	db.teleportVision = false
	ns.TeleportPageFromScene(db, ns.DEFAULTS, true)
end)
HearthWho("a player from before with the scene off keeps it off", false, function(db, ns)
	db.sceneOffHearth, db.sceneOffTeleport = true, true
	ns.TeleportPageFromScene(db, ns.DEFAULTS, true)
end)
HearthWho("a player from before with a scene of their own keeps it", true, function(db, ns)
	db.teleportVision = false
	db.cameraRows["Hearth.always"] = true
	ns.TeleportPageFromScene(db, ns.DEFAULTS, true)
end)
for _, profile in ipairs({ "Balanced", "Cinema", "Shoulder Cam", "Subtle" }) do
	HearthWho("the " .. profile .. " profile", true, function(db, ns)
		local base = ns.RawProfileBase(profile)
		for _, key in ipairs({ "cameraModes", "cameraScenes", "visionsAll", "teleportVision", "teleportVisionCamera",
			"teleportVisionScene", "sceneOffHearth", "eventHearthCamera", "eventHearthMusic", "eventHearthCine" }) do
			db[key] = base[key]
		end
	end)
end

-- (Quick Cams' Spin, run qddcd: 11 sec for a 6 sec turn at some frame rates,
-- the last degrees crept in. Each of its zooms leaves a line in the log.)
for _, fps in ipairs({ 30, 90, 144 }) do
	-- (maxZoomRate: the stand-in lands an ask of 0.1 at once, 14 y/s for the one
	-- frame at 144 fps.)
	Scenario("quick turn ends on time, " .. fps .. " fps", { tick = 1 / fps, maxZoomRate = 16 }, function(T)
		local W, ns = T.W, T.ns
		local function S(kind, fields)
			local step = ns.NewCameraScriptStep(kind)
			for key, value in pairs(fields) do step[key] = value end
			return step
		end
		local start, yaw, zoom = W.now, T.cam.yaw, T.cam.zoom
		ns.PlayCameraScript({ id = "quick_spin", name = "Spin", quick = true,
			steps = { S("together", { steps = {
				S("rotate", { deg = 360, secs = 6, way = "left", speedUp = "short", slowDown = "short" }),
				S("zoom", { of = "yards", to = zoom + 6, secs = 2, past = "yes" }) } }) },
			ending = { S("putback", { secs = 2, zoom = "yes" }) },
			rules = { camera = "stop", fight = "stop", walk = "ignore", zoom = "stop", ends = "stop" } })
		local round
		while ns.PlayingCameraScript() and W.now - start < 30 do
			W.Tick()
			if not round and math.abs(T.cam.yaw - yaw) > 359 then round = W.now - start end
		end
		local took, turned = W.now - start, T.cam.yaw - yaw
		T.Expect(round and round < 7.5, ("a 6 sec turn was round after %s sec"):format(tostring(round)))
		T.Expect(math.abs(math.abs(turned) - 360) < 3, ("turned %.1f, not back where it began"):format(turned))
		T.Expect(T.Count("quick zoom after") == 2,
			("%d zoom lines in the log, not 2"):format(T.Count("quick zoom after")))
		T.notes[#T.notes + 1] = ("round after %.1f sec, ended after %.1f"):format(round or 0, took)
	end)
end

-- (Craft Vision's swing to the front, Dev/CraftVision.lua FrontScript: round in 1.4 sec, in to 4.2 yards, a slow
-- sway, then its When it ends puts the turn and the zoom back over 1.4 sec. maxTurn: a quick turn is meant to be
-- quick, as the quick cams' 220; maxZoomRate: the stand-in's frame-sized zoom steps.)
for _, fps in ipairs({ 30, 144 }) do
	Scenario("craft camera swings to the front and back, " .. fps .. " fps", { tick = 1 / fps, maxTurn = 260, maxZoomRate = 18 }, function(T)
		local W, ns = T.W, T.ns
		local function S(kind, fields)
			local step = ns.NewCameraScriptStep(kind)
			for key, value in pairs(fields) do step[key] = value end
			return step
		end
		local start, yaw, zoom = W.now, T.cam.yaw, T.cam.zoom
		local ok = ns.PlayCameraScript(ns.CleanCameraScript({ id = "craftfront", name = "Craft camera",
			steps = { S("together", { steps = { S("rotate", { deg = 180, secs = 1.4, way = "left", speedUp = "long", slowDown = "long" }),
				S("tilt", { deg = 8, secs = 1.4 }), S("zoom", { to = 4.2, secs = 1.5 }) } }),
				S("repeat", { times = 0, steps = { S("sway", { arc = 5, min = 3, secs = 5, drift = 0, pause = 0 }) } }) },
			ending = { S("putback", { secs = 1.4 }) },
			rules = { camera = "stop", fight = "putback", walk = "putback", zoom = "ignore", ends = "putback",
				cast = "ignore", window = "ignore", closed = "ignore", done = "hold" } }, "craftfront"))
		T.Expect(ok, "the craft camera did not start")
		while W.now - start < 4 do W.Tick() end
		local round = math.abs(T.cam.yaw - yaw)
		T.Expect(round > 170 and round < 190, ("%.0f degrees round after 4 sec, not about 180"):format(round))
		if zoom > 4.7 then
			T.Expect(math.abs(T.cam.zoom - 4.2) < 0.4, ("%.1f yards after 4 sec, not 4.2"):format(T.cam.zoom))
		end
		while W.now - start < 7 do W.Tick() end
		ns.EndCameraScript()
		local back = W.now
		while ns.PlayingCameraScript() and W.now - back < 10 do W.Tick() end
		T.Expect(W.now - back < 3, ("the way back took %.1f sec"):format(W.now - back))
		local off = math.abs((T.cam.yaw - yaw + 180) % 360 - 180)
		T.Expect(off < 4, ("%.1f degrees off where it began"):format(off))
		if zoom > 4.7 then
			T.Expect(math.abs(T.cam.zoom - zoom) < 0.5, ("zoom %.1f, began at %.1f"):format(T.cam.zoom, zoom))
		end
		T.notes[#T.notes + 1] = ("round %.0f at 4 sec, back after %.1f"):format(round, W.now - back)
	end)
end

-- (The user, 2026-12-21: "it should always be moving". A cam's hold drifts on
-- from its turn; only the turn back may pause it, for the game's gap.)
for _, fps in ipairs({ 30, 144 }) do
	-- (maxTurn: a quick cam's 180 in 2 sec is meant to be quick.)
	Scenario("quick cam never stops till it turns back, " .. fps .. " fps", { tick = 1 / fps, maxTurn = 220 }, function(T)
		local W, ns = T.W, T.ns
		local function S(kind, fields)
			local step = ns.NewCameraScriptStep(kind)
			for key, value in pairs(fields) do step[key] = value end
			return step
		end
		local start, first = W.now, T.cam.yaw
		ns.PlayCameraScript({ id = "quick_back", name = "Look back", quick = true,
			steps = { S("rotate", { deg = 180, secs = 2, way = "left", speedUp = "short", slowDown = "short" }),
				S("rotate", { deg = ns.QUICK_DRIFT * 3, secs = 3, way = "left", speedUp = "none", slowDown = "none" }) },
			ending = { S("putback", { secs = 2, zoom = "no" }) },
			rules = { camera = "stop", fight = "stop", walk = "ignore", zoom = "stop", ends = "stop" } })
		local yaw, began, still, longest, furthest = first, false, 0, 0, 0
		while ns.PlayingCameraScript() and W.now - start < 30 do
			W.Tick()
			local by = T.cam.yaw - yaw
			yaw = T.cam.yaw
			began = began or math.abs(yaw - first) > 2 -- (past its start's creep)
			furthest = math.max(furthest, math.abs(yaw - first))
			-- (Till it is as far round as it goes: what follows is the way back.)
			if began and math.abs(yaw - first) >= furthest - 0.01 and W.now - start < 4.5 then
				still = math.abs(by) < 0.5 / fps and still + 1 / fps or 0
				longest = math.max(longest, still)
			end
		end
		T.Expect(longest < 0.15, ("stood still %.2f sec in its turn or hold"):format(longest))
		T.Expect(furthest > 186 and furthest < 193, ("went %.1f round, not 180 and a drift"):format(furthest))
		T.Expect(math.abs(T.cam.yaw - first) < 3, ("back at %.1f, not where it began"):format(T.cam.yaw - first))
	end)
end

-- (The user, 2026-12-21: "a weird pause towards the end" of Spin, and others
-- not smooth: it stopped, waited the gap, then crept a few degrees.)
for _, fps in ipairs({ 30, 144 }) do
	for _, cam in ipairs({ { name = "Spin", deg = 360 }, { name = "Spin a touch long", deg = 363 },
		{ name = "Hero shot", deg = 360, zoom = true } }) do
		Scenario(cam.name .. " ends without a pause, " .. fps .. " fps", { tick = 1 / fps, maxTurn = 220, maxZoomRate = 16 }, function(T)
			local W, ns = T.W, T.ns
			local function S(kind, fields)
				local step = ns.NewCameraScriptStep(kind)
				for key, value in pairs(fields) do step[key] = value end
				return step
			end
			local start, first, zoom = W.now, T.cam.yaw, T.cam.zoom
			local turn = S("rotate", { deg = cam.deg, secs = 4, way = "left", speedUp = "short", slowDown = "short" })
			ns.PlayCameraScript({ id = "quick_spin", name = "Spin", quick = true,
				steps = cam.zoom and { S("together", { steps = { turn,
					S("zoom", { of = "yards", to = zoom + 4, secs = 3, past = "yes" }) } }) } or { turn },
				ending = { S("putback", { secs = 1, zoom = cam.zoom and "yes" or "no" }) },
				rules = { camera = "stop", fight = "stop", walk = "ignore", zoom = "stop", ends = "stop" } })
			local yaw, z, still, longest, stopped = first, zoom, 0, 0, nil
			while ns.PlayingCameraScript() and W.now - start < 30 do
				W.Tick()
				local moving = math.abs(T.cam.yaw - yaw) > 0.5 / fps or math.abs(T.cam.zoom - z) > 0.2 / fps
				yaw, z = T.cam.yaw, T.cam.zoom
				if math.abs(yaw - first) > 2 then
					still = not moving and still + 1 / fps or 0
					if moving then longest, stopped = math.max(longest, stopped or 0), nil
					else stopped = still end
				end
			end
			-- (After a zoom back the script reads the zoom settled before it ends:
			-- nothing left to move by then.)
			-- (0.2: a zoom easing off from nothing reads still for a few frames.)
			T.Expect(longest < 0.2, ("stood still %.2f sec and moved again"):format(longest))
			T.Expect(cam.zoom or (stopped or 0) < 0.45, ("still %.2f sec before it ended"):format(stopped or 0))
			T.Expect(math.abs(T.cam.zoom - zoom) < 0.5, ("zoom left at %.1f, not %.1f"):format(T.cam.zoom, zoom))
		end)
	end
end

-- Every quick cam as Camera/QuickCams.lua builds it (the copies above are not
-- it: Hero shot's stopped turning and then zoomed back standing still, and they
-- passed). Each axis's moving spells are noted: sim.lua forever real
for _, fps in ipairs({ 30, 144 }) do
	for _, id in ipairs({ "spin", "back", "out", "flyby", "hero", "reveal", "side", "portrait" }) do
		-- (maxTurn: their quickest way back, 180 in 1 sec, is meant.)
		Scenario("real " .. id .. ", " .. fps .. " fps", { tick = 1 / fps, maxTurn = 420, maxZoomRate = 60 }, function(T)
			local W, ns = T.W, T.ns
			ns.db.quickCams = true
			local start, last = W.now, { T.cam.yaw, T.cam.pitch, T.cam.zoom }
			local least = { 0.5, 0.3, 0.2 } -- (deg/s, deg/s, yards/s: under it, still)
			local spells = { {}, {}, {} }
			ns.QuickCam(id, true, true)
			local mark, marked = start, T.cam.yaw
			while ns.PlayingCameraScript() and W.now - start < 40 do
				W.Tick()
				local now, at = { T.cam.yaw, T.cam.pitch, T.cam.zoom }, W.now - start
				if verbose and W.now - mark >= 0.25 then
					print(("  at %5.2f: %6.1f deg/s, %.1f deg round, zoom %.2f, tilt %.1f"):format(at,
						(now[1] - marked) / (W.now - mark), now[1], now[3], now[2]))
					mark, marked = W.now, now[1]
				end
				for axis = 1, 3 do
					if math.abs(now[axis] - last[axis]) > least[axis] / fps then
						local list = spells[axis]
						local spell = list[#list]
						if spell and at - spell[2] < 0.1 then spell[2] = at else list[#list + 1] = { at, at } end
					end
				end
				last = now
			end
			local said = {}
			for axis, name in ipairs({ "turn", "tilt", "zoom" }) do
				local parts = {}
				for _, spell in ipairs(spells[axis]) do parts[#parts + 1] = ("%.1f-%.1f"):format(spell[1], spell[2]) end
				said[#said + 1] = name .. " " .. (#parts > 0 and table.concat(parts, " ") or "none")
			end
			T.notes[#T.notes + 1] = table.concat(said, "; ") .. ("; over %.1f"):format(W.now - start)
			-- (A full circle: one spell of turning, on time; Hero's pull-back inside it.)
			local secs = id == "spin" and ns.db.quickSpinTime or id == "hero" and ns.db.quickHeroOrbit
			if secs then
				local turn, zoom = spells[1], spells[3]
				T.Expect(#turn == 1 and turn[1][2] < secs + 0.5,
					("the circle of %s sec: %s"):format(tostring(secs), said[1]))
				T.Expect(id ~= "hero" or zoom[#zoom][2] < turn[#turn][2] + 0.8,
					("still zooming after the circle: %s"):format(said[3]))
			end
		end)
	end
end

-- (The user, 2026-12-21: "why is there a pause after the first zoom for
-- reveal?" From close by it zoomed to 8 alone, settled, then began to turn.)
for _, fps in ipairs({ 30, 144 }) do
	Scenario("Reveal from close by turns from the start, " .. fps .. " fps",
		{ tick = 1 / fps, maxTurn = 420, maxZoomRate = 60, zoomMoves = true }, function(T)
		local W, ns = T.W, T.ns
		ns.db.quickCams = true
		T.cam.zoom, T.cam.goal = 4, 4
		W.AfterLoading() -- (put there, not zoomed: no snap)
		local start, first, turned = W.now, T.cam.yaw, nil
		ns.QuickCam("reveal", true, true)
		while ns.PlayingCameraScript() and W.now - start < 40 do
			W.Tick()
			if not turned and math.abs(T.cam.yaw - first) > 1 then turned = W.now - start end
		end
		T.Expect(turned and turned < 0.6, ("turning only after %.2f sec"):format(turned or -1))
		T.Expect(math.abs(T.cam.zoom - 4) < 0.5, ("zoom left at %.1f, not 4"):format(T.cam.zoom))
	end)
end

-- (The user, 2026-12-21: "sometimes zoom out returns all the way in". Their
-- log 14:52:42: the way back fell behind, crept, and the camera ran on into
-- first person once the zoom was let go. The game's zoom here: behind on the
-- way back, and one frame in eight it doesn't move.)
for _, fps in ipairs({ 30, 100, 144, 300 }) do
	Scenario("Zoom out never comes back closer than it began, ".. fps .. " fps",
		-- (Zoom rate: the sim lands an ask of 0.1 at once, 30 y/s at 300 fps.)
		{ tick = 1 / fps, maxTurn = 420, maxZoomRate = 100, zoomMoves = true }, function(T)
		local W, ns = T.W, T.ns
		ns.db.quickCams = true
		ns.SmoothZoomOn = function() return true end
		local move, frame = W.MoveCamera, 0
		W.MoveCamera = function(dt)
			frame = frame + 1
			local zoom = T.cam.zoom
			move(dt)
			local back = T.cam.goal < T.cam.zoom
			if frame % 8 == 0 then T.cam.zoom = zoom
			elseif back then T.cam.zoom = math.max(T.cam.zoom, zoom - 12 * dt) end
		end
		T.cam.zoom, T.cam.goal = 6, 6
		W.AfterLoading()
		local start, least = W.now, 6
		ns.QuickCam("out", true, true)
		while W.now - start < 30 do
			W.Tick()
			if not ns.PlayingCameraScript() or T.cam.zoom < 7 then least = math.min(least, T.cam.zoom) end
		end
		W.MoveCamera = move
		T.Expect(least > 4.9 and math.abs(T.cam.zoom - 6) < 1.1, -- (a yard: what's asked again in all)
			("came in to %.2f and ended at %.2f, from 6"):format(least, T.cam.zoom))
	end)
end

-- (And whatever left the game with zoom still to run: asked back out.)
Scenario("Zoom out run on past its start is asked back out",
	{ maxTurn = 420, maxZoomRate = 60, zoomMoves = true }, function(T)
	local W, ns = T.W, T.ns
	ns.db.quickCams = true
	T.cam.zoom, T.cam.goal = 6, 6
	W.AfterLoading()
	local start, ran = W.now, false
	ns.QuickCam("out", true, true)
	while W.now - start < 30 do
		W.Tick()
		if not ran and not ns.PlayingCameraScript() then
			T.cam.goal, ran = 1, true -- (the zoom left in the game)
		end
	end
	T.Expect(ran and math.abs(T.cam.zoom - 6) < 0.5, ("ended at %.2f, from 6"):format(T.cam.zoom))
end)

-- A quick cam you adjust the view out of is over, and nothing puts the zoom
-- back: not as you walk off, not the next cam (user: "i adjusted something
-- just to have the auto cam move").
do
	local function Adjusted(name, adjust)
		Scenario("quick out, " .. name, { maxTurn = 420, maxZoomRate = 60, zoomMoves = true }, function(T)
			local W, ns = T.W, T.ns
			ns.db.quickCams = true
			ns.QuickCam("out", true, true)
			W.Run(1.5)
			T.Expect(math.abs(T.cam.zoom - T.startZoom) > 3, "it hadn't zoomed out yet: " .. T.cam.zoom)
			adjust(T, W, ns)
			W.Run(1.5)
			T.Expect(not T.Playing(), "still playing: " .. tostring(T.Playing()))
			-- (A scroll taken at the cam's crawl glides on for a few seconds.)
			W.Run(7)
			local yours = T.cam.zoom
			W.Move(true) W.Run(6) W.Move(false) W.Run(20)
			T.Expect(math.abs(T.cam.zoom - yours) < 0.5,
				("walking off moved your zoom: %.1f to %.1f"):format(yours, T.cam.zoom))
			ns.QuickCam("out", true, true)
			W.Run(20)
			T.Expect(math.abs(T.cam.zoom - yours) < 0.75,
				("the next cam ended at %.1f, not where you were (%.1f)"):format(T.cam.zoom, yours))
		end)
	end
	Adjusted("a short drag", function(_, W) W.Press("left", 60) W.Run(0.25) W.Let("left") end)
	Adjusted("a short right drag", function(_, W) W.Press("right", 60) W.Run(0.25) W.Let("right") end)
	Adjusted("you scroll", function(_, W) W.Scroll(-4) end)
	-- (In game, run qdde6: a drag as the way back zoomed in ran on to first
	-- person.)
	for _, after in ipairs({ 0.2, 0.5, 1.0, 1.5 }) do
		Scenario(("quick out, a drag %.1f s into its way back"):format(after),
			{ maxTurn = 420, maxZoomRate = 60, zoomMoves = true }, function(T)
			local W, ns = T.W, T.ns
			ns.db.quickCams = true
			ns.QuickCam("out", true, true)
			W.Run(2.5)
			ns.EndCameraScript()
			W.Run(after)
			local at = T.cam.zoom
			W.Press("left", 60) W.Run(0.25) W.Let("left")
			W.Run(8)
			T.Expect(T.cam.zoom >= T.startZoom - 0.75 and math.abs(T.cam.zoom - at) < 6,
				("the zoom ran on: %.1f at the drag, %.1f after (started %.1f)"):format(at, T.cam.zoom, T.startZoom))
		end)
	end
	Adjusted("you scroll on its way back", function(T, W)
		W.Run(20)
		T.Expect(not T.Playing(), "not over after 20 s")
		T.ns.QuickCam("out", true, true)
		W.Run(1.5)
		T.ns.EndCameraScript()
		W.Run(0.2)
		W.Scroll(-4)
	end)
	Scenario("quick out, a quick click on something", { maxTurn = 420, maxZoomRate = 60 }, function(T)
		local W, ns = T.W, T.ns
		ns.db.quickCams = true
		ns.QuickCam("out", true, true)
		W.Run(0.5)
		W.Press("left") W.Run(0.1) W.Let("left")
		W.Run(0.3)
		T.Expect(T.Playing(), "a 0.1 s click ended it")
		W.Run(30)
	end)
end

-- (As in game: the loading screen comes up 0.7 s after the cast, just as the
-- way back's turn and tilt set off, and stays up 5 s with no frames run.)
Scenario("hearth, the loading screen comes up as the way back begins", function(T)
	local W = T.W
	local yaw, pitch = T.cam.yaw, T.cam.pitch
	W.Cast(HEARTH, 10)
	local took = T.WaitFor("Tele camera", 3)
	T.Expect(took, "the Tele camera never started on a Hearthstone cast")
	W.Run(10 - (took or 3))
	W.CastEnd("done")
	for _ = 1, 40 do -- (up to 2 s: until its way back's tilt is going)
		if T.cam.pitchRate ~= 0 then break end
		W.Tick()
	end
	T.Expect(T.cam.pitchRate ~= 0, "the way back's tilt never set off")
	W.Loading(5)
	T.Expect(T.cam.yawRate == 0 and T.cam.pitchRate == 0,
		("the camera was left turning through the loading screen (turn %s, tilt %s)"):format(T.cam.yawRate, T.cam.pitchRate))
	W.Run(5)
	T.Expect(math.abs(T.cam.pitch - pitch) < 3,
		("the camera was left tilted %.0f after the loading screen"):format(T.cam.pitch - pitch))
	T.notes[#T.notes + 1] = ("turn left at %.0f, tilt at %.0f"):format(T.cam.yaw - yaw, T.cam.pitch - pitch)
end)

-- (As in the game's log, 2026-11-12, a Teleport on Forever: the cast ends and
-- the loading screen comes up before a frame has run, then frames do run under
-- it for 4.5 s. The way back waited for nothing: it turned and zoomed mid-load.)
Scenario("hearth, frames run under the loading screen", function(T)
	local W = T.W
	local yaw, pitch = T.cam.yaw, T.cam.pitch
	W.Cast(HEARTH, 10)
	local took = T.WaitFor("Tele camera", 3)
	T.Expect(took, "the Tele camera never started")
	W.Run(10 - (took or 3))
	W.CastEnd("done")
	W.Fire("LOADING_SCREEN_ENABLED")
	W.Fire("PLAYER_LEAVING_WORLD")
	local moved = false
	for _ = 1, 90 do -- (4.5 s of frames)
		W.Tick()
		if T.cam.yawRate ~= 0 or T.cam.pitchRate ~= 0 then moved = true end
	end
	T.Expect(not moved, "the camera turned or tilted under the loading screen")
	W.Fire("PLAYER_ENTERING_WORLD", false, false)
	W.Fire("LOADING_SCREEN_DISABLED")
	W.Run(5)
	T.Expect(math.abs(T.cam.pitch - pitch) < 3,
		("the camera was left tilted %.0f after the loading screen"):format(T.cam.pitch - pitch))
	T.notes[#T.notes + 1] = ("turn left at %.0f, tilt at %.0f"):format(T.cam.yaw - yaw, T.cam.pitch - pitch)
end)

Scenario("hearth, gamepad + ConsolePort (mouselook reported for the cast)", { consolePort = true }, function(T)
	local W = T.W
	W.Pad(true)
	W.Run(1)
	W.Cast(HEARTH, 10)
	local took = T.WaitFor("Tele camera", 3)
	T.Expect(took, "the Tele camera never started (gamepad cast)")
	W.Run(6)
	T.Expect(T.Count("Tele camera ended") == 0, "the Tele camera ended mid-cast (gamepad): " .. tostring(T.Playing()))
	W.Run(1)
	W.CastEnd("done")
	W.Loading()
end)

Scenario("hearth, gamepad right stick mid-cast", { consolePort = true }, function(T)
	local W = T.W
	W.Pad(true)
	W.Cast(HEARTH, 10)
	T.Expect(T.WaitFor("Tele camera", 3), "the Tele camera never started (gamepad cast)")
	W.Run(2)
	W.Stick("LEFT", true)
	W.Run(2)
	T.Expect(T.Count("Tele camera ended") > 0, "the right stick didn't take the camera from the Tele camera")
	W.Stick("LEFT", false)
	W.Run(3)
	W.CastEnd("done")
end)

Scenario("hearth cancelled by walking", function(T)
	local W = T.W
	W.Cast(HEARTH, 10)
	T.Expect(T.WaitFor("Tele camera", 3), "the Tele camera never started")
	W.Run(3)
	W.Move(true)
	W.CastEnd("stop")
	W.Run(2)
	W.Move(false)
end)

Scenario("hearth, you drag the camera mid-cast", function(T)
	local W = T.W
	W.Cast(HEARTH, 10)
	T.Expect(T.WaitFor("Tele camera", 3), "the Tele camera never started")
	W.Run(2)
	W.Press("left", 40)
	W.Run(2)
	W.Let("left")
	W.Run(5)
	T.Expect(T.Count("Tele camera started") == 1, "the Tele camera started again after you took the camera")
	W.CastEnd("done")
end)

Scenario("hearth, a quick click on the world mid-cast", function(T)
	local W = T.W
	W.Cast(HEARTH, 10)
	T.Expect(T.WaitFor("Tele camera", 3), "the Tele camera never started")
	W.Run(2)
	W.Press("left", 0)
	W.Run(0.06)
	W.Let("left")
	W.Run(6)
	T.Expect(T.Count("Tele camera ended") == 0, "a quick click on the world ended the Tele camera")
	W.CastEnd("done")
end)

Scenario("hearth, a fight starts mid-cast", function(T)
	local W = T.W
	W.Cast(HEARTH, 10)
	T.Expect(T.WaitFor("Tele camera", 3), "the Tele camera never started")
	W.Run(3)
	W.Fight(true)
	W.CastEnd("stop")
	W.Run(6)
	W.Fight(false)
end)

Scenario("hearth while sitting (one scene taking over from another)", function(T)
	local W = T.W
	W.Emote("SIT")
	T.Expect(T.WaitFor("Vista camera", 3), "the Vista camera never started on /sit")
	W.Run(8)
	W.Cast(HEARTH, 10)
	local took = T.WaitFor("Tele camera", 10)
	T.Expect(took, "the Tele camera never took over from the Vista camera")
	if took then
		T.notes[#T.notes + 1] = ("Tele started %.1fs into a 10s cast"):format(took)
		T.Expect(took <= 2.5, ("the Tele camera started %.1fs into the 10s cast: it waits for the other scene's When it ends"):format(took))
	end
	W.Run(10 - (took or 10))
	W.CastEnd("done")
	W.Loading()
end)

Scenario("sit, then walk off", function(T)
	local W = T.W
	W.Emote("SIT")
	local took = T.WaitFor("Vista camera", 3)
	T.Expect(took, "the Vista camera never started on /sit")
	W.Run(20)
	T.Expect(T.Count("Vista camera ended") == 0, "the Vista camera ended while you sat")
end)

Scenario("sit, drag the camera, let go", function(T)
	local W = T.W
	W.Emote("SIT")
	T.Expect(T.WaitFor("Vista camera", 3), "the Vista camera never started")
	W.Run(6)
	W.Press("left", 50)
	W.Run(3)
	W.Let("left")
	W.Run(12)
	T.Expect(T.Count("Vista camera started") == 1, "the Vista camera started over after your drag (rule: Pause)")
end)

Scenario("sit, right-drag (mouselook), let go", function(T)
	local W = T.W
	W.Emote("SIT")
	T.Expect(T.WaitFor("Vista camera", 3), "the Vista camera never started")
	W.Run(6)
	W.Press("right", 50)
	W.Run(3)
	W.Let("right")
	W.Run(12)
end)

Scenario("sit, you scroll in mid-scene", { zoomMoves = true }, function(T)
	local W = T.W
	W.Emote("SIT")
	T.Expect(T.WaitFor("Vista camera", 3), "the Vista camera never started")
	W.Run(8)
	W.Scroll(-4)
	W.Run(10)
	local zoomAfter = T.cam.zoom
	T.after = function() end
	T.notes[#T.notes + 1] = ("zoom %.1f after your scroll, started %.1f"):format(zoomAfter, T.startZoom)
end)

Scenario("mouse release lost (alt-tab), then /sit", function(T)
	local W = T.W
	W.Press("left", 0)
	W.Run(0.3)
	W.Let("left", true) -- the game never sends the Stop
	W.Run(5)
	W.Emote("SIT")
	local took = T.WaitFor("Vista camera", 6)
	T.Expect(took, "no scene starts after a lost mouse release: the press is still counted as held")
end)

Scenario("mouse release lost during a loading screen, then hearth", function(T)
	local W = T.W
	W.Press("right", 0)
	W.Run(0.2)
	W.Let("right", true)
	W.Loading()
	W.Run(3)
	W.Cast(HEARTH, 10)
	T.Expect(T.WaitFor("Tele camera", 3), "no Tele camera after a release lost in a loading screen")
	W.Run(5)
	W.CastEnd("done")
end)

Scenario("mouse release lost mid-scene", function(T)
	local W = T.W
	W.Emote("SIT")
	T.Expect(T.WaitFor("Vista camera", 3), "the Vista camera never started")
	W.Run(5)
	W.Press("left", 30)
	W.Run(1)
	W.Let("left", true)
	W.Run(20)
	local paused = T.ns.CameraScriptState and T.ns.CameraScriptState()
	T.Expect(T.stats.maxTurnAt and T.stats.maxTurnAt > 9 or T.cam.sends > 0 and T.cam.starts[#T.cam.starts].t - 1000 > 12,
		"the scene never carried on after a lost mouse release mid-scene")
	local _ = paused
end)

Scenario("afk, then move", function(T)
	local W = T.W
	W.AFK(true)
	T.Expect(T.WaitFor("AFK camera", 3), "the AFK camera never started")
	W.Run(30)
	T.Expect(T.Count("AFK camera ended") == 0, "the AFK camera ended while you were AFK")
	W.Move(true)
	W.AFK(false)
	W.Run(1)
	W.Move(false)
end)

Scenario("afk, a fight starts", function(T)
	local W = T.W
	W.AFK(true)
	T.Expect(T.WaitFor("AFK camera", 3), "the AFK camera never started")
	W.Run(10)
	W.Fight(true)
	W.Run(8)
	W.AFK(false)
	W.Fight(false)
end)

Scenario("afk, the Escape menu opens and closes", function(T)
	local W = T.W
	W.AFK(true)
	T.Expect(T.WaitFor("AFK camera", 3), "the AFK camera never started")
	W.Run(8)
	Window(T, true)
	W.Run(6)
	Window(T, false)
	W.Run(10)
	T.Expect(T.Count("AFK camera started") == 1, "the AFK camera started over after a window closed")
	T.Expect(T.Playing(), "the AFK camera didn't carry on after the window closed")
end)

Scenario("afk, loading screen mid-scene", function(T)
	local W = T.W
	W.AFK(true)
	T.Expect(T.WaitFor("AFK camera", 3), "the AFK camera never started")
	W.Run(8)
	W.Loading()
	W.Run(8)
end)

Scenario("afk, /reload mid-scene (settings at logout)", { maxZoomRate = 25 }, function(T)
	local W = T.W
	W.AFK(true)
	T.Expect(T.WaitFor("AFK camera", 3), "the AFK camera never started")
	W.Run(8)
	W.Fire("PLAYER_LOGOUT")
	for key, yours in pairs(W.YOURS) do
		if key:find("Speed") and tonumber(W.cvars[key]) ~= tonumber(yours) then
			T.Fail(("at logout your %s was %s (yours %s): the game saves that"):format(key, W.cvars[key], yours))
		end
	end
	-- (Back in: the camera where the scene left it.)
	T.me.afk = false
	W.Fire("PLAYER_LOGIN")
	W.Run(3)
end)

Scenario("afk, Cinematic turned off mid-scene", { maxZoomRate = 25 }, function(T)
	local W = T.W
	W.AFK(true)
	T.Expect(T.WaitFor("AFK camera", 3), "the AFK camera never started")
	W.Run(8)
	T.ns.db.enabled = false
	W.Run(5)
	for key, yours in pairs(W.YOURS) do
		if key:find("Speed") and tonumber(W.cvars[key]) ~= tonumber(yours) then
			T.Fail(("5s after turning Cinematic off your %s was %s (yours %s)"):format(key, W.cvars[key], yours))
		end
	end
	T.ns.db.enabled = true
	W.AFK(false)
end)

Scenario("flight", { settle = 40 }, function(T)
	local W = T.W
	W.Taxi(true)
	local took = T.WaitFor("Flight camera", 5)
	T.Expect(took, "the Flight camera never started on a flight")
	W.Run(60)
	W.Taxi(false)
end)

Scenario("flight, you drag mid-flight", function(T)
	local W = T.W
	W.Taxi(true)
	T.Expect(T.WaitFor("Flight camera", 5), "the Flight camera never started on a flight")
	W.Run(15)
	W.Press("left", 40)
	W.Run(3)
	W.Let("left")
	W.Run(40)
	W.Taxi(false)
end)

Scenario("flight, short hop (lands mid-opening)", function(T)
	local W = T.W
	W.Taxi(true)
	W.Run(2.5)
	W.Taxi(false)
end)

Scenario("flight into a loading screen", function(T)
	local W = T.W
	W.Taxi(true)
	T.Expect(T.WaitFor("Flight camera", 5), "the Flight camera never started on a flight")
	W.Run(12)
	W.Loading()
	W.Run(10)
	W.Taxi(false)
end)

Scenario("death, then release", function(T)
	local W = T.W
	T.me.dead = true
	W.Fire("PLAYER_DEAD")
	local took = T.WaitFor("Death camera", 8)
	T.notes[#T.notes + 1] = took and ("Death camera after %.1fs"):format(took) or "no Death camera (its conditions)"
	W.Run(20)
	T.me.dead, T.me.ghost = false, true
	W.Fire("PLAYER_ALIVE")
	W.Run(10)
	T.me.ghost = false
	W.Fire("PLAYER_UNGHOST")
end)

Scenario("RP walk (auto-run while walking)", function(T)
	local W = T.W
	W.Key("ToggleRun")
	T.me.walkMode = true
	W.AutoRun(true)
	local took = T.WaitFor("RP walk camera", 12)
	T.notes[#T.notes + 1] = took and ("RP walk camera after %.1fs"):format(took) or "no RP walk camera"
	W.Run(25)
	W.Press("right", 30) -- steering
	W.Run(3)
	W.Let("right")
	W.Run(15)
	W.AutoRun(false)
	W.Key("ToggleRun")
end)

-- Follow Turns: you turn with a key while auto-running / RP walking, the view is held, then glides back
-- behind you. The stand-in game carries the view with your facing, so what the addon sent (cam.yaw) is the
-- view's offset from behind you (negated: see UpdateTurnFollow). Measured per frame after you let the key go.
local function WrapDeg(d) return (d + 180) % 360 - 180 end
local function FollowTurn(label, camName, deg, opts)
	opts = opts or {}
	Scenario("follow " .. label, { maxTurn = 200, settle = 10, settings = function(db)
		db.runOrbit, db.walkOrbit = false, false -- (the sway would move the view too: measured alone)
		-- Follow Turns (FollowTurns.lua), standing and during the two cameras alike (their own follow went, 2026-12-25).
		db["tabOn:Shoulder Cam/page:followturns"] = true -- (ships off; the tab's switch)
		db.followAnyAlways = not opts.expectOff
		db.followAnyWait, db.followAnySpeed = opts.wait or 0, opts.speed or 40
		db.followAnyCorners = opts.corners == true
		db.followAnyChase = opts.chase or 0 -- (these check the Wait path; Follow while turning has its own scenarios)
		db.outsideCineCameras = true
		db.idleOrbit, db.cozyOrbit = false, false
		if opts.tabOff then db["tabOn:Shoulder Cam/page:followturns"] = false end
	end }, function(T)
		local W, me, cam = T.W, T.me, T.cam
		if camName == "walk" then W.Key("ToggleRun") me.walkMode = true end
		if camName ~= "any" then W.AutoRun(true) end -- ("any": standing, no camera of ours has the view)
		W.Run(14) -- (the travel camera starts, calm after the last turn)
		if camName ~= "any" then T.Expect(T.ns.CameraScriptRides(), "the camera's script isn't playing: nothing was tested") end
		local samples, prev = {}, W.AfterTick
		W.AfterTick = function()
			prev()
			samples[#samples + 1] = { t = W.now, off = WrapDeg(-cam.yaw), v = W.OurTurn() }
		end
		local rate = opts.rate or 120 -- (a key turn, deg/s)
		local turns = opts.weave or { deg }
		local releaseAt
		for _, d in ipairs(turns) do
			local k = d > 0 and "TurnLeft" or "TurnRight"
			W.Key(k .. "Start")
			local frames = math.floor(math.abs(d) / rate / W.TICK + 0.5)
			for _ = 1, frames do
				me.facing = me.facing + (d > 0 and 1 or -1) * rate * W.TICK
				W.Tick()
			end
			W.Key(k .. "Stop")
			releaseAt = W.now
			if opts.weave then W.Run(0.25) end
		end
		W.Run(((opts.speed or 0) < 0 or (opts.wait or 0) > 0) and 40 or 16)
		local expect = opts.wait or 0 -- (Wait: seconds)
		-- measure from the last release
		local startI
		for i, s in ipairs(samples) do if s.t >= releaseAt then startI = i break end end
		local startOff = samples[startI].off
		if opts.expectOff then
			local moved = 0
			for _, s2 in ipairs(samples) do moved = math.max(moved, math.abs(s2.v)) end
			T.Expect(moved == 0, ("ours turned the view (%.0f deg/s) though Follow Turns is off here"):format(moved))
			T.notes[#T.notes + 1] = ("off here: ours sent no turn (peak %.0f deg/s)"):format(moved)
			return
		end
		local began, peak, maxJump, flip, settled = nil, 0, 0, 0, nil
		local sign = startOff >= 0 and 1 or -1
		local lastV
		for i = startI + 5, #samples do -- (the hold's own counter-turn runs out in a frame or two)
			local s = samples[i]
			if not began and math.abs(s.v) > 1 then began = s.t - releaseAt end
			if began then
				peak = math.max(peak, math.abs(s.v))
				if lastV then maxJump = math.max(maxJump, math.abs(s.v - lastV)) end
				flip = math.min(flip, s.off * sign)
				if not settled and math.abs(s.off) < 2.0 then settled = s.t - releaseAt end
			end
			lastV = s.v
		end
		local final = samples[#samples].off
		T.notes[#T.notes + 1] = ("held %.0f deg off; glide began %.2fs after release (Wait %.2f); peak %.0f deg/s; biggest frame jump %.1f deg/s; overshoot %.1f deg; settled %s; ends %.2f deg off")
			:format(startOff, began or -1, expect, peak, maxJump, -flip, settled and ("%.1fs"):format(settled) or "never", final)
		T.Expect(began, "the view never glided back")
		local flat = 55
		if opts.corners == false then T.Expect(peak <= flat * 1.05, ("big-turn switch off, yet peak %.0f deg/s is over the flat %d"):format(peak, flat)) end
		if opts.corners == true then T.Expect(peak > flat * 1.2, ("big-turn switch on, yet peak %.0f deg/s is no quicker than the flat %d"):format(peak, flat)) end
		if began and not opts.weave then
			T.Expect(math.abs(began - expect) < 0.45, ("glide began %.2fs after release, wanted about %.2fs"):format(began, expect))
		end
		T.Expect(-flip < 1.0, ("swung past behind you by %.1f deg"):format(-flip))
		T.Expect(maxJump < 0.2 * peak + 2, ("a jump of %.1f deg/s in one frame, peak %.0f (not eased)"):format(maxJump, peak))
		T.Expect(settled and settled < 30, "did not settle behind you")
		T.Expect(math.abs(final) < 1.6, ("ended %.2f deg off"):format(final))
		T.Expect(W.OurTurn() == 0, "still turning at the end")
	end)
end
-- During the two cameras, by the Follow tab alone (2026-12-25): on it glides as standing, off the view turns with you.
for _, c in ipairs({ "run", "walk" }) do
	FollowTurn(c .. " nudge 15", c, 15)
	FollowTurn(c .. " corner 90", c, 90)
	FollowTurn(c .. " uturn 180", c, 180)
	FollowTurn(c .. " right corner 90", c, -90)
	FollowTurn(c .. " weave", c, 40, { weave = { 40, -50, 30, -20 } })
	FollowTurn(c .. " tab off", c, 90, { tabOff = true, expectOff = true })
	FollowTurn(c .. " row says no", c, 90, { expectOff = true })
	FollowTurn(c .. " speed 120 deg/s corner", c, 90, { speed = 120 })
	FollowTurn(c .. " wait 2 s corner", c, 90, { wait = 2 })
	FollowTurn(c .. " uturn 135", c, 135)
	FollowTurn(c .. " uturn slow key", c, 180, { rate = 60 })
	-- With the camera's sway and zoom on: the sway waits while the view is off behind you, the zoom goes on, and after it
	-- the sway carries on round behind you. A turn every few seconds, so some come in mid sway.
	Scenario("follow " .. c .. " with its sway", { maxTurn = 260, settle = 10, settings = function(db)
		db["tabOn:Shoulder Cam/page:followturns"], db.followAnyAlways, db.outsideCineCameras = true, true, true
		db.idleOrbit, db.cozyOrbit = false, false
	end }, function(T)
		local W, me, cam = T.W, T.me, T.cam
		if c == "walk" then W.Key("ToggleRun") me.walkMode = true end
		W.AutoRun(true)
		W.Run(14)
		T.Expect(T.ns.CameraScriptRides(), "the camera's script isn't playing: nothing was tested")
		local both, inRow, swayed, midSway, zoomed, worst = 0, 0, 0, 0, 0, 0
		local lastZoom, prev = cam.zoom, W.AfterTick
		W.AfterTick = function()
			prev()
			local off = T.ns.FollowTurnsState()
			local sway = cam.yawRate ~= 0
			if off ~= 0 then
				inRow = sway and inRow + 1 or 0
				both = math.max(both, inRow)
				if math.abs(cam.zoom - lastZoom) > 0 then zoomed = zoomed + 1 end
			else
				inRow = 0
				if sway then swayed = swayed + 1 end
				worst = math.max(worst, math.abs(WrapDeg(cam.yaw)))
			end
			lastZoom = cam.zoom
		end
		for i = 1, 12 do
			if cam.yawRate ~= 0 then midSway = midSway + 1 end
			local k = i % 3 == 0 and "TurnRight" or "TurnLeft"
			W.Key(k .. "Start")
			for _ = 1, math.floor((30 + 12 * i) / 180 / W.TICK) do
				me.facing = me.facing + (k == "TurnLeft" and 1 or -1) * 180 * W.TICK
				W.Tick()
			end
			W.Key(k .. "Stop")
			W.Run(3 + i % 4 * 1.7)
		end
		T.notes[#T.notes + 1] = ("%d of 12 turns came in mid sway; sway and glide together %d frames in a row at most; swayed %d frames between; zoom moved in %d frames of glide; view %.0f deg from behind you at most between")
			:format(midSway, both, swayed, zoomed, worst)
		T.Expect(both <= 2, ("the sway and the glide moved the view together for %d frames"):format(both))
		T.Expect(midSway > 0, "no turn came in mid sway: nothing was tested")
		T.Expect(swayed > 60, "the sway never carried on")
		T.Expect(zoomed > 30, "the zoom stood still through the glides")
		T.Expect(worst <= T.ns.db[c .. "OrbitBackArc"] + 6, ("the sway went %.0f deg from behind you"):format(worst))
	end)
end
-- Follow Turns' own, standing (no camera of ours): the same glide through the orbit's turn follow.
FollowTurn("any nudge 15", "any", 15)
FollowTurn("any corner 90", "any", 90)
FollowTurn("any uturn 180", "any", 180)
FollowTurn("any right corner 90", "any", -90)
FollowTurn("any weave", "any", 40, { weave = { 40, -50, 30, -20, 25 } }) -- (net 25: armed from the first key, a weave that nets 0 leaves nothing to glide)
FollowTurn("any wait 0 s corner", "any", 90, { wait = 0 })
FollowTurn("any wait 5 s corner", "any", 90, { wait = 5 })
FollowTurn("any speed 13 deg/s corner", "any", 90, { speed = 13 })
FollowTurn("any speed 120 deg/s corner", "any", 90, { speed = 120 })
FollowTurn("any corners on", "any", 90, { corners = true })
FollowTurn("any corners off", "any", 90, { corners = false })
FollowTurn("any row says no", "any", 90, { expectOff = true })
FollowTurn("any tab off", "any", 90, { tabOff = true, expectOff = true })
FollowTurn("any uturn slow key", "any", 180, { rate = 60 })

-- Follow while turning (FollowTurns.lua, followAnyChase): the view follows with the key still down once it is
-- `chase` degrees off, and keeps on to the end. Per frame while the key is down: the view's offset grows with
-- your turn while it holds, and slows once it follows. Off (0), or a turn under the number, holds as always.
local function FollowChase(label, deg, chase, opts)
	opts = opts or {}
	Scenario("follow chase " .. label, { maxTurn = 200, settle = 10, settings = function(db)
		db.runOrbit, db.walkOrbit = false, false
		db["tabOn:Shoulder Cam/page:followturns"] = true
		db.followAnyAlways = true
		db.followAnyWait, db.followAnySpeed = opts.wait or 0, 40
		db.followAnyCorners = opts.corners == true
		db.followAnyChase = chase
		db.outsideCineCameras = true
		db.idleOrbit, db.cozyOrbit = false, false
	end }, function(T)
		local W, me, cam = T.W, T.me, T.cam
		W.Run(14)
		local rate = opts.rate or 120
		local offs, prev = {}, W.AfterTick
		W.AfterTick = function() prev() offs[#offs + 1] = math.abs(WrapDeg(-cam.yaw)) end
		local turns = opts.weave or { deg }
		local first, last, peak = nil, nil, 0
		for _, d in ipairs(turns) do
			local k = d > 0 and "TurnLeft" or "TurnRight"
			W.Key(k .. "Start")
			local frames = math.floor(math.abs(d) / rate / W.TICK + 0.5)
			for _ = 1, frames do
				me.facing = me.facing + (d > 0 and 1 or -1) * rate * W.TICK
				first = first or #offs + 1
				W.Tick()
			end
			W.Key(k .. "Stop")
			last = #offs
			W.Run(0.25)
		end
		-- (the frame the view's growth falls short of your turn: it began to follow)
		local began, beganAt
		for i = first + 2, last do
			if not opts.weave and offs[i] - offs[i - 1] < rate * W.TICK - 3 * W.TICK then began, beganAt = i, offs[i - 1] break end
		end
		local atRelease = offs[last]
		W.Run(40)
		local final = math.abs(WrapDeg(-cam.yaw))
		for i = last, #offs do peak = math.max(peak, offs[i]) end
		T.notes[#T.notes + 1] = ("chase %d: began %s at %.0f deg off; %.0f deg off at the key's release; ends %.2f off")
			:format(chase, began and "yes" or "no", beganAt or -1, atRelease, final)
		local netDeg = 0
		for _, d in ipairs(turns) do netDeg = netDeg + d end
		if chase <= 0 or (not opts.weave and math.abs(deg) < chase) then
			T.Expect(not began, ("followed with the key down (at %.0f deg) though it should hold"):format(beganAt or -1))
		elseif not opts.weave then
			T.Expect(began, "never began to follow with the key down")
			if began then
				T.Expect(beganAt >= chase - 3 and beganAt <= chase + 30, ("began at %.0f deg off, wanted about %d"):format(beganAt, chase))
				T.Expect(atRelease < math.abs(deg) - 2, ("%.0f deg off at the release: it did not follow"):format(atRelease))
			end
		end
		T.Expect(math.abs(final) < 1.6, ("ended %.2f deg off"):format(final))
		T.Expect(W.OurTurn() == 0, "still turning at the end")
		T.Expect(peak <= atRelease + 1.5, ("the view swung out to %.0f deg after the release (was %.0f)"):format(peak, atRelease))
	end)
end
FollowChase("off 180", 180, 0)
FollowChase("45 on 180", 180, 45)
FollowChase("90 on 180", 180, 90)
FollowChase("135 on 180", 180, 135)
FollowChase("45 on 30 holds", 30, 45)
FollowChase("15 on 90", 90, 15)
FollowChase("45 on 180 right", -180, 45)
FollowChase("45 on 180 slow key", 180, 45, { rate = 60 })
FollowChase("45 on 180 corners", 180, 45, { corners = true })
FollowChase("45 on 180 wait 5", 180, 45, { wait = 5 })
FollowChase("45 weave", 40, 45, { weave = { 80, -20, 90, -30, 60 } })

-- Follow while turning, the glitches (the user, 2026-12-24: "i saw the camera glitch out a few times"): per frame, the
-- glide's own speed (what we send, less your turn: the held view sends exactly your turn back, so it is not a glitch
-- when that flips with your key). Measures its biggest one-frame jump, how often it dips and picks up again with
-- the key held (a pulse), a flip of its direction, and where it ends. events: { deg, gap } (gap: seconds after).
local function FollowGlitch(label, chase, events, opts)
	opts = opts or {}
	Scenario("follow glitch " .. label, { maxTurn = 260, settle = 10, settings = function(db)
		db.runOrbit, db.walkOrbit = false, false
		db["tabOn:Shoulder Cam/page:followturns"] = true
		db.followAnyAlways = true
		db.followAnyWait, db.followAnySpeed = opts.wait or 0, 40
		db.followAnyCorners = opts.corners ~= false
		db.followAnyChase = chase
		db.outsideCineCameras = true
		db.idleOrbit, db.cozyOrbit = false, false
	end }, function(T)
		local W, me, cam = T.W, T.me, T.cam
		W.Run(14)
		local rate = opts.rate or 120
		local seed, base = 12345, W.TICK
		local function Jitter() -- (frame times 0.6 to 1.9 x the tick: a busy game's)
			if not opts.jitter then return end
			seed = (seed * 1103515245 + 12345) % 2147483648
			W.TICK = base * (0.6 + 1.3 * seed / 2147483648)
		end
		local gs, down, quiet, facingRate, sinceChange, lastFacing, lastPicture = {}, {}, {}, 0, 99, 0, W.picture
		local prev = W.AfterTick
		W.AfterTick = function()
			prev()
			-- (The picture's own speed. It was the key's rate less ours, which took a noisy heading for a glide.)
			gs[#gs + 1] = (W.picture - lastPicture) / W.TICK
			lastPicture = W.picture
			down[#down + 1] = facingRate ~= 0
			-- (the camera answers your key a frame late: the frames at a key change are not the glide's)
			sinceChange = facingRate ~= lastFacing and 0 or sinceChange + 1
			lastFacing = facingRate
			quiet[#quiet + 1] = sinceChange >= 3
		end
		for _, e in ipairs(events) do
			local d = e[1]
			local k = d > 0 and "TurnLeft" or "TurnRight"
			W.Key(k .. "Start")
			facingRate = d > 0 and rate or -rate
			local left = math.abs(d) / rate
			while left > 0 do
				Jitter()
				left = left - W.TICK
				local noise = 1
				if opts.noisy then -- (the game's facing does not move with the frame time: a long frame turned less than its share)
					seed = (seed * 1103515245 + 12345) % 2147483648
					noise = 1 - 0.35 * seed / 2147483648
				end
				me.facing = me.facing + (d > 0 and 1 or -1) * rate * W.TICK * noise
				W.Tick()
			end
			W.Key(k .. "Stop")
			facingRate = 0
			local wait = e[2] or 0
			while wait > 0 do Jitter() wait = wait - W.TICK W.Tick() end
		end
		W.TICK = base
		W.Run(40)
		local maxJump, peak, dips, flips = 0, 0, 0, 0
		local lastSign, falling, top = 0, false, 0
		for i = 2, #gs do
			local g = gs[i]
			if quiet[i] and quiet[i - 1] then maxJump = math.max(maxJump, math.abs(g - gs[i - 1])) end
			peak = math.max(peak, math.abs(g))
			local sg = quiet[i] and math.abs(g) > 2 and (g > 0 and 1 or -1) or 0
			if quiet[i] and sg == 0 then lastSign = 0 end -- (a new glide after a stop is not a flip)
			if sg ~= 0 then
				if lastSign ~= 0 and sg ~= lastSign then flips = flips + 1 end
				lastSign = sg
			end
			if down[i] and quiet[i] then -- (the key down: the speed should only build or hold, then ease at the end)
				local a, b = math.abs(gs[i - 1]), math.abs(g)
				if (g > 0) ~= (gs[i - 1] > 0) then top, falling = 0, false end -- (it crossed behind you: a new run)
				if b > top then top = b end
				if b < a - 0.5 and b < top - 3 then falling = true
				elseif falling and b > a + 0.5 then dips, falling = dips + 1, false end
			end
		end
		if opts.dump then
			local row = {}
			for i = 1, #gs, 3 do
				if down[i] or (gs[i] ~= 0 and i < opts.dump) then row[#row + 1] = ("%s%.0f"):format(down[i] and "*" or "", gs[i]) end
			end
			T.notes[#T.notes + 1] = "g/3 frames (*=key down): " .. table.concat(row, " ")
		end
		local final = math.abs(WrapDeg(-cam.yaw))
		local keyPeak = 0
		for i = 1, #gs do if down[i] and quiet[i] then keyPeak = math.max(keyPeak, math.abs(gs[i])) end end
		if opts.keyCap then
			T.Expect(keyPeak <= opts.keyCap, ("the glide went to %.0f deg/s with the key still down (a whirl: over %d)"):format(keyPeak, opts.keyCap))
		end
		T.notes[#T.notes + 1] = ("glide with the key down: peak %.0f deg/s"):format(keyPeak)
		T.notes[#T.notes + 1] = ("glide speed: peak %.0f deg/s; biggest one-frame jump %.1f; dips with the key down %d; direction flips %d; ends %.2f off")
			:format(peak, maxJump, dips, flips, final)
		T.Expect(maxJump < 0.2 * math.max(peak, 20) + 2, ("a jump of %.1f deg/s in one frame, peak %.0f (not eased)"):format(maxJump, peak))
		-- (dips are noted, not failed: a turn back shrinks the offset and the glide slows, then grows again: it follows the offset)
		T.Expect(flips <= (opts.flips or 0), ("the glide changed direction %d times"):format(flips))
		T.Expect(final < (opts.jitter and 2.1 or 1.6) and W.OurTurn() == 0, ("ended %.2f deg off, still turning %s"):format(final, tostring(W.OurTurn() ~= 0)))
	end)
end
FollowGlitch("30 straight 180", 30, { { 180 } }, { keyCap = 75 })
FollowGlitch("30 reverse 90 then -90", 30, { { 90 }, { -90 } }, { flips = 1 })
FollowGlitch("30 reverse in the glide 120 then -45", 30, { { 120, 0.1 }, { -45 } }, { flips = 1 })
FollowGlitch("30 reverse late 150 then -120", 30, { { 150, 0.4 }, { -120 } }, { flips = 1 })
FollowGlitch("30 taps of 12", 30, { { 12, 0.1 }, { 12, 0.1 }, { 12, 0.1 }, { 12, 0.1 }, { 12, 0.1 }, { 12, 0.1 } })
FollowGlitch("30 one short tap", 30, { { 6 } })
FollowGlitch("30 weave", 30, { { 70, 0.2 }, { -40, 0.2 }, { 90, 0.1 }, { -25 } }, { flips = 2, dump = 9999 })
FollowGlitch("30 then -45 after the glide ends", 30, { { 100, 12 }, { -45 } })
FollowGlitch("30 slow key 180", 30, { { 180 } }, { rate = 40 })
FollowGlitch("30 slow key reverse", 30, { { 90 }, { -60 } }, { rate = 40, flips = 1 })
FollowGlitch("30 spin 720 (a long held turn)", 30, { { 720 } }, { rate = 140, keyCap = 75 })
-- (Spun so long that the view is over half a turn behind: it turns back the short way once, softly, as you stop.)
FollowGlitch("30 spin 720 noisy facing", 30, { { 720 } }, { rate = 140, keyCap = 100, noisy = true, jitter = true, flips = 1 })
FollowGlitch("30 straight 180 noisy facing", 30, { { 180 } }, { noisy = true, jitter = true })
FollowGlitch("30 straight 180 jittery frames", 30, { { 180 } }, { jitter = true })
FollowGlitch("30 weave jittery frames", 30, { { 70, 0.2 }, { -40, 0.2 }, { 90, 0.1 }, { -25 } }, { jitter = true, flips = 2 })
FollowGlitch("30 taps jittery frames", 30, { { 12, 0.1 }, { 12, 0.1 }, { 12, 0.1 }, { 12, 0.1 }, { 12, 0.1 }, { 12, 0.1 } }, { jitter = true })

-- Follow Turns, drift back (2026-12-24): a fight the Show in row leaves out ("not combat"; Always runs in fights) stops the follow with the view `deg` off behind you; once the fight
-- is over and `drift` seconds have passed, standing still, the view glides back. What moved the view by an unknown
-- angle (the mouse on the camera, a turn key since) or a Drift back of Off leaves it where it is (the log says why).
-- during: what happens in the fight; after: what happens after it. Measured: the view's offset at the end.
local function FollowDrift(label, deg, drift, opts)
	opts = opts or {}
	Scenario("follow drift " .. label, { maxTurn = 200, settle = 10, settings = function(db)
		db.runOrbit, db.walkOrbit = false, false
		db["tabOn:Shoulder Cam/page:followturns"] = true
		db.followAnyAlways = true
		db.followAnyWait, db.followAnySpeed = 5, 40 -- (waits: the fight comes before the glide begins)
		db.followAnyChase = opts.chase or 0
		db.followAnyDrift = drift
		db.frameRules = db.frameRules or {}
		db.frameRules["camera:followanywhere"], db.calmTime = "not combat", 0
		db.outsideCineCameras = true
		db.idleOrbit, db.cozyOrbit = false, false
	end }, function(T)
		local W, me, cam = T.W, T.me, T.cam
		W.Run(14)
		local k = deg > 0 and "TurnLeft" or "TurnRight"
		W.Key(k .. "Start")
		for _ = 1, math.floor(math.abs(deg) / 120 / W.TICK + 0.5) do
			me.facing = me.facing + (deg > 0 and 1 or -1) * 120 * W.TICK
			W.Tick()
		end
		W.Key(k .. "Stop")
		W.Run(0.5)
		local held = math.abs(WrapDeg(-cam.yaw))
		W.Fight(true)
		W.Run(1)
		if opts.during then opts.during(W, me) end
		W.Run(1.5)
		W.Fight(false)
		local fightEnd = W.now
		local began
		local prev = W.AfterTick
		W.AfterTick = function()
			prev()
			if not began and W.OurTurn() ~= 0 then began = W.now - fightEnd end
		end
		if opts.after then opts.after(W, me) end
		W.Run(30)
		local final = math.abs(WrapDeg(-cam.yaw))
		T.notes[#T.notes + 1] = ("held %.0f deg off; the fight ended; glide began %s after it; ends %.1f deg off")
			:format(held, began and ("%.1f s"):format(began) or "never", final)
		if opts.stays then
			T.Expect(not began and final > held - 3, ("the view moved (%.1f deg off left) though it should stay"):format(final))
		else
			T.Expect(held > deg * 0.9 - 5, ("held %.0f deg off, wanted about %d"):format(held, math.abs(deg)))
			local due = opts.begins or drift
			T.Expect(began and math.abs(began - due) < 1.0, ("ours began %s after the fight, wanted about %.1f s"):format(tostring(began), due))
			T.Expect(final < 1.6, ("ended %.2f deg off"):format(final))
			T.Expect(W.OurTurn() == 0, "still turning at the end")
		end
	end)
end
FollowDrift("60 left, 3 s", 60, 3)
FollowDrift("60 right, 3 s", -60, 3)
FollowDrift("90 left, 6 s", 90, 6)
FollowDrift("60 off stays", 60, 0, { stays = true })
-- (A turn in the fight turns the view with you, so the angle still holds: since the follower (2026-12-24) it comes back.
-- Before, a turn in or after the fight gave it up.)
local function TurnBy(W, me, deg)
	W.Key(deg > 0 and "TurnLeftStart" or "TurnRightStart")
	for _ = 1, math.floor(math.abs(deg) / 120 / W.TICK + 0.5) do
		me.facing = me.facing + (deg > 0 and 1 or -1) * 120 * W.TICK
		W.Tick()
	end
	W.Key(deg > 0 and "TurnLeftStop" or "TurnRightStop")
end
FollowDrift("60 turn in the fight comes back", 60, 3, { during = function(W, me) TurnBy(W, me, -30) end })
FollowDrift("60 click in the fight comes back", 60, 3, { during = function(W) W.Press("left", 0) W.Run(0.15) W.Let("left") end })
FollowDrift("60 walking as the fight ends comes back", 60, 3, { after = function(W) W.Move(true) W.Run(6) W.Move(false) end })
FollowDrift("60 mouse on the camera in the fight stays", 60, 3, { stays = true, during = function(W) W.Press("left") W.Run(0.6) W.Let("left") end })
-- (The right button is no drag: what we turned comes home, B216. Pressed in the fight as "LeftButton" above till 2026-12-26.)
FollowDrift("60 right button in the fight comes back", 60, 3, { during = function(W) W.Press("right") W.Run(0.3) W.Let("right") end })
-- (Taken up by the turn itself, 1 s after the fight: it holds the turn, then the tab's own Wait, 5 s here, 6.2 s in all.)
FollowDrift("60 key after the fight comes back", 60, 3, { begins = 1, after = function(W, me) W.Run(1) TurnBy(W, me, 24) end })

-- Follow while moving (2026-12-24): the view left off behind you (a mouse drag, so ours does not know the angle), then you
-- walk: the game's own follow (modelled in world.lua: W.gameFollow, a steady swing while you move, run q0b95) is switched
-- on by us while you move and put back when you stop. Out: the tab off, the switch off, another Camera Following Style
-- with Respect Blizzard setting on (nothing of ours written), the mouse on the camera, a fight the row's rule leaves out.
local function FollowMove(label, opts)
	opts = opts or {}
	Scenario("follow moving " .. label, { maxTurn = 260, settle = 10, settings = function(db)
		db.runOrbit, db.walkOrbit = false, false
		db["tabOn:Shoulder Cam/page:followturns"] = opts.tab ~= false
		db.followAnyAlways = true
		db.followAnyWait, db.followAnySpeed, db.followAnyChase, db.followAnyDrift = 0, 40, 0, 3
		db.followMoveOn = false -- (on below, once your style is set: held, the scene's own write would wipe it)
		db.followMoveRespect = opts.respect ~= false
		db.followMoveKeys = false -- (these drag, then walk: When you stop; When you turn has the "keys:" scenes)
		db.outsideCineCameras = true
		db.idleOrbit, db.cozyOrbit = false, false
	end }, function(T)
		local W, me, cam = T.W, T.me, T.cam
		local style = opts.style or "0"
		W.gameFollow, W.dragSwings = true, opts.dragSwings
		W.cvars.cameraSmoothStyle = style
		T.ns.db.followMoveOn = opts.moveOn ~= false
		W.Run(14)
		if opts.works then T.Expect(W.cvars.cameraSmoothStyle == "1", "not ready while standing: style " .. W.cvars.cameraSmoothStyle) end
		W.Press("left", 180) W.Run(0.5) W.Let("left") W.Run(0.5) -- (the view dragged about 90 off: ours does not see it)
		local off0 = math.abs(WrapDeg(cam.yaw))
		W.Run(2)
		T.Expect(math.abs(WrapDeg(cam.yaw)) > off0 - 1, "standing still moved the view")
		local writes0 = W.cvarWrites.cameraSmoothStyle or 0
		local swung, atKey
		local prev = W.AfterTick
		W.AfterTick = function()
			prev()
			if W.cvars.cameraSmoothStyle == "1" and style ~= "1" then swung = true end
		end
		W.Move(true)
		if not opts.during and opts.works then
			W.Run(1.2) -- (90 off at 90 a second)
			T.Expect(math.abs(WrapDeg(cam.yaw)) < 2, ("still %.0f deg off after 1.2 s of walking"):format(math.abs(WrapDeg(cam.yaw))))
		end
		if opts.during then atKey = opts.during(W, me, T) end
		W.Run(opts.run or 8)
		local final = math.abs(WrapDeg(cam.yaw))
		local wrote = (W.cvarWrites.cameraSmoothStyle or 0) - writes0
		W.Move(false)
		W.Run(1)
		T.Expect((W.overlap or 0) == 0, ("the game's swing and a turn of ours ran together for %d frames"):format(W.overlap or 0))
		if opts.works then -- (off: yours comes back)
			T.ns.db["tabOn:Shoulder Cam/page:followturns"] = false
			T.ns.MoveFollowCheck()
		end
		T.notes[#T.notes + 1] = ("dragged %.0f deg off; after walking %.1f deg off; our follow %s; %d writes of the game's follow; style at the end %s")
			:format(off0, final, swung and "was on" or "never on", wrote, tostring(W.cvars.cameraSmoothStyle))
		if opts.works then
			T.Expect(off0 > 80, ("the drag left %.0f deg, wanted about 90"):format(off0))
			T.Expect(swung, "the game's follow was never switched on while moving")
			T.Expect(final < 2, ("walked %.1f deg off behind you at the end"):format(final))
			T.Expect(W.cvars.cameraSmoothStyle == style, ("your Camera Following Style not put back: %s, was %s"):format(
				tostring(W.cvars.cameraSmoothStyle), style))
		elseif not opts.own then -- (own: the scene judges itself)
			T.Expect(not swung, "the game's follow was switched on, it should stay out")
			T.Expect(wrote == 0 and W.cvars.cameraSmoothStyle == style, ("wrote the game's follow %d times / ends at %s"):format(
				wrote, tostring(W.cvars.cameraSmoothStyle)))
		end
		if opts.after then opts.after(T, atKey, final) end
	end)
end
FollowMove("Never, forward", { works = true })
FollowMove("Respect off, Only when moving: ours runs and yours comes back", { works = true, respect = false, style = "4" })
FollowMove("Respect on, Only when moving: stays out", { respect = true, style = "4" })
FollowMove("Respect on, Always: stays out", { respect = true, style = "2" })
FollowMove("Follow while moving off stays out", { moveOn = false })
FollowMove("tab off stays out", { tab = false })
-- (A turn key does not cut it since the swingturn scenes below: the game's follow carries the view behind your new facing and
-- Follow Turns' own camera waits.)
FollowMove("a turn key keeps it", { works = true, run = 10, during = function(W)
	W.Run(0.6)
	W.Key("TurnLeftStart")
	W.Run(0.3)
	local styleDuring = W.cvars.cameraSmoothStyle
	local ours = W.OurTurn() ~= 0
	W.Run(0.4)
	W.Key("TurnLeftStop")
	return styleDuring, ours
end, after = function(T, atKey)
	T.Expect(atKey == "1", ("the game's follow was cut (style %s) by a turn key"):format(tostring(atKey)))
end })
-- (A fight begun in mid swing: with Always it goes on. A row that leaves fights out cuts it: the rest comes with the next walk.)
local function StopAndGo(W)
	W.Run(1)
	W.Move(false) W.Run(1) W.Move(true)
end
FollowMove("a fight does not stop it", { works = true, run = 6, during = function(W)
	W.Run(0.2)
	W.Fight(true)
	W.Run(0.4)
	local styleDuring = W.cvars.cameraSmoothStyle
	W.Run(1)
	return styleDuring
end, after = function(T, atFight)
	T.Expect(atFight == "1", ("the game's follow was let go (style %s) in a fight"):format(tostring(atFight)))
end })
FollowMove("a fight stops it where the row leaves fights out", { works = true, run = 12, during = function(W, _, T)
	T.ns.db.frameRules = T.ns.db.frameRules or {}
	T.ns.db.frameRules["camera:followanywhere"], T.ns.db.calmTime = "not combat", 0
	if T.ns.BumpSettings then T.ns.BumpSettings() end
	W.Run(0.2)
	W.Fight(true)
	W.Run(0.4)
	local styleDuring = W.cvars.cameraSmoothStyle
	W.Run(0.4)
	W.Fight(false)
	StopAndGo(W)
	return styleDuring
end, after = function(T, atFight)
	T.Expect(atFight == "0", ("the game's follow was still on (style %s) in a fight"):format(tostring(atFight)))
end })
-- The view dragged in mid walk, Camera comes back at Right away: the game swings it back as you let go (seen, run q4a21); the
-- other way kept too (retail isn't proven). When you stop: the "hold:" scenes. The style is left alone
-- (the game waits for your mouse itself), nothing of ours moves, and the next walk brings it round at the latest.
for _, swings in ipairs({ true, false }) do
	FollowMove("dragged in mid walk, the game " .. (swings and "swings it back" or "waits for the next walk"),
		{ works = true, run = 6, dragSwings = swings, during = function(W, _, T)
			T.ns.db.followMoveHold = false
			W.Run(3)
			W.Press("left", 120) W.Run(0.5) W.Let("left")
			W.Run(0.3)
			W.Key("TurnLeftStart") W.Run(0.2) W.Key("TurnLeftStop") -- (a turn key right after: ours stays out)
			T.Expect(W.OurTurn() == 0, "ours turned the view right after a drag")
			W.Run(2)
			if not swings then StopAndGo(W) end
		end })
end
FollowMove("stopped halfway, then on", { works = true, during = function(W)
	W.Run(0.25)
	StopAndGo(W)
end })
FollowMove("a fight in between: ready in it too", { works = true, during = function(W, _, T)
	W.Move(false) W.Run(1)
	W.Fight(true) W.Run(1)
	T.Expect(W.cvars.cameraSmoothStyle == "1", "style " .. W.cvars.cameraSmoothStyle .. " in a fight")
	W.Fight(false) W.Run(1)
	T.Expect(W.cvars.cameraSmoothStyle == "1", "not ready again after the fight")
	W.Move(true)
end })
-- Settled behind you, then a turn key while walking: Follow Turns' own hold and glide, with the game's follow off meanwhile.
FollowMove("a turn once it has settled is ours", { works = true, run = 10, during = function(W, me, T)
	W.Run(3) W.Move(false) W.Run(1) W.Move(true) W.Run(1)
	W.Key("TurnLeftStart")
	for _ = 1, math.floor(0.5 / W.TICK + 0.5) do me.facing = me.facing + 120 * W.TICK W.Tick() end
	W.Key("TurnLeftStop")
	return { W.cvars.cameraSmoothStyle, math.abs(WrapDeg(T.cam.yaw)) }
end, after = function(T, at)
	T.Expect(at[1] == "0" and at[2] > 30, ("ours did not hold the view in the turn (style %s, %.0f deg off)"):format(at[1], at[2]))
	end })
-- Run qb2bc, walk 3: a turn key tapped between the drag and the first step (ours holds and glides that turn, not the drag).
for _, wait in ipairs({ 0, 0.3, 1.5 }) do
	FollowMove(("a turn key tapped %.1f s before the first step"):format(wait), { works = true, during = function(W, me, T)
		W.Move(false) W.Run(2)
		W.Press("left", 180) W.Run(0.5) W.Let("left") W.Run(0.8)
		W.Key("TurnLeftStart")
		for _ = 1, math.floor(0.2 / W.TICK + 0.5) do me.facing = me.facing + 120 * W.TICK W.Tick() end
		W.Key("TurnLeftStop")
		W.Run(wait)
		W.Move(true) W.Run(2.3) -- (up to 180 off at 90 a second)
		return math.abs(WrapDeg(T.cam.yaw))
	end, after = function(T, off)
		T.Expect(off < 2, ("still %.0f deg off 2.3 s into the walk"):format(off))
	end })
end
-- No camera picked at all: the camera decisions sleep, Follow while moving still gets ready.
FollowMove("no camera picked", { works = true, during = function(W, _, T)
	local ns = T.ns
	W.Move(false)
	ns.db.followMoveOn = false
	W.Run(1)
	T.Expect(W.cvars.cameraSmoothStyle == "0", "yours not back with the switch off")
	ns.TriggerAnyRow = function() return false end
	ns.db.shoulderCam, ns.db.loginZoom, ns.db.skyrideCam = false, false, false
	if ns.BumpSettings then ns.BumpSettings() end
	ns.AnyCameraWantedAgain()
	W.Run(3)
	T.Expect(not ns.DirectorLive(), "the camera decisions did not sleep: this scene proves nothing")
	ns.db.followMoveOn = true
	W.Run(1.5)
	T.Expect(W.cvars.cameraSmoothStyle == "1", "not ready with no camera picked")
	W.Press("left", 120) W.Run(0.5) W.Let("left") W.Run(1)
	W.Move(true)
end })
-- Enable Cameras off: the whole tab is off with it, so yours comes back.
FollowMove("Enable Cameras off gives yours back", { moveOn = false, during = function(W, _, T)
	local ns = T.ns
	W.Move(false)
	ns.db.followMoveOn = true
	W.Run(1.5)
	T.Expect(W.cvars.cameraSmoothStyle == "1", "not ready before")
	ns.db.cameraModes = false
	if ns.BumpSettings then ns.BumpSettings() end
	W.Run(1.5)
	T.Expect(W.cvars.cameraSmoothStyle == "0", "yours not back with Enable Cameras off")
end, own = true })

-- A turn key while the game's own swing is bringing the view round (2026-12-24: "what if we turn while the game's zoom
-- back behind you is still turning"). The view is dragged about 90 off with the mouse (ours does not know the angle), you
-- walk, the swing starts, and a turn key (a tap or a hold, left or right) comes at some second of it: before the swing,
-- early, midway, as it ends, in its tail. The game's swing may carry on for a tail after its style is put back (W.followTail,
-- not measured). Judged: the view moving AWAY from behind you after the key is up (wrong way: the glide of ours working from
-- an angle the game's swing had changed), the fastest single frame, and where it ends. Compared before the way was chosen
-- (Camera.lua, MoveFollowQuiet; 48 scenes each): the swing cut at the key and ours at once: wrong way in 33 (85 deg, 164
-- deg/s); cut at the key, ours waiting the tail: 13; no swing for 3 s after a key: 33; the swing kept through the key and
-- ours out while it runs and its tail: 0, fastest 45 deg/s. Only the last is here.
local function SwingTurn(tail, keyAt, left, holdFor)
	local label = ("tail %.1f key at %.1f %s %s"):format(tail, keyAt, left and "left" or "right", holdFor > 0.5 and "hold" or "tap")
	Scenario("swingturn " .. label, { maxTurn = 260, settle = 10, settings = function(db)
		db.runOrbit, db.walkOrbit = false, false
		db["tabOn:Shoulder Cam/page:followturns"] = true
		db.followAnyAlways = true
		db.followAnyWait, db.followAnySpeed, db.followAnyChase, db.followAnyDrift = 0, 40, 30, 3
		db.followMoveOn, db.followMoveRespect = false, true -- (on below, once your style is set)
		db.outsideCineCameras = true
		db.idleOrbit, db.cozyOrbit = false, false
	end }, function(T)
		local W, me, cam = T.W, T.me, T.cam
		W.gameFollow, W.followTail = true, tail
		W.cvars.cameraSmoothStyle = "0"
		T.ns.db.followMoveOn = true
		W.Run(14)
		W.Press("left", 180) W.Run(0.5) W.Let("left") W.Run(2.5)
		local off0 = math.abs(WrapDeg(cam.yaw))
		local released, prevAbs, grow, peak, prevYaw = false, nil, 0, 0, cam.yaw
		local prev = W.AfterTick
		W.AfterTick = function()
			prev()
			local a = math.abs(WrapDeg(cam.yaw))
			peak = math.max(peak, math.abs(WrapDeg(cam.yaw - prevYaw)) / W.TICK)
			prevYaw = cam.yaw
			if released and prevAbs and a > prevAbs then grow = grow + (a - prevAbs) end
			prevAbs = a
		end
		W.Move(true)
		W.Run(keyAt)
		local k = left and "TurnLeft" or "TurnRight"
		W.Key(k .. "Start")
		for _ = 1, math.floor(holdFor / W.TICK + 0.5) do
			me.facing = me.facing + (left and 1 or -1) * 120 * W.TICK
			W.Tick()
		end
		W.Key(k .. "Stop")
		released = true
		W.Run(7)
		local final = math.abs(WrapDeg(cam.yaw))
		W.Move(false)
		W.Run(2)
		T.notes[#T.notes + 1] = ("dragged %.0f off; after the key the view moved away from behind %.1f deg; fastest %.0f deg/s; ends %.1f off")
			:format(off0, grow, peak, final)
		T.Expect(off0 > 80, ("the drag left %.0f deg, wanted about 90"):format(off0))
		T.Expect((W.overlap or 0) == 0, ("the game's swing and a turn of ours ran together for %d frames"):format(W.overlap or 0))
		T.Expect(grow <= 1, ("the view moved away from behind you by %.1f deg after the key was up (wrong way)"):format(grow))
		T.Expect(final < 2.5, ("ended %.1f deg off behind you"):format(final))
	end)
end
for _, tail in ipairs({ 0, 0.4, 1 }) do
	for _, keyAt in ipairs({ 0.1, 0.5, 1, 2.4, 3 }) do -- (the swing is over by 1 s at 90, ours back in at 2.5 s)
		for _, left in ipairs({ true, false }) do
			for _, holdFor in ipairs({ 0.2, 1.5 }) do SwingTurn(tail, keyAt, left, holdFor) end
		end
	end
end

-- Follow Turns as you see it (Tools/follow-camera-audit.md, findings 1 to 3): the picture's own motion (W.picture), every
-- frame of it, key changes too. FollowGlitch above leaves the 3 frames after a key change out, which hid the nudge of a
-- short tap. The follow before the one follower (CameraFollower.lua, 2026-12-24) failed ten of these.
-- As filmed (run qed1d): an order shows in the frame it's sent, and the frame the key goes down turns you only a little
-- (0.2 to 0.5 deg in 10 of 12 taps, nothing in 2). Today's nudge on film was 0.7 to 1.9 deg, more than here: the rest isn't explained.
local function FollowSeen(label, opts, body)
	if not body then opts, body = {}, opts end
	-- (maxTurn: all we send, so your own 180 a second taken back out on top of the glide; what you see is judged by Watch.)
	Scenario("follow seen " .. label, { zoomMoves = opts.zoomMoves, tick = 1 / 60, maxTurn = 330, settle = 10, settings = function(db)
		db.runOrbit, db.walkOrbit, db.idleOrbit, db.cozyOrbit = false, false, false, false
		db["tabOn:Shoulder Cam/page:followturns"] = true
		db.followAnyAlways, db.followAnyWait, db.followAnySpeed, db.followAnyChase = true, 0, 40, 30
		db.followAnyCorners, db.followAnySteer, db.followAnyDrift = true, true, 3
		db.followMoveOn, db.followMoveRespect = true, true
		db.followMoveKeys = opts.keys or false -- (When you stop, but in the "keys:" scenes)
		db.outsideCineCameras = true
	end }, function(T)
		local W, me = T.W, T.me
		W.gameFollow = true
		-- Turns you by `deg` with the key at the game's TurnSpeed (180); returns how far the view went along.
		function T.Turn(deg)
			local from, k = W.picture, deg > 0 and "TurnLeft" or "TurnRight"
			W.Key(k .. "Start")
			me.facing = me.facing + (deg > 0 and 1 or -1) * 0.36
			W.Tick()
			for _ = 1, math.max(1, math.floor(math.abs(deg) / 180 / W.TICK + 0.5)) do
				me.facing = me.facing + (deg > 0 and 1 or -1) * 180 * W.TICK
				W.Tick()
			end
			W.Key(k .. "Stop")
			return math.abs(W.picture - from)
		end
		function T.Click(button) W.Press(button, 0) W.Run(0.1) W.Let(button) end
		function T.Off() return math.abs(WrapDeg(T.cam.yaw)) end
		W.Run(8)
		body(T, W)
	end)
end
-- The picture's motion from here on: its fastest, its biggest change of speed in one frame, its changes of direction.
local function Watch(W)
	local seen = { jump = 0, flips = 0, peak = 0 }
	local last, lastV, sign, prev = W.picture, 0, 0, W.AfterTick
	W.AfterTick = function()
		prev()
		local v = (W.picture - last) / W.TICK
		last = W.picture
		seen.jump, seen.peak = math.max(seen.jump, math.abs(v - lastV)), math.max(seen.peak, math.abs(v))
		lastV = v
		local s = math.abs(v) > 3 and (v > 0 and 1 or -1) or 0
		if s ~= 0 then
			if sign ~= 0 and s ~= sign then seen.flips = seen.flips + 1 end
			sign = s
		end
	end
	return seen
end
for _, frames in ipairs({ 1, 2, 4, 6 }) do
	FollowSeen(("tap %d ms"):format(frames * 1000 / 60 + 0.5), function(T, W)
		local seen = Watch(W)
		T.Turn(frames * 3)
		W.Run(6)
		T.Expect(seen.jump < 15 and seen.flips == 0, ("the picture's speed jumps %.0f deg/s in one frame and it changes direction %d times"):format(seen.jump, seen.flips))
		T.Expect(T.Off() < 0.1, ("ends %.1f deg off"):format(T.Off()))
	end)
end
-- The turns, every frame of them, at three frame rates: never a jerk, and round behind you in good time after the key.
for _, fps in ipairs({ 30, 60, 144 }) do
	for _, c in ipairs({ { 90, 1.8 }, { 180, 2.2 }, { -180, 2.2 } }) do
		FollowSeen(("turn %d at %d fps"):format(c[1], fps), function(T, W)
			W.TICK = 1 / fps
			local seen = Watch(W)
			T.Turn(c[1])
			local keyPeak, up, within = seen.peak, W.now, nil
			for _ = 1, 8 * fps do
				W.Tick()
				if not within and T.Off() < 10 then within = W.now - up end
			end
			T.notes[#T.notes + 1] = ("within 10 deg %.2f s after the key; peak %.0f deg/s with it down, %.0f in all; biggest change of speed %.0f deg/s in a frame")
				:format(within or -1, keyPeak, seen.peak, seen.jump)
			T.Expect(within and within < c[2], ("within 10 deg only %s s after the key"):format(tostring(within)))
			T.Expect(keyPeak <= 76, ("the view whirled at %.0f deg/s with the key down"):format(keyPeak))
			T.Expect(seen.jump * fps < 1200 and seen.flips == 0, ("the picture's speed jumps %.0f deg/s in one frame, %d changes of direction"):format(seen.jump, seen.flips))
			T.Expect(T.Off() < 0.1, ("ends %.1f deg off"):format(T.Off()))
		end)
	end
end
for _, button in ipairs({ "left", "right" }) do
	FollowSeen("a " .. button .. " click while it glides", function(T, W)
		T.Turn(90) W.Run(0.3) T.Click(button) W.Run(12)
		T.Expect(T.Off() < 3, ("left %.0f deg off behind you"):format(T.Off()))
	end)
end
FollowSeen("a click while it glides in mid walk", function(T, W)
	W.Move(true) W.Run(5) T.Turn(90) W.Run(0.3) T.Click("left") W.Run(6)
	T.Expect(T.Off() < 3, ("left %.0f deg off behind you"):format(T.Off()))
	W.Move(false)
end)
-- A real drag is yours: the view stays where you left it while you stand, and the next walk's swing brings it round.
FollowSeen("a drag while it glides stays, till you walk", function(T, W)
	T.Turn(90) W.Run(0.3) W.Press("left", 60) W.Run(0.6) W.Let("left")
	local at = T.Off()
	W.Run(6)
	T.Expect(math.abs(T.Off() - at) < 0.5, ("the view moved %.0f deg after your drag"):format(math.abs(T.Off() - at)))
	W.Move(true) W.Run(3)
	T.Expect(T.Off() < 3, ("left %.0f deg off behind you in the walk"):format(T.Off()))
	T.Expect((W.overlap or 0) == 0, ("the game's swing and ours together for %d frames"):format(W.overlap or 0))
	W.Move(false)
end)
FollowSeen("a walk begun while it glides", function(T, W)
	local seen = Watch(W)
	T.Turn(120) W.Run(0.3) W.Move(true) W.Run(5) W.Move(false)
	T.Expect(T.Off() < 0.1 and seen.flips == 0 and seen.jump < 20, ("ends %.1f deg off, %d changes of direction, a jump of %.0f"):format(T.Off(), seen.flips, seen.jump))
	T.Expect((W.overlap or 0) == 0, ("the game's swing and ours together for %d frames"):format(W.overlap or 0))
end)
-- One of our cameras had the view, you walk off and turn at once. Its sway leaves the view some degrees off (5 to 19 here,
-- the same before the follower), an angle nobody knows: the turn adds nothing to it, and the next walk's swing ends it.
for _, at in ipairs({ 0.3, 1, 2 }) do
	FollowSeen(("a turn %.1f s after walking out of a camera of ours"):format(at), function(T, W)
		W.Emote("SIT")
		T.Expect(T.WaitFor("Vista camera", 6), "the Vista camera never started: this scene proves nothing")
		W.Run(12)
		W.Move(true) W.Run(at)
		local left = T.Off()
		T.Turn(90) W.Run(9)
		T.notes[#T.notes + 1] = ("the view was %.0f deg off as the turn began; the game's swing and ours together for %d frames"):format(left, W.overlap or 0)
		T.Expect(T.Off() < left + 1, ("the turn left the view %.0f deg off, it was %.0f before"):format(T.Off(), left))
		W.Move(false) W.Run(2) W.Move(true) W.Run(3)
		T.Expect(T.Off() < 1, ("still %.0f deg off after the next walk"):format(T.Off()))
		W.Move(false)
	end)
end
-- The camera handed over mid glide, or the tab turned off: nothing left running, your own style back.
FollowSeen("the tab turned off while it glides", function(T, W)
	T.Turn(90) W.Run(0.3)
	T.ns.db["tabOn:Shoulder Cam/page:followturns"] = false
	W.Run(2)
	T.Expect(W.OurTurn() == 0 and T.ns.GetTurnOffset() == 0, "still turning the view with the tab off")
	T.Expect(W.cvars.cameraSmoothStyle == W.YOURS.cameraSmoothStyle, "your Camera Following Style not put back: " .. tostring(W.cvars.cameraSmoothStyle))
end)
FollowSeen("a loading screen while it glides", function(T, W)
	T.Turn(90) W.Run(0.3) W.Loading(3) W.Run(2)
	T.Expect(W.OurTurn() == 0 and T.ns.GetTurnOffset() == 0, "still counting after a loading screen")
	T.cam.yaw = 0
	T.Turn(90) W.Run(5)
	T.Expect(T.Off() < 0.1, ("the next turn ends %.1f deg off"):format(T.Off()))
end)
FollowSeen("a flight taken while it glides", function(T, W)
	T.Turn(90) W.Run(0.3) W.Taxi(true) W.Run(0.3)
	T.Expect(T.ns.GetTurnOffset() == 0, "still counting on a flight")
	W.Taxi(false)
end)
FollowSeen("a click while it glides, then a walk", function(T, W)
	T.Turn(90) W.Run(0.3) T.Click("left") W.Run(2) W.Move(true) W.Run(4) W.Move(false) W.Run(3)
	T.Expect(T.Off() < 3, ("left %.0f deg off behind you"):format(T.Off()))
end)
FollowSeen("a fight while it glides that ends in mid walk", function(T, W)
	W.Move(true) W.Run(5) T.Turn(90) W.Run(0.3) W.Fight(true) W.Run(8) W.Fight(false) W.Run(10)
	T.Expect(T.Off() < 3, ("left %.0f deg off behind you"):format(T.Off()))
	W.Move(false)
end)
-- In a fight (the user, 2026-12-24): as out of one, and never a stale angle played back after it.
FollowSeen("a fight begins while it glides: not a hitch", function(T, W)
	local seen = Watch(W)
	T.Turn(90) W.Run(0.3) W.Fight(true) W.Run(3)
	T.Expect(T.Off() < 0.1 and seen.jump < 20 and seen.flips == 0, ("%.1f deg off in the fight, a jump of %.0f, %d changes of direction"):format(T.Off(), seen.jump, seen.flips))
	W.Fight(false) W.Run(4)
end)
for _, walking in ipairs({ false, true }) do
	FollowSeen("a turn in a fight, " .. (walking and "walking" or "standing"), function(T, W)
		W.Fight(true) if walking then W.Move(true) end W.Run(4)
		local went = T.Turn(90)
		W.Run(5)
		T.Expect(went < 25 and T.Off() < 0.1, ("the view went %.0f of 90 deg along with the key and ends %.1f off"):format(went, T.Off()))
		W.Fight(false) if walking then W.Move(false) end
	end)
end
FollowSeen("a walk in a fight after a drag comes round", function(T, W)
	W.Fight(true) W.Run(1) W.Press("left", 100) W.Run(0.8) W.Let("left") W.Run(1)
	T.Expect(T.Off() > 70, "the drag did not turn the view: this scene proves nothing")
	W.Move(true) W.Run(3)
	T.Expect(T.Off() < 1, ("still %.0f deg off after 3 s of walking"):format(T.Off()))
	W.Move(false) W.Fight(false)
end)
-- (You moved the view in the fight: its end moves nothing. Before, a flick under 0.25 s counted as a click, and the angle
-- from before the fight was glided off a view that wasn't there any more.)
for name, move in pairs({
	drag = function(W) W.Press("left", 100) W.Run(0.6) W.Let("left") end,
	flick = function(W) W.Press("left", 400) W.Run(0.2) W.Let("left") end,
	["both buttons"] = function(W) W.Press("left", 100) W.Run(0.1) W.Press("right", 100) W.Run(0.1) W.Let("right")
		W.cam.yourYawRate = 100 W.Run(0.6) W.Let("left") end,
}) do
	FollowSeen("the view moved in a fight (" .. name .. ") stays as it ends", function(T, W)
		T.Turn(90) W.Run(0.1) W.Fight(true) W.Run(3)
		move(W) W.Run(1)
		local at = T.Off()
		T.Expect(at > 50, "the view was not moved: this scene proves nothing")
		W.Fight(false) W.Run(8)
		T.Expect(math.abs(T.Off() - at) < 0.5, ("the fight's end moved the view %.0f deg"):format(math.abs(T.Off() - at)))
	end)
end
FollowSeen("steering with the mouse while it glides", function(T, W)
	T.Turn(90) W.Run(0.1)
	W.Press("right", 0) -- (what we turned stays between you and the view: ours to take back)
	for _ = 1, 9 do T.me.facing = T.me.facing + 3 W.Tick() end
	W.Let("right") W.Run(5)
	T.Expect(T.Off() < 1, ("%.0f deg off after steering"):format(T.Off()))
end)
-- The right button held with some of our own turn still in the view (2026-12-26, a player: "press W and hold right mouse
-- button ... it runs at 40 degrees left"). The view comes round while it's held, never turning you, softly.
local function SteerHome(T, W, label, move)
	T.Expect(T.Off() > 20, label .. ": nothing left in the view: this scene proves nothing")
	local facing, seen = T.me.facing, Watch(W)
	W.Press("right", 0)
	if move then W.Move(true) end
	W.Run(3)
	T.Expect(T.Off() < 1, ("%s: running %.0f deg off with the button held"):format(label, T.Off()))
	T.Expect(T.me.facing == facing, label .. ": you were turned")
	T.Expect(seen.flips == 0 and seen.peak < 200 and seen.jump < 25, ("%s: the way round turned back %d times, fastest %.0f deg/s, a jump of %.0f"):format(label, seen.flips, seen.peak, seen.jump))
	W.Let("right") W.Run(4)
	T.Expect(T.Off() < 1, ("%s: %.0f deg off once let go"):format(label, T.Off()))
	if move then W.Move(false) end
	W.Run(1) T.Turn(60) W.Run(5)
	T.Expect(T.Off() < 1 and T.ns.GetTurnOffset() == 0, ("%s: %.0f deg off after the next turn"):format(label, T.Off()))
	T.Expect(W.cvars.cameraSmoothStyle ~= nil and not T.ns.FollowTurnsLost(), label .. ": the angle still counts as lost")
end
FollowSeen("steer: pressed in mid glide, running", function(T, W) T.Turn(90) W.Run(0.1) SteerHome(T, W, "running", true) end)
FollowSeen("steer: pressed in mid glide, standing", function(T, W) T.Turn(-90) W.Run(0.1) SteerHome(T, W, "standing") end)
FollowSeen("steer: pressed in a walk", function(T, W)
	W.Move(true) W.Run(4) T.Turn(90) W.Run(0.1) SteerHome(T, W, "in a walk") W.Move(false)
end)
FollowSeen("steer: pressed in a fight", function(T, W)
	W.Fight(true) W.Run(1) T.Turn(90) W.Run(0.1) SteerHome(T, W, "in a fight", true) W.Fight(false)
end)
FollowSeen("steer: Follow Turns off by then", function(T, W)
	T.Turn(90) W.Run(0.1)
	local real = T.ns.FollowAnywhereOn
	T.ns.FollowAnywhereOn = function() return false end W.Run(1)
	T.Expect(T.Off() > 20, "nothing left in the view: this scene proves nothing")
	W.Press("right", 0) W.Move(true) W.Run(3)
	T.Expect(T.Off() < 1, ("running %.0f deg off with the button held"):format(T.Off()))
	W.Let("right") W.Move(false)
	T.ns.FollowAnywhereOn = real
end)
FollowSeen("steer: turning with the mouse all along", function(T, W)
	T.Turn(90) W.Run(0.1) W.Move(true) W.Press("right", 80) W.Run(3)
	T.Expect(T.Off() < 1, ("%.0f deg off with the button held"):format(T.Off()))
	W.Let("right") W.Run(4) W.Move(false)
	T.Expect(T.Off() < 1, ("%.0f deg off once let go"):format(T.Off()))
end)
FollowSeen("steer: a quick flick", function(T, W)
	T.Turn(90) W.Run(0.1) W.Press("right", 400) W.Run(0.1) W.Let("right") W.Run(5)
	T.Expect(T.Off() < 1, ("%.0f deg off"):format(T.Off()))
end)
FollowSeen("steer: let go partway", function(T, W)
	T.Turn(90) W.Run(0.1) W.Press("right", 0) W.Run(0.5) W.Let("right")
	T.Expect(T.Off() > 5, "already home: this scene proves nothing")
	W.Run(5)
	T.Expect(T.Off() < 1, ("%.0f deg off"):format(T.Off()))
end)
FollowSeen("steer: both buttons", function(T, W)
	T.Turn(90) W.Run(0.1) W.Press("left", 0) W.Press("right", 0) W.Move(true) W.Run(3)
	T.Expect(T.Off() < 1, ("running %.0f deg off with both held"):format(T.Off()))
	W.Let("left") W.Let("right") W.Move(false) W.Run(4)
	T.Expect(T.Off() < 1, ("%.0f deg off once let go"):format(T.Off()))
end)
FollowSeen("steer: the right one let go, the left one drags on", function(T, W)
	T.Turn(90) W.Run(0.1) W.Press("left", 0) W.Press("right", 0) W.Run(0.4) W.Let("right")
	local flips = T.cam.flips
	W.cam.yourYawRate = 60 W.Run(1) W.Let("left") W.Run(1)
	T.Expect(T.cam.flips - flips <= 1, ("ours turned the view %d times against your drag"):format(T.cam.flips - flips))
	T.Expect(T.Off() > 20, "nothing left in the view: this scene proves nothing")
	W.Press("right", 0) W.Move(true) W.Run(3)
	T.Expect(T.Off() < 1, ("running %.0f deg off with the button held"):format(T.Off()))
	W.Let("right") W.Move(false)
end)
FollowSeen("steer: stopped by /cine panic, nothing moves", function(T, W)
	T.Turn(90) W.Run(0.1)
	local real = T.ns.IsSuspended
	T.ns.IsSuspended = function() return true end W.Run(1)
	local flips = T.cam.flips
	W.Press("right", 0) W.Run(2) W.Let("right") W.Run(1)
	T.Expect(T.cam.flips == flips, "we turned the view")
	T.ns.IsSuspended = real
end)
FollowSeen("steer: a click in mid glide", function(T, W)
	T.Turn(90) W.Run(0.1) T.Click("right") W.Run(5)
	T.Expect(T.Off() < 0.1, ("%.0f deg off"):format(T.Off()))
end)
FollowSeen("steer: nothing of ours in the view, nothing sent", function(T, W)
	W.Press("left", 100) W.Run(0.8) W.Let("left") W.Run(1)
	local flips = T.cam.flips or 0
	W.Press("right", 60) W.Move(true) W.Run(3) W.Let("right") W.Move(false) W.Run(1)
	T.Expect((T.cam.flips or 0) == flips, "we turned the view")
	T.Expect(T.Off() < 1, ("%.0f deg off"):format(T.Off()))
end)
local function Held(T)
	local went = T.Turn(90)
	T.Expect(went < 25,("the view went %.0f of the 90 deg along with the key"):format(went))
end
FollowSeen("a turn standing", function(T) Held(T) end)
FollowSeen("a turn 4 s into a walk", function(T, W) W.Move(true) W.Run(4) Held(T) W.Move(false) end)
FollowSeen("a turn 1 s into the first walk", function(T, W) W.Move(true) W.Run(1) Held(T) W.Move(false) end)
FollowSeen("a turn 1 s into the 5th short walk", function(T, W)
	for _ = 1, 4 do W.Move(true) W.Run(2) W.Move(false) W.Run(1) end
	W.Move(true) W.Run(1) Held(T) W.Move(false)
end)

-- Steering with the right button leaves the view behind you, so no wait for a swing of the game's after it (2026-12-27, the
-- user's clip: a turn 1.9 s into a run took the view along, the next one was followed). A left drag keeps its wait.
local STEERED = {
	{ "steered in the last walk", function(_, W)
		W.Move(true) W.Run(4) W.Press("right", 90) W.Run(0.6) W.Let("right") W.Run(1) W.Move(false) W.Run(3) W.Move(true)
	end },
	{ "steered standing", function(_, W) W.Press("right", 90) W.Run(0.6) W.Let("right") W.Run(1) W.Move(true) end },
	{ "steered in this walk", function(_, W) W.Move(true) W.Run(4) W.Press("right", 90) W.Run(0.6) W.Let("right") end },
	{ "held straight ahead, no turn", function(_, W) W.Press("right", 0) W.Move(true) W.Run(4) W.Let("right") end },
	{ "both buttons, the right one let go first", function(_, W)
		W.Press("left", 0) W.Press("right", 60) W.Move(true) W.Run(3) W.Let("right") W.Run(0.1) W.Let("left")
	end },
	{ "both buttons, the left one let go first", function(_, W)
		W.Press("left", 0) W.Press("right", 60) W.Move(true) W.Run(3) W.Let("left") W.Run(0.1) W.Let("right")
	end },
	{ "dragged, then steered", function(_, W)
		W.Press("left", 100) W.Run(0.8) W.Let("left") W.Run(1) W.Press("right", 40) W.Run(0.6) W.Let("right") W.Run(1) W.Move(true)
	end },
	{ "steered while the game swings a drag back", function(_, W)
		W.Press("left", 100) W.Run(0.8) W.Let("left") W.Run(1) W.Move(true) W.Run(0.3) W.Press("right", 40) W.Run(0.5) W.Let("right")
	end },
}
for _, c in ipairs(STEERED) do
	for _, at in ipairs({ 0.3, 1.9 }) do
		FollowSeen(("steered: %s, a turn %.1f s later"):format(c[1], at), function(T, W)
			c[2](T, W)
			W.Run(at)
			T.Expect(W.now > 0 and T.Off() < 1, ("%.0f deg off before the turn: this scene proves nothing"):format(T.Off()))
			local seen = Watch(W)
			local went = T.Turn(90)
			T.Expect(went < 25, ("the view went %.0f of the 90 deg along with the key"):format(went))
			W.Run(5)
			T.Expect(T.Off() < 0.1 and seen.flips == 0, ("ends %.1f deg off, %d changes of direction"):format(T.Off(), seen.flips))
			T.Expect((W.overlap or 0) == 0, ("the game's swing and ours together for %d frames"):format(W.overlap or 0))
			W.Move(false)
		end)
	end
end
-- Camera comes back: When you stop (followMoveHold, 2026-12-27; runs q4a21 and q3dc4). The game swings a view dragged in mid
-- run back as the button is let go (W.dragSwings); held, it stays till you stop, and your next run brings it round.
do
	local function Drag(W, secs) W.Press("left", 100) W.Run(secs or 0.9) W.Let("left") end
	local function Held(label, body, right)
		FollowSeen("hold: " .. label, function(T, W)
			W.dragSwings = true
			T.ns.db.followMoveHold = not right
			function T.Next(what) -- you stop, the view stays; you run again, it comes round
				W.Move(false) W.Run(0.1)
				T.Expect(W.cvars.cameraSmoothStyle == "1", (what or "") .. " the game's follow was not on again as you stopped")
				local off = T.Off()
				W.Run(1)
				T.Expect(math.abs(T.Off() - off) < 1, "the view moved as you stood")
				W.Move(true) W.Run(2.7)
				T.Expect(T.Off() < 2, ("%s still %.0f deg off 2.7 s into the next run"):format(what or "", T.Off()))
			end
			body(T, W)
			T.Expect((W.overlap or 0) == 0, ("the game's swing and ours together for %d frames"):format(W.overlap or 0))
			W.Move(false)
		end)
	end
	local function Stays(T, W, least, secs)
		W.Run(0.1)
		local off = T.Off()
		T.Expect(off > least, ("only %.0f deg off after the drag"):format(off))
		W.Run(secs or 4)
		T.Expect(math.abs(T.Off() - off) < 1, ("the view went from %.0f to %.0f deg off, still running"):format(off, T.Off()))
	end
	Held("Right away, as ever", function(T, W)
		W.Move(true) W.Run(3.5) Drag(W) W.Run(2)
		T.Expect(T.Off() < 2, ("still %.0f deg off"):format(T.Off()))
	end, true)
	Held("dragged in mid run", function(T, W)
		W.Move(true) W.Run(3.5) Drag(W) Stays(T, W, 80) T.Next()
	end)
	Held("dragged twice, and again in the next run", function(T, W)
		W.Move(true) W.Run(3.5) Drag(W, 0.5) Stays(T, W, 40, 1) Drag(W, 0.6) Stays(T, W, 95, 2) T.Next("first:")
		W.Run(1) Drag(W) Stays(T, W, 80, 2) T.Next("second:")
	end)
	Held("a flick shorter than a click", function(T, W)
		W.Move(true) W.Run(3.5) W.Press("left", 200) W.Run(0.15) W.Let("left") Stays(T, W, 25, 2) T.Next()
	end)
	Held("dragged as the run's own swing goes", function(T, W)
		Drag(W, 1.2) W.Run(1) W.Move(true) W.Run(0.4) Drag(W, 0.6) Stays(T, W, 60) T.Next()
	end)
	Held("a click does not cut the run's own swing", function(T, W)
		Drag(W, 1.2) W.Run(1) W.Move(true) W.Run(0.4) T.Click("left") W.Run(2.5)
		T.Expect(T.Off() < 2, ("a click left the view %.0f deg off"):format(T.Off()))
	end)
	Held("you set off with the view in your hand", function(T, W)
		W.Press("left", 100) W.Run(0.6) W.Move(true) W.Run(0.5) W.Let("left") Stays(T, W, 80) T.Next()
	end)
	Held("the right button first, the left one drags on", function(T, W)
		W.Move(true) W.Run(3.5) W.Press("right", 0) W.Run(0.4) W.Press("left", 0) W.Run(0.3) W.Let("right")
		W.cam.yourYawRate = 100 W.Run(0.8) W.Let("left") Stays(T, W, 60) T.Next()
	end)
	Held("steering with the right button is no drag", function(T, W)
		W.Move(true) W.Run(3.5) W.Press("right", 60) W.Run(0.8) W.Let("right") W.Run(0.3)
		T.Expect(W.cvars.cameraSmoothStyle == "1", "steering held the view")
	end)
	Held("a turn key after the drag", function(T, W)
		W.Move(true) W.Run(3.5) Drag(W) W.Run(0.3)
		local off, went = T.Off(), T.Turn(60)
		T.Expect(went < 25, ("the view went %.0f of the 60 deg along with the key"):format(went))
		W.Run(5)
		T.Expect(math.abs(T.Off() - off) < 1, ("%.0f deg off before the turn, %.0f after its glide"):format(off, T.Off()))
		T.Expect(W.cvars.cameraSmoothStyle == "0", "the glide's end gave the game's follow back in mid run")
		Drag(W, 0.3) Stays(T, W, 60, 1) T.Next()
	end)
	Held("a turn still gliding as you drag", function(T, W)
		W.Move(true) W.Run(3.5) T.Turn(90) W.Run(0.1) Drag(W) Stays(T, W, 40) T.Next()
	end)
	Held("a fight begins and ends", function(T, W)
		W.Move(true) W.Run(3.5) Drag(W) W.Fight(true) Stays(T, W, 80, 2) W.Fight(false) W.Run(1)
		T.Expect(T.Off() > 80, "the fight's end moved the view") T.Next()
	end)
	Held("a stop of one frame", function(T, W)
		W.Move(true) W.Run(3.5) Drag(W) Stays(T, W, 80, 1) W.Move(false) W.Tick() W.Tick() W.Move(true) W.Run(2.7)
		T.Expect(T.Off() < 2, ("still %.0f deg off"):format(T.Off()))
	end)
	Held("Follow Turns off in mid hold gives yours back", function(T, W)
		W.Move(true) W.Run(3.5) Drag(W) W.Run(0.5)
		T.ns.db["tabOn:Shoulder Cam/page:followturns"] = false
		T.ns.FollowTurnsAsk() W.Run(1.5)
		T.Expect(W.cvars.cameraSmoothStyle == "0" and T.ns.db.savedCVars.cameraSmoothStyle == nil, "yours not back")
		W.Move(false) W.Run(0.5)
		T.ns.db["tabOn:Shoulder Cam/page:followturns"] = true
		T.ns.FollowTurnsAsk() W.Run(1.5)
		T.Expect(W.cvars.cameraSmoothStyle == "1", "not ready again")
	end)
	Held("a loading screen in the run, its stop never told", function(T, W)
		W.Move(true) W.Run(3.5) Drag(W) W.Run(0.5)
		W.me.moving, T.ns.playerMoving = false, false
		W.Run(2)
		T.Expect(W.cvars.cameraSmoothStyle == "1", "not ready again after it")
	end)
	Held("your own style kept (Respect Blizzard setting off)", function(T, W)
		T.ns.db.followMoveRespect = false
		W.Move(true) W.Run(3.5) Drag(W) W.Run(0.5)
		T.Expect(T.ns.YourFollowStyle() == "0", "yours reads " .. T.ns.YourFollowStyle()) T.Next()
	end)
end
-- Camera comes back: When you turn (followMoveKeys, 2026-12-28). A view dragged stays, for any number of runs, till a turn
-- key goes down; the next run brings it round.
do
	local function Drag(W, secs) W.Press("left", 100) W.Run(secs or 0.9) W.Let("left") W.Run(0.3) end
	local function Keys(label, body)
		FollowSeen("keys: " .. label, { keys = true }, function(T, W)
			W.dragSwings = true
			function T.Stays(secs, what) -- a run: the view as it was, all through it
				local off = T.Off()
				T.Expect(off > 40, ("%s only %.0f deg off to begin with"):format(what or "", off))
				W.Move(true)
				for _ = 1, 4 do
					W.Run((secs or 4) / 4)
					T.Expect(math.abs(T.Off() - off) < 1, ("%s the view went from %.0f to %.0f deg off in the run"):format(what or "", off, T.Off()))
				end
				W.Move(false) W.Run(1)
				T.Expect(math.abs(T.Off() - off) < 1, (what or "") .. " the view moved at the stop")
			end
			function T.Comes(what)
				W.Move(true) W.Run(2.7)
				T.Expect(T.Off() < 2, ("%s still %.0f deg off 2.7 s into the run"):format(what or "", T.Off()))
				W.Move(false) W.Run(1)
			end
			body(T, W)
			T.Expect((W.overlap or 0) == 0, ("the game's swing and ours together for %d frames"):format(W.overlap or 0))
			W.Move(false)
		end)
	end
	Keys("dragged standing, three runs", function(T, W) Drag(W) T.Stays(4, "1:") T.Stays(4, "2:") T.Stays(4, "3:") end)
	Keys("off again at once, a run of 0.1 s first", function(T, W)
		Drag(W) W.Move(true) W.Run(0.1) W.Move(false) W.Tick() T.Stays()
	end)
	Keys("dragged standing, a turn key, a run", function(T, W) Drag(W) T.Turn(40) W.Run(1) T.Comes() end)
	Keys("dragged standing, a run, a tap, a run", function(T, W) Drag(W) T.Stays() T.Turn(5) W.Run(0.5) T.Comes() end)
	Keys("a tap and off in the same moment", function(T, W) Drag(W) T.Turn(5) T.Comes() end)
	Keys("dragged in mid run", function(T, W)
		W.Move(true) W.Run(3.5) Drag(W) local off = T.Off() W.Run(3)
		T.Expect(math.abs(T.Off() - off) < 1, "moved in the run it was dragged in")
		W.Move(false) W.Run(1) T.Stays() T.Turn(20) W.Run(0.5) T.Comes()
	end)
	Keys("a turn key in mid run", function(T, W)
		Drag(W) W.Move(true) W.Run(0.6)
		local off, went = T.Off(), T.Turn(60)
		T.Expect(went < 25, ("the view went %.0f of the 60 deg along with the key"):format(went))
		W.Run(5)
		T.Expect(math.abs(T.Off() - off) < 1, ("%.0f deg off before the turn, %.0f after its glide"):format(off, T.Off()))
		W.Move(false) W.Run(0.5) T.Comes()
	end)
	Keys("a turn key, then a drag", function(T, W) T.Turn(60) W.Run(4) Drag(W) T.Stays() end)
	Keys("a drag, a turn key, a drag again", function(T, W) Drag(W) T.Turn(20) W.Run(0.5) Drag(W, 0.5) T.Stays() end)
	Keys("dragged, then steered with the right button", function(T, W)
		Drag(W) W.Press("right", 60) W.Run(0.8) W.Let("right") W.Run(0.3)
		T.Expect(T.Off() < 2 and W.cvars.cameraSmoothStyle == "1", ("%.0f deg off, style %s"):format(T.Off(), W.cvars.cameraSmoothStyle))
		T.Turn(90) W.Run(4) W.Move(true) W.Run(3)
		T.Expect(T.Off() < 2, "a turn after steering didn't come round")
	end)
	Keys("both buttons to run", function(T, W)
		Drag(W) W.Press("left", 0) W.Press("right", 0) W.Move(true) W.Run(2) W.Let("right") W.Let("left") W.Move(false) W.Run(0.5)
		T.Expect(T.Off() < 2, ("%.0f deg off"):format(T.Off()))
	end)
	Keys("you set off with the view in your hand", function(T, W)
		W.Press("left", 100) W.Run(0.6) W.Move(true) W.Run(0.5) W.Let("left")
		local off = T.Off() W.Run(3)
		T.Expect(math.abs(T.Off() - off) < 1, "moved in that run")
		W.Move(false) W.Run(1) T.Stays()
	end)
	Keys("clicks write nothing", function(T, W)
		local writes = W.cvarWrites.cameraSmoothStyle or 0
		for _ = 1, 5 do T.Click("left") W.Run(0.4) end
		T.Expect((W.cvarWrites.cameraSmoothStyle or 0) == writes, "a click wrote the game's follow")
		T.Expect(W.cvars.cameraSmoothStyle == "1", "a click counted as a drag")
	end)
	Keys("a click after the turn key", function(T, W) Drag(W) T.Turn(20) W.Run(0.5) T.Click("left") W.Run(0.3) T.Comes() end)
	Keys("a fight in the middle", function(T, W)
		Drag(W) W.Fight(true) T.Stays(3, "in it:") W.Fight(false) W.Run(1) T.Stays(3, "after it:") T.Turn(20) W.Run(0.5) T.Comes()
	end)
	Keys("Follow Turns off and on", function(T, W)
		local key = "tabOn:Shoulder Cam/page:followturns"
		Drag(W) T.ns.db[key] = false T.ns.FollowTurnsAsk() W.Run(1.5)
		T.Expect(W.cvars.cameraSmoothStyle == "0" and T.ns.db.savedCVars.cameraSmoothStyle == nil, "yours not back")
		T.ns.db[key] = true T.ns.FollowTurnsAsk() W.Run(1.5) T.Stays()
	end)
	Keys("a loading screen", function(T, W)
		Drag(W) W.Fire("PLAYER_ENTERING_WORLD") W.Run(1)
		T.Expect(W.cvars.cameraSmoothStyle == "1", "not ready again after it")
	end)
	Keys("another pick made, standing", function(T, W)
		Drag(W) T.ns.db.followMoveKeys = false W.Run(1.5)
		T.Expect(W.cvars.cameraSmoothStyle == "1", "When you stop: not ready") T.Comes()
	end)
	Keys("Right away wins", function(T, W)
		T.ns.db.followMoveHold = false
		Drag(W) T.Comes("standing:") W.Move(true) W.Run(3.5) Drag(W) W.Run(2)
		T.Expect(T.Off() < 2, ("in mid run: still %.0f deg off"):format(T.Off()))
	end)
	Keys("your own style kept (Respect Blizzard setting off)", function(T, W)
		T.ns.db.followMoveRespect = false
		Drag(W) T.Expect(T.ns.YourFollowStyle() == "0", "yours reads " .. T.ns.YourFollowStyle()) T.Stays()
	end)
end
-- What still waits: the view was left off you, and the game swings it back.
for _, c in ipairs({
	{ "dragged standing", function(_, W) W.Press("left", 100) W.Run(0.8) W.Let("left") W.Run(1) W.Move(true) end },
	{ "both buttons, then the left one drags on", function(_, W)
		W.Press("left", 0) W.Press("right", 0) W.Run(0.5) W.Let("right") W.cam.yourYawRate = 90 W.Run(0.8) W.Let("left") W.Run(1) W.Move(true)
	end },
	{ "steered, then dragged", function(_, W)
		W.Press("right", 60) W.Run(0.5) W.Let("right") W.Run(0.3) W.Press("left", 100) W.Run(0.8) W.Let("left") W.Run(1) W.Move(true)
	end },
}) do
	FollowSeen("still waits: " .. c[1], function(T, W)
		c[2](T, W)
		T.Expect(T.Off() > 40, "the view was not off: this scene proves nothing")
		W.Run(0.3)
		T.Expect(T.ns.MoveFollowQuiet(GetTime()), "no wait after a drag")
		T.Turn(60)
		T.Expect((W.overlap or 0) == 0, ("the game's swing and ours together for %d frames"):format(W.overlap or 0))
		W.Run(5)
		T.Expect(T.Off() < 1, ("ends %.1f deg off"):format(T.Off()))
		T.Expect(not T.ns.MoveFollowQuiet(GetTime()), "the wait never ends")
		W.Move(false)
	end)
end

-- The angle lost (2026-12-25, the user's screenshot: "no matter how i turn the camera it always points my character left"):
-- each of these left the view 64 to 80 degrees off through every turn key. Dragged: a turn on the spot leaves the picture
-- where it is, the next walk brings it round. A glide cut short: its angle is kept, the next turn key glides it home.
local function Waits(T, W, label)
	T.Expect(T.Off() > 50, label .. ": the view was not off: this scene proves nothing")
	T.Expect(T.Turn(40) < 4, label .. ": the view went along with the turn")
	local from = W.picture
	W.Run(4)
	T.Expect(math.abs(W.picture - from) < 1, ("%s: the view moved %.0f deg by itself"):format(label, W.picture - from))
	local seen = Watch(W)
	W.Move(true) W.Run(4)
	T.Expect(T.Off() < 1, ("%s: still %.0f deg off after 4 s of walking"):format(label, T.Off()))
	T.Expect(seen.flips == 0 and seen.peak < 155, ("%s: the way round turned back %d times, fastest %.0f deg/s"):format(label, seen.flips, seen.peak))
	T.Turn(60) W.Run(5) W.Move(false) W.Run(1) T.Turn(-60) W.Run(5)
	T.Expect(T.Off() < 1, ("%s: %.0f deg off after the next turns"):format(label, T.Off()))
end
-- Follow Turns off for a while, 0.1 s after a turn of 90 (as CineMode ending does); meanwhile() runs with it off.
local function CutShort(T, W, meanwhile)
	T.Turn(90) W.Run(0.1)
	local real = T.ns.FollowAnywhereOn
	T.ns.FollowAnywhereOn = function() return false end W.Run(1)
	if meanwhile then meanwhile() end
	T.ns.FollowAnywhereOn = real W.Run(1)
	T.Expect(T.Off() > 50, "the glide was not cut short: this scene proves nothing")
end
FollowSeen("lost: dragged standing", function(T, W)
	W.Press("left", 100) W.Run(0.8) W.Let("left") W.Run(3)
	Waits(T, W, "dragged")
end)
FollowSeen("lost: dragged in mid walk, waits for the next one", function(T, W)
	W.Move(true) W.Run(4) W.Press("left", 100) W.Run(0.8) W.Let("left") W.Run(5) T.Turn(60) W.Run(5) W.Move(false) W.Run(1)
	Waits(T, W, "dragged walking")
end)
FollowSeen("lost: dragged in mid glide, the key still down", function(T, W)
	W.Key("TurnLeftStart") for _ = 1, 40 do T.me.facing = T.me.facing + 3 W.Tick() end
	W.Press("left", 100) for _ = 1, 40 do T.me.facing = T.me.facing + 3 W.Tick() end
	W.Let("left") for _ = 1, 20 do T.me.facing = T.me.facing + 3 W.Tick() end
	W.Key("TurnLeftStop") W.Run(2) W.Move(true) W.Run(4)
	T.Expect(T.Off() < 1, ("%.0f deg off after 4 s of walking"):format(T.Off()))
	W.Move(false)
end)
FollowSeen("lost: Follow while moving off, turns glide as ever", function(T, W)
	T.ns.db.followMoveOn = false T.ns.MoveFollowCheck()
	W.Press("left", 100) W.Run(0.8) W.Let("left") W.Run(1)
	local off = T.Off()
	T.Turn(60) W.Run(6)
	T.Expect(math.abs(T.Off() - off) < 1, ("%.0f deg off, was %.0f"):format(T.Off(), off))
end)
FollowSeen("kept: cut short, the next turn key glides it home", function(T, W)
	CutShort(T, W)
	local seen = Watch(W)
	T.Turn(-20) W.Run(6)
	T.Expect(T.Off() < 1, ("still %.0f deg off after a turn key"):format(T.Off()))
	T.Expect(seen.peak < 200, ("the way round ran at %.0f deg/s"):format(seen.peak))
	W.Move(true) W.Run(1) Held(T) W.Move(false)
end)
FollowSeen("kept: Follow Turns still off, your own follow style on, a walk", function(T, W)
	CutShort(T, W, function()
		W.cvars.cameraSmoothStyle = "1" W.Run(0.5) W.Move(true) W.Run(5)
		T.Expect(T.Off() < 1, ("still %.0f deg off after 5 s of walking"):format(T.Off()))
		W.Move(false) W.cvars.cameraSmoothStyle = "0"
		T.Off = function() return 90 end -- (CutShort's own check at its end: brought round here already)
	end)
end)
FollowSeen("kept: turned while it was off", function(T, W)
	CutShort(T, W, function() T.Turn(70) W.Run(1) end)
	T.Turn(30) W.Run(6)
	T.Expect(T.Off() < 1, ("still %.0f deg off after a turn key"):format(T.Off()))
end)
FollowSeen("kept: a walk first brings it round", function(T, W)
	CutShort(T, W)
	W.Move(true) W.Run(4)
	T.Expect(T.Off() < 1, ("still %.0f deg off after 4 s of walking"):format(T.Off()))
	T.Turn(60) W.Run(5) W.Move(false)
	T.Expect(T.Off() < 1, ("%.0f deg off after the next turn"):format(T.Off()))
end)
FollowSeen("kept: dragged since, so it waits for the walk", function(T, W)
	CutShort(T, W, function() W.Press("left", 100) W.Run(0.3) W.Let("left") W.Run(1) end)
	Waits(T, W, "cut short, then dragged")
end)
FollowSeen("kept: a camera of ours had the view since, so it is forgotten", function(T, W)
	CutShort(T, W, function() T.ns.activeCam = "test" T.ns.MoveFollowCheck() T.ns.activeCam = nil end)
	T.Expect(select(2, T.ns.FollowTurnsLost()) == nil and T.ns.FollowTurnsLost() ~= nil, "the angle was still kept")
end)
FollowSeen("not lost: a reload with the view off", function(T, W)
	W.Press("left", 100) W.Run(0.8) W.Let("left") W.Run(1) W.Loading(3) W.Run(2)
	T.Turn(40) W.Run(5)
	T.Expect(T.Off() < 1, ("%.0f deg off"):format(T.Off()))
end)
FollowSeen("not lost: steering with the right button, clicks, both buttons", function(T, W)
	local function Steer() for _ = 1, 40 do T.me.facing = T.me.facing + 2 W.Tick() end end
	W.Press("right", 0) Steer() W.Let("right") W.Run(1)
	T.Turn(60) W.Run(5)
	W.Press("left", 0) W.Run(0.1) W.Press("right", 0) Steer() W.Let("right") W.Run(0.05) W.Let("left") W.Run(1)
	T.Turn(60) W.Run(5)
	T.Click("left") T.Click("right") T.Turn(-60) W.Run(5)
	T.Expect(T.Off() < 1, ("%.0f deg off"):format(T.Off()))
end)
FollowSeen("not lost: a drag, then steering puts it behind you", function(T, W)
	W.Press("left", 100) W.Run(0.8) W.Let("left") W.Run(1)
	W.Press("right", 0) for _ = 1, 20 do T.me.facing = T.me.facing + 2 W.Tick() end W.Let("right") W.Run(1)
	T.Turn(60) W.Run(5)
	T.Expect(T.Off() < 1, ("%.0f deg off"):format(T.Off()))
end)
FollowSeen("not lost: a drag, then a walk", function(T, W)
	W.Press("left", 100) W.Run(0.8) W.Let("left") W.Run(1)
	W.Move(true) W.Run(4) T.Turn(60) W.Run(5) W.Move(false) W.Run(1) T.Turn(60) W.Run(5)
	T.Expect(T.Off() < 1, ("%.0f deg off"):format(T.Off()))
end)

-- Random turns, clicks, walks, fights and scrolls on top of each other. Our count must be where the view really is, every
-- frame, as long as nothing but a turn moved it; with drags in it too (even seeds), a quiet walk at the end brings the
-- view behind you whatever came before.
for seed = 1, 12 do
	FollowSeen(("random %d"):format(seed), { zoomMoves = true }, function(T, W)
		local state, drags, did, worst, worstAt = seed * 7919, seed % 2 == 0, {}, 0, "?"
		local function Rand(n)
			state = (state * 1103515245 + 12345) % 2147483648
			return math.floor(state / 65536) % n + 1
		end
		W.TICK = 1 / (seed % 3 == 0 and 30 or seed % 3 == 1 and 60 or 144)
		local prev, lastPicture, fastest = W.AfterTick, W.picture, 0
		W.AfterTick = function()
			prev()
			local apart = math.abs(WrapDeg(T.ns.GetTurnOffset() + T.cam.yaw))
			if apart > worst then worst, worstAt = apart, ("%.2f after %s"):format(W.now - 1000, did[#did] or "nothing") end
			local v = math.abs(W.picture - lastPicture) / W.TICK
			lastPicture = W.picture
			fastest = math.max(fastest, v) -- (in a fight too: it runs there)
		end
		for _ = 1, 25 do
			local n = Rand(drags and 9 or 8)
			if n <= 3 then
				local deg = (Rand(2) == 1 and 1 or -1) * (Rand(3) == 1 and Rand(200) or Rand(40))
				did[#did + 1] = "turn " .. deg
				T.Turn(deg)
			elseif n == 4 then
				did[#did + 1] = "click"
				T.Click(Rand(2) == 1 and "left" or "right")
			elseif n <= 6 then
				did[#did + 1] = "walk " .. tostring(not T.me.moving)
				W.Move(not T.me.moving)
			elseif n == 7 then
				did[#did + 1] = "fight " .. tostring(not T.me.combat)
				W.Fight(not T.me.combat)
			elseif n == 8 then
				did[#did + 1] = "scroll"
				W.Scroll(Rand(2) == 1 and 1 or -1)
			else
				did[#did + 1] = "drag"
				W.Press("left", Rand(2) == 1 and 90 or -90) W.Run(0.3 + Rand(10) / 10) W.Let("left")
			end
			W.Run(Rand(20) / 10)
		end
		W.Fight(false) W.Move(false)
		W.Run(14)
		if not drags then
			T.Expect(worst < 0.5, ("our count was %.1f deg from where the view is (%s)"):format(worst, worstAt))
			T.Expect(T.Off() < 0.1, ("ends %.1f deg off"):format(T.Off()))
			T.Expect(fastest < 145, ("the picture went round at %.0f deg/s"):format(fastest))
		end
		W.Move(true) W.Run(4) W.Move(false) W.Run(1)
		T.Expect(T.Off() < 1, ("%.0f deg off after a quiet walk"):format(T.Off()))
		T.notes[#T.notes + 1] = table.concat(did, "; ")
	end)
end

-- Follow Turns, the messy 180s (2026-12-23, "sometimes a 180 doesn't bring the camera round"): a list of events
-- (a key turn, a wait, the mouse on the camera, auto-run off), then 30 s of hands off. Measures where the view
-- ends (behind you is 0), how long after your last key it took, the longest stall (the view away from behind
-- you and not moving, after the glide began), and any overshoot. mustEnd = false: the scene itself ends the follow.
local function FollowSeq(label, camName, events, opts)
	opts = opts or {}
	Scenario("seq " .. label, { maxTurn = 260, settle = 10, tick = opts.tick, settings = function(db)
		db.runOrbit, db.walkOrbit = false, false
		db["tabOn:Shoulder Cam/page:followturns"] = true
		db.followAnyAlways, db.followAnyWait, db.followAnySpeed = true, opts.wait or 0, 40
		db.followAnyCorners = opts.corners == true
		db.outsideCineCameras = true
		db.idleOrbit, db.cozyOrbit = false, false
	end }, function(T)
		local W, me, cam = T.W, T.me, T.cam
		if camName == "walk" then W.Key("ToggleRun") me.walkMode = true end
		if camName ~= "any" then W.AutoRun(true) end
		if camName == "any" and opts.moving then W.Move(true) end
		W.Run(14)
		local samples, prev = {}, W.AfterTick
		W.AfterTick = function()
			prev()
			samples[#samples + 1] = { t = W.now, off = WrapDeg(-cam.yaw), v = W.OurTurn() }
		end
		local lastRelease, grabbed = W.now, false
		for _, e in ipairs(events) do
			if e.turn then
				local rate = e.rate or 120
				local k = e.turn > 0 and "TurnLeft" or "TurnRight"
				W.Key(k .. "Start")
				for _ = 1, math.floor(math.abs(e.turn) / rate / W.TICK + 0.5) do
					me.facing = me.facing + (e.turn > 0 and 1 or -1) * rate * W.TICK
					W.Tick()
				end
				W.Key(k .. "Stop")
				lastRelease = W.now
			elseif e.mouse then
				grabbed = true
				W.Press("left", 0) W.Run(e.mouse) W.Let("left")
			elseif e.startRun then
				W.AutoRun(true)
			elseif e.fight ~= nil then
				W.Fight(e.fight)
			elseif e.stopRun then
				W.AutoRun(false)
			elseif e.run then
				W.Run(e.run)
			end
		end
		W.Run(30)
		local startI
		for i, s in ipairs(samples) do if s.t >= lastRelease then startI = i break end end
		local first = samples[startI]
		local peakOff, settled, stall, stallStart, wasMoving = 0, nil, 0, nil, false
		for i = startI, #samples do
			local s = samples[i]
			peakOff = math.max(peakOff, math.abs(s.off))
			if not settled and i > startI + 10 and math.abs(s.off) < 2.0 then settled = s.t - lastRelease end
			if math.abs(s.v) > 1 then wasMoving = true end
			if wasMoving and math.abs(s.off) > 5 and math.abs(s.v) < 1 then
				stallStart = stallStart or s.t
				stall = math.max(stall, s.t - stallStart)
			else
				stallStart = nil
			end
		end
		local final = samples[#samples].off
		-- (How long after your last key until the view is within half, a quarter, a tenth and a few degrees of behind you.)
		local marks, reach = { 0.5, 0.25, 0.1 }, {}
		for _, share in ipairs(marks) do
			for i = startI, #samples do
				if math.abs(samples[i].off) <= math.abs(first.off) * share then reach[#reach + 1] = ("%.1fs"):format(samples[i].t - lastRelease) break end
			end
		end
		T.notes[#T.notes + 1] = ("at your last key the view was %.0f deg off; half way %s, a quarter %s, a tenth %s; settled %s; ends %.1f deg off; longest stall %.1fs")
			:format(first.off, reach[1] or "-", reach[2] or "-", reach[3] or "-", settled and ("%.1fs"):format(settled) or "never", final, stall)
		if opts.mustEnd ~= false and not grabbed then
			T.Expect(math.abs(final) < 1.6, ("the view ended %.1f deg off behind you"):format(final))
			T.Expect(not settled or settled < (opts.within or 14), ("took %.1fs to come round"):format(settled or 0))
			T.Expect(stall < (opts.stallMax or 1.5), ("stalled %.1fs, off by more than 5 deg and not moving"):format(stall))
		end
	end)
end
for _, c in ipairs({ "run", "walk", "any" }) do
	FollowSeq(c .. " 180 two taps, 0.3 s apart", c, { { turn = 90 }, { run = 0.3 }, { turn = 90 } })
	FollowSeq(c .. " 180 two taps, 0.9 s apart", c, { { turn = 90 }, { run = 0.9 }, { turn = 90 } })
	FollowSeq(c .. " 180 two taps, 1.8 s apart", c, { { turn = 90 }, { run = 1.8 }, { turn = 90 } })
	FollowSeq(c .. " 180 then 180 back at once", c, { { turn = 180 }, { run = 0.2 }, { turn = -180 } })
	FollowSeq(c .. " 180 then 180 back mid glide", c, { { turn = 180 }, { run = c == "walk" and 3 or 1.8 }, { turn = -180 } })
	FollowSeq(c .. " 180 then 90 more mid glide", c, { { turn = 180 }, { run = c == "walk" and 3 or 1.8 }, { turn = 90 } })
	FollowSeq(c .. " 180 fast key 240/s", c, { { turn = 180, rate = 240 } })
	FollowSeq(c .. " 180 at 30 fps", c, { { turn = 180 } }, { tick = 1 / 30 })
	FollowSeq(c .. " 180 at 15 fps", c, { { turn = 180 } }, { tick = 1 / 15 })
	FollowSeq(c .. " 200 turn", c, { { turn = 200 } })
	FollowSeq(c .. " 270 turn", c, { { turn = 270 } })
	FollowSeq(c .. " 360 spin", c, { { turn = 360 } })
	FollowSeq(c .. " 180 right", c, { { turn = -180 } })
	FollowSeq(c .. " 180 in 3 taps", c, { { turn = 60 }, { run = 0.4 }, { turn = 60 }, { run = 0.4 }, { turn = 60 } })
	FollowSeq(c .. " left 120 then right 300", c, { { turn = 120 }, { run = 0.5 }, { turn = -300 } })
	FollowSeq(c .. " 180, mouse grabs the view mid glide", c, { { turn = 180 }, { run = c == "walk" and 3 or 1.8 }, { mouse = 0.5 } }, { mustEnd = false })
end
FollowSeq("any 180 while walking by hand", "any", { { turn = 180 } }, { moving = true })
for _, c in ipairs({ "run", "walk" }) do
	FollowSeq(c .. " 180 then auto-run stops mid glide", c, { { turn = 180 }, { run = 0.8 }, { stopRun = true } }, { stallMax = 0.3 }) -- (its When it ends plays along with the glide)
	FollowSeq(c .. " 180 then a fight mid glide", c, { { turn = 180 }, { run = 0.8 }, { fight = true }, { run = 6 }, { fight = false } }, { stallMax = 0.3 })
	FollowSeq(c .. " starts mid glide", "any", { { turn = 180 }, { run = 0.4 }, { startRun = true } }, { stallMax = 0.3 })
end

Scenario("sit / stand flapping", { maxStarts = 14 }, function(T)
	local W = T.W
	for _ = 1, 6 do
		W.Emote("SIT")
		W.Run(1.2)
		W.Move(true) W.Run(0.4) W.Move(false)
		W.Run(0.6)
	end
end)

Scenario("afk on/off flapping with drags", { maxStarts = 14 }, function(T)
	local W = T.W
	for i = 1, 6 do
		W.AFK(true)
		W.Run(2.5)
		if i % 2 == 0 then W.Press("left", 30) W.Run(0.5) W.Let("left") end
		W.AFK(false)
		W.Run(0.7)
	end
end)

Scenario("hearth cast twice in a row (cancel, recast)", function(T)
	local W = T.W
	W.Cast(HEARTH, 10)
	T.Expect(T.WaitFor("Tele camera", 3), "the Tele camera never started")
	W.Run(2)
	W.CastEnd("stop")
	W.Run(1)
	W.Cast(HEARTH, 10)
	local took = T.WaitFor("Tele camera", 9)
	T.Expect(took, "the Tele camera didn't start for the recast")
	if took then
		T.notes[#T.notes + 1] = ("recast: Tele after %.1fs"):format(took)
		T.Expect(took <= 2.5, ("a recast's Tele camera started %.1fs into the cast"):format(took))
	end
	W.Run(10 - (took or 9))
	W.CastEnd("done")
	W.Loading()
end)

Scenario("sit in a fight (no start), fight ends", function(T)
	local W = T.W
	W.Fight(true)
	W.Emote("SIT")
	W.Run(5)
	T.Expect(T.Count("camera script .- started") == 0, "a scene started in a fight")
	W.Fight(false)
	W.Run(70)
	T.notes[#T.notes + 1] = ("after the fight: %d scene starts"):format(T.Count("camera script .- started"))
end)

Scenario("sit, gamepad right stick turns the camera (no cast)", function(T)
	local W = T.W
	W.Pad(true)
	W.Emote("SIT")
	T.Expect(T.WaitFor("Vista camera", 3), "the Vista camera never started")
	W.Run(6)
	W.Stick("LEFT", true)
	W.Run(3)
	W.Stick("LEFT", false)
	W.Run(8)
end)

Scenario("mouse held as the trigger comes on, then let go", function(T)
	local W = T.W
	W.Press("left", 20)
	W.Run(1)
	W.Emote("SIT")
	W.Run(3)
	T.Expect(T.Count("camera script .- started") == 0, "a scene started with your mouse down on the camera")
	W.Let("left")
	local took = T.WaitFor("Vista camera", 20)
	T.Expect(took, "the scene never started after you let the mouse go")
	T.notes[#T.notes + 1] = took and ("started %.1fs after letting go"):format(took)
	W.Run(5)
end)

Scenario("Escape menu open as the trigger comes on, then closed", function(T)
	local W = T.W
	Window(T, true)
	W.Run(1)
	W.AFK(true)
	W.Run(4)
	T.Expect(T.Count("camera script .- started") == 0, "a scene started with a window open")
	Window(T, false)
	T.Expect(T.WaitFor("AFK camera", 5), "the AFK camera never started after the window closed")
	W.Run(5)
end)

Scenario("sit, then AFK, then hearth (three scenes in a row)", function(T)
	local W = T.W
	W.Emote("SIT")
	T.Expect(T.WaitFor("Vista camera", 3), "the Vista camera never started")
	W.Run(10)
	W.AFK(true)
	local took = T.WaitFor("AFK camera", 15)
	T.notes[#T.notes + 1] = took and ("AFK camera took over after %.1fs"):format(took) or "AFK camera never took over from Vista"
	W.Run(10)
	W.Cast(HEARTH, 10)
	took = T.WaitFor("Tele camera", 10)
	T.Expect(took, "the Tele camera never took over")
	if took then T.Expect(took <= 2.5, ("the Tele camera started %.1fs into the 10s cast"):format(took)) end
	W.Run(10 - (took or 10))
	W.CastEnd("done")
	W.Loading()
	W.AFK(false)
end)

Scenario("fishing, clicking the bobber and recasting", function(T)
	local W = T.W
	for i = 1, 3 do
		W.Cast(7620, 20, true)
		if i == 1 then T.Expect(T.WaitFor("Fish camera", 3), "the Fish camera never started") end
		W.Run(8)
		W.Press("right", 0) -- a quick right-click on the bobber
		W.Run(0.1)
		W.Let("right")
		W.CastEnd("stop")
		W.Run(1.5)
	end
	T.Expect(T.Count("Fish camera started") == 1, ("the Fish camera started %d times over 3 casts"):format(T.Count("Fish camera started")))
	T.Expect(T.Count("Fish camera ended") == 0, "the Fish camera ended while you fished")
end)

Scenario("quest giver's window, accept, walk off", function(T)
	local W = T.W
	W.Quest("QUEST_DETAIL")
	local took = T.WaitFor("Quest camera", 6)
	T.Expect(took, "the Quest camera never started at a quest giver")
	T.notes[#T.notes + 1] = took and ("Quest camera after %.1fs"):format(took)
	W.Run(8)
	W.Quest("accept")
	W.Run(4)
	W.Move(true) W.Run(3) W.Move(false)
end)

Scenario("quest giver's window, you drag mid-conversation", function(T)
	local W = T.W
	W.Quest("QUEST_DETAIL")
	T.Expect(T.WaitFor("Quest camera", 6), "the Quest camera never started at a quest giver")
	W.Run(4)
	W.Press("left", 40)
	W.Run(2)
	W.Let("left")
	W.Run(6)
	T.Expect(T.Count("Quest camera started") == 1, "the Quest camera started over after you took the camera")
	W.Quest("accept")
	W.Run(2)
	W.Move(true) W.Run(4) W.Move(false)
end)

Scenario("quest giver's window, three quests in a row", function(T)
	local W = T.W
	for i = 1, 3 do
		W.Quest("QUEST_DETAIL")
		if i == 1 then T.Expect(T.WaitFor("Quest camera", 6), "the Quest camera never started at a quest giver") end
		W.Run(4)
		W.Quest("accept")
		W.Run(0.6)
	end
	T.Expect(T.Count("Quest camera started") == 1, ("the Quest camera started %d times for one conversation"):format(T.Count("Quest camera started")))
	W.Run(6)
	W.Move(true) W.Run(3) W.Move(false)
end)

Scenario("quest giver's window, a fight starts", function(T)
	local W = T.W
	W.Quest("QUEST_DETAIL")
	T.Expect(T.WaitFor("Quest camera", 6), "the Quest camera never started at a quest giver")
	W.Run(5)
	W.Fight(true)
	W.Quest("accept")
	W.Run(8)
	W.Fight(false)
end)

Scenario("death, you drag the camera", function(T)
	local W = T.W
	T.me.dead = true
	W.Fire("PLAYER_DEAD")
	T.Expect(T.WaitFor("Death camera", 8), "the Death camera never started")
	W.Run(6)
	W.Press("left", 40)
	W.Run(2)
	W.Let("left")
	W.Run(15)
	T.me.dead, T.me.ghost = false, true
	W.Fire("PLAYER_ALIVE")
	W.Run(5)
end)

Scenario("hearth during the AFK camera, cancelled (the turn goes all the way back)", function(T)
	local W = T.W
	W.AFK(true)
	T.Expect(T.WaitFor("AFK camera", 3), "the AFK camera never started")
	W.Run(12)
	W.Cast(HEARTH, 10)
	local took = T.WaitFor("Tele camera", 10)
	T.Expect(took and took <= 1, ("the Tele camera started %s s into the cast"):format(tostring(took)))
	W.Run(4)
	W.AFK(false)
	W.Move(true)
	W.CastEnd("stop")
	W.Run(3)
	W.Move(false)
	W.Run(3)
	T.Expect(math.abs(T.cam.yaw) < 3 and math.abs(T.cam.pitch) < 3,
		("the camera was left turned %.0f, tilted %.0f after the cancelled cast"):format(T.cam.yaw, T.cam.pitch))
end)

Scenario("sit, a fight starts mid-scene", function(T)
	local W = T.W
	W.Emote("SIT")
	T.Expect(T.WaitFor("Vista camera", 3), "the Vista camera never started")
	W.Run(10)
	W.Fight(true)
	W.Run(6)
	W.Fight(false)
end)

-- NPCs talking round you, for the Chat camera: C_ChatBubbles stood in for, so
-- the addon's own bubble reading runs. Say(name, text, bearing, secs): a line
-- whose bubble shows secs, the speaker bearing degrees to the right of where
-- the view started (off the screen's side past 45, as the game still lists
-- it). stats: how far ours turned, in how many moves, and the last turning.
local function Talkers(T)
	local W, cam = T.W, T.cam
	local bubbles = {}
	local talk = { turned = 0, moves = 0, lastTurnAt = nil, reads = 0 }
	rawset(WorldFrame, "GetWidth", function() return 1920 end)
	rawset(WorldFrame, "GetHeight", function() return 1080 end)
	rawset(WorldFrame, "GetEffectiveScale", function() return 1 end)
	W.cvars.cameraFov = "90"
	C_ChatBubbles = { GetAllChatBubbles = function()
		talk.reads = talk.reads + 1
		local list = {}
		for _, b in ipairs(bubbles) do if W.now < b.untilAt then list[#list + 1] = b.frame end end
		return list
	end }
	function talk.Say(name, text, bearing, secs)
		local b = { untilAt = W.now + (secs or 6) }
		local label = { GetObjectType = function() return "FontString" end, GetText = function() return text end,
			IsObjectType = function(_, kind) return kind == "FontString" end, IsForbidden = function() return false end }
		b.frame = { GetObjectType = function() return "Frame" end, IsForbidden = function() return false end,
			IsShown = function() return true end, IsVisible = function() return true end,
			GetEffectiveScale = function() return 1 end, GetChildren = function() end, GetRegions = function() return label end,
			GetCenter = function()
				local angle = (bearing - cam.yaw + 180) % 360 - 180
				local x = math.abs(angle) < 80 and math.tan(math.rad(angle)) or (angle > 0 and 6 or -6)
				return 960 + 960 * x, 600
			end }
		bubbles[#bubbles + 1] = b
		W.Fire("CHAT_MSG_MONSTER_SAY", text, name)
	end
	function talk.Off(bearing) return math.abs((bearing - cam.yaw + 180) % 360 - 180) end
	local after, last, was = W.AfterTick, cam.yaw, false
	W.AfterTick = function()
		after()
		local step = math.abs(cam.yaw - last)
		last = cam.yaw
		talk.turned = talk.turned + step
		local on = step > 0.004 -- (0.2 a second: past the creep a move starts with)
		if on and not was then talk.moves = talk.moves + 1 end
		if on then talk.lastTurnAt = W.now end
		was = on
	end
	W.Run(4) -- (stood still long enough for NPCs chatting nearby)
	return talk
end

-- (The user's retail log, 2026-12-13: "chat cam seems to be wilding out". A
-- speaker off screen was looked for in eight 45 degree hops, on long after
-- their bubble had gone, and again for each line of two taking turns.)
Scenario("chat, the speaker on screen", function(T)
	local W, talk = T.W, Talkers(T)
	talk.Say("Anna", "Hello there", 20)
	T.Expect(T.WaitFor("Chat camera", 1), "the Chat camera never started")
	W.Run(12)
	T.Expect(talk.turned > 3 and talk.turned < 40, ("turned %.0f degrees to someone 20 off"):format(talk.turned))
	W.Run(20)
	T.Expect(T.Count("Chat camera ended") == 1, "still playing 32 seconds after the last line (Over after 20)")
end)
for _, side in ipairs({ { "right", 100 }, { "left", -100 } }) do
	Scenario("chat, the speaker off screen to the " .. side[1], function(T)
		local W, talk = T.W, Talkers(T)
		talk.Say("Anna", "Over here", side[2], 9)
		T.Expect(T.WaitFor("Chat camera", 1), "the Chat camera never started")
		W.Run(14)
		T.Expect(talk.Off(side[2]) < 25, ("left %.0f degrees off them"):format(talk.Off(side[2])))
		T.Expect(talk.turned < 170, ("turned %.0f degrees to someone 100 off"):format(talk.turned))
		T.Expect(talk.moves <= 3, ("%d separate turns to find them"):format(talk.moves))
		T.Expect(T.stats.maxTurn <= 31, ("looked round at %.0f degrees a second"):format(T.stats.maxTurn))
	end)
end
Scenario("chat, off screen and gone before they're found", function(T)
	local W, talk = T.W, Talkers(T)
	local from, at = T.cam.yaw, W.now
	talk.Say("Anna", "Bye", 170, 4)
	T.Expect(T.WaitFor("Chat camera", 1), "the Chat camera never started")
	W.Run(16)
	T.Expect(talk.turned < 180, ("turned %.0f degrees for someone gone"):format(talk.turned))
	T.Expect(math.abs(T.cam.yaw - from) < 3, ("left %.0f degrees round, not back where it was"):format(T.cam.yaw - from))
	T.Expect((talk.lastTurnAt or at) - at < 12, ("still turning %.0f s after the line"):format((talk.lastTurnAt or at) - at))
	W.Run(16)
	T.Expect(T.Count("Chat camera ended") == 1, "still playing 32 seconds after the last line (Over after 20)")
end)
Scenario("chat, two off screen taking turns, gone each time", function(T)
	local W, talk = T.W, Talkers(T)
	for i = 1, 8 do
		talk.Say(i % 2 == 1 and "Anna" or "Bert", "Line " .. i, i % 2 == 1 and 170 or -170, 4)
		W.Run(8)
	end
	T.Expect(T.Count("Chat camera started") == 1, "the Chat camera never started, or over again")
	T.Expect(talk.turned < 360, ("turned %.0f degrees in all (once each)"):format(talk.turned))
	T.notes[#T.notes + 1] = ("turned %.0f degrees in %d moves, bubbles looked at %d times"):format(talk.turned, talk.moves, talk.reads)
end)
Scenario("chat, someone on screen talks mid look round", function(T)
	local W, talk = T.W, Talkers(T)
	talk.Say("Anna", "Over here", 170, 9)
	T.Expect(T.WaitFor("Chat camera", 1), "the Chat camera never started")
	W.Run(4)
	local bearing = T.cam.yaw + 30
	talk.Say("Bert", "No, here", bearing, 9)
	W.Run(9)
	T.Expect(talk.Off(bearing) < 25, ("left %.0f degrees off who's talking now"):format(talk.Off(bearing)))
end)

-- (ChatCam.lua's let-go as you moved held the zoom back out till you'd walked
-- off; its script left you at chatCamDistance. 2026-12-13.)
Scenario("chat, you walk off mid talk", function(T)
	local W, talk = T.W, Talkers(T)
	talk.Say("Anna", "Hello there", 10, 9)
	T.Expect(T.WaitFor("Chat camera", 1), "the Chat camera never started")
	W.Run(8)
	T.Expect(T.cam.zoom < T.startZoom - 3, "it never zoomed in")
	W.Move(true)
	W.Run(12)
	T.Expect(math.abs(T.cam.zoom - T.startZoom) < 0.75, ("still at %.1f yards after walking 12 s"):format(T.cam.zoom))
	W.Move(false)
end)
Scenario("chat, you scroll in, then walk off", { zoomMoves = true }, function(T)
	local W, talk = T.W, Talkers(T)
	talk.Say("Anna", "Hello there", 10, 9)
	T.Expect(T.WaitFor("Chat camera", 1), "the Chat camera never started")
	W.Run(6)
	W.Scroll(-2)
	W.Run(2)
	local yours = T.cam.zoom
	W.Move(true)
	W.Run(12)
	T.Expect(math.abs(T.cam.zoom - yours) < 0.75, ("your zoom of %.1f yards went to %.1f"):format(yours, T.cam.zoom))
	W.Move(false)
end)

-- Random moments, one after another, checked the same way.
local function Fuzz(seed)
	return function(T)
		local W, me = T.W, T.me
		local state = seed
		local function Rand(n) -- (its own generator: the addon uses math.random too)
			state = (state * 1103515245 + 12345) % 2147483648
			return state % n + 1
		end
		local did = {}
		local actions = {
			function() W.Emote("SIT") return "sit" end,
			function() W.Emote("DANCE") return "dance" end,
			function() if not me.cast then W.Cast(HEARTH, 10) return "hearth" end end,
			function() if me.cast then W.CastEnd(Rand(2) == 1 and "done" or "stop") return "cast end" end end,
			function() W.AFK(not me.afk) return "afk " .. tostring(me.afk) end,
			function() W.Move(not me.moving) return "move " .. tostring(me.moving) end,
			function() if not me.left then W.Press("left", 30) else W.Let("left", Rand(6) == 1) end return "left " .. tostring(me.left) end,
			function() if not me.right then W.Press("right", 30) else W.Let("right", Rand(6) == 1) end return "right " .. tostring(me.right) end,
			function() W.Scroll(Rand(2) == 1 and -2 or 2) return "scroll" end,
			function() W.Fight(not me.combat) return "fight " .. tostring(me.combat) end,
			function() if not me.cast then W.Taxi(not me.taxi) return "taxi " .. tostring(me.taxi) end end,
			function() W.Loading() return "loading" end,
			function() Window(T, Rand(2) == 1) return "window" end,
			function() W.Key("JumpOrAscendStart") return "jump" end,
		}
		for _ = 1, 60 do
			local what = actions[Rand(#actions)]()
			if what then did[#did + 1] = ("%.1f %s"):format(W.now - 1000, what) end
			W.Run(Rand(40) / 10)
		end
		Window(T, false)
		if me.moving then W.Move(false) end
		T.notes[#T.notes + 1] = table.concat(did, "; ")
	end
end

local seed = tonumber(seedArg) or 1
local count = tonumber(countArg) or 40
if which == "fuzz" then
	for i = seed, seed + count - 1 do
		Play("fuzz " .. i, { zoomMoves = true, maxStarts = 60, consolePort = i % 4 == 0, maxTurn = 400, maxTilt = 200,
			maxZoomRate = 60 }, Fuzz(i))
	end
else
	-- (part2/6: every sixth scenario from the second, so "all" can run as six at once, Tools/offline/many.py.
	-- part2/6:follow_seen: every sixth of those with "follow seen" in their name, _ for a space.)
	local part, parts, only = which:match("^part(%d+)/(%d+):?(.*)$")
	only = only and only:gsub("_", " ")
	local i = 0
	for _, name in ipairs(order) do
		local mine = part and name:find(only, 1, true)
		if mine then i = i + 1 end
		if which == "all" or mine and (i - part) % parts == 0 or name == which or name:find(which, 1, true) then
			Play(name, S[name].opts, S[name].body)
		end
	end
	if which:match("^fuzz (%d+)$") then
		local i = tonumber(which:match("^fuzz (%d+)$"))
		Play("fuzz " .. i, { zoomMoves = true, maxStarts = 60, consolePort = i % 4 == 0, maxTurn = 400, maxTilt = 200,
			maxZoomRate = 60 }, Fuzz(i))
	end
end

local bad, known = 0, 0
for _, r in ipairs(results) do
	local ok = #r.fails == 0
	if not ok then bad = bad + 1 end
	if ok and #r.gaps > 0 then known = known + 1 end
	print(("%s  %s  (%d scene starts; max turn %.0f, tilt %.0f deg/s, zoom %.1f y/s)"):format(
		not ok and "FAIL" or #r.gaps > 0 and "KNOWN" or "ok  ", r.name,
		r.starts, r.stats.maxTurn, r.stats.maxTilt or 0, r.stats.maxZoomRate))
	for _, f in ipairs(r.fails) do print("        - " .. f) end
	for _, g in ipairs(r.gaps) do print("        ~ " .. g) end
	if which ~= "fuzz" or not ok then
		for _, n in ipairs(r.notes) do if n then print("        . " .. tostring(n):sub(1, which == "fuzz" and 1500 or 300)) end end
	end
end
if known > 0 then print(("%s: %d known gaps, not fixed yet"):format(client, known)) end
print(("%s: %d of %d failed"):format(client, bad, #results))
