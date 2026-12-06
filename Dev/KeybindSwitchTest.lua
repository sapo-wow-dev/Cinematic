-- /cine debug keybindswitch: Keybinds as a tab of the Cinematic page's
-- Settings (2026-12-05, the user: "keybinds could go in a tab after
-- general?"; its own page in the left list before). Its old tabs are
-- headings now, one under another, each with its On switch by it (no stray
-- switch past a row's "?": 2026-11-22, a tab's switch took the row's "?" for
-- a page title's). Nothing to do: it opens Keybinds and says DONE. Steps:
--   1 tabs   Keybinds asked for (ns.OpenOptions, as links and favorites do):
--            the Settings > Keybinds tab shown, no page of its own; each
--            section under its heading, its switch shown level with it, no
--            other switch on its rows, still a container (its tabOn key
--            saved), its switch flipping that key (put back); a shot of the
--            tab (PASS/FAIL)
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
	title = "Keybinds tab: headings and their switches",
	about = "Keybinds opened: the Settings tab, each section under its heading with its switch, nothing to do",
	gamepad = false, -- (the mouse's settings window)
	steps = {
		{ key = "tabs", title = "Keybinds opened, each heading looked at", run = function(r)
			if not ns.OpenOptions then return r:Fail("no ns.OpenOptions") end
			pcall(ns.OpenOptions, "Keybinds")
			r:Sleep(1)
			r:Verdict(not (ns.settingsCanvases and ns.settingsCanvases.Keybinds),
				"no Keybinds page of its own (a tab of Cinematic > Settings)")
			local sections = ns.keybindSections
			if not (sections and sections[1]) then return r:Fail("Keybinds' sections weren't made (ns.keybindSections)") end
			r:Verdict(sections[1].head:IsVisible(), "Keybinds asked for: its tab shown, " .. sections[1].tab .. "'s heading on screen")
			for _, section in ipairs(sections) do
				local head, switch = section.head, section.head.switch
				local made = #Switches(section.body)
				local _, headY = head.text:GetCenter()
				local switchY
				if switch then switchY = select(2, switch:GetCenter()) end
				local level = headY and switchY and math.abs(headY - switchY) <= 4
				r:Verdict(head:IsVisible() and switch ~= nil and switch:IsVisible() and level and made == 0,
					("%s: heading %s, its switch %s%s, other switches on its rows %d (0 wanted)"):format(section.tab,
					head:IsVisible() and "shown" or "NOT SHOWN", switch and (switch:IsVisible() and "shown" or "NOT SHOWN") or "NOT MADE",
					level and ", level with it" or (" %s px off it"):format(headY and switchY and ("%.0f"):format(switchY - headY) or "?"),
					made))
				local key = ("tabOn:Keybinds:%d"):format(section.index)
				local was = ns.db[key]
				r:Verdict(was ~= nil, ("%s: still a container, %s = %s"):format(section.tab, key, tostring(was)))
				if switch and switch:IsEnabled() then
					switch:GetScript("OnClick")(switch)
					local flipped = ns.db[key]
					switch:GetScript("OnClick")(switch)
					r:Verdict(flipped == not was and ns.db[key] == was,
						("%s: its switch flips %s (%s, then back to %s)"):format(section.tab, key, tostring(flipped), tostring(ns.db[key])))
				end
			end
			r:Shot("the Keybinds tab", { behind = SettingsPanel })
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end },
	},
})
