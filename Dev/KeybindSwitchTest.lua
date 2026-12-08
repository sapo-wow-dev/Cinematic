-- /cine debug keybindswitch: Keybinds as a tab of the Cinematic page's
-- Settings (2026-12-05, the user: "keybinds could go in a tab after
-- general?"; its own page in the left list before), each of its sections a
-- folder tab of its own (2026-12-06, the user: "make each section in keybinds
-- a tab"; headings one under another between). Nothing to do: it opens
-- Keybinds and says DONE. Steps:
--   1 tabs   Keybinds asked for (ns.OpenOptions, as links and favorites do):
--            the Settings > Keybinds tab shown, no page of its own; each
--            section's tab picked in turn: its rows shown, no other
--            section's, no switch on its rows, the tab on one row inside the
--            line under them; still a container (its tabOn key saved), a
--            right-click on its tab flipping that key (put back); a shot of
--            the tab (PASS/FAIL)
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
	about = "Keybinds opened: each section a tab with its switch; Profiles opened: one tab, two headings. Nothing to do",
	gamepad = false, -- (the mouse's settings window)
	steps = {
		{ key = "tabs", title = "Keybinds opened, each section's tab picked", run = function(r)
			if not ns.OpenOptions then return r:Fail("no ns.OpenOptions") end
			pcall(ns.OpenOptions, "Keybinds")
			r:Sleep(1)
			r:Verdict(not (ns.settingsCanvases and ns.settingsCanvases.Keybinds),
				"no Keybinds page of its own (a tab of Cinematic > Settings)")
			local sections = ns.keybindSections
			if not (sections and sections[1] and ns.PickKeybindsSection) then
				return r:Fail("Keybinds' sections or their tabs weren't made (ns.keybindSections, ns.PickKeybindsSection)")
			end
			local firstTab = sections[1].tabButton
			local top = firstTab and select(2, firstTab:GetCenter())
			for i, section in ipairs(sections) do
				ns.PickKeybindsSection(i)
				r:Sleep(0.2)
				local tab = section.tabButton
				local others = 0
				for n, each in ipairs(sections) do
					if n ~= i and each.body:IsVisible() then others = others + 1 end
				end
				local y = tab and select(2, tab:GetCenter())
				local oneRow = top and y and math.abs(y - top) <= 4
				r:Verdict(tab ~= nil and tab:IsVisible() and section.body:IsVisible() and others == 0 and oneRow,
					("%s: tab %s, its rows %s, other sections shown %d (0 wanted), %s"):format(section.tab,
					tab and (tab:IsVisible() and "shown" or "NOT SHOWN") or "NOT MADE",
					section.body:IsVisible() and "shown" or "NOT SHOWN", others,
					oneRow and "on the tabs' row" or ("%s px off the first tab's row"):format(y and top and ("%.0f"):format(y - top) or "?")))
				r:Verdict(#Switches(section.body) == 0, ("%s: no switch on its rows (%d)"):format(section.tab, #Switches(section.body)))
				local key = ("tabOn:Keybinds:%d"):format(section.index)
				local was = ns.db[key]
				r:Verdict(was ~= nil and tab and tab.flipKey == key,
					("%s: still a container, %s = %s, its tab flips %s"):format(section.tab, key, tostring(was), tostring(tab and tab.flipKey)))
				if tab and tab.flipKey == key then
					tab:GetScript("OnClick")(tab, "RightButton")
					local flipped = ns.db[key]
					tab:GetScript("OnClick")(tab, "RightButton")
					r:Verdict(flipped == not was and ns.db[key] == was,
						("%s: a right-click on its tab flips %s (%s, then back to %s)"):format(section.tab, key, tostring(flipped), tostring(ns.db[key])))
				end
			end
			ns.PickKeybindsSection(1)
			r:Sleep(0.3)
			r:Shot("the Keybinds tab, its first section", { behind = SettingsPanel })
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
