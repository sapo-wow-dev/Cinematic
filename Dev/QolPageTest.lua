-- /cine debug qolpage: Settings > Quality of Life, the Keyboard Map and Wheels (UI/QolPage.lua, QoL/WheelsPage.lua, one
-- page since 2026-12-28). Nothing to do: it opens the pages, presses their own controls and says DONE. Steps:
--   leave   Quality of Life left out (one Reload, only if it was on at login)
--   late    turned on by its row with no reload: its code runs then, no Reload box, the wheels there, how long it took.
--           Every step after this one runs on it as turned on late
--   kept    what the update made of your own settings: logged, nothing old left
--   row     Settings: its row above "+ More", no line for it in the left list; off and on again at once, no box
--   page    every line opened: words whole, nothing over anything, the page seen; a shot of each
--   works   the helpers' own switches: the Reload button, the XP bar's words, the drag strips come and go at once
--   map     the Keyboard Map's view, its lines, "Open the map"
--   wheels  the list and the ring; each wheel opened with what's on it; one of yours made, named and deleted; Wheels off:
--           no wheel's key does anything
--   links   the old pages' names, and Reset page
-- Offline twins: Tools/offline/qolpage.lua, qolpagematrix.lua. Ledger: Tools/tests/qol-page.md.
-- Into CinematicDB.qolPageTest. Dev copy only.
local _, ns = ...

local HELPERS = { "dragEquipCharacter", "talentLink", "talentCalc", "ahDressUp", "centerPanels", "centerPanelsMiddle", "dragPanels", "chatCopyButton",
	"chatHistory", "chatHistoryTime", "chatKeepTab", "loginZoom", "reloadButton", "reloadKeepWindows", "addonListAll", "xpLeft", "hideCombatText" }
local SWITCHES = { "handleFishing", "handleHunter", "handleDruid", "keyboardMap", "wheelsOn" }
local WHEELS = { "wheelMasterOn", "wheelYoursOn", "wheelCameraOn", "wheelMenuOn", "wheelMarkerOn", "wheelWorldOn" }

local function Views() return ns.settingsTab and ns.settingsTab.views end
local function Click(r, button, wait)
	button:GetScript("OnClick")(button, "LeftButton")
	r:Sleep(wait or 0.4)
end
-- A view opened by an old page's name; nil (the step failed) if it isn't there to see.
local function Open(r, name, which)
	ns.OpenOptions(name)
	r:Sleep(0.8)
	local views = Views()
	local view = views and views[which]
	if not (view and view.P and ns.Flag(view:IsVisible()) and view:GetEffectiveAlpha() > 0.9) then
		r:Fail(("%s: the %s view isn't on screen"):format(name, which))
		return nil
	end
	return view, view.P
end
-- The page as it is: its words whole, nothing over anything (the pages' own check), and a shot.
local WHAT = { "cut", "over", "past", "under", "covered", "boxed", "clash", "empty", "column" }
local function Look(r, label)
	local found, list = { ns.PageLayoutFindings(ns.SettingsPageCanvas("CineMode")) }, {}
	for i, what in ipairs(WHAT) do
		for _, each in ipairs(type(found[i]) == "table" and found[i] or {}) do list[#list + 1] = what .. ": " .. tostring(each) end
	end
	r:Verdict(#list == 0, label .. ": words whole, nothing on anything" .. (#list > 0 and ": " .. table.concat(list, "; ") or ""))
	r:Shot(label, { behind = _G.SettingsPanel })
end
-- Every switch in sight has its colors: painted as its setting is. (White on the page's first open, 2026-12-28.)
local function Painted(r, view, label)
	local n, wrong = 0, {}
	local function Walk(frame)
		if not ns.Flag(frame:IsVisible()) then return end
		if frame.knob and frame.track and frame.On then
			n = n + 1
			if frame.on ~= frame.On() then wrong[#wrong + 1] = tostring(frame.searchLabel) end
		end
		for _, child in ipairs({ frame:GetChildren() }) do Walk(child) end
	end
	Walk(view)
	r:Verdict(n > 0 and #wrong == 0, ("%s: %d switches drawn as they're set%s"):format(label, n,
		#wrong > 0 and ", not " .. table.concat(wrong, ", ") or ""))
end
local function Lines(P, Fn)
	for _, card in ipairs(P.cards) do
		for _, row in ipairs(card.lines) do if row.label then Fn(row) end end
	end
end
local function Icons(ring)
	local n = 0
	for _, icon in ipairs(ring.icons) do if icon:IsShown() then n = n + 1 end end
	return n
end
local function Hold(r)
	for _, list in ipairs({ HELPERS, SWITCHES, WHEELS }) do
		for _, key in ipairs(list) do r:Set(key, ns.db[key]) end
	end
	for _, key in ipairs({ "masterWheelOrder", "masterWheelOff", "customWheels", "wheelExtras" }) do
		r:Set(key, ns.db[key] and _G.CopyTable(ns.db[key]) or nil)
	end
end

ns.TestKit.Define({
	name = "qolpage",
	key = "qolPageTest",
	title = "Quality of Life, one page",
	about = "Settings' Quality of Life row, its page, the Keyboard Map and Wheels: opened, pressed, put back. Nothing to do",
	gamepad = false,
	settings = { "loadQoL", "handleFishing", "handleHunter", "handleDruid", "keyboardMap", "wheelsOn", "wheelMasterOn" },
	putBack = function()
		if not InCombatLockdown() then
			ns.SyncPart("qol") -- (off again if you had it off)
			if ns.ApplyWheelSwitches then ns.ApplyWheelSwitches() end
			if ns.RefreshPanelStrips then ns.RefreshPanelStrips() end
			if ns.RefreshXpLeft then ns.RefreshXpLeft() end
		end
	end,
	steps = {
		{ key = "leave", title = "Quality of Life left out (one Reload if it's on)", run = function(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			if _G.CinematicMarkerWheel == nil then return r:Pass("left out already") end
			r:Set("loadQoL", false)
			r:WaitFor("Click Reload, to start without Quality of Life (back as you had it at the end).",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "late", title = "turned on with no reload", handsOff = true, run = function(r)
			if _G.CinematicMarkerWheel ~= nil then return r:Abort("its code ran at login (step leave)") end
			if InCombatLockdown() then return r:Skip("in a fight") end
			r:Set("reloadButton", true)
			r:Verdict(not ns.ModuleLoaded("qol") and not ns.Setting("reloadButton"), "left out: its switches read off")
			ns.OpenCineModeSettings()
			r:Sleep(1)
			local row = Views().home.P.helpers
			r:Verdict(not row.switch.On() and not row.chev:IsShown(), "its row off, no arrow")
			r:Shot("Settings, Quality of Life off", { behind = _G.SettingsPanel })
			r:Set("loadQoL", false)
			local began = debugprofilestop()
			row.switch:GetScript("OnClick")(row.switch, "LeftButton")
			r:Log(("turned on in %.1f ms"):format(debugprofilestop() - began))
			r:Sleep(1.6)
			local function Box() return ns.PopupVisible(ns.MODULES_RELOAD_POPUP) and true or false end
			r:Verdict(ns.ModuleLoaded("qol") and row.switch.On() and row.chev:IsShown() and not Box(), "on at once, its arrow, no Reload box")
			local wheel = _G.CinematicMarkerWheel
			r:Verdict(wheel and _G.CinematicMasterWheel and _G.CinematicMenuWheel and _G.CinematicCustomWheel8 and true or false, "every wheel made")
			r:Verdict(wheel and math.abs(wheel:GetScale() - UIParent:GetEffectiveScale()) < 0.001, "at the UI's scale, as login does it")
			local b = _G.CinematicReloadButton
			r:Verdict(b and ns.Flag(b:IsShown()), "the Reload button up")
			r:Shot("Settings, Quality of Life just turned on", { behind = _G.SettingsPanel })
		end },
		{ key = "kept", title = "your settings after the update", handsOff = true, run = function(r)
			if not ns.ModuleLoaded("qol") then return r:Abort("Quality of Life isn't on (step late)") end
			local db = ns.db
			for name, list in pairs({ helpers = HELPERS, switches = SWITCHES, wheels = WHEELS }) do
				local on = {}
				for _, key in ipairs(list) do if db[key] then on[#on + 1] = key end end
				r:Log(("%s on: %s"):format(name, #on > 0 and table.concat(on, ", ") or "none"))
			end
			r:Verdict(rawget(db, "handleQuality") == nil and rawget(db, "druidCatProwl") == nil, "the old page's switch and the Druid tick are gone")
			local any = false
			for _, key in ipairs(WHEELS) do any = any or db[key] end
			r:Log(("Wheels %s, a wheel of its own on: %s"):format(tostring(db.wheelsOn), tostring(any and true or false)))
			for _, key in ipairs(HELPERS) do
				if key ~= "centerPanelsMiddle" and key ~= "chatHistoryTime" and (ns.Setting(key) and true or false) ~= (db[key] and true or false) then
					r:Fail(key .. " doesn't go by its own switch")
				end
			end
		end },
		{ key = "row", title = "Settings' row, off and on", handsOff = true, run = function(r)
			if not ns.ModuleLoaded("qol") then return r:Skip("not loaded") end
			ns.OpenCineModeSettings()
			r:Sleep(1)
			local views = Views()
			local row = views and views.home.P.helpers
			if not (row and ns.Flag(row:IsVisible())) then return r:Fail("no Quality of Life row on Settings") end
			r:Verdict(row.switch.On() and row.chev:IsShown() and not row.button, "on: its arrow, no Reload")
			r:Set("reloadButton", true)
			r:Sleep(1.6)
			r:Verdict(not (ns.TestLineCategory and ns.TestLineCategory("Quality of life")), "no line for it in the left list")
			Look(r, "Settings")
			local ask, asked = ns.AskModulesReload, 0
			ns.AskModulesReload = function() asked = asked + 1 end -- (no box over the shot; nothing reloads)
			Click(r, row.switch)
			r:Sleep(1.6)
			local b = _G.CinematicReloadButton
			r:Verdict(not row.switch.On() and not row.chev:IsShown() and asked == 0 and not ns.ModuleLoaded("qol")
				and not ns.Flag(b:IsShown()) and _G.CinematicMarkerWheel:GetAttribute("cineoff"),
				"off: no arrow, no reload asked, the Reload button gone, a wheel's key dead")
			Look(r, "Settings, Quality of Life turned off")
			Click(r, row.switch)
			ns.AskModulesReload = ask
			r:Sleep(1.6)
			r:Verdict(row.switch.On() and row.chev:IsShown() and asked == 0 and ns.ModuleLoaded("qol") and ns.Flag(b:IsShown()), "on again: as it was")
			Click(r, row)
			r:Verdict(views.qol:IsVisible(), "a click on it opens its page")
			Painted(r, views.qol, "Quality of Life, just opened") -- (nothing refreshed first: that hid the white switches)
			r:Shot("Quality of Life, just opened", { behind = _G.SettingsPanel })
			Click(r, views.qol.back)
			r:Verdict(views.home:IsVisible(), "< Settings goes back")
		end },
		{ key = "page", title = "every line opened", handsOff = true, run = function(r)
			if not ns.ModuleLoaded("qol") then return r:Skip("not loaded") end
			Hold(r)
			for _, key in ipairs({ "handleFishing", "handleHunter", "handleDruid", "keyboardMap", "centerPanels", "dragPanels", "chatHistory", "loginZoom" }) do
				r:Set(key, true)
			end
			ns.TestKit.CloseSettings() -- (opened again, it reads the settings just set)
			r:Sleep(0.5)
			local view, P = Open(r, "Quality Settings", "qol")
			if not view then return end
			Painted(r, view, "Quality of Life")
			Look(r, "Quality of Life")
			Lines(P, function(line)
				if not line.sub then return end
				Click(r, line, 0.6)
				r:Verdict(line.list.open == line and line.sub.lines[1]:IsVisible(), line.label .. ": a click opens it")
				Look(r, line.label)
			end)
			local _, class = UnitClass("player")
			r:Verdict((P.rows.Hunter ~= nil) == (class == "HUNTER" and not ns.isRetail), "Hunter's line on hunters only")
			r:Verdict((P.rows.Druid ~= nil) == (ns.DruidHelpers() and true or false), "Druid's on druids only")
		end },
		{ key = "works", title = "the switches work at once", handsOff = true, run = function(r)
			if not ns.ModuleLoaded("qol") then return r:Skip("not loaded") end
			Hold(r)
			for _, key in ipairs({ "reloadButton", "xpLeft", "dragPanels" }) do r:Set(key, false) end
			local view, P = Open(r, "Quality Settings", "qol")
			if not view then return end
			local by = {}
			Lines(P, function(line)
				for _, row in ipairs(line.sub and line.sub.lines or {}) do
					if row.switch and row.switch.settingKey then by[row.switch.settingKey] = row.switch end
				end
			end)
			local function Reload() local b = _G.CinematicReloadButton return b and ns.Flag(b:IsShown()) or false end
			for _, on in ipairs({ true, false }) do
				Click(r, by.reloadButton, 1.6)
				r:Verdict(ns.db.reloadButton == on and Reload() == on, ("Reload button %s: %s"):format(on and "on" or "off", tostring(Reload())))
			end
			for key, name in pairs({ xpLeft = "RefreshXpLeft", dragPanels = "RefreshPanelStrips" }) do
				local was, ran = ns[name], 0
				if was then
					ns[name] = function(...) ran = ran + 1 return was(...) end
					Click(r, by[key])
					r:Verdict(ns.db[key] == true and ran > 0, key .. " on: applied at once")
					Click(r, by[key])
					r:Verdict(ns.db[key] == false and ran > 1, key .. " off: too")
					ns[name] = was
				end
			end
		end },
		{ key = "map", title = "the Keyboard Map", handsOff = true, run = function(r)
			if not ns.ModuleLoaded("qol") then return r:Skip("not loaded") end
			Hold(r)
			r:Set("keyboardMap", true)
			local view, P = Open(r, "Keyboard Map", "map")
			if not view then return end
			Look(r, "Keyboard Map")
			Lines(P, function(line)
				if not line.sub then return end
				Click(r, line, 0.6)
				Look(r, "Keyboard Map: " .. line.label)
			end)
			Click(r, P.openMap, 1)
			local board = ns.KeyboardMapFrame and ns.KeyboardMapFrame() or _G.CinematicKeyboardMap
			r:Verdict(board and ns.Flag(board:IsVisible()), "Open the map opens it")
			r:Shot("the map", {})
			if ns.KeyboardMapClose then ns.KeyboardMapClose() end
		end },
		{ key = "wheels", title = "Wheels", handsOff = true, run = function(r)
			if not ns.ModuleLoaded("qol") then return r:Skip("not loaded") end
			if InCombatLockdown() then return r:Skip("in a fight") end
			Hold(r)
			for _, key in ipairs(WHEELS) do r:Set(key, true) end
			r:Set("wheelsOn", true)
			ns.ApplyWheelSwitches()
			local view, P = Open(r, "Wheels", "wheels")
			if not view then return end
			local W = P.wheels
			local on = 0
			for _, item in ipairs(ns.MasterWheelOrder()) do if item.on then on = on + 1 end end
			r:Verdict(Icons(W.ring) == on and W.key:IsShown(), ("the Master Wheel: %d on it, %d drawn, its key under it"):format(on, Icons(W.ring)))
			r:Verdict(W.rows.vision == nil and _G.CinematicVisionWheel == nil, "no Vision Wheel (gone since 2026-12-28)")
			Look(r, "Wheels")
			for _, key in ipairs({ "camera", "menu", "marker", "world" }) do
				local row = W.rows[key]
				if row then
					Click(r, row, 0.6)
					r:Verdict(row.sub:IsShown() and Icons(W.ring) > 0, ("%s opened: %d icons on its ring"):format(key, Icons(W.ring)))
					Look(r, "Wheels: " .. key)
				end
			end
			local n = #ns.CustomWheels()
			Click(r, W.new, 0.6)
			local mine = ns.CustomWheels()[n + 1]
			local row = mine and W.rows["custom" .. mine.pool]
			r:Verdict(row and row.sub:IsShown(), "+ New wheel: one made, open")
			if row then
				row.sub.name:SetText("Test wheel")
				row.sub.name:GetScript("OnTextChanged")(row.sub.name, true) -- (as typed: SetText alone isn't kept)
				row.sub.name:GetScript("OnEditFocusLost")(row.sub.name)
				r:Sleep(0.3)
				r:Verdict(mine.name == "Test wheel" and row.text:GetText() == "Test wheel", "named: its line says so")
				Click(r, row.sub.add, 0.6)
				Look(r, "Wheels: one of yours")
				StaticPopupDialogs.CINEMATIC_WHEEL_DELETE.OnAccept(nil, mine)
				r:Sleep(0.4)
				r:Verdict(#ns.CustomWheels() == n and not row:IsShown(), "deleted: its line gone")
			end
			local wheel = _G.CinematicMarkerWheel
			r:Set("wheelsOn", false)
			ns.ApplyWheelSwitches()
			r:Verdict(wheel and wheel:GetAttribute("cineoff") and true or false, "Wheels off: the Marker Wheel's key does nothing")
			r:Set("wheelsOn", true)
			ns.ApplyWheelSwitches()
			r:Verdict(wheel and not wheel:GetAttribute("cineoff"), "on: it opens")
		end },
		{ key = "links", title = "the old pages' names", handsOff = true, run = function(r)
			if not ns.ModuleLoaded("qol") then return r:Skip("not loaded") end
			local wrong = {}
			for name, place in pairs(ns.QOL_PAGES) do
				if ns.QolPage(name) then
					ns.OpenOptions(name)
					r:Sleep(0.15)
					if not ns.Flag(Views()[place.view]:IsVisible()) then wrong[#wrong + 1] = name end
				end
			end
			r:Verdict(#wrong == 0, "each opens its place: " .. (#wrong > 0 and table.concat(wrong, ", ") or "all"))
			Hold(r)
			r:Set("kbKeySize", 60)
			r:Set("reloadButton", true)
			if not Open(r, "Keyboard Map", "map") then return end
			StaticPopupDialogs.CINEMATIC_RESET_PAGE.OnAccept(nil, ns.settingsTab.Resets())
			r:Verdict(ns.db.kbKeySize ~= 60 and ns.db.reloadButton == true, "Reset page on the Keyboard Map: its own settings only")
			ns.TestKit.CloseSettings()
		end },
	},
})
