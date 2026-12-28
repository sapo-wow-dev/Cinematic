-- Roll Vision in place of the game's roll window (rollTakeOver, Visions/RollButtons.lua): made-up rolls through the
-- game's events, its four roll frames stood in for. No roll of yours is ever without buttons somewhere: on a card of
-- ours, else on the game's frame, which is only out of sight while a card has them.
--   python -I Tools/offline/many.py --clients rolltakeover
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local fails, tried = 0, 0
local function Check(ok, text, more)
	tried = tried + 1
	if not ok then fails = fails + 1 end
	if not ok then print("FAIL " .. text .. (more ~= nil and " (" .. tostring(more) .. ")" or "")) end
end
local now, timers = 1000, {}
local drops, info, picks = {}, {}, {} -- the loot history; [rollID] = what the game says of the roll; the picks made
local frames = {}
local padUI = false
local NO, S_NEED, S_GREED, S_PASS = 4, 0, 3, 5
local F = dofile("Tools/style-lab/frames.lua")
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	Enum.EncounterLootDropRollState = { NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4, Pass = 5 }
	InCombatLockdown = function() return false end
	IsMouseButtonDown = function() return false end
	GetTime = function() return now end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	GroupLootContainer = CreateFrame("Frame", "GroupLootContainer", UIParent)
	GroupLootContainer:SetSize(256, 100)
	UIParent.IsEventRegistered = function() return true end -- (the game's own rolls are on)
	-- (Frames that keep whether they take the mouse, as the game's.)
	local MakeFrame = CreateFrame
	local function CreateFrame(...)
		local made, mouse = MakeFrame(...), false
		made.EnableMouse = function(_, on) mouse = on end
		made.IsMouseEnabled = function() return mouse end
		return made
	end
	for i = 1, 4 do
		local frame = CreateFrame("Frame", "GroupLootFrame" .. i, UIParent)
		frame:SetSize(277, 67)
		frame:EnableMouse(true)
		frame.IconFrame = CreateFrame("Button", nil, frame)
		frame.LootButtonContainer = CreateFrame("Frame", nil, frame)
		for _, name in ipairs({ "NeedButton", "GreedButton", "TransmogButton", "PassButton" }) do
			frame.LootButtonContainer[name] = CreateFrame("Button", nil, frame.LootButtonContainer)
			frame.LootButtonContainer[name]:EnableMouse(true)
		end
		frame:Hide()
		frames[i] = frame
		_G["GroupLootFrame" .. i] = frame
	end
	InputUtil = InputUtil or {}
	InputUtil.IsGamepadUIEnabled = function() return padUI end
	RollOnLoot = function(id, kind) picks[#picks + 1] = id .. ":" .. kind end
	GetActiveLootRollIDs = function()
		local ids = {}
		for id in pairs(info) do ids[#ids + 1] = id end
		table.sort(ids)
		return ids
	end
	C_Loot = C_Loot or {}
	C_Loot.GetLootRollDuration = function() return 60000 end
	GetLootRollTimeLeft = function(id) return info[id] and math.max(0, info[id].ends - now) * 1000 or 0 end
	GetLootRollItemLink = function(id) return info[id] and info[id].link end
	GetLootRollItemInfo = function(id)
		local r = info[id]
		if not r then return nil end
		return 134400, r.name, r.count or 1, 2, false, r.need ~= false, r.greed ~= false, false, r.need == false and 1 or 0, 0, 0, 0,
			r.transmog or false
	end
	LOOT_ROLL_INELIGIBLE_REASON1 = "Your class may not roll need on this item."
	C_LootHistory = C_LootHistory or {}
	C_LootHistory.GetLootHistoryTime = function() return now end
	C_LootHistory.GetAllEncounterInfos = function() return #drops > 0 and { { encounterID = 1 } } or {} end
	C_LootHistory.GetSortedDropsForEncounter = function() return drops end
	C_LootHistory.GetSortedInfoForDrop = function(_, id)
		for _, drop in ipairs(drops) do if drop.lootListID == id then return drop end end
	end
end)
if not ns.hasRollWindow then print("PASS no Roll Vision on this client") return end
local db, B = ns.db, ns.RollPick
db.enabled, db.visions, db.rollWindow = true, true, true

local watchers = {}
for _, frame in ipairs(F.all or {}) do watchers[#watchers + 1] = frame end
local function Send(event, ...)
	for _, handler in ipairs(ns.rollTestEvents) do handler(nil, event, ...) end
end
-- (The two files' own event handlers, found by the function they were made in.)
ns.rollTestEvents = {}
do
	local seen = {}
	local function Look(frame)
		local fn = frame and frame.GetScript and frame:GetScript("OnEvent")
		if fn and not seen[fn] and frame.IsEventRegistered and (frame:IsEventRegistered("START_LOOT_ROLL")
			or frame:IsEventRegistered("CANCEL_LOOT_ROLL")) then
			seen[fn] = true
			ns.rollTestEvents[#ns.rollTestEvents + 1] = fn
		end
	end
	for _, frame in ipairs(watchers) do Look(frame) end
	local frame = EnumerateFrames and EnumerateFrames()
	while frame do
		Look(frame)
		frame = EnumerateFrames(frame)
	end
end
Check(#ns.rollTestEvents == 2, "both files' event handlers found", #ns.rollTestEvents)

local function Pass(seconds)
	local till = now + seconds
	while now < till do
		now = now + 0.1
		local due = timers
		timers = {}
		for _, t in ipairs(due) do if t.at <= now then t.fn() else timers[#timers + 1] = t end end
		local window = _G.CinematicRolls
		if window and window:IsShown() then window:GetScript("OnUpdate")(window, 0.1) end
		-- (a fade's end, as the game would)
		for _, group in ipairs(window and { window } or {}) do
			if group.fadeOut:IsPlaying() then
				group.fadeOut:Stop()
				group.fadeOut:GetScript("OnFinished")(group.fadeOut)
			end
		end
		for _, card in ipairs(ns.RollCards()) do
			if card.fadeOut:IsPlaying() then
				card.fadeOut:Stop()
				card.fadeOut:GetScript("OnFinished")(card.fadeOut)
			end
		end
	end
end

local function Link(item, color, name) return ("|c%s|Hitem:%d::::|h[%s]|h|r"):format(color or "ff0070dd", item, name or "Blade " .. item) end
local function Drop(list, link, mineState)
	local drop = { lootListID = list, itemHyperlink = link, startTime = now, duration = 60, playerRollState = mineState or NO,
		rollInfos = { { playerName = "Jaina", playerClass = "MAGE", state = NO },
			{ playerName = "Player", playerClass = "WARRIOR", state = mineState or NO, isSelf = true } } }
	drops[#drops + 1] = drop
	return drop
end
local function Roll(id, link, how)
	local r = how or {}
	r.link, r.name, r.ends = link, "item", now + 60
	info[id] = r
	for _, frame in ipairs(frames) do -- (the game's frame, if one is free)
		if not frame:IsShown() then
			frame.rollID = id
			frame:Show()
			local shown = frame:GetScript("OnShow")
			if shown then shown(frame) end
			break
		end
	end
	Send("START_LOOT_ROLL", id, 60000)
end
local function Cancel(id)
	info[id] = nil
	Send("CANCEL_LOOT_ROLL", id)
	for _, frame in ipairs(frames) do if frame.rollID == id then frame:Hide() end end
end
local function CardFor(id)
	for _, card in ipairs(ns.RollCards()) do
		if card:IsShown() and card.pickRoll and card.pickRoll.id == id then return card end
	end
end
local function Cards()
	local n = 0
	for _, card in ipairs(ns.RollCards()) do if card:IsShown() then n = n + 1 end end
	return _G.CinematicRolls and _G.CinematicRolls:IsShown() and n or 0
end
local function Game(id)
	for _, frame in ipairs(frames) do if frame.rollID == id and frame:IsShown() then return frame end end
end
-- Out of sight and out of the mouse's way, or there whole.
local function Hidden(id)
	local frame = Game(id)
	return frame and frame:GetAlpha() == 0 and not frame:IsMouseEnabled() and not frame.LootButtonContainer.NeedButton:IsMouseEnabled()
end
local function Whole(id)
	local frame = Game(id)
	return frame and frame:GetAlpha() == 1 and frame:IsMouseEnabled() and frame.LootButtonContainer.NeedButton:IsMouseEnabled()
end
-- Every open roll can be picked on somewhere.
local function Covered(what)
	for id in pairs(info) do
		if Game(id) then Check(CardFor(id) or Whole(id), what .. ": roll " .. id .. " can be picked on") end
		if Hidden(id) then Check(CardFor(id), what .. ": roll " .. id .. "'s game frame is hidden only with a card") end
	end
end
local function Press(id, i)
	local button = CardFor(id).pickBar[i]
	if button:IsEnabled() then button:GetScript("OnClick")(button, "LeftButton") end
end
local function Fresh(on)
	for id in pairs(info) do Cancel(id) end
	drops = {}
	Send("LOOT_HISTORY_CLEAR_HISTORY")
	Pass(1)
	picks = {}
	db.rollTakeOver = on
	ns.BumpSettings()
	ns.RefreshRollWindow()
end

-- Off, as for everyone after the update: nothing of it.
Check(ns.DEFAULTS.rollTakeOver == false, "off by default")
Fresh(false)
Drop(1, Link(100))
Roll(1, Link(100))
Send("LOOT_HISTORY_UPDATE_DROP", 1, 1)
Pass(1)
Check(Cards() == 1 and not CardFor(1) and Whole(1), "off: a card with no buttons, the game's frame there")

-- On: the card has the buttons, the game's frame is out of sight.
Fresh(true)
local drop = Drop(2, Link(100))
Roll(1, Link(100))
local card = CardFor(1)
Check(card and Hidden(1), "on: buttons on our card, the game's frame hidden")
Check(card and card.icon:IsShown() and not card.close:IsShown() and not card.dock:IsShown(), "its icon; no x to lose it by")
Press(1, 1)
Check(#picks == 0, "a card that just came up takes no click yet")
Pass(1)
Covered("one roll")
Check(card.bar:IsShown(), "its time left")
Press(1, 1)
Check(picks[1] == "1:1" and CardFor(1), "Need: the game's told, buttons stay till it says so (bind on pickup)", picks[1])
drop.rollInfos[2].state, drop.playerRollState = S_NEED, S_NEED
Cancel(1)
Check(not CardFor(1) and Cards() == 1 and card.close:IsShown(), "picked: no buttons, the card stays with everyone's rolls")
Send("LOOT_HISTORY_UPDATE_DROP", 1, 2)
Pass(2)
Check(Cards() == 1, "...still there")
drop.rollInfos[2].roll, drop.rollInfos[2].isWinner, drop.winner = 50, true, drop.rollInfos[2]
Send("LOOT_HISTORY_UPDATE_DROP", 1, 2)
Pass(6)
Check(Cards() == 0, "...gone after its winner")

-- Greed is 2, Pass 0, Transmog 4 in Greed's place; what you can't roll is greyed with the game's words.
Fresh(true)
Roll(2, Link(101), { need = false })
Roll(3, Link(102), { transmog = true })
Pass(1)
card = CardFor(2)
Check(card and not card.pickBar[1]:IsEnabled() and card.pickBar[1].why == LOOT_ROLL_INELIGIBLE_REASON1, "no Need for you: greyed, and why")
Press(2, 1)
Press(2, 2)
Press(3, 2)
Press(3, 3)
Check(table.concat(picks, " ") == "2:2 3:4 3:0", "Greed, Transmog and Pass", table.concat(picks, " "))

-- A quality set to Off still asks you, and is gone once you've picked.
Fresh(true)
db.rollShowPartyUncommon = "off"
ns.BumpSettings()
local green = Link(103, "nIQ2:")
drop = Drop(4, green)
Roll(4, green)
Pass(1)
Check(CardFor(4) and Hidden(4), "a green, its quality Off: still a card to pick on")
drop.rollInfos[2].state = S_PASS
Cancel(4)
Send("LOOT_HISTORY_UPDATE_DROP", 1, 4)
Pass(3)
Check(Cards() == 0, "...the green gone after your pick")

-- The history a moment late: the same card, not a second one.
Fresh(true)
Roll(5, Link(104))
Check(CardFor(5) and Cards() == 1, "not in the loot history: a card of its own")
Drop(5, Link(104))
Send("LOOT_HISTORY_UPDATE_DROP", 1, 5)
Pass(1)
Check(CardFor(5) and Cards() == 1 and #B.shown[1].info.rollInfos == 2, "the history comes in: one card, everyone on it", Cards())
Covered("late history")

-- The history never has it: goes after your pick.
Fresh(true)
Roll(6, Link(105))
Pass(1)
Cancel(6)
Pass(3)
Check(Cards() == 0, "never in the history: gone after your pick")

-- Many at once: as many as the game shows, the rest as those are picked; none loses its buttons to a new one.
Fresh(true)
db.rollMaxPanels = 1
ns.BumpSettings()
for id = 10, 16 do
	Drop(id, Link(200 + id))
	Roll(id, Link(200 + id))
	Send("LOOT_HISTORY_UPDATE_DROP", 1, id)
end
Pass(1)
Check(CardFor(10) and CardFor(13) and not CardFor(14) and B.Open() == 7, "seven rolls, Cards at once 1: the first four up", Cards())
Check(ns.RollCards()[1] == CardFor(10), "the first stays on top, new ones under it")
Covered("seven rolls")
for id = 10, 13 do Cancel(id) end
Pass(4)
Check(CardFor(14) and CardFor(15) and CardFor(16), "those picked: the next three")
for id = 14, 16 do Cancel(id) end
db.rollMaxPanels = 4

-- Two of the same item: each roll its own card, and the pick told of on the other one moves the buttons.
Fresh(true)
local a, b = Drop(20, Link(300)), Drop(21, Link(300))
Roll(20, Link(300))
Roll(21, Link(300))
Pass(1)
Check(CardFor(20) and CardFor(21) and CardFor(20) ~= CardFor(21) and Cards() == 2, "two of the same: a card each")
Press(20, 2)
Cancel(20)
b.rollInfos[2].state = S_GREED
Send("LOOT_HISTORY_UPDATE_DROP", 1, 21)
Check(CardFor(21) and B.shown[1].roll and B.shown[1].info == a and not B.shown[2].roll, "...the buttons on the one still open")
Pass(4)
Covered("two of the same")
Check(CardFor(21), "...and they stay")

-- You the last to pick on one of them: your pick and its winner in one go, after the game's word that it's over or before it.
for turn, first in ipairs({ "over first", "history first" }) do
	Fresh(true)
	local one, two = 60 + turn * 2, 61 + turn * 2
	Drop(one, Link(310))
	local other = Drop(two, Link(310))
	Roll(one, Link(310))
	Roll(two, Link(310))
	Pass(1)
	Press(one, 2)
	if turn == 1 then Cancel(one) end
	other.rollInfos[2].state, other.rollInfos[2].isWinner = S_GREED, true
	other.winner = other.rollInfos[2]
	Send("LOOT_HISTORY_UPDATE_DROP", 1, two)
	if turn == 2 then Cancel(one) end
	Check(CardFor(two) and not CardFor(one), "two of the same, a pick and its winner at once (" .. first .. "): the other's still to pick on")
	Pass(4)
	Covered("two of the same, " .. first)
	Check(CardFor(two), "...and stays (" .. first .. ")")
end

-- Two versions of one item (its number the same, its bonuses not): the card is the one you roll for.
local function Version(bonus) return ("|cff0070dd|Hitem:320::::::::20:::::%s|h[Blade 320]|h|r"):format(bonus) end
Fresh(true)
Drop(70, Version("1:11"))
Drop(71, Version("1:22"))
Roll(71, Version("1:22"))
Pass(1)
card = CardFor(71)
Check(card and card.link == Version("1:22"), "two versions: the card shows the one you roll for", card and card.link)
local _, own = B.Find(B.Key(1, 71))
Check(own and own.rollID == 71, "...on its own drop, not the first with its number")
Fresh(true)
Drop(72, Version("1:11"))
Roll(72, Version("1:22"))
Pass(1)
card = CardFor(72)
Check(card and card.link == Version("1:22"), "the history names it another way: the card still shows the roll's", card and card.link)

-- A card that can't be drawn: the game's frame is there, the one it used for a roll before too.
Fresh(true)
Drop(80, Link(330))
Roll(80, Link(330))
Pass(1)
Check(Hidden(80), "before: on our card")
Cancel(80)
local Dress = B.Dress
B.Dress = function() error("a card that won't draw") end
Drop(81, Link(331))
pcall(Roll, 81, Link(331))
B.Cover() -- (the next look at them, whatever brings it)
Check(Whole(81) and not Hidden(81), "drawing fails: the game's frame is there")
B.Dress = Dress
-- Cinematic stopped, or the cards' loop: the game has its rolls back.
Fresh(true)
Drop(82, Link(332))
Roll(82, Link(332))
Pass(1)
Check(Hidden(82), "before the stop: on our card")
ns.RunSafetyClears()
Check(Whole(82) and Cards() == 0, "stopped: the game's frame is back, our cards away")

-- Closed mid-roll (the history cleared, /cine rolls closed): back at once.
Fresh(true)
Drop(30, Link(400))
Roll(30, Link(400))
Pass(1)
Send("LOOT_HISTORY_CLEAR_HISTORY")
Covered("the cards closed")
Pass(0.3)
Check(CardFor(30) and Hidden(30), "...the card's back")
ns.ToggleRollWindow()
Pass(0.3)
Check(CardFor(30), "/cine rolls: still to pick on")
ns.ToggleRollWindow()
Covered("/cine rolls closed")
Pass(0.3)
Check(CardFor(30), "...closed: the card's back")

-- Turned off mid-roll, and on again.
db.rollTakeOver = false
ns.BumpSettings()
ns.RefreshRollWindow()
Check(not CardFor(30) and Whole(30), "turned off mid-roll: the game's frame is back")
db.rollTakeOver = true
ns.BumpSettings()
ns.RefreshRollWindow()
Check(CardFor(30) and Hidden(30), "on mid-roll (and after a reload): on our card")
db.rollWindow = false
ns.BumpSettings()
ns.RefreshRollWindow()
Check(Whole(30), "Roll Vision off: the game's frame")
db.rollWindow = true

-- The game's gamepad list is left alone.
Fresh(true)
padUI = true
Drop(40, Link(500))
Roll(40, Link(500))
Pass(1)
Check(not CardFor(40) and Whole(40), "gamepad UI on: the game's")
padUI = false

-- What the game won't say anything about: its own frame.
Fresh(true)
Roll(41, Link(501))
Fresh(true)
info[42] = nil
frames[1].rollID = 42
frames[1]:Show()
Send("START_LOOT_ROLL", 42, 60000)
Check(not CardFor(42) and Whole(42), "a roll the game says nothing of: its own frame stays")
frames[1]:Hide()

-- Its time runs out and the game never says it's over.
Fresh(true)
Roll(43, Link(502))
Pass(1)
info[43].ends = now
Pass(6)
Check(not CardFor(43), "time's up and no word: over")

-- The sample: yours to press, on nothing real.
Fresh(true)
ns.TestRollWindow(true)
Pass(1)
card = ns.RollCards()[1]
Check(card.pickRoll and card.pickRoll.sample, "the sample has buttons")
card.pickBar[1]:GetScript("OnClick")(card.pickBar[1], "LeftButton")
Check(#picks == 0 and not card.pickRoll, "...pressed: picked on the sample, the game told nothing")
ns.CloseRollWindow()

-- What it costs while cards are up.
Fresh(true)
for id = 50, 53 do Drop(id, Link(600 + id)) Roll(id, Link(600 + id)) end
Pass(1)
collectgarbage() collectgarbage("stop")
local before, clock = collectgarbage("count"), os.clock()
for _ = 1, 500 do B.Cover() end
print(("cost: a look at the game's frames %.4f ms, %.3f KB (offline)"):format((os.clock() - clock) * 2, (collectgarbage("count") - before) / 500))
collectgarbage("restart")

print(fails == 0 and ("PASS rolltakeover: %d checks"):format(tried) or ("FAIL rolltakeover: %d of %d"):format(fails, tried))
-- luacheck: pop
os.exit(fails == 0 and tried > 0 and 0 or 1)
