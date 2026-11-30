-- /cine debug padroll: loot rolls on WoW Forever's gamepad UI. A player
-- (CurseForge, 2026-11-30) with a controller: "I can't see the item's
-- description when it comes up to roll" and "the gamepad loses the ability to
-- do anything every so often, I have to reload". With the gamepad UI on, the
-- game hides its roll frames (GroupLootContainer_InitGamepad) and lists rolls
-- in GamepadGroupLootRollFrame instead (top left), whose cards show the item's
-- tooltip when the controller's cursor is on them. Roll Vision's cards
-- (Visions/RollWindow.lua) show it only on a mouse hover. This run:
--   1 start   the gamepad UI checked first (only you can turn it on); the
--             roll frames' state: who listens to START_LOOT_ROLL, Roll
--             Vision's settings, the game's gamepad roll list's spot, a taint
--             scan of the roll frames, the controller's cursor and the tooltip
--   2 window  Roll Vision's test rolls up (your own items): where they sit next
--             to the game's gamepad roll list, what the controller's cursor
--             is on, a taint scan, a shot
--   3 reach   the one thing to do: move the controller's cursor onto the first
--             card's item icon. Did the item's tooltip show? (Our watcher on
--             the icon says if it was ever entered, and who owns the tooltip.)
--   4 after   the test rolls gone: the cursor, the bindings, a taint scan, any
--             blocked call
-- Into CinematicDB.padRollTestLog. Dev copy only.
local _, ns = ...

local ROOTS = { "GamepadGroupLootRollFrame", "GroupLootContainer", "SmartNavigation", "GamepadSharedUtility",
	"GameTooltip" }

local caught = {}
local watch = CreateFrame("Frame")
for _, event in ipairs({ "ADDON_ACTION_FORBIDDEN", "ADDON_ACTION_BLOCKED" }) do
	pcall(watch.RegisterEvent, watch, event)
end
watch:SetScript("OnEvent", function(_, event, addon, fn)
	caught[#caught + 1] = { event = event, addon = tostring(addon), fn = tostring(fn),
		stack = debugstack and debugstack(2, 30, 0) or "" }
end)

local function PadUI()
	return _G.InputUtil and _G.InputUtil.IsGamepadUIEnabled and _G.InputUtil.IsGamepadUIEnabled() == true or false
end

local function Window() return _G.CinematicRolls end
local function WindowUp() local w = Window() return w ~= nil and w:IsShown() end

-- A frame's box in UIParent's units, or nil.
local function Box(frame)
	if not (frame and frame.GetLeft) then return nil end
	local ok, l, r, t, b = pcall(function() return frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom() end)
	if not (ok and l and r and t and b) then return nil end
	local ui = UIParent:GetEffectiveScale()
	local s = frame:GetEffectiveScale() / (ui > 0 and ui or 1)
	return l * s, r * s, t * s, b * s
end

local function BoxText(frame)
	local l, r, t, b = Box(frame)
	if not l then return "no box" end
	return ("left %d right %d top %d bottom %d"):format(l, r, t, b)
end

local function Overlap(a, b)
	local al, ar, at, ab = Box(a)
	local bl, br, bt, bb = Box(b)
	if not (al and bl) then return "unknown" end
	return tostring(al < br and bl < ar and ab < bt and bb < at)
end

-- The cards on Roll Vision's window (each with its icon's hover button).
local function Cards()
	local list, w = {}, Window()
	if not w then return list end
	for _, child in ipairs({ w:GetChildren() }) do
		if child.hover and child:IsShown() then list[#list + 1] = child end
	end
	local function Top(f) return select(3, Box(f)) or 0 end
	table.sort(list, function(x, y) return Top(x) > Top(y) end)
	return list
end

local function Name(frame)
	if not frame then return "nil" end
	local ok, name = pcall(frame.GetDebugName or frame.GetName, frame)
	return ok and tostring(name) or "?"
end

local function Nav(r, label)
	local nav = _G.SmartNavigation
	local fcm = _G.GamepadMode and _G.GamepadMode.FrameControlsManager
	r:Fields(label .. ": controller cursor", {
		activeFrame = function() return nav and nav.GetActiveFrame and Name(nav:GetActiveFrame()) end,
		currentButton = function() return nav and nav.GetCurrentButton and Name(nav:GetCurrentButton()) end,
		managerFrame = function() return fcm and fcm.GetActiveFrame and Name(fcm:GetActiveFrame()) end,
		tooltipShown = function() return GameTooltip:IsShown() end,
		tooltipOwner = function() return Name(GameTooltip:GetOwner()) end,
		coreBindingsOnly = function()
			local m = _G.GamepadSharedUtility and _G.GamepadSharedUtility.InputBindingManager
			return m and m.IsOnlyCoreBindingSetActive and m:IsOnlyCoreBindingSetActive()
		end,
	})
end

local function Scan(r, label)
	if not ns.SettingsTaintScan then r:Log(label .. ": no taint scan (BlockedLineTest.lua)") return end
	ns.SettingsTaintScan(label, 40, function(text) r:Log(text) end, ROOTS)
end

local function Caught(r, from, what)
	local ours = 0
	for i = from, #caught do
		local c = caught[i]
		if c.addon:find("Cinematic", 1, true) then ours = ours + 1 end
		r:Log(("caught %s: addon %s, function %s\n%s"):format(c.event, c.addon, c.fn, c.stack))
	end
	r:Verdict(ours == 0, ("%s: no forbidden or blocked call naming Cinematic (%d event(s) in all)"):format(
		what, #caught - from + 1))
end

local function Require(r)
	r:Require(PadUI(), "the gamepad UI is on")
end

-- Each card icon's entries, from our watcher (hooked once per card).
local entered, hooked = {}, {}
local function HookIcons()
	for i, card in ipairs(Cards()) do
		if not hooked[card.hover] then
			hooked[card.hover] = true
			card.hover:HookScript("OnEnter", function(self)
				entered[#entered + 1] = ("card %d icon entered, tooltip shown %s, owner %s, mouse over %s"):format(
					i, tostring(GameTooltip:IsShown()), Name(GameTooltip:GetOwner()), tostring(self:IsMouseOver()))
			end)
		end
	end
end

-- A made-up roll in the game's own gamepad roll list, no drop needed: the
-- calls its cards read (GetLootRollItemInfo, GetLootRollTimeLeft, RollOnLoot,
-- GameTooltip:SetLootRollItem) answer for FAKE_ID with an item you wear.
-- Taints the game's list for the session: a Reload follows.
local FAKE_ID = 990001
local fake = { on = false, picks = {}, saved = {}, links = {} } -- links[rollID] = item link

-- Two different items you wear (or the same one twice).
local function WornLinks()
	local list = {}
	for slot = 1, 19 do
		local link = GetInventoryItemLink("player", slot)
		if type(link) == "string" then list[#list + 1] = link end
		if #list == 2 then break end
	end
	if #list == 1 then list[2] = list[1] end
	return list
end

local ItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo -- (Forever: C_Item only)

local function FakeOn(links)
	if fake.on then return end
	fake.on = true
	wipe(fake.links)
	for i, link in ipairs(links) do fake.links[FAKE_ID + i - 1] = link end
	for _, key in ipairs({ "GetLootRollItemInfo", "GetLootRollTimeLeft", "RollOnLoot", "GetLootRollItemLink" }) do
		fake.saved[key] = _G[key]
	end
	_G.GetLootRollItemInfo = function(id, ...)
		local link = fake.links[id]
		if link then
			local name, _, quality, _, _, _, _, _, _, texture = ItemInfo(link)
			return texture or 134400, name or "Test item", 1, quality or 2, false, true, true, false, 0, 0, 0, 0, false
		end
		return fake.saved.GetLootRollItemInfo(id, ...)
	end
	_G.GetLootRollTimeLeft = function(id, ...)
		if fake.links[id] then return 60000 end
		return fake.saved.GetLootRollTimeLeft(id, ...)
	end
	_G.GetLootRollItemLink = function(id, ...)
		if fake.links[id] then return fake.links[id] end
		return fake.saved.GetLootRollItemLink(id, ...)
	end
	_G.RollOnLoot = function(id, pick, ...)
		if fake.links[id] then
			fake.picks[#fake.picks + 1] = pick
			return
		end
		return fake.saved.RollOnLoot(id, pick, ...)
	end
	if not fake.tipHooked then
		fake.tipHooked = true
		hooksecurefunc(GameTooltip, "SetLootRollItem", function(tip, id)
			if fake.on and fake.links[id] then tip:SetHyperlink(fake.links[id]) tip:Show() end
		end)
	end
end

local function FakeOff()
	if not fake.on then return end
	local gp = _G.GamepadGroupLootRollFrame
	for id in pairs(fake.links) do
		if gp and gp.RemoveRoll then pcall(gp.RemoveRoll, gp, id) end
	end
	for key, fn in pairs(fake.saved) do _G[key] = fn end -- dont-ok: test-global-swap-taint (the game's gamepad roll list reads these globals itself, no argument to hand in; the test ends with a Reload)
	fake.on = false
end

-- Feeds the game's list a made-up START_LOOT_ROLL for each made-up roll.
local function FeedList(r)
	local gp = _G.GamepadGroupLootRollFrame
	for id in pairs(fake.links) do
		local ok, err = pcall(gp:GetScript("OnEvent"), gp, "START_LOOT_ROLL", id, 60000)
		r:Log(("game list fed START_LOOT_ROLL %d: %s %s"):format(id, tostring(ok), tostring(err)))
	end
end

-- A check that gives up after 5 s (the verdict after it says what came).
local function Within(fn)
	local stop = GetTime() + 5
	return function() return fn() or GetTime() > stop end
end

-- Roll Vision's tooltip beside the game's list (Visions/RollWindow.lua).
local function PadTip() return _G.CinematicRollPadTip end
local function PadTipText()
	local tip = PadTip()
	local line = tip and _G[tip:GetName() .. "TextLeft1"]
	return line and line:GetText()
end

-- What the controller's cursor is on in the game's list: its roll, if a card.
local function SelectedRoll()
	local nav = _G.SmartNavigation
	local button = nav and nav.GetCurrentButton and nav:GetCurrentButton()
	local card = button
	for _ = 1, 4 do
		if not card or card.rollID then break end
		card = card.GetParent and card:GetParent()
	end
	if card and card.rollID then return card.rollID, Name(button) end
	-- (Run q4534: the list focused, the cursor on no button. The list keeps
	-- its own pick: waitingRolls[selectedRollIndex].)
	local gp = _G.GamepadGroupLootRollFrame
	local i = gp and gp.selectedRollIndex
	local roll = i and gp.waitingRolls and gp.waitingRolls[i]
	return roll and roll.rollID, "list pick " .. tostring(i)
end

ns.TestKit.Define({
	name = "padroll",
	key = "padRollTest",
	title = "Loot rolls with the controller",
	about = "Roll Vision on the gamepad UI: where it sits by the game's roll list, can the controller show an item's tooltip, does anything block (Forever)",
	needs = "WoW Forever, the gamepad UI on, your controller",
	files = { "Visions/RollWindow.lua", "QoL/CenterPanels.lua" },
	settings = { rollWindow = true },
	context = function()
		return ("gamepad UI %s, rollWindow %s, rollFade %s, rollPlace %s, BugGrabber %s, SmartNavigation %s"):format(
			tostring(PadUI()), tostring(ns.db and ns.db.rollWindow), tostring(ns.db and ns.db.rollFade),
			tostring(ns.db and ns.db.rollPlace), tostring(ns.AddonUp and ns.AddonUp("!BugGrabber")),
			tostring(_G.SmartNavigation ~= nil))
	end,
	steps = {
		{ key = "start", title = "the gamepad UI on; the roll frames at the start", run = function(r)
			if not PadUI() then
				-- (Ticking it reloads the UI by itself: rule forever.gamepad.interface-style-reloads-ui.)
				r:SaveResume()
				r:WaitFor("Turn on the gamepad UI: Escape, Options, Gamepad, tick Enable Gamepad UI. Then close Settings",
					{ check = function() return PadUI() and not (SettingsPanel and SettingsPanel:IsShown()) end })
				r:WaitFor("Reload, so the test starts clean with the gamepad UI on",
					{ check = function() return false end, buttons = { { kind = "reload" } } })
				return
			end
			Require(r)
			local gp = _G.GamepadGroupLootRollFrame
			r:Fields("roll frames", {
				gamepadListExists = function() return gp ~= nil end,
				gamepadListShown = function() return gp and gp:IsShown() end,
				gamepadListBox = function() return BoxText(gp) end,
				gamepadListStartRoll = function() return gp and gp:IsEventRegistered("START_LOOT_ROLL") end,
				uiParentStartRoll = function() return UIParent:IsEventRegistered("START_LOOT_ROLL") end,
				containerShown = function() return GroupLootContainer and GroupLootContainer:IsShown() end,
				containerBox = function() return BoxText(GroupLootContainer) end,
				gameFrame1Shown = function() return _G.GroupLootFrame1 and _G.GroupLootFrame1:IsShown() end,
			})
			r:Probe("Roll Vision steps aside now (Competing)", function()
				return ns.RollVisionActive and ns.RollVisionActive()
			end)
			Nav(r, "start")
			Scan(r, "taint at the start")
		end },
		{ key = "window", title = "Roll Vision's test rolls up, by the game's gamepad roll list", run = function(r)
			Require(r)
			local from = #caught + 1
			ns.TestRollWindow(true)
			r:WaitFor("Showing Roll Vision's test rolls", { handsOff = true, check = WindowUp })
			r:Sleep(1)
			local gp = _G.GamepadGroupLootRollFrame
			r:Log("Roll Vision window: " .. BoxText(Window()) .. ", strata " .. tostring(Window():GetFrameStrata()))
			r:Log("game's gamepad roll list (where it comes up): " .. BoxText(gp))
			r:Probe("Roll Vision covers the game's gamepad roll list", Overlap, Window(), gp)
			for i, card in ipairs(Cards()) do
				r:Log(("card %d: %s, icon %s, link %s"):format(i, BoxText(card), BoxText(card.hover),
					tostring(card.link)))
			end
			Nav(r, "test rolls up")
			Scan(r, "taint, test rolls up")
			r:Shot("Roll Vision's test rolls, gamepad UI on", { behind = Window() })
			Caught(r, from, "test rolls up")
		end },
		{ key = "reach", title = "the controller's cursor onto a card's item icon", run = function(r)
			Require(r)
			local from = #caught + 1
			wipe(entered)
			if not WindowUp() then ns.TestRollWindow(true) end
			r:WaitFor("Showing Roll Vision's test rolls", { handsOff = true, check = WindowUp })
			HookIcons()
			local _, answer = r:WaitFor("With the controller only (no mouse), move its cursor onto the item icon of a card in Cinematic's roll window. Does the item's tooltip show?",
				{ buttons = { "Tooltip showed", "Can't get the cursor there", "Cursor there, no tooltip" },
					check = function()
						-- (the test rolls end on their own: up again while you try)
						if not WindowUp() then ns.TestRollWindow(true) end
						HookIcons()
						return false
					end })
			r:Log("your answer: " .. tostring(answer))
			for _, line in ipairs(entered) do r:Log(line) end
			r:Log(("card icon entries seen: %d"):format(#entered))
			Nav(r, "after you tried")
			r:Verdict(answer == "Tooltip showed", "the controller can show a Roll Vision card's item tooltip")
			Caught(r, from, "the cursor on the cards")
		end },
		{ key = "after", title = "the test rolls gone: the controller still works", run = function(r)
			local from = #caught + 1
			if ns.CloseRollWindow then ns.CloseRollWindow() end
			r:WaitFor("Closing the test rolls", { handsOff = true, check = function() return not WindowUp() end })
			r:Sleep(1)
			Nav(r, "test rolls gone")
			Scan(r, "taint, test rolls gone")
			Caught(r, from, "test rolls gone")
		end },
		{ key = "fakeroll", proven = "padroll run qa11b: 9/9 PASS (tooltip of the pick, follows it, goes, 0 blocked)",
			title = "two made-up rolls in the game's gamepad list: Roll Vision's tooltip of the picked one", run = function(r)
			Require(r)
			local from = #caught + 1
			local links = WornLinks()
			r:Require(links[1] ~= nil, "items you wear, to roll on")
			r:Require(ns.RollPadPick ~= nil, "Roll Vision's gamepad tooltip is in this build")
			FakeOn(links)
			FeedList(r)
			local gp = _G.GamepadGroupLootRollFrame
			r:WaitFor("Showing the made-up rolls in the game's list", { handsOff = true, check = function()
				return gp:IsShown() end })
			-- (the list's own pick: the first roll till something moves it)
			local first = gp.waitingRolls and gp.waitingRolls[1] and gp.waitingRolls[1].rollID
			r:WaitFor("Waiting for Roll Vision's tooltip of the picked roll", { handsOff = true, check = Within(function()
				return ns.RollPadTipShown() == first end) })
			r:Sleep(0.5)
			local name1 = ItemInfo(fake.links[first])
			r:Fields("Roll Vision's gamepad watch", {
				watching = function() return ns.RollPadWatching and ns.RollPadWatching() end,
				rollWindow = function() return ns.Setting("rollWindow") end,
				padUI = function() return PadUI() end,
				pick = function() local id, link = ns.RollPadPick() return tostring(id) .. " " .. tostring(link) end,
				selectedIndex = function() return gp.selectedRollIndex end,
			})
			r:Fields("Roll Vision's tooltip, first pick", {
				roll = function() return ns.RollPadTipShown() end,
				firstLine = function() return PadTipText() end,
				box = function() return BoxText(PadTip()) end,
				listBox = function() return BoxText(gp) end,
				coversGameList = function() return Overlap(PadTip(), gp) end,
				waiting = function() return gp.waitingRolls and #gp.waitingRolls end,
			})
			r:Verdict(PadTipText() == name1, ("the tooltip shows the picked roll's item (%s)"):format(tostring(name1)))
			r:Verdict(Overlap(PadTip(), gp) == "false", "the tooltip doesn't cover the game's list")
			r:Shot("the game's roll list + Roll Vision's tooltip of its pick", { behind = { gp, PadTip() } })
			-- The pick moved (as the controller's D-pad does: SelectRelativeRoll
			-- sets selectedRollIndex; set here so the controller never goes into
			-- the tainted list).
			if gp.waitingRolls and #gp.waitingRolls >= 2 then
				local second = gp.waitingRolls[2].rollID
				gp.selectedRollIndex = 2
				r:WaitFor("Waiting for the tooltip to follow the pick", { handsOff = true, check = Within(function()
					return ns.RollPadTipShown() == second end) })
				r:Sleep(0.5)
				local name2 = ItemInfo(fake.links[second])
				r:Log(("second pick: roll %s, tooltip %q"):format(tostring(second), tostring(PadTipText())))
				r:Verdict(PadTipText() == name2, ("the tooltip follows the pick (%s)"):format(tostring(name2)))
			else
				r:Skip("only one roll in the list")
			end
			-- Gone from the list: the tooltip goes too.
			FakeOff()
			if gp:IsShown() and gp.waitingRolls and #gp.waitingRolls == 0 then gp:Hide() end
			r:WaitFor("Waiting for the tooltip to go with the rolls", { handsOff = true, check = Within(function()
				return not ns.RollPadTipShown() end) })
			r:Verdict(not ns.RollPadTipShown(), "the tooltip goes when the rolls are gone")
			Caught(r, from, "made-up rolls up")
		end },
		{ key = "pick", title = "the controller on the game's roll card: tooltip, selection, a pass", run = function(r)
			Require(r)
			local from = #caught + 1
			local gp = _G.GamepadGroupLootRollFrame
			r:Require(fake.on and gp:IsShown(), "the made-up roll is in the game's list")
			local seen, lastID, sawFake = {}, "none", false
			-- (The list doesn't take the controller by itself: SkipGamepadAutoFocus.
			-- The game's TOGGLEUIFOCUS button moves it into windows, the button
			-- drawn under the list.)
			local key = GetBindingKey and GetBindingKey("TOGGLEUIFOCUS")
			r:Log("TOGGLEUIFOCUS bound to: " .. tostring(key))
			local press = key and GetBindingText and GetBindingText(key) or "the button shown under the list"
			local _, answer = r:WaitFor("With the controller only: press " .. press .. " to move onto the game's Loot Rolls card (top left). Is the item's tooltip showing? Then press the controller's Pass button on it",
				{ buttons = { "Tooltip showed", "No tooltip" }, check = function()
					local id = tostring((SelectedRoll()))
					if id ~= lastID then
						lastID = id
						if id == tostring(FAKE_ID) then sawFake = true end
						seen[#seen + 1] = ("cursor on roll %s, tooltip shown %s, owner %s"):format(id,
							tostring(GameTooltip:IsShown()), Name(GameTooltip:GetOwner()))
					end
					return #fake.picks > 0
				end })
			r:Log("your answer: " .. tostring(answer))
			for _, line in ipairs(seen) do r:Log(line) end
			r:Log(("picks the game sent for the made-up roll: %s"):format(table.concat(fake.picks, ", ")))
			r:Verdict(sawFake,
				"we can read which roll the controller's cursor is on in the game's list")
			Nav(r, "after the pick")
			Caught(r, from, "the controller on the game's card")
		end },
		{ key = "clean", title = "the made-up roll gone, everything put back, then a Reload", run = function(r)
			FakeOff()
			if ns.CloseRollWindow then ns.CloseRollWindow() end
			r:Sleep(1)
			r:Probe("game list still up", function() return _G.GamepadGroupLootRollFrame:IsShown() end)
			r:WaitFor("Reload, so the game's roll list is clean again", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
	},
	putBack = function() FakeOff() end,
})
