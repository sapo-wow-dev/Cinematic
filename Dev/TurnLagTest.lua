-- /cine debug turnlag: one run finding what makes turning the camera in a
-- crowd laggy, Cinematic or the game. Hands off: the test turns the camera
-- itself (MoveViewLeftStart at a set pace), so every turning step is the
-- same. A kit test (Dev/TestKit.lua), timed steps:
--   1 CineMode on, camera still        (the calm baseline)
--   2 CineMode on, turning slowly      (a turn in about 8 s)
--   3 CineMode on, turning FAST        (about a turn a second: where it lags)
--   4 CineMode off, turning fast       (the game's own cost, near enough)
--   5 CineMode on, turning fast, with the detailed CPU recording (which
--     parts of Cinematic cost what; it adds its own cost, so this step's
--     frame times aren't compared with the others)
-- (Slow turning alone didn't lag, 2026-11-15: fast is what the user feels.)
-- Each step logs: frames, average and worst frame time, frames over 33 and
-- 50 ms, Cinematic's ms a frame and all addons' (the game's profiler),
-- memory made a second, nameplates added and taken away a second, and a
-- screenshot. CineMode is put back as it was, the turning stopped, at the
-- end or at the next login if a /reload cuts it short (the kit's putBack).
-- A fight stops it. Into CinematicDB.turnLagLog. Dev copy only.
local _, ns = ...

local SETUP, WAIT = 10, 3 -- seconds: before the first step, settling at each step's start before measuring
local SLOW, FAST = 0.25, 2  -- of the camera's yaw speed (180 a second): a turn in about 8 s, or 1 s

local turning -- (the pace the camera turns at now, or nil)

local function CineOn() return ns.lastCinematic and true or false end
local function Turn(speed)
	if speed and turning ~= speed then
		if turning then pcall(MoveViewLeftStop) end
		turning = speed
		pcall(MoveViewLeftStart, speed)
	elseif not speed and turning then
		turning = nil
		pcall(MoveViewLeftStop)
	end
end
local function CineMode(r, on)
	r:Keep("cineWas", CineOn())
	if CineOn() == on then return end
	if Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
end
local function Plates() return #(C_NamePlate and C_NamePlate.GetNamePlates() or {}) end

-- Per frame while a step measures.
local meter = CreateFrame("Frame")
meter:Hide()
local m -- the step's figures
local function GameMs(kind)
	return ns.ProfileGameMetric and ns.ProfileGameMetric(kind, "LastTime") or nil
end
ns.SetOnUpdate(meter, function(_, elapsed)
	if not m then return end
	local ms = elapsed * 1000
	m.frames = m.frames + 1
	m.ms = m.ms + ms
	if ms > m.worst then m.worst = ms end
	if ms > 33 then m.over33 = m.over33 + 1 end
	if ms > 50 then m.over50 = m.over50 + 1 end
	local ours, all = GameMs("addon"), GameMs("overall")
	if ours then
		m.ourFrames = m.ourFrames + 1
		m.ours, m.all = m.ours + ours, m.all + (all or 0)
		if ours > m.ourWorst then m.ourWorst = ours end
	end
	local kb = collectgarbage("count")
	if kb > m.kbLast then m.kbMade = m.kbMade + kb - m.kbLast end
	m.kbLast = kb
end)
local plates = CreateFrame("Frame")
plates:RegisterEvent("NAME_PLATE_UNIT_ADDED")
plates:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
plates:SetScript("OnEvent", function(_, event)
	if not m then return end
	if event == "NAME_PLATE_UNIT_ADDED" then m.added = m.added + 1 else m.removed = m.removed + 1 end
end)
local function Measure()
	m = { at = GetTime(), frames = 0, ms = 0, worst = 0, over33 = 0, over50 = 0, ourFrames = 0, ours = 0, all = 0,
		ourWorst = 0, kbLast = collectgarbage("count"), kbMade = 0, added = 0, removed = 0 }
	meter:Show()
end
local function Result()
	meter:Hide()
	if not m or m.frames == 0 then
		m = nil
		return "nothing measured"
	end
	local seconds = math.max(0.1, GetTime() - m.at)
	local line = ("%d frames in %.1f s (%.0f fps): frame %.1f ms average, worst %.0f, over 33 ms %d, over 50 ms %d; "
		.. "Cinematic %.2f ms a frame (worst %.1f), all addons %.2f; memory made %.0f KB a second; plates added %.1f, "
		.. "removed %.1f a second, %d up now"):format(m.frames, seconds, m.frames / seconds, m.ms / m.frames, m.worst,
		m.over33, m.over50, m.ourFrames > 0 and m.ours / m.ourFrames or -1, m.ourWorst,
		m.ourFrames > 0 and m.all / m.ourFrames or -1, m.kbMade / seconds, m.added / seconds, m.removed / seconds,
		Plates())
	m = nil
	return line
end

-- Stopped by a fight: a FAIL, and the run ends there.
local function Fight(r)
	if not InCombatLockdown() then return false end
	r:Fail("a fight started: stopped")
	ns.TestKit.Finish(r, false)
	return true
end

-- One timed step: CineMode and the turning as it says, settle, measure, a
-- shot halfway, the figures logged at its end.
local function Step(spec)
	return function(r)
		if Fight(r) then return end
		local ok, err = pcall(spec.act, r)
		r:Log(("CineMode %s, plates up %d%s"):format(tostring(ns.lastCinematic), Plates(),
			ok and "" or (" error: " .. tostring(err))))
		r:Sleep(WAIT)
		if Fight(r) then return end
		Measure()
		if spec.detail and ns.StartProfile then
			local profiling = ns.StartProfile(spec.seconds - WAIT - 1, true, true)
			if profiling then r:Keep("profiling", true) end
			r:Log("detailed recording " .. (profiling and "started" or "couldn't start (one running?)"))
		end
		r:Sleep(spec.seconds / 2 - WAIT)
		r:Shot(spec.key)
		r:Sleep(math.max(0, spec.seconds / 2 - 2.7)) -- (the shot's own pauses counted)
		if Fight(r) then return end
		r:Log("figures: " .. Result())
	end
end

-- (Each step's words are its say, on the box as it starts, with its length.)
local SPECS = {
	{ key = "still-cine", seconds = 12, act = function(r) CineMode(r, true) Turn(nil) end },
	{ key = "slow-cine", seconds = 14, act = function(r) CineMode(r, true) Turn(SLOW) end },
	{ key = "fast-cine", seconds = 14, act = function(r) CineMode(r, true) Turn(FAST) end },
	{ key = "fast-off", seconds = 14, act = function(r) CineMode(r, false) Turn(FAST) end },
	{ key = "fast-cine-detail", seconds = 19, detail = true, act = function(r) CineMode(r, true) Turn(FAST) end },
}

ns.TestKit.Define({
	name = "turnlag",
	key = "turnLag",
	title = "Turn lag",
	about = "what makes turning the camera in a crowd laggy: CineMode on and off, still, slow and fast, hands off",
	needs = "The busiest spot (lots of players), out of a fight",
	cineMode = true, -- (it switches CineMode itself)
	cvars = { "graphicsViewDistance" },
	context = function()
		return ("CineMode %s, Shoulder Cam %s, plates up %d, style theme %s"):format(tostring(ns.lastCinematic),
			tostring(ns.db and ns.db.shoulderCam), Plates(), tostring(ns.db and ns.db.styleTheme))
	end,
	setup = function(r)
		if InCombatLockdown() then return end -- (the first step stops it)
		r:Prompt("Hands off the mouse and keyboard from now on: the test turns the camera and switches CineMode by"
			.. " itself (in the busiest spot, lots of players).", ("Starts in %d s"):format(SETUP), SETUP, nil, true)
		r:Sleep(SETUP)
	end,
	putBack = function(extra)
		local said = {}
		meter:Hide()
		m = nil
		if turning then said[#said + 1] = "turning stopped" end
		Turn(nil)
		pcall(MoveViewLeftStop) -- (after a /reload: the turning stops by itself, made sure)
		if extra.profiling and ns.IsProfiling and ns.IsProfiling() and ns.StopProfile then
			ns.StopProfile()
			said[#said + 1] = "detailed recording stopped"
		end
		local was = extra.cineWas
		if was ~= nil and was ~= "<nil>" then
			local function Back()
				if CineOn() ~= was and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
			end
			-- (At the login after a cut-off run: once CineMode has settled.)
			if ns.TestKit.Running() then Back() else C_Timer.After(3, Back) end
			said[#said + 1] = "CineMode " .. (was and "on" or "off") .. " as it was"
		end
		return #said > 0 and table.concat(said, ", ") or "nothing to put back"
	end,
	steps = {
		{ key = "still-cine", title = "CineMode on, camera still", say = "CineMode ON, camera STILL. Hands off.",
			seconds = 12, handsOff = true, run = Step(SPECS[1]) },
		{ key = "slow-cine", title = "CineMode on, turning slowly",
			say = "CineMode ON, the test turns the camera SLOWLY. Hands off.", seconds = 14, handsOff = true,
			run = Step(SPECS[2]) },
		{ key = "fast-cine", title = "CineMode on, turning fast",
			say = "CineMode ON, the test turns the camera FAST. Hands off.", seconds = 14, handsOff = true,
			run = Step(SPECS[3]) },
		{ key = "fast-off", title = "CineMode off, turning fast",
			say = "CineMode OFF, the test turns the camera FAST. Hands off.", seconds = 14, handsOff = true,
			run = Step(SPECS[4]) },
		{ key = "fast-cine-detail", title = "CineMode on, turning fast, detailed CPU recording",
			say = "CineMode ON, turning FAST, with the detailed CPU recording. Hands off.", seconds = 19,
			handsOff = true, run = Step(SPECS[5]) },
	},
})
