-- Cinematic > Settings, one page (UI/SettingsPage.lua, 2026-12-26) in the Menu Lab's window: every setting its six tabs
-- had still here or still recorded, every control changes a setting, Turns off in says what's on, your own rule counts
-- only once it says something, Profile and Keybinds open and close, the old links land on them, key groups work.
--   python -I Tools/offline/many.py --clients settingspage
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local out = "Tools/style-lab/out/settingspage-" .. client .. ".json"
local fails, tried = 0, 0
local function Check(ok, text, more)
	tried = tried + 1
	if not ok then fails = fails + 1 print("FAIL " .. text .. (more ~= nil and " (" .. tostring(more) .. ")" or "")) end
end
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db, kit = ns.GetDB(), ns.lowHealthKit
	local warned = #wow.warnings
	ns.OpenCineModeSettings()
	Flush(SettingsPanel, 0.6)
	local tab = ns.settingsTab
	local canvas = ns.SettingsPageCanvas("CineMode")
	Check(tab and tab.views.home:IsVisible(), "Settings opens on its first view")
	if not (tab and canvas) then return end
	local P = tab.views.home.P

	-- Every setting the tabs had: with a control, or recorded for Reset page and the profile parts.
	for _, key in ipairs({ "fadeUI", "fadeInTime", "fadeOutTime", "combatFadeInTime", "hiddenAlpha", "fadeInOnHostileCast",
		"calmTime", "calmEndsAtFull", "movingStillAfter", "movingBackAfter", "minimapButton", "minimapHelper", "menuBacking",
		"slashComplete" }) do Check(P.controls[key] ~= nil, "on the page: " .. key) end
	Check((P.controls.shareData ~= nil) == (ns.isForever and true or false), "Share boat times: Forever only")
	for _, exit in ipairs(ns.CINE_EXITS) do Check(ns.DEFAULTS[exit[1]] ~= nil, "has a default: " .. exit[1]) end
	local kept, pages = {}, ns.PageSettings({ { canvas = canvas } })
	for _, name in ipairs({ "CineMode", "Cinematic" }) do
		for key, section in pairs(pages[name] and pages[name].keys or {}) do kept[key] = section or name end
	end
	Check(kept.offInWorld == "Exit CineMode", "the exits' section, by its old name (the profile parts')", kept.offInWorld)
	for _, key in ipairs({ "calmFullAfter", "calmEndsAtFullPet", "returnDelay", "revealOnCast", "revealOnDrag", "exitByRow",
		"cineExitAlways", "stayInCombat", "stayWithWindows", "offInWorld", "offWhileMoving", "menuBacking", "minimapButton",
		"slashComplete", "outsideCinePlates", "outsideCineCameras" }) do Check(kept[key], "still recorded: " .. key) end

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
	local function Use(row, name)
		local was = Snap()
		if row.switch then
			row.switch:Click()
			Check(Changed(was) ~= nil, name .. ": its switch changes a setting")
			row.switch:Click()
			Check(Changed(was) == nil, name .. ": and back", Changed(was))
			PutBack(was)
		end
		if row.slider then
			local lo, hi = row.slider:GetMinMaxValues()
			local at = row.slider:GetValue()
			local to = math.abs(at - lo) < 0.01 and hi or lo
			row.slider:SetValue(to)
			row.slider:GetScript("OnValueChanged")(row.slider, to)
			Check(Changed(was) ~= nil, name .. ": its slider changes a setting")
			PutBack(was)
		end
		if row.picks and row.label ~= "Menu look" and row.label ~= "Distance unit" then -- (the account's, below)
			for _, button in ipairs(row.picks.buttons) do
				for _, other in ipairs(row.picks.buttons) do if other ~= button then other:Click() break end end
				local before = Snap()
				button:Click()
				Check(Changed(before) ~= nil, name .. ": picks " .. tostring(button.value))
				PutBack(was)
			end
		end
	end
	local rows = {}
	local function All(list, under)
		for _, row in ipairs(list.lines) do
			if row.label then
				rows[row.label] = row
				if row.label ~= "Cinematic layout" then Use(row, under .. row.label) end -- (more than one setting: at the end)
			end
			if row.sub then All(row.sub, under .. row.label .. " > ") end
		end
	end
	for _, card in ipairs(P.cards) do All(card, "") end
	for _, label in ipairs({ "Start in CineMode", "Fading", "After a fight", "Turns off in", "Profile", "Keybinds",
		"Minimap button", "Language", "Menu look", "Solid background" }) do Check(rows[label], "a line: " .. label) end
	local skin = CinematicDB.menuSkin
	rows["Menu look"].picks.buttons[2]:Click()
	Check(CinematicDB.menuSkin == "HD", "Menu look: HD")
	rows["Menu look"].picks.buttons[1]:Click()
	Check(CinematicDB.menuSkin == nil, "Menu look: Auto is none of its own")
	CinematicDB.menuSkin = skin
	if rows["Distance unit"] then -- (in English only)
		local unit = CinematicDB.distanceUnit
		rows["Distance unit"].picks.buttons[2]:Click()
		Check(CinematicDB.distanceUnit == "meters", "Distance unit: meters")
		rows["Distance unit"].picks.buttons[1]:Click()
		Check(CinematicDB.distanceUnit == nil, "Distance unit: yards is none of its own")
		CinematicDB.distanceUnit = unit
	end

	-- Fading: a name for its three times, Custom for others.
	local start = Snap()
	db.fadeInTime, db.fadeOutTime, db.combatFadeInTime = 0.5, 0.5, 0.1
	kit.Refresh()
	Check((rows.Fading.value:GetText() or "") == "", "Quick: no word beside it", rows.Fading.value:GetText())
	db.fadeOutTime = 7
	kit.Refresh()
	Check(rows.Fading.value:GetText() == "Custom", "other times: Custom", rows.Fading.value:GetText())
	PutBack(start)

	-- Turns off in: what's on, the kept-other-way ones too, and what Core makes of it.
	local off = rows["Turns off in"]
	for _, exit in ipairs(ns.CINE_EXITS) do db[exit[1]] = exit[1] == "stayInCombat" or exit[1] == "stayWithWindows" end
	db.exitByRow = false
	kit.Refresh()
	Check(off.value:GetText() == "Nothing", "none on: Nothing", off.value:GetText())
	P.Open(off, true)
	local shownCells = 0
	local function Cells(fn)
		for _, part in ipairs(off.sub.lines) do
			for _, cell in ipairs({ part:GetChildren() }) do if cell.switch and cell.key then fn(cell) end end
		end
	end
	Cells(function(cell)
		if cell:IsShown() then shownCells = shownCells + 1 end
		if not cell:IsShown() then
			Check(cell.key == "revealOnCast" or cell.key == "revealOnDrag", "hidden: only Casting and Dragging", cell.key)
			return
		end
		local was = Snap()
		cell.switch:Click()
		Check(Changed(was) == cell.key, "its switch: " .. cell.label, Changed(was))
		Check(off.value:GetText() == cell.label, "...and named beside Turns off in", off.value:GetText())
		cell.switch:Click()
		Check(Changed(was) == nil, "...and back: " .. cell.label, Changed(was))
	end)
	Check(shownCells == #ns.CINE_EXITS - 2, "Casting and Dragging: not for who never had them on", shownCells)
	db.stayInCombat = false
	Check(not ns.StaysInCombat(db), "Fights on: CineMode ends in a fight")
	db.offInParty, db.offInWorld, db.offInCities = true, true, true
	kit.Refresh()
	Check(off.value:GetText() == "Fights, Parties + 2", "four on: two names and a count", off.value:GetText())
	db.revealOnCast = true
	kit.Refresh()
	Cells(function(cell) if cell.key == "revealOnCast" then Check(cell:IsShown(), "Casting on from before: there") end end)
	Check(not rows["Back after stopping"]:IsShown(), "Moving off: no waits")
	db.offWhileMoving = true
	kit.Refresh()
	Check(rows["Back after stopping"]:IsShown(), "Moving on: its waits")
	PutBack(start)

	-- Your own rule: counts only once it says something, and beside the switches.
	local own, target = P.ownRule, nil
	local realOpen = ns.OpenRuleEditor
	ns.OpenRuleEditor = function(t) target = t end
	local rulesWere = db.frameRules and db.frameRules[ns.EXIT_ROW]
	db.exitByRow, db.cineExitAlways = false, false
	kit.Refresh()
	P.Open(off, true)
	if own:IsShown() then
		Check(own.add:IsShown() and not own.rule:IsShown(), "none: + Your own rule")
		own.add:Click()
		Check(target and target.Text() == "", "a new rule starts blank", target and target.Text())
		target.Close("")
		Check(not db.exitByRow, "closed blank: nothing")
		own.add:Click()
		target.Close("combat")
		Check(db.exitByRow and own.rule:IsShown() and not own.add:IsShown(), "a rule: counts, shown", own.rule.words:GetText())
		Check((off.value:GetText() or ""):find("your rule", 1, true) or (off.value:GetText() or ""):find("+", 1, true),
			"...and beside Turns off in", off.value:GetText())
		own.clear:Click()
		Check(not db.exitByRow and own.add:IsShown(), "x: gone")
	else
		Check(not ns.GRID_MENUS, "Your own rule: hidden only with no rule editor")
	end
	ns.OpenRuleEditor = realOpen
	if db.frameRules then db.frameRules[ns.EXIT_ROW] = rulesWere end
	PutBack(start)

	-- Profile: a view of its own, back again, the old link on it.
	rows.Profile:Click()
	Flush(SettingsPanel, 0.3)
	local profile = tab.views.profile
	Check(profile:IsVisible() and not tab.views.home:IsShown(), "Profile opens its view")
	local parts = ns.profileParts
	Check(parts and #parts.rows >= #ns.ProfileNames(), "a row for every profile")
	local gold = 0
	for _, row in ipairs(parts and parts.rows or {}) do if row:IsShown() and row.check:IsShown() then gold = gold + 1 end end
	Check(gold == (ns.ProfileChosen() and 1 or 0), "one ticked: the active one", gold)
	Check(profile:GetHeight() > #ns.ProfileNames() * 42, "the view's as tall as its rows", profile:GetHeight())
	profile.back:Click()
	Check(tab.views.home:IsVisible() and not profile:IsShown(), "< Settings: back")
	canvas.showProfiles()
	Check(profile:IsVisible(), "a link to Profiles: its view")

	-- Keybinds: the common ones, the rest under More, key groups.
	canvas.showKeybinds()
	Flush(SettingsPanel, 0.3)
	local keys = tab.views.keys
	Check(keys:IsVisible() and not profile:IsShown(), "a link to Keybinds: its view")
	local K = keys.P
	local common, rest = 0, 0
	for _, bind in ipairs(ns.KEYBIND_ROWS) do
		local row = K.keyRows[bind.action]
		if row and bind.common then common = common + 1 Check(row:IsShown(), "there: " .. bind.label) end
		if row and not bind.common then rest = rest + 1 Check(not row:IsShown(), "under More: " .. bind.label) end
	end
	Check(common == 5 and rest > 4, "five common keys", common .. ", " .. rest)
	Check(#ns.keybindRows == common + rest, "every key's row counted", #ns.keybindRows)
	K.moreKeys.more:Click()
	Check(K.keyRows.CINEMATIC_RELOAD:IsShown(), "More: the rest")
	K.moreKeys.more:Click()
	K.keyRows.CINEMATIC_RELOAD.openSection()
	Check(K.keyRows.CINEMATIC_RELOAD:IsShown(), "found by search: More opens")
	Check(not ns.keybindsOffButton:IsVisible(), "no keys off: no Turn keys back on")
	local had = #ns.KeyGroups()
	K.keyFoot.add:Click()
	Check(#ns.KeyGroups() == had + 1 and K.keyGroups[had + 1]:IsShown(), "+ Key for frames you pick: a row")
	local group = ns.KeyGroups()[had + 1]
	Check(K.keyGroups[had + 1].first.action == "CLICK " .. ns.FRAME_KEY_BUTTON .. ":g" .. tostring(group.id), "...its own key")
	Check(K.keyGroups[had + 1].frames.words:GetText() == "Pick frames", "...no frames yet")
	K.keyGroups[had + 1].delete:Click()
	Check(#ns.KeyGroups() == had and not K.keyGroups[had + 1]:IsShown(), "x: gone")
	Check(K.keyFoot.line:IsShown() == (had > 0), "no groups: no line over + Key for frames you pick")
	db.frameForce = db.frameForce or {}
	local forced = next(db.frameForce)
	K.Layout()
	Check(K.keyFoot.back:IsShown() == (forced ~= nil), "Back to their Show in rows: only with some forced")

	ns.OpenCineModeSettings()
	Check(tab.views.home:IsVisible(), "a link to Settings: its first view")

	-- /cine find and links: each lands on its own line, opened.
	for _, key in ipairs({ "fadeOutTime", "calmEndsAtFull", "offInRaids", "stayWithWindows", "minimapHelper", "slashComplete" }) do
		canvas.showKeybinds()
		ns.OpenSettingByKey(key)
		Flush(SettingsPanel, 0.6)
		local control
		local function Walk(frame)
			if rawget(frame, "settingKey") == key then control = control or frame end
			for _, child in ipairs({ frame:GetChildren() }) do Walk(child) end
		end
		Walk(tab.views.home)
		Check(control and control:IsVisible() and tab.views.home:IsShown(), "/cine find " .. key .. ": on screen")
	end

	-- Cinematic layout: the welcome window's switch, here too. Each click leaves the very settings a click there does.
	local layout, W = rows["Cinematic layout"], ns.WelcomeForever
	Check((layout ~= nil) == (client == "forever"), "Cinematic layout: a line on Forever only")
	if layout then
		ns.OpenCineModeSettings()
		Flush(SettingsPanel, 0.3)
		local function Words(value)
			if type(value) ~= "table" then return tostring(value) end
			local out = {}
			for k, v in pairs(value) do out[#out + 1] = tostring(k) .. "=" .. Words(v) end
			table.sort(out)
			return "{" .. table.concat(out, " ") .. "}"
		end
		local function Now()
			local out = {}
			for key in pairs(ns.DEFAULTS) do out[key] = Words(ns.db[key]) end
			return out
		end
		local function Differ(a, b)
			for key, value in pairs(a) do if b[key] ~= value then return key .. ": " .. value .. " / " .. b[key] end end
		end
		local function On() return layout.switch.On() end
		local realPopup, realWelcome, realCombat = ns.ShowPopup, ns.ShowWelcome, InCombatLockdown
		ns.ShowPopup = function() end
		-- (Edit Mode's layouts, none of ours, as welcomeforever.lua's stand-in.)
		_G.C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
		-- (No profile picked: the welcome window, nothing written.)
		local chosen, asked = ns.db.profileChosen, 0
		ns.ShowWelcome = function() asked = asked + 1 end
		ns.db.profileChosen = false
		local before = Now()
		layout.switch:Click()
		Check(asked == 1 and Differ(before, Now()) == nil, "no profile picked: the welcome window", Differ(before, Now()))
		ns.ShowWelcome, ns.db.profileChosen = realWelcome, true
		-- (In a fight: nothing.)
		before = Now()
		_G.InCombatLockdown = function() return true end
		layout.switch:Click()
		_G.InCombatLockdown = realCombat
		Check(Differ(before, Now()) == nil, "in a fight: nothing written", Differ(before, Now()))
		-- (Off and on by each, from the same start.)
		if On() then layout.switch:Click() end
		layout.switch:Click()
		Check(On() and ns.db.editModeLayout == ns.LAYOUT_NAME, "on: our layout", ns.db.editModeLayout)
		local onHere = Now()
		-- (Regenerate: there only while it's on, makes ours again, changes no setting.)
		local realMake, made = ns.RegenerateLayout, nil
		ns.RegenerateLayout = function(name) made = name return true end
		Check(layout.button and layout.button:IsShown(), "on: Regenerate beside it")
		layout.button:Click()
		ns.RegenerateLayout = realMake
		Check(made == ns.LAYOUT_NAME and Differ(onHere, Now()) == nil, "Regenerate: our layout, no setting changed", made)
		layout.switch:Click()
		Check(not layout.button:IsShown(), "off: no Regenerate")
		Check(not On() and ns.db.editModeLayout ~= ns.LAYOUT_NAME, "off: yours", ns.db.editModeLayout)
		local offHere = Now()
		Check(Differ(onHere, offHere) ~= nil, "on and off differ")
		W.Show()
		W.Set("layout", true)
		Check(On(), "switched on in the welcome window: on here")
		Check(Differ(onHere, Now()) == nil, "on: the same settings as there", Differ(onHere, Now()))
		W.Set("layout", false)
		Check(Differ(offHere, Now()) == nil, "off: the same settings as there", Differ(offHere, Now()))
		-- (The window open behind it: its switch follows, what closing it decides by is kept.)
		W.State().touched.visions = true
		layout.switch:Click()
		Check(W.State().layout == "cine" and W.Rows().layout.control.on == true, "the open window's switch follows")
		Check(W.State().touched.visions == true, "...and still knows what was changed in it")
		layout.switch:Click()
		-- (The gamepad UI's own layout on: the tooltip says so.)
		local padUI, wanted = ns.GamepadUIOn, ns.PadLayoutWanted
		ns.GamepadUIOn, ns.PadLayoutWanted = function() return true end, function() return "Mine" end
		kit.Refresh()
		P.Layout()
		Check((layout.switch.liveTip or ""):find("your Mine layout", 1, true), "gamepad UI: its tooltip names that layout",
			layout.switch.liveTip)
		ns.GamepadUIOn, ns.PadLayoutWanted = padUI, wanted
		P.Layout()
		Check(layout.switch.liveTip == nil, "...and not with a mouse")
		W.Window():Hide()
		ns.ShowPopup, ns.db.profileChosen = realPopup, chosen
	end
	for i = warned + 1, #wow.warnings do Check(false, "a warning", wow.warnings[i]) end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=cinematic")
os.remove(out)
print(fails == 0 and ("PASS settingspage: %d checks"):format(tried) or ("FAIL settingspage: %d of %d"):format(fails, tried))
if fails > 0 or tried == 0 then os.exit(1) end
