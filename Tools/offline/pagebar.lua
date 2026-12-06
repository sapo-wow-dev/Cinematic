-- The settings pages' top line (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/pagebar.lua <forever|retail>
-- 2026-12-05, the user: "build it" (the Design mock's Clean board): no hub
-- icon row; a hub's top line has its path (Cinematic > Interface v > ...,
-- the hub's step a list of its pages), a search icon (the box in its place
-- while open) and "..." (Add to / Remove from Favorites, Reset page...).
-- Pages in no hub: the search icon and "..." at the top right. The old Reset
-- page button and the off star never drawn. Says PASS or FAIL per check;
-- exit 1 on any FAIL.
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client)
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
for _, hub in ipairs({ "UI Manager", "Visions", "Style", "Camera", "Quality of life", "Wheels" }) do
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
		note = item.page
	end
	for _, item in ipairs(flat) do
		pages = pages + 1
		if item.here then here = item.page end
	end
	Check(pages == #ns.HubIcons("UI Manager") + 1 and bands >= 3,
		("the hub's list: %d pages (%d icons and its note), %d bands"):format(pages, #ns.HubIcons("UI Manager"), bands))
	Check(top <= 8, ("short: %d lines at the top (was every page and band)"):format(top))
	Check(here == "Nameplates", "the page shown marked in it: " .. tostring(here))
	Check(hereBand and hereBand ~= "NOT MARKED", "its band marked too: " .. tostring(hereBand))
	Check(note == "Advanced Frames", "its note last, opening Advanced Frames: " .. tostring(note))
	-- Picking another from the list: the path follows.
	for _, item in ipairs(flat) do
		if item.page == "HUD:units" then item[2]() end
	end
	bar.Paint()
	Check(Shown(bar):find("^Cinematic > Interface > Combat > ") ~= nil, "Unit Frames picked from it: " .. Shown(bar))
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
	local reset = Has(items, "Reset page...")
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

-- A page in no hub (Profiles): a short path, the icon and "..." at its top right, no Reset page button.
Open("Profiles")
local prof = ns.settingsCanvases and ns.settingsCanvases.Profiles
local plain = prof and prof.pageBar
Check(plain ~= nil, "Profiles has the search icon and page menu")
if plain then
	Check(not prof.resetButton:IsShown(), "its old Reset page button never shown")
	-- (A short path since 2026-12-05, its title line taken into it: in game,
	-- Dev/FavStarsTest.lua; the stand-in keeps no points to move.)
	plain.Paint()
	Check(Shown(plain) == "Cinematic > Profiles", "a short path on a page in no hub: " .. Shown(plain))
	Check(plain.find:IsShown() and not plain.box:IsShown(), "its search: the icon, the box put away")
end

-- Keybinds: a tab of the Cinematic page's Settings since 2026-12-05 ("keybinds
-- could go in a tab after general?"), its old tabs headings with a switch each.
Check(ns.settingsCanvases.Keybinds == nil, "Keybinds no page of its own")
Open("Keybinds")
if ns.MakeKeybindsBody then ns.MakeKeybindsBody() end
local sections = ns.keybindSections or {}
Check(#sections >= 3, ("its sections made: %d"):format(#sections))
local heads, switches = 0, 0
for _, section in ipairs(sections) do
	if section.head and section.head.text and section.head.text:GetText() == section.tab then heads = heads + 1 end
	if section.head and section.head.switch then switches = switches + 1 end
end
Check(heads == #sections and heads > 0, ("each under its heading: %d of %d"):format(heads, #sections))
Check(switches == #sections, ("each heading with its switch: %d of %d"):format(switches, #sections))
print(("pagebar %s: %d fail"):format(client, failed))
print(failed == 0 and "ALL PASS" or "FAILED")
os.exit(failed == 0 and 0 or 1)
-- luacheck: pop
