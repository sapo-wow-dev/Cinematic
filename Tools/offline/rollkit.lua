-- The roll window's stand-ins for its matrices (rollframesmatrix.lua, rollmovedmatrix.lua): rolltakeover.lua's own setup, the
-- game's four roll frames, its loot history and its events. dofile("Tools/offline/rollkit.lua")(client) gives the lot.
-- luacheck: push ignore 111 112 113 121 122 143
return function(client)
local function Check(ok, text) assert(ok, text) end
local now, timers = 1000, {}
local drops, info, picks = {}, {}, {} -- the loot history; [rollID] = what the game says of the roll; the picks made
local frames = {}
local padUI = false
local NO = 4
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
if not ns.hasRollWindow then return nil end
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
-- (With the game's frames where the game puts them, one above the other.)
for i, frame in ipairs(frames) do
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", UIParent, "BOTTOM", 0, 100 * (i - 0.5) + 200)
end
return { ns = ns, db = db, B = B, frames = frames, info = info, picks = function() return picks end, Send = Send, Pass = Pass, Link = Link,
	Drop = Drop, Roll = Roll, Cancel = Cancel, CardFor = CardFor, Cards = Cards, Hidden = Hidden, Whole = Whole, Press = Press,
	Fresh = Fresh, Pad = function(on) padUI = on end, Now = function() return now end }
end
-- luacheck: pop
