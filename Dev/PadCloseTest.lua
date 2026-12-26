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

-- The game's binding manager (InputBindingManager.lua:38-45 writes
-- currentCoreBindingActive only after reading it: written once under an
-- addon's taint, it may stay so, and every later binding change then calls
-- the gamepad action bar's listener, MainActionBarFrame.lua:373, tainted).
-- Logs the stack (each set, core or not, slot still the game's or not),
-- currentCoreBindingActive and its taint. Returns whether all is the game's.
local function Bindings(r, label)
	local m = _G.GamepadSharedUtility and _G.GamepadSharedUtility.InputBindingManager
	if not m then r:Log(label .. ": no InputBindingManager") return false end
	local clean = true
	local function Secure(t, k)
		local ok, secure, owner = pcall(issecurevariable, t, k)
		if not ok then return "?" end
		if not secure then clean = false end
		return secure and "game" or ("TAINTED by " .. tostring(owner))
	end
	local parts = {}
	for i, set in ipairs(m.bindingSetStack or {}) do
		parts[#parts + 1] = ("%d %s%s (%s)"):format(i, tostring(set.name or set.debugName or "?"),
			set.treatBindsAsCore and " core" or "", Secure(m.bindingSetStack, i))
	end
	local ok, only = pcall(m.IsOnlyCoreBindingSetActive, m)
	r:Log(("%s: currentCoreBindingActive %s (%s), core only now %s, assume core %s, listeners %d, stack [%s]"):format(
		label, tostring(m.currentCoreBindingActive), Secure(m, "currentCoreBindingActive"),
		ok and tostring(only) or "error", tostring(m.assumeCoreBindingsUsable),
		#(m.coreBindingListenerFunctions or {}), table.concat(parts, "; ")))
	return clean
end

-- The forbidden / blocked events since mark, logged; how many.
local function CaughtSince(r, mark, label)
	for i = mark, #caught do
		local c = caught[i]
		r:Log(("caught %s: addon %s, function %s\n%s"):format(c.event, c.addon, c.fn, c.stack))
	end
	local n = #caught - mark + 1
	r:Log(("%s: %d forbidden/blocked event(s)"):format(label, n))
	return n
end

-- The game's buff frame tainted (runs qb2ea 2026-12-05, q6737 2026-12-16):
-- BuffFrame.lua:1234 / 1338 "secret expirationTime, while execution tainted
-- by CinematicDev", hundreds a minute from the game's UNIT_AURA handler and
-- the buttons' OnUpdate, then SetPreferredGamepadInteractTarget forbidden.
-- Both with the gamepad UI on; q6737's started on a safety stop
-- (ns.Suspend > RestoreEverything), qb2ea's after our popups and menu.
-- Which of our writes the buff frame then reads isn't known: these are the
-- slots it reads (an addon-written one taints every read of it, till the
-- game writes it again from clean code), by issecurevariable. Each scan
-- logs the slots written by an addon, and which are new since the last.
-- (q3494: the menu and the safety stop alone, solo out of a fight, wrote
-- none. So the scan also runs by itself the first time a session has the
-- error, BuffTaintCatch below, and names the slot there and then.)
-- Globals the buff code reads on the error's way (BuffFrame.lua 338-353,
-- 667-830, 1231-1361; the footer, PromptedBindingFooter.lua): one of ours
-- by the same name would taint every read.
local BUFF_GLOBALS = { "PlayerFrame", "BuffFrame", "DebuffFrame", "ExternalDefensivesFrame", "AuraUtil",
	"CVarCallbackRegistry", "SmartNavigation", "InputUtil", "GameTooltip", "BuffFrameTooltip", "GamepadMode",
	"GamepadSharedUtility", "BUFF_WARNING_TIME", "BUFF_DURATION_WARNING_TIME", "BUFF_TOOLTIP_DELAY",
	"BUFF_TOOLTIP_DISPLAY_TIME", "BUFF_TOOLTIP_QUEUE_SIZE", "SMALLER_AURA_DURATION_FONT_MIN_THRESHOLD",
	"SMALLER_AURA_DURATION_FONT_MAX_THRESHOLD", "SMALLER_AURA_DURATION_FONT", "SMALLER_AURA_DURATION_OFFSET_Y",
	"DEFAULT_AURA_DURATION_FONT", "HIGHLIGHT_FONT_COLOR", "NORMAL_FONT_COLOR", "SecondsToTimeAbbrev", "Lerp",
	"HelpTip", "GetCVarBitfield", "EventRegistry", "AuraFrameMixin", "AuraButtonMixin", "BuffFrameMixin",
	"AuraFrameEditModeMixin", "AuraContainerMixin", "Enum", "C_Timer", "C_UnitAuras", "GetTime", "securecall",
	"tostring", "ipairs", "pairs", "table", "math", "type", "select", "PromptedBindingFooterMixin" }
-- { path = who } for every slot written by an addon, or nil with no
-- issecurevariable on this client.
function ns.BuffTaintScan()
	if type(issecurevariable) ~= "function" then return nil end
	local found, seen = {}, {}
	local function Check(t, key, path)
		local ok, secure, who = pcall(issecurevariable, t, key)
		if ok and not secure then found[path] = tostring(who or "?") end
	end
	local function Walk(t, path, depth)
		if type(t) ~= "table" or seen[t] or depth < 1 or (issecretvalue and issecretvalue(t)) then return end
		seen[t] = true
		pcall(function()
			for key, value in pairs(t) do
				local name = path .. (type(key) == "string" and ("." .. key) or ("[" .. tostring(key) .. "]"))
				if type(key) == "string" or type(key) == "number" then Check(t, key, name) end
				if type(value) == "table" and type(key) ~= "table" then Walk(value, name, depth - 1) end
			end
		end)
	end
	-- (The buff frames: their fields, the footer, auraInfo, the tooltip
	-- queue, and each button's buttonInfo three deep.)
	for _, name in ipairs({ "BuffFrame", "DebuffFrame", "ExternalDefensivesFrame" }) do
		local frame = _G[name]
		if type(frame) == "table" then
			Walk(frame, name, 2)
			for i, button in ipairs(type(frame.auraFrames) == "table" and frame.auraFrames or {}) do
				Walk(button, name .. ".auraFrames[" .. i .. "]", 2)
			end
		end
	end
	if _G.PlayerFrame then Check(_G.PlayerFrame, "unit", "PlayerFrame.unit") end
	local cvars = _G.CVarCallbackRegistry
	if cvars then Walk(cvars.cvarValueCache, "CVarCallbackRegistry.cvarValueCache", 1) end
	Walk(_G.SmartNavigation, "SmartNavigation", 2)
	local manager = _G.GamepadMode and _G.GamepadMode.FrameControlsManager
	Walk(manager, "FrameControlsManager", 2)
	local bindings = _G.GamepadSharedUtility and _G.GamepadSharedUtility.InputBindingManager
	Walk(bindings, "InputBindingManager", 2)
	for _, name in ipairs(BUFF_GLOBALS) do Check(_G, name, "_G." .. name) end
	return found
end

local lastBuffTaint = {}
local function BuffTaint(r, label)
	local found = ns.BuffTaintScan()
	if not found then r:Log(label .. ": no issecurevariable") return 0, 0 end
	local paths, new = {}, 0
	for path in pairs(found) do paths[#paths + 1] = path end
	table.sort(paths)
	r:Log(("%s: %d slot(s) the buff frame or the controller reads written by an addon"):format(label, #paths))
	for i, path in ipairs(paths) do
		local isNew = not lastBuffTaint[path]
		if isNew then new = new + 1 end
		if i <= 60 then r:Log(("  %s%s (by %s)"):format(isNew and "NEW " or "", path, found[path])) end
	end
	lastBuffTaint = found
	return #paths, new
end

-- The game's buff errors in the dev log since a mark (the kit's own count
-- by text; the step's "errors +N" line counts all).
local function BuffErrors()
	local n = 0
	for _, entry in ipairs(ns.DevErrorEntries and ns.DevErrorEntries() or {}) do
		local text = tostring(entry.message) .. " " .. tostring(entry.stack)
		if text:find("Blizzard_BuffFrame", 1, true) then n = n + (entry.count or 1) end
	end
	return n
end

-- The catch: the first buff frame error or SetPreferredGamepadInteractTarget
-- forbidden of a session (ErrorWindow.lua ns.DevTap calls this for every
-- entry) scans at once, while the taint is still there, into /cine log's
-- "bufftaint" lines with the state. Once a session: the rest of a burst
-- (hundreds a minute) costs one flag check.
local buffCaught = false
function ns.BuffTaintCatch(kind, message)
	if buffCaught or type(message) ~= "string" then return end
	if not (message:find("Blizzard_BuffFrame", 1, true) or message:find("SetPreferredGamepadInteractTarget", 1, true)) then
		return
	end
	buffCaught = true
	local found = ns.BuffTaintScan()
	if not found then
		ns.Log("bufftaint", "first " .. tostring(kind) .. ": no issecurevariable on this client, no scan")
		return
	end
	local paths, ours = {}, 0
	for path, who in pairs(found) do
		paths[#paths + 1] = path
		if who:find("^Cinematic") then ours = ours + 1 end
	end
	table.sort(paths)
	ns.Log("bufftaint", ("first this session: %s: %s | fight %s, lockdown %s, gamepad UI %s, CineMode %s, suspended %s,"
		.. " group %d, zone %s: %d slot(s) written by an addon, %d by Cinematic"):format(tostring(kind),
		message:sub(1, 160), tostring(ns.Flag and ns.Flag(UnitAffectingCombat("player")) or false),
		tostring(InCombatLockdown()), tostring(PadUI()), tostring(ns.IsCineModeOn and ns.IsCineModeOn() or false),
		tostring(ns.IsSuspended and ns.IsSuspended() or false), GetNumGroupMembers and GetNumGroupMembers() or 0,
		tostring(GetRealZoneText and GetRealZoneText()), #paths, ours))
	for i = 1, math.min(#paths, 60) do
		ns.Log("bufftaint", ("  %s (by %s)"):format(paths[i], found[paths[i]]))
	end
	if #paths > 60 then ns.Log("bufftaint", ("  ... and %d more"):format(#paths - 60)) end
end
function ns.BuffTaintCaught() return buffCaught end

-- The game's menu (MenuUtil) open, or our own small one (the minimap
-- button's, with the gamepad UI on).
local function GameMenuUp()
	local manager = _G.Menu and _G.Menu.GetManager and _G.Menu.GetManager()
	return manager and manager.GetOpenMenu and manager:GetOpenMenu() ~= nil or false
end
local function PadMenuUp()
	return _G.CinematicMinimapPadMenu and _G.CinematicMinimapPadMenu:IsShown() or false
end

ns.TestKit.Define({
	name = "padclose",
	key = "padCloseTest",
	title = "Settings closed with the controller",
	about = "closing Settings with the controller: does the game block its gamepad call and blame Cinematic (Forever)",
	needs = "WoW Forever, the gamepad UI on, your controller",
	gamepad = true,
	files = { "Options.lua", "Frames.lua", "Style/ActionBarStyle.lua", "Skin.lua", "QoL/MenuWheel.lua", "QoL/Reload.lua" },
	context = function()
		return ("gamepad UI %s, BugGrabber %s, BugSack %s, SmartNavigation %s"):format(
			tostring(_G.InputUtil and _G.InputUtil.IsGamepadUIEnabled and _G.InputUtil.IsGamepadUIEnabled()),
			tostring(ns.AddonUp and ns.AddonUp("!BugGrabber")), tostring(ns.AddonUp and ns.AddonUp("BugSack")),
			tostring(_G.SmartNavigation ~= nil))
	end,
	steps = {
		{ key = "start", title = "the gamepad UI on, the state at the start", run = function(r)
			-- (The kit's gamepad gate turned it on first: gamepad = true, its
			-- Turn on button, run q66f0; turning it on reloads the UI, so this
			-- starts clean. No button opening the game's Gamepad page: Settings
			-- opened from our code taints the window this test looks at.)
			State(r, "start")
			Scan(r, "taint at the start")
			Bindings(r, "bindings at the start")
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
		-- Discord 2026-12-05, same player on v2.1.41: blocked on our minimap
		-- menu's open (MinimapButton.lua > MenuUtil > AddBindingSet), its
		-- close by clicking off (Menu.lua:69 GLOBAL_MOUSE_DOWN), then on the
		-- game's own keys (TOGGLEGAMEMENU, OPENCHAT) till a reload. Run qd4ff
		-- had it here (the game's menu from our click, closed by a click off:
		-- forbidden, then OPENCHAT forbidden too); a C_Timer.After(0,
		-- ToggleGameMenu) wasn't clean either (3 forbidden), a plain frame of
		-- ours was (0, the binding stack untouched). Since then, with the
		-- gamepad UI on, the button's menu is our own small window: this pins
		-- it. Queue "start menu" on a fresh /reload.
		{ key = "menu", title = "our minimap menu, closed by clicking off it", run = function(r)
			r:Require(PadUI(), "the gamepad UI is on")
			local button = _G.CinematicMinimapButton
			r:Require(button and button:GetScript("OnClick") and true or false, "the minimap button is made")
			r:Require(ns.ProfileChosen() and ns.GetDB().enabled and true or false,
				"Cinematic is on with a profile (the menu needs it)")
			local mark = #caught + 1
			button:GetScript("OnClick")(button, "LeftButton")
			r:Sleep(1)
			r:Log(("game's menu open %s, our menu open %s, minimap button shown %s"):format(
				tostring(GameMenuUp()), tostring(PadMenuUp()), tostring(button:IsShown())))
			r:Verdict(PadMenuUp() and not GameMenuUp(), "with the gamepad UI on, the button opens our own menu, not the game's")
			local cleanOpen = Bindings(r, "our menu open")
			local m = _G.GamepadSharedUtility and _G.GamepadSharedUtility.InputBindingManager
			r:Verdict(m and #(m.bindingSetStack or {}) == 0 or false, "our menu put nothing on the gamepad binding stack")
			local nOpen = CaughtSince(r, mark, "our menu's open")
			local mark2 = #caught + 1
			r:WaitFor("Click on the game world, away from the menu, to close it",
				{ check = function() return not PadMenuUp() and not GameMenuUp() end })
			r:Sleep(1)
			local cleanClose = Bindings(r, "our menu closed")
			local nClose = CaughtSince(r, mark2, "our menu's close")
			r:Verdict(nOpen == 0 and cleanOpen, "our menu's open blocked nothing and left the bindings the game's")
			r:Verdict(nClose == 0 and cleanClose, "our menu's close blocked nothing and left the bindings the game's")
		end },
		-- The player's Settings blocks (OpenOptions from the button's
		-- right-click, the window's close, Escape, chat) all came after a
		-- blocked menu close in the same session (their log, 00:50:44 on);
		-- run qd5a6 had our Settings open and controller close clean on a
		-- fresh session. Their whole way, on the fixed menu: the button's
		-- menu opened and shut, then right-click to Settings, closed with the
		-- controller. Queue "start settings" on a fresh /reload.
		{ key = "settings", title = "the button's menu, then its right-click to Settings, closed with the controller", run = function(r)
			r:Require(PadUI(), "the gamepad UI is on")
			local button = _G.CinematicMinimapButton
			r:Require(button and button:GetScript("OnClick") and true or false, "the minimap button is made")
			r:Require(ns.ProfileChosen() and ns.GetDB().enabled and true or false,
				"Cinematic is on with a profile (the menu needs it)")
			local mark = #caught + 1
			button:GetScript("OnClick")(button, "LeftButton")
			r:Sleep(1)
			r:Verdict(PadMenuUp() and not GameMenuUp(), "the button opens our own menu")
			button:GetScript("OnClick")(button, "LeftButton") -- (a second click shuts it)
			r:Sleep(0.5)
			r:Verdict(not PadMenuUp(), "a second click on the button shuts it")
			local cleanMenu = Bindings(r, "after our menu")
			local nMenu = CaughtSince(r, mark, "our menu, open and shut")
			r:Verdict(nMenu == 0 and cleanMenu, "our menu blocked nothing and left the bindings the game's")
			local mark2 = #caught + 1
			button:GetScript("OnClick")(button, "RightButton")
			r:WaitFor("Opening Cinematic's settings", { handsOff = true, check = Shown, seconds = 5 })
			r:Sleep(1)
			State(r, "settings open from the button")
			local cleanOpen = Bindings(r, "settings open from the button")
			local nOpen = CaughtSince(r, mark2, "settings open from the button")
			r:Verdict(nOpen == 0 and cleanOpen, "the button's right-click opened Settings with nothing blocked")
			CloseByPad(r, "settings from the button")
			r:Verdict(Bindings(r, "after the close"), "after the close the bindings are the game's")
		end },
		-- 2026-12-05, "can this error happen anywhere else?": the other ways
		-- our code puts a game window on the gamepad UI's frame list
		-- (FrameControlsManager FrameShown / HandlePopupShown), each closed so
		-- that list may go empty (FrameHidden > SetFallThroughCatcherActive
		-- (false) > RemoveSet, the player's stack). Reading the game's code,
		-- a menu inside Settings shouldn't (Settings stays on the list), a
		-- popup or the Game Menu out in the world may. Not tested before.
		-- Queue "start drop reload3 popup reload4 wheel" on a fresh /reload.
		-- 2026-12-10 the user clicked "Reset..." (the Cinematic page's top
		-- right) with the gamepad UI on: 3 "Interface action failed" lines,
		-- the game's menu opened from our click (MenuProxy.OnShow >
		-- FrameControlsManager > SmartNavigation SetActiveFrame; q97e3 had 7
		-- here from ns.ContextMenu; known gamepad-menu-in-settings-line).
		-- Since then, with the gamepad UI on, our menus open in our own
		-- window (Skin.lua ns.OpenPadMenu): you click "Reset..." once, the
		-- rest is read and done by the test - the controller on our menu,
		-- our menu shut from code and the controller back on Settings, then
		-- a dropdown of ours opened as its own click does (SetMenuOpen).
		-- Each with no blocked line and the bindings the game's.
		{ key = "drop", title = "the three dots clicked: our own menu, no blocked line, the controller on it", run = function(r)
			OpenOurs(r)
			r:Require(ns.PadMenuWindow ~= nil and ns.DevErrorCount ~= nil, "the gamepad menu and the error counts are there (reload?)")
			local more
			for _, page in ipairs(ns.SettingsPages and ns.SettingsPages() or {}) do
				local each = page.canvas and page.canvas.pageBar
				if each and each.more and each.more:IsVisible() then more = each.more break end
			end
			r:Require(more ~= nil, "the three dots are on screen (the Cinematic page)")
			local function Blocked()
				return (ns.DevErrorCount("blocked (no event)")) + (ns.DevErrorCount("blocked (chat line only)"))
			end
			local function Nav()
				local nav = _G.SmartNavigation
				local info = nav and nav.activeInfo
				return info and info.frame
			end
			local function NavName()
				local frame = Nav()
				if not frame then return "none" end
				return frame == ns.PadMenuWindow() and "our menu" or frame == Panel() and "Settings"
					or tostring(frame.GetName and frame:GetName() or frame)
			end
			local b0, mark = Blocked(), #caught + 1
			r:WaitFor("Click the three dots at the top right of Cinematic's page (mouse or controller), nothing else",
				{ check = function() return ns.PadMenuOwner() ~= nil or GameMenuUp() end })
			r:Sleep(1)
			local win = ns.PadMenuWindow()
			local texts = {}
			for _, row in ipairs(win and win.rows or {}) do
				if row:IsShown() then texts[#texts + 1] = tostring(row.text:GetText()) end
			end
			r:Log(("our menu: owner is the dots %s, rows [%s], game's menu %s, controller on %s, blocked +%d"):format(
				tostring(ns.PadMenuOwner() == more), table.concat(texts, " | "), tostring(GameMenuUp()), NavName(),
				Blocked() - b0))
			local cleanOpen = Bindings(r, "our menu open")
			local nOpen = CaughtSince(r, mark, "our menu, open")
			r:Verdict(ns.PadMenuOwner() == more and not GameMenuUp(), "the dots opened our own menu, not the game's")
			r:Verdict(Blocked() == b0 and nOpen == 0 and cleanOpen, "its open blocked nothing and left the bindings the game's")
			r:Verdict(Nav() ~= nil and Nav() == win, "the controller is on our menu (it can pick an entry)")
			local b1, mark2 = Blocked(), #caught + 1
			if win then win:Close() end
			r:Sleep(1)
			State(r, "our menu shut")
			local cleanClose = Bindings(r, "our menu shut")
			local nClose = CaughtSince(r, mark2, "our menu, shut")
			r:Log("after the shut the controller is on " .. NavName())
			r:Verdict(Blocked() == b1 and nClose == 0 and cleanClose, "its close blocked nothing and left the bindings the game's")
			r:Verdict(Nav() == Panel(), "the controller is back on Settings")
		end },
		-- (qcb40: "drop" passed, but the Cinematic page has no dropdown, so
		-- the dropdown's own open went unchecked in game.) Hands off: pages
		-- opened by code until one shows a dropdown of ours, which is opened
		-- as its own click opens it (SetMenuOpen > OpenMenu) and shut.
		{ key = "padmenudrop", title = "a dropdown of ours opened as its click does: our own menu, no blocked line", handsOff = true, run = function(r)
			r:Require(PadUI(), "the gamepad UI is on")
			r:Require(ns.padDropdowns ~= nil and ns.DevErrorCount ~= nil, "the gamepad menu and the error counts are there (reload?)")
			local function Blocked()
				return (ns.DevErrorCount("blocked (no event)")) + (ns.DevErrorCount("blocked (chat line only)"))
			end
			local function Nav()
				local nav = _G.SmartNavigation
				return nav and nav.activeInfo and nav.activeInfo.frame
			end
			local drop, where
			for _, page in ipairs(ns.SettingsPages and ns.SettingsPages() or {}) do
				pcall(ns.OpenOptions, page.key)
				r:Sleep(0.5)
				for each in pairs(ns.padDropdowns) do
					if each.padGenerator and each:IsVisible() and each:IsEnabled() then drop = each break end
				end
				if drop then where = tostring(page.name or page.key) break end
			end
			r:Require(drop ~= nil, "a page shows a dropdown of ours")
			State(r, "on " .. where)
			local b0, mark = Blocked(), #caught + 1
			drop:SetMenuOpen(true)
			r:Sleep(1)
			local win = ns.PadMenuWindow()
			local texts = {}
			for _, row in ipairs(win and win.rows or {}) do
				if row:IsShown() then texts[#texts + 1] = tostring(row.text:GetText()) end
			end
			r:Log(("dropdown on %s: ours open %s, rows [%s], game's menu %s, controller on our menu %s"):format(
				where, tostring(ns.PadMenuOwner() == drop), table.concat(texts, " | "), tostring(GameMenuUp()),
				tostring(Nav() ~= nil and Nav() == win)))
			local cleanOpen = Bindings(r, "dropdown open")
			r:Verdict(ns.PadMenuOwner() == drop and not GameMenuUp() and #texts > 0, "the dropdown opened our own menu, its entries in it")
			r:Verdict(Nav() ~= nil and Nav() == win, "the controller is on it")
			drop:SetMenuOpen(false)
			r:Sleep(1)
			local n = CaughtSince(r, mark, "dropdown open and shut")
			r:Verdict(Blocked() == b0 and n == 0 and cleanOpen and Bindings(r, "dropdown shut") and not ns.PadMenuOwner()
				and Nav() == Panel(), "its open and close blocked nothing, the bindings the game's, the controller back on Settings")
		end },
		{ key = "reload3", title = "reload, so the popup starts clean", run = function(r)
			r:WaitFor("Reload, so the popup starts clean", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		-- Run q97e3 here: a StaticPopup of ours, OK clicked, got
		-- SetPreferredGamepadInteractTarget() forbidden (StaticPopupGamepad
		-- HandlePopupHide > RemoveSet), currentCoreBindingActive tainted after.
		-- Since then, with the gamepad UI on, ns.ShowPopup (QoL/Reload.lua)
		-- shows our own window instead: this pins it on a real one, the Reload
		-- ask (its Reload button covered by the secure one on Forever), Later
		-- clicked.
		{ key = "popup", title = "a popup of ours out in the world (the Reload ask), closed with Later", run = function(r)
			r:Require(PadUI(), "the gamepad UI is on")
			if Shown() then HideUIPanel(Panel()) r:Sleep(1) end
			local mark = #caught + 1
			ns.ReloadOrAsk("padclose: click Later (not Reload)")
			r:Sleep(1)
			State(r, "our popup up")
			local ours = _G.CinematicPadPopup
			local up = ns.PopupVisible("CINEMATIC_RELOAD_NOW")
			r:Log(("our window up %s, a game popup up %s, Reload covered %s"):format(
				tostring(ours and ours:IsShown()), PopupsUp(),
				tostring(ns.ReloadCover() and ns.ReloadCover():IsShown())))
			r:Verdict(up ~= nil and up == ours and PopupsUp() == "none",
				"with the gamepad UI on, our popup is our own window, not the game's")
			-- (Run q29ff: shown by the code, "no popup" on screen. Where it is
			-- and how seen, then a shot.)
			if ours then
				local okP, point, rel, relPoint, px, py = pcall(ours.GetPoint, ours, 1)
				r:Log(("our window: visible %s, alpha %s, effective alpha %s, scale %s, effective scale %s, strata %s, level %d, size %.0fx%.0f, left %s, bottom %s, point %s %s %s %s %s, parent %s shown %s alpha %s, text %q"):format(
					tostring(ours:IsVisible()), tostring(ours:GetAlpha()), tostring(ours:GetEffectiveAlpha()),
					tostring(ours:GetScale()), tostring(ours:GetEffectiveScale()), tostring(ours:GetFrameStrata()),
					ours:GetFrameLevel(), ours:GetWidth() or 0, ours:GetHeight() or 0,
					tostring(ours:GetLeft()), tostring(ours:GetBottom()),
					tostring(okP and point), tostring(okP and rel and (rel.GetName and rel:GetName() or "?")),
					tostring(okP and relPoint), tostring(okP and px), tostring(okP and py),
					tostring(ours:GetParent() and ours:GetParent():GetName()),
					tostring(ours:GetParent() and ours:GetParent():IsShown()),
					tostring(ours:GetParent() and ours:GetParent():GetEffectiveAlpha()),
					tostring(ours.text and ours.text:GetText())))
				for i = 1, 3 do
					local b = ours["button" .. i]
					r:Log(("button%d: shown %s visible %s, %s, size %.0fx%.0f"):format(i, tostring(b:IsShown()),
						tostring(b:IsVisible()), tostring(b:GetText()), b:GetWidth() or 0, b:GetHeight() or 0))
				end
				r:Shot("our popup (the Reload ask) up")
			end
			r:Verdict(ours ~= nil and ours:IsVisible() and ours:GetEffectiveAlpha() > 0.5
				and (ours:GetHeight() or 0) > 40 and ours:GetLeft() ~= nil or false,
				"our window is on screen: visible, opaque, sized, placed")
			if ns.reloadBlocked then
				r:Verdict(ns.ReloadCover() and ns.ReloadCover():IsShown() or false, "its Reload button has the secure cover")
			end
			local cleanOpen = Bindings(r, "our popup up")
			local nOpen = CaughtSince(r, mark, "our popup, show")
			local mark2 = #caught + 1
			r:WaitFor("Click Later on the popup (not Reload)",
				{ check = function() return not ns.PopupVisible("CINEMATIC_RELOAD_NOW") end })
			r:Sleep(1)
			State(r, "our popup closed")
			r:Verdict(not (ns.ReloadCover() and ns.ReloadCover():IsShown()), "the cover went with it")
			local cleanClose = Bindings(r, "our popup closed")
			local nClose = CaughtSince(r, mark2, "our popup, close")
			r:Verdict(nOpen == 0 and cleanOpen, "our popup's show blocked nothing and left the bindings the game's")
			r:Verdict(nClose == 0 and cleanClose, "our popup's close blocked nothing and left the bindings the game's")
		end },
		{ key = "reload4", title = "reload, so the wheel's Game Menu starts clean", run = function(r)
			r:WaitFor("Reload, so the Game Menu starts clean", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "wheel", title = "the menu wheel's Game Menu slot, closed with Escape", run = function(r)
			r:Require(PadUI(), "the gamepad UI is on")
			local button = ns.MenuWheelGameMenuButton and ns.MenuWheelGameMenuButton()
			r:Require(button and button:GetScript("OnClick") and true or false, "the menu wheel's Game Menu button is made")
			if GameMenuFrame:IsShown() then HideUIPanel(GameMenuFrame) r:Sleep(1) end
			local mark = #caught + 1
			button:Click() -- (as the wheel's slot does: QoL/MenuWheel.lua)
			r:Sleep(1)
			r:Log(("Game Menu shown %s"):format(tostring(GameMenuFrame:IsShown())))
			r:Require(GameMenuFrame:IsShown(), "the Game Menu opened")
			local cleanOpen = Bindings(r, "Game Menu from the wheel open")
			local nOpen = CaughtSince(r, mark, "Game Menu from the wheel, open")
			local mark2 = #caught + 1
			r:WaitFor("Press Escape to close the Game Menu",
				{ check = function() return not GameMenuFrame:IsShown() end })
			r:Sleep(1)
			local cleanClose = Bindings(r, "Game Menu from the wheel closed")
			local nClose = CaughtSince(r, mark2, "Game Menu from the wheel, close")
			r:Verdict(nOpen == 0 and cleanOpen, "the wheel's Game Menu open blocked nothing and left the bindings the game's")
			r:Verdict(nClose == 0 and cleanClose, "its close blocked nothing and left the bindings the game's")
		end },
		-- The buff frame's taint (BuffTaint above). Queue "buffbase buffpad
		-- buffstop buffcast" on a fresh /reload, CineMode on: each suspect
		-- of ours alone, hands off, the slots scanned after each; then one
		-- buff of yours, so the game's own UNIT_AURA update runs and shows
		-- whether a slot of ours carried into it.
		{ key = "buffbase", title = "the buff frame's slots at the start, CineMode on", handsOff = true, run = function(r)
			r:Require(PadUI(), "the gamepad UI is on")
			lastBuffTaint = {}
			if not ns.TestSteps.Cine(r, true) then return end
			State(r, "buff start")
			Bindings(r, "bindings at the buff start")
			local n = BuffTaint(r, "buff slots at the start")
			r:Log(("buff errors so far %d"):format(BuffErrors()))
			r:Verdict(n == 0, "no slot the buff frame or the controller reads was written by an addon at the start")
		end },
		{ key = "buffpad", title = "our controller window (the minimap menu) opened and shut by code", handsOff = true, run = function(r)
			r:Require(PadUI(), "the gamepad UI is on")
			local button = _G.CinematicMinimapButton
			r:Require(button and button:GetScript("OnClick") and true or false, "the minimap button is made")
			local mark, e0 = #caught + 1, BuffErrors()
			button:GetScript("OnClick")(button, "LeftButton")
			r:Sleep(1)
			r:Log(("our menu open %s, controller on it %s"):format(tostring(PadMenuUp()),
				tostring(_G.SmartNavigation and _G.SmartNavigation.activeInfo
					and _G.SmartNavigation.activeInfo.frame == ns.PadMenuWindow() or false)))
			BuffTaint(r, "buff slots, our menu open")
			button:GetScript("OnClick")(button, "LeftButton") -- (a second click shuts it: FrameHidden from our code)
			r:Sleep(1)
			local clean = Bindings(r, "our menu shut")
			local _, new = BuffTaint(r, "buff slots, our menu shut")
			local n = CaughtSince(r, mark, "our menu, open and shut")
			r:Verdict(new == 0 and clean and n == 0 and BuffErrors() == e0,
				"our controller window wrote no slot the buff frame or the controller reads, blocked nothing")
		end },
		{ key = "buffstop", title = "the safety stop's restore, then resume, CineMode on", handsOff = true, run = function(r)
			r:Require(PadUI(), "the gamepad UI is on")
			r:Require(ns.Suspend and ns.Resume and not ns.IsSuspended() and true or false, "Cinematic is running")
			if not ns.TestSteps.Need(r, "outOfFight") then return end
			if not ns.TestSteps.Cine(r, true) then return end
			local mark, e0 = #caught + 1, BuffErrors()
			-- (Quiet: a test line, no red chat line or error window; the
			-- restore is the same RestoreEverything a real stop runs.)
			ns.suspendQuiet = true
			ns.Suspend("padclose bufftaint: the safety stop's restore")
			ns.suspendQuiet = nil
			r:Sleep(1)
			local cleanStop = Bindings(r, "after the stop")
			local _, newStop = BuffTaint(r, "buff slots after the stop")
			ns.suspendQuiet = true
			ns.Resume()
			ns.suspendQuiet = nil
			ns.TestSteps.Cine(r, true)
			local cleanResume = Bindings(r, "after the resume")
			local _, newResume = BuffTaint(r, "buff slots after the resume")
			local n = CaughtSince(r, mark, "the stop and the resume")
			r:Log(("buff errors +%d"):format(BuffErrors() - e0))
			r:Verdict(newStop == 0 and cleanStop, "the safety stop's restore wrote no slot the buff frame or the controller reads")
			r:Verdict(newResume == 0 and cleanResume, "the resume wrote none either")
			r:Verdict(n == 0 and BuffErrors() == e0, "nothing blocked, no buff frame error")
		end },
		{ key = "buffcast", title = "one buff of yours: the game's own update after all that", run = function(r)
			r:Require(PadUI(), "the gamepad UI is on")
			-- (CineMode on, as the steps before it: q3c51 ran this one alone
			-- after a reload with it off.)
			if not ns.TestSteps.Cine(r, true) then return end
			local mark, e0 = #caught + 1, BuffErrors()
			local added = false
			local listen = CreateFrame("Frame")
			listen:RegisterUnitEvent("UNIT_AURA", "player")
			-- (Any change to your buffs: a recast that refreshes one you have
			-- comes as an update, not an added aura - q3494 waited on that
			-- forever. The event alone is the game's update running.)
			-- (Each update is logged, up to 12 (q3494: 75 s of waiting left
			-- nothing in the log to say whether the game sent any), and a
			-- "My buff is on" button ends the wait if the event never came,
			-- so a cast that went unseen still lets the step judge the
			-- buff frame's errors and slots.)
			local seen = 0
			listen:SetScript("OnEvent", function(_, _, unit, info)
				added = true
				seen = seen + 1
				if seen <= 12 then
					local function Count(t) return type(t) == "table" and #t or 0 end
					r:Log(("  UNIT_AURA %s: full %s, added %d, updated %d, removed %d"):format(tostring(unit),
						tostring(info and info.isFullUpdate), Count(info and info.addedAuras),
						Count(info and info.updatedAuraInstanceIDs), Count(info and info.removedAuraInstanceIDs)))
				end
			end)
			local how, label = r:WaitFor("Cast a buff on yourself (a shield, a blessing, any self-buff), nothing else",
				{ check = function() return added end, buttons = { "My buff is on", "Can't do it" } })
			listen:UnregisterAllEvents()
			r:Log(("buff wait ended: %s, %d aura update(s) seen"):format(how == "button" and tostring(label) or "the update", seen))
			if how == "button" and label ~= "My buff is on" then r:Skip("no buff cast (you said you can't)") return end
			r:Sleep(3) -- (the buttons' OnUpdate runs each frame: errors show at once if tainted)
			BuffTaint(r, "buff slots after your buff")
			local clean = Bindings(r, "after your buff")
			local n = CaughtSince(r, mark, "your buff")
			local tainted = 0
			for path in pairs(lastBuffTaint) do
				if path:find("^BuffFrame") or path:find("^DebuffFrame") then tainted = tainted + 1 end
			end
			r:Log(("buff errors +%d, buff frame slots written by an addon %d"):format(BuffErrors() - e0, tainted))
			r:Verdict(BuffErrors() == e0 and tainted == 0, "the game's buff update ran clean: no buff frame error, no slot of an addon's in it")
			r:Verdict(n == 0 and clean, "nothing blocked, the bindings the game's")
		end },
	},
})
