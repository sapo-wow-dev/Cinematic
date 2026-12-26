-- /cine debug freelook (Dev/CursorDriverTest.lua) on a stand-in game: the
-- probe runs to DONE, reads a click that ends the turning and one that
-- doesn't, waits out clicks that never come, fails if the turning won't stay
-- on, and leaves nothing on (the turning, the button's job, the Vignette
-- row's rule, CineMode), stopped partway too. What the real game does is what the
-- probe asks; nothing here says so.
--   python -I Tools/offline/run.py Tools/offline/freelookkit.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(log, text)
	for _, line in ipairs(log or {}) do
		if line:find(text, 1, true) then return line end
	end
end

local looking, fight, held, bound, sticks, ends, blocked = false, false, false, {}, true, true, 0
charOpen, chatBox = false, nil
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	IsMouselooking = function() return looking end
	MouselookStart = function() looking = sticks end
	MouselookStop = function() looking = false end
	-- (In a fight the game blocks it and changes nothing, run q3ca7.)
	SetMouselookOverrideBinding = function(key, job)
		if fight then blocked = blocked + 1 else bound[key] = job end
	end
	IsMouseButtonDown = function() return held end
	GetCursorPosition = function() return 100, 100 end
	-- (Mouse Look's let-go: the character window and the chat box, as the steps open them.)
	ToggleCharacter = function() charOpen = not charOpen end
	GetUIPanel = function(side) return side == "left" and charOpen and {} or nil end
	ChatFrame_OpenChat = function() chatBox = {} end
	ChatEdit_GetActiveWindow = function() return chatBox end
	ChatEdit_DeactivateChat = function() chatBox = nil end
	StaticPopup_IsAnyDialogShown = function() return false end
	IsAnyBagOpen = function() return false end
	SpellIsTargeting = function() return false end
	GetCursorInfo = function() return nil end
	GetPlayerFacing = function() return nil end -- (no facing here: the sensor probes skip, they need a real game)
	UnitOnTaxi = function() return false end -- (the stand-in's answer is a table: on a flight path)
end)
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
local now, timers, tickers = 100, {}, {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
InCombatLockdown = function() return fight end
Screenshot = function() end
-- (The aim steps: something under the pointer whenever the camera turns, and
-- the hover call they probe.)
local realExists = UnitExists
UnitExists = function(unit)
	if unit == "mouseover" then return looking end
	return realExists and realExists(unit) or false
end
C_GamePad = C_GamePad or {}
C_GamePad.SetAllowHoverEventsWithFreeLook = function() end
local cine = true
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.GamepadUIOn = function() return false end
ns.PadTestBoxHide = function() end
-- (The pointer setting, kept: mlclick reads it on and off.)
local pointer, Get, Set = "0", GetCVar, SetCVar
GetCVar = function(name) if name == "CursorFreelookCentering" then return pointer end return Get(name) end
SetCVar = function(name, value, ...)
	if name == "CursorFreelookCentering" then pointer = tostring(value) return end
	return Set(name, value, ...)
end
local rule = function() return ns.db.frameRules and ns.db.frameRules["effect:vignette"] end
-- The frame the probe listens for clicks on.
local click, asked, sampler, pressAt = nil, nil, nil, nil
local Make = CreateFrame
CreateFrame = function(...)
	local frame = Make(...)
	-- (mlmenu clicks a row's switch: the stand-in's frames have no Click of their own.)
	-- (The switch is a plain Button since 2026-12-25.)
	if (...) == "CheckButton" or (...) == "Button" then
		local ticks = (...) == "CheckButton"
		frame.Click = function(self)
			if ticks then self:SetChecked(not self:GetChecked()) end
			for _, what in ipairs({ "OnClick", "PostClick" }) do
				local fn = self:GetScript(what)
				if fn then fn(self, "LeftButton") end
			end
		end
	end
	local Set = frame.SetScript
	frame.SetScript = function(self, what, fn)
		if what == "OnEvent" and fn and debug.getinfo(fn, "S").source:find("CursorDriverTest", 1, true) then click = fn end
		-- (mlrightframes' frame sampler: run each step of the clock, as the game runs OnUpdates.)
		if what == "OnUpdate" and fn and debug.getinfo(fn, "S").source:find("CursorDriverTest", 1, true) then
			sampler = { frame = self, fn = fn }
		elseif what == "OnUpdate" and fn == nil and sampler and sampler.frame == self then
			sampler = nil
		end
		return Set(self, what, fn)
	end
	return frame
end
local clicks = true
ns.PadTestBox = function(text) asked, hitAsk = tostring(text), nil end
ns.db.shoulderCamNoticed, ns.db.profileChosen, ns.db.offUntilPicked = true, true, nil
-- (The settings window opening builds its pages in game; here, the Shoulder Cam's built first.)
ns.MakeLazyPages("test", { { canvas = ns.settingsCanvases["Shoulder Cam"] } })
ns.OpenOptions = function() SettingsPanel:Show() end -- (the settings window: our canvas stands in)
HideUIPanel = function(frame) frame:Hide() end
SettingsPanel = ns.settingsCanvases["Shoulder Cam"] -- (the page's canvas stands in for the settings window)
SettingsPanel:Hide()
-- Mouse Look's driver (its OnUpdate, MouseLook.lua), run each step of the clock.
local drive
local SetOnUpdate = ns.SetOnUpdate
ns.SetOnUpdate = function(frame, fn, ...)
	local info = fn and debug.getinfo(fn, "S")
	if fn == nil and drive and drive.frame == frame then drive = nil end
	if info and info.source:find("MouseLook", 1, true) then drive = { frame = frame, fn = fn } end
	return SetOnUpdate(frame, fn, ...)
end

local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		-- (the Vignette row as its rule says: its own working out is ruletests')
		local facts = ns.sharedFacts
		-- (camera:mouselook, the picker's word since a3cfa785: RuleAxes.lua's camera axis says it while Mouse Look is on)
		ns.effectWanted.vignette = cine and (rule() == "mouselook" and looking
			or rule() == "camera:mouselook" and looking
			or rule() == "cam_mouselook" and facts ~= nil and facts.cam_mouselook == true)
		-- (Each "Hit the mob" a fight of its own: out of the last one first, then in.)
		if asked and asked:find("Hit the mob", 1, true) then
			if hitAsk ~= asked then hitAsk, hitAt = asked, now end
			fight = now - hitAt >= 0.6 -- (out long enough for the kit's 0.2 s look to see it)
		end
		-- (aimfight's waits: a fight starts when asked for, and ends.)
		if asked and asked:find("Hit any mob once", 1, true) then fight = true end
		if asked and asked:find("Leave the fight", 1, true) then fight = false end
		-- (The mlclick steps' Ready button, pressed after it's asked: a check
		-- already true as it asks waits for it to change.)
		ns.AimAutoReady = asked ~= nil and asked:find("Then click Ready", 1, true) ~= nil
			and ns.AimAsked == asked
		ns.AimAsked = asked
		for _, button in ipairs({ "Right", "Left" }) do
			if clicks and click and asked and asked:find("the " .. button:upper() .. " mouse button", 1, true) then
				-- (Facing the mob, the right click attacks it: a fight, clickFights.)
				if clickFights and asked:find("Face the mob", 1, true) then fight = true end
				asked = nil
				click(nil, "GLOBAL_MOUSE_DOWN", button .. "Button")
				if ends and button == "Right" then looking = false end
				click(nil, "GLOBAL_MOUSE_UP", button .. "Button")
				-- (MouseLook.lua hears the same event, on its own frame.)
				local ml = drive and drive.frame:GetScript("OnEvent")
				if ml then ml(drive.frame, "GLOBAL_MOUSE_UP", button .. "Button") end
				-- (The fight step's mob dies after its last click.)
				if button == "Left" then fight = false end
			end
		end
		-- (mlrightframes: a right click held 0.3 s, as you'd turn; the game ends the
		-- turning as it comes up, as q4550 saw.)
		if clicks and click and asked and asked:find("Right-click the way you play", 1, true) then
			asked, pressAt, held = nil, now, true
			click(nil, "GLOBAL_MOUSE_DOWN", "RightButton")
		elseif pressAt and now - pressAt >= 0.3 then
			pressAt, held = nil, false
			if ends then looking = false end
			click(nil, "GLOBAL_MOUSE_UP", "RightButton")
			local ml = drive and drive.frame:GetScript("OnEvent")
			if ml then ml(drive.frame, "GLOBAL_MOUSE_UP", "RightButton") end
		end
		if sampler then sampler.fn(sampler.frame, 0.1) end
		if drive then drive.fn(drive.frame, 0.1) end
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
local function Clean(name)
	Check(name .. ": nothing left on", not looking and next(bound) == nil and rule() == "combat" and cine == true
		and not ns.MouseLookWanted() and drive == nil and ns.manualCam ~= "afk" and chatBox == nil,
		("turning %s, job %s, rule %s, CineMode %s, Mouse Look %s, driver %s, AFK %s, chat %s"):format(tostring(looking),
			tostring(next(bound)), tostring(rule()), tostring(cine), tostring(ns.MouseLookWanted()), tostring(drive ~= nil),
			tostring(ns.manualCam), tostring(chatBox ~= nil)))
end
local function Run(name, seconds)
	fight, click, asked, hitAsk = false, nil, nil, nil
	ns.db.frameRules = ns.db.frameRules or {}
	ns.db.frameRules["effect:vignette"] = "combat"
	ns.HandleSlash("debug freelook full")
	Advance(seconds)
	return CinematicDB.freeLookTestLog
end

clickFights = true
local log = Run("a right click ends it", 1400)
local done = Has(log, "DONE: ")
for _, line in ipairs({ "PASS aimhover: some way gave a mouseover unit", "PASS aimclick: left = INTERACTMOUSEOVER",
	"PASS aimfight: the buttons' jobs taken back" }) do
	Check("log: " .. line, Has(log, line) ~= nil)
end
-- (The Mouse Look tab's "nothing over it": no layout here, every frame at one
-- spot, so its seven fail; the Menu Lab, build.py --menu, checks them laid out.
-- Here: each found and shown, the step's other fails none.)
local menuFails, otherFails, unseen = 0, {}, {}
for _, line in ipairs(log or {}) do
	local what = line:match("verdict FAIL (.*)")
	if what and what:find("^mlmenu: .* shown, nothing over it %(") then
		menuFails = menuFails + 1
		if what:find("not shown)", 1, true) then unseen[#unseen + 1] = what end
	elseif what then
		otherFails[#otherFails + 1] = what
	end
end
Check("runs to DONE, no fail but the menu's laid-out checks", done ~= nil and #otherFails == 0 and menuFails <= 7,
	#otherFails > 0 and table.concat(otherFails, "; ") or done)
Check("the Mouse Look tab: its key and two boxes found and shown", #unseen == 0 and Has(log, "mlmenu: the Shoulder Cam page didn't open") == nil,
	table.concat(unseen, "; "))
if os.getenv("FL_DUMP") then for _, l in ipairs(log) do print("  | " .. l) end end
Check("the right click read as ending it", Has(log, "RightButton read: the turning ends with it") ~= nil)
Check("the left click read as leaving it on", Has(log, "LeftButton read: the turning goes on after it") ~= nil)
-- Mouse Look's steps (each a PASS line in the log; a FAIL would have failed the DONE above).
for _, line in ipairs({ "PASS mlkey: key on: turning by the mouse alone", "PASS mlkey: our cameras take it as you on the camera",
	"PASS mlkey: off: cam_mouselook false", "PASS mlwords: Mouse Look on: dark edges wanted",
	"PASS mlwords: Mouse Look off: gone", "PASS mlwindow: settings window: let go",
	"PASS mlwindow: chat box closed: Mouse Look back", "PASS mlafk: the AFK camera never turned the view",
	"PASS mlright: Mouse Look back after the right click", "PASS mlright: in a fight: the key off",
	"PASS mlfight: in a fight: on after", "PASS mlmenu: no Show in row on the tab",
	"PASS mlrightframes: back after the let-go in" }) do
	Check("log: " .. line, Has(log, line) ~= nil)
end
Clean("after DONE")

clickFights = false
log = Run("a right click starting no fight", 1400)
Check("no fight from the click: the key in a fight skipped, said why",
	Has(log, "the click started no fight: the key in a fight not tried") ~= nil)
Clean("no fight from the click")

clicks = false
log = Run("no clicks", 1500)
Check("no clicks: skipped after 20 s, still DONE", Has(log, "LeftButton: no click seen in 20 s") ~= nil
	and Has(log, "DONE: ") ~= nil)
Clean("no clicks")

clicks, sticks = true, false
log = Run("the turning won't stay on", 1400)
Check("a game that won't stay turning fails", Has(log, "FAIL look: stayed on") ~= nil, Has(log, "stayed on"))
-- (The user's report, 2026-12-16: never back after a right click. The frames step must say so.)
Check("never back after the right click: mlrightframes fails, says never",
	Has(log, "FAIL mlrightframes: back after the let-go in never") ~= nil, Has(log, "mlrightframes"))
Clean("won't stay on")

sticks = true
Run("stopped partway", 1.5)
Check("partway: turning", looking)
ns.HandleSlash("debug freelook")
Clean("stopped partway")
Check("the button's job never touched in a fight (the game blocks it)", blocked == 0, blocked)
print(fails == 0 and "ALL PASS" or fails .. " FAILED")
-- luacheck: pop
