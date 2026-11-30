-- /cine debug padclose: closing Settings with the controller on WoW Forever's
-- gamepad UI. A v2.1.36 player (Discord, 2026-11-29) got ADDON_ACTION_FORBIDDEN
-- "Cinematic tried to call the protected function
-- SetPreferredGamepadInteractTarget()" on closing Settings: the gamepad close
-- (InputFunctionBinding > SmartNavigation > FrameControlsManager
-- DeactivateBindingGroup > InputBindingManager > GamepadMainActionBarFrame
-- UpdateInteractIcons). Engine rule forever.settings.gamepad-close-freeze said
-- the game seemed to have fixed it (2026-11-11). This run finds out, one
-- /reload between ways so each starts clean:
--   1 start     the gamepad UI checked first: off, it waits for you to turn it
--               on (only you can) and a Reload; on, the state and the taint
--               scan (settings window, gamepad UI, its bindings, its action bar).
--               Every later step stops the run if the gamepad UI is off
--   2 game      the game's own page: you open Escape > Options, close it with
--               the controller. Forbidden or not (Cinematic's page never shown)
--   3 reload    (Reload button)
--   4 ours      our page opened by our code (ns.OpenOptions, as /cine and the
--               minimap button do), nothing clicked, closed with the controller
--   5 reload    (Reload button)
--   6 clicked   our page opened by our code, you click a box on it twice (it's
--               put back), then close with the controller: the player's case
-- Each close: the forbidden / blocked lines with the full stack (our own
-- watcher, 40 levels), the blocked chat line count, the taint scan before and
-- after, whether only the core gamepad bindings are on again, any popup up.
-- Into CinematicDB.padCloseTestLog. Dev copy only.
local _, ns = ...

local ROOTS = { "SettingsPanel", "SmartNavigation", "GamepadSharedUtility", "GamepadMainActionBarFrame",
	"GameMenuFrame", "UIPanelWindows" }

-- Our own watcher for the forbidden / blocked events: its stack goes down to
-- the game's call (the error window's keeps 8 levels).
local caught = {}
local watch = CreateFrame("Frame")
for _, event in ipairs({ "ADDON_ACTION_FORBIDDEN", "ADDON_ACTION_BLOCKED" }) do
	pcall(watch.RegisterEvent, watch, event)
end
watch:SetScript("OnEvent", function(_, event, addon, fn)
	caught[#caught + 1] = { event = event, addon = tostring(addon), fn = tostring(fn), at = GetTime(),
		stack = debugstack and debugstack(2, 40, 0) or "" }
end)

local function PadUI()
	return _G.InputUtil and _G.InputUtil.IsGamepadUIEnabled and _G.InputUtil.IsGamepadUIEnabled() == true or false
end

local function Panel() return _G.SettingsPanel end
local function Shown() local p = Panel() return p ~= nil and p:IsShown() end

local function PageName()
	local p = Panel()
	local ok, category = pcall(function() return p:GetCurrentCategory() end)
	if not (ok and category) then return "?" end
	local okName, name = pcall(function() return category:GetName() end)
	return okName and tostring(name) or "?"
end

local function CoreOnly()
	local manager = _G.GamepadSharedUtility and _G.GamepadSharedUtility.InputBindingManager
	if not (manager and manager.IsOnlyCoreBindingSetActive) then return "no manager" end
	local ok, value = pcall(manager.IsOnlyCoreBindingSetActive, manager)
	return ok and tostring(value) or "error"
end

local function PopupsUp()
	local up = {}
	for i = 1, 4 do
		local popup = _G["StaticPopup" .. i]
		if popup and popup:IsShown() then up[#up + 1] = tostring(popup.which) end
	end
	return #up > 0 and table.concat(up, ", ") or "none"
end

local function Scan(r, label)
	if not ns.SettingsTaintScan then r:Log(label .. ": no taint scan (BlockedLineTest.lua)") return end
	ns.SettingsTaintScan(label, 40, function(text) r:Log(text) end, ROOTS)
end

local function State(r, label)
	r:Log(("%s: Settings shown %s, page %q, gamepad UI %s, GamePadEnable %s, core bindings only %s, popups %s"):format(
		label, tostring(Shown()), Shown() and PageName() or "-",
		tostring(_G.InputUtil and _G.InputUtil.IsGamepadUIEnabled and _G.InputUtil.IsGamepadUIEnabled()),
		tostring(GetCVar and GetCVar("GamePadEnable")), CoreOnly(), PopupsUp()))
end

-- Closed with the controller: waits for it, then what came with it.
local function CloseByPad(r, what)
	local blocked0 = ns.DevErrorCount and ns.DevErrorCount("blocked (no event)") or 0
	local first = #caught + 1
	r:WaitFor("Close Settings with your controller's back button (not the mouse, not Escape on the keyboard)",
		{ check = function() return not Shown() end })
	r:Sleep(2) -- (the binding change runs as the window goes)
	local blocked1 = ns.DevErrorCount and ns.DevErrorCount("blocked (no event)") or 0
	local ours = 0
	for i = first, #caught do
		local c = caught[i]
		if c.addon == "Cinematic" or c.addon == "CinematicDev" then ours = ours + 1 end
		r:Log(("caught %s: addon %s, function %s\n%s"):format(c.event, c.addon, c.fn, c.stack))
	end
	r:Log(("%s: %d forbidden/blocked event(s) on the close (%d naming Cinematic), blocked chat lines +%d"):format(
		what, #caught - first + 1, ours, blocked1 - blocked0))
	State(r, what .. ", after the close")
	Scan(r, what .. ", taint after the close")
	r:Verdict(#caught - first + 1 == 0, what .. ": closing with the controller blocked nothing")
end

local function OpenOurs(r)
	r:Require(PadUI(), "the gamepad UI is on")
	local ok, err = pcall(ns.OpenOptions)
	if not ok then r:Log("OpenOptions error: " .. tostring(err)) end
	r:WaitFor("Opening Cinematic's settings", { handsOff = true, check = Shown })
	r:Sleep(1)
	State(r, "our page open")
end

ns.TestKit.Define({
	name = "padclose",
	key = "padCloseTest",
	title = "Settings closed with the controller",
	about = "closing Settings with the controller: does the game block its gamepad call and blame Cinematic (Forever)",
	needs = "WoW Forever, the gamepad UI on, your controller",
	files = { "Options.lua", "Frames.lua", "Style/ActionBarStyle.lua" },
	context = function()
		return ("gamepad UI %s, BugGrabber %s, BugSack %s, SmartNavigation %s"):format(
			tostring(_G.InputUtil and _G.InputUtil.IsGamepadUIEnabled and _G.InputUtil.IsGamepadUIEnabled()),
			tostring(ns.AddonUp and ns.AddonUp("!BugGrabber")), tostring(ns.AddonUp and ns.AddonUp("BugSack")),
			tostring(_G.SmartNavigation ~= nil))
	end,
	steps = {
		{ key = "start", title = "the gamepad UI on, the state at the start", run = function(r)
			-- (Only the player can turn the gamepad UI on: rule
			-- forever.gamepad.interface-style-protected. No button opening the
			-- game's Gamepad page either: Settings opened from our code taints
			-- the window this test looks at, so a Reload follows.)
			if not PadUI() then
				r:Log("gamepad UI off at the start: waiting for you to turn it on")
				-- (Ticking Enable Gamepad UI reloads the UI by itself, Forever,
				-- run qae8f 20:50:17: the pick-up saved first, as the Reload
				-- button does, so the run goes on at step 2 after it.)
				r:SaveResume()
				r:WaitFor("Turn on the gamepad UI: Escape, Options, Gamepad, tick Enable Gamepad UI. Then close Settings",
					{ check = function() return PadUI() and not Shown() end })
				r:Log("gamepad UI turned on with no reload of its own")
				r:WaitFor("Reload, so the test starts clean with the gamepad UI on",
					{ check = function() return false end, buttons = { { kind = "reload" } } })
				return
			end
			State(r, "start")
			Scan(r, "taint at the start")
			r:Require(PadUI(), "the gamepad UI is on")
		end },
		{ key = "game", title = "the game's own page, closed with the controller", run = function(r)
			if Shown() then HideUIPanel(Panel()) r:Sleep(1) end
			r:Require(PadUI(), "the gamepad UI is on")
			State(r, "before the game page")
			Scan(r, "taint before the game page")
			r:WaitFor("Open the game's settings yourself: Escape, then Options. Stay on the game's page",
				{ check = Shown })
			r:Sleep(1)
			State(r, "game page open")
			Scan(r, "taint, game page open")
			CloseByPad(r, "game page")
		end },
		{ key = "reload1", title = "reload, so the next way starts clean", run = function(r)
			r:WaitFor("Reload, so our page starts clean", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "ours", title = "our page opened by our code, nothing clicked", run = function(r)
			OpenOurs(r)
			Scan(r, "taint, our page open")
			CloseByPad(r, "our page, nothing clicked")
		end },
		{ key = "reload2", title = "reload, so the next way starts clean", run = function(r)
			r:WaitFor("Reload, so the last way starts clean", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "clicked", title = "our page, a box clicked twice, closed with the controller", run = function(r)
			OpenOurs(r)
			r:WaitFor("Click any checkbox on this page twice (so it's back as it was), then click Done below",
				{ buttons = { "Done" } })
			State(r, "after your clicks")
			Scan(r, "taint, after your clicks")
			CloseByPad(r, "our page, a box clicked")
		end },
	},
})
