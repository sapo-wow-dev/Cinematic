-- Settings > Quality of Life, the Keyboard Map and Wheels (UI/QolPage.lua, QoL/WheelsPage.lua, 2026-12-28) in the Menu
-- Lab's window: every setting the old hub's pages had still on a line or recorded under its old page, every control
-- changes a setting and back, the old pages' names land on their view with their row open, the switches, the wheels'
-- list (on the master wheel, its order, one of yours made, named and deleted), Reset only for the view shown.
--   python -I Tools/offline/many.py --clients qolpage
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local out = "Tools/style-lab/out/qolpage-" .. client .. ".json"
local fails, tried = 0, 0
local function Check(ok, text, more)
	tried = tried + 1
	if not ok then fails = fails + 1 print("FAIL " .. text .. (more ~= nil and " (" .. tostring(more) .. ")" or "")) end
end
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db, kit = ns.GetDB(), ns.lowHealthKit
	local warned = #wow.warnings
	local function Snap()
		local made = {}
		for key, value in pairs(db) do if type(value) ~= "table" then made[key] = value end end
		return made
	end
	local function Changed(was)
		for key, value in pairs(Snap()) do if was[key] ~= value then return key end end
		return nil
	end
	local function PutBack(was)
		for key in pairs(Snap()) do if was[key] == nil then db[key] = nil end end
		for key, value in pairs(was) do db[key] = value end
		kit.Refresh()
	end

	-- The links: an old page's name, its view and its row.
	local function Open(name)
		ns.OpenOptions(name)
		Flush(SettingsPanel, 0.6)
	end
	Open("Quality Settings")
	local tab = ns.settingsTab
	if not tab then Check(false, "no Settings tab") return end
	local views, canvas = tab.views, ns.SettingsPageCanvas("CineMode")
	Check(views.qol and views.qol:IsVisible() and views.qol.P, "the old Settings page's name: the Quality of Life view")
	if not (views.qol and views.qol.P) then return end
	db.handleFishing = true
	Open("Fishing")
	local P = views.qol.P
	Check(P.rows.Fishing.list.open == P.rows.Fishing, "Fishing's name: its row open")
	Open("Keyboard Map")
	Check(views.map:IsVisible() and not views.qol:IsShown(), "Keyboard Map's: its view")
	views.map.back:Click()
	Check(views.qol:IsVisible(), "< Quality of Life: back")
	Open("Marker wheel")
	local W = views.wheels.P and views.wheels.P.wheels
	Check(views.wheels:IsVisible() and W and W.rows.marker.sub and W.rows.marker.sub:IsShown(), "Marker wheel's: Wheels, that one open")
	if not W then return end
	for name, place in pairs(ns.QOL_PAGES) do
		if ns.QolPage(name) then
			Open(name)
			Check(views[place.view]:IsVisible(), "opens: " .. name)
			Check(ns.HasOptionsPage(name), "known as a page: " .. name)
			Check(ns.PageIcon(name) ~= nil and ns.PageLabel(name) == place.label, "its icon and name: " .. name, ns.PageLabel(name))
		end
	end
	Check(table.concat(ns.PagePath("Keyboard Map").crumbs, " / ") == "Settings / Quality of Life / Keyboard Map", "its place in the menu",
		table.concat(ns.PagePath("Keyboard Map").crumbs, " / "))
	Check(not ns.PageHub("Fishing"), "no hub left")

	-- Every setting recorded under the page it was on (the profile parts look them up by it).
	local pages = ns.PageSettings({ { canvas = canvas } })
	local function Kept(page, key, section)
		local at = pages[page] and pages[page].keys[key]
		Check(at ~= nil, page .. " has " .. key)
		if at and section ~= nil then Check(at == section, ("%s: %s's section"):format(page, key), at) end
	end
	for key, section in pairs({ centerPanels = "Windows", centerPanelsMiddle = "Windows", dragPanels = "Windows", reloadKeepWindows = "Windows",
		dragEquipCharacter = "Gear and talents", chatCopyButton = "Chat", chatHistory = "Chat", chatHistoryTime = "Chat", chatKeepTab = "Chat",
		loginZoom = "Login and reload", loginZoomDistance = "Login and reload",
		addonListAll = "Login and reload", xpLeft = "Text on screen" }) do Kept("Quality Settings", key, section) end
	-- (Gone since 2026-12-28, the user: "get rid of these 2".)
	for _, key in ipairs({ "reloadButton", "hideCombatText", "talentLink" }) do
		Check(pages["Quality Settings"].keys[key] == nil and ns.DEFAULTS[key] == nil, "gone: " .. key)
	end
	for _, key in ipairs({ "handleFishing", "fishRightClickCast", "fishInteractCast", "fishJumpCast", "fishMouse3Cast", "fishMouse4Cast",
		"fishMouse5Cast", "fishRecastDelay", "fishQuickRecast", "fishMissPause", "fishRightClickReel", "hideFishingCastBar", "fishVolume", "fishMasterVolume",
		"fishSfxVolume", "fishVolumeBackground" }) do Kept("Fishing", key) end
	if ns.isRetail then Check(pages.Fishing.keys.fishLure == nil, "no lure row on retail") else Kept("Fishing", "fishLure") end
	for _, key in ipairs({ "keyboardMap", "kbLayout", "kbExtended", "kbMouse", "kbRound", "kbKeySize", "kbWidth", "kbHeight", "kbTextScale",
		"kbHideUnbound", "kbHideEmpty", "kbHideCommands", "kbSplitWords", "kbColorAction", "kbColorActionR", "kbColorUnbound" }) do
		Kept("Keyboard Map", key)
	end
	for page, key in pairs({ ["Master wheel"] = "wheelMasterOn", ["Your wheels"] = "wheelYoursOn", ["Camera wheel"] = "wheelCameraOn",
		["Menu wheel"] = "wheelMenuOn", ["Marker wheel"] = "wheelMarkerOn", ["Ground marker wheel"] = "wheelWorldOn" }) do Kept(page, key) end
	Kept("Master wheel", "wheelsOn")
	Check(pages.CineMode.keys.handleFishing == nil and pages.CineMode.keys.kbLayout == nil, "none of them counted as Settings' own")

	-- Every control changes a setting, and goes back.
	local rows = {}
	local function Use(row, name)
		local was = Snap()
		if row.switch then
			row.switch:Click()
			Check(Changed(was) ~= nil, name .. ": its switch changes a setting")
			row.switch:Click()
			if row.label ~= "Wheels" then Check(Changed(was) == nil, name .. ": and back", Changed(was)) end
			PutBack(was)
		end
		if row.slider then
			local lo, hi = row.slider:GetMinMaxValues()
			local to = math.abs(row.slider:GetValue() - lo) < 0.01 and hi or lo
			row.slider:SetValue(to)
			row.slider:GetScript("OnValueChanged")(row.slider, to)
			Check(Changed(was) ~= nil, name .. ": its slider changes a setting")
			PutBack(was)
		end
	end
	local function All(list, under)
		for _, row in ipairs(list.lines) do
			if row.label then
				rows[under .. row.label] = row
				Use(row, under .. row.label)
			end
			if row.sub then All(row.sub, under .. row.label .. " > ") end
		end
	end
	Open("Quality Settings")
	for _, card in ipairs(P.cards) do All(card, "") end
	Open("Keyboard Map")
	for _, card in ipairs(views.map.P.cards) do All(card, "Map: ") end
	for _, name in ipairs({ "Windows", "Gear and talents", "Chat", "Login and reload", "Text on screen", "Fishing", "Keyboard Map", "Wheels",
		"Map: Key", "Map: Layout", "Map: Key size", "Map: Round keys", "Map: Hide", "Map: Colors" }) do Check(rows[name], "a line: " .. name) end
	Check((rows["Windows > Dressing room at the Auction House"] ~= nil) == not ns.isRetail, "the Auction House's: not on retail")

	-- What's beside a group: how many of its are on.
	Open("Quality Settings")
	local was = Snap()
	for _, key in ipairs({ "centerPanels", "dragPanels", "reloadKeepWindows", "ahDressUp" }) do db[key] = false end
	kit.Refresh()
	Check(rows.Windows.value:GetText() == "Off", "none on: Off", rows.Windows.value:GetText())
	db.centerPanels, db.dragPanels = true, true
	kit.Refresh()
	Check(rows.Windows.value:GetText() == "2 on", "two on", rows.Windows.value:GetText())
	P.Open(rows.Windows, true)
	Check(rows["Windows > Dead center"]:IsShown() and rows["Windows > Drag to move"].button:IsShown(), "on: Dead center and Put back there")
	db.centerPanels, db.dragPanels = false, false
	kit.Refresh()
	Check(not rows["Windows > Dead center"]:IsShown() and not rows["Windows > Drag to move"].button:IsShown(), "off: neither")
	Check(ns.Setting("centerPanels") == false, "a helper goes by its own switch only")
	db.centerPanels = true
	Check(ns.Setting("centerPanels") == true, "...on")
	PutBack(was)

	-- A row that leads to a view: only while it's on.
	for name, key in pairs({ ["Keyboard Map"] = "keyboardMap", Wheels = "wheelsOn" }) do
		db[key] = false
		kit.Refresh()
		Check(not rows[name].chev:IsShown(), name .. " off: no arrow")
		rows[name]:Click()
		Check(views.qol:IsShown(), "...and a click stays")
		db[key] = true
		kit.Refresh()
		rows[name]:Click()
		Check(not views.qol:IsShown(), name .. " on: a click opens it")
		Open("Quality Settings")
	end
	PutBack(was)

	-- The wheels' switch: the first time every wheel with it; later, as they were.
	local SWITCHES = { "wheelMasterOn", "wheelYoursOn", "wheelCameraOn", "wheelMenuOn", "wheelMarkerOn", "wheelWorldOn" }
	for _, key in ipairs(SWITCHES) do db[key] = false end
	db.wheelsOn = false
	Check(not ns.WheelOn("wheelMasterOn"), "Wheels off: none opens")
	ns.FlipPageSwitch("Wheels")
	Check(db.wheelsOn and db.wheelMasterOn and db.wheelMarkerOn and db.wheelYoursOn, "Wheels on, none before: all")
	ns.FlipPageSwitch("Wheels")
	Check(not ns.WheelOn("wheelMarkerOn") and db.wheelMarkerOn, "off: none opens, each kept")
	db.wheelMarkerOn = false
	ns.FlipPageSwitch("Wheels")
	Check(db.wheelMarkerOn == false and ns.WheelOn("wheelCameraOn"), "on again: one off before stays")

	-- (No Vision Wheel since 2026-12-28, the user: "get rid of vision wheel". A saved order may still name it.)
	db.masterWheelOrder = { "vision", "marker" }
	Check(ns.MasterWheelOrder()[1].choice.key == "marker" and not W.rows.vision, "a saved order naming the Vision Wheel: left off")
	Check(rawget(_G, "CinematicVisionWheel") == nil and ns.QolPage("Vision wheel") == nil and ns.DEFAULTS.wheelVisionOn == nil, "no Vision Wheel")
	db.masterWheelOrder = nil
	-- The list: a switch puts it on the master wheel, and wakes it.
	Open("Wheels")
	Check(not W.rows.marker.switch.On(), "Marker wheel: shown off")
	W.rows.marker.switch:Click()
	Check(db.wheelMarkerOn and W.rows.marker.switch.On(), "its switch on: on, and its own key works")
	W.rows.marker.switch:Click()
	Check(db.wheelMarkerOn and not W.rows.marker.switch.On(), "off: off the master wheel, its own key still works")
	local function Ring()
		local n = 0
		for _, icon in ipairs(W.ring.icons) do if icon:IsShown() then n = n + 1 end end
		return n
	end
	local n = Ring()
	W.rows.marker.switch:Click()
	Check(Ring() == n + 1, "the ring beside it: one more", Ring() .. " from " .. n)
	Check(W.key:IsShown(), "none open: the Master Wheel's key")
	W.rows.marker:Click()
	Check(not W.key:IsShown() and W.rows.marker.sub:IsShown(), "one open: its lines, no Master Wheel key")
	Check(Ring() >= 8, "...and its own ring", Ring())
	local function At(key)
		for i, item in ipairs(ns.MasterWheelOrder()) do if item.choice.key == key then return i, item end end
	end
	local at = At("marker")
	W.rows.marker.sub[at > 1 and "up" or "down"]:Click()
	Check(At("marker") == (at > 1 and at - 1 or at + 1), "Place: moved one", At("marker"))
	-- An icon of your own on it.
	local extras = #ns.WheelExtras("marker", true)
	W.rows.marker.sub.add:Click()
	Check(#ns.WheelExtras("marker", true) == extras + 1, "+ Add an icon: one more")
	local slot = W.rows.marker.sub.editor.rows[extras + 1]
	Check(slot and slot:IsShown(), "...its lines")
	slot.remove:Click()
	Check(#ns.WheelExtras("marker", true) == extras and not slot:IsShown(), "x: gone")

	-- One of yours: made, on the master wheel, open; named; deleted.
	local had = #ns.CustomWheels()
	W.new:Click()
	local mine = ns.CustomWheels()[had + 1]
	Check(mine, "+ New wheel: one made")
	if mine then
		local key = "custom" .. mine.pool
		local row = W.rows[key]
		Check(row and row.sub and row.sub:IsShown() and row.switch.On(), "...on the master wheel, open")
		row.sub.name:SetText("Travel")
		row.sub.name:GetScript("OnTextChanged")(row.sub.name, true)
		row.sub.name:GetScript("OnEditFocusLost")(row.sub.name)
		Check(mine.name == "Travel" and row.text:GetText() == "Travel", "named", mine.name)
		StaticPopupDialogs.CINEMATIC_WHEEL_DELETE.OnAccept(nil, mine)
		Check(#ns.CustomWheels() == had and not row:IsShown(), "deleted: its row gone")
	end
	-- Yours had one switch between them: one turned on doesn't bring the others onto the master wheel.
	local one, two = ns.NewCustomWheel(ns.CUSTOM_WHEEL_TEMPLATES[1]), ns.NewCustomWheel(ns.CUSTOM_WHEEL_TEMPLATES[1])
	ns.PutOnMasterWheel("custom" .. one.pool, true)
	ns.PutOnMasterWheel("custom" .. two.pool, true)
	db.wheelYoursOn = false
	kit.Refresh()
	Check(not W.rows["custom" .. one.pool].switch.On(), "yours off from before: shown off")
	W.rows["custom" .. one.pool].switch:Click()
	Check(W.rows["custom" .. one.pool].switch.On() and not W.rows["custom" .. two.pool].switch.On(), "one turned on: only that one")
	ns.DeleteCustomWheel(two)
	ns.DeleteCustomWheel(one)

	-- Reset: the view shown's settings only, its switches left as they are.
	Open("Keyboard Map")
	db.keyboardMap, db.kbKeySize, db.xpLeft = true, 60, true
	local reset = tab.Resets()
	Check(reset ~= nil and reset == views.map.rec, "Reset on the Keyboard Map: its own")
	local function Reset(content) StaticPopupDialogs.CINEMATIC_RESET_PAGE.OnAccept(nil, content) end
	Reset(reset)
	Check(db.kbKeySize == ns.DEFAULTS.kbKeySize and db.xpLeft == true and db.keyboardMap == true, "...its size back, the rest left")
	Open("Quality Settings")
	db.handleFishing, db.fishRecastDelay = true, 2.5
	Reset(tab.Resets())
	Check(db.xpLeft == ns.DEFAULTS.xpLeft and db.fishRecastDelay == ns.DEFAULTS.fishRecastDelay and db.handleFishing == true,
		"Reset on Quality of Life: helpers and Fishing's back, its switch left", tostring(db.xpLeft) .." " .. tostring(db.fishRecastDelay))
	ns.OpenCineModeSettings()
	Check(tab.Resets() == nil, "Settings itself: the page's own Reset")
	PutBack(was)

	-- The row on Settings.
	local helpers = tab.views.home.P.helpers
	Check(helpers.chev:IsShown() and not helpers.button, "Settings' row: an arrow, no Reload")
	local asked
	local Ask = ns.AskModulesReload
	ns.AskModulesReload = function() asked = true end
	helpers.switch:Click()
	kit.Refresh()
	-- (No reload since 2026-12-28, the user: "make it so it doesnt require a reload".)
	Check(not ns.ModuleWanted("qol") and not ns.ModuleLoaded("qol") and not asked, "off: at once, no reload asked")
	Check(not helpers.chev:IsShown(), "...no arrow")
	ns.OpenOptions("Keyboard Map")
	Flush(SettingsPanel, 0.6)
	Check(views.home:IsVisible() and not views.map:IsShown(), "...one of its views asked for: Settings")
	Check(not (views.qol.searchAlways or views.map.searchAlways or views.wheels.searchAlways), "...nor found by a search")
	helpers.switch:Click()
	kit.Refresh()
	Check(ns.ModuleLoaded("qol") and helpers.chev:IsShown() and not asked and views.map.searchAlways, "on again: as it was, no reload asked")
	ns.AskModulesReload = Ask

	-- /cine find: each lands on its line, opened.
	for _, key in ipairs({ "centerPanels", "chatHistory", "xpLeft", "kbRound", "kbHideEmpty" }) do
		ns.OpenCineModeSettings()
		ns.OpenSettingByKey(key)
		Flush(SettingsPanel, 0.6)
		local control
		local function Walk(frame)
			if rawget(frame, "settingKey") == key then control = control or frame end
			for _, child in ipairs({ frame:GetChildren() }) do Walk(child) end
		end
		Walk(views.qol)
		Walk(views.map)
		Check(control and control:IsVisible(), "/cine find " .. key .. ": on screen")
	end
	for i = warned + 1, #wow.warnings do Check(false, "a warning", wow.warnings[i]) end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=cinematic")
os.remove(out)
print(fails == 0 and ("PASS qolpage: %d checks"):format(tried) or ("FAIL qolpage: %d of %d"):format(fails, tried))
if fails > 0 or tried == 0 then os.exit(1) end
