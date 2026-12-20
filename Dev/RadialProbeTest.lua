-- /cine debug radialprobe: can WoW Forever's gamepad menu (GamepadRadial,
-- Blizzard_Gamepad) be used with the gamepad UI off, forced open or rebuilt
-- from its own parts? (Tools/tests/gamepad-menu-key.md). Steps, the clean ones
-- first:
--   1 facts    the frame, its pages and entries, atlases, the buttons behind them
--   2 secure   one secure click each on bags, calendar, clock, friends, tracking
--   3 rebuild  our own wheel from the game's segment template and art (a shot)
--   4 force    GamepadRadial:Show() from addon code; aimed by the mouse; picks
--   5 after    your own keys after it (blocked actions are counted)
--   6 fight    the same in a fight, forced open once
--   7 reload   clears what the forced menu left behind
--   8 clean    the taint list after the reload
-- Into CinematicDB.radialProbeTestLog. Dev copy only.
-- luacheck: read globals GamepadRadial GamepadMode GamepadSharedUtility GamepadHudMode InputUtil IsBagOpen MinimapCluster Menu
local _, ns = ...
local Steps = ns.TestSteps

local mine, secure, shownPanels, panelsHooked = {}, {}, nil, false

local function HookPanels()
	if panelsHooked then return end
	panelsHooked = true
	hooksecurefunc("ShowUIPanel", function(frame)
		if shownPanels and frame and frame.GetName then
			shownPanels[#shownPanels + 1] = frame:GetName() or "a frame"
		end
	end)
end

local function Up(name)
	local frame = _G[name]
	return frame ~= nil and frame:IsShown() and true or false
end

-- The windows our picks can open: which are up.
local WINDOWS = { "CharacterFrame", "WorldMapFrame", "PlayerSpellsFrame", "SpellBookFrame", "CalendarFrame",
	"TimeManagerFrame", "SocialUIFrame", "FriendsFrame", "GameMenuFrame", "ProfessionsFrame" }

local function OpenNow()
	local list = {}
	for _, name in ipairs(WINDOWS) do
		if Up(name) then list[#list + 1] = name end
	end
	if IsBagOpen and IsBagOpen(0) then list[#list + 1] = "backpack" end
	return #list > 0 and table.concat(list, ", ") or "none"
end

-- Which of the game's fields our code has written into.
local function Taint(r, label)
	local manager = GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
	local list = {
		{ "bindings.currentCoreBindingActive", manager, "currentCoreBindingActive" },
		{ "bindings.activeBindings", manager, "activeBindings" },
		{ "radial.currentPage", GamepadRadial, "currentPage" },
		{ "radial.currentIndex", GamepadRadial, "currentIndex" },
		{ "radial.segmentOptions", GamepadRadial, "segmentOptions" },
		{ "CharacterMicroButton", _G, "CharacterMicroButton" },
		{ "CharacterFrame.selectedTab", _G.CharacterFrame, "selectedTab" },
		{ "WorldMapFrame.mapID", _G.WorldMapFrame, "mapID" },
	}
	local parts = {}
	for _, item in ipairs(list) do
		local name, owner, key = item[1], item[2], item[3]
		if owner then
			local ok, clean, by = pcall(issecurevariable, owner, key)
			parts[#parts + 1] = name .. "=" .. (not ok and "?" or clean and "clean" or "TAINTED by " .. tostring(by))
		end
	end
	r:Log(label .. ": " .. table.concat(parts, "; "))
end

local function Handler(key)
	return GamepadRadial and GamepadRadial.segmentOptions and GamepadRadial.segmentOptions[key]
end

local function EntryLine(key)
	local h = Handler(key)
	if not h then return key .. ": no handler" end
	local atlas = h.icons and h.icons.up
	local info = atlas and C_Texture.GetAtlasInfo(atlas)
	local button = h.button
	local state = "no button"
	if button then
		state = ("%s shown=%s enabled=%s"):format(button:GetName() or "a button", tostring(button:IsShown()),
			tostring(button:IsEnabled()))
	end
	return ("%s: label=%q atlas=%s (%s) %s%s"):format(key, tostring(h.label), tostring(atlas),
		info and (info.width .. "x" .. info.height) or "missing", state, h.contextOptions and " +context" or "")
end

-- Cursor from the frame's wheel centre, as a stick's x, y (dead in the middle).
local function CursorStick(frame)
	local x, y = GetCursorPosition()
	local scale = frame:GetEffectiveScale()
	local cx, cy = frame.Background:GetCenter()
	if not cx then return 0, 0 end
	local dx, dy = x / scale - cx, y / scale - cy
	local far = math.sqrt(dx * dx + dy * dy)
	if far < 60 then return 0, 0 end
	return dx / far, dy / far
end

local LABEL_SPOT = { { 60, 0 }, { 30, 45 }, { 0, 60 }, { -30, 45 }, { -60, 0 }, { -30, -45 }, { 0, -60 }, { 30, -45 } }

-- Our own wheel: the game's segment template, atlases and centre page.
local function Rebuild(r)
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetFrameStrata("DIALOG")
	frame:SetSize(400, 590)
	frame:SetPoint("CENTER")
	mine.rebuild = frame
	local back = frame:CreateTexture(nil, "OVERLAY", nil, -3)
	back:SetAtlas("gamepad-radial-menu-wheelbg", true)
	back:SetPoint("CENTER", 0, 10)
	local high = frame:CreateTexture(nil, "OVERLAY", nil, -2)
	high:SetAtlas("gamepad-radial-menu-selected", true)
	high:SetPoint("CENTER", back, 0, 150)
	high:SetRotation(math.rad(90 - 270))
	local page = GamepadRadial and GamepadRadial.mainMenuPages and GamepadRadial.mainMenuPages[2]
	local made = 0
	for i = 1, 8 do
		local ok, segment = pcall(CreateFrame, "Frame", nil, frame, "GamepadRadialSegmentTemplate")
		if not ok then
			r:Fail("CreateFrame with GamepadRadialSegmentTemplate: " .. tostring(segment))
			break
		end
		segment:SetID(i)
		local angle = math.rad((i - 1) * 45)
		segment:SetPoint("CENTER", back, 150 * math.cos(angle), 150 * math.sin(angle))
		local h = page and Handler(page.buttons[i])
		local atlas = h and h.icons and h.icons.up
		local info = atlas and C_Texture.GetAtlasInfo(atlas)
		if info and info.width > 0 and info.height > 0 then
			segment.SegmentIcon:SetAtlas(atlas)
			segment.SegmentIcon:SetScale(math.min(57 / info.width, 57 / info.height))
			segment.SegmentIcon:SetSize(info.width, info.height)
			segment.SegmentIcon:ClearAllPoints()
			segment.SegmentIcon:SetPoint("CENTER", -50 * math.cos(angle), -50 * math.sin(angle))
		end
		segment.IconLabel:ClearAllPoints()
		segment.IconLabel:SetPoint("CENTER", segment.SegmentIcon, "CENTER", LABEL_SPOT[i][1], LABEL_SPOT[i][2])
		segment.IconLabel:SetText(h and h.label or "")
		segment.SegmentDisabled:Hide()
		made = made + 1
	end
	return made
end

-- A secure button of ours, clicked by the player.
local function SecureButton(key, text, y)
	local button = secure[key]
	if not button then
		button = CreateFrame("Button", "CinematicRadialProbe" .. key, UIParent,
			"SecureActionButtonTemplate,UIPanelButtonTemplate")
		button:SetSize(320, 44)
		button:SetPoint("CENTER", 0, y)
		button:SetFrameStrata("FULLSCREEN_DIALOG")
		button:RegisterForClicks("AnyUp")
		button:SetAttribute("useOnKeyDown", false)
		button:SetScript("PostClick", function() button.clicked = true end)
		secure[key] = button
	end
	button.clicked = nil
	button:SetText(text)
	button:Show()
	return button
end

local function Cleanup()
	for _, button in pairs(secure) do
		if not InCombatLockdown() then button:Hide() end
	end
	if mine.rebuild then mine.rebuild:Hide() end
	if mine.aim then mine.aim:SetScript("OnUpdate", nil) end
	if mine.forced and GamepadRadial and GamepadRadial:IsShown() then GamepadRadial:Hide() end
	mine.forced, shownPanels = nil, nil
end

local function CloseThem(r)
	if OpenNow() == "none" then return end -- (a wait already true never ends)
	r:WaitFor("Press Escape until every window is closed", { check = function() return OpenNow() == "none" end })
end

local function Force(r)
	mine.forced = true
	local ok, err = pcall(GamepadRadial.Show, GamepadRadial)
	r:Sleep(0.5)
	r:Log(("Show(): ok=%s err=%s shown=%s visible=%s"):format(tostring(ok), tostring(err),
		tostring(GamepadRadial:IsShown()), tostring(GamepadRadial:IsVisible())))
	return ok and GamepadRadial:IsShown()
end

-- Aim by a synthetic stick, then let go: the game's own pick.
local function Pick(r, label, x, y)
	if not Force(r) then return r:Fail(label .. ": not up to pick from") end
	shownPanels = {}
	local ok, err = pcall(function()
		GamepadRadial:ProcessInput(x, y)
		local index = GamepadRadial.currentIndex
		local segment = GamepadRadial.SegmentList[index]
		r:Log(("%s: aimed at %s (%s)"):format(label, tostring(index), segment and segment:GetLabel() or "none"))
		GamepadRadial:ProcessInput(0, 0)
	end)
	r:Sleep(1)
	r:Log(("%s: ok=%s err=%s radial up=%s, panels shown: %s, windows up: %s"):format(label, tostring(ok),
		tostring(err), tostring(GamepadRadial:IsShown()), table.concat(shownPanels, ", "), OpenNow()))
	shownPanels = nil
	r:Verdict(ok and OpenNow() ~= "none", label .. ": its own pick opened a window")
	if GamepadRadial:IsShown() then GamepadRadial:Hide() end
	CloseThem(r)
end

ns.TestKit.Define({
	name = "radialprobe",
	key = "radialProbeTest",
	title = "Gamepad menu without a gamepad",
	about = "can the gamepad menu be forced open or rebuilt with the gamepad UI off",
	needs = "out of combat, with a mob to fight nearby",
	gamepad = false,
	files = { "Dev/RadialProbeTest.lua" },
	putBack = function() Cleanup() return "the probe's frames hidden" end,
	steps = {
		{ key = "facts", title = "the game's menu and its parts", proven = "q9221: exists, unprotected, opener refuses", run = function(r)
			r:Keep("probe", true)
			HookPanels()
			r:Log(("interface style %s, gamepad UI on=%s"):format(tostring(InputUtil.GetCurrentInterfaceStyle()),
				tostring(InputUtil.IsGamepadUIEnabled())))
			if not GamepadRadial then
				return r:Abort("GamepadRadial doesn't exist with the gamepad UI off")
			end
			r:Pass("GamepadRadial exists with the gamepad UI off")
			r:Fields("GamepadRadial", {
				protected = function() return GamepadRadial:IsProtected() end,
				forbidden = function() return GamepadRadial:IsForbidden() end,
				shown = function() return GamepadRadial:IsShown() end,
				keyboard = function() return GamepadRadial:IsKeyboardEnabled() end,
				openRadialBinding = function() return GetBindingKey("OPENRADIAL") end,
			})
			r:Probe("GamepadMode.OpenRadial()", GamepadMode.OpenRadial)
			r:Verdict(not GamepadRadial:IsShown(), "the game's own opener does nothing with the gamepad UI off")
			for p, page in ipairs(GamepadRadial.mainMenuPages or {}) do
				for i = 1, 8 do
					if page.buttons[i] then r:Log(("page %d slot %d %s"):format(p, i, EntryLine(page.buttons[i]))) end
				end
			end
			for _, atlas in ipairs({ "gamepad-radial-menu-wheelbg", "gamepad-radial-menu-selected",
				"gamepad-radial-menu-disabled", "gamepad-radial-menu-toptext", "gamepad-radial-menu-bottomtext",
				"gamepad-radialgamemenu-cursorbg-neutral" }) do
				local info = C_Texture.GetAtlasInfo(atlas)
				r:Log(("atlas %s: %s"):format(atlas, info and (info.width .. "x" .. info.height) or "missing"))
			end
			for _, name in ipairs({ "MainMenuBarBackpackButton", "GameTimeFrame", "TimeManagerClockButton",
				"QuickJoinToastButton" }) do
				local button = _G[name]
				r:Log(("button %s: %s"):format(name, button and ("shown=" .. tostring(button:IsShown()) .. " enabled="
					.. tostring(button:IsEnabled())) or "missing"))
			end
			r:Log("tracking button: " .. tostring(MinimapCluster and MinimapCluster.Tracking
				and MinimapCluster.Tracking.Button ~= nil))
			Taint(r, "taint before anything")
		end },
		{ key = "secure", title = "one secure click for the other entries", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			HookPanels()
			shownPanels = {}
			local first = SecureButton("Macro", "1: bags, calendar, clock, friends", -40)
			first:SetAttribute("type", "macro")
			first:SetAttribute("macrotext", "/click MainMenuBarBackpackButton\n/click GameTimeFrame\n"
				.. "/click TimeManagerClockButton\n/click QuickJoinToastButton")
			r:WaitFor("Click button 1 in the middle of the screen", { check = function() return first.clicked end })
			first:Hide()
			r:Sleep(1)
			r:Log(("button 1: panels shown: %s | windows up: %s"):format(table.concat(shownPanels, ", "), OpenNow()))
			r:Verdict(IsBagOpen(0) and true or false, "bags opened by a secure click")
			r:Verdict(Up("TimeManagerFrame"), "clock opened by a secure click")
			r:Shot("after button 1")
			CloseThem(r)
			local tracking = MinimapCluster and MinimapCluster.Tracking and MinimapCluster.Tracking.Button
			if tracking then
				local second = SecureButton("Click", "2: tracking menu", -40)
				second:SetAttribute("type", "click")
				second:SetAttribute("clickbutton", tracking)
				r:WaitFor("Click button 2", { check = function() return second.clicked end })
				second:Hide()
				r:Sleep(0.5)
				local menu = Menu and Menu.GetManager and Menu.GetManager():GetOpenMenu()
				r:Verdict(menu ~= nil, "tracking menu opened by a secure click")
				r:Shot("after button 2")
				if menu then
					r:WaitFor("Press Escape to close the menu", { check = function()
						return not Menu.GetManager():GetOpenMenu()
					end })
				end
			end
			shownPanels = nil
		end },
		{ key = "rebuild", title = "our own wheel from the game's parts", proven = "q9221: 8 segments, shot", run = function(r)
			local made = Rebuild(r)
			r:Verdict(made == 8, made .. " segments made from the game's template")
			r:Shot("our rebuild of the centre page", { behind = mine.rebuild })
			mine.rebuild:Hide()
		end },
		{ key = "force", title = "the game's menu forced open", proven = "q9221: up, aimed, picks; taints", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			HookPanels()
			if not Force(r) then return r:Fail("Show() did not bring it up") end
			r:Pass("Show() brought the game's menu up")
			r:Log(("header %q, page %s, HUD mode shown=%s, top binding set %s, keyboard=%s propagates=%s"):format(
				tostring(GamepadRadial.HeaderText:GetText()), tostring(GamepadRadial.currentMainMenuPageIndex),
				tostring(GamepadHudMode and GamepadHudMode:IsShown()),
				tostring(GamepadSharedUtility.InputBindingManager:PeekName()),
				tostring(GamepadRadial:IsKeyboardEnabled()),
				tostring(GamepadRadial.GetPropagateKeyboardInput and GamepadRadial:GetPropagateKeyboardInput())))
			for i, segment in ipairs(GamepadRadial.SegmentList) do
				r:Log(("segment %d: shown=%s %s atlas=%s"):format(i, tostring(segment:IsShown()), segment:GetLabel(),
					tostring(segment.SegmentIcon:GetAtlas())))
			end
			r:Shot("forced open, as it comes")
			mine.aim = mine.aim or CreateFrame("Frame")
			local failed
			mine.aim:SetScript("OnUpdate", function(self)
				local ok, err = pcall(function() -- (never an empty stick: that is a pick)
					local x, y = CursorStick(GamepadRadial)
					if x ~= 0 or y ~= 0 then GamepadRadial:ProcessInput(x, y) end
				end)
				if not ok then
					failed = tostring(err)
					self:SetScript("OnUpdate", nil)
				end
			end)
			local _, answer = r:WaitFor("Move the mouse round the wheel. Does the highlight follow it?",
				{ buttons = { "Yes", "No" } })
			mine.aim:SetScript("OnUpdate", nil)
			r:Log("aim error: " .. tostring(failed))
			r:Verdict(answer == "Yes", "the mouse can aim the forced menu (you said " .. tostring(answer) .. ")")
			GamepadRadial:Hide()
			r:Sleep(0.5)
			Taint(r, "taint after show and hide")
			Pick(r, "character", 0, 1)
			Pick(r, "map", -1, 0)
			Pick(r, "spellbook", 0.707, -0.707)
			Taint(r, "taint after its picks")
			mine.forced = nil
		end },
		{ key = "after", title = "your own windows after it", proven = "q9221: blocked in the fight after, no need", run = function(r)
			r:WaitFor("Open your Character window, then your Spellbook (cast a spell from it), then the Map, "
				.. "your usual way. Close them all, then click Done.", { buttons = { "Done" } })
			r:Log("windows still up: " .. OpenNow())
			Taint(r, "taint after your keys")
		end },
		{ key = "fight", title = "a fight after it", proven = "q9221: up in a fight, bar calls blocked", run = function(r)
			if not Steps.Need(r, "fight") then return r:Skip("no fight") end
			if Force(r) then
				r:Pass("Show() works in a fight")
				r:Shot("forced open in a fight")
				GamepadRadial:Hide()
			else
				r:Fail("Show() did not bring it up in a fight")
			end
			mine.forced = nil
			r:WaitFor("Keep fighting: use a few abilities, press B and C. Then click Done.", { buttons = { "Done" } })
			Taint(r, "taint after the fight")
		end },
		{ key = "reload", title = "reload to clear it", run = function(r)
			Cleanup()
			Steps.Need(r, "outOfFight")
			r:WaitFor("Click Reload (it clears what the forced menu left)",
				{ buttons = { { kind = "reload" } } })
		end },
		{ key = "clean", title = "after the reload", run = function(r)
			r:Sleep(1)
			Taint(r, "taint after the reload")
		end },
	},
})
