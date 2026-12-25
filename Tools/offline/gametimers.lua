-- The game's Stopwatch and Countdown rows (Frames.lua rows stopwatch and countdown,
-- QoL/GameTimers.lua), offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/gametimers.lua
-- Both rows exist on the Timers page's section, Always ticked to start with (nothing changes for
-- anyone), the Countdown has no hover row; the CQL word "stopwatch" follows Stopwatch_IsPlaying
-- and is true only while counting; opening the stopwatch holds it up REVEAL seconds (and not with
-- the setting off); a hook is put on once the window exists; the old settings stay as they were.
-- PASS or FAIL lines. Both clients.
-- luacheck: push ignore 111 112 113 121 122 143
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

local function Run(client)
	wow.Install(client)
	-- (The stand-in's hooksecurefunc does nothing: this one records each hook as [target .. "." .. name] =
	-- its function, so the wiring is checked and a handler can be called.)
	local hooks, hookCount = {}, {}
	rawset(_G, "hooksecurefunc", function(a, b, c)
		local key, fn
		if type(a) == "string" then key, fn = a, b else key, fn = (_G.StopwatchFrame == a and "StopwatchFrame." or "other.") .. b, c end
		hooks[key] = fn
		hookCount[key] = (hookCount[key] or 0) + 1
	end)
	rawset(_G, "CinematicDB", { resetKept = true })
	local ns = {}
	for line in io.lines("Cinematic.toc") do
		line = line:gsub("\r", "")
		if line ~= "" and not line:find("^#") then
			local chunk = loadfile((line:gsub("\\", "/")))
			if chunk then
				local ok, err = pcall(chunk, "Cinematic", ns)
				if not ok then wow.Warn(line .. ": " .. tostring(err)) end
			end
		end
	end
	wow.Fire("ADDON_LOADED", "Cinematic")
	wow.Fire("PLAYER_LOGIN")
	local at = client .. ": "

	-- The rows: in the table, on the Timers section, ticked Always to start with.
	local rows = {}
	for _, row in ipairs(ns.COMBAT_SHOW) do rows[row.key] = row end
	Check(rows.stopwatch ~= nil and rows.stopwatch.frames[1] == "StopwatchFrame", at .. "the Stopwatch row names StopwatchFrame")
	Check(rows.countdown ~= nil and rows.countdown.frames[1] == "TimerTracker", at .. "the Countdown row names TimerTracker")
	Check(rows.countdown and rows.countdown.noHoverRow == true, at .. "the Countdown has no hover row (its holder fills the screen)")
	Check(rows.stopwatch and not rows.stopwatch.noHoverRow, at .. "the Stopwatch keeps its hover row")
	Check(ns.IsCineShowOn("stopwatch") == true and ns.IsCineShowOn("countdown") == true,
		at .. "both are ticked Always on a fresh install: CineMode leaves them alone")
	Check(ns.db.stopwatchReveal == true, at .. "the reveal setting is on to start with")

	-- The word: true only while counting.
	local test, err = ns.CompileRule("stopwatch")
	Check(type(test) == "function" and not err, at .. "the rule \"stopwatch\" compiles" .. (err and (": " .. err) or ""))
	local alias = ns.CompileRule("stopwatchrunning")
	Check(type(alias) == "function", at .. "stopwatchrunning is the same word")
	local both = ns.CompileRule("stopwatch or combat")
	Check(type(both) == "function", at .. "it joins other words")
	Check(test and test({ stopwatch = true }) == true and test({ stopwatch = false }) == false,
		at .. "the word follows facts.stopwatch")
	local playing = false
	_G.Stopwatch_IsPlaying = function() return playing end
	Check(ns.StopwatchRunning() == false, at .. "not counting: false")
	playing = true
	Check(ns.StopwatchRunning() == true, at .. "counting: true")
	_G.Stopwatch_IsPlaying = nil
	Check(ns.StopwatchRunning() == false, at .. "no stopwatch made yet: false, no error")

	-- The reveal: held REVEAL seconds, and only with the setting on.
	-- (Under the Timers icon's Show Advanced switch, which is under the UI Manager's: off in the stand-in.)
	ns.db.handleFrames = true
	Check(ns.db.handleTimers == true and ns.PageOn("handleTimers"), at .. "Show Advanced's switch is on to start with")
	local now = 100
	_G.GetTime = function() return now end
	local woke = {}
	ns.WakeFramesPass = function(why) woke[#woke + 1] = why end
	ns.WakeFramesAt = function(_, why) woke[#woke + 1] = why end
	Check(ns.KEEP_UP.StopwatchFrame() == nil, at .. "nothing held before it's opened")
	ns.StopwatchReveal()
	local why, page, setting = ns.KEEP_UP.StopwatchFrame()
	Check(why ~= nil and page == "Timers" and setting == "stopwatchReveal", at .. "opened: held, with its words and setting")
	Check(#woke == 2, at .. "the frames pass woken, and again for the end")
	now = 103.9
	Check(ns.KEEP_UP.StopwatchFrame() ~= nil, at .. "still held at 3.9 s")
	now = 104.1
	Check(ns.KEEP_UP.StopwatchFrame() == nil, at .. "let go after 4 s")
	ns.db.stopwatchReveal = false
	woke = {}
	ns.StopwatchReveal()
	Check(ns.KEEP_UP.StopwatchFrame() == nil and #woke == 0, at .. "setting off: opened, nothing held, nothing woken")
	ns.db.stopwatchReveal = true
	ns.db.handleTimers = false
	ns.StopwatchReveal()
	Check(ns.KEEP_UP.StopwatchFrame() == nil and #woke == 0, at .. "Show Advanced off: opened, nothing held, nothing woken")
	ns.db.handleTimers = true

	-- Kept up while it counts: only with the setting on, only while counting.
	now = 300
	local playing2 = false
	_G.Stopwatch_IsPlaying = function() return playing2 end
	ns.db.stopwatchKeepRunning = true
	Check(ns.KEEP_UP.StopwatchFrame() == nil, at .. "not counting: not held")
	playing2 = true
	local why2, page2, setting2 = ns.KEEP_UP.StopwatchFrame()
	Check(why2 ~= nil and page2 == "Timers" and setting2 == "stopwatchKeepRunning", at .. "counting: held, with its words and setting")
	ns.db.handleTimers = false
	Check(ns.KEEP_UP.StopwatchFrame() == nil, at .. "Show Advanced off: counting, not held")
	ns.db.handleTimers = true
	ns.db.stopwatchKeepRunning = false
	Check(ns.KEEP_UP.StopwatchFrame() == nil, at .. "setting off: counting, not held")
	ns.db.stopwatchKeepRunning = true
	playing2 = false
	Check(ns.KEEP_UP.StopwatchFrame() == nil, at .. "stopped: let go")
	_G.Stopwatch_IsPlaying = nil
	Check(ns.db.stopwatchKeepRunning == true, at .. "the setting is a plain flag")

	-- The hooks: put on once the window exists (the scan), Show brings the reveal, the three state
	-- calls wake the pass for the word.
	for _, name in ipairs({ "Stopwatch_Play", "Stopwatch_Pause", "Stopwatch_Clear" }) do
		_G[name] = function() end
	end
	-- (The stand-in makes the frame as it's first named, and a scan may have found it already: that was the first scan.)
	-- (A row only fades frames on the managed list: run q6ea6 failed every fade because none was added.)
	local added = {}
	ns.AddFoundFrame = function(frame, group) added[group] = frame end
	_G.TimerTracker = _G.TimerTracker or {}
	ns.GameTimersFind()
	ns.GameTimersFind()
	Check(added.stopwatch == _G.StopwatchFrame and added.stopwatch ~= nil, at .. "the stopwatch window is put on the managed list")
	Check(added.countdown == _G.TimerTracker, at .. "the countdown numbers' holder is put on the managed list")
	Check(hooks["StopwatchFrame.Show"] ~= nil and hookCount["StopwatchFrame.Show"] == 1,
		at .. "Show hooked once after two scans")
	Check(hookCount["Stopwatch_Play"] == 1 and hookCount["Stopwatch_Pause"] == 1 and hookCount["Stopwatch_Clear"] == 1,
		at .. "Play, Pause and Clear each hooked once")
	now, woke = 200, {}
	hooks["StopwatchFrame.Show"]()
	Check(ns.KEEP_UP.StopwatchFrame() ~= nil, at .. "the Show hook brings the reveal")
	woke = {}
	hooks["Stopwatch_Play"]()
	Check(#woke == 1 and woke[1] == "stopwatch state", at .. "Play wakes the frames pass for the word")
	woke = {}
	hooks["Stopwatch_Clear"]()
	Check(#woke == 1, at .. "Clear wakes it too")

	-- Existing players: no saved row moves.
	Check(ns.db.cineShow ~= nil, at .. "the Always table is there for the rows to read")
end

Run("forever")
Run("retail")
print(failed == 0 and "ALL PASS" or (failed .. " FAIL"))
os.exit(failed == 0 and 0 or 1)
-- luacheck: pop
