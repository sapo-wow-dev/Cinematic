-- /cine debug wheelpad: the Menu wheel's gamepad look (menuWheelPad,
-- QoL/MenuWheel.lua; Tools/tests/gamepad-menu-key.md). Steps:
--   1 layout  what each of the 17 places clicks, as laid out (hands off)
--   2 pages   the wheel up, the mouse wheel through its three pages (shots,
--             each page's icon and name spots kept), Talents lit (a shot)
--   3 picks   Bags (a /click) and Character (a micro button) from it
--   4 chat    Chat (a /run opening the chat box) from it: the chat box opens
--   5 fight   in a fight: page turned, Social picked, nothing blocked
--   6 compare the game's own wheel forced up (it taints: a Reload ends it),
--             each page measured like ours: icon and name spots over the
--             art's width, and a shot of each
-- Uses your own Menu wheel key. Into CinematicDB.menuWheelPadTestLog. Dev only.
-- luacheck: read globals IsBagOpen GamepadRadial ChatEdit_GetActiveWindow
local _, ns = ...
local Steps = ns.TestSteps

local ACTION = "CLICK CinematicMenuWheelButton:LeftButton"
local WORST = 0.008 -- a spot may be this far from the game's, over the art's width (about 3 px)

-- A place's icon or name: where its middle is from the art's middle, over the
-- art's width, so two wheels at different sizes compare.
local function Spot(region, art)
	local scale, artScale = Steps.Num(region:GetEffectiveScale()), Steps.Num(art:GetEffectiveScale())
	local x, y = region:GetCenter()
	local ax, ay = art:GetCenter()
	local width = Steps.Num(art:GetWidth())
	x, y, ax, ay = Steps.Num(x), Steps.Num(y), Steps.Num(ax), Steps.Num(ay)
	if not (scale and artScale and x and y and ax and ay and width and width > 0) then return nil end
	return { (x * scale - ax * artScale) / (width * artScale), (y * scale - ay * artScale) / (width * artScale) }
end

-- Ours, by place: { icon spot, name spot }, for the page shown.
local function OursNow()
	local pad = ns.MenuWheelPadFrame()
	local rows = {}
	for i, place in ipairs(pad.places) do
		if place.icon:IsShown() then
			rows[i] = { Spot(place.icon, pad.bg), Spot(place.text, pad.bg) }
		end
	end
	return rows
end

-- The game's, the same way.
local function GameNow()
	local rows = {}
	for i, segment in ipairs(GamepadRadial.SegmentList) do
		if segment:IsShown() then
			rows[i] = { Spot(segment.SegmentIcon, GamepadRadial.Background),
				Spot(segment.IconLabel, GamepadRadial.Background) }
		end
	end
	return rows
end

local ours = {} -- by page, from the pages step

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
		{ key = "layout", title = "what each place clicks", run = function(r)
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
			-- (17 in all: View Buffs and Minimap Settings are left out; PvP's art may be missing.)
			r:Verdict(count >= 16, count .. " of 17 places do something")
			r:Verdict(Attr("CinematicMenuWheelButton", "macrotext-p2s6") == "/run ChatFrame_OpenChat('')", "Chat opens the chat box")
		end },
		{ key = "pages", title = "its three pages", proven = "qe3c7: three pages, Talents lit, spots measured", run = function(r)
			local key = Key(r)
			local pad = ns.MenuWheelPadFrame()
			r:WaitFor(("Tap %s without moving the mouse: the wheel stays up. Leave it."):format(key),
				{ check = OnPage(2) })
			r:Sleep(0.5)
			ours[2] = OursNow()
			r:Shot("middle page")
			-- (The highlight: the game's is on Talents in its shot, so is ours.)
			r:WaitFor("Move the mouse a little up and left, onto Talents, and rest there", {
				check = function()
					local light = pad.light
					if not light:IsShown() then return false end
					local _, _, _, x, y = light:GetPoint()
					x, y = Steps.Num(x), Steps.Num(y)
					return x ~= nil and y ~= nil and x < -50 and y > 50
				end })
			r:Sleep(0.5)
			r:Shot("middle page, Talents lit")
			r:WaitFor("Turn the mouse wheel down one notch", { check = OnPage(3) })
			r:Sleep(0.5)
			ours[3] = OursNow()
			r:Shot("right page")
			r:WaitFor("One more notch down", { check = OnPage(1) })
			r:Sleep(0.5)
			ours[1] = OursNow()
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
		-- (Chat is a /run line: qe3c7 showed a bare /s opens nothing. PvP's /pvp flags you, so the
		-- test never picks it: only that it's laid out.)
		{ key = "chat", title = "Chat from it", run = function(r)
			local key = Key(r)
			local opened
			r:WaitFor(("Hold %s, point at Chat (lower left), let go."):format(key), {
				check = function()
					local box = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
					opened = box ~= nil and box:IsShown() and true or false
					return opened
				end })
			r:Pass("the chat box opened from the wheel")
			r:WaitFor("Press Escape to close the chat box", { check = function()
				local box = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
				return not (box and box:IsShown())
			end })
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
		-- (Last: forcing the game's wheel up taints, until a Reload.)
		{ key = "compare", title = "ours next to the game's wheel", proven = "qe3c7: 0.0000 off on all three pages", run = function(r)
			if not GamepadRadial then return r:Skip("this client has no GamepadRadial") end
			if not (ours[1] and ours[2] and ours[3]) then
				return r:Skip("ours wasn't measured: run the pages step in the same run")
			end
			if not Steps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			r:Log("the game's wheel taints until the Reload at the end")
			local ok, err = pcall(GamepadRadial.Show, GamepadRadial) -- dont-ok: radial-forced-fight-blocked this step measures the game's own wheel, last, and ends in a Reload
			if not ok or not GamepadRadial:IsShown() then
				return r:Fail("the game's wheel didn't come up: " .. tostring(err))
			end
			for _, page in ipairs({ 2, 3, 1 }) do
				GamepadRadial:ActivateRadial(page)
				r:Sleep(0.5)
				local game = GameNow()
				local worst, where, seen = 0, nil, 0
				for i, row in pairs(game) do
					local mine = ours[page][i]
					for part = 1, 2 do
						local a, b = mine and mine[part], row[part]
						local name = part == 1 and "icon" or "name"
						if a and b then
							seen = seen + 1
							local off = math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
							r:Log(("page %d place %d %s: ours %.4f,%.4f game %.4f,%.4f off %.4f"):format(
								page, i, name, a[1], a[2], b[1], b[2], off))
							if off > worst then worst, where = off, ("place %d %s"):format(i, name) end
						elseif b and not a then
							r:Log(("page %d place %d %s: the game has it, ours does not"):format(page, i, name))
						end
					end
				end
				-- (A place only the game has, or only we have, is logged above: PvP's art, left out ones.)
				r:Verdict(seen > 0 and worst <= WORST, ("page %d: %d spots, the worst %.4f (%s), allowed %.4f"):format(
					page, seen, worst, tostring(where), WORST))
				if page == 2 then
					r:Shot("the game's middle page")
					GamepadRadial:BeginSelection(4)
					r:Sleep(0.5)
					r:Shot("the game's middle page, Talents lit")
					GamepadRadial:EndSelection()
				else
					r:Shot(page == 3 and "the game's right page" or "the game's left page")
				end
			end
			-- (Not hidden from here: its OnHide runs the game's binding code under
			-- our taint, 3 errors in qe3c7. The Reload ends it.)
			r:WaitFor("The game's wheel taints until a Reload: click Reload.",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
	},
})
