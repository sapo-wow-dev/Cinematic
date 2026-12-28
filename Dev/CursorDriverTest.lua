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
-- The mouse as a gamepad (2026-12-27; ledger Tools/tests/mouse-gamepad.md), by name:
--   padjump   the pointer at the left edge, hands off: how far the game turns
--             you as the turning starts, plain, centered, and centered with
--             the turning speed at 0.1 for that frame (read, then PASS/FAIL)
--   padscan   every frame that takes the mouse in the middle column, CineMode
--             off and on (read; hands off)
--   padclick  the right button on a secure button over an enemy and on the
--             game's interact elsewhere, switched by a state driver in the
--             fight too: a right click on a mob, then on its body (PASS/FAIL)
-- A look left on hides the pointer, so each wait on you in it ends by itself
-- after 20 s. Into CinematicDB.freeLookTestLog. Dev copy only.
local EDGES = "effect:vignette"
local KEY = "BUTTON3"
local watcher, seen, calls
-- (The player's turning speeds, kept while mlsmooth lowers them; put back by the step and by putBack.)
local speedWas

local function PutSpeedsBack()
	if speedWas then
		pcall(SetCVar, "cameraYawMoveSpeed", speedWas.yaw)
		pcall(SetCVar, "cameraPitchMoveSpeed", speedWas.pitch)
		speedWas = nil
	end
end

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
	r:Set("mouseLookClicks", "off")
	r:Set("mouseLookHeight", 0)
	r:Set("mouseLookBig", false)
	r:Set("mouseLookAim", true)
	r:Set("mouseLookEffect", "none")
	CineOn(r, true)
	r:Sleep(0.5)
end

-- Aim and click (the user, 2026-12-22: "a gamepad mode but with the mouse":
-- point and click and interact while Mouse Look turns the camera). The steps
-- aimhover / aimclick / aimfight; ledger Tools/tests/mouse-aim.md.
local AIM_EVENTS = { "UPDATE_MOUSEOVER_UNIT", "PLAYER_SOFT_INTERACT_CHANGED", "PLAYER_SOFT_ENEMY_CHANGED",
	"PLAYER_TARGET_CHANGED", "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "MERCHANT_SHOW", "TAXIMAP_OPENED",
	"LOOT_OPENED", "MAIL_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "UI_ERROR_MESSAGE", "PLAYER_ENTER_COMBAT",
	"GLOBAL_MOUSE_DOWN", "PLAYER_STOPPED_LOOKING" }
local AIM_BUTTONS = { BUTTON1 = "INTERACTMOUSEOVER", BUTTON2 = "INTERACTTARGET" }
local aimDots, aimWatcher

local function AimShow(value)
	if issecretvalue and issecretvalue(value) then return "secret" end
	return tostring(value)
end
local function AimName(unit)
	local ok, name = pcall(UnitName, unit)
	return ok and AimShow(name) or "error"
end
-- The tooltip's first line, as the game shows it for whatever is pointed at.
local function AimTip()
	if not (GameTooltip and GameTooltip:IsShown()) then return "no tooltip" end
	local ok, text = pcall(function() return GameTooltipTextLeft1:GetText() end)
	return ok and AimShow(text) or "error"
end
-- Two dots to aim with: white at the screen's middle, orange where the game
-- says a centered cursor sits (CursorCenteredYPos).
local function AimDots(on)
	if not on then
		if aimDots then aimDots:Hide() end
		return
	end
	if not aimDots then
		aimDots = CreateFrame("Frame", nil, UIParent)
		aimDots:SetFrameStrata("TOOLTIP")
		aimDots:SetAllPoints(UIParent)
		local function Dot(r, g, b)
			local t = aimDots:CreateTexture(nil, "OVERLAY")
			t:SetColorTexture(r, g, b, 1)
			t:SetSize(6, 6)
			return t
		end
		aimDots.white, aimDots.orange = Dot(1, 1, 1), Dot(1, 0.5, 0)
	end
	local y = tonumber(GetCVar("CursorCenteredYPos")) or 0.5
	aimDots.white:SetPoint("CENTER", aimDots, "CENTER", 0, 0)
	aimDots.orange:SetPoint("CENTER", aimDots, "BOTTOM", 0, UIParent:GetHeight() * y)
	aimDots:Show()
end
local function AimUnits()
	return ("mouseover %s | softinteract %s | softenemy %s | target %s | tooltip %s"):format(AimName("mouseover"),
		AimName("softinteract"), AimName("softenemy"), AimName("target"), AimTip())
end
-- One timed window with the camera turning (you can't click a kit button
-- then, so it ends by itself): every event with what was pointed at, and the
-- 0.1 s looks counted. Returns the looks with a mouseover unit, and with a tooltip.
local function AimWindow(r, label, seconds, words)
	r:Prompt(words, ("%d s, the pointer comes back by itself"):format(seconds), nil, nil, false)
	r:Sleep(2)
	local events = 0
	aimWatcher = aimWatcher or CreateFrame("Frame")
	for _, event in ipairs(AIM_EVENTS) do pcall(aimWatcher.RegisterEvent, aimWatcher, event) end
	local started = GetTime()
	aimWatcher:SetScript("OnEvent", function(_, event, a, b)
		events = events + 1
		if events > 60 then return end
		local x, y = GetCursorPosition()
		r:Log(("  %s +%.2f %s %s %s | %s | turning %s, pointer %.0f, %.0f"):format(label, GetTime() - started, event,
			AimShow(a), AimShow(b), AimUnits(), tostring(IsMouselooking()), x, y))
	end)
	MouselookStart()
	local hits, tips, looks, shot = 0, 0, 0, nil
	local last
	while GetTime() - started < seconds do
		r:Sleep(0.1)
		looks = looks + 1
		local ok, exists = pcall(UnitExists, "mouseover")
		if ok and (issecretvalue and issecretvalue(exists) or exists) then hits = hits + 1 end
		if GameTooltip and GameTooltip:IsShown() then tips = tips + 1 end
		local line = AimUnits()
		if line ~= last then
			last = line
			r:Log(("  %s +%.1f %s"):format(label, GetTime() - started, line))
		end
		if not shot and GetTime() - started > seconds / 2 then
			shot = true
			r:Shot(label)
			if not IsMouselooking() then MouselookStart() end
		end
	end
	aimWatcher:UnregisterAllEvents()
	local x, y = GetCursorPosition()
	r:Log(("%s: %d looks, a mouseover unit in %d, a tooltip in %d, %d events, turning at the end %s, pointer %.0f, %.0f "
		.. "of a %.0f x %.0f screen (scale %.2f)"):format(label, looks, hits, tips, events, tostring(IsMouselooking()), x, y,
		UIParent:GetWidth() * UIParent:GetEffectiveScale(), UIParent:GetHeight() * UIParent:GetEffectiveScale(),
		UIParent:GetEffectiveScale()))
	MouselookStop()
	return hits, tips
end
local function AimBind(r, on)
	if InCombatLockdown() then return false end
	local all = true
	for button, job in pairs(AIM_BUTTONS) do
		local ok, err = pcall(SetMouselookOverrideBinding, button, on and job or nil)
		if not ok then all = false r:Log(("  %s: %s"):format(button, tostring(err))) end
	end
	return all
end
-- One click, asked only once the right thing is under the pointer (run q6714's
-- fixed windows ran out in the wild with no click made). The click is waited
-- for, then 3 s of what it did. Ends by itself each way: the pointer's hidden,
-- so no box button can be clicked.
local AIM_OPENS = { GOSSIP_SHOW = true, QUEST_GREETING = true, QUEST_DETAIL = true, QUEST_PROGRESS = true,
	QUEST_COMPLETE = true, MERCHANT_SHOW = true, TAXIMAP_OPENED = true, TRAINER_SHOW = true, MAIL_SHOW = true,
	LOOT_OPENED = true, LOOT_READY = true, PLAYER_INTERACTION_MANAGER_FRAME_SHOW = true, PLAYER_ENTER_COMBAT = true,
	PLAYER_TARGET_CHANGED = true }
local function AimYes(fn, ...)
	local ok, value = pcall(fn, ...)
	if not ok then return false end
	if issecretvalue and issecretvalue(value) then return true end
	return value and true or false
end
local AIM_READY = {
	npc = function()
		return AimYes(UnitExists, "mouseover") and not AimYes(UnitCanAttack, "player", "mouseover")
			and not AimYes(UnitIsPlayer, "mouseover") and not AimYes(UnitPlayerControlled, "mouseover")
	end,
	object = function() return not AimYes(UnitExists, "mouseover") and GameTooltip and GameTooltip:IsShown() end,
	soft = function() return not AimYes(UnitExists, "mouseover") and AimYes(UnitExists, "softinteract") end,
	corpse = function() return AimYes(UnitExists, "mouseover") and AimYes(UnitIsDead, "mouseover") end,
	swap = function()
		return AimYes(UnitExists, "target") and AimYes(UnitCanAttack, "player", "mouseover")
			and not AimYes(UnitIsDead, "mouseover") and not AimYes(UnitIsUnit, "mouseover", "target")
	end,
}
-- What a click has to do to pass (nil: anything in AIM_OPENS).
local AIM_WANT = {
	npc = { GOSSIP_SHOW = true, QUEST_GREETING = true, QUEST_DETAIL = true, QUEST_PROGRESS = true, QUEST_COMPLETE = true,
		MERCHANT_SHOW = true, TAXIMAP_OPENED = true, TRAINER_SHOW = true, PLAYER_INTERACTION_MANAGER_FRAME_SHOW = true },
	corpse = { LOOT_OPENED = true, LOOT_READY = true },
	swap = { PLAYER_TARGET_CHANGED = true },
	near = { PLAYER_TARGET_CHANGED = true },
}
AIM_READY.near = AIM_READY.swap
AIM_READY.shift, AIM_WANT.shift = AIM_READY.swap, AIM_WANT.swap
AIM_READY.middle, AIM_WANT.middle = AIM_READY.swap, AIM_WANT.swap
-- How far the pointed-at unit is, as far as the game says (10 / 11 / 28 yd).
local function AimFar()
	local said = {}
	for _, step in ipairs({ { 3, 10 }, { 2, 11 }, { 1, 28 } }) do
		local ok, within = pcall(CheckInteractDistance, "mouseover", step[1])
		said[#said + 1] = ("within %d yd %s"):format(step[2], ok and AimShow(within) or "error")
	end
	return table.concat(said, ", ")
end
-- built: through Mouse Look itself (its key, its box), not the probe's own binding.
local function AimClick(r, key, button, find, built)
	local shift = button:find("SHIFT", 1, true) ~= nil
	local mouse = button:find("LEFT", 1, true) and "LeftButton" or button == "MIDDLE" and "MiddleButton" or "RightButton"
	local clicked, opened, seen = false, {}, {}
	r:Prompt(find, "60 s, then this one is skipped", nil, nil, false)
	aimWatcher = aimWatcher or CreateFrame("Frame")
	for _, event in ipairs(AIM_EVENTS) do pcall(aimWatcher.RegisterEvent, aimWatcher, event) end
	for event in pairs(AIM_OPENS) do pcall(aimWatcher.RegisterEvent, aimWatcher, event) end
	aimWatcher:SetScript("OnEvent", function(_, event, a)
		if event == "GLOBAL_MOUSE_DOWN" then
			-- (What's pointed at as you click: q5643's swap click couldn't be judged without it.)
			if a == mouse then
				-- (The first click on the thing is the one judged: q9ca8 had four clicks, and
				-- the last one, on nothing, threw the step's result away.)
				local on = AIM_READY[key]() and (not shift or AimYes(IsShiftKeyDown)) and true or false
				clicked = clicked or on
				seen[#seen + 1] = ("+%.2f CLICK, on the right thing %s | %s | %s"):format(GetTime(), tostring(on), AimUnits(),
					AimFar())
			end
			return
		end
		if clicked and (AIM_WANT[key] or AIM_OPENS)[event] then opened[#opened + 1] = event end
		if #seen < 30 then seen[#seen + 1] = ("+%.2f %s %s | %s"):format(GetTime(), event, AimShow(a), AimUnits()) end
	end)
	if built then ns.MouseLookSet(true, true) else MouselookStart() end
	local started, ready = GetTime(), false
	while not ready and GetTime() - started < 60 do
		r:Sleep(0.1)
		if not built and not IsMouselooking() and not IsMouseButtonDown("RightButton") then MouselookStart() end
		ready = AIM_READY[key]() and true or false
		-- (A click before it's ready isn't the one asked for.)
		clicked = false
	end
	if ready then
		r:Log(("%s ready: %s"):format(key, AimUnits()))
		r:Prompt("NOW " .. button .. " click once", "don't move the mouse", nil, nil, false)
		started = GetTime()
		while not clicked and GetTime() - started < 15 do r:Sleep(0.05) end
		if clicked then r:Sleep(3) end
		for _, line in ipairs(seen) do r:Log("  " .. key .. " " .. line) end
	end
	local turning = IsMouselooking() and true or false
	aimWatcher:UnregisterAllEvents()
	if built then ns.MouseLookSet(false, true) else MouselookStop() end
	r:Log(("%s: turning at the end %s"):format(key, tostring(turning)))
	if not ready then return r:Skip(key .. ": never under the pointer in 60 s") end
	if not clicked then return r:Skip(key .. ": no " .. button .. " click on it in 15 s") end
	if key == "shift" then r:Verdict(turning, key .. ": Mouse Look still turning 3 s after the click") end
	r:Verdict(#opened > 0, ("%s: the %s click %s"):format(key, button,
		#opened > 0 and "did " .. table.concat(opened, ", ") or "did nothing seen"))
	r:Sub("Close any window it opened (Esc)")
	r:Sleep(4)
	return #opened > 0
end
local function AimClicks(r, asks)
	if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
	r:Keep("aimCentering", tostring(GetCVar("CursorFreelookCentering")))
	r:Keep("aimSoft", tostring(GetCVar("SoftTargetInteract")))
	pcall(SetCVar, "CursorFreelookCentering", "1")
	pcall(SetCVar, "SoftTargetInteract", "3")
	r:Verdict(AimBind(r, true), "left = INTERACTMOUSEOVER, right = INTERACTTARGET while turning, out of a fight")
	AimDots(true)
	for _, ask in ipairs(asks) do AimClick(r, ask[1], ask[2], ask[3]) end
	AimDots(false)
	AimBind(r, false)
end
-- The built box: you get there first (the pointer's still yours, no time
-- limit), then the click through Mouse Look itself.
local function BuiltClick(r, key, there, find, button)
	r:WaitFor(there .. " Then click Ready.", { buttons = { "Ready" },
		check = function() return ns.AimAutoReady end }) -- (set by the offline stand-in only)
	if InCombatLockdown() then ns.TestSteps.Need(r, "outOfFight") end
	return AimClick(r, key, button or "LEFT", find, true)
end
-- A left button held while turning mustn't walk you (the user, 2026-12-23).
local function HoldLeft(r, label)
	ns.MouseLookSet(true, true)
	r:Prompt("HOLD the LEFT mouse button for 2 seconds, then let go", "don't touch the movement keys", nil, nil, false)
	local started, downAt, held, most, unread = GetTime(), nil, 0, 0, false
	while GetTime() - started < 30 do
		r:Sleep(0.05)
		if IsMouseButtonDown("LeftButton") then
			downAt = downAt or GetTime()
			held = GetTime() - downAt
			local speed = ns.TestSteps.Num(GetUnitSpeed("player"))
			if not speed then unread = true elseif speed > most then most = speed end
		elseif downAt then
			break
		end
	end
	ns.MouseLookSet(false, true)
	if held < 1 then return r:Skip(label .. ": the left button wasn't held for a second in 30 s") end
	if unread then return r:Skip(label .. ": your speed was unreadable") end
	r:Verdict(most == 0, ("%s: left held %.1f s, your top speed %.1f (0 wanted)"):format(label, held, most))
end
-- The mouse as a gamepad (2026-12-27; ledger Tools/tests/mouse-gamepad.md): padjump, padscan, padclick.
-- What has the mouse: "world", or the frame's name (GetDebugName: its parents too).
local function PadName(frame)
	if not frame or frame == WorldFrame then return "world" end
	local ok, name = pcall(function() return frame:GetDebugName() end)
	return ok and name and not (issecretvalue and issecretvalue(name)) and tostring(name) or "a frame with no readable name"
end
-- The pointer's place as shares of the screen, across and up.
local function PadPointer()
	local Num, scale = ns.TestSteps.Num, UIParent:GetEffectiveScale()
	local x, y = GetCursorPosition()
	x, y = Num(x), Num(y)
	if not (x and y) then return nil end
	return x / scale / UIParent:GetWidth(), y / scale / UIParent:GetHeight()
end
local function PadAt()
	local x, y = PadPointer()
	return x and ("%.0f%% across, %.0f%% up"):format(x * 100, y * 100) or "unreadable"
end
-- One start of the game's turning with the hand off the mouse: how far it turned you by itself (degrees, or nil).
-- slow: both turning speeds at 0.1 for the start's own frame.
local function PadTurn(r, label, center, slow)
	local Num = ns.TestSteps.Num
	pcall(SetCVar, "CursorFreelookCentering", center)
	local before, at = Num(GetPlayerFacing()), PadAt()
	if not before then return nil end
	if slow then
		speedWas = { yaw = GetCVar("cameraYawMoveSpeed"), pitch = GetCVar("cameraPitchMoveSpeed") }
		r:Keep("padYaw", speedWas.yaw)
		r:Keep("padPitch", speedWas.pitch)
		pcall(SetCVar, "cameraYawMoveSpeed", "0.1")
		pcall(SetCVar, "cameraPitchMoveSpeed", "0.1")
	end
	local low = GetCVar("cameraYawMoveSpeed")
	MouselookStart()
	r:Sleep(0.05)
	PutSpeedsBack()
	r:Sleep(0.6)
	local after, foci = Num(GetPlayerFacing()), PadName(ns.MouseFocus())
	StopLook()
	r:Sleep(0.3)
	if not after then return nil end
	local turned = math.deg((after - before + math.pi) % (2 * math.pi) - math.pi)
	r:Log(("%s: turned %.1f deg; pointer before %s, after %s; speed at the start %s, now %s; the mouse on %s"):format(label,
		turned, at, PadAt(), tostring(low), tostring(GetCVar("cameraYawMoveSpeed")), foci))
	return turned
end
-- The pointer at the left edge and still for 0.8 s (asked only when it isn't).
local function PadEdge(r)
	local lastX, lastY, since
	local function Still()
		local x, y = PadPointer()
		if not x then return false end
		if x ~= lastX or y ~= lastY then lastX, lastY, since = x, y, GetTime() end
		return x < 0.12 and GetTime() - since >= 0.8
	end
	local x = PadPointer()
	if x and x < 0.12 then
		r:Sleep(1)
		return
	end
	r:WaitFor("Move the pointer to the LEFT EDGE of the screen, then take your hand off the mouse", { check = Still })
end
-- The right button of Clicks on Gamepad (MouseLook.lua): how often its attack button ran, and when in a fight.
local pad = { pressed = 0, inFight = 0 }
local function PadHook()
	local button = _G.CinematicMouseLookAttack
	if not button or pad.hooked then return button ~= nil end
	pad.hooked = true
	button:HookScript("OnClick", function(_, _, down)
		if down then return end
		pad.pressed = pad.pressed + 1
		if InCombatLockdown() then pad.inFight = pad.inFight + 1 end
	end)
	return true
end
-- A screen-wide frame under the interface that only the mouse's movement reaches (UI/CursorHide.lua's way), and the
-- frame our cursor picture is set from.
local function PadCover()
	if pad.cover then return pad.cover end
	pad.icon = CreateFrame("Frame")
	local cover = CreateFrame("Frame", nil, WorldFrame)
	cover:SetAllPoints(WorldFrame)
	cover:SetFrameStrata("BACKGROUND")
	cover:SetFrameLevel(0)
	if cover.EnableMouseMotion then cover:EnableMouseMotion(true) end
	if cover.EnableMouseClicks then cover:EnableMouseClicks(false) end
	if cover.SetPropagateMouseClicks then cover:SetPropagateMouseClicks(true) end
	cover:Hide()
	pad.cover = cover
	return cover
end
local function PadOff()
	if pad.cover then
		pad.cover:Hide()
		pad.icon:SetScript("OnUpdate", nil)
		pcall(ResetCursor)
	end
	if pad.ticker then pad.ticker:Cancel() pad.ticker = nil end
	if pad.watcher then pad.watcher:UnregisterAllEvents() end
	if ns.MouseLookApply and not InCombatLockdown() then ns.MouseLookApply() end -- (Clicks as you had it)
end
local function PadThing()
	if not AimYes(UnitExists, "mouseover") then return "nothing" end
	if AimYes(UnitIsDead, "mouseover") then return "body" end
	return AimYes(UnitCanAttack, "player", "mouseover") and "enemy" or "friend"
end
-- The first right click with `thing` under the pointer ("off": on nothing), and what came of it.
local function PadAsk(r, thing, words, wants, fight, button)
	button = button or "RightButton"
	local got = { events = {} }
	pad.watcher = pad.watcher or CreateFrame("Frame")
	pcall(pad.watcher.RegisterEvent, pad.watcher, "GLOBAL_MOUSE_DOWN")
	pcall(pad.watcher.RegisterEvent, pad.watcher, "UI_ERROR_MESSAGE")
	for event in pairs(wants) do pcall(pad.watcher.RegisterEvent, pad.watcher, event) end
	pad.watcher:SetScript("OnEvent", function(_, event, a, b)
		if event == "GLOBAL_MOUSE_DOWN" then
			if a ~= button then return end
			local on = PadThing()
			r:Log(("  " .. (button == "LeftButton" and "LEFT" or "RIGHT") .. " CLICK on %s | binding %s | the mouse on %s | turning %s | in a fight %s | %s"):format(on,
				tostring(GetBindingAction("BUTTON2", true)), PadName(ns.MouseFocus()), tostring(IsMouselooking()),
				tostring(InCombatLockdown()), AimUnits()))
			local right = on == thing or thing == "off" and (on == "nothing" or on == "friend")
			if right and not got.at and (not fight or InCombatLockdown()) then
				got.at, got.pressed, got.inFight, got.restarts = GetTime(), pad.pressed, pad.inFight,
					select(4, ns.MouseLookLastChange()) or 0
			end
			return
		end
		if got.at and GetTime() - got.at < 3 then
			got.events[#got.events + 1] = event
			got.did = got.did or wants[event] or false
			r:Log(("  +%.2f %s %s %s"):format(GetTime() - got.at, event, AimShow(a), AimShow(b)))
		end
	end)
	local answer = r:WaitFor(words, { buttons = { "Can't do it" }, check = function()
		return got.at and GetTime() - got.at > 2.5 and "clicked" end })
	pad.watcher:UnregisterAllEvents()
	if answer ~= "clicked" then
		r:Skip("no click on the " .. thing)
		return false
	end
	if fight then got.did = pad.inFight > got.inFight end
	r:Log(("%s: our attack button ran %d times, %d in a fight; the game ended the turning %d times; let go by %s"):format(thing,
		pad.pressed - got.pressed, pad.inFight - got.inFight, (select(4, ns.MouseLookLastChange()) or 0) - got.restarts,
		tostring((ns.MouseLookWhy()))))
	r:Verdict(got.did, ("%s%s click on the %s: %s"):format(fight and "in the fight, " or "", button == "LeftButton" and "left" or "right", thing,
		#got.events > 0 and table.concat(got.events, ", ") or got.did and "our button ran" or "nothing came"))
end
-- Everything the aim steps changed, back (in a fight: when it ends).
local function AimBack(extra)
	AimDots(false)
	if aimWatcher then aimWatcher:UnregisterAllEvents() end
	PadOff()
	if extra.padYaw then pcall(SetCVar, "cameraYawMoveSpeed", extra.padYaw) end
	if extra.padPitch then pcall(SetCVar, "cameraPitchMoveSpeed", extra.padPitch) end
	local function Back()
		PadOff()
		if _G.SetMouselookOverrideBinding then
			for button in pairs(AIM_BUTTONS) do pcall(SetMouselookOverrideBinding, button, nil) end
			pcall(SetMouselookOverrideBinding, "BUTTON3", nil) -- (mltarget's second try)
		end
		if extra.aimCentering then pcall(SetCVar, "CursorFreelookCentering", extra.aimCentering) end
		if extra.aimSoft then pcall(SetCVar, "SoftTargetInteract", extra.aimSoft) end
	end
	if not InCombatLockdown() then return Back() end
	local waiter = CreateFrame("Frame")
	waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
	waiter:SetScript("OnEvent", function(self) self:UnregisterAllEvents() Back() end)
end

-- Where a click lands against the cursor you see (the user, 2026-12-28: "after using this mode my cursor gets offset, the
-- cursor has to be higher to click where I want"; mouse-gamepad.md Q23). No call reads where the cursor is drawn (rule
-- forever.mouselook.centered-height-live), so you put its tip on a cross and click: the click's own place against the
-- cross is the offset. Over the settings window too. world: the click goes through the cross to the world, so the
-- cursor stays the world's own (over a frame the game puts up another). Returns across, up (UI units; up below 0: the click landed lower).
local cross
local function CrossOff()
	if not cross then return end
	cross:Hide()
	cross.ears:UnregisterAllEvents()
	ns.SetOnUpdate(cross.ears, nil) -- (stopped with the sword up)
end
local function CrossClick(r, label, words, world)
	if not cross then
		cross = CreateFrame("Button", nil, UIParent)
		cross:SetFrameStrata("TOOLTIP")
		cross:SetSize(300, 300)
		cross:SetPoint("CENTER", UIParent, "BOTTOMLEFT", UIParent:GetWidth() * 0.25, UIParent:GetHeight() * 0.4)
		local back = cross:CreateTexture(nil, "BACKGROUND")
		back:SetAllPoints()
		back:SetColorTexture(0, 0, 0, 0.7)
		for _, size in ipairs({ { 41, 1 }, { 1, 41 } }) do
			local line = cross:CreateTexture(nil, "ARTWORK")
			line:SetColorTexture(1, 1, 1, 1)
			line:SetSize(size[1], size[2])
			line:SetPoint("CENTER")
		end
		cross.ears = CreateFrame("Frame")
	end
	local Num, x, y = ns.TestSteps.Num, nil, nil
	local function Down()
		local scale = UIParent:GetEffectiveScale()
		local atX, atY = GetCursorPosition()
		atX, atY = Num(atX), Num(atY)
		if not (atX and atY) then return end
		atX, atY = atX / scale, atY / scale
		-- (A click elsewhere, on the kit's box say, is not one on the cross.)
		if math.abs(atX - UIParent:GetWidth() * 0.25) > 150 or math.abs(atY - UIParent:GetHeight() * 0.4) > 150 then return end
		x, y = atX, atY
	end
	cross:EnableMouse(not world)
	if world then
		cross.ears:SetScript("OnEvent", function(_, _, button) if button == "LeftButton" then Down() end end)
		cross.ears:RegisterEvent("GLOBAL_MOUSE_DOWN")
	else
		cross:SetScript("OnMouseDown", Down)
	end
	cross:Show()
	r:WaitFor(words or "Put the TIP of the cursor on the middle of the white cross and LEFT click",
		{ check = function() return x ~= nil end })
	cross:SetScript("OnMouseDown", nil)
	CrossOff()
	if not x then return nil end
	local dx, dy = x - UIParent:GetWidth() * 0.25, y - UIParent:GetHeight() * 0.4
	r:Log(("cross, %s: the click landed %.1f across, %.1f up from where the tip was put; centering %s, sticky %s, height %s, size %s, hardware %s, aim picture %s"):format(
		label, dx, dy, tostring(GetCVar("CursorFreelookCentering")), tostring(GetCVar("CursorStickyCentering")),
		tostring(GetCVar("CursorCenteredYPos")), tostring(GetCVar("cursorSizePreferred")), tostring(GetCVar("HardwareCursor")),
		tostring(ns.MouseLookAimCursor and ns.MouseLookAimCursor())))
	return dx, dy
end
-- Your right button pressed and let go, once.
local function RightOnce(r, words)
	local up = false
	cross.ears:SetScript("OnEvent", function(_, _, button) if button == "RightButton" then up = true end end)
	cross.ears:RegisterEvent("GLOBAL_MOUSE_UP")
	r:WaitFor(words, { check = function() return up end })
	CrossOff()
	r:Sleep(0.5)
end
-- Mouse Look on and really used: the camera turned by the mouse (or 4 s, where the facing can't be read).
local function UseLook(r)
	if not KeyTo(r, true) then return false end
	local Num, start = ns.TestSteps.Num, GetTime()
	local from = Num(GetPlayerFacing())
	r:WaitFor("Turn the camera with the mouse, a big turn", { check = function()
		local now = Num(GetPlayerFacing())
		if not (from and now) then return GetTime() - start > 4 end
		return math.abs((now - from + math.pi) % (2 * math.pi) - math.pi) > 0.7
	end })
	return IsMouselooking() and true or false
end

ns.TestKit.Define({
	name = "freelook",
	key = "freeLookTest",
	title = "Turning with no button held",
	about = "what the game does with the camera turned by the mouse alone: out of a fight, in one, and with clicks",
	needs = "Out of a fight, next to a mob you can hit (a training dummy does)",
	gamepad = false,
	settings = { "vignette", "vignetteAlways", "vignetteStrength", "visualEffects", "screenEffectsPage", "cameraModes",
		"shoulderCam", "tabOn:Shoulder Cam/page:mouselook", "mouseLookComeBack", "mouseLookLetGo", "mouseLookClicks",
		"mouseLookHeight", "mouseLookBig", "mouseLookAim", "mouseLookEffect", "mouseLookVignette", "mouseLookBars",
		"mouseLookHaze", "mouseLookGlow" },
	cvars = { "CursorFreelookCentering", "CursorStickyCentering", "CursorCenteredYPos", "cursorSizePreferred", "SoftTargetInteract", "SoftTargetEnemy",
		"cameraYawMoveSpeed", "cameraPitchMoveSpeed", "test_cameraOverShoulder",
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
		CrossOff()
		if extra.stickyWas then pcall(SetCVar, "CursorStickyCentering", extra.stickyWas) end
		AimBack(extra)
		PutSpeedsBack()
		pcall(ns.CallCameraFunction, "MoveViewRightStop")
		pcall(ns.CallCameraFunction, "MoveViewLeftStop")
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
			proven = "q95bd, 2026-12-27: each Clicks pick by its button, every line clear, four shots",
			run = function(r)
			LookReady(r)
			local ok, err = pcall(ns.OpenOptions, "Controls")
			r:Sleep(0.6)
			local page = ns.controlsPage
			if not (ok and page and page.MOUSE_LOOK_TAB) then
				return r:Fail("the Controls page didn't open: " .. tostring(err or "no Mouse Look tab"))
			end
			page.Pick(page.MOUSE_LOOK_TAB)
			r:Sleep(0.4)
			local tab, panel = ns.mouseLookTab, SettingsPanel or UIParent
			local function Clear(frame, name)
				local hits = frame and frame:IsVisible() and r:Overlaps(frame, panel)
				r:Verdict(hits and #hits == 0, ("%s shown, nothing over it (%s)"):format(name,
					hits and table.concat(hits, ", ") or "not shown"))
			end
			Clear(tab and tab.first, "the key's first button")
			Clear(tab and tab.second, "the key's second button")
			r:Verdict(tab and tab.row == nil, "no Show in row on the tab")
			tab.P.moreOpen = true
			-- The page scrolled to `at` (nil: its end).
			local function ScrollTo(line, at)
				local scroll = line
				while scroll and scroll.GetObjectType and scroll:GetObjectType() ~= "ScrollFrame" do scroll = scroll:GetParent() end
				if not (scroll and scroll.SetVerticalScroll) then return end
				scroll:SetVerticalScroll(at or tonumber(scroll:GetVerticalScrollRange()) or 0)
				r:Sleep(0.1)
			end
			-- (Each pick made by its own button, as a player would; every line that's up with nothing over it.)
			local function Pick(bar, value) -- (bar: its setting)
				for _, button in ipairs(tab.P.controls[bar].buttons) do
					if button.value == value then button:Click() end
				end
				tab.picture.Stop()
				r:Sleep(0.3)
			end
			for _, each in ipairs({ { "off", "none" }, { "left", "vignette" }, { "pad", "glow" } }) do
				local mode, effect = each[1], each[2]
				Pick("mouseLookClicks", mode)
				Pick("mouseLookEffect", effect)
				r:Verdict(ns.db.mouseLookClicks == mode and ns.db.mouseLookEffect == effect,
					("clicked %s and %s: Clicks is %s, Screen effect is %s"):format(mode, effect, tostring(ns.db.mouseLookClicks),
						tostring(ns.db.mouseLookEffect)))
				ScrollTo(tab.clicks, 0)
				Clear(tab.clicks, mode .. ": Clicks")
				Clear(tab.effect, mode .. ": Screen effect")
				if effect ~= "none" then Clear(tab.strengths[effect], mode .. ": Strength") end
				r:Shot("the Mouse tab, Clicks on " .. mode, { behind = panel })
				for name, want in pairs({ height = mode ~= "off", size = mode ~= "off", aim = mode == "pad" }) do
					-- (Under More the page is longer than the window: qbc3c read Aim help cut off by 4 px.)
					if name ~= "height" then ScrollTo(tab.clicks) end
					if name == "height" then ScrollTo(tab.clicks, 0) end
					if want then Clear(tab[name], ("%s: %s"):format(mode, name))
					else r:Verdict(not tab[name]:IsVisible(), ("%s: no %s line"):format(mode, name)) end
				end
				ScrollTo(tab.clicks)
				if mode == "pad" then r:Shot("the Mouse tab, scrolled to More", { behind = panel }) end
			end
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
		-- (Mouse Look smoothing, asked 2026-12-17: smoothing needs the mouse's movement
		-- readable while the game holds the mouselook. Retail's rule says GetCursorDelta
		-- reads nothing while a button drags the camera; whether it does in Mouse Look,
		-- and on Forever, is the one thing this reads. One real action: move the mouse.)
		{ key = "mlmove", title = "is the mouse's movement readable in Mouse Look", seconds = 12,
			run = function(r)
			LookReady(r)
			local names = {}
			for _, name in ipairs({ "GetCursorDelta", "GetMouseDelta", "GetCursorMovement", "GetMouseMotion" }) do
				names[#names + 1] = name .. "=" .. tostring(type(_G[name]))
			end
			r:Log("functions: " .. table.concat(names, ", "))
			local Delta = _G.GetCursorDelta
			local took = KeyTo(r, true)
			r:Verdict(took ~= nil, "Mouse Look on after " .. Took(took))
			local sum = { dx = 0, dy = 0, frames = 0, moved = 0, posMoved = 0, errors = 0, max = 0 }
			local lastX, lastY = GetCursorPosition()
			local sampler = CreateFrame("Frame")
			sampler:SetScript("OnUpdate", function()
				sum.frames = sum.frames + 1
				if Delta then
					local ok, dx, dy = pcall(Delta)
					if not ok then
						sum.errors = sum.errors + 1
					else
						dx, dy = tonumber(dx) or 0, tonumber(dy) or 0
						sum.dx, sum.dy = sum.dx + math.abs(dx), sum.dy + math.abs(dy)
						if dx ~= 0 or dy ~= 0 then sum.moved = sum.moved + 1 end
						sum.max = math.max(sum.max, math.abs(dx), math.abs(dy))
					end
				end
				local x, y = GetCursorPosition()
				if x ~= lastX or y ~= lastY then sum.posMoved, lastX, lastY = sum.posMoved + 1, x, y end
			end)
			-- (qc5dd read 0 deltas after a timed 3 s, but nothing proved the mouse moved then:
			-- it now ends on your left click, so the sampling covered a mouse you were moving.)
			local clicked
			local clickWatch = CreateFrame("Frame")
			clickWatch:RegisterEvent("GLOBAL_MOUSE_UP")
			clickWatch:SetScript("OnEvent", function(_, _, button) if button == "LeftButton" then clicked = GetTime() end end)
			local start = GetTime()
			local got = r:WaitFor("Move the mouse left and right so the camera turns, then LEFT-click once", { check = function()
				return clicked and "clicked" or GetTime() - start > 20 and "no click in 20 s"
			end })
			clickWatch:UnregisterAllEvents()
			sampler:SetScript("OnUpdate", nil)
			if got ~= "clicked" then
				KeyTo(r, false)
				return r:Skip("no left click seen in 20 s: nothing proves the mouse moved")
			end
			r:Log(("sampled %.1f s of you moving the mouse (ended by your click)"):format(clicked - start))
			r:Log(("frames %d: GetCursorDelta read %s | frames with a delta %d, sum |x| %.1f, sum |y| %.1f, biggest %.1f, errors %d | " ..
				"frames the cursor position changed %d | still turning %s"):format(sum.frames, Delta and "there" or "missing",
				sum.moved, sum.dx, sum.dy, sum.max, sum.errors, sum.posMoved, tostring(IsMouselooking())))
			r:Verdict(Delta ~= nil and sum.moved > 0,
				("the mouse's movement readable in Mouse Look: %d frames with a delta"):format(sum.moved))
			KeyTo(r, false)
		end },
		-- (Probe 2 for Mouse Look smoothing, 2026-12-17. qcd6b: GetCursorDelta reads the mouse in
		-- Mouse Look. The game still turns the camera by the whole move, so smoothing means
		-- cutting that turn and driving it ourselves. Blizzard's Mouse Look Speed slider IS
		-- cameraYawMoveSpeed (pitch = half of it, Controls.lua), the same CVar the MoveView
		-- calls multiply. Two questions in one run, one real action (move the mouse, click):
		--  A the game's own turn per mouse pixel with the CVar normal and with it low, the
		--    two swapped every 2 s while you turn the mouse (your facing turns with the camera);
		--  B with it low and the mouse still: a MoveView drive at 1x and at a big multiplier
		--    (deg/s over the low CVar), the turn it makes read from your facing.)
		{ key = "mlsmooth", title = "can the game's mouse turn be cut and driven by us", seconds = 40,
			run = function(r)
			LookReady(r)
			local LOW = 10
			local yaw, pitch = GetCVar("cameraYawMoveSpeed"), GetCVar("cameraPitchMoveSpeed")
			speedWas = speedWas or { yaw = yaw, pitch = pitch }
			r:Log(("CVars before: cameraYawMoveSpeed %s, cameraPitchMoveSpeed %s, mouseSpeed %s, enableMouseSpeed %s"):format(
				tostring(yaw), tostring(pitch), tostring(GetCVar("mouseSpeed")), tostring(GetCVar("enableMouseSpeed"))))
			if GetPlayerFacing() == nil then return r:Skip("no facing to read here") end
			local Delta = _G.GetCursorDelta
			if not Delta then return r:Fail("no GetCursorDelta") end
			local took = KeyTo(r, true)
			r:Verdict(took ~= nil, "Mouse Look on after " .. Took(took))
			local function SetLow(low)
				local v = low and LOW or speedWas.yaw
				pcall(SetCVar, "cameraYawMoveSpeed", v)
				pcall(SetCVar, "cameraPitchMoveSpeed", low and LOW / 2 or speedWas.pitch)
			end
			local TWO_PI = 2 * math.pi
			local function Diff(now, was)
				local d = now - was
				if d > math.pi then d = d - TWO_PI elseif d < -math.pi then d = d + TWO_PI end
				return d
			end
			-- A: two windows, swapped every 2 s; px = the mouse's sideways pixels, turn = facing, radians.
			local win = { normal = { px = 0, turn = 0, frames = 0 }, low = { px = 0, turn = 0, frames = 0 } }
			local cur, lastFacing = "normal", GetPlayerFacing()
			local sampler = CreateFrame("Frame")
			sampler:SetScript("OnUpdate", function()
				local f = GetPlayerFacing()
				local ok, dx = pcall(Delta)
				local w = win[cur]
				w.frames = w.frames + 1
				if f and lastFacing then w.turn = w.turn + math.abs(Diff(f, lastFacing)) end
				if ok then w.px = w.px + math.abs(tonumber(dx) or 0) end
				lastFacing = f
			end)
			local clicked
			local clickWatch = CreateFrame("Frame")
			clickWatch:RegisterEvent("GLOBAL_MOUSE_UP")
			clickWatch:SetScript("OnEvent", function(_, _, button) if button == "LeftButton" then clicked = GetTime() end end)
			local start = GetTime()
			local got = r:WaitFor("Turn the mouse left and right steadily for about 10 seconds, then LEFT-click once", { check = function()
				local t = GetTime() - start
				local want = (math.floor(t / 2) % 2 == 1) and "low" or "normal"
				if want ~= cur then
					cur = want
					SetLow(want == "low")
				end
				return clicked and "clicked" or t > 30 and "no click in 30 s"
			end })
			clickWatch:UnregisterAllEvents()
			sampler:SetScript("OnUpdate", nil)
			SetLow(true)
			r:Log(("CVars with the low value set: cameraYawMoveSpeed %s (asked %d), cameraPitchMoveSpeed %s"):format(
				tostring(GetCVar("cameraYawMoveSpeed")), LOW, tostring(GetCVar("cameraPitchMoveSpeed"))))
			if got ~= "clicked" then
				PutSpeedsBack()
				KeyTo(r, false)
				return r:Skip("no left click seen in 30 s: nothing proves the mouse moved")
			end
			local function PerPx(w) return w.px > 0 and w.turn * 180 / math.pi / w.px or 0 end
			for _, name in ipairs({ "normal", "low" }) do
				local w = win[name]
				r:Log(("A %s: %d frames, mouse %.0f px, facing turned %.1f deg, %.4f deg per px"):format(name, w.frames, w.px,
					w.turn * 180 / math.pi, PerPx(w)))
			end
			if win.normal.px < 50 or win.low.px < 50 then
				r:Skip(("A: too little mouse in one window to compare (normal %.0f px, low %.0f px, 50 wanted each)"):format(
					win.normal.px, win.low.px))
			else
				local ratio = PerPx(win.low) / math.max(PerPx(win.normal), 1e-9)
				r:Verdict(ratio <= 0.25, ("A: with the CVar at %d the game's mouse turn per pixel is %.0f%% of normal (25%% or less wanted)"):
					format(LOW, ratio * 100))
			end
			-- B: the mouse is still now; the CVar low; our drive at 1x and at a big multiplier.
			r:Sleep(0.5)
			local function Drive(mult)
				ns.CallCameraFunction("MoveViewRightStart", mult)
				r:Sleep(0.3)
				local f0, t0, turned = GetPlayerFacing(), GetTime(), 0
				local last = f0
				local s2 = CreateFrame("Frame")
				s2:SetScript("OnUpdate", function()
					local f = GetPlayerFacing()
					if f and last then turned = turned + Diff(f, last) end
					last = f
				end)
				r:Sleep(1)
				s2:SetScript("OnUpdate", nil)
				local seconds = GetTime() - t0
				ns.CallCameraFunction("MoveViewRightStop")
				r:Sleep(0.3)
				return turned * 180 / math.pi / seconds
			end
			local low = tonumber(GetCVar("cameraYawMoveSpeed")) or LOW
			for _, mult in ipairs({ 1, 18 }) do
				local rate = Drive(mult)
				local expect = mult * low
				r:Log(("B: MoveViewRightStart(%g) with the CVar at %g: your facing turned %.1f deg/s (the CVar times the multiplier: %.1f)"):
					format(mult, low, rate, expect))
				if mult == 18 then
					r:Verdict(math.abs(math.abs(rate) - expect) <= expect * 0.3,
						("B: a %gx drive at the low CVar turned %.1f deg/s, %.1f wanted (30%% off at most)"):format(mult, math.abs(rate), expect))
				end
			end
			PutSpeedsBack()
			r:Log(("CVars put back: cameraYawMoveSpeed %s, cameraPitchMoveSpeed %s"):format(tostring(GetCVar("cameraYawMoveSpeed")),
				tostring(GetCVar("cameraPitchMoveSpeed"))))
			KeyTo(r, false)
		end },
		-- (Probe 3 for Mouse Look smoothing, 2026-12-17. q3b35: the mouse's movement is NOT
		-- readable while the game turns (0 px with 467 deg turned), but your facing turns with
		-- the camera, so the facing is the sensor: with the CVar low the game's own turn is
		-- g = low/normal of the mouse's, so input = (facing rate - our drive) / g; it's
		-- smoothed (tau) and the difference driven with MoveView (c measured first: q3b35
		-- read about half the CVar x multiplier). Guards: the drive is clamped, a runaway
		-- (900 deg/s on 5 frames) stops it, 30 s cap, the CVars always put back.
		-- One real action: flick the mouse left and right ~15 s (the first 5 s the game's
		-- own turn for comparison, then ours), then left-click.)
		{ key = "mlsensor", title = "facing as the sensor: smoothing the mouse's turn", seconds = 45,
			run = function(r)
			LookReady(r)
			local LOW, TAU, MAXD, PLAIN_S = 10, 0.08, 300, 5
			local yaw, pitch = GetCVar("cameraYawMoveSpeed"), GetCVar("cameraPitchMoveSpeed")
			speedWas = speedWas or { yaw = yaw, pitch = pitch }
			local normal = tonumber(speedWas.yaw) or 100
			local g = LOW / normal
			if GetPlayerFacing() == nil then return r:Skip("no facing to read here") end
			if InCombatLockdown() then return r:Skip("out of a fight only") end
			local took = KeyTo(r, true)
			r:Verdict(took ~= nil, "Mouse Look on after " .. Took(took))
			local TWO_PI = 2 * math.pi
			local RAD = math.pi / 180
			local function Diff(now, was)
				local d = now - was
				if d > math.pi then d = d - TWO_PI elseif d < -math.pi then d = d + TWO_PI end
				return d
			end
			local function Stops()
				ns.CallCameraFunction("MoveViewRightStop")
				ns.CallCameraFunction("MoveViewLeftStop")
			end
			-- c: the drive's turn over CVar x multiplier, measured with the mouse still.
			-- (qbf2a: at the start, before any turning, an 18x drive turned the facing 0.0 deg/s;
			-- q3b35's, after you had turned the mouse, 52 to 58%. So it's read at the start for
			-- the log only, 0.55 is used if it reads nothing, and read again at the end.)
			local function Calibrate()
				pcall(SetCVar, "cameraYawMoveSpeed", LOW)
				r:Sleep(0.3)
				local last = GetPlayerFacing()
				local turned, secs = 0, 0
				local cal = CreateFrame("Frame")
				cal:SetScript("OnUpdate", function(_, dt)
					local f = GetPlayerFacing()
					if f and last then
						turned = turned + Diff(f, last)
						secs = secs + dt
					end
					last = f
				end)
				ns.CallCameraFunction("MoveViewRightStart", 18)
				r:Sleep(0.4)
				turned, secs = 0, 0
				r:Sleep(1)
				cal:SetScript("OnUpdate", nil)
				Stops()
				local rate = secs > 0 and turned / secs / RAD or 0
				return rate / (LOW * 18), rate
			end
			local c0, rate0 = Calibrate()
			r:Log(("calibration at the start: a 18x drive at the CVar %d turned %.1f deg/s: c = %.2f, turning %s"):format(LOW, rate0, c0,
				tostring(IsMouselooking())))
			local c = (c0 > 0.2 and c0 < 1.2) and c0 or 0.55
			r:Log(("the loop uses c = %.2f"):format(c))
			pcall(SetCVar, "cameraYawMoveSpeed", normal) -- (the first window is the game's own turn)
			r:Sleep(0.3)
			-- The loop.
			local S = { smooth = false, driveD = 0, s = 0, lastRate = 0, lastInput = 0, calls = 0, over = 0, runaway = false,
				plain = { dist = 0, rev = 0, dir = 0, frames = 0 }, ours = { dist = 0, rev = 0, dir = 0, frames = 0,
				jerkTotal = 0, jerkInput = 0, inputDist = 0, maxD = 0, maxRate = 0 }, trace = {}, nextTrace = 0 }
			local active = 0
			local function Drive(deg)
				if deg > MAXD then deg = MAXD elseif deg < -MAXD then deg = -MAXD end
				S.driveD = deg
				local mult = math.abs(deg) / (c * LOW)
				if mult < 0.02 then
					if active ~= 0 then Stops() S.calls = S.calls + 1 end
					active = 0
					S.driveD = 0
					return
				end
				local sign = deg > 0 and 1 or -1
				if active ~= sign then
					Stops()
					active = sign
				end
				ns.CallCameraFunction(sign > 0 and "MoveViewRightStart" or "MoveViewLeftStart", mult)
				S.calls = S.calls + 1
			end
			local t0, clicked = GetTime(), nil
			local last = GetPlayerFacing()
			local loop = CreateFrame("Frame")
			loop:SetScript("OnUpdate", function(_, dt)
				if dt <= 0 or S.runaway then return end
				local f = GetPlayerFacing()
				if not (f and last) then last = f return end
				local rate = Diff(f, last) / dt -- rad/s, the whole facing
				last = f
				local now = GetTime() - t0
				local win = S.smooth and S.ours or S.plain
				win.frames = win.frames + 1
				win.dist = win.dist + math.abs(rate) * dt
				local dir = rate > 30 * RAD and 1 or rate < -30 * RAD and -1 or 0
				if dir ~= 0 and dir ~= win.dir then
					if win.dir ~= 0 then win.rev = win.rev + 1 end
					win.dir = dir
				end
				if math.abs(rate) > 900 * RAD then
					S.over = S.over + 1
					if S.over >= 5 then S.runaway = true Drive(0) Stops() return end
				else
					S.over = 0
				end
				if not S.smooth then return end
				local own = rate - S.driveD * RAD -- what the game's own turn did this frame
				local input = own / g
				S.s = S.s + (input - S.s) * (1 - math.exp(-dt / TAU))
				local wantD = (S.s - own) / RAD
				Drive(wantD)
				win.jerkTotal = win.jerkTotal + math.abs(rate - S.lastRate)
				win.jerkInput = win.jerkInput + math.abs(S.s - S.lastInput)
				win.inputDist = win.inputDist + math.abs(input) * dt
				S.lastRate, S.lastInput = rate, S.s
				win.maxD = math.max(win.maxD, math.abs(S.driveD))
				win.maxRate = math.max(win.maxRate, math.abs(rate) / RAD)
				if now >= S.nextTrace and #S.trace < 160 then
					S.nextTrace = now + 0.1
					S.trace[#S.trace + 1] = ("%.1f s: game's own %.0f, input %.0f, smoothed %.0f, our drive %.0f, whole %.0f deg/s"):format(
						now, own / RAD, input / RAD, S.s / RAD, S.driveD, rate / RAD)
				end
			end)
			local clickWatch = CreateFrame("Frame")
			clickWatch:RegisterEvent("GLOBAL_MOUSE_UP")
			clickWatch:SetScript("OnEvent", function(_, _, button) if button == "LeftButton" then clicked = GetTime() end end)
			local got = r:WaitFor("Flick the mouse left and right for about 15 seconds, then LEFT-click once", { check = function()
				local t = GetTime() - t0
				if not S.smooth and t >= PLAIN_S then
					S.smooth = true
					pcall(SetCVar, "cameraYawMoveSpeed", LOW)
					r:Log(("--- %.1f s: the CVar to %d, our smoothing on"):format(t, LOW))
				end
				return S.runaway and "runaway" or clicked and "clicked" or t > 30 and "no click in 30 s"
			end })
			clickWatch:UnregisterAllEvents()
			-- The tail: the mouse still, our loop on for 2 s; the whole rate should die away.
			local tailRate
			if got == "clicked" then
				r:Sleep(1.5)
				tailRate = S.lastRate / RAD
				r:Sleep(0.5)
			end
			loop:SetScript("OnUpdate", nil)
			Drive(0)
			Stops()
			local c1, rate1 = 0, 0
			if not S.runaway then c1, rate1 = Calibrate() end
			r:Log(("calibration at the end (after your turning): an 18x drive turned %.1f deg/s: c = %.2f"):format(rate1, c1))
			r:Verdict(c1 > 0.2 and c1 < 1.2, ("the drive's factor c at the end = %.2f (0.2 to 1.2 expected; q3b35 read 0.52 to 0.58; at the start %.2f)"):format(c1, c0))
			PutSpeedsBack()
			r:Log(("CVars put back: cameraYawMoveSpeed %s, cameraPitchMoveSpeed %s; MoveView calls made %d"):format(
				tostring(GetCVar("cameraYawMoveSpeed")), tostring(GetCVar("cameraPitchMoveSpeed")), S.calls))
			for _, line in ipairs(S.trace) do r:Log("  " .. line) end
			local P, O = S.plain, S.ours
			r:Log(("plain window (the game's own turn): %d frames, turned %.0f deg, %d reversals, %.0f deg per reversal"):format(
				P.frames, P.dist / RAD, P.rev, P.rev > 0 and P.dist / RAD / P.rev or 0))
			r:Log(("our window: %d frames, turned %.0f deg (the sensor's input %.0f deg), %d reversals, %.0f deg per reversal, " ..
				"biggest drive %.0f deg/s, biggest whole rate %.0f deg/s"):format(O.frames, O.dist / RAD, O.inputDist / RAD, O.rev,
				O.rev > 0 and O.dist / RAD / O.rev or 0, O.maxD, O.maxRate))
			r:Log(("jerk (sum of the frame to frame rate change): the whole %.0f, the sensor's smoothed input %.0f deg/s"):format(
				O.jerkTotal / RAD, O.jerkInput / RAD))
			if got ~= "clicked" then
				return r:Fail(S.runaway and "runaway: the rate passed 900 deg/s on 5 frames, stopped" or "no left click in 30 s")
			end
			r:Verdict(not S.runaway, "no runaway (900 deg/s on 5 frames)")
			if O.frames < 60 or O.dist / RAD < 90 then
				return r:Skip(("too little turning in our window to judge (%d frames, %.0f deg; 60 frames and 90 deg wanted)"):format(
					O.frames, O.dist / RAD))
			end
			-- Distance kept: what you turned (the sensor's input) against what came out.
			local kept = O.inputDist > 0 and O.dist / O.inputDist or 0
			r:Verdict(kept > 0.7 and kept < 1.3, ("distance kept: the whole turn is %.0f%% of the sensor's input (70 to 130 wanted)"):format(kept * 100))
			-- Smoother: the whole rate changes less frame to frame than the sensor's raw feel would.
			r:Verdict(O.jerkTotal > 0 and O.jerkTotal <= O.jerkInput * 1.5 + 1e-9,
				("the whole rate's jerk is %.0f deg/s against the smoothed input's %.0f (1.5 times at most)"):format(O.jerkTotal / RAD, O.jerkInput / RAD))
			-- Same feel: your flicks cover about the same angle with our smoothing as with the game's own.
			if P.rev >= 3 and O.rev >= 3 then
				local ratio = (O.dist / O.rev) / math.max(P.dist / P.rev, 1e-9)
				r:Verdict(ratio > 0.5 and ratio < 2, ("a flick turns %.0f%% as far with ours as with the game's own (50 to 200 wanted)"):format(ratio * 100))
			else
				r:Log(("flicks too few to compare (plain %d, ours %d reversals, 3 wanted)"):format(P.rev, O.rev))
			end
			r:Verdict(tailRate ~= nil and math.abs(tailRate) < 10, ("the mouse still for 1.5 s: the whole rate %.1f deg/s (10 or less wanted)"):format(tailRate or 0))
			KeyTo(r, false)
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
		{ key = "mlcamword", title = "the Vignette row's rule camera:mouselook (the picker's word)", seconds = 8, run = function(r)
			LookReady(r)
			r:Set("visualEffects", true)
			r:Set("screenEffectsPage", true)
			r:Set("vignette", true)
			r:Set("vignetteAlways", false)
			r:Set("vignetteStrength", 0.5)
			ns.db.frameRules[EDGES] = "camera:mouselook"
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
			r:Shot("Mouse Look on, camera:mouselook, dark edges")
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
		{ key = "aimhover", title = "what Mouse Look points at: two dots, four ways", seconds = 75,
			proven = "q6714, 2026-12-22: with CursorFreelookCentering 1 the point is the orange dot; as it was, no mouseover",
			run = function(r)
			if ns.MouseLookWanted and ns.MouseLookWanted() then ns.MouseLookSet(false, true) end
			r:Keep("aimCentering", tostring(GetCVar("CursorFreelookCentering")))
			r:Log(("CursorFreelookCentering %s, CursorCenteredYPos %s, CursorStickyCentering %s, hover API %s"):format(
				tostring(GetCVar("CursorFreelookCentering")), tostring(GetCVar("CursorCenteredYPos")),
				tostring(GetCVar("CursorStickyCentering")), tostring(C_GamePad and C_GamePad.SetAllowHoverEventsWithFreeLook ~= nil)))
			AimDots(true)
			local total = 0
			-- (The hover call has no getter: its two ways last, never before the
			-- as-is ones, and the run's closing Reload gives the game's own back.)
			for _, way in ipairs({ { "asis", "0" }, { "centered", "1" }, { "asis+hover", "0", true },
				{ "centered+hover", "1", true } }) do
				pcall(SetCVar, "CursorFreelookCentering", way[2])
				if way[3] then r:Probe("SetAllowHoverEventsWithFreeLook(true)", C_GamePad.SetAllowHoverEventsWithFreeLook, true) end
				for _, dot in ipairs({ "WHITE", "ORANGE" }) do
					local hits = AimWindow(r, way[1] .. " " .. dot, 7,
						"Turn the camera with the mouse so a mob or NPC sits on the " .. dot .. " dot. Click nothing.")
					total = total + hits
				end
			end
			AimDots(false)
			pcall(SetCVar, "CursorFreelookCentering", "0")
			r:Verdict(total > 0, ("some way gave a mouseover unit while turning (%d looks)"):format(total))
		end },
		{ key = "aimclick", title = "click to talk and use while turning (in a town)", seconds = 90,
			proven = "qd095, 2026-12-22: a left click targeted a friendly NPC and opened a mailbox", run = function(r)
			AimClicks(r, {
				{ "npc", "LEFT", "Stand NEXT TO a friendly NPC. Turn the camera till they're on the ORANGE dot." },
				{ "object", "LEFT", "Stand NEXT TO a mailbox. Turn the camera till it's on the ORANGE dot." },
				{ "soft", "RIGHT", "Stand next to an NPC, facing them, but keep the ORANGE dot OFF them." },
			})
		end },
		{ key = "mltarget", title = "the same box: Shift + left click targets", seconds = 40,
			proven = "qc24b, 2026-12-23: a Shift + left click switched to the other enemy", run = function(r)
			LookReady(r)
			r:Set("mouseLookClicks", "left")
			if BuiltClick(r, "shift", "Find two enemies and target one (Tab).",
				"Turn the camera till the pointer is on the OTHER enemy, then HOLD SHIFT.", "SHIFT + LEFT") == false then
				-- (Told apart in the same run: the Shift binding not taken, or the game's action doing nothing.)
				if InCombatLockdown() then ns.TestSteps.Need(r, "outOfFight") end -- (blocked in a fight)
				r:Probe("middle button: TARGETMOUSEOVER", SetMouselookOverrideBinding, "BUTTON3", "TARGETMOUSEOVER")
				BuiltClick(r, "middle", "One more try, with the middle button. Target one enemy (Tab).",
					"Turn the camera till the pointer is on the OTHER enemy.", "MIDDLE")
				r:Probe("middle button: cleared", SetMouselookOverrideBinding, "BUTTON3", nil)
			end
		end },
		{ key = "mlloot", title = "the same box: loot", seconds = 40,
			proven = "q5643, 2026-12-22: a left click on a body opened the loot", run = function(r)
			LookReady(r)
			r:Set("mouseLookClicks", "left")
			BuiltClick(r, "corpse", "Kill a mob and stand by its body.", "Turn the camera till the pointer is on the body.")
		end },
		{ key = "mlclick", title = "the same box: talk", seconds = 40,
			proven = "q5643, 2026-12-22: the pointer centered and put back; a left click opened a vendor", run = function(r)
			LookReady(r)
			r:Set("mouseLookClicks", "left")
			local before = tostring(GetCVar("CursorFreelookCentering"))
			KeyTo(r, true)
			r:Verdict(GetCVar("CursorFreelookCentering") == "1", "Mouse Look on: the pointer centered")
			KeyTo(r, false)
			r:Verdict(tostring(GetCVar("CursorFreelookCentering")) == before,
				("Mouse Look off: your pointer setting back (%s)"):format(before))
			BuiltClick(r, "npc", "Walk up to a quest giver or vendor.", "Turn the camera till the game's pointer is on them.")
		end },
		{ key = "mlstill", title = "a held left click doesn't walk you, box off and on", seconds = 30,
			proven = "qfe6c: held 1.6 s and 2.3 s, speed 0.0", run = function(r)
			LookReady(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			r:Set("mouseLookClicks", "off")
			HoldLeft(r, "box off")
			r:Set("mouseLookClicks", "left")
			HoldLeft(r, "box on")
		end },
		{ key = "padjump", title = "does the view jump as Mouse Look starts", seconds = 20,
			proven = "qbb88, 2026-12-27: 58.8 deg from the left edge, 0.2 with the speed at 0.1 for the start", run = function(r)
			if ns.MouseLookWanted() then ns.MouseLookSet(false, true) end
			if not ns.TestSteps.Num(GetPlayerFacing()) then return r:Skip("no facing to read here (go outdoors)") end
			r:Keep("aimCentering", tostring(GetCVar("CursorFreelookCentering")))
			PadEdge(r)
			r:Prompt("Hands off the mouse", nil, nil, nil, true)
			local plain = PadTurn(r, "pointer not centered (the hand's check)", "0")
			local centered = PadTurn(r, "centered, as Mouse Look starts today", "1")
			PadEdge(r)
			r:Prompt("Hands off the mouse", nil, nil, nil, true)
			local slow = PadTurn(r, "centered, the turning speed at 0.1 for the start", "1", true)
			pcall(SetCVar, "CursorFreelookCentering", "0")
			if not (plain and centered and slow) then return r:Skip("the facing went unreadable") end
			if math.abs(plain) > 2 then return r:Fail(("the mouse moved by itself (%.1f deg): not judged"):format(plain)) end
			r:Pass(("read: the start turns you %.1f deg from the left edge, %s"):format(centered,
				math.abs(centered) > 2 and "the view jumps" or "no jump"))
			if math.abs(centered) > 2 then
				r:Verdict(math.abs(slow) <= 2, ("with the speed at 0.1 for the start: %.1f deg (2 at most)"):format(slow))
			end
		end },
		{ key = "padcursor", title = "the start holds still; the cursor's height and size", seconds = 30,
			proven = "qa810, 2026-12-27: low, high, low again as you saw it, 0.2 deg at the start, all put back", run = function(r)
			LookReady(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			local Num = ns.TestSteps.Num
			local was = { GetCVar("CursorCenteredYPos"), GetCVar("cursorSizePreferred"), GetCVar("cameraYawMoveSpeed") }
			r:Set("mouseLookClicks", "left")
			if Num(GetPlayerFacing()) then PadEdge(r) end -- (indoors: nothing to measure)
			local function Say(words) r:Prompt(words, "the game's cursor, in the middle of the screen: just watch it", nil, nil, true) end
			Say("Hands off the mouse. Find the cursor")
			local before = Num(GetPlayerFacing())
			-- (qbc3c: CineMode was off, Mouse Look never came on, and "turned 0.0" passed for nothing.)
			if not KeyTo(r, true) then return r:Fail("Mouse Look didn't come on: " .. tostring(ns.MouseLookBlocked())) end
			r:Sleep(0.5)
			r:Verdict(GetCVar("CursorFreelookCentering") == "1", "Mouse Look on, the cursor centered")
			r:Sleep(1.5)
			local after = Num(GetPlayerFacing())
			r:Log(("on: pointer %s, turning speed %s (yours %s)"):format(PadAt(), tostring(GetCVar("cameraYawMoveSpeed")),
				tostring(was[3])))
			if before and after then
				local turned = math.deg((after - before + math.pi) % (2 * math.pi) - math.pi)
				r:Verdict(math.abs(turned) <= 2, ("Mouse Look's start turned you %.1f deg from the edge (2 at most)"):format(turned))
			else
				r:Skip("the start: no facing to read here")
			end
			for _, height in ipairs({ 0.4, 0.7 }) do
				Say(height == 0.4 and "Now it should stand LOW" or "Now it should stand HIGH")
				r:Set("mouseLookHeight", height)
				ns.MouseLookApply()
				r:Sleep(3)
				local _, live = PadPointer()
				r:Log(("height %.2f: the setting %s, the pointer %s"):format(height, tostring(GetCVar("CursorCenteredYPos")), PadAt()))
				r:Verdict(live and math.abs(live - height) < 0.03 or false, ("the pointer stands at %d%%"):format(height * 100))
			end
			-- (Told apart in the same run, if it's still not seen: the key off and on at a new height, as you'd do it.)
			KeyTo(r, false)
			r:Set("mouseLookHeight", 0.4)
			Say("LOW again, the key pressed off and on")
			r:Sleep(0.5)
			KeyTo(r, true)
			r:Sleep(3)
			r:Log("the key off and on at 0.40: the pointer " .. PadAt())
			Say("Now it should be BIGGER")
			r:Set("mouseLookBig", true)
			ns.MouseLookApply()
			r:Sleep(2)
			r:Log("size: the setting " .. tostring(GetCVar("cursorSizePreferred")))
			KeyTo(r, false)
			r:Sleep(0.3)
			r:Verdict(tonumber(GetCVar("CursorCenteredYPos")) == tonumber(was[1]) and GetCVar("cursorSizePreferred") == was[2]
				and tonumber(GetCVar("cameraYawMoveSpeed")) == tonumber(was[3]),
				("off: your height, size and turning speed back (%s, %s, %s)"):format(tostring(was[1]), tostring(was[2]), tostring(was[3])))
			local _, said = r:WaitFor("Did the cursor go LOW, then HIGH, then LOW again?", { buttons = { "Yes, all", "Only the last",
				"Never moved" } })
			r:Verdict(said == "Yes, all", "you saw: " .. tostring(said))
		end },
		{ key = "padoffset", title = "does a click land where the cursor's tip is, after Mouse Look", seconds = 60,
			proven = "q8ba8, 2026-12-28: at the Normal size, on a frame, every way of ending it within 2.5 of your first click", run = function(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			-- (Your own picks, before LookReady puts the shipped ones: the report is with them.)
			local yours = {}
			for _, key in ipairs({ "mouseLookHeight", "mouseLookBig", "mouseLookEffect", "mouseLookAim" }) do yours[key] = ns.db[key] end
			local sticky = tostring(GetCVar("CursorStickyCentering"))
			r:Keep("stickyWas", sticky)
			r:Keep("aimCentering", tostring(GetCVar("CursorFreelookCentering")))
			LookReady(r)
			for key, value in pairs(yours) do r:Set(key, value) end
			r:Set("mouseLookClicks", "pad")
			r:Log(("yours: height %s, big %s, effect %s"):format(tostring(yours.mouseLookHeight), tostring(yours.mouseLookBig),
				tostring(yours.mouseLookEffect)))
			local baseX, baseY = CrossClick(r, "before any of it")
			if not baseX then return r:Fail("no click read") end
			-- Judged against your own first click: 6 is more than a hand's miss on a cross.
			local function Judge(label, words)
				local x, y = CrossClick(r, label, words)
				if not x then return r:Fail(label .. ": no click read") end
				r:Verdict(math.abs(x - baseX) <= 6 and math.abs(y - baseY) <= 6,
					("%s: off by %.1f across, %.1f up against your first click"):format(label, x - baseX, y - baseY))
			end
			-- (The two possible cures first: an offset that stays would spoil what comes after it.)
			pcall(SetCVar, "CursorStickyCentering", "0")
			if not UseLook(r) then return r:Fail("Mouse Look didn't stay on: " .. tostring(ns.MouseLookBlocked())) end
			KeyTo(r, false)
			Judge("key off, the game's sticky centering off")
			pcall(SetCVar, "CursorStickyCentering", sticky)
			pcall(SetCVar, "CursorFreelookCentering", "1")
			MouselookStart()
			r:Prompt("Turn the camera with the mouse", nil, nil, nil, false)
			r:Sleep(2.5)
			StopLook()
			r:Sleep(0.5)
			pcall(SetCVar, "CursorFreelookCentering", "0")
			Judge("the game's own turning, the centering put back 0.5 s after its end")
			UseLook(r)
			KeyTo(r, false)
			Judge("key off, as you play")
			UseLook(r)
			pcall(ns.OpenOptions, "Controls")
			r:Sleep(0.5)
			r:Log("let go by: " .. tostring(ns.MouseLookWhy()))
			Judge("let go for the settings window")
			r:Set("mouseLookHeight", 0.45)
			ns.MouseLookApply()
			r:Sleep(0.3)
			Judge("let go, then the height moved to 45%")
			KeyTo(r, false) -- (first: closing the window would start it again)
			ns.TestKit.CloseSettings()
			r:Sleep(0.3)
			Judge("all off: does it stay")
		end },
		{ key = "padoffsetbig", title = "the same on the world: Large, the aim picture, a right click", seconds = 60, proven = "q92fe, 2026-12-28: found the offset (13-14 right, 14-17 below), the size written clears it", run = function(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			local effect = ns.db.mouseLookEffect
			LookReady(r)
			r:Set("mouseLookEffect", effect)
			r:Set("mouseLookClicks", "pad")
			local baseX, baseY = CrossClick(r, "before any of it", nil, true)
			if not baseX then return r:Fail("no click read") end
			local off = false
			local function Judge(label, frame)
				local x, y = CrossClick(r, label, nil, not frame)
				if not x then return r:Fail(label .. ": no click read") end
				local good = math.abs(x - baseX) <= 6 and math.abs(y - baseY) <= 6
				off = off or not good
				r:Verdict(good, ("%s: off by %.1f across, %.1f up against your first click"):format(label, x - baseX, y - baseY))
			end
			-- The aim picture (the driver's own calls: SetCursor each frame, ResetCursor at the end) and a right click.
			if not UseLook(r) then return r:Fail("Mouse Look didn't stay on: " .. tostring(ns.MouseLookBlocked())) end
			local down = false
			cross.ears:SetScript("OnEvent", function(_, _, button) if button == "RightButton" then down = true end end)
			cross.ears:RegisterEvent("GLOBAL_MOUSE_UP")
			ns.SetOnUpdate(cross.ears, function() SetCursor("Interface\\Cursor\\Attack") end)
			r:WaitFor("RIGHT-press once, anywhere", { check = function() return down end })
			r:Sleep(0.5)
			ns.SetOnUpdate(cross.ears, nil)
			CrossOff()
			ResetCursor()
			KeyTo(r, false)
			Judge("the sword shown and a right click, then the key off")
			-- Large, as you had it at 07:40 that day.
			r:Set("mouseLookBig", true)
			if not UseLook(r) then return r:Fail("Mouse Look didn't stay on with Large") end
			r:Log("Large: the setting " .. tostring(GetCVar("cursorSizePreferred")))
			KeyTo(r, false)
			Judge("Large, then the key off")
			Judge("the same, on a frame", true)
			UseLook(r)
			r:Set("mouseLookBig", false)
			ns.MouseLookApply()
			r:Sleep(0.5)
			KeyTo(r, false)
			Judge("Large made Normal while on, then the key off")
			if not off then return r:Log("no offset seen: the ways to clear it not tried") end
			-- An offset: what clears it.
			local size = tostring(GetCVar("cursorSizePreferred"))
			ResetCursor()
			Judge("ResetCursor")
			pcall(SetCVar, "cursorSizePreferred", "0")
			r:Sleep(0.3)
			pcall(SetCVar, "cursorSizePreferred", size)
			Judge("the size setting written again")
		end },
		{ key = "padoffsetfix", title = "the cursor's tip after Mouse Look, the cure built", seconds = 60,
			proven = "q5e47, 2026-12-28: four ends within 3.3 of the first click, the size back; the plain turning wasn't off", run = function(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			local effect, size = ns.db.mouseLookEffect, tostring(GetCVar("cursorSizePreferred"))
			LookReady(r)
			r:Set("mouseLookEffect", effect)
			r:Set("mouseLookClicks", "pad")
			local baseX, baseY = CrossClick(r, "before any of it", nil, true)
			if not baseX then return r:Fail("no click read") end
			local function Judge(label, control)
				r:Log("the mouse on " .. PadName(ns.MouseFocus()))
				local x, y = CrossClick(r, label, nil, true)
				if not x then return r:Fail(label .. ": no click read") end
				local good = math.abs(x - baseX) <= 6 and math.abs(y - baseY) <= 6
				local line = ("%s: off by %.1f across, %.1f up against your first click"):format(label, x - baseX, y - baseY)
				if control then return r:Log("read: " .. line) end
				r:Verdict(good, line)
			end
			-- The game's own centered turning, nothing of ours after it: read, not judged (q5e47: not off, so not the cause alone).
			r:Keep("aimCentering", tostring(GetCVar("CursorFreelookCentering")))
			pcall(SetCVar, "CursorFreelookCentering", "1")
			r:Prompt("Turn the camera with the mouse", nil, nil, nil, false)
			MouselookStart()
			r:Sleep(2.5)
			MouselookStop()
			pcall(SetCVar, "CursorFreelookCentering", "0")
			r:Sleep(0.5)
			Judge("the game's own turning", true)
			if not UseLook(r) then return r:Fail("Mouse Look didn't stay on: " .. tostring(ns.MouseLookBlocked())) end
			RightOnce(r, "RIGHT-press once, anywhere")
			KeyTo(r, false)
			r:Sleep(0.3)
			Judge("a right click in it, then the key off")
			r:Set("mouseLookBig", true)
			UseLook(r)
			r:Set("mouseLookBig", false)
			ns.MouseLookApply()
			r:Sleep(0.5)
			KeyTo(r, false)
			r:Sleep(0.3)
			Judge("Large made Normal while on, then the key off")
			UseLook(r)
			pcall(ns.OpenOptions, "Controls")
			r:Sleep(0.5)
			r:Log("let go by: " .. tostring(ns.MouseLookWhy()))
			Judge("let go for the settings window")
			RightOnce(r, "RIGHT-drag the camera once, on the world, and let go")
			Judge("a right-drag while it's let go")
			KeyTo(r, false) -- (first: closing the window would start it again)
			ns.TestKit.CloseSettings()
			r:Sleep(0.5)
			r:Verdict(tostring(GetCVar("cursorSizePreferred")) == size and ns.db.savedCVars.cursorSizePreferred == nil,
				"your cursor size back: " .. tostring(GetCVar("cursorSizePreferred")))
		end },
		{ key = "padeffect", title = "the screen effects, in and out", seconds = 16, handsOff = true,
			proven = "q95bd, 2026-12-27: each all the way in and gone with the key, four shots", run = function(r)
			LookReady(r)
			for _, kind in ipairs({ "vignette", "bars", "haze", "glow" }) do
				r:Set("mouseLookEffect", kind)
				if not KeyTo(r, true) then return r:Fail("Mouse Look didn't come on: " .. tostring(ns.MouseLookBlocked())) end
				r:Sleep(1)
				local shown, level, frame = ns.MouseLookEffectNow()
				r:Verdict(shown == kind and level == 1 and frame ~= nil and frame:IsVisible(),
					("%s: on the screen (%s, %s in)"):format(kind, tostring(shown), tostring(level)))
				r:Shot("Mouse Look with " .. kind)
				KeyTo(r, false)
				r:Sleep(1)
				shown, level, frame = ns.MouseLookEffectNow()
				r:Verdict(shown == nil and frame ~= nil and not frame:IsShown(), ("%s: gone with it (%s)"):format(kind, tostring(level)))
			end
		end },
		-- (The user, 2026-12-27: "screen effect breaks when you open a panel with the npc".)
		{ key = "padwindow", title = "the screen effect stays with an NPC's window open", seconds = 20,
			proven = "qb2a8, 2026-12-27: the bars all the way in with a shop open and after, a shot", run = function(r)
			LookReady(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			r:Set("mouseLookClicks", "pad")
			r:Set("mouseLookEffect", "bars")
			r:Set("mouseLookBars", 0.6)
			ns.MouseLookApply()
			if not KeyTo(r, true) then return r:Fail("Mouse Look didn't come on: " .. tostring(ns.MouseLookBlocked())) end
			r:Sleep(1)
			local _, first = ns.MouseLookEffectNow()
			if first ~= 1 then return r:Fail("the bars didn't come all the way in: " .. tostring(first)) end
			local lowest, letGo = 1, nil
			pad.ticker = C_Timer.NewTicker(0.05, function()
				local _, level, frame = ns.MouseLookEffectNow()
				lowest = math.min(lowest, frame and frame:IsVisible() and frame:GetEffectiveAlpha() > 0.9 and level or 0)
				letGo = letGo or ns.MouseLookWhy()
			end)
			PadAsk(r, "off", "Black bars are up. Stand RIGHT NEXT to an NPC, the cursor on them or just OFF them, then RIGHT click",
				AIM_WANT.npc)
			if not letGo then return r:Skip("no window opened: nothing to see") end
			r:Verdict(lowest == 1, ("the window open (let go by %s): the bars at %.2f at the lowest"):format(tostring(letGo), lowest))
			r:Shot("Mouse Look's bars with the NPC's window open")
			for _, close in ipairs({ "CloseGossip", "CloseMerchant", "CloseQuest", "CloseTrainer" }) do
				if _G[close] then pcall(_G[close]) end
			end
			if C_GossipInfo and C_GossipInfo.CloseGossip then pcall(C_GossipInfo.CloseGossip) end
			r:Sleep(1.5)
			r:Verdict(IsMouselooking() and lowest == 1, ("the window closed: turning again, the bars at %.2f at the lowest"):format(lowest))
			KeyTo(r, false)
			r:Sleep(1)
			r:Verdict(ns.MouseLookEffectNow() == nil, "the key off: the bars gone")
		end },
		-- (The user, 2026-12-27: "can we not make a system that has the cursor change depending on what you target? also
		-- clicking nameplates/names isnt counting as clicking the unit".)
		{ key = "padicon", title = "our own cursor picture while turning, two ways", seconds = 14,
			proven = "qb2a8, 2026-12-27: a steady sword both ways", run = function(r)
			LookReady(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			r:Set("mouseLookClicks", "pad")
			ns.MouseLookApply()
			if not KeyTo(r, true) then return r:Fail("Mouse Look didn't come on: " .. tostring(ns.MouseLookBlocked())) end
			r:Prompt("Hands off the mouse. Look at the cursor in the middle", nil, nil, nil, true)
			r:Sleep(2)
			local frame, refused = PadCover(), 0
			for way = 1, 2 do
				frame:SetShown(way == 2)
				r:Prompt(("WAY %d: is the cursor a steady SWORD?"):format(way), "just watch, the question comes after", nil, nil, true)
				pad.icon:SetScript("OnUpdate", function()
					local ok, took = pcall(SetCursor, "Interface\\Cursor\\Attack")
					if not (ok and took ~= false) then refused = refused + 1 end
				end)
				r:Sleep(4)
				r:Log(("way %d (%s): refused %d times, the mouse on %s, hardware cursor %s"):format(way, way == 2 and "a cover" or
					"plain", refused, PadName(ns.MouseFocus()), tostring(GetCVar("HardwareCursor"))))
				pad.icon:SetScript("OnUpdate", nil)
				pcall(ResetCursor)
			end
			frame:Hide()
			KeyTo(r, false)
			local _, said = r:WaitFor("Which way showed a STEADY sword? (Flickering counts as no)", { buttons = { "Both", "Only way 1",
				"Only way 2", "Neither" } })
			r:Verdict(said ~= nil and said ~= "Neither", "a steady sword: " .. tostring(said))
		end },
		{ key = "padplate", title = "the cursor by what you face, clicks on nameplates", seconds = 45,
			proven = "q7c86, 2026-12-27: a picture by the NPC, the sword, a left and a right click on two plates", run = function(r)
			LookReady(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			r:Set("mouseLookClicks", "pad")
			ns.MouseLookApply()
			PadHook()
			if not KeyTo(r, true) then return r:Fail("Mouse Look didn't come on: " .. tostring(ns.MouseLookBlocked())) end
			r:Log(("soft targeting with a target held: %s, %s"):format(tostring(GetCVar("SoftTargetWithLocked")),
				tostring(GetCVar("SoftTargetMatchLocked"))))
			-- Every cursor of ours, as it changes.
			local last, seen = nil, {}
			pad.ticker = C_Timer.NewTicker(0.1, function()
				local file = ns.MouseLookAimCursor()
				if file == last then return end
				last = file
				local name = file and file:match("[^\\]*$") or "the game's own"
				seen[name] = (seen[name] or 0) + 1
				r:Log("  cursor: " .. name .. " | " .. AimUnits())
			end)
			local since
			local answer = r:WaitFor("Face the NPC next to you, the cursor just OFF them, and look at the cursor",
				{ buttons = { "Can't do it" }, check = function()
					local file = ns.MouseLookAimCursor()
					if not file or file:find("Attack", 1, true) then since = nil return false end
					since = since or GetTime()
					return GetTime() - since > 1.5 and "seen" end })
			if answer == "seen" then
				r:Pass("off the NPC, a cursor of theirs: " .. tostring(last))
			else
				r:Skip("no cursor of ours by an NPC: " .. AimUnits())
			end
			PadAsk(r, "off", "Go to where two mobs are. Cursor on the FIRST one's nameplate (not its body), then LEFT click",
				{ PLAYER_TARGET_CHANGED = true }, nil, "LeftButton")
			local ran = pad.pressed
			local clicked = PadAsk(r, "off", "Now the OTHER mob: cursor on its nameplate (not its body), then RIGHT click",
				{ PLAYER_TARGET_CHANGED = true }, nil, "RightButton")
			if clicked ~= false then r:Verdict(pad.pressed > ran, "the right click ran our attack button") end
			pad.ticker:Cancel()
			pad.ticker = nil
			local names = {}
			for name, count in pairs(seen) do names[#names + 1] = name .. " " .. count end
			table.sort(names)
			r:Log("cursors shown: " .. table.concat(names, ", "))
			KeyTo(r, false)
			local _, said = r:WaitFor("Did the cursor change: one picture by the NPC, a sword by the mobs?", { buttons = { "Yes, both",
				"Only the sword", "Only the NPC", "Neither", "It flickered" } })
			r:Verdict(said == "Yes, both", "you saw: " .. tostring(said))
		end },
		-- (The user, 2026-12-28: "i still have the attack cursor in the Mouse cursor mode when there is a soft target active
		-- despite me mousing over a friendly NPC". Run q3800: the unit is there and our pick let go, so ResetCursor left the
		-- sword up. Built since: the NPC's own picture, or the arrow, set each frame. Your click says what you see as you see it:
		-- q3800 asked after, and nobody could tell the ways apart.)
		{ key = "padfriend", title = "the sword stays over a friendly NPC", seconds = 40,
			proven = "qdb25, 2026-12-28: the arrow on a friend, the player saw the sword gone", run = function(r)
			LookReady(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			r:Set("mouseLookClicks", "pad")
			ns.MouseLookApply()
			if not KeyTo(r, true) then return r:Fail("Mouse Look didn't come on: " .. tostring(ns.MouseLookBlocked())) end
			local function World()
				local get = C_TooltipInfo and C_TooltipInfo.GetWorldCursor
				local ok, data = pcall(get)
				return ok and type(data) == "table" and "type " .. AimShow(data.type) or ok and "nil" or "error"
			end
			local function Now()
				local look, _, holder = ns.MouseLookRight()
				return ("ours %s | right button ours %s, picks %s | world cursor %s | %s"):format(
					tostring(ns.MouseLookAimCursor()), tostring(look), tostring(holder and holder:GetAttribute("state-aim")),
					World(), AimUnits())
			end
			-- Every change, from the sword coming up on.
			local last, lines, sword = nil, 0, false
			pad.ticker = C_Timer.NewTicker(0.1, function()
				local file = ns.MouseLookAimCursor()
				if file and file:find("Attack", 1, true) then sword = true end
				local line = Now()
				if line == last or lines >= 80 then return end
				last, lines = line, lines + 1
				r:Log("  " .. line)
			end)
			local clicked
			pad.watcher = pad.watcher or CreateFrame("Frame")
			pad.watcher:RegisterEvent("GLOBAL_MOUSE_DOWN")
			pad.watcher:SetScript("OnEvent", function(_, _, button)
				if sword and (button == "LeftButton" or button == "RightButton") then
					clicked = clicked or { gone = button == "LeftButton", thing = PadThing(), ours = ns.MouseLookAimCursor(), now = Now() }
				end
			end)
			r:WaitFor("Face an enemy, cursor off it, till you get the SWORD. Then put the cursor ON a friendly NPC: " ..
				"LEFT click if the sword is GONE, RIGHT click if it's STILL a sword",
				{ buttons = { "Can't do it" }, check = function() return clicked and "clicked" end })
			pad.watcher:UnregisterAllEvents()
			if not clicked then
				KeyTo(r, false)
				return r:Skip("no click after a sword; sword seen " .. tostring(sword))
			end
			r:Log("at the click: " .. clicked.now)
			r:Verdict(clicked.thing == "friend", "the game gives the NPC as mouseover: " .. clicked.thing)
			r:Verdict(clicked.ours ~= nil and not clicked.ours:find("Attack", 1, true), "our picture there: " .. tostring(clicked.ours))
			r:Verdict(clicked.gone, "you saw the sword " .. (clicked.gone and "gone" or "still up"))
			KeyTo(r, false)
		end },
		{ key = "padclick", title = "Clicks on Gamepad: one right click, in a fight too", seconds = 60,
			proven = "qbc3c and q95bd, 2026-12-27: a mob, again in the fight, the key off and on in it, an NPC by aim help", run = function(r)
			LookReady(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			r:Set("mouseLookClicks", "pad")
			ns.MouseLookApply()
			local key = GetBindingKey("CINEMATIC_MOUSELOOK")
			local _, armed = ns.MouseLookRight()
			r:Verdict(armed ~= nil and PadHook(), "the right button's driver is armed")
			r:Log(("your Mouse Look key %s: %s"):format(tostring(key), key and tostring(GetBindingAction(key, true)) or "none"))
			if key then
				r:Verdict(GetBindingAction(key, true) == "CLICK CinematicMouseLookKey:LeftButton", "your key goes to the secure button")
			end
			-- What the pointer is caught by while you play: seconds on each.
			local caught = {}
			pad.ticker = C_Timer.NewTicker(0.1, function()
				if not IsMouselooking() then return end
				local name = PadName(ns.MouseFocus())
				caught[name] = (caught[name] or 0) + 0.1
			end)
			if not KeyTo(r, true) then return r:Fail("Mouse Look didn't come on: " .. tostring(ns.MouseLookBlocked())) end
			r:Log(("on: right button %s, soft interact %s, soft enemy %s"):format(tostring(GetBindingAction("BUTTON2", true)),
				tostring(GetCVar("SoftTargetInteract")), tostring(GetCVar("SoftTargetEnemy"))))
			if not r:Proven("q95bd: aim help, a shop opened with the cursor off the NPC") then
			PadAsk(r, "off", "Stand RIGHT NEXT to an NPC, facing them, the cursor just OFF them, then RIGHT click", AIM_WANT.npc)
			r:Sleep(1)
			end
			if not r:Proven("qbc3c: attacked, again in the fight, the key off and on in it") then
			PadAsk(r, "enemy", "Close the window. Go to a mob, put the cursor on it and RIGHT click it",
				{ PLAYER_TARGET_CHANGED = true, PLAYER_ENTER_COMBAT = true })
			PadAsk(r, "enemy", "Still in the fight: RIGHT click the mob again", { PLAYER_TARGET_CHANGED = true }, true)
			if key then
				-- (The key off, then on, in the fight: the right button the game's, then ours.)
				local offAs, onAs
				r:WaitFor(("Still in the fight: press your Mouse Look key (%s) twice"):format(key), { buttons = { "Can't do it" },
					check = function()
						if not InCombatLockdown() then return end
						local now = tostring(GetBindingAction("BUTTON2", true))
						if not ns.MouseLookWanted() then offAs = offAs or now
						elseif offAs then onAs = now end
						return onAs and "pressed"
					end })
				if onAs then
					r:Verdict(offAs == "TURNORACTION", "the key off in the fight: the right button is the game's (" .. offAs .. ")")
					r:Verdict(onAs:find("CinematicMouseLookAttack", 1, true) ~= nil or onAs == "INTERACTMOUSEOVER",
						"the key on in the fight: the right button is ours (" .. onAs .. ")")
				else
					r:Skip("the key wasn't pressed twice in a fight")
				end
			end
			end
			KeyTo(r, false)
			for name, seconds in pairs(caught) do r:Log(("  the pointer was on %s for %.1f s"):format(name, seconds)) end
			ns.TestSteps.Need(r, "outOfFight")
			r:Sleep(0.3)
			r:Verdict(GetBindingAction("BUTTON2", true) == "TURNORACTION" and GetCVar("CursorFreelookCentering") ~= nil
				and select(1, ns.MouseLookRight()) == false, "after it all: the right button is the game's")
			PadOff()
		end },
		{ key = "aimfight", title = "the same clicks in a fight", seconds = 30,
			proven = "q6714, 2026-12-22: left click while turning started the attack twice, nothing blocked", run = function(r)
			local Steps = ns.TestSteps
			if not Steps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			r:Keep("aimCentering", tostring(GetCVar("CursorFreelookCentering")))
			pcall(SetCVar, "CursorFreelookCentering", "1")
			r:Probe("SetAllowHoverEventsWithFreeLook(true)", C_GamePad.SetAllowHoverEventsWithFreeLook, true)
			AimBind(r, true)
			if not Steps.Need(r, "fight") then AimBind(r, false) return r:Skip("no fight") end
			AimDots(true)
			AimWindow(r, "fight", 15, "Keep fighting. Put an enemy on a dot and LEFT click it, then another one.")
			AimDots(false)
			Steps.Need(r, "outOfFight")
			r:Verdict(AimBind(r, false), "the buttons' jobs taken back after the fight")
		end },
	},
})
