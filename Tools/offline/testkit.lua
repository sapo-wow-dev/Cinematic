-- The test kit (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/testkit.lua < /dev/null
-- Dev/TestKit.lua on a stand-in game (Forever, then retail), driven through
-- /cine debug kitcheck (Dev/KitCheckTest.lua) with pretend time: every step
-- runs and passes, the context line and probe lines are written, the secret
-- mana read is "secret" on Forever, the setting is put back, CineMode is kept
-- off and comes back on; typed again it stops and puts back; a run cut off
-- (a /reload) is put back at the next login; step numbers pick steps;
-- /cine debug kit lists it. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local function Has(log, pattern)
	for _, line in ipairs(log or {}) do
		if line:find(pattern) then return line end
	end
end

local function RunClient(client)
	print("== " .. client)
	local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
		issecretvalue = function(value) return value == SECRET end
	end)
	-- (Edit Mode's layouts: a fresh install's welcome window on Forever picks
	-- a profile as it opens at login, and a profile switch reads them.)
	C_EditMode = C_EditMode or {}
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	local now = 100
	local timers, tickers = {}, {}
	GetTime = function() return now end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
		tickers[#tickers + 1] = t
		return t
	end
	local function Advance(seconds)
		local stop = now + seconds
		while now < stop do
			now = now + 0.1
			local due = {}
			for i = #timers, 1, -1 do
				if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
			end
			for i = #due, 1, -1 do due[i].fn() end
			for _, t in ipairs(tickers) do
				if not t.cancelled and t.next <= now then
					t.next = now + t.every
					t.fn(t)
				end
			end
		end
	end
	UnitPower = function() return client == "forever" and SECRET or 500 end
	UnitLevel = function() return 60 end
	local shots = 0
	Screenshot = function() shots = shots + 1 end
	-- CineMode as a switch the kit can see and flip.
	local cine = true
	ns.IsCineModeOn = function() return cine end
	Cinematic_ToggleCineMode = function() cine = not cine end
	local box
	ns.PadTestBox = function(text, sub) box = tostring(text) .. " | " .. tostring(sub) end
	ns.PadTestBoxHide = function() end

	-- (kitcheck's popupbox step, a1fd487: the real box under a real Reload
	-- popup, which the stand-in box here doesn't draw. Skipped offline.)
	for _, s in ipairs(ns.TestKit.Has("kitcheck").steps) do
		if s.key == "popupbox" then s.run = function(r) r:Skip("in game only: the real box under a real popup") end end
	end
	CinematicDB.kitCheckStandInLog = nil -- (another client's run, no reload between)
	-- A whole run.
	ns.stillSince = now - 500 -- (standing still a long while: the AFK camera's due)
	ns.HandleSlash("debug kitcheck")
	Check("CineMode off at once", cine == false)
	Advance(5)
	Check("no AFK camera mid-run: its still timer kept fresh", ns.stillSince >= now - 1.5,
		("still since %.1f, now %.1f"):format(ns.stillSince, now))
	Advance(25)
	local log = CinematicDB.kitCheckTestLog
	local done = Has(log, "DONE: ")
	Check("finished DONE", done ~= nil, done)
	Check("first run: 18 pass, 0 fail, 5 skip (no last run yet; popupbox and dragbox in game only)", done and done:find("18 pass, 0 fail, 5 skip", 1, true) ~= nil, done)
	Check("context line", Has(log, "context: Cinematic .*" .. client) ~= nil, Has(log, "context:"))
	Check("settings and cvars in the context", Has(log, "settings kitCheckProbe=") ~= nil and Has(log, "cvars ") ~= nil)
	Check("a state line per step", Has(log, "step 1 probe: .*| combat") ~= nil, Has(log, "step 1"))
	local mana = Has(log, "probe UnitPower%(player,0%)")
	Check("mana probe line names its rule", mana and mana:find("rule=forever.unitpower.mana-secret", 1, true) ~= nil, mana)
	Check("mana secret per client", mana and mana:find(client == "forever" and "secret=true" or "secret=false", 1, true) ~= nil, mana)
	Check("error probe logged", Has(log, "probe error on purpose: ok=false") ~= nil, Has(log, "probe error"))
	Check("three screenshots taken", shots == 3, shots)
	Check("the text's shot had its background", Has(log, "third, a background behind a text: .*background behind 1 of 1") ~= nil,
		Has(log, "third, a background"))
	Check("setting put back (was unset)", ns.db.kitCheckProbe == nil, ns.db.kitCheckProbe)
	Check("undo cleared", CinematicDB.kitCheckTestUndo == nil)
	Check("CineMode back on", cine == true)

	-- Typed again while it runs: stopped and put back; the last run kept.
	ns.HandleSlash("debug kitcheck 2 4")
	-- (CineMode was on: no step till its settings are handed back, up to a
	-- second later. One that read yours before that put CineMode's back, q5877.)
	Advance(1)
	Check("CineMode was on: no step within a second of it going off", Has(CinematicDB.kitCheckTestLog, "step 2 ") == nil
		and ns.db.kitCheckProbe == nil)
	Advance(1.2)
	Check("step numbers pick steps", Has(CinematicDB.kitCheckTestLog, "2 of 12 step") ~= nil)
	Check("previous run kept", CinematicDB.kitCheckTestPrevLog and Has(CinematicDB.kitCheckTestPrevLog, "DONE: ") ~= nil)
	Check("setting changed mid-run", ns.db.kitCheckProbe == "kit check", ns.db.kitCheckProbe)
	-- (That wait passed here from now on: each run below starts at its first step.)
	local Slash = ns.HandleSlash
	ns.HandleSlash = function(text)
		local was = cine
		Slash(text)
		if was and not cine then Advance(1.6) end
	end
	ns.HandleSlash("debug kitcheck")
	Check("typed again: STOPPED", Has(CinematicDB.kitCheckTestLog, "STOPPED: ") ~= nil)
	Check("stopped: setting put back", ns.db.kitCheckProbe == nil, ns.db.kitCheckProbe)
	Check("stopped: CineMode back on", cine == true)
	Advance(10)
	Check("nothing runs after the stop", Has(CinematicDB.kitCheckTestLog, "got it after") == nil
		and Has(CinematicDB.kitCheckTestLog, "DONE: ") == nil)

	-- A step that turns CineMode on without saying so: the kit turns it off,
	-- and its passes after that say they prove nothing of CineMode (q817d).
	-- With cineAllowed it stays on and they don't; nor does the next step's.
	for _, allowed in ipairs({ false, true }) do
		local key = allowed and "cineallowed" or "cinecut"
		ns.TestKit.Define({ name = key, key = key .. "Test", title = key, steps = {
			{ key = "turns", title = "turns it on", handsOff = true, run = function(r)
				r:Pass("before")
				r.cineAllowed = allowed or nil
				Cinematic_ToggleCineMode()
				r:Sleep(2)
				r:Pass("after")
				if allowed then Cinematic_ToggleCineMode() end
				r.cineAllowed = nil
			end },
			{ key = "next", title = "the next one", handsOff = true, run = function(r) r:Pass("later") end },
		} })
		ns.HandleSlash("debug " .. key)
		Advance(10)
		local list = CinematicDB[key .. "TestLog"]
		local before, after, later = Has(list, "verdict PASS turns: before"), Has(list, "verdict PASS turns: after"),
			Has(list, "verdict PASS next: later")
		local function Marked(line) return line and line:find("no proof of CineMode", 1, true) ~= nil end
		Check(key .. ": only a pass after the kit's turn off is marked", before and after and later and not Marked(before)
			and Marked(after) == not allowed and not Marked(later), tostring(after))
	end

	-- Cut off by a /reload: put back at the next login. (Step 3 waits, so
	-- the run is still going.)
	ns.HandleSlash("debug kitcheck 2 3")
	ns.TestKit.Running().stopped = true -- (the reload: nothing more runs)
	Check("cut-off run left its undo", CinematicDB.kitCheckTestUndo ~= nil)
	cine = false
	wow.Fire("PLAYER_ENTERING_WORLD")
	Check("login put the setting back", ns.db.kitCheckProbe == nil, ns.db.kitCheckProbe)
	Check("login put CineMode back", cine == true)
	Check("login said so in the log", Has(CinematicDB.kitCheckTestLog, "login: the run was cut off") ~= nil)

	-- A /reload, then a whole run again: the last run's closing line found.
	for i = #timers, 1, -1 do timers[i] = nil end -- (the login step's own timers: other code the stand-in can't run)
	ns.TestKit.CloseOld() -- (the wrapper's part of PLAYER_LOGOUT)
	ns.HandleSlash("debug kitcheck")
	Advance(30)
	local again = Has(CinematicDB.kitCheckTestLog, "DONE: ")
	Check("after a reload: 19 pass, 0 fail, 4 skip", again and again:find("19 pass, 0 fail, 4 skip", 1, true) ~= nil, again)
	Check("closing line verdict", Has(CinematicDB.kitCheckTestLog, "PASS old: the last run's closing line") ~= nil)

	-- The buttons: an answer wakes the wait, Skip step drops a step, Stop
	-- stops, the Reload button's click picks the run up at the next login.
	local got
	-- (The stand-in keeps no attributes: these do, for the secure buttons.)
	local M = wow.Methods
	M.SetAttribute = function(self, k, v) self._attr = self._attr or {} self._attr[k] = v end
	M.GetAttribute = function(self, k) return self._attr and self._attr[k] end
	local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
	ns.TestKit.Define({ name = "kitbuttons", key = "kitButtonsTest", title = "Kit buttons", settings = { "kitCheckProbe" },
		steps = {
			{ key = "ask", title = "an answer", run = function(r)
				local _, label = r:WaitFor("Pick one", { buttons = { "Yes", "No", { kind = "editmode" } } })
				got = label
				r:Verdict(label == "Yes", "answered " .. tostring(label))
			end },
			{ key = "wait", title = "a wait to skip", run = function(r)
				r:WaitFor("Never comes", { check = function() return false end })
				r:Fail("should have been skipped")
			end },
			{ key = "reload", title = "a reload", run = function(r)
				r:Set("kitCheckProbe", "before reload")
				r:WaitFor("Reload", { buttons = { { kind = "reload" } } })
			end },
			{ key = "after", title = "after the reload", run = function(r)
				r:Verdict(ns.db.kitCheckProbe == "before reload", "the undo kept: " .. tostring(ns.db.kitCheckProbe))
			end },
		} })
	-- (A Reload asked for in a fight: none can be made there; it comes once the fight is over, run qcd7e.)
	ns.TestKit.Define({ name = "kitfight", key = "kitFightTest", title = "Kit fight", steps = {
		{ key = "ask", run = function(r) r:WaitFor("Reload", { check = function() return false end, buttons = { { kind = "reload" } } }) end } } })
	local lockdownWas, fighting = InCombatLockdown, true
	InCombatLockdown = function() return fighting end
	ns.HandleSlash("debug kitfight")
	Advance(2.2)
	local inFight = ns.TestKit.Running().buttons.Reload
	Advance(3)
	fighting = false
	wow.Fire("PLAYER_REGEN_ENABLED")
	local later = ns.TestKit.Running().buttons.Reload
	Check("Reload asked for in a fight: none there, shown once it's over", inFight == nil and later ~= nil and later:IsShown())
	InCombatLockdown = lockdownWas
	Click(ns.TestKit.Running().buttons.Stop)
	Advance(1)
	ns.TestKit.ResetLogin()
	ns.HandleSlash("debug kitbuttons")
	Advance(2.2)
	local run = ns.TestKit.Running()
	local labels = {}
	for label in pairs(run.buttons or {}) do labels[#labels + 1] = label end
	table.sort(labels)
	Check("row: answers, Edit Mode, Skip step, Stop, More (Report issue behind it)", table.concat(labels, ",") == "More,No,Open Edit Mode,Report issue,Skip step,Stop,Yes",
		table.concat(labels, ","))
	-- (The small row is Skip step, Stop, More; More opens the rest in the same row, Less closes it.)
	local more, report = run.buttons.More, run.buttons["Report issue"]
	Check("More: Report issue hidden until it's opened", more and more:IsShown() and report and not report:IsShown())
	Click(more)
	Check("More opened: Report issue shown, the button says Less", report:IsShown() and more:GetText() == "Less", more:GetText())
	Click(more)
	Check("Less: Report issue hidden again, the button says More", not report:IsShown() and more:GetText() == "More", more:GetText())
	-- (What you're asked to click: big, under the box, glowing; the controls small up top. 2026-11-25.)
	local yes, stop = run.buttons.Yes, run.buttons.Stop
	Check("the answers and Edit Mode are big, in their own row", table.concat(ns.TestKit.bigLabels or {}, ",") == "No,Open Edit Mode,Yes"
		and yes:GetParent() ~= stop:GetParent(), -- (the stand-in's sizes are all one)
		table.concat(ns.TestKit.bigLabels or {}, ","))
	-- (A give-up answer is small, up top: "Can't do it" in the big spot read
	-- as the Reload that was there a moment before, the user, 2026-12-10.)
	local stopParent = stop:GetParent()
	run:Buttons({ "Done", "Can't do it" })
	Check("Can't do it: small, up top, not in Reload's big spot", table.concat(ns.TestKit.bigLabels or {}, ",") == "Done"
		and run.buttons["Can't do it"] and run.buttons["Can't do it"]:GetParent() == stopParent,
		table.concat(ns.TestKit.bigLabels or {}, ","))
	run:Buttons({ "Yes", "No", { kind = "editmode" } })
	Check("the box names them, YOUR TURN", (box or ""):find("Your turn: click No, Open Edit Mode or Yes below.", 1, true) ~= nil
		and (box or ""):find("YOUR TURN", 1, true) ~= nil, box)
	Click(run.buttons.Yes)
	Advance(0.5)
	Check("Yes clicked: the wait returned it", got == "Yes", got)
	-- (An ask whose test goes on with no next ask: the box must show the click was taken, run qbb96.)
	ns.TestKit.Define({ name = "kittook", key = "kitTookTest", title = "Kit took", steps = {
		{ key = "ask", run = function(r) r:WaitFor("Stand there", { buttons = { "Ready" } }) r:Sleep(30) end } } })
	run.stopped = true
	ns.TestKit.ResetLogin()
	ns.HandleSlash("debug kittook")
	Advance(2.2)
	Click(ns.TestKit.Running().buttons.Ready)
	Check("a click taken: the box says so, HANDS OFF, its words kept", (box or ""):find("HANDS OFF", 1, true) ~= nil
		and (box or ""):find("Got it: Ready clicked", 1, true) ~= nil and (box or ""):find("Stand there", 1, true) ~= nil, box)
	Check("and the Ready button is gone", ns.TestKit.Running().buttons.Ready == nil)
	Click(ns.TestKit.Running().buttons.Stop)
	ns.HandleSlash("debug kitbuttons")
	Advance(2.2)
	run = ns.TestKit.Running()
	Click(run.buttons.Yes)
	Advance(0.5)
	Click(run.buttons["Skip step"])
	Advance(0.5)
	Check("Skip step: a SKIP, on to step 3", Has(CinematicDB.kitButtonsTestLog, "SKIP wait: skipped by you") ~= nil
		and run.step and run.step.key == "reload", run.step and run.step.key)
	Advance(20)
	Check("the skipped step's code never ran on", Has(CinematicDB.kitButtonsTestLog, "should have been skipped") == nil)
	local reload = run.buttons.Reload
	Check("Reload is a secure /reload button", reload and reload:GetAttribute("macrotext") == "/reload",
		reload and reload:GetAttribute("macrotext"))
	reload:GetScript("PreClick")(reload)
	Check("Reload click: the rest saved", CinematicDB.kitButtonsTestResume and CinematicDB.kitButtonsTestResume.steps == "4",
		CinematicDB.kitButtonsTestResume and CinematicDB.kitButtonsTestResume.steps)
	run.stopped = true -- (the reload)
	ns.TestKit.ResetLogin()
	wow.Fire("PLAYER_ENTERING_WORLD", false, true)
	Advance(3)
	local after = Has(CinematicDB.kitButtonsTestLog, "DONE: ")
	Check("picked up after the reload: step 4 passes, the totals carried", after and after:find("2 pass, 0 fail, 1 skip", 1, true) ~= nil,
		after)
	Check("then put back", ns.db.kitCheckProbe == nil and CinematicDB.kitButtonsTestUndo == nil, ns.db.kitCheckProbe)
	Check("same log, not a new one", Has(CinematicDB.kitButtonsTestLog, "SKIP wait") ~= nil)
	ns.HandleSlash("debug kitbuttons")
	Advance(0.5)
	Click(ns.TestKit.Running().buttons.Stop)
	Check("Stop button: STOPPED", Has(CinematicDB.kitButtonsTestLog, "STOPPED: ") ~= nil and ns.TestKit.Running() == nil)

	-- r:Require / r:Abort: a missing need stops the run there (padclose went
	-- on without the gamepad UI, 2026-11-29): a FAIL with why, the rest of the
	-- step and the steps after never run, put back, the box says why.
	local ran = {}
	ns.TestKit.Define({ name = "kitabort", key = "kitAbortTest", title = "Kit abort", settings = { "kitCheckProbe" },
		steps = {
			{ key = "have", title = "a need that's there", run = function(r)
				r:Set("kitCheckProbe", "during")
				r:Require(true, "the first need is there")
			end },
			{ key = "need", title = "a need that's missing", run = function(r)
				r:Require(false, "the gamepad UI is on")
				ran.step = true
			end },
			{ key = "never", title = "never runs", run = function() ran.next = true end },
		} })
	ns.HandleSlash("debug kitabort")
	Advance(3)
	local stopped = Has(CinematicDB.kitAbortTestLog, "STOPPED: ")
	Check("Require false: STOPPED, 1 pass 1 fail", stopped and stopped:find("1 pass, 1 fail, 0 skip", 1, true) ~= nil, stopped)
	Check("its FAIL says why", Has(CinematicDB.kitAbortTestLog, "FAIL need: test stopped: needed, not so: the gamepad UI is on") ~= nil)
	Check("the rest of the step and the next step never ran", not ran.step and not ran.next)
	Check("not running, put back", ns.TestKit.Running() == nil and ns.db.kitCheckProbe == nil, ns.db.kitCheckProbe)
	Check("the box says why", (box or ""):find("Kit abort stopped: needed, not so: the gamepad UI is on", 1, true) ~= nil, box)

	-- r:Click: its call runs in the click (a hardware event), not before,
	-- and the wait gets what it returned; a step's own blocked resume()
	-- (levelemote run 2: an /e line from a timer) gets the hint.
	local inClick, ranIn, back
	-- What must be on (on = { ... }), looked at before the first verdict.
	ns.TestKit.Define({ name = "kiton", key = "kitOnTest", title = "Kit on", settings = { "kitCheckProbe", "kitOnOther" }, steps = {
		{ key = "off", on = { "kitCheckProbe" }, run = function(r)
			r:Set("kitCheckProbe", false)
			r:Verdict(true, "NEVERSAID")
			r:Log("NEVERLOGGED")
		end },
		{ key = "setup", on = { "kitCheckProbe" }, run = function(r)
			r:Set("kitCheckProbe", true) -- (its own setup comes first: on by the verdict)
			r:Verdict(true, "judged")
		end },
		{ key = "undeclared", run = function(r)
			r:Set("kitOnOther", false)
			r:Verdict(false, "one")
			r:Verdict(false, "two")
		end },
	} })
	ns.HandleSlash("debug kiton")
	Advance(5)
	local onlog = CinematicDB.kitOnTestLog
	Check("on: off at its first verdict, one FAIL says what, the step ends", Has(onlog, "FAIL off: setup not met: setting kitCheckProbe is false") ~= nil
		and not Has(onlog, "NEVERSAID") and not Has(onlog, "NEVERLOGGED"), Has(onlog, "setup not met"))
	Check("on: the step's own setup counts, the steps after an off one run", Has(onlog, "PASS setup: judged") ~= nil)
	local told = 0
	for _, line in ipairs(onlog) do if line:find("off as it failed: CineMode off; settings off: kitOnOther", 1, true) then told = told + 1 end end
	Check("a FAIL with nothing declared says what was off, once a step", told == 1, told)
	Check("on: the run ends DONE", Has(onlog, "DONE: 1 pass, 3 fail, 0 skip") ~= nil, Has(onlog, "DONE: "))
	ns.TestKit.Define({ name = "kitonall", key = "kitOnAllTest", title = "Kit on, whole", on = { "cine" }, steps = {
		{ key = "a", run = function(r) r:Verdict(true, "NEVERSAID") end },
		{ key = "b", run = function(r) r:Verdict(true, "NEVERSAID") end },
	} })
	ns.HandleSlash("debug kitonall")
	Advance(5)
	onlog = CinematicDB.kitOnAllTestLog
	Check("on, the whole test's: the run stops at the first verdict", Has(onlog, "test stopped: setup not met: CineMode is off") ~= nil
		and Has(onlog, "STOPPED: 0 pass, 1 fail") ~= nil and not Has(onlog, "NEVERSAID") and ns.TestKit.Running() == nil, Has(onlog, "STOPPED"))

	ns.TestKit.Define({ name = "kitclick", key = "kitClickTest", title = "Kit click", steps = {
		{ key = "click", title = "a call in the click", run = function(r)
			local ok, value = r:Click("Send it", function() ranIn = inClick; return "sent" end, "Send")
			back = tostring(ok) .. " " .. tostring(value)
		end },
		{ key = "blocked", title = "a blocked resume()", run = function()
			wow.Fire("ADDON_ACTION_BLOCKED", "CinematicDev", "resume()")
		end },
	} })
	ns.HandleSlash("debug kitclick")
	Advance(0.5)
	Check("Click: nothing ran before the click", ranIn == nil and back == nil)
	local send = ns.TestKit.Running() and ns.TestKit.Running().buttons.Send
	Check("Click: its button on the row", send ~= nil)
	inClick = true
	if send then Click(send) end
	inClick = false
	Advance(0.5)
	Check("Click: ran inside the click", ranIn == true, tostring(ranIn))
	Check("Click: the wait got its results", back == "true sent", back)
	Advance(3)
	Check("blocked resume(): the hint", Has(CinematicDB.kitClickTestLog, "give it r:Click") ~= nil
		and Has(CinematicDB.kitClickTestLog, "FAIL blocked: 1 blocked") ~= nil)

	-- Proven: a proven step left out of a run (the start line says so), a
	-- proven check left out in a step; "full" runs both (2026-11-22).
	local ranProven, checked = false, nil
	ns.TestKit.Define({ name = "kitproven", key = "kitProvenTest", title = "Kit proven", steps = {
		{ key = "new", title = "the new check", run = function(r)
			checked = not r:Proven("seen in run 1")
			r:Pass("the new check")
		end },
		{ key = "old", title = "a proven step", proven = "run 1", run = function(r)
			ranProven = true
			r:Pass("the old check")
		end },
	} })
	ns.HandleSlash("debug kitproven")
	Advance(3)
	local pLog = CinematicDB.kitProvenTestLog
	Check("proven: the step left out", ranProven == false and Has(pLog, "proven, left out") ~= nil
		and Has(pLog, "old %(run 1%)") ~= nil, Has(pLog, "proven"))
	Check("proven: the check left out", checked == false and Has(pLog, "not checked again: seen in run 1") ~= nil)
	Check("proven: the run done", Has(pLog, "DONE: 1 pass") ~= nil, Has(pLog, "DONE"))
	ns.HandleSlash("debug kitproven full")
	Advance(3)
	pLog = CinematicDB.kitProvenTestLog
	Check("full: the proven step runs", ranProven == true and Has(pLog, "full run") ~= nil)
	Check("full: the proven check runs", checked == true and Has(pLog, "DONE: 2 pass") ~= nil, Has(pLog, "DONE"))
	-- A proof that names no run (no "run N", no queue id) is checked anyway, and says so: plategameholds'
	-- shots gated on a bare label were never taken, run q2a48, 2026-12-11.
	local bare, named
	ns.TestKit.Define({ name = "kitbare", key = "kitBareTest", title = "Kit bare proof", steps = {
		{ key = "one", title = "two checks", run = function(r)
			bare = not r:Proven("the preview shots")
			named = not r:Proven("the preview seen right in q94c4")
			r:Pass("ran")
		end },
	} })
	ns.HandleSlash("debug kitbare")
	Advance(3)
	local bLog = CinematicDB.kitBareTestLog
	Check("proven: a proof naming no run is checked", bare == true and Has(bLog, "no run named in it, checked") ~= nil,
		Has(bLog, "proven"))
	Check("proven: a queue id is a run named", named == false and Has(bLog, "not checked again: the preview seen") ~= nil)

	-- The console (2026-11-23): its lines and CVar changes logged live in the
	-- step they came in, an error / warning named, repeats counted not logged,
	-- secret text kept out, nothing after the run; consoleWords on the context
	-- line with value, default and flags; console = false leaves it out.
	ConsoleGetAllCommands = function()
		return { { command = "test_cameraOverShoulder", commandType = 0, help = "" },
			{ command = "cameraSmoothStyle", commandType = 0, help = "Camera follow style" },
			{ command = "ActionCam", commandType = 1, help = "" },
			{ command = "nameplateShowAll", commandType = 0, help = "" } }
	end
	ConsoleIsActive = function() return false end
	C_CVar = C_CVar or {}
	C_CVar.GetCVarInfo = function(name)
		if name == "cameraSmoothStyle" then return "4", "0", true, false, false, true, false end
		return "0", "0", false, false, false, false, false
	end
	ns.TestKit.Define({ name = "kitconsole", key = "kitConsoleTest", title = "Kit console", consoleWords = { "Camera" },
		steps = {
			{ key = "talk", title = "the console talks", run = function(r)
				wow.Fire("CONSOLE_MESSAGE", "Test CVar test_cameraOverShoulder has been set to 0.02 (default 0.000000)", 0)
				wow.Fire("CONSOLE_MESSAGE", "Test CVar test_cameraOverShoulder has been set to 0.02 (default 0.000000)", 0)
				wow.Fire("CONSOLE_MESSAGE", "Lua Error: Blizzard_UnitFrame/CompactUnitFrame.lua:1557: bad argument\n[C]: in function 'UnitWidgetSet'\n", 3)
				wow.Fire("CONSOLE_MESSAGE", "Overlay is disabled.", 4)
				wow.Fire("CONSOLE_MESSAGE", SECRET, 0)
				wow.Fire("CVAR_UPDATE", "cameraSmoothStyle", "4")
				-- (One CVar written over and over with new values, the engine's
				-- line for each too: one line each, the rest counted, the last kept.)
				for i = 1, 4 do
					wow.Fire("CVAR_UPDATE", "test_cameraOverShoulder", tostring(i / 10))
					wow.Fire("CONSOLE_MESSAGE", ("Test CVar test_cameraOverShoulder has been set to %.2f (default 0.000000)"):format(i / 10), 0)
				end
				r:Pass("talked")
			end },
		} })
	ns.HandleSlash("debug kitconsole")
	Advance(3)
	local cLog = CinematicDB.kitConsoleTestLog
	Check("console: a plain line, in its step", Has(cLog, "^%S+   console: Test CVar test_cameraOverShoulder has been set to 0.02") ~= nil,
		Has(cLog, "console: Test"))
	local repeats = 0
	for _, line in ipairs(cLog or {}) do if line:find("^%S+   console: Test CVar") then repeats = repeats + 1 end end
	Check("console: the same line logged once", repeats == 1, repeats)
	Check("console: an error named, its stack on one line",
		Has(cLog, "console error: Lua Error: .*CompactUnitFrame.lua:1557: bad argument | %[C%]: in function 'UnitWidgetSet'$") ~= nil,
		Has(cLog, "console error"))
	Check("console: a warning named", Has(cLog, "console warning: Overlay is disabled%.") ~= nil)
	Check("console: secret text kept out", Has(cLog, "console: secret$") ~= nil, Has(cLog, "console: s"))
	Check("cvar: a CVar change", Has(cLog, "cvar: cameraSmoothStyle = 4") ~= nil, Has(cLog, "cvar:"))
	Check("console: the end counts, the repeats named with their last value",
		Has(cLog, "console: 6 line%(s%) logged, 8 repeat%(s%) counted, 0 over the cap; "
			.. "x6 console: Test CVar test_cameraOverShoulder has been set to 0%.40 %(default 0%.000000%); "
			.. "x4 cvar: test_cameraOverShoulder = 0%.4$") ~= nil,
		Has(cLog, "line%(s%) logged"))
	local cvarLines = 0
	for _, line in ipairs(cLog or {}) do if line:find("^%S+   cvar: test_cameraOverShoulder") then cvarLines = cvarLines + 1 end end
	Check("cvar: one CVar written 4 times, one line", cvarLines == 1 and Has(cLog, "cvar: test_cameraOverShoulder = 0%.1$") ~= nil,
		cvarLines)
	Check("console words: matches, case-blind", Has(cLog, "console word \"camera\": 2 match%(es%)") ~= nil,
		Has(cLog, "console word"))
	Check("console words: value, default, flags, help",
		Has(cLog, "cameraSmoothStyle = 4 %(default 0, account, secure%) \"Camera follow style\"") ~= nil,
		Has(cLog, "cameraSmoothStyle ="))
	Check("console words: no non-matches", Has(cLog, "nameplateShowAll") == nil and Has(cLog, "  ActionCam") == nil)
	Check("console window state in the context", Has(cLog, "console window open false") ~= nil)
	local before = #cLog
	wow.Fire("CONSOLE_MESSAGE", "after the run", 0)
	Check("console: nothing logged after the run", #CinematicDB.kitConsoleTestLog == before)
	ns.TestKit.Define({ name = "kitquiet", key = "kitQuietTest", title = "Kit quiet", console = false, steps = {
		{ key = "talk", title = "talks", run = function(r)
			wow.Fire("CONSOLE_MESSAGE", "not for this test", 0)
			r:Pass("talked")
		end },
	} })
	ns.HandleSlash("debug kitquiet")
	Advance(3)
	Check("console = false: no console lines", Has(CinematicDB.kitQuietTestLog, "console:") == nil
		and Has(CinematicDB.kitQuietTestLog, "DONE: 1 pass") ~= nil)
	-- (Over the cap: counted, not logged.)
	local function Word(i) return "line " .. string.char(97 + math.floor(i / 26), 97 + i % 26) end
	ns.TestKit.Define({ name = "kitflood", key = "kitFloodTest", title = "Kit flood", steps = {
		{ key = "flood", title = "floods", run = function(r)
			-- (Words, not numbers: lines that differ only by a number count as one.)
			for i = 1, 160 do wow.Fire("CONSOLE_MESSAGE", Word(i), 0) end
			r:Pass("flooded")
		end },
	} })
	ns.HandleSlash("debug kitflood")
	Advance(3)
	Check("console: capped at 150, the rest counted", Has(CinematicDB.kitFloodTestLog, "console: " .. Word(150) .. "$") ~= nil
		and Has(CinematicDB.kitFloodTestLog, "console: " .. Word(151) .. "$") == nil
		and Has(CinematicDB.kitFloodTestLog, "150 line%(s%) logged, 0 repeat%(s%) counted, 10 over the cap") ~= nil,
		Has(CinematicDB.kitFloodTestLog, "logged"))
	ConsoleGetAllCommands, ConsoleIsActive = nil, nil

	-- An addon's ready recipe (2026-11-25): set up by its own make, its
	-- putBack after; else its clicks numbered in the box till ready; Can't do
	-- it = a FAIL; no recipe = a line saying so; not loaded = a FAIL.
	local upWas = ns.AddonUp
	local up = { MadeAddon = true, ClickAddon = true, CantAddon = true }
	ns.AddonUp = function(name) return up[name] == true end
	local made, madeBack, clicked = false, false, false
	ns.TestKit.DefineAddonReady("MadeAddon", { about = "its window open",
		ready = function() return made, "closed" end,
		make = function(r) made = true r:Keep("madeWasClosed", true) end,
		putBack = function(extra) madeBack = extra.madeWasClosed == true return "MadeAddon closed again" end })
	ns.TestKit.DefineAddonReady("ClickAddon", { about = "a guide loaded", ready = function() return clicked, "no guide" end,
		guide = { "Open its window.", "Load a guide." } })
	ns.TestKit.DefineAddonReady("CantAddon", { about = "a dungeon", ready = function() return false, "not in one" end,
		guide = { "Go into a dungeon." } })
	ns.TestKit.Define({ name = "kitready", key = "kitReadyTest", title = "Kit ready", steps = {
		{ key = "made", run = function(r) r:AddonReady("MadeAddon") end },
		{ key = "click", run = function(r) r:AddonReady("ClickAddon") end },
		{ key = "cant", run = function(r) r:AddonReady("CantAddon") end },
		{ key = "none", run = function(r) r:AddonReady("NoRecipeAddon") end },
		{ key = "off", run = function(r) r:AddonReady("OffAddon") end },
	} })
	ns.TestKit.DefineAddonReady("OffAddon", { ready = function() return true end })
	ns.HandleSlash("debug kitready")
	Advance(2)
	local rLog = CinematicDB.kitReadyTestLog
	Check("ready: made ready by its own setup", Has(rLog, "PASS made: MadeAddon ready: its window open") ~= nil, Has(rLog, "made:"))
	Check("ready: its clicks numbered in the box", (box or ""):find("1. Open its window.\n2. Load a guide.", 1, true) ~= nil, box)
	clicked = true
	Advance(1)
	Check("ready: goes on by itself once done", Has(rLog, "PASS click: ClickAddon ready: a guide loaded") ~= nil, Has(rLog, "click:"))
	Advance(1)
	local cant = ns.TestKit.Running() and ns.TestKit.Running().buttons["Can't do it"]
	Check("ready: a Can't do it button", cant ~= nil)
	if cant then Click(cant) end
	Advance(3)
	rLog = CinematicDB.kitReadyTestLog
	Check("ready: Can't do it = a FAIL with why", Has(rLog, "FAIL cant: CantAddon ready: you couldn't %(a dungeon; still not in one%)") ~= nil,
		Has(rLog, "cant:"))
	Check("ready: no recipe said", Has(rLog, "ready NoRecipeAddon: no ready recipe") ~= nil)
	Check("ready: not loaded = a FAIL", Has(rLog, "FAIL off: OffAddon ready: it isn't loaded") ~= nil)
	Check("ready: its putBack ran after the test", madeBack and Has(rLog, "MadeAddon closed again") ~= nil, Has(rLog, "closed again"))
	ns.AddonUp = upWas

	-- The list.
	local printed = {}
	local oldPrint = print
	print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
	ns.Print = function(text) printed[#printed + 1] = text end
	ns.TestKitRun("kit")
	print = oldPrint
	local listed = false
	for _, line in ipairs(printed) do if line:find("kitcheck", 1, true) then listed = true end end
	Check("/cine debug kit lists kitcheck", listed)

	-- Error inspection (2026-11-25): which errors grew in a run, and whose.
	local blocked = { kind = "blocked", message = "CinematicDev: UNKNOWN() (in combat)", count = 2, source = "CinematicDev",
		stack = "      [C]: ?\n      [CinematicDev/Frames.lua]:4936: in function <CinematicDev/Frames.lua:4928>\n"
			.. "      [CinematicDev/Plates/PlateParts.lua]:2825: in function" }
	local mine = { kind = "error", message = "attempt to index nil", count = 1, source = "CinematicDev",
		stack = "      [CinematicDev/UI/CooldownBoth.lua]:120: in function <CinematicDev/UI/CooldownBoth.lua:100>" }
	local old = { kind = "error", message = "an old one", count = 5, source = "CinematicDev", stack = nil }
	local entries = { blocked, mine, old }
	ns.DevErrorEntries = function() return entries end
	local snap = ns.TestKit.ErrorSnapshot()
	blocked.count, mine.count = 38, 3 -- (old didn't grow)
	local lines = ns.TestKit.InspectErrors({ def = { files = { "UI/CooldownBoth.lua" } } }, snap, "during:")
	local text = table.concat(lines, "\n")
	Check("inspect: only the errors that grew (2 of 3)", #lines == 2, #lines)
	Check("inspect: the blocked call, x36, at Frames.lua:4936, another feature's",
		text:find("blocked x36", 1, true) and text:find("Frames.lua:4936", 1, true)
		and text:find("another feature", 1, true) ~= nil, text)
	Check("inspect: the test's own file named THIS TEST'S FEATURE",
		text:find("error x2", 1, true) and text:find("UI/CooldownBoth.lua:120 | THIS TEST'S FEATURE", 1, true) ~= nil, text)

	-- Each error with the step it came in (2026-11-25), and your turn / hands off.
	local stepErr = { kind = "error", message = "boom in step two", count = 0, source = "CinematicDev",
		stack = "      [CinematicDev/Frames.lua]:10: in function" }
	entries = { stepErr }
	local seen, modes = {}, {}
	ns.TestKit.Define({ name = "kitsteperr", key = "kitStepErrTest", title = "Kit step errors", steps = {
		{ key = "one", run = function(r) modes.one = r.mode end },
		{ key = "two", run = function(r)
			seen.context = ns.DevErrorContext()
			stepErr.count = stepErr.count + 3
			r:WaitFor("Waiting for the game", { handsOff = true, check = function() return true end })
			modes.wait = r.mode
			-- (Asks done after they're asked: a check true as it asks waits for
			-- a change since 2026-12-10, the kitstale step below.)
			local function After()
				local asked = 0
				return function() asked = asked + 1 return asked > 1 end
			end
			r:WaitFor("Hit a mob once", { check = After() })
			modes.ask = r.mode
			-- (An ask, then hands off: your turn till it's done, 2026-11-30.)
			r:WaitFor("TARGET a friendly PLAYER in a crowd. Then HANDS OFF.", { check = After() })
			modes.thenOff = r.mode
			r:WaitFor("Hands off: checking.", { handsOff = true, check = function() return true end })
			modes.checking = r.mode
			r:Prompt("Got it: TARGET it again, then hands off", nil, 1, nil, true)
			modes.flagged = r.mode
		end },
		{ key = "three", run = function(r) modes.three = r.mode end },
	} })
	ns.HandleSlash("debug kitsteperr")
	Advance(5)
	local slog = CinematicDB.kitStepErrTestLog
	Check("context: the test and step", seen.context == "kitsteperr step 2/3 two", seen.context)
	Check("a step's own error line", Has(slog, "step 2 two error: error x3: boom in step two") ~= nil, Has(slog, "error x3"))
	Check("no error line for the clean steps", Has(slog, "step 1 one error:") == nil and Has(slog, "step 3 three error:") == nil)
	Check("the run's line says the step it first came in",
		Has(slog, "during the test: error x3: .* | first in step 2 two") ~= nil, Has(slog, "during the test: error"))
	Check("hands off: a step the test does, a handsOff wait; your turn: a wait with words",
		modes.one == "off" and modes.wait == "off" and modes.ask == "you" and modes.three == "off",
		("%s %s %s %s"):format(tostring(modes.one), tostring(modes.wait), tostring(modes.ask), tostring(modes.three)))
	Check("logged as hands off / asked", Has(slog, "hands off: Waiting for the game") ~= nil and Has(slog, "asked: Hit a mob once") ~= nil)
	Check("words that ask first are your turn, \"then HANDS OFF\" or handsOff = true; plain hands off words aren't",
		modes.thenOff == "you" and modes.flagged == "you" and modes.checking == "off",
		("%s %s %s"):format(tostring(modes.thenOff), tostring(modes.flagged), tostring(modes.checking)))
	local asks = ns.TestKit.AsksFirst
	Check("ask words: whole capital words only",
		asks("CLEAR your target (Escape). Then HANDS OFF") and asks("TAB to the enemy, then hands off")
		and not asks("CineMode ON, the test turns the camera FAST. Hands off.")
		and not asks("Friendly NAMEPLATES OFF for this step. Don't move: hands off.")
		and not asks("Turning FAST. Hands off.") and not asks("the TARGETS fade"))
	ns.DevErrorEntries = nil

	-- A file of ours errored as it loaded (q0690, 2026-12-12): no step runs, the
	-- box names it and asks for a Reload; an error from anything else doesn't stop it.
	local loadRan = 0
	ns.TestKit.Define({ name = "kitload", key = "kitLoadTest", title = "Kit load",
		steps = { { key = "one", run = function() loadRan = loadRan + 1 end } } })
	ns.DevErrorEntries = function() return { { kind = "error", count = 1, message = "attempt to index field 'plates'",
		stack = "[C]: ?\n[CinematicDev/Effects.lua]:210: in main chunk" } } end
	ns.HandleSlash("debug kitload")
	Advance(2)
	Check("a half-loaded addon: no step ran, the box names the file", loadRan == 0
		and Has(CinematicDB.kitLoadTestLog, "asked: Cinematic didn't load whole %(Effects.lua:210 ") ~= nil,
		Has(CinematicDB.kitLoadTestLog, "asked:"))
	ns.HandleSlash("debug kitload") -- (stop)
	CinematicDB.kitLoadTestResume = nil
	ns.DevErrorEntries = function() return { { kind = "error", count = 1, message = "attempt to call a nil value",
		stack = "[CinematicDev/Core.lua]:8085: in function <CinematicDev/Core.lua:7702>" } } end
	ns.HandleSlash("debug kitload")
	Advance(2)
	Check("an error after loading: the step runs", loadRan == 1, loadRan)
	if ns.TestKit.Running() then ns.HandleSlash("debug kitload") end
	ns.DevErrorEntries = nil

	-- gamepad = false: with the gamepad UI on, nothing runs till you turn it
	-- off (the pick-up saved first: ticking it reloads the UI); off already,
	-- the steps run (autoauratip ran with it on, 2026-11-30).
	local pad, padRan = true, 0
	local oldInput = _G.InputUtil
	_G.InputUtil = { IsGamepadUIEnabled = function() return pad end }
	local padDef = ns.TestKit.Define({ name = "kitpad", key = "kitPadTest", title = "Kit pad", gamepad = false,
		needs = "a mob", steps = { { key = "one", run = function() padRan = padRan + 1 end } } })
	Check("gamepad: the queue's needs say it", padDef.needs == "Gamepad UI off; a mob", padDef.needs)
	-- (The switch prompt has our Turn off button (q66f0: /console from a click
	-- switches it), but no Reload till it reads switched: shown from the
	-- start, it was clicked with it still off, a reload loop, q29ff 2026-12-05.)
	local oldShow, shownKinds = ns.TestKit.ShowButtons, {}
	ns.TestKit.ShowButtons = function(entries)
		for _, e in ipairs(entries or {}) do if type(e) == "table" and e.kind then shownKinds[#shownKinds + 1] = e.kind end end
		return oldShow(entries)
	end
	ns.HandleSlash("debug kitpad")
	Advance(2)
	ns.TestKit.ShowButtons = oldShow
	Check("gamepad: the Turn off button, no Reload till switched", #shownKinds == 1 and shownKinds[1] == "padoff",
		table.concat(shownKinds, ","))
	local plog = CinematicDB.kitPadTestLog
	Check("gamepad on, needed off: no step ran, asked", padRan == 0 and Has(plog, "this test needs it off") ~= nil
		and Has(plog, "asked: Click Turn off the gamepad UI") ~= nil, Has(plog, "asked:"))
	Check("gamepad: the pick-up saved before the switch", CinematicDB.kitPadTestResume ~= nil
		and CinematicDB.kitPadTestResume.steps == "1", CinematicDB.kitPadTestResume and CinematicDB.kitPadTestResume.steps)
	pad = false
	Advance(2)
	Check("gamepad: switched with no reload, the Reload button asked for", padRan == 0
		and Has(plog, "switched with no reload") ~= nil and Has(plog, "asked: Reload, so the test starts clean") ~= nil)
	ns.HandleSlash("debug kitpad") -- (stop)
	CinematicDB.kitPadTestResume = nil
	ns.HandleSlash("debug kitpad")
	Advance(2)
	Check("gamepad off already: the step ran", padRan == 1 and Has(CinematicDB.kitPadTestLog, "DONE: ") ~= nil, padRan)
	-- (Picked up after a step's own reload: the gate isn't asked again, padswitch
	-- switches it itself and was sent back to the box, q66f0.)
	if ns.TestKit.Running() then ns.HandleSlash("debug kitpad") end -- (the run above, ended)
	pad = true
	CinematicDB[(ns.TestKit.Has("kitpad").key) .. "Undo"] = CinematicDB[(ns.TestKit.Has("kitpad").key) .. "Undo"] or {}
	ns.TestKit.Start("kitpad", "1", { steps = "1", midRun = true })
	Advance(3)
	Check("gamepad: picked up mid-run, the other way, not asked again", padRan == 2
		and Has(CinematicDB.kitPadTestLog, "picked up mid%-run: not asked again") ~= nil, padRan)
	pad = false
	-- A test that needs the gamepad UI on: at its end, with it still on, the
	-- box offers Turn off (not left on for the next test); once it reads off
	-- the flag is gone and a later run is offered nothing.
	pad = true
	CinematicDB.testPadWasOn = nil
	local onKinds, onRan = {}, 0
	ns.TestKit.ShowButtons = function(entries)
		for _, e in ipairs(entries or {}) do if type(e) == "table" and e.kind then onKinds[#onKinds + 1] = e.kind end end
		return oldShow(entries)
	end
	ns.TestKit.Define({ name = "kitpadon", key = "kitPadOnTest", title = "Kit pad on", gamepad = true,
		steps = { { key = "one", run = function() onRan = onRan + 1 end } } })
	ns.HandleSlash("debug kitpadon")
	Advance(3)
	ns.TestKit.ShowButtons = oldShow
	Check("gamepad on: the run's end offers the Turn off button", onRan == 1 and Has(CinematicDB.kitPadOnTestLog, "DONE: ") ~= nil
		and onKinds[#onKinds] == "padoff" and ns.TestKit.PadLeftOn() == true, table.concat(onKinds, ","))
	pad = false
	Check("gamepad off after: no button asked for, the flag cleared", ns.TestKit.PadLeftOn() == false
		and CinematicDB.testPadWasOn == nil)
	-- (A secure button entry's own preClick runs too: padswitch marks its click.)
	local ownRan, shownEntries = false, nil
	ns.TestKit.ShowButtons = function(entries) shownEntries = entries return oldShow(entries) end
	ns.TestKit.Define({ name = "kitpre", key = "kitPreTest", title = "Kit preClick",
		steps = { { key = "one", run = function(r)
			r:WaitFor("Click it", { check = function() return ownRan end,
				buttons = { { kind = "padui", preClick = function() ownRan = true end } } })
		end } } })
	ns.HandleSlash("debug kitpre")
	Advance(1)
	ns.TestKit.ShowButtons = oldShow
	local padEntry
	for _, e in ipairs(shownEntries or {}) do if e.kind == "padui" then padEntry = e end end
	if padEntry and padEntry.preClick then padEntry.preClick() end
	Advance(1)
	Check("kit: a secure button's own preClick runs", ownRan and Has(CinematicDB.kitPreTestLog, "clicked: padui") ~= nil,
		tostring(ownRan))
	_G.InputUtil = oldInput

	-- An ask whose check is already true as it asks waits for it to go false
	-- and true again, with a line (2026-12-10, qbe46: "you selected" true from
	-- the step before, the step ended before the click); hands off, at once.
	local truth, past = true, {}
	ns.TestKit.Define({ name = "kitstale", key = "kitStaleTest", title = "Kit stale ask", steps = {
		{ key = "one", run = function(r)
			r:WaitFor("Hands off: checking.", { handsOff = true, check = function() return truth end })
			past.off = true
			r:WaitFor("Click your frame", { check = function() return truth end })
			past.ask = true
		end } } })
	ns.HandleSlash("debug kitstale")
	Advance(2)
	local tlog = CinematicDB.kitStaleTestLog
	Check("stale: a hands-off wait true at once goes on", past.off == true)
	Check("stale: an ask already true keeps waiting, with its line", not past.ask
		and Has(tlog, "wait: its check was already true as it asked") ~= nil, Has(tlog, "wait:"))
	truth = false
	Advance(1)
	Check("stale: false meanwhile, still waiting", not past.ask)
	truth = true
	Advance(1)
	Check("stale: then true: done", past.ask == true)

	-- r:NeedsOn: on, a line and on; not on, the box says why and waits till
	-- it's on (2026-12-10, qbe46: the Shoulder Cam paused indoors).
	local playing, steps = true, {}
	ns.TestKit.Define({ name = "kitneeds", key = "kitNeedsTest", title = "Kit needs on", steps = {
		{ key = "one", run = function(r)
			r:NeedsOn("Shoulder Cam", function() return playing, playing and "on" or "paused: indoors" end)
			steps.one = true
			playing = false
		end },
		{ key = "two", run = function(r)
			r:NeedsOn("Shoulder Cam", function() return playing, playing and "on" or "paused: indoors" end)
			steps.two = true
		end } } })
	ns.HandleSlash("debug kitneeds")
	Advance(2)
	local nlog = CinematicDB.kitNeedsTestLog
	Check("needs: on, the step goes on", steps.one == true and Has(nlog, "needs Shoulder Cam: on") ~= nil)
	Check("needs: not on, waits with why", not steps.two and Has(nlog, "asked: Shoulder Cam isn't on here %(paused: indoors%)") ~= nil,
		Has(nlog, "needs Shoulder Cam: not on"))
	playing = true
	Advance(1)
	Check("needs: on again, the step goes on", steps.two == true and Has(nlog, "needs Shoulder Cam: on now") ~= nil)
	Check("needs: no FAIL for a pause", not Has(nlog, "verdict FAIL"))
	-- addons = { ... } (2026-12-16, q2776 minimapareas): one installed but not
	-- loaded is enabled by the kit (no character argument, saved), the run
	-- saved and a Reload asked for; after it the step runs and the addon is
	-- turned off again at the end. Not installed, still not loaded after the
	-- reload, or addonsEnable = false = ONE line "setup not met: X not loaded",
	-- no step run, nothing enabled.
	local addonUpWas = ns.AddonUp
	local loaded = { Here = true }
	local installed = { Here = true, GoneA = true, GoneB = true }
	local enabledCalls, disabledCalls, savedCalls = {}, {}, 0
	local aWas = {}
	for _, k in ipairs({ "GetAddOnInfo", "EnableAddOn", "DisableAddOn", "SaveAddOns" }) do aWas[k] = rawget(C_AddOns, k) end
	rawset(C_AddOns, "GetAddOnInfo", function(name) if installed[name] then return name, name, "", true, nil end end)
	rawset(C_AddOns, "EnableAddOn", function(name, extra)
		if extra ~= nil then error("EnableAddOn must have no character argument") end
		enabledCalls[#enabledCalls + 1] = name
	end)
	rawset(C_AddOns, "DisableAddOn", function(name) disabledCalls[#disabledCalls + 1] = name end)
	rawset(C_AddOns, "SaveAddOns", function() savedCalls = savedCalls + 1 end)
	ns.AddonUp = function(name) return loaded[name] == true end
	local ranStep = 0
	local function Verdicts(log)
		local n = 0
		for _, line in ipairs(log or {}) do if line:find("verdict FAIL", 1, true) then n = n + 1 end end
		return n
	end
	local function Reloaded()
		ns.TestKit.Running().stopped = true -- (the reload)
		ns.TestKit.ResetLogin()
		wow.Fire("PLAYER_ENTERING_WORLD", false, true)
		Advance(3)
	end
	ns.TestKit.Define({ name = "kitaddons", key = "kitAddonsTest", title = "Kit addons", addons = { "Here", "GoneA", "GoneB" },
		steps = { { key = "one", run = function(r) ranStep = ranStep + 1 r:Pass("ran") end } } })
	ns.HandleSlash("debug kitaddons")
	Advance(3)
	local alog = CinematicDB.kitAddonsTestLog
	Check("addons: installed but not loaded: enabled with no character, saved, Reload asked, no step yet",
		ranStep == 0 and table.concat(enabledCalls, ",") == "GoneA,GoneB" and savedCalls == 1
			and Has(alog, "asked: GoneA, GoneB were not enabled for this character") ~= nil
			and CinematicDB.kitAddonsTestResume ~= nil and #disabledCalls == 0, Has(alog, "asked:"))
	loaded.GoneA, loaded.GoneB = true, true
	Reloaded()
	alog = CinematicDB.kitAddonsTestLog
	Check("addons: after the reload the step runs, the addons are turned off again, one run's log",
		ranStep == 1 and table.concat(disabledCalls, ",") == "GoneA,GoneB" and Verdicts(alog) == 0
			and Has(alog, "addons turned off again: GoneA, GoneB") ~= nil, table.concat(disabledCalls, ","))
	-- addonsLater: one that loads on demand is ticked on with them, and not expected loaded.
	do
		local stateWas, on = rawget(C_AddOns, "GetAddOnEnableState"), false
		rawset(C_AddOns, "GetAddOnEnableState", function(_, who) return who == nil and on and 2 or 0 end)
		installed.Later, enabledCalls, disabledCalls, ranStep = true, {}, {}, 0
		ns.TestKit.Define({ name = "kitlater", key = "kitLaterTest", title = "Kit later", addons = { "Here" }, addonsLater = { "Later" },
			steps = { { key = "one", run = function(r) ranStep = ranStep + 1 r:Pass("ran") end } } })
		ns.HandleSlash("debug kitlater")
		Advance(3)
		Check("addonsLater: ticked on, Reload asked, no step yet", ranStep == 0 and table.concat(enabledCalls, ",") == "Later")
		on = true
		Reloaded()
		Check("addonsLater: after the reload it runs though it isn't loaded, then it's off again",
			ranStep == 1 and Verdicts(CinematicDB.kitLaterTestLog) == 0 and table.concat(disabledCalls, ",") == "Later")
		rawset(C_AddOns, "GetAddOnEnableState", stateWas)
		enabledCalls, disabledCalls, ranStep = {}, {}, 0
	end
	-- Still not loaded after the reload: stop, ONE FAIL, put back.
	loaded.GoneA, loaded.GoneB = false, false
	enabledCalls, disabledCalls, ranStep = {}, {}, 0
	ns.HandleSlash("debug kitaddons")
	Advance(3)
	Reloaded()
	alog = CinematicDB.kitAddonsTestLog
	Check("addons: enabled but still not loaded after the reload: ONE FAIL, no step, put back, not enabled twice",
		ranStep == 0 and Verdicts(alog) == 1 and #enabledCalls == 2
			and Has(alog, "setup not met: GoneA, GoneB not loaded %(enabled and saved, still not loaded") ~= nil
			and #disabledCalls == 2, Has(alog, "setup not met"))
	-- Not installed: stop with one line, nothing enabled.
	installed.GoneA, installed.GoneB = nil, nil
	enabledCalls, disabledCalls, ranStep = {}, {}, 0
	ns.HandleSlash("debug kitaddons")
	Advance(3)
	alog = CinematicDB.kitAddonsTestLog
	Check("addons: not installed: ONE FAIL naming them, nothing enabled, no step",
		ranStep == 0 and Verdicts(alog) == 1 and #enabledCalls == 0
			and Has(alog, "setup not met: GoneA, GoneB not loaded %(not installed%)") ~= nil, Has(alog, "setup not met"))
	-- addonsEnable = false: never turned on, just stops.
	installed.GoneA = true
	ns.TestKit.Define({ name = "kitaddonsoff", key = "kitAddonsOffTest", title = "Kit addons off", addons = { "GoneA" },
		addonsEnable = false, steps = { { key = "one", run = function(r) ranStep = ranStep + 1 r:Pass("ran") end } } })
	ns.HandleSlash("debug kitaddonsoff")
	Advance(3)
	alog = CinematicDB.kitAddonsOffTestLog
	Check("addons: addonsEnable = false: stops with the tick-it line, nothing enabled",
		ranStep == 0 and #enabledCalls == 0 and Verdicts(alog) == 1
			and Has(alog, "setup not met: GoneA not loaded %(not enabled for this character: tick it") ~= nil, Has(alog, "setup not met"))
	-- All loaded: just runs, nothing touched.
	loaded.GoneA = true
	ns.HandleSlash("debug kitaddonsoff")
	Advance(3)
	Check("addons: all loaded, the step runs, nothing enabled", ranStep == 1 and #enabledCalls == 0)
	ns.AddonUp = addonUpWas
	for k, v in pairs(aWas) do rawset(C_AddOns, k, v) end
	local stableAt, stable, never, t0
	local flap = 0
	ns.TestKit.Define({ name = "kitstable", key = "kitStableTest", title = "Kit stable", steps = {
		{ key = "stable", run = function(r)
			t0 = GetTime()
			-- (true at 0.5 s, false 1.0 to 1.5 s, true for good from 1.5 s)
			stable = r:WaitStable(function()
				local t = GetTime() - t0
				return not (t < 0.5 or (t >= 1.0 and t < 1.5))
			end, 2, 10)
			stableAt = GetTime() - t0
			never = r:WaitStable(function() flap = flap + 1 return flap % 2 == 0 end, 1, 4)
		end } } })
	ns.HandleSlash("debug kitstable")
	Advance(20)
	Check("waitstable: the flap resets the count: held 2 s only from 1.5 s on, so not before 3.5 s",
		stable == true and stableAt >= 3.4 and stableAt < 4.5, stableAt)
	Check("waitstable: a reading that never holds is false at the timeout", never == false)
	-- The in-game overlay test (Dev/OverlayStackTest.lua) runs to its end here: its three
	-- steps, no Lua error. (The stand-in has no geometry, so its verdicts are for the game.)
	ns.HandleSlash("debug overlaystack")
	Advance(30)
	local olog = CinematicDB.overlayStackTestLog
	Check("overlaystack: its three steps ran, no Lua error", Has(olog, "step 3 later") ~= nil and not Has(olog, "[Ee]rror:"),
		Has(olog, "[Ee]rror:"))
end

RunClient("forever")
RunClient("retail")
print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
