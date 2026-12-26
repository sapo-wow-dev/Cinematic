-- /cine debug favorites: the Favorites feature (UI/Favorites.lua) in game,
-- one run. It sets itself up (your favorites put aside, one of its own; the
-- kit keeps CineMode off; normal mode, the gamepad UI off). No left-list
-- line for Favorites since 2026-12-05: a tab on the Cinematic page (shown
-- while you have a favorite) and a list in each page's "..." menu. Its plain
-- page: Audio (Profiles till 2026-12-08, a tab of the Cinematic page's
-- Settings since, never a favorite: ns.FavoriteHere).
--
-- A kit test (Dev/TestKit.lua), into CinematicDB.favoritesTestLog, a
-- screenshot a step. Steps:
--   1 star      no favorites: the Cinematic page has no Favorites tab, no
--               left line, no list in a page menu; Audio's star off (PASS/FAIL)
--   2 add       its star clicked: Audio in your favorites, the star on; its
--               "..." menu lists Audio, Edit favorites...; the Cinematic
--               page's Favorites tab shown, no left line, blocked +0 (PASS/FAIL)
--   3 deep      Style General opened, its inner row's Visions tab clicked,
--               starred: the favorite keeps that tab (PASS/FAIL); Interface
--               clicked: the star off, another place (PASS/FAIL); Audio
--               opened, then the favorite: Style General back at Visions (PASS/FAIL)
--   4 rename    Style General's favorite renamed "Test Visions" in its rename
--               popup (typed, Enter) (PASS/FAIL)
--   5 tab       the page menu lists both, then Edit favorites...; that picked:
--               the Cinematic page's Favorites tab, a tile a row, the new name,
--               nothing stacked, no left line, no popup, blocked +0 (PASS/FAIL)
--   6 pick      the menu's second favorite picked: that place (PASS/FAIL)
--   7 open      each tile clicked: its page at its tabs, the star on,
--               blocked +0 (PASS/FAIL)
--   8 menu      Audio's tile (the first) right-clicked: its menu (Open,
--               Rename, Change icon, Move right, Remove) opens (PASS/FAIL); its
--               Move right: the tiles swap at once, one a spot (PASS/FAIL); its
--               Move left: first again, one a spot, nothing opened
--               (PASS/FAIL); Change icon: the picker opens
--               (PASS/FAIL); an icon picked: on its tile (PASS/FAIL); Default
--               icon: the page's back (PASS/FAIL); its Remove: the tile gone at
--               once, no popup (PASS/FAIL)
--   9 last      the last favorite's Remove: none left, the tab kept while
--               open (PASS/FAIL); the first tab opened: the Favorites tab
--               gone (PASS/FAIL); Audio's menu: no list, no left line,
--               blocked +0 (PASS/FAIL)
--   10 cinepage the top right's dots (2026-12-26): on the Cinematic page,
--               where the other pages have them, the search box and CineMode
--               block left of them, no overlaps, on the first tab and the
--               Settings tab, clear of its scroll bar; clicked: Reset page
--               and Reset addon, Reset addon picked asks its popup (held
--               back, nothing reset). On Atmosphere: hovered, their menu
--               open, Search this page opens the box (PASS/FAIL)
-- Steps 2 on build on the ones before: run them in order. Your own favorites
-- put back at the end (the kit's putBack, a /reload too). Dev copy only.
local _, ns = ...

local HOOK, CHAT = "blocked (no event)", "blocked (chat line only)"

local function Shot(r, what)
	local ok = pcall(function() Screenshot() end)
	r:Log(("screenshot %s: WoWScrnShot_%s%s"):format(what, date("%m%d%y_%H%M%S"), ok and "" or " (failed)"))
end
local function Blocked() return (ns.DevErrorCount(HOOK)) + (ns.DevErrorCount(CHAT)) end
local function PanelShown()
	local panel = _G.SettingsPanel
	return panel and panel:IsShown() and true or false
end
-- (Not with Forever's gamepad UI on: HideUIPanel from our code there takes
-- the game's controller keys off, and its action bar's
-- SetPreferredGamepadInteractTarget is then forbidden, q135f 2026-12-05.
-- You close the settings instead when a step needs them shut.)
local function PadUI() return _G.SmartNavigation ~= nil and ns.IsGamePadOn and ns.IsGamePadOn() end
local function Close()
	if PadUI() then return end
	if PanelShown() and HideUIPanel and not InCombatLockdown() then pcall(HideUIPanel, _G.SettingsPanel) end
end
local function Favs()
	local names = {}
	for _, place in ipairs(ns.Favorites()) do names[#names + 1] = ns.FavoriteName(place) end
	return table.concat(names, ", ")
end
-- Same place: page and each row's tab.
local function Same(a, b)
	if not (a and b) or a.page ~= b.page or #a.tabs ~= #b.tabs then return false end
	for i, tab in ipairs(a.tabs) do
		if tab.key ~= b.tabs[i].key or tab.index ~= b.tabs[i].index then return false end
	end
	return true
end
local function Where(place)
	if not place then return "nowhere" end
	local tabs = {}
	for _, tab in ipairs(place.tabs) do tabs[#tabs + 1] = ("%s=%s"):format(tostring(tab.label), tostring(tab.index)) end
	return ("%s [%s]"):format(place.page, table.concat(tabs, ", "))
end
local function OnText(star) return star and (star.on and "on" or "off") or "NONE" end
-- A popup shown now (any: Favorites asks for nothing but a rename), by its
-- name. (With the gamepad UI on, our popups are Cinematic's own window:
-- ns.ShowPopup, c30ec852.)
local function PopupShown()
	local pad = _G.CinematicPadPopup
	if pad and pad:IsShown() then return tostring(pad.which) end
	for n = 1, (_G.STATICPOPUP_NUMDIALOGS or 4) do
		local dialog = _G["StaticPopup" .. n]
		if dialog and dialog:IsShown() then return tostring(dialog.which) end
	end
end
-- The tiles shown now, by name.
local function TileNames()
	local out = {}
	for _, tile in ipairs(ns.FavoriteTiles()) do
		if tile:IsVisible() then out[#out + 1] = tile.name:GetText() end
	end
	return out
end
-- A Favorites line under Cinematic in the left list (none wanted since
-- 2026-12-05: Favorites is a tab of the Cinematic page).
local function LeftLine()
	local root = ns.settingsCategory
	for _, c in ipairs(root and root.GetSubcategories and root:GetSubcategories() or {}) do
		local name = c.GetName and c:GetName() or c.name
		if name == ns.L["Favorites"] then return true end
	end
	return false
end
-- Favorites on the Cinematic page (no tab row since 2026-12-25): "shown" while its tiles are up, else the Overview's
-- line for them; the second value: is that line there.
local function TabText()
	local main = ns.settingsCanvases and ns.settingsCanvases.CineMode
	if not main then return "not made", false end
	local body = main.hubLists and main.hubLists[1]
	local line = body and body.overviewFavorites:IsShown() or false
	local page = ns.FavoritesPage and ns.FavoritesPage()
	return page and page:IsVisible() and "shown" or line and "a line on the Overview" or "hidden", line
end
-- A page opened from our code, then a second on.
local function Pick(r, page)
	pcall(ns.OpenOptions, page)
	r:Sleep(1)
end
-- The page shown's "..." menu: its Favorites submenu (an entry with .sub), or nil.
local function MenuFavorites()
	local key = ns.ShownOptionsPage and ns.ShownOptionsPage()
	local canvas = key and ns.settingsCanvases and ns.settingsCanvases[key]
	local bar = canvas and canvas.pageBar
	if not bar then
		-- (a hub's page: its bar is the hub frame's, two up)
		local up = canvas and canvas:GetParent()
		up = up and up:GetParent()
		bar = up and up.pageBar
	end
	if not bar then return nil, "no page menu found on " .. tostring(key) end
	for _, item in ipairs(bar.MenuItems()) do
		if item.sub then return item end
	end
	return nil, "no Favorites submenu"
end
-- The Cinematic page's header drawn over itself: each pair of its parts shown
-- (version, CineMode block, Theme, Reset addon, search icon or box, "...")
-- whose boxes cross by more than 2 px both ways. The box's left art
-- (box.Left) counted. (The CineMode block in the profile's place since
-- 2026-12-06, the user: "cinemode is on in the top row", no profile.)
local function HeaderOverlaps(cine, bar)
	local parts = { { "version", cine.versionLabel }, { "CineMode block", cine.cineBlock },
		{ "Theme", cine.content and cine.content.themeLink },
		{ "Reset addon", cine.resetAddon }, { "dots", bar.more },
		{ "search box", bar.box } }
	local boxes = {}
	for _, part in ipairs(parts) do
		local object = part[2]
		if object and object:IsVisible() and object:GetLeft() then
			local left = object:GetLeft()
			if object == bar.box and object.Left and object.Left:GetLeft() then left = math.min(left, object.Left:GetLeft()) end
			boxes[#boxes + 1] = { part[1], left, object:GetRight(), object:GetTop(), object:GetBottom() }
		end
	end
	local found = {}
	for i = 1, #boxes do
		for j = i + 1, #boxes do
			local a, b = boxes[i], boxes[j]
			local wide = math.min(a[3], b[3]) - math.max(a[2], b[2])
			local tall = math.min(a[4], b[4]) - math.max(a[5], b[5])
			if wide > 2 and tall > 2 then
				found[#found + 1] = ("%s over %s (%.0f x %.0f px)"):format(a[1], b[1], wide, tall)
			end
		end
	end
	return found
end
local function SubNames(item)
	local out = {}
	for _, each in ipairs(item and item.sub or {}) do out[#out + 1] = each[1] end
	return table.concat(out, ", ")
end
-- The star shown now, and whether it sits where its page's top line puts it
-- (menu.MakePageBar, 2026-12-05): left of the search icon (the box's drawn
-- border while the box is open), or after the page's name in a hub's path.
local function Star(r)
	local star = ns.FavoriteStarShown()
	if not star then return nil, "no star shown" end
	local by0 = star.placedBy
	if by0 and by0.IsObjectType and by0:IsObjectType("FontString") then
		local gap = (star:GetLeft() or 0) - (by0:GetLeft() + by0:GetStringWidth())
		r:Log(("star %.1f px after the page's name in the path"):format(gap))
		return star, gap >= 2 and gap <= 8 and "after the page's name" or ("NOT after the page's name (%.1f px)"):format(gap)
	end
	-- (from the search icon or the box's drawn border: 4 to 8 px apart, centers level)
	local edge = by0 or star.edge or star.box
	local right, bl = star:GetRight(), edge and edge:GetLeft()
	local _, sy = star:GetCenter()
	local by
	if edge then by = select(2, edge:GetCenter()) end
	local gap, drop = right and bl and bl - right, sy and by and math.abs(sy - by)
	r:Log(("star %.0f px, %s px left of the box's border, centers %s px apart"):format(star:GetWidth() or 0,
		gap and ("%.1f"):format(gap) or "?", drop and ("%.1f"):format(drop) or "?"))
	local beside = gap and gap >= 4 and gap <= 8 and drop and drop <= 1.5
	return star, beside and "left of its search box"
		or ("NOT beside its box (star right %s, border left %s)"):format(tostring(right), tostring(bl))
end
-- A row of tabs shown now with a tab named label: the row and that tab's index.
local function RowWith(label)
	for _, row in ipairs(ns.tabRows or {}) do
		local lit = row.tabs[row.tabs.picked or 0]
		if lit and lit:IsVisible() then
			for i, each in ipairs(row.labels) do if each == label then return row, i end end
		end
	end
end
-- The tile showing a favorite of page, shown now.
local function TileOf(name)
	for _, each in ipairs(ns.FavoriteTiles()) do
		if each:IsVisible() and each.page == name then return each end
	end
end
local function Order() return table.concat(TileNames(), " | ") end
-- Two tiles shown on one spot (qb2ea 2026-12-05: one drawn over another after
-- Move right), as "A on B", or nil. (Every tile frame shown, not only ours by
-- index: a stray one counts too.)
local function Stacked()
	local shown = {}
	for _, tile in ipairs(ns.FavoriteTiles()) do
		if tile:IsVisible() and tile:GetTop() then shown[#shown + 1] = tile end
	end
	for i = 1, #shown do
		for j = i + 1, #shown do
			local a, b = shown[i], shown[j]
			if math.abs(a:GetTop() - b:GetTop()) < 2 and math.abs((a:GetLeft() or 0) - (b:GetLeft() or 0)) < 2 then
				return ("%s on %s"):format(a.name:GetText() or "?", b.name:GetText() or "?")
			end
		end
	end
end

local perRow -- (tiles a row as the Favorites page showed, step 5: later paints keep it)

-- (What every step needs: the dev error box and the settings.)
local function Missing(r)
	if not (ns.DevErrorCount and ns.SetFavorite and ns.FavoriteStarShown and ns.settingsCategory) then
		r:Fail("the dev error box or the settings aren't there")
		return true
	end
	if InCombatLockdown() then
		r:Skip("in a fight: run it out of one")
		return true
	end
end

-- Audio's icon: Change icon opens the picker under its tile; an icon set
-- (as a pick in it does); Default icon puts its page's back.
local PICKED = 134400 -- (the question mark icon's file)
local function Icons(r)
	local L = ns.L
	local tile = TileOf("Audio")
	local place = tile and tile.place
	local before = tile and tile.icon:GetTexture()
	local change
	for _, item in ipairs(place and ns.FavoriteMenuItems(place) or {}) do
		if item[1] == L["Change icon"] then change = item[2] end
	end
	if change then change(tile) end
	r:Sleep(1)
	Shot(r, "7 picker")
	local picker = ns.FavoriteIconPicker()
	r:Verdict(change and picker and picker:IsShown() and before ~= nil,
		("Change icon: picker %s, the tile's icon %s before"):format(picker and picker:IsShown() and "open" or "NOT OPEN",
			tostring(before)))
	if not place then return end
	r:Sleep(1)
	ns.FavoriteSetIcon(place, PICKED)
	if picker then picker:Hide() end
	r:Sleep(1)
	Shot(r, "7 icon")
	local now = TileOf("Audio")
	local got = now and now.icon:GetTexture()
	r:Verdict(place.icon == PICKED and got == PICKED, ("an icon picked: saved %s, tile shows %s (%d wanted)"):format(
		tostring(place.icon), tostring(got), PICKED))
	local default
	for _, item in ipairs(ns.FavoriteMenuItems(place)) do
		if item[1] == L["Default icon"] then default = item[2] end
	end
	-- (a second after the shot, which takes the frame's end state)
	r:Sleep(1)
	if default then default() end
	r:Sleep(1)
	local back = TileOf("Audio")
	local again = back and back.icon:GetTexture()
	local still = false
	for _, item in ipairs(ns.FavoriteMenuItems(place)) do
		if item[1] == L["Default icon"] then still = true end
	end
	r:Verdict(default and place.icon == nil and again == before and not still,
		("Default icon: tile shows %s (%s wanted), Default icon %s"):format(tostring(again), tostring(before),
			still and "STILL OFFERED" or "gone from the menu"))
end

ns.TestKit.Define({
	name = "favorites",
	key = "favoritesTest",
	title = "Favorites test",
	about = "Favorites, no reload: stars, a deep favorite renamed, the Cinematic page's Favorites tab (only with a favorite) and its tiles, the page menu's Favorites list, a tile's menu",
	needs = "Out of a fight",
	-- (Normal mode, the way most play, 2026-12-05: the user, "did we check
	-- normal mode?". Nothing here touches the game's left list any more.)
	gamepad = false,
	files = { "UI/Favorites.lua", "Options.lua" },
	context = function()
		return ("gamepad UI %s, your favorites (put aside for the run): %s"):format(
			_G.SmartNavigation and "there" or "not there", ns.Favorites and Favs() or "?")
	end,
	setup = function(r)
		local saved = {}
		for _, place in ipairs(ns.Favorites and ns.Favorites() or {}) do saved[#saved + 1] = place end
		r:Keep("favorites", saved)
		CinematicDB.favorites = {}
		if ns.FavoritesTabSync then ns.FavoritesTabSync() end
		Close()
		r:Sleep(0.5)
	end,
	putBack = function(extra)
		local saved = extra.favorites
		if saved == nil then return "nothing to put back" end
		CinematicDB.favorites = type(saved) == "table" and saved or {}
		if ns.FavoriteStarsPaint then ns.FavoriteStarsPaint() end
		if ns.FavoritesTabSync then ns.FavoritesTabSync() end
		return "your favorites put back: " .. (ns.Favorites and Favs() or "?")
	end,
	steps = {
		{ key = "star", title = "Audio's star, no favorites: no Favorites tab or list", run = function(r)
			if Missing(r) then return end
			local blocked0 = Blocked()
			-- (the Cinematic page first: its Favorites tab with none)
			Pick(r, "CineMode")
			Shot(r, "1 cinematic")
			local tabText, tabShown = TabText()
			Pick(r, "Audio")
			Shot(r, "1")
			-- (Audio's "..." menu: the Cinematic page has none of its own)
			local menuItem, why = MenuFavorites()
			r:Verdict(not tabShown and not LeftLine() and not menuItem and why == "no Favorites submenu",
				("no favorites: Favorites tab %s (hidden wanted), left list line %s (none wanted), Audio's page menu: %s (no Favorites submenu wanted)"):format(
					tabText, LeftLine() and "THERE" or "none", menuItem and "HAS a Favorites list" or why))
			local star, where = Star(r)
			r:Log(("star art %s"):format(tostring(ns.FavoriteStarArt())))
			-- (since 2026-12-05's top line a plain page's star sits after its name in the path)
			r:Verdict(star and (where == "left of its search box" or where == "after the page's name") and star.on == false
				and Blocked() == blocked0,
				("star %s, %s, %s (off wanted), blocked +%d"):format(star and "shown" or "NONE", where, OnText(star),
					Blocked() - blocked0))
			-- (the click a second after the shot: a shot takes the frame's end state)
			r:Sleep(1)
		end },
		{ key = "add", title = "Audio starred", run = function(r)
			if Missing(r) then return end
			if not PanelShown() then
				pcall(ns.OpenOptions, "Audio")
				r:Sleep(1)
			end
			local star = ns.FavoriteStarShown()
			if star then star:Click() end
			r:Sleep(1)
			Shot(r, "2")
			local list = ns.Favorites()
			r:Verdict(star and star.on and #list == 1 and list[1].page == "Audio" and not PopupShown(),
				("clicked: favorites %q, star %s, popup %s"):format(Favs(), OnText(star), PopupShown() or "none"))
			-- The first favorite: the page menu lists it at once (Audio's own
			-- "..."), and the Cinematic page has its Favorites tab; still no line.
			local blocked0 = Blocked()
			local menuItem, why = MenuFavorites()
			r:Verdict(menuItem and SubNames(menuItem) == ns.FavoriteName(list[1]) .. ", " .. ns.L["Edit favorites..."],
				("Audio's page menu: %s (Audio, Edit favorites... wanted)"):format(menuItem and SubNames(menuItem) or why))
			Pick(r, "CineMode")
			Shot(r, "2 tab")
			local tabText, tabShown = TabText()
			r:Verdict(tabShown and not LeftLine() and Blocked() == blocked0,
				("first favorite, the Cinematic page: Favorites tab %s (shown wanted), left list line %s (none wanted), blocked +%d"):format(
					tabText, LeftLine() and "THERE" or "none", Blocked() - blocked0))
			r:Sleep(1)
		end },
		-- (A place two rows of tabs deep: Style General's inner row at Visions.)
		{ key = "deep", title = "Style General at its Visions tab", run = function(r)
			if Missing(r) then return end
			pcall(ns.OpenOptions, "Style General")
			r:Sleep(1)
			local row, visions = RowWith(ns.L["Visions"])
			local _, interface = RowWith(ns.L["Interface"])
			if not row then
				local shown = {}
				for _, each in ipairs(ns.tabRows or {}) do
					local lit = each.tabs[each.tabs.picked or 0]
					if lit and lit:IsVisible() then shown[#shown + 1] = table.concat(each.labels, "/") end
				end
				return r:Fail("no row with a Visions tab shown; rows shown: " .. table.concat(shown, " | "))
			end
			pcall(row.click, visions)
			r:Sleep(1)
			local star = Star(r)
			if star then star:Click() end
			r:Sleep(0.5)
			Shot(r, "3")
			local list = ns.Favorites()
			local saved = list[#list]
			local deep = saved and saved.page ~= "Audio" and #saved.tabs >= 2
				and saved.tabs[#saved.tabs].label == ns.L["Visions"]
			r:Verdict(deep and not PopupShown(), ("starred: %s (2 rows or more, the last at Visions), popup %s"):format(
				Where(saved), PopupShown() or "none"))
			pcall(row.click, interface)
			r:Sleep(1)
			local now = ns.FavoriteStarShown()
			r:Verdict(now and now.on == false, ("Interface clicked: at %s, star %s (off wanted: another place)"):format(
				Where(ns.FavoriteHere()), OnText(now)))
			pcall(ns.OpenOptions, "Audio")
			r:Sleep(1)
			if saved then ns.OpenFavorite(saved) end
			r:Sleep(1.5)
			Shot(r, "3 opened")
			local here = ns.FavoriteHere()
			local back = ns.FavoriteStarShown()
			r:Verdict(Same(here, saved) and back and back.on,
				("Audio, then the favorite opened: at %s (%s wanted), star %s"):format(Where(here),
					Where(saved), OnText(back)))
			r:Sleep(0.5)
		end },
		-- (The deep favorite renamed in its own popup: the text typed, Enter pressed.)
		{ key = "rename", title = "a favorite renamed", run = function(r)
			if Missing(r) then return end
			local deep = ns.Favorites()[2]
			if not deep then return r:Skip("no second favorite: steps 2 and 3 make it") end
			local which = ns.FavoriteRenamePopup()
			-- (the popup it shows: the game's, or with the gamepad UI on Cinematic's own)
			local popup = ns.FavoriteRenameAsk(deep)
			if type(popup) ~= "table" then popup = StaticPopup_FindVisible and StaticPopup_FindVisible(which) end
			local box = popup and (popup.editBox or popup.EditBox or (popup.GetEditBox and popup:GetEditBox()))
			local had = box and box:GetText()
			r:Sleep(1)
			Shot(r, "4")
			if box then
				box:SetText("Test Visions")
				local enter = box:GetScript("OnEnterPressed")
				if enter then pcall(enter, box) end
			end
			local closed = not PopupShown()
			r:Verdict(box and had == deep.label and ns.FavoriteName(deep) == "Test Visions" and closed,
				("renamed in its popup: box had %q, name now %q (Test Visions wanted), popups %s"):format(
					tostring(had), ns.FavoriteName(deep), closed and "none left" or PopupShown()))
			r:Sleep(1)
		end },
		-- The Favorites tab, opened as the page menu's Edit favorites... does
		-- (ns.OpenOptions("Favorites")): the Cinematic page at its tab.
		{ key = "tab", title = "the Favorites tab, from the page menu", run = function(r)
			if Missing(r) then return end
			local blocked0 = Blocked()
			Pick(r, "Audio")
			local menuItem, why = MenuFavorites()
			local edit = menuItem and menuItem.sub[#menuItem.sub]
			r:Verdict(menuItem and SubNames(menuItem) == table.concat({ ns.FavoriteName(ns.Favorites()[1]), "Test Visions",
				ns.L["Edit favorites..."] }, ", "),
				("Audio's page menu: %s (Audio, Test Visions, Edit favorites... wanted)"):format(
					menuItem and SubNames(menuItem) or why))
			if edit then edit[2]() end
			r:Sleep(1)
			Shot(r, "5")
			local page = ns.FavoritesPage()
			-- (one column: a tile a row, the user's call 2026-11-21)
			perRow = ns.FavoriteTilesPerRow()
			r:Verdict(perRow == 1, ("tiles a row: %d (1 wanted: one column)"):format(perRow))
			local names = TileNames()
			local saved = ns.Favorites()
			local tabText = TabText()
			-- (the Cinematic page's key is "CineMode": its canvas is search page 1)
			r:Verdict(page and page:IsVisible() and tabText == "shown" and ns.ShownOptionsPage() == "CineMode"
				and #names == 2 and saved[1] and names[1] == ns.FavoriteName(saved[1]) and names[2] == "Test Visions"
				and not Stacked() and not LeftLine() and not PopupShown() and Blocked() == blocked0,
				("Edit favorites...: the Cinematic page %s, its Favorites tab %s, tiles %q, %s, left list line %s, popup %s, blocked +%d"):format(
					ns.ShownOptionsPage() == "CineMode" and "shown" or ("NOT SHOWN (" .. tostring(ns.ShownOptionsPage()) .. ")"),
					tabText, table.concat(names, " | "), Stacked() or "none on another", LeftLine() and "THERE" or "none",
					PopupShown() or "none", Blocked() - blocked0))
		end },
		-- (A favorite picked in a page menu's Favorites list: opened there.)
		{ key = "pick", title = "a favorite picked in the page menu", run = function(r)
			if Missing(r) then return end
			Pick(r, "Audio")
			local menuItem, why = MenuFavorites()
			local want = ns.Favorites()[2]
			local entry = menuItem and menuItem.sub[2]
			if not (entry and want) then return r:Fail("no second entry in the menu: " .. (menuItem and SubNames(menuItem) or why)) end
			local b0 = Blocked()
			entry[2]()
			r:Sleep(1.5)
			Shot(r, "6 picked")
			local here = ns.FavoriteHere()
			r:Verdict(Same(here, want) and Blocked() == b0, ("%q picked: at %s (%s wanted), blocked +%d"):format(entry[1],
				Where(here), Where(want), Blocked() - b0))
		end },
		{ key = "open", title = "each tile clicked", run = function(r)
			if Missing(r) then return end
			local saved = ns.Favorites()
			if #saved == 0 then return r:Skip("no favorites: steps 2 and 3 make them") end
			r:Sleep(0.5)
			for i, want in ipairs(saved) do
				pcall(ns.OpenOptions, "Favorites")
				r:Sleep(1)
				local tile
				for _, each in ipairs(ns.FavoriteTiles()) do
					if each:IsVisible() and each.place == want then tile = each end
				end
				local b6 = Blocked()
				if tile then tile:Click("LeftButton") end
				r:Sleep(1.5)
				Shot(r, "6." .. i)
				local here = ns.FavoriteHere()
				local star = ns.FavoriteStarShown()
				r:Verdict(tile and Same(here, want) and star and star.on and Blocked() == b6,
					("tile %q clicked: at %s (%s wanted), star %s, blocked +%d"):format(ns.FavoriteName(want),
						Where(here), Where(want), OnText(star), Blocked() - b6))
				r:Sleep(0.5)
			end
		end },
		-- (Audio's tile right-clicked: its menu, Move right, your drag back, Remove.)
		{ key = "menu", title = "a tile's menu, moves and Remove", run = function(r)
			if Missing(r) then return end
			local L = ns.L
			pcall(ns.OpenOptions, "Favorites")
			r:Sleep(1)
			local tile = TileOf("Audio")
			r:Log(("Audio's tile %s, tiles %q"):format(tile and "found" or "NOT FOUND", Order()))
			if not tile then return r:Fail("no Audio tile: steps 2 to 5 make it") end
			tile:GetScript("OnClick")(tile, "RightButton")
			r:Sleep(1)
			Shot(r, "7 menu")
			local menu = tile.menu
			local open = menu and menu.IsShown and menu:IsShown()
			local items = {}
			for _, item in ipairs(ns.FavoriteMenuItems(tile.place) or {}) do items[#items + 1] = item[1] end
			r:Verdict(open and table.concat(items, ",") == table.concat({ L["Open"], L["Rename"], L["Change icon"],
				L["Move right"], L["Remove"] }, ","),
				("Audio tile (first) right-clicked: menu %s, items %s (Open, Rename, Change icon, Move right, Remove wanted)")
					:format(open and "open" or "NOT OPEN", table.concat(items, ", ")))
			-- (its Move right a second after the shot: the function the menu's button runs)
			r:Sleep(1)
			if menu and menu.Close then pcall(menu.Close, menu) elseif menu and menu.Hide then menu:Hide() end
			for _, item in ipairs(ns.FavoriteMenuItems(tile.place) or {}) do
				if item[1] == L["Move right"] then item[2]() end
			end
			r:Sleep(1)
			Shot(r, "7 moved")
			local list = ns.Favorites()
			r:Verdict(list[2] and list[2].page == "Audio" and Order():find("^Test Visions") ~= nil
				and ns.FavoriteTilesPerRow() == perRow and #TileNames() == #list and not Stacked(),
				("Move right: tiles %q (Test Visions first wanted), %d shown (%d wanted), %s, %d a row (%s wanted: as when the page showed)"):format(
					Order(), #TileNames(), #list, Stacked() or "none on another", ns.FavoriteTilesPerRow(), tostring(perRow)))
			-- Audio's tile back to the front by its menu's Move left. (Was your
			-- drag, proven 2026-11-21; you reported this step broken twice with
			-- the gamepad UI on, q135f and qb2ea: one tile drawn over another
			-- here, on the old Favorites page. Stacked() checks it each move.)
			local shown = ns.FavoritesPage()
			local back = TileOf("Audio")
			for _, item in ipairs(back and ns.FavoriteMenuItems(back.place) or {}) do
				if item[1] == L["Move left"] then item[2]() end
			end
			r:Sleep(1)
			Shot(r, "7 moved back")
			r:Verdict(Order():find("^Audio") ~= nil and shown:IsVisible() and ns.FavoriteTilesPerRow() == perRow
				and #TileNames() == #ns.Favorites() and not Stacked(),
				("Move left: tiles %q (Audio first wanted), %s, Favorites page %s (nothing opened), %d a row (%s wanted)"):format(
					Order(), Stacked() or "none on another", shown:IsVisible() and "still shown" or "GONE",
					ns.FavoriteTilesPerRow(), tostring(perRow)))
			local first = TileOf("Audio")
			r:Sleep(1)
			Icons(r)
			if first then
				local menuItems = ns.FavoriteMenuItems(first.place)
				menuItems[#menuItems][2]()
			end
			r:Sleep(1)
			Shot(r, "7 removed")
			local names = TileNames()
			r:Verdict(first ~= nil and not ns.IsFavorite("Audio") and #names == 1
				and names[1] == "Test Visions" and not PopupShown(),
				("Remove picked: favorites %q, tiles %q (Test Visions alone wanted), popup %s"):format(
					Favs(), table.concat(names, " | "), PopupShown() or "none"))
		end },
		-- The last favorite removed from its tile, on the Favorites tab: the
		-- tab stays while open (its note says so); another tab opened, it's
		-- gone, and the page menus have no Favorites list.
		{ key = "last", title = "the last favorite removed: the Favorites tab goes", run = function(r)
			if Missing(r) then return end
			local blocked0 = Blocked()
			if not (ns.FavoritesPage() and ns.FavoritesPage():IsVisible()) then
				pcall(ns.OpenOptions, "Favorites")
				r:Sleep(1)
			end
			local tile = TileOf("Style General") or ns.FavoriteTiles()[1]
			local place = tile and tile:IsVisible() and tile.place
			if not place or #ns.Favorites() ~= 1 then
				return r:Fail(("one favorite wanted (steps 2 to 7 leave Test Visions): %q"):format(Favs()))
			end
			local items = ns.FavoriteMenuItems(place)
			items[#items][2]() -- (its Remove)
			r:Sleep(1)
			Shot(r, "8 removed")
			local stayed = TabText()
			r:Verdict(#ns.Favorites() == 0 and #TileNames() == 0 and stayed == "shown" and ns.FavoritesPage():IsVisible(),
				("Remove: favorites %q (none wanted), tiles %d, Favorites tab %s (shown wanted: still open), its frame %s"):format(
					Favs(), #TileNames(), stayed, ns.FavoritesPage():IsVisible() and "still shown" or "GONE"))
			-- (another tab of the Cinematic page: the Favorites tab gone)
			pcall(ns.OpenCineModeOverview)
			r:Sleep(1)
			Shot(r, "8 tab gone")
			local gone, shownNow = TabText()
			r:Verdict(not shownNow and not ns.FavoritesPage():IsVisible(),
				("then the Cinematic page's first tab opened: Favorites tab %s (hidden wanted)"):format(gone))
			Pick(r, "Audio")
			local menuItem, why = MenuFavorites()
			r:Verdict(not menuItem and not LeftLine() and Blocked() == blocked0,
				("Audio's page menu: %s (no Favorites list wanted), left list line %s, blocked +%d"):format(
					menuItem and ("STILL: " .. SubNames(menuItem)) or why, LeftLine() and "THERE" or "none", Blocked() - blocked0))
			r:Sleep(1)
		end },
		-- The Cinematic page's top right: just Reset addon since 2026-12-10 (the
		-- user: "i want the top right of this page to just be the reset addon
		-- button"), on the first tab and the Settings tab; its click asks the
		-- reset popup (held back here: nothing reset).
		{ key = "cinepage", title = "the three dots at the top right: Cinematic's page, then Atmosphere's", handsOff = true, run = function(r)
			if Missing(r) then return end
			local blocked0 = Blocked()
			pcall(ns.OpenCineModeOverview)
			r:Sleep(1)
			local cine = ns.settingsCanvases and ns.settingsCanvases.CineMode
			local bar = cine and cine.pageBar
			if not bar then return r:Verdict(false, "the Cinematic page has no top line") end
			local cineRight
			local function Header(where)
				local over = HeaderOverlaps(cine, bar)
				local order = (bar.more:GetLeft() or 0) >= (bar.box:GetRight() or 1e9) - 1
				-- (Its scroll bar, while the page has one: under the dots.)
				local slide = cine.scroll.ScrollBar
				local clear = not (slide and slide:IsVisible()) or slide:GetTop() <= bar.more:GetBottom()
				cineRight = bar.more:GetRight()
				r:Verdict(not cine.resetAddon:IsVisible() and bar.more:IsVisible() and bar.box:IsVisible() and cine.cineBlock:IsVisible()
					and not cine.resetButton:IsVisible() and #over == 0 and order and clear,
					("%s: Reset addon button %s (none wanted), dots %s, order %s, search box %s, CineMode block %s, Reset page %s, scroll bar %s, overlaps %s"):format(
						where, cine.resetAddon:IsVisible() and "SHOWN" or "none", bar.more:IsVisible() and "shown" or "HIDDEN",
						order and "search, dots" or "WRONG", bar.box:IsVisible() and "shown" or "HIDDEN",
						cine.cineBlock:IsVisible() and "shown" or "HIDDEN", cine.resetButton:IsVisible() and "SHOWN" or "none",
						clear and "clear" or "OVER THE DOTS", #over == 0 and "none" or table.concat(over, "; ")))
			end
			-- (The kit's paced r:Shot, not Shot: a bare Screenshot() is taken at
			-- the frame's end, after the next line's tab switch or the step's
			-- end, and under the test's own box: qc999's two shots showed the
			-- Settings tab, then no window.)
			r:Shot("10 cinematic")
			Header("first tab")
			-- (The dots clicked as you would: their menu, Reset page and Reset
			-- addon in it; shut again after the shot. Reset addon picked from
			-- it, its popup held back: nothing reset.)
			bar.menu = nil
			bar.more:Click()
			r:Sleep(1)
			r:Shot("10 menu")
			local opened = bar.menu and bar.menu.IsShown and bar.menu:IsShown()
			local names = {}
			local asked
			local keptReset = ns.ShowResetPopup
			ns.ShowResetPopup = function() asked = true end
			for _, item in ipairs(bar.MenuItems()) do
				names[#names + 1] = item[1]
				if item[1] == ns.L["Reset ADDON"] then item[2]() end
			end
			ns.ShowResetPopup = keptReset
			names = table.concat(names, ", ")
			pcall(function() Menu.GetManager():CloseMenus() end)
			-- (Whole entries: no "..." on them, ADDON in capitals, the user 2026-12-10.)
			local list = "\n" .. names:gsub(", ", "\n") .. "\n"
			r:Verdict(opened and list:find("\n" .. ns.L["Reset page"] .. "\n", 1, true)
				and list:find("\n" .. ns.L["Reset ADDON"] .. "\n", 1, true) and not names:find("...", 1, true) and asked == true,
				("the dots clicked: menu %s, %q (Reset page, Reset ADDON, no \"...\" wanted), Reset ADDON picked: popup %s"):format(
					opened and "open" or "NOT OPEN", names, asked and "asked" or "NOT ASKED"))
			ns.ShowKeybindsTab()
			r:Sleep(1)
			Header("Settings tab")
			r:Shot("10 settings")
			bar.box:SetFocus()
			r:Sleep(0.3)
			bar.box:SetText("")
			bar.box:ClearFocus()
			r:Sleep(0.5)
			Header("search clicked into and left empty")
			-- A hub's page with a part's Unload in its menu: Atmosphere.
			Pick(r, "Effects")
			local canvas = ns.settingsCanvases.Effects
			local hub = canvas and canvas:GetParent() and canvas:GetParent():GetParent()
			local other = hub and hub.pageBar
			if not (other and other.more:IsVisible()) then return r:Fail("Atmosphere's page has no dots on screen") end
			local gap = math.abs(other.more:GetRight() - (cineRight or 0))
			r:Verdict(gap <= 2, ("the dots %.1f px apart between the two pages, side to side"):format(gap))
			r:Shot("10 atmosphere")
			-- (Lit as the mouse lights them.)
			other.more:GetScript("OnEnter")(other.more)
			r:Shot("10 hovered")
			other.more:GetScript("OnLeave")(other.more)
			other.menu = nil
			other.more:Click()
			r:Sleep(1)
			r:Shot("10 atmosphere menu")
			local words, search, unload = {}, nil, nil
			for _, item in ipairs(other.MenuItems()) do
				words[#words + 1] = item[1]
				unload = unload or item.part == "atmosphere" and item[1] == ns.L["Unload %s"]:format(ns.L["Atmosphere"])
				if item[1] == ns.L["Search this page"] then search = item[2] end
			end
			r:Verdict(other.menu and other.menu.IsShown and other.menu:IsShown() and search and unload, "its menu: " .. table.concat(words, ", "))
			pcall(function() Menu.GetManager():CloseMenus() end)
			if search then search() end
			r:Sleep(0.5)
			r:Shot("10 search open")
			r:Verdict(other.box:IsVisible() and other.box:GetRight() <= other.more:GetLeft(), "Search this page: the box, left of the dots")
			other.ShutSearch()
			r:Verdict(not other.box:IsVisible() and other.more:IsVisible(), "shut again: only the dots")
			r:Verdict(Blocked() == blocked0, ("blocked +%d"):format(Blocked() - blocked0))
		end },
	},
})
