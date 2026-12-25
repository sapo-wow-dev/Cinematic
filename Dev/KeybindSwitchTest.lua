-- /cine debug keybindswitch: Keybinds as a tab of the Cinematic page's
-- Settings (2026-12-05, the user: "keybinds could go in a tab after
-- general?"; its own page in the left list before), one page of rows since
-- 2026-12-25 (a folder tab per section before). Nothing to do: it opens
-- Keybinds and says DONE. Steps:
--   1 onepage  Keybinds asked for (ns.OpenOptions, as links and favorites do):
--            the Settings > Keybinds tab shown, no page of its own; its rows,
--            none for the visions, cameras or scene keys, no switch on them;
--            an old tab's switch off: its keys off, the Turn keys back on
--            button shown, clicked they're on and it's gone; two shots
--            (PASS/FAIL)
--   2 profiles  Profiles asked for (2026-12-08, its own page before): no
--            page or left line of its own, Settings' 4th tab shown with no
--            switch, its two headings (Profiles, Customize) one under the
--            other with the cards and buttons between, the tab's frame down
--            to the Customize panel's end, the page scrolled to it; a shot
--            at the top, one scrolled down (PASS/FAIL)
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
	title = "Keybinds and Profiles tabs of Settings",
	about = "Keybinds opened: one page of rows, a button when keys are off; Profiles opened: one tab, two headings. Nothing to do",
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
				and rows[#rows] == "CINEMATIC_TOGGLETOOLTIPS", ("%d rows, General first, the tooltip key last: %s"):format(#rows, list))
			r:Verdict(not (list:find("CINEMATIC_VISION_", 1, true) or list:find("CINEMATIC_CAM", 1, true)
				or list:find("CUSTOMTRIGGER", 1, true)), "no vision, camera or scene key rows")
			local body = button:GetParent():GetParent()
			r:Verdict(body:IsVisible() and #Switches(body) == 0, ("rows shown, no switch on them (%d)"):format(#Switches(body)))
			r:Verdict(not button:IsShown(), "every key on: no Turn keys back on button")
			r:Shot("Keybinds, one page", { behind = SettingsPanel })
			r:Sleep(1)
			ns.db[TAB .. 4] = false
			local host = body:GetParent()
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
		{ key = "profiles", title = "Profiles opened: the Settings tab, two headings", run = function(r)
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
			-- Its tab after General, picked, no switch (a right-click flips nothing).
			local tabs = ns.settingsSubTabs or {}
			local tab = tabs[4]
			local text = tab and tab.label and tab.label:GetText()
			r:Verdict(tab ~= nil and tab:IsVisible() and tab.flipKey == nil and text == L["Profiles"],
				("Settings' 4th tab: %s, %s, switch %s (none wanted)"):format(tostring(text),
				tab and (tab:IsVisible() and "shown" or "NOT SHOWN") or "NOT MADE", tostring(tab and tab.flipKey)))
			local heads, parts = ns.profileHeads, ns.profileParts
			if not (heads and parts) then return r:Fail("the tab's body wasn't made (ns.profileHeads, ns.profileParts)") end
			local pick, custom = heads[1], heads[2]
			r:Verdict(pick:IsVisible() and custom:IsVisible() and pick:GetText() == L["Profiles"]
				and custom:GetText() == L["Customize"], ("headings: %q %s, %q %s"):format(tostring(pick:GetText()),
				pick:IsVisible() and "shown" or "NOT SHOWN", tostring(custom:GetText()), custom:IsVisible() and "shown" or "NOT SHOWN"))
			-- One under the other: the cards' box and buttons between them, the
			-- Customize panel under its heading, the tab's frame down to its end
			-- (else the page can't scroll to it).
			local lastBottom, customTop = parts.lastButton:GetBottom(), custom:GetTop()
			local panelTop, panelBottom = parts.customize:GetTop(), parts.customize:GetBottom()
			local hostBottom = parts.host:GetBottom()
			r:Verdict(lastBottom and customTop and pick:GetBottom() > parts.box:GetTop() and customTop < lastBottom - 10,
				("Customize %.0f px under the last button (more than 10 wanted), Profiles heading over the cards' box %s"):format(
				(lastBottom or 0) - (customTop or 0), tostring(pick:GetBottom() > parts.box:GetTop())))
			r:Verdict(panelTop and panelTop < custom:GetBottom() and parts.customize:IsVisible(),
				("Customize panel %s, its top %.0f px under its heading"):format(
				parts.customize:IsVisible() and "shown" or "NOT SHOWN", (custom:GetBottom() or 0) - (panelTop or 0)))
			r:Verdict(hostBottom and panelBottom and hostBottom <= panelBottom + 1,
				("the tab's frame reaches the panel's end: %.0f px past it (0 or more wanted)"):format(
				(panelBottom or 0) - (hostBottom or 0)))
			r:Shot("the Profiles tab, top", { behind = SettingsPanel })
			r:Sleep(1)
			-- Scrolled to the bottom: the Customize panel all on the page.
			local canvas = ns.settingsCanvases and ns.settingsCanvases.CineMode
			local scroll = canvas and canvas.scroll
			if scroll and scroll.GetVerticalScrollRange then
				scroll:SetVerticalScroll(scroll:GetVerticalScrollRange())
				r:Sleep(0.5)
				local _, bottom = scroll:GetTop(), scroll:GetBottom()
				r:Verdict(bottom and parts.customize:GetBottom() and parts.customize:GetBottom() >= bottom - 1,
					("scrolled down: the panel's end %.0f px over the window's (0 or more wanted)"):format(
					(parts.customize:GetBottom() or 0) - (bottom or 0)))
				r:Shot("the Profiles tab, scrolled to Customize", { behind = SettingsPanel })
				scroll:SetVerticalScroll(0)
			else
				r:Log("no scroll frame on the Cinematic page: the scrolled check skipped")
			end
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end },
	},
})
