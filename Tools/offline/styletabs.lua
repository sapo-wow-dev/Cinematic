-- Every look a Style tab on its own feature's page (2026-12-11, the user: "a style per
-- page design but a master page that shows all the styles"), on the stand-in:
--   python -I Tools/offline/run.py Tools/offline/styletabs.lua [forever|retail] [nostyle] < /dev/null
-- 1. Each look's page (ns.STYLE_PAGES) made is in its feature's hub, not the Style hub, a
--    tab of its feature's icon (tabOf); the Style hub's only icon is General.
-- 2. Each opened: the tab row over it has one tab named Style, picked (Combat Text's, a
--    page of only looks, keeps its own names); an icon with several looks (Unit Frames,
--    Nameplates, Quest Vision) shows them as a second row, the look's own tab picked.
-- 3. The Style tab of a row opens the look last picked there.
-- 4. Combat Text: an icon of its own in the Interface hub's Combat group.
-- 5. Style > Pages: a card for every look made, each opening its look's page.
-- 6. All Visions (Visions Style): a tab of Style General's named All Visions (the user
--    2026-12-11: "i dont think i like it here", on Visions General's Style tab), Visions
--    General no tabs; with Style left out, Visions General's Style tab as before.
-- nostyle: Style left out (Load Style unticked): only the Visions' and Atmosphere effects'
-- looks made, their tabs there, no tab to a look not made. Exit 1 on any FAIL.
local client = arg and arg[1] or "forever"
local noStyle = arg and arg[2] == "nostyle"
local timers = {}
local function RunTimers()
	local now = timers
	timers = {}
	for _, fn in ipairs(now) do pcall(fn) end
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	if noStyle then CinematicDB = { loadStyle = false } end -- luacheck: ignore 111
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end -- luacheck: ignore 122
end)
RunTimers()
local fails, passes = 0, 0
local function Check(ok, text)
	if ok then passes = passes + 1 else fails = fails + 1 print("FAIL " .. text) end
end
if ns.MakeLazyPages then ns.MakeLazyPages("styletabs test") end
RunTimers()

local L = ns.L
-- The look's feature page, as the HUBS entries say (Options.lua).
local HOME = {
	["Unit Style"] = "HUD:units", ["Unit Cast Style"] = "HUD:units", ["Player Cast Style"] = "HUD:units",
	["Personal Style"] = "HUD:prd", ["Raid Style"] = "HUD:party", ["Action Style"] = "HUD:bars",
	["Cooldown Manager Style"] = "HUD:cdm", ["Self Text Style"] = "Combat Text Style",
	["Nameplate Quick"] = "Nameplates", ["Nameplate Style"] = "Nameplates", ["Nameplate Layout"] = "Nameplates",
	["Nameplate Auras"] = "Nameplates", ["Nameplate Marks"] = "Nameplates", ["Cast Bar Style"] = "Nameplates",
	["Name Style"] = "Nameplate Names", ["Bubble Style"] = "HUD:chat", ["Tooltip Style"] = "Mouseover groups",
	["Minimap Style"] = "HUD:minimap", ["Visions Style"] = noStyle and "Visions General" or "Style General",
	["Damage Vision Look"] = "Damage Vision",
	["Vitals Style"] = "Vitals Vision", ["Range Hint Style"] = "Range Vision", ["Quest Talk Style"] = "Quest Vision",
	["Quest Item Style"] = "Quest Vision", ["Roll Style"] = "Roll Vision", ["Emote Vision Style"] = "Emote Vision",
	["Card Styles"] = "Card Vision", ["Letterbox Style"] = "Letterbox", ["Weather Style"] = "Weather",
}
-- Icons with several looks: their row of looks, in order (Layout: Forever only).
local ROWS = {
	Nameplates = { "Nameplate Quick", "Nameplate Style", "Nameplate Layout", "Nameplate Auras", "Nameplate Marks",
		"Cast Bar Style" },
	["HUD:units"] = { "Unit Style", "Unit Cast Style", "Player Cast Style" },
	["Quest Vision"] = { "Quest Talk Style", "Quest Item Style" },
}
local ROW_OF = {}
for home, row in pairs(ROWS) do
	for _, page in ipairs(row) do ROW_OF[page] = home end
end

local function Content(page)
	local canvas = ns.PageCanvas(page)
	return canvas and canvas.content
end
-- The labels of a row of folder tabs.
local function Row(frames)
	local labels = {}
	for _, tab in ipairs(frames or {}) do
		if tab.label then labels[#labels + 1] = tab.label:GetText() end
	end
	return labels
end

-- 1. Where each look is.
local made = {}
for page in pairs(ns.STYLE_PAGES) do
	if ns.PageMade(page) then made[#made + 1] = page end
end
table.sort(made)
Check(#made > 0, "some looks are made")
for _, page in ipairs(made) do
	local hub = ns.PageHub(page)
	if page == "Visions Style" and not noStyle then
		Check(hub == "Style", page .. ": in the Style hub, Style General's tab (" .. tostring(hub) .. ")")
	else
		Check(hub ~= nil and hub ~= "Style", page .. ": not in the Style hub (" .. tostring(hub) .. ")")
	end
	local home = HOME[page]
	if page ~= "Combat Text Style" then
		Check(home ~= nil and ns.PageHub(home) == hub, page .. ": in its feature's hub (" .. tostring(home) .. ", "
			.. tostring(home and ns.PageHub(home)) .. ")")
	end
	if noStyle then
		Check(ns.KeptLookPage(page), page .. ": made with Style left out only as a kept look")
	end
end
if not noStyle then
	local icons = {}
	for _, icon in ipairs(ns.HubIcons and ns.HubIcons("Style") or {}) do icons[#icons + 1] = icon.name end
	Check(#icons == 1 and icons[1] == "Style General", "the Style hub's icons: " .. table.concat(icons, ", "))
end

-- 2. Each look opened: its tab row.
for _, page in ipairs(made) do
	ns.OpenOptions(page)
	RunTimers()
	Check(ns.PageOnScreen(page), page .. ": opens")
	local content = Content(page)
	local tabs = content and content.pageTabs
	-- (Retail: no Text on You, so Combat Text alone, no tab row, nor its All styles link.)
	local alone = ns.isRetail and page == "Combat Text Style"
	Check((tabs ~= nil) ~= alone, page .. (alone and ": no tabs (alone)" or ": has tabs"))
	if tabs then
		local styleTabs, unnamed = 0, 0
		for _, tab in ipairs(tabs.frames) do
			if tab.label and tab.label:GetText() == L["Style"] then styleTabs = styleTabs + 1 end
			if not (tab.label and tab.label:GetText()) then unnamed = unnamed + 1 end
		end
		-- (Only tabs in frames: the first row's line once sat among them, read as a "nil" tab by
		-- Dev/PlateMatchTest's quickpage. It's tabs.extra.)
		Check(unnamed == 0, page .. ": every frame in its tab list a named tab (" .. unnamed .. " not)")
		if page == "Visions Style" and not noStyle then
			local labels = Row(tabs.frames)
			Check(styleTabs == 0 and table.concat(labels, ", ")
				== table.concat({ L["General"], L["Pages"], L["Themes"], L["All Visions"] }, ", "),
				page .. ": Style General's tabs, All Visions last, no Style tab (" .. table.concat(labels, ", ") .. ")")
		elseif page == "Combat Text Style" or page == "Self Text Style" then
			Check(styleTabs == 0, page .. ": its own tab names, no Style tab (" .. styleTabs .. ")")
		else
			Check(styleTabs == 1, page .. ": one Style tab (" .. styleTabs .. ")")
		end
		local home = ROW_OF[page]
		if home then
			local labels = Row(content.lookTabs)
			local want = 0
			for _, each in ipairs(ROWS[home]) do
				if ns.PageMade(each) then want = want + 1 end
			end
			Check(content.lookTabs ~= nil and #labels == want, page .. ": its row of looks (" .. table.concat(labels, ", ")
				.. ", want " .. want .. ")")
			Check(tabs.height ~= nil and tabs.panel ~= nil, page .. ": both rows kept over the page's off card")
			-- (The first row folder tabs on every page, Nameplates' too: its Show, Icons and
			-- Style were pills, the user 2026-12-11 "i dont like that the tab on this page is
			-- different". A folder tab has its top line (tab.top), a pill none.)
			local inLooks, pills = {}, {}
			for _, tab in ipairs(content.lookTabs or {}) do inLooks[tab] = true end
			for _, tab in ipairs(tabs.frames or {}) do
				if not inLooks[tab] and not tab.top then pills[#pills + 1] = tab.label and tab.label:GetText() or "?" end
			end
			Check(#pills == 0, page .. ": first row folder tabs (pills: " .. table.concat(pills, ", ") .. ")")
			-- (No solid backing under the page or its panel: Nameplate Style's two (mockSolid) went,
			-- the user 2026-12-11 "why does this page have a background?" ... "remove both".)
			local canvas = content:GetParent() and content:GetParent():GetParent()
			Check(not (canvas and canvas.mockSolid) and not (tabs.panel and tabs.panel.mockSolid),
				page .. ": no solid backing under the page")
		else
			Check(content.lookTabs == nil, page .. ": no row of looks")
		end
	end
end

-- 3. A row's Style tab opens the look last picked there (Nameplates: Auras, then from Show).
if not noStyle and ns.PageMade("Nameplate Auras") and ns.PageMade("Nameplates") then
	ns.OpenOptions("Nameplate Auras")
	RunTimers()
	ns.OpenOptions("Nameplates")
	RunTimers()
	local content = Content("Nameplates")
	local styleTab
	for _, tab in ipairs(content and content.pageTabs and content.pageTabs.frames or {}) do
		if tab.label and tab.label:GetText() == L["Style"] then styleTab = tab end
	end
	Check(styleTab ~= nil, "Nameplates' Show page: a Style tab")
	if styleTab and styleTab:GetScript("OnClick") then
		styleTab:GetScript("OnClick")(styleTab, "LeftButton")
		RunTimers()
		local up = {}
		for look in pairs(ns.STYLE_PAGES) do if ns.PageOnScreen(look) then up[#up + 1] = look end end
		local db = ns.GetDB()
		Check(ns.PageOnScreen("Nameplate Auras"), ("Nameplates' Style tab opens Auras, the look last picked (saved %s, up: %s)")
			:format(tostring(db.hubLastTab and db.hubLastTab.Nameplates), table.concat(up, ", ")))
	end
end

-- 3b. Each look's "All styles" link: there with Style, none without; it opens Style > Pages.
for _, page in ipairs(made) do
	local content = Content(page)
	local link = content and content.allStylesLink
	if noStyle then
		Check(link == nil, page .. ": no All styles link, Style left out")
	elseif page == "Visions Style" then
		Check(link == nil, page .. ": no All styles link (in the Style hub, Pages a tab beside it)")
	elseif page == "Roll Style" then
		Check(link == nil, page .. ": no All styles link (the user, 2026-12-21)")
	else
		local alone = ns.isRetail and page == "Combat Text Style"
		Check((link ~= nil) ~= alone, page .. (alone and ": no All styles link (no tab row)" or ": an All styles link"))
	end
end
if not noStyle and made[1] then
	local link = Content(made[1]) and Content(made[1]).allStylesLink
	if link then
		ns.OpenOptions(made[1])
		RunTimers()
		link:GetScript("OnClick")(link, "LeftButton")
		RunTimers()
		Check(ns.PageOnScreen("Style Pages"), made[1] .. "'s All styles opens Style > Pages")
	end
end

-- 4. Combat Text's icon.
if not noStyle and ns.PageMade("Combat Text Style") then
	local found
	for _, icon in ipairs(ns.HubIcons and ns.HubIcons("UI Manager") or {}) do
		if icon.name == "Combat Text Style" then found = icon end
	end
	Check(found ~= nil and (found.band == "Combat" or found.group == "Combat"),
		"Combat Text: an icon in the Interface hub's Combat group (" .. tostring(found and (found.band or found.group)) .. ")")
end

-- 5. Style > Pages: every look as a card.
if not noStyle then
	ns.OpenOptions("Style Pages")
	RunTimers()
	local cards = ns.stylePagesCards
	Check(cards ~= nil, "Style > Pages: the gallery is made")
	local opens = {}
	for _, card in ipairs(cards and cards.cards or {}) do opens[card.entry.open] = card end
	local SKIP = { ["Nameplate Quick"] = true, ["Nameplate Layout"] = true, ["Nameplate Auras"] = true,
		["Nameplate Marks"] = true } -- (Nameplates' other tabs: the Nameplates card opens its row)
	for _, page in ipairs(made) do
		if not SKIP[page] then Check(opens[page] ~= nil, "Style > Pages: a card for " .. page) end
	end
	for open, card in pairs(opens) do
		Check(ns.STYLE_PAGES[open] == true, "Style > Pages: " .. open .. "'s card opens a look")
		card:GetScript("OnClick")(card, "LeftButton")
		RunTimers()
		Check(ns.PageOnScreen(open), "Style > Pages: " .. open .. "'s card opens it")
	end
end

-- 6. Where All Visions is: Visions General's tabs (none with Style), Style General's.
if ns.PageMade("Visions Style") then
	ns.OpenOptions("Visions General")
	RunTimers()
	local general = Content("Visions General")
	local toAll
	for _, tab in ipairs(general and general.pageTabs and general.pageTabs.frames or {}) do
		if tab.switchPage == "Visions Style" then toAll = tab end
	end
	if noStyle then
		Check(toAll ~= nil, "Style left out: Visions General keeps its Style tab to All Visions")
	else
		Check(general ~= nil and general.pageTabs == nil, "Visions General: no tabs, All Visions not here")
		ns.OpenOptions("Style General")
		RunTimers()
		local styleGeneral = Content("Style General")
		local tab
		for _, each in ipairs(styleGeneral and styleGeneral.pageTabs and styleGeneral.pageTabs.frames or {}) do
			if each.switchPage == "Visions Style" then tab = each end
		end
		Check(tab ~= nil and tab.label and tab.label:GetText() == L["All Visions"],
			"Style General: an All Visions tab (" .. tostring(tab and tab.label and tab.label:GetText()) .. ")")
		if tab and tab:GetScript("OnClick") then
			tab:GetScript("OnClick")(tab, "LeftButton")
			RunTimers()
			Check(ns.PageOnScreen("Visions Style"), "Style General's All Visions tab opens it")
		end
	end
end

print(("%s%s: %d passed, %d failed"):format(client, noStyle and " nostyle" or "", passes, fails))
-- (The all-passed end Tools/prerelease.py reads: this test prints only its FAILs.)
if fails == 0 then print("ALL PASS") end
os.exit(fails > 0 and 1 or 0)
