-- The settings pages' top line (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/pagebar.lua <forever|retail>
-- 2026-12-05, the user: "build it" (the Design mock's Clean board): no hub
-- icon row; a hub's top line has its path (Cinematic > Interface v > ...,
-- the hub's step a list of its pages), a search icon (the box in its place
-- while open) and "..." (Add to / Remove from Favorites, Reset page).
-- Pages in no hub: the search icon and "..." at the top right. The old Reset
-- page button and the off star never drawn. Says PASS or FAIL per check;
-- exit 1 on any FAIL.
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
-- (... pagebar.lua forever HUNTER: played as that class, for the Hunter page.)
local asClass = arg and arg[2]
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	-- (A fresh install with Load Quality of Life ticked: a new install starts
	-- without it since 2026-12-09, Modules.lua's OFF_FOR_NEW, as check.lua.)
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
	if asClass then UnitClass = function() return asClass:lower(), asClass end end
end)
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local function Open(name)
	if ns.MakeLazyPages then ns.MakeLazyPages("pagebar test") end
	ns.OpenOptions(name)
	if ns.ShowHubPage then ns.ShowHubPage(name) end
end
local function Shown(bar)
	local list = {}
	for _, crumb in ipairs(bar.crumbs) do
		if crumb:IsShown() then list[#list + 1] = crumb.text:GetText() end
	end
	return table.concat(list, " > ")
end
local function Items(bar)
	local list = {}
	for _, item in ipairs(bar.MenuItems()) do list[#list + 1] = item[1] end
	return list
end
local function Has(list, text)
	for _, each in ipairs(list) do if each == text then return true end end
	return false
end

-- Every hub: its top line made, no icon shown, no Reset page button.
Open("Nameplates")
local uiHub = ns.settingsCanvases and ns.settingsCanvases.Nameplates and ns.settingsCanvases.Nameplates:GetParent()
uiHub = uiHub and uiHub:GetParent()
local bar = uiHub and uiHub.pageBar
Check(bar ~= nil, "the Interface hub has its top line")
for _, hub in ipairs({ "UI Manager", "Visions", "Style", "Camera", "Quality of life" }) do
	local shown = 0
	for _, icon in ipairs(ns.HubIcons(hub)) do
		if icon.frame:IsShown() then shown = shown + 1 end
	end
	Check(#ns.HubIcons(hub) > 0 and shown == 0, ("%s: %d icons, none shown (%d)"):format(hub, #ns.HubIcons(hub), shown))
end
if bar then
	bar.Paint()
	local path = Shown(bar)
	Check(path == "Cinematic > Interface > Nameplates", "Interface > Nameplates' path: " .. path)
	Check(bar.crumbs[2].arrow:IsShown() and not bar.crumbs[1].arrow:IsShown(), "the hub's step has the list arrow")
	Check(bar.find:IsShown() and not bar.box:IsShown(), "search: the icon shown, the box put away")
	Check(bar.more:IsShown(), "the page menu's button shown")
	-- The hub's list: every icon's page, a band's pages folded into it (a
	-- submenu; 2026-12-05, "dropdown too big"), the one shown marked (and
	-- its band), the note last.
	local list = ns.TestHubMenuItems and ns.TestHubMenuItems("UI Manager") or {}
	local pages, bands, top, here, hereBand, note, flat = 0, 0, #list, nil, nil, nil, {}
	for _, item in ipairs(list) do
		if item.band then
			bands = bands + 1
			Check(#item.items >= 2, ("band %s: %d pages folded in"):format(item[1], #item.items))
			for _, each in ipairs(item.items) do
				flat[#flat + 1] = each
				if each.here then hereBand = item.here and item[1] or "NOT MARKED" end
			end
		else
			flat[#flat + 1] = item
		end
		-- (Since 2026-12-23 Advanced Frames is the Addons page, a plain page: the note was a line
		-- that opened it from another page's list, in no band's items.)
		if item.page == "Advanced Frames" and item[1] ~= ns.L["Addons"] then note = item.page end
	end
	for _, item in ipairs(flat) do
		pages = pages + 1
		if item.here then here = item.page end
	end
	Check(pages == #ns.HubIcons("UI Manager") and bands >= 3,
		("the hub's list: %d pages (%d icons, no note), %d bands"):format(pages, #ns.HubIcons("UI Manager"), bands))
	Check(top <= 8, ("short: %d lines at the top (was every page and band)"):format(top))
	Check(here == "Nameplates", "the page shown marked in it: " .. tostring(here))
	Check(hereBand and hereBand ~= "NOT MARKED", "its band marked too: " .. tostring(hereBand))
	-- (No "Addon frames moved to the Addons hub >" line since 2026-12-06, user.)
	Check(note == nil, "no line opening Advanced Frames: " .. tostring(note))
	-- Picking another from the list: the path follows.
	for _, item in ipairs(flat) do
		if item.page == "HUD:units" then item[2]() end
	end
	bar.Paint()
	Check(Shown(bar):find("^Cinematic > Interface > Combat > ") ~= nil, "Unit Frames picked from it: " .. Shown(bar))
	-- The band's step a list too (2026-12-06, the user: "combat should have
	-- links to the combat visions"): its arrow, only its band's pages, flat,
	-- the one shown marked, no note.
	local bandCrumb = bar.crumbs[3]
	local bandName = bandCrumb.step and bandCrumb.step.band
	Check(bandCrumb.arrow:IsShown() and bandName == "Combat", "the band's step has the list arrow: " .. tostring(bandName))
	local bandList = ns.TestHubMenuItems("UI Manager", bandName) or {}
	local hereUnits, foldedOrNote = false, false
	for _, item in ipairs(bandList) do
		if item.band or item.page == "Advanced Frames" then foldedOrNote = true end
		if item.page == "HUD:units" and item.here then hereUnits = true end
	end
	local want = 0
	for _, icon in ipairs(ns.HubIcons("UI Manager")) do
		if icon.band == (ns.L and ns.L.Combat or "Combat") then want = want + 1 end
	end
	Check(#bandList >= 2 and #bandList == want and not foldedOrNote,
		("its list: the band's %d pages only (%d icons in it), flat, no note"):format(#bandList, want))
	Check(hereUnits, "Unit Frames marked in the band's list")
	-- The Cinematic step: a plain link to the Cinematic page, no list or arrow
	-- (its list of the top lines gone 2026-12-06, the user: "we have the left
	-- nav panel").
	local topCrumb = bar.crumbs[1]
	Check(not topCrumb.arrow:IsShown() and topCrumb.step.top == nil and topCrumb.step.open == ""
		and ns.TestTopMenuItems == nil, "the Cinematic step a plain link, no list arrow")
	local opened = "none"
	local keptOpen = ns.OpenOptions
	ns.OpenOptions = function(page) opened = tostring(page) end
	topCrumb:GetScript("OnClick")(topCrumb)
	ns.OpenOptions = keptOpen
	Check(opened == "nil", "a click opens the Cinematic page: " .. opened)
	-- (Marked in gold, the rest as they are: the game's menus draw all white, q1a26.)
	local goldText, plainText = ns.TestCrumbItemText({ "A", here = true }), ns.TestCrumbItemText({ "B" })
	Check(goldText == "|cffffd100A|r" and plainText == "B", ("the one you're on gold: %q, others plain: %q"):format(
		goldText, plainText))
	-- (The full list unchanged by it: the same band folded in, as many pages.)
	for _, item in ipairs(ns.TestHubMenuItems("UI Manager") or {}) do
		if item.band and item.items[1] and item.items[1].page == bandList[1].page then
			Check(#item.items == #bandList, ("the hub's list folds the same %d pages: %d"):format(#bandList, #item.items))
		end
	end
	-- The search: open, then shut again as it loses focus empty.
	bar.find:GetScript("OnClick")(bar.find)
	Check(bar.box:IsShown() and not bar.find:IsShown(), "the search icon opens the box in its place")
	bar.box:SetText("")
	local lost = bar.box:GetScript("OnEditFocusLost")
	if lost then lost(bar.box) end
	Check(bar.find:IsShown() and not bar.box:IsShown(), "empty, losing focus: shut, the icon back")
	-- The page menu: Add to Favorites, then Remove; Reset page on a page with settings.
	CinematicDB.favorites = {} -- (where Favorites.lua keeps them)
	if ns.FavoriteStarsPaint then ns.FavoriteStarsPaint() end
	local items = Items(bar)
	Check(Has(items, ns.L and ns.L["Add to Favorites"] or "Add to Favorites"), "its menu: " .. table.concat(items, ", "))
	local reset = Has(items, "Reset page") -- (no "..." since 2026-12-10)
	Check(reset, "Unit Frames has Reset page in its menu")
	local star = bar.box.favoriteStar
	-- (The stand-in's GetAlpha is always 1: the star's own on, set as it's
	-- painted (Favorites.lua's PaintStar), and its mouse, off while off.)
	Check(star and star.on == false and star.mouseOff, ("not a favorite: no star drawn (on %s)"):format(tostring(star and star.on)))
	bar.MenuItems()[1][2]()
	Check(ns.IsFavorite(ns.FavoriteHere()), "Add to Favorites starred it")
	Check(Has(Items(bar), "Remove from Favorites"), "then the menu says Remove from Favorites")
	Check(star and star.on == true and not star.mouseOff, "a favorite: its star drawn after the page's name")
	-- (The stand-in keeps no points: the bar notes what it placed it by.)
	Check(star.placedBy == bar.pageText, "the star placed after the page's name in the path")
	bar.MenuItems()[1][2]()
	Check(not ns.IsFavorite(ns.FavoriteHere()), "Remove from Favorites took it off")
end

-- Profiles: a tab of the Cinematic page's Settings since 2026-12-08 (the
-- user: "add a tab after General for profiles?"; "One tab, two headings"),
-- its old tabs, Profiles and Customize, headings one under the other. (Till
-- then the page in no hub here, its short path checked: no such page now.)
Check(ns.settingsCanvases.Profiles == nil, "Profiles no page of its own")
Open("Profiles")
if ns.MakeProfilesBody then ns.MakeProfilesBody() end
local heads = ns.profileHeads or {}
Check(heads[1] and heads[1]:GetText() == "Profiles" and heads[2] and heads[2]:GetText() == "Customize",
	("its headings: %s, %s"):format(heads[1] and heads[1]:GetText() or "none", heads[2] and heads[2]:GetText() or "none"))

-- Help & Community: the Help and Community hubs one line since 2026-12-05
-- ("combine community and help"). Id kept Help; its line folds open into
-- Tools, Updates, Community (and Dev in the dev copy), each page a line;
-- its list Help then a submenu each band; "Community" opens New features.
local helpList = ns.TestHubMenuItems and ns.TestHubMenuItems("Help") or {}
local helpBands, helpPages = {}, 0
Check(helpList[1] and not helpList[1].band and helpList[1].page == "Help", "Help & Community's list starts with Help: "
	.. tostring(helpList[1] and helpList[1].page))
for _, item in ipairs(helpList) do
	if item.band then
		helpBands[#helpBands + 1] = item[1]
		Check(#item.items >= 1, ("band %s: %d pages"):format(item[1], #item.items))
		helpPages = helpPages + #item.items
	else
		helpPages = helpPages + 1
	end
end
local bandText = table.concat(helpBands, ", ")
local L = ns.L or {}
Check(bandText:find("^" .. (L["Tools"] or "Tools") .. ", " .. (L["Updates"] or "Updates") .. ", "
	.. (L["Community"] or "Community") .. "$") ~= nil, "its bands, in order, only these: " .. bandText)
Check(helpPages == #ns.HubIcons("Help"), ("every page in its list: %d of %d"):format(helpPages, #ns.HubIcons("Help")))
local missing = {}
for _, page in ipairs({ "Why showing", "Profiler", "Game settings", "New features", "All changes", "Help Links", "Socials", "Thanks" }) do
	if not (ns.TestLineOf and ns.TestLineOf("Help", page)) then missing[#missing + 1] = page end
end
Check(#missing == 0, "each page a line under its band in the left list; missing: " .. table.concat(missing, ", "))
Check(ns.TestLineOf and ns.TestLineOf("Help", "New features") == "Help/Updates/New features",
	"New Features' line under Updates: " .. tostring(ns.TestLineOf and ns.TestLineOf("Help", "New features")))
local hubNames = table.concat(ns.HubNames(), ",")
Check(not ("," .. hubNames .. ","):find(",Community,"), "no Community hub of its own: " .. hubNames)
Open("Community")
local news = ns.SettingsPageCanvas and ns.SettingsPageCanvas("New features")
local helpHub = news and news:GetParent()
helpHub = helpHub and helpHub:GetParent()
local helpBar = helpHub and helpHub.pageBar
Check(helpBar ~= nil, "the old name Community opens the merged hub, with its top line")
if helpBar then
	helpBar.Paint()
	local path = Shown(helpBar)
	local want = ("Cinematic > %s > %s > %s"):format(L["Help & Community"] or "Help & Community",
		L["Updates"] or "Updates", L["New Features"] or "New Features")
	Check(path == want, "at New Features: " .. path)
end

-- Keybinds: a tab of the Cinematic page's Settings since 2026-12-05 ("keybinds
-- could go in a tab after general?"); one page of rows since 2026-12-25 (a
-- folder tab per section, each with a switch, before). The visions', cameras'
-- and scene keys have no row but still work (Bindings.xml); a tab a player had
-- switched off keeps its keys off till the page's button turns them on.
Check(ns.settingsCanvases.Keybinds == nil, "Keybinds no page of its own")
do
	local TAB = "tabOn:Keybinds:"
	Open("Keybinds")
	if ns.MakeKeybindsBody then ns.MakeKeybindsBody() end
	local has = {}
	for _, action in ipairs(ns.keybindRows or {}) do has[action] = true end
	Check(has.CINEMATIC_TOGGLE and has.CINEMATIC_PINFRAME and has.CINEMATIC_TOGGLETOOLTIPS and has.CINEMATIC_STOPCAM,
		("its rows made: %d"):format(#(ns.keybindRows or {})))
	local extra = {}
	for action in pairs(has) do
		if action:find("^CINEMATIC_VISION_") or action:find("^CINEMATIC_CAM") or action:find("CUSTOMTRIGGER") then extra[#extra + 1] = action end
	end
	Check(#extra == 0, "no row for the visions, cameras or scene keys " .. table.concat(extra, " "))
	-- Every key of ours is still a binding, each asking its old tab's switch.
	local xml = io.open("Bindings.xml", "rb"):read("*a")
	local OLD = { CINEMATIC_TOGGLE = 1, CINEMATIC_KEYMAP = 1, CINEMATIC_CAMWHEEL = 2,
		["CLICK CinematicMenuWheelButton:LeftButton"] = 2, ["CLICK CinematicWorldMarkerWheelButton:LeftButton"] = 2,
		CINEMATIC_VISION_HEAL = 3, CINEMATIC_VISION_CARD = 3, ["CLICK CinematicQuestItemButton:LeftButton"] = 3,
		CINEMATIC_CAM_IDLE = 4, CINEMATIC_CAM_DEATH = 4, CINEMATIC_SHOULDERCAM = 4, CINEMATIC_MOUSELOOK = 4, CINEMATIC_STOPCAM = 4,
		["CLICK CinematicChatTargetButton:LeftButton"] = 4, CINEMATIC_CUSTOMTRIGGER1 = 5, CINEMATIC_CUSTOMTRIGGER5 = 5,
		CINEMATIC_PINFRAME = 6, CINEMATIC_TOGGLETOOLTIPS = 6 }
	local wrong = {}
	for action, tab in pairs(OLD) do
		if ns.KeybindTabKey(action) ~= TAB .. tab or not xml:find('name="' .. action .. '"', 1, true) then wrong[#wrong + 1] = action end
	end
	Check(#wrong == 0, "every key still a binding, on its old tab's switch " .. table.concat(wrong, " "))
	Check(ns.KeybindTabKey("CLICK " .. ns.FRAME_KEY_BUTTON .. ":g1") == TAB .. 6, "a key group's too")
	local button = ns.keybindsOffButton
	Check(button and not button:IsShown() and not ns.KeybindsOff(), "every key on: no Turn keys back on button")
	ns.db[TAB .. 4] = false
	Check(not Cinematic_KeyOn("CINEMATIC_CAM_COZY") and Cinematic_KeyOn("CINEMATIC_TOGGLE") and ns.KeybindsOff(),
		"the old Cameras tab off: its keys do nothing, the others work")
	local wheels, kept = 0, ns.tabSwitchHooks[TAB]
	ns.tabSwitchHooks[TAB] = function() wheels = wheels + 1 end
	if button then button:GetScript("OnClick")(button, "LeftButton") end
	ns.tabSwitchHooks[TAB] = kept
	Check(ns.db[TAB .. 4] == true and wheels == 1 and button and not button:IsShown(),
		"the button clicked: the keys on, the wheels told, the button gone")
end
-- Style: one short line since 2026-12-05 ("could we hide style from the left
-- nav"; hidden with redirectCategory cost gamepad blocked lines, stylelinepad):
-- its line kept, never marked, no band or page lines under it; its pages
-- opening with their path. Since 2026-12-11 (the user: "a style per page design but
-- a master page that shows all the styles") every look a Style tab on its feature's
-- page: its path its feature's (Cinematic > Interface > Combat > Unit Frames), not
-- Style's; Combat Text an Interface icon in Combat, Text on You its tab (Forever).
-- (The stand-in registers no real categories: the line's mark checked in the
-- source, the game's list in /cine debug favstars.)
local marks = 0
for _, file in ipairs({ "Options.lua", "UI/Favorites.lua" }) do
	local handle = io.open(file, "r")
	local text = handle and handle:read("*a") or ""
	if handle then handle:close() end
	for _ in text:gmatch("%.redirectCategory%s*=[^=]") do marks = marks + 1 end
end
Check(marks == 0, ("no left-list line hidden with redirectCategory (%d set)"):format(marks))
local under = {}
for _, icon in ipairs(ns.HubIcons("Style")) do
	if ns.TestLineOf("Style", icon.name) then under[#under + 1] = icon.name end
end
Check(#under == 0, "Style one short line, no band or page lines under it: " .. table.concat(under, ", "))
local PATH_HUB = { ["Style General"] = "Style", ["Style Themes"] = "Style", ["Unit Style"] = "Interface",
	["Tint Style"] = "Atmosphere" }
for _, page in ipairs({ "Style General", "Style Themes", "Unit Style", "Tint Style" }) do
	Check(not ns.TestPageLeftOut(page), page .. ": not taken for a left-out part")
	Open(page)
	local canvas = ns.SettingsPageCanvas and ns.SettingsPageCanvas(page)
	local hub = canvas and canvas:GetParent()
	hub = hub and hub:GetParent()
	local styleBar = hub and hub.pageBar
	if styleBar then styleBar.Paint() end
	local path = styleBar and Shown(styleBar) or "none"
	Check(path:find("^Cinematic > " .. (L[PATH_HUB[page]] or PATH_HUB[page]) .. " > ") ~= nil, page .. " opens, its path: " .. path)
end
-- (No Style line since 2026-12-09, the user: "remove style from the left nav
-- since we have it in this general tab". Its hub shows in the Cinematic page
-- under the Style tab, in the overview's place; the path's Cinematic, or the
-- tab picked again, brings the overview back.)
do
	Open("Style Themes")
	local main = ns.settingsCanvases and ns.settingsCanvases.CineMode
	local holder = main and main.hubHolder
	local canvas = ns.SettingsPageCanvas and ns.SettingsPageCanvas("Style Themes")
	local hubFrame = canvas and canvas:GetParent()
	hubFrame = hubFrame and hubFrame:GetParent()
	Check(ns.HubInPage and ns.HubInPage() == "Style", "Style Themes asked for: the Style hub in the Cinematic page: "
		.. tostring(ns.HubInPage and ns.HubInPage()))
	Check(holder ~= nil and hubFrame ~= nil and hubFrame:GetParent() == holder and holder:IsShown()
		and hubFrame:IsShown(), "the Style hub's frame lent to the page's holder, shown")
	local tabs = main and main.hubSections or {}
	local styleTab
	for i, section in ipairs(tabs) do if section[1] == "Style" then styleTab = i end end
	Check(styleTab ~= nil, "the Cinematic page has a Style tab: " .. tostring(styleTab))
	Check(not (ns.ShownOptionsPage and ns.ShownOptionsPage() == "CineMode"),
		"the page shown reads as the Style page, not the Cinematic page: " .. tostring(ns.ShownOptionsPage and ns.ShownOptionsPage()))
	local bar = hubFrame and hubFrame.pageBar
	if bar then bar.Paint() end
	local back
	for _, crumb in ipairs(bar and bar.crumbs or {}) do
		if crumb:IsShown() and crumb.step and crumb.step.back == "Style" then back = crumb end
	end
	Check(back ~= nil and back.text:GetText() == (L["Cinematic"] or "Cinematic"), "the path's Cinematic goes back to the Style tab")
	if back then back:GetScript("OnClick")(back) end
	Check(ns.HubInPage() == nil and holder and not holder:IsShown() and hubFrame and not hubFrame:IsShown(),
		"Cinematic clicked: the Style tab's overview again, the hub put away")
	Open("Style")
	Check(ns.HubInPage() == "Style" and hubFrame and hubFrame:GetParent() == holder, "Style asked for: the hub again")
	if main and main.PickTab and styleTab then main.PickTab(styleTab) end
	Check(ns.HubInPage() == nil, "the Style tab picked again: its overview")
	if main and main.PickTab then main.PickTab(1) end
end
local function HubOf(hubName, page)
	for _, icon in ipairs(ns.HubIcons(hubName)) do
		if icon.name == page then return icon end
	end
end
Check(HubOf("Style", "Combat Text Style") == nil and HubOf("Style", "Self Text Style") == nil,
	"Combat Text and Text on You: no longer Style icons")
local combatIcon = HubOf("UI Manager", "Combat Text Style")
Check(combatIcon ~= nil, "Combat Text: an Interface icon")
Check(combatIcon and combatIcon.band == "Combat", "in Interface's Combat group: " .. tostring(combatIcon and combatIcon.band))
Check(HubOf("UI Manager", "Self Text Style") == nil, "Text on You: no icon of its own (a tab)")
Open("Combat Text Style")
local ctCanvas = ns.SettingsPageCanvas and ns.SettingsPageCanvas("Combat Text Style")
local ctHub = ctCanvas and ctCanvas:GetParent()
ctHub = ctHub and ctHub:GetParent()
Check(ns.HubInPage and ns.HubInPage() == nil, "Combat Text opens on the Interface hub's own line: " .. tostring(ns.HubInPage and ns.HubInPage()))
if ctHub and ctHub.pageBar then
	ctHub.pageBar.Paint()
	local path = Shown(ctHub.pageBar)
	Check(path:find("^Cinematic > " .. (L["Interface"] or "Interface") .. " > ") ~= nil
		and path:sub(-#(L["Combat Text"] or "Combat Text")) == (L["Combat Text"] or "Combat Text"),
		"Combat Text's path: " .. path)
end
local ctTabs = ctCanvas and ctCanvas.content and ctCanvas.content.pageTabs
if client == "retail" then
	Check(ctTabs == nil, "retail: no Text on You, no tabs")
else
	Check(ctTabs ~= nil and #ctTabs.frames == 2, ("Forever: Combat Text and Text on You tabs (%s)"):format(
		tostring(ctTabs and #ctTabs.frames)))
	Open("Self Text Style")
	local selfCanvas = ns.SettingsPageCanvas and ns.SettingsPageCanvas("Self Text Style")
	local selfTabs = selfCanvas and selfCanvas.content and selfCanvas.content.pageTabs
	Check(selfTabs ~= nil and #selfTabs.frames == 2, "Text on You has the same two tabs")
end
-- (/cine and the minimap button (OpenOptions()) with a Style page in the
-- Cinematic page: the hub put away, the page's overview (q9bac).)
Open("Style Themes")
Check(ns.HubInPage() == "Style", "before /cine: a Style page in the Cinematic page")
ns.OpenOptions()
Check(ns.HubInPage() == nil, "/cine: the Style hub put away: " .. tostring(ns.HubInPage()))
Open("")
local main = ns.settingsCanvases and ns.settingsCanvases.Cinematic
-- (No Theme button on the Cinematic page since 2026-12-06, the user: "hide
-- the theme link on the main setting page".)
local themeLink = ns.themeLinkButton or (main and main.content and main.content.themeLink)
for _, canvas in pairs(ns.settingsCanvases or {}) do
	if canvas.content and canvas.content.themeLink then themeLink = canvas.content.themeLink end
end
Check(themeLink == nil, "the Cinematic page has no Theme button")

-- Quality of Life (2026-12-05): Wheels a band of it, its own hub (a second
-- line in the left list) gone; the old name Wheels opens the Master Wheel. The
-- Hunter page only on hunters (WoW Forever: none on retail).
local hubList = ("," .. table.concat(ns.HubNames(), ",") .. ","):gsub(" ", "_")
Check(not hubList:find(",Wheels,"), "no Wheels hub of its own: " .. hubList)
local wheelPages = 0
for _, icon in ipairs(ns.HubIcons("Quality of life")) do
	if icon.band == (L["Wheels"] or "Wheels") then wheelPages = wheelPages + 1 end
end
Check(wheelPages >= 6, ("Quality of Life's Wheels band: %d wheel pages"):format(wheelPages))
-- (Since 2026-12-06 Quality of Life folds open as every hub does (the user's
-- pick, "Fold it open"): the wheels' lines under its Wheels band, no hub's.)
local masterLine = ns.TestLineOf("Quality of life", "Master wheel")
Check(masterLine == "Quality of life/Wheels/Master wheel",
	"the Master Wheel's line under Quality of Life's Wheels band: " .. tostring(masterLine))
Open("Wheels")
local master = ns.SettingsPageCanvas and ns.SettingsPageCanvas("Master wheel")
local qolHub = master and master:GetParent()
qolHub = qolHub and qolHub:GetParent()
if qolHub and qolHub.pageBar then
	qolHub.pageBar.Paint()
	local path = Shown(qolHub.pageBar)
	local want = ("Cinematic > %s > %s > %s"):format(L["Quality of Life"] or "Quality of Life", L["Wheels"] or "Wheels",
		L["Master Wheel"] or "Master Wheel")
	Check(path == want, "the old name Wheels opens the Master Wheel: " .. path)
else
	Check(false, "the old name Wheels opens the Master Wheel: no top line")
end
local class = select(2, UnitClass("player"))
local hunterPage = ns.SettingsPageCanvas and ns.SettingsPageCanvas("Hunter") ~= nil
local wantHunter = client ~= "retail" and (class or "HUNTER") == "HUNTER"
Check(hunterPage == wantHunter, ("Hunter page made %s on a %s (%s wanted)"):format(tostring(hunterPage),
	tostring(class), tostring(wantHunter)))

-- The Cinematic page (2026-12-06, the user's "same search as the newly made
-- one"): the other pages' search icon and "..." at its top right, the
-- profile's name left of them; no box on its tab row, no Reset page or Reset
-- addon button. Its "...": no Add to Favorites (never a favorite), Reset page
-- on the Settings tab only, Reset addon on every tab (the user: "reset addon
-- was supposed to go in it"; with no favorites it was an empty menu).
if ns.OpenCineModeOverview then ns.OpenCineModeOverview() end
local cine = ns.settingsCanvases and ns.settingsCanvases.CineMode
local cineBar = cine and cine.pageBar
Check(cineBar ~= nil, "the Cinematic page has its top line")
if cineBar then
	local box = ns.mainSearchBox
	-- (The stand-in keeps no points: the CineMode block's recorded as it's
	-- placed. Its page shown: the stand-in leaves earlier pages "visible", so
	-- it's said. The block in the top row since 2026-12-06, where the
	-- profile's name was: the user, "cinemode is on in the top row", "remove
	-- the preview of what profile you are on".)
	local profileWords = 0
	for _, list in ipairs({ { cine.content:GetRegions() } }) do
		for _, region in ipairs(list) do
			local text = region.GetText and region:GetText()
			if type(text) == "string" and text:find(L["Profile: %s"]:gsub("%%s", ""), 1, true) then profileWords = profileWords + 1 end
		end
	end
	Check(cine.profileLabel == nil and profileWords == 0, ("no profile name on the page (%d)"):format(profileWords))
	-- (No note over a hub tab's list since 2026-12-06, the user: "remove this"
	-- of "What fades in CineMode, and what brings it back.")
	local note = L["What fades in CineMode, and what brings it back."]
	local notes = 0
	for _, region in ipairs({ cine.content:GetRegions() }) do
		if region.GetText and region:GetText() == note then notes = notes + 1 end
	end
	Check(notes == 0, ("no hub note over the Interface tab's list (%d)"):format(notes))
	-- (Since 2026-12-10 "..." reads "Reset..." here, Reset page (every tab) and
	-- Reset addon in it, the user: "this should be one ... with both options
	-- in it, also lets relable ... to Reset...". No Reset addon button; the
	-- search icon and its box left of "Reset...", the CineMode block left of
	-- them.)
	local rel
	local keptPoint = cine.cineBlock.SetPoint
	cine.cineBlock.SetPoint = function(self, point, to, ...)
		rel = to
		return keptPoint(self, point, to, ...)
	end
	local keptShown = ns.ShownOptionsPage
	ns.ShownOptionsPage = function() return "CineMode" end
	cine.placeHeader()
	-- (The menu's words: no "...", ADDON in capitals, the user 2026-12-10.)
	local resetAddon = L["Reset ADDON"]
	local function Header(where)
		local items = Items(cineBar)
		Check(not cine.resetAddon:IsShown() and cineBar.more:IsShown() and cineBar.more:GetText() == L["Reset..."]
			and not cine.resetButton:IsShown() and Has(items, L["Reset page"]) and Has(items, resetAddon)
			and not table.concat(items, ", "):find("...", 1, true)
			and not Has(items, L["Add to Favorites"]),
			("%s: Reset addon button %s (none wanted), the menu's button %s %q, Reset page button %s (none wanted), menu: %s (Reset page, Reset addon wanted)"):format(where,
				tostring(cine.resetAddon:IsShown()), tostring(cineBar.more:IsShown()), tostring(cineBar.more:GetText()),
				tostring(cine.resetButton:IsShown()), table.concat(items, ", ")))
	end
	Header("first tab")
	Check(not cineBar.find:IsShown() and box:IsShown() and (rel == box or rel == box.Left) and cine.cineBlock:IsShown(),
		"first tab: the search box open by default (the user 2026-12-17), the CineMode block left of it")	-- (Reset page picked: its popup, for this page's settings.)
	local popup, popupData
	local keptPopup = ns.ShowPopup
	ns.ShowPopup = function(name, _, _, data) popup, popupData = name, data end
	for _, item in ipairs(cineBar.MenuItems()) do
		if item[1] == L["Reset page"] then item[2]() end
	end
	ns.ShowPopup = keptPopup
	Check(popup == "CINEMATIC_RESET_PAGE" and popupData == cine.content,
		("Reset page picked: %s for %s (the page's reset popup wanted)"):format(tostring(popup),
			popupData == cine.content and "this page" or tostring(popupData)))
	-- (Reset addon picked: its popup.)
	local asked
	local keptReset = ns.ShowResetPopup
	ns.ShowResetPopup = function() asked = true end
	for _, item in ipairs(cineBar.MenuItems()) do
		if item[1] == resetAddon then item[2]() end
	end
	ns.ShowResetPopup = keptReset
	Check(asked == true, "Reset addon picked: the reset popup asked")
	ns.ShowKeybindsTab()
	Header("Settings tab")
	cineBar.OpenSearch()
	Check(box:IsShown() and not cineBar.find:IsShown() and (rel == box or rel == box.Left) and cine.cineBlock:IsShown(),
		"search opened: the box in the icon's place, the CineMode block left of it")
	box:SetText("")
	cineBar.ShutSearch()
	Check(not box:IsShown() and cineBar.find:IsShown() and rel == cineBar.find and cine.cineBlock:IsShown(),
		"shut: the icon back, the CineMode block beside it")
	Header("after the search shut")
	cine.cineBlock.SetPoint = keptPoint
	ns.ShownOptionsPage = keptShown
end

print(("pagebar %s: %d fail"):format(client, failed))
print(failed == 0 and "ALL PASS" or "FAILED")
os.exit(failed == 0 and 0 or 1)
-- luacheck: pop
