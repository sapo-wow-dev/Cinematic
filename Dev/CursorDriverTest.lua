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
-- Then the Shoulder Cam's Mouse Look built from it (Camera/MouseLook.lua,
-- 2026-12-16; offline Tools/offline/mouselook.lua). Shoulder Cam, its Mouse
-- Look tab and CineMode on; the key's job called as its binding does:
--   4 mlmenu  the Mouse Look tab: its key and two boxes shown, nothing over
--             them, no Show in row (gone, user 2026-12-16) (PASS/FAIL, a shot)
--   5 mlkey   the key on: turning, the word cam_mouselook true, our cameras
--             take it as you on the camera (GamePadEnable read); off: all back
--   6 mlwords the Vignette row's rule cam_mouselook: dark edges with Mouse
--             Look on, gone with it off (PASS/FAIL, a shot)
--   7 mlwindow the character window and the chat box opened: lets go, back
--             after each closes (PASS/FAIL)
--   8 mlafk   the AFK camera started with Mouse Look on: it never turns the
--             view (it would turn you) (PASS/FAIL)
--   9 mlright you click the right button once, facing the mob: Mouse Look
--             back after it; what the click did (a target, a fight) read; in
--             a fight then, the key off and on there (PASS/FAIL)
--  10 mlfight you hit the mob: the key on and off in the fight (PASS/FAIL)
--  11 mlrightframes you right-click as you play (a click or a hold to turn):
--             every frame from the press to 2 s after logged where anything
--             changed (turning, ours, why held, the buttons, our starts and
--             the game's stops); back at once and still on (PASS/FAIL). The
--             user: "come back after right click does not work" (2026-12-16)
-- A look left on hides the pointer, so each wait on you in it ends by itself
-- after 20 s. Into CinematicDB.freeLookTestLog. Dev copy only.
local EDGES = "effect:vignette"
local KEY = "BUTTON3"
local watcher, seen, calls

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
-- Mouse Look's line: wanted, ours, turning, why held, the word, our cameras' read.
local function LookLine(r, label)
	local facts = ns.sharedFacts
	r:Log(("%s: Mouse Look wanted %s, on %s, turning %s, held by %s, cam_mouselook %s, ours takes it for you %s"):format(
		label, tostring(ns.MouseLookWanted()), tostring(ns.MouseLookOn()), tostring(IsMouselooking()),
		tostring(ns.MouseLookWhy()), tostring(facts and facts.cam_mouselook), tostring(ns.IsMouseOnCamera())))
	-- (q4550's "still on a second later" failed with no reason in the log: the last change and the buttons.)
	local at, why, wasLooking, restarts, restartAt = ns.MouseLookLastChange()
	r:Log(("  last change %s s ago (%s, the game turning then %s); restarts after the game ended it %s, the last %s s ago;" ..
		" buttons left %s right %s; settings open %s, a window %s, typing %s"):format(
		at and ("%.2f"):format(GetTime() - at) or "-", why == nil and "on" or "off: " .. tostring(why), tostring(wasLooking),
		tostring(restarts or 0), restartAt and ("%.2f"):format(GetTime() - restartAt) or "-",
		tostring(IsMouseButtonDown("LeftButton")), tostring(IsMouseButtonDown("RightButton")),
		tostring(SettingsPanel and SettingsPanel:IsShown()), tostring(ns.MenuWindowOpen()), tostring(ns.IsChatActive())))
end
-- Seconds till Mouse Look is on (or off), up to limit; nil if never.
local function LookTill(r, on, limit)
	local start = GetTime()
	while GetTime() - start <= limit do
		if (ns.MouseLookOn() and IsMouselooking() and true or false) == on then return GetTime() - start end
		r:Sleep(0.05)
	end
end
local function Took(took) return took and ("%.2f s"):format(took) or "never" end
local function KeyTo(r, on)
	if ns.MouseLookWanted() ~= on then Cinematic_ToggleMouseLook() end -- (the key's binding calls this)
	return LookTill(r, on, 1)
end
-- Shoulder Cam, its Mouse Look tab and CineMode on, Mouse Look's boxes as shipped.
local function LookReady(r)
	r:Set("cameraModes", true)
	r:Set("shoulderCam", true)
	r:Set(ns.MOUSE_LOOK_TAB_KEY, true)
	r:Set("mouseLookComeBack", true)
	r:Set("mouseLookLetGo", true)
	CineOn(r, true)
	r:Sleep(0.5)
end

ns.TestKit.Define({
	name = "freelook",
	key = "freeLookTest",
	title = "Turning with no button held",
	about = "what the game does with the camera turned by the mouse alone: out of a fight, in one, and with clicks",
	needs = "Out of a fight, next to a mob you can hit (a training dummy does)",
	gamepad = false,
	settings = { "vignette", "vignetteAlways", "vignetteStrength", "visualEffects", "screenEffectsPage", "cameraModes",
		"shoulderCam", "tabOn:Shoulder Cam/page:mouselook", "mouseLookComeBack", "mouseLookLetGo" },
	cvars = { "CursorFreelookCentering", "CursorStickyCentering", "cameraYawMoveSpeed", "test_cameraOverShoulder",
		"GamePadEnable" },
	files = { "Dev/CursorDriverTest.lua", "Camera/MouseLook.lua", "Camera/Camera.lua", "Frames.lua", "Atmosphere/Tint.lua" },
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
		if ns.MouseLookSet and ns.MouseLookWanted() then ns.MouseLookSet(false, true) end
		if extra.afkStarted and ns.manualCam == "afk" then ns.manualCam = nil end
		if ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() then pcall(ChatEdit_DeactivateChat, ChatEdit_GetActiveWindow()) end
		StopLook()
		if extra.ruleWas ~= nil then
			ns.db.frameRules = ns.db.frameRules or {}
			ns.db.frameRules[EDGES] = extra.ruleWas ~= "<none>" and extra.ruleWas or nil
		end
		if extra.cineTurnedOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
		if ns.BumpSettings then ns.BumpSettings() end
		return "Mouse Look and the AFK camera off, turning stopped, the button's job and the Vignette row's rule as they were"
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
		{ key = "fight", title = "in a fight, and what clicks do",
			proven = "q3ca7, 2026-12-12: on in a fight, a right click ends it as it comes up, a left click doesn't",
			run = function(r)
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
		-- (q4550 proved it with a Show in row; the row's gone (user, 2026-12-16): shown again.)
		{ key = "mlmenu", title = "the Mouse Look tab as shown, no Show in row", seconds = 3,
			proven = "q3ee1, 2026-12-16: the key and both boxes shown, nothing over them, no row (shot reviewed)", run = function(r)
			LookReady(r)
			local ok, err = pcall(ns.OpenOptions, "Shoulder Cam")
			r:Sleep(0.6)
			local page = ns.shoulderCamPage
			if not (ok and page and page.MOUSE_LOOK_TAB) then
				return r:Fail("the Shoulder Cam page didn't open: " .. tostring(err or "no Mouse Look tab"))
			end
			page.Pick(page.MOUSE_LOOK_TAB)
			r:Sleep(0.4)
			local tab, panel = ns.mouseLookTab, SettingsPanel or UIParent
			local function Clear(frame, name)
				local hits = frame and frame:IsVisible() and r:Overlaps(frame, panel)
				r:Verdict(hits and #hits == 0, ("%s shown, nothing over it (%s)"):format(name,
					hits and table.concat(hits, ", ") or "not shown"))
			end
			Clear(tab and tab.keyLabel, "the key's name")
			Clear(tab and tab.second, "the key's second button")
			r:Verdict(tab and tab.row == nil, "no Show in row on the tab")
			local host = page.hosts[page.MOUSE_LOOK_TAB]
			local function Find(frame, key, depth)
				if (depth or 0) > 30 then return nil end
				if frame.settingKey == key then return frame end
				for _, child in ipairs({ frame:GetChildren() }) do
					local hit = Find(child, key, (depth or 0) + 1)
					if hit then return hit end
				end
			end
			Clear(Find(host, "mouseLookComeBack"), "Stay on after a right click")
			Clear(Find(host, "mouseLookLetGo"), "Let go for windows, chat and ground spells")
			r:Shot("the Mouse Look tab", { behind = panel })
			ns.TestKit.CloseSettings()
			r:Sleep(0.3)
		end },
		{ key = "mlkey", title = "the key on and off", seconds = 4,
			proven = "q6152, 2026-12-16: on at once, still on a second later, off at once; cam_mouselook and our cameras with it (q4550 dropped once, cause not logged then)", run = function(r)
			LookReady(r)
			LookLine(r, "before")
			-- (q4550: on only after 0.96 s; what held it is logged at once.)
			Cinematic_ToggleMouseLook()
			LookLine(r, "right after the key")
			local took = LookTill(r, true, 1.5)
			LookLine(r, "key on")
			r:Log("GamePadEnable " .. tostring(GetCVar("GamePadEnable")))
			r:Verdict(took ~= nil, "key on: turning by the mouse alone after " .. Took(took))
			r:Verdict(ns.sharedFacts and ns.sharedFacts.cam_mouselook == true, "the word cam_mouselook true while on")
			r:Verdict(ns.IsMouseOnCamera() == true and ns.CameraHolder("idle") == "you",
				("our cameras take it as you on the camera (holder %s)"):format(tostring((ns.CameraHolder("idle")))))
			-- (Watched through the second, the first drop logged: q4550 failed here with no reason.)
			local start, dropped = GetTime(), nil
			while GetTime() - start < 1 do
				r:Sleep(0.05)
				if not dropped and not (IsMouselooking() and ns.MouseLookOn()) then
					dropped = GetTime() - start
					LookLine(r, ("dropped after %.2f s"):format(dropped))
				end
			end
			LookLine(r, "a second later")
			r:Verdict(IsMouselooking() and ns.MouseLookOn(), ("still on a second later, nothing held (first drop %s)"):format(
				dropped and ("%.2f s"):format(dropped) or "none"))
			took = KeyTo(r, false)
			LookLine(r, "key off")
			r:Verdict(took ~= nil and not IsMouselooking(), "key off: the cursor back after " .. Took(took))
			r:Verdict(ns.sharedFacts and ns.sharedFacts.cam_mouselook == false and not ns.IsMouseOnCamera(),
				"off: cam_mouselook false, our cameras free again")
		end },
		{ key = "mlwords", title = "the Vignette row's rule cam_mouselook", seconds = 8,
			proven = "q4550, 2026-12-16: dark edges 0.21 s after on, gone 0.11 s after off (shot reviewed)", run = function(r)
			LookReady(r)
			r:Set("visualEffects", true)
			r:Set("screenEffectsPage", true)
			r:Set("vignette", true)
			r:Set("vignetteAlways", false)
			r:Set("vignetteStrength", 0.5)
			ns.db.frameRules[EDGES] = "cam_mouselook"
			ns.BumpSettings()
			r:Sleep(1)
			r:Verdict(not ns.effectWanted.vignette, "Mouse Look off: no dark edges")
			KeyTo(r, true)
			local start, took = GetTime(), nil
			while GetTime() - start < 3 and not took do
				r:Sleep(0.1)
				if ns.effectWanted.vignette then took = GetTime() - start end
			end
			r:Verdict(took ~= nil, "Mouse Look on: dark edges wanted after " .. Took(took))
			r:Shot("Mouse Look on, dark edges")
			KeyTo(r, false)
			start, took = GetTime(), nil
			while GetTime() - start < 3 and not took do
				r:Sleep(0.1)
				if not ns.effectWanted.vignette then took = GetTime() - start end
			end
			r:Verdict(took ~= nil, "Mouse Look off: gone after " .. Took(took))
		end },
		{ key = "mlwindow", title = "a window and the chat box: lets go, back after", seconds = 6,
			proven = "q6152, 2026-12-16: our settings window and the chat box each let go, back 0.10-0.12 s after, no errors", run = function(r)
			LookReady(r)
			KeyTo(r, true)
			-- (Our settings window, not the character window: that one opened from
			-- our code ran its status bars tainted, TextStatusBar.lua:110 x2 in q4550,
			-- errors/known.lua freelook-test-character-window-taint.)
			pcall(ns.OpenOptions, "Shoulder Cam")
			local off = LookTill(r, false, 1)
			LookLine(r, "settings window open")
			r:Verdict(off ~= nil and ns.MouseLookWanted() and ns.MouseLookWhy() == "a window",
				("settings window: let go after %s (held by %s)"):format(Took(off), tostring(ns.MouseLookWhy())))
			ns.TestKit.CloseSettings()
			local back = LookTill(r, true, 1.5)
			LookLine(r, "settings window closed")
			r:Verdict(back ~= nil, "closed: Mouse Look back after " .. Took(back))
			ChatFrame_OpenChat("")
			off = LookTill(r, false, 1)
			LookLine(r, "chat box open")
			r:Verdict(off ~= nil and ns.MouseLookWhy() == "typing",
				("chat box: let go after %s (held by %s)"):format(Took(off), tostring(ns.MouseLookWhy())))
			local box = ChatEdit_GetActiveWindow()
			if box then ChatEdit_DeactivateChat(box) end
			back = LookTill(r, true, 1)
			r:Verdict(back ~= nil, "chat box closed: Mouse Look back after " .. Took(back))
			KeyTo(r, false)
		end },
		{ key = "mlafk", title = "the AFK camera waits while Mouse Look is on", seconds = 6,
			proven = "q4550, 2026-12-16: the AFK camera asked, our turning never on in 4 s", run = function(r)
			LookReady(r)
			KeyTo(r, true)
			local facing = GetPlayerFacing()
			r:Keep("afkStarted", true)
			Cinematic_StartCam("idle", true, "test")
			local turned = false
			local start = GetTime()
			while GetTime() - start < 4 do
				r:Sleep(0.05)
				if ns.yawAxis and ns.yawAxis.moving then turned = true end
			end
			local now = GetPlayerFacing()
			r:Log(("AFK camera asked (manual %s); our turning ever on %s; facing %.3f to %.3f"):format(
				tostring(ns.manualCam), tostring(turned), facing or -1, now or -1))
			r:Verdict(not turned, "the AFK camera never turned the view with Mouse Look on")
			if ns.manualCam == "afk" then ns.manualCam = nil end
			KeyTo(r, false)
		end },
		{ key = "mlright", title = "one right click: back after it; the key in a fight",
			proven = "q4550, 2026-12-16: back 0.60 s after the click; the click facing the mob targeted nothing and started no fight (the key in a fight: mlfight)",
			run = function(r)
			LookReady(r)
			Watch(r)
			KeyTo(r, true)
			seen.up.RightButton = nil
			local start = GetTime()
			local got = r:WaitFor("Face the mob and click the RIGHT mouse button once", { check = function()
				return seen.up.RightButton and "clicked" or GetTime() - start > 20 and "no click in 20 s"
			end })
			if got ~= "clicked" then
				return r:Skip("no right click seen in 20 s")
			end
			local back = LookTill(r, true, 1)
			LookLine(r, "after the right click")
			r:Log(("the click: a target %s (%s), in a fight %s"):format(tostring(UnitExists("target")),
				tostring((UnitName("target"))), tostring(InCombatLockdown())))
			r:Verdict(back ~= nil, "Mouse Look back after the right click, after " .. Took(back))
			if not InCombatLockdown() then
				r:Sleep(1.5)
			end
			if not InCombatLockdown() then
				KeyTo(r, false)
				return r:Skip("the click started no fight: the key in a fight not tried")
			end
			local off = KeyTo(r, false)
			local on = KeyTo(r, true)
			LookLine(r, "in a fight, key off and on")
			r:Verdict(off ~= nil and on ~= nil and InCombatLockdown(),
				("in a fight: the key off after %s, on again after %s"):format(Took(off), Took(on)))
			KeyTo(r, false)
			StopLook()
		end },
		-- (q4550's right click facing the mob started no fight, so the key in a
		-- fight wasn't tried: its own step, the one thing asked being the hit.)
		{ key = "mlfight", title = "the key on and off in a fight",
			proven = "q6152, 2026-12-16: on at once in a fight, still on a second later, off at once, nothing blocked", run = function(r)
			LookReady(r)
			r:WaitFor("Hit the mob, then let go of the mouse", { check = function()
				return InCombatLockdown() and not IsMouseButtonDown()
			end })
			local on = KeyTo(r, true)
			LookLine(r, "in a fight, key on")
			r:Sleep(1)
			local stayed = IsMouselooking() and ns.MouseLookOn()
			LookLine(r, "a second later")
			local off = KeyTo(r, false)
			LookLine(r, "in a fight, key off")
			r:Verdict(on ~= nil and stayed and off ~= nil and InCombatLockdown(),
				("in a fight: on after %s, still on a second later %s, off after %s, still fighting %s"):format(Took(on),
				tostring(stayed), Took(off), tostring(InCombatLockdown())))
			StopLook()
		end },
		-- (The user, 2026-12-16: "come back after right click does not work". q4550's
		-- mlright saw it back 0.60 s after a click, read at a 0.05 s poll after the
		-- wait: what each frame does is logged, the click as the user plays.)
		{ key = "mlrightframes", title = "a right click as you play: every frame logged", seconds = 30,
			proven = "q3ee1, 2026-12-16: three clicks, each back 0.014-0.018 s after the let-go, nothing held it", run = function(r)
			LookReady(r)
			Watch(r)
			-- (Our starts and the game's stops counted: hooked once, Dev copy only.)
			calls = calls or { start = 0, stop = 0 }
			if not calls.hooked then
				calls.hooked = true
				hooksecurefunc("MouselookStart", function() calls.start = calls.start + 1 end)
				hooksecurefunc("MouselookStop", function() calls.stop = calls.stop + 1 end)
			end
			KeyTo(r, true)
			LookLine(r, "before the click")
			seen.down.RightButton, seen.up.RightButton = nil, nil
			-- (The first click's times, kept: q3ee1's later clicks wrote over seen's and logged "held -0.22 s".)
			local lines, last, firstDown, firstUp = {}, nil, nil, nil
			local sampler = CreateFrame("Frame")
			sampler:SetScript("OnUpdate", function()
				firstDown = firstDown or seen.down.RightButton
				firstUp = firstUp or (firstDown and seen.up.RightButton)
				local now, downAt, upAt = GetTime(), firstDown, firstUp
				if not downAt or (upAt and now - upAt > 2) then return end
				local line = ("turning %s, ours %s, wanted %s, held by %s, let go %s, right %s, left %s, starts %d, stops %d"):format(
					tostring(IsMouselooking()), tostring(ns.MouseLookOn()), tostring(ns.MouseLookWanted()),
					tostring((ns.MouseLookWhy())), tostring((ns.MouseLookLetGoWhy())), tostring(IsMouseButtonDown("RightButton")),
					tostring(IsMouseButtonDown("LeftButton")), calls.start, calls.stop)
				if line ~= last and #lines < 120 then
					last = line
					lines[#lines + 1] = { at = now - (upAt or downAt), after = upAt ~= nil, line = line }
				end
			end)
			local start = GetTime()
			local got = r:WaitFor("Right-click the way you play (a click, or hold it and turn), then let go", {
				check = function()
					return seen.up.RightButton and "clicked" or GetTime() - start > 20 and "no click in 20 s"
				end })
			if got ~= "clicked" then
				sampler:SetScript("OnUpdate", nil)
				KeyTo(r, false)
				return r:Skip("no right click seen in 20 s")
			end
			r:Sleep(2.2)
			sampler:SetScript("OnUpdate", nil)
			r:Log(("held %.2f s; each change (seconds from the press while held, from the let-go after):"):format(
				(firstUp or 0) - (firstDown or 0)))
			local back, anyAfter, lastHeld
			for _, entry in ipairs(lines) do
				r:Log(("  %s %+.3f %s"):format(entry.after and "after" or "held ", entry.at, entry.line))
				if entry.after then anyAfter = true else lastHeld = entry.line end
				if not back and entry.after and entry.line:find("^turning true, ours true") then back = entry.at end
			end
			-- (Nothing changed after the let-go and it was on then: never off.)
			if not anyAfter and lastHeld and lastHeld:find("^turning true, ours true") then back = 0 end
			LookLine(r, "2 s after the click")
			r:Verdict(back ~= nil and back <= 0.3 and IsMouselooking() and ns.MouseLookOn(),
				("back after the let-go in %s, still on 2 s later %s"):format(back and ("%.3f s"):format(back) or "never",
				tostring(IsMouselooking() and ns.MouseLookOn())))
			KeyTo(r, false)
			StopLook()
		end },
	},
})
