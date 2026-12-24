-- /cine debug gametimers: the game's Stopwatch and Countdown rows on the Timers page
-- (Frames.lua rows stopwatch and countdown, GameTimers.lua). Nothing to do: it opens the
-- stopwatch itself (Stopwatch_Toggle, what /stopwatch and the clock's check box call) and starts
-- a countdown number through the game's own timer event. CineMode on (the rows are CineMode's).
--   1 rows        both rows exist, ticked Always to start with, the word "stopwatch" compiles
--   2 always      Always ticked: the stopwatch stays up in CineMode (alpha 1)
--   3 fade        Always unticked: it fades (alpha 0), a shot
--   4 reveal      faded, opened: up for about 4 s, then faded again; with the setting off, not
--   5 running     the rule "stopwatch" on the row: faded stopped, up counting, faded paused
--   6 countdown   the number's holder: up with Always, faded without, the timer stopped after
--   7 menu        the Timers page: the Show the stopwatch box is there, clear of the rest, its click
--                 changes the setting, a shot
-- All settings set for the run are put back at the end (the kit's undo). Into
-- CinematicDB.gameTimersTestLog. Dev copy only.
local _, ns = ...

local FADED = 0.05
local function Alpha(frame) return frame and frame:GetEffectiveAlpha() or nil end

-- (cineShow is a table: a copy with the row set, so the kit's undo has the old one whole.)
local function SetAlways(r, key, on)
	local copy = {}
	for k, v in pairs(ns.db.cineShow or {}) do copy[k] = v end
	copy[key] = on
	r:Set("cineShow", copy)
end
local function SetRule(r, key, text)
	local copy = {}
	for k, v in pairs(ns.db.frameRules or {}) do copy[k] = v end
	copy[key] = text
	r:Set("frameRules", copy)
end

-- The control with this text under root (a check box's label is a text of its own).
local function FindText(root, text, depth)
	depth = depth or 0
	if depth > 12 or not root then return nil end
	for _, region in ipairs({ root:GetRegions() }) do
		if region.GetText and region:GetText() == text then return root end
	end
	if root.Text and root.Text.GetText and root.Text:GetText() == text then return root end
	for _, child in ipairs({ root:GetChildren() }) do
		local found = FindText(child, text, depth + 1)
		if found then return found end
	end
end

local opened
local function OpenStopwatch(r)
	if not _G.StopwatchFrame and _G.TimeManager_LoadUI then _G.TimeManager_LoadUI() end
	local till = GetTime() + 5
	while not _G.StopwatchFrame and GetTime() < till do r:Sleep(0.25) end
	if _G.StopwatchFrame then ns.GameTimersFind() end -- (the frames scan would; now)
	return _G.StopwatchFrame
end

ns.TestKit.Define({
	name = "gametimers",
	key = "gameTimersTest",
	title = "Stopwatch and Countdown rows",
	about = "the Timers page's Stopwatch and Countdown rows: Always, fade, reveal on /stopwatch, the running rule",
	cineMode = true,
	files = { "GameTimers.lua", "Frames.lua" },
	settings = { "cineShow", "frameRules", "stopwatchReveal", "stopwatchKeepRunning" },
	context = function() return "game timers: nothing to set up" end,
	putBack = function()
		if _G.Stopwatch_Clear then _G.Stopwatch_Clear() end
		if opened and _G.StopwatchFrame then _G.StopwatchFrame:Hide() end
		opened = nil
	end,
	steps = {
		{ key = "rows", title = "the rows and the word", run = function(r)
			local rows = {}
			for _, row in ipairs(ns.COMBAT_SHOW) do rows[row.key] = row end
			r:Verdict(rows.stopwatch ~= nil and rows.countdown ~= nil, "both rows are in the list")
			r:Verdict(ns.IsCineShowOn("stopwatch") and ns.IsCineShowOn("countdown"),
				"both ticked Always to start with (stopwatch " .. tostring(ns.IsCineShowOn("stopwatch"))
				.. ", countdown " .. tostring(ns.IsCineShowOn("countdown")) .. ")")
			local test, err = ns.CompileRule("stopwatch")
			r:Verdict(type(test) == "function", "the word \"stopwatch\" compiles " .. tostring(err))
			r:Verdict(ns.db.stopwatchReveal == true, "the reveal setting starts on")
		end },
		{ key = "always", title = "Always ticked: stays up", run = function(r)
			if not ns.TestSteps.Cine(r, true) then return end
			local frame = OpenStopwatch(r)
			if not frame then r:Skip("the stopwatch's window never came (Blizzard_TimeManager)") return end
			opened = not frame:IsShown() or opened
			SetAlways(r, "stopwatch", true)
			frame:Show()
			r:Sleep(5) -- (past the reveal: Always alone keeps it up)
			r:Verdict(Alpha(frame) > 0.95, "Always ticked, CineMode on: up (alpha " .. ("%.2f"):format(Alpha(frame)) .. ")")
		end },
		{ key = "fade", title = "Always unticked: fades", run = function(r)
			local frame = _G.StopwatchFrame
			if not frame then r:Skip("no stopwatch window") return end
			SetAlways(r, "stopwatch", false)
			local faded = r:WaitStable(function() return Alpha(frame) < FADED end, 1, 10)
			r:Verdict(faded, "Always unticked: faded (alpha " .. ("%.2f"):format(Alpha(frame)) .. ")")
			r:Shot("stopwatch faded in CineMode (nothing at the right under the minimap)", { behind = frame })
		end },
		{ key = "reveal", title = "opened while faded: up a few seconds", run = function(r)
			local frame = _G.StopwatchFrame
			if not frame then r:Skip("no stopwatch window") return end
			SetAlways(r, "stopwatch", false)
			r:Set("stopwatchReveal", true)
			frame:Hide()
			r:Sleep(1)
			_G.Stopwatch_Toggle() -- (what /stopwatch does with no words)
			-- (A reading every 0.25 s for 10 s, run 5: it fades in over 1.25 s, holds, fades out over 1.25 s, gone by 8.5 s: when it comes up and when it goes, not one look.)
			local line, upAt, goneAt = {}, nil, nil
			local t0 = GetTime() -- (the real clock: the shot below holds the loop for a second or two)
			for i = 1, 48 do
				local a = Alpha(frame) or 0
				line[#line + 1] = ("%.1f"):format(a)
				if not upAt and a > 0.95 then upAt = GetTime() - t0 end
				if upAt and not goneAt and a < FADED then goneAt = GetTime() - t0 end
				if i == 12 then r:Shot("stopwatch revealed by /stopwatch (2 s after opening)", { behind = frame }) end
				r:Sleep(0.25)
			end
			r:Log("reveal alpha every 0.25 s from opening: " .. table.concat(line, " "))
			r:Verdict(upAt ~= nil and upAt <= 2.5, "opened with the row faded: up after " .. ("%.2f"):format(upAt or -1) .. " s (its fade-in is 1.25 s, wanted within 2.5)")
			local gone = goneAt ~= nil and goneAt <= 9.5
			r:Log("reveal: up at " .. tostring(upAt) .. " s, gone at " .. tostring(goneAt) .. " s")
			r:Verdict(gone, "and faded again after its few seconds (alpha " .. ("%.2f"):format(Alpha(frame)) .. ")")
			-- Setting off: opened, it stays faded.
			r:Set("stopwatchReveal", false)
			frame:Hide()
			r:Sleep(1)
			_G.Stopwatch_Toggle()
			r:Sleep(2)
			r:Verdict(Alpha(frame) < FADED, "reveal setting off: opened, stays faded (alpha " .. ("%.2f"):format(Alpha(frame)) .. ")")
			r:Set("stopwatchReveal", true)
		end },
		{ key = "running", title = "the rule \"stopwatch\": up only while counting", run = function(r)
			local frame = _G.StopwatchFrame
			if not frame then r:Skip("no stopwatch window") return end
			SetAlways(r, "stopwatch", true) -- (the rule beats the tick)
			SetRule(r, "stopwatch", "stopwatch")
			_G.Stopwatch_Clear()
			if not frame:IsShown() then frame:Show() end
			r:Sleep(5) -- (past the reveal)
			local faded = r:WaitStable(function() return Alpha(frame) < FADED end, 1, 10)
			r:Verdict(faded, "rule \"stopwatch\", stopped: faded (alpha " .. ("%.2f"):format(Alpha(frame)) .. ")")
			_G.Stopwatch_Play()
			local up = r:WaitStable(function() return Alpha(frame) > 0.95 end, 0.5, 6)
			r:Verdict(up, "counting: up (alpha " .. ("%.2f"):format(Alpha(frame)) .. ")")
			r:Shot("stopwatch up while counting, under the rule \"stopwatch\"", { behind = frame })
			_G.Stopwatch_Pause()
			local down = r:WaitStable(function() return Alpha(frame) < FADED end, 1, 10)
			r:Verdict(down, "paused: faded again (alpha " .. ("%.2f"):format(Alpha(frame)) .. ")")
			_G.Stopwatch_Clear()
			SetRule(r, "stopwatch", "")
		end },
		{ key = "keep", title = "counting while faded: kept up, then lets go", run = function(r)
			local frame = _G.StopwatchFrame
			if not frame then r:Skip("no stopwatch window") return end
			SetAlways(r, "stopwatch", false)
			SetRule(r, "stopwatch", "")
			r:Set("stopwatchReveal", false) -- (so the reveal isn't what holds it)
			r:Set("stopwatchKeepRunning", true)
			_G.Stopwatch_Clear()
			if not frame:IsShown() then frame:Show() end
			local faded = r:WaitStable(function() return Alpha(frame) < FADED end, 1, 10)
			r:Verdict(faded, "stopped, row faded: faded (alpha " .. ("%.2f"):format(Alpha(frame)) .. ")")
			-- (Run qd38e: up only after ~6 s, the hooks weren't on yet. Timed on the real clock now.)
			local t0 = GetTime()
			_G.Stopwatch_Play()
			local upAt, line = nil, {}
			while GetTime() - t0 < 8 do
				local a = Alpha(frame) or 0
				line[#line + 1] = ("%.2f"):format(a)
				if not upAt and a > 0.95 then upAt = GetTime() - t0 end
				r:Sleep(0.25)
			end
			r:Log("keep: alpha every 0.25 s after Play: " .. table.concat(line, " "))
			-- (Run qbc6c: up after 3.29 s with the hooks on at once, the fade-in being 1.25 s; wanted within 5.)
			r:Verdict(upAt ~= nil and upAt <= 5, "counting: up after " .. ("%.2f"):format(upAt or -1) .. " s (run qbc6c: 3.29; wanted within 5)")
			r:Sleep(8) -- (well past the 4 s reveal; it is off anyway)
			r:Verdict(Alpha(frame) > 0.95, "still up 8 s later (alpha " .. ("%.2f"):format(Alpha(frame)) .. ")")
			r:Shot("stopwatch kept up while counting, its row faded", { behind = frame })
			_G.Stopwatch_Pause()
			local down = r:WaitStable(function() return Alpha(frame) < FADED end, 1, 10)
			r:Verdict(down, "paused: faded again (alpha " .. ("%.2f"):format(Alpha(frame)) .. ")")
			-- Setting off: counting, it fades.
			r:Set("stopwatchKeepRunning", false)
			_G.Stopwatch_Play()
			local still = r:WaitStable(function() return Alpha(frame) < FADED end, 1, 10)
			r:Verdict(still, "setting off, counting: faded (alpha " .. ("%.2f"):format(Alpha(frame)) .. ")")
			_G.Stopwatch_Pause()
			_G.Stopwatch_Clear()
			r:Set("stopwatchKeepRunning", true)
			r:Set("stopwatchReveal", true)
		end },
		{ key = "countdown", title = "the countdown numbers' holder", run = function(r)
			local holder = _G.TimerTracker
			if not holder then r:Skip("no TimerTracker on this client") return end
			SetAlways(r, "countdown", true)
			_G.TimerTracker_OnEvent(holder, "START_TIMER", 1, 12, 12)
			r:Sleep(2)
			r:Verdict(Alpha(holder) > 0.95, "Always ticked: the numbers are up (alpha " .. ("%.2f"):format(Alpha(holder)) .. ")")
			r:Shot("countdown numbers, Always ticked")
			SetAlways(r, "countdown", false)
			local faded = r:WaitStable(function() return Alpha(holder) < FADED end, 1, 10)
			r:Verdict(faded, "Always unticked: faded (alpha " .. ("%.2f"):format(Alpha(holder)) .. ")")
			r:Shot("countdown numbers, Always unticked (nothing in the middle)")
			_G.TimerTracker_OnEvent(holder, "STOP_TIMER_OF_TYPE", 1)
			SetAlways(r, "countdown", true)
		end },
		{ key = "menu", title = "the Timers page's box", run = function(r)
			local label = ns.L["Show the stopwatch when it opens"]
			local opened
			for _, page in ipairs({ "Timers", "HUD:combat" }) do
				local ok = pcall(ns.OpenOptionsAt, page)
				r:Sleep(1)
				if ok and SettingsPanel and SettingsPanel:IsShown() and FindText(SettingsPanel, label) then opened = page break end
			end
			if not opened then
				r:Verdict(false, "the Timers page never showed the box (tried Timers and HUD:combat)")
				pcall(HideUIPanel, SettingsPanel)
				return
			end
			local box = FindText(SettingsPanel, label)
			r:Verdict(box:IsVisible(), "the box is on the page (" .. opened .. ")")
			local hits = r:Overlaps(box, SettingsPanel)
			r:Verdict(#hits == 0, "nothing under it: " .. (#hits == 0 and "clear" or table.concat(hits, ", ")))
			r:Shot("Timers page, stopwatch box", { behind = SettingsPanel })
			-- (Its click: the box itself, not a call.)
			r:Set("stopwatchReveal", true)
			local was = ns.db.stopwatchReveal
			if box.Click then box:Click() end
			r:Sleep(0.5)
			r:Verdict(ns.db.stopwatchReveal == not was, "a click on it flips the setting (" .. tostring(was) .. " to " .. tostring(ns.db.stopwatchReveal) .. ")")
			r:Set("stopwatchReveal", true)
			-- (The second box: keep it up while it counts, 2026-12-24.)
			local keepLabel = ns.L["Keep the stopwatch up while it runs"]
			local keepBox = FindText(SettingsPanel, keepLabel)
			r:Verdict(keepBox ~= nil and keepBox:IsVisible(), "the 'keep it up while it runs' box is on the page")
			if keepBox then
				local hits2 = r:Overlaps(keepBox, SettingsPanel)
				r:Verdict(#hits2 == 0, "nothing under it: " .. (#hits2 == 0 and "clear" or table.concat(hits2, ", ")))
				r:Set("stopwatchKeepRunning", true)
				r:Shot("Timers page, both boxes", { behind = SettingsPanel })
				keepBox:Click()
				r:Sleep(0.5)
				r:Verdict(ns.db.stopwatchKeepRunning == false, "its click turns it off: " .. tostring(ns.db.stopwatchKeepRunning))
				keepBox:Click()
				r:Sleep(0.5)
				r:Verdict(ns.db.stopwatchKeepRunning == true, "a second click turns it on: " .. tostring(ns.db.stopwatchKeepRunning))
			end
			-- (Not on the Show tab's table any more: its own Show Advanced tab, 2026-12-24.)
			pcall(ns.OpenOptionsAt, "HUD:combat")
			r:Sleep(1)
			r:Verdict(FindText(SettingsPanel, label) == nil or not FindText(SettingsPanel, label):IsVisible(),
				"the Show tab (HUD:combat) does not carry the box")
			pcall(HideUIPanel, SettingsPanel)
		end },
	},
})
