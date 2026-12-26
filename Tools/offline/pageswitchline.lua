-- Every page's on/off switch in its top line, by its name (offline):
--   python -I Tools/offline/run.py Tools/offline/pageswitchline.lua <forever|retail> [list]
-- 2026-12-11, the user: "some pages have this green on off switch and some
-- dont. it seems sporadic." Pages under tabs, and the Interface pages drawn on
-- the HUD page, showed none. In the Menu Lab's stand-in settings window
-- (Tools/style-lab/menu_dump.lua: real layout, pages hidden as the game's):
-- opens every hub page and each of its tabs that's a page, and checks the top
-- line has exactly one switch when the page named there has one.
-- list: each page, the switches in its line and those on the page itself.
-- Exit 1 on any FAIL.
-- Also: none drawn twice, a click flips the page (off and back), greyed and
-- inert under a General page that's off, right of the favorite star.
-- (Quality of Life isn't loaded on a new install: ticked here, its pages too.)
rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
local client = arg and arg[1] or "forever"
local listing = arg and arg[2] == "list"
-- (... forever list HUNTER (or DRUID): played as that class, whose page only it has.
-- 2026-12-16: the Hunter page, and Druid's, drew no switch (B70); this check never
-- opened them as the character here is no hunter or druid.)
if arg and arg[3] then rawset(_G, "MENU_DUMP_CLASS", arg[3]) end
local failed = 0
local function Fail(text)
	failed = failed + 1
	print("FAIL " .. text)
end

-- Where a frame is on screen: left, right, middle. (2026-12-26: a frame's own numbers are in its own scale; the
-- Interface pages' pictures, drawn smaller, read as on the top line, 66 under it as they are.)
local function Place(frame)
	local scale = frame:GetEffectiveScale()
	local _, y = frame:GetCenter()
	if not y then return end
	return frame:GetLeft() * scale, frame:GetRight() * scale, y * scale
end
-- (An icon's two looks: no switch in the top line, each tab has its look's own, since bda94b27.)
local TAB_LOOKS = { ["Unit Style"] = "ufStyle", ["Unit Cast Style"] = "unitCastStyle" }

local function Run(ns, _, _, Flush)
	local panel = _G.SettingsPanel
	local function Switches(frame, into)
		if rawget(frame, "track") and rawget(frame, "knob") and frame:IsVisible() then into[#into + 1] = frame end
		for _, child in ipairs({ frame:GetChildren() }) do Switches(child, into) end
		return into
	end
	local seen, total = 0, 0
	local function Look(hub, name, root, tile)
		ns.OpenOptions(root)
		ns.ShowHubPage(name)
		Flush(panel, 0.3)
		local bar = tile.hub.bar
		local here = bar.pageText
		local _, _, y = Place(here)
		local line, body = {}, {}
		for _, switch in ipairs(Switches(tile.hub.frame, {})) do
			local _, _, at = Place(switch)
			if at and math.abs(at - y) < 10 then line[#line + 1] = switch else body[#body + 1] = tostring(switch.key or "own") end
		end
		-- (Nothing on it: the "?" sat on it on Party & Raid > Raid.)
		local function Over(frame, switch)
			for _, child in ipairs({ frame:GetChildren() }) do
				if child:IsVisible() and child ~= switch and not child.mouseOff then -- (mouseOff: the star while off, not drawn)
					if child:GetObjectType() == "Button" then
						local left, right, at = Place(child)
						local from, to = Place(switch)
						if at and math.abs(at - y) < 10 and left < to - 1 and right > from + 1 then
							Fail(("%s (tab %s): %s on its switch"):format(root, name, child == tile.canvas.content.pageHelp
								and "the ?" or "a button"))
						end
					else
						Over(child, switch)
					end
				end
			end
		end
		if line[1] then Over(tile.hub.frame, line[1]) end
		local keys = ns.PageSwitchKeys(root)
		-- (The Style page has no switch; Overrides, Interface Recolor and All Visions, opened from it, have their own.)
		local key = keys[1] or ns.PageSwitchKeys(name)[1]
		for _, each in ipairs(body) do
			if each == key and #keys == 1 then Fail(("%s (tab %s): its switch %s drawn twice"):format(root, name, key)) end
		end
		total = total + 1
		if listing then
			print(("%-8s %-16s %-26s %-24s %-22s line=%d page=%s"):format(
				not key and "none" or #line == 1 and "ok" or "MISSING", hub, root, name, tostring(key), #line,
				table.concat(body, ",")))
		end
		-- (Atmosphere, Visions and Camera General: the area's Off, CineMode or Always there instead, 2026-12-25.)
		local drop = tile.canvas.content.areaDrop
		if drop and drop:IsVisible() then line[#line + 1] = drop end
		if TAB_LOOKS[name] then
			if #line > 0 or not ns.TabCarriesSwitch(TAB_LOOKS[name]) then
				Fail(("%s (tab %s): %d switches in its top line, its tab's own %s"):format(root, name, #line,
					ns.TabCarriesSwitch(TAB_LOOKS[name]) and "there" or "missing"))
			end
		elseif key and #line == 1 then
			seen = seen + 1
		-- (2026-12-18, the user: "camera missing enable toggle": a folder tab carrying the page's switch
		-- no longer takes it out of the top line, so a page with a switch fails here with none in it.
		-- Was: 2026-12-16, 4dce64cc, allowed none when a tab carried it.)
		elseif key or #line > 0 then
			Fail(("%s > %s (tab %s): %d switches in its top line, its page has %s"):format(hub, root, name, #line, tostring(key)))
		end
	end
	for _, hub in ipairs(ns.HubNames()) do
		for _, icon in ipairs(ns.HubIcons(hub)) do
			Look(hub, icon.name, icon.name, icon.frame)
			-- (Raid's tab: the HUD page's own, not in PageTabsOf's list.)
			if icon.name == "HUD:party" then Look(hub, "HUD:raid", icon.name, icon.frame) end
			for _, tab in ipairs(ns.PageTabsOf(icon.name)) do Look(hub, tab.name, icon.name, icon.frame) end
		end
	end
	-- Pages in no hub: a switch made for one shows too.
	for _, page in ipairs(ns.SettingsPages()) do
		local canvas = page.canvas
		local content = canvas and canvas.content
		if canvas and canvas.pageBar and content and content.pageSwitch then
			ns.OpenOptions(page.key)
			Flush(panel, 0.3)
			if not content.pageSwitch:IsVisible() then Fail("in no hub: " .. tostring(page.key) .. " has no switch shown") end
		end
	end

	-- What the switch does: a page's own by its name (Damage Vision, one page since adc8cb9b, 2026-12-26: was checked as a
	-- page under tabs), and the one that stands in for it on a page under tabs (Auto Cams' Triggers).
	local function Open(root, name)
		ns.OpenOptions(root)
		ns.ShowHubPage(name or root)
		Flush(panel, 0.3)
		for _, hub in ipairs(ns.HubNames()) do
			for _, icon in ipairs(ns.HubIcons(hub)) do
				if icon.name == root then return icon.frame.hub.bar, icon.frame.canvas.content end
			end
		end
	end
	local function Check(ok, text)
		if ok then print("PASS " .. text) else Fail(text) end
	end
	local db = ns.db
	db.cameraModes, db.cameraAuto = true, true
	for _, case in ipairs({ { "Damage Vision", "damageVision", "visionsAll", "Visions" }, { "Triggers", "cameraTriggers", "cameraModes", "Cameras", true } }) do
		local page, key, area, areaName, tabbed = case[1], case[2], case[3], case[4], case[5]
		db[area], db[key] = true, true
		local bar, content = Open(page)
		local toggle = tabbed and bar.switch or not tabbed and content.pageSwitch
		ns.PaintPageSwitches()
		ns.PaintHeaderSwitches()
		Check(toggle and toggle:IsVisible() and toggle.on, page .. " on: its switch on")
		if toggle then
			toggle:Click()
			Flush(panel, 0.3)
			Check(db[key] == false and toggle:IsVisible() and not toggle.on, "clicked: " .. page .. " off, the switch still there, off")
			toggle:Click()
			Flush(panel, 0.3)
			Check(db[key] == true and toggle.on, "clicked again: back on")
			ns.FlipPageSwitch(page)
			ns.PaintPageSwitches()
			Check(not toggle.on, page .. " turned off elsewhere (its icon's right-click): the switch follows")
			ns.FlipPageSwitch(page)
			db[area] = false
			ns.PaintPageSwitches()
			ns.PaintHeaderSwitches()
			local was = db[key]
			toggle:Click()
			Check(not toggle.on and db[key] == was, areaName .. " off: shown off, a click changes nothing")
			Check(tabbed and toggle.why ~= nil or not tabbed and not toggle:IsEnabled(), areaName .. " off: held: " .. tostring(toggle.why))
			db[area] = true
			ns.PaintPageSwitches()
			ns.PaintHeaderSwitches()
			Check(toggle.on and not toggle.why and toggle:IsEnabled(), areaName .. " on again: on")
			-- A favorite: the star by the name, the switch right of it.
			ns.SetFavorite(ns.FavoriteHere(), true)
			bar.Paint()
			Flush(panel, 0.3)
			local star = bar.box.favoriteStar
			Check(star and star.on and toggle:GetLeft() >= star:GetRight(), page .. " a favorite: the switch right of its star")
			ns.SetFavorite(ns.FavoriteHere(), false)
			bar.Paint()
		end
	end
	-- Unit Frames, and Party & Raid: one switch each for all of the page (2026-12-26, bda94b27: were a switch a tab, Raid's
	-- in its tab); the old Raid tab's name opens the page both are on.
	db.handleFrames = true -- (off for a new install: all of Interface held off)
	for _, case in ipairs({ { "HUD:units", "HUD:units", { "showInUnits" } }, { "HUD:party", "HUD:raid", { "showInParty", "showInRaid" } } }) do
		local page, keys = case[1], case[3]
		for _, key in ipairs(keys) do db[key] = true end
		local _, content = Open(page, case[2])
		local mine = {}
		for _, switch in ipairs(Switches(panel, {})) do
			for _, key in ipairs(keys) do if switch.key == key then mine[#mine + 1] = switch end end
		end
		Check(#mine == 1 and mine[1] == content.pageSwitch, ("%s: %d switch for all of it, by its name"):format(page, #mine))
		if mine[1] then
			local function Count(value) local n = 0 for _, key in ipairs(keys) do if db[key] == value then n = n + 1 end end return n end
			mine[1]:Click()
			Check(Count(false) == #keys and not mine[1].on, ("%s off: %d of its %d parts"):format(page, Count(false), #keys))
			mine[1]:Click()
			Check(Count(true) == #keys and mine[1].on, page .. " on: all back")
		end
	end
	-- A tab's own switch (Unit Frames' two looks) flips that look, and it alone.
	db.styleGeneral, db.ufStyle, db.unitCastStyle = true, true, true -- (Style off holds them off)
	for name, key in pairs(TAB_LOOKS) do
		Open("HUD:units", name)
		local found
		for _, row in ipairs(ns.tabRows) do
			for _, tab in ipairs(row.tabs or {}) do
				if ns.TabSwitchKey(tab) == key and tab.switch and tab:IsVisible() and tab.switch:IsShown() then found = tab.switch end
			end
		end
		Check(found ~= nil, name .. ": its tab has its switch")
		if found then
			local was, other = db[key] ~= false, db.showInUnits
			found:GetScript("OnClick")(found)
			local flipped = (db[key] ~= false) ~= was and db.showInUnits == other
			found:GetScript("OnClick")(found)
			Check(flipped and (db[key] ~= false) == was, name .. ": its tab's switch flips it and back")
		end
	end
	print(("%d pages and tabs, %d with their switch by the name, %d FAIL"):format(total, seen, failed))
end

rawset(_G, "MENU_DUMP_AFTER", Run)
-- (only=: none of the Menu Lab's own pages drawn, just its window set up.)
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, "Tools/style-lab/out/pageswitchline.json", "only=no page has this")
if failed > 0 then os.exit(1) end
