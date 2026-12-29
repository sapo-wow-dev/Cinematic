-- The Overview (UI/OverviewPage.lua; the mock Tools/overview-one-page-mock.src.html) and the areas' lists, offline:
--   python -I Tools/offline/run.py Tools/offline/overview.lua <forever|retail>
-- Checked: no Overview or Settings line in the left list and no tab row; six lines (Interface, Camera, Atmosphere,
-- Visions, Style, Settings), Favorites only for who has one; showing it saves no key; each choice writes the area's switch and
-- ticks and nothing else; a feature on another choice is named under its area; off and back on keeps it, another choice
-- sets all; the same choice on the area's General page; each feature's dropdown there writes its own switch and tick,
-- a page with no such choice only off and on; a held one does nothing; Settings opens and "< Cinematic" comes back;
-- the demo eyes on the lists' rows. Says PASS or FAIL per check; exit 1 on any FAIL.
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local lines = {} -- (the lines registered under Cinematic, in order)
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
	local root = { name = "Cinematic" }
	rawset(_G, "Settings", {
		RegisterCanvasLayoutCategory = function(_, name) root.name = name return root end,
		RegisterCanvasLayoutSubcategory = function(parent, frame, name)
			local sub = { name = name, parent = parent, frame = frame, SetExpanded = function() end,
				IsExpanded = function() return false end }
			if parent == root then lines[#lines + 1] = name end
			return sub
		end,
		RegisterAddOnCategory = function() end,
		OpenToCategory = function() end,
	})
end)
local L = ns.L
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local function Click(button, ...) button:GetScript("OnClick")(button, ...) end
local function Keys(t)
	local list = {}
	for key in pairs(t) do list[#list + 1] = tostring(key) end
	table.sort(list)
	return table.concat(list, ",")
end


-- (Every switch set by hand here: this check's own starting point.)
local function Has(list, name) for _, each in ipairs(list) do if each == name then return true end end end
Check(not Has(lines, L["Overview"]) and not Has(lines, L["Settings"]),
	("no Overview or Settings line in the left list (%s)"):format(table.concat(lines, ",")))
local main = ns.settingsCanvases and ns.settingsCanvases.CineMode
Check(main ~= nil, "the Cinematic page is there")
if not main then os.exit(1) end
if ns.MakeLazyPages then ns.MakeLazyPages("the overview check") end
main:Show()
ns.HasFavorites() -- (its list is made empty the first time it's asked for)
local before = Keys(ns.GetDB())
local shownTabs = 0
for _, button in ipairs(main.tabButtonsOf) do if button:IsShown() then shownTabs = shownTabs + 1 end end
Check(shownTabs == 0, ("no tab row: %d tabs shown"):format(shownTabs))
main.PickTab(1)
local canvas = main.hubLists[1]
Check(canvas ~= nil and canvas.overviewRows ~= nil, "its body is made as it is first shown")
canvas.overviewPaint()
do
	local had, new = "," .. before .. ",", {}
	for key in Keys(ns.GetDB()):gmatch("[^,]+") do if not had:find("," .. key .. ",", 1, true) then new[#new + 1] = key end end
	Check(#new == 0, "showing it saves no new key: " .. table.concat(new, ","))
end

local rowOf, names = {}, {}
for _, row in ipairs(canvas.overviewRows) do
	if row.area then rowOf[row.area.general] = row end
	if row:IsShown() then names[#names + 1] = row.name:GetText() end
end
Check(table.concat(names, ",") == "Interface,Camera,Atmosphere,Visions,Style,Settings", "its lines: " .. table.concat(names, ","))
Check(not canvas.overviewFavorites:IsShown(), "no favorites: no Favorites line")
ns.SetFavorite("Roll Vision", true)
Check(canvas.overviewFavorites:IsShown(), "a favorite: its line there at once")
ns.SetFavorite("Roll Vision", false)
Check(not canvas.overviewFavorites:IsShown(), "taken off: gone again")
Check(#rowOf["HUD:hud"].seg.buttons == 2 and #rowOf["Visions General"].seg.buttons == 3,
	"Interface has Off and CineMode, the others Always too")

local function Snapshot()
	local copy = {}
	for key, value in pairs(ns.GetDB()) do copy[key] = value end
	return copy
end
local function Changed(a, b)
	local list = {}
	for key, value in pairs(b) do
		if a[key] ~= value then list[#list + 1] = key end
	end
	for key in pairs(a) do
		if b[key] == nil then list[#list + 1] = key end
	end
	table.sort(list)
	return list
end


local db = ns.GetDB()
local ALL = { ["Visions General"] = "visionsAll", Effects = "visualEffects", Cameras = "cameraModes", ["HUD:hud"] = nil }
for general, key in pairs(ALL) do db[key] = true Check(not ns.PageSwitchOff(general), general .. ": on to start with") end
for _, page in ipairs({ "Heal Vision", "Damage Vision", "Roll Vision", "Tint", "Letterbox" }) do
	if ns.PageSwitchOff(page) then ns.FlipPageSwitch(page) end
end
local function Press(general, i)
	Click(rowOf[general].seg.buttons[i])
	return rowOf[general].seg.pick
end
local function Only(changed, allowed)
	for _, key in ipairs(changed) do if not allowed[key] then return false end end
	return true
end

-- Each area's choices: written, painted, nothing else.
for _, area in ipairs(ns.OVERVIEW_AREAS) do
	local general, row = area.general, rowOf[area.general]
	local ticks = not area.cineOnly and ns.OutsideTicksOf(general) or {}
	local allowed = { [ns.PageSwitchKey(general)] = true }
	for _, tick in ipairs(ticks) do allowed[tick] = true end
	if ns.PageSwitchOff(general) then Press(general, 2) end
	if #ticks > 0 then
		Press(general, 2)
		local snap = Snapshot()
		Check(Press(general, 3) == 3, area.label .. ": Always picked, Always lit")
		local on = 0
		for _, tick in ipairs(ticks) do if db[tick] == true then on = on + 1 end end
		Check(on == #ticks, ("%s: Always sets its %d ticks (%d)"):format(area.label, #ticks, on))
		local changed = Changed(snap, Snapshot())
		Check(Only(changed, allowed), area.label .. ": nothing else saved: " .. table.concat(changed, ","))
	end
	Check(Press(general, 2) == 2, area.label .. ": CineMode picked, CineMode lit")
	for _, tick in ipairs(ticks) do if db[tick] ~= false then Check(false, area.label .. ": still on: " .. tick) end end
	local snap = Snapshot()
	Check(Press(general, 1) == 1 and ns.PageSwitchOff(general), area.label .. ": Off turns its switch off")
	local changed = Changed(snap, Snapshot())
	Check(#changed == 1 and Only(changed, allowed), area.label .. ": Off saves its switch alone: " .. table.concat(changed, ","))
	Check(not row.apart:IsShown(), area.label .. ": off, nothing named under it")
	Check(Press(general, 2) == 2 and not ns.PageSwitchOff(general), area.label .. ": back on")
end

-- A feature set apart (the player's ask: Visions on CineMode, Roll Vision on Always).
db.outsideCineRoll = true
canvas.overviewPaint()
local visions = rowOf["Visions General"]
Check(visions.seg.pick == 2 and visions.apart:GetText() == "Always: Roll Vision" and visions.apart:IsShown(),
	("Roll Vision on Always: CineMode lit, named under it (%s)"):format(tostring(visions.apart:GetText())))
Press("Visions General", 1)
Press("Visions General", 2)
Check(db.outsideCineRoll == true, "off and back on CineMode: Roll Vision still on Always")
Press("Visions General", 2)
Check(db.outsideCineRoll == true, "CineMode clicked again: still")
Press("Visions General", 3)
Press("Visions General", 2)
Check(db.outsideCineRoll == false, "Always, then CineMode: every Vision's set, Roll Vision's too")
db.outsideCineRoll, db.outsideCineHeal, db.outsideCineDamage = true, true, true
for _, page in ipairs(ns.HubCardPages("Visions")) do -- (seven on, so three apart are the fewer)
	if page.hasSwitch and page.name ~= "Visions General" and ns.PageSwitchOff(page.name) then ns.FlipPageSwitch(page.name) end
end
canvas.overviewPaint()
Check(visions.apart:GetText() == "Always: Heal Vision, Damage Vision + 1", "three apart: two names, then + 1: " .. tostring(visions.apart:GetText()))
for _, tick in ipairs(ns.OutsideTicksOf("Visions General")) do db[tick] = tick ~= "outsideCineRoll" end
canvas.overviewPaint()
Check(visions.seg.pick == 3 and visions.apart:GetText() == "CineMode: Roll Vision", "most on Always: Always lit, the held one named: "
	.. tostring(visions.apart:GetText()))

-- A click on a line: its page.
do
	local opened
	local real = ns.OpenOptions
	ns.OpenOptions = function(page) opened = page end
	for _, area in ipairs(ns.OVERVIEW_AREAS) do
		Click(rowOf[area.general])
		Check(opened == area.hub, ("%s: a click opens it (%s)"):format(area.label, tostring(opened)))
	end
	ns.OpenOptions = real
end

-- The areas' lists.
ns.OpenOptions("HUD:hud") -- (its list is made as it first shows)
local lists = ns.hubCardsMade
for _, general in ipairs({ "HUD:hud", "Effects", "Visions General", "Cameras" }) do
	local page = ns.settingsCanvases[general]
	while page and page ~= UIParent do page:Show() page = page:GetParent() end -- (a list is painted while it shows)
end
local menuItems = function() return ns.choiceMenu.items end
for _, area in ipairs({ ns.OVERVIEW_AREAS[3], ns.OVERVIEW_AREAS[4] }) do
	local list = lists[area.hub]
	Check(list ~= nil and #list.heads == 0 and list.columns == 1, area.label .. "'s list: one column, no headings")
	if ns.PageSwitchOff(area.general) then ns.FlipPageSwitch(area.general) end
	list.Refresh()
	local withTick, plain = 0, 0
	for _, card in ipairs(list.cards) do
		local drop, page = card.control, card.entry.open
		if drop then
			local ticks = ns.OutsideTicksOf(page)
			local was, snap = ns.PageSwitchOff(page), Snapshot()
			Click(drop)
			local items = menuItems()
			Check(ns.choiceMenu:IsShown() and items[3]:IsShown() == (ticks ~= nil), ("%s: the menu %s Always"):format(page, ticks and "has" or "hasn't"))
			Click(items[2])
			Check(not ns.PageSwitchOff(page) and drop.pick == 2 and not ns.choiceMenu:IsShown(), page .. ": " .. (ticks and "CineMode" or "On"))
			Check(drop.label:GetText() == (ticks and "CineMode" or "On"), page .. ": reads " .. tostring(drop.label:GetText()))
			if ticks then
				withTick = withTick + 1
				Click(drop)
				Click(items[3])
				Check(db[ticks[1]] == true and drop.pick == 3, page .. ": Always writes " .. ticks[1])
			else
				plain = plain + 1
			end
			Click(drop)
			Click(items[1])
			Check(ns.PageSwitchOff(page) and drop.pick == 1, page .. ": Off")
			local allowed = { [ns.PageSwitchKey(page)] = true }
			if ticks then allowed[ticks[1]] = true end
			local changed = Changed(snap, Snapshot())
			Check(Only(changed, allowed), page .. ": nothing else saved: " .. table.concat(changed, ","))
			if not was then ns.FlipPageSwitch(page) end
		end
	end
	Check(withTick == (area.hub == "Visions" and 12 or 7), ("%s: %d features with the choice, %d without"):format(area.label, withTick, plain))
	-- Held: the area off.
	ns.AreaPick(area.general, 1)
	list.Refresh()
	local first = list.cards[1].control
	local snap = Snapshot()
	Click(first)
	Check(#Changed(snap, Snapshot()) == 0 and not ns.choiceMenu:IsShown(), area.label .. " off: a row's dropdown does nothing")
	ns.AreaPick(area.general, 2)
	local content = ns.settingsCanvases[area.general].content
	Check(content.areaDrop ~= nil and not content.pageHeaderSwitch:IsShown(), area.label .. "'s page: its choice in its switch's place")
end
-- Interface's: Off or CineMode, no Always; its switch saved and nothing else.
do
	local general = ns.OVERVIEW_AREAS[1].general
	local content = ns.settingsCanvases["Standard Frames"].content
	local drop = content.areaDrop
	Check(drop ~= nil and drop:IsShown(), "Interface's page: its choice by the title")
	if drop then
		local was = ns.PageSwitchOff(general)
		if was then ns.AreaPick(general, 2) end
		local snap = Snapshot()
		Click(drop)
		local items = menuItems()
		Check(ns.choiceMenu:IsShown() and items[1]:IsShown() and items[2]:IsShown() and not (items[3] and items[3]:IsShown()),
			"Interface's menu: Off and CineMode, no Always")
		Click(items[1])
		Check(ns.PageSwitchOff(general) and drop.pick == 1 and not ns.choiceMenu:IsShown(), "Interface: Off picked, its switch off")
		Click(drop)
		Click(menuItems()[2])
		Check(not ns.PageSwitchOff(general) and drop.pick == 2, "Interface: CineMode picked, on again")
		local changed = Changed(snap, Snapshot())
		Check(Only(changed, { [ns.PageSwitchKey(general)] = true }), "Interface: nothing else saved: " .. table.concat(changed, ","))
		if was then ns.AreaPick(general, 1) end
	end
end
Check(ns.settingsCanvases.Cameras.content.areaDrop ~= nil, "Camera's page: its choice in its switch's place")

-- Settings, and back.
do
	local settings
	for _, row in ipairs(canvas.overviewRows) do if row.name:GetText() == L["Settings"] then settings = row end end
	Click(settings)
	Check(not canvas:GetParent():IsShown() and main.backLink:IsShown(), "Settings opened: the Overview gone, < Cinematic there")
	Click(main.backLink)
	Check(canvas:GetParent():IsShown() and not main.backLink:IsShown(), "< Cinematic: the Overview again")
end

-- The demo eyes: on the lists' rows with a demo here, in the picture's place while the mouse is on the row.
do
	local have, over = 0, nil
	local eyes = {}
	for _, hub in ipairs({ "UI Manager", "Camera", "Atmosphere", "Visions" }) do
		for _, card in ipairs(lists[hub] and lists[hub].cards or {}) do
			if hub == "Camera" then
				Check(card.eye ~= nil, "eyes: Camera's " .. tostring(card.entry.open) .. " has one")
				local ShowMe, how = ns.ShowMe, nil
				ns.ShowMe = function(_, _, _, _, fadeAll) how = fadeAll end
				if card.eye then Click(card.eye) end
				ns.ShowMe = ShowMe
				local shown = ({ ["Camera/Cameras"] = "Auto Cams" })[card.entry.open] or card.entry.open
				Check(card.eye and ns.DemoInfo(card.eye.demo) == shown, "eyes: Camera's " .. shown .. " is named so in the notice", card.eye and ns.DemoInfo(card.eye.demo))
				Check(how == "hide", "eyes: Camera's " .. tostring(card.entry.open) .. " takes the window all the way out", how)
			end
			if card.eye then
				have = have + 1
				eyes[card.entry.open] = card
			end
		end
	end
	Check(have >= 8, ("eyes: %d rows have one"):format(have))
	local at = {}
	for i, card in ipairs(lists["UI Manager"].cards) do at[card.entry.open] = i end
	Check(client == "retail" and at["Self Text Style"] == nil or client ~= "retail" and at["Self Text Style"] == at["Combat Text Style"] + 1,
		"Interface: Text on You right under Combat Text, none on retail", at["Self Text Style"])
	-- (Interface's: every row, each its own page's, with the window all the way out.)
	for _, card in ipairs(lists["UI Manager"].cards) do
		local page = card.entry.open
		Check(card.eye and card.eye.demo == (page == "Combat Text Style" and "combatText" or ns.INTERFACE_DEMOS[page]),
			"eyes: Interface's " .. tostring(page) .. " has its own", card.eye and card.eye.demo)
		local ShowMe, how = ns.ShowMe, nil
		ns.ShowMe = function(_, _, _, _, fadeAll) how = fadeAll end
		if card.eye then Click(card.eye) end
		ns.ShowMe = ShowMe
		-- (Greyed: it plays nothing.)
		Check(card.eye and (card.eye.blocked or how == "hide"), "eyes: Interface's " .. tostring(page) .. " takes the window all the way out", how)
	end
	for page, demo in pairs({ ["HUD:units"] = "uiUnits", ["HUD:bars"] = "uiBars", ["HUD:chat"] = "uiChat", ["Screen Effects"] = "screenEffects", Tint = "atmoTime",
		["Tint Zones"] = "atmoZones", ["Tint Style"] = "atmoColor", Weather = "atmoWeather", Letterbox = "bars", Audio = "atmoAudio",
		["Range Vision"] = "range", ["Quest Vision"] = "quest", ["Craft Vision"] = "craft",
		["Vitals Vision"] = "vitalsFall", ["Card Vision"] = "cardMoments",
		["Skyriding Cam"] = "camSkyride", ["Quick Cams"] = "camQuick", ["Controls"] = "camControls" }) do
		if eyes[page] or ns.ShowMeAvailable(demo) then
			Check(eyes[page] and eyes[page].eye.demo == demo, "eyes: " .. page .. "'s plays " .. demo)
		end
	end
	local card = eyes["Screen Effects"]
	local eye, icon = card.eye, card.picture
	rawset(eye, "IsMouseOver", function() return over == eye end)
	rawset(card, "IsMouseOver", function() return over ~= nil end)
	eye.Sync()
	Check(not eye:IsShown() and icon:IsShown(), "eyes: at rest the picture shows")
	over = card
	card:GetScript("OnEnter")(card)
	Check(eye:IsShown() and not icon:IsShown(), "eyes: the mouse on the row: the eye")
	over = eye
	card:GetScript("OnLeave")(card)
	Check(eye:IsShown() and not icon:IsShown(), "eyes: from the row onto the eye: no flicker")
	over = nil
	eye:GetScript("OnLeave")(eye)
	Check(not eye:IsShown() and icon:IsShown(), "eyes: the mouse gone: the picture back")
	db.screenEffectsPage, db.visualEffects, db.vignette, db.vignetteStrength = true, true, true, 50
	eye:Update()
	local snap = Snapshot()
	Click(eye)
	Check(ns.ShowMeRunning("screenEffects") and ns.DemoNotice():IsShown(), "eyes: a click plays its demo, the notice up")
	Click(ns.DemoNotice().stop)
	Check(not ns.ShowMeRunning("screenEffects") and #Changed(snap, Snapshot()) == 0, "eyes: Stop ends it, no setting changed")
	Click(eye)
	card:GetScript("OnHide")(card) -- (the stand-in's Hide runs no OnHide)
	Check(not ns.ShowMeRunning("screenEffects"), "eyes: the page hiding ends it")
end

print(failed == 0 and "ALL PASS" or ("FAILED: " .. failed))
os.exit(failed == 0 and 0 or 1)
-- luacheck: pop
