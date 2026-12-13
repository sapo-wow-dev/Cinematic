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

-- /cine debug freelook: the probe for turning the camera with no button held
-- (a player's wish, 2026-12-12: a third person mode for Shoulder Cam; ledger
-- Tools/tests/free-look.md). Nothing of Cinematic does this yet: it only asks
-- what the game does. Steps:
--   1 look    out of a fight: MouselookStart stays on by itself, whether our
--             cameras take it for you holding the camera (read, not judged),
--             a mouse button given another job meanwhile (BUTTON3) and taken
--             back, the pointer's place before and after (PASS/FAIL)
--   2 edges   CineMode on, the Vignette row's rule "mouselook": wanted while
--             turning, not after (PASS/FAIL, a shot of each)
--   3 fight   you hit any mob, then click right and left once each: started
--             in the fight, and what each click does to the turning (clicks
--             read, the rest PASS/FAIL). The button's job isn't touched in a
--             fight: blocked there, though the call says ok (run q3ca7, rule
--             forever.mouselook.override-binding-fight)
-- A look left on hides the pointer, so each wait on you in it ends by itself
-- after 20 s. Into CinematicDB.freeLookTestLog. Dev copy only.
local EDGES = "effect:vignette"
local KEY = "BUTTON3"
local watcher, seen

local function StopLook()
	-- (Set out of a fight only, and taken back in the same breath: in a fight
	-- the game blocks this, errors/known.lua freelook-probe-fight-binding.)
	if _G.SetMouselookOverrideBinding and not InCombatLockdown() then
		pcall(_G.SetMouselookOverrideBinding, KEY, nil)
	end
	if IsMouselooking() then pcall(MouselookStop) end
	if watcher then watcher:UnregisterAllEvents() end
end
-- The seconds it stayed on by itself, up to limit.
local function StaysOn(r, limit)
	local start = GetTime()
	while GetTime() - start < limit do
		r:Sleep(0.1)
		if not IsMouselooking() then return GetTime() - start end
	end
	return limit
end
-- A mouse button's job while turning, changed and taken back.
local function ButtonJob(r, where)
	local ok = r:Probe("SetMouselookOverrideBinding set, " .. where, _G.SetMouselookOverrideBinding, KEY, "TOGGLEAUTORUN")
	local cleared = r:Probe("SetMouselookOverrideBinding cleared, " .. where, _G.SetMouselookOverrideBinding, KEY, nil)
	r:Verdict(ok and cleared, "a mouse button's job while turning set and taken back " .. where)
end
-- What comes while you click: each event, the looking and the target with it.
local function Watch(r)
	seen = { down = {}, up = {} }
	watcher = watcher or CreateFrame("Frame")
	for _, event in ipairs({ "GLOBAL_MOUSE_DOWN", "GLOBAL_MOUSE_UP", "PLAYER_STARTED_LOOKING", "PLAYER_STOPPED_LOOKING",
		"PLAYER_STARTED_TURNING", "PLAYER_STOPPED_TURNING", "PLAYER_TARGET_CHANGED" }) do
		pcall(watcher.RegisterEvent, watcher, event)
	end
	watcher:SetScript("OnEvent", function(_, event, button)
		if event == "GLOBAL_MOUSE_DOWN" then seen.down[button] = GetTime() end
		if event == "GLOBAL_MOUSE_UP" then seen.up[button] = GetTime() end
		r:Log(("  %.2f %s %s: looking %s, a target %s"):format(GetTime(), event, tostring(button or ""),
			tostring(IsMouselooking()), tostring(UnitExists("target"))))
	end)
end
local function ClickDoes(r, button, words)
	if not IsMouselooking() then _G.MouselookStart() end
	r:Sleep(0.3)
	seen.down[button], seen.up[button] = nil, nil
	local start = GetTime()
	local got = r:WaitFor(words, { check = function()
		return seen.up[button] and "clicked" or GetTime() - start > 20 and "no click in 20 s"
	end })
	local atOnce = IsMouselooking()
	r:Sleep(0.5)
	r:Log(("%s: %s, turning right after %s, half a second on %s, in a fight %s"):format(button, tostring(got),
		tostring(atOnce), tostring(IsMouselooking()), tostring(InCombatLockdown())))
	if got ~= "clicked" then
		r:Skip(button .. ": no click seen in 20 s")
	else
		r:Pass(("%s read: the turning %s"):format(button, IsMouselooking() and "goes on after it" or "ends with it"))
	end
end

ns.TestKit.Define({
	name = "freelook",
	key = "freeLookTest",
	title = "Turning with no button held",
	about = "what the game does with the camera turned by the mouse alone: out of a fight, in one, and with clicks",
	needs = "Out of a fight, next to a mob you can hit (a training dummy does)",
	gamepad = false,
	settings = { "vignette", "vignetteAlways", "vignetteStrength", "visualEffects", "screenEffectsPage" },
	cvars = { "CursorFreelookCentering", "CursorStickyCentering", "cameraYawMoveSpeed", "test_cameraOverShoulder" },
	files = { "Dev/CursorDriverTest.lua", "Camera/Camera.lua", "Atmosphere/Tint.lua" },
	context = function()
		return ("Shoulder Cam %s, paused by %s, combatmode %s"):format(tostring(ns.Setting("shoulderCam")),
			tostring(ns.ShoulderPauseReason and ns.ShoulderPauseReason()), tostring(ns.AddonUp and ns.AddonUp("CombatMode")))
	end,
	setup = function(r)
		ns.db.frameRules = ns.db.frameRules or {}
		local was = ns.db.frameRules[EDGES]
		r:Keep("ruleWas", was == nil and "<none>" or was)
	end,
	putBack = function(extra)
		StopLook()
		if extra.ruleWas ~= nil then
			ns.db.frameRules = ns.db.frameRules or {}
			ns.db.frameRules[EDGES] = extra.ruleWas ~= "<none>" and extra.ruleWas or nil
		end
		if extra.cineTurnedOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
		if ns.BumpSettings then ns.BumpSettings() end
		return "turning stopped, the button's job and the Vignette row's rule as they were"
	end,
	steps = {
		{ key = "look", title = "turning by the mouse alone, out of a fight", seconds = 4,
			proven = "q3ca7, 2026-12-12: stays on, the button's job set and taken back, the pointer back where it was", run = function(r)
			local x, y = GetCursorPosition()
			r:Log(("before: looking %s, ours takes it for you %s"):format(tostring(IsMouselooking()),
				tostring(ns.IsMouseOnCamera())))
			r:Probe("MouselookStart", _G.MouselookStart)
			local stayed = StaysOn(r, 2)
			r:Verdict(stayed >= 2, ("stayed on %.1f s with no button held (2 wanted)"):format(stayed))
			r:Log(("turning: our cameras take it for you holding the camera %s"):format(tostring(ns.IsMouseOnCamera())))
			ButtonJob(r, "out of a fight")
			StopLook()
			r:Sleep(0.3)
			local x2, y2 = GetCursorPosition()
			r:Verdict(not IsMouselooking(), "MouselookStop ends it")
			r:Log(("pointer before %.0f, %.0f, after %.0f, %.0f"):format(x, y, x2, y2))
		end },
		{ key = "edges", title = "the Vignette row's rule mouselook", seconds = 12,
			proven = "q3ca7, 2026-12-12: dark edges within 0.5 s of turning, gone within 0.5 s after (both shots)", run = function(r)
			r:Set("visualEffects", true)
			r:Set("screenEffectsPage", true)
			r:Set("vignette", true)
			r:Set("vignetteAlways", false)
			r:Set("vignetteStrength", 0.5)
			ns.db.frameRules[EDGES] = "mouselook"
			ns.BumpSettings()
			CineOn(r, true)
			r:Sleep(2)
			r:Verdict(not ns.effectWanted.vignette, "not turning: no dark edges")
			r:Shot("not turning")
			_G.MouselookStart()
			local start, took = GetTime(), nil
			while GetTime() - start < 4 and not took do
				r:Sleep(0.1)
				if ns.effectWanted.vignette then took = GetTime() - start end
			end
			r:Verdict(took ~= nil, ("turning: dark edges wanted after %s s"):format(took and ("%.1f"):format(took) or "never"))
			r:Shot("turning, dark edges")
			StopLook()
			start, took = GetTime(), nil
			while GetTime() - start < 4 and not took do
				r:Sleep(0.1)
				if not ns.effectWanted.vignette then took = GetTime() - start end
			end
			r:Verdict(took ~= nil, ("stopped: gone after %s s"):format(took and ("%.1f"):format(took) or "never"))
			CineOn(r, false)
		end },
		{ key = "fight", title = "in a fight, and what clicks do", run = function(r)
			r:WaitFor("Hit the mob, then let go of the mouse", { check = function()
				return InCombatLockdown() and not IsMouseButtonDown()
			end })
			Watch(r)
			r:Probe("MouselookStart in a fight", _G.MouselookStart)
			local stayed = StaysOn(r, 1)
			r:Verdict(stayed >= 1 and InCombatLockdown(), ("in a fight: stayed on %.1f s (1 wanted)"):format(stayed))
			ClickDoes(r, "RightButton", "Click the RIGHT mouse button once")
			ClickDoes(r, "LeftButton", "Click the LEFT mouse button once")
			StopLook()
			r:Verdict(not IsMouselooking(), "MouselookStop ends it in a fight")
		end },
	},
})
