-- /cine debug wheelpad: the Menu wheel's gamepad look (menuWheelPad,
-- QoL/MenuWheel.lua; Tools/tests/gamepad-menu-key.md). Steps:
--   1 layout  what each of the 15 places clicks, as laid out (hands off)
--   2 pages   the wheel up, the mouse wheel through its three pages (shots)
--   3 picks   Bags (a /click) and Character (a micro button) from it
--   4 fight   in a fight: page turned, Social picked, nothing blocked
-- Uses your own Menu wheel key. Into CinematicDB.menuWheelPadTestLog. Dev only.
-- luacheck: read globals IsBagOpen
local _, ns = ...
local Steps = ns.TestSteps

local ACTION = "CLICK CinematicMenuWheelButton:LeftButton"

local function Wheel()
	return _G.CinematicMenuWheel
end

local function Attr(button, name)
	local frame = _G[button]
	return frame and frame:GetAttribute(name)
end

local function Up(name)
	local frame = _G[name]
	return frame ~= nil and frame:IsShown() and true or false
end

local function Key(r)
	local key = GetBindingKey(ACTION)
	if key then return key end
	r:WaitFor("The Menu wheel needs a key: Options, Keybindings, Cinematic, \"Menu wheel (hold)\"", {
		check = function() return GetBindingKey(ACTION) ~= nil end })
	return GetBindingKey(ACTION)
end

local function OnPage(page)
	return function()
		local wheel = Wheel()
		return wheel:IsShown() and wheel:GetAttribute("page") == page
	end
end

ns.TestKit.Define({
	name = "wheelpad",
	key = "menuWheelPadTest",
	title = "Menu wheel, gamepad menu look",
	about = "the gamepad menu's look on your Menu wheel key: pages, picks, and a fight",
	needs = "a mob to fight nearby",
	gamepad = false,
	settings = { "menuWheelPad", "loadQoL", "wheelMenuOn" },
	files = { "QoL/MenuWheel.lua", "QoL/WheelsPage.lua", "Dev/MenuWheelPadTest.lua" },
	steps = {
		-- (The Menu wheel is Quality of Life's: left out, it's loaded for the
		-- run, one Reload; the switches are put back at the end.)
		{ key = "load", title = "the Menu wheel loaded", run = function(r)
			Steps.Need(r, "outOfFight")
			r:Set("wheelMenuOn", true)
			r:Set("menuWheelPad", true)
			if ns.ModuleLoaded("qol") then
				ns.ApplyWheelSwitches()
				return r:Log("Quality of Life already loaded")
			end
			r:Set("loadQoL", true)
			r:WaitFor("Click Reload, to load the Menu wheel (switched off again at the end).",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "layout", title = "what each place clicks", proven = "qd632: 15 of 15", run = function(r)
			if not ns.ModuleLoaded("qol") then return r:Abort("Quality of Life not loaded: no Menu wheel") end
			if not Steps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			r:Set("menuWheelPad", true)
			ns.BuildMenuWheel()
			r:Verdict(Wheel():GetAttribute("pad") == true, "laid out as the gamepad look")
			local count = 0
			for p = 1, 3 do
				for i = 1, 8 do
					local at = "p" .. p .. "s" .. i
					local kind = Attr("CinematicMenuWheelButton", "type-" .. at)
					if kind then
						count = count + 1
						local target = Attr("CinematicMenuWheelButton", "clickbutton-" .. at)
						r:Log(("%s: %s %s"):format(at, kind, tostring(Attr("CinematicMenuWheelButton", "macrotext-" .. at)
							or (target and (target.GetName and target:GetName() or "our opener")))))
					end
				end
			end
			r:Verdict(count >= 13, count .. " of 15 places do something")
		end },
		{ key = "pages", title = "its three pages", proven = "qd632: turns, aims, looks right", run = function(r)
			local key = Key(r)
			r:WaitFor(("Tap %s without moving the mouse: the wheel stays up. Leave it."):format(key),
				{ check = OnPage(2) })
			r:Sleep(0.5)
			r:Shot("middle page")
			r:WaitFor("Turn the mouse wheel down one notch", { check = OnPage(3) })
			r:Sleep(0.5)
			r:Shot("right page")
			r:WaitFor("One more notch down", { check = OnPage(1) })
			r:Sleep(0.5)
			r:Shot("left page")
			r:Pass("the mouse wheel turned through all three pages")
			local _, answer = r:WaitFor("Move the mouse round it. Does the highlight follow, and does it look "
				.. "like the gamepad menu?", { buttons = { "Yes", "No" } })
			r:Verdict(answer == "Yes", "it looks and aims right (you said " .. tostring(answer) .. ")")
			if Wheel():IsShown() then
				r:WaitFor("Press Escape to close it", { check = function() return not Wheel():IsShown() end })
			end
		end },
		-- (Bags stands for the /click places; a micro button's pick is the
		-- Menu wheel's own, long proven.)
		{ key = "picks", title = "Bags", proven = "qd632: opened", run = function(r)
			local key = Key(r)
			r:WaitFor(("Hold %s, point at Bags (right), let go. Then close the bag."):format(key), {
				check = function() return IsBagOpen(0) and true or false end })
			r:Pass("Bags opened from the wheel")
		end },
		-- (qd632 had the header's band over the top names: it's higher since.)
		{ key = "header", title = "the header clear of the wheel", proven = "q4a41: shot, clear", run = function(r)
			local key = Key(r)
			r:WaitFor(("Tap %s without moving the mouse, and leave the wheel up"):format(key), { check = OnPage(2) })
			r:Sleep(0.5)
			r:Shot("middle page, header moved up")
			r:WaitFor("Press Escape to close it", { check = function() return not Wheel():IsShown() end })
		end },
		-- (qd632: the mob died before Social was up, so it proved nothing. A
		-- pick made out of the fight is asked again.)
		{ key = "fight", title = "Social picked in a fight", proven = "q4a41: open with the fight on", run = function(r)
			if not Steps.Need(r, "fight") then return r:Skip("no fight") end
			local key = Key(r)
			local turned, late
			r:WaitFor(("In a fight: hold %s, one notch up, point at Social (left), let go. If your mob died first, "
				.. "close Friends, pull another and do it again."):format(key), {
				check = function()
					turned = turned or OnPage(1)() and InCombatLockdown() or nil
					if not (Up("SocialUIFrame") or Up("FriendsFrame")) then return false end
					if InCombatLockdown() then return true end
					late = true
					return false
				end })
			r:Log("Social was also seen open out of a fight: " .. tostring(late == true))
			r:Verdict(turned == true, "the page turned during the fight")
			r:Pass("Social open with the fight still on")
			r:Shot("social in a fight")
			r:WaitFor("Press Escape to close it, finish the fight, then click Done", { buttons = { "Done" } })
		end },
	},
})
