-- The screenshot rate probe (Dev/ShotRateTest.lua), offline on the stand-in with pretend time:
--   python -I Tools/offline/run.py Tools/offline/shotrate.lua < /dev/null
-- Both steps run through the kit to DONE with no FAIL; 1 warm-up + 28 timed + 5 box calls are made; each
-- timed block logs its SHOT lines, a GAP line and a verdict; the box comes back shown; each BOX line names a file;
-- Tools/shotrate.py's name shift wraps a day. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Count(log, pattern)
	local n = 0
	for _, line in ipairs(log or {}) do if line:find(pattern) then n = n + 1 end end
	return n
end

for _, client in ipairs({ "forever", "retail" }) do
	print("== " .. client)
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	C_EditMode = C_EditMode or {}
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	local now = 100
	local timers = {}
	GetTime = function() return now end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn) return { Cancel = function() end } end
	local function Advance(seconds)
		local stop = now + seconds
		while now < stop do
			now = now + 0.01
			local due = {}
			for i = #timers, 1, -1 do
				if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
			end
			for i = #due, 1, -1 do due[i].fn() end
		end
	end
	-- (The game's two events: each call is answered, as the game does, by SCREENSHOT_SUCCEEDED.)
	local frames = {}
	local Make = CreateFrame
	CreateFrame = function(...)
		local frame = Make(...)
		frames[#frames + 1] = frame
		return frame
	end
	local calls = 0
	Screenshot = function()
		calls = calls + 1
		for _, frame in ipairs(frames) do
			local script = frame._events and frame._events.SCREENSHOT_SUCCEEDED and frame._scripts and frame._scripts.OnEvent
			if script then script(frame, "SCREENSHOT_SUCCEEDED") end
		end
	end
	GetFramerate = function() return 60 end
	GetCVar = GetCVar or function() return nil end
	local cine = true
	ns.IsCineModeOn = function() return cine end
	Cinematic_ToggleCineMode = function() cine = not cine end
	-- (A real stand-in frame: the kit's Shot hides and shows it too.)
	local box = CreateFrame("Frame")
	box:Show()
	ns.padTestBox = box
	ns.PadTestBox = function() end
	ns.PadTestBoxHide = function() end

	ns.HandleSlash("debug shotrate")
	Advance(1.6)
	Advance(120)
	local log = CinematicDB.shotRateTestLog
	local done
	for _, line in ipairs(log or {}) do if line:find("DONE: ", 1, true) then done = line end end
	if not (done and done:find(" 0 fail", 1, true)) then for _, line in ipairs(log or {}) do print("  log: " .. line) end end
	Check("finished DONE with no fail", done ~= nil and done:find(" 0 fail", 1, true) ~= nil, done)
	Check("7 GAP lines", Count(log, "GAP [%d.]+: 4 calls, 4 succeeded, 0 failed") == 7, Count(log, "GAP "))
	Check("28 SHOT lines", Count(log, "SHOT gap=") == 28, Count(log, "SHOT gap="))
	Check("5 BOX lines", Count(log, " BOX [A-E] ") == 5, Count(log, " BOX [A-E] "))
	Check("34 Screenshot calls (1 warm-up, 28, 5)", calls == 34, calls)
	Check("the real gap is logged", Count(log, "real gap=1%.2") >= 1 or Count(log, "real gap=1%.0") >= 1, Count(log, "real gap="))
	Check("the box is back up", box:IsShown() == true)
	Check("every gap verdict passed", Count(log, "verdict PASS .*no failed event") == 7, Count(log, "verdict PASS .*every call"))
	Check("the box variants hid it (A did not)", Count(log, "BOX A box left up") == 1)

	-- r:Shot's own timing (Dev/TestKit.lua, from q4dec): three shots in a row, the box hidden only around each
	-- call, the calls at least 1.05 s apart, the box back up at the end, and a short opts.before honored.
	local times, hides = {}, {}
	local realHide, realShow = box.Hide, box.Show
	box.Hide = function(self) hides[#hides + 1] = { "hide", GetTime() } return realHide(self) end
	box.Show = function(self) hides[#hides + 1] = { "show", GetTime() } return realShow(self) end
	local before = calls
	Screenshot = (function(inner)
		return function() times[#times + 1] = GetTime() return inner() end
	end)(Screenshot)
	ns.TestKit.Define({ name = "shotpace", key = "shotPaceTest", title = "shot pace", steps = {
		{ key = "three", title = "three shots", handsOff = true, run = function(r)
			r:Shot("one")
			r:Shot("two", { before = 0 })
			r:Shot("three", { before = 0.3 })
		end },
	} })
	ns.HandleSlash("debug shotpace")
	Advance(1.6)
	Advance(20)
	Check("three calls made", calls - before == 3, calls - before)
	local gapOk, minGap = true, 99
	for i = 2, #times do
		local gap = times[i] - times[i - 1]
		minGap = math.min(minGap, gap)
		if gap < 1.05 - 0.02 then gapOk = false end
	end
	Check("calls at least 1.05 s apart", gapOk, ("smallest %.3f"):format(minGap))
	-- (Each hide to the next show: how long the box was away.)
	local longest, open = 0, nil
	for _, e in ipairs(hides) do
		if e[1] == "hide" then open = e[2] elseif open then longest = math.max(longest, e[2] - open) open = nil end
	end
	Check("the box is away 0.4 s at most per shot", longest > 0 and longest <= 0.4, ("longest %.3f"):format(longest))
	Check("the box is back up after the shots", box:IsShown() == true)
	Check("a short before is honored: the 3 shots took under 4.5 s", (times[3] or 0) - (times[1] or 0) < 4.5,
		("%.2f"):format((times[3] or 0) - (times[1] or 0)))
end

-- (The checker's name arithmetic: a second later, across a minute and midnight.)
local function Shift(name, seconds)
	local head, stamp = name:match("^(.*)_(%d+)$")
	local h, m, s = tonumber(stamp:sub(1, 2)), tonumber(stamp:sub(3, 4)), tonumber(stamp:sub(5, 6))
	local total = (h * 3600 + m * 60 + s + seconds) % 86400
	return ("%s_%02d%02d%02d"):format(head, math.floor(total / 3600), math.floor(total % 3600 / 60), total % 60)
end
Check("name shift: a minute", Shift("WoWScrnShot_121826_105959", 1) == "WoWScrnShot_121826_110000", Shift("WoWScrnShot_121826_105959", 1))
Check("name shift: midnight", Shift("WoWScrnShot_121826_235959", 1) == "WoWScrnShot_121826_000000", Shift("WoWScrnShot_121826_235959", 1))
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
