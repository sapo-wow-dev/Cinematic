-- Head sway (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/headsway.lua < /dev/null
-- The game's head movement settings work only written as the UI loads (rule
-- forever.camera.head-movement-at-load), so Cinematic writes them once, at
-- its ADDON_LOADED (Core.lua -> ns.ApplyHeadSwayAtLoad, Camera/ShoulderCam.lua):
-- the saved values when Head sway is on, under the Shoulder Cam page's switch
-- and its tab; nothing when off, the page or the tab off, DynamicCam about to
-- load, or on retail. Then the page: the Head sway tab with its switch and
-- sliders, and "Reload to apply" owed only once a setting differs from what
-- the load wrote. In game: /cine debug headsway (Dev/ShoulderCamTest.lua).
-- Says PASS or FAIL per check.
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

-- One load: the saved settings given, every SetCVar kept.
local function Load(client, saved, dynamicCam)
	-- luacheck: push ignore 111 112 113
	CinematicDB = saved
	-- luacheck: pop
	local writes = {}
	local ns = dofile("Tools/offline/load.lua")(client, nil, function()
		local real = _G.SetCVar
		_G.SetCVar = function(name, value)
			if tostring(name):find("^test_cameraHeadMovement") then writes[name] = value end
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
local ON = { cameraModes = true, shoulderCam = true, [TAB] = true, headSwayStrength = 3.5, headSwayMoving = 0.8, headSwayStanding = 0.2,
	headSwayRange = 25, headSwayDeadZone = 0.01, headSwayMovingDamp = 6, headSwayStandingDamp = 7, headSwayFirstDamp = 15 }
local function Copy(t, extra)
	local out = {}
	for k, v in pairs(t) do out[k] = v end
	for k, v in pairs(extra or {}) do out[k] = v end
	return out
end

-- A fresh install: off, nothing written.
local ns, _, count = Load("forever", nil)
Check(ns.DEFAULTS[TAB] == false and ns.db[TAB] == false, "a fresh install has the Head sway tab's switch off (" .. tostring(ns.db[TAB]) .. ")")
Check(count == 0, "...and writes no head movement setting (" .. count .. ")")
Check(ns.HeadSwayLoadedState() == "off", "...its load state is off (" .. tostring(ns.HeadSwayLoadedState()) .. ")")

-- On, with the Shoulder Cam on: all eight, the saved values.
local writes
ns, writes, count = Load("forever", Copy(ON))
Check(count == 8, "on: all eight head movement settings written at load (" .. count .. ")")
for _, pair in ipairs(ns.HEAD_SWAY_CVARS) do
	Check(tonumber(writes[pair[2]]) == ON[pair[1]], ("...%s = %s from %s (%s)"):format(pair[2], tostring(ON[pair[1]]),
		pair[1], tostring(writes[pair[2]])))
end
Check(ns.HeadSwayReloadOwed() == false, "...no reload owed right after the load")
ns.db.headSwayStrength = 4
Check(ns.HeadSwayReloadOwed() == true, "a setting changed after the load: a reload owed")
ns.db.headSwayStrength = 3.5
Check(ns.HeadSwayReloadOwed() == false, "...changed back: none owed")
ns.db[TAB] = false
Check(ns.HeadSwayReloadOwed() == true, "turned off after the load: a reload owed")

-- The page switch and the tab gate it (a page switch gates all).
_, _, count = Load("forever", Copy(ON, { cameraModes = false }))
Check(count == 0, "Cameras off (the Shoulder Cam page under it): nothing written (" .. count .. ")")
_, _, count = Load("forever", Copy(ON, { shoulderCam = false }))
Check(count == 0, "Shoulder Cam page off: nothing written (" .. count .. ")")
_, _, count = Load("forever", Copy(ON, { ["tabOn:Shoulder Cam/page:headsway"] = false }))
Check(count == 0, "its tab off: nothing written (" .. count .. ")")
-- (The tab's box, headSway, went 2026-12-11: a saved one alone, the tab's
-- switch never set, turns nothing on.)
local old = Copy(ON, { headSway = true })
old[TAB] = nil
_, _, count = Load("forever", old)
Check(count == 0, "the old Head sway box saved on, the tab's switch never set: nothing written (" .. count .. ")")

-- DynamicCam about to load: left to its Head Tracking.
ns, _, count = Load("forever", Copy(ON), true)
Check(count == 0 and ns.HeadSwayLoadedState() == "dynamiccam", "DynamicCam on: nothing written ("
	.. count .. ", " .. tostring(ns.HeadSwayLoadedState()) .. ")")

-- Retail: untested there, nothing written, no tab.
_, _, count = Load("retail", Copy(ON))
Check(count == 0, "retail: nothing written (" .. count .. ")")

-- The page (Forever): the tab, its settings, under its own switch, the owed line.
ns = Load("forever", Copy(ON))
local canvas = ns.settingsCanvases and ns.settingsCanvases["Shoulder Cam"]
Check(canvas ~= nil, "the Shoulder Cam page is made")
if canvas then
	ns.MakeLazyPages("test", { { canvas = canvas } })
	local page = ns.shoulderCamPage
	Check(page and page.HEAD_SWAY_TAB == 3, "Head sway is the third tab (" .. tostring(page and page.HEAD_SWAY_TAB) .. ")")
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
	Check(Find(host, "headSway") == nil, "...no Head sway box on it (the tab's switch is its on/off)")
	for _, pair in ipairs(ns.HEAD_SWAY_CVARS) do Check(Find(host, pair[1]) ~= nil, "...its slider: " .. pair[1]) end
	ns.MapTabContainers()
	Check(tostring(ns.PageSwitchOf("headSwayStrength")) == "tabOn:Shoulder Cam/page:headsway",
		"its settings under its tab's switch (" .. tostring(ns.PageSwitchOf("headSwayStrength")) .. ")")
	Check(tostring(ns.PageSwitchOf("tabOn:Shoulder Cam/page:headsway")) == "shoulderCam",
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
		Check(tab.line:GetText() == "Changed: takes effect after a reload." and tab.button:IsShown(),
			("owed: the line says Changed and its Reload button shows (%s, %s)"):format(tostring(tab.line:GetText()),
			tostring(tab.button:IsShown())))
		if script then script(slider, 3.5) end
		Check(ns.HeadSwayReloadOwed() == false, "...set back: none owed")
		Check(tab.line:GetText() == "Takes effect after a reload." and not tab.button:IsShown(),
			("not owed: the line stays, grey text, no button (%s, %s)"):format(tostring(tab.line:GetText()),
			tostring(tab.button:IsShown())))
		Check(tab.slot:IsShown(), "...the line's slot is still there, so nothing under it moves")
		-- The tab's right-click (ns.FlipSettingKey, as Options.lua's tab does):
		-- off after loading on owes a reload, and the line says so at once.
		local flipped = ns.FlipSettingKey(TAB)
		Check(flipped == true and ns.db[TAB] == false, ("the tab's right-click turns it off (%s, %s)"):format(
			tostring(flipped), tostring(ns.db[TAB])))
		Check(ns.HeadSwayReloadOwed() == true and tab.line:GetText() == "Changed: takes effect after a reload."
			and tab.button:IsShown(), ("...a reload owed, the line gold with its button (%s)"):format(tostring(tab.line:GetText())))
		ns.FlipSettingKey(TAB)
		Check(ns.db[TAB] == true and not tab.button:IsShown(), "...right-clicked on again: none owed, no button")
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

-- The setting can't reach retail's page either.
ns = Load("retail", Copy(ON))
canvas = ns.settingsCanvases and ns.settingsCanvases["Shoulder Cam"]
if canvas then
	ns.MakeLazyPages("test", { { canvas = canvas } })
	Check(ns.shoulderCamPage and ns.shoulderCamPage.HEAD_SWAY_TAB == nil, "retail: no Head sway tab")
end

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
if failed > 0 then os.exit(1) end
