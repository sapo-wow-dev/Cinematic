-- Head Sway (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/headsway.lua [forever|retail] < /dev/null
-- The game's head movement settings work only written as the UI loads (rule
-- forever.camera.head-movement-at-load), so Cinematic writes them once, at
-- its ADDON_LOADED (Core.lua -> ns.ApplyHeadSwayAtLoad, Camera/ShoulderCam.lua):
-- the saved values when Head Sway is on, under the Shoulder Cam page's switch
-- and its tab; nothing when off, the page or the tab off, or DynamicCam about
-- to load. Both clients the same since 2026-12-12 (Forever only before): run
-- it for each. Then the page: the Head Sway tab with its switch and
-- sliders, and "Reload to apply" owed only once a setting differs from what
-- the load wrote. In game: /cine debug headsway (Dev/ShoulderCamTest.lua).
-- Says PASS or FAIL per check.
local client = ... or "forever"
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

-- The boxes shown (our popups go through StaticPopup_Show off the gamepad UI).
local shown = {}
-- What happened at load, in order: "quiet" (the game's experimental warning
-- unregistered) and each head movement write ("write").
local order = {}
-- One load: the saved settings given, every SetCVar kept.
local function Load(client, saved, dynamicCam)
	-- luacheck: push ignore 111 112 113
	CinematicDB = saved
	-- luacheck: pop
	local writes = {}
	for k in pairs(shown) do shown[k] = nil end
	for i = #order, 1, -1 do order[i] = nil end
	local ns = dofile("Tools/offline/load.lua")(client, nil, function()
		-- luacheck: push ignore 111 112 113 121 122
		StaticPopup_Show = function(which, text) shown[which] = text or true end
		StaticPopup_Hide = function(which) shown[which] = nil end
		StaticPopup_Visible = function(which) if shown[which] ~= nil then return which, {} end end
		-- (A profile switch asks Edit Mode's layouts: none here.)
		C_EditMode = { GetLayouts = function() return { layouts = {}, activeLayout = 1 } end,
			SetActiveLayout = function() end }
		-- luacheck: pop
		_G.GameEvent = { UnregisterInternalEvent = function(event)
			if event == "EXPERIMENTAL_CVAR_CONFIRMATION_NEEDED" then order[#order + 1] = "quiet" end
		end }
		local real = _G.SetCVar
		_G.SetCVar = function(name, value)
			if tostring(name):find("^test_cameraHeadMovement") then
				writes[name] = value
				order[#order + 1] = "write"
			end
			return real(name, value)
		end
		local addons = _G.C_AddOns
		if addons and dynamicCam then
			addons.GetAddOnEnableState = function(name) return name == "DynamicCam" and 2 or 0 end
			addons.IsAddOnLoadable = function(name) return name == "DynamicCam" end
		end
	end)
	local count = 0
	for _ in pairs(writes) do count = count + 1 end
	return ns, writes, count
end

local TAB = "tabOn:Shoulder Cam/page:headsway" -- (its on/off: the tab's own switch, off to start)
local ON = { cameraModes = true, shoulderCam = true, shoulderCamNoticed = true, [TAB] = true, headSwayStrength = 3.5, headSwayMoving = 0.8, headSwayStanding = 0.2,
	headSwayRange = 25, headSwayDeadZone = 0.01, headSwayMovingDamp = 6, headSwayStandingDamp = 7, headSwayFirstDamp = 15 }
local function Copy(t, extra)
	local out = {}
	for k, v in pairs(t) do out[k] = v end
	for k, v in pairs(extra or {}) do out[k] = v end
	return out
end

-- A fresh install: off, nothing written.
local ns, _, count = Load(client, nil)
Check(ns.DEFAULTS[TAB] == false and ns.db[TAB] == false, "a fresh install has the Head Sway tab's switch off (" .. tostring(ns.db[TAB]) .. ")")
Check(count == 0, "...and writes no head movement setting (" .. count .. ")")
Check(ns.HeadSwayLoadedState() == "off", "...its load state is off (" .. tostring(ns.HeadSwayLoadedState()) .. ")")

-- On, with the Shoulder Cam on: all eight, the saved values.
local writes
ns, writes, count = Load(client, Copy(ON))
Check(count == 8, "on: all eight head movement settings written at load (" .. count .. ")")
for _, pair in ipairs(ns.HEAD_SWAY_CVARS) do
	Check(tonumber(writes[pair[2]]) == ON[pair[1]], ("...%s = %s from %s (%s)"):format(pair[2], tostring(ON[pair[1]]),
		pair[1], tostring(writes[pair[2]])))
end
-- (Review 2026-12-11: the game's warning quieted before the first write, not
-- after, at ApplyShoulderCam.)
Check(order[1] == "quiet" and order[2] == "write", "...the game's experimental warning quieted before the first write ("
	.. table.concat(order, " ", 1, math.min(#order, 3)) .. ")")
Check(ns.HeadSwayLoadedState() == "on", "...its load state is on (" .. tostring(ns.HeadSwayLoadedState()) .. ")")
Check(ns.HeadSwayReloadOwed() == false, "...no reload owed right after the load")
ns.db.headSwayStrength = 4
local owed, how = ns.HeadSwayReloadOwed()
Check(owed == true and how == 1, ("a setting changed after the load: a reload owed, 1 setting (%s, %s)"):format(
	tostring(owed), tostring(how)))
ns.db.headSwayRange = 30
_, how = ns.HeadSwayReloadOwed()
Check(how == 2, "...two changed: 2 (" .. tostring(how) .. ")")
ns.db.headSwayStrength, ns.db.headSwayRange = 3.5, 25
Check(ns.HeadSwayReloadOwed() == false, "...changed back: none owed")
ns.db[TAB] = false
owed, how = ns.HeadSwayReloadOwed()
Check(owed == true and how == "off", ("turned off after the load: a reload owed, off (%s)"):format(tostring(how)))

-- Our Shoulder Cam notice not accepted yet: nothing written, as its offset.
-- (Review 2026-12-11.)
ns, _, count = Load(client, Copy(ON, { shoulderCamNoticed = false }))
Check(count == 0 and ns.HeadSwayLoadedState() == "off" and #order == 0,
	("notice not accepted: nothing written, warning untouched (%d, %s, %d)"):format(count,
	tostring(ns.HeadSwayLoadedState()), #order))
-- ...accepted later this session: turning on is owed, at the next reload.
ns.db.shoulderCamNoticed = true
owed, how = ns.HeadSwayReloadOwed()
Check(owed == true and how == "on", ("...then accepted: a reload owed, on (%s, %s)"):format(tostring(owed), tostring(how)))
-- (Loaded off, then left to DynamicCam: neither writes anything, no reload.)
ns = Load(client, Copy(ON, { [TAB] = false }))
ns.db[TAB] = true
ns.AddonWillLoad = function(name) return name == "DynamicCam" end
Check(ns.HeadSwayReloadOwed() == false, "loaded off, now left to DynamicCam: no reload owed")
ns.AddonWillLoad = function() return false end
owed, how = ns.HeadSwayReloadOwed()
Check(owed == true and how == "on", ("loaded off, turned on: a reload owed, on (%s)"):format(tostring(how)))

-- Our one Reload box (Modules.lua), the user 2026-12-11: "on Reload or close".
-- A change files the reason quietly; the box comes up as the settings close,
-- once; a new change asks again; set back, the reason's gone; never the old
-- popup of its own (CINEMATIC_RELOAD_NOW).
ns = Load(client, Copy(ON))
local BOX = ns.MODULES_RELOAD_POPUP
ns.db.headSwayStrength = 4
ns.CheckHeadSwayReload(true)
Check(shown[BOX] == nil, "a change: no box yet (" .. tostring(shown[BOX]) .. ")")
Check(ns.ReloadReasons() == "Reload now to apply your Head Sway settings",
	"...its reason filed (" .. tostring(ns.ReloadReasons()) .. ")")
Check(ns.SettingsClosedAsk() == true and shown[BOX] ~= nil, "the settings closed: the box comes up")
Check(shown.CINEMATIC_RELOAD_NOW == nil, "...not the old popup of its own")
shown[BOX] = nil -- (Later)
Check(ns.SettingsClosedAsk() == false and shown[BOX] == nil, "closed again with no new change: not asked twice")
ns.db.headSwayStrength = 4.5
ns.CheckHeadSwayReload(true)
Check(ns.SettingsClosedAsk() == true and shown[BOX] ~= nil, "changed again after a Later: closing asks again")
shown[BOX] = nil
ns.db.headSwayStrength = 3.5
ns.CheckHeadSwayReload(true)
Check(ns.ReloadReasons() == nil, "set back: the reason's gone (" .. tostring(ns.ReloadReasons()) .. ")")
Check(ns.SettingsClosedAsk() == false and shown[BOX] == nil, "...closing asks nothing")
-- Changed by a page Reset or a profile, not on the tab: the close hook files it.
ns.db.headSwayMoving = 0.5
Check(ns.SettingsClosedAsk() == true and shown[BOX] ~= nil, "changed off the tab (a Reset): closing still asks")
shown[BOX] = nil
ns.db.headSwayMoving = 0.8
ns.CheckHeadSwayReload()
-- A profile switch (Profiles.lua's ns.SettingsChanged) files it too.
ns.db.headSwayStanding = 0.5
ns.SettingsChanged()
Check(ns.ReloadReasons() ~= nil, "a profile switch changing it: its reason filed (" .. tostring(ns.ReloadReasons()) .. ")")
ns.db.headSwayStanding = 0.2
ns.SettingsChanged()
Check(ns.ReloadReasons() == nil, "...a profile switch putting it back: gone")
-- With a part's Load changed too: one box, both reasons in it.
ns.db.headSwayStrength = 4
ns.CheckHeadSwayReload(true)
ns.AskReload("bars", "show this layout's action bars", "bars box")
local reasons = tostring(ns.ReloadReasons())
Check(reasons:find("action bars", 1, true) and reasons:find("Head Sway", 1, true) and shown[BOX] ~= nil
	and shown.CINEMATIC_RELOAD_NOW == nil, "with another reason: one box, both in it (" .. reasons .. ")")
ns.DropReloadReason("bars")
shown[BOX] = nil
ns.db.headSwayStrength = 3.5
ns.CheckHeadSwayReload(true)
-- The settings window's close (Options.lua's ns.WatchSettingsCanvas): a frame
-- on, none of our pages shown, the close asks; one page swapped for another
-- (one hides, the next shows before the frame's out) doesn't.
do
	local later = {}
	local realAfter = C_Timer.After
	C_Timer.After = function(_, fn) later[#later + 1] = fn end -- luacheck: ignore 122
	local a, b = CreateFrame("Frame", nil, UIParent), CreateFrame("Frame", nil, UIParent)
	-- (The stub's Show and Hide run no scripts: as the game's do, here.)
	local function Set(frame, on)
		if on then frame:Show() else frame:Hide() end
		local fn = frame:GetScript(on and "OnShow" or "OnHide")
		if fn then fn(frame) end
	end
	ns.WatchSettingsCanvas(a)
	ns.WatchSettingsCanvas(b)
	for k in pairs(ns.shownSettingsCanvases) do ns.shownSettingsCanvases[k] = nil end
	Set(a, true)
	ns.db.headSwayStrength = 4
	ns.CheckHeadSwayReload(true)
	Set(a, false) Set(b, true)
	Check(#later == 1, "a page hidden, none left a moment: a look a frame on (" .. #later .. ")")
	for _, fn in ipairs(later) do fn() end
	Check(shown[BOX] == nil, "one of our pages swapped for another: no box (" .. tostring(shown[BOX]) .. ")")
	later = {}
	Set(b, false)
	for _, fn in ipairs(later) do fn() end
	Check(shown[BOX] ~= nil, "the settings window closed: the box comes up")
	C_Timer.After = realAfter -- luacheck: ignore 122
	shown[BOX] = nil
	ns.db.headSwayStrength = 3.5
	ns.CheckHeadSwayReload(true)
end
-- A reload (a new load) clears it: the reason and what's owed start anew.
ns = Load(client, Copy(ON, { headSwayStrength = 4 }))
Check(ns.HeadSwayReloadOwed() == false and ns.ReloadReasons() == nil, "after a reload with the change: nothing owed")

-- The page switch and the tab gate it (a page switch gates all).
_, _, count = Load(client, Copy(ON, { cameraModes = false }))
Check(count == 0, "Cameras off (the Shoulder Cam page under it): nothing written (" .. count .. ")")
_, _, count = Load(client, Copy(ON, { shoulderCam = false }))
Check(count == 0, "Shoulder Cam page off: nothing written (" .. count .. ")")
_, _, count = Load(client, Copy(ON, { ["tabOn:Shoulder Cam/page:headsway"] = false }))
Check(count == 0, "its tab off: nothing written (" .. count .. ")")
-- (The tab's box, headSway, went 2026-12-11: a saved one alone, the tab's
-- switch never set, turns nothing on.)
local old = Copy(ON, { headSway = true })
old[TAB] = nil
_, _, count = Load(client, old)
Check(count == 0, "the old Head Sway box saved on, the tab's switch never set: nothing written (" .. count .. ")")

-- DynamicCam about to load: left to its Head Tracking.
ns, _, count = Load(client, Copy(ON), true)
Check(count == 0 and ns.HeadSwayLoadedState() == "dynamiccam", "DynamicCam on: nothing written ("
	.. count .. ", " .. tostring(ns.HeadSwayLoadedState()) .. ")")

-- The page: the tab, its settings, under its own switch, the owed line.
ns = Load(client, Copy(ON))
local canvas = ns.settingsCanvases and ns.settingsCanvases["Shoulder Cam"]
Check(canvas ~= nil, "the Shoulder Cam page is made")
if canvas then
	ns.MakeLazyPages("test", { { canvas = canvas } })
	local page = ns.controlsPage -- (the Controls page's tabs since 2026-12-22, built with the Shoulder Cam page's body)
	Check(page and page.HEAD_SWAY_TAB == 2, "Head Sway is the second Controls tab (" .. tostring(page and page.HEAD_SWAY_TAB) .. ")")
	local host = page and page.HEAD_SWAY_TAB and page.hosts[page.HEAD_SWAY_TAB]
	local function Find(root, key)
		local function Walk(frame, depth)
			if depth > 30 then return nil end
			if frame.settingKey == key then return frame end
			for _, child in ipairs({ frame:GetChildren() }) do
				local hit = Walk(child, depth + 1)
				if hit then return hit end
			end
		end
		return root and Walk(root, 0)
	end
	Check(Find(host, "headSway") == nil, "...no Head Sway box on it (the tab's switch is its on/off)")
	for _, pair in ipairs(ns.HEAD_SWAY_CVARS) do Check(Find(host, pair[1]) ~= nil, "...its slider: " .. pair[1]) end
	ns.MapTabContainers()
	Check(tostring(ns.PageSwitchOf("headSwayStrength")) == "tabOn:Shoulder Cam/page:headsway",
		"its settings under its tab's switch (" .. tostring(ns.PageSwitchOf("headSwayStrength")) .. ")")
	Check(tostring(ns.PageSwitchOf("tabOn:Shoulder Cam/page:headsway")) == "cameraControls",
		"...under the page's (" .. tostring(ns.PageSwitchOf("tabOn:Shoulder Cam/page:headsway")) .. ")")
	-- A slider moved: saved, and the owed line comes up.
	local slider = Find(host, "headSwayStrength")
	local script = slider and slider:GetScript("OnValueChanged")
	if script then script(slider, 4.5) end
	Check(ns.db.headSwayStrength == 4.5, "Strength slider saves (" .. tostring(ns.db.headSwayStrength) .. ")")
	Check(ns.HeadSwayReloadOwed() == true, "...and a reload is owed")
	-- The look (2026-12-11 redesign): the reload line under the switch,
	-- always there, grey till a change, gold with its button after; then
	-- Sway, Fine tuning, Smoothing. No Show in row (run q24dd: off live can't
	-- come back on without a reload).
	local tab = ns.headSwayTab
	Check(tab ~= nil, "the tab's parts are kept (ns.headSwayTab)")
	if tab then
		local names = {}
		for i, header in ipairs(tab.headers) do names[i] = header:GetText() end
		Check(table.concat(names, ",") == "Sway,Fine tuning,Smoothing",
			"its sections: Sway, Fine tuning, Smoothing (" .. table.concat(names, ",") .. ")")
		local ONE = "1 setting changed: it applies after a reload or your next login."
		Check(tab.line:GetText() == ONE and tab.button:IsShown(),
			("owed: the line says what changed and its Reload button shows (%s, %s)"):format(tostring(tab.line:GetText()),
			tostring(tab.button:IsShown())))
		Check(tab.dot and tab.dot:IsShown(), "...the tab's name has its gold dot")
		Check(shown[ns.MODULES_RELOAD_POPUP] == nil, "...no box at the slider step")
		-- (The changed slider says the value the game uses now; the others nothing.)
		local function Note(key)
			for _, note in ipairs(tab.notes) do
				if note[1] == key then return note[2]:IsShown() and note[2]:GetText() or nil end
			end
		end
		Check(Note("headSwayStrength") == "in use: 3.5" and Note("headSwayMoving") == nil,
			("...Strength says in use: 3.5, While moving nothing (%s, %s)"):format(tostring(Note("headSwayStrength")),
			tostring(Note("headSwayMoving"))))
		-- The button: our one box, at once.
		tab.button:GetScript("OnClick")(tab.button)
		Check(shown[ns.MODULES_RELOAD_POPUP] ~= nil and shown.CINEMATIC_RELOAD_NOW == nil,
			"Reload to apply: our one Reload box, not a popup of its own")
		shown[ns.MODULES_RELOAD_POPUP] = nil
		if script then script(slider, 3.5) end
		Check(ns.HeadSwayReloadOwed() == false, "...set back: none owed")
		Check(tab.line:GetText() == "Changes here apply after a reload or your next login." and not tab.button:IsShown()
			and not tab.dot:IsShown() and Note("headSwayStrength") == nil,
			("not owed: the line stays, grey text, no button, dot or note (%s, %s)"):format(tostring(tab.line:GetText()),
			tostring(tab.button:IsShown())))
		Check(tab.slot:IsShown(), "...the line's slot is still there, so nothing under it moves")
		-- The tab's right-click (ns.FlipSettingKey, as Options.lua's tab does):
		-- off after loading on owes a reload, and the line says so at once.
		local flipped = ns.FlipSettingKey(TAB)
		Check(flipped == true and ns.db[TAB] == false, ("the tab's right-click turns it off (%s, %s)"):format(
			tostring(flipped), tostring(ns.db[TAB])))
		Check(ns.HeadSwayReloadOwed() == true and tab.line:GetText() == "Head Sway turns off after a reload or your next login."
			and tab.button:IsShown(), ("...a reload owed, the line says it turns off, with its button (%s)"):format(
			tostring(tab.line:GetText())))
		ns.FlipSettingKey(TAB)
		Check(ns.db[TAB] == true and not tab.button:IsShown(), "...right-clicked on again: none owed, no button")
		-- The tab's tip says a reload's needed before any change.
		Check(tostring(tab.tip):find("after a reload or your next login", 1, true) ~= nil,
			"the tab's tip says changes apply after a reload (" .. tostring(tab.tip) .. ")")
	end
	local function HasShowIn(frame, depth)
		if depth > 30 then return false end
		if frame.GetText and frame:GetText() == "Show in" then return true end
		for _, child in ipairs({ frame:GetChildren() }) do
			if HasShowIn(child, depth + 1) then return true end
		end
		for _, region in ipairs({ frame:GetRegions() }) do
			if region.GetText and region:GetText() == "Show in" then return true end
		end
		return false
	end
	Check(not HasShowIn(host, 0), "no Show in row on the tab")
end

-- DynamicCam about to load: the tab says its Head Tracking is used, not
-- "changes apply after a reload" (they never would). Review 2026-12-11.
ns = Load(client, Copy(ON), true)
canvas = ns.settingsCanvases and ns.settingsCanvases["Shoulder Cam"]
if canvas then
	ns.MakeLazyPages("test", { { canvas = canvas } })
	local tab = ns.headSwayTab
	local text = tab and tab.line:GetText()
	Check(text == "DynamicCam is loaded: its Head Tracking is used instead of these settings." and not tab.button:IsShown(),
		"DynamicCam on: the tab's line says its Head Tracking is used, no button (" .. tostring(text) .. ")")
end

-- The other tabs keep their switches' names (a saved one off stays its own):
-- Head Sway put in third, 2026-12-12 on retail, mustn't take Follow HUD's,
-- Cameras' or Calibrate's (4 on retail, 5 on Forever).
ns = Load(client, Copy(ON))
canvas = ns.settingsCanvases and ns.settingsCanvases["Shoulder Cam"]
if canvas then
	ns.MakeLazyPages("test", { { canvas = canvas } })
	ns.MapTabContainers()
	Check(ns.PageSwitchOf("shoulderCamAllowVista") == "tabOn:Shoulder Cam/page:3",
		"Cameras' settings still under its switch, 3 (" .. tostring(ns.PageSwitchOf("shoulderCamAllowVista")) .. ")")
	local last = client == "retail" and 4 or 5
	Check(ns.DEFAULTS["tabOn:Shoulder Cam/page:" .. last] == true and ns.DEFAULTS["tabOn:Shoulder Cam/page:" .. (9 - last)] == nil,
		"Calibrate's switch still " .. last)
end

-- What's new lists it on this client.
local listed = 0
for _, entry in ipairs(ns.CHANGELOG_FEATURES) do
	if entry.title == "Head Sway" and (not entry.client or entry.client == client) then listed = listed + 1 end
end
Check(listed == 1, "What's new lists Head Sway once on " .. client .. " (" .. listed .. ")")

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
if failed > 0 then os.exit(1) end
