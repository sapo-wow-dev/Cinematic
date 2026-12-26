-- /cine debug keybindswitch: Keybinds and Profile as views of the Cinematic
-- page's Settings (UI/SettingsPage.lua, 2026-12-26; tabs of it before).
-- Nothing to do: it opens
-- Keybinds and says DONE. Steps:
--   1 onepage  Keybinds asked for (ns.OpenOptions, as links and favorites do):
--            the Keybinds view shown, no page of its own; its rows,
--            none for the visions, cameras or scene keys, no switch on them;
--            an old tab's switch off: its keys off, the Turn keys back on
--            button shown, clicked they're on and it's gone; two shots
--            (PASS/FAIL)
--   2 profiles  Profiles asked for (2026-12-08, its own page before): no
--            page or left line of its own, the Profile view shown: a row a
--            profile, the active one alone ticked, New profile, Import and
--            Backups on it, nothing colliding; < Settings goes back; a shot
--            (PASS/FAIL)
--   3 back   Settings from the Overview's line, kept as the window shuts
--            and opens, the Overview after another page (PASS/FAIL)
--   4 lines  Settings' first view: each line opened in turn, + More, a key
--            group, the rule editor opened from + Your own rule: nothing
--            colliding or cut, the Language list there; a shot each (PASS/FAIL)
-- Into CinematicDB.keybindSwitchTestLog. Dev copy only.
local _, ns = ...

-- Every switch toggle under frame (a header switch: .knob and .key).
local function Switches(frame, found)
	found = found or {}
	for _, child in ipairs({ frame:GetChildren() }) do
		if child.knob and type(child.key) == "string" then found[#found + 1] = child end
		Switches(child, found)
	end
	return found
end

ns.TestKit.Define({
	name = "keybindswitch",
	key = "keybindSwitchTest",
	title = "Cinematic > Settings, one page",
	about = "Keybinds, Profile and every line of Settings opened, looked at and shot. Nothing to do",
	files = { "UI/SettingsPage.lua", "UI/CardKit.lua" },
	settings = { "exitByRow", "cineExitAlways", "offWhileMoving", "calmTime", "fadeOutTime", "keyGroups", "frameRules" },
	gamepad = false, -- (the mouse's settings window)
	steps = {
		{ key = "onepage", title = "Keybinds opened: one page of rows, the keys-off button", run = function(r)
			if not ns.OpenOptions then return r:Fail("no ns.OpenOptions") end
			-- (An old tab's switch, as a player who turned Cameras off has it; put back by the kit.)
			local TAB = "tabOn:Keybinds:"
			for n = 1, 6 do r:Set(TAB .. n, true) end
			pcall(ns.OpenOptions, "Keybinds")
			r:Sleep(1)
			r:Verdict(not (ns.settingsCanvases and ns.settingsCanvases.Keybinds),
				"no Keybinds page of its own (a tab of Cinematic > Settings)")
			local rows, button = ns.keybindRows, ns.keybindsOffButton
			if not (rows and button) then return r:Fail("Keybinds' rows weren't made (ns.keybindRows, ns.keybindsOffButton)") end
			local list = table.concat(rows, ", ")
			r:Verdict(rows[1] == "CINEMATIC_TOGGLE" and list:find("CINEMATIC_PINFRAME", 1, true) ~= nil
				and rows[#rows] == "CINEMATIC_RELOAD", ("%d rows, Toggle CineMode first, Reload the UI last: %s"):format(#rows, list))
			r:Verdict(not (list:find("CINEMATIC_VISION_", 1, true) or list:find("CINEMATIC_CAM", 1, true)
				or list:find("CUSTOMTRIGGER", 1, true)), "no vision, camera or scene key rows")
			local host = ns.settingsTab.views.keys
			local body = host.body
			r:Verdict(body:IsVisible() and #Switches(body) == 0, ("rows shown, no switch on them (%d)"):format(#Switches(body)))
			r:Verdict(not button:IsShown(), "every key on: no Turn keys back on button")
			r:Shot("Keybinds, one page", { behind = SettingsPanel })
			r:Sleep(1)
			ns.db[TAB .. 4] = false
			host:Hide()
			host:Show()
			r:Sleep(0.3)
			r:Verdict(button:IsVisible() and not Cinematic_KeyOn("CINEMATIC_CAM_COZY") and Cinematic_KeyOn("CINEMATIC_TOGGLE"),
				"the old Cameras tab off: its keys off, the others on, the button shown")
			r:Shot("Keybinds, some keys off: the button on top", { behind = SettingsPanel })
			button:Click()
			r:Sleep(0.3)
			r:Verdict(not button:IsShown() and Cinematic_KeyOn("CINEMATIC_CAM_COZY"), "clicked: the keys on, the button gone")
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end },
		-- (Profiles, the same move, 2026-12-08: "add a tab after General for
		-- profiles?", "One tab, two headings".)
		{ key = "profiles", proven = "keybindswitch q36a6, both clients: the Profile view, a row a profile, back", title = "Profiles opened: the Settings tab, two headings", run = function(r)
			if not ns.OpenOptions then return r:Fail("no ns.OpenOptions") end
			local L = ns.L
			pcall(ns.OpenOptions, "Profiles")
			r:Sleep(1)
			r:Verdict(not (ns.settingsCanvases and ns.settingsCanvases.Profiles),
				"no Profiles page of its own (a tab of Cinematic > Settings)")
			-- No line in the left list.
			local root = ns.settingsCategory
			local line
			for _, c in ipairs(root and root.GetSubcategories and root:GetSubcategories() or {}) do
				local name = c.GetName and c:GetName() or c.name
				if name == L["Profiles"] then line = name end
			end
			r:Verdict(root ~= nil and line == nil, ("left list: %s"):format(root and (line and "a Profiles line STILL THERE"
				or "no Profiles line") or "no Cinematic line found"))
			local views, parts = ns.settingsTab and ns.settingsTab.views, ns.profileParts
			if not (views and parts) then return r:Fail("the view wasn't made (ns.settingsTab, ns.profileParts)") end
			local view = views.profile
			r:Verdict(view:IsVisible() and not views.home:IsShown(), "the Profile view shown, Settings' first one away")
			local shown, ticked, tickedName = 0, 0, nil
			for _, row in ipairs(parts.rows) do
				if row:IsVisible() then shown = shown + 1 end
				if row:IsVisible() and row.check:IsShown() then ticked, tickedName = ticked + 1, row.name end
			end
			r:Verdict(shown == #ns.ProfileNames(), ("a row a profile: %d of %d"):format(shown, #ns.ProfileNames()))
			r:Verdict(ticked == 1 and tickedName == ns.ActiveProfile(), ("%d ticked: %s"):format(ticked, tostring(tickedName)))
			r:Verdict(parts.foot.new:IsVisible() and parts.foot.import:IsVisible() and parts.foot.backups:IsVisible(),
				"New profile, Import and Backups under them")
			local lines, n = ns.TestSteps.Collisions(view.P.cards[1].frame)
			for i = 1, math.min(#lines, 6) do r:Log("  card: " .. lines[i]) end
			r:Verdict(n > 0 and #lines == 0, ("the card: %d things looked at, %d collide"):format(n, #lines))
			r:Shot("the Profile view", { behind = SettingsPanel })
			r:Sleep(1)
			view.back:Click()
			r:Sleep(0.3)
			r:Verdict(views.home:IsVisible() and not view:IsShown(), "< Settings: back on the first view")
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end },
		{ key = "back", proven = "keybindswitch q36a6, both clients: the line, shut and opened, another page", title = "Settings from its line, the window shut and opened, another page", run = function(r)
			-- (The game's window hides and shows its last page as it opens: q65bd's links ended on the Overview.)
			ns.OpenCineModeOverview()
			r:Sleep(1)
			local canvas, tab = ns.settingsCanvases.CineMode, ns.settingsTab
			local home = tab and tab.views.home
			local list, line = canvas.hubLists and canvas.hubLists[1], nil
			for _, row in ipairs(list and list.overviewRows or {}) do
				if row.name:GetText() == ns.L["Settings"] then line = row end
			end
			if not (home and line and line:IsVisible()) then return r:Fail("no Settings line on the Overview") end
			r:Verdict(not home:IsVisible(), "the Overview first, Settings not up")
			line:Click()
			r:Sleep(0.5)
			r:Verdict(home:IsVisible(), "the Overview's Settings line: Settings on screen")
			ns.TestKit.CloseSettings()
			r:Sleep(0.5)
			ns.OpenOptions()
			r:Sleep(0.7)
			r:Verdict(home:IsVisible(), "the window shut and opened: still Settings")
			ns.OpenOptions("Help")
			r:Sleep(0.7)
			r:Verdict(not canvas:IsVisible(), "another page picked: that one shows")
			ns.OpenOptions()
			r:Sleep(0.7)
			r:Verdict(canvas:IsVisible() and not home:IsVisible(), "Cinematic picked again: its Overview")
			ns.TestKit.CloseSettings()
		end },
		{ key = "lines", proven = "keybindswitch q36a6, both clients: every line, More, the rule editor, a key group", title = "Settings: every line opened", run = function(r)
			r:Set("exitByRow", false)
			r:Set("offWhileMoving", true)
			r:Set("calmTime", 30)
			r:Set("fadeOutTime", 1.7) -- (Fading says Custom)
			ns.OpenCineModeSettings()
			r:Sleep(1)
			local tab = ns.settingsTab
			local view = tab and tab.views.home
			if not (view and view:IsVisible()) then return r:Fail("Settings' first view isn't on screen") end
			r:Verdict((tonumber(view:GetEffectiveAlpha()) or 0) > 0.9, "the view at full strength, no card over it")
			local P = view.P
			local function Look(P2, name)
				r:Sleep(0.4)
				local bad = 0
				for _, card in ipairs(P2.cards) do
					if card.frame:IsVisible() then
						local lines = ns.TestSteps.Collisions(card.frame, { inside = card.frame, slack = 2 })
						bad = bad + #lines
						for i = 1, math.min(#lines, 5) do r:Log("  " .. name .. ": " .. lines[i]) end
					end
				end
				r:Verdict(bad == 0, name .. ": nothing collides or is cut (" .. bad .. ")")
				r:Shot(name, { behind = SettingsPanel })
				r:Sleep(1)
			end
			Look(P, "Settings")
			local own
			for _, card in ipairs(P.cards) do
				for _, row in ipairs(card.lines) do
					if row.sub and not card.more then
						P.Open(row, true)
						Look(P, "Settings, " .. row.label)
						if P.ownRule:IsVisible() then own = row end
						P.Open(row, false)
					end
				end
			end
			P.moreOpen = true
			P.Layout()
			P.Reveal(P.moreCard, P.moreButton)
			Look(P, "Settings, More")
			P.moreOpen = false
			P.Layout()
			-- (+ Your own rule: the editor over the window, closed blank it leaves nothing.)
			if own and ns.GRID_MENUS then
				P.Open(own, true)
				r:Sleep(0.3)
				P.ownRule.add:Click()
				r:Sleep(0.5)
				local editor = _G.CinematicRuleEditor
				r:Verdict(editor and editor:IsVisible(), "+ Your own rule opens the rule editor")
				r:Shot("the rule editor from Settings", { behind = SettingsPanel })
				r:Sleep(1)
				if editor then editor:Hide() end
				r:Sleep(0.3)
				r:Verdict(not ns.db.exitByRow and P.ownRule.add:IsVisible(), "closed blank: no rule made")
				P.Open(own, false)
			else
				r:Verdict(not ns.GRID_MENUS, "Your own rule: missing only with no rule editor")
			end
			-- (Keybinds, all of them, with a key group: its name box, frames, x and key on one row.)
			local groups = {}
			for i, group in ipairs(ns.db.keyGroups or {}) do groups[i] = group end
			r:Set("keyGroups", groups)
			ns.AddKeyGroup("Raid bars")
			ns.ShowKeybindsTab()
			r:Sleep(0.5)
			local K = tab.views.keys.P
			Look(K, "Keybinds")
			K.moreKeys.more:Click()
			Look(K, "Keybinds, More and a key group")
			K.moreKeys.more:Click()
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end },
	},
})
