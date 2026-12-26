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
		local _, y = here:GetCenter()
		local line, body = {}, {}
		for _, switch in ipairs(Switches(tile.hub.frame, {})) do
			local _, at = switch:GetCenter()
			if at and math.abs(at - y) < 10 then line[#line + 1] = switch else body[#body + 1] = tostring(switch.key or "own") end
		end
		-- (Nothing on it: the "?" sat on it on Party & Raid > Raid.)
		local function Over(frame, switch)
			for _, child in ipairs({ frame:GetChildren() }) do
				if child:IsVisible() and child ~= switch and not child.mouseOff then -- (mouseOff: the star while off, not drawn)
					if child:GetObjectType() == "Button" then
						local _, at = child:GetCenter()
						if at and math.abs(at - y) < 10 and child:GetLeft() < switch:GetRight() - 1
							and child:GetRight() > switch:GetLeft() + 1 then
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
		if key and #line == 1 then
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

	-- What the switch does, on a page under tabs (Card Vision, from its Settings tab).
	local function Open(root, name)
		ns.OpenOptions(root)
		ns.ShowHubPage(name or root)
		Flush(panel, 0.3)
		for _, hub in ipairs(ns.HubNames()) do
			for _, icon in ipairs(ns.HubIcons(hub)) do
				if icon.name == root then return icon.frame.hub.bar end
			end
		end
	end
	local function Check(ok, text)
		if ok then print("PASS " .. text) else Fail(text) end
	end
	ns.db.visionsAll, ns.db.damageVision = true, true
	local bar = Open("Damage Vision")
	local toggle = bar.switch
	Check(toggle:IsVisible() and toggle.on, "Damage Vision on: its switch on")
	toggle:Click()
	Flush(panel, 0.3)
	Check(ns.db.damageVision == false and toggle:IsVisible() and not toggle.on, "clicked: Damage Vision off, the switch still there, off")
	toggle:Click()
	Flush(panel, 0.3)
	Check(ns.db.damageVision == true and toggle.on, "clicked again: back on")
	ns.FlipPageSwitch("Damage Vision")
	ns.PaintPageSwitches()
	Check(not toggle.on, "turned off elsewhere (a tab's right-click): the switch follows")
	ns.FlipPageSwitch("Damage Vision")
	ns.db.visionsAll = false
	ns.PaintPageSwitches()
	local was = ns.db.damageVision
	toggle:Click()
	Check(not toggle.on and toggle.why and ns.db.damageVision == was, "Visions off: shown off, a click changes nothing: " .. tostring(toggle.why))
	ns.db.visionsAll = true
	ns.PaintPageSwitches()
	Check(toggle.on and not toggle.why, "Visions on again: on")
	-- An icon over tabs with a switch each (Unit Frames): all off, all back.
	ns.db.handleFrames = true -- (off for a new install: all of Interface held off)
	bar = Open("HUD:units")
	local before = {}
	for _, key in ipairs(ns.PageSwitchKeys("HUD:units")) do ns.db[key] = true before[#before + 1] = key end
	ns.PaintPageSwitches()
	bar.switch:Click()
	local off = 0
	for _, key in ipairs(before) do if ns.db[key] == false then off = off + 1 end end
	Check(#before > 1 and off == #before and not bar.switch.on, ("Unit Frames off: %d of its %d switches"):format(off, #before))
	bar.switch:Click()
	off = 0
	for _, key in ipairs(before) do if ns.db[key] == false then off = off + 1 end end
	Check(off == 0 and bar.switch.on, "Unit Frames on: all back")
	-- Raid: a tab of Party & Raid with a switch of its own, kept by its heading.
	Open("HUD:party", "HUD:raid")
	local raid, party = 0, 0
	for _, switch in ipairs(Switches(panel, {})) do
		if switch.key == "showInRaid" then raid = raid + 1 elseif switch.key == "showInParty" then party = party + 1 end
	end
	-- (2026-12-16, 4dce64cc: the Raid tab carries its switch inside itself while picked; the heading's is hidden, so not twice.)
	local carried = ns.TabCarriesSwitch("showInRaid")
	-- (2026-12-18, both shown; 2026-12-25, the user: "toggles should just be in the tab": one place again.)
	Check(raid == 0 and carried and party == 0,
		("Raid's own switch by its heading (%d), carried by its tab (%s), Party's not there either (%d)"):format(raid, tostring(carried), party))
	-- Unit Frames' sub-tabs the same, and the tab's switch flips its section
	-- though the hidden one was last painted disabled (a switch above it off).
	Open("HUD:units")
	local inPage, unitsTab = 0, nil
	for _, switch in ipairs(Switches(panel, {})) do if switch.key == "showInUnits" then inPage = inPage + 1 end end
	for _, row in ipairs(ns.tabRows) do
		for _, tab in ipairs(row.tabs or {}) do
			if tab.switchKey == "showInUnits" and tab.switch and tab:IsVisible() then unitsTab = tab end
		end
	end
	Check(inPage == 0 and unitsTab and unitsTab.switch:IsShown(), ("Unit frames: %d switches by its heading, its tab's shown"):format(inPage))
	if unitsTab then
		for _, switch in pairs(ns.pageSwitches) do
			if switch.key == "showInUnits" and switch.header then switch.header:SetEnabled(false) end
		end
		local shown = ns.db.showInUnits ~= false
		unitsTab.switch:GetScript("OnClick")(unitsTab.switch)
		local flipped = (ns.db.showInUnits ~= false) ~= shown
		unitsTab.switch:GetScript("OnClick")(unitsTab.switch)
		Check(flipped and (ns.db.showInUnits ~= false) == shown, "Unit frames: its tab's switch flips it and back")
	end
	-- A favorite: the star by the name, the switch right of it.
	bar = Open("Damage Vision")
	ns.SetFavorite(ns.FavoriteHere(), true)
	bar.Paint()
	local star = bar.box.favoriteStar
	Check(star and star.on and bar.switch:GetLeft() >= star:GetRight(), "a favorite: the switch right of its star")
	ns.SetFavorite(ns.FavoriteHere(), false)
	bar.Paint()
	print(("%d pages and tabs, %d with their switch by the name, %d FAIL"):format(total, seen, failed))
end

rawset(_G, "MENU_DUMP_AFTER", Run)
-- (only=: none of the Menu Lab's own pages drawn, just its window set up.)
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, "Tools/style-lab/out/pageswitchline.json", "only=no page has this")
if failed > 0 then os.exit(1) end
