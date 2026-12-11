-- /cine debug stylelinks: the links between a frame's settings and its Style
-- page (2026-11-24, "we have links from a page's settings to its style but we
-- don't have a link back"). A test kit test (Dev/TestKit.lua), nothing to do:
-- CineMode off (the kit's), each page opened, its link icon found, checked
-- and clicked. Steps:
--   1 back      each Style page: its gear (ns.SettingsIcon) shown after its
--               tabs, its art loaded, nothing over it; clicked, its settings
--               page is the one on screen. A shot each. Unit Frames' three:
--               another HUD sub-tab picked first, then landed at their own
--               (Your Cast Bar at Cast bar), a shot of where.
--   2 offcard   Letterbox Style with its switch off: the gear still shown
--               over the off card, and still opens Letterbox
--   3 forward   each settings page: its palette (ns.StyleIcon) shown,
--               clicked, its Style page on screen
--   openprobe   (before none) a page on another line opened 3 ways, the
--               game's chain logged (OpenToCategory, SETTINGS_PANEL_OPEN,
--               SelectCategory): q225b's clicks left the window on Cinematic
--   taint       four links clicked: no new tainted field in the left list
--   4 none      Combat Text, Text on You and Style General: no gear
--   5 cost      each settings page's open timed, to its next frame; the
--               Minimap page's name measures counted apart (PASS: all < 1 s)
-- The tables match Tools/offline/stylebacklinks.lua's. Into
-- CinematicDB.styleLinksTestLog. Dev copy only.
local _, ns = ...

-- Style page = where its gear goes back to.
local BACK = {
	-- (third: the HUD sub-tab it opens at, not the last one picked there)
	{ "Unit Style", "HUD:units", "units" }, { "Unit Cast Style", "HUD:units", "units" },
	{ "Player Cast Style", "HUD:units", "playercast" },
	{ "Personal Style", "HUD:prd" }, { "Raid Style", "HUD:party" }, { "Action Style", "HUD:bars" },
	{ "Cooldown Manager Style", "HUD:cdm" }, { "Minimap Style", "HUD:minimap" },
	{ "Bubble Style", "Chat bubbles" }, { "Tooltip Style", "Tooltips" },
	{ "Nameplate Style", "Nameplates" }, { "Nameplate Marks", "Nameplates" }, { "Cast Bar Style", "Nameplates" },
	{ "Nameplate Layout", "Nameplates" }, { "Nameplate Quick", "Nameplates" }, -- (Style hub pages since 11-25 and 12-01)
	{ "Name Style", "Nameplate Names" },
	{ "Letterbox Style", "Letterbox" }, { "Tint Style", "Tint" }, { "Weather Style", "Weather" },
	{ "Vitals Style", "Vitals Vision" }, { "Roll Style", "Roll Vision" },
	{ "Quest Talk Style", "Quest Vision" }, { "Quest Item Style", "Quest Vision" },
	{ "Damage Vision Look", "Damage Vision" }, { "Emote Vision Style", "Emote Vision" },
	{ "Card Styles", "Card Vision" },
}
-- Settings page = its palette's Style page.
local FORWARD = {
	{ "Letterbox", "Letterbox Style" }, { "Tint", "Tint Style" }, { "Weather", "Weather Style" },
	{ "Vitals Vision", "Vitals Style" }, { "Roll Vision", "Roll Style" }, { "Quest Vision", "Quest Talk Style" },
	{ "Damage Vision", "Damage Vision Look" }, { "Emote Vision", "Emote Vision Style" },
	-- (Nameplates' palette opens the first Nameplate tab, Quick since 2026-12-02.)
	{ "Card Vision", "Card Styles" }, { "Nameplates", "Nameplate Quick" },
	{ "Nameplate Names", "Name Style" }, { "Chat bubbles", "Bubble Style" }, { "Tooltips", "Tooltip Style" },
	{ "Minimap", "Minimap Style" },
}
-- (All Visions: Style General's tab since 2026-12-11, the user; no way back to Visions General.)
local NONE = { "Combat Text Style", "Self Text Style", "Style General", "Visions Style" }

local function Panel() return _G.SettingsPanel or _G.InterfaceOptionsFrame or UIParent end

-- (Since 2026-12-11, the user: "a style per page design but a master page that shows all
-- the styles": every look a Style tab on its feature's page, no palettes or gears left.
-- The tables kept: each pair now a tab, found on the page's tab rows (ns.PageTabs).)
-- The shown tab going to want on page's rows; any link icon shown (none wanted).
local function ShownLink(_, want, page)
	local canvas = page and ns.PageCanvas and ns.PageCanvas(page)
	for _, tab in ipairs(canvas and canvas.content and canvas.content.pageTabs and canvas.content.pageTabs.frames or {}) do
		if (not want or tab.switchPage == want) and tab:IsVisible() then return tab end
	end
end
local function LinkIconsShown()
	local n = 0
	for _, icon in ipairs(ns.allLinkIcons or {}) do
		if icon:IsVisible() then n = n + 1 end
	end
	return n
end

-- What's on screen, for a FAIL: the window, its picked line, and which of
-- this test's pages ns.PageOnScreen says are up. (Run 2026-12-10 15:26, the
-- gamepad UI on: 41 FAILs whose log was overwritten, nothing saying where the
-- clicks landed.)
local function ScreenNow()
	local panel = _G.SettingsPanel
	local cat = panel and panel.GetCurrentCategory and panel:GetCurrentCategory()
	local up, seen = {}, {}
	for _, list in ipairs({ BACK, FORWARD }) do
		for _, each in ipairs(list) do
			for i = 1, 2 do
				local name = each[i]
				if not seen[name] then
					seen[name] = true
					if ns.PageOnScreen(name) then up[#up + 1] = name end
				end
			end
		end
	end
	return ("window %s, line %s, pages up: %s"):format(tostring(panel and panel:IsShown()),
		tostring(cat and cat.GetName and cat:GetName()), #up > 0 and table.concat(up, ", ") or "none")
end

-- Opens page, finds its link to want, checks it and clicks it. shot: one
-- screenshot of the page first. Returns the icon.
local function Walk(r, page, kind, want, shot, section)
	if not ns.PageMade(page) then
		r:Log(page .. ": not on this client, left out")
		return nil, true
	end
	ns.OpenOptions(page)
	r:Sleep(0.6)
	local icon = ShownLink(kind, want, page)
	if not icon then
		r:Verdict(false, ("%s: no tab to %s shown; %s"):format(page, want, ScreenNow()))
		return
	end
	local links = LinkIconsShown()
	local hits = r:Overlaps(icon, Panel())
	r:Verdict(links == 0 and #hits == 0, ("%s: a tab to %s, %d palettes or gears shown, covers %s"):format(page, want,
		links, #hits == 0 and "nothing" or table.concat(hits, ", ")))
	if shot then r:Shot(page, { behind = Panel() }) end
	-- (A HUD sub-tab: another one picked there first, out of sight, so a
	-- gear going by the last one picked lands wrong: the user, 2026-11-24.)
	if section and ns.OpenFramesSection then
		ns.OpenFramesSection(section == "highlight" and "units" or "highlight")
		ns.OpenOptions(page)
		r:Sleep(0.6)
	end
	icon:Click()
	r:Sleep(0.6)
	-- (A row's Style tab opens the look last picked there: any look, then.)
	local landed = ns.PageOnScreen(want)
	if not landed and ns.STYLE_PAGES and ns.STYLE_PAGES[want] then
		for look in pairs(ns.STYLE_PAGES) do landed = landed or ns.PageOnScreen(look) end
	end
	r:Verdict(landed, ("%s: clicked, %s on screen%s"):format(page, want, landed and "" or ("; " .. ScreenNow())))
	if section then
		local now = ns.FramesSectionOpen and ns.FramesSectionOpen()
		r:Verdict(now == section, ("%s: at its %s sub-tab (%s)"):format(page, section, tostring(now)))
		r:Shot(page .. " landed", { behind = Panel() })
	end
	return icon
end

ns.TestKit.Define({
	name = "stylelinks",
	key = "styleLinksTest",
	title = "Style links test",
	about = "every look's tab back to its feature's page, and each feature page's Style tab to its look",
	settings = { "letterboxStyle" },
	-- (Off since 2026-12-11: with the gamepad UI on, a page on another line opened from code bounces
	-- back to Cinematic (parked, engine rule forever.gamepad.opentocategory-bounces-back), 31 of
	-- run qdfc4's 42 FAILs. On before, as the run whose Minimap open froze, 2026-12-10.)
	gamepad = false,
	context = function()
		return ("style loaded %s, visions %s, atmosphere %s"):format(tostring(ns.ModuleLoaded and ns.ModuleLoaded("style")),
			tostring(ns.ModuleLoaded and ns.ModuleLoaded("visions")),
			tostring(ns.ModuleLoaded and ns.ModuleLoaded("atmosphere")))
	end,
	steps = {
		{ key = "back", title = "each Style page's gear", seconds = 110, run = function(r)
			if not (ns.STYLE_PAGES and ns.PageMade and ns.PageOnScreen) then return r:Fail("no looks: Style isn't loaded") end
			if ns.MakeLazyPages then ns.MakeLazyPages("stylelinks test") end
			local found, left = 0, 0
			for _, each in ipairs(BACK) do
				local icon, out = Walk(r, each[1], "settings", each[2], true, each[3])
				if icon then found = found + 1 elseif out then left = left + 1 end
			end
			r:Verdict(found + left == #BACK, ("%d of %d tabs back found and working, %d not on this client"):format(
				found, #BACK - left, left))
		end },
		{ key = "offcard", title = "a gear over an off card", seconds = 8, run = function(r)
			local key = ns.PageSwitchKey and ns.PageSwitchKey("Letterbox Style")
			if not key then return r:Skip("Letterbox Style has no switch") end
			r:Set(key, false)
			local icon = Walk(r, "Letterbox Style", "settings", "Letterbox", true)
			r:Verdict(icon ~= nil, "Letterbox Style off: its tab back still there, and it opens Letterbox")
		end },
		{ key = "forward", title = "each settings page's palette", seconds = 30, run = function(r)
			local found, left = 0, 0
			for _, each in ipairs(FORWARD) do
				local icon, out = Walk(r, each[1], "style", each[2], false)
				if icon then found = found + 1 elseif out then left = left + 1 end
			end
			r:Verdict(found + left == #FORWARD, ("%d of %d Style tabs found and working"):format(found, #FORWARD - left))
		end },
		-- Why a link to another settings line leaves the window on Cinematic
		-- with the gamepad UI on (run q225b: 39 of 42). The chain logged: our
		-- Settings.OpenToCategory call and its id (found in the list or not),
		-- SETTINGS_PANEL_OPEN, every SelectCategory in turn; then where it is
		-- at once, next frame, 0.5 s. Then two other ways: next frame, and
		-- the window shut first.
		{ key = "openprobe", title = "how a page on another line opens", handsOff = true, seconds = 30, run = function(r)
			local panel = _G.SettingsPanel
			if not (panel and panel.SelectCategory and Settings and Settings.OpenToCategory) then return r:Skip("no SettingsPanel") end
			local trail
			local function Name(cat) return tostring(type(cat) == "table" and cat.GetName and cat:GetName() or cat) end
			local function Note(text) if trail then trail[#trail + 1] = text end end
			if not ns.styleLinksProbeHooked then
				ns.styleLinksProbeHooked = true
				hooksecurefunc(Settings, "OpenToCategory", function(id)
					local list = panel:GetCategoryList()
					local found = list and list.GetCategory and list:GetCategory(id)
					ns.styleLinksProbeNote(("OpenToCategory(%s) found %s"):format(tostring(id), found and Name(found) or "NO"))
				end)
				hooksecurefunc(panel, "SelectCategory", function(_, cat) ns.styleLinksProbeNote("SelectCategory " .. Name(cat)) end)
				local watch = CreateFrame("Frame")
				watch:RegisterEvent("SETTINGS_PANEL_OPEN")
				watch:SetScript("OnEvent", function(_, _, id) ns.styleLinksProbeNote("SETTINGS_PANEL_OPEN " .. tostring(id)) end)
			end
			-- (Run qab3d: SelectCategory of the page ran, yet the line read Cinematic
			-- after; the list's own SetCurrentCategory is what every pick goes
			-- through, a callback the game captured at load too (OnCategorySelected
			-- > SettingsPanelMixin.SelectCategory, the gamepad's OnSmartNavSelect):
			-- each call and who made it, the stack cut to its Blizzard/our files.)
			if not ns.styleLinksProbeHooked2 then
				ns.styleLinksProbeHooked2 = true
				hooksecurefunc(panel:GetCategoryList(), "SetCurrentCategory", function(_, cat)
					local from = (debugstack(3, 10, 0) or ""):gsub("Interface[/\\]AddOns[/\\]", ""):gsub("%s*\n%s*", " < ")
					local nav = _G.SmartNavigation
					ns.styleLinksProbeNote(("SetCurrentCategory %s [focus %s; %s]"):format(Name(cat),
						tostring(nav and nav.IsInFocusGroup and nav:IsInFocusGroup()), from:sub(1, 700)))
				end)
			end
			ns.styleLinksProbeNote = Note
			local function Now() return Name(panel:GetCurrentCategory()) end
			r:Log(("gamepad UI %s"):format(tostring(ns.GamepadUIOn and ns.GamepadUIOn())))
			local ways = {
				{ "at once", function(page) ns.OpenOptions(page) end },
				{ "next frame", function(page) C_Timer.After(0, function() ns.OpenOptions(page) end) end },
				{ "shut first", function(page)
					ns.TestKit.CloseSettings()
					C_Timer.After(0, function() ns.OpenOptions(page) end)
				end },
			}
			local worked = {}
			for _, way in ipairs(ways) do
				for _, page in ipairs({ "Chat bubbles", "HUD:units", "Letterbox" }) do
					ns.OpenOptions("Unit Style")
					r:Sleep(0.6)
					trail = {}
					local before = Now()
					way[2](page)
					local atOnce = Now()
					r:Sleep(0)
					local nextFrame = Now()
					r:Sleep(0.5)
					local on = ns.PageOnScreen(page)
					r:Log(("%s, %s: from %s; at once %s, next frame %s, 0.5 s %s; on screen %s"):format(way[1], page,
						before, atOnce, nextFrame, Now(), tostring(on)))
					r:Log("  chain: " .. (#trail > 0 and table.concat(trail, " > ") or "nothing"))
					trail = nil
					if on then worked[way[1]] = (worked[way[1]] or 0) + 1 end
				end
			end
			r:Verdict(true, ("pages landed of 3: at once %d, next frame %d, shut first %d"):format(worked["at once"] or 0,
				worked["next frame"] or 0, worked["shut first"] or 0))
		end },
		-- Our links write nothing into the game's left list (BlockedLineTest's
		-- scan, as FavLinesTest's): a list written by us blocked every line of
		-- Escape > Options in a later fight, 1756 (known.lua settings-list-
		-- tainted-escape-options). Run qfd49: a line click from our code after
		-- the gamepad UI's bounce landed every link but added 3 fields here and
		-- 377 blocked lines (taken out again).
		{ key = "taint", title = "the links leave the left list clean", handsOff = true, seconds = 30, run = function(r)
			if not ns.SettingsTaintScan then return r:Skip("no taint scan (Dev/BlockedLineTest.lua)") end
			-- (Run qae14, gamepad UI off: 155 to 157 over the four, which ones not said. Since
			-- 2026-12-11 each open and each tab click scanned apart, the new fields' paths logged,
			-- and every line pick our code made (ns.PickSettingsCategory, menu.MarkLine's) counted.)
			local paths = {}
			local function ListTaint()
				local ok, total, groups, all = pcall(ns.SettingsTaintScan, "stylelinks", 0, function() end)
				if not ok or not total then return -1, -1 end
				local now = {}
				for _, path in ipairs(all or {}) do now[path] = true end
				local new = {}
				for path in pairs(now) do
					if not paths[path] then new[#new + 1] = path end
				end
				table.sort(new)
				paths = now
				return groups and groups["SettingsPanel.CategoryList"] or 0, total, new
			end
			local picks, realPick = 0, ns.PickSettingsCategory
			ns.PickSettingsCategory = function(...)
				picks = picks + 1
				r:Log(("    line picked by our code: %s"):format(tostring((select(2, ...) and select(2, ...).GetName)
					and select(2, ...):GetName() or select(2, ...))))
				return realPick(...)
			end
			ns.OpenOptions("Unit Style")
			r:Sleep(0.6)
			local before, allBefore = ListTaint()
			local last = before
			-- (Run q0a20: the tab clicks added none; an open added 2, our own line arrow's
			-- (Options.lua's button.cineToggle, toggle.cineHooked: painted on each of our lines
			-- with a fold toggle as it's first shown, since 2026-12-06). Counted apart.)
			local clickAdded, otherAdded, others = 0, 0, {}
			local function Note(what, click)
				local now, _, new = ListTaint()
				local listNew = 0
				for _, path in ipairs(new or {}) do
					if path:find("^SettingsPanel%.CategoryList") then
						listNew = listNew + 1
						-- (Our own line paint, Options.lua's: cineToggle, cineHooked, cineArrow and
						-- cineElbow, all named cine*. Run q0386: the two last were counted as others.)
						if not click and not path:find("%.cine%w+$") then
							otherAdded = otherAdded + 1
							others[#others + 1] = path
						end
					end
				end
				if click then clickAdded = clickAdded + math.max(now - last, 0) end
				r:Log(("  %s: left list %d (%+d), %d new field%s"):format(what, now, now - last, new and #new or 0,
					new and #new == 1 and "" or "s"))
				-- (Each new left-list path on its own line, 2026-12-11: run q0a20's list was cut at
				-- 600 characters. Only the left list's: q0386 logged 11000 lines of the whole panel.)
				for _, path in ipairs(new or {}) do
					if path:find("^SettingsPanel%.CategoryList") then r:Log("    new: " .. path) end
				end
				last = now
			end
			for _, each in ipairs({ { "Unit Style", "HUD:units" }, { "Letterbox Style", "Letterbox" },
					{ "Letterbox", "Letterbox Style" }, { "Bubble Style", "Chat bubbles" } }) do
				ns.OpenOptions(each[1])
				r:Sleep(0.6)
				Note(each[1] .. " opened")
				local tab = ShownLink(nil, each[2], each[1])
				if tab then
					tab:Click()
					r:Sleep(0.6)
				end
				Note(each[1] .. "'s tab to " .. each[2] .. (tab and " clicked" or " NOT FOUND"), true)
			end
			ns.PickSettingsCategory = realPick
			local after, allAfter = ListTaint()
			r:Verdict(before >= 0 and clickAdded == 0, ("the tab clicks add no tainted field to the left list (%d); our line picks %d")
				:format(clickAdded, picks))
			r:Verdict(before >= 0 and otherAdded == 0, ("the opens add none but our line paint's (cine*): %d other%s; "
				.. "the left list %d before, %d after (all looked at: %d, %d)"):format(otherAdded,
				others[1] and (" (" .. table.concat(others, "; "):sub(1, 300) .. ")") or "", before, after, allBefore, allAfter))
		end },
		-- A look off with its feature (the user 2026-12-11, Core.lua's LOOK_FEATURE): Action
		-- Bars' Show switch flipped off as its right-click does, Action Style reads off and its
		-- tab greys, and the bars' look is put right at once (the options' Refresh asks
		-- ns.LookFeaturesChanged and refreshes every look). Flipped back: on again. Offline:
		-- Tools/offline/lookfeature.lua (every look, every read).
		{ key = "lookfeature", title = "a look goes off with its feature", handsOff = true, seconds = 8, run = function(r)
			if not (ns.LookFeaturesChanged and ns.FlipPageSwitch and ns.ModuleLoaded("style")) then
				return r:Skip("Style not loaded, or no look-feature link")
			end
			r:Set("styleGeneral", true)
			r:Set("abStyle", true)
			r:Set("handleFrames", true)
			r:Set("showInBars", true)
			ns.OpenOptions("HUD:bars")
			r:Sleep(0.6)
			local refreshed, real = 0, ns.RefreshActionBarStyle
			ns.RefreshActionBarStyle = function(...)
				refreshed = refreshed + 1
				if real then return real(...) end
			end
			local onBefore = ns.StyleOn("abStyle")
			ns.FlipPageSwitch("HUD:bars")
			r:Sleep(0.3)
			local offNow, greyed, flippedTo = ns.StyleOn("abStyle"), ns.PageSwitchOff("Action Style"), ns.db.showInBars
			local refreshedOff = refreshed
			ns.FlipPageSwitch("HUD:bars")
			r:Sleep(0.3)
			ns.RefreshActionBarStyle = real
			r:Verdict(onBefore and flippedTo == false and not offNow and greyed and refreshedOff > 0,
				("Action Bars' Show off: Action Style %s (before %s), its tab %s, the bars' look refreshed %d time%s")
				:format(offNow and "ON" or "off", tostring(onBefore), greyed and "greyed" or "NOT greyed", refreshedOff,
					refreshedOff == 1 and "" or "s"))
			r:Verdict(ns.db.showInBars ~= false and ns.StyleOn("abStyle") and not ns.PageSwitchOff("Action Style")
				and refreshed > refreshedOff,
				("back on: Action Style %s, its tab %s, refreshed again %s"):format(ns.StyleOn("abStyle") and "on" or "OFF",
					ns.PageSwitchOff("Action Style") and "GREYED" or "not greyed", tostring(refreshed > refreshedOff)))
		end },
		{ key = "none", title = "no palette or gear on Style's own pages", seconds = 4, run = function(r)
			for _, page in ipairs(NONE) do
				if ns.PageMade(page) then
					ns.OpenOptions(page)
					r:Sleep(0.6)
					local shown = LinkIconsShown()
					r:Verdict(shown == 0, ("%s: no palette or gear (%d shown)"):format(page, shown))
				end
			end
		end },
		-- All Visions (Visions Style): Style General's tab since 2026-12-11, the user ("i dont
		-- think i like it here. should just be per vision", of Visions General's Style tab).
		{ key = "allvisions", title = "All Visions on Style > General, not Visions > General", handsOff = true,
			seconds = 6, run = function(r)
			if not (ns.ModuleLoaded("style") and ns.PageMade("Visions Style")) then
				return r:Skip("Style or Visions not loaded")
			end
			ns.OpenOptions("Visions General")
			r:Sleep(0.8)
			local general = ns.PageCanvas("Visions General")
			local tabs = general and general.content and general.content.pageTabs
			r:Verdict(ns.PageOnScreen("Visions General") and tabs == nil,
				("Visions General on screen %s, no tab row (%s)"):format(tostring(ns.PageOnScreen("Visions General")),
				tostring(tabs == nil)))
			r:Shot("Visions General, no Style tab", { behind = Panel() })
			ns.OpenOptions("Style General")
			r:Sleep(0.8)
			local tab = ShownLink(nil, "Visions Style", "Style General")
			local label = tab and tab.label and tab.label:GetText()
			local hits = tab and r:Overlaps(tab, Panel()) or {}
			r:Verdict(tab ~= nil and label == ns.L["All Visions"] and #hits == 0,
				("Style General: an All Visions tab shown (%s), covers %s"):format(tostring(label),
				#hits == 0 and "nothing" or table.concat(hits, ", ")))
			if not tab then return end
			tab:Click()
			r:Sleep(0.8)
			r:Verdict(ns.PageOnScreen("Visions Style"), "its click opens All Visions; " .. ScreenNow())
			r:Shot("Style General > All Visions", { behind = Panel() })
		end },
		-- What each settings page's open costs, in the order step 3 opens
		-- them. Step 3's Minimap open (after Tooltips) took one 19.4 s frame,
		-- the game stopping 21 of our loops ("insecure scripts exceeded
		-- execution limit", queue run 2026-12-10 15:28, gamepad UI on;
		-- known.lua script-limit-minimap-page). Offline the same open is
		-- 1.2M Lua instructions, no loop: so it's the game's side. The Dot
		-- names list measures each known name in a hidden tooltip
		-- (UI/NodeSweep.lua NameMeasure), counted here apart.
		{ key = "cost", title = "each settings page's open, timed", handsOff = true, seconds = 40, run = function(r)
			r:Log(("gamepad UI %s, Minimap page made before: %s"):format(tostring(ns.GamepadUIOn and ns.GamepadUIOn()),
				tostring(ns.PageMade and ns.PageMade("Minimap"))))
			local t0 = debugprofilestop()
			if ns.MakeLazyPages then ns.MakeLazyPages("stylelinks cost") end
			r:Log(("lazy pages made: %.0f ms"):format(debugprofilestop() - t0))
			local measured, measureMs = 0, 0
			local size = ns.DotNameSize
			if size then
				ns.DotNameSize = function(text)
					local s = debugprofilestop()
					local w, h = size(text)
					measured, measureMs = measured + 1, measureMs + debugprofilestop() - s
					return w, h
				end
			end
			local worst, worstPage = 0, nil
			for _, page in ipairs({ "Tooltips", "Minimap", "Minimap", "Letterbox", "Nameplates", "Chat bubbles",
				"Tooltips", "Minimap" }) do
				if ns.PageMade(page) then
					measured, measureMs = 0, 0
					-- (The page's own OnShow parts, as /cine debug pages times them:
					-- Options.lua PageShown fills ns.pageRun's look, refresh, fit
					-- and slowest controls. Run q2778: the first Minimap open was
					-- 19399 ms in this call, its name measures 10 ms of it.)
					local split = { name = page, started = debugprofilestop() }
					ns.pageRun = split
					local s = debugprofilestop()
					ns.OpenOptions(page)
					local call = debugprofilestop() - s
					if ns.pageRun == split then ns.pageRun = nil end
					local n, nMs = measured, measureMs
					r:Sleep(0) -- (the frame it's drawn in: the game's side of it)
					local frame = debugprofilestop() - s
					local inShow = (split.look or 0) + (split.refresh or 0) + (split.fit or 0)
					r:Log(("%s: open call %.0f ms (%d name(s) measured, %.0f ms), to the next frame %.0f ms"):format(
						page, call, n, nMs, frame))
					r:Log(("  its OnShow: look %s, refresh %s (controls %s; slowest: %s), fit %s; outside it %.0f ms"):format(
						split.look and ("%.0f"):format(split.look) or "-", split.refresh and ("%.0f"):format(split.refresh) or "-",
						tostring(split.controls), split.slowest ~= "" and tostring(split.slowest) or "-",
						split.fit and ("%.0f"):format(split.fit) or "-", call - inShow))
					if frame > worst then worst, worstPage = frame, page end
					r:Sleep(0.5)
				end
			end
			ns.DotNameSize = size
			r:Verdict(worst < 1000, ("the slowest open to its next frame: %s, %.0f ms (under 1 s wanted)"):format(
				tostring(worstPage), worst))
		end },
	},
})
