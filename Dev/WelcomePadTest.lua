-- /cine debug welcomepad: the welcome window and WoW Forever's controller
-- (the welcome revamp, Tools/tests/welcome-gamepad.md). A Cinematic window
-- reaches the controller's cursor only through ShowUIPanel or
-- GamepadMode.FrameControlsManager:FrameShown (the game's
-- FrameControlsManager.lua). Runs qe1b3 and qfd17 proved calling it ourselves
-- works (rule forever.gamepad.addon-frameshown); since the revamp the window
-- does it itself (Welcome.lua's PadJoin / PadLeave). Hands off:
--   1 joins     the window opened: one of SmartNavigation's panels and on the
--               manager's list by itself, nothing blocked; the buttons found
--               (each one's kind and label, in order); the Shoulder Cam row
--               greyed with the gamepad line (the game keeps you centered)
--   2 page      Next: page 2 handed over again, the cursor on one of its
--               buttons on screen, page 1's left behind; then Back
--   3 move      (proven, qfd17) the cursor moved over the window with the stick
--   4 close     the window's X: off both lists by itself (its own FrameHidden),
--               the controller's bindings back to the game's
-- Your Load boxes are put back after (closing leaves parts out).
-- Into CinematicDB.welcomePadTestLog. Dev copy only.
local _, ns = ...

local caught = {}
local watch = CreateFrame("Frame")
for _, event in ipairs({ "ADDON_ACTION_FORBIDDEN", "ADDON_ACTION_BLOCKED" }) do
	pcall(watch.RegisterEvent, watch, event)
end
watch:SetScript("OnEvent", function(_, event, addon, fn)
	caught[#caught + 1] = { event = event, addon = tostring(addon), fn = tostring(fn) }
end)

local function Window() return ns.WelcomeForever and ns.WelcomeForever.Window() end -- (CinematicWelcomeNew)
local function Nav() return _G.SmartNavigation end
local function Manager() return _G.GamepadMode and _G.GamepadMode.FrameControlsManager end

local function Name(frame)
	if not frame then return "nil" end
	local ok, name = pcall(frame.GetDebugName or frame.GetName, frame)
	return ok and tostring(name) or "?"
end

-- Inside the welcome window (itself or below it)?
local function InWindow(frame)
	local w = Window()
	while frame and w do
		if frame == w then return true end
		frame = frame.GetParent and frame:GetParent()
	end
	return false
end

local function Panel()
	local nav, w = Nav(), Window()
	if not (nav and w and type(nav.activePanels) == "table") then return nil end
	for _, info in ipairs(nav.activePanels) do
		if info.frame == w then return info end
	end
end

local function Listed()
	local m, w = Manager(), Window()
	if not (m and w and type(m.shownFrames) == "table") then return false end
	for _, frame in ipairs(m.shownFrames) do
		if frame == w then return true end
	end
	return false
end

-- A button's words: its text, else its kind.
local function Label(button)
	local text = button.text and button.text.GetText and button.text:GetText()
	if not text and button.GetText then
		local ok, t = pcall(button.GetText, button)
		text = ok and t or nil
	end
	-- (The cards and switches keep their words in a FontString of their
	-- own: run qfd17 listed most buttons as "".)
	if not text or text == "" then
		for _, region in ipairs({ button:GetRegions() }) do
			if region.GetText and region:IsObjectType("FontString") and (region:GetText() or "") ~= "" then
				text = region:GetText()
				break
			end
		end
	end
	return ("%s %q"):format(button.GetObjectType and button:GetObjectType() or "?", tostring(text or ""))
end

local function State(r, label)
	local nav, m = Nav(), Manager()
	r:Fields(label, {
		windowShown = function() return Window() and Window():IsShown() end,
		inPanels = function() return Panel() ~= nil end,
		panels = function() return nav and type(nav.activePanels) == "table" and #nav.activePanels end,
		managerListed = function() return Listed() end,
		activeFrame = function() return nav and nav.GetActiveFrame and Name(nav:GetActiveFrame()) end,
		currentButton = function() return nav and nav.GetCurrentButton and Name(nav:GetCurrentButton()) end,
		cursorInWindow = function() return nav and nav.GetCurrentButton and InWindow(nav:GetCurrentButton()) end,
		uiFocused = function() return m and m.isUIFocused end,
		coreBindingsOnly = function()
			local b = _G.GamepadSharedUtility and _G.GamepadSharedUtility.InputBindingManager
			return b and b.IsOnlyCoreBindingSetActive and b:IsOnlyCoreBindingSetActive()
		end,
	})
end

local PARTS = { "visions", "cameras", "atmosphere", "qol" }

-- The buttons SmartNavigation found in the window, the ones on screen in its order.
local function Buttons(r)
	local info = Panel()
	local main = info and info.buttonGroups and info.buttonGroups.mainGroup
	local buttons = main and main.buttons or {}
	-- (Every page's buttons are children, the hidden ones too: listed are
	-- the ones on screen, in SmartNavigation's order.)
	local shown = 0
	for _, button in ipairs(buttons) do
		if button:IsVisible() then
			shown = shown + 1
			r:Log(("  %d %s"):format(shown, Label(button)))
		end
	end
	r:Log(("buttons found: %d (%d on screen), scroll frames %d"):format(#buttons, shown,
		main and main.scrollFrames and #main.scrollFrames or 0))
	r:Verdict(shown > 0, "SmartNavigation found the window's buttons on screen")
end

local function Caught(r, from, what)
	for i = from, #caught do
		local c = caught[i]
		r:Log(("caught %s: addon %s, function %s"):format(c.event, c.addon, c.fn))
	end
	r:Verdict(#caught < from, ("%s: no forbidden or blocked event (%d)"):format(what, #caught - from + 1))
end

ns.TestKit.Define({
	name = "welcomepad",
	key = "welcomePadTest",
	title = "Welcome window with the controller",
	about = "WoW Forever's welcome window hands itself to the controller and back; the Shoulder Cam greyed (hands off)",
	needs = "WoW Forever, your controller, out of combat",
	gamepad = true,
	files = { "Profiles/Welcome.lua" },
	context = function()
		return ("SmartNavigation %s, FrameControlsManager %s, profile %s, enabled %s"):format(
			tostring(Nav() ~= nil), tostring(Manager() ~= nil),
			tostring(ns.ActiveProfile and ns.ActiveProfile()), tostring(ns.db and ns.db.enabled))
	end,
	setup = function(r)
		for _, part in ipairs(PARTS) do r:Keep("wanted:" .. part, ns.ModuleWanted(part)) end
	end,
	putBack = function(extra)
		local w, m = Window(), Manager()
		if w and w:IsShown() then w:Hide() end
		if m and w and Listed() and not InCombatLockdown() then pcall(m.FrameHidden, m, w) end
		if StaticPopup_Hide then StaticPopup_Hide(ns.MODULES_RELOAD_POPUP) end
		local said = { "welcome window closed" }
		for _, part in ipairs(PARTS) do
			local want = extra["wanted:" .. part]
			if type(want) == "boolean" and ns.ModuleWanted(part) ~= want then
				ns.SetModuleWanted(part, want)
				said[#said + 1] = ("%s %s"):format(part, want and "wanted" or "left out")
			end
		end
		return table.concat(said, ", ")
	end,
	steps = {
		{ key = "joins", title = "the window hands itself to the controller", handsOff = true, run = function(r)
			r:Require(not InCombatLockdown(), "out of combat")
			r:Require(Nav() ~= nil and Manager() ~= nil, "the game's SmartNavigation and FrameControlsManager are there")
			r:Require(ns.WelcomeForever ~= nil, "WoW Forever's welcome window")
			local from = #caught + 1
			ns.WelcomeForever.Show() -- (Forever's /cine welcome; Classic Era's /cine welcome demo)
			r:Sleep(1)
			Caught(r, from, "opening")
			State(r, "opened")
			r:Verdict(ns.WelcomeForever.PadIn() == true, "the window says it handed itself over")
			r:Verdict(Panel() ~= nil and Listed(), "a SmartNavigation panel and on the manager's list, by itself")
			Buttons(r)
			local row = ns.WelcomeForever.Rows().shoulder
			r:Verdict(row and row.control.usable == false, "the Shoulder Cam switch greyed")
			local line = row and row.line and row.line:GetText() or ""
			r:Log("Shoulder Cam line: " .. line)
			r:Verdict(line ~= "" and row.line:IsShown(), "its line says why")
			r:Shot("the welcome window with the controller", { behind = Window() })
		end },
		{ key = "page", title = "page 2 handed over again", handsOff = true, run = function(r)
			local w = Window()
			if not (w and w:IsShown() and Panel()) then return r:Skip("not a panel (step 1)") end
			local primary, back = ns.WelcomeForever.Buttons()
			local from = #caught + 1
			primary:Click()
			r:Sleep(0.5)
			Caught(r, from, "page 2")
			State(r, "page 2")
			r:Verdict(ns.WelcomeForever.Page() == 2 and Panel() ~= nil and Listed(), "page 2, still the controller's")
			local nav = Nav()
			local b = nav and nav.GetCurrentButton and nav:GetCurrentButton()
			r:Verdict(b and InWindow(b) and b:IsVisible(), "the cursor on one of page 2's buttons on screen: " ..
				(b and Label(b) or "none"))
			Buttons(r)
			r:Shot("page 2 with the controller", { behind = w })
			back:Click()
			r:Sleep(0.5)
			r:Verdict(ns.WelcomeForever.Page() == 1 and Panel() ~= nil, "back on page 1, still the controller's")
		end },
		{ key = "move", title = "the cursor moved with the stick",
			proven = "qfd17: 7 of the window's buttons visited in 12 s (rule forever.gamepad.addon-frameshown)",
			run = function(r)
			local nav = Nav()
			if not Panel() then return r:Skip("not a panel (step 2): nothing to move over") end
			local seen, order, outside = {}, {}, 0
			-- (What the controller sent while it waited, read from the pad
			-- itself: run qe1b3's cursor stayed on the X for 10.6 s, and the
			-- log couldn't say whether a stick or the D-pad was pushed.)
			local sticks, pressed, reads = {}, {}, 0
			local function ReadPad()
				if not (C_GamePad and C_GamePad.GetDeviceMappedState) then return end
				local ok, state = pcall(C_GamePad.GetDeviceMappedState,
					C_GamePad.GetActiveDeviceID and C_GamePad.GetActiveDeviceID() or nil)
				if not ok or type(state) ~= "table" then return end
				reads = reads + 1
				if type(state.sticks) == "table" then
					for index, stick in ipairs(state.sticks) do
						if type(stick) == "table" and type(stick.len) == "number" and stick.len > 0.25 then
							local name = ns.PadStickName and ns.PadStickName(index) or tostring(index)
							sticks[name] = (sticks[name] or 0) + 1
						end
					end
				end
				if type(state.buttons) == "table" then
					for index, down in ipairs(state.buttons) do
						if down then
							local name = C_GamePad.ButtonIndexToBinding and C_GamePad.ButtonIndexToBinding(index) or index
							pressed[tostring(name)] = (pressed[tostring(name)] or 0) + 1
						end
					end
				end
			end
			local answer, which = r:WaitFor("Move the cursor around the welcome window with the left stick, then "
				.. "with the D-pad. Don't press A or any other button: it would click the window. Then say with the mouse.",
				{ buttons = { "It moved", "It didn't move" },
					check = function()
						ReadPad()
						local b = nav and nav.GetCurrentButton and nav:GetCurrentButton()
						if b and not seen[b] then
							seen[b] = true
							if InWindow(b) then order[#order + 1] = Label(b) else outside = outside + 1 end
						end
						return false
					end })
			r:Log(("the user: %s; buttons the cursor landed on in the window: %d, outside it: %d"):format(
				tostring(which or answer), #order, outside))
			for i, text in ipairs(order) do r:Log(("  %d %s"):format(i, text)) end
			local parts = {}
			for name, n in pairs(sticks) do parts[#parts + 1] = ("stick %s x%d"):format(name, n) end
			for name, n in pairs(pressed) do parts[#parts + 1] = ("%s x%d"):format(name, n) end
			table.sort(parts)
			r:Log(("pad while waiting (%d reads, every 0.2 s): %s"):format(reads,
				#parts > 0 and table.concat(parts, ", ") or "nothing pushed"))
			State(r, "after moving")
			r:Verdict(#order >= 2, "the cursor moved between the window's buttons")
		end },
		{ key = "close", title = "closed: the window lets the controller go", handsOff = true, run = function(r)
			local w = Window()
			if not (w and w:IsShown()) then return r:Fail("no welcome window") end
			local from = #caught + 1
			w:Hide() -- (as its X and Escape do)
			r:Sleep(0.5)
			State(r, "closed")
			Caught(r, from, "closing")
			r:Verdict(ns.WelcomeForever.PadIn() == false, "the window says it let go")
			r:Verdict(not Panel() and not Listed(), "the window is off both lists")
			local b = _G.GamepadSharedUtility and _G.GamepadSharedUtility.InputBindingManager
			local core = b and b.IsOnlyCoreBindingSetActive and b:IsOnlyCoreBindingSetActive()
			r:Verdict(core == true, "the controller's bindings back to the game's (core only)")
			r:Shot("closed: the screen with the controller back")
		end },
	},
})
