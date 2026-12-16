-- /cine debug whychanges: the "Who changes it" log beside the Why window
-- (UI/WhyChanges.lua). Dev copy only (CinematicDev.toc). Ledger:
-- Tools/tests/why-changes.md. Steps:
--   1 dock   Inspect's way in: the window at an action bar's row, the log
--            docked to it, as tall; nothing covering anything; the window
--            shut: the log stays where it was, still recording
--   2 named  a stand-in addon (a function made under a made-up addon's path)
--            fights CineMode over a faded frame: named, the verdict a fight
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
local ticker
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
	ticker, ns.clashOff = nil, nil
	ns.HideChanges()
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
			for label, control in pairs({ pause = panel.pause, verdict = panel.verdict, list = panel.scroll,
				hint = panel.hint }) do
				local hits = r:Overlaps(control, panel)
				r:Verdict(#hits == 0, label .. " covers nothing: " .. (hits[1] or "clear"))
			end
			local openedAt = FindButton(window, ns.L["Who changes it"])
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
			local button = FindButton(window, ns.L["Who changes it"])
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
				return heading == ns.L["Fighting over it"]
			end) })
			r:Verdict(heading == ns.L["Fighting over it"] and text:find(STANDIN, 1, true),
				("a fight, named, in %.1f s: %s"):format(GetTime() - started, tostring(text)))
			LogLines(r, "named")
			r:Verdict(ns.ChangeMarks()[ns.why.RowKey(entry)] == 1, "its row marked 1 addon")
			r:Sleep(0.6)
			local panel = select(4, ns.ChangeLog())
			r:Shot("a fight named, the row marked", { behind = { _G.CinematicWhyWindow, panel } })
			ticker:Cancel()
			ticker, ns.clashOff = nil, nil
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
