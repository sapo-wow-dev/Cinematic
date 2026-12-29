-- Emote Vision's "Someone nearby levels up" (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/emotenearlevel.lua [forever|retail] < /dev/null
-- On by default (nearlevelupdate.lua: off for players from before) and not in cities; a card for a stranger whose level goes up
-- with their plate up, and none for: a first sight, your group, an enemy, an
-- NPC, a level gained out of sight, a plate now someone else's, a secret unit.
-- Off, it listens to no plates and reads nothing.
local K = dofile("Tools/offline/checkkit.lua")
local Secret = dofile("Tools/offline/secretstandin.lua")
local world, reads = {}, 0
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(arg and arg[1] or "forever", "CinematicDev.toc", function()
	Secret.Install()
	local function Of(unit) return type(unit) == "string" and world[unit] or nil end
	UnitGUID = function(unit) if unit == "player" then return "Player-1-ME" end return Of(unit) and Of(unit).guid end
	UnitLevel = function(unit) reads = reads + 1 return Of(unit) and Of(unit).level or 0 end
	UnitName = function(unit) return Of(unit) and "Pip" or nil end
	UnitClass = function() return "Mage", "MAGE" end
	UnitExists = function(unit) return Of(unit) ~= nil end
	UnitIsVisible = function(unit) return Of(unit) ~= nil end
	UnitIsUnit = function(a, b) return a == b end
	UnitInParty = function(unit) return Of(unit) and Of(unit).group or false end
	UnitInRaid = function() return nil end
	UnitCanAttack = function(_, unit) return Of(unit) and Of(unit).enemy or false end
	UnitTokenFromGUID = function(guid)
		for unit, who in pairs(world) do if who.guid == guid then return unit end end
	end
	UnitAffectingCombat = function() return false end
	UnitIsDeadOrGhost = function() return false end
	InCombatLockdown = function() return false end
	IsInRaid = function() return false end
	IsInGroup = function() return false end
	IsInInstance = function() return false, "none" end
end)
-- luacheck: pop
local db = ns.db
local cards = {}
local Log = ns.Log
ns.Log = function(category, text, ...)
	local id = category == "emote" and type(text) == "string" and text:match("^(%a+) card %a+")
	if id then cards[#cards + 1] = id end
	return Log(category, text, ...)
end
local watcher
for _, frame in ipairs(wow.frames) do
	if frame._scripts and frame._scripts.OnEvent and frame._events.CHAT_MSG_TEXT_EMOTE and frame._events.TRADE_SHOW then watcher = frame end
end
assert(watcher, "no Emote Vision watcher")
local failed
local function Send(event, ...)
	if not watcher._events[event] then return end
	local ok, err = pcall(watcher._scripts.OnEvent, watcher, event, ...)
	if not ok then failed = tostring(err) end
end
local KEY, ROW = "emoteVisionNearLevel", "emote:NearLevel"
local function Tick(on) db[KEY] = on ns.BumpSettings() end

K.Is("on by default", ns.DEFAULTS[KEY], true)
K.Is("its Always off", ns.DEFAULTS.emoteVisionAlwaysNearLevel, false)
K.Check("shows in the world, dungeons and battlegrounds, not cities", ns.LIST_DEFAULTS.worldShow[ROW]
	and ns.LIST_DEFAULTS.instanceShow[ROW] and ns.LIST_DEFAULTS.bgShow[ROW] and not ns.LIST_DEFAULTS.cityShow[ROW])
local after
for i, moment in ipairs(ns.EmoteParts.MOMENTS) do
	if moment.id == "NearLevel" then after = ns.EmoteParts.MOMENTS[i - 1].id K.Is("its group", moment.group, "Meeting people") end
end
K.Is("after the achievement card", after, "Achievement")

db.enabled, db.visions, db.emoteVision = true, true, true
ns.IsCineModeOn = function() return true end
ns.RowOnNow = function() return true end
for _, moment in ipairs(ns.EmoteParts.MOMENTS) do db[moment.on] = false end
Tick(false)
K.Check("off: no plate event listened to", not ns.EmoteVisionListening("NAME_PLATE_UNIT_ADDED")
	and not ns.EmoteVisionListening("NAME_PLATE_UNIT_REMOVED"))
world.nameplate1 = { guid = "Player-1-OFF", level = 1 }
reads = 0
world.nameplate1.level = 2
Send("UNIT_LEVEL", "nameplate1")
K.Check("off: nothing read, no card", reads == 0 and #cards == 0, reads)
K.Check("off: asks for no plates", not ns.EmoteWantsPlates())

world.nameplate9 = { guid = "Player-1-EARLY", level = 4 }
Tick(true)
K.Check("on: plate events listened to", ns.EmoteVisionListening("NAME_PLATE_UNIT_ADDED")
	and ns.EmoteVisionListening("NAME_PLATE_UNIT_REMOVED"))
K.Check("on: asks for the plates it needs", ns.EmoteWantsPlates())

local count = 0
-- One stranger in on a plate; change(them) then UNIT_LEVEL; whether a card came.
local function Case(name, want, who, change)
	count = count + 1
	who.guid, who.level = who.guid or ("Player-1-N" .. count), who.level or 1
	world, cards, failed = { nameplate1 = who }, {}, nil
	if ns.EmoteVisionCard() then ns.EmoteVisionCard():Hide() end
	Send("NAME_PLATE_UNIT_ADDED", "nameplate1")
	change(who)
	Send("UNIT_LEVEL", "nameplate1")
	local came = cards[1] == "NearLevel"
	K.Check(name, came == want and not failed, failed or table.concat(cards, ","))
	Send("NAME_PLATE_UNIT_REMOVED", "nameplate1")
end
local function Up(who) who.level = who.level + 1 end
world = { nameplate9 = { guid = "Player-1-EARLY", level = 5 } }
Send("UNIT_LEVEL", "nameplate9")
K.Is("one whose plate was up before the tick: a card", cards[1], "NearLevel")
Case("a stranger levels up: a card", true, {}, Up)
local card = ns.EmoteVisionCard()
K.Check("it says the new level", card and tostring(card.line:GetText()):find("2", 1, true) ~= nil, card and card.line:GetText())
Case("UNIT_LEVEL with the same level: none", false, {}, function() end)
Case("a level not known yet, then known: none", false, { level = 0 }, function(who) who.level = 12 end)
Case("someone in your group: none", false, { group = true }, Up)
Case("an enemy: none", false, { enemy = true }, Up)
Case("an NPC: none", false, { guid = "Creature-0-1" }, Up)
Case("you: none", false, { guid = "Player-1-ME" }, Up)
Case("gained out of sight: none", false, {}, function(who)
	Send("NAME_PLATE_UNIT_REMOVED", "nameplate1")
	Up(who)
	Send("NAME_PLATE_UNIT_ADDED", "nameplate1")
end)
Case("the plate is someone else's now: none", false, {}, function()
	world.nameplate1 = { guid = "Player-1-OTHER", level = 30 }
end)
cards, failed = {}, nil
Send("UNIT_LEVEL", Secret.New and Secret.New("nameplate1") or nil)
Send("UNIT_LEVEL", "target")
K.Check("a secret unit, or a target's: no error, no card", not failed and #cards == 0, failed)

-- CineMode off and on: a level gained meanwhile isn't a moment, the next is.
world = { nameplate1 = { guid = "Player-1-CINE", level = 1 } }
Send("NAME_PLATE_UNIT_ADDED", "nameplate1")
db.emoteVision = false ns.BumpSettings()
Send("PLAYER_STOPPED_MOVING")
world.nameplate1.level = 2
db.emoteVision = true ns.BumpSettings()
if ns.EmoteVisionCard() then ns.EmoteVisionCard():Hide() end
cards = {}
Send("UNIT_LEVEL", "nameplate1")
K.Is("leveled while the page was off: none", #cards, 0)
world.nameplate1.level = 3
Send("UNIT_LEVEL", "nameplate1")
K.Is("the next one: a card", cards[1], "NearLevel")
Tick(false)
K.Check("off again: no plate event listened to", not ns.EmoteVisionListening("NAME_PLATE_UNIT_REMOVED"))
K.Done()
