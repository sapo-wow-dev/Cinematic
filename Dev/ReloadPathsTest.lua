-- /cine debug reloadpaths: does each of our reloads reload, or does the game
-- block it? Forever blocks ReloadUI from addon code (2026-11-20), so there
-- the player's reloads go through a secure /reload button (QoL/Reload.lua).
-- A kit test (Dev/TestKit.lua), one step a reload; each waits for your click
-- or key (no time limit), then the next step, after the login, says whether
-- the UI came back reloaded (still here 4 s after the click: not reloaded):
--   1 timer      ReloadUI from a timer, no click: the old way (INFO; Forever
--                blocks it, retail reloads)
--   2 old popup  a popup with OnAccept = ReloadUI, as ours were (INFO)
--   3 key        the Reload key (a free one bound for the test if none is),
--                Keep windows open on and the World Map up
--   4 windows    no click: the World Map came back after it, and there's
--                no Reload button on the screen (gone since 2026-12-28)
--   5 language   the language popup's Reload
--   6 turn off   Turn off and reload (Cinematic is kept on for the test)
--   7 reset      Reset Cinematic > Reset Settings (nothing reset for the test)
--   8 ask        the "Reload now?" popup (/cine debug solo's)
--   9 last       the last reload's verdict
-- 3, 5-8: PASS when the UI reloads. A step proven on this client (the log that
-- showed it) is left out unless the run is "full". Each step logs any
-- ADDON_ACTION_BLOCKED and the "Type /reload" fallback. Into
-- CinematicDB.reloadPathsLog, with the client, ActionButtonUseKeyDown and the
-- key used. CineMode off for the run (the kit's); the test key and your
-- settings put back. Dev copy only.
local _, ns = ...

local WAIT = 4 -- seconds after a click with no reload: not reloaded
local TEST_KEYS = { "CTRL-SHIFT-F9", "CTRL-SHIFT-F10", "CTRL-SHIFT-F11", "CTRL-ALT-SHIFT-F9" }
local LOAD = tostring(GetTime()) .. "-" .. tostring(math.random(1, 1e9)) -- (this load: a reload makes a new one)

local function State()
	CinematicDB.reloadPathsTest = CinematicDB.reloadPathsTest or {}
	return CinematicDB.reloadPathsTest
end

-- (Not the friends window: ToggleFriendsFrame opens SocialUIFrame there now, q16de. Not the character's: B115.)
local function MapUp()
	local f = _G.WorldMapFrame
	return f and ns.Flag(f:IsShown()) and true or false
end

-- The step running now (this load's): what it showed, so a click is told.
local live
local kit -- (the kit's run, for the lines the game's events bring)

local function Say(text) if kit and not kit.stopped then kit:Log(text) end end

local function Clicked(what)
	local state = CinematicDB and CinematicDB.reloadPathsTest
	if not (state and state.pending and live) then return end
	Say("clicked: " .. what .. (InCombatLockdown() and " (in a fight)" or ""))
	if live.clicked then return end
	live.clicked = GetTime()
	state.pending.clicked = true
end

-- The step before's reload, judged after the login (a new load: reloaded).
local function Judge(r)
	local state = State()
	local pending = state.pending
	if not pending then return end
	state.pending = nil
	if pending.load == LOAD then return end -- (judged in its own step: not reloaded)
	local text = ("step %d %s: reloaded%s"):format(pending.pos, pending.id, pending.clicked and "" or " (no click seen)")
	if pending.info then r:Log("INFO " .. text) else r:Pass(text) end
end

-- Waits for the click, then WAIT seconds: still here = not reloaded.
local function AwaitReload(r, step, prompt, reshow)
	r:WaitFor(prompt, { check = function()
		if live ~= step then return "gone" end
		if step.clicked and GetTime() - step.clicked >= WAIT then return "not reloaded" end
		if reshow and not step.clicked then reshow() end
	end })
	State().pending = nil
	local reason = step.blocked and ("blocked: " .. step.blocked) or step.fallback and "the \"Type /reload\" message"
		or "nothing blocked, no message"
	if step.info then
		r:Log(("INFO step %s: not reloaded (%s)"):format(step.id, reason))
	else
		r:Fail(("step %s: not reloaded (%s)"):format(step.id, reason))
	end
	r:Shot(step.id)
	if step.undo then pcall(step.undo) end
	live = nil
end

-- A step's start: the step before judged, the next login picks up after it.
local function Begin(r, id, info)
	kit = r
	Judge(r)
	if InCombatLockdown() then
		r:WaitFor("End the fight first; the test waits.", { check = function() return not InCombatLockdown() end })
	end
	live = { id = id, info = info }
	State().pending = { pos = r.stepNumber, id = id, info = info, load = LOAD, at = time() }
	r:SaveResume() -- (a reload picks up at the next step)
	return live
end

local function HookOnce(frame, script, what)
	if frame and not frame.cineReloadTestHooked then
		frame.cineReloadTestHooked = true
		frame:HookScript(script, function() Clicked(what) end)
	end
end

-- Watches the cover (the popup's secure Reload) once a popup made it.
local function HookCover(what)
	local cover = ns.ReloadCover and ns.ReloadCover()
	if cover then HookOnce(cover, "PreClick", "the secure Reload over the popup") end
	return cover and cover:IsShown() and "covered" or "not covered (" .. tostring(what) .. ")"
end

local function Proven(text)
	return not ns.isRetail and text or nil
end

-- (The popups' steps, proven on Forever by the same run.)
local POPUP_PROVEN = Proven("run 1 (2026-11-23): reloaded through the secure Reload over the popup")

-- A popup's step: it shows, its button watched; closed with no click, up again.
local function RunPopup(r, id, title, which, show, button, patch)
	do
		local step = Begin(r, id, id == "oldpopup")
		show()
		-- What the button does, watched (a plain click, or the cover's PreClick
		-- running it), or with patch a stand-in for it (nothing turned off or
		-- reset). Put back after; made again with the popup, it's new anyway.
		local info = StaticPopupDialogs[which]
		local key = button == 3 and "OnAlt" or "OnAccept"
		if info and not info.cineReloadTest then
			local real = info[key]
			info.cineReloadTest = true
			info[key] = function(...)
				Clicked(key .. " ran" .. (patch and " (the test's stand-in)" or ""))
				if patch then return patch(...) end
				if real then return real(...) end
			end
			step.undo = function()
				info[key], info.cineReloadTest = real, nil
			end
		end
		local function Dialog()
			for i = 1, (_G.STATICPOPUP_NUMDIALOGS or 4) do
				local d = _G["StaticPopup" .. i]
				if d and d:IsShown() and d.which == which then return d end
			end
		end
		local dialog = Dialog()
		r:Log(("popup %s %s, cover %s"):format(which, dialog and "up" or "NOT up", HookCover(which)))
		-- (Closed with no click: up again.)
		local reshownAt = 0
		AwaitReload(r, step, ("Click %s on the window (%s)."):format(button == 3 and "Reset Settings" or "Reload", title),
			function()
				if dialog and not dialog:IsShown() and GetTime() - reshownAt > 1 then
					reshownAt = GetTime()
					r:Log("window closed with no reload click: up again")
					show()
					dialog = Dialog()
					HookCover(which)
				end
			end)
	end
end

local function OldPopup()
	StaticPopupDialogs.CINEMATIC_RELOADTEST_OLD = {
		text = "Reload test: the old popup (OnAccept = ReloadUI).", button1 = RELOADUI or "Reload",
		OnAccept = ReloadUI, timeout = 0, whileDead = true,
	}
	StaticPopup_Show("CINEMATIC_RELOADTEST_OLD") -- dont-ok: gamepad-popup-from-test-code (the game's own, on purpose; gamepad = false)
end

local STEPS = {
	{ key = "timer", title = "ReloadUI from a timer (the old way)", blockedOk = true,
		proven = Proven("run 1 (2026-11-23): blocked, ADDON_ACTION_BLOCKED UNKNOWN()"), run = function(r)
		local step = Begin(r, "timer", true)
		C_Timer.After(1, function()
			Clicked("(none: a timer)")
			ReloadUI()
		end)
		AwaitReload(r, step, "ReloadUI from a timer, no click. Hands off: just watch.")
	end },
	{ key = "oldpopup", title = "a popup with OnAccept = ReloadUI (how ours were)", blockedOk = true,
		proven = Proven("run 1 (2026-11-23): reloaded; the game's popup click lets ReloadUI through"), run = function(r)
		RunPopup(r, "oldpopup", "a popup with OnAccept = ReloadUI (how ours were)", "CINEMATIC_RELOADTEST_OLD", OldPopup, 1)
	end },
	{ key = "key", gameOnly = "real key bindings and a real reload (offline: Tools/offline/reload.lua)", title = "the Reload key", proven = Proven("q5850 (2026-12-28): reloaded (SHIFT-/)"), run = function(r)
		local step = Begin(r, "key")
		local key = GetBindingKey("CINEMATIC_RELOAD")
		if not key then
			for _, free in ipairs(TEST_KEYS) do
				if (GetBindingAction(free) or "") == "" then key = free break end
			end
			if key then
				SetBinding(key, "CINEMATIC_RELOAD")
				SaveBindings(GetCurrentBindingSet())
				r:Keep("testKey", key)
				r:Log("bound " .. key .. " for the test")
			end
		end
		if not key then
			State().pending, live = nil, nil
			r:Shot("key")
			return r:Fail("no key bound and no free one to bind")
		end
		r:Sleep(1) -- (the override is set within half a second)
		HookOnce(_G.CinematicReloadKey, "PreClick", "the Reload key (secure)")
		r:Log(("key %s: does %s (override %s)"):format(key, tostring(GetBindingAction(key)),
			tostring(GetBindingAction(key, true))))
		if not ns.reloadBlocked then
			-- (retail: the binding's own code, Cinematic_Reload)
			hooksecurefunc("Cinematic_Reload", function() Clicked("the Reload key (Cinematic_Reload)") end)
		end
		-- (Keep windows open, its part on with no reload, and a window up. A kit run keeps none over a reload
		-- otherwise: let go for this load. Seen back by the PLAYER_ENTERING_WORLD below, before the kit closes it.)
		r:Set("loadQoL", true)
		if ns.SyncPart then ns.SyncPart("qol") end
		r:Set("reloadKeepWindows", true)
		local Holds = ns.TestKitHoldsWindows
		ns.TestKitHoldsWindows = function() return false end
		step.undo = function() ns.TestKitHoldsWindows = Holds end
		if not MapUp() then ToggleWorldMap() end
		r:Sleep(0.5)
		State().mapUp, State().mapBack = MapUp(), nil
		r:Log(("Keep windows open reads %s, the World Map up %s"):format(tostring(ns.Setting("reloadKeepWindows")), tostring(MapUp())))
		if not MapUp() then -- (nothing asked of you for a run that can't answer)
			State().pending, live = nil, nil
			step.undo()
			return r:Fail("the World Map didn't open")
		end
		AwaitReload(r, step, ("Press %s (the Reload key)."):format(GetBindingText and GetBindingText(key) or key))
	end },
	{ key = "windows", gameOnly = "the game's own window after a real reload", title = "the window back after the key's reload, no Reload button", proven = Proven("q5850 (2026-12-28): the World Map came back"), handsOff = true, run = function(r)
		kit = r
		Judge(r)
		r:Verdict(rawget(_G, "CinematicReloadButton") == nil, "no Reload button on the screen")
		if not State().mapUp then return r:Fail("the World Map wasn't up before the reload (run step key first)") end
		r:Verdict(State().mapBack == true, "the World Map came back: " .. tostring(State().mapBack))
	end },
	{ key = "language", title = "the language popup", proven = POPUP_PROVEN, run = function(r)
		RunPopup(r, "language", "the language popup", "CINEMATIC_LANGUAGE_RELOAD",
			function() StaticPopup_Show("CINEMATIC_LANGUAGE_RELOAD") end, 1) -- dont-ok: gamepad-popup-from-test-code (gamepad = false)
	end },
	{ key = "turnoff", title = "Turn off and reload (kept on for the test)", proven = POPUP_PROVEN, run = function(r)
		RunPopup(r, "turnoff", "Turn off and reload (kept on for the test)", "CINEMATIC_TURN_OFF",
			function() ns.TurnOffCompletely() end, 1, function() ns.Reload() end)
	end },
	{ key = "reset", title = "Reset Cinematic > Reset Settings (nothing reset)", proven = POPUP_PROVEN, run = function(r)
		RunPopup(r, "reset", "Reset Cinematic > Reset Settings (nothing reset)", "CINEMATIC_ADDON_RESET",
			function() StaticPopup_Show("CINEMATIC_ADDON_RESET") end, 3, function() ns.Reload() end) -- dont-ok: gamepad-popup-from-test-code (gamepad = false)
	end },
	{ key = "ask", title = "the Reload now? popup (solo's)", proven = POPUP_PROVEN, run = function(r)
		RunPopup(r, "ask", "the Reload now? popup (solo's)", "CINEMATIC_RELOAD_NOW",
			function() ns.ReloadOrAsk("Reload test: click Reload.") end, 1)
	end },
	{ key = "last", title = "the last reload's verdict", handsOff = true, run = function(r)
		kit = r
		if not CinematicDB.reloadPathsTest or not CinematicDB.reloadPathsTest.pending then
			return r:Log("no reload left to judge")
		end
		Judge(r)
	end },
}

-- (Blocked, or our "Type /reload" line: put on the step running.)
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_ACTION_BLOCKED")
events:RegisterEvent("ADDON_ACTION_FORBIDDEN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(_, event, addon, fn)
	if event == "PLAYER_ENTERING_WORLD" then
		-- (After the windows open again, 0.5 s; before the kit picks up, 2 s, and closes them.)
		local state = CinematicDB and CinematicDB.reloadPathsTest
		if fn and state and state.mapUp then
			C_Timer.After(1.2, function() state.mapBack = MapUp() end)
		end
		return
	end
	if not live then return end
	local text = ("%s %s %s"):format(event, tostring(addon), tostring(fn))
	live.blocked = text
	Say(text)
end)
hooksecurefunc(ns, "ReloadFallback", function()
	if not live then return end
	live.fallback = true
	Say("fallback: \"Type /reload to finish.\" said")
end)

ns.TestKit.Define({
	name = "reloadpaths",
	key = "reloadPaths",
	-- (The game's own popups, shown from here: with the gamepad UI on they'd
	-- leave the game's bindings blamed on us till /reload, every later test
	-- too; known.lua gamepad-popup-from-test-code.)
	gamepad = false,
	title = "Reload paths",
	about = "each of our reloads reloads or is blocked, one reload a step (full: the proven ones too)",
	files = { "QoL/Reload.lua", "Core.lua" },
	settings = { "loadQoL", "reloadKeepWindows" },
	context = function()
		local build, _, _, toc = GetBuildInfo()
		return ("client %s (build %s, toc %s), reloadBlocked %s, ActionButtonUseKeyDown %s, Reload key %s"):format(
			ns.isRetail and "retail" or ns.isClassicEra and "Classic Era" or "Forever", tostring(build), tostring(toc),
			tostring(ns.reloadBlocked), tostring(GetCVarBool("ActionButtonUseKeyDown")),
			tostring(GetBindingKey("CINEMATIC_RELOAD")))
	end,
	finish = function() live, kit = nil, nil end,
	putBack = function(extra)
		local said = {}
		CinematicDB.reloadPathsTest = nil
		if ns.SyncPart and not InCombatLockdown() then ns.SyncPart("qol") end -- (off again if you had it off)
		local key = extra and extra.testKey
		if type(key) == "string" and key ~= "<nil>" then
			if InCombatLockdown() then
				said[#said + 1] = "test key " .. key .. " NOT unbound: in a fight"
			else
				SetBinding(key)
				SaveBindings(GetCurrentBindingSet())
				said[#said + 1] = "test key " .. key .. " unbound"
			end
		end
		return #said > 0 and table.concat(said, ", ") or "nothing of its own to put back"
	end,
	steps = STEPS,
})
