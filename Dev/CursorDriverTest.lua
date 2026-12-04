-- /cine debug hidedriver: Cursor Hide's driver (its every-frame OnUpdate)
-- runs only when it has work (2026-12-03; fix card
-- Tools/audits/2026-12-03-cursor-hide-driver-gate.md; offline
-- Tools/offline/cursorhidedrivermatrix.lua). Nothing for you to do: it sets
-- the page on (its warning accepted), Replace cursor icon off, Always off,
-- and its Show in row's rule to "never" or "always", turns CineMode on and
-- off itself, and times how soon the driver starts and stops. Steps:
--   1 out       page on, out of CineMode: stopped (it ran before) (PASS/FAIL)
--   2 cine      CineMode on, rule never: stopped (PASS/FAIL)
--   3 on        rule always, as the page sets it (a settings bump): started
--               within a second (PASS/FAIL, how long logged)
--   4 off       rule never, the same: stopped within a second (PASS/FAIL)
--   5 quiet     rule always with no bump (a row's answer changing by
--               itself): started within 1.5 s, by the frames' watch (PASS/FAIL)
--   6 leave     CineMode off: stopped within a second (PASS/FAIL)
--   7 replace   Replace cursor icon on, out of CineMode: started at once;
--               off again: stopped (PASS/FAIL)
-- Each step logs /cine debug cursor's driver line. Into
-- CinematicDB.cursorDriverTestLog. Your settings, the row's rule, the
-- warning's answer and CineMode put back at the end. Dev copy only.
local _, ns = ...

local ROW = "cursor:hide"

local function DriverLine(r, label)
	r:Log(("%s: driver %s, CineMode %s, rule %q, watcher told %s"):format(label,
		ns.CursorHideDriverOn() and "running" or "stopped", tostring(ns.lastCinematic),
		tostring(ns.db.frameRules and ns.db.frameRules[ROW] or "<default>"), tostring(ns.RowWatcherOn(ROW))))
end
-- Seconds till the driver is on (or off), up to limit; nil if never.
local function TimeTill(r, on, limit)
	local start = GetTime()
	while GetTime() - start <= limit do
		if ns.CursorHideDriverOn() == on then return GetTime() - start end
		r:Sleep(0.05)
	end
end
local function SetRule(text, bump)
	ns.db.frameRules = ns.db.frameRules or {}
	ns.db.frameRules[ROW] = text
	if bump then ns.BumpSettings() end
end
local function CineOn(r, on)
	r.cineAllowed = on or nil
	if ns.IsCineModeOn() ~= on and Cinematic_ToggleCineMode then
		if on then r:Keep("cineTurnedOn", true) end
		Cinematic_ToggleCineMode()
	end
end

ns.TestKit.Define({
	name = "hidedriver",
	key = "cursorDriverTest",
	title = "Cursor Hide driver",
	about = "Cursor Hide's every-frame driver runs only in CineMode with its row on (or Replace): nothing to do",
	needs = "Out of a fight, anywhere",
	gamepad = false,
	settings = { "mouseover", "cursorHide", "cursorReplaceIcon", "cursorHideAlways" },
	files = { "UI/CursorHide.lua", "Core.lua" },
	context = function()
		return ("Cursor Hide %s, Replace %s, Always %s, accepted %s, row rule %q"):format(tostring(ns.db.cursorHide),
			tostring(ns.db.cursorReplaceIcon), tostring(ns.db.cursorHideAlways),
			tostring(CinematicDB.cursorHideAccepted), tostring(ns.db.frameRules and ns.db.frameRules[ROW] or "<default>"))
	end,
	setup = function(r)
		r:Keep("accepted", CinematicDB.cursorHideAccepted == true)
		ns.db.frameRules = ns.db.frameRules or {}
		local was = ns.db.frameRules[ROW]
		r:Keep("ruleWas", was == nil and "<none>" or was)
		r:Keep("ruleKept", true)
		r:Set("mouseover", true)
		r:Set("cursorHide", true)
		r:Set("cursorReplaceIcon", false)
		r:Set("cursorHideAlways", false)
		CinematicDB.cursorHideAccepted = true
		SetRule("never", true)
		ns.ApplyCursorHide()
	end,
	putBack = function(extra)
		local said = {}
		if extra.ruleKept then
			ns.db.frameRules = ns.db.frameRules or {}
			ns.db.frameRules[ROW] = extra.ruleWas ~= "<none>" and extra.ruleWas or nil
			said[#said + 1] = "the row's rule back to " .. tostring(extra.ruleWas)
		end
		if extra.accepted ~= nil then CinematicDB.cursorHideAccepted = extra.accepted == true or nil end
		if extra.cineTurnedOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then
			pcall(Cinematic_ToggleCineMode)
			said[#said + 1] = "CineMode off again"
		end
		if ns.BumpSettings then ns.BumpSettings() end
		if ns.ApplyCursorHide then ns.ApplyCursorHide() end
		said[#said + 1] = "the warning's answer as it was, the cursor applied"
		return table.concat(said, "; ")
	end,
	steps = {
		{ key = "out", title = "page on, out of CineMode: stopped", seconds = 2, run = function(r)
			CineOn(r, false)
			r:Sleep(1.5)
			DriverLine(r, "out of CineMode")
			r:Verdict(not ns.CursorHideDriverOn(), "the driver doesn't run out of CineMode (it ran every frame before)")
		end },
		{ key = "cine", title = "CineMode on, rule never: stopped", seconds = 3, run = function(r)
			CineOn(r, true)
			r:Sleep(2)
			DriverLine(r, "CineMode, rule never")
			r:Verdict(ns.IsCineModeOn() and not ns.CursorHideDriverOn(), "in CineMode with its row off: stopped")
		end },
		{ key = "on", title = "rule always (settings bump): started", seconds = 2, run = function(r)
			CineOn(r, true)
			SetRule("always", true)
			local took = TimeTill(r, true, 1.5)
			DriverLine(r, "rule always")
			r:Verdict(took ~= nil and took <= 1, ("started after %s s (1 at most)"):format(took and ("%.2f"):format(took) or "never"))
		end },
		{ key = "off", title = "rule never (settings bump): stopped", seconds = 2, run = function(r)
			CineOn(r, true)
			SetRule("never", true)
			local took = TimeTill(r, false, 1.5)
			DriverLine(r, "rule never")
			r:Verdict(took ~= nil and took <= 1, ("stopped after %s s (1 at most)"):format(took and ("%.2f"):format(took) or "never"))
		end },
		{ key = "quiet", title = "rule always, no bump: started by the frames' watch", seconds = 3, run = function(r)
			CineOn(r, true)
			SetRule("always", false)
			local took = TimeTill(r, true, 2.5)
			DriverLine(r, "rule always, no bump")
			r:Verdict(took ~= nil and took <= 1.5, ("started after %s s (1.5 at most)"):format(took and ("%.2f"):format(took) or "never"))
		end },
		{ key = "leave", title = "CineMode off: stopped", seconds = 2, run = function(r)
			CineOn(r, false)
			local took = TimeTill(r, false, 1.5)
			DriverLine(r, "CineMode off")
			r:Verdict(took ~= nil and took <= 1, ("stopped after %s s (1 at most)"):format(took and ("%.2f"):format(took) or "never"))
		end },
		{ key = "replace", title = "Replace cursor icon on out of CineMode: started; off: stopped", seconds = 2, run = function(r)
			CineOn(r, false)
			r:Set("cursorReplaceIcon", true)
			ns.ApplyCursorHide() -- (as its tick does)
			local on = ns.CursorHideDriverOn()
			DriverLine(r, "Replace on")
			r:Set("cursorReplaceIcon", false)
			ns.ApplyCursorHide()
			local off = not ns.CursorHideDriverOn()
			DriverLine(r, "Replace off")
			r:Verdict(on, "Replace on: started at once (it works out of CineMode)")
			r:Verdict(off, "Replace off: stopped at once")
		end },
	},
})
