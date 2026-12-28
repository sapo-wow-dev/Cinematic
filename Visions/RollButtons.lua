-- Roll Vision in place of the game's roll window (rollTakeOver, off by
-- default; a player's wish, 2026-12-27): Need, Greed or Transmog, and Pass on
-- the cards of Visions/RollWindow.lua, and the game's own roll frames out of
-- sight. Ledger: Tools/tests/roll-takeover.md.
--
-- Loot can't be missed over it: every roll that's yours to pick gets a card,
-- whatever the page's rules say about its quality (they count again once you've
-- picked), and a game's roll frame is hidden only while a card of ours is up for
-- that very roll. No card, for whatever reason: the game's frame is there.
-- The game's frames stay shown to the game (see-through, no mouse), so its own
-- code runs as ever, and the bind on pickup question is still the game's.
--
-- Left to the game: its gamepad roll list, and rolls another addon has.
-- Cost: nothing while off. On: a few calls when a roll starts or ends, and with
-- one up, a look at the game's four frames each time the cards are laid out.
local _, ns = ...
local CreateFrame, _, C_Timer = ns.TimedFile("Visions/RollButtons.lua")
ns.Module("visions", function()
local B = ns.RollPick -- (RollWindow.lua's side: its lists and functions; none without a loot history)
if not B then return end
local L = ns.L

ns.DEFAULTS.rollTakeOver = false

local PASS, NEED, GREED, TRANSMOG = 0, 1, 2, 4 -- (RollOnLoot's numbers, the game's own buttons' IDs)
local AT_ONCE = 4        -- cards with buttons at once, at least: the game's own window has four, more wait
local SETTLE = 0.35      -- seconds a card that just moved takes no pick: the click was meant for another item
local AFTER_PICK = 1     -- ...after your pick before a card the page's rules leave out goes
local OVER = 3           -- ...past its time before a roll the game never ended counts as over
B.WIDTH = 92             -- the room the buttons take at a card's top right

local rolls, order = {}, {} -- [rollID] = the open roll; the ids, oldest first
local mine = {}             -- [rollID] = it had a card of ours: the game's frame for it stays hidden
local covered = {}          -- [game roll frame] = its opacity before we hid it

local function Secret(value)
	return issecretvalue and issecretvalue(value)
end

---------------------------------------------------------------------------
-- The game's roll frames

-- What takes the mouse on one of them, listed once.
local parts = {}
local function Parts(frame)
	local list = parts[frame]
	if not list then
		local box = frame.LootButtonContainer or {}
		list = { frame }
		for _, name in ipairs({ "NeedButton", "GreedButton", "TransmogButton", "PassButton" }) do list[#list + 1] = box[name] end
		list[#list + 1] = frame.IconFrame
		parts[frame] = list
	end
	return list
end
local hadMouse = {} -- [part] = true: it took the mouse, so it does again after (CenterPanels.lua can turn it on meanwhile)
local function MouseOff(frame)
	for _, part in ipairs(Parts(frame)) do
		if part:IsMouseEnabled() then
			hadMouse[part] = true
			part:EnableMouse(false)
		end
	end
end
local function MouseBack(frame)
	for _, part in ipairs(Parts(frame)) do
		if hadMouse[part] then
			hadMouse[part] = nil
			part:EnableMouse(true)
		end
	end
end

local function CardOf(roll)
	for _, drop in ipairs(B.shown) do
		if drop.roll == roll then return drop end
	end
end

-- Its buttons are really there to press: a card on screen, drawn to the end. (Listed isn't enough: an error as the card
-- was drawn left the roll on neither window. Release audit 2026-12-27.)
local function Drawn(roll)
	for _, card in ipairs(ns.RollCards()) do
		if card.pickRoll == roll then return card:IsShown() and card.pickBar ~= nil and card.pickBar:IsShown() end
	end
	return false
end

local function Uncover(frame)
	if not covered[frame] then return end
	frame:SetAlpha(covered[frame])
	covered[frame] = nil
	MouseBack(frame)
end

-- Each game's roll frame out of sight while its roll has buttons on a card of
-- ours (or had, and is picked: the game keeps the frame 5 s more to show your
-- Need's number, our card gone or not, B255), else back. B.beside: one of them
-- stays, so our cards go by it, not where it is (RollWindow.lua's RollsTop, B257).
-- early: ours aren't drawn yet, so that's not known.
function B.Cover(early)
	local stays = false
	for i = 1, 4 do
		local frame = _G["GroupLootFrame" .. i]
		if not frame then break end
		local id = frame.rollID
		local up = ns.Flag(frame:IsShown())
		local hide = B.on and up and id ~= nil and mine[id]
			and (not rolls[id] or B.Up() and Drawn(rolls[id]))
		stays = stays or up and not hide and not (rolls[id] and not CardOf(rolls[id])) -- (one still to get its card: no)
		if hide then
			if not covered[frame] then covered[frame] = frame:GetAlpha() end
			if frame:GetAlpha() ~= 0 then frame:SetAlpha(0) end
			MouseOff(frame)
		else
			Uncover(frame)
		end
	end
	if not early then B.beside = B.on and stays end
end

-- Our cards stopped by an error that kept coming, or Cinematic stopped: the
-- game has its rolls back. (The window's loop's clean-up, RollWindow.lua.)
function B.GiveBack()
	B.on, B.beside = false, false
	for i = 1, 4 do
		local frame = _G["GroupLootFrame" .. i]
		if frame then Uncover(frame) end
	end
	wipe(rolls)
	wipe(order)
	wipe(mine)
end

---------------------------------------------------------------------------
-- The rolls

local function PadUI()
	return _G.InputUtil and _G.InputUtil.IsGamepadUIEnabled and _G.InputUtil.IsGamepadUIEnabled() == true or false
end

local function Taking()
	return ns.Setting("rollTakeOver") and B.Enabled() and _G.GroupLootFrame1 and _G.RollOnLoot
		and _G.GetLootRollItemInfo and _G.GetLootRollItemLink and _G.GetLootRollTimeLeft
		and not PadUI() and not B.Competing() and not ns.IsSuspended() and true or false
end

-- What the game says about a roll, or nil (gone, or not ours to read: then the
-- game's own frame has it).
local function Read(id, duration)
	local ok, icon, name, count, _, _, need, greed, _, whyNeed, whyGreed, _, _, transmog = pcall(_G.GetLootRollItemInfo, id)
	if not ok or name == nil or Secret(need) or Secret(greed) or Secret(transmog) then return nil end
	local linked, link = pcall(_G.GetLootRollItemLink, id)
	if not linked or type(link) ~= "string" or Secret(link) then return nil end
	return { id = id, link = link, icon = icon, count = not Secret(count) and tonumber(count) or 1,
		need = need and true or false, greed = greed and true or false, transmog = transmog and true or false,
		whyNeed = not need and not Secret(whyNeed) and _G["LOOT_ROLL_INELIGIBLE_REASON" .. tostring(whyNeed)] or nil,
		whyGreed = not greed and not Secret(whyGreed) and _G["LOOT_ROLL_INELIGIBLE_REASON" .. tostring(whyGreed)] or nil,
		duration = not Secret(duration) and tonumber(duration) or nil }
end

-- The share of a roll's time gone, 0 to 1; nil if it can't be told.
function B.Gone(roll)
	if not (roll.duration and roll.duration > 0) then return nil end
	local ok, left = pcall(_G.GetLootRollTimeLeft, roll.id)
	if not ok or type(left) ~= "number" or Secret(left) then return nil end
	if left < 0 or left > roll.duration then left = 0 end -- (as the game's own bar reads it)
	return 1 - left / roll.duration
end

-- The same item (its link, else its number: the loot history's link can name
-- its bonuses another way; exact: its link only).
local function Same(link, other, exact)
	if type(link) ~= "string" or type(other) ~= "string" or Secret(link) or Secret(other) then return false end
	if link == other or exact then return link == other end
	local id = link:match("item:(%d+)")
	return id ~= nil and id == other:match("item:(%d+)")
end

local function Picked(info)
	for _, roll in ipairs(info.rollInfos or {}) do
		if roll.isSelf then return roll.state ~= B.NO_ROLL end
	end
	return false
end

-- A roll on a card: the item's card if it's up, else a new one, from the loot
-- history (the others' picks with it) or, if that hasn't got it, from the roll.
-- (Its very link before its number alone: two versions of one item can drop together.)
local function AttachBy(roll, exact)
	for _, drop in ipairs(B.shown) do
		if not drop.rollID and not B.Done(drop.info) and not Picked(drop.info) and Same(drop.info.itemHyperlink, roll.link, exact) then
			drop.roll, drop.rollID = roll, roll.id
			return "its card"
		end
	end
	for _, encounter in ipairs(B.AllEncounters()) do
		local ok, drops = pcall(C_LootHistory.GetSortedDropsForEncounter, encounter.encounterID)
		for _, info in ipairs(ok and type(drops) == "table" and drops or {}) do
			local listID = B.ListID(info)
			if listID and not B.Done(info) and not Picked(info) and Same(info.itemHyperlink, roll.link, exact) then
				local key = B.Key(encounter.encounterID, listID)
				if not B.Find(key) then
					B.shown[#B.shown + 1] = { key = key, encounterID = encounter.encounterID, lootListID = listID,
						info = info, roll = roll, rollID = roll.id, forced = true }
					return "a card from the loot history"
				end
			end
		end
	end
end
local function Attach(roll)
	local how = AttachBy(roll, true) or AttachBy(roll)
	if how then return how end
	B.shown[#B.shown + 1] = { key = "roll:" .. roll.id, roll = roll, rollID = roll.id, forced = true, bare = true,
		info = { itemHyperlink = roll.link, testIcon = roll.icon, rollInfos = {} } }
	return "a card of its own"
end

-- The drop the loot history just told of, on the card made for its roll before
-- the history had it. Gives that card's drop, or nil.
function B.Claim(key, encounterID, lootListID, info)
	if B.Done(info) then return nil end
	local found
	for _, drop in ipairs(B.shown) do
		if drop.bare then
			if Same(drop.info.itemHyperlink, info.itemHyperlink, true) then found = drop break end
			if not found and Same(drop.info.itemHyperlink, info.itemHyperlink) then found = drop end
		end
	end
	if not found then return nil end
	found.bare = nil
	found.key, found.encounterID, found.lootListID, found.info = key, encounterID, lootListID, info
	return found
end

-- Older cards make way over the page's Cards at once, never one still to pick on.
function B.Trim(most)
	local i = 1
	while #B.shown > most and i <= #B.shown do
		if B.shown[i].roll then i = i + 1 else table.remove(B.shown, i) end
	end
end

-- Every open roll without a card gets one, oldest first, as many as fit.
local function Fill()
	if not B.on or B.Busy() then return end
	local most, up = math.max(AT_ONCE, B.Panels()), 0
	for _, drop in ipairs(B.shown) do if drop.roll then up = up + 1 end end
	local added = false
	for _, id in ipairs(order) do
		if up >= most then break end
		local roll = rolls[id]
		if not CardOf(roll) then
			local how = Attach(roll)
			mine[id], up, added = true, up + 1, true
			ns.Log("rolls", ("roll %s %s: %s, need %s greed %s transmog %s"):format(tostring(id), roll.link, how,
				tostring(roll.need), tostring(roll.greed), tostring(roll.transmog)))
		end
	end
	if added then
		B.Trim(most)
		B.Cover(true) -- (before they're drawn too: a frame the game uses again for a new roll isn't left hidden if that fails)
		B.Show()
	end
	B.Cover()
end
local waitingFill = false
local function FillSoon()
	if waitingFill then return end
	waitingFill = true
	C_Timer.After(0, function()
		waitingFill = false
		Fill()
	end)
end

-- Your pick is in, or its time's up: the buttons go, and the page's rules say
-- again whether its card stays.
local function End(id, how)
	local roll = rolls[id]
	if not roll then return end
	rolls[id] = nil
	for i, other in ipairs(order) do
		if other == id then table.remove(order, i) break end
	end
	local drop = CardOf(roll)
	if drop then
		drop.roll = nil
		drop.review = GetTime() + AFTER_PICK
	end
	ns.Log("rolls", ("roll %s over: %s"):format(tostring(id), how))
	if B.Up() then B.Layout() end
	B.Cover()
	if #order > 0 then FillSoon() end
end

local function Add(id, duration)
	if rolls[id] then return end
	local roll = Read(id, duration)
	if not roll then return end
	rolls[id] = roll
	order[#order + 1] = id
end

-- Whether the rolls are ours now, and every open one on a card: at login, a
-- setting changed, a roll started. Off: the game's frames back.
function B.Refresh()
	B.on = Taking()
	if not B.on then
		if next(rolls) or next(mine) then
			for _, drop in ipairs(B.shown) do
				if drop.roll and not drop.roll.sample then drop.roll, drop.review = nil, 0 end
			end
			wipe(rolls)
			wipe(order)
			wipe(mine)
			if B.Up() then B.Layout() end
		end
		B.Cover()
		return
	end
	local ok, active = pcall(_G.GetActiveLootRollIDs or function() end)
	for _, id in ipairs(ok and type(active) == "table" and active or {}) do
		if not Secret(id) and not rolls[id] then
			local timed, duration = pcall(_G.C_Loot and _G.C_Loot.GetLootRollDuration or function() end, id)
			Add(id, timed and duration or nil)
		end
	end
	Fill()
end

-- The cards closed all at once: the game's frames back at once, ours again a
-- frame later if there's still something to pick on.
function B.Closed()
	if next(covered) then B.Cover() end
	if #order > 0 then FillSoon() end
end

-- A drop on show was refreshed from the loot history. Two of the same item up:
-- the history says which one your pick was on, so the buttons go to the other.
-- (That first, then its winner: your pick and the winner can come in one go, and
-- the other roll, still open, was ended. And only a roll the game has let go of
-- ends for a winner. Release audit 2026-12-27.)
function B.Refreshed(drop)
	if not drop.roll or drop.roll.sample then return end
	if Picked(drop.info) and not drop.roll.clicked then
		for _, other in ipairs(B.shown) do
			if other ~= drop and other.rollID and (not other.roll or other.roll.clicked) and not Picked(other.info)
				and Same(other.info.itemHyperlink, drop.info.itemHyperlink) then
				drop.roll, other.roll = other.roll, drop.roll
				drop.rollID, other.rollID = other.rollID, drop.rollID
				other.review, other.leaving = nil, nil
				drop.review = not drop.roll and GetTime() + AFTER_PICK or nil
				break
			end
		end
	end
	local roll = drop.roll
	if roll and B.Done(drop.info) and (B.Gone(roll) == 1 or not Read(roll.id)) then
		End(roll.id, "the loot history has its winner")
	end
end

-- Each time the cards are looked over (RollWindow.lua's OnUpdate): true while
-- it's still yours to pick on; a card only there for its buttons is marked to go.
function B.Check(drop, now)
	local roll = drop.roll
	if roll then
		if not roll.sample and B.Gone(roll) == 1 then
			roll.overAt = roll.overAt or now
			if now - roll.overAt > OVER then End(roll.id, "its time's up") end
		end
		return true
	end
	if drop.review and now >= drop.review then
		drop.review = nil
		if drop.forced then drop.leaving = drop.bare or not B.Keep(drop) or nil end
	end
	return false
end

function B.Pick(roll, kind)
	if roll.sample then return roll.sample(kind) end
	roll.clicked = kind
	ns.Log("rolls", ("roll %s: you pick %d"):format(tostring(roll.id), kind))
	_G.RollOnLoot(roll.id, kind) -- (over with CANCEL_LOOT_ROLL; bind on pickup, the game asks first)
end

---------------------------------------------------------------------------
-- The buttons, where the game's window has them: right of the item's name

local ART = {
	[NEED] = { "need", "Dice", "NEED", "Need" },
	[GREED] = { "greed", "Coin", "GREED", "Greed" },
	[TRANSMOG] = { "transmog", "Coin", "TRANSMOGRIFICATION", "Transmog" },
	[PASS] = { "pass", "Pass", "PASS", "Pass" },
}

local function SetArt(button, kind)
	if button.kind == kind then return end
	button.kind = kind
	local art = ART[kind]
	local atlas = "lootroll-toast-icon-" .. art[1]
	local new = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas .. "-up")
	for state, texture in pairs(button.art) do
		if new then
			texture:SetAtlas(atlas .. "-" .. state)
		else
			texture:SetTexture("Interface\\Buttons\\UI-GroupLoot-" .. art[2]
				.. (state == "up" and "-Up" or state == "down" and "-Down" or "-Highlight"))
		end
	end
end

local function Enter(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(_G[ART[self.kind][3]] or L[ART[self.kind][4]], 1, 1, 1)
	if self.why then GameTooltip:AddLine(self.why, 1, 0.1, 0.1, true) end
	GameTooltip:Show()
end

local function Click(self)
	local card = self:GetParent():GetParent()
	local roll = card.pickRoll
	if not roll or GetTime() - math.max(card.movedAt or 0, B.windowMovedAt or 0) < SETTLE then return end
	B.Pick(roll, self.kind)
end

local function MakeBar(card)
	local bar = CreateFrame("Frame", nil, card)
	bar:SetSize(B.WIDTH, 30)
	bar:SetPoint("TOPRIGHT", -6, -10)
	bar:SetFrameLevel(card:GetFrameLevel() + 5)
	for i = 1, 3 do
		local button = CreateFrame("Button", nil, bar)
		button:SetSize(28, 28)
		button:SetPoint("LEFT", (i - 1) * 32, 0)
		button.art = { up = button:CreateTexture(nil, "ARTWORK"), down = button:CreateTexture(nil, "ARTWORK"),
			highlight = button:CreateTexture(nil, "HIGHLIGHT") }
		for _, texture in pairs(button.art) do texture:SetAllPoints() end
		button:SetNormalTexture(button.art.up)
		button:SetPushedTexture(button.art.down)
		button:SetHighlightTexture(button.art.highlight, "ADD")
		if button.SetMotionScriptsWhileDisabled then button:SetMotionScriptsWhileDisabled(true) end
		button:SetScript("OnEnter", Enter)
		button:SetScript("OnLeave", function() GameTooltip:Hide() end)
		button:SetScript("OnClick", Click)
		if card.picture then button:EnableMouse(false) end -- (the page's picture)
		bar[i] = button
	end
	card.pickBar = bar
	return bar
end

local function Set(button, kind, can, why)
	SetArt(button, kind)
	button.why = not can and why or nil
	button:SetEnabled(can)
	button:SetAlpha(can and 1 or 0.35)
	button.art.up:SetDesaturated(not can)
end

-- A card's buttons for the roll it's to be picked on, or none (nil). True while
-- it has them. Set only as its roll changes: cards are filled ten times a second.
function B.Dress(card, roll)
	if card.pickRoll == roll then return roll ~= nil end
	card.pickRoll = roll
	local bar = card.pickBar
	if not roll then
		if bar then
			for i = 1, 3 do
				if GameTooltip:IsOwned(bar[i]) then GameTooltip:Hide() end
			end
			bar:Hide()
		end
		card.close:Show()
		return false
	end
	bar = bar or MakeBar(card)
	Set(bar[1], NEED, roll.need, roll.whyNeed)
	if roll.transmog then
		Set(bar[2], TRANSMOG, true)
	else
		Set(bar[2], GREED, roll.greed, roll.whyGreed)
	end
	Set(bar[3], PASS, true)
	bar:Show()
	card.close:Hide() -- (nothing to close while it's yours to pick on, as in the game's window)
	return true
end

-- A made-up roll, for the samples and the page's picture; picked: called with your pick.
local function Nothing() end
function B.Sample(picked)
	return { sample = picked or Nothing, need = true, greed = true, transmog = false, count = 1 }
end
B.STATE = { [PASS] = "PASS", [NEED] = "NEED", [GREED] = "GREED", [TRANSMOG] = "TRANSMOG" }

---------------------------------------------------------------------------

local watcher = CreateFrame("Frame")
watcher:SetScript("OnEvent", function(_, event, id, value, winning)
	if event == "PLAYER_ENTERING_WORLD" then
		C_Timer.After(1, B.Refresh) -- (the rolls still open after a reload)
	elseif not B.on then
		return
	elseif event == "CANCEL_LOOT_ROLL" then
		End(id, "picked, or its time's up")
	elseif event == "CANCEL_ALL_LOOT_ROLLS" then
		for i = #order, 1, -1 do End(order[i], "all rolls canceled") end
	elseif event == "MAIN_SPEC_NEED_ROLL" then
		-- (your number for a Need, told at once: the game shows it on its own frame)
		for _, drop in ipairs(B.shown) do
			if drop.rollID == id and type(value) == "number" and not Secret(value) and not Secret(winning) then
				drop.myRoll, drop.myWin = value, winning and true or false
			end
		end
		End(id, "your Need rolled")
	end
end)
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "CANCEL_LOOT_ROLL", "CANCEL_ALL_LOOT_ROLLS", "MAIN_SPEC_NEED_ROLL" }) do
	pcall(watcher.RegisterEvent, watcher, event)
end

-- A roll starts (RollWindow.lua's START_LOOT_ROLL, any sample cards closed first).
function B.Start(id, duration)
	if not Taking() then return B.Refresh() end -- (off since the last: the buttons still up go with it, B256)
	B.on = true
	Add(id, duration)
	Fill()
end
function B.Open() return #order end -- (rolls still to pick on: /cine debug rolls, the tests)
end) -- (ns.Module "visions")
