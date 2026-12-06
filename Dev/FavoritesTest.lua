-- /cine debug favorites: the Favorites feature (UI/Favorites.lua) in game,
-- one run, no reload. It sets itself up (your favorites put aside; the kit
-- keeps CineMode off) and you drag one tile when asked. (No fight step since
-- 2026-11-21: Escape > Options in a fight was 0 blocked three runs running,
-- and nothing since touches the left list.)
--
-- A kit test (Dev/TestKit.lua), into CinematicDB.favoritesTestLog, a
-- screenshot a step. Steps:
--   1 star      Keybinds opened: one star, left of its search icon (the box
--               put away, since 2026-12-05's top line), off (PASS/FAIL)
--   2 add       its star clicked: Keybinds in your favorites, the star on, no
--               popup (no reload) (PASS/FAIL)
--   3 deep      Style General opened, its inner row's Visions tab clicked,
--               starred: the favorite keeps that tab (PASS/FAIL); Interface
--               clicked: the star off, another place (PASS/FAIL); Keybinds
--               opened, then the favorite: Style General back at Visions (PASS/FAIL)
--   4 rename    Style General's favorite renamed "Test Visions" in its rename
--               popup (typed, Enter) (PASS/FAIL)
--   5 line      the Favorites line: first under Cinematic, no lines under it;
--               picked: its page, its own star not drawn (PASS/FAIL), a tile a
--               row, the new name on its tile, no popup, blocked +0 (PASS/FAIL)
--   6 open      each tile clicked: its page at its tabs, the star on,
--               blocked +0 (PASS/FAIL)
--   7 menu      Keybinds' tile (the first) right-clicked: its menu (Open,
--               Rename, Change icon, Move right, Remove) opens (PASS/FAIL); its
--               Move right: the tiles swap at once (PASS/FAIL); you drag
--               Keybinds' tile back to the front (the test waits): first again,
--               nothing opened (PASS/FAIL); Change icon: the picker opens
--               (PASS/FAIL); an icon picked: on its tile (PASS/FAIL); Default
--               icon: the page's back (PASS/FAIL); its Remove: the tile gone at
--               once, no popup (PASS/FAIL)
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
local function Close()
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
-- A popup shown now (any: Favorites asks for nothing but a rename), by its name.
local function PopupShown()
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
-- The Favorites line: Cinematic's first.
local function FavLine()
	local root = ns.settingsCategory
	local kids = root and root.GetSubcategories and root:GetSubcategories() or {}
	return kids[1]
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

-- Keybinds' icon: Change icon opens the picker under its tile; an icon set
-- (as a pick in it does); Default icon puts its page's back.
local PICKED = 134400 -- (the question mark icon's file)
local function Icons(r)
	local L = ns.L
	local tile = TileOf("Keybinds")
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
	local now = TileOf("Keybinds")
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
	local back = TileOf("Keybinds")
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
	about = "Favorites, no reload: stars, a deep favorite renamed, the Favorites line and its tiles, a tile's menu",
	needs = "Out of a fight",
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
		Close()
		r:Sleep(0.5)
	end,
	putBack = function(extra)
		local saved = extra.favorites
		if saved == nil then return "nothing to put back" end
		CinematicDB.favorites = type(saved) == "table" and saved or {}
		if ns.FavoriteStarsPaint then ns.FavoriteStarsPaint() end
		return "your favorites put back: " .. (ns.Favorites and Favs() or "?")
	end,
	steps = {
		{ key = "star", title = "Keybinds' star", run = function(r)
			if Missing(r) then return end
			pcall(ns.OpenOptions, "Keybinds")
			r:Sleep(1)
			Shot(r, "1")
			local star, where = Star(r)
			r:Log(("star art %s"):format(tostring(ns.FavoriteStarArt())))
			r:Verdict(star and where == "left of its search box" and star.on == false,
				("star %s, %s, %s (off wanted)"):format(star and "shown" or "NONE", where, OnText(star)))
			-- (the click a second after the shot: a shot takes the frame's end state)
			r:Sleep(1)
		end },
		{ key = "add", title = "Keybinds starred", run = function(r)
			if Missing(r) then return end
			if not PanelShown() then
				pcall(ns.OpenOptions, "Keybinds")
				r:Sleep(1)
			end
			local star = ns.FavoriteStarShown()
			if star then star:Click() end
			r:Sleep(1)
			Shot(r, "2")
			local list = ns.Favorites()
			r:Verdict(star and star.on and #list == 1 and list[1].page == "Keybinds" and not PopupShown(),
				("clicked: favorites %q, star %s, popup %s"):format(Favs(), OnText(star), PopupShown() or "none"))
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
			local deep = saved and saved.page ~= "Keybinds" and #saved.tabs >= 2
				and saved.tabs[#saved.tabs].label == ns.L["Visions"]
			r:Verdict(deep and not PopupShown(), ("starred: %s (2 rows or more, the last at Visions), popup %s"):format(
				Where(saved), PopupShown() or "none"))
			pcall(row.click, interface)
			r:Sleep(1)
			local now = ns.FavoriteStarShown()
			r:Verdict(now and now.on == false, ("Interface clicked: at %s, star %s (off wanted: another place)"):format(
				Where(ns.FavoriteHere()), OnText(now)))
			pcall(ns.OpenOptions, "Keybinds")
			r:Sleep(1)
			if saved then ns.OpenFavorite(saved) end
			r:Sleep(1.5)
			Shot(r, "3 opened")
			local here = ns.FavoriteHere()
			local back = ns.FavoriteStarShown()
			r:Verdict(Same(here, saved) and back and back.on,
				("Keybinds, then the favorite opened: at %s (%s wanted), star %s"):format(Where(here),
					Where(saved), OnText(back)))
			r:Sleep(0.5)
		end },
		-- (The deep favorite renamed in its own popup: the text typed, Enter pressed.)
		{ key = "rename", title = "a favorite renamed", run = function(r)
			if Missing(r) then return end
			local deep = ns.Favorites()[2]
			if not deep then return r:Skip("no second favorite: steps 2 and 3 make it") end
			local which = ns.FavoriteRenamePopup()
			ns.FavoriteRenameAsk(deep)
			local popup = StaticPopup_FindVisible and StaticPopup_FindVisible(which)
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
		{ key = "line", title = "the Favorites line", run = function(r)
			if Missing(r) then return end
			local fav = FavLine()
			local under = fav and fav.GetSubcategories and fav:GetSubcategories() or {}
			local blocked0 = Blocked()
			if fav then pcall(ns.PickSettingsCategory, _G.SettingsPanel, fav) end
			r:Sleep(1)
			Shot(r, "5")
			-- (the page's own star: nothing to star there, none drawn)
			local own = ns.FavoriteStarShown()
			r:Verdict(own and own.none and own.icon:GetAlpha() == 0 and not own:IsMouseEnabled(),
				("Favorites page's star: %s"):format(not own and "NONE (its box's star missing)"
					or (own.none and own.icon:GetAlpha() == 0) and "not drawn, not clickable" or "DRAWN"))
			local page = ns.FavoritesPage()
			-- (one column: a tile a row, the user's call 2026-11-21)
			perRow = ns.FavoriteTilesPerRow()
			r:Verdict(perRow == 1, ("tiles a row: %d (1 wanted: one column)"):format(perRow))
			local names = TileNames()
			local saved = ns.Favorites()
			r:Verdict(fav and fav:GetName() == ns.L["Favorites"] and #under == 0 and page and page:IsVisible()
				and #names == 2 and saved[1] and names[1] == ns.FavoriteName(saved[1]) and names[2] == "Test Visions"
				and not PopupShown() and Blocked() == blocked0,
				("first line %q (Favorites wanted), %d lines under it (0 wanted), page %s, tiles %q, popup %s, blocked +%d"):format(
					tostring(fav and fav:GetName()), #under, page and page:IsVisible() and "shown" or "NOT SHOWN",
					table.concat(names, " | "), PopupShown() or "none", Blocked() - blocked0))
		end },
		{ key = "open", title = "each tile clicked", run = function(r)
			if Missing(r) then return end
			local fav = FavLine()
			local saved = ns.Favorites()
			if #saved == 0 then return r:Skip("no favorites: steps 2 and 3 make them") end
			r:Sleep(0.5)
			for i, want in ipairs(saved) do
				pcall(ns.PickSettingsCategory, _G.SettingsPanel, fav)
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
		-- (Keybinds' tile right-clicked: its menu, Move right, your drag back, Remove.)
		{ key = "menu", title = "a tile's menu, moves and Remove", run = function(r)
			if Missing(r) then return end
			local L = ns.L
			pcall(ns.PickSettingsCategory, _G.SettingsPanel, FavLine())
			r:Sleep(1)
			local tile = TileOf("Keybinds")
			r:Log(("Keybinds' tile %s, tiles %q"):format(tile and "found" or "NOT FOUND", Order()))
			if not tile then return r:Fail("no Keybinds tile: steps 2 to 5 make it") end
			tile:GetScript("OnClick")(tile, "RightButton")
			r:Sleep(1)
			Shot(r, "7 menu")
			local menu = tile.menu
			local open = menu and menu.IsShown and menu:IsShown()
			local items = {}
			for _, item in ipairs(ns.FavoriteMenuItems(tile.place) or {}) do items[#items + 1] = item[1] end
			r:Verdict(open and table.concat(items, ",") == table.concat({ L["Open"], L["Rename"], L["Change icon"],
				L["Move right"], L["Remove"] }, ","),
				("Keybinds tile (first) right-clicked: menu %s, items %s (Open, Rename, Change icon, Move right, Remove wanted)")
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
			r:Verdict(list[2] and list[2].page == "Keybinds" and Order():find("^Test Visions") ~= nil
				and ns.FavoriteTilesPerRow() == perRow,
				("Move right: tiles %q (Test Visions first wanted), %d a row (%s wanted: as when the page showed)"):format(
					Order(), ns.FavoriteTilesPerRow(), tostring(perRow)))
			-- Your drag: Keybinds' tile back to the front.
			local shown = ns.FavoritesPage()
			r:WaitFor("Drag the Keybinds tile in front of Test Visions. The test waits.",
				{ check = function() local l = ns.Favorites() return l[1] and l[1].page == "Keybinds" end })
			r:Prompt("Got it. Just watch (hands off).", nil, 12, nil, true)
			r:Sleep(1)
			Shot(r, "7 dragged")
			r:Verdict(Order():find("^Keybinds") ~= nil and shown:IsVisible() and ns.FavoriteTilesPerRow() == perRow,
				("dragged: tiles %q (Keybinds first wanted), Favorites page %s (nothing opened), %d a row (%s wanted)"):format(
					Order(), shown:IsVisible() and "still shown" or "GONE", ns.FavoriteTilesPerRow(), tostring(perRow)))
			local first = TileOf("Keybinds")
			r:Sleep(1)
			Icons(r)
			if first then
				local menuItems = ns.FavoriteMenuItems(first.place)
				menuItems[#menuItems][2]()
			end
			r:Sleep(1)
			Shot(r, "7 removed")
			local names = TileNames()
			r:Verdict(first ~= nil and not ns.IsFavorite("Keybinds") and #names == 1
				and names[1] == "Test Visions" and not PopupShown(),
				("Remove picked: favorites %q, tiles %q (Test Visions alone wanted), popup %s"):format(
					Favs(), table.concat(names, " | "), PopupShown() or "none"))
		end },
	},
})
