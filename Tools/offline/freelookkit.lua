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
	Menu = { GetManager = function() return { IsAnyMenuOpen = function() return false end } end }
	DropDownList1 = { IsShown = function() return false end }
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
-- (Cameras held to CineMode, as the user has them: qbc3c's steps turned CineMode off and Mouse Look refused to start.)
ns.db.outsideCineCameras, ns.lastCinematic = false, true
Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
ns.GamepadUIOn = function() return false end
ns.PadTestBoxHide = function() end
-- (The pointer setting, kept: mlclick reads it on and off.)
local pointer, height, Get, Set = "0", "0.58", GetCVar, SetCVar
GetCVar = function(name)
	if name == "CursorFreelookCentering" then return pointer elseif name == "CursorCenteredYPos" then return height end
	return Get(name)
end
SetCVar = function(name, value, ...)
	if name == "CursorFreelookCentering" then pointer = tostring(value) return end
	if name == "CursorCenteredYPos" then height = tostring(value) return end
	return Set(name, value, ...)
end
-- (Where the centered cursor stands, on a 600 high screen; the right button is the game's.)
UIParent.GetWidth, UIParent.GetHeight = function() return 1000 end, function() return 600 end
UIParent.GetEffectiveScale = function() return 1 end
GetCursorPosition = function() return 100, looking and (tonumber(GetCVar("CursorCenteredYPos")) or 0) * 600 or 100 end
GetBindingAction = function() return "TURNORACTION" end
local rule = function() return ns.db.frameRules and ns.db.frameRules["effect:vignette"] end
-- The frame the probe listens for clicks on.
local click, asked, sampler, pressAt = nil, nil, nil, nil
-- (padoffset's cross, at 250, 240 on the 1000 x 600 screen: clicked when asked, crossMiss lower than its middle.)
local crossDown, crossMiss = nil, function() return 0 end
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
		if what == "OnMouseDown" and debug.getinfo(2, "S").source:find("CursorDriverTest", 1, true) then crossDown = fn end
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
-- (padclick's waits in the full runs: nobody there to click, so its own "Can't do it"; the pad runs below click.)
local giveUp, yes = nil, nil
local ShowButtons = ns.TestKit.ShowButtons
ns.TestKit.ShowButtons = function(entries)
	giveUp, yes = nil, nil
	for _, entry in ipairs(entries or {}) do
		if type(entry) == "table" and entry.label == "Can't do it" then giveUp = entry.fn end
		if type(entry) == "table" and (entry.label == "Yes, all" or entry.label == "Only way 2" or entry.label == "Yes, both") then yes = entry.fn end
	end
	return ShowButtons(entries)
end
local padPlays = false
ns.PadTestBox = function(text) asked, hitAsk = tostring(text), nil end
ns.db.shoulderCamNoticed, ns.db.profileChosen, ns.db.offUntilPicked = true, true, nil
-- (The settings window opening builds its pages in game; here, the Shoulder Cam's built first.)
ns.MakeLazyPages("test", { { canvas = ns.settingsCanvases["Shoulder Cam"] } })
ns.OpenOptions = function() SettingsPanel:Show() end -- (the settings window: our canvas stands in)
HideUIPanel = function(frame) frame:Hide() end
SettingsPanel = ns.settingsCanvases["Shoulder Cam"] -- (the page's canvas stands in for the settings window)
SettingsPanel:Hide()
-- Mouse Look's driver (its OnUpdate, MouseLook.lua), run each step of the clock.
local drive, lookFrame
local SetOnUpdate = ns.SetOnUpdate
ns.SetOnUpdate = function(frame, fn, ...)
	local info = fn and debug.getinfo(fn, "S")
	if fn == nil and drive and drive.frame == frame then drive = nil end
	-- (Not the screen effect's own frame: Advance runs it apart.)
	if info and info.source:find("MouseLook", 1, true) and frame:GetName() ~= "CinematicMouseLookEffect" then
		drive, lookFrame = { frame = frame, fn = fn }, frame
	end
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
		if fight and asked and asked:find("Leave the fight", 1, true) then
			fight = false
			local ml = lookFrame and lookFrame:GetScript("OnEvent")
			if ml then ml(lookFrame, "PLAYER_REGEN_ENABLED") end
		end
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
		if click and asked and asked:find("RIGHT-press once", 1, true) then
			asked = nil
			click(nil, "GLOBAL_MOUSE_UP", "RightButton")
		end
		if click and asked and asked:find("RIGHT-drag the camera", 1, true) then
			asked = nil
			local ml = lookFrame and lookFrame:GetScript("OnEvent")
			looking = true
			MouselookStop()
			click(nil, "GLOBAL_MOUSE_UP", "RightButton")
			if ml then ml(lookFrame, "GLOBAL_MOUSE_UP", "RightButton") end
		end
		if (crossDown or click) and asked and asked:find("white cross", 1, true) then
			asked = nil
			local Real = GetCursorPosition
			GetCursorPosition = function() return 250, 240 - crossMiss() end
			if crossDown then crossDown() else click(nil, "GLOBAL_MOUSE_DOWN", "LeftButton") end
			GetCursorPosition = Real
		end
		if giveUp and not padPlays and asked and (asked:find("RIGHT click", 1, true) or asked:find("LEFT click", 1, true)
			or asked:find("look at the cursor", 1, true)) then
			asked = nil
			giveUp()
		end
		if yes and asked and (asked:find("LOW again?", 1, true) or asked:find("Which way", 1, true)
			or asked:find("Did the cursor change", 1, true)) then asked = nil yes() end
		if sampler then sampler.fn(sampler.frame, 0.1) end
		if drive then drive.fn(drive.frame, 0.1) end
		local _, _, effect = ns.MouseLookEffectNow() -- (the screen effect's own frame)
		local run = effect and effect:IsShown() and effect:GetScript("OnUpdate")
		if run then run(effect, 0.1) end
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
-- spot, so its fifteen fail; the Menu Lab, build.py --menu, checks them laid out.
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
Check("runs to DONE, no fail but the menu's laid-out checks", done ~= nil and #otherFails == 0 and menuFails <= 15,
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
-- The mouse as a gamepad (padjump, padcursor, padeffect, padclick), on a game that jumps with the pointer centered,
-- switches the right button by the state driver and answers its clicks.
do
	local facing, x, thing, driver, secure = 0, 500, nil, nil, nil
	local speeds = { cameraYawMoveSpeed = "180", cameraPitchMoveSpeed = "90", CursorCenteredYPos = "0.58", cursorSizePreferred = "-1" }
	local OldGet, OldSet, Start = GetCVar, SetCVar, MouselookStart
	GetCVar = function(name) return speeds[name] or OldGet(name) end
	SetCVar = function(name, value, ...)
		if speeds[name] then speeds[name] = tostring(value) return end
		return OldSet(name, value, ...)
	end
	GetPlayerFacing = function() return facing end
	GetCursorPosition = function() return x, looking and tonumber(speeds.CursorCenteredYPos) * 600 or 100 end
	MouselookStart = function()
		if GetCVar("CursorFreelookCentering") == "1" and x < 100 then
			facing, x = facing + tonumber(speeds.cameraYawMoveSpeed) / 180, 500
		end
		return Start()
	end
	WorldFrame = WorldFrame or CreateFrame("Frame")
	ns.MouseFocus = function() return WorldFrame end
	UnitExists = function(unit) return unit == "mouseover" and thing ~= nil
		or unit == "softinteract" and asked ~= nil and asked:find("just OFF them, and look", 1, true) ~= nil end
	UnitIsDead = function(unit) return unit == "mouseover" and thing == "body" end
	UnitCanAttack = function() return thing == "enemy" end
	GetBindingKey = function(name) return name == "CINEMATIC_MOUSELOOK" and "NUMPAD5" or nil end
	SetOverrideBindingClick = function(_, _, key, name) if key == "NUMPAD5" then secure = name end end
	ClearOverrideBindings = function(frame) if frame == _G.CinematicMouseLookKey then secure = nil end end
	UnregisterStateDriver = function() driver = nil end
	RegisterStateDriver = function(frame) driver = frame end
	GetBindingAction = function(key)
		if key == "NUMPAD5" then return secure and "CLICK " .. secure .. ":LeftButton" or "CINEMATIC_MOUSELOOK" end
		if not (driver and ns.MouseLookRight()) then return "TURNORACTION" end
		return thing == "enemy" and "CLICK CinematicMouseLookAttack:LeftButton" or "INTERACTMOUSEOVER"
	end
	local npcWindow = false
	-- (What the game's driver and soft targeting would pick, by what the step asks to face.)
	SetUnitCursorTexture = function(texture) texture.GetAtlas = function() return "Cursor Crosshair_Speak_64" end return true end
	GetFileIDFromPath = function() return 1 end
	SetCursor, ResetCursor = function() return true end, function() end
	ns.NPCWindowOpen = function() return npcWindow end
	CloseGossip = function() npcWindow = false end
	padPlays = true
	local works, pressAt = true, nil
	local function Ran()
		local fn = _G.CinematicMouseLookAttack:GetScript("OnClick")
		if fn then fn(_G.CinematicMouseLookAttack, "LeftButton", false) end
	end
	local function Play(seconds)
		for _ = 1, seconds * 10 do
			if asked and asked:find("LEFT EDGE", 1, true) then x = 10 end
			local plate = asked and click and asked:find("nameplate", 1, true)
			if plate then
				local left = asked:find("LEFT click", 1, true)
				asked, thing = nil, nil
				click(nil, "GLOBAL_MOUSE_DOWN", left and "LeftButton" or "RightButton")
				if works then
					if not left then Ran() end
					click(nil, "PLAYER_TARGET_CHANGED")
				end
			elseif asked and click and asked:find("RIGHT click", 1, true) then
				local off, barsAsk = asked:find("OFF them", 1, true), asked:find("Black bars", 1, true)
				asked, thing = nil, not off and "enemy" or nil
				click(nil, "GLOBAL_MOUSE_DOWN", "RightButton")
				if off and asked == nil and barsAsk then npcWindow = true end
				if works and off then
					click(nil, "GOSSIP_SHOW")
				elseif works then
					Ran()
					if not fight then
						local ml = drive and drive.frame:GetScript("OnEvent")
						if ml then ml(drive.frame, "PLAYER_REGEN_DISABLED") end
						click(nil, "PLAYER_ENTER_COMBAT")
					end
				end
				if not off then fight = true end
			elseif asked and asked:find("press your Mouse Look key", 1, true) then
				pressAt = pressAt or now
				local presses = now - pressAt > 1.2 and 2 or now - pressAt > 0.6 and 1 or 0
				if presses == 1 and ns.MouseLookWanted() or presses == 2 and not ns.MouseLookWanted() then
					_G.CinematicMouseLookKey:Pressed(not ns.MouseLookRight())
				end
			end
			Advance(0.1)
		end
	end
	local function PadRun()
		fight, click, asked, hitAsk, thing, x, facing, pressAt = false, nil, nil, nil, nil, 500, 0, nil
		ns.db.frameRules["effect:vignette"] = "combat"
		ns.HandleSlash("debug freelook full padjump padcursor padeffect padwindow padicon padplate padclick")
		Play(240)
		if os.getenv("FL_DUMP") then for _, l in ipairs(CinematicDB.freeLookTestLog) do print("  | " .. l) end end
		return CinematicDB.freeLookTestLog
	end
	log = PadRun()
	for _, line in ipairs({ "PASS padjump: read: the start turns you 57.3 deg", "PASS padjump: with the speed at 0.1",
		"PASS padcursor: Mouse Look's start turned you 0", "PASS padcursor: the pointer stands at 40%",
		"PASS padcursor: the pointer stands at 70%", "PASS padcursor: off: your height", "PASS padeffect: vignette: on",
		"PASS padeffect: glow: gone",
		"PASS padwindow: the window open", "PASS padwindow: the window closed", "PASS padwindow: the key off", "PASS padicon: a steady sword",
		"PASS padplate: off the NPC", "PASS padplate: left click on the off",
		"PASS padplate: right click on the off", "PASS padplate: the right click ran", "PASS padplate: you saw", "PASS padclick: the right button's driver", "PASS padclick: your key goes",
		"PASS padclick: right click on the off", "PASS padclick: right click on the enemy",
		"PASS padclick: in the fight, right click", "PASS padclick: the key off in the fight",
		"PASS padclick: the key on in the fight", "PASS padclick: after it all", "DONE: " }) do
		Check("pad: " .. line, Has(log, line) ~= nil)
	end
	Check("pad: no FAIL", Has(log, "verdict FAIL") == nil, Has(log, "verdict FAIL"))
	Check("pad: the speeds, the driver and the right button back", speeds.cameraYawMoveSpeed == "180"
		and speeds.cameraPitchMoveSpeed == "90" and driver == nil and secure == nil)
	Clean("pad")
	-- padfriend: a sword by the soft pick, then a left click on an NPC. A game that gives the unit passes the first two
	-- verdicts; one that gives none there names it.
	local function FriendRun(unit)
		fight, click, asked, thing, x, facing = false, nil, nil, nil, 500, 0
		ns.HandleSlash("debug freelook full padfriend")
		local since
		for _ = 1, 900 do
			if asked and asked:find("ON a friendly NPC", 1, true) then
				since = since or now
				if driver then driver.GetAttribute = function(_, key) return key == "state-aim" and "attack" or nil end end
				if now - since > 1 then thing = unit end
				if now - since > 1.5 then
					asked = nil
					if click then click(nil, "GLOBAL_MOUSE_DOWN", "LeftButton") end
				end
			end
			Advance(0.1)
		end
		thing = nil
		local holder = select(3, ns.MouseLookRight())
		if holder then holder.GetAttribute = nil end
		return CinematicDB.freeLookTestLog
	end
	log = FriendRun("friend")
	Check("friend: the unit given, our sword gone", Has(log, "PASS padfriend: the game gives the NPC as mouseover: friend") ~= nil
		and Has(log, "PASS padfriend: our picture there: Interface") ~= nil and Has(log, "PASS padfriend: you saw the sword gone") ~= nil and Has(log, "DONE: ") ~= nil,
		Has(log, "padfriend"))
	Clean("friend")
	log = FriendRun(nil)
	Check("friend: no unit there, both named", Has(log, "FAIL padfriend: the game gives the NPC as mouseover: nothing") ~= nil
		and Has(log, "FAIL padfriend: our picture there: Interface\\Cursor\\Attack") ~= nil, Has(log, "padfriend"))
	Clean("friend, no unit")
	-- padoffset: a click that lands where the tip is passes every way; one that lands 20 lower once Mouse Look has ended
	-- with the game's sticky centering on fails as you play, and not with it off.
	speeds.CursorStickyCentering = "1"
	local ended = false
	local StopWas = MouselookStop
	MouselookStop = function() ended = speeds.CursorStickyCentering == "1" return StopWas() end
	local function OffsetRun(step)
		fight, click, asked, thing, x, facing = false, nil, nil, nil, 500, 0
		ended = false
		ns.HandleSlash("debug freelook full " .. (step or "padoffset"))
		for _ = 1, 900 do
			if looking then facing = facing + 0.05 end
			Advance(0.1)
		end
		if os.getenv("FL_DUMP") then for _, l in ipairs(CinematicDB.freeLookTestLog) do print("  | " .. l) end end
		return CinematicDB.freeLookTestLog
	end
	log = OffsetRun()
	Check("offset: none planted, all six pass", Has(log, "verdict FAIL") == nil and Has(log, "PASS padoffset: all off") ~= nil
		and Has(log, "PASS padoffset: let go, then the height") ~= nil, Has(log, "verdict FAIL"))
	Check("offset: the sticky setting put back", speeds.CursorStickyCentering == "1" and GetCVar("CursorFreelookCentering") == "0")
	Clean("offset")
	crossMiss = function() return ended and 20 or 0 end
	log = OffsetRun()
	Check("offset: 20 lower as you play fails, and says so", Has(log, "FAIL padoffset: key off, as you play: off by 0.0 across, -20.0 up") ~= nil,
		Has(log, "as you play"))
	Check("offset: with sticky centering off it passes", Has(log, "PASS padoffset: key off, the game's sticky centering off") ~= nil)
	-- padoffsetbig: the same with a size that leaves the cursor off once it was Large.
	crossMiss = function() return 0 end
	log = OffsetRun("padoffsetbig")
	Check("offset, Large: none planted, all pass", Has(log, "verdict FAIL") == nil and Has(log, "PASS padoffsetbig: Large made Normal") ~= nil
		and Has(log, "no offset seen") ~= nil, Has(log, "verdict FAIL"))
	Clean("offset, Large")
	local wasBig = false
	crossMiss = function() return wasBig and 20 or 0 end
	local SetWas = SetCVar
	SetCVar = function(name, value, ...)
		-- (Only the step's own write clears it here: the driver's own cure, FreshCursor, left out.)
		if name == "cursorSizePreferred" then
			local steps = debug.traceback():find("CursorDriverTest", 1, true) ~= nil
			wasBig = tostring(value) == "2" or wasBig and not (steps and tostring(value) == "0")
		end
		return SetWas(name, value, ...)
	end
	log = OffsetRun("padoffsetbig")
	Check("offset, Large: fails, and says what clears it", Has(log, "PASS padoffsetbig: the sword shown") ~= nil
		and Has(log, "FAIL padoffsetbig: Large, then the key off") ~= nil and Has(log, "FAIL padoffsetbig: ResetCursor") ~= nil
		and Has(log, "PASS padoffsetbig: the size setting written again") ~= nil, Has(log, "padoffsetbig: Large"))
	SetCVar = SetWas
	-- padoffsetfix: a game that leaves the cursor off at each centered turning's end till a size is written (q92fe): the
	-- game's own turning is off, ours never; with our cure gone (sizes written do nothing), ours fail too.
	local bad, cures = false, true
	crossMiss = function() return bad and 16 or 0 end
	SetCVar = function(name, value, ...)
		if name == "cursorSizePreferred" and cures then bad = false end
		return SetWas(name, value, ...)
	end
	local EndWas = MouselookStop
	MouselookStop = function()
		if looking and GetCVar("CursorFreelookCentering") == "1" then bad = true end
		return EndWas()
	end
	log = OffsetRun("padoffsetfix")
	Check("offset, the cure: the control is off, ours all land", Has(log, "verdict FAIL") == nil
		and Has(log, "read: the game's own turning: off by 0.0 across, -16.0") ~= nil and Has(log, "PASS padoffsetfix: a right-drag") ~= nil,
		Has(log, "verdict FAIL"))
	Clean("offset, the cure")
	cures = false
	log = OffsetRun("padoffsetfix")
	Check("offset, no cure: ours fail", Has(log, "FAIL padoffsetfix: a right click in it, then the key off") ~= nil)
	bad = false
	SetCVar = SetWas
	crossMiss = function() return 0 end
	MouselookStop = StopWas
	works = false
	log = PadRun()
	Check("pad: a dead right click fails, out of a fight and in one", Has(log, "FAIL padclick: right click on the enemy: nothing came") ~= nil
		and Has(log, "FAIL padclick: in the fight, right click on the enemy: nothing came") ~= nil, Has(log, "padclick: right click"))
	Clean("pad, dead click")
end
Check("the button's job never touched in a fight (the game blocks it)", blocked == 0, blocked)
print(fails == 0 and "ALL PASS" or fails .. " FAILED")
-- luacheck: pop
