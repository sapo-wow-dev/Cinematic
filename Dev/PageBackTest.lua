-- /cine debug pageback: mouse button 4 goes back a settings page (UI/PageBack.lua, 2026-12-29). Steps:
--   1 walk   four pages opened, then back through them by the code the button runs; the window shut forgets them
--   2 press  one real press of the button over the settings: the page before shows, and your own key on it didn't run
-- Into CinematicDB.pageBackTestLog. Dev copy only. Offline: Tools/offline/pageback.lua (every page, when it does nothing).
local _, ns = ...

local function Go(r, page)
	ns.OpenOptions(page)
	r:Sleep(0.6)
	r:Verdict(ns.SettingsPageNow() == page, ("%s opened: %s on screen"):format(page, tostring(ns.SettingsPageNow())))
end
local function Trail() return table.concat(ns.pageTrail, " > ") end

ns.TestKit.Define({
	name = "pageback",
	key = "pageBackTest",
	title = "Mouse button 4 goes back a page",
	about = "settings pages opened and gone back through, then one real press of the back thumb button",
	gamepad = false,
	files = { "UI/PageBack.lua" },
	context = function()
		return ("button 4 is bound to '%s', button 5 to '%s'"):format(tostring(GetBindingAction("BUTTON4", true)),
			tostring(GetBindingAction("BUTTON5", true)))
	end,
	steps = {
		{ key = "walk", title = "back through four pages", handsOff = true, proven = "q620b: every page back, 0 blocked", run = function(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			ns.OpenCineModeOverview()
			r:Sleep(0.6)
			r:Verdict(ns.SettingsPageNow() == "overview", "the overview on screen")
			Go(r, "Heal Vision")
			Go(r, "Letterbox")
			ns.OpenOptions("Keybinds")
			r:Sleep(0.6)
			r:Log("pages kept: " .. Trail())
			for _, want in ipairs({ "Letterbox", "Heal Vision", "overview" }) do
				local began = debugprofilestop()
				local went = ns.SettingsPageBack()
				local ms = debugprofilestop() - began
				r:Sleep(0.6)
				r:Verdict(went and ns.SettingsPageNow() == want, ("back: %s on screen, want %s (%.1f ms)"):format(
					tostring(ns.SettingsPageNow()), want, ms))
			end
			r:Verdict(not ns.SettingsPageBack(), "the first page: nothing further back")
			HideUIPanel(_G.SettingsPanel)
			if _G.SettingsPanel:IsShown() then _G.SettingsPanel:Hide() end -- (offline: HideUIPanel is a stub there)
			r:Sleep(0.6)
			r:Verdict(#ns.pageTrail == 0 and not ns.pageBackEars:IsEventRegistered("GLOBAL_MOUSE_DOWN"),
				"the window shut: pages forgotten, the mouse not heard")
		end },
		{ key = "press", title = "one real press", proven = "q620b: Button4, Heal Vision back, no walking", run = function(r)
			if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			ns.OpenOptions("Heal Vision")
			r:Sleep(0.6)
			Go(r, "Letterbox")
			local seen, moved = nil, false
			local watch = CreateFrame("Frame")
			watch:RegisterEvent("GLOBAL_MOUSE_DOWN")
			watch:RegisterEvent("PLAYER_STARTED_MOVING")
			watch:SetScript("OnEvent", function(_, event, button)
				if event == "PLAYER_STARTED_MOVING" then
					moved = true
				elseif button ~= "LeftButton" and button ~= "RightButton" then
					seen = button
				end
			end)
			r:WaitFor("Put the mouse on the Options window and press the back thumb button (the bottom one) once.",
				{ check = function() return seen ~= nil end })
			r:Sleep(0.8)
			watch:UnregisterAllEvents()
			r:Verdict(seen == "Button4", "the button pressed: " .. tostring(seen))
			r:Verdict(ns.SettingsPageNow() == "Heal Vision", ("%s on screen, want Heal Vision (kept: %s)"):format(
				tostring(ns.SettingsPageNow()), Trail()))
			r:Verdict(not moved, "you stood still: the button's own key didn't run")
			r:Shot("after the press", { behind = _G.SettingsPanel })
			HideUIPanel(_G.SettingsPanel)
		end },
	},
})
