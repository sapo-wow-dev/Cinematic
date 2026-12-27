-- Gains card check (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/gainscard.lua < /dev/null
-- The Cards page's Gains tab card (Visions/GainsCard.lua): on for new installs, your
-- own loot / skill / reputation lines read from the game's format strings,
-- money and XP from the numbers, gains added up in a tally said once when it's
-- over (a vein, a fight, a craft run, a mailbox, a merchant, a quest), skill
-- ups alone only when they matter, chat lines hidden only for what the card
-- takes, nothing ticking once it's down. PASS or FAIL.
local tickers = {}
local money, xp, xpMax = 1000, 500, 1000

-- luacheck: push ignore 111 112 113 121 122 212
local ns, wow = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	LOOT_ITEM_SELF = "You receive loot: %s."
	LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
	LOOT_ITEM_PUSHED_SELF = "You receive item: %s."
	LOOT_ITEM_PUSHED_SELF_MULTIPLE = "You receive item: %sx%d."
	FACTION_STANDING_INCREASED = "Reputation with %s increased by %d."
	SKILL_RANK_UP = "Your skill in %s has increased to %d."
	LOOT_ITEM_CREATED_SELF = "You create: %s."
	GetMoney = function() return money end
	rawset(Enum, "PlayerInteractionType", { None = 0, TradePartner = 1, Gossip = 3, Merchant = 5, Banker = 8,
		GuildBanker = 10, MailInfo = 17, CharacterBanker = 67, AccountBanker = 68 })
	UnitXP = function() return xp end
	UnitXPMax = function() return xpMax end
	C_Item = { GetItemQualityByID = function(id) return ({ [1] = 0, [2] = 1, [3] = 3 })[id] or 1 end }
	C_Timer.NewTicker = function(_, fn)
		local ticker = { fn = fn }
		ticker.Cancel = function() ticker.gone = true end
		tickers[#tickers + 1] = ticker
		return ticker
	end
end)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local G = ns.Gains
-- (The stand-in's words have no width: 10 a letter, colors not counted.)
local Create = CreateFrame
CreateFrame = function(...) -- luacheck: ignore 121
	local made = Create(...)
	local CreateFontString = made.CreateFontString
	made.CreateFontString = function(self, ...)
		local words, text = CreateFontString(self, ...), ""
		words.SetText = function(_, value) text = tostring(value or "") end
		words.GetText = function() return text end
		words.GetStringWidth = function() return #(text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) * 10 end
		return words
	end
	return made
end
GameTooltip:Hide() -- luacheck: ignore 113
-- (The stand-in's frames have no places: a test sets what's in the way.)
tickers = {} -- (the addon's own, made as it loaded)
local function Link(id, name) return ("|cffffffff|Hitem:%d::::|h[%s]|h|r"):format(id, name) end
local function Line(id, name, count)
	if count then return _G.LOOT_ITEM_SELF_MULTIPLE:format(Link(id, name), count) end
	return _G.LOOT_ITEM_SELF:format(Link(id, name))
end
-- The watcher's event, as the game sends it.
local function Loot(id, name, count)
	local gain = G.Read("CHAT_MSG_LOOT", Line(id, name, count))
	return gain and G.Add(gain)
end
local function Ticking() return G.State().ticking end

local db = ns.db
Check("on to start (a new install; an old player is pinned off, gainsCardOnNewV1)", ns.DEFAULTS.gainsCard == true)
Check("Money, Skill gains and Reputation start on; Items and Experience off",
	ns.DEFAULTS.gainsMoney == true and ns.DEFAULTS.gainsSkill == true and ns.DEFAULTS.gainsRep == true
	and ns.DEFAULTS.gainsItems == false and ns.DEFAULTS.gainsXP == false)
do -- a player from before: the step pins the card off, in the saved profile copies too
	local old = { profiles = { Mine = { settings = {} } } }
	ns.CardsOnForNewOnly(old, ns.GAINS_CARD_ON_NEW)
	Check("an old player's card is pinned off", old.gainsCard == false and old.profiles.Mine.settings.gainsCard ~= true)
end
db.gainsCard = false
Check("off: a loot line shows nothing", not Loot(2, "Linen Cloth") and not G.State().tally and not Ticking())
db.cards, db.gainsCard = true, true
db.gainsItems, db.gainsXP = true, true -- (the lanes below need every kind; they start off)
ns.Setting = function(key) return db[key] end

-- Reading.
local read = G.Read("CHAT_MSG_LOOT", Line(2, "Linen Cloth", 4))
Check("a stack line: name and count", read and read.name == "Linen Cloth" and read.amount == 4, read and read.amount)
read = G.Read("CHAT_MSG_LOOT", "Somebody receives loot: " .. Link(2, "Linen Cloth") .. ".")
Check("someone else's loot: nothing", read == nil)
read = G.Read("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Stormwind increased by 25. (+2.5 bonus)")
Check("reputation, a bonus after it", read and read.name == "Stormwind" and read.amount == 25)
read = G.Read("CHAT_MSG_SKILL", "Your skill in Skinning has increased to 74.")
Check("skill", read and read.name == "Skinning" and read.amount == 74)

-- The tally. A clock of its own, and the game's states pretended.
local now = 1000
GetTime = function() return now end -- luacheck: ignore 121
local fight, casting, dead = false, false, false
InCombatLockdown = function() return fight end -- luacheck: ignore 121
UnitAffectingCombat = function() return fight end -- luacheck: ignore 121
UnitIsDeadOrGhost = function() return dead end -- luacheck: ignore 121
UnitCastingInfo = function() if casting then return "Mining" end end -- luacheck: ignore 121
UnitChannelInfo = function() end -- luacheck: ignore 121
C_Spell = { GetSpellName = function(id) return ({ [2575] = "Mining", [10248] = "Mining" })[id] end } -- luacheck: ignore 121
local source = "Creature-0-1-2-3-256798-0000004706"
GetLootSourceInfo = function() return source, 1 end -- luacheck: ignore 121 111
local bags = {}
IsFishingLoot = function() return false end -- luacheck: ignore 121 111
_G.C_Container = { GetContainerNumSlots = function(bag) return bag == 0 and #bags or 0 end,
	GetContainerItemInfo = function(_, slot) return bags[slot] end }

local function Fire(event, ...) wow.Fire(event, ...) end

local function Pass(seconds)
	for _ = 1, math.floor(seconds / 0.25 + 0.5) do
		now = now + 0.25
		if not G.State().ticking then return end
		G.Tick()
	end
end
-- The line the card has up, colors taken out.
local function Line_()
	local current = G.State().current
	if not current then return "" end
	local word, line = G.Words(current)
	return word .. " | " .. line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
end
local function Reset() G.Clear() now = now + 700 end

local function Mine(items)
	casting = true
	Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 10248)
	Pass(3.25)
	casting = false
	source = "GameObject-0-1-2-3-1735-000000CB11"
	Fire("LOOT_OPENED", true, false)
	for _, item in ipairs(items) do Loot(item[1], item[2], item[3]) end
	Pass(0.5)
	Fire("LOOT_CLOSED")
end

Reset()
-- The recorder's vein (q93dd): four taps, one node.
for i = 1, 4 do
	Mine(i == 2 and { { 2, "Iron Ore" }, { 2, "Heavy Stone", 3 } } or { { 2, "Iron Ore" } })
	Check("vein, tap " .. i .. ": no card yet", not G.State().current)
	Pass(0.5)
end
Pass(3)
Check("...still none 3.5 s after the last", not G.State().current)
Pass(1)
Check("...then one line for the vein", Line_() == "Mined | Iron Ore x4, Heavy Stone x3", Line_())
Pass(6)
Check("...gone after its turn, nothing ticking", not G.State().current and not Ticking())

-- The recorder's fight: nothing in it, one line after the corpses are done.
Reset()
fight = true
G.Add({ kind = "xp", amount = 100 })
Pass(20)
Check("in a fight: nothing, however long", not G.State().current)
source = "Creature-0-1-2-3-257017-00000C65E"
Fire("LOOT_OPENED", true, false) -- (just before combat ended)
Loot(1, "Thick Furry Mane")
fight = false
Fire("PLAYER_REGEN_ENABLED")
Fire("LOOT_CLOSED")
Pass(1)
G.Add({ kind = "money", amount = 423 })
Pass(1.25)
casting = true
Pass(3)
casting = false
G.Add({ kind = "skill", name = "Skinning", amount = 228 })
Loot(2, "Heavy Leather")
Pass(2.5)
G.Add({ kind = "money", amount = 0 })
Pass(4.5)
Check("corpses 2.5 s apart and a 3 s skin: still gathering", not G.State().current)
Pass(1)
local got = Line_()
Check("one card for the fight, the common item first, the gray last",
	got:find("^Loot | Heavy Leather, Thick Furry Mane") and got:find("Skinning 228", 1, true) and got:find("+100 XP", 1, true), got)

-- Crafting: one line at the end, the skill's count with it.
Reset()
for i = 1, 20 do
	casting = true
	Pass(1.5)
	casting = false
	local gain = G.Read("CHAT_MSG_LOOT", "You create: " .. Link(2, "Linen Bandage") .. ".")
	G.Add(gain)
	if i % 2 == 0 then G.Add({ kind = "skill", name = "First Aid", amount = 40 + i / 2 }) end
	Pass(0.25)
end
Check("twenty bandages: no card while at it", not G.State().current)
Pass(2.5)
Check("...one when done", Line_() == "Crafted | Linen Bandage x20  \194\183  First Aid 50 (+10)", Line_())

-- Skill alone.
Reset()
G.Add({ kind = "skill", name = "Skinning", amount = 101 })
Pass(3.5)
Check("a skill up after a long while: its own line", Line_() == "Gained | Skinning 101", Line_())
Pass(6)
G.Add({ kind = "skill", name = "Skinning", amount = 102 })
Pass(3.5)
Check("...the next one soon after: nothing", not G.State().current and not Ticking())
G.Add({ kind = "skill", name = "Skinning", amount = 125 })
Pass(3.5)
Check("...a multiple of 25: said", G.State().current ~= nil, Line_())
Reset()
fight = true
Check("a weapon skill in a fight: left out", G.Add({ kind = "skill", name = "Daggers", amount = 77 }) == false)
Check("...its milestone kept", G.Add({ kind = "skill", name = "Daggers", amount = 100 }) == true)
fight = false

-- A mailbox: said once it closes, counted from the bags.
Reset()
Fire("PLAYER_ENTERING_WORLD") -- (the money the card counts from)
bags = {}
Fire("MAIL_SHOW")
bags = { { hyperlink = Link(2, "Linen Cloth"), stackCount = 4, quality = 1 } }
money = money + 124000
Fire("PLAYER_MONEY")
Check("its loot lines aren't counted twice", Loot(2, "Linen Cloth", 4) == false)
Pass(30)
Check("mailbox open: nothing", not G.State().current)
Fire("MAIL_CLOSED")
Fire("MAIL_CLOSED")
Pass(3.5)
Check("...one line as it closes", Line_() == "Mail | Linen Cloth x4  \194\183  +12|cffffd700g 40|cffc7c7cfs"
	or (Line_():find("^Mail | Linen Cloth x4") ~= nil and Line_():find("40", 1, true) ~= nil), Line_())

-- Closed the way Forever says it (qf441: no MAIL_CLOSED, only the general event, the window's kind then 0),
-- and by both events, either one first (a client that sends its own close as well).
local HIDE = "PLAYER_INTERACTION_MANAGER_FRAME_HIDE"
local function General(kind) Fire(HIDE, kind) Fire(HIDE, 0) end
for _, case in ipairs({ { "mailbox", "MAIL_SHOW", 17, "MAIL_CLOSED", "Mail" },
		{ "merchant", "MERCHANT_SHOW", 5, "MERCHANT_CLOSED", "Sold" },
		{ "trade", "TRADE_SHOW", 1, "TRADE_CLOSED", "Trade" } }) do
	local name, show, kind, own, word = unpack(case)
	for _, order in ipairs({ "general event only", "general, then its own", "its own, then general" }) do
		Reset()
		Fire(show)
		money = money + 300
		Fire("PLAYER_MONEY")
		General(3) -- (another window's close: not this one's)
		Pass(5)
		Check(name .. ", " .. order .. ": still open, nothing", not G.State().current)
		if order == "its own, then general" then Fire(own) end
		General(kind)
		if order == "general, then its own" then Fire(own) end
		Pass(3.5)
		Check("...its money on one line as it closes", Line_() == word .. " | +3s" and #G.State().ready == 0, Line_())
		Pass(8)
		Check("...and no second line", not G.State().current and not Ticking())
		G.Add({ kind = "money", amount = 5 })
		Pass(3.5)
		Check("...a later gain isn't held", G.State().current ~= nil, G.InTheWay())
		Fire(own) -- (leaves no window open for the next one)
	end
end
for _, kind in ipairs({ 8, 10, 67, 68 }) do
	Reset()
	Fire("BANKFRAME_OPENED")
	money = money + 900
	Fire("PLAYER_MONEY")
	General(kind)
	Pass(5)
	Check("a bank (" .. kind .. ") by the general event: nothing said", not G.State().current and not G.State().tally)
	G.Add({ kind = "money", amount = 5 })
	Pass(3.5)
	Check("...a later gain isn't held", G.State().current ~= nil, G.InTheWay())
	Fire("BANKFRAME_CLOSED")
end

-- A merchant: what you made, not what you bought.
Reset()
Fire("MERCHANT_SHOW")
money = money + 500
Fire("PLAYER_MONEY")
money = money - 200
Fire("PLAYER_MONEY")
Check("bought there: not a gain", Loot(2, "Linen Cloth") == false)
Fire("MERCHANT_CLOSED")
Pass(3.5)
Check("...sold, net of what you paid", Line_():find("^Sold | %+3") ~= nil, Line_())

-- A bank: moving your own isn't a gain.
Reset()
Fire("BANKFRAME_OPENED")
money = money + 900
Fire("PLAYER_MONEY")
Fire("BANKFRAME_CLOSED")
Pass(5)
Check("a bank: nothing", not G.State().current and not G.State().tally)

-- A quest turn-in.
Reset()
Fire("QUEST_TURNED_IN", 1)
G.Add({ kind = "money", amount = 400 })
G.Add({ kind = "rep", name = "Stormwind", amount = 250 })
Pass(3.5)
Check("a quest: one line", Line_():find("^Quest | ") ~= nil and Line_():find("Stormwind +250", 1, true) ~= nil, Line_())

-- Dead, and something in its place.
Reset()
dead = true
G.Add({ kind = "money", amount = 5 })
Pass(30)
Check("dead: held", not G.State().current)
dead = false
local box = CreateFrame("Frame", "ContainerFrame1", UIParent) -- luacheck: ignore 113
local x, y = G.Spot()
box.GetLeft, box.GetRight = function() return x - 10 end, function() return x + 10 end
box.GetBottom, box.GetTop = function() return y end, function() return y + 10 end
box.GetEffectiveScale = function() return UIParent:GetEffectiveScale() end -- luacheck: ignore 113
box:Show()
Pass(10)
Check("open bags: the line waits", G.InTheWay() == "ContainerFrame1" and not G.State().current and G.State().ready[1] ~= nil)
box:Hide()
Check("clear: InTheWay says nil, not nothing at all", select("#", G.InTheWay()) == 1 and G.InTheWay() == nil)
Pass(1)
Check("...and comes once they close", G.State().current ~= nil)

-- A long grind, and a long list.
Reset()
local said
for i = 1, 100 do
	G.Add({ kind = "money", amount = 1 })
	Pass(2)
	said = said or (G.State().current and i * 2)
end
Check("gains every 2 s: said once it's 3 minutes old, not before", said and said > 180 and said <= 190, said)
Reset()
for i = 1, 7 do Loot(1, "Junk " .. i) end
Loot(3, "Ravager's Band")
Pass(3.5)
Check("a long list: the best three, then how many more",
	Line_() == "Found | Ravager's Band, Junk 1, Junk 2  \194\183  +5 more" or
	Line_() == "Found | Ravager's Band, Junk 1, Junk 2, +5 more", Line_())
Reset()

-- Where: left of the action bars, at the letterbox bar's height.
_G.InputUtil = { IsGamepadUIEnabled = function() return false end }
local realBar, realScale = _G.MainActionBar, UIParent.GetEffectiveScale -- luacheck: ignore 113
local shown, alpha = true, 1
local function Bar(left)
	return { IsShown = function() return shown end, IsVisible = function() return shown end,
		GetEffectiveAlpha = function() return alpha end, GetEffectiveScale = function() return realScale(UIParent) end, -- luacheck: ignore 113
		GetLeft = function() return left end, GetRight = function() return left + 500 end,
		GetBottom = function() return 0 end, GetTop = function() return 80 end }
end
for _, name in ipairs({ "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MicroMenuContainer", "BagsBar",
		"MicroButtonAndBagsBar" }) do
	_G[name] = nil
end
UIParent.GetWidth = function() return 2000 end -- luacheck: ignore
_G.MainActionBar = Bar(700)
local barX, barY, rule = G.Spot()
Check("left of the bars, growing leftward", rule == "left" and barX == 686, rule .. " " .. barX)
alpha = 0
local x2, y2 = G.Spot()
Check("faded bars: the card stays put", x2 == barX and y2 == barY, x2)
ns.LetterboxHeight = function() return 36, 36 end
ns.LetterboxLook = function() return {} end
local _, low = G.Spot()
Check("in the bottom letterbox bar, its words centred", low > 0 and low < 36 / 2, low)
-- (The gryphons: their own frames, left of bar 1 in the game's default layout.)
_G.MainActionBar = Bar(700)
_G.MainActionBar.EndCaps = { LeftEndCap = Bar(560) }
barX, _, rule = G.Spot()
Check("gryphons showing: left of the gryphon", rule == "left" and barX == 546, rule .. " " .. barX)
_G.MainActionBar = Bar(150)
barX, barY, rule = G.Spot()
Check("no room beside them: above their left end", rule == "above" and barY == 86 and barX > 150, rule .. " " .. barY)

-- Lanes: a kind each, the newer tallies to the left.
local function Kill()
	Reset()
	G.Add({ kind = "item", name = "Linen Cloth", amount = 4, quality = 1 })
	G.Add({ kind = "money", amount = 214 })
	G.Add({ kind = "skill", name = "Skinning", amount = 101 })
	G.Finish()
	Pass(0.25)
	G.Tick()
end
local function Lanes()
	local out = {}
	for i, lane in ipairs(G.State().lanes) do
		out[i] = ("%.0f+%.0f %s"):format(lane.at, lane.width, lane.line:GetText())
	end
	return table.concat(out, " / ")
end
_G.MainActionBar = Bar(1400)
Kill()
local lanes = G.State().lanes
Check("a kill: a lane a kind, items by the bars", #lanes == 3 and lanes[1].at == 0 and lanes[1].line:GetText():find("Linen")
	and lanes[2].line:GetText():find("214", 1, true) == nil and lanes[2].line:GetText():find("14", 1, true)
	and lanes[3].line:GetText():find("Skinning"), Lanes())
Check("...each left of the last, not over it", #lanes == 3 and lanes[2].at >= lanes[1].width
	and lanes[3].at >= lanes[2].at + lanes[2].width, Lanes())
Check("...the small word on the first only", lanes[1].meta:GetText() ~= "" and lanes[2].meta:GetText() == "", Lanes())
Check("...skills in their own color", lanes[3].line:GetText():find("^|cff788cff") ~= nil, lanes[3].line:GetText())
Pass(2)
local third = lanes[3]
G.Add({ kind = "xp", amount = 640 })
G.Finish()
Pass(1)
lanes = G.State().lanes
Check("a later tally: left of the ones up", #lanes == 4 and lanes[4].at >= third.at + third.width, Lanes())
local at = lanes[4] and lanes[4].at
Pass(2.5)
lanes = G.State().lanes
Check("...stays where it is when the first are gone", #lanes == 1 and lanes[1].at == at, Lanes())
G.Add({ kind = "rep", name = "Stormwind", amount = 25 })
G.Finish()
Pass(0.5)
lanes = G.State().lanes
Check("...and the next takes the free place by the bars", #lanes == 2 and lanes[2].at == 0, Lanes())
Pass(6)
Check("lanes all gone: down, nothing ticking", #G.State().lanes == 0 and not G.State().shown and not Ticking())
_G.MainActionBar = Bar(700)
UIParent.GetWidth = function() return 700 end -- luacheck: ignore
_G.MainActionBar = Bar(314)
Kill()
lanes = G.State().lanes
local function OnScreen()
	for _, lane in ipairs(G.State().lanes) do
		if lane.at + lane.width > (G.Spot()) - 8 then return false end
	end
	return true
end
Check("no room for three: those that fit, none off the screen, the rest waiting", #lanes >= 1 and #lanes < 3
	and lanes[1].line:GetText():find("Linen") ~= nil and OnScreen() and #G.State().ready == 1, Lanes())
local seen = ""
for _ = 1, 60 do
	Pass(0.25)
	seen = seen .. Lanes()
end
Check("...and every piece had its turn", seen:find("Skinning") ~= nil and seen:find("14", 1, true) ~= nil
	and #G.State().ready == 0 and #G.State().lanes == 0, #G.State().ready)

-- Many of one kind at once (B252, a player's French goblin factions): cut to what fits, at every spot; said whole with room.
local GOBLINS = { "Cartel Gentepression", "Baie-du-Butin", "Long-Guet", "Gadgetzan", "Cabestan" }
UIParent.GetWidth = function() return 1365 end -- luacheck: ignore
for _, kind in ipairs({ "rep", "skill" }) do
	local off, short, whole = nil, 0, 0
	for _, spot in ipairs({ 200, 300, 420, 600, 900, 1300 }) do
		for n = 1, #GOBLINS do
			Reset()
			db.gainsSpot = { x = spot / 1365, y = 0.02 }
			for i = 1, n do G.Add({ kind = kind, name = GOBLINS[i], amount = 50 }) end
			G.Finish()
			G.Tick()
			local lane = G.State().lanes[1]
			local text = lane and lane.line:GetText() or ""
			local left = lane and spot - lane.at - lane.width
			if not left or left < 0 or spot - lane.at > 1365 then off = off or (spot .. ", " .. n .. ": " .. tostring(left)) end
			local more = tonumber(text:match("%+(%d+) more"))
			local named = 0
			for i = 1, n do if text:find(GOBLINS[i], 1, true) then named = named + 1 end end
			if named + (more or 0) ~= n or named < 1 then off = off or (spot .. ", " .. n .. " miscounted: " .. text) end
			if more then short = short + 1 else whole = whole + 1 end
		end
	end
	Check(kind .. ": never off the screen, at any spot, none lost from the count", off == nil, off)
	Check("...cut only where it must be", short > 0 and whole > 0, short .. " cut, " .. whole .. " whole")
end
db.gainsSpot = nil
Reset()
UIParent.GetWidth = function() return 2000 end -- luacheck: ignore
_G.MainActionBar = realBar

-- Switches.
db.gainsMoney = false
Check("Money off: none", not G.Add({ kind = "money", amount = 5 }))
db.gainsMoney, db.gainsQuality = true, 2
Check("under the quality: none", not Loot(2, "Linen Cloth"))
Check("...at or over it: shown", Loot(3, "Ravager's Band") == true)
G.Clear()

-- Chat.
local line = Line(2, "Linen Cloth")
db.gainsHideChat = false
Check("chat kept unless asked", G.ChatFilter(nil, "CHAT_MSG_LOOT", line) == false)
db.gainsHideChat = true
Check("an item under the quality stays in chat", G.ChatFilter(nil, "CHAT_MSG_LOOT", line) == false)
db.gainsQuality = 0
Check("your loot line hidden", G.ChatFilter(nil, "CHAT_MSG_LOOT", line) == true)
Check("someone else's stays", G.ChatFilter(nil, "CHAT_MSG_LOOT", "Somebody receives loot: x.") == false)
db.gainsItems = false
Check("Items off: the line stays", G.ChatFilter(nil, "CHAT_MSG_LOOT", line) == false)
db.gainsItems = true
issecretvalue = function(value) return value == "SECRET" end -- luacheck: ignore 121
Check("a secret line: nothing read, left in chat",
	G.Read("CHAT_MSG_LOOT", "SECRET") == nil and G.ChatFilter(nil, "CHAT_MSG_MONEY", "SECRET") == false)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
