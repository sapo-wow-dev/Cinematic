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
	title = "Keybinds tab: a tab per section",
	about = "Keybinds opened: the Settings tab, each section a tab of its own with its switch, nothing to do",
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
	},
})
