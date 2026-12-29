-- /cine debug followturns: Follow Turns (the Controls page's Follow tab).
--   1 gates  hands off: the tab's switches and Show in row for the standalone feature, read and logged;
--            the status chip's word.
--   2 any    YOUR TURN, one action: stand still (no camera of ours), tap a turn key once; the orbit's turn
--            follow is read every frame: held while you turn, glided back after the Wait.
--   run      YOUR TURN: auto-run, one turn: Follow Turns over the Auto-run Cam, its sway waiting (2026-12-25).
--   walk     the same over the RP Walk Cam. (Their own follow, till that day: proven, qf2a5.)
-- Changes outsideCineCameras and followAnyAlways (put back by the kit).
-- Into CinematicDB.followTurnsTestLog. Dev copy only.
local _, ns = ...

local state0 -- (Live's settled-since stamp)
local CAMS = { run = { word = "Auto-run" }, walk = { word = "RP Walk" } }

-- Each gate of Follow Turns (Camera/FollowTurns.lua, CameraFollower.lua), one by one.
-- Returns a one-line text and the name of the first shut gate (nil: all open).
local function Gates(cam)
	local db = ns.db
	local tabKey = ns.FOLLOW_TURNS_TAB_KEY
	local shut
	local function Gate(name, open)
		if not open and not shut then shut = name end
		return name .. "=" .. (open and "open" or "SHUT")
	end
	local parts = {}
	parts[#parts + 1] = Gate("tab switch", db[tabKey] ~= false and ns.Setting(tabKey) ~= false)
	parts[#parts + 1] = Gate("Controls page", ns.Setting("cameraControls") ~= false)
	local okRow, row = pcall(ns.RowOnNow, ns.FOLLOW_TURNS_ROW, db.followAnyAlways, true)
	parts[#parts + 1] = Gate("Show in row", okRow and row and true or false)
	if cam == "any" then
		parts[#parts + 1] = Gate("no camera of ours in charge (activeCam=" .. tostring(ns.activeCam) .. ")", ns.activeCam == nil)
	end
	parts[#parts + 1] = Gate("mouse off the camera", not (ns.IsMouseOnCamera and ns.IsMouseOnCamera()))
	parts[#parts + 1] = Gate("not mouse steering", not ns.mouseSteering)
	parts[#parts + 1] = Gate("travel not held by a window", not ns.travelHeld)
	local extra = ("row err=%s | FollowAnywhereOn=%s | Always=%s | wait step=%s (%.2f s) | speed step=%s | corners=%s steer=%s"):format(
		okRow and "no" or tostring(row), tostring(ns.FollowAnywhereOn and ns.FollowAnywhereOn()),
		tostring(db.followAnyAlways), tostring(db.followAnyWait), ns.FollowAnywhereWait and ns.FollowAnywhereWait() or 0,
		tostring(db.followAnySpeed), tostring(db.followAnyCorners), tostring(db.followAnySteer))
	return table.concat(parts, ", ") .. " | " .. extra, shut
end

local function Facts()
	local turn = ns.GetTurnDebug and ns.GetTurnDebug() or {}
	return {
		auto = ns.IsAutoRunning and ns.IsAutoRunning() and true or false,
		walking = ns.IsRPWalking and ns.IsRPWalking() and true or false,
		active = ns.activeCam, cine = ns.IsCineModeOn and ns.IsCineModeOn() and true or false,
		playing = ns.PlayingCameraKey and ns.PlayingCameraKey(true),
		keys = turn.keys or "", offset = tonumber(turn.offset) or 0, glide = tonumber(turn.glide) or 0,
	}
end

-- One real turn on a travel camera, whose script plays (q6a70). Since 2026-12-25 the turn is Follow Turns' own
-- (CameraFollower.lua, ns.GetTurnDebug), and the script's sway waits meanwhile (ns.GetFollowerDebug's took).
local function Live(r, cam)
	local c = CAMS[cam]
	r:Set("outsideCineCameras", true)
	r:Set("cameraControls", true)
	r:Set(ns.FOLLOW_TURNS_TAB_KEY, true) r:Set("followAnyAlways", true)
	r:Set("followAnyWait", 0) r:Set("followAnyChase", 30)
	ns.FollowTurnsAsk()
	-- First, hands off: the camera up and settled (auto-run read as such, its camera playing, 3 s of it),
	-- so the turn comes to a camera that has been running a while (the first run turned 1 s after the start).
	local function Ready()
		local f = Facts()
		local on = (cam == "run" and f.auto) or (cam == "walk" and f.walking)
		if on and f.playing == cam then
			state0 = state0 or GetTime()
			if GetTime() - state0 >= 3 then return "ready" end
		else
			state0 = nil
		end
		return nil
	end
	state0 = nil
	r:WaitFor(("YOUR TURN (%s Cam): %s. Keep going, hands off the turn keys: it waits 3 seconds."):format(c.word,
		cam == "run" and "press your auto-run key" or "walk (the walk toggle) and press auto-run"), { check = Ready })
	local samples, state = {}, { keyed = false, peak = 0, glided = false }
	local function Check()
		local now = GetTime()
		local f = Facts()
		local fo = ns.GetFollowerDebug and ns.GetFollowerDebug() or {}
		local travelNow = (cam == "run" and f.auto) or (cam == "walk" and f.walking)
		local keyDown = f.keys ~= ""
		if keyDown then
			state.lastKeyAt = now
			if not state.keyed then
				state.keyed = true
				state.textAtKey, state.shutAtKey = Gates(cam)
				state.facts = ("auto=%s walking=%s activeCam=%s playing=%s cine=%s rides=%s"):format(
					tostring(f.auto), tostring(f.walking), tostring(f.active), tostring(f.playing), tostring(f.cine),
					tostring(ns.CameraScriptRides()))
				state.travelAtKey, state.ridesAtKey = travelNow, ns.CameraScriptRides()
			end
		end
		local off, glide = f.offset, f.glide
		state.peak = math.max(state.peak, math.abs(off))
		if state.keyed and glide ~= 0 then state.glided = true end
		if math.abs(off) > 1 then
			if fo.took then state.waited = true else state.swayedOn = (state.swayedOn or 0) + 1 end
		end
		state.tookAtEnd = fo.took
		-- (A line on each change of what we read, at most ten a second.)
		local line = ("keys=%s off=%.1f glide=%.1f sway waits=%s zoom=%.1f | auto=%s walk=%s cam=%s"):format(
			keyDown and f.keys or "-", off, glide, tostring(fo.took), GetCameraZoom(), tostring(f.auto), tostring(f.walking), tostring(f.active))
		state.t0 = state.t0 or now
		if line ~= state.last and (not state.at or now - state.at >= 0.1) then
			state.last, state.at = line, now
			samples[#samples + 1] = ("%.2f %s"):format(now - state.t0, line)
		end
		-- Done: turned, then 2 s past the last key with the view back, or 12 s with it still off.
		if state.keyed and not keyDown and now - state.lastKeyAt >= 2 then
			if math.abs(off) < 3 and glide == 0 then return "back" end
			if now - state.lastKeyAt >= 12 then return "never came back" end
		end
		return nil
	end
	local how = r:WaitFor(("YOUR TURN (%s Cam): hold a turn key (A or D) ONCE, about a second, and let go. Keep auto-running."):format(c.word),
		{ check = Check })
	for i = 1, math.min(#samples, 120) do r:Log("sample " .. samples[i]) end
	r:Log(("turn read: %s | peak offset %.1f | glide seen %s | travel at the key %s | rides at the key %s | looks with the view off and the sway not waiting %d"):format(
		tostring(how), state.peak, tostring(state.glided), tostring(state.travelAtKey), tostring(state.ridesAtKey), state.swayedOn or 0))
	r:Log("gates at the key: " .. tostring(state.textAtKey))
	r:Log("facts at the key: " .. tostring(state.facts))
	if not state.keyed then
		r:Fail("no turn key was seen (keys read from ns.GetTurnDebug)")
		return
	end
	if not state.travelAtKey then
		r:Fail(("the %s was not on when the key went down: %s"):format(c.word, tostring(state.facts)))
	elseif state.shutAtKey then
		r:Fail(("a gate was shut while the %s turned: %s"):format(c.word, state.shutAtKey))
	else
		r:Verdict(state.ridesAtKey == true, "Follow Turns ran along with the camera's script when the key went down")
		r:Verdict(state.peak > 2, ("the view held while you turned (peak offset %.1f degrees, needs more than 2)"):format(state.peak))
		r:Verdict(state.waited and (state.swayedOn or 0) <= 2, ("the camera's sway waited meanwhile (%d looks it didn't)"):format(state.swayedOn or 0))
		r:Verdict(state.glided and how == "back", ("the view glided back behind you (glide seen %s, ended: %s)"):format(
			tostring(state.glided), tostring(how)))
		r:Verdict(not state.tookAtEnd, "the camera's own sway may go on after it")
		-- (What you saw: our count can't tell where the game's picture really is.)
		local _, seen = r:WaitFor("After that turn, did the camera hold, then glide round behind you smoothly?",
			{ check = function() end, buttons = { "Yes", "Behind, but it looked bad", "Not behind" } })
		r:Verdict(seen == "Yes", "you saw it glide smoothly behind you (" .. tostring(seen) .. ")")
	end
end

-- Follow while turning (followAnyChase): the same, with the key HELD. chase 0 (Off) holds till release; a number
-- starts the glide once the view is that far off, key still down (the glide is read while keys ~= "").
local function LiveChase(r, chase)
	local state = { keyed = false, peak = 0, glideDown = false, offAtGlide = nil, offAtRelease = nil }
	local samples = {}
	local function Check()
		local now = GetTime()
		local f = Facts()
		local keyDown = f.keys ~= ""
		if keyDown then
			state.lastKeyAt, state.keyed = now, true
			state.peak = math.max(state.peak, math.abs(f.offset))
			if f.glide ~= 0 and not state.glideDown then state.glideDown, state.offAtGlide = true, math.abs(f.offset) end
			state.offKeyed = f.offset
		elseif state.keyed and not state.offAtRelease then
			state.offAtRelease = math.abs(state.offKeyed or 0)
		end
		state.t0 = state.t0 or now
		local line = ("keys=%s orbit off=%.1f glide=%.1f"):format(keyDown and f.keys or "-", f.offset, f.glide)
		if line ~= state.last and (not state.at or now - state.at >= 0.1) then
			state.last, state.at = line, now
			samples[#samples + 1] = ("%.2f %s"):format(now - state.t0, line)
		end
		if state.keyed and not keyDown and now - state.lastKeyAt >= 2 then
			if math.abs(f.offset) < 3 and f.glide == 0 then return "back" end
			if now - state.lastKeyAt >= 12 then return "never came back" end
		end
		return nil
	end
	local how = r:WaitFor(("YOUR TURN (Follow while turning, %s): stand still. HOLD a turn key (A or D) for about 2 seconds, then let go."):format(
		chase > 0 and (chase .. " degrees") or "Off"), { check = Check })
	for i = 1, math.min(#samples, 120) do r:Log("sample " .. samples[i]) end
	r:Log(("chase %d: %s | peak %.1f | glide with the key down %s at %s deg off | off at release %s"):format(chase, tostring(how),
		state.peak, tostring(state.glideDown), tostring(state.offAtGlide and ("%.0f"):format(state.offAtGlide)), tostring(state.offAtRelease and ("%.0f"):format(state.offAtRelease))))
	if not state.keyed then r:Fail("no turn key was seen") return end
	if chase > 0 then
		r:Verdict(state.glideDown, "the view started following with the key still down")
		if state.offAtGlide then
			r:Verdict(state.offAtGlide >= chase - 3 and state.offAtGlide <= chase + 30, ("it began at %.0f degrees off (wanted about %d)"):format(state.offAtGlide, chase))
		end
	else
		r:Verdict(not state.glideDown, "Off: the view held till the key was let go")
	end
	r:Verdict(how == "back", "the view came back behind you (" .. tostring(how) .. ")")
end

-- Drift back: you tap a turn key once with a long Wait (the view holds, off behind you); half a second after the key
-- is let go, the test makes the state a fight leaves (ns.TurnDriftTest: the follow stops where it is, the angle kept),
-- and the drift back must glide the view round behind you after its seconds. The log has the addon's own lines.
local function LiveDrift(r, drift)
	local state = { keyed = false, peak = 0, cutAt = nil, offCut = nil, glideAt = nil }
	local samples = {}
	local function Check()
		local now = GetTime()
		local f = Facts()
		local keyDown = f.keys ~= ""
		if keyDown then state.lastKeyAt, state.keyed = now, true end
		state.peak = math.max(state.peak, math.abs(f.offset))
		if state.keyed and not keyDown and not state.cutAt and now - state.lastKeyAt >= 0.5 and math.abs(f.offset) > 5 then
			state.offCut = f.offset
			state.cutAt = now
			state.cut = ns.TurnDriftTest and ns.TurnDriftTest()
		end
		if state.cutAt and not state.glideAt and f.glide ~= 0 then state.glideAt = now - state.cutAt end
		state.t0 = state.t0 or now
		local line = ("keys=%s orbit off=%.1f glide=%.1f"):format(keyDown and f.keys or "-", f.offset, f.glide)
		if line ~= state.last and (not state.at or now - state.at >= 0.1) then
			state.last, state.at = line, now
			samples[#samples + 1] = ("%.2f %s"):format(now - state.t0, line)
		end
		if state.cutAt then
			if state.glideAt and math.abs(f.offset) < 3 and f.glide == 0 then return "back" end
			if now - state.cutAt >= drift + 15 then return "never came back" end
		elseif state.keyed and not keyDown and now - state.lastKeyAt >= 4 then
			return "no offset to drift from"
		end
		return nil
	end
	local how = r:WaitFor("YOUR TURN (Drift back): stand still. Tap a turn key (A or D) ONCE, a good half second, and let go. Then do nothing.",
		{ check = Check })
	for i = 1, math.min(#samples, 120) do r:Log("sample " .. samples[i]) end
	r:Log(("drift %.1f s: %s | peak %.1f | cut at %s deg off | glide began %s s after the cut"):format(drift, tostring(how), state.peak,
		tostring(state.offCut and ("%.0f"):format(state.offCut)), tostring(state.glideAt and ("%.1f"):format(state.glideAt))))
	if not state.keyed then r:Fail("no turn key was seen") return end
	r:Verdict(state.cutAt ~= nil and state.cut == true, "the follow was stopped with the view off behind you (the state a fight leaves)")
	if state.glideAt then
		r:Verdict(math.abs(state.glideAt - drift) < 1.5, ("the drift back began %.1f s after the stop (wanted about %.1f s)"):format(state.glideAt, drift))
	else
		r:Verdict(false, "the drift back never began")
	end
	r:Verdict(how == "back", "the view came back behind you (" .. tostring(how) .. ")")
end

-- The corner (2026-12-24, a clip: running round an Ironforge pillar with the keys, the view cut about 60 degrees in
-- one frame, then the camera sat close behind the character): every frame for the run, the character's facing, the camera
-- zoom (a collision pulls it in), our follow's offset, glide and yaw speed, and the unit speed. Afterwards the frames where
-- the facing, the zoom or anything of ours jumped, with the frames around them, so the log says whose jump it was.
-- Run twice, Follow Turns on and off, the same corner: a jump in both is the game's.
local function Wrap(d) return (d + 180) % 360 - 180 end
local function LiveCorner(r, label)
	r:Sleep(0.5) -- (what the step before left, a follow still ending, is not the run's)
	local N = 3000
	local n, t0 = 0, nil
	local T, face, zoom, off, glide, extra, speed, dt = {}, {}, {}, {}, {}, {}, {}, {}
	local frame = CreateFrame("Frame")
	frame:SetScript("OnUpdate", function(_, elapsed)
		if n >= N then return end
		n = n + 1
		local now = GetTime()
		t0 = t0 or now
		local turn = ns.GetTurnDebug and ns.GetTurnDebug() or {}
		T[n], dt[n] = now - t0, elapsed
		face[n] = math.deg(GetPlayerFacing() or 0)
		zoom[n] = GetCameraZoom and GetCameraZoom() or 0
		off[n], glide[n], extra[n] = tonumber(turn.offset) or 0, tonumber(turn.glide) or 0, tonumber(turn.extra) or 0
		speed[n] = GetUnitSpeed("player") or 0
	end)
	local moved0
	local how = r:WaitFor(("YOUR RUN (%s): in Ironforge's pillar hall, run round the pillar corners, turning with the keys (A and D), for about 14 seconds. Same corners both times."):format(label), {
		check = function()
			if n == 0 then return nil end
			local now = GetTime()
			if (speed[n] or 0) > 0 then moved0 = moved0 or now end
			if moved0 and now - moved0 >= 14 then return "done" end
			if now - t0 >= 70 then return "timed out" end
			return nil
		end })
	frame:SetScript("OnUpdate", nil)
	r:Log(("corner %s: %s | %d frames over %.1f s | follow tab %s, chase %s, drift %s | activeCam %s"):format(label, tostring(how), n, T[n] or 0,
		tostring(ns.db[ns.FOLLOW_TURNS_TAB_KEY]), tostring(ns.FollowTurnsChase and ns.FollowTurnsChase()),
		tostring(ns.FollowTurnsDrift and ns.FollowTurnsDrift()), tostring(ns.activeCam)))
	if n < 60 then r:Fail("no frames were sampled") return end
	local peakOff, hitches = 0, 0
	local jumps, mostOurs, mostFace, mostZoom = {}, 0, 0, 0
	for i = 1, n do
		peakOff = math.max(peakOff, math.abs(off[i]))
		if dt[i] > 0.05 then hitches = hitches + 1 end
		if i > 1 then
			local df = math.abs(Wrap(face[i] - face[i - 1]))
			local dz = math.abs(zoom[i] - zoom[i - 1])
			-- (the turn rate starting or stopping goes through zero at once, by design; only a change while it runs is a hitch)
			local running = math.abs(extra[i]) > 1 and math.abs(extra[i - 1]) > 1 and extra[i] * extra[i - 1] > 0
			local dOurs = math.max(math.abs(Wrap(off[i] - off[i - 1] + (face[i] - face[i - 1]))), math.abs(glide[i] - glide[i - 1]) / 4, running and math.abs(extra[i] - extra[i - 1]) / 4 or 0)
			mostFace, mostZoom, mostOurs = math.max(mostFace, df), math.max(mostZoom, dz), math.max(mostOurs, dOurs)
			if (df > 12 or dz > 1.5 or dOurs > 8) and #jumps < 10 then jumps[#jumps + 1] = i end
		end
	end
	r:Log(("corner %s: biggest one-frame change: facing %.1f deg, zoom %.2f yd, ours %.1f | frames over 50 ms: %d | follow offset peaked at %.0f deg"):format(
		label, mostFace, mostZoom, mostOurs, hitches, peakOff))
	local shown = 0
	for _, i in ipairs(jumps) do
		r:Log(("JUMP at frame %d, %.3f s:"):format(i, T[i]))
		for j = math.max(1, i - 3), math.min(n, i + 3) do
			if shown < 90 then
				shown = shown + 1
				r:Log(("  %s%.3f dt %.0f ms | facing %.1f | zoom %.2f | follow offset %.1f glide %.1f yaw extra %.1f | speed %.1f"):format(
					j == i and ">" or " ", T[j], dt[j] * 1000, face[j], zoom[j], off[j], glide[j], extra[j], speed[j]))
			end
		end
	end
	-- (a line a quarter second, to read the run's shape)
	local last = -1
	for i = 1, n do
		if T[i] - last >= 0.25 then
			last = T[i]
			r:Log(("  run %.2f s | facing %.0f | zoom %.2f | offset %.1f glide %.1f | speed %.1f"):format(T[i], face[i], zoom[i], off[i], glide[i], speed[i]))
		end
	end
	r:Verdict(moved0 ~= nil, "you ran (the character's speed was seen)")
	r:Verdict(mostOurs <= 8, ("nothing of ours jumped in one frame (biggest %.1f; over 8 would be ours)"):format(mostOurs))
	if label:find("on", 1, true) == 1 then
		r:Verdict(peakOff > 5, ("the follow was working in the run (offset peaked at %.0f degrees)"):format(peakOff))
	end
end

-- Follow Turns' own, standing: no camera of ours has the view; the orbit's turn follow holds and glides (ns.GetTurnDebug).
-- The game's own follow while you MOVE (2026-12-24, the user: after a camera turn nothing brings the view round behind you;
-- would moving do it, per direction?). The game won't say where its camera points, so the view's angle is read off a
-- shots: one standing after our turn, one the moment you let go (the character's back to the camera = behind). Per
-- direction: the view snapped behind (SetView 5), turned about 90 degrees by our own camera turn, then the game's follow (Recenter's CVars: style 2, slow
-- yaw) on while you hold the key for about 4 seconds; the controls: standing still with it on, and moving with it off.
-- The log rows (every quarter second) are for offline analysis; the verdicts only say the probe saw what it needed.
local function KeyOf(action, fallback)
	local key = GetBindingKey(action)
	return key or fallback
end
-- What starts the game's own camera follow, and how long it carries on (Tools/follow-camera-plan.md, step 1). Our feature is
-- OFF: the step switches Camera Following Style itself, at exact moments, and a film (Tools/viewturn) shows how the view turns.
-- Run qab26, read off its film: style 1 swung while walking, style 2 only at the stop, but there the style went off at the
-- stop too. Verdicts here: you walked long enough, the style went on and off as asked, and nothing else changed it.
local film = {} -- (the step's frames, so a Stop clears them as well)
local function FilmStop()
	if film.tick then film.tick:SetScript("OnUpdate", nil) film.tick:UnregisterAllEvents() end
	if film.flash then film.flash:Hide() end
	if film.turning then pcall(ns.CallCameraFunction, film.turning .. "Stop") end -- (a view turn of the test's still going)
	film.tick, film.flash, film.turning, film.onKey = nil, nil, nil, nil
end
local FILM_CVARS = { "cameraSmoothStyle", "cameraYawSmoothSpeed", "cameraPitchSmoothSpeed", "cameraSmoothTimeMin" }
local function Facing()
	local ok, facing = pcall(GetPlayerFacing)
	return ok and type(facing) == "number" and not (issecretvalue and issecretvalue(facing)) and math.deg(facing) or nil
end
local function LiveMoveReal(r)
	for _, cvar in ipairs(FILM_CVARS) do
		local was = GetCVar(cvar)
		r:Keep("cvar:" .. cvar, was)
		r:Log(("yours: %s %s"):format(cvar, tostring(was)))
	end
	SetCVar("cameraSmoothStyle", "0")
	SetCVar("cameraPitchSmoothSpeed", "30")
	local fwd = GetBindingKey("MOVEFORWARD") or "W"
	-- THE VIEW'S TURN, MEASURED FROM A SCREEN CAPTURE (2026-12-24, after q0569, qba44, qcb4f and q1e69). The camera angle can't be
	-- read (API, Blizzard's source, the console: none), the plates refuse to be measured (rule forever.plates.getcenter, seen again
	-- in q1e69), and the user's answer to "when did it swing" described where the view ENDED. So Tools/viewturn/record.py films
	-- the game window (ffmpeg gfxcapture) while this step runs, and Tools/viewturn/sheet.py lays its frames out to be read by eye
	-- (analyze.py's shift estimate failed on qab26). This step only (1) puts the view in a known state, (2) flashes the screen white at logged
	-- GetTime() moments so the film lines up with the log (a "CAPTURE flash" line each), (3) logs one exact "CAPTURE trial" line
	-- per walk: when the turn ran, when you started and stopped, when the game's follow was seen on and off.
	local st, armed = {}, false
	local function Due(at, now)
		if at == "before" then return true end
		local from = st[at[1]]
		return from and now - from >= at[2]
	end
	local tick = CreateFrame("Frame")
	film.tick = tick
	tick:SetScript("OnUpdate", function()
		if not armed then return end
		local now = GetTime()
		local spd = GetUnitSpeed("player") or 0
		if not st.move and spd > 0 then st.move, st.face0 = now, Facing() end
		if st.move and not st.stop and spd == 0 then st.stop, st.face1 = now, Facing() end
		if st.move and not st.stop and (IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")) then st.mouse = true end
		-- (What the frame before left: anything of ours or the game's writing the style too would spoil the walk.)
		local want, reads = st.on and not st.off and st.style or "0", GetCVar("cameraSmoothStyle")
		if reads ~= want and not st.wrong then st.wrong = tostring(reads) end
		if not st.on and Due(st.on0, now) then
			SetCVar("cameraSmoothStyle", st.style)
			st.on = now
		elseif st.on and not st.off and Due(st.off0, now) then
			SetCVar("cameraSmoothStyle", "0")
			st.off = now
		end
	end)
	local flash = CreateFrame("Frame", nil, UIParent)
	film.flash = flash
	flash:SetAllPoints(UIParent)
	flash:SetFrameStrata("TOOLTIP")
	local flashTex = flash:CreateTexture(nil, "OVERLAY")
	flashTex:SetAllPoints()
	flashTex:SetColorTexture(1, 1, 1, 1)
	flash:Hide()
	local flashN = 0
	local function Flash(why)
		flashN = flashN + 1
		flash:Show()
		r:Log(("CAPTURE flash %d gt=%.3f %s"):format(flashN, GetTime(), why or ""))
		r:Sleep(0.35)
		flash:Hide()
		r:Sleep(0.4)
	end
	local function T(x) return x and ("%.3f"):format(x) or "nil" end
	-- One walk: put the view behind (SetView 5), turn it by `angle` degrees with our own MoveViewLeft (a known turn, the film's
	-- yardstick) or let YOU drag it (mode "mouse"), then you hold forward HOLD seconds while `tick` switches the style. A walk
	-- let go too soon is done once more.
	local HOLD = 5
	local function Trial(n, total, t, again)
		local id, style, speed, angle, mode = t[1], t[2], t[3], t[4], t[5]
		SetCVar("cameraYawSmoothSpeed", tostring(speed))
		local rate = tonumber(GetCVar("cameraYawMoveSpeed")) or 180
		pcall(ns.CallCameraFunction, "ResetView", 5)
		pcall(ns.CallCameraFunction, "SetView", 5)
		r:Sleep(2.5)
		Flash(id)
		local turn0, turn1
		if mode ~= "mouse" then
			turn0 = GetTime()
			pcall(ns.CallCameraFunction, "MoveViewLeftStart", 1)
			r:Sleep(angle / rate)
			pcall(ns.CallCameraFunction, "MoveViewLeftStop")
			turn1 = GetTime()
			r:Sleep(0.8)
		end
		st, armed = { on0 = t.on, off0 = t.off, style = tostring(style) }, true
		-- (The box stays up through the walk: run qab26's went as you moved, and every walk was let go after about 2.3 s.)
		local prompt = (mode == "mouse"
			and "YOUR MOVE (%d of %d): drag the camera with the left mouse button to see your character's side, let go of the mouse, then HOLD %s until the box says LET GO."
			or "YOUR MOVE (%d of %d): hands off the mouse. HOLD %s until the box says LET GO."):format(n, total, fwd)
		r:WaitFor(prompt, { check = function()
			if st.stop then return "let go" end
			return st.move and GetTime() - st.move >= HOLD and "held" or nil
		end })
		if not st.stop then
			r:WaitFor("LET GO of " .. fwd .. " now.", { check = function() return st.stop and "let go" end })
		end
		r:Sleep(5) -- the tail: what the view does after the stop
		armed = false
		local held = st.stop - st.move
		SetCVar("cameraSmoothStyle", "0")
		if held < HOLD - 0.5 then
			r:Log(("%s: too short, %.1f s"):format(id, held))
			if not again then return Trial(n, total, t, true) end
		end
		r:Log(("CAPTURE trial id=%s style=%s speed=%s angle=%s mode=%s rate=%s turn0=%s turn1=%s move=%s on=%s off=%s stop=%s"):format(
			id, style, speed, tostring(angle), mode, tostring(rate), T(turn0), T(turn1), T(st.move), T(st.on), T(st.off), T(st.stop)))
		r:Log(("  %s: mouse button on the camera while walking %s, facing %.0f at the start, %.0f at the stop"):format(
			id, tostring(st.mouse or false), st.face0 or -1, st.face1 or -1))
		r:Verdict(held >= HOLD - 0.5, ("%s: you walked %.1f s"):format(id, held))
		r:Verdict(st.on ~= nil and st.off ~= nil, id .. ": the style went on and off when it should")
		r:Verdict(not st.wrong, id .. ": nothing else changed the style" .. (st.wrong and (" (it read " .. st.wrong .. ")") or ""))
	end
	-- on / off: { from, seconds }, from "move" (your first step) or "stop"; on = "before" is before you walk.
	local QUARTER, AT_STOP = { "move", 0.25 }, { "stop", 0 }
	local trials = {
		{ "s1 v180 first", 1, 180, 90, "turned", on = QUARTER, off = AT_STOP }, -- (does qab26's swing while walking repeat?)
		{ "s2 pulse", 2, 180, 90, "turned", on = { "move", 0.3 }, off = { "move", 0.35 } }, -- (is letting go the trigger?)
		{ "s1 v180 second", 1, 180, 90, "turned", on = QUARTER, off = AT_STOP },
		{ "s1 on before", 1, 180, 90, "turned", on = "before", off = AT_STOP }, -- (does the delay count from the style or the step?)
		{ "s2 kept after stop", 2, 180, 90, "turned", on = QUARTER, off = { "stop", 2.5 } }, -- (is the stop the trigger?)
		{ "s1 v90", 1, 90, 90, "turned", on = QUARTER, off = AT_STOP }, -- (does speed change the delay?)
		{ "s1 cut mid swing", 1, 180, 90, "turned", on = QUARTER, off = { "move", 1.9 } }, -- (how long is the tail?)
		{ "s1 mouse", 1, 180, 0, "mouse", on = QUARTER, off = AT_STOP },
	}
	Flash("start")
	for n, t in ipairs(trials) do Trial(n, #trials, t) end
	Flash("end")
	FilmStop()
	r:Log("CAPTURE done: python -I Tools/viewturn/sheet.py <film> <log> <out.png> (the film is Tools/viewturn/last.mkv)")
end
-- The swing's speed for the next walks (ours held: let go and taken again, so the setting is written).
-- v nil: the shipped speed back.
local shippedSpeed
local function MoveSpeed(v)
	local set = ns.MOVE_FOLLOW_CVARS
	shippedSpeed = shippedSpeed or set and set.values.cameraYawSmoothSpeed
	v = v or shippedSpeed
	if not set or set.values.cameraYawSmoothSpeed == v then return end
	local was = set.active
	if was then ns.ApplyCVarSet(set, false) end
	set.values.cameraYawSmoothSpeed = v
	if was then ns.ApplyCVarSet(set, true) end
end
-- Follow while moving itself, filmed (run 19, after q9f10 settled that the style must be on BEFORE the first step). The real
-- feature, nothing switched by the step but the swing's speed: you drag the view, then walk. The verdicts say it was ready as
-- you set off, that Follow Turns' own glide and the game's swing never ran together, and that a turn once it has settled is
-- Follow Turns'. Whether the view came round, and which speed looks better, is read off the film (sheet.py). Two flashes only.
local function LiveMoveShip(r)
	local HOLD = 4
	local fwd = GetBindingKey("MOVEFORWARD") or "W"
	local left = GetBindingKey("TURNLEFT") or "A"
	r:Log(("yours: cameraSmoothStyle %s; ready now: %s"):format(ns.YourFollowStyle(), tostring(ns.MOVE_FOLLOW_CVARS.active)))
	local flash = CreateFrame("Frame", nil, UIParent)
	film.flash = flash
	flash:SetAllPoints(UIParent)
	flash:SetFrameStrata("TOOLTIP")
	local flashTex = flash:CreateTexture(nil, "OVERLAY")
	flashTex:SetAllPoints()
	flashTex:SetColorTexture(1, 1, 1, 1)
	flash:Hide()
	local flashN = 0
	local function Flash(why)
		flashN = flashN + 1
		flash:Show()
		r:Log(("CAPTURE flash %d gt=%.3f %s"):format(flashN, GetTime(), why))
		r:Sleep(0.35)
		flash:Hide()
		r:Sleep(0.4)
	end
	-- Every frame: your drag, your steps, the style as you set off, and who moves the view.
	local st, styleBefore = {}, nil
	local tick = CreateFrame("Frame")
	film.tick = tick
	tick:SetScript("OnUpdate", function()
		local now, spd = GetTime(), GetUnitSpeed("player") or 0
		local down = IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")
		local style = GetCVar("cameraSmoothStyle")
		if down then
			st.downAt = st.downAt or now
			if now - st.downAt > 0.25 then st.dragging = true end
		else
			if st.dragging then
				st.dragEnd = now
				if st.move and not st.stop then st.midDrag = now end
			end
			st.downAt, st.dragging = nil, nil
		end
		if not st.move and spd > 0 and (st.dragEnd or not st.needDrag) then
			st.move, st.styleAtStep, st.camAtStep = now, styleBefore, tostring(ns.activeCam)
		end
		if st.move and not st.stop and spd == 0 then st.stop = now end
		styleBefore = style
		local turn = ns.GetTurnDebug()
		if st.move then
			st.peak = math.max(st.peak or 0, math.abs(turn.offset))
			if turn.keys ~= "" then st.keyed = true end
			if turn.glide ~= 0 or turn.extra ~= 0 then
				st.ours = true
				if turn.smoothStyle ~= "0" then st.both = (st.both or 0) + 1 end
			end
			st.endOffset = turn.offset
		end
	end)
	local function Num(x) return x and ("%.3f"):format(x) or "nil" end
	local function Line(id, speed, from, to)
		r:Log(("CAPTURE trial id=%s style=1 speed=%s angle=0 mode=mouse rate=0 turn0=nil turn1=nil move=%s on=%s off=%s stop=%s"):format(
			id, speed, Num(from), Num(from), Num(to), Num(to)))
	end
	-- One walk: `ask` says what to do; done() is the moment the box may say LET GO.
	local function Walk(id, speed, ask, needDrag, done)
		MoveSpeed(speed)
		r:Sleep(1)
		st = { needDrag = needDrag }
		r:WaitFor(ask, { check = function()
			if st.stop then return "let go" end
			return st.move and done() and "held" or nil
		end })
		if not st.stop then
			r:WaitFor("LET GO of " .. fwd .. " now.", { check = function() return st.stop and "let go" end })
		end
		r:Sleep(2)
		-- (A glide of ours still on its way is let finish: qb2bc read 16.8 deg off in the middle of one.)
		for _ = 1, 40 do
			if ns.GetTurnDebug().offset == 0 then break end
			r:Sleep(0.2)
		end
		r:Log(("%s: walked %.1f s, style as you set off %s, camera of ours %s, our follow peaked at %.0f deg and ended at %.1f, glide seen %s"):format(
			id, st.stop - st.move, tostring(st.styleAtStep), tostring(st.camAtStep), st.peak or 0, st.endOffset or 0, tostring(st.ours or false)))
		r:Verdict(st.styleAtStep == "1", id .. ": the game's follow was ready before your first step")
		r:Verdict(not st.both, ("%s: the game's swing and ours never ran together (%d frames)"):format(id, st.both or 0))
		return st
	end
	local function Held() return GetTime() - st.move >= HOLD end
	local DRAG = "YOUR MOVE (%d of 6): stand still, drag the camera with the left mouse button to see your character's side, let go of the mouse, then HOLD %s until the box says LET GO."
	Flash("start")
	for n, speed in ipairs({ "180", "120", "180" }) do
		local id = ("drag then walk %d at %s"):format(n, speed)
		local s = Walk(id, speed, DRAG:format(n, fwd), true, Held)
		Line(id, speed, s.move, s.stop)
		r:Verdict(s.stop - s.move >= HOLD - 0.5, ("%s: you walked %.1f s"):format(id, s.stop - s.move))
	end
	local s = Walk("drag in mid walk", "180", ("YOUR MOVE (4 of 6): HOLD %s. While walking, drag the camera with the left mouse button to see your character's side, let go of the mouse, keep holding %s until the box says LET GO."):format(fwd, fwd),
		false, function() return st.midDrag and GetTime() - st.midDrag >= HOLD end)
	r:Verdict(s.midDrag ~= nil, "drag in mid walk: you dragged while walking")
	Line("drag in mid walk", "180", s.midDrag or s.move, s.stop)
	-- (Does the next walk bring round what a drag in mid walk left? And it settles the view, so the turn after is ours.)
	s = Walk("next walk", "180", ("YOUR MOVE (5 of 6): hands off the mouse. HOLD %s until the box says LET GO."):format(fwd), false, Held)
	Line("next walk", "180", s.move, s.stop)
	s = Walk("turn once settled", "180", ("YOUR MOVE (6 of 6): hands off the mouse. HOLD %s, and while you walk press %s for half a second. Keep holding %s until the box says LET GO."):format(fwd, left, fwd),
		false, function()
			if ns.GetTurnDebug().keys ~= "" then st.keyUp = nil elseif st.keyed then st.keyUp = st.keyUp or GetTime() end
			return st.keyUp and GetTime() - st.keyUp >= HOLD + 2
		end)
	Line("turn once settled", "180", s.move, s.stop)
	r:Verdict(s.keyed == true, "turn once settled: a turn key was seen while walking")
	r:Verdict((s.peak or 0) > 5 and s.ours == true, ("turn once settled: Follow Turns held the view and glided (peak %.0f deg)"):format(s.peak or 0))
	r:Verdict(math.abs(s.endOffset or 99) < 3, ("turn once settled: ended behind you (%.1f deg off)"):format(s.endOffset or 99))
	Flash("end")
	FilmStop()
	MoveSpeed()
	r:Log("CAPTURE done: python -I Tools/viewturn/sheet.py Tools/viewturn/last.mkv <log> <out.png>")
end
-- How a turn can be cancelled in the frame it happens (Tools/follow-camera-audit.md, step 2). A tap of a turn key jerks the
-- view because ours turns it back a frame late. Three ways on the same taps: today's follow; "key", the view turned back from
-- the turn key's own hook at the game's TurnSpeed; "flip", FlipCameraYaw by what you turned, every frame, both signs (which
-- one cancels isn't known). Filmed; Tools/viewturn/motion.py reads the CAPTURE yard / look lines. The rows under each tap
-- say, frame by frame, when your facing moved after the key and what was sent.
local keysHooked
local function HookTurnKeys()
	if keysHooked then return end
	keysHooked = true
	for name, k in pairs({ TurnLeftStart = { 1, true }, TurnLeftStop = { 1, false }, TurnRightStart = { -1, true }, TurnRightStop = { -1, false } }) do
		hooksecurefunc(name, function() if film.onKey then film.onKey(k[1], k[2]) end end)
	end
end
local function LiveCancel(r)
	for _, cvar in ipairs(FILM_CVARS) do r:Keep("cvar:" .. cvar, GetCVar(cvar)) end
	SetCVar("cameraSmoothStyle", "0")
	local left, fwd = GetBindingKey("TURNLEFT") or "A", GetBindingKey("MOVEFORWARD") or "W"
	local yawSpeed = tonumber(GetCVar("cameraYawMoveSpeed")) or 180
	local turnSpeed = tonumber(GetCVar("TurnSpeed")) or 180
	r:Log(("TurnSpeed %s, cameraYawMoveSpeed %s, cameraSmoothTimeMin %s, %.0f fps, outdoors %s | yours: wait %s speed %s chase %s"):format(
		tostring(GetCVar("TurnSpeed")), tostring(GetCVar("cameraYawMoveSpeed")), tostring(GetCVar("cameraSmoothTimeMin")),
		GetFramerate() or 0, tostring(IsOutdoors()), tostring(ns.db.followAnyWait), tostring(ns.db.followAnySpeed), tostring(ns.db.followAnyChase)))
	local flash = CreateFrame("Frame", nil, UIParent)
	film.flash = flash
	flash:SetAllPoints(UIParent)
	flash:SetFrameStrata("TOOLTIP")
	local white = flash:CreateTexture(nil, "OVERLAY")
	white:SetAllPoints()
	white:SetColorTexture(1, 1, 1, 1)
	flash:Hide()
	local flashN = 0
	local function Flash(why)
		flashN = flashN + 1
		flash:Show()
		r:Log(("CAPTURE flash %d gt=%.3f %s"):format(flashN, GetTime(), why))
		r:Sleep(0.35)
		flash:Hide()
		r:Sleep(0.6)
	end
	local function Look(id, from, to) r:Log(("CAPTURE look id=%s from=%.3f to=%.3f"):format(id, from, to)) end

	-- Every frame: your facing, and in the flip ways the view turned back by exactly what you turned.
	local mode, flipBlocked, sent, series = "none", false, 0, nil
	local rows, rec = {}, false
	local down, up -- (the turn key's last press and let go)
	local lastFace = Facing()
	local flipMs, flips = 0, 0
	local function Flip(deg)
		if flipBlocked then return end
		local t0 = debugprofilestop()
		local ok, err = pcall(ns.CallCameraFunction, "FlipCameraYaw", deg)
		flipMs, flips = flipMs + debugprofilestop() - t0, flips + 1
		sent = sent + deg
		if not ok then flipBlocked = true r:Log("FlipCameraYaw errored: " .. tostring(err)) end
	end
	local function TurnView(on) -- (the key's way: MoveViewLeft holds the view through a left turn)
		if on and not film.turning then
			film.turning = down and down.side < 0 and "MoveViewRight" or "MoveViewLeft"
			pcall(ns.CallCameraFunction, film.turning .. "Start", turnSpeed / yawSpeed)
			sent = sent + 1000
		elseif not on and film.turning then
			pcall(ns.CallCameraFunction, film.turning .. "Stop")
			film.turning = nil
			sent = sent - 1000
		end
	end
	film.onKey = function(side, on)
		if on then
			down, up = { side = side, t = GetTime() }, nil
			if mode == "key" then TurnView(true) end
		else
			up = GetTime()
			TurnView(false)
		end
	end
	HookTurnKeys()
	local tick = CreateFrame("Frame")
	film.tick = tick
	pcall(tick.RegisterEvent, tick, "ADDON_ACTION_BLOCKED")
	pcall(tick.RegisterEvent, tick, "ADDON_ACTION_FORBIDDEN")
	tick:SetScript("OnEvent", function(_, event, addon, fn)
		if tostring(fn):find("FlipCameraYaw") then
			flipBlocked = true
			r:Log(("%s %s %s"):format(event, tostring(addon), tostring(fn)))
		end
	end)
	tick:SetScript("OnUpdate", function(_, elapsed)
		local face = Facing()
		local turned = face and lastFace and Wrap(face - lastFace) or 0
		lastFace = face
		if series and series.left > 0 then
			series.left = series.left - 1
			Flip(series.deg)
			if series.left == 0 then series.done = GetTime() end
		elseif (mode == "flip+" or mode == "flip-") and turned ~= 0 then
			Flip(mode == "flip+" and turned or -turned)
		end
		if rec and #rows < 400 then
			if not down and #rows >= 3 then table.remove(rows, 1) end -- (still waiting for the key: only the last frames)
			rows[#rows + 1] = { GetTime(), elapsed, turned, sent }
		end
		sent = film.turning and 1000 or 0
	end)

	-- 1. Hands off: a turn of known size there and back (pixels to degrees), then FlipCameraYaw by itself.
	Flash("start")
	for _, way in ipairs({ "MoveViewLeft", "MoveViewRight" }) do
		local t0 = GetTime()
		film.turning = way
		pcall(ns.CallCameraFunction, way .. "Start", 1)
		r:Sleep(0.5)
		pcall(ns.CallCameraFunction, way .. "Stop")
		film.turning = nil
		local t1 = GetTime()
		r:Log(("CAPTURE yard id=%s from=%.3f to=%.3f deg=%.1f"):format(way, t0, t1, (t1 - t0) * yawSpeed * (way == "MoveViewLeft" and 1 or -1)))
		r:Sleep(0.8)
	end
	r:Verdict(type(_G.FlipCameraYaw) == "function", "FlipCameraYaw is there")
	for _, deg in ipairs({ 10, -10, 3, -3 }) do
		local t0 = GetTime()
		Flip(deg)
		r:Sleep(1)
		Look(("flip %d once"):format(deg), t0 - 0.1, t0 + 0.8)
	end
	for _, s in ipairs({ { 1, 30 }, { -1, 30 }, { 0.25, 60 }, { -0.25, 60 } }) do
		if flipBlocked then break end
		local t0 = GetTime()
		series = { deg = s[1], left = s[2] }
		while series.left > 0 and not flipBlocked do r:Sleep(0.1) end
		local t1 = series.done or GetTime()
		series = nil
		r:Sleep(0.6)
		Look(("flip %s a frame x%d"):format(tostring(s[1]), s[2]), t0 - 0.1, t1 + 0.4)
	end
	r:Verdict(not flipBlocked, "the game let us call FlipCameraYaw")
	r:Log(("FlipCameraYaw: %d calls, %.4f ms each"):format(flips, flips > 0 and flipMs / flips or 0))
	-- (A half turn whatever the number would make the taps below flicker: only you can see that.)
	local flipOK = false
	if not flipBlocked then
		local _, said = r:WaitFor("The view just moved by itself. What did the last few seconds look like?",
			{ buttons = { "Small nudges", "Big half turns", "Nothing moved" } })
		r:Log("you said: " .. tostring(said))
		flipOK = said == "Small nudges"
	end

	-- 2. Taps: today's follow first, then the other ways in turn, one each time the box's small line says TAP.
	local plan = { "today", "today", "today" }
	for _ = 1, 3 do
		plan[#plan + 1] = "key"
		if flipOK then plan[#plan + 1] = "flip+" plan[#plan + 1] = "flip-" end
	end
	r:Set(ns.FOLLOW_TURNS_TAB_KEY, true)
	ns.FollowTurnsAsk()
	r:Sleep(1.5)
	local n, state, readyAt, done = 1, "rest", GetTime() + 0.5, {}
	r:WaitFor(("Stand still, hands off the mouse. Each time the small line says TAP, tap %s once, as short as you can."):format(left), { check = function()
		local now = GetTime()
		if state == "rest" then
			if now < readyAt or (plan[n] == "today" and ns.GetTurnDebug().offset ~= 0 and now < readyAt + 4) then return nil end
			if plan[n] ~= "today" and ns.db[ns.FOLLOW_TURNS_TAB_KEY] then
				r:Set(ns.FOLLOW_TURNS_TAB_KEY, false)
				ns.FollowTurnsAsk()
				readyAt = now + 1.5
				return nil
			end
			mode, down, up, rows, rec, state = plan[n], nil, nil, {}, true, "armed"
			r:Sub(("TAP %s   (%d of %d)"):format(left, n, #plan))
		elseif state == "armed" then
			if up then
				state = "after"
				r:Sub("wait...")
			end
		elseif now - up > 1.1 then
			rec = false
			done[#done + 1] = { id = ("tap %d %s"):format(n, plan[n]), down = down.t, up = up, rows = rows }
			mode, state, readyAt = "none", "rest", now + 0.3
			n = n + 1
			if n > #plan then return "done" end
		end
		return nil
	end })
	rec, mode = false, "none"
	for _, tap in ipairs(done) do
		Look(tap.id, tap.down - 0.1, tap.up + 0.9)
		local line, turned = {}, 0
		for i, row in ipairs(tap.rows) do
			turned = turned + row[3]
			if row[1] >= tap.down - 0.03 and row[1] <= tap.up + 0.1 and #line < 40 then
				line[#line + 1] = ("%+.0f/%.0f:%+.2f>%s"):format((row[1] - tap.down) * 1000, row[2] * 1000, row[3],
					row[4] == 0 and "-" or math.abs(row[4]) > 500 and "on" or ("%+.2f"):format(row[4]))
			end
			if i == #tap.rows then break end
		end
		r:Log(("  %s: key down %.0f ms, you turned %.2f deg | ms after the key/frame ms:turned>sent %s"):format(
			tap.id, (tap.up - tap.down) * 1000, turned, table.concat(line, " ")))
		r:Verdict(math.abs(turned) > 0.5, tap.id .. ": you turned")
	end
	r:Set(ns.FOLLOW_TURNS_TAB_KEY, false)
	ns.FollowTurnsAsk()
	r:Sleep(1)

	-- 3. One held turn: 1:1 (the second yardstick), then each way for a moment.
	local parts = { { "none", 0.8 }, { "key", 0.8 } }
	if flipOK then parts[3], parts[4] = { "flip+", 0.5 }, { "flip-", 0.5 } end
	local at, partAt, faceSum, marks
	for try = 1, 2 do -- (let go too soon: asked once more)
	at, partAt, faceSum, marks = 0, nil, 0, {}
	down, up = nil, nil
	r:WaitFor(("%sHOLD %s until the box says LET GO (about 4 seconds). Hands off the mouse."):format(
		try == 2 and "Once more, a little longer. " or "", left), { check = function()
		local now = GetTime()
		if not down then return nil end
		if up then return "let go" end
		if at == 0 or now - partAt >= parts[at][2] then
			if at > 0 then
				local turned = 0
				for _, row in ipairs(rows) do turned = turned + row[3] end
				marks[#marks + 1] = { parts[at][1], partAt, now, turned }
			end
			at, partAt, rows, rec = at + 1, now, {}, true
			if at > #parts then mode = "none" TurnView(false) return "held" end
			mode = parts[at][1]
			TurnView(mode == "key")
		end
		return nil
	end })
	mode, rec = "none", false
	TurnView(false)
	if not up then r:WaitFor("LET GO of " .. left .. " now.", { check = function() return up and "let go" end }) end
	if #marks == #parts then break end
	r:Log(("held turn: let go after %d of %d parts"):format(#marks, #parts))
	end
	for _, m in ipairs(marks) do
		if m[1] == "none" then
			r:Log(("CAPTURE yard id=your turn from=%.3f to=%.3f deg=%.1f"):format(m[2] + 0.1, m[3], -m[4] * (m[3] - m[2] - 0.1) / (m[3] - m[2])))
		end
		Look("held " .. m[1], m[2], m[3])
		faceSum = faceSum + m[4]
		r:Log(("  held %s: %.2f s, you turned %.1f deg (%.0f deg/s)"):format(m[1], m[3] - m[2], m[4], m[4] / (m[3] - m[2])))
	end
	r:Verdict(#marks == #parts, ("held turn: %d of %d parts, %.0f deg in all"):format(#marks, #parts, faceSum))

	-- 4. Two walks: does cameraSmoothTimeMin slow the game's own swing of a view 40 degrees off?
	local function SlowWalk(i, slow, again)
		SetCVar("cameraSmoothStyle", "0")
		SetCVar("cameraYawSmoothSpeed", "90")
		SetCVar("cameraSmoothTimeMin", slow)
		pcall(ns.CallCameraFunction, "ResetView", 5)
		pcall(ns.CallCameraFunction, "SetView", 5)
		r:Sleep(2.5)
		film.turning = "MoveViewLeft"
		pcall(ns.CallCameraFunction, "MoveViewLeftStart", 1)
		r:Sleep(40 / yawSpeed)
		pcall(ns.CallCameraFunction, "MoveViewLeftStop")
		film.turning = nil
		r:Sleep(0.5)
		SetCVar("cameraSmoothStyle", "1")
		r:Sleep(0.5)
		local began, stopped
		r:WaitFor(("Walk %d of 2: hands off the mouse. HOLD %s until the box says LET GO."):format(i, fwd), { check = function()
			local moving = (GetUnitSpeed("player") or 0) > 0
			if moving and not began then began = GetTime() end
			if began and not moving then stopped = true return "let go" end
			return began and GetTime() - began >= 2.5 and "held" or nil
		end })
		local to = GetTime()
		-- (Stopped between two looks: the ask's check would be true already, and the kit would wait for it to change.)
		if not stopped and (GetUnitSpeed("player") or 0) > 0 then
			r:WaitFor("LET GO of " .. fwd .. " now.", { check = function() return (GetUnitSpeed("player") or 0) == 0 and "let go" end })
		end
		if to - began <= 2 and not again then
			r:Log(("walk %d: let go after %.1f s, asked again"):format(i, to - began))
			return SlowWalk(i, slow, true)
		end
		Look("walk, smooth time min " .. slow, began - 0.2, to)
		r:Verdict(to - began > 2, ("walk %d: %.1f s, cameraSmoothTimeMin reads %s"):format(i, to - began, tostring(GetCVar("cameraSmoothTimeMin"))))
	end
	SlowWalk(1, "0.1")
	SlowWalk(2, "1")
	SetCVar("cameraSmoothStyle", "0")
	Flash("end")
	FilmStop()
	r:Log("CAPTURE done: python -I Tools/viewturn/motion.py Tools/viewturn/last.mkv <log>")
end
local function LiveMoveFollow(r)
	-- (run q8260: UnitPosition reads nobody but you and your group, so no plate could be read, and the follow's CVars were
	-- let go within a second by the flight code: held now with ns.ScriptCenterCamera, which moving doesn't cancel. The view
	-- is read from shots now: the character's back to the camera = behind.)
	local rows, seg = {}, nil
	local frame = CreateFrame("Frame")
	local at = 0
	frame:SetScript("OnUpdate", function()
		if not seg then return end
		local now = GetTime()
		local speed = GetUnitSpeed("player") or 0
		seg.maxSpeed = math.max(seg.maxSpeed or 0, speed)
		if now - at < 0.25 then return end
		at = now
		rows[#rows + 1] = ("%-9s %5.2f s | facing %.0f | speed %.1f | follow style %s yaw smooth %s"):format(seg.name, now - seg.t0,
			math.deg(GetPlayerFacing() or 0), speed, tostring(GetCVar("cameraSmoothStyle")), tostring(GetCVar("cameraYawSmoothSpeed")))
	end)
	local function Settle(secs) r:Sleep(secs) end
	local function Segment(name, prompt, followOn)
		-- snap behind, then our own turn of about 90 degrees, standing
		pcall(ns.CallCameraFunction, "ResetView", 5) -- (the Recenter key's way, run q23eb: saved view 5 is behind you)
		pcall(ns.CallCameraFunction, "SetView", 5)
		Settle(2.5)
		r:Shot(name .. " 0 behind you (saved view 5)")
		-- (the way the old Recenter test turned it, run q23eb: speed 1 for 90 / the yaw speed seconds. Run qb273's half-speed
		-- second left the view behind: its "turned" shots looked the same as the behind ones.)
		local rate = tonumber(GetCVar("cameraYawMoveSpeed")) or 180
		pcall(ns.CallCameraFunction, "MoveViewLeftStart", 1)
		Settle(90 / rate)
		pcall(ns.CallCameraFunction, "MoveViewLeftStop")
		Settle(0.3)
		r:Log(("%s: turned the view for %.2f s at %s deg/s (about 90 degrees)"):format(name, 90 / rate, tostring(rate)))
		r:Shot(name .. " 1 turned about 90 degrees, standing")
		Settle(1.2)
		local result = { name = name }
		seg = { name = name, t0 = GetTime() }
		if followOn then ns.ScriptCenterCamera(40, 45, 30, 0) end -- (the game's follow on, held through your moving)
		if prompt then
			local moved0
			local how = r:WaitFor(prompt, { check = function()
				local now = GetTime()
				if (GetUnitSpeed("player") or 0) > 0 then moved0 = moved0 or now end
				if moved0 and now - moved0 >= 4 then return "done" end
				if now - seg.t0 >= 40 then return "timed out" end
				return nil
			end })
			result.how = how
		else
			Settle(4)
			result.how = "stood"
		end
		result.maxSpeed = seg.maxSpeed or 0
		Settle(0.3)
		r:Shot(name .. " 2 the moment you let go")
		-- (run q7463: the shots in a crowd could not say; the player's own eyes can)
		-- (run qce25: the standing segment's question came with no key to press and was missed: asked after moves only)
		if prompt then
			local _, said = r:WaitFor("Did the view swing round behind your character while you moved?",
				{ buttons = { "Yes, behind", "Partly", "No, stayed" } }) -- (the wait returns "button", then the label: q0b95)
			result.said = tostring(said)
		else
			result.said = "(not asked: you stood)"
		end
		if followOn then ns.StopCenterCamera() end
		seg = nil
		Settle(1.2)
		return result
	end
	local fwd, back = KeyOf("MOVEFORWARD", "W"), KeyOf("MOVEBACKWARD", "S")
	local sl, sr = KeyOf("STRAFELEFT", "Q"), KeyOf("STRAFERIGHT", "E")
	local results = {
		Segment("still", nil, true),
		Segment("forward", ("YOUR MOVE (1 of 5, forward): hold %s for 4 seconds, then let go."):format(fwd), true),
		Segment("backward", ("YOUR MOVE (2 of 5, backward): hold %s for 4 seconds, then let go."):format(back), true),
		Segment("strafeL", ("YOUR MOVE (3 of 5, strafe left): hold %s for 4 seconds, then let go."):format(sl), true),
		Segment("strafeR", ("YOUR MOVE (4 of 5, strafe right): hold %s for 4 seconds, then let go."):format(sr), true),
		Segment("fwdOff", ("YOUR MOVE (5 of 5, forward, the game's follow off): hold %s for 4 seconds, then let go."):format(fwd), false),
	}
	frame:SetScript("OnUpdate", nil)
	for _, row in ipairs(rows) do r:Log("row " .. row) end
	for _, s in ipairs(results) do
		r:Log(("segment %s: %s | top speed %.1f | you said the view: %s"):format(s.name, tostring(s.how), s.maxSpeed, tostring(s.said)))
		if s.name ~= "still" then r:Verdict(s.maxSpeed > 0, s.name .. ": you moved (the character's speed was seen)") end
	end
end

local function LiveAny(r)
	local samples, state = {}, { keyed = false, peak = 0, glided = false }
	local function Check()
		local now = GetTime()
		local f = Facts()
		local keyDown = f.keys ~= ""
		if keyDown then
			state.lastKeyAt = now
			if not state.keyed then
				state.keyed = true
				state.textAtKey, state.shutAtKey = Gates("any")
				state.facts = ("auto=%s walking=%s activeCam=%s cine=%s"):format(tostring(f.auto), tostring(f.walking),
					tostring(f.active), tostring(f.cine))
			end
		end
		state.peak = math.max(state.peak, math.abs(f.offset))
		if state.keyed and f.glide ~= 0 then state.glided = true end
		state.t0 = state.t0 or now
		local line = ("keys=%s orbit off=%.1f glide=%.1f cam=%s"):format(keyDown and f.keys or "-", f.offset, f.glide, tostring(f.active))
		if line ~= state.last and (not state.at or now - state.at >= 0.1) then
			state.last, state.at = line, now
			samples[#samples + 1] = ("%.2f %s"):format(now - state.t0, line)
		end
		if state.keyed and not keyDown and now - state.lastKeyAt >= 2 then
			if math.abs(f.offset) < 3 and f.glide == 0 then return "back" end
			if now - state.lastKeyAt >= 12 then return "never came back" end
		end
		return nil
	end
	local how = r:WaitFor("YOUR TURN (Follow Turns): stand still, no auto-run. Tap a turn key (A or D) ONCE, a good half second, and let go.",
		{ check = Check })
	for i = 1, math.min(#samples, 120) do r:Log("sample " .. samples[i]) end
	r:Log(("turn read: %s | peak offset %.1f | glide seen %s"):format(tostring(how), state.peak, tostring(state.glided)))
	r:Log("gates at the key: " .. tostring(state.textAtKey))
	r:Log("facts at the key: " .. tostring(state.facts))
	if not state.keyed then r:Fail("no turn key was seen") return end
	if state.shutAtKey then
		r:Fail("a gate was shut while you turned: " .. state.shutAtKey)
	else
		r:Verdict(state.peak > 2, ("the view held while you turned (peak offset %.1f degrees, needs more than 2)"):format(state.peak))
		r:Verdict(state.glided and how == "back", ("the view glided back behind you (glide seen %s, ended: %s)"):format(
			tostring(state.glided), tostring(how)))
	end
end

-- In a fight (2026-12-24: both run there now): one fight, or more if the mob dies early. You tap a turn key, drag the view
-- sideways, walk off; everything readable is read each frame (our count and glide, the game's follow style at your first
-- step, our FlipCameraYaw calls), then 6 s after the fight for a move of ours nobody asked for. Whether the view itself
-- held and swung can't be read by an addon: two questions, once the fight is over.
local flips = { n = 0 }
local function LiveFight(r)
	if not flips.hooked then
		flips.hooked = true
		hooksecurefunc("FlipCameraYaw", function() flips.n = flips.n + 1 end)
	end
	local key = GetBindingKey("TURNLEFT") or GetBindingKey("TURNRIGHT")
	if not key then r:Skip("no key is bound to Turn Left or Turn Right") return end
	local s = { peak = 0, flips = 0, samples = {} }
	local t0, last, lastAt, wasMoving, flipsBefore = GetTime(), nil, 0, ns.playerMoving, flips.n
	local function Style() return tostring(GetCVar("cameraSmoothStyle")) end
	local frame = CreateFrame("Frame")
	frame:SetScript("OnUpdate", function()
		local now, fight, f = GetTime(), InCombatLockdown() and true or false, Facts()
		local keyDown, drag = f.keys ~= "", ns.LastCameraDrag()
		if fight and not s.turned then
			if keyDown and not s.keyAt then
				s.keyAt, s.gates = now, select(2, Gates("any")) or "all open"
			end
			if s.keyAt then
				s.peak = math.max(s.peak, math.abs(f.offset))
				if f.glide ~= 0 then s.glided = true end
				if not keyDown and now - s.keyAt > 0.3 and math.abs(f.offset) < 0.5 and f.glide == 0 then
					s.turned, s.took, s.flips = true, now - s.keyAt, flips.n - flipsBefore
				end
			end
		end
		if fight and s.turned and drag > s.keyAt + 0.3 then s.dragAt = drag end
		if fight and s.dragAt and not s.walkAt and ns.playerMoving and not wasMoving and not ns.IsMouseOnCamera() then
			s.walkAt, s.styleAtStep = now, Style()
		end
		if s.walkAt and not s.walked and now - s.walkAt >= 2 then
			s.walked, s.styleAfter, s.stillFight = true, Style(), fight
		end
		wasMoving = ns.playerMoving
		local line = ("fight %s keys %s off %.1f glide %.1f style %s moving %s drag %s cam %s"):format(tostring(fight), keyDown and f.keys or "-",
			f.offset, f.glide, Style(), tostring(ns.playerMoving), tostring(ns.IsMouseOnCamera() and true or false), tostring(f.active))
		if line ~= last and now - lastAt >= 0.1 and #s.samples < 150 then
			last, lastAt = line, now
			s.samples[#s.samples + 1] = ("%.2f %s"):format(now - t0, line)
		end
		local todo = not fight and not s.walked and "Hit a mob" or not s.turned and ("Stand still and tap " .. key .. ", about half a second")
			or not s.dragAt and "Drag the view sideways with the left mouse button" or not s.walkAt and "Let go of the mouse, then walk forward 3 seconds"
			or not s.walked and "Keep walking" or "Done: finish the fight"
		if todo ~= s.todo then s.todo = todo r:Sub(todo) end
	end)
	r:WaitFor(("Fight any easy mob. In the fight: tap %s once, drag the view sideways, then walk forward. The small line says what is next. If the mob dies early, hit another."):format(key),
		{ check = function() return s.walked and "done" or nil end })
	ns.TestSteps.Need(r, "outOfFight", { ask = "Finish the fight." })
	-- After the fight: nothing of ours moves the view by itself (the old angle was glided back here).
	local before, keyed = flips.n, false
	local ended = GetTime()
	while GetTime() - ended < 6 do
		if Facts().keys ~= "" then keyed = true end
		r:Sleep(0.1)
	end
	frame:SetScript("OnUpdate", nil)
	for _, line in ipairs(s.samples) do r:Log("sample " .. line) end
	r:Log(("turn: peak %.1f deg off, glide seen %s, back after %.1f s, %d camera calls, gates: %s"):format(s.peak, tostring(s.glided), s.took or -1, s.flips, tostring(s.gates)))
	r:Log(("walk: style %s at the first step, %s two seconds on, still in the fight %s"):format(tostring(s.styleAtStep), tostring(s.styleAfter), tostring(s.stillFight)))
	r:Verdict(s.peak > 5 and s.flips > 0, ("Follow Turns ran in the fight (%.0f degrees held)"):format(s.peak))
	r:Verdict(s.glided and s.turned, "its glide ended behind you in the fight")
	r:Verdict(s.styleAtStep == "1", "Follow while moving was ready at your first step in the fight (style " .. tostring(s.styleAtStep) .. ")")
	if keyed then r:Log("a turn key was pressed after the fight: its end is not judged")
	else r:Verdict(flips.n == before, ("the fight's end moved nothing (%d camera calls)"):format(flips.n - before)) end
	local _, held = r:WaitFor(("When you tapped %s in the fight: did the view hold, then glide round behind you?"):format(key),
		{ check = function() end, buttons = { "Yes", "No" } })
	r:Verdict(held == "Yes", "you saw the view hold and glide in the fight (" .. tostring(held) .. ")")
	local _, swung = r:WaitFor("When you walked off after dragging the view: did it swing round behind you?",
		{ check = function() end, buttons = { "Yes", "No" } })
	r:Verdict(swung == "Yes", "you saw the view swing behind you as you walked in the fight (" .. tostring(swung) .. ")")
end

-- One drag standing, then one walk, each only counted done right (q6806 could not say whether its "No" was the game or
-- the way it was walked): standing before and through the drag, no turn key, a clean first step. A picture of each end.
-- Every change is logged as it comes, with its time. Returns "Yes" or "No", what you saw.
local function LiveDragWalk(r, where)
	local s = { lines = {} }
	local t0, last = GetTime(), nil
	local function Say(text) s.lines[#s.lines + 1] = ("%.2f %s"):format(GetTime() - t0, text) end
	local frame = CreateFrame("Frame")
	frame:SetScript("OnUpdate", function()
		local now, moving, held, f = GetTime(), ns.playerMoving and true or false, ns.IsMouseOnCamera() and true or false, Facts()
		local line = ("fight %s moving %s mouse %s keys %s style %s swing speed %s cam %s off %s"):format(tostring(InCombatLockdown() and true or false),
			tostring(moving), tostring(held), f.keys ~= "" and f.keys or "-", tostring(GetCVar("cameraSmoothStyle")), tostring(GetCVar("cameraYawSmoothSpeed")),
			tostring(f.active), f.offset ~= 0 and "yes" or "0")
		if line ~= last and #s.lines < 200 then last = line Say(line) end
		if s.stage == "drag" then
			if moving or f.keys ~= "" then s.heldAt = nil
			elseif held then s.heldAt = s.heldAt or now
			elseif s.heldAt then
				if now - s.heldAt >= 0.5 then s.dragged = true end
				s.heldAt = nil
			end
		elseif s.stage == "walk" then
			if f.keys ~= "" or held then s.spoiled = true end
			if moving then s.walkAt = s.walkAt or now else s.walkAt = nil end
		end
	end)
	for try = 1, 3 do
		s.stage, s.dragged, s.spoiled, s.walkAt = "drag", false, false, nil
		r:WaitFor(("(%s) Stand still. Hold the left mouse button and drag the view round to the side of your character, then let go."):format(where),
			{ check = function() return s.dragged and "dragged" or nil end })
		r:Shot(where .. ", dragged", { before = 0.1 })
		s.stage = "walk"
		r:WaitFor(("(%s) Now walk straight forward and keep walking. No turning, no mouse."):format(where),
			{ check = function() return (s.spoiled or s.walkAt and GetTime() - s.walkAt >= 1.5) and "walked" or nil end })
		if not s.spoiled then r:Shot(where .. ", walking", { before = 0.1 }) break end
		r:Log(("try %d (%s): a turn key or the mouse in the walk, once more"):format(try, where))
	end
	s.stage = nil
	local _, seen = r:WaitFor(("(%s) As you walked, did the view swing round behind your character?"):format(where),
		{ check = function() end, buttons = { "Yes", "No" } })
	frame:SetScript("OnUpdate", nil)
	for _, line in ipairs(s.lines) do r:Log(where .. " " .. line) end
	if s.spoiled then r:Log(where .. ": never walked clean, the answer proves little") end
	return tostring(seen)
end

-- The angle lost (2026-12-25, a screenshot: "no matter how i turn the camera it always points my character left"). A view you
-- dragged: a turn on the spot leaves it where it is, the next walk brings it round. A glide cut short: its angle is kept,
-- the next turn key glides it home. The shots and the user say where the view is: the game tells no addon.
local function LostOn(r)
	r:Set("outsideCineCameras", true)
	r:Set("followMoveOn", true) r:Set("followMoveKeys", false)
	r:Set(ns.FOLLOW_TURNS_TAB_KEY, true) r:Set("followAnyAlways", true) r:Set("followAnyWait", 0)
	ns.FollowTurnsAsk()
	r:Sleep(1.5)
	if ns.activeCam ~= nil then r:Fail("a camera of ours has the view: " .. tostring(ns.activeCam)) return end
	return true
end
-- Every change of the follower's state from here on. (Dev only: strings made as it changes.)
local function LostWatch()
	local w = { lines = {}, t0 = GetTime(), peak = 0 }
	local frame, last = CreateFrame("Frame"), nil
	frame:SetScript("OnUpdate", function()
		local why, kept, sent, back = ns.FollowTurnsLost()
		local off, v = ns.FollowTurnsState()
		local held, left, right = ns.IsMouseOnCamera() and true or false, ns.TurnKeysDown()
		if held then w.heldAt = w.heldAt or GetTime()
		elseif w.heldAt then
			if GetTime() - w.heldAt >= 0.4 then w.dragged = true end
			w.heldAt = nil
		end
		if left or right then w.key = true elseif w.key then w.tapped = true end
		if ns.playerMoving then w.walkAt = w.walkAt or GetTime() else w.walkAt = nil end
		w.peak = math.max(w.peak, math.abs(v))
		local line = ("lost %s | kept %s | flipped about %d%s | off %s | key %s | mouse %s | moving %s | style %s"):format(tostring(why),
			kept and ("%.0f"):format(kept) or "no", back and 0 or math.floor(sent / 30 + 0.5) * 30, back and " being taken back" or "", math.abs(off) > 0.5 and "yes" or "0", tostring(left or right or false),
			tostring(held), tostring(ns.playerMoving and true or false), tostring(GetCVar("cameraSmoothStyle")))
		if line ~= last and #w.lines < 200 then last = line w.lines[#w.lines + 1] = ("%.2f %s"):format(GetTime() - w.t0, line) end
	end)
	function w.Stop(label)
		frame:SetScript("OnUpdate", nil)
		for _, line in ipairs(w.lines) do w.r:Log(label .. " " .. line) end
	end
	return w
end
local LOST_ANSWERS = { "Yes", "Behind, but it looked bad", "Not behind" }
local function LostWalk(r)
	if not LostOn(r) then return end
	local turn, w = KeyOf("TURNLEFT", "A"), LostWatch()
	w.r = r
	r:WaitFor("Stand still. Drag the view to your character's side with the left mouse button, and let go.",
		{ check = function() return w.dragged and "dragged" or nil end })
	r:Shot("drag: dragged", { before = 0.1 })
	w.key, w.tapped = false, false
	r:WaitFor(("Now HOLD %s for half a second, and let go. No mouse."):format(turn), { check = function() return w.tapped and "turned" or nil end })
	r:Sleep(1.5)
	r:Shot("drag: after the turn key, the view where you left it", { before = 0.1 })
	r:Verdict(ns.FollowTurnsLost() ~= nil and math.abs(ns.FollowTurnsState()) < 0.1, "the view waits for your walk")
	w.walkAt = nil
	r:WaitFor("Walk straight ahead and keep walking. No mouse.",
		{ check = function() return w.walkAt and GetTime() - w.walkAt >= 1 and "walking" or nil end })
	r:Shot("drag: 1 s into the walk", { before = 0.05 })
	r:WaitFor("Keep walking.", { check = function() return w.walkAt and GetTime() - w.walkAt >= 4 and "walked" or nil end })
	r:Shot("drag: 4 s into the walk", { before = 0.05 })
	w.Stop("drag")
	local _, seen = r:WaitFor("As you set off, did the camera come round behind your character, slowly enough?",
		{ check = function() end, buttons = LOST_ANSWERS })
	r:Verdict(seen == "Yes", "drag: you saw it come round behind you (" .. tostring(seen) .. ")")
end
-- (Follow Turns' tab off in mid glide stands in for CineMode ending: the same way out in the follower, "off here".)
local function LostCut(r)
	if not LostOn(r) then return end
	local turn, w = KeyOf("TURNLEFT", "A"), LostWatch()
	w.r = r
	-- (q6341: the angle was still lost from the step before, so nothing was there to be cut short.)
	local lost = ns.FollowTurnsLost()
	if lost then
		r:Log("the angle is lost as this begins: " .. lost)
		r:WaitFor("Walk straight ahead till this goes away, no mouse. Then stand still.",
			{ check = function() return w.walkAt and GetTime() - w.walkAt >= 3 and "walked" or nil end })
		r:WaitFor("Stand still.", { check = function() return not ns.playerMoving and "still" or nil end })
		r:Sleep(0.5)
		if ns.FollowTurnsLost() then w.Stop("cut") r:Fail("still lost after a walk of 3 s: " .. tostring(ns.FollowTurnsLost())) return end
	end
	w.key, w.tapped = false, false
	r:WaitFor(("Stand still, no mouse. HOLD %s for half a second, and let go."):format(turn),
		{ check = function() return w.tapped and "turned" or nil end })
	local off = ns.FollowTurnsState()
	r:Set(ns.FOLLOW_TURNS_TAB_KEY, false)
	ns.FollowTurnsAsk()
	r:Sleep(1)
	local _, kept = ns.FollowTurnsLost()
	r:Verdict(kept ~= nil and math.abs(kept) > 15, ("the glide was cut short and its angle kept (off %.0f, kept %s)"):format(off, tostring(kept)))
	r:Shot("cut: stopped partway", { before = 0.1 })
	r:Set(ns.FOLLOW_TURNS_TAB_KEY, true)
	ns.FollowTurnsAsk()
	r:Sleep(0.5)
	w.key, w.tapped, w.peak = false, false, 0
	r:WaitFor(("Now tap %s once."):format(turn), { check = function() return w.tapped and "tapped" or nil end })
	for _ = 1, 16 do
		r:Sleep(0.5)
		if math.abs(ns.FollowTurnsState()) < 0.1 then break end
	end
	r:Shot("cut: after the turn key", { before = 0.1 })
	w.Stop("cut")
	local why, left = ns.FollowTurnsLost()
	r:Verdict(why == nil and left == nil and math.abs(ns.FollowTurnsState()) < 0.1, ("the kept angle was glided home (fastest %.0f deg/s)"):format(w.peak))
	local _, seen = r:WaitFor("After that last tap, did the camera glide back behind your character, slowly enough?",
		{ check = function() end, buttons = LOST_ANSWERS })
	r:Verdict(seen == "Yes", "cut: you saw it glide home behind you (" .. tostring(seen) .. ")")
end

-- Running with the right mouse button held (2026-12-26, a player's clip: "it runs at 40 degrees left, or 15 degrees right ...
-- gets stuck at this angle"). Pressing it should turn you to face where the camera looks. Does it still, once FlipCameraYaw
-- moved the view by an angle never flipped back? By numbers: your facing before the press and after; by eye: the shots.
local steerFlipped = 0 -- (what the step flipped and didn't flip back yet: putBack does it)
local function SteerFlip(deg)
	steerFlipped = steerFlipped + deg
	ns.CallCameraFunction("FlipCameraYaw", deg)
end
local function SteerWatch()
	local s, frame = { off = 0 }, CreateFrame("Frame")
	frame:SetScript("OnUpdate", function()
		local now, looking, face = GetTime(), IsMouselooking() and true or false, ns.FacingDegrees()
		if looking then
			if not s.lookAt then
				s.lookAt, s.before, s.after = now, s.last or face, nil
				s.off, s.sent = ns.FollowTurnsState(), select(3, ns.FollowTurnsLost())
			elseif not s.after and now - s.lookAt >= 0.2 then
				s.after = face
			end
		else
			s.lookAt, s.last = nil, face
		end
		s.runAt = looking and ns.playerMoving and (s.runAt or now) or nil
	end)
	function s.Stop() frame:SetScript("OnUpdate", nil) end
	return s
end
-- One run with the button held; returns how far the press turned you (left positive).
local function SteerHold(r, s, label, ask, secs)
	s.after, s.runAt = nil, nil
	r:WaitFor(ask, { check = function() return s.after and s.runAt and GetTime() - s.runAt >= (secs or 1.5) and "running" or nil end })
	r:Shot("steer: " .. label, { before = 0.05 })
	-- (Your facing at the shot, once the view came round: read 0.2 s after the press it said nothing of that, run q5f1d.)
	local before, after = s.before, ns.FacingDegrees()
	local by = before and after and (after - before + 180) % 360 - 180
	local _, _, sent = ns.FollowTurnsLost()
	r:Log(("steer %s: the press turned you %s deg (facing %s to %s) | the view was %.0f off at the press, %.1f of it ours | ours left at the shot %.1f | still held at the shot %s"):format(
		label, by and ("%.1f"):format(by) or "?", tostring(before), tostring(after), s.off, s.sent or 0, sent, tostring(s.runAt ~= nil)))
	r:WaitFor("Let go of everything and stand still.",
		{ check = function() return not IsMouselooking() and not ns.playerMoving and "still" or nil end })
	r:Sleep(0.7)
	return by, sent
end
local function LiveSteer(r)
	if not LostOn(r) then return end
	local s = SteerWatch()
	local HOLD = "Hold the RIGHT mouse button and your forward key, and keep running. Don't move the mouse."
	r:Log(("Camera Following Style %s, yours %s, Follow while moving %s"):format(tostring(GetCVar("cameraSmoothStyle")),
		ns.YourFollowStyle(), ns.FollowMovingState()))
	-- 1. The game by itself: Follow Turns off, nothing flipped, 60 flipped, flipped back.
	if not r:Proven("followturns q10dc: with 60 flipped the press turned you 0 degrees and you ran side-on; flipped back, straight") then
	r:Set(ns.FOLLOW_TURNS_TAB_KEY, false)
	ns.FollowTurnsAsk()
	r:Sleep(0.5)
	SteerHold(r, s, "game, nothing flipped", "(1 of 4) " .. HOLD)
	SteerFlip(60)
	r:Shot("steer: game, 60 flipped, standing", { before = 0.3 })
	local flipped = SteerHold(r, s, "game, 60 flipped", "(2 of 4) " .. HOLD)
	SteerFlip(-60)
	SteerHold(r, s, "game, flipped back", "(3 of 4) " .. HOLD)
	r:Verdict(flipped ~= nil, "the press was read with 60 flipped")
	end
	-- 2. The player's way: a turn by key, the button pressed while the view is still off. (It waits 2 s before it glides back
	-- here, time to get from the key to the mouse with all of the turn still in the view.)
	r:Set(ns.FOLLOW_TURNS_TAB_KEY, true)
	r:Set("followAnyWait", 2) r:Set("followAnyChase", 0)
	ns.FollowTurnsAsk()
	r:Sleep(0.5)
	local w = LostWatch()
	w.r = r
	local turnedBy, sent = SteerHold(r, s, "Follow Turns, pressed with the view off", ("Two things, one after the other. No mouse yet: turn with your turn-left KEY on the keyboard (%s) for half a second. Let go, and AT ONCE hold the RIGHT mouse button and your forward key till this changes. Don't move the mouse."):format(
		KeyOf("TURNLEFT", "A")), 3)
	-- (What we flipped, not the count: forward pressed in the same moment hands the count over, run q5f1d.)
	local cut, by = math.abs(s.sent or 0) > 20, turnedBy and math.abs(turnedBy) or 999
	r:Shot("steer: Follow Turns, standing after it", { before = 0.1 })
	w.Stop("steer")
	s.Stop()
	r:Verdict(cut, ("the button went down with the view still off (%.0f deg of ours)"):format(s.sent or 0))
	r:Verdict(by < 2, ("bringing the view round did not turn you (%.1f deg)"):format(by))
	r:Verdict(math.abs(sent) < 1, ("nothing of ours is left in the view 3 s into the run (%.1f deg)"):format(sent))
	local _, seen = r:WaitFor("As you ran, did the camera come round softly behind your character, and did you then run straight ahead?",
		{ check = function() end, buttons = { "Yes", "Straight, but it looked bad", "No, at an angle" } })
	r:Verdict(seen == "Yes", "steer: you saw it come round and ran straight ahead (" .. tostring(seen) .. ")")
end

-- A turn key soon after steering with the right button (the user's clip, 2026-12-27: a turn 1.9 s into a run took the view
-- along, the next one was followed). Two turns: right after the button is let go in mid run, and just after setting off again.
-- By numbers: 15 degrees into the turn, how much of it we took back out of the view (0: it went along).
-- (q1c9b: "hold LEFT", the arrow key, read as the left mouse button, as in q10dc: the keys by their whole names now, either
-- way round, and the small line says what was seen so far.)
local ARROWS = { LEFT = "the LEFT ARROW key", RIGHT = "the RIGHT ARROW key" }
local function TurnKeys()
	local names = {}
	for _, action in ipairs({ "TURNLEFT", "TURNRIGHT" }) do
		for _, key in ipairs({ GetBindingKey(action) }) do
			if not key:find("PAD") then names[#names + 1] = ARROWS[key] or "the " .. key .. " key" end
		end
	end
	return #names > 0 and table.concat(names, " or ") or "a turn key"
end
local function LiveSteered(r)
	if not LostOn(r) then return end
	local turn, s, seen = TurnKeys(), nil, nil
	local function Wrap(deg) return (deg + 180) % 360 - 180 end
	local tick = CreateFrame("Frame")
	film.tick = tick -- (a Stop clears it)
	tick:SetScript("OnUpdate", function()
		if not s then return end
		local now, face, key = GetTime(), ns.FacingDegrees(), ns.TurnKeyHeld()
		local _, _, sent = ns.FollowTurnsLost()
		s.runAt = ns.playerMoving and (s.runAt or now) or nil
		if IsMouselooking() then
			s.lookAt, s.freeAt = s.lookAt or now, nil
		elseif s.lookAt then
			if now - s.lookAt >= 0.3 then s.freeAt = now end
			s.lookAt = nil
		end
		-- (The left button moves the view off you: the feature waits then, as it should. Steer again, or the try doesn't count.)
		local left = IsMouseButtonDown("LeftButton") and true or false
		if left and not s.turnAt then s.freeAt, s.dragged = nil, true elseif s.freeAt then s.dragged = nil end
		local from = s.again and s.runAt or not s.again and s.freeAt
		if key and not s.turnAt and s.runAt and from and s.last then
			s.turnAt, s.since, s.quiet = now, now - from, ns.MoveFollowQuiet(now)
			s.from, s.sent = s.last, sent
		end
		-- (Every press as it comes, so a try that doesn't count says why.)
		local line = ("running %s | steering %s | left mouse button %s | turn key %s"):format(tostring(s.runAt ~= nil),
			tostring(s.lookAt ~= nil), tostring(left), tostring(key and true or false))
		if line ~= seen then
			seen = line
			r:Log("steered: " .. line)
			r:Sub(s.dragged and not s.lookAt and not s.again and "That was the LEFT mouse button. Steer with the RIGHT one again, then the turn key." or not s.runAt and "Seen: not running yet"
				or s.again and "Seen: running. Now the turn key." or s.freeAt and "Seen: running, steered. Now the turn key."
				or s.lookAt and "Seen: running, steering. Let go of the mouse, then the turn key." or "Seen: running. Now steer.")
		end
		if s.turnAt and not s.upAt and face then
			local turned = Wrap(face - s.from)
			if not s.held and math.abs(turned) >= 15 then s.held, s.at = Wrap(s.sent - sent) / turned, turned end
			s.turned = turned
			if not key then s.upAt = now end
		end
		s.last = face
	end)
	local function One(label, ask, again)
		for try = 1, 3 do
			if again and ns.playerMoving then -- (from standing, each try)
				s = nil
				r:WaitFor("Stop running and stand still.", { check = function() return not ns.playerMoving and "still" or nil end })
				r:Sleep(0.7)
			end
			s, seen = { again = again }, nil
			r:WaitFor(ask, { check = function() return s.upAt and "turned" or nil end })
			r:Sleep(2.5)
			local off = ns.FollowTurnsState()
			r:Log(("steered %s: the turn began %.2f s after, waiting %s; turned %.0f deg, held out of the view %s of the first %.0f; %.1f off 2.5 s later"):format(
				label, s.since, tostring(s.quiet), s.turned, s.held and ("%.0f%%"):format(s.held * 100) or "?", s.at or 0, off))
			-- (Later than this the old code followed it too: it proves nothing.)
			if s.held and s.since < 2.2 and not s.dragged then
				r:Verdict(s.held > 0.6 and not s.quiet, ("steered %s: the view held as you turned (%.0f%%)"):format(label, s.held * 100))
				return
			end
			r:Log(("steered %s: try %d, %s"):format(label, try, s.dragged and "the left mouse button was used" or s.held and "the turn came too late" or "too short a turn"))
		end
		r:Skip("steered " .. label .. ": no turn in time")
	end
	One("in this run", ("Run forward and keep running. Steer with the RIGHT mouse button for a second, let go of it, then AT ONCE turn for half a second with your KEYBOARD: %s."):format(turn))
	One("before this run", ("No mouse now. Run forward, and one second later turn for half a second with your KEYBOARD: %s."):format(turn), true)
	s = nil
	FilmStop()
	local _, answer = r:WaitFor("Both times you turned with the key, did the camera hold and then glide round behind your character?",
		{ check = function() end, buttons = { "Yes", "Only one of them", "No" } })
	r:Verdict(answer == "Yes", "steered: you saw it glide both times (" .. tostring(answer) .. ")")
end

-- The view dragged in mid run (the user, 2026-12-27: "annoying to have it snap back right away"). Five short runs, the same
-- drag in each. 1: today, the real feature. The rest with Follow Turns off, the step writing the game's own follow as the
-- button goes down, 3 s after it is let go, and as you stop:
--   speed: the follow left on, its swing speed 1, then 90 (does a swing held to a crawl go on when let run?)
--   style: the follow off, then on in mid run. nudge: the same, and a hair of a camera turn (does that set it off?)
--   stop:  the follow off till you stop, on as you stand; then you run again (held for the run, round at the next one).
-- Where the view is, the shots say: the game tells no addon. The verdicts only say each run was what it should be.
local MID = {
	{ key = "today" },
	{ key = "speed", press = { "cameraYawSmoothSpeed", "1" }, later = { "cameraYawSmoothSpeed", "90" } },
	{ key = "style", press = { "cameraSmoothStyle", "0" }, later = { "cameraSmoothStyle", "1" } },
	{ key = "nudge", press = { "cameraSmoothStyle", "0" }, later = { "cameraSmoothStyle", "1" }, nudge = true },
	{ key = "stop", press = { "cameraSmoothStyle", "0" }, stop = { "cameraSmoothStyle", "1" }, again = true },
}
local MID_HOLD, MID_END = 3, 5.5 -- seconds after the button is let go: the change, the last shot of the run
local function LiveMidDrag(r)
	if not LostOn(r) then return end
	local fwd = KeyOf("MOVEFORWARD", "W")
	local s, t, yours = {}, nil, nil
	-- (The kit waits for ever on a check that is true already.)
	local function Wait(text, check)
		if not check() then r:WaitFor(text, { check = function() return check() and "done" or nil end }) end
	end
	local function Note(text) r:Log(("mid %s: %.2f %s"):format(t.key, s.moveAt and GetTime() - s.moveAt or 0, text)) end
	local function Write(what, why)
		SetCVar(what[1], what[2])
		Note(("%s: %s written %s, reads %s"):format(why, what[1], what[2], tostring(GetCVar(what[1]))))
	end
	local tick = CreateFrame("Frame")
	film.tick = tick -- (a Stop clears it)
	tick:SetScript("OnUpdate", function()
		if not t then return end
		local now, moving, held = GetTime(), ns.playerMoving and true or false, ns.IsMouseOnCamera() and true or false
		if s.nudging then
			s.nudging, film.turning = nil, nil
			ns.CallCameraFunction("MoveViewLeftStop")
		end
		if moving and not s.moveAt then s.moveAt = now Note("running") end
		if s.moveAt and not moving and not s.stopAt then
			s.stopAt = now
			Note("stopped")
			if t.stop then Write(t.stop, "stopped") end
		end
		if s.ask and held and not s.pressAt and not s.freeAt then
			s.pressAt = now
			Note("button down")
			if t.press then Write(t.press, "button down") end
		elseif s.pressAt and not held and not s.freeAt then
			if now - s.pressAt >= 0.3 then
				s.freeAt = now
				Note(("let go after %.2f s"):format(now - s.pressAt))
			else
				s.pressAt = nil -- (a click: the drag is still to come)
			end
		elseif s.freeAt and held then
			s.spoiled = true
		end
		if t.later and s.freeAt and not s.stopAt and not s.laterAt and now - s.freeAt >= MID_HOLD then
			s.laterAt = now
			Write(t.later, "let run")
			if t.nudge then
				s.nudging, film.turning = true, "MoveViewLeft"
				ns.CallCameraFunction("MoveViewLeftStart", 0.01)
			end
		end
		local style, speed = GetCVar("cameraSmoothStyle"), GetCVar("cameraYawSmoothSpeed")
		local off = ns.FollowTurnsState()
		local line = ("style %s speed %s ours %s flipped %.0f camera %s"):format(tostring(style), tostring(speed),
			math.abs(off) > 0.5 and "off" or "0", select(3, ns.FollowTurnsLost()), tostring(ns.activeCam))
		if line ~= s.line then s.line = line Note(line) end
	end)
	local function Until(seconds) return s.stopAt or s.freeAt and GetTime() - s.freeAt >= seconds end
	local function One(n, again)
		Wait("Let go of everything and stand still.", function() return not ns.playerMoving end)
		t, s = nil, {}
		if MID[n].key ~= "today" then
			r:Set(ns.FOLLOW_TURNS_TAB_KEY, false)
			ns.FollowTurnsAsk()
			ns.MoveFollowCheck()
			r:Sleep(0.6)
			if not yours then -- (only now: with the feature on, the game's settings read ours)
				yours = {}
				for _, cvar in ipairs(FILM_CVARS) do
					yours[cvar] = GetCVar(cvar)
					r:Keep("cvar:" .. cvar, yours[cvar])
				end
				r:Log(("yours: style %s, swing speed %s"):format(tostring(yours.cameraSmoothStyle), tostring(yours.cameraYawSmoothSpeed)))
			end
			SetCVar("cameraSmoothStyle", "1")
			SetCVar("cameraYawSmoothSpeed", "90")
		end
		r:Sleep(0.6)
		local word = ("(%d of %d) "):format(n, #MID)
		t = MID[n]
		local readyStyle = GetCVar("cameraSmoothStyle")
		-- (3.5 s of running first: the swing of the run's own start is over by then.)
		Wait(word .. ("HOLD %s and keep running straight. No mouse yet."):format(fwd),
			function() return s.stopAt or s.moveAt and GetTime() - s.moveAt >= 3.5 end)
		s.ask = true
		Wait(word .. "Keep running. With the LEFT mouse button, drag the view to your character's side, then let go of the mouse.",
			function() return s.stopAt or s.freeAt end)
		if s.freeAt then
			r:Shot("mid " .. t.key .. ": just let go", { before = 0.05 })
			Wait(word .. "Keep running, hands off the mouse.", function() return Until(2) end)
			r:Shot("mid " .. t.key .. ": 2 s after", { before = 0.05 })
			Wait(word .. "Keep running, hands off the mouse.", function() return Until(MID_END) end)
			r:Shot("mid " .. t.key .. ": 5.5 s after", { before = 0.05 })
		end
		local ran = s.freeAt and (s.stopAt or GetTime()) - s.freeAt or 0
		if not s.stopAt then
			Wait("LET GO of " .. fwd .. " now.", function() return s.stopAt end)
		end
		if (ran < MID_END or s.spoiled) and not again then
			r:Log(("mid %s: %s, once more"):format(t.key, s.spoiled and "the mouse was used again" or "stopped too soon"))
			return One(n, true)
		end
		r:Sleep(1.5)
		r:Shot("mid " .. t.key .. ": standing after it", { before = 0.05 })
		r:Verdict(readyStyle == "1", ("mid %s: the game's follow was on before your first step (style %s)"):format(t.key, tostring(readyStyle)))
		r:Verdict(ran >= MID_END and not s.spoiled, ("mid %s: you ran on %.1f s after the drag, no mouse"):format(t.key, ran))
		if t.again then
			s.walkAt = nil
			r:WaitFor(word .. ("Once more: HOLD %s and run. No mouse."):format(fwd), { check = function()
				s.walkAt = ns.playerMoving and (s.walkAt or GetTime()) or nil
				return s.walkAt and GetTime() - s.walkAt >= 3 and "running" or nil
			end })
			r:Shot("mid " .. t.key .. ": 3 s into the next run", { before = 0.05 })
		end
		if t.key == "today" then
			local _, seen = r:WaitFor("When you let go of the mouse, did the view come back behind you, the way that annoys you?",
				{ check = function() end, buttons = { "Yes", "It came back, but not like that", "It stayed" } })
			r:Verdict(seen == "Yes", "mid today: this is the snap you mean (" .. tostring(seen) .. ")")
		end
	end
	for n = r:Proven("followturns q4a21: a view dragged in mid run came back as the button was let go; the user: the snap they mean") and 2 or 1, #MID do One(n) end
	t = nil
	FilmStop()
	for _, cvar in ipairs({ "cameraSmoothStyle", "cameraYawSmoothSpeed" }) do
		if yours[cvar] ~= nil then SetCVar(cvar, yours[cvar]) end
	end
end

-- Camera comes back: When you stop, the real feature (Camera.lua, m.Hold). The row by its own picks, then one run: the view
-- dragged stays while you run and as you stand, and comes round on the next run.
local function LiveHoldRow(r)
	r:Set("outsideCineCameras", true) r:Set("cameraModes", true) r:Set("cameraControls", true)
	r:Set(ns.FOLLOW_TURNS_TAB_KEY, true) r:Set("followAnyAlways", true)
	r:Set("followMoveOn", true) r:Set("followMoveKeys", false) r:Set("followMoveHold", false)
	ns.FollowTurnsAsk()
	ns.OpenSettingByKey("followMoveHold")
	r:Sleep(0.6)
	local tab, panel = ns.followTurnsTab, SettingsPanel
	local picks = tab and tab.back and tab.back.picks
	if not (picks and picks:IsVisible()) then r:Fail("the Camera comes back row is not on screen") return end
	r:Verdict(picks:GetEffectiveAlpha() > 0.9, ("the row is lit, no card over the page (%.2f)"):format(picks:GetEffectiveAlpha()))
	local over = r:Overlaps(picks, panel)
	r:Verdict(#over == 0, "Camera comes back: nothing over it " .. table.concat(over, ", "))
	r:Shot("Camera comes back: Right away", { behind = panel })
	picks.buttons[2]:Click()
	r:Verdict(ns.db.followMoveHold == true and ns.db.followMoveKeys == false, "a click on When you stop saves it (" .. tostring(ns.db.followMoveHold) .. ")")
	r:Shot("Camera comes back: When you stop", { behind = panel })
	picks.buttons[3]:Click()
	r:Verdict(ns.db.followMoveHold == true and ns.db.followMoveKeys == true, "a click on When you turn saves it")
	r:Shot("Camera comes back: When you turn", { behind = panel })
	tab.follow.switch:Click()
	r:Sleep(0.3)
	r:Verdict(ns.db.followMoveOn == false and not picks.buttons[2]:IsEnabled() and picks:GetAlpha() < 0.6,
		("Follow while moving off greys the row, to the eye too (%.2f)"):format(picks:GetAlpha()))
	r:Shot("Camera comes back: Follow while moving off", { behind = panel })
	tab.follow.switch:Click()
	r:Sleep(0.3)
	r:Verdict(ns.db.followMoveOn == true and picks.buttons[2]:IsEnabled() and picks:GetAlpha() > 0.9, "Follow while moving on lights it again")
	picks.buttons[1]:Click()
	r:Verdict(ns.db.followMoveHold == false, "a click on Right away saves it")
	ns.TestKit.CloseSettings()
end
local function LiveHold(r)
	if not LostOn(r) then return end
	r:Set("followMoveHold", true)
	r:Sleep(0.6)
	local fwd, w = KeyOf("MOVEFORWARD", "W"), LostWatch()
	w.r = r
	if ns.playerMoving then
		r:WaitFor("Let go of everything and stand still.", { check = function() return not ns.playerMoving and "still" or nil end })
	end
	r:Verdict(GetCVar("cameraSmoothStyle") == "1", "the game's follow is ready before you run")
	local ran
	for try = 1, 2 do
	r:WaitFor(("HOLD %s and keep running straight. No mouse yet."):format(fwd),
		{ check = function() return w.walkAt and GetTime() - w.walkAt >= 3.5 and "running" or nil end })
	w.dragged = nil
	r:WaitFor("Keep running. With the LEFT mouse button, drag the view to your character's side, then let go of the mouse.",
		{ check = function() return w.dragged and "dragged" or nil end })
	local freeAt = GetTime()
	r:Shot("hold: just let go", { before = 0.05 })
	r:WaitFor("Keep running, hands off the mouse.", { check = function() return (not ns.playerMoving or GetTime() - freeAt >= 5) and "5 s" or nil end })
	ran = ns.playerMoving
	if ran or try == 2 then break end
	r:Log("hold: stopped too soon, once more")
	r:Sleep(1)
	end
	r:Shot("hold: 5 s after, still running", { before = 0.05 })
	r:Verdict(ran and GetCVar("cameraSmoothStyle") == "0", ("5 s after the drag you still ran and the game's follow was off (%s, style %s)"):format(
		tostring(ran), tostring(GetCVar("cameraSmoothStyle"))))
	if ns.playerMoving then
		r:WaitFor("LET GO of " .. fwd .. " now.", { check = function() return not ns.playerMoving and "let go" or nil end })
	end
	r:Sleep(0.3)
	r:Verdict(GetCVar("cameraSmoothStyle") == "1", "ready again as you stopped")
	r:Shot("hold: standing after it", { before = 1 })
	w.walkAt = nil
	r:WaitFor(("Once more: HOLD %s and run. No mouse."):format(fwd),
		{ check = function() return w.walkAt and GetTime() - w.walkAt >= 3 and "running" or nil end })
	r:Shot("hold: 3 s into the next run", { before = 0.05 })
	w.Stop("hold")
	local _, seen = r:WaitFor("Did the view stay where you put it till you stopped, then come round behind you as you ran again?",
		{ check = function() end, buttons = { "Yes", "Yes, but it looked bad", "No" } })
	r:Verdict(seen == "Yes", "hold: it stayed, then came round (" .. tostring(seen) .. ")")
end

-- Camera comes back: When you turn, the real feature (Camera.lua, m.Rest): dragged standing, a run by the player's own
-- forward key leaves the view where it is; a turn key tapped, the next run brings it round. (Ledger: K1 to K3.)
local MOUSE_KEYS = { BUTTON3 = "the MIDDLE MOUSE button", BUTTON4 = "MOUSE BUTTON 4", BUTTON5 = "MOUSE BUTTON 5" }
local function LiveKeys(r)
	if not LostOn(r) then return end
	r:Set("followMoveHold", true) r:Set("followMoveKeys", true)
	r:Sleep(0.6)
	local fwd, w = KeyOf("MOVEFORWARD", "W"), LostWatch()
	fwd = MOUSE_KEYS[fwd] or fwd
	w.r = r
	if ns.playerMoving then
		r:WaitFor("Let go of everything and stand still.", { check = function() return not ns.playerMoving and "still" or nil end })
	end
	r:Verdict(GetCVar("cameraSmoothStyle") == "1", "the game's follow is ready before the drag")
	w.dragged, w.tapped, w.key = nil, nil, nil
	r:WaitFor("Stand still. With the LEFT mouse button, drag the view to your character's side, then let go.",
		{ check = function() return w.dragged and "dragged" or nil end })
	r:Sleep(0.3)
	r:Verdict(GetCVar("cameraSmoothStyle") == "0", "the drag let go: the game's follow is off before you run")
	r:Shot("keys: dragged, standing", { before = 0.05 })
	w.walkAt = nil
	r:WaitFor(("HOLD %s and run straight. No turn key, no other mouse button."):format(fwd),
		{ check = function() return w.walkAt and GetTime() - w.walkAt >= 4 and "running" or nil end })
	r:Shot("keys: 4 s into the run, still from the side", { before = 0.05 })
	r:Verdict(not w.key and GetCVar("cameraSmoothStyle") == "0", ("no turn key in the run (%s), the game's follow stayed off (%s)"):format(
		tostring(w.key or false), tostring(GetCVar("cameraSmoothStyle"))))
	if ns.playerMoving then
		r:WaitFor("LET GO of " .. fwd .. " now.", { check = function() return not ns.playerMoving and "let go" or nil end })
	end
	r:Sleep(0.4)
	w.tapped, w.key = nil, nil
	r:WaitFor(("Stand still. Now tap %s once, briefly."):format(TurnKeys()), { check = function() return w.tapped and "tapped" or nil end })
	r:Sleep(0.3)
	r:Verdict(GetCVar("cameraSmoothStyle") == "1", "the turn key: the game's follow is ready again")
	r:Shot("keys: standing after the turn key", { before = 0.05 })
	w.walkAt = nil
	r:WaitFor(("Once more: HOLD %s and run straight."):format(fwd),
		{ check = function() return w.walkAt and GetTime() - w.walkAt >= 3 and "running" or nil end })
	r:Shot("keys: 3 s into the run after it, from behind", { before = 0.05 })
	w.Stop("keys")
	local _, seen = r:WaitFor("Did the view stay on your side for the first run, then come round behind you on the run after the turn key?",
		{ check = function() end, buttons = { "Yes", "Yes, but it looked bad", "No" } })
	r:Verdict(seen == "Yes", "keys: it stayed, then came round (" .. tostring(seen) .. ")")
end

ns.TestKit.Define({
	name = "followturns",
	key = "followTurnsTest",
	title = "Follow Turns",
	about = "the standalone Follow Turns read gate by gate, then one real key turn standing still, on auto-run and on an RP walk",
	gamepad = false, -- (turn keys)
	needs = "Open ground, out of a fight, standing; a turn key (A or D)",
	settings = { "outsideCineCameras", "cameraControls", "followAnyAlways", "followAnyWait", "followAnyChase", "followAnyDrift", "followMoveOn", "followMoveHold", "followMoveKeys", "followMoveRespect", "tabOn:Shoulder Cam/page:followturns" }, -- (the tab ships off)
	putBack = function(extra)
		FilmStop()
		MoveSpeed()
		if steerFlipped ~= 0 then
			ns.CallCameraFunction("FlipCameraYaw", -steerFlipped)
			steerFlipped = 0
		end
		local n = 0
		for _, cvar in ipairs(FILM_CVARS) do
			local was = extra["cvar:" .. cvar]
			if was and was ~= "<nil>" then
				SetCVar(cvar, was)
				n = n + 1
			end
		end
		return n .. " camera setting(s) of yours put back"
	end,
	files = { "Camera/FollowTurns.lua", "Camera/CameraFollower.lua", "Camera/Camera.lua", "Camera/CameraScripts.lua" },
	context = function()
		return ("followAnyAlways %s, outsideCineCameras %s, cameraModes %s, loaded: FollowAnywhereOn %s"):format(
			tostring(ns.db.followAnyAlways), tostring(ns.db.outsideCineCameras), tostring(ns.db.cameraModes), tostring(ns.FollowAnywhereOn ~= nil))
	end,
	steps = {
		{ key = "gates", title = "every gate of the standalone, read", run = function(r)
			-- (The kit runs with CineMode off: the feature needs the Allow outside CineMode tick, as the cameras do.)
			r:Set("outsideCineCameras", true)
			r:Set(ns.FOLLOW_TURNS_TAB_KEY, true) r:Set("followAnyAlways", true)
			ns.FollowTurnsAsk()
			r:Sleep(1.5)
			r:Verdict(ns.FollowAnywhereOn ~= nil, "the standalone's code is loaded (ns.FollowAnywhereOn)")
			local text, shut = Gates("any")
			r:Log("any gates (at rest): " .. text)
			r:Verdict(shut == nil, "no gate shut at rest" .. (shut and (", first shut: " .. shut) or ""))
			r:Verdict(ns.FollowAnywhereOn() == true, "Always ticked: the row says follow")
			local tab = ns.followTurnsTab
			if tab and tab.Status then
				r:Verdict(tab.Status() == "follow", "the chip says Following (it reads " .. tostring(tab.Status()) .. ")")
			else
				r:Log("the Follow tab was not built yet (the chip is read when it is)")
			end
			local f = Facts()
			r:Log(("scene at rest: auto=%s walking=%s activeCam=%s cine=%s"):format(
				tostring(f.auto), tostring(f.walking), tostring(f.active), tostring(f.cine)))
		end },
		{ key = "any", title = "Follow Turns: one real turn, standing", run = function(r)
			LiveAny(r)
		end },
		{ key = "chase", title = "Follow while turning: one held turn at 45 degrees", run = function(r)
			r:Set("outsideCineCameras", true)
			r:Set(ns.FOLLOW_TURNS_TAB_KEY, true) r:Set("followAnyAlways", true) r:Set("followAnyChase", 45)
			ns.FollowTurnsAsk()
			LiveChase(r, 45)
		end },
		{ key = "cornerOn", title = "Corner run, Follow Turns on: every frame", run = function(r)
			r:Set("outsideCineCameras", true)
			r:Set(ns.FOLLOW_TURNS_TAB_KEY, true) r:Set("followAnyAlways", true)
			ns.FollowTurnsAsk()
			LiveCorner(r, "on, Follow Turns on")
		end },
		{ key = "cornerOff", title = "Corner run, Follow Turns off: every frame", run = function(r)
			r:Set(ns.FOLLOW_TURNS_TAB_KEY, false)
			ns.FollowTurnsAsk()
			LiveCorner(r, "off, Follow Turns off")
		end },
		{ key = "drift", title = "Drift back: a stopped follow glides home", run = function(r)
			r:Set("outsideCineCameras", true)
			r:Set(ns.FOLLOW_TURNS_TAB_KEY, true) r:Set("followAnyAlways", true)
			r:Set("followAnyWait", 5) r:Set("followAnyChase", 0) r:Set("followAnyDrift", 3)
			ns.FollowTurnsAsk()
			LiveDrift(r, 3)
		end },
		{ key = "moveReal", title = "The game's follow, 8 walks filmed: what starts its swing", run = function(r)
			r:Set(ns.FOLLOW_TURNS_TAB_KEY, false) -- (ours stays out: only the game's follow is filmed)
			ns.FollowTurnsAsk()
			if ns.activeCam ~= nil then r:Fail("a camera of ours has the view: " .. tostring(ns.activeCam)) return end
			LiveMoveReal(r)
		end },
		{ key = "moveShip", title = "Follow while moving itself, 6 short walks filmed", run = function(r)
			r:Set("outsideCineCameras", true)
			r:Set(ns.FOLLOW_TURNS_TAB_KEY, true) r:Set("followAnyAlways", true)
			r:Set("followAnyWait", 0) r:Set("followAnyChase", 0)
			r:Set("followMoveOn", true) r:Set("followMoveKeys", false) r:Set("followMoveRespect", false)
			ns.FollowTurnsAsk()
			r:Sleep(1.5)
			if ns.activeCam ~= nil then r:Fail("a camera of ours has the view: " .. tostring(ns.activeCam)) return end
			if not ns.MOVE_FOLLOW_CVARS or not ns.MOVE_FOLLOW_CVARS.active then
				r:Fail("Follow while moving is not ready: " .. tostring(ns.FollowMovingState())) return
			end
			LiveMoveShip(r)
		end },
		{ key = "cancel", title = "Short taps filmed: which way cancels a turn at once", run = function(r)
			r:Set("outsideCineCameras", true)
			r:Set("followAnyAlways", true)
			r:Set("followMoveOn", false) -- (the step sets the game's follow itself)
			r:Set(ns.FOLLOW_TURNS_TAB_KEY, false)
			ns.FollowTurnsAsk()
			r:Sleep(1.5)
			if ns.activeCam ~= nil then r:Fail("a camera of ours has the view: " .. tostring(ns.activeCam)) return end
			LiveCancel(r)
		end },
		{ key = "fight", title = "One short fight: a turn, a drag, a walk",
			proven = "followturns q6806: held 83 deg in the fight, glided back, 0 blocked, seen by the user; the walk is step fightwalk's", run = function(r)
			r:Set("outsideCineCameras", true)
			r:Set(ns.FOLLOW_TURNS_TAB_KEY, true) r:Set("followAnyAlways", true)
			r:Set("followAnyWait", 0) r:Set("followMoveOn", true) r:Set("followMoveKeys", false) r:Set("followMoveRespect", false)
			ns.FollowTurnsAsk()
			r:Sleep(1.5)
			if ns.activeCam ~= nil then r:Fail("a camera of ours has the view: " .. tostring(ns.activeCam)) return end
			if not ns.MOVE_FOLLOW_CVARS.active then r:Fail("Follow while moving is not ready: " .. tostring(ns.FollowMovingState())) return end
			LiveFight(r)
		end },
		{ key = "fightwalk", title = "Drag and walk, out of a fight and in one", run = function(r)
			r:Set("outsideCineCameras", true)
			r:Set(ns.FOLLOW_TURNS_TAB_KEY, true) r:Set("followAnyAlways", true)
			r:Set("followMoveOn", true) r:Set("followMoveKeys", false) r:Set("followMoveRespect", false)
			ns.FollowTurnsAsk()
			r:Sleep(1.5)
			if ns.activeCam ~= nil then r:Fail("a camera of ours has the view: " .. tostring(ns.activeCam)) return end
			if not ns.MOVE_FOLLOW_CVARS.active then r:Fail("Follow while moving is not ready: " .. tostring(ns.FollowMovingState())) return end
			local out = LiveDragWalk(r, "out of a fight")
			if not ns.TestSteps.Need(r, "fight", { ask = "Now hit an easy mob and stay in the fight." }) then return end
			local inFight = LiveDragWalk(r, "in the fight")
			r:Log(("the swing: out of a fight %s, in the fight %s"):format(out, inFight))
			r:Verdict(out == "Yes", "out of a fight the view swung behind you (" .. out .. ")")
			r:Verdict(inFight == "Yes", "in a fight the view swung behind you (" .. inFight .. ")")
		end },
		{ key = "moveFollow", title = "The game's follow while moving: forward, back, both strafes", run = function(r)
			r:Set(ns.FOLLOW_TURNS_TAB_KEY, false) -- (ours stays out: only the game's follow is measured)
			ns.FollowTurnsAsk()
			if ns.activeCam ~= nil then r:Fail("a camera of ours has the view: " .. tostring(ns.activeCam)) return end
			LiveMoveFollow(r)
			ns.StopCenterCamera()
		end },
		{ key = "movingMenu", title = "Moving rows and the message on the tab, by the game's Camera Following Style", run = function(r)
			-- (The user, 2026-12-24: Follow while moving needs Never adjust camera, the player's or ours with
			-- Respect Blizzard setting off; the tab says so at its top when it can't work. Shots of each state.)
			-- (The kit runs with CineMode off: the tab reads "off" then, as the gates step knows, so the Allow
			-- outside CineMode tick is set as there; qdbba read "off" in every state without it.)
			r:Set("outsideCineCameras", true)
			r:Set(ns.FOLLOW_TURNS_TAB_KEY, true)
			r:Set("followMoveOn", true) r:Set("followMoveKeys", false)
			ns.FollowTurnsAsk()
			local was = GetCVar("cameraSmoothStyle")
			for _, c in ipairs({
				{ "0", true, false, "Never adjust camera, Respect on: no message" },
				{ "4", true, true, "Only when moving, Respect on: message" },
				{ "4", false, false, "Only when moving, Respect off: no message" },
				{ "2", true, true, "Always adjust camera, Respect on: message" },
			}) do
				SetCVar("cameraSmoothStyle", c[1])
				r:Set("followMoveRespect", c[2])
				ns.OpenSettingByKey("followMoveRespect")
				r:Sleep(0.6)
				local tab = ns.followTurnsTab
				if not tab then SetCVar("cameraSmoothStyle", was) r:Fail("the Follow Turns tab was not built") return end
				tab.P.Layout() tab.respect.switch:Refresh() tab.follow.switch:Refresh()
				r:Verdict(tab.warn:IsShown() == c[3], c[4] .. " (message " .. (tab.warn:IsShown() and "shown" or "hidden") .. ")")
				r:Verdict(ns.FollowMovingState() == (c[3] and "blocked" or "works"), "state reads " .. tostring(ns.FollowMovingState()))
				r:Log(("value row says %s; Respect switch on=%s, Follow switch on=%s"):format(tostring(tab.style.value:GetText()),
					tostring(tab.respect.switch.On()), tostring(tab.follow.switch.On())))
				r:Shot(c[4], { before = 0.4 })
				-- (The first shot scrolls to the Respect row, the Moving card below the fold: its own shot, scrolled to its switch.)
				ns.OpenSettingByKey("followMoveOn")
				r:Sleep(0.6)
				r:Shot(c[4] .. " (Moving card)", { before = 0.4 })
			end
			SetCVar("cameraSmoothStyle", was)
		end },
		{ key = "lostCut", title = "A glide cut short: the next turn key finishes it",
			proven = "followturns q70b9: 72 degrees kept, glided home on the next turn key; the user: Yes", run = LostCut },
		{ key = "lostWalk", title = "A dragged view: stays through a turn key, comes round as you walk",
			proven = "followturns q70b9: stayed through a held turn, behind you on the walk; the user: Yes", run = LostWalk },
		{ key = "steer", title = "Running with the right mouse button held: straight ahead or at an angle",
			proven = "followturns q5f1d: 129 degrees brought round with the button held, you ran straight; the user: Yes", run = LiveSteer },
		{ key = "steered", title = "A turn key right after steering with the right mouse button",
			proven = "followturns qbe94: held 99% and 100% out of the view, 1.2 s after steering and 1.5 s into the next run; the user: Yes", run = LiveSteered },
		{ key = "midDrag", title = "The view dragged while you run: what swings it back, what holds it",
			proven = "followturns q4a21 and q3dc4: the game's follow swings it back; style 0 at the press holds it, on again at the stop it comes round on the next run", run = LiveMidDrag },
		{ key = "holdRow", title = "Camera comes back: the row, by its own clicks", handsOff = true, run = LiveHoldRow },
		{ key = "hold", title = "Camera comes back, When you stop: one run",
			proven = "followturns qee0c: held 5 s of running and standing, round behind on the next run, the user: Yes", run = LiveHold },
		{ key = "keys", title = "Camera comes back, When you turn: two runs", run = LiveKeys },
		{ key = "picture", title = "The tab's picture: its two turns, the lit key, your own turn",
			proven = "followturns qcb89: left, right, rest; a real key lit its key with Settings open; drawn as the mock", run = function(r)
			r:Set("outsideCineCameras", true)
			r:Set("cameraControls", true)
			r:Set(ns.FOLLOW_TURNS_TAB_KEY, true) r:Set("followAnyAlways", true)
			ns.FollowTurnsAsk()
			ns.OpenSettingByKey("followAnySpeed")
			r:Sleep(0.2)
			local tab = ns.followTurnsTab
			if not (tab and tab.hero:IsVisible()) then r:Fail("the Follow Turns tab did not open") return end
			-- (Opened again: the demo from its start, watched to its end.)
			tab.hero:Hide() tab.hero:Show()
			local seen, began = "", GetTime()
			repeat
				r:Sleep(0.05)
				local now = tab.keyLeft.lit and "L" or tab.keyRight.lit and "R" or "-"
				if now ~= seen:sub(-1) then seen = seen .. now end
			until seen == "-L-R-" and not tab.play.on or GetTime() - began > 15
			r:Verdict(seen == "-L-R-" and not tab.play.on, ("opened: left, then right, then rest (%s, %.1f s)"):format(seen, GetTime() - began))
			r:Shot("picture at rest, upright", { behind = SettingsPanel })
			-- (Your own keys, with the page open.)
			local lit = r:WaitFor("YOUR TURN (Follow Turns): with this page open, hold a turn key about a second. The arrow key in the picture should light and you in it turn with you.",
				{ check = function() return tab.keyLeft.lit or tab.keyRight.lit end, buttons = { "It didn't light" } })
			r:Verdict(lit ~= "button", "your own turn key lights its key in the picture")
			r:Sleep(4)
			local you, off = tab.Seen()
			r:Log(("after your turn you look %s, the view %s off"):format(tostring(you), tostring(off)))
			-- (Held lit for the shot, which takes longer than a turn: the picture's own reading of the keys, stood in for.)
			local real = ns.TurnKeysDown
			ns.TurnKeysDown = function() return true, false end
			r:Shot("left key lit", { behind = SettingsPanel })
			ns.TurnKeysDown = real
		end },
		-- (2026-12-25: the same picture as the Controls page's other tabs, you in the forest.)
		{ key = "forest", title = "The tab's picture in the forest: you turn, then it comes round behind you", handsOff = true, run = function(r)
			r:Set("outsideCineCameras", true)
			r:Set("cameraModes", true) r:Set("cameraControls", true)
			r:Set(ns.FOLLOW_TURNS_TAB_KEY, true) r:Set("followAnyAlways", true)
			ns.FollowTurnsAsk()
			ns.OpenSettingByKey("followAnySpeed")
			r:Sleep(0.6)
			local tab, panel = ns.followTurnsTab, SettingsPanel or UIParent
			if not (tab and tab.hero:IsVisible()) then r:Fail("the Follow Turns tab did not open") return end
			-- (Held still at four moments, by its own Paint; the shot takes longer than a turn.)
			local update = tab.hero:GetScript("OnUpdate")
			tab.hero:SetScript("OnUpdate", nil)
			for _, at in ipairs({ { 0, 0, "at rest" }, { 90, -90, "turned left, the view still" }, { 90, -45, "the view half way round, the join" },
				{ 90, 0, "the view behind you again, a quarter round" } }) do
				tab.Paint("follow", at[2], at[1])
				r:Shot("Follow Turns: " .. at[3], { behind = panel })
			end
			tab.hero:SetScript("OnUpdate", update)
			r:Verdict(tab.view.you:GetModelFileID() ~= nil, "you're drawn in it")
			for _, part in ipairs({ { tab.smooth, "Smoothness" }, { tab.keyLeft, "the left key" }, { tab.keyRight, "the right key" } }) do
				local over = r:Overlaps(part[1], panel)
				r:Verdict(#over == 0, part[2] .. ": nothing over it " .. table.concat(over, ", "))
			end
			-- (Opened again: its two turns, watched to the end.)
			tab.hero:Hide() tab.hero:Show()
			local seen, began, furthest, yours = "", GetTime(), 0, false
			repeat
				r:Sleep(0.05)
				local left, right = ns.TurnKeysDown() -- (yours take over from the demo, run qbc7b)
				yours = yours or left or right
				local now = tab.keyLeft.lit and "L" or tab.keyRight.lit and "R" or "-"
				if now ~= seen:sub(-1) then seen = seen .. now end
				furthest = math.max(furthest, math.abs((select(2, tab.Seen())) or 0))
			until seen == "-L-R-" and not tab.play.on or GetTime() - began > 15
			if yours then r:Skip("you turned while it played: your own turn takes over") else
			r:Verdict(seen == "-L-R-" and not tab.play.on and furthest > 30,
				("opened: left, then right, then rest (%s, %.1f s, %.0f degrees off at most)"):format(seen, GetTime() - began, furthest))
			end
			ns.OpenSettingByKey("followMoveRespect")
			r:Sleep(0.6)
			r:Shot("Follow Turns: its last rows", { behind = panel })
			ns.TestKit.CloseSettings()
		end },
		-- (2026-12-26, the user's screenshot: a cat seen from the side was cut at its head. The frame is twice as big now, its
		-- camera twice as far: is all of you in it, and are you as big as before?)
		{ key = "sideform", title = "The tab's picture from the side: all of you in it, a cat too", proven = "followturns qcaa3: the whole cat from both sides, as big as before", run = function(r)
			if GetShapeshiftForm() == 0 then
				r:WaitFor("Shift into Cat Form (or Bear). No druid here: click the button.",
					{ check = function() return GetShapeshiftForm() ~= 0 end, buttons = { "No form" } })
			end
			r:Log("form " .. tostring(GetShapeshiftForm()))
			r:Prompt("Hands off: pictures of the Follow Turns tab.", nil, nil, nil, true)
			r:Set("outsideCineCameras", true)
			r:Set("cameraModes", true) r:Set("cameraControls", true)
			r:Set(ns.FOLLOW_TURNS_TAB_KEY, true) r:Set("followAnyAlways", true)
			ns.FollowTurnsAsk()
			ns.OpenSettingByKey("followAnySpeed")
			r:Sleep(1)
			local tab, panel = ns.followTurnsTab, SettingsPanel or UIParent
			if not (tab and tab.hero:IsVisible()) then r:Fail("the Follow Turns tab did not open") return end
			local you, update = tab.view.you, tab.hero:GetScript("OnUpdate")
			tab.hero:SetScript("OnUpdate", nil)
			r:Log(("model file %s, frame %.0f x %.0f"):format(tostring(you:GetModelFileID()), you:GetWidth(), you:GetHeight()))
			r:Verdict(you:GetWidth() > 200 and pcall(you.SetCamDistanceScale, you, 2), "the bigger frame, and the game takes the camera distance")
			for _, at in ipairs({ { 0, 0, "from behind" }, { 90, -90, "from the side, turned left" }, { -90, 90, "from the side, turned right" } }) do
				tab.Paint("follow", at[2], at[1])
				r:Shot("Side view: " .. at[3], { behind = panel })
			end
			-- (As it was, for its size: the small frame round the same middle.)
			local point, to, toPoint, x, y = you:GetPoint(1)
			local w, h = you:GetSize()
			tab.Paint("follow", 0, 0)
			you:SetSize(w / 2, h / 2)
			you:SetPoint(point, to, toPoint, x, y + h / 4)
			you:SetCamDistanceScale(1)
			r:Shot("Side view: from behind as it was before, for the size", { behind = panel })
			you:SetSize(w, h)
			you:SetPoint(point, to, toPoint, x, y)
			you:SetCamDistanceScale(2)
			tab.hero:SetScript("OnUpdate", update)
			ns.TestKit.CloseSettings()
		end },
		{ key = "run", title = "Auto-run Cam: one real turn, by Follow Turns", proven = "followturns q7acf: 117 degrees off, glided home, the sway waiting; the user: Yes", run = function(r)
			Live(r, "run")
		end },
		{ key = "walk", title = "RP Walk Cam: one real turn, by Follow Turns", proven = "followturns q7acf: 84 degrees off, glided home, the sway waiting; the user: Yes", run = function(r)
			Live(r, "walk")
		end },
	},
})
