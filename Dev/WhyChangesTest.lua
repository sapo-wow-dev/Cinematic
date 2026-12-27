-- /cine debug whychanges: the "Who changes it" log beside the Why window
-- (UI/WhyChanges.lua). Dev copy only (CinematicDev.toc). Ledger:
-- Tools/tests/why-changes.md. Steps:
--   1 dock   Inspect's way in: the window at an action bar's row, the log
--            docked to it, as tall; nothing covering anything; the window
--            shut: the log stays where it was, still recording
--   2 named  a stand-in addon (a function made under a made-up addon's path)
--            fights CineMode over a faded frame: named, the verdict a fight
--   all      the Why window's Frame log button: every row's frame recorded, the
--            stand-in named on its own frame, the verdict counting the fight
--   3 fight  one short fight of yours with the log on the action bar: its
--            hooks there clean (no blocked call, no error), who changed it
--            listed; what the log costs
-- Into CinematicDB.whyChangesTestLog (the kit's).
local _, ns = ...

local STANDIN = "CinematicStandInAddon"
local FIGHT_MAX, AFTER_FIGHT = 45, 4
local BARS = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft" }
local FOUGHT = { "PlayerFrame", "MinimapCluster", "ObjectiveTrackerFrame", "BuffFrame" }

local theirs = loadstring("local frame = ... frame:SetAlpha(1)", "@Interface\\AddOns\\" .. STANDIN .. "\\Fader.lua")

local function EntryOf(names, fits)
	for _, name in ipairs(names) do
		local frame = _G[name]
		for _, entry in ipairs(type(frame) == "table" and ns.managed or {}) do
			if entry.frame == frame and not entry.removed and (not fits or fits(entry)) then return entry, name end
		end
	end
end
local function Within(seconds, check)
	local ends = GetTime() + seconds
	return function() return check() or GetTime() > ends end
end
local function Near(a, b)
	return a and b and math.abs(a - b) < 1.5
end
local function FindButton(frame, words)
	for _, child in ipairs({ frame:GetChildren() }) do
		if child.GetText and child:IsVisible() and child:GetText() == words then return child end
		local found = FindButton(child, words)
		if found then return found end
	end
end
local function LogLines(r, label)
	local lines, heading, text, _, w = ns.ChangeLog()
	if not lines then return r:Log(label .. ": no log") end
	r:Log(("%s: %s: %s (%d lines, %d skipped)"):format(label, heading, text, #lines, w.skipped))
	for i = 1, math.min(#lines, 25) do r:Log(("%s:   %s: %s"):format(label, lines[i].who, lines[i].text)) end
end
-- The log's controls: none over another, none cut off or out of the panel.
local function Clear(r, panel)
	for label, control in pairs({ pause = panel.pause, clear = panel.clear, copy = panel.copy, top = panel.verdict,
		list = panel.scroll, all = panel.showAll, problems = panel.showProblems, filter = panel.filter }) do
		local hits = r:Overlaps(control, panel)
		r:Verdict(#hits == 0, label .. " covers nothing: " .. (hits[1] or "clear"))
	end
	local big, small = panel.verdict.big, panel.verdict.small
	-- (Cut off with "...", it still "fits": qad31's shot. IsTruncated says.)
	r:Verdict(big:GetRight() <= panel:GetRight() - 14 and big:GetBottom() >= small:GetTop() - 3 and not big:IsTruncated(),
		("the big words fit: %s, %.0f wide of %.0f"):format(big:GetText(), big:GetRight() - big:GetLeft(), panel:GetWidth() - 32))
end
-- The row's mark: the stand-in, and whoever had a call refused on it earlier this session (whytest's pretend
-- ones on the Player frame made it 2, rightly: q1b10).
local function Marked(r, entry)
	local key, others, seen = ns.why.RowKey(entry), 0, {}
	for _, record in ipairs(ns.BlockedForTest()) do
		if record.key == key and record.who ~= STANDIN and not seen[record.who] then
			seen[record.who], others = true, others + 1
		end
	end
	local marks = ns.ChangeMarks()[key]
	r:Verdict(marks == 1 + others, ("its row marked %s: the stand-in and %d refused earlier"):format(tostring(marks), others))
end
local ticker
local current -- (the run waiting for Ctrl+C, for the report's keys)
-- (Whose call each change really was: a stack of each kind, for a name read wrong.)
local function SampleStack(r, frame)
	local seen = false
	hooksecurefunc(frame, "SetAlpha", function()
		if seen or not ticker then return end
		seen = true
		r:Log("a stack as the game writes it: " .. ns.Stack(1, 8, 0):gsub("\n", " | "))
	end)
end
local function CineOn()
	if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
end

local function Clean()
	if ticker then ticker:Cancel() end
	ticker, ns.clashOff, current = nil, nil, nil
	ns.HideChanges()
	ns.HideWhyReport()
	if _G.CinematicWhyWindow then _G.CinematicWhyWindow:Hide() end
	return "the stand-in stopped, the windows shut"
end

ns.TestKit.Define({
	name = "whychanges",
	key = "whyChangesTest",
	title = "Who changes it log",
	about = "the log docked to the Why window, a stand-in addon named, the hooks clean on an action bar in a fight",
	gamepad = false,
	cineMode = true,
	settings = { "handleFrames" },
	files = { "UI/WhyChanges.lua", "UI/WhyPanel.lua", "UI/Why.lua" },
	putBack = Clean,
	steps = {
		{ key = "dock", title = "docked to the Why window, as tall", handsOff = true, run = function(r)
			r:Set("handleFrames", true)
			CineOn()
			r:Sleep(1)
			local entry, name = EntryOf(BARS)
			if not entry then return r:Fail("no action bar with a row") end
			ns.WhyChangesFor(entry)
			r:Sleep(0.6)
			local _, _, _, panel, w = ns.ChangeLog()
			local window = _G.CinematicWhyWindow
			if not (panel and panel:IsShown() and window and window:IsShown()) then
				return r:Fail("the window or the log isn't up")
			end
			r:Log(("on %s: window %.0f-%.0f, %.0f to %.0f; log %.0f-%.0f, %.0f to %.0f"):format(name, window:GetLeft(),
				window:GetRight(), window:GetBottom(), window:GetTop(), panel:GetLeft(), panel:GetRight(),
				panel:GetBottom(), panel:GetTop()))
			r:Verdict(Near(panel:GetTop(), window:GetTop()) and Near(panel:GetBottom(), window:GetBottom()),
				"the log's top and bottom level with the window's")
			r:Verdict(panel:GetLeft() >= window:GetRight() or panel:GetRight() <= window:GetLeft(),
				"beside it, not over it")
			r:Verdict(panel:GetLeft() >= -1 and panel:GetRight() <= UIParent:GetWidth() + 1, "on the screen")
			r:Verdict(w and w.frames[entry.frame] ~= nil, "recording " .. name)
			Clear(r, panel)
			r:Verdict(panel.title:GetText():find(ns.L["Log"], 1, true) == 1, "its title: " .. panel.title:GetText())
			local openedAt = FindButton(window, ns.L["Log"] .. " >")
			local scroll = openedAt
			while scroll and scroll:GetObjectType() ~= "ScrollFrame" do scroll = scroll:GetParent() end
			r:Verdict(scroll and scroll:GetVerticalScroll() > 0,
				("the list scrolled down to the row (%.0f): see the shot"):format(scroll and scroll:GetVerticalScroll() or 0))
			r:Shot("docked, at the action bar's row", { behind = { window, panel } })
			-- (A long row's buttons may be under the fold: scrolled into sight to be judged.)
			if scroll and openedAt:GetBottom() < scroll:GetBottom() then
				scroll:SetVerticalScroll(scroll:GetVerticalScroll() + scroll:GetBottom() - openedAt:GetBottom() + 4)
				r:Sleep(0.1)
			end
			local button = FindButton(window, ns.L["Log"] .. " >")
			local hits = button and r:Overlaps(button, window) or { "no button on the row" }
			r:Verdict(#hits == 0, "the row's button covers nothing: " .. (hits[1] or "clear"))
			r:Verdict(button and button:GetRight() <= window:GetRight() - 16, "the row's button inside the window")
			r:Shot("the row's buttons in sight", { behind = { window, panel } })
			local left, top, height = panel:GetLeft(), panel:GetTop(), panel:GetHeight()
			window:Hide()
			r:Sleep(0.3)
			r:Verdict(panel:IsShown() and ns.ChangeLog() ~= nil, "the window shut: the log still up and recording")
			r:Verdict(Near(panel:GetLeft(), left) and Near(panel:GetTop(), top) and Near(panel:GetHeight(), height),
				"and where it was, as tall")
		end },
		{ key = "named", title = "a stand-in addon fighting a fade is named", handsOff = true, run = function(r)
			CineOn()
			local entry, name
			r:WaitFor("CineMode fading your frames", { handsOff = true, seconds = 8, check = Within(8, function()
				entry, name = EntryOf(FOUGHT, function(e)
					return e.alpha == 0 and e.applied == 0 and not e.ownAlpha and not ns.FrameYieldedTo(e.frame)
				end)
				return entry ~= nil
			end) })
			if not entry then return r:Fail("CineMode faded none of " .. table.concat(FOUGHT, ", ")) end
			-- (The clash finder off meanwhile: it would hand the frame over and end the fight.)
			ns.clashOff = true
			ns.WhyChangesFor(entry)
			ticker = C_Timer.NewTicker(0.25, function() theirs(entry.frame) end)
			SampleStack(r, entry.frame)
			local started, heading, text = GetTime(), nil, nil
			r:WaitFor("The stand-in fighting over " .. name, { handsOff = true, seconds = 25, check = Within(25, function()
				heading, text = select(2, ns.ChangeLog())
				return heading == ns.L["%s fights over it"]:format(STANDIN)
			end) })
			r:Verdict(heading == ns.L["%s fights over it"]:format(STANDIN) and text:find(STANDIN, 1, true),
				("a fight, named, in %.1f s: %s"):format(GetTime() - started, tostring(text)))
			LogLines(r, "named")
			Marked(r, entry)
			r:Sleep(0.6)
			local panel = select(4, ns.ChangeLog())
			Clear(r, panel)
			r:Shot("a fight named, the row marked", { behind = { _G.CinematicWhyWindow, panel } })
			ticker:Cancel()
			ticker, ns.clashOff = nil, nil
		end },
		{ key = "all", title = "the frame log: every row's frame, the stand-in named on its own frame", handsOff = true,
			run = function(r)
			CineOn()
			r:Sleep(1)
			ns.ShowWhyWindow()
			r:Sleep(0.6)
			local window = _G.CinematicWhyWindow
			local button = window and FindButton(window, ns.L["Log"])
			r:Verdict(button ~= nil, "the Why window has a Log button")
			local hits = button and r:Overlaps(button, window) or { "no button" }
			r:Verdict(#hits == 0, "the button covers nothing: " .. (hits[1] or "clear"))
			r:Verdict(button and button:GetRight() <= window:GetRight() - 16, "and is inside the window")
			if not button then return end
			button:Click()
			r:Sleep(0.6)
			local _, _, _, panel, w = ns.ChangeLog()
			r:Verdict(w and w.all and panel:IsShown(), "the frame log is up, on every row's frame")
			r:Log(("recording %d frames (cap 300)"):format(w and w.nframes or 0))
			r:Verdict(w and w.nframes >= 20 and w.nframes <= 300, "a real number of frames hooked")
			r:Verdict(Near(panel:GetTop(), window:GetTop()) and Near(panel:GetBottom(), window:GetBottom()), "docked, as tall")
			Clear(r, panel)
			-- The fold: CineMode off, then on, fades every frame at once: one line, not
			-- ~170, and the stack budget not used up by Cinematic's own changes.
			if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			r:Sleep(3)
			panel.clear:GetScript("OnClick")(panel.clear)
			_G.Cinematic_ToggleCineMode()
			r:Sleep(3)
			ns.RedrawChanges()
			local foldLines, _, _, _, foldW = ns.ChangeLog()
			local fold
			for _, line in ipairs(foldLines or {}) do
				if line.group and not fold then fold = line end
			end
			r:Log(("switched on: %d lines, %d changes too fast to read, a fold of %s frames"):format(#(foldLines or {}),
				foldW and foldW.skipped or -1, fold and fold.group or "no"))
			r:Verdict(fold and fold.group >= 10, "CineMode's fades of the frames are one line")
			r:Verdict(foldW and foldW.skipped <= 5, ("almost none skipped as too fast (%d; q925b had 1192)"):format(foldW and foldW.skipped or -1))
			-- (The fold's row is found again each time: a newer line above it moves it, and a row
			-- kept from before is another line's: q45c4 and q5de6's "second click doesn't shut it".)
			local function FoldRow()
				for _, row in ipairs(panel.rows) do
					if row:IsShown() and row.line and row.line.group then return row end
				end
			end
			local function FoldNow()
				for _, line in ipairs(ns.ChangeLog() or {}) do
					if line.group then return line end
				end
			end
			local function Click()
				local row = FoldRow()
				if row then row:GetScript("OnClick")(row) end
				return row ~= nil
			end
			if not (fold and FoldRow()) then
				r:Fail("no fold row on screen")
			else
				ns.profileFill = true
				local t0 = debugprofilestop()
				Click()
				r:Log(("cost: the click opening the fold %.2f ms (its names come a few a frame)"):format(debugprofilestop() - t0))
				r:Verdict(FoldNow().open and FoldNow().filled < fold.group, "the click opened it, its names not all read at once")
				r:WaitFor("the fold's first names read", { handsOff = true, seconds = 5,
					check = function() return FoldNow().filled >= 4 end })
				-- Shut while it fills: the fill stops.
				Click()
				local readThen = FoldNow().filled
				r:Verdict(not FoldNow().open and readThen < fold.group,
					("a click shut it mid-fill (%d of %d names read)"):format(readThen, fold.group))
				r:Sleep(0.5)
				r:Verdict(FoldNow().filled == readThen, ("the fill stopped when shut (%d read, then %d)"):format(readThen, FoldNow().filled))
				-- Opened again: it goes on from there, to the end.
				Click()
				local openedAt = GetTime()
				r:WaitFor("the rest of the names read", { handsOff = true, seconds = 10,
					check = function() return FoldNow().filled >= fold.group end })
				local done = FoldNow()
				r:Log(("fill: %d names in %d frames, %.2f s; the worst single frame %.2f ms (worst names read %.2f, worst list drawn %.2f; q6a74: 1.60 worst in 40 frames, q45c4 did it all in one: 38.5 ms)")
					:format(done.group, done.fillFrames or 0, GetTime() - openedAt, done.fillWorst or -1, done.fillRead or -1,
					done.fillDraw or -1))
				r:Verdict(done.filled >= done.group, "every name read")
				ns.profileFill = nil
				-- Where the time goes: each frame's read and draw, the slowest six and the first three,
				-- with the pool growth (rows made) and how far the fill had got.
				local trace = done.fillTrace or {}
				local byTime = {}
				for _, t in ipairs(trace) do byTime[#byTime + 1] = t end
				table.sort(byTime, function(a, b) return a.read + a.draw > b.read + b.draw end)
				local function Show(label, t)
					r:Log(("  %s frame %d: %s%s, %d names (to %d), read %.2f ms, draw %.2f ms, rows %d (+%d)"):format(label, t.frame,
						t.how or "?", t.why and (" (" .. t.why .. ")") or "", t.names, t.upto, t.read, t.draw, t.pool, t.grew))
				end
				-- Fast against full: how many of each, the worst and the mean draw of each, and the reasons.
				local sums, reasons = { fast = { 0, 0, 0 }, full = { 0, 0, 0 } }, {}
				for _, t in ipairs(trace) do
					local s = sums[t.how or "full"]
					s[1], s[2], s[3] = s[1] + 1, s[2] + t.draw, math.max(s[3], t.draw)
					if t.why then reasons[t.why] = (reasons[t.why] or 0) + 1 end
				end
				for _, how in ipairs({ "fast", "full" }) do
					local s = sums[how]
					r:Log(("  %s frames: %d, draw mean %.2f ms, worst %.2f ms"):format(how, s[1], s[1] > 0 and s[2] / s[1] or 0, s[3]))
				end
				for why, n in pairs(reasons) do r:Log(("  not fast: %d frames, %s"):format(n, why)) end
				for i = 1, math.min(6, #byTime) do Show("slow", byTime[i]) end
				for i = 1, math.min(3, #trace) do Show("first", trace[i]) end
				local late, lateN = 0, 0
				for i = #trace - 9, #trace do
					if trace[i] then late, lateN = late + trace[i].draw, lateN + 1 end
				end
				r:Log(("  the last %d frames' draw averaged %.2f ms (rows then %d)"):format(lateN, lateN > 0 and late / lateN or -1,
					trace[#trace] and trace[#trace].pool or -1))
				r:Log(("  %d of %d frames drew only the new rows (qc31a: none did; its draw 0.82 worst, 0.54 late)"):format(done.fillFast or 0,
					done.fillFrames or 0))
				-- (Settled with the user, run 8: the fill's worst frame is 1.2 to 1.4 ms, names read plus the
				-- rows made; q34ae 1.40, q3594 1.40, qc31a 1.17. The limit is 1.5 ms, a guard against it
				-- getting worse; the 25 to 38 ms of opening all at once is what it replaced.)
				r:Verdict((done.fillFast or 0) * 2 >= (done.fillFrames or 0), "at least half the frames drew only the new rows")
				r:Verdict((done.fillWorst or 99) < 1.5, ("no frame took 1.5 ms or more (worst %.2f ms; q34ae 1.40)")
					:format(done.fillWorst or -1))
				r:Sleep(0.4)
				r:Shot("the fold opened to its frames' names", { behind = { window, panel } })
				Click()
				r:Verdict(FoldNow() and not FoldNow().open, "a second click shut it")
			end
			CineOn()
			local entry, name
			r:WaitFor("CineMode fading your frames", { handsOff = true, seconds = 8, check = Within(8, function()
				entry, name = EntryOf(FOUGHT, function(e)
					return e.alpha == 0 and e.applied == 0 and not e.ownAlpha and not ns.FrameYieldedTo(e.frame)
				end)
				return entry ~= nil
			end) })
			if not entry then return r:Fail("CineMode faded none of " .. table.concat(FOUGHT, ", ")) end
			ns.clashOff = true -- (the clash finder off: it would hand the frame over and end the fight)
			ticker = C_Timer.NewTicker(0.25, function() theirs(entry.frame) end)
			local started, heading, text = GetTime(), nil, nil
			r:WaitFor("The stand-in fighting over " .. name .. ", seen in the frame log", { handsOff = true, seconds = 25,
				check = Within(25, function()
					heading, text = select(2, ns.ChangeLog())
					return heading == ns.L["%s fights over 1 frame"]:format(STANDIN)
				end) })
			r:Verdict(heading == ns.L["%s fights over 1 frame"]:format(STANDIN),
				("a fight named in %.1f s: %s / %s"):format(GetTime() - started, tostring(heading), tostring(text)))
			local lines = ns.ChangeLog()
			local named
			for _, line in ipairs(lines) do
				if line.who == STANDIN and line.frame then named = line end
			end
			r:Verdict(named ~= nil, "a line of the stand-in, with its frame's name: " .. tostring(named and named.frame))
			LogLines(r, "all")
			Marked(r, entry)
			ns.RedrawChanges()
			r:Sleep(0.6)
			r:Verdict(panel.badBox:IsShown() and panel.rows[1].line.who == STANDIN, "its line in the red box on top")
			Clear(r, panel)
			r:Shot("the frame log, a fight named on its frame", { behind = { window, panel } })
			panel.showProblems:Click()
			r:Sleep(0.3)
			r:Shot("Problems", { behind = { window, panel } })
			panel.showAll:Click()
			panel.filter:Click()
			panel.picks[1]:Click()
			r:Sleep(0.3)
			r:Verdict(panel.filterBox:IsShown() and panel.rows[1].top >= panel.filterBox.to, "Filter open: the list under it")
			r:Shot("Filter open, Changed by's choices", { behind = { window, panel } })
			panel.filter:Click()
			ticker:Cancel()
			ticker, ns.clashOff = nil, nil
			-- Recent: the Frame fights chip is there, and what the finder noted.
			local ok, rows = pcall(ns.WhyGatherView, "recent", "fight")
			r:Verdict(ok, "Recent lists its Frame fights chip: " .. (ok and (#rows .. " lines") or tostring(rows)))
			-- Cost: the panel's redraw with a full log.
			local t0 = debugprofilestop()
			for _ = 1, 50 do ns.RedrawChanges() end
			r:Log(("cost: the frame log redrawn %.3f ms (4 a second at most)"):format((debugprofilestop() - t0) / 50))
		end },
		{ key = "report", title = "Copy report beside the window, over the log; Ctrl+C says Copied", run = function(r)
			ns.ShowWhyWindow()
			ns.ShowChanges(nil, true, true)
			r:Sleep(0.6)
			local window, log = _G.CinematicWhyWindow, _G.CinematicWhyChanges
			local button = FindButton(window, ns.L["Copy report"])
			if not button then return r:Fail("no Copy report on the window") end
			button:Click()
			r:Sleep(0.6)
			local report = _G.CinematicWhyReport
			if not (report and report:IsShown()) then return r:Fail("no report panel") end
			r:Verdict(Near(report:GetLeft(), log:GetLeft()) and Near(report:GetTop(), log:GetTop())
				and Near(report:GetBottom(), log:GetBottom()), "right where the log is")
			r:Verdict(report:GetFrameLevel() > log:GetFrameLevel(), ("over the log (%d, %d)"):format(report:GetFrameLevel(),
				log:GetFrameLevel()))
			r:Verdict(log:GetAlpha() == 0, "the log under it isn't drawn")
			for label, control in pairs({ top = report.top, short = report.showShort, full = report.showFull, text = report.well }) do
				local hits = r:Overlaps(control, report)
				r:Verdict(#hits == 0, label .. " covers nothing: " .. (hits[1] or "clear"))
			end
			r:Verdict(report.box:HasFocus(), "the text has the keyboard")
			r:Shot("the report as it opens", { behind = { window, report } })
			local t0 = debugprofilestop()
			report.showFull:Click()
			r:Log(("cost: Full, the first time %.1f ms, %d letters"):format(debugprofilestop() - t0, #report.text))
			r:Sleep(0.4)
			r:Shot("the full report", { behind = { window, report } })
			report.showShort:Click()
			-- (The one thing only you can do: a real Ctrl+C.)
			-- (Every key the text got is logged: qad31 waited 40 s and couldn't say if it was pressed. No time limit;
			-- the button says it was pressed and nothing came of it.)
			if not report.keysLogged then
				report.keysLogged = true
				report.box:HookScript("OnKeyDown", function(_, key)
					if current then current:Log(("key %s, Ctrl %s"):format(key, tostring(IsControlKeyDown()))) end
				end)
			end
			current = r
			r:Log("the text has the keyboard as it asks: " .. tostring(report.box:HasFocus()))
			local woke = r:WaitFor("Press Ctrl+C.", { check = function() return report.copied end, buttons = { "I pressed it" } })
			current = nil
			r:Log("woke by: " .. tostring(woke) .. "; the text has the keyboard: " .. tostring(report.box:HasFocus()))
			r:Verdict(report.copied, "Ctrl+C seen: " .. tostring(report.top.big:GetText()))
			r:Sleep(0.5)
			r:Verdict(not report.box:HasFocus(), "and the keyboard is the game's again")
			r:Shot("after Ctrl+C", { behind = { window, report } })
			report.close:Click()
			r:Sleep(0.3)
			r:Verdict(log:IsShown() and not report:IsShown(), "closed: the log is there again")
		end },
		{ key = "fight", title = "an action bar through one short fight: clean hooks",
			proven = "q56a1: blocked +0, errors +0 through a 23 s fight; 4.7 us a caller, the list 0.009 ms", run = function(r)
			CineOn()
			local entry, name = EntryOf(BARS)
			if not entry then return r:Fail("no action bar with a row") end
			ns.WhyChangesFor(entry)
			_G.CinematicWhyWindow:Hide()
			r:WaitFor("Pull one mob and kill it, using your action bar.",
				{ check = function() return UnitAffectingCombat("player") end })
			local started, ended = GetTime(), nil
			r:Prompt("Fighting: counted till " .. AFTER_FIGHT .. " s after it ends", nil, nil, nil, true)
			while GetTime() - started < FIGHT_MAX do
				if UnitAffectingCombat("player") then
					ended = nil
				else
					ended = ended or GetTime()
					if GetTime() - ended >= AFTER_FIGHT then break end
				end
				r:Sleep(0.5)
			end
			local lines, _, _, panel = ns.ChangeLog()
			r:Verdict(lines ~= nil and panel:IsShown(), "the log up and recording through the fight")
			LogLines(r, "fight on " .. name)
			-- (Blocked calls and errors in the step fail it by themselves: the kit's counts.)
			local ours = 0
			for _, line in ipairs(lines or {}) do
				if line.refused and line.who == "Cinematic" then ours = ours + line.count end
			end
			r:Verdict(ours == 0, ("nothing of ours refused on it (%d)"):format(ours))
			local t0 = debugprofilestop()
			for _ = 1, 1000 do ns.ChangeWhoOf(ns.Stack(1, 24, 0)) end
			local stackUs = debugprofilestop() - t0
			t0 = debugprofilestop()
			for _ = 1, 100 do ns.ChangeLog() end
			r:Log(("cost: a change's caller %.1f us, the list made %.3f ms (4 a second at most)"):format(stackUs,
				(debugprofilestop() - t0) / 100))
			r:Shot("after the fight", { behind = panel })
		end },
	},
})
