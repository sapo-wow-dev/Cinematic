-- /cine debug followturns: Follow Turns (the Controls page's Follow tab).
--   1 gates  hands off: the tab's switches and Show in row for the standalone feature, read and logged;
--            the status chip's word. (The two cameras' gates: proven, qf2a5.)
--   2 any    YOUR TURN, one action: stand still (no camera of ours), tap a turn key once; the orbit's turn
--            follow is read every frame: held while you turn, glided back after the Wait.
--   3 run    proven (qf2a5, 2026-12-23: held 34 deg, glided back): the Auto-run Cam's own follow, the script's.
--   4 walk   proven (qf2a5: held 92 deg, glided back): the RP Walk Cam's.
-- Changes outsideCineCameras and followAnyAlways (put back by the kit).
-- Into CinematicDB.followTurnsTestLog. Dev copy only.
local _, ns = ...

local state0 -- (Live's settled-since stamp)
local CAMS = { any = { swing = "followAnyAlways", delay = "followAnyWait", word = "Anywhere" }, run = { swing = "runSwingBehind", delay = "runGlideDelay", word = "Auto-run" },
	walk = { swing = "walkSwingBehind", delay = "walkGlideDelay", word = "RP Walk" } }

-- Each gate of ns.FollowTurnsOn (Camera/FollowTurns.lua) and of Camera.lua's UpdateTurnFollow, one by one.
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
	parts[#parts + 1] = Gate("not in a fight", not InCombatLockdown())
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

-- One real turn on a travel camera. The built-in cameras play as scripts (the first run, q6a70:
-- cam off why "plays run"), so the view's turn is the script's follower (CameraScripts.lua,
-- ns.GetFollowerDebug), not the orbit's (ns.GetTurnDebug, always 0 there).
local function Live(r, cam)
	local c = CAMS[cam]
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
				state.facts = ("auto=%s walking=%s activeCam=%s playing=%s cine=%s | follower: armed=%s took=%s offset=%.1f"):format(
					tostring(f.auto), tostring(f.walking), tostring(f.active), tostring(f.playing), tostring(f.cine),
					tostring(fo.armed), tostring(fo.took), tonumber(fo.offset) or 0)
				state.travelAtKey, state.armedAtKey = travelNow, fo.armed
			end
		end
		local off, glide = tonumber(fo.offset) or 0, tonumber(fo.glide) or 0
		state.peak = math.max(state.peak, math.abs(off))
		if state.keyed and glide ~= 0 then state.glided = true end
		-- (A line on each change of what we read, at most ten a second.)
		local line = ("keys=%s follower off=%.1f glide=%.1f rate=%.1f armed=%s took=%s moving=%s | orbit off=%.1f | auto=%s walk=%s cam=%s"):format(
			keyDown and f.keys or "-", off, glide, tonumber(fo.rate) or 0, tostring(fo.armed), tostring(fo.took),
			tostring(fo.drive and fo.drive.moving), f.offset, tostring(f.auto), tostring(f.walking), tostring(f.active))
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
	local how = r:WaitFor(("YOUR TURN (%s Cam): tap a turn key (A or D) ONCE, a good half second, and let go. Keep auto-running."):format(c.word),
		{ check = Check })
	for i = 1, math.min(#samples, 120) do r:Log("sample " .. samples[i]) end
	r:Log(("turn read: %s | follower peak offset %.1f | glide seen %s | travel at the key %s | armed at the key %s"):format(
		tostring(how), state.peak, tostring(state.glided), tostring(state.travelAtKey), tostring(state.armedAtKey)))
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
		r:Verdict(state.armedAtKey == true, "the follower was armed when the key went down")
		r:Verdict(state.peak > 2, ("the view held while you turned (follower peak offset %.1f degrees, needs more than 2)"):format(state.peak))
		r:Verdict(state.glided and how == "back", ("the view glided back behind you (glide seen %s, ended: %s)"):format(
			tostring(state.glided), tostring(how)))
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

-- Follow Turns' own, standing: no camera of ours has the view; the orbit's turn follow holds and glides (ns.GetTurnDebug).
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

ns.TestKit.Define({
	name = "followturns",
	key = "followTurnsTest",
	title = "Follow Turns",
	about = "the standalone Follow Turns read gate by gate, then one real key turn standing still; the two cameras' own follow is proven",
	needs = "Open ground, out of a fight, standing; a turn key (A or D)",
	settings = { "outsideCineCameras", "followAnyAlways", "followAnyWait", "followAnyChase", "tabOn:Shoulder Cam/page:followturns" }, -- (the tab ships off)
	files = { "Camera/FollowTurns.lua", "Camera/Camera.lua", "Camera/CameraScripts.lua" },
	context = function()
		return ("followAnyAlways %s, runSwingBehind %s, walkSwingBehind %s, outsideCineCameras %s, cameraModes %s, loaded: FollowAnywhereOn %s"):format(
			tostring(ns.db.followAnyAlways), tostring(ns.db.runSwingBehind), tostring(ns.db.walkSwingBehind),
			tostring(ns.db.outsideCineCameras), tostring(ns.db.cameraModes), tostring(ns.FollowAnywhereOn ~= nil))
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
		{ key = "run", title = "Auto-run Cam: one real turn", proven = "followturns qf2a5: held 34 deg, glided back", run = function(r)
			Live(r, "run")
		end },
		{ key = "walk", title = "RP Walk Cam: one real turn", proven = "followturns qf2a5: held 92 deg, glided back", run = function(r)
			Live(r, "walk")
		end },
	},
})
