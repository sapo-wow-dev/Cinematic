-- /cine debug overview: the Overview page (UI/OverviewPage.lua, 2026-12-17,
-- Tools/menu-simplify-plan.md): the Cinematic page's first tab, a CineMode card
-- and a tile each for Interface, Camera, Atmosphere and Visions. Nothing to do:
-- it opens the page and says DONE. Steps:
--   1 page   Overview tab picked (ns.OpenCineModeOverview): shown, no line in the
--            left list, the CineMode card and a tile each (Interface, Camera,
--            Atmosphere, Visions) made; each row's Off/On painted as its page's
--            switch is (ns.PageSwitchOff); a shot (PASS/FAIL)
--   2 flip   a row of a free page (one not held by its hub's General switch)
--            pressed: its page's switch follows and nothing else saved changes;
--            pressed back; a shot of each
--   3 open   "Open »" on a tile and a row's name: each opens its page and the
--            Overview goes (PASS/FAIL)
--   4 eyes   the demo eyes (UI/DemoEye.lua): the Screen Effects row's eye plays the
--            vignette, the Settings window faded and a Stop notice up; Stop brings the
--            window back; closing the settings mid-demo ends it (PASS/FAIL, two shots)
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

-- The tiles' first row of a page nobody holds (nil: none this client has).
local function FreeRow(canvas)
	for _, tile in ipairs(canvas.overviewTiles or {}) do
		for _, row in ipairs(tile.rows) do
			local state = row.state
			if state and not state.held and not state.fixed and state.hasSwitch then return tile, row end
		end
	end
end

ns.TestKit.Define({
	name = "overview",
	key = "overviewTest",
	title = "Overview page",
	about = "Opens Cinematic > Overview: its card and tiles, a row flipped and put back, Open » and a name. Nothing to do",
	gamepad = false, -- (the mouse's settings window)
	steps = {
		{ key = "page", title = "Overview opened: first line, card, four tiles", run = function(r)
			local L = ns.L
			if not (ns.OpenOptions and ns.MakeOverviewInto and ns.OpenCineModeOverview) then return r:Fail("no ns.OpenOptions or Overview tab") end
			pcall(ns.OpenCineModeOverview)
			r:Sleep(1)
			local canvas = OverviewBody()
			r:Verdict(canvas ~= nil and canvas:IsVisible(), ("the page is %s"):format(canvas and (canvas:IsVisible() and "shown" or "NOT SHOWN") or "NOT MADE"))
			if not canvas then return end
			local root = ns.settingsCategory
			local first
			for _, c in ipairs(root and root.GetSubcategories and root:GetSubcategories() or {}) do
				first = first or (c.GetName and c:GetName() or c.name)
			end
			r:Verdict(first ~= L["Overview"], ("no Overview line under Cinematic: the first is %s"):format(tostring(first)))
			local tiles = canvas.overviewTiles or {}
			r:Verdict(#tiles >= 3 and canvas.overviewCard ~= nil, ("the card and %d tiles made (3 or more wanted)"):format(#tiles))
			local wrong = {}
			for _, tile in ipairs(tiles) do
				for _, row in ipairs(tile.rows) do
					local state = row.state
					local want = state and state.on and not state.held and not ns.PageSwitchOff(row.name) or false
					if not state or row.segment.painted ~= want then wrong[#wrong + 1] = row.name end
				end
			end
			r:Verdict(#wrong == 0, ("every row painted as its page's switch is: %s"):format(#wrong == 0 and "yes" or table.concat(wrong, ", ")))
			r:Shot("the Overview page", { behind = SettingsPanel })
		end },
		{ key = "flip", title = "A row flipped and put back", run = function(r)
			pcall(ns.OpenCineModeOverview) -- (alone, step 1 hasn't opened it)
			r:Sleep(1)
			local canvas = OverviewBody()
			if not canvas then return r:Fail("no Overview page") end
			local _, row = FreeRow(canvas)
			if not row then return r:Skip("no row of a free page here (all held)") end
			local was = ns.PageSwitchOff(row.name)
			-- (The page's own switch first, for the saved keys it moves; a page's
			-- switch may be several keys, so the row must move the same set.)
			local snap = Snapshot()
			ns.FlipPageSwitch(row.name)
			r:Sleep(0.3)
			local want = Changed(snap, Snapshot())
			ns.FlipPageSwitch(row.name)
			r:Sleep(0.3)
			r:Verdict(ns.PageSwitchOff(row.name) == was, ("%s: its own switch flipped and put back"):format(row.name))
			snap = Snapshot()
			row.segment:GetScript("OnClick")(row.segment) -- (its switch: a click flips it)
			r:Sleep(0.5)
			local changed = Changed(snap, Snapshot())
			r:Verdict(ns.PageSwitchOff(row.name) == not was and table.concat(changed, ",") == table.concat(want, ","),
				("%s's row: the page's switch %s, saved changes %s (the page's own switch: %s)"):format(row.name,
				ns.PageSwitchOff(row.name) == not was and "followed" or "DID NOT FOLLOW",
				#changed == 0 and "none" or table.concat(changed, ","), #want == 0 and "none" or table.concat(want, ",")))
			r:Shot(("%s flipped"):format(row.name), { behind = SettingsPanel })
			row.segment:GetScript("OnClick")(row.segment)
			r:Sleep(0.5)
			r:Verdict(ns.PageSwitchOff(row.name) == was, ("%s put back"):format(row.name))
			local cine = canvas.overviewCine
			r:Verdict(cine ~= nil and cine.switch.painted == (ns.IsCineModeOn() and true or false),
				("the CineMode card's switch painted for CineMode %s"):format(ns.IsCineModeOn() and "on" or "off"))
		end },
		-- The Visions heading (B171, B172, 2026-12-25): Range Vision on Always, the rest held: Mixed, its tooltip
		-- naming them; CineMode picked: all twelve held, Range and Craft Vision stop as CineMode goes off and come
		-- back with it, their pages still usable. Offline twin: Tools/offline/rangecraftcine.lua.
		{ key = "visionscine", title = "Visions heading: Mixed, CineMode; Range and Craft Vision follow", seconds = 25, run = function(r)
			pcall(ns.OpenCineModeOverview) -- (first: ns.OutsideTicksOf is made with the page, q58f0)
			r:Sleep(1)
			local keys = { "visionsAll", "handleRangeHint", "craftVision", "rollWindow" }
			for _, tick in ipairs(ns.OutsideTicksOf and ns.OutsideTicksOf("Visions General") or {}) do keys[#keys + 1] = tick end
			if #keys ~= 16 then return r:Fail(("%d ticks in the heading, 12 wanted"):format(#keys - 4)) end
			for i, key in ipairs(keys) do r:Set(key, i <= 4 or key == "outsideCineRange") end
			if not ns.TestSteps.Cine(r, false) then return end
			pcall(ns.OpenCineModeOverview)
			r:Sleep(1)
			local canvas = OverviewBody()
			local head
			for _, tile in ipairs(canvas and canvas.overviewTiles or {}) do
				if tile.def.general == "Visions General" then head = tile.generalRow end
			end
			if not (head and head.drop) then return r:Fail("no Visions dropdown") end
			local L = ns.L
			canvas.overviewPaint()
			r:Verdict(head.drop.label:GetText() == L["Mixed"], ("Range Vision on Always, the rest held: reads %s"):format(tostring(head.drop.label:GetText())))
			head.drop:GetScript("OnEnter")(head.drop)
			r:Shot("the Visions heading on Mixed, its tooltip up", { behind = SettingsPanel })
			head.drop:GetScript("OnLeave")(head.drop)
			ns.OutsideApply(head.state, head.ticks, 2)
			canvas.overviewPaint()
			r:Sleep(0.5)
			r:Verdict(head.drop.label:GetText() == L["CineMode"], ("CineMode picked: reads %s"):format(tostring(head.drop.label:GetText())))
			r:Verdict(not ns.RangeHintOn() and not ns.Setting("craftVision") and not ns.Setting("rollWindow"),
				"CineMode off: Range, Craft and Roll Vision are held")
			for _, page in ipairs({ "Range Vision", "Craft Vision" }) do
				ns.OpenOptions(page)
				r:Sleep(1)
				r:Shot(page .. "'s page with CineMode off: not greyed", { behind = SettingsPanel })
			end
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			if not ns.TestSteps.Cine(r, true) then return end
			r:Verdict(ns.RangeHintOn() and ns.Setting("craftVision") and ns.Setting("rollWindow") and true or false,
				"CineMode on: all three are back")
			if not ns.TestSteps.Cine(r, false) then return end
			r:Verdict(not ns.RangeHintOn() and not ns.RangeHint.State().watching, "CineMode off again: Range Vision sleeps")
		end },
		{ key = "open", title = "Open » and a row's name", run = function(r)
			pcall(ns.OpenCineModeOverview)
			r:Sleep(1)
			local canvas = OverviewBody()
			if not canvas then return r:Fail("no Overview page") end
			local tile = canvas.overviewTiles and canvas.overviewTiles[2] or canvas.overviewTiles and canvas.overviewTiles[1]
			if not tile then return r:Fail("no tile") end
			tile.open:GetScript("OnClick")(tile.open)
			r:Sleep(1)
			r:Verdict(not canvas:IsVisible(), ("%s's Open »: the Overview went, its hub opened (%s)"):format(tile.def.label,
				canvas:IsVisible() and "STILL SHOWN" or "gone"))
			r:Shot(("%s opened from Open »"):format(tile.def.label), { behind = SettingsPanel })
			pcall(ns.OpenCineModeOverview)
			r:Sleep(1)
			local row = tile.rows[1]
			if row then
				row.goes:GetScript("OnClick")(row.goes)
				r:Sleep(1)
				r:Verdict(not canvas:IsVisible(), ("%s's name: its page opened, the Overview went"):format(row.name))
			end
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end },
		-- The Tint section (2026-12-18): Atmosphere's tile shows Tint (the tint's own page, with Show in) as
		-- the section's line, Zones and Color tint indented under it, then the Visuals heading; the name opens
		-- the Time of day page; the page's sidebar line sits under a Tint section ahead of Visuals.
		{ key = "tint", title = "Tint section: its line, Zones and Color tint under it, the sidebar", run = function(r)
			pcall(ns.OpenCineModeOverview)
			r:Sleep(1)
			local canvas = OverviewBody()
			if not canvas then return r:Fail("no Overview page") end
			local atmo
			for _, tile in ipairs(canvas.overviewTiles or {}) do
				if tile.def.hub == "Atmosphere" then atmo = tile end
			end
			if not atmo then return r:Skip("no Atmosphere tile here") end
			local at, twin = {}, nil
			for _, row in ipairs(atmo.rows) do
				if row.twin then twin = row else at[row.name] = row end
			end
			local lead, zones, look, box = at["Tint"], at["Tint Zones"], at["Tint Style"], at["Letterbox"]
			r:Verdict(lead and twin and zones and look and box, "the Tint, Time of day, Zones, Color tint and Letterbox rows are made")
			if not (lead and twin and zones and look and box) then return end
			r:Verdict(lead.frame:IsShown() and twin.frame:IsShown() and zones.frame:IsShown() and look.frame:IsShown(),
				"the four rows show")
			r:Verdict(twin.text:GetText() == ns.L["Time of day"] and twin.drop == nil and twin.eye == nil,
				"the Time of day row reads Time of day, a plain pill, no dropdown or eye")
			r:Verdict(lead.text:GetText() == ns.L["Tint"], ("the line reads Tint (%s)"):format(tostring(lead.text:GetText())))
			r:Verdict((lead.drop == nil or not lead.drop:IsShown()) and lead.segment:IsShown(),
				"the Tint line is a plain pill (2026-12-18: the header's dropdown is the one Always)")
			local top = function(row) return row.frame:GetTop() end
			r:Verdict(top(lead) > top(twin) and top(twin) > top(zones) and top(zones) > top(look) and top(look) > top(box),
				("top to bottom: Tint, Time of day, Zones, Color tint, then Letterbox (%s, %s, %s, %s, %s)"):format(top(lead) or "?", top(twin) or "?", top(zones) or "?", top(look) or "?", top(box) or "?"))
			local x = function(row) return row.icon:GetLeft() end
			r:Verdict(x(zones) > x(lead) and x(look) == x(zones) and x(twin) == x(zones), ("Time of day, Zones and Color tint indented under Tint (%s, %s, %s, %s)"):format(x(lead) or "?", x(twin) or "?", x(zones) or "?", x(look) or "?"))
			r:Verdict(zones.head and not zones.head.frame:IsShown() and look.head and not look.head.frame:IsShown(), "no heading drawn over Zones")
			r:Verdict(box.head and box.head.frame:IsShown() and box.head.frame:GetTop() < top(look), "the Visuals heading is under Color tint")
			r:Shot("Overview: Atmosphere's Tint section", { behind = SettingsPanel })
			lead.goes:GetScript("OnClick")(lead.goes)
			r:Sleep(1)
			r:Verdict(not canvas:IsVisible(), "a click on Tint opens its page (the Time of day page)")
			r:Shot("Atmosphere > Time of day, the left list under its Tint section", { behind = SettingsPanel })
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end },
		-- The eye under a real mouse (2026-12-18, the user: "i cant click the eyes"; the eyes step below runs the
		-- eye's OnClick directly, which skips the game's mouse routing). No cursor to move here, so what the
		-- routing reads is checked: which of the name button and the eye is on top (strata, then level), that
		-- both take the mouse, that the eye sits inside the name button's area and is whole. Read for every
		-- eye of every row (the user's was Letterbox), the numbers in each line.
		{ key = "eyemouse", title = "Demo eyes under a real mouse: stacking, mouse on, rect, per row", seconds = 8,
			run = function(r)
				pcall(ns.OpenCineModeOverview)
				r:Sleep(1)
				local canvas = OverviewBody()
				if not canvas then return r:Fail("no Overview page") end
				canvas.overviewPaint()
				local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
				local count, letter = 0, nil
				for _, tile in ipairs(canvas.overviewTiles or {}) do
					for _, row in ipairs(tile.rows) do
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
				pcall(ns.OpenCineModeOverview)
				r:Sleep(1)
				local canvas = OverviewBody()
				if not canvas then return r:Fail("no Overview page") end
				r:Set("screenEffectsPage", true)
				r:Set("visualEffects", true)
				r:Set("vignette", true)
				r:Set("vignetteStrength", 60)
				local count, screen = 0, nil
				for _, tile in ipairs(canvas.overviewTiles or {}) do
					for _, row in ipairs(tile.rows) do
						if row.eye then count = count + 1 end
						if row.name == "Screen Effects" then screen = row end
					end
				end
				r:Verdict(count >= 8, ("%d rows have an eye (8 or more wanted)"):format(count))
				r:Verdict(screen ~= nil and screen.eye ~= nil, "the Screen Effects row has its eye")
				if not (screen and screen.eye) then return end
				canvas.overviewPaint()
				local eye = screen.eye
				-- Hover (the user 2026-12-18: the eye replaces the icon while the mouse is on the row): no real
				-- mouse here, so the row's own enter and leave scripts are run.
				r:Verdict(not eye:IsShown() and screen.icon:IsShown(), "at rest: the icon shows, the eye is hidden")
				r:Shot("the Overview at rest: icons, no eyes", { behind = SettingsPanel })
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
				r:Verdict(ns.ShowMeRunning("screenEffects") and ns.EffectPreviewing("vignette"), "the vignette demo plays")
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
				pcall(ns.OpenCineModeOverview)
				r:Sleep(1)
				r:Verdict(SettingsPanel:GetAlpha() == before, ("reopened: the window is whole (%.2f)"):format(SettingsPanel:GetAlpha()))
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			end },
		-- The Interface > Combat rows' eyes (2026-12-18, the user: a demo for each row, like the Unit Frames
		-- one; ShowMe.lua ROW_HOVER): each row's eye played from its row. Per row: its blocked line, its
		-- groups' frames on screen, then the demo's phases: faded, the pointer on the group (a shot there),
		-- faded again, ended. Party & Raid with no group plays its mock party. A row the game keeps off the
		-- screen (Gamepad without a gamepad, Personal Resources off) must say why, not play.
		{ key = "combat", title = "Combat rows' eyes: Personal Resources, Party & Raid, Gamepad Frames, Buffs & Debuffs", seconds = 60,
			run = function(r)
				pcall(ns.OpenCineModeOverview)
				r:Sleep(1)
				local canvas = OverviewBody()
				if not canvas then return r:Fail("no Overview page") end
				canvas.overviewPaint()
				local rowOf = {}
				for _, tile in ipairs(canvas.overviewTiles or {}) do
					for _, row in ipairs(tile.rows) do rowOf[row.name] = row end
				end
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
