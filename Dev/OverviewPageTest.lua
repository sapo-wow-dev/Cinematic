-- /cine debug overview: the Overview (UI/OverviewPage.lua, one page since 2026-12-25; Tools/overview-one-page-plan.md)
-- and the areas' lists. Nothing to do: it opens the pages, presses their controls and says DONE. Steps:
--   page     the Overview: a line each for Interface, Camera, Atmosphere, Visions and Settings, no tab row, each area's
--            choice lit as its switch and ticks say, every word whole, nothing past the card; a shot
--   pick     Visions: Always, Off, CineMode pressed: lit, saved, nothing else saved
--   apart    the player's case: Visions on CineMode, Roll Vision on Always, picked in the Visions list's own dropdown;
--            named on the Overview; CineMode off: Roll Vision runs, the rest are held; on: all run
--   lists    the four areas' pages: the area's choice by the title, rows whole; Interface's two columns filled down, its
--            menu Off and CineMode only; Camera's Auto Cams switch flips cameraAuto and back; shots
--   leftlist one line an area, none under it, lit for each of its pages; the path ends at the area on its own page; an
--            old group's name (Visions/Combat) opens the area
--   settings Settings and back; Favorites' line with a favorite, none without
--   eyemouse, eyes, combat  the demo eyes, on the lists' rows
-- Offline twin: Tools/offline/overview.lua. Ledger: Tools/tests/overview-page.md.
-- Into CinematicDB.overviewTest. Dev copy only.
local _, ns = ...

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

-- The Overview tab's body, once the Cinematic page has made it (nil before).
local function OverviewBody()
	local main = ns.settingsCanvases and ns.settingsCanvases.CineMode
	return main and main.hubLists and main.hubLists[1]
end

-- The Overview opened: its body and its lines by area (nil: the step failed).
local function Open(r)
	pcall(ns.OpenCineModeOverview)
	r:Sleep(1)
	local canvas = OverviewBody()
	if not (canvas and canvas.overviewRows and canvas:IsVisible()) then r:Fail("the Overview isn't shown") return end
	local rows = {}
	for _, row in ipairs(canvas.overviewRows) do rows[row.area and row.area.general or row.name:GetText()] = row end
	return canvas, rows
end
local function Press(r, button)
	button:GetScript("OnClick")(button)
	r:Sleep(0.4)
end
-- Every saved key an area's choices write, put back at the test's end; start: the ticks' value here.
local function Hold(r, general, start)
	local allowed = { [ns.PageSwitchKey(general)] = true }
	r:Set(ns.PageSwitchKey(general), true)
	for _, tick in ipairs(ns.OutsideTicksOf(general) or {}) do
		allowed[tick] = true
		r:Set(tick, start)
	end
	return allowed
end
-- A list's rows with an eye, as { name, frame, goes, icon, eye }: its page opened first.
local function EyeRows(r, page, hub)
	pcall(ns.OpenOptions, page)
	r:Sleep(1)
	local list, rows, byName = ns.hubCardsMade and ns.hubCardsMade[hub], {}, {}
	for _, card in ipairs(list and list:IsVisible() and list.cards or {}) do
		local row = { name = card.entry.open, frame = card, goes = card, icon = card.picture, eye = card.eye }
		rows[#rows + 1], byName[row.name] = row, row
	end
	return rows, byName
end

ns.TestKit.Define({
	name = "overview",
	key = "overviewTest",
	title = "Overview page",
	about = "Opens Cinematic's Overview and the areas' lists, presses their choices and puts them back. Nothing to do",
	gamepad = false, -- (the mouse's settings window)
	steps = {
		{ key = "page", title = "Overview: five lines, no tabs, choices as saved", run = function(r)
			local L = ns.L
			local canvas, rows = Open(r)
			if not canvas then return end
			local main = ns.settingsCanvases.CineMode
			local tabs, listed = 0, nil
			for _, button in ipairs(main.tabButtonsOf or {}) do if button:IsShown() then tabs = tabs + 1 end end
			for _, c in ipairs(ns.settingsCategory and ns.settingsCategory.GetSubcategories and ns.settingsCategory:GetSubcategories() or {}) do
				local name = c.GetName and c:GetName() or c.name
				if name == L["Settings"] or name == L["Overview"] then listed = name end
			end
			r:Verdict(tabs == 0 and listed == nil, ("no tab row (%d tabs), no Overview or Settings line in the left list (%s)"):format(tabs, tostring(listed)))
			local wrong, cut = {}, {}
			for _, area in ipairs(ns.OVERVIEW_AREAS) do
				local row = rows[area.general]
				if not (row and row:IsVisible()) then
					wrong[#wrong + 1] = area.label .. " not shown"
				else
					local pick = ns.AreaPicked(area.general)
					if row.seg.pick ~= pick then wrong[#wrong + 1] = ("%s lit %s, saved %s"):format(area.label, tostring(row.seg.pick), tostring(pick)) end
					if #row.seg.buttons ~= (area.cineOnly and 2 or 3) then wrong[#wrong + 1] = area.label .. " has " .. #row.seg.buttons .. " choices" end
					if row.name:IsTruncated() or row.apart:IsShown() and row.apart:IsTruncated() then cut[#cut + 1] = area.label end
					if row.name:GetRight() and row.seg:GetLeft() and row.name:GetLeft() + row.name:GetStringWidth() > row.seg:GetLeft() then
						cut[#cut + 1] = area.label .. " under its choices"
					end
				end
			end
			r:Verdict(#wrong == 0, "each area's choice lit as saved: " .. (#wrong == 0 and "yes" or table.concat(wrong, "; ")))
			r:Verdict(#cut == 0 and rows[L["Settings"]] ~= nil, "every word whole, Settings the last line: " .. (#cut == 0 and "yes" or table.concat(cut, "; ")))
			r:Shot("the Overview", { behind = SettingsPanel })
		end },
		{ key = "pick", title = "Visions: Always, Off, CineMode pressed", run = function(r)
			local allowed = Hold(r, "Visions General", false)
			local canvas, rows = Open(r)
			if not canvas then return end
			local seg, ticks = rows["Visions General"].seg, ns.OutsideTicksOf("Visions General")
			local function On() local n = 0 for _, tick in ipairs(ticks) do if ns.GetDB()[tick] then n = n + 1 end end return n end
			local snap = Snapshot()
			for _, each in ipairs({ { 3, #ticks }, { 1, #ticks }, { 3, #ticks }, { 2, 0 } }) do
				Press(r, seg.buttons[each[1]])
				r:Verdict(seg.pick == each[1] and On() == each[2] and ns.PageSwitchOff("Visions General") == (each[1] == 1),
					("choice %d pressed: %s lit, %d of %d Visions Always, Visions %s"):format(each[1], tostring(seg.pick), On(), #ticks,
						ns.PageSwitchOff("Visions General") and "off" or "on"))
				if each[1] == 3 then r:Shot("Visions on Always", { behind = SettingsPanel }) end
			end
			local other = {}
			for _, key in ipairs(Changed(snap, Snapshot())) do if not allowed[key] then other[#other + 1] = key end end
			r:Verdict(#other == 0, "nothing else saved: " .. (#other == 0 and "yes" or table.concat(other, ", ")))
		end },
		{ key = "apart", title = "Visions on CineMode, Roll Vision on Always", seconds = 30, run = function(r)
			Hold(r, "Visions General", false)
			for _, key in ipairs({ "rollWindow", "craftVision", "handleRangeHint" }) do r:Set(key, true) end
			if not ns.TestSteps.Cine(r, false) then return end
			local _, rows = EyeRows(r, "Visions General", "Visions")
			local drop = rows["Roll Vision"] and rows["Roll Vision"].frame.control
			if not drop then return r:Fail("no Roll Vision dropdown") end
			Press(r, drop)
			local menu = ns.choiceMenu
			r:Verdict(menu and menu:IsVisible() and menu.items[3]:IsVisible(), "its menu is open, with Always")
			local gap = menu and ns.TestSteps.Num(menu:GetTop()) and menu:GetTop() * menu:GetEffectiveScale() - drop:GetBottom() * drop:GetEffectiveScale()
			r:Verdict(gap ~= nil and gap <= 0.5 and gap > -8, ("the menu is right under it (%s)"):format(tostring(gap)))
			r:Shot("Roll Vision's menu open", { behind = SettingsPanel })
			Press(r, menu.items[3])
			r:Verdict(not menu:IsShown() and ns.GetDB().outsideCineRoll == true and drop.pick == 3, "Always picked: saved, shown, the menu gone")
			local canvas, lines = Open(r)
			if not canvas then return end
			local line = lines["Visions General"]
			r:Verdict(line.seg.pick == 2 and line.apart:IsVisible() and (line.apart:GetText() or ""):find(ns.L["Roll Vision"], 1, true) ~= nil,
				("the Overview: choice %s lit, under it %s"):format(tostring(line.seg.pick), tostring(line.apart:GetText())))
			r:Shot("the Overview naming Roll Vision", { behind = SettingsPanel })
			r:Verdict(ns.Setting("rollWindow") and not ns.Setting("craftVision") and not ns.RangeHintOn(),
				"CineMode off: Roll Vision runs, Craft and Range Vision are held")
			ns.TestKit.CloseSettings()
			if not ns.TestSteps.Cine(r, true) then return end
			r:Verdict(ns.Setting("rollWindow") and ns.Setting("craftVision") and ns.RangeHintOn() and true or false, "CineMode on: all three run")
			if not ns.TestSteps.Cine(r, false) then return end
			r:Verdict(ns.Setting("rollWindow") and not ns.RangeHintOn(), "CineMode off again: Roll Vision alone")
		end },
		{ key = "lists", title = "The areas' pages: the choice by the title, rows whole", seconds = 25, run = function(r)
			for _, area in ipairs(ns.OVERVIEW_AREAS) do
				local rows, byName = EyeRows(r, area.general, area.hub)
				-- (Interface's page is the HUD page's, by its own name: q4594 looked for HUD:hud.)
				local canvas = ns.settingsCanvases[area.general] or area.cineOnly and ns.settingsCanvases["Standard Frames"]
				local content = canvas and canvas.content
				local drop = content and content.areaDrop
				r:Verdict(drop ~= nil and drop:IsVisible() and drop.pick == ns.AreaPicked(area.general),
					("%s: its choice by the title reads %s"):format(area.label, drop and tostring(drop.label:GetText()) or "NOT MADE"))
				local bad, lefts, firsts, panel = {}, {}, {}, SettingsPanel
				for _, row in ipairs(rows) do
					local card = row.frame
					if card.name:IsTruncated() then bad[#bad + 1] = row.name .. " cut" end
					if math.abs(card:GetHeight() - 36) > 0.01 then bad[#bad + 1] = row.name .. " " .. card:GetHeight() .. " high" end
					if card.control and card.control.label and card.control.label:IsTruncated() then bad[#bad + 1] = row.name .. "'s choice cut" end
					local mark = card.control or card.dot
					if mark and mark:GetLeft() and card.name:GetLeft() + card.name:GetStringWidth() > mark:GetLeft() then
						bad[#bad + 1] = row.name .. " under its switch"
					end
					if card:GetRight() > panel:GetRight() or card:GetBottom() < panel:GetBottom() then bad[#bad + 1] = row.name .. " past the window" end
					local left = math.floor(card:GetLeft() + 0.5)
					if not lefts[left] then lefts[left] = true firsts[#firsts + 1] = row.name end
				end
				r:Verdict(#rows > 0 and #bad == 0, ("%s: %d rows whole: %s"):format(area.label, #rows, #bad == 0 and "yes" or table.concat(bad, "; ")))
				if area.cineOnly then
					r:Verdict(#firsts == 2 and firsts[2] == "Nameplates", "Interface: two columns, starting at " .. table.concat(firsts, " and "))
				else
					r:Verdict(#firsts == 1, area.label .. ": " .. #firsts .. " column")
				end
				r:Shot(area.label .. "'s page", { behind = SettingsPanel })
				if area.cineOnly and drop then
					Press(r, drop)
					local menu = ns.choiceMenu
					r:Verdict(menu and menu:IsVisible() and menu.items[2]:IsVisible() and not (menu.items[3] and menu.items[3]:IsShown()), "Interface's menu: Off and CineMode only")
					r:Shot("Interface's menu open", { behind = SettingsPanel })
					if menu then menu:Hide() end
				end
				local auto = byName["Camera/Cameras"]
				if area.hub == "Camera" then
					local switch = auto and auto.frame.dot
					if not switch then
						r:Fail("no switch on Auto Cams' row")
					else
						r:Set("cameraModes", true)
						r:Set("cameraAuto", true)
						ns.RefreshOptions()
						r:Sleep(0.3)
						local snap = Snapshot()
						Press(r, switch)
						local changed = Changed(snap, Snapshot())
						r:Verdict(ns.GetDB().cameraAuto == false and #changed == 1, "Auto Cams' switch: off, saved: " .. table.concat(changed, ", "))
						Press(r, switch)
						r:Verdict(ns.GetDB().cameraAuto == true, "and on again")
					end
				end
			end
		end },
		{ key = "leftlist", title = "The left list: one line an area, lit for its pages", seconds = 12, run = function(r)
			local L, panel = ns.L, SettingsPanel
			local tops, under = {}, {}
			for _, top in ipairs(ns.settingsCategory:GetSubcategories()) do
				tops[#tops + 1] = top:GetName()
				for _, kid in ipairs(top:GetSubcategories() or {}) do under[#under + 1] = top:GetName() .. " > " .. kid:GetName() end
			end
			r:Verdict(#under == 0, ("%d lines (%s), under them: %s"):format(#tops, table.concat(tops, ", "), #under == 0 and "none" or table.concat(under, ", ")))
			for _, each in ipairs({ { "HUD:hud", "UI Manager", "Interface" }, { "Nameplate Names", "UI Manager", "Interface", "Names" },
				{ "Visions/Combat", "Visions", "Visions" }, { "Heal Vision", "Visions", "Visions", "Heal Vision" },
				{ "UI Manager/Combat", "UI Manager", "Interface" }, { "Cameras", "Camera", "Camera" },
				{ "Shoulder Cam", "Camera", "Camera", "Shoulder Cam" } }) do
				ns.OpenOptions(each[1])
				r:Sleep(0.7)
				local want = L["Cinematic"] .. " > " .. L[each[3]] .. (each[4] and " > " .. L[each[4]] or "")
				local path = table.concat(ns.TestHubPath(each[2]) or {}, " > ")
				local lit = panel:GetCurrentCategory()
				lit = lit and lit:GetName()
				r:Verdict(path == want and lit == L[each[3]], ("%s opens %s, %s lit"):format(each[1], path, tostring(lit)))
			end
			r:Shot("Shoulder Cam, Camera lit in the left list", { behind = panel })
			-- An area's line clicked from one of its pages: the area's own page again.
			ns.OpenOptions("Nameplate Names")
			r:Sleep(0.7)
			local list, clicked = panel:GetCategoryList(), false
			list.ScrollBox:ForEachFrame(function(button)
				local data = button.GetElementData and button:GetElementData()
				local category = data and data.data and data.data.category
				if not clicked and category and category:GetName() == L["Interface"] then
					clicked = true
					button:Click("LeftButton")
				end
			end)
			r:Sleep(0.7)
			local path = table.concat(ns.TestHubPath("UI Manager") or {}, " > ")
			r:Verdict(clicked and path == L["Cinematic"] .. " > " .. L["Interface"], ("Interface's line clicked from Names (%s): %s"):format(tostring(clicked), path))
		end },
		{ key = "settings", title = "Settings and back, Favorites' line", run = function(r)
			local canvas, rows = Open(r)
			if not canvas then return end
			local main = ns.settingsCanvases.CineMode
			Press(r, rows[ns.L["Settings"]])
			r:Verdict(not canvas:IsVisible() and main.backLink:IsVisible() and ns.settingsTab.views.home:IsVisible(), "Settings opened, < Cinematic over it")
			r:Shot("Settings, < Cinematic over it", { behind = SettingsPanel })
			Press(r, main.backLink)
			r:Verdict(canvas:IsVisible() and not main.backLink:IsVisible(), "< Cinematic: the Overview again")
			local had = ns.HasFavorites()
			r:Verdict(canvas.overviewFavorites:IsShown() == had, ("Favorites' line %s, with %s favorites"):format(had and "there" or "not there", had and "some" or "no"))
			if not had then
				ns.SetFavorite("Roll Vision", true)
				r:Sleep(0.4)
				r:Verdict(canvas.overviewFavorites:IsVisible(), "one starred: its line is there at once")
				ns.SetFavorite("Roll Vision", false)
				r:Sleep(0.4)
				r:Verdict(not canvas.overviewFavorites:IsShown(), "taken off: the line is gone")
			end
		end },
		-- The eye under a real mouse (2026-12-18, the user: "i cant click the eyes"; the eyes step below runs the
		-- eye's OnClick directly, which skips the game's mouse routing). No cursor to move here, so what the
		-- routing reads is checked: which of the name button and the eye is on top (strata, then level), that
		-- both take the mouse, that the eye sits inside the name button's area and is whole. Read for every
		-- eye of every row (the user's was Letterbox), the numbers in each line.
		{ key = "eyemouse", title = "Demo eyes under a real mouse: stacking, mouse on, rect, per row", seconds = 8,
			run = function(r)
				local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
				local count, letter = 0, nil
				for _, page in ipairs({ { "HUD:hud", "UI Manager" }, { "Effects", "Atmosphere" }, { "Visions General", "Visions" } }) do
					for _, row in ipairs((EyeRows(r, page[1], page[2]))) do
						local eye, goes = row.eye, row.goes
						if row.name == "Letterbox" then letter = row end
						if eye and goes then
							count = count + 1
							-- (Shown as the mouse on the row shows it, so the rects are real.)
							goes:GetScript("OnEnter")(goes)
							local eStrata, gStrata = STRATA[eye:GetFrameStrata()] or 0, STRATA[goes:GetFrameStrata()] or 0
							local eLevel, gLevel = eye:GetFrameLevel(), goes:GetFrameLevel()
							local ex, ey = eye:GetCenter()
							local gl, gb, gw, gh = goes:GetRect()
							local inside = ex and gl and ex >= gl and ex <= gl + gw and ey >= gb and ey <= gb + gh
							local on = eStrata > gStrata or (eStrata == gStrata and eLevel > gLevel)
							r:Verdict(on and eye:IsMouseEnabled() and goes:IsMouseEnabled() and inside and eye:IsShown() and eye:GetWidth() >= 10,
								("%s: eye %s/%d over name button %s/%d (on top %s), mouse on eye %s name %s, centre inside %s, eye shown %s, %dpx, parent %s")
								:format(row.name, eye:GetFrameStrata(), eLevel, goes:GetFrameStrata(), gLevel, tostring(on),
									tostring(eye:IsMouseEnabled()), tostring(goes:IsMouseEnabled()), tostring(inside and true or false),
									tostring(eye:IsShown()), eye:GetWidth(), tostring(eye:GetParent() == row.frame)))
							goes:GetScript("OnLeave")(goes)
						end
					end
				end
				r:Verdict(count >= 8, ("%d eyes read (8 or more wanted)"):format(count))
				r:Verdict(letter ~= nil and letter.eye ~= nil, "Letterbox has its eye (the user's row)")
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			end },
		-- The demo eyes (2026-12-18, UI/DemoEye.lua; Tools/overview-eyes-plan.md): the eye on the
		-- Screen Effects row plays the vignette with the Settings window faded and a Stop notice up;
		-- Stop brings the window back; closing the settings mid-demo ends it too.
		{ key = "eyes", title = "Demo eyes: the vignette played from its row, Stop, then the settings closed mid-demo", seconds = 14,
			run = function(r)
				r:Set("screenEffectsPage", true)
				r:Set("visualEffects", true)
				r:Set("vignette", true)
				r:Set("vignetteStrength", 60)
				local _, rows = EyeRows(r, "Effects", "Atmosphere")
				local screen = rows["Screen Effects"]
				r:Verdict(screen ~= nil and screen.eye ~= nil, "the Screen Effects row has its eye")
				if not (screen and screen.eye) then return end
				local eye = screen.eye
				-- Hover (the user 2026-12-18: the eye replaces the icon while the mouse is on the row): no real
				-- mouse here, so the row's own enter and leave scripts are run.
				r:Verdict(not eye:IsShown() and screen.icon:IsShown(), "at rest: the icon shows, the eye is hidden")
				r:Shot("Atmosphere's list at rest: icons, no eyes", { behind = SettingsPanel })
				screen.goes:GetScript("OnEnter")(screen.goes)
				r:Sleep(0.5)
				r:Verdict(eye:IsShown() and not screen.icon:IsShown(), "row entered: the eye shows in the icon's place")
				r:Shot("a row hovered: its eye in the icon's place", { behind = SettingsPanel })
				screen.goes:GetScript("OnLeave")(screen.goes)
				r:Verdict(not eye:IsShown() and screen.icon:IsShown(), "row left: the icon is back")
				local before = SettingsPanel:GetAlpha()
				r:Verdict(eye.blocked == nil, ("the vignette's eye is free (%s)"):format(tostring(eye.blocked)))
				eye:GetScript("OnClick")(eye)
				r:Sleep(1)
				r:Verdict(ns.ShowMeRunning("screenEffects") and ns.atmosphereDemoLook.vignette > 0, "the vignette is up, the first of its three")
				r:Verdict(SettingsPanel:GetAlpha() < before, ("the Settings window is faded (%.2f from %.2f)"):format(SettingsPanel:GetAlpha(), before))
				local notice = ns.DemoNotice and ns.DemoNotice()
				r:Verdict(notice ~= nil and notice:IsShown(), ("the notice with Stop is up (%s)"):format(notice and notice.title:GetText() or "none"))
				r:Verdict(eye:IsShown() and not screen.icon:IsShown(), "playing: the row keeps its eye with the mouse away")
				r:Shot("the vignette playing, window faded")
				if notice then notice.stop:GetScript("OnClick")(notice.stop) end
				r:Sleep(0.5)
				r:Verdict(not ns.ShowMeRunning("screenEffects") and SettingsPanel:GetAlpha() == before and not (notice and notice:IsShown()),
					("Stop: it ended, the window is back (%.2f), the notice gone"):format(SettingsPanel:GetAlpha()))
					r:Verdict(not eye:IsShown() and screen.icon:IsShown(), "Stop: the icon is back")
				-- Closing the settings while it plays ends it, and the window is back when reopened.
				eye:GetScript("OnClick")(eye)
				r:Sleep(1)
				r:Verdict(ns.ShowMeRunning("screenEffects"), "played again")
				ns.TestKit.CloseSettings()
				r:Sleep(1)
				r:Verdict(not ns.ShowMeRunning("screenEffects"), "closing the settings ended it")
				pcall(ns.OpenOptions, "Effects")
				r:Sleep(1)
				r:Verdict(SettingsPanel:GetAlpha() == before, ("reopened: the window is whole (%.2f)"):format(SettingsPanel:GetAlpha()))
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			end },
		-- Atmosphere's seven demos (2026-12-26, Atmosphere/AtmosphereDemos.lua), CineMode on, as it's played: each from its
		-- row's eye, moved on to the moments worth a shot; Audio's volume read as it fades, your settings back after.
		{ key = "atmodemos", title = "Atmosphere's seven demos, from their rows' eyes, CineMode on", seconds = 45, handsOff = true,
			run = function(r)
				local MOMENTS = {
					{ "Tint", { { 1.8, "Dawn" }, { 11, "Night" } } },
					{ "Tint Zones", { { 5.7, "Swamp and jungle" }, { 9.6, "Deep twilight" } } },
					{ "Tint Style", { { 5.6, "Dusk gradient" }, { 9.6, "Dreamy" } } },
					{ "Letterbox", {} },
					{ "Weather", { { 1.2, "Rain" }, { 6.8, "Snow, frost" }, { 9.8, "Sandstorm" } } },
					{ "Screen Effects", { { 1.2, "Vignette strong" }, { 3, "Vignette yours" }, { 4.8, "Glow strong" }, { 8.4, "Haze strong" } } },
					{ "Audio", {} },
				}
				r.cineAllowed = true
				local was = ns.IsCineModeOn()
				if not was then _G.Cinematic_ToggleCineMode() end
				r:Sleep(1)
				local _, rows = EyeRows(r, "Effects", "Atmosphere")
				r:Verdict(rows["Graphics+"] ~= nil and rows["Graphics+"].eye == nil, "Graphics Boost has no eye")
				local music, volume = GetCVar("Sound_EnableMusic"), GetCVar("Sound_MusicVolume")
				r:Log(("CineMode %s, music %s at %s"):format(tostring(ns.IsCineModeOn()), tostring(music), tostring(volume)))
				for _, each in ipairs(MOMENTS) do
					local name, row = each[1], rows[each[1]]
					local eye = row and row.eye
					if not eye then
						r:Fail(name .. ": no eye")
					else
						eye:Update()
						if eye.blocked then
							r:Fail(name .. ": greyed: " .. tostring(eye.blocked))
						else
							eye:GetScript("OnClick")(eye)
							r:Sleep(0.3)
							local notice = ns.DemoNotice()
							r:Verdict(ns.ShowMeRunning(eye.demo) and SettingsPanel:GetAlpha() == 0 and notice and notice:IsShown(),
								("%s: plays, the window at %.2f, the notice up"):format(name, SettingsPanel:GetAlpha()))
							for _, moment in ipairs(each[2]) do
								ns.AtmosphereDemoAt(moment[1])
								r:Sleep(0.15)
								r:Shot(name .. ": " .. moment[2], { before = 0.3 })
								local right = notice:GetRight()
								local last = notice.steps[#ns.DemoSteps[eye.demo]()]
								r:Verdict(right and last:GetRight() and last:GetRight() < notice.stop:GetLeft()
									and (not notice.says:IsShown() or last:GetRight() <= notice.says:GetLeft()) and not notice.says:IsTruncated(),
									("%s: the notice's words fit (%s)"):format(name, tostring(notice.says:GetText())))
							end
							if name == "Letterbox" then
								r:Sleep(4)
								r:Shot("Letterbox: the bars", { before = 0.3 })
							elseif name == "Audio" then
								local least, most = 1, 0
								for i = 1, 30 do
									r:Sleep(0.15)
									local now = tonumber(GetCVar("Sound_MusicVolume")) or 0
									least, most = math.min(least, now), math.max(most, now)
									if i == 22 then r:Shot("Audio: the wave", { before = 0.3 }) end
								end
								r:Verdict(most > least or tonumber(volume) == 0, ("Audio: the game's music volume moved, %.2f to %.2f"):format(least, most))
							end
							ns.StopShowMe()
							r:Sleep(0.4)
							r:Verdict(SettingsPanel:GetAlpha() == 1 and not notice:IsShown(), name .. ": stopped, the window back")
						end
					end
				end
				r:Verdict(GetCVar("Sound_EnableMusic") == music and GetCVar("Sound_MusicVolume") == volume,
					("your music as it was: %s at %s"):format(tostring(GetCVar("Sound_EnableMusic")), tostring(GetCVar("Sound_MusicVolume"))))
				if not was then _G.Cinematic_ToggleCineMode() end
				r.cineAllowed = nil
				ns.TestKit.CloseSettings()
			end },
		-- The Interface > Combat rows' eyes (2026-12-18, the user: a demo for each row, like the Unit Frames
		-- one; ShowMe.lua ROW_HOVER): each row's eye played from its row. Per row: its blocked line, its
		-- groups' frames on screen, then the demo's phases: faded, the pointer on the group (a shot there),
		-- faded again, ended. Party & Raid with no group plays its mock party. A row the game keeps off the
		-- screen (Gamepad without a gamepad, Personal Resources off) must say why, not play.
		{ key = "combat", title = "Combat rows' eyes: Personal Resources, Party & Raid, Gamepad Frames, Buffs & Debuffs", seconds = 60,
			run = function(r)
				local _, rowOf = EyeRows(r, "HUD:hud", "UI Manager")
				local SHOWN = { prd = true, party = true, raid = true, gamepad = true, buffs = true }
				for _, group in ipairs(ns.GetHoverGroups and ns.GetHoverGroups() or {}) do
					if SHOWN[group.preset] then
						local up = {}
						for _, key in ipairs(group.members or {}) do
							for _, entry in ipairs(ns.managed or {}) do
								if entry.row == key and entry.frame and entry.frame.IsVisible and entry.frame:IsVisible() then up[#up + 1] = key break end
							end
						end
						r:Log(("group %s: %s, %d members, on screen: %s"):format(group.preset, group.off and "OFF" or "on",
							#(group.members or {}), #up > 0 and table.concat(up, ",") or "none"))
					end
				end
				for _, each in ipairs({ { "HUD:prd", "mouseoverPrd" }, { "HUD:party", "mouseoverParty" },
					{ "Gamepad", "mouseoverGamepad" }, { "HUD:buffs", "mouseoverBuffs" } }) do
					local row, demo = rowOf[each[1]], each[2]
					if not row then
						r:Log(each[1] .. ": no row on this client")
					else
						r:Verdict(row.eye ~= nil and row.eye.demo == demo, ("%s has its eye (%s)"):format(each[1], demo))
						if row.eye then
							row.goes:GetScript("OnEnter")(row.goes)
							row.eye:Update()
							local blocked = row.eye.blocked
							r:Log(("%s: eye blocked = %s"):format(demo, tostring(blocked)))
							if blocked then
								r:Verdict(type(blocked) == "string" and #blocked > 5, ("%s blocked, and says why: %s"):format(demo, tostring(blocked)))
								row.goes:GetScript("OnLeave")(row.goes)
							else
								row.eye:GetScript("OnClick")(row.eye)
								r:Sleep(3.6)
								local phase, pointer, spot, art, rect = ns.MouseoverDemoState()
								r:Log(("%s: phase %s, pointer %s, spot %s, art %s, rect %s, mock party %s"):format(demo, tostring(phase),
									tostring(pointer), tostring(spot), tostring(art), tostring(rect), tostring(ns.MockPartyShown and ns.MockPartyShown())))
								r:Verdict(ns.ShowMeRunning(demo) and phase == 2 and pointer, ("%s: the pointer is on the group in the middle phase (phase %s)"):format(demo, tostring(phase)))
								-- (Where the pointer is against what it should be on: the screen, and for Buffs the first icon
								-- shown; Party & Raid with no group: the mock party, up. q8a9e: the pointer on a corner, then
								-- on the middle of BuffFrame, and no mock party.)
								local pointerFrame = ns.MouseoverPointer and ns.MouseoverPointer()
								local Steps = ns.TestSteps
								local left = pointerFrame and Steps.Num(pointerFrame:GetLeft())
								local top = pointerFrame and Steps.Num(pointerFrame:GetTop())
								r:Verdict(left ~= nil and top ~= nil and left >= 0 and left < UIParent:GetWidth() - 8 and top > 8,
									("%s: the pointer is inside the screen (%s, %s of %.0f x %.0f)"):format(demo, tostring(left), tostring(top),
										UIParent:GetWidth(), UIParent:GetHeight()))
								if demo == "mouseoverParty" and not IsInGroup() then
									r:Verdict(ns.MockPartyShown and ns.MockPartyShown(), "mouseoverParty: no group, so the mock party is up")
								end
								if demo == "mouseoverBuffs" and ns.ForEachBuffIcon then
									local icon
									ns.ForEachBuffIcon(function(button) if not icon and button:IsShown() then icon = button end end)
									local il, ib, iw, ih = 0, 0, 0, 0
									if icon then il, ib, iw, ih = icon:GetRect() end
									r:Log(("first buff icon: %s"):format(icon and ("rect %.0f, %.0f, %.0f x %.0f"):format(il, ib, iw, ih) or "none shown"))
									local scale = icon and icon:GetEffectiveScale() / UIParent:GetEffectiveScale() or 1
									r:Verdict(icon ~= nil and left ~= nil and left >= il * scale - 4 and left <= (il + iw) * scale + 4,
										"mouseoverBuffs: the pointer is on the first buff icon, across")
								end
								r:Shot(demo .. ": the pointer on the group", { behind = pointerFrame })
								r:WaitFor("Waiting for the demo to end", { handsOff = true, check = function() return not ns.ShowMeRunning(demo) end })
								r:Verdict(not (ns.MockPartyShown and ns.MockPartyShown()), demo .. ": ended, no mock party left up")
								r:Verdict(SettingsPanel:GetAlpha() > 0.9, ("%s: the Settings window is back (%.2f)"):format(demo, SettingsPanel:GetAlpha()))
								row.goes:GetScript("OnLeave")(row.goes)
							end
						end
					end
				end
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			end },
	},
})
