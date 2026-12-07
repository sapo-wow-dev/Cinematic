-- WoW Forever's welcome window (Profiles/Welcome.lua, the revamp 2026-12-07)
-- on the stand-in, each case a fresh load:
--   new      a new install: "My setup" from the defaults, page 1 on but the
--            Shoulder Cam, Auto Cams on Sometimes, every Vision off, Quality
--            of Life left out; closed with nothing on page 2: Visions left out,
--            no reload asked
--   off      the Atmosphere card and Tint switched off, Auto-hide UI off with
--            the Letterbox on (outsideCineLetterbox ticked), the Cameras card
--            off: left out at the close
--   layout   Cinematic = Retail Inspired; the Shoulder Cam agreed at the close
--            = the Shoulder Cam layout; Default + Shoulder Cam = your own with
--            the personal resource display on and up in fights
--   cinema   a player on Cinema: the switches read its setup (Cinematic
--            layout, Damage and Vitals Vision on); a change makes "My setup",
--            Cinema's own saved settings left as they were
--   back     Visions left out: their switches read off; one turned on loads
--            them again and asks to reload
--   pad      the gamepad UI on: handed to the controller on show (once),
--            again on the page switch, given back on close; Shoulder Cam greyed
--            with its line
--   kit      /cine debug welcomewin and welcomepad through the test kit:
--            every verdict, then your profile and Load boxes put back
--   retail   retail keeps the old window (its level cards)
--   python -I Tools/offline/run.py Tools/offline/welcomeforever.lua
-- Exit 1 on any problem.
-- luacheck: push ignore 111 112 113 121 122 212
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local function Load(client, saved, before)
	local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(stand, addonNs)
		rawset(_G, "CinematicDB", saved) -- (nil: a fresh install; never the case before's)
		rawset(_G, "CinematicCharDB", nil)
		-- (the gamepad UI off unless a case says: the stand-in's gamepad bar reads shown)
		rawset(_G, "InputUtil", { IsGamepadUIEnabled = function() return false end })
		rawset(_G, "GamepadMode", nil)
		if before then before(stand, addonNs) end
	end)
	C_EditMode = C_EditMode or {}
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	C_ChatBubbles = C_ChatBubbles or {}
	C_ChatBubbles.GetAllChatBubbles = function() return {} end
	wow.Methods.SetFrameStrata = function(self, strata) rawset(self, "_strata", strata) end
	wow.Methods.GetFrameStrata = function(self) return rawget(self, "_strata") or "MEDIUM" end
	wow.Methods.Click = function(self, button)
		local fn = self:GetScript("OnClick")
		if fn then fn(self, button or "LeftButton") end
	end
	InCombatLockdown = function() return false end
	local popups = {}
	ns.ShowPopup = function(which) popups[#popups + 1] = which end
	ns.AskModulesReload = function() popups[#popups + 1] = "reload" return true end
	ns.Print = function() end
	return ns, wow, popups
end
local function Has(list, value)
	for _, each in ipairs(list) do if each == value then return true end end
	return false
end
-- (The stand-in's Hide may not run OnHide: run it once by hand.)
local function Closed(ns)
	local window = ns.WelcomeForever.Window()
	local ran = false
	local was = window:GetScript("OnHide")
	window:SetScript("OnHide", function(...) ran = true return was(...) end)
	window:Hide()
	if not ran then was(window) end
	window:SetScript("OnHide", was)
end
local function Row(ns, key) return ns.WelcomeForever.Rows()[key] end
local function Flip(ns, key) Row(ns, key).control:Click() end
local function PickIn(ns, key, value)
	for _, b in ipairs(Row(ns, key).control.buttons) do
		if b.choice.value == value then b:Click() end
	end
end
local function CardSwitch(ns, key)
	for _, card in ipairs(ns.WelcomeForever.Cards(1)) do
		if card.switchKey == key then card.switch:Click() end
	end
end

-- new
do
	print("== new")
	local ns = Load("forever")
	local W = ns.WelcomeForever
	Check("new: the Forever window is there", W ~= nil)
	Check("new: no profile picked yet", not ns.ProfileChosen())
	ns.WelcomeForever.Show()
	local db = ns.db
	Check("new: on My setup", ns.ActiveProfile() == "My setup", ns.ActiveProfile())
	Check("new: a profile picked", ns.ProfileChosen())
	Check("new: Cinematic on", db.enabled == true)
	Check("new: no game settings box asked later", db.gameSettingsNoticeSeen == true)
	local S = W.State()
	Check("new: page 1 on", S.iface and S.cams and S.atmo and S.tint and S.letterbox and S.auto,
		("iface %s cams %s atmo %s tint %s letterbox %s auto %s"):format(tostring(S.iface), tostring(S.cams),
			tostring(S.atmo), tostring(S.tint), tostring(S.letterbox), tostring(S.auto)))
	Check("new: Shoulder Cam off", S.shoulder == false and db.shoulderCam == false)
	Check("new: Full, Default", S.fade == "full" and S.layout == "default", S.fade .. " " .. S.layout)
	Check("new: Auto Cams = Sometimes", ns.SlotPartMatches("camera", "lite"))
	local anyOn
	for _, v in ipairs(W.Visions) do if db[v.setting] then anyOn = v.key end end
	Check("new: every Vision off", anyOn == nil, anyOn)
	Check("new: Quality of Life left out", ns.ModuleWanted("qol") == false)
	Check("new: on page 1", W.Page() == 1)
	-- (Page 1's look, 2026-12-07: a line under each switch row, the Layout
	-- name from the left edge with no play button, the Shoulder Cam's
	-- agreement words only till it's agreed to.)
	for _, key in ipairs({ "shoulder", "auto", "tint", "letterbox" }) do
		local row = W.Rows()[key]
		Check("new: " .. key .. " has its line", (row.line:GetText() or "") ~= "", row.line:GetText())
	end
	-- (Where the names sit: in game, welcomewin step 1; the stand-in keeps no points.)
	Check("new: Layout has no play button", W.Rows().layout.play == nil)
	Check("new: Auto-hide UI has its play button", W.Rows().fade.play ~= nil)
	local shoulderRow = W.Rows().shoulder
	Check("new: Shoulder Cam's words ask to agree (not agreed yet)", shoulderRow.Tip():find("agree", 1, true) ~= nil)
	ns.db.shoulderCamNoticed = true
	Check("new: agreed: no asking", shoulderRow.Tip():find("agree", 1, true) == nil, shoulderRow.Tip())
	ns.db.shoulderCamNoticed = nil
	local rows = W.Rows()
	local missing = {}
	for _, key in ipairs({ "fade", "layout", "shoulder", "auto", "tint", "letterbox", "heal", "damage", "quest", "duel",
		"emote", "vitals", "tele", "death" }) do
		if not rows[key] then missing[#missing + 1] = key end
	end
	Check("new: every row there", #missing == 0, table.concat(missing, ", "))
	Check("new: the three page 1 cards the same height", (function()
		local cards = W.Cards(1)
		return cards[1]:GetHeight() == cards[2]:GetHeight() and cards[2]:GetHeight() == cards[3]:GetHeight()
	end)())
	-- (Next, then the Visions page)
	local primary = W.Buttons()
	primary:Click()
	Check("new: Next shows the Visions page", W.Page() == 2)
	Check("new: Quest and Duel have no play button", rows.quest.play == nil and rows.duel.play == nil)
	Check("new: Visions have their lines", (rows.heal.line:GetText() or "") ~= "")
	Closed(ns)
	Check("new: closed with no Vision on: Visions left out", ns.ModuleWanted("visions") == false)
	Check("new: Cameras and Atmosphere kept", ns.ModuleWanted("cameras") and ns.ModuleWanted("atmosphere"))
end

-- off
do
	print("== off")
	local ns, _, popups = Load("forever")
	ns.WelcomeForever.Show()
	local db = ns.db
	Flip(ns, "tint")
	Check("off: Tint off", db.tintPage == false)
	CardSwitch(ns, "iface")
	Check("off: Auto-hide UI off", db.fadeUI == false)
	Check("off: the letterbox ticked outside CineMode", db.outsideCineLetterbox == true)
	Check("off: the tint (off) not ticked", db.outsideCineTint ~= true)
	Check("off: Layout and Fade greyed", Row(ns, "fade").control.usable == false and
		(not Row(ns, "layout") or Row(ns, "layout").control.usable == false))
	CardSwitch(ns, "atmo")
	Check("off: Atmosphere off", db.visualEffects == false and Row(ns, "letterbox").control.usable == false)
	CardSwitch(ns, "cams")
	Check("off: Cameras off", db.cameraModes == false)
	Check("off: profile saved", type(db.profiles["My setup"]) == "table" and db.profiles["My setup"].tintPage == false)
	Closed(ns)
	Check("off: Cameras left out", ns.ModuleWanted("cameras") == false)
	Check("off: Atmosphere left out", ns.ModuleWanted("atmosphere") == false)
	Check("off: no reload asked", not Has(popups, "reload"), table.concat(popups, ","))
end

-- layout
do
	print("== layout")
	local ns, _, popups = Load("forever")
	ns.WelcomeForever.Show()
	local db = ns.db
	Check("layout: there on Forever", Row(ns, "layout") ~= nil)
	PickIn(ns, "layout", "cine")
	Check("layout: Cinematic = Retail Inspired", db.editModeLayout == "Retail Inspired", db.editModeLayout)
	Flip(ns, "shoulder")
	Check("layout: Shoulder Cam waits for its yes", db.shoulderCam == false and ns.WelcomeForever.State().shoulderAsk)
	Closed(ns)
	Check("layout: its question at the close", Has(popups, "CINEMATIC_WELCOME_SHOULDER"), table.concat(popups, ","))
	StaticPopupDialogs.CINEMATIC_WELCOME_SHOULDER.OnAccept()
	Check("layout: agreed: on", db.shoulderCam == true and db.shoulderCamNoticed == true)
	Check("layout: Cinematic + Shoulder Cam = the Shoulder Cam layout", db.editModeLayout == "Shoulder Cam",
		db.editModeLayout)
	ns.WelcomeForever.Show()
	PickIn(ns, "layout", "default")
	Check("layout: Default + Shoulder Cam = your own", (db.editModeLayout or "") == "", db.editModeLayout)
	Check("layout: ... with the personal resource display on, up in fights",
		db.prdOn == true and type(db.combatShow) == "table" and db.combatShow.prd == true)
	Flip(ns, "shoulder")
	Check("layout: Shoulder Cam off: your own, no display", db.shoulderCam == false and db.prdOn ~= true)
	Closed(ns)
end

-- cinema
do
	print("== cinema")
	local ns = Load("forever")
	ns.db.profileChosen = true
	ns.db.gameSettingsNoticeSeen = true
	ns.SetProfile("Cinema")
	local cinemaBefore = ns.db.profiles.Cinema
	ns.WelcomeForever.Show()
	local S = ns.WelcomeForever.State()
	Check("cinema: still on Cinema", ns.ActiveProfile() == "Cinema")
	Check("cinema: Layout reads Cinematic", S.layout == "cine", S.layout)
	Check("cinema: Damage and Vitals read on", S.vis.damage and S.vis.vitals)
	Check("cinema: Auto Cams read on", S.auto)
	Flip(ns, "heal")
	Check("cinema: a change makes a profile of your own", ns.ActiveProfile() ~= "Cinema", ns.ActiveProfile())
	Check("cinema: ... with Cinema's setup", ns.db.damageVision == true and ns.db.editModeLayout == "Retail Inspired")
	Check("cinema: Cinema's saved changes as they were", ns.db.profiles.Cinema == cinemaBefore
		or ns.db.profiles.Cinema.handleHealVision == (cinemaBefore or {}).handleHealVision)
	Closed(ns)
	Check("cinema: Visions kept (some on)", ns.ModuleWanted("visions") == true)
end

-- back
do
	print("== back")
	local ns, _, popups = Load("forever", { loadVisions = false, profileChosen = true, gameSettingsNoticeSeen = true })
	Check("back: Visions left out", not ns.ModuleLoaded("visions"))
	ns.WelcomeForever.Show()
	local S = ns.WelcomeForever.State()
	local on
	for key, value in pairs(S.vis) do if value then on = key end end
	Check("back: every Vision reads off", on == nil, on)
	-- (Heal Vision's demo is ShowMe's own party: it plays with Visions out too.)
	Check("back: no Damage Vision play button with Visions out", Row(ns, "damage").play == nil)
	Flip(ns, "heal")
	Closed(ns)
	Check("back: Visions wanted again", ns.ModuleWanted("visions") == true)
	Check("back: asked to reload", Has(popups, "reload"), table.concat(popups, ","))
end

-- pad
do
	print("== pad")
	local calls = {}
	local ns = Load("forever", nil, function()
		rawset(_G, "InputUtil", { IsGamepadUIEnabled = function() return true end })
		rawset(_G, "GamepadMode", { FrameControlsManager = {
			FrameShown = function(_, frame) calls[#calls + 1] = "shown " .. tostring(frame:GetName()) end,
			FrameHidden = function(_, frame) calls[#calls + 1] = "hidden " .. tostring(frame:GetName()) end } })
	end)
	ns.WelcomeForever.Show()
	Check("pad: handed to the controller once on show", #calls == 1 and calls[1] == "shown CinematicWelcomeNew",
		table.concat(calls, ", "))
	Check("pad: Shoulder Cam greyed", Row(ns, "shoulder").control.usable == false)
	Check("pad: its line says why", (Row(ns, "shoulder").line:GetText() or ""):find("gamepad") ~= nil)
	ns.WelcomeForever.ShowPage(2)
	Check("pad: handed again on the page switch", calls[2] == "hidden CinematicWelcomeNew" and
		calls[3] == "shown CinematicWelcomeNew", table.concat(calls, ", "))
	Closed(ns)
	Check("pad: given back on close", calls[#calls] == "hidden CinematicWelcomeNew", table.concat(calls, ", "))
	rawset(_G, "InputUtil", nil)
	rawset(_G, "GamepadMode", nil)
end

-- kit: /cine debug welcomewin and welcomepad through the test kit, with
-- pretend time (the stand-in has no layout: Overlaps isn't judged, no
-- letterbox bars rise). Every FAIL line listed; your profile, the profile the
-- window made and the Load boxes put back.
local function KitRun(name, key, pad, prep, label, args)
	print("== kit " .. name .. (label and (" " .. label) or ""))
	local nav = { activePanels = {} }
	local manager = { shownFrames = {} }
	local function Off(list, frame)
		for i = #list, 1, -1 do
			if list[i] == frame or list[i].frame == frame then table.remove(list, i) end
		end
	end
	local function Buttons(frame, out)
		for _, child in ipairs({ frame:GetChildren() }) do
			if child:GetObjectType() == "Button" then out[#out + 1] = child end
			Buttons(child, out)
		end
		return out
	end
	function nav:GetCurrentButton()
		local info = self.activePanels[#self.activePanels]
		for _, b in ipairs(info and info.buttonGroups.mainGroup.buttons or {}) do
			if b:IsVisible() then return b end
		end
	end
	function manager:FrameShown(frame)
		Off(self.shownFrames, frame)
		Off(nav.activePanels, frame)
		self.shownFrames[#self.shownFrames + 1] = frame
		nav.activePanels[#nav.activePanels + 1] = { frame = frame,
			buttonGroups = { mainGroup = { buttons = Buttons(frame, {}), scrollFrames = {} } } }
	end
	function manager:FrameHidden(frame)
		Off(self.shownFrames, frame)
		Off(nav.activePanels, frame)
	end
	local ns, wow = Load("forever", prep and { profileChosen = true, gameSettingsNoticeSeen = true }, function()
		rawset(_G, "InputUtil", { IsGamepadUIEnabled = function() return pad end })
		if pad then
			rawset(_G, "GamepadMode", { FrameControlsManager = manager })
			rawset(_G, "SmartNavigation", nav)
			rawset(_G, "GamepadSharedUtility", { InputBindingManager = {
				IsOnlyCoreBindingSetActive = function() return #manager.shownFrames == 0 end } })
		end
	end)
	ns.noRealLayout = true -- (the stand-in places every frame alike: r:Overlaps can't judge them)
	-- (No bars drawn here: up as the game would have them, Show outside
	-- CineMode with Auto-hide UI off.)
	ns.LetterboxUp = function() return ns.db.outsideCineLetterbox == true and ns.db.fadeUI == false end
	-- (The stand-in's Hide doesn't run OnHide; the game's does.)
	local hide = wow.Methods.Hide
	wow.Methods.Hide = function(self)
		local was = self:IsShown()
		hide(self)
		local fn = was and self:GetScript("OnHide")
		if fn then fn(self) end
	end
	if prep then prep(ns) end
	local started = ns.ActiveProfile()
	local now = 100
	local timers = {}
	GetTime = function() return now end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { Cancel = function() end }
		timers[#timers + 1] = { at = now + every, fn = function() fn(t) end }
		return t
	end
	local function Advance(seconds)
		local stop = now + seconds
		while now < stop do
			now = now + 0.1
			local due = {}
			for i = #timers, 1, -1 do
				if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
			end
			for i = #due, 1, -1 do due[i].fn() end
		end
	end
	Screenshot = function() end
	local cine = false
	ns.IsCineModeOn = function() return cine end
	Cinematic_ToggleCineMode = function() cine = not cine end
	StaticPopup_Visible = function() return nil end
	StaticPopup_Hide = function() end
	ns.HandleSlash("debug " .. name .. (args and (" " .. args) or ""))
	Advance(90)
	local log = CinematicDB[key .. "Log"] or {}
	local done, putBack, verdicts = false, nil, 0
	for _, line in ipairs(log) do
		if line:find("DONE") or line:find("summary") then done = true end
		if line:find("put back:") then putBack = line end
		if line:find("verdict PASS") then verdicts = verdicts + 1 end
		if line:find("verdict FAIL") or line:find("needed, not so") then Check(name .. ": " .. line, false) end
		if line:find("verdict SKIP") then print("  " .. line) end
	end
	Check(name .. ": ran to its end", done, #log .. " lines")
	Check(name .. ": verdicts passed", verdicts > 10, verdicts)
	Check(name .. ": put back", putBack ~= nil, putBack)
	if pad then
		Check(name .. ": off the controller's lists", #manager.shownFrames == 0 and #nav.activePanels == 0)
	else
		Check(name .. ": back on the profile it started on", ns.ActiveProfile() == started, ns.ActiveProfile())
		Check(name .. ": the window's profile deleted", not ns.ProfileExists("My setup"))
	end
	Check(name .. ": Load boxes back", ns.ModuleWanted("visions") and ns.ModuleWanted("cameras")
		and ns.ModuleWanted("atmosphere"))
	if fails > 0 then
		for _, line in ipairs(log) do print("    | " .. line) end
	end
	wow.Methods.Hide = hide
	for _, g in ipairs({ "InputUtil", "GamepadMode", "SmartNavigation", "GamepadSharedUtility" }) do rawset(_G, g, nil) end
end
KitRun("welcomewin", "welcomeWinTest", false, nil, nil, "full") -- (every step, the proven ones too)
KitRun("welcomepad", "welcomePadTest", true)
-- (Run qd7ec's player: the Shoulder Cam profile, agreed, its layout.)
KitRun("welcomewin", "welcomeWinTest", false, function(ns)
	ns.db.shoulderCamNoticed = true
	ns.SetProfile("Shoulder Cam")
	ns.db.editModeLayout = "Shoulder Cam" -- (the stand-in's Edit Mode keeps no layout of ours)
	ns.ActiveLayoutName = function() return ns.db.editModeLayout end
end, "on Shoulder Cam", "full")

-- retail
-- demo: not released yet (the user, 2026-12-07): on Forever /cine welcome,
-- a new install's login and the minimap button keep the old window; only
-- /cine welcome demo opens the new one, the old one closing for it.
do
	print("== demo")
	local ns = Load("forever", { profileChosen = true, gameSettingsNoticeSeen = true })
	ns.HandleSlash("welcome")
	local old = rawget(_G, "CinematicWelcome")
	Check("demo: /cine welcome opens the old window", old ~= nil and old:IsShown() and #ns.WelcomeCards() > 0,
		#ns.WelcomeCards())
	Check("demo: the new one not built", ns.WelcomeForever.Window() == nil)
	ns.HandleSlash("welcome demo")
	local new = ns.WelcomeForever.Window()
	Check("demo: /cine welcome demo opens the new one", new ~= nil and new:IsShown() and new:GetName() == "CinematicWelcomeNew",
		new and new:GetName())
	Check("demo: the old one closed for it", not old:IsShown())
	Check("demo: ns.AfterWelcome is the old window's", ns.AfterWelcome(function() end) == false)
end

do
	print("== retail")
	local ns = Load("retail")
	Check("retail: no Forever window", ns.WelcomeForever == nil)
	ns.ShowWelcome()
	Check("retail: the old window, its level cards", #ns.WelcomeCards() > 0, #ns.WelcomeCards())
end

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
