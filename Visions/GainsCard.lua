-- The Gains card (the Cards page's Gains tab: gainsCard, on for new installs). One
-- line at the bottom, no box, in the cards' font, that says what you gained
-- once you're done: gains add up in a tally while you're at it, and the tally
-- is said when it's over (Tools/gains-batching-plan.md). Each kind is a piece
-- in its own color and lane: items by the bars, then money, reputation,
-- experience and skills leftward. A later tally opens left of the lanes still
-- up; a lane keeps its place till it goes; a piece with no room waits for one.
--   Held: in a fight, casting, a loot, mail, merchant, trade or bank window
--   open, dead. Over: a quiet spell after the last of it, longer for some
--   things (QUIET); a mailbox, merchant or trade when it closes.
-- Its place: where you dragged it; else just left of the action bars, growing
-- leftward, at the height of the bottom letterbox bar (above the bars' left end
-- with no room beside them; the bottom right on the gamepad UI). It stays put
-- when the bars fade. It steps aside for the game's tooltip, open bags and a
-- card in the bottom bar. Clicks pass through it.
--
-- Events only: with nothing gathered and no card up, nothing runs. Else one
-- ticker every TICK s. /cine debug gainscard shows it.

local _, ns = ...
local _, _, C_Timer = ns.TimedFile("Visions/GainsCard.lua")
ns.Module("visions", function() -- (the rest of this file: only with Visions loaded, Modules.lua)
local L = ns.L

-- (On for a new install and a Reset; off for a player from before, Migrations.lua's GAINS_CARD_ON_NEW.)
ns.DEFAULTS.gainsCard = true
ns.DEFAULTS.gainsItems = false
ns.DEFAULTS.gainsMoney = true
ns.DEFAULTS.gainsSkill = true
ns.DEFAULTS.gainsRep = true
ns.DEFAULTS.gainsXP = false
ns.DEFAULTS.gainsQuality = 0
ns.DEFAULTS.gainsHideChat = false
ns.SetPageMaster({ "gainsCard" }, "cards")

local WIDTH = 420 -- the frame: the words hang from its right end
local AREA = 300 -- ...and this much of it counts as taken (InTheWay, room beside the bars)
local GAP = 14 -- between the words and the bars
local SIZE, SIZE_MIN, SIZE_MAX = 18, 13, 28 -- the words: SIZE with no letterbox to measure
local TURN, BUSY_TURN = 5, 3 -- seconds a line stays; shorter with more waiting
local TICK = 0.25
local SHOWN = 3 -- items named on a line; the rest are "+N more"
local LANES = 5 -- pieces up at most (one of each kind)
local LANE_GAP = 1.6 -- the room between lanes, a share of the words' size
local PALE = { 0.8, 0.78, 0.72 } -- the small word, commas and "+N more"
local DOT = " " .. ns.DOT .. " " -- between pieces sharing a lane
local OLD = 180 -- a tally this old is said at the next quiet moment
local LONG_AGO = 600 -- a skill not up for this long is worth a line of its own
local MILESTONE = 25
local RECENT_FIGHT = 10 -- what comes this soon after a fight is the fight's
-- Seconds of quiet that end a tally, by what was going on (the longest wins).
local QUIET = { other = 3, gather = 4, craft = 2, fish = 8, fight = 5, quest = 2, window = 1.5 }
local SWITCH = { item = "gainsItems", money = "gainsMoney", skill = "gainsSkill",
	rep = "gainsRep", xp = "gainsXP" }

local tally -- what's gathering: { gains, born, last, ... }, or nil
local ready = {} -- finished tallies waiting for the card
local frame, ticker
-- The lanes on screen, oldest first, and those put away. A lane: a frame with
-- its words; at (how far left of the card's spot), width, left (seconds).
local up, spare = {}, {}
local full = false -- the next tally has no room till a lane goes
local moving = false
local open = {} -- windows open now: loot, mail, merchant, trade, bank
local fightAt, lootAt, lootKind, lastSpell -- what was last going on
local ranks, upAt = {}, {} -- each skill's last rank and when it went up
local lastUp = {} -- each skill's last gain (the chat filter's: its line may come after the card's)

local function Plain(value)
	if value ~= nil and not (issecretvalue and issecretvalue(value)) then return value end
end
local function Wanted(kind)
	return ns.Setting("gainsCard") and ns.Setting(SWITCH[kind]) and true or false
end

----------------------------------------------------------------------------
-- What a turn says.
-- (Apart from one another at a glance: the game's own chat colors for skills,
-- reputation and experience are nearly one blue.)
local TINT = { money = "|cffffffff", skill = "|cff788cff", rep = "|cff46d7be", xp = "|cffc882ff" }
local function Tint(kind, text) return TINT[kind] .. text .. "|r" end
local function Money(copper)
	local gold, silver = math.floor(copper / 10000), math.floor(copper / 100) % 100
	local parts = {}
	local function Coin(amount, letter)
		parts[#parts + 1] = Tint("money", (#parts == 0 and "+" or "") .. amount) .. letter
	end
	if gold > 0 then Coin(gold, "|cffffd700g|r") end
	if silver > 0 then Coin(silver, "|cffc7c7cfs|r") end
	if copper % 100 > 0 or #parts == 0 then Coin(copper % 100, "|cffeda55fc|r") end
	return table.concat(parts, " ")
end

local function Hex(r, g, b)
	return ("|cff%02x%02x%02x"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end
-- One item as the line has it, in its quality's color.
local function Item(gain)
	local text = gain.amount > 1 and ("%s x%d"):format(gain.name, gain.amount) or gain.name
	local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[gain.quality]
	return color and (Hex(color.r, color.g, color.b) .. text .. "|r") or text
end
local function Better(a, b)
	if a.quality ~= b.quality then return a.quality > b.quality end
	if a.amount ~= b.amount then return a.amount > b.amount end
	return a.order < b.order
end

-- (Made on first use, once: L at file load is before the language is set, so its words stayed English.)
local WORD
local function KindWords()
	WORD = WORD or { mail = L["Mail"], merchant = L["Sold"], trade = L["Trade"], quest = L["Quest"], fight = L["Loot"],
		craft = L["Crafted"], mine = L["Mined"], fish = L["Fished"], gather = L["Gathered"] }
	return WORD
end
local ORDER = { "mail", "merchant", "trade", "quest", "fight", "craft", "mine", "fish", "gather" }
-- A kind's names joined: at most `named` of them (nil: all), then "+N more".
local function Joined(list, named)
	if not named or #list <= named then return table.concat(list, ", ") end
	return table.concat(list, ", ", 1, named) .. ", " .. L["+%d more"]:format(#list - named)
end
-- The card's small word and its pieces, one a kind, naming at most `named` of each (nil: SHOWN items, all else).
local function Pieces(done, named)
	local word
	for _, what in ipairs(ORDER) do
		if done.doing[what] then word = KindWords()[what] break end
	end
	local items, money, rep, xp, skill = {}, {}, {}, {}, {}
	for order, gain in ipairs(done.gains) do
		local kind = gain.kind
		if kind == "item" then
			gain.order = order
			items[#items + 1] = gain
		elseif kind == "money" then
			money[#money + 1] = Money(gain.amount)
		elseif kind == "rep" then
			rep[#rep + 1] = Tint("rep", gain.name .. " +" .. gain.amount)
		elseif kind == "xp" then
			xp[#xp + 1] = Tint("xp", "+" .. gain.amount .. " XP")
		else
			skill[#skill + 1] = Tint("skill",
				gain.name .. " " .. gain.amount .. (gain.up > 1 and (" (+%d)"):format(gain.up) or ""))
		end
	end
	table.sort(items, Better)
	local parts = {}
	if #items > 0 then
		local most = math.min(named or SHOWN, SHOWN)
		local names = {}
		for i = 1, math.min(most, #items) do names[i] = Item(items[i]) end
		if #items > most then names[#names + 1] = L["+%d more"]:format(#items - most) end
		parts[1] = table.concat(names, ", ")
	end
	for _, list in ipairs({ money, rep, xp, skill }) do
		if #list > 0 then parts[#parts + 1] = Joined(list, named) end
	end
	return word or (#items > 0 and L["Found"] or L["Gained"]), parts
end
-- ...and the whole of it as one line (the logs and checks).
local function Words(done, named)
	local word, parts = Pieces(done, named)
	return word, table.concat(parts, DOT)
end

----------------------------------------------------------------------------
-- Where.
local BAR_NAMES = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight",
	"MicroMenuContainer", "BagsBar", "MicroButtonAndBagsBar" }
local function Number(value)
	value = Plain(value)
	return type(value) == "number" and value or nil
end
-- A region's left, right, bottom and top on the screen in UIParent's units;
-- nil where it has no place.
local function Edges(region)
	if not (region and region.GetLeft) then return end
	local scale = Number(region:GetEffectiveScale())
	local l, r = Number(region:GetLeft()), Number(region:GetRight())
	local b, t = Number(region:GetBottom()), Number(region:GetTop())
	if not (scale and l and r and b and t) then return end
	local k = scale / UIParent:GetEffectiveScale()
	return l * k, r * k, b * k, t * k
end
-- ...while it's in sight.
local function Box(region)
	if not (region and region.IsVisible and region:IsVisible()) then return end
	local alpha = region.GetEffectiveAlpha and Number(region:GetEffectiveAlpha())
	if alpha and alpha < 0.1 then return end
	return Edges(region)
end

-- The bottom bars' left end and top (nil: there are none). A bar faded out
-- still counts, so the card doesn't move as they come and go.
local function Bars()
	local _, floor_, _, height = ns.ScreenRect()
	local low = floor_ + height * 0.2
	local left_, top
	local function Take(region)
		if not (region and region.IsShown and region:IsShown()) then return end
		local l, _, b, t = Edges(region)
		if l and b < low then
			left_, top = math.min(left_ or l, l), math.max(top or t, t)
		end
	end
	for _, name in ipairs(BAR_NAMES) do
		local bar = _G[name]
		if bar then
			Take(bar)
			local caps = bar.EndCaps
			if caps then Take(caps.LeftEndCap) end
		end
	end
	return left_, top
end

local function GamepadUI()
	local input = _G.InputUtil
	if not (input and input.IsGamepadUIEnabled) then return false end
	local ok, on = pcall(input.IsGamepadUIEnabled)
	return ok and on and true or false
end

-- The bottom letterbox bar's height (0: none set), and the words' size in it.
local function Measure()
	local high = 0
	if ns.LetterboxHeight and ns.LetterboxLook then
		local _, bottom = ns.LetterboxHeight(ns.LetterboxLook(), ns.CoverSize())
		high = Number(bottom) or 0
	end
	if high < 1 then return 0, SIZE end
	local share = ns.CardLook and Number(ns.CardLook().combatBarScale) or 0.5
	return high, math.floor(math.max(SIZE_MIN, math.min(SIZE_MAX, high * share)) + 0.5)
end

-- The card's bottom right from the screen's bottom left, and which rule said so.
local function Spot()
	local saved = ns.db and ns.db.gainsSpot
	if saved then return saved.x * UIParent:GetWidth(), saved.y * UIParent:GetHeight(), "yours" end
	local from, floor_, width = ns.ScreenRect() -- (the screen the game is on: Effects.lua)
	local high, size = Measure()
	local low = floor_ + (high >= 1 and math.max(0, high / 2 - (size + 6) / 2) or 8)
	if GamepadUI() then return from + width - 8, low, "gamepad" end
	local edge, top = Bars()
	if not edge then return from + width * 0.3, low, "nobars" end
	if edge - GAP - from >= AREA then return edge - GAP, low, "left" end
	return math.min(edge + AREA, from + width - 8), top + 6, "above"
end

local function Overlaps(region, l, r, b, t)
	local al, ar, ab, at = Box(region)
	return al and al < r and ar > l and ab < t and at > b or false
end
local UNDER = { "GameTooltip", "ContainerFrameCombinedBags", "ContainerFrame1" }
-- How far left of the card's spot the lanes up reach.
local function Reach()
	local reach = 0
	for _, lane in ipairs(up) do reach = math.max(reach, lane.at + lane.width) end
	return reach
end
-- Something that has the card's place now (its name), or nil.
local function InTheWay()
	if (InCombatLockdown and InCombatLockdown()) then return "fight" end
	if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return "dead" end
	if open.mail or open.merchant or open.trade or open.bank then return "window" end
	local slots = ns.Cards and ns.Cards.Spots and ns.Cards.Spots()
	if slots then
		for spot, slot in pairs(slots) do
			if slot.current and type(spot) == "string" and spot:find("^bottom") then return "card" end
		end
	end
	local x, y = Spot()
	local _, size = Measure()
	local wide = math.max(AREA, Reach())
	for _, name in ipairs(UNDER) do
		if Overlaps(_G[name], x - wide, x, y, y + size + 6) then return name end
	end
	return nil
end

----------------------------------------------------------------------------
-- The card: a lane is the small word (the tally's first) and a piece of its
-- line, side by side, in a frame of its own inside the card's.
local function Make()
	if frame then return frame end
	frame = CreateFrame("Frame", "CinematicGainsCard", UIParent)
	frame:SetSize(WIDTH, SIZE + 6)
	frame:SetFrameStrata("MEDIUM")
	frame:SetClampedToScreen(true)
	frame:EnableMouse(false)
	frame.back = frame:CreateTexture(nil, "BACKGROUND") -- (only while being moved)
	frame.back:SetAllPoints()
	frame.back:SetColorTexture(0, 0, 0, 0.5)
	frame.back:Hide()
	frame:Hide()
	return frame
end

local function MakeLane()
	local lane = CreateFrame("Frame", nil, frame)
	lane.line = lane:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	lane.line:SetPoint("RIGHT")
	lane.meta = lane:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	lane.meta:SetPoint("RIGHT", lane.line, "LEFT", -10, 0)
	local fade = lane:CreateAnimationGroup()
	local alpha = fade:CreateAnimation("Alpha")
	alpha:SetFromAlpha(0)
	alpha:SetToAlpha(1)
	alpha:SetDuration(0.25)
	lane.fade = fade
	-- The fade out, played over a line's last quarter second (held at 0
	-- until Away hides it).
	local out = lane:CreateAnimationGroup()
	local gone = out:CreateAnimation("Alpha")
	gone:SetFromAlpha(1)
	gone:SetToAlpha(0)
	gone:SetDuration(0.25)
	out:SetToFinalAlpha(true)
	lane.out = out
	lane:Hide()
	return lane
end

local OUTLINES = { [1] = "OUTLINE", [2] = "THICKOUTLINE" }
-- The cards' font and outline, at the size the letterbox bar gives (a lane
-- taken); returns that size and the cards' color.
local function Style(lane)
	local look = ns.CardLook and ns.CardLook()
	local _, size = Measure()
	local file = look and ns.StyleFontFile and ns.StyleFontFile(look.combatFont) or (GameFontNormalHuge:GetFont())
	local outline = look and OUTLINES[look.combatOutline] or ""
	local small = math.floor(size * 0.72 + 0.5)
	frame:SetHeight(size + 6)
	lane:SetSize(1, size + 6)
	for _, part in ipairs({ { lane.line, size }, { lane.meta, small } }) do
		ns.SetPlateNameFont(part[1], GameFontNormalHuge, file, part[2], 1, outline)
		ns.SetTextShadow(part[1], "on")
		part[1]:SetTextColor(PALE[1], PALE[2], PALE[3])
	end
	return size, look and look.combatInR or 1, look and look.combatInG or 0.82, look and look.combatInB or 0
end

local function Width(text)
	local wide = text.GetStringWidth and Number(text:GetStringWidth())
	return wide or 0
end

local function Place()
	local x, y = Spot()
	frame:ClearAllPoints()
	frame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", x, y)
end

local function Put_(lane, meta, line)
	lane.meta:SetText(meta)
	lane.line:SetText(line)
	lane.width = Width(lane.line) + (meta ~= "" and Width(lane.meta) + 10 or 0)
end

local function Away(lane)
	lane.fade:Stop()
	lane.out:Stop()
	lane:SetAlpha(1)
	lane.leaving = nil
	lane:Hide()
	lane.tally = nil
	spare[#spare + 1] = lane
end

local function Down()
	for i = #up, 1, -1 do
		Away(up[i])
		up[i] = nil
	end
	full = false
	if frame and not moving then frame:Hide() end
end
local function Halt()
	if ticker and not tally and #up == 0 and #ready == 0 then
		ticker:Cancel()
		ticker = nil
	end
end

-- The first place at `from` or left of it, wide enough and clear of the lanes up.
local function Free(from, width, gap)
	local moved = true
	while moved do
		moved = false
		for _, lane in ipairs(up) do
			if from < lane.at + lane.width + gap and from + width + gap > lane.at then
				from, moved = lane.at + lane.width + gap, true
			end
		end
	end
	return from
end

-- The next tally into the lanes, a piece in each, each left of the one before,
-- as many as have room (never off the screen). False: some are left, waiting
-- for a lane to go (done.from: the first of them).
local function Show()
	local done = ready[1]
	Make()
	if #up == 0 then
		Place()
		frame:Show()
		frame:SetAlpha(1)
	end
	local room = Spot() - 8 -- (from the card's spot to the screen's left edge)
	local screenLeft = ns.ScreenRect()
	if room > screenLeft then room = room - screenLeft end -- (dragged to a monitor on its left: the window's edge)
	local word, parts = Pieces(done)
	local lanes, from, i = {}, 0, done.from or 1
	while i <= #parts and #up + #lanes < LANES do
		local lane = table.remove(spare) or MakeLane()
		local size = Style(lane)
		local gap = math.floor(size * LANE_GAP + 0.5)
		Put_(lane, i == 1 and word or "", parts[i])
		local at = Free(from, lane.width, gap)
		if at + lane.width > room then
			if #up > 0 or #lanes > 0 then
				Away(lane)
				break
			end
			-- (Too long for the screen even alone: fewer named, items, reputations and skills alike. B252.)
			for named = #done.gains - 1, 1, -1 do
				local _, fewer = Pieces(done, named)
				Put_(lane, i == 1 and word or "", fewer[i])
				if lane.width <= room then break end
			end
			at = math.min(0, room - lane.width) -- (one name too long by itself: on past the spot, rightward)
		end
		lane.at = at
		lanes[#lanes + 1] = lane
		from, i = at + lane.width + gap, i + 1
	end
	if #lanes == 0 then return false end
	local all = i > #parts
	if all then
		table.remove(ready, 1)
	else
		done.from = i
	end
	local seconds = #ready > 0 and BUSY_TURN or TURN
	for _, lane in ipairs(lanes) do
		lane.tally, lane.left = done, seconds
		lane:ClearAllPoints()
		lane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -lane.at, 0)
		lane:Show()
		lane.fade:Stop()
		lane.fade:Play()
		up[#up + 1] = lane
	end
	return all
end

local function Fill()
	while ready[1] and not full do
		full = not Show()
	end
end

----------------------------------------------------------------------------
-- The tally.

-- The bags' items by link: what a mailbox or a trade handed over.
local function Bags()
	local counts = {}
	local C = C_Container
	if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return counts end
	for bag = 0, 5 do
		for slot = 1, C.GetContainerNumSlots(bag) or 0 do
			local info = C.GetContainerItemInfo(bag, slot)
			local link = info and Plain(info.hyperlink)
			if link then
				local had = counts[link]
				if not had then
					had = { count = 0, quality = Number(info.quality) or 1 }
					counts[link] = had
				end
				had.count = had.count + (Number(info.stackCount) or 1)
			end
		end
	end
	return counts
end

local function Same(a, b)
	return a.kind == b.kind and a.name == b.name
end
local function Put(into, gain)
	for _, had in ipairs(into.gains) do
		if Same(had, gain) then
			if gain.kind == "skill" then -- (its amount is the new rank; the times add up)
				had.amount, had.up = gain.amount, had.up + gain.up
				had.worth = had.worth or gain.worth
			else
				had.amount = had.amount + gain.amount
			end
			return
		end
	end
	into.gains[#into.gains + 1] = gain
end

local function Tally()
	if not tally then tally = { gains = {}, doing = {}, born = GetTime(), last = GetTime() } end
	return tally
end
local function Doing(what, quiet)
	local t = Tally()
	t.doing[what] = true
	t.quiet = math.max(t.quiet or 0, QUIET[quiet])
	t.last = GetTime()
end

-- The tally is over: to the card (nothing in it worth saying: dropped).
local function Finish()
	local done = tally
	tally = nil
	if not done then return end
	if done.bags then
		local floor = ns.Setting("gainsQuality") or 0
		for link, now in pairs(Bags()) do
			local had = done.bags[link]
			local more = now.count - (had and had.count or 0)
			local name = link:match("%[(.-)%]")
			if more > 0 and name and now.quality >= floor and Wanted("item") then
				Put(done, { kind = "item", name = name, amount = more, quality = now.quality })
			end
		end
	end
	-- (Skill alone: only a milestone or one not up in a long while. With other
	-- things: its closing count.)
	local other = false
	for _, gain in ipairs(done.gains) do other = other or gain.kind ~= "skill" end
	for i = #done.gains, 1, -1 do
		local gain = done.gains[i]
		if not Wanted(gain.kind) or (not other and not gain.worth) then table.remove(done.gains, i) end
	end
	if #done.gains == 0 then return end
	ready[#ready + 1] = done
end

-- Still at it: the tally waits.
local function Busy()
	if InCombatLockdown and InCombatLockdown() then return true end
	if UnitAffectingCombat and Plain(UnitAffectingCombat("player")) == true then return true end
	if UnitIsDeadOrGhost and Plain(UnitIsDeadOrGhost("player")) == true then return true end
	if open.loot or open.mail or open.merchant or open.trade or open.bank then return true end
	if UnitCastingInfo and UnitCastingInfo("player") ~= nil then return true end
	if UnitChannelInfo and UnitChannelInfo("player") ~= nil then return true end
	return false
end

local function Tick()
	if moving then return end
	if tally then
		if Busy() then
			tally.last = GetTime()
		else
			local quiet = GetTime() - tally.born > OLD and 1 or tally.quiet or QUIET.other
			if GetTime() - tally.last >= quiet then Finish() end
		end
	end
	if #up == 0 then
		if #ready > 0 and not InTheWay() then Fill() end
	elseif InTheWay() then
		frame:SetAlpha(0) -- (the lanes wait)
	else
		frame:SetAlpha(1)
		for i = #up, 1, -1 do
			local lane = up[i]
			lane.left = lane.left - TICK
			if lane.left <= TICK + 0.001 and not lane.leaving then
				lane.leaving = true
				lane.fade:Stop()
				lane.out:Play()
			end
			if lane.left <= 0.001 then
				Away(table.remove(up, i))
				full = false
			end
		end
		Fill()
		if #up == 0 then Down() end
	end
	Halt()
end

local function Start()
	if ticker or moving then return end
	ticker = C_Timer.NewTicker(TICK, ns.Profiled("Gains card", Tick))
end

-- A merchant's items are bought, a bank's items and money your own: no gain.
local function NoGain(kind)
	return open.bank and (kind == "item" or kind == "money") or open.merchant and kind == "item"
end
-- Whether a skill's new rank is worth a line of its own, and whether it's a
-- milestone. (One that goes up in a fight is a weapon's or Defense:
-- milestones only.)
local function SkillWorth(gain, now, fighting)
	local milestone = gain.amount % MILESTONE == 0 or gain.amount == gain.cap
	return milestone or (not fighting and now - (upAt[gain.name] or -LONG_AGO) >= LONG_AGO), milestone
end

-- gain: { kind, amount, name, quality, made }.
local function Add(gain)
	if not Wanted(gain.kind) then return false end
	if gain.kind == "item" and gain.quality < (ns.Setting("gainsQuality") or 0) then return false end
	-- (A mailbox or a trade counts its items from the bags, once.)
	if NoGain(gain.kind) then return false end
	if gain.kind == "item" and (open.mail or open.trade or (tally and tally.bags)) then return false end
	local now = GetTime()
	local fighting = InCombatLockdown and InCombatLockdown()
	if gain.kind == "skill" then
		local milestone
		gain.up = math.max(1, gain.amount - (ranks[gain.name] or gain.amount - 1))
		gain.worth, milestone = SkillWorth(gain, now, fighting)
		ranks[gain.name], upAt[gain.name], lastUp[gain.name] = gain.amount, now, gain
		if fighting and not milestone then return false end
	end
	Put(Tally(), gain)
	tally.last = now
	if gain.made then
		Doing("craft", "craft")
	elseif lootKind and now - lootAt < QUIET.gather then
		Doing(lootKind, lootKind == "fish" and "fish" or "gather")
	end
	if fighting or (fightAt and now - fightAt < RECENT_FIGHT) then Doing("fight", "fight") end
	Start()
	return true
end

----------------------------------------------------------------------------
-- Reading the game's lines: its own format strings, made patterns once.
local function Pattern(format, open)
	if type(format) ~= "string" then return end
	local pattern = format:gsub("%%%d%$", "%%"):gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0")
	pattern = pattern:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)"):gsub("%%%%%.%df", "[%%d%%.,]+")
	return "^" .. pattern .. (open and "" or "$")
end
local patterns = {}
local function Patterns(event)
	local made = patterns[event]
	if made then return made end
	made = {}
	local function Put(names, open)
		for _, name in ipairs(names) do
			local pattern = Pattern(_G[name], open)
			if pattern then made[#made + 1] = pattern end
		end
	end
	if event == "CHAT_MSG_LOOT" then
		-- (The "x3" ones first: the single ones would take the count into the link.)
		Put({ "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_CREATED_SELF_MULTIPLE",
			"LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE", "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF", "LOOT_ITEM_CREATED_SELF",
			"LOOT_ITEM_BONUS_ROLL_SELF" })
	elseif event == "CHAT_MSG_COMBAT_FACTION_CHANGE" then
		-- (Open at the end: a bonus may follow.)
		Put({ "FACTION_STANDING_INCREASED", "FACTION_STANDING_INCREASED_ACCOUNT_WIDE" }, true)
	elseif event == "CHAT_MSG_SKILL" then
		Put({ "SKILL_RANK_UP" })
	elseif event == "MADE" then
		Put({ "LOOT_ITEM_CREATED_SELF_MULTIPLE", "LOOT_ITEM_CREATED_SELF" })
	end
	patterns[event] = made
	return made
end

local function Find(event, text)
	for _, pattern in ipairs(Patterns(event)) do
		local first, second = text:match(pattern)
		if first then return first, second end
	end
end

local function Quality(link)
	local id = tonumber(link:match("item:(%d+)"))
	local quality = id and C_Item and C_Item.GetItemQualityByID and Number(C_Item.GetItemQualityByID(id))
	if not quality and GetItemInfo then quality = Number(select(3, GetItemInfo(link))) end
	return quality or tonumber(link:match("|cnIQ(%d)")) or 1
end

local function Cap(name)
	local skills = C_SkillInfo
	if not (skills and skills.GetNumSkillLines and skills.GetSkillLineInfo) then return end
	for i = 1, Number(skills.GetNumSkillLines()) or 0 do
		local info = skills.GetSkillLineInfo(i)
		if info and not info.isHeader and Plain(info.name) == name then return Number(info.maxRank) end
	end
end
-- A line for something you made.
local function Made(text)
	for _, pattern in ipairs(Patterns("MADE")) do
		if text:match(pattern) then return true end
	end
	return false
end

-- The gain a chat line says is yours, or nil (not yours, or secret: in some
-- fights the game hides chat's words from addons).
local function Read(event, message)
	local text = Plain(message)
	if type(text) ~= "string" then return end
	if event == "CHAT_MSG_LOOT" then
		local link, count = Find(event, text)
		local name = link and link:match("%[(.-)%]")
		if name then
			return { kind = "item", name = name, amount = tonumber(count) or 1, quality = Quality(link), made = Made(text) }
		end
	elseif event == "CHAT_MSG_COMBAT_FACTION_CHANGE" then
		local name, amount = Find(event, text)
		if tonumber(amount) then return { kind = "rep", name = name, amount = tonumber(amount) } end
	elseif event == "CHAT_MSG_SKILL" then
		local name, rank = Find(event, text)
		if tonumber(rank) then return { kind = "skill", name = name, amount = tonumber(rank), cap = Cap(name) } end
	end
end

----------------------------------------------------------------------------
-- Whether a skill's line comes up on the card: worth one of its own, or
-- beside something else already gathering (Finish drops it alone).
local function SkillTaken(gain)
	local last = lastUp[gain.name]
	local worth
	if last and last.amount == gain.amount then worth = last.worth else worth = SkillWorth(gain, GetTime()) end
	if worth then return true end
	for _, other in ipairs(tally and tally.gains or {}) do
		if other.kind ~= "skill" then return true end
	end
	return false
end
-- Keep these lines out of chat: only the ones the card takes.
local HIDDEN = { CHAT_MSG_LOOT = "item", CHAT_MSG_MONEY = "money", CHAT_MSG_COMBAT_FACTION_CHANGE = "rep",
	CHAT_MSG_SKILL = "skill", CHAT_MSG_COMBAT_XP_GAIN = "xp" }
local function ChatFilter(_, event, message)
	local kind = HIDDEN[event]
	if not (kind and ns.Setting("gainsHideChat") and Wanted(kind)) or NoGain(kind) then return false end
	if event == "CHAT_MSG_MONEY" or event == "CHAT_MSG_COMBAT_XP_GAIN" then return Plain(message) ~= nil end
	-- (A skill line in a fight stays: the card only says a fight's milestones.)
	if kind == "skill" and InCombatLockdown and InCombatLockdown() then return false end
	local gain = Read(event, message)
	if gain and kind == "skill" then return SkillTaken(gain) end
	-- (An item under Items' quality stays in chat: the card leaves it out.)
	return gain ~= nil and not (kind == "item" and gain.quality < (ns.Setting("gainsQuality") or 0))
end
local filtered = false
-- (Added the first time the tick is on, not before: a filter can't be taken back cleanly.)
local function Filters()
	if filtered or not ns.Setting("gainsHideChat") then return end
	local add = ChatFrame_AddMessageEventFilter or (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
	if not add then return end
	filtered = true
	for event in pairs(HIDDEN) do add(event, ns.Profiled("Gains chat filter", ChatFilter)) end
end

----------------------------------------------------------------------------
local money, xp, xpMax
local function ReadXP()
	return UnitXP and Number(UnitXP("player")), UnitXPMax and Number(UnitXPMax("player"))
end

local WINDOWS = {
	MAIL_SHOW = "mail", MAIL_CLOSED = "mail", MERCHANT_SHOW = "merchant", MERCHANT_CLOSED = "merchant",
	TRADE_SHOW = "trade", TRADE_CLOSED = "trade", BANKFRAME_OPENED = "bank", BANKFRAME_CLOSED = "bank",
	GUILDBANKFRAME_OPENED = "bank", GUILDBANKFRAME_CLOSED = "bank",
}
local CLOSES = { MAIL_CLOSED = true, MERCHANT_CLOSED = true, TRADE_CLOSED = true, BANKFRAME_CLOSED = true,
	GUILDBANKFRAME_CLOSED = true }
-- The game's general event for a window closing, and the close each kind stands
-- for: Forever sends no MAIL_CLOSED (2026-12-25), and a window never closed holds
-- every gain. Where both come, the second finds nothing open.
local HIDE = "PLAYER_INTERACTION_MANAGER_FRAME_HIDE"
local HIDES = {}
do
	local kinds = Enum and Enum.PlayerInteractionType
	for name, event in pairs({ MailInfo = "MAIL_CLOSED", Merchant = "MERCHANT_CLOSED", TradePartner = "TRADE_CLOSED",
			Banker = "BANKFRAME_CLOSED", CharacterBanker = "BANKFRAME_CLOSED", AccountBanker = "BANKFRAME_CLOSED",
			GuildBanker = "GUILDBANKFRAME_CLOSED" }) do
		local kind = kinds and kinds[name]
		if kind then HIDES[kind] = event end
	end
end

-- A window opened: what was gathering is said first; its own money adds up
-- apart till it closes (net: what you pay comes off).
local function Window(event)
	local which = WINDOWS[event]
	if not CLOSES[event] then
		if open[which] then return end
		if which ~= "bank" then Finish() end
		open[which] = { net = 0, bags = (which == "mail" or which == "trade") and ns.Setting("gainsCard") and Bags() or nil }
		if ns.Setting("gainsCard") and #ready > 0 then Start() end
		return
	end
	local was = open[which]
	open[which] = nil -- (the game says some closes twice)
	if not was or which == "bank" or not ns.Setting("gainsCard") then return end
	Doing(which, "window")
	tally.bags = was.bags
	if was.net > 0 and Wanted("money") then Put(tally, { kind = "money", amount = was.net }) end
	Start()
end

-- A loot window's source: the node, the water, or a corpse (the fight's).
local function Looted()
	open.loot = true
	lootAt, lootKind = GetTime(), nil
	if IsFishingLoot and IsFishingLoot() then
		lootKind = "fish"
	elseif GetLootSourceInfo then
		local ok, guid = pcall(GetLootSourceInfo, 1)
		guid = ok and Plain(guid)
		if type(guid) == "string" and guid:find("^GameObject") then
			local mining = C_Spell and C_Spell.GetSpellName and Plain(C_Spell.GetSpellName(2575))
			lootKind = mining and lastSpell == mining and "mine" or "gather"
		end
	end
	if tally and lootKind then Doing(lootKind, lootKind == "fish" and "fish" or "gather") end
end

local watcher = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_MONEY", "PLAYER_XP_UPDATE", "CHAT_MSG_LOOT",
		"CHAT_MSG_SKILL", "CHAT_MSG_COMBAT_FACTION_CHANGE", "LOOT_OPENED", "LOOT_CLOSED", "PLAYER_REGEN_ENABLED",
		"QUEST_TURNED_IN", "MAIL_SHOW", "MAIL_CLOSED", "MERCHANT_SHOW", "MERCHANT_CLOSED", "TRADE_SHOW",
		"TRADE_CLOSED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED", HIDE }) do
	pcall(watcher.RegisterEvent, watcher, event)
end
pcall(watcher.RegisterUnitEvent, watcher, "UNIT_SPELLCAST_SUCCEEDED", "player")
watcher:SetScript("OnEvent", ns.Profiled("Gains card", function(_, event, message, _, spell)
	if event == "PLAYER_MONEY" then
		local now = GetMoney and Number(GetMoney())
		if now and money then
			local window = open.mail or open.merchant or open.trade
			if window then
				window.net = window.net + now - money
			elseif now > money then
				Add({ kind = "money", amount = now - money })
			end
		end
		money = now or money
	elseif event == "PLAYER_XP_UPDATE" then
		local now, max = ReadXP()
		if now and xp then
			-- (Gone down: a level gained, the rest of the old bar and the new.)
			local gained = now >= xp and now - xp or (xpMax or xp) - xp + now
			if gained > 0 then Add({ kind = "xp", amount = gained }) end
		end
		xp, xpMax = now or xp, max or xpMax
	elseif event == "PLAYER_ENTERING_WORLD" then
		money = GetMoney and Number(GetMoney()) or money
		xp, xpMax = ReadXP()
		wipe(open) -- (a loading screen closes windows without a word)
		Filters()
	elseif WINDOWS[event] then
		Window(event)
	elseif event == HIDE then
		local kind = Plain(message)
		local close = kind and HIDES[kind]
		if close then Window(close) end
	elseif event == "PLAYER_REGEN_ENABLED" then
		fightAt = GetTime()
		if tally then Doing("fight", "fight") end
	elseif event == "LOOT_CLOSED" then
		open.loot = nil
		if tally then tally.last = GetTime() end
	elseif not ns.Setting("gainsCard") then
		return
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		lastSpell = spell and Plain(spell) and C_Spell and C_Spell.GetSpellName and Plain(C_Spell.GetSpellName(spell))
	elseif event == "LOOT_OPENED" then
		Looted()
	elseif event == "QUEST_TURNED_IN" then
		Doing("quest", "quest")
		Start()
	else
		local gain = Read(event, message)
		if gain then Add(gain) end
	end
end))

local function Clear()
	tally = nil
	wipe(ready)
	Down()
	Halt()
end

ns.OnSafetyStop(Clear)

----------------------------------------------------------------------------
-- Dragging it (the Gains tab's Move button): the card stays up, takes the
-- mouse, and keeps where it's let go.
local function Moving(on)
	Make()
	moving = on and true or false
	if moving then
		Clear()
		local lane = table.remove(spare) or MakeLane()
		local _, r, g, b = Style(lane)
		Put_(lane, L["Gains"], L["Drag me"])
		lane.line:SetTextColor(r, g, b)
		lane.at, lane.left = 0, 0
		lane:ClearAllPoints()
		lane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
		lane:Show()
		up[1] = lane
		frame.back:Show()
		Place()
		frame:SetAlpha(1)
		frame:SetFrameStrata("TOOLTIP") -- (over the settings window)
		frame:SetMovable(true)
		frame:EnableMouse(true)
		frame:RegisterForDrag("LeftButton")
		frame:SetScript("OnDragStart", frame.StartMoving)
		frame:SetScript("OnDragStop", function(self)
			self:StopMovingOrSizing()
			local x, bottom = self:GetRight(), self:GetBottom()
			if x and bottom and ns.db then
				ns.db.gainsSpot = { x = x / UIParent:GetWidth(), y = bottom / UIParent:GetHeight() }
				if ns.Gains.placed then ns.Gains.placed() end -- (the Gains tab's picture follows)
			end
		end)
		frame:Show()
	else
		Down()
		frame.back:Hide()
		frame:EnableMouse(false)
		frame:SetFrameStrata("MEDIUM")
		frame:Hide()
		if tally or #ready > 0 then Start() end
	end
end

-- A made-up fight and mailbox, to see it (the Test button).
local function Demo()
	Clear()
	for _, made in ipairs({
		{ doing = "fight", gains = {
			{ kind = "item", name = L["Linen Cloth"], amount = 4, quality = 1 },
			{ kind = "item", name = L["Wolfhide Gloves"], amount = 1, quality = 2 },
			{ kind = "money", amount = 214 },
			{ kind = "skill", name = L["Skinning"], amount = 74, up = 2 },
		} },
		{ doing = "quest", gains = {
			{ kind = "rep", name = L["Stormwind"], amount = 25 },
			{ kind = "xp", amount = 640 },
		} },
	}) do
		ready[#ready + 1] = { gains = made.gains, doing = { [made.doing] = true } }
	end
	Fill()
	Start()
end

ns.Gains = { Add = Add, Read = Read, ChatFilter = ChatFilter, Spot = Spot, InTheWay = InTheWay,
	Tick = Tick, Words = Words, Finish = Finish, Moving = Moving, Demo = Demo, Clear = Clear,
	State = function()
		local last = up[#up] -- (current: the newest tally up)
		return { current = last and last.tally, lanes = up, ready = ready, tally = tally, left = last and last.left or 0,
			moving = moving,
			shown = frame and frame:IsShown() or false, frame = frame, ticking = ticker ~= nil }
	end }

----------------------------------------------------------------------------
-- The Cards page's Gains row (CardsPage.lua): its switch in the list, its
-- settings beside it.
function ns.GainsSwitched(value)
	if not value then ns.Gains.Clear() end
	Filters()
end

-- (2026-12-21: the page is built by CardsPage.lua as every card's is: these are its rows' words and
-- the one call a change of the chat switch needs.)
ns.GAINS_ROWS = {
	{ "gainsItems", "Items", "Items you loot, make or are handed." },
	{ "gainsMoney", "Money", "Money you gain." },
	{ "gainsSkill", "Skill gains", "A skill going up." },
	{ "gainsRep", "Reputation", "Reputation you gain." },
	{ "gainsXP", "Experience", "Experience you gain." },
}
ns.GAINS_QUALITY = { { 0, "All" }, { 1, "Common and better" }, { 2, "Uncommon and better" }, { 3, "Rare and better" } }
function ns.GainsChat(value)
	ns.GetDB().gainsHideChat = value
	Filters()
end
end) -- (ns.Module "visions")
