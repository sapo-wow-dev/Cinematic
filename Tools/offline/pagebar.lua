-- The settings pages' top line (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/pagebar.lua <forever|retail>
-- 2026-12-05, the user: "build it" (the Design mock's Clean board): no hub
-- icon row; a hub's top line has its path (Cinematic > Interface > ...,
-- the hub's step a link to its main page), a search icon (the box in its place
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
local function Pick(bar, text)
	for _, item in ipairs(bar.MenuItems()) do if item[1] == text then return item[2]() end end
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
	Check(path == "Cinematic > Interface > Nameplates & Names", "Interface > Nameplates' path: " .. path)
	Check(bar.crumbs[2].arrow == nil and bar.crumbs[2].step.hub ~= nil, "the hub's step a plain link, no arrow or list")
	-- (Only the dots at the top right since 2026-12-26, the user: "dots only".)
	Check(bar.find == nil and bar.load == nil and not bar.box:IsShown(), "no search icon or Unload button, the search box put away")
	Check(bar.more:IsShown(), "the page menu's dots shown")
	-- The hub's step clicked: its main page, no menu opened (2026-12-26, the user: "get rid of these dropdowns and just
	-- make them take you to the main page"). There the path ends at the hub, no link to itself.
	local menus, keptMenu = 0, ns.ContextMenu
	ns.ContextMenu = function() menus = menus + 1 end
	local function Click(crumb) crumb:GetScript("OnClick")(crumb) end
	Click(bar.crumbs[2])
	Check(Shown(bar) == "Cinematic > Interface" and menus == 0, ("Interface clicked: its main page: %s, %d menus"):format(
		Shown(bar), menus))
	Check(bar.crumbs[2].step.here and not bar.crumbs[2].step.hub and bar.pageText == bar.crumbs[2].text,
		"on it, its step is the page shown, not a link")
	-- (Every area the same, from its last page: a page opened from Auto Cams has a step back to it, then the area's.)
	for _, hub in ipairs({ "Camera", "Visions", "Atmosphere", "Quality of life", "Help" }) do
		local icons = ns.HubIcons(hub)
		Open(icons[#icons].name)
		local canvas = ns.settingsCanvases[icons[#icons].name]
		local its = canvas and canvas:GetParent() and canvas:GetParent():GetParent()
		its = its and its.pageBar
		local from = its and Shown(its) or "no top line"
		if its then Click(its.crumbs[2]) end
		Check(its and from ~= Shown(its) and its.crumbs[2].step.here and select(2, Shown(its):gsub(" > ", "")) == 1,
			("%s: from %s to %s"):format(hub, from, its and Shown(its) or "?"))
	end
	Open("Camera Scripts")
	local scripts = ns.settingsCanvases["Camera Scripts"]
	local camBar = scripts and scripts:GetParent():GetParent().pageBar
	local from = camBar and Shown(camBar) or "no top line"
	Check(from == "Cinematic > Camera > Auto Cams > Scripts", "Scripts' path: " .. from)
	if camBar then Click(camBar.crumbs[3]) end
	Check(camBar and Shown(camBar) == "Cinematic > Camera > Auto Cams", "its Auto Cams step opens that page: "
		.. (camBar and Shown(camBar) or "?"))
	Check(menus == 0, "no step opened a menu")
	ns.ContextMenu = keptMenu
	Open("HUD:units")
	bar.Paint()
	Check(Shown(bar) == "Cinematic > Interface > Unit Frames", "Unit Frames, no group in its path: " .. Shown(bar))
	-- The Cinematic step: a plain link to the Cinematic page, no list or arrow
	-- (its list of the top lines gone 2026-12-06, the user: "we have the left
	-- nav panel").
	local topCrumb = bar.crumbs[1]
	Check(topCrumb.step.top == nil and topCrumb.step.open == "" and ns.TestTopMenuItems == nil,
		"the Cinematic step a plain link")
	local opened = "none"
	local keptOpen = ns.OpenOptions
	ns.OpenOptions = function(page) opened = tostring(page) end
	topCrumb:GetScript("OnClick")(topCrumb)
	ns.OpenOptions = keptOpen
	Check(opened == "nil", "a click opens the Cinematic page: " .. opened)
	-- The search: open, then shut again as it loses focus empty.
	Pick(bar, "Search this page")
	Check(bar.box:IsShown() and bar.more:IsShown(), "Search this page opens the box, the dots kept")
	bar.box:SetText("")
	local lost = bar.box:GetScript("OnEditFocusLost")
	if lost then lost(bar.box) end
	Check(not bar.box:IsShown() and bar.more:IsShown(), "empty, losing focus: shut")
	-- A part's General page: its Unload in the menu, then "Undo unload", then back.
	for hub, part in pairs({ Visions = "Visions", Camera = "Cameras", Atmosphere = "Atmosphere", ["Quality of life"] = "Quality of Life",
		Style = "Style" }) do
		for _, icon in ipairs(ns.HubIcons(hub)) do
			local canvas = ns.settingsCanvases[icon.name]
			local key = canvas and canvas.content and canvas.content.loadPart
			if key then
				Open(icon.name)
				local its = canvas:GetParent():GetParent().pageBar
				local keptAsk, asks = ns.AskModulesReload, 0
				ns.AskModulesReload = function() asks = asks + 1 end
				local one = Has(Items(its), "Unload " .. part)
				Pick(its, "Unload " .. part)
				local out = not ns.ModuleWanted(key) and Has(Items(its), "Undo unload") and not Has(Items(its), "Unload " .. part)
				Pick(its, "Undo unload")
				ns.AskModulesReload = keptAsk
				Check(one and out and ns.ModuleWanted(key) and Has(Items(its), "Unload " .. part) and asks == 2,
					("%s: Unload %s, Undo unload, back (%d reload asks)"):format(icon.name, part, asks))
			end
		end
	end
	Open("HUD:units")
	bar.Paint()
	Check(not table.concat(Items(bar), ", "):find("Unload"), "no Unload on a page that isn't a part's General")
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
	Pick(bar, "Add to Favorites")
	Check(ns.IsFavorite(ns.FavoriteHere()), "Add to Favorites starred it")
	Check(Has(Items(bar), "Remove from Favorites"), "then the menu says Remove from Favorites")
	Check(star and star.on == true and not star.mouseOff, "a favorite: its star drawn after the page's name")
	-- (The stand-in keeps no points: the bar notes what it placed it by.)
	Check(star.placedBy == bar.pageText, "the star placed after the page's name in the path")
	Pick(bar, "Remove from Favorites")
	Check(not ns.IsFavorite(ns.FavoriteHere()), "Remove from Favorites took it off")
end

-- Profiles: a view of the Cinematic page's Settings since 2026-12-26 (one
-- page, UI/SettingsPage.lua; a tab of it from 2026-12-08), its Customize
-- panel gone (the user: "Remove it").
Check(ns.settingsCanvases.Profiles == nil, "Profiles no page of its own")
Open("Profiles")
if ns.MakeProfilesBody then ns.MakeProfilesBody() end
local views = ns.settingsTab and ns.settingsTab.views or {}
Check(views.profile and views.profile:IsShown() and not views.home:IsShown() and views.profile.head:GetText() == "Profile",
	"Profiles opens Settings' Profile view")
Check(ns.profileParts and #ns.profileParts.rows == #ns.ProfileNames(), "a row a profile there")

-- Help & Community: the Help and Community hubs one line since 2026-12-05
-- ("combine community and help"). Id kept Help; one line, none under it;
-- "Community" opens New features.
local helpList = ns.HubIcons("Help")
local L = ns.L or {}
Check(helpList[1] and helpList[1].name == "Help", "Help & Community's main page is Help: "
	.. tostring(helpList[1] and helpList[1].name))
-- (No page or group line under any hub's, so a click on one can't be hidden in a folded one.)
do
	local under = {}
	for _, hub in ipairs(ns.HubNames()) do
		for _, icon in ipairs(ns.HubIcons(hub)) do
			for _, key in ipairs({ hub .. "/" .. icon.name, hub .. "/" .. icon.band, hub .. "/" .. icon.band .. "/" .. icon.name }) do
				if ns.TestLineCategory(key) then under[#under + 1] = key end
			end
		end
	end
	Check(#under == 0, "no line under any hub's in the left list " .. table.concat(under, ", "))
end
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
	local want = ("Cinematic > %s > %s"):format(L["Help & Community"] or "Help & Community", L["New Features"] or "New Features")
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
	Check(path:find("^Cinematic > " .. (L[PATH_HUB[page]] or PATH_HUB[page])) ~= nil, page .. " opens, its path: " .. path)
end
-- (Style: one page with a line of its own since 2026-12-26 (Style/StylePage.lua); from 2026-12-09 its hub was lent to
-- the Cinematic page, under a Style tab.)
do
	Open("Style Themes")
	Check(ns.HubInPage and ns.HubInPage() == nil, "Style Themes asked for: on Style's own line")
	Check(ns.ShownOptionsPage and ns.ShownOptionsPage() ~= "CineMode",
		"the page shown isn't the Cinematic page: " .. tostring(ns.ShownOptionsPage and ns.ShownOptionsPage()))
	local canvas = ns.SettingsPageCanvas and ns.SettingsPageCanvas("Style Themes")
	Check(canvas and canvas.content and canvas.content.styleBack ~= nil, "Your themes: < Fonts, bars, shapes over it")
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
-- (No tabs since 2026-12-28: Text on You opens from its card there.)
local function TabsOn(canvas)
	local n = 0
	for _, tab in ipairs(canvas and canvas.content and canvas.content.pageTabs and canvas.content.pageTabs.frames or {}) do
		if tab:IsShown() then n = n + 1 end
	end
	return n
end
Check(TabsOn(ctCanvas) == 0, "Combat Text: no tab over it")
if client ~= "retail" then
	Open("Self Text Style")
	Check(TabsOn(ns.SettingsPageCanvas("Self Text Style")) == 0, "Text on You: no tab over it")
	local path = ns.TestHubPath("UI Manager")
	Check(path[#path] == L["Text on You"] and path[#path - 1] == L["Combat Text"], "Text on You's path: " .. table.concat(path, " > "))
end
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
Open("Wheels")
local master = ns.SettingsPageCanvas and ns.SettingsPageCanvas("Master wheel")
local qolHub = master and master:GetParent()
qolHub = qolHub and qolHub:GetParent()
if qolHub and qolHub.pageBar then
	qolHub.pageBar.Paint()
	local path = Shown(qolHub.pageBar)
	local want = ("Cinematic > %s > %s"):format(L["Quality of Life"] or "Quality of Life", L["Master Wheel"] or "Master Wheel")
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
	-- (The dots, Reset page (every tab) and Reset addon in their menu; "Reset..."
	-- from 2026-12-10 to 2026-12-26, the user: "replacing Reset... on the
	-- Cinematic page too". No Reset addon button; the search box always open,
	-- the CineMode block left of it.)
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
		Check(not cine.resetAddon:IsShown() and cineBar.more:IsShown() and not Has(items, L["Search this page"])
			and not cine.resetButton:IsShown() and Has(items, L["Reset page"]) and Has(items, resetAddon)
			and not table.concat(items, ", "):find("...", 1, true)
			and not Has(items, L["Add to Favorites"]),
			("%s: Reset addon button %s (none wanted), the dots %s, Reset page button %s (none wanted), menu: %s (Reset page, Reset addon wanted)"):format(where,
				tostring(cine.resetAddon:IsShown()), tostring(cineBar.more:IsShown()),
				tostring(cine.resetButton:IsShown()), table.concat(items, ", ")))
	end
	Header("first tab")
	Check(box:IsShown() and (rel == box or rel == box.Left) and cine.cineBlock:IsShown(),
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
	box:SetText("")
	local lost = box:GetScript("OnEditFocusLost")
	if lost then lost(box) end
	Check(box:IsShown() and cine.cineBlock:IsShown(), "clicked into and left empty: the search box stays")
	Header("after the search left")
	cine.cineBlock.SetPoint = keptPoint
	ns.ShownOptionsPage = keptShown
end

print(("pagebar %s: %d fail"):format(client, failed))
print(failed == 0 and "ALL PASS" or "FAILED")
os.exit(failed == 0 and 0 or 1)
-- luacheck: pop
