-- The Cards page's moments of a character's story (Cards.lua's events from
-- Level up on, and Discovered, Flight departure and arrival, Rested, Dungeon cleared, Rare
-- spotted, Battleground and Kill streak): each heard here and fired as a
-- card (ns.Cards.Fire), with its made-up one for the Test buttons
-- (ns.CardSamples). The page's tick for each is its row's; all off to start
-- with (ProfileModules.lua: "milestone-cards" in every built-in profile,
-- "travel-cards" in all three too, "story-cards" the rest in Cinema).

local _, ns = ...
local _, hooksecurefunc, C_Timer = ns.TimedFile("Visions/CardMoments.lua")
ns.Module("visions", function() -- (the rest of this file: only with Visions loaded, Modules.lua)
local L = ns.L
local DEFAULTS = ns.DEFAULTS

-- (Every card row on to start with since 2026-12-10, the Card Vision switch
-- being off: turning it on shows every card. Off for players from before
-- it, Migrations.lua's cardsOnNewV1. Not New zone, its own choice below.)
DEFAULTS.cardLevelUpOn = true
-- (On to start with since 2026-12-09, as the Zone row: Card Vision on stands in
-- for the game's yellow "Discovered:" line. Off for players from before it,
-- Migrations.lua's discoverOnNewV1.)
DEFAULTS.cardDiscoverOn = true
-- (A whole new zone as its own big card: only with Discovered ticked. Off
-- from 2026-11-23 (Migrations.lua newZoneOffV1); on again to start with since
-- 2026-12-10 with every other Cards row, for new installs and a Reset only
-- (newZoneOnNewV1): a player from before keeps theirs.)
DEFAULTS.cardNewZoneOn = true
DEFAULTS.cardDepartureOn = true
DEFAULTS.cardDepartureLine = true -- (its progress line as you fly: FlightLine.lua)
DEFAULTS.cardDepartureLinePlace = "top" -- its bar: "top" or "bottom" (no letterbox up: that edge of the screen)
-- (Seconds at a flight's start and end it shows, between: the mouse over it; 0: the whole way, the start since
-- 2026-12-25. 8 before, and still for players from then: Migrations.lua's flightLineEdgesOldV1.)
DEFAULTS.cardDepartureLineEdges = 0
DEFAULTS.cardDepartureClock = "minutes" -- the time left at its end: "minutes" (2 min), "clock" (1:12), "none"
DEFAULTS.cardDepartureLeatrix = true -- (a route you haven't timed: Leatrix Plus's flight bar's time, its Support file)
DEFAULTS.cardDepartureLeatrixHide = false -- (and that bar out of sight)
DEFAULTS.cardArrivalOn = true
DEFAULTS.cardRestedOn = true
DEFAULTS.cardAchievementOn = true
DEFAULTS.cardExploreOn = true
DEFAULTS.cardAlmostOn = true
DEFAULTS.cardStepOn = true
DEFAULTS.cardReputationOn = true
DEFAULTS.cardCollectOn = true
DEFAULTS.cardProfessionOn = true
DEFAULTS.cardQuestOn = true
-- (On to start with since before the rest: off for players from before it,
-- Migrations.lua's questProgressOffV1.)
DEFAULTS.cardQuestProgressOn = true
DEFAULTS.cardClearedOn = true
DEFAULTS.cardRareOn = true
DEFAULTS.cardBattlegroundOn = true
DEFAULTS.cardStreakOn = true
DEFAULTS.cardBossDownOn = true
DEFAULTS.cardFelledOn = true
DEFAULTS.cardRevivedOn = true
-- (The game's red error lines as a card in the letterbox. On to start with,
-- as Quest progress: off for players from before it, Migrations.lua's
-- errorCardOffV1; a profile's Reset brings it on.)
DEFAULTS.cardErrorOn = true
-- (An objective done in the top bar's middle, bigger: off again since
-- 2026-12-26, top left as the counts. On from v2.1.50 to v2.1.74 for new
-- installs and Resets, who keep it: Migrations.lua's cardSpotsKeptV1.
-- No row: /run CinematicDB.cardQuestDoneCenter=true.)
DEFAULTS.cardQuestDoneCenter = false

local SEPARATOR = ns.DOT
local samples = ns.CardSamples

-- A plain string or number (nil: none, or one the game keeps secret).
local function Plain(value)
	if value == nil or (issecretvalue and issecretvalue(value)) then return nil end
	local kind = type(value)
	if kind ~= "string" and kind ~= "number" then return nil end
	return value
end

-- A game format string ("Discovered: %s") as a pattern catching its %s and %d.
local function Pattern(format)
	if type(format) ~= "string" or format == "" then return nil end
	local pattern = format:gsub("%%%d?%$?([sd])", "\1%1"):gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
	pattern = pattern:gsub("\1s", "(.+)"):gsub("\1d", "(%%d+)")
	return "^" .. pattern .. "$"
end

local function Fight()
	return (InCombatLockdown and InCombatLockdown()) or ns.Flag(UnitAffectingCombat("player"))
end

-- Where you are, as the Discovered card reads it. (/cine debug zonecard 9
-- swaps these for made-up places a moment, Dev/ZoneCardTest.lua.)
local reads = {
	zone = function() return GetRealZoneText and GetRealZoneText() end,
	instance = function() return IsInInstance() end,
	instanceInfo = function() return GetInstanceInfo() end,
}
ns.CardReads = reads
local function Zone()
	return Plain(reads.zone()) or ""
end
local function Subzone()
	return Plain(GetSubZoneText and GetSubZoneText()) or ""
end

-- "1 h 20 min", "42 min" or "under a minute".
local function Span(seconds)
	local minutes = math.floor((seconds or 0) / 60)
	if minutes < 1 then return L["under a minute"] end
	if minutes < 60 then return L["%d min"]:format(minutes) end
	return L["%d h %d min"]:format(math.floor(minutes / 60), minutes % 60)
end

-- The character's places already seen (Discovered), kept between sessions.
local function Seen()
	local char = ns.chardb
	if not char then return nil end
	char.cardSeen = char.cardSeen or { zones = {}, instances = {} }
	return char.cardSeen
end

---------------------------------------------------------------------------
-- Level up: "Level 42", the zone (and the time it took, if it was this
-- session); "Max level" at the cap.
local levelAt -- (GetTime of this session's last level)
local function MaxLevel()
	if GetMaxLevelForPlayerExpansion then
		local ok, max = pcall(GetMaxLevelForPlayerExpansion)
		if ok and Plain(max) then return max end
	end
	return MAX_PLAYER_LEVEL
end
local function LevelCard(level, took)
	local under = {}
	if level == MaxLevel() then
		under[1] = L["Max level"]
	else
		under[1] = Zone()
		if took then under[#under + 1] = L["took %s"]:format(Span(took)) end
	end
	return { meta = L["Level up"], name = L["Level %d"]:format(level), sub = table.concat(under, SEPARATOR) }
end
samples.levelUp = function()
	return LevelCard((Plain(UnitLevel("player")) or 41) + 1, 42 * 60)
end

-- The game's own "You've Reached Level N" banner skipped when our Level up
-- card plays for it (the user, 2026-12-01: both showed at a real level up in
-- Dun Morogh). Only that one: the level's other toasts (a new spell...) still
-- show. The game's toast queue is EventToastManagerFrame; its DisplayToast()
-- drops the toast up now and shows the next, before this one is drawn.
local skippingToast
function ns.SkipLevelToast(manager)
	if skippingToast or not ns.db then return false end
	local toast = manager and manager.currentDisplayingToast
	local info = type(toast) == "table" and toast.toastInfo
	local kind = Enum.EventToastEventType and Enum.EventToastEventType.LevelUp
	if not (type(info) == "table" and kind and info.eventType == kind) then return false end
	-- (WoW Forever only, as made; and only when the card may show here and
	-- now, its Show in row read: else no card comes and the game's stays.
	-- Release review 2026-12-03.)
	-- (Its letterbox bar too, with none up and No letterbox on Don't show: no card. Audit 2026-12-29.)
	if ns.isRetail or ns.Cards.Refusal("levelUp") then return false end
	-- (In a fight, or just out of one, with its In a fight on Don't show, no card comes: the game's stays.)
	local fight = ns.db.cardFight_levelUp
	if fight ~= "show" and fight ~= "wait" and ns.Cards.Unsettled() then return false end
	skippingToast = true
	local ok, err = pcall(manager.DisplayToast, manager)
	skippingToast = nil
	ns.Log("card", ("the game's level-up banner (%s) skipped for the Level up card%s"):format(
		Plain(info.title) and tostring(info.title) or "secret", ok and "" or (": " .. tostring(err))))
	return ok
end
if _G.EventToastManagerFrame and _G.EventToastManagerFrame.DisplayToast then
	hooksecurefunc(_G.EventToastManagerFrame, "DisplayToast", ns.SkipLevelToast)
end

---------------------------------------------------------------------------
-- Discovered: a zone you're in for the first time, a subzone the game says
-- you discovered ("Discovered: Goldshire"), a dungeon or raid you're in for
-- the first time. A new zone's beats the subzone found with it.
local DISCOVERED = { Pattern(ERR_ZONE_EXPLORED), Pattern(ERR_ZONE_EXPLORED_XP) }
-- (firedAt: its card fired, shown or to show: Zone's card stands aside.
-- shownAt: on screen, or held through a fight: the game's lines go.)
local zoneFoundAt, lastFound, lastFoundAt, shownAt, firedAt = 0, nil, 0, 0, 0
-- (A place whose card was had before, as its "Discovered:" line came again.)
local againPlace, againAt = nil, -math.huge
-- The dungeon or raid you were last in. Just out of one, the game's zone
-- name is still the instance's for a few seconds (2026-11-23: out of the
-- Stockade, "Stormwind Stockade" outside for 6 s took for a new zone, the
-- New zone card). Its zone change after has the real name.
local lastInstance
local function StaleInstanceName(zone)
	if lastInstance and zone == lastInstance then return true end
	lastInstance = nil -- (the real name's come: a zone of that name is one)
	return false
end
local function DiscoverCard(name, sub)
	return { meta = L["Discovered"], name = name, sub = sub or "" }
end
-- (Its card playing, or to play: the game's own lines for the place go,
-- ZoneCard.lua.)
-- (Wanted: its card, or the Letterbox tab's bars on a new place, Effects.lua.)
local function Wanted()
	return ns.CardOn("discover") or (ns.db and ns.db.letterboxOnDiscover) or false
end
-- (A whole zone, New zone's card where it's ticked: its name big, "Discovered"
-- small over it.)
local function NewZoneCard(name)
	return { meta = L["Discovered"], name = name, sub = "" }
end
-- whole: the place is a zone (Westfall), not a subzone or an instance.
-- from: what said it's new, for the log ("zone entered", "game's line",
-- "explore count").
-- (Once a place per character, whichever says it: 2026-11-23, Redridge
-- Mountains carded twice 57 s apart, the game's line and then a border
-- crossing back in, each new to the other.)
-- key: what it's kept as, the name unless given: a dungeon or raid's is its
-- own ("instance:209"), so one named like the place at its door (Zul'Farrak,
-- a subzone of Tanaris too) and that place each get their card once
-- (Tools/offline/discoversamenamematrix.lua).
local function Discovered(name, sub, whole, from, key)
	key = key or name
	-- (30 sec: the game's "Discovered:" line can come seconds after its card.)
	if name == "" or (key == lastFound and GetTime() - lastFoundAt < 30) then return end
	local seen = Seen()
	if seen then
		seen.found = seen.found or {}
		local had = seen.found[key]
		if had then
			-- (Its card shown then: its line goes too, Carded. Kept without one
			-- (the card off, its Show in row, saved before 2026-12-11): the
			-- game's line stays, as no card ever said it.)
			local shown = had == "shown"
			ns.Log("card", ("Discovered: %s again (%s): skipped, %s"):format(name, from or "?",
				shown and "its card was had before, its line goes" or "kept before with no card shown, game's line stays"))
			if shown then againPlace, againAt = name, GetTime() end
			-- (A Zone card waiting on this line: now, ZoneCard.lua.)
			if from == "game's line" and ns.ZoneCardLineCame then ns.ZoneCardLineCame(name) end
			return
		end
		seen.found[key] = true
		if whole then seen.zones[name] = true end
	end
	lastFound, lastFoundAt = key, GetTime()
	ns.Log("card", "Discovered: " .. name .. (whole and " (a zone)" or "") .. " (" .. (from or "?") .. ")")
	if ns.AchievementProgress then ns.AchievementProgress.Discovered(name) end
	if ns.LetterboxOnDiscover then ns.LetterboxOnDiscover() end
	if not ns.CardOn("discover") then
		local _, why = ns.CardAllowed("discover")
		ns.Log("card", ("Discovered: %s: no card (%s)"):format(name, tostring(why or "Discovered is off")))
		return
	end
	ns.Cards.Cut("zone")
	ns.Cards.Cut("subzone")
	local big = whole and ns.CardOn("newZone")
	local id = big and "newZone" or "discover"
	local card = big and NewZoneCard(name) or DiscoverCard(name, sub)
	local shows = ns.Cards.Fire(id, card)
	-- (Which card, its style, and what came of it: shown, waiting behind
	-- another, held through a fight, or why not. 2026-12-10: Riverglades'
	-- line said only that it was new.)
	ns.Log("card", ("Discovered: %s: the %s card, %s style: %s%s"):format(name, id, ns.CardBase(id),
		card.outcome or (shows and "shows" or "not shown"),
		card.why and (" (" .. tostring(card.why) .. ")") or ""))
	if not shows then return end
	firedAt = GetTime()
	-- (On screen, or cutting in on the one that is; or held through a fight:
	-- the game's line and zone text go now, its card after the fight (the
	-- user, 2026-12-11). Only waiting, behind a bigger card or another
	-- addon's title: the game's stay, so the name's never lost, and the place
	-- is kept as had with no card (audit 2026-12-11 finding 2, card
	-- Tools/audits/2026-12-11-discover-wait-line.md).)
	local outcome = card.outcome
	if not (outcome == L["shown"] or outcome == "shows next" or card.heldAt) then return end
	shownAt = GetTime()
	if seen then seen.found[key] = "shown" end -- (a repeat line for it goes: above)
	if ns.HideGameDiscovered then ns.HideGameDiscovered() end
end
-- (The game's own exploration where it has it: a zone with at most the one
-- area you just found explored is new to you. Else, ours: a zone not seen
-- before since this was installed.)
local function ExploredCount()
	if reads.explored then return reads.explored() end
	if not (C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures and C_Map) then return nil end
	local mapID = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
	if not Plain(mapID) then return nil end
	local ok, list = pcall(C_MapExplorationInfo.GetExploredMapTextures, mapID)
	if not ok or type(list) ~= "table" then return nil end
	return #list
end
local function ZoneEntered()
	local seen = Seen()
	if not seen then return end
	local inInstance, kind = reads.instance()
	if ns.Flag(inInstance) and (kind == "party" or kind == "raid") then
		local name, _, _, _, _, _, _, instanceID = reads.instanceInfo()
		name, instanceID = Plain(name), Plain(instanceID)
		local key = instanceID or name
		lastInstance = name or lastInstance
		if key and not seen.instances[key] then
			seen.instances[key] = true
			if Wanted() and name then
				zoneFoundAt = GetTime()
				Discovered(name, kind == "raid" and L["Raid"] or L["Dungeon"], nil, "instance entered", "instance:" .. key)
			end
		end
		return
	end
	if ns.Flag(inInstance) then return end -- (battlegrounds, arenas, scenarios: theirs)
	local zone = Zone()
	if zone == "" or StaleInstanceName(zone) or seen.zones[zone] then return end
	local first = next(seen.zones) == nil -- (the very first: just counted, nothing shown)
	seen.zones[zone] = true
	local count = ExploredCount()
	local new
	-- (0: a map with no explorable areas at all, as cities: no answer there.)
	if count and count > 0 then new = count <= 1 else new = not first end
	-- (The game's Exploration achievements first, where they have the zone:
	-- discovered there, no card.)
	if new and ns.PlaceExplored and ns.PlaceExplored(zone) == true then
		ns.Log("card", ("%s: map count says new, the game's explore count says discovered: no card"):format(zone))
		new = false
	end
	if new and Wanted() then
		zoneFoundAt = GetTime()
		Discovered(zone, nil, true, "zone entered")
	end
end
-- True if Discovered's card has this place: one just shown, or shown for it
-- already (its card can come seconds before the game's line).
-- Or one whose card was had before, its line just skipped again: that line
-- goes too (2026-12-11: Dun Morogh's card on crossing in, a /reload, then the
-- game's own "Discovered: Dun Morogh" 49 s on, left on screen).
local function Carded(place)
	return GetTime() - shownAt < 5
		or (place == lastFound and shownAt >= lastFoundAt and GetTime() - shownAt < 30)
		or (place == againPlace and GetTime() - againAt < 5)
end
-- Other addons drawing the game's "Discovered:" line in a frame of their own
-- (DaylightUI's error text, Support/DaylightUI.lua), not the game's: each
-- fn(text) in ns.DiscoveredLineHiders hides theirs. A frame later, so the
-- addon has drawn it whichever of us heard the event first.
local function HideOtherLines(text)
	local hiders = ns.DiscoveredLineHiders
	if not (hiders and hiders[1]) then return end
	C_Timer.After(0, function()
		for _, fn in ipairs(hiders) do pcall(fn, text) end
	end)
end
local function InfoLine(text)
	text = Plain(text)
	if not (text and Wanted()) then return end
	for _, pattern in ipairs(DISCOVERED) do
		local place = text:match(pattern)
		if place then
			if GetTime() - zoneFoundAt < 5 then
				-- (The new zone's card has it: the game's line goes, if that's playing.)
				if GetTime() - shownAt < 5 and ns.HideGameDiscovered then ns.HideGameDiscovered() end
			else
				local zone = Zone()
				Discovered(place, zone ~= place and zone or "",
					place == zone and not ns.Flag(reads.instance()) and not StaleInstanceName(zone), "game's line")
			end
			if ns.CardOn("discover") and Carded(place) then HideOtherLines(text) end
			return
		end
	end
end
-- (/cine debug zonecard feeds a "Discovered:" line here as the game's own,
-- Dev/ZoneCardTest.lua.)
ns.CardInfoLine = InfoLine

---------------------------------------------------------------------------
-- Quest progress: the game's yellow line as a quest's objective counts up
-- ("Handful of Oats: 5/8", "Handful of Oats (Complete)", "Objective
-- Complete.") as a small card in the top bar's left end, in place of the
-- line. Heard both ways, whichever comes first: the game's UI_INFO_MESSAGE
-- (its kind's name from GetGameMessageInfo, in any language) and the line
-- written (UIErrorsFrame:AddMessage: the game's quest map writes one there
-- itself). The game's line goes only while the card's on screen: one held
-- or waiting behind a bigger card leaves it, so the count's never lost.
local QUEST_KINDS = { ERR_QUEST_ADD_ITEM_SII = true, ERR_QUEST_ADD_KILL_SII = true, ERR_QUEST_ADD_FOUND_SII = true,
	ERR_QUEST_ADD_PLAYER_KILL_SII = true, ERR_QUEST_OBJECTIVE_COMPLETE_S = true, ERR_QUEST_UNKNOWN_COMPLETE = true }
local QUEST_COUNTS, QUEST_DONE = {}, Pattern(ERR_QUEST_OBJECTIVE_COMPLETE_S)
for _, format in ipairs({ ERR_QUEST_ADD_ITEM_SII, ERR_QUEST_ADD_KILL_SII, ERR_QUEST_ADD_FOUND_SII,
	ERR_QUEST_ADD_PLAYER_KILL_SII }) do
	local pattern = Pattern(format)
	for _, had in ipairs(QUEST_COUNTS) do
		if had == pattern then pattern = nil break end
	end
	if pattern then QUEST_COUNTS[#QUEST_COUNTS + 1] = pattern end
end
-- An objective done stands out a little (the user, 2026-12-09): the top
-- bar's middle, not its left end, and its words a bit bigger. Its event's
-- look otherwise, read as it's drawn (the Cards page's changes still take);
-- made the first time one's done, once. nil: cardQuestDoneCenter off (a
-- player from before it), the count's look as ever.
local DONE_BIGGER = 1.15
local doneLook
local function DoneLook()
	if not ns.Setting("cardQuestDoneCenter") then return nil end
	if not doneLook then
		local own = ns.CardLook("questProgress")
		-- (The middle only from the Ticker's left end, as it comes: an Align
		-- picked on the Cards page stays, right or center (checkup 2026-12-10,
		-- card 2026-12-10-quest-done-card.md) and left too (a player,
		-- 2026-12-11: 2026-12-11-quest-done-left.md).)
		doneLook = setmetatable({}, { __index = function(_, key)
			if key == "combatBarScale" or key == "combatSize" then
				local value = own[key]
				return value and value * DONE_BIGGER
			end
			if key == "combatAlign" then
				local align = own.combatAlign
				return align == "left" and not ns.CardPicked("questProgress", "Align") and "center" or align
			end
			return own[key]
		end })
	end
	return doneLook
end
-- The card for a line, or nil (not a quest's). kind: the game's name for
-- it (nil: not known, the line's words decide).
local function QuestProgressCard(text, kind)
	-- (The game's bare "Objective Complete." words are only ever a quest's,
	-- whatever kind it names: taking a quest that's done at once, it came
	-- with none of the kinds below and was left to the game, the user's log
	-- 2026-12-10 17:36: no quest line at all.)
	if text == ERR_QUEST_UNKNOWN_COMPLETE then return { name = text, sub = "", look = DoneLook() } end
	if kind and not QUEST_KINDS[kind] then return nil end
	for _, pattern in ipairs(QUEST_COUNTS) do
		local name, have, need = text:match(pattern)
		-- (A language putting the counts first: the line as it is.)
		if name and not name:match("^%d+$") then return { name = name, sub = have .. "/" .. need } end
		if name then return { name = text, sub = "" } end
	end
	local done = QUEST_DONE and text:match(QUEST_DONE)
	if done then return { name = done, sub = L["Complete"], look = DoneLook() } end
	if kind == "ERR_QUEST_OBJECTIVE_COMPLETE_S" or kind == "ERR_QUEST_UNKNOWN_COMPLETE"
		or text == ERR_QUEST_UNKNOWN_COMPLETE then
		return { name = text, sub = "", look = DoneLook() }
	end
	if kind then return { name = text, sub = "" } end
	return nil
end
-- On screen now, or cutting in on the one that is (a newer count replacing
-- the last): not waiting behind a bigger card.
local function OnScreen(card)
	local current, waiting = ns.Cards.Queue(card) -- (its own spot's)
	if current == card then return true end
	return waiting[1] == card and current ~= nil and (current.priority or 0) <= (card.priority or 0)
end
local questLast, questLastAt, questShown = nil, -math.huge, false
-- The game's nameless "Objective Complete." and a full count ("Surplus
-- Crops: 1/1") come together, either order, within 0.05 s: taking a quest
-- that's done at once (the user, 2026-12-10: the bare words showed, no
-- quest named). Folded into one card, the count's name with Complete. The
-- last full count's name and when; when the bare done card went up.
local FOLD_WITHIN = 0.5
local fullName, fullAt, bareAt = nil, -math.huge, -math.huge
local function Bare(text, kind)
	return kind == "ERR_QUEST_UNKNOWN_COMPLETE" or text == ERR_QUEST_UNKNOWN_COMPLETE
end
-- True if its card has the line now (the game's line can go).
local function QuestLine(text, kind)
	local raw = text
	text = Plain(text)
	if not (text and ns.db and ns.CardOn("questProgress")) then
		-- (A line we can't read: said, so a quest line left to the game isn't
		-- a silent mystery. Rare: info lines only.)
		if raw ~= nil and not text and ns.db and kind and kind:find("QUEST", 1, true) then
			ns.Log("card", ("quest line (%s): its words are secret, game's line stays"):format(kind))
		end
		return false
	end
	-- (The same line heard the other way: what the first one did.)
	if text == questLast and GetTime() - questLastAt < 1 then return questShown end
	local card = QuestProgressCard(text, kind)
	if not card then
		-- (The game's said it's another kind of line: its words heard after
		-- aren't taken for a quest's.)
		if kind then
			-- (A quest kind we don't take: named in the log once, so the next
			-- one missed says what it was.)
			if text ~= questLast and kind:find("QUEST", 1, true) then
				ns.Log("card", ("quest line %q (%s): not a kind we take, game's line stays"):format(text, kind))
			end
			questLast, questLastAt, questShown = text, GetTime(), false
		end
		return false
	end
	local now = GetTime()
	questLast, questLastAt = text, now
	local folded = false
	if Bare(text, kind) then
		if fullName and now - fullAt < FOLD_WITHIN then
			card = { name = fullName, sub = L["Complete"], look = DoneLook() }
		else
			bareAt = now
		end
		fullName = nil
	else
		-- (A full count: have = need, from its "a/b".)
		local have, need = card.sub:match("^(%d+)/(%d+)$")
		if have and have == need then
			if now - bareAt < FOLD_WITHIN then
				-- (The bare card's up in the done spot: this one replaces it there.)
				card, folded, fullName = { name = card.name, sub = L["Complete"], look = DoneLook() }, true, nil
			else
				fullName, fullAt = card.name, now
			end
			bareAt = -math.huge
		end
	end
	-- (A done card in a spot of its own: the count's card put away first, so
	-- the two aren't up at once and the done card keeps its sound. Checkup
	-- 2026-12-10. Same spot: the newer replaces it there, as ever.)
	if not folded and card.look and card.look.combatAlign ~= ns.CardLook("questProgress").combatAlign then
		ns.Cards.Cut("questProgress")
	end
	questShown = ns.Cards.Fire("questProgress", card) and OnScreen(card) or false
	ns.Log("card", ("quest line %q (%s): %s"):format(text, tostring(kind or "words"),
		questShown and "card shows it, game's line goes" or "no card on screen, game's line stays"))
	return questShown
end
-- The game's name for an info line's kind (nil: not known).
local function MessageKind(kind)
	if not (GetGameMessageInfo and Plain(kind)) then return nil end
	local ok, name = pcall(GetGameMessageInfo, kind)
	return ok and Plain(name) or nil
end
-- (/cine debug cardevents and Tools/offline/questprogress.lua: a line as
-- the game's own, each way.)
ns.CardQuestLine = QuestLine
ns.CardQuestProgressCard = QuestProgressCard
samples.questProgress = function()
	return { name = L["Handful of Oats"], sub = "5/8" }
end
ns.CardSequences.questProgress = function()
	return { { name = L["Handful of Oats"], sub = "5/8" }, { name = L["Handful of Oats"], sub = "6/8" },
		{ name = L["Handful of Oats"], sub = L["Complete"], look = DoneLook() } }
end

---------------------------------------------------------------------------
-- Error messages: the game's red line ("Ability is not ready yet.") as a
-- card in the letterbox's bar, as Entering combat's, in place of the line.
-- Only the newest: one replaces the last on screen (Cards.lua: the same
-- priority replaces). One that can't show now (no letterbox up, a bigger card
-- on screen, the row off) leaves the game's line, never waits: an error
-- shown late reads wrong (Cards.lua: its row's now, never queued, 2026-12-08:
-- it used to wait behind a card that cut in and show "not ready" seconds
-- after the spell was). The same words again while their card's up: the
-- card stays as it is (pressing a key that isn't ready would flicker it),
-- the game's line goes. One table per new error (the card); a repeat, none.
local errorCard
-- (Why a red line was left to the game, in the log: a player saw "You cannot
-- attack that target." three times with the card ticked, 2026-12-07, and
-- nothing said why. Only on the way out, a line the card didn't take; the
-- same words for the same reason once per 2 s, so a key held down doesn't
-- fill the log.)
local leftText, leftWhy, leftAt = nil, nil, -math.huge
local function ErrorLeft(text, why, current)
	if current then
		why = ("%s; on screen: %s (priority %s, up %.1f s)"):format(why, tostring(current.id),
			tostring(current.priority), GetTime() - (current.at or GetTime()))
	end
	local now = GetTime()
	if text == leftText and why == leftWhy and now - leftAt < 2 then return false end
	leftText, leftWhy, leftAt = text, why, now
	ns.Log("card", ("error line %q left to the game: %s"):format(text, why))
	return false
end
-- True if its card has the line now (the game's line can go).
local function ErrorLine(text)
	-- (The error text hidden now, by its Show in row or outside CineMode: the
	-- line stays hidden, the card never brings it back. The flag is set as the
	-- game's frame is hidden (UI/ErrorText.lua), so the two agree. The checkup
	-- 2026-12-09, fix card Tools/audits/2026-12-09-error-card-hidden.md.)
	if ns.errorsHiddenByUs then return false end
	text = Plain(text)
	if not (text and text ~= "" and ns.db and ns.CardOn("error")) then return false end
	-- (In the letterbox's bar only (No letterbox: Don't show), none up: left to
	-- the game before Fire and its gates, which would say the same. Each red
	-- line out of CineMode ran them, checkup 2026-12-09. Cards.lua's Fire
	-- checks the same look.)
	if ns.LetterboxUp and not ns.LetterboxUp() then
		local look = ns.CardLook("error")
		if look.combatBarFallback == "none" and (look.combatPlace == "top" or look.combatPlace == "bottom") then
			return ErrorLeft(text, "no letterbox up")
		end
	end
	-- (What's up in its spot: the top bar's middle, with CineMode's letterbox
	-- up; cards elsewhere play alongside it, Cards.lua's spots.)
	local current, spot = ns.Cards.InSpot("error")
	if current and current == errorCard and current.name == text then return true end
	-- (Its priority's the lowest: it shows now, beside the cards up in its
	-- row if it fits (Cards.lua's rows, 2026-12-10: it was left to the game
	-- whenever a bigger card held its spot), or cuts in on the card it
	-- replaces; with a bigger card up and no room, Fire says no: never waits.)
	local card = { name = text, sub = "" }
	if not ns.Cards.Fire("error", card) then
		-- (Fire's own reasons, asked again only here, on a line it refused.)
		local allowed, why = ns.CardAllowed("error")
		if allowed then
			why = (ns.LetterboxUp and not ns.LetterboxUp()) and "no letterbox up"
				or ("Fire said no (stopped, a bigger card up in %s with no room beside it, or another addon's"
					.. " title on screen: it never waits)"):format(tostring(spot))
		end
		return ErrorLeft(text, tostring(why), (ns.Cards.InSpot("error")))
	end
	if not OnScreen(card) then return ErrorLeft(text, "it would wait behind another card", (ns.Cards.Queue(card))) end
	errorCard = card
	-- (Each new error card shown, in the log: the 2026-12-08 report had no
	-- trace of the ones that showed. A repeat of the same words logs nothing.)
	ns.Log("card", ("error line %q: card shows it now"):format(text))
	return true
end
ns.CardErrorLine = ErrorLine -- (for tests)
samples.error = function()
	return { name = _G.ERR_ABILITY_COOLDOWN or "Ability is not ready yet.", sub = "" }
end

-- (The game's yellow "Discovered:" line goes the moment it's written, so
-- it never draws: the card's fired right here if its event hasn't come yet,
-- and the event's own call after is the same place again, skipped. A
-- quest's progress line the same way, above. Red lines are errors: neither,
-- Error messages' card or the game's line.)
-- (A card's row ticked as its settings say, whatever CineMode and other
-- addons say now: ns.CardOn's settings alone, so a kept answer (ns.SettingsGate)
-- can't miss one coming on. For the gates below: on but nothing ticked, its
-- hooks and events cost nothing (the user, 2026-12-03, Tools/inert-plan.md);
-- ns.CardOn still decides each card.)
local function Ticked(id)
	local event = ns.CARD_BY_ID and ns.CARD_BY_ID[id]
	if not (event and ns.PageSetting("cards") and ns.PageSetting(event.on)) then return false end
	return not event.needs or Ticked(event.needs)
end
ns.CardTicked = Ticked -- (for tests)
local LinesWanted = ns.SettingsGate(function() return Ticked("questProgress") or Ticked("discover")
	or Ticked("error") end)
-- (When the last line no card took was written: the frame's Clear wipes
-- every line on it, so an error's, a count's or Discovered's card clears the frame only
-- when no other line is still showing, by the frame's own time a line stays
-- (shown, then fading: 2.5 s, UIErrorsFrame.xml), 5 s if it can't be read.
-- Else only the card's own line goes, blanked, and the other stays (a
-- quest's "5/8" went with a red line's card. Checkup 2026-12-10, card
-- Tools/audits/2026-12-10-card-line-clear.md; from then till 2026-12-11 the
-- card's line stayed up beside it, in a fight nearly every quest count: a
-- player's log, card 2026-12-11-card-line-own.md.) One GetTime a line.)
local otherAt = -math.huge
local function OtherShowing(frame)
	local since = GetTime() - otherAt
	if since >= 30 then return false end -- (long gone: the frame not asked)
	local stays = 5
	if frame.GetTimeVisible then
		local ok, shown = pcall(frame.GetTimeVisible, frame)
		if ok and type(shown) == "number" then
			stays = shown
			if frame.GetFadeDuration then
				local okFade, fade = pcall(frame.GetFadeDuration, frame)
				if okFade and type(fade) == "number" then stays = stays + fade end
			end
		end
	end
	return since < stays
end
-- The frame's lines with these words blanked, the others left: true if any was.
-- (Every one: the same words left up from before would show beside the card too.)
local function BlankLine(line, text)
	if not (line and line.GetText and line.SetText) or Plain(line:GetText()) ~= text then return false end
	line:SetText("")
	return true
end
local function BlankIn(text, ...)
	local found = false
	for i = 1, select("#", ...) do
		if BlankLine((select(i, ...)), text) then found = true end
	end
	return found
end
local function BlankOwn(frame, text, kind)
	if not text then return false end
	local found = frame.GetRegions and BlankIn(text, frame:GetRegions())
	-- (Not among its regions: by its kind, the game's own way to find one.)
	if not found and kind and frame.GetFontStringByID then found = BlankLine(frame:GetFontStringByID(kind), text) end
	return found
end
-- (The game puts a line up a moment after it's written: its text isn't among
-- the frame's yet as AddMessage returns, run q244d. So the line is looked for
-- each frame, only while one is waited on: till 0.1 s after it's found, as
-- the same words up from before may be found first; given up after 1 s.)
local GIVE_UP, AFTER_FOUND = 1, 0.1
local waiting = {} -- [words] = when to stop looking
local waitKind, waitFound = {}, {}
local looker
local function Look()
	local frame, now = UIErrorsFrame, GetTime()
	for text, stop in pairs(waiting) do
		local ok, found = pcall(BlankOwn, frame, text, waitKind[text])
		if ok and found and not waitFound[text] then
			waitFound[text], stop = true, now + AFTER_FOUND
			waiting[text] = stop
		end
		if now >= stop or not ok then
			if not waitFound[text] then
				ns.Log("card", ("line %q: not found on the game's frame, stays beside its card%s"):format(text,
					ok and "" or (" (" .. tostring(found) .. ")")))
			end
			waiting[text], waitKind[text], waitFound[text] = nil, nil, nil
		end
	end
	if next(waiting) == nil then looker:Hide() end
end
-- A card has this line: off the game's frame, and only it.
local function Take(frame, text, kind)
	if not OtherShowing(frame) then
		if frame.Clear then pcall(frame.Clear, frame) end
		return
	end
	text = Plain(text)
	if not text then return end
	if not looker then
		looker = CreateFrame("Frame")
		looker:SetScript("OnUpdate", Look)
		ns.cardLineLooker = looker -- (for tests)
	end
	waiting[text], waitKind[text], waitFound[text] = GetTime() + GIVE_UP, Plain(kind), nil
	looker:Show()
end
if UIErrorsFrame and UIErrorsFrame.AddMessage then
	-- (kind: the game's own lines carry it, UIErrorsMixin:TryDisplayMessage;
	-- one written straight here, as the quest map's, doesn't.)
	hooksecurefunc(UIErrorsFrame, "AddMessage", function(frame, text, _, g, _, _, kind)
		-- (Quest progress and Discovered both off: nothing read. A kept answer.)
		-- (ns.db first: a kept answer from before the settings load would stay.)
		if not ns.db or not LinesWanted() then otherAt = GetTime() return end
		-- (Red: an error's, RED_FONT_COLOR. Its own card, or the game's line.)
		if Plain(g) and g < 0.5 then
			if ErrorLine(text) then Take(frame, text, kind) else otherAt = GetTime() end
			return
		end
		if QuestLine(text, MessageKind(kind)) then
			Take(frame, text, kind)
			return
		end
		local plain = ns.CardOn("discover") and Plain(text)
		if plain then
			for _, pattern in ipairs(DISCOVERED) do
				local place = plain:match(pattern)
				if place then
					InfoLine(plain)
					-- (Its card just shown, or shown already for this place.)
					-- (Taken as the cards above: another line showing
					-- stays. Card 2026-12-10-discover-line-clear.md.)
					if Carded(place) then
						Take(frame, text, kind)
						return
					end
					break
				end
			end
		end
		otherAt = GetTime()
	end)
end
-- Zone's and Subzone's cards (ZoneCard.lua) ask first: true if Discovered's
-- card has the place (one just shown, or one this check shows), so theirs
-- isn't shown as well.
function ns.DiscoverHasIt()
	if not ns.CardOn("discover") then return false end
	ZoneEntered()
	return GetTime() - firedAt < 5
end
-- ...and its card's on screen (or held through a fight): the game's zone
-- text goes. Fired but only waiting: it stays.
function ns.DiscoverShowing()
	return GetTime() - shownAt < 5
end
-- True the first time this character's shown a place (a zone's subzone, or
-- the zone), as far as we've kept count: the game has no way to ask, so
-- ZoneCard.lua gives these longer for a "Discovered:" line to come.
function ns.PlaceIsNew(zone, place)
	local seen = Seen()
	if not seen then return false end
	seen.places = seen.places or {}
	local key = zone .. "|" .. place
	if seen.places[key] then return false end
	seen.places[key] = true
	return true
end
-- The game's own record of where this character's been: the Explore
-- achievements' steps ("Explore The Barrens": Ratchet, The Stagnant Oasis...),
-- each an area, done once you've discovered it. On Forever they're found by
-- following achievements made of achievements (Explore Azeroth, Explore
-- Kalimdor, Explore The Barrens), not by their category. Built once, as
-- { [place name] = { achievement id, step } }; areas in none aren't in it.
-- Built a few milliseconds a frame, from a little after login (all at once,
-- every achievement's every step, the game stopped it: "script ran too long"
-- on retail, 2026-11-12). Asked before it's done: what's in it so far, so a
-- place not in it yet is "no count", as one in none.
local explore = {}
local EXPLORE_AREA, ACHIEVEMENT = 43, 8 -- (a step's type: discover an area; earn an achievement)
-- (Milliseconds of building per frame. 4 till 2026-12-08: 81% of our time in
-- a recording that began near a login, ~4.5 ms a frame for half of it. Saved
-- since, below, so it builds once a game patch: slower then, out of the way.)
local EXPLORE_BUDGET = 1
-- Kept for the account in CinematicDB.exploreIndex, by the game's build and
-- language (the achievements' steps and their names: the same for every
-- character till a patch; whether each is done is asked live), and by
-- faction: the game lists each faction its own Explore achievements, so a
-- character of the other one walks its own (one save for the account, the
-- last faction's; checkup 2026-12-10, card Tools/audits/2026-12-10-explore-faction.md).
-- The faction not known yet (very early in a login): nil, nothing loaded or
-- saved, the walk kept for this session only. FORMAT: this shape, one up
-- when it changes. Saved only whole and not empty.
explore.FORMAT = 1
function explore.SavedKey()
	-- (Plain: one kept secret, as in a fight, is "not known" too.)
	local faction = UnitFactionGroup and Plain((UnitFactionGroup("player")))
	if type(faction) ~= "string" or faction == "" then return nil end
	local version, build
	if GetBuildInfo then version, build = GetBuildInfo() end
	return ("%d|%s|%s|%s|%s"):format(explore.FORMAT, tostring(version), tostring(build),
		tostring(GetLocale and GetLocale()), faction)
end
function explore.Save()
	local key = explore.SavedKey()
	if not key or type(CinematicDB) ~= "table" or not next(explore.index) then return end
	local areaAch = {}
	for id in pairs(explore.areaAch) do areaAch[#areaAch + 1] = id end
	CinematicDB.exploreIndex = { key = key, index = explore.index, areaAch = areaAch,
		zones = explore.zones, zoneOf = explore.zoneOf, walked = explore.walked }
end
-- (true: loaded from the account's saved one, no walk.)
function explore.Load()
	local saved = type(CinematicDB) == "table" and CinematicDB.exploreIndex
	local key = explore.SavedKey()
	if not key or type(saved) ~= "table" or saved.key ~= key or type(saved.index) ~= "table"
		or type(saved.zones) ~= "table" or type(saved.zoneOf) ~= "table" or type(saved.areaAch) ~= "table" then
		return false
	end
	explore.index, explore.zones, explore.zoneOf = saved.index, saved.zones, saved.zoneOf
	explore.walked, explore.built = saved.walked, true
	explore.areaAch = {}
	for _, id in ipairs(saved.areaAch) do explore.areaAch[id] = true end
	explore.loaded = true
	return true
end
function explore.Step()
	local co = explore.co
	if not co then return end
	explore.stopAt = debugprofilestop() + EXPLORE_BUDGET
	local ok, err = coroutine.resume(co)
	if not ok or coroutine.status(co) == "dead" then
		explore.co = nil
		if explore.ticker then explore.ticker:Cancel() end
		explore.ticker = nil
		explore.built = ok
		if ok then explore.Save() end
		if not ok then ns.Log("card", "explore count build error: " .. tostring(err)) end
	end
end
function explore.Index()
	if explore.index then return explore.index end
	if explore.Load() then return explore.index end
	local index, walked = {}, {}
	explore.index, explore.walked = index, 0
	-- (Each Explore achievement, as areaAch[id]; its zone both ways, its
	-- name less its first word: "Explore The Barrens", The Barrens.)
	explore.areaAch, explore.zones, explore.zoneOf = {}, {}, {}
	if not (GetCategoryList and GetCategoryNumAchievements and GetAchievementNumCriteria and GetAchievementCriteriaInfo) then
		explore.built = true
		return index
	end
	-- (Out of this frame's time: the rest next frame. Never inside a pcall.)
	local function Pause()
		if debugprofilestop() > explore.stopAt then coroutine.yield() end
	end
	local function Walk(id, depth)
		if not id or walked[id] or depth > 5 then return end
		walked[id] = true
		explore.walked = explore.walked + 1
		local okNum, steps = pcall(GetAchievementNumCriteria, id)
		for j = 1, (okNum and Plain(steps) or 0) do
			Pause()
			local ok, name, kind, _, _, _, _, _, asset = pcall(GetAchievementCriteriaInfo, id, j)
			name, kind = ok and Plain(name), ok and Plain(kind)
			if kind == EXPLORE_AREA and name and name ~= "" then
				if not explore.areaAch[id] then
					explore.areaAch[id] = true
					local okName, _, title = pcall(GetAchievementInfo, id)
					local zone = okName and Plain(title) and Plain(title):match("^%S+%s+(.+)$")
					if zone then explore.zones[zone], explore.zoneOf[id] = id, zone end
				end
				if not index[name] then index[name] = { id, j } end
			elseif kind == ACHIEVEMENT then
				Walk(Plain(asset), depth + 1)
			end
		end
	end
	explore.co = coroutine.create(function()
		local okList, list = pcall(GetCategoryList)
		if not okList or type(list) ~= "table" then return end
		for _, category in ipairs(list) do
			local okCount, count = pcall(GetCategoryNumAchievements, category, true)
			for i = 1, (okCount and Plain(count) or 0) do
				Pause()
				local okAch, id = pcall(GetAchievementInfo, category, i)
				if okAch then Walk(Plain(id), 0) end
			end
		end
	end)
	explore.ticker = C_Timer.NewTicker(0, function() explore.Step() end)
	return index
end
-- (Whether anything reads it: Discovered's card or the Letterbox's bars on a
-- new place (the zone card asks it then), Explore progress, Achievement step.
-- Audit 2026-11-25.)
function explore.Wanted()
	return ns.CardOn("discover") or ns.CardOn("explore") or ns.CardOn("step")
		or (ns.db and ns.db.letterboxOnDiscover) and true or false
end
-- (Started a little after login, so it's ready by the first zone change.
-- Only if something reads it: else built on first use. Audit 2026-11-25:
-- every login walked the whole achievement list for nothing.)
C_Timer.After(10, function() if explore.Wanted() then explore.Index() end end)
-- True: the game says this character's discovered the place; false: not yet
-- (it's being discovered now); nil: the game keeps no count of it.
function ns.PlaceExplored(place)
	local at = explore.Index()[place or ""]
	if not at then return nil end
	local ok, _, _, done = pcall(GetAchievementCriteriaInfo, at[1], at[2])
	if not ok then return nil end
	return ns.Flag(done) and true or false
end
-- A place the game says you haven't discovered: Discovered's card now, not
-- waiting for its "Discovered:" line (the line, when it comes, is the same
-- place: skipped, and the game's yellow text goes).
function ns.DiscoverPlace(place, zone)
	if not ns.CardOn("discover") then return false end
	Discovered(place, zone ~= place and zone or "", place == zone and not ns.Flag(IsInInstance()), "explore count")
	return GetTime() - firedAt < 1
end
-- The tests: their made-up places out of what's had a card, so a run after
-- a reload (the same names again) gets its cards.
function ns.ForgetDiscovered(place)
	local seen = Seen()
	if seen and seen.found then seen.found[place] = nil end
	if seen then seen.zones[place] = nil end
	if lastFound == place then lastFound = nil end
end
-- /cine debug explore: what the game's count says about where you are.
function ns.DebugExplore()
	local index = explore.Index()
	local total = 0
	for _ in pairs(index) do total = total + 1 end
	local zone, sub = Zone(), Subzone()
	ns.Print(("explore: %d areas in %d achievements walked (%s); zone %s, subzone %s")
		:format(total, explore.walked or 0, explore.loaded and "saved for this game build"
			or explore.built and "done" or explore.co and "still building" or "build failed",
		zone ~= "" and zone or "-", sub ~= "" and sub or "-"))
	for _, place in ipairs({ zone, sub }) do
		if place ~= "" then
			local state = ns.PlaceExplored(place)
			ns.Print(("  %s: %s"):format(place, state == nil and "not in any achievement"
				or state and "discovered" or "NOT discovered"))
		end
	end
	-- (The zone's own achievement, by name: each of its areas.)
	local at = index[sub ~= "" and sub or zone]
	if at then
		local _, _, achName = pcall(GetAchievementInfo, at[1])
		local okNum, num = pcall(GetAchievementNumCriteria, at[1])
		ns.Print(("  %s (%s):"):format(tostring(Plain(achName)), tostring(at[1])))
		for j = 1, (okNum and Plain(num) or 0) do
			local ok, name, _, done = pcall(GetAchievementCriteriaInfo, at[1], j)
			if ok then ns.Print(("    %s %s"):format(ns.Flag(done) and "+" or "-", tostring(Plain(name)))) end
		end
	end
end
samples.discover = function()
	local sub, zone = Subzone(), Zone()
	if zone == "" then zone = "Elwynn Forest" end
	if sub == "" then sub = "Goldshire" end
	return DiscoverCard(sub, zone)
end
ns.CardSequences.discover = function()
	local zone = Zone() ~= "" and Zone() or "Elwynn Forest"
	return { DiscoverCard(zone), samples.discover(), DiscoverCard(L["The Deadmines"], L["Dungeon"]) }
end
samples.newZone = function()
	local zone = Zone()
	return NewZoneCard(zone ~= "" and zone or L["Westfall"])
end

---------------------------------------------------------------------------
-- Flight departure and arrival: where a flight is taking you, as you take
-- off (once the flight camera's swing round behind you is done), and where
-- it took you as you land (its arrival shot over by then). The place: the
-- flight master's node you picked ("Booty Bay, Stranglethorn"), else (landing)
-- where you are. How long (ns.FlightCardTime, Camera.lua): the route's time
-- the flight camera saved; on its first flight Leatrix Plus's if its bar
-- shows one, else (Forever) from the game's path lengths, else unknown.
local onTaxi, destination = false, nil
local DEPART_AFTER = 1 -- seconds after takeoff the departure card shows (as the swing behind you starts)
local function PlaceParts(place)
	local name, sub = (place or ""):match("^(.-),%s*(.+)$")
	if not name then name, sub = place or "", "" end
	return name, sub
end
-- ("1:52", for a flight's time.)
function ns.FlightClock(seconds)
	seconds = math.max(0, math.floor(seconds + 0.5))
	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end
-- A flight's or boat's time as said: rounded ("<1 min", "2 min"), to the second
-- only with the line's Time left set to Minutes and seconds (the user,
-- 2026-12-20: "i dont like the precise timers, at least not by default").
function ns.TimeSaid(seconds)
	if ns.db and ns.db.cardDepartureClock == "clock" then return ns.FlightClock(seconds) end
	return seconds < 60 and L["<1 min"] or L["%d min"]:format(math.floor(seconds / 60 + 0.5))
end
local function DepartureCard(place, duration)
	local name, sub = PlaceParts(place)
	local how
	if not duration then
		how = L["First time on this route"]
	elseif duration < 60 then
		how = L["<1 min"]
	else
		how = L["about %d min"]:format(math.floor(duration / 60 + 0.5))
	end
	return { meta = L["Flying to"], name = name, sub = sub ~= "" and (sub .. SEPARATOR .. how) or how }
end
-- (No time on it: once you've arrived you're done tracking it, the user,
-- 2026-12-20.)
local function ArrivalCard(place)
	local name, sub = PlaceParts(place)
	return { meta = L["Arrived"], name = name, sub = sub }
end
-- What the last takeoff did about its card, for /cine debug cards (Slash.lua).
ns.departureTrace = { text = "no takeoff seen since login" }
local function Trace(text)
	ns.departureTrace = { text = text, at = GetTime() }
end
local function Departed()
	if not ns.Flag(ns.OnTaxi()) then Trace("landed before its card was due") return end
	-- (The node you picked, else the route's end as the flight camera has it.)
	local place = destination or (ns.flight and ns.flight.route and ns.flight.route:match(" > (.+)$"))
	if not place then Trace("no destination: not picked at a flight master") return end
	local duration = ns.FlightCardTime()
	local _, why = ns.CardAllowed("departure")
	local playing = ns.Cards.Current()
	if ns.Cards.Fire("departure", DepartureCard(place, duration)) then
		Trace("fired: " .. place .. (duration and (", route known, " .. ns.FlightClock(duration)) or
			", route not flown before") .. (playing and (", behind " .. tostring(playing.id)) or ""))
	else
		Trace("not shown: " .. tostring(why))
	end
end
-- Takeoff, as the flight camera sees it (Camera.lua's ns.UpdateTaxi, whatever
-- the camera's settings): the card once its swing behind you is done.
function ns.OnTakeoff()
	if ns.FlightLineStart then ns.FlightLineStart() end -- (its progress line: FlightLine.lua)
	if ns.CardOn("departure") then
		Trace("takeoff seen, card due")
		C_Timer.After(DEPART_AFTER, Departed)
	else
		Trace("takeoff seen, the Flight departure row is off")
	end
end
local function Landed()
	local place = destination
	destination = nil
	if not place then
		local sub, zone = Subzone(), Zone()
		place = sub ~= "" and sub ~= zone and (sub .. ", " .. zone) or zone
	end
	if place ~= "" then ns.Cards.Fire("arrival", ArrivalCard(place)) end
end
if TakeTaxiNode then
	hooksecurefunc("TakeTaxiNode", function(index)
		destination = TaxiNodeName and Plain(TaxiNodeName(index)) or nil
	end)
end
samples.departure = function()
	return DepartureCard("Booty Bay, Stranglethorn", ns.FlightDuration and ns.FlightDuration() or 134)
end
samples.arrival = function() return ArrivalCard("Booty Bay, Stranglethorn") end

---------------------------------------------------------------------------
-- Rested: coming into an inn or a city (not at login, not in a fight), the
-- place's name. The same place at most once every 10 minutes.
local resting, calmAfter = false, 0
local restedAt = {}
-- (In a bar, Rested goes beside the name: CombatVision.lua's Setup.)
local function RestedCard(place)
	return { meta = L["Rested"], name = place, sub = "" }
end
local function RestChanged()
	local now = ns.Flag(IsResting())
	if now == resting then return end
	resting = now
	if not now then return end
	-- (Why none, for the log: the quiet after login, a fight, the same place.)
	if GetTime() < calmAfter then
		ns.Log("card", ("Rested: none, %.0f s after login (it waits 15)"):format(GetTime() - (calmAfter - 15)))
		return
	end
	if Fight() then ns.Log("card", "Rested: none, in a fight") return end
	local place = Subzone()
	if place == "" then place = Zone() end
	if place == "" then return end
	if GetTime() - (restedAt[place] or -math.huge) < 600 then
		ns.Log("card", ("Rested: none, %s had one %.0f s ago (once every 10 min)"):format(place,
			GetTime() - restedAt[place]))
		return
	end
	restedAt[place] = GetTime()
	ns.Cards.Fire("rested", RestedCard(place))
end
samples.rested = function()
	local place = Subzone()
	return RestedCard(place ~= "" and place or "Lion's Pride Inn")
end

---------------------------------------------------------------------------
-- Achievement: its name, and its points (or what it's for).
local function AchievementCard(id)
	local ok, _, name, points, _, _, _, _, description = pcall(GetAchievementInfo, id)
	name, points, description = Plain(name), Plain(points), Plain(description)
	if not (ok and name) then return nil end
	return { meta = L["Achievement"], name = name,
		sub = points and points > 0 and L["%d points"]:format(points) or description or "" }
end
samples.achievement = function()
	return { meta = L["Achievement"], name = L["Explore Elwynn Forest"], sub = L["%d points"]:format(10) }
end

---------------------------------------------------------------------------
-- An achievement's steps getting done, in the top bar: Explore progress (an
-- Explore achievement's areas, as you find one and as you come into its
-- zone), Almost there (one step left) and Achievement step (any other's
-- step). Steps done come from the game's CRITERIA_EARNED, and for areas
-- from Discovered too (once the game counts it).
local progress = { said = {}, zoneSaid = {}, shownAt = {} }
-- Each card at most once in this long (seconds): one shown, the next of its
-- own in that time doesn't show (not saved for later).
local PROGRESS_COOLDOWN = 600
function progress.Fire(id, card)
	if GetTime() - (progress.shownAt[id] or -math.huge) < PROGRESS_COOLDOWN then
		ns.Log("card", ("%s card skipped: shown %d sec ago"):format(id, GetTime() - progress.shownAt[id]))
		return
	end
	if ns.Cards.Fire(id, card) then progress.shownAt[id] = GetTime() end
end
-- An achievement's steps: how many done, how many in all, the first one
-- not done; nil for one with no steps (a single count).
function progress.Steps(id)
	local okNum, num = pcall(GetAchievementNumCriteria, id)
	num = okNum and Plain(num) or 0
	if num < 1 then return nil end
	local done, left = 0, nil
	for j = 1, num do
		local ok, name, _, complete = pcall(GetAchievementCriteriaInfo, id, j)
		if ok and ns.Flag(complete) then done = done + 1 elseif ok and not left then left = Plain(name) end
	end
	return done, num, left
end
function progress.Name(id)
	local ok, _, name, _, completed = pcall(GetAchievementInfo, id)
	return ok and Plain(name) or nil, ok and ns.Flag(completed) and true or false
end
-- (An Explore achievement's zone: Index's, from its name.)
function progress.Zone(name, id)
	explore.Index()
	return explore.zoneOf[id] or name
end
local function ProgressCard(meta, name, sub)
	return { meta = meta, name = name, sub = sub or "" }
end
-- A step of achievement id just done (step: its name, if known).
function progress.StepDone(id, step)
	id = Plain(id)
	if not id then return end
	-- (None of the three cards on: nothing to say, the index not built for
	-- it. Audit 2026-11-25.)
	if not (ns.CardOn("almost") or ns.CardOn("explore") or ns.CardOn("step")) then return end
	explore.Index() -- (built first: which achievements are Explore ones, explore.areaAch)
	local name, completed = progress.Name(id)
	if not name or completed then return end -- (all done: the Achievement card's)
	local done, total, left = progress.Steps(id)
	if not done or done >= total then return end
	local key = id .. ":" .. done
	if progress.said[key] then return end
	progress.said[key] = true
	ns.Log("card", ("step done: %s (%s), %d of %d"):format(name, tostring(step), done, total))
	if done == total - 1 and ns.CardOn("almost") then
		progress.Fire("almost", ProgressCard(L["Almost there"], name,
			left and L["1 left: %s"]:format(left) or L["1 left"]))
	elseif explore.areaAch and explore.areaAch[id] then
		if ns.CardOn("explore") then
			progress.Fire("explore", ProgressCard(L["Explored"], progress.Zone(name, id),
				L["%d of %d explored"]:format(done, total)))
		end
	elseif ns.CardOn("step") then
		local under = { L["%d of %d"]:format(done, total) }
		if step and step ~= "" and step ~= name then table.insert(under, 1, step) end
		progress.Fire("step", ProgressCard(L["Achievement step"], name, table.concat(under, SEPARATOR)))
	end
end
-- A place Discovered's card had: its area's step, once the game counts it.
function progress.Discovered(place)
	local at = explore.Index()[place or ""]
	if not at then return end
	local tries = 0
	local function Check()
		tries = tries + 1
		if ns.PlaceExplored(place) then
			progress.StepDone(at[1], place)
		elseif tries < 5 then
			C_Timer.After(1, Check)
		end
	end
	C_Timer.After(1, Check)
end
-- Coming into a zone partly explored: how far along, once a session each.
function progress.ZoneEntered(zone)
	if not ns.CardOn("explore") or zone == "" or progress.zoneSaid[zone] then return end
	explore.Index()
	local id = explore.zones and explore.zones[zone]
	if not id then return end
	progress.zoneSaid[zone] = true
	local name, completed = progress.Name(id)
	if completed then return end
	local done, total = progress.Steps(id)
	if not done or done == 0 or done >= total then return end -- (none yet: Discovered's card has it)
	progress.Fire("explore", ProgressCard(L["Explored"], zone, L["%d of %d explored"]:format(done, total)))
	ns.Log("card", ("explore progress: %s (%s) %d of %d"):format(zone, tostring(name), done, total))
end
samples.explore = function()
	return ProgressCard(L["Explored"], L["The Barrens"], L["%d of %d explored"]:format(7, 25))
end
samples.almost = function()
	return ProgressCard(L["Almost there"], L["Explore The Barrens"], L["1 left: %s"]:format(L["Camp Taurajo"]))
end
samples.step = function()
	return ProgressCard(L["Achievement step"], L["Classic Dungeoneer"],
		L["The Deadmines"] .. SEPARATOR .. L["%d of %d"]:format(3, 12))
end
ns.AchievementProgress = progress

---------------------------------------------------------------------------
-- Reputation: a new standing ("Honored"), with whom under it, up or down
-- (the game's "You are now ... with ..."); a Renown level (retail's newer
-- factions); a friendship's rank ("Good Friend"). The ends a big moment, as
-- the Level up card looks: Exalted, Hated, the last Renown level, a
-- friendship's top rank. The rest small.
local STANDING = Pattern(FACTION_STANDING_CHANGED)
local GAINED = Pattern(FACTION_STANDING_INCREASED)
local ENDS = {}
for _, label in ipairs({ "FACTION_STANDING_LABEL8", "FACTION_STANDING_LABEL8_FEMALE", "FACTION_STANDING_LABEL1",
	"FACTION_STANDING_LABEL1_FEMALE" }) do
	if _G[label] then ENDS[_G[label]] = true end
end
local function ReputationCard(standing, faction, big)
	return { meta = L["Reputation"], name = standing, sub = L["with %s"]:format(faction),
		look = big and ns.CardLook("levelUp") or nil }
end
local shownFor = {} -- faction -> GetTime of its last card (a friendship's rank and its standing line, one card)
local function Reputation(standing, faction, big)
	if GetTime() - (shownFor[faction] or -math.huge) < 5 then return end
	shownFor[faction] = GetTime()
	ns.Cards.Fire("reputation", ReputationCard(standing, faction, big))
end
local function SystemLine(text)
	text = Plain(text)
	if not (text and STANDING and ns.CardOn("reputation")) then return end
	local standing, faction = text:match(STANDING)
	if standing then Reputation(standing, faction, ENDS[standing]) end
end
-- (Renown: retail's MAJOR_FACTION_RENOWN_LEVEL_CHANGED.)
local function Renown(factionID, level)
	factionID, level = Plain(factionID), Plain(level)
	if not (factionID and level and C_MajorFactions and C_MajorFactions.GetMajorFactionData) then return end
	local ok, data = pcall(C_MajorFactions.GetMajorFactionData, factionID)
	local faction = ok and type(data) == "table" and Plain(data.name)
	if not faction then return end
	local okMax, max = pcall(C_MajorFactions.HasMaximumRenown, factionID)
	Reputation(L["Renown %d"]:format(level), faction, okMax and max == true)
end
-- (A friendship's rank: none of the game's events tells it, so each one's
-- read as its reputation goes up, and kept: a card as it's higher.)
local friendRank, factionID = {}, {}
local function FindFaction(name)
	if factionID[name] or not (C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex) then
		return factionID[name]
	end
	for i = 1, C_Reputation.GetNumFactions() do
		local ok, data = pcall(C_Reputation.GetFactionDataByIndex, i)
		if ok and type(data) == "table" and Plain(data.name) and Plain(data.factionID) then
			factionID[data.name] = data.factionID
		end
	end
	return factionID[name]
end
local function Friendship(id)
	if not (C_GossipInfo and C_GossipInfo.GetFriendshipReputationRanks and C_GossipInfo.GetFriendshipReputation) then
		return nil
	end
	local ok, ranks = pcall(C_GossipInfo.GetFriendshipReputationRanks, id)
	local okRep, rep = pcall(C_GossipInfo.GetFriendshipReputation, id)
	if not (ok and okRep and type(ranks) == "table" and type(rep) == "table") then return nil end
	local level, max, reaction = Plain(ranks.currentLevel), Plain(ranks.maxLevel), Plain(rep.reaction)
	if not (level and max and max > 0 and reaction) then return nil end
	return level, max, reaction
end
local function Gained(text)
	text = Plain(text)
	if not (text and GAINED and ns.CardOn("reputation")) then return end
	local faction = text:match(GAINED)
	local id = faction and FindFaction(faction)
	if not id then return end
	local level, max, reaction = Friendship(id)
	if not level then return end
	local before = friendRank[id]
	friendRank[id] = level
	if before and level > before then Reputation(reaction, faction, level == max) end
end
samples.reputation = function()
	return ReputationCard(FACTION_STANDING_LABEL8 or L["Exalted"], L["Stormwind"], true)
end
ns.CardSequences.reputation = function()
	return { ReputationCard(FACTION_STANDING_LABEL5 or L["Honored"], L["Stormwind"]),
		ReputationCard(FACTION_STANDING_LABEL8 or L["Exalted"], L["Stormwind"], true),
		ReputationCard(L["Renown %d"]:format(12), L["Council of Dornogal"]),
		ReputationCard(FACTION_STANDING_LABEL1 or L["Hated"], L["Bloodsail Buccaneers"], true) }
end

---------------------------------------------------------------------------
-- New mount or pet: its name. (Not the ones the game hands over as you log
-- in.)
-- (A mount a big moment, as the Level up card looks; a pet small, what it
-- is beside it in a bar: CombatVision.lua's Setup.)
local function CollectCard(kind, name)
	if kind == "mount" then
		return { meta = L["New mount"], name = name, sub = "", look = ns.CardLook("levelUp") }
	end
	return { meta = L["New pet"], name = name, sub = "" }
end
local function NewMount(mountID)
	if not (C_MountJournal and C_MountJournal.GetMountInfoByID) then return end
	local ok, name = pcall(C_MountJournal.GetMountInfoByID, mountID)
	name = ok and Plain(name)
	if name then ns.Cards.Fire("collect", CollectCard("mount", name)) end
end
local function NewPet(petID)
	if not (C_PetJournal and C_PetJournal.GetPetInfoByPetID) then return end
	local ok, _, custom, _, _, _, _, _, name = pcall(C_PetJournal.GetPetInfoByPetID, petID)
	name = ok and (Plain(custom) ~= "" and Plain(custom) or Plain(name))
	if name then ns.Cards.Fire("collect", CollectCard("pet", name)) end
end
samples.collect = function() return CollectCard("mount", L["Swift Gray Gryphon"]) end
ns.CardSequences.collect = function()
	return { CollectCard("mount", L["Swift Gray Gryphon"]), CollectCard("pet", L["Mechanical Squirrel"]) }
end

---------------------------------------------------------------------------
-- Profession rank: a profession learned, or its cap raised ("Journeyman").
-- (Classic's caps have names; retail's each expansion's own, so a number.)
local TIERS = { [75] = "Apprentice", [150] = "Journeyman", [225] = "Expert", [300] = "Artisan", [375] = "Master",
	[450] = "Grand Master", [525] = "Illustrious", [600] = "Zen Master" }
local professions -- name -> its cap (nil until first read)
local function ReadProfessions()
	local list = {}
	if GetProfessions and GetProfessionInfo then
		for _, index in ipairs({ GetProfessions() }) do
			local ok, name, _, _, max = pcall(GetProfessionInfo, index)
			if ok and Plain(name) and Plain(max) then list[name] = max end
		end
	elseif GetNumSkillLines and GetSkillLineInfo then
		local under
		for i = 1, GetNumSkillLines() do
			local name, header, _, _, _, _, max = GetSkillLineInfo(i)
			if header then
				under = name == TRADE_SKILLS or name == SECONDARY_SKILLS
			elseif under and Plain(name) and Plain(max) then
				list[name] = max
			end
		end
	end
	return list
end
local function ProfessionCard(name, max, learned)
	local tier = TIERS[max]
	return { meta = L["Profession"], name = name,
		sub = learned and L["Learned"] or (tier and L[tier] or L["Can now reach %d"]:format(max)) }
end
local function SkillsChanged()
	local now = ReadProfessions()
	local before = professions
	professions = now
	if not before or not ns.CardOn("profession") then return end
	for name, max in pairs(now) do
		if not before[name] then
			ns.Cards.Fire("profession", ProfessionCard(name, max, true))
		elseif max > before[name] then
			ns.Cards.Fire("profession", ProfessionCard(name, max))
		end
	end
end
samples.profession = function() return ProfessionCard(L["Tailoring"], 150) end

---------------------------------------------------------------------------
-- Pet ability (Forever): your pet taught one (a demon's grimoire, Beast
-- Training) or, a hunter, one picked up off a tamed beast. Told by the game's
-- chat line, in any language (its own wordings, rule forever.pet.learned-line);
-- the pet's spellbook has the ability only a moment after it.
-- Cost: only a hunter or warlock with the card ticked listens, up to four
-- matches a system line.
if ns.isForever then
	DEFAULTS.cardPetAbilityOn = true -- (off for players from before it: Migrations.lua's petCardOnNewV1)
	DEFAULTS.cardPetAbilityYou = true -- you learn one off a beast (hunters)
	DEFAULTS.cardPetAbilityPet = true -- your pet learns one

	local BOOK_WAIT = 0.2 -- (seconds till the spellbook has it: 0.1 was enough, q0b1a)
	local YOU, PET = {}, {}
	for list, keys in pairs({ [YOU] = { "ERR_LEARN_SPELL_S", "ERR_LEARN_ABILITY_S" },
		[PET] = { "ERR_PET_LEARN_SPELL_S", "ERR_PET_LEARN_ABILITY_S" } }) do
		for _, key in ipairs(keys) do list[#list + 1] = Pattern(_G[key]) end
	end
	local function Match(list, text)
		for _, pattern in ipairs(list) do
			local what = text:match(pattern)
			if what then return what end
		end
	end
	-- "Fire Shield (Rank 1)", or a spell's link: its name, rank and spell ID.
	local function Parts(what)
		local id = tonumber(what:match("|Hspell:(%d+)"))
		what = (what:match("|h%[?(.-)%]?|h") or what):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
		local name, rank = what:match("^(.-)%s*%(([^()]+)%)$")
		return name or what, rank, id
	end
	-- The ability in your pet's spellbook: its icon and rank (nil: not there).
	local function InBook(name, rank)
		local book, bank = C_SpellBook, Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet
		if not (book and book.HasPetSpells and book.GetSpellBookItemInfo and bank) then return nil end
		local found
		for slot = 1, Plain(book.HasPetSpells()) or 0 do
			local info = book.GetSpellBookItemInfo(slot, bank)
			if info and Plain(info.name) == name then
				found = info
				if not rank or Plain(info.subName) == rank then break end
			end
		end
		if found then return Plain(found.iconID), Plain(found.subName) end
		return nil
	end
	-- (The ability's own icon, unless you picked one for the card.)
	local function Card(who, name, rank, icon)
		if rank and rank ~= "" then name = ("%s (%s)"):format(name, rank) end
		return { meta = who, name = name, sub = "",
			look = icon and ns.CardRaw("petAbility", "Icon") == "event"
				and ns.CardLookWith("petAbility", { Icon = icon }) or nil }
	end
	local function YourCard(name, rank, icon) return Card(L["You learned"], name, rank, icon) end
	local function PetCard(name, rank, icon)
		local pet = Plain(UnitName("pet"))
		return Card(pet and L["%s learned"]:format(pet) or L["Your pet learned"], name, rank, icon)
	end
	local function Line(text)
		text = Plain(text)
		if type(text) ~= "string" then return end
		local db = ns.GetDB()
		local what, yours = db.cardPetAbilityPet and Match(PET, text) or nil, false
		if not what and db.cardPetAbilityYou and select(2, UnitClass("player")) == "HUNTER" then
			what, yours = Match(YOU, text), true
		end
		if not what then return end
		local name, rank, id = Parts(what)
		C_Timer.After(BOOK_WAIT, function()
			local icon, bookRank = InBook(name, rank)
			-- (A spell of the hunter's own, from the trainer, comes in the same
			-- words: only one the pet has is off a beast.)
			if yours and not icon then return end
			if not icon and id and C_Spell and C_Spell.GetSpellTexture then icon = Plain((C_Spell.GetSpellTexture(id))) end
			ns.Cards.Fire("petAbility", (yours and YourCard or PetCard)(name, rank or bookRank, icon))
		end)
	end

	local ears, hearing = CreateFrame("Frame"), false
	ears:SetScript("OnEvent", ns.Profiled("Card moments pet ability", function(_, _, text) Line(text) end))
	local Wanted = ns.SettingsGate(function()
		local _, class = UnitClass("player")
		return (class == "HUNTER" or class == "WARLOCK") and Ticked("petAbility")
	end)
	local function Sync()
		if not ns.db then return end
		local want = Wanted() and true or false
		if want == hearing then return end
		hearing = want
		if want then ears:RegisterEvent("CHAT_MSG_SYSTEM") else ears:UnregisterEvent("CHAT_MSG_SYSTEM") end
	end
	ns.Listen("SETTINGS_CHANGED", Sync)
	local start = CreateFrame("Frame")
	start:RegisterEvent("PLAYER_ENTERING_WORLD")
	start:SetScript("OnEvent", Sync)
	-- (For tests: a line as the game says it, and whether it's listening.)
	ns.PetAbilityLine = Line
	function ns.PetAbilityHearing() return hearing end

	local function Icon(id) return C_Spell and C_Spell.GetSpellTexture and Plain((C_Spell.GetSpellTexture(id))) or nil end
	samples.petAbility = function()
		return PetCard(L["Fire Shield"], L["Rank %d"]:format(1), Icon(2947))
	end
	ns.CardSequences.petAbility = function()
		return { samples.petAbility(), YourCard(L["Charge"], L["Rank %d"]:format(1), Icon(7371)) }
	end
end

---------------------------------------------------------------------------
-- Story quest: a campaign, important or legendary quest, or a dungeon, raid
-- or elite one, as you turn it in. (Its title and kind read as its reward
-- window opens: it's gone from the log by the turn-in.)
local TAGS = { [1] = "Elite", [62] = "Raid", [81] = "Dungeon", [83] = "Legendary", [85] = "Heroic", [88] = "Raid",
	[89] = "Raid" }
local reward -- { id, title, kind }
local function QuestKind(id)
	local classes = Enum and Enum.QuestClassification
	if classes and C_QuestInfoSystem and C_QuestInfoSystem.GetQuestClassification then
		local ok, class = pcall(C_QuestInfoSystem.GetQuestClassification, id)
		if ok and class == classes.Campaign then return "Campaign" end
		if ok and class == classes.Legendary then return "Legendary" end
		if ok and class == classes.Important then return "Important" end
	end
	if C_CampaignInfo and C_CampaignInfo.IsCampaignQuest then
		local ok, campaign = pcall(C_CampaignInfo.IsCampaignQuest, id)
		if ok and campaign == true then return "Campaign" end
	end
	local tag
	if C_QuestLog and C_QuestLog.GetQuestTagInfo then
		local ok, info = pcall(C_QuestLog.GetQuestTagInfo, id)
		tag = ok and type(info) == "table" and info.tagID
	elseif GetQuestTagInfo then
		local ok, tagID = pcall(GetQuestTagInfo, id)
		tag = ok and tagID
	end
	return TAGS[Plain(tag) or 0]
end
local function QuestCard(title, kind)
	return { meta = L["Quest complete"], name = title, sub = L[kind] }
end
local function RewardShown()
	local id = GetQuestID and Plain(GetQuestID())
	local title = GetTitleText and Plain(GetTitleText())
	reward = id and title and { id = id, title = title, kind = QuestKind(id) } or nil
end
local function TurnedIn(id)
	local quest = reward
	reward = nil
	if quest and quest.id == Plain(id) and quest.kind then
		ns.Cards.Fire("quest", QuestCard(quest.title, quest.kind))
	end
end
samples.quest = function() return QuestCard(L["The Defias Brotherhood"], "Dungeon") end

---------------------------------------------------------------------------
-- Dungeon cleared: its last boss down (the Journal's last, else LAST_BOSS, or the dungeon finder's reward), with the
-- time since you came in, the bosses and your deaths, and whether it's your first clear or your best time.
-- The run (chardb.dungeonRun) is kept for the character: a death run back, a /reload or a disconnect goes on with it. A
-- new one: another dungeon, a reset, coming back in after it's cleared, or after RUN_AWAY outside. Its fields: key (the
-- instance's map), name, at (time() as you came in), deaths, kills ({ [encounter] = true }), left (time() as you went
-- out), done; again: maybe not a fresh dungeon (some bosses may be down from before); partial: not seen from its start
-- (the game crashed, or Cinematic is new here), so its time, deaths and bosses aren't known.
-- Cost: an event each, nothing between them; the Journal's read at a boss's end only.
local RUN_AWAY = 600
-- The last boss of each old dungeon and raid (one a wing), by instance map and encounter, for where the Journal's empty:
-- Forever (rule forever.encounterjournal.empty). IDs from warcraft.wiki.gg/wiki/DungeonEncounterID, 2026-12-28; none seen in
-- the game yet. Not there: the Stockade (no ID for its old boss) and Forever's nine new dungeons, added as the dev copy
-- logs them (Dev/ClearedCardTest.lua's "cleared" lines).
local LAST_BOSS = {
	[389] = { [433] = true }, -- Ragefire Chasm: Bazzalan
	[36] = { [167] = true }, -- the Deadmines: Edwin VanCleef
	[43] = { [592] = true }, -- Wailing Caverns: Mutanus the Devourer
	[33] = { [471] = true }, -- Shadowfang Keep: Archmage Arugal
	[48] = { [226] = true }, -- Blackfathom Deeps: Aku'mai
	[90] = { [382] = true }, -- Gnomeregan: Mekgineer Thermaplugg
	[47] = { [443] = true }, -- Razorfen Kraul: Charlga Razorflank
	[189] = { [445] = true, [447] = true, [448] = true, [450] = true }, -- Scarlet Monastery: Thalnos, Doan, Herod, Whitemane
	[129] = { [437] = true }, -- Razorfen Downs: Amnennar the Coldbringer
	[70] = { [554] = true }, -- Uldaman: Archaedas
	[209] = { [600] = true }, -- Zul'Farrak: Chief Ukorz Sandscalp
	[349] = { [429] = true }, -- Maraudon: Princess Theradras
	[109] = { [493] = true }, -- the Sunken Temple: Shade of Eranikus
	[230] = { [245] = true }, -- Blackrock Depths: Emperor Dagran Thaurissan
	[229] = { [275] = true, [280] = true }, -- Blackrock Spire: Overlord Wyrmthalak, General Drakkisath
	[429] = { [346] = true, [361] = true, [368] = true }, -- Dire Maul: Alzzin, Prince Tortheldrin, King Gordok
	[289] = { [463] = true }, -- Scholomance: Darkmaster Gandling
	[329] = { [478] = true, [484] = true }, -- Stratholme: Balnazzar, Lord Aurius Rivendare
	[249] = { [1084] = true }, -- Onyxia's Lair
	[409] = { [672] = true }, -- Molten Core: Ragnaros
	[469] = { [617] = true }, -- Blackwing Lair: Nefarian
	[309] = { [793] = true }, -- Zul'Gurub: Hakkar
	[509] = { [723] = true }, -- Ruins of Ahn'Qiraj: Ossirian the Unscarred
	[531] = { [717] = true }, -- Temple of Ahn'Qiraj: C'Thun
	[533] = { [1114] = true }, -- Naxxramas: Kel'Thuzad
}
local BANNER_UP = 0.15 -- (the banner's middle over the screen's, a share of its height: clear of your character)
local spareRun = {} -- (before the character's saved variables are there)
local function RunStore() return ns.chardb or spareRun end
local function RunInside()
	local run = RunStore().dungeonRun
	return run and not run.left and run or nil
end
local function RunEntered(login, reload)
	local store, now = RunStore(), time()
	local run = store.dungeonRun
	local inside, kind = IsInInstance()
	inside, kind = ns.Flag(inside), Plain(kind)
	local name, key
	if inside and kind ~= "none" and kind ~= "pvp" and kind ~= "arena" then
		name = Plain((GetInstanceInfo()))
		key = Plain(select(8, GetInstanceInfo())) or name
	end
	if not key then
		if run and not run.left then run.left = now end
		return
	end
	local again
	if run and run.key == key then
		-- (Still in it: a /reload, or a loading screen between its floors.)
		if reload or not login and not run.left then
			run.left = nil
			return
		end
		if not run.done then
			if run.left and not run.over and now - run.left <= RUN_AWAY then
				run.left = nil
				return
			end
			again = true
		end
	end
	store.dungeonRun = { key = key, name = name, at = now, deaths = 0, kills = {}, again = again,
		partial = (login or reload) and true or nil }
end
-- (The game's "%s has been reset.", heard outside.)
local wasReset = Pattern(INSTANCE_RESET_SUCCESS)
local function RunReset(message)
	local store = RunStore()
	local run = store.dungeonRun
	if not (run and run.left and wasReset) then return end
	message = Plain(message)
	if type(message) == "string" and run.name and message:match(wasReset) == run.name then store.dungeonRun = nil end
end

local function ClearedBanner() return (ns.GetDB() or DEFAULTS).cardSouls_cleared == "souls" end
-- (The banner as the Victory style has it, the name in capitals and higher up; moved by you, where you moved it.)
local highBanner = setmetatable({}, { __index = function(_, key)
	if key == "combatCaps" then return true end
	local value = ns.CardStyleCardLook("victory", "cleared")[key]
	if key == "combatOffsetY" and (tonumber(value) or 0) == 0 then return BANNER_UP end
	return value
end })
-- won: { name, seconds, deaths, down, count, record ("first", "best") }; what isn't known is nil and left out.
local function ClearedCard(won)
	local db = ns.GetDB() or DEFAULTS
	local under = {}
	if won.seconds and db.cardClearedTime then under[1] = Span(won.seconds) end
	local down, count, deaths = won.down, won.count, won.deaths
	if down and down > 0 and db.cardClearedBosses then
		under[#under + 1] = count and down < count and L["%d of %d bosses"]:format(down, count)
			or down == 1 and L["1 boss"] or L["%d bosses"]:format(down)
	end
	if deaths and db.cardClearedDeaths then
		under[#under + 1] = deaths == 0 and L["no deaths"] or deaths == 1 and L["1 death"] or L["%d deaths"]:format(deaths)
	end
	-- (VICTORY ACHIEVED: the banner as it was before 2026-12-28, in the middle and with no line over it. Its players keep it.)
	local words, banner = db.clearedWords, ClearedBanner()
	local over = words ~= "victory" and (won.record == "first" and L["First clear"] or won.record == "best" and L["Best time"])
		or L["Cleared"]
	local card = { meta = over, name = won.name }
	if banner then
		local own = words == "custom" and type(db.clearedText) == "string" and db.clearedText:match("^%s*(.-)%s*$") or ""
		if words == "victory" or own ~= "" then table.insert(under, 1, won.name) end
		if own ~= "" then card.name = own end
	end
	card.sub = table.concat(under, SEPARATOR)
	if not banner then return card end
	if words == "victory" then return ns.SoulsCard("cleared", card, "VICTORY ACHIEVED") end
	card.look = highBanner
	return card
end
ns.ClearedCard = ClearedCard -- (for tests)

-- The run's end: what its card says, and the character's records (chardb.dungeonsCleared, a map each; dungeonTimes, a map
-- and difficulty each: only a clear of every boss, seen from its start). boss: its last boss from LAST_BOSS (a wing's
-- records are its own). How many bosses there are isn't known then: a time counts against one with no more bosses down.
-- finder: the dungeon finder said it's done (its bosses can be fewer than the Journal's: a wing).
local function RunWon(run, place, count, finder, boss)
	local store = RunStore()
	local fresh = not run.done -- (not a second wing in one go: its time isn't that wing's)
	run.done = true
	local down = 0
	for _ in pairs(run.kills) do down = down + 1 end
	if count and down > count then down = count end
	local whole = count and count > 0 and down == count and not run.partial
	local won = { name = place, count = not finder and count or nil }
	if not run.partial then
		won.seconds, won.deaths = time() - run.at, run.deaths
		-- (Fewer than all of them, some maybe down before this run: a raid's on another evening. Not said.)
		local raid = select(2, IsInInstance()) == "raid"
		if finder or whole or not (run.again or raid) then won.down = down end
	end
	store.dungeonsCleared, store.dungeonTimes = store.dungeonsCleared or {}, store.dungeonTimes or {}
	local id = boss and ("%s/%s"):format(run.key, boss) or run.key
	if not store.dungeonsCleared[id] then won.record = "first" end
	store.dungeonsCleared[id] = true
	local key = ("%s:%s"):format(id, tostring(Plain(select(3, GetInstanceInfo())) or 0))
	if boss then
		if not (fresh and won.down) then return won end
		local best = store.dungeonTimes[key]
		if not best or down > best.down or down == best.down and won.seconds < best.seconds then
			store.dungeonTimes[key] = { seconds = won.seconds, down = down }
		end
		if best and not won.record and down >= best.down and won.seconds < best.seconds then won.record = "best" end
	elseif whole then
		local best = store.dungeonTimes[key]
		if not best or won.seconds < best then
			store.dungeonTimes[key] = won.seconds
			if best and not won.record then won.record = "best" end
		end
	end
	return won
end

-- Boss defeated: a dungeon or raid boss (its encounter won), or a world boss
-- you fought (Rare felled's watch): VICTORY ACHIEVED in the top bar, its
-- name under it.
local function BossDownCard(name, great)
	local words, named = ns.SoulsWords("bossDown", name, great)
	return { name = words, sub = not named and name or "" }
end
local function BossDown(name, great)
	if ns.CardOn("bossDown") then ns.Cards.Fire("bossDown", BossDownCard(name, great)) end
end
samples.bossDown = function() return BossDownCard(L["Edwin VanCleef"]) end

local function EncounterEnd(encounterID, encounterName, success)
	encounterID, success = Plain(encounterID), Plain(success)
	if not (encounterID and success == 1) then return end
	-- (Its name from the Journal where the event's is secret.)
	local name = Plain(encounterName)
	if not name and EJ_GetEncounterInfo then name = Plain((EJ_GetEncounterInfo(encounterID))) end
	local run = RunInside()
	local again = run and run.kills[encounterID]
	if run then run.kills[encounterID] = true end
	-- (The last boss, the Journal's: the run's card too.)
	local place, bosses, listed
	if run and not again and ns.EncounterIndex and ns.CardOn("cleared") then
		local index, count = ns.EncounterIndex(encounterID)
		if index and index == count and not run.done then
			place, bosses = Plain((GetInstanceInfo())), count
		elseif (count or 0) == 0 and LAST_BOSS[run.key] and LAST_BOSS[run.key][encounterID] then
			place, listed = Plain((GetInstanceInfo())), encounterID
		end
		if place == "" then place = nil end
	end
	-- (The run's as the big banner: it's the win's one card, the last boss's
	-- small one left out.)
	local alone = place and ClearedBanner()
	if not alone then BossDown(name, select(2, IsInInstance()) == "raid") end
	if not place then return end
	local card = ClearedCard(RunWon(run, place, bosses, nil, listed))
	-- (The kill's own moment first, if it shows.)
	card.delay = not alone and ns.CardOn("bossDown") and 6 or 3
	ns.Cards.Fire("cleared", card)
end
-- The dungeon finder's reward: a dungeon the Journal doesn't know, or whose last boss isn't its last there. A moment
-- on, so its last boss's own end is counted first (and, known as the last, has had the card).
local function FinderDone()
	if not ns.CardOn("cleared") then return end
	C_Timer.After(1, function()
		local run = RunInside()
		if not run or run.done or select(2, IsInInstance()) ~= "party" then return end
		local place = Plain((GetInstanceInfo()))
		if not place or place == "" then return end
		local _, count
		if ns.EncounterIndex then _, count = ns.EncounterIndex() end
		local card = ClearedCard(RunWon(run, place, count, true))
		card.delay = ns.CardOn("bossDown") and 6 or 3
		ns.Cards.Fire("cleared", card)
	end)
end
samples.cleared = function()
	return ClearedCard({ name = L["The Deadmines"], seconds = 34 * 60, deaths = 1, down = 5, count = 5, record = "first" })
end

---------------------------------------------------------------------------
-- Rare spotted: a rare's name as you first target it, point at it or (out
-- of fights: nameplates in fights are the game's) its plate shows. Once
-- each a session.
local raresSeen = {}
-- (Its portrait as its icon, from whichever unit it still is as the card
-- shows: target, mouseover, focus, or (out of fights) its nameplate. Gone:
-- the look's icon. key: its GUID, else its name.)
local function SameUnit(unit, key)
	if not ns.Flag(UnitExists(unit)) then return false end
	return Plain(UnitGUID(unit)) == key or Plain(UnitName(unit)) == key
end
local function Portrait(key)
	return function(texture)
		local units = { "target", "mouseover", "focus" }
		if not Fight() then
			for i = 1, 40 do units[#units + 1] = "nameplate" .. i end
		end
		for _, unit in ipairs(units) do
			if SameUnit(unit, key) then return pcall(SetPortraitTexture, texture, unit) end
		end
		return false
	end
end
local function RareCard(name, elite, key)
	return { meta = elite and L["Rare elite"] or L["Rare"], name = name, sub = "", portrait = key and Portrait(key) }
end
-- (Its icon a click to target it, out of fights: CombatVision.lua.)
local function Clickable(card, name)
	card.clickMacro = "/targetexact " .. name
	card.clickTip = L["Click to target %s"]:format(name)
	return card
end
-- (A rare RareScanner showed its own button for: our card stays quiet for
-- it, by name, as it may come with another GUID or none.)
local rareScannerHad = {}
local function SpotNow(name, key, elite)
	if raresSeen[key] or raresSeen[name] or rareScannerHad[name] then return end
	raresSeen[key], raresSeen[name] = true, true
	ns.Cards.Fire("rare", Clickable(RareCard(name, elite, key), name))
end
-- (byPlate: a plate's coming, out of a fight only (Fight). Rare or not
-- first: it turns away nearly every unit, and the fight, exists, player and
-- dead reads came before it for each plate turning in a city, /perf
-- 2026-12-06. ns.perfOld.plateReads: in the old order.)
local function Spot(unit, byPlate)
	if not ns.CardOn("rare") then return end
	if issecretvalue and issecretvalue(unit) then return ns.NoteSecretSkip("Rare spotted card plate added") end
	local old = ns.perfOld and ns.perfOld.plateReads
	if old and byPlate and Fight() then return end
	if old and not ns.Flag(UnitExists(unit)) then return end
	if old and (ns.Flag(UnitIsPlayer(unit)) or ns.Flag(UnitIsDead(unit))) then return end
	local class = Plain(UnitClassification(unit))
	if class ~= "rare" and class ~= "rareelite" then return end
	if not old then
		if byPlate and Fight() then return end
		if not ns.Flag(UnitExists(unit)) then return end
		if ns.Flag(UnitIsPlayer(unit)) or ns.Flag(UnitIsDead(unit)) then return end
	end
	local name = Plain(UnitName(unit))
	local key = Plain(UnitGUID(unit)) or name
	if not (name and key) or raresSeen[key] or raresSeen[name] then return end
	-- (RareScanner's button wanted, which hears the same unit events: a
	-- moment for it to say it has this one.)
	if ns.RareScannerPick() == "theirs" and ns.AddOnLoaded("RareScanner") then
		C_Timer.After(0.3, function() SpotNow(name, key, class == "rareelite") end)
		return
	end
	SpotNow(name, key, class == "rareelite")
end

-- RareScanner found a rare and is showing its button (Support/RareScanner.lua):
-- "theirs" notes it so ours stays quiet; "ours" fires Rare spotted's card in
-- its place. True if our card shows (or waits to): its button can go. guid:
-- the rare's, if known; displayID: its model, for the portrait when no unit
-- of it is about.
function ns.RareScannerFound(name, guid, displayID)
	name = Plain(name)
	if not name then return false end
	if ns.RareScannerPick() == "theirs" then
		rareScannerHad[name] = true
		return false
	end
	if not ns.CardOn("rare") then return false end
	guid = Plain(guid)
	if raresSeen[name] or (guid and raresSeen[guid]) then
		-- (Ours already showed for it: theirs would be a second one.)
		return true
	end
	-- (Rare elite if a unit of it says so; its portrait from that unit, else
	-- its model.)
	local key = guid or name
	local elite = false
	for _, unit in ipairs({ "target", "mouseover", "focus" }) do
		if SameUnit(unit, key) or SameUnit(unit, name) then
			elite = Plain(UnitClassification(unit)) == "rareelite"
			key = Plain(UnitGUID(unit)) or key
			break
		end
	end
	local card = Clickable(RareCard(name, elite, key), name)
	local fromUnit = card.portrait
	card.portrait = function(texture)
		if fromUnit and fromUnit(texture) then return true end
		local fromModel = _G.SetPortraitTextureFromCreatureDisplayID
		if displayID and fromModel then
			return (pcall(fromModel, texture, displayID))
		end
		return false
	end
	if not ns.Cards.Fire("rare", card) then return false end
	raresSeen[name] = true
	if guid then raresSeen[guid] = true end
	return true
end
-- (Made up: your target's portrait if you have one, so the Test shows it.)
samples.rare = function()
	local key = ns.Flag(UnitExists("target")) and (Plain(UnitGUID("target")) or Plain(UnitName("target")))
	return RareCard(L["Mor'Ladim"], true, key or nil)
end

---------------------------------------------------------------------------
-- Rare felled: a rare you targeted alive dying while still your target, not
-- tapped by others: ENEMY FELLED, its name under it. A world boss the same
-- way: Boss defeated's. (Your target only: other units' are secret in fights
-- on retail.)
local watched -- { name, class, key } of your live rare target
local felledDone = {}
local function FelledCard(name)
	local words, named = ns.SoulsWords("felled", name)
	return { name = words, sub = not named and name or "" }
end
local function Watch()
	watched = nil
	if not ns.Flag(UnitExists("target")) or ns.Flag(UnitIsPlayer("target")) or ns.Flag(UnitIsDead("target")) then
		return
	end
	local class = Plain(UnitClassification("target"))
	if class ~= "rare" and class ~= "rareelite" and class ~= "worldboss" then return end
	watched = { name = Plain(UnitName("target")), class = class, key = Plain(UnitGUID("target")) }
end
local function TargetDied()
	if not (watched and ns.Flag(UnitIsDead("target"))) then return end
	local was = watched
	watched = nil
	if UnitIsTapDenied and ns.Flag(UnitIsTapDenied("target")) then return end
	if was.key then
		if felledDone[was.key] then return end
		felledDone[was.key] = true
	end
	if was.class == "worldboss" then
		BossDown(was.name, true)
	elseif ns.CardOn("felled") then
		ns.Cards.Fire("felled", FelledCard(was.name))
	end
end
samples.felled = function() return FelledCard(L["Mor'Ladim"]) end

---------------------------------------------------------------------------
-- Revived: back from death (resurrected, or your spirit back in your body):
-- VITALITY RESTORED, as YOU DIED's other side.
local dead = false
local function ReviveCard() return { name = (ns.SoulsWords("revived")) } end
local function AliveCheck()
	local now = ns.Flag(UnitIsDeadOrGhost("player")) and true or false
	if dead and not now and ns.CardOn("revived") then
		local card = ReviveCard()
		card.delay = 1
		ns.Cards.Fire("revived", card)
	end
	dead = now
end
samples.revived = function() return ReviveCard() end

---------------------------------------------------------------------------
-- Battleground: its name as the gates open (in the lower third, its
-- style's), then Victory or Defeat (arenas too).
local match = { started = false, ended = false }
-- (The result in the top bar's middle: the game's scoreboard takes the
-- middle of the screen as a match ends.)
-- (With no letterbox up: its words alone at the same spot, the lower third till 2026-12-27; a
-- player from before 2026-12-16 keeps the bar of its own, ns.db.cardResultOwnBar, Migrations.lua's
-- cardOwnBarKeptV1.)
local RESULT_LOOK = { Place = "top", Align = "center", BarScale = 0.62, BarFallback = "words" }
local RESULT_LOOK_BAR = { Place = "top", Align = "center", BarScale = 0.62, BarFallback = "bar" }
local function BattleCard(moment, name)
	if moment == "start" then return { meta = L["Battleground"], name = name, sub = L["The battle begins"] } end
	local card = { meta = name, name = moment == "won" and L["Victory"] or L["Defeat"], sub = name,
		look = ns.CardLookWith("battleground", ns.db and ns.db.cardResultOwnBar and RESULT_LOOK_BAR or RESULT_LOOK) }
	if moment == "won" then return ns.SoulsCard("battleground", card, "VICTORY ACHIEVED") end
	return ns.SoulsCard("battleground", card, "DEFEATED", true)
end
local function PvPName()
	local inInstance, kind = IsInInstance()
	if not (ns.Flag(inInstance) and (kind == "pvp" or kind == "arena")) then return nil end
	return Plain((GetInstanceInfo()))
end
local function MatchStarts()
	local name = PvPName()
	if not name or match.started then return end
	match.started = true
	ns.Cards.Fire("battleground", BattleCard("start", name))
end
local function MatchEnds()
	local name = PvPName()
	if not name or match.ended or not GetBattlefieldWinner then return end
	local winner = Plain(GetBattlefieldWinner())
	if not winner then return end
	match.ended = true
	local mine = GetBattlefieldArenaFaction and Plain(GetBattlefieldArenaFaction())
	if mine == nil then mine = UnitFactionGroup("player") == "Alliance" and 1 or 0 end
	if winner ~= 0 and winner ~= 1 then return end -- (a draw)
	ns.Cards.Fire("battleground", BattleCard(winner == mine and "won" or "lost", name))
end
samples.battleground = function() return BattleCard("won", L["Warsong Gulch"]) end
ns.CardSequences.battleground = function()
	return { BattleCard("start", L["Warsong Gulch"]), BattleCard("won", L["Warsong Gulch"]),
		BattleCard("lost", L["Warsong Gulch"]) }
end

---------------------------------------------------------------------------
-- Kill streak: other players you kill without dying, at 2, 3, 5 and every
-- 5 after: your killing blows where the combat log is ours, and the
-- game's honorable kills it doesn't tell of.
local streak, logKillAt = 0, -math.huge
local function StreakCard(count, victim)
	local card = { meta = L["Kill streak"], name = L["%d in a row"]:format(count), sub = victim or "" }
	if (ns.GetDB() or DEFAULTS).cardSouls_streak == "souls" then
		card.sub = victim and card.name .. SEPARATOR .. victim or card.name
	end
	return ns.SoulsCard("streak", card, "PREY SLAUGHTERED")
end
local function Killed(victim)
	streak = streak + 1
	if streak == 2 or streak == 3 or streak % 5 == 0 then
		ns.Cards.Fire("streak", StreakCard(streak, victim))
	end
end
samples.streak = function() return StreakCard(3, "Unholy") end

---------------------------------------------------------------------------
local watcher = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA",
	"UI_INFO_MESSAGE", "CHAT_MSG_SYSTEM", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "PLAYER_UPDATE_RESTING",
	"ACHIEVEMENT_EARNED", "NEW_MOUNT_ADDED", "NEW_PET_ADDED", "SKILL_LINES_CHANGED", "QUEST_COMPLETE",
	"QUEST_TURNED_IN", "ENCOUNTER_END", "LFG_COMPLETION_REWARD", "PLAYER_LOGOUT", "GROUP_LEFT", "PLAYER_DEAD",
	"START_TIMER", "PVP_MATCH_ACTIVE", "UPDATE_BATTLEFIELD_STATUS", "PVP_MATCH_COMPLETE",
	"PLAYER_PVP_KILLS_CHANGED", "CHAT_MSG_COMBAT_FACTION_CHANGE", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED",
	"PLAYER_ALIVE", "PLAYER_UNGHOST", "CRITERIA_EARNED" }) do
	pcall(watcher.RegisterEvent, watcher, event) -- (each client that has it)
end
-- The busy ones only while their card is ticked (Ticked, above; kept answers
-- worked out again as the settings change): the combat log for Kill streak,
-- the mouse, plates and target for Rare spotted, your target's health for
-- Rare felled (and a world boss's Boss defeated). Off, about 33 a second in a
-- city and every combat log line ran here for nothing (the user, 2026-12-03,
-- Tools/inert-plan.md).
local StreakWanted = ns.SettingsGate(function() return Ticked("streak") end)
local RareWanted = ns.SettingsGate(function() return Ticked("rare") end)
local WatchWanted = ns.SettingsGate(function() return Ticked("felled") or Ticked("bossDown") end)
local listening = {}
local function ListenIf(on, event, unit)
	on = on and true or false
	if (listening[event] or false) == on then return end
	listening[event] = on
	if not on then
		pcall(watcher.UnregisterEvent, watcher, event)
	elseif unit then
		pcall(watcher.RegisterUnitEvent, watcher, event, unit)
	else
		pcall(watcher.RegisterEvent, watcher, event)
	end
end
local function SyncCardEvents()
	-- (Not before the settings load: a kept "no" would stay till the next
	-- change. Again at PLAYER_ENTERING_WORLD.)
	if not ns.db then return end
	local rare, watch = RareWanted(), WatchWanted()
	-- (Not on clients with secret values: there addons may not register the
	-- combat log, and asking is a forbidden action. PvP kills come from
	-- PLAYER_PVP_KILLS_CHANGED there.)
	if not issecretvalue then ListenIf(StreakWanted(), "COMBAT_LOG_EVENT_UNFILTERED") end
	ListenIf(rare, "UPDATE_MOUSEOVER_UNIT")
	ListenIf(rare, "NAME_PLATE_UNIT_ADDED")
	ListenIf(rare or watch, "PLAYER_TARGET_CHANGED")
	-- (Your rare target dying: Rare felled.)
	ListenIf(watch, "UNIT_HEALTH", "target")
	ListenIf(watch, "UNIT_FLAGS", "target")
	if not watch then watched = nil end
end
SyncCardEvents()
ns.Listen("SETTINGS_CHANGED", SyncCardEvents)
-- (For tests: whether an event is listened to now.)
function ns.CardMomentsListening(event) return listening[event] or false end
local loginAt = 0
-- (Timed: 2026-11-28 profiler audit, untimed hot code.)
watcher:SetScript("OnEvent", ns.Profiled("Card moments events", function(_, event, ...)
	if not ns.db then return end
	if event == "PLAYER_ENTERING_WORLD" then
		SyncCardEvents() -- (the settings loaded by now)
		local login, reload = ...
		if login or reload then
			loginAt, calmAfter = GetTime(), GetTime() + 15
			resting = ns.Flag(IsResting())
			professions = ReadProfessions()
			dead = ns.Flag(UnitIsDeadOrGhost("player")) and true or false
		end
		RunEntered(login, reload)
		match = { started = false, ended = false }
		C_Timer.After(1, ZoneEntered)
	elseif event == "PLAYER_LEVEL_UP" then
		local level = Plain(...)
		if level then
			local took = levelAt and GetTime() - levelAt
			levelAt = GetTime()
			if ns.CardOn("levelUp") then ns.Cards.Fire("levelUp", LevelCard(level, took)) end
		end
	elseif event == "ZONE_CHANGED_NEW_AREA" then
		C_Timer.After(0.5, ZoneEntered)
		-- (After the Zone card: how much of it you've explored. Not flying over.)
		C_Timer.After(2, function()
			if not ns.Flag(ns.OnTaxi()) then progress.ZoneEntered(Zone()) end
		end)
	elseif event == "CRITERIA_EARNED" then
		local id, description = ...
		ns.Log("card", ("CRITERIA_EARNED %s %s"):format(tostring(Plain(id)), tostring(Plain(description))))
		progress.StepDone(id, Plain(description))
	elseif event == "UI_INFO_MESSAGE" then
		local first, second = ...
		InfoLine(type(first) == "number" and second or first)
		if type(first) == "number" then QuestLine(second, MessageKind(first)) end
	elseif event == "CHAT_MSG_SYSTEM" then
		InfoLine(...)
		SystemLine(...)
		RunReset(...)
	elseif event == "CHAT_MSG_COMBAT_FACTION_CHANGE" then
		Gained(...)
	elseif event == "MAJOR_FACTION_RENOWN_LEVEL_CHANGED" then
		if ns.CardOn("reputation") then Renown(...) end
	elseif event == "PLAYER_CONTROL_LOST" then
		-- (The departure card goes by the flight camera's takeoff: ns.OnTakeoff.)
		-- (Leatrix Plus's flight bar, hidden at once; again a second on, for a
		-- flight that starts it late.)
		local leatrix = ns.RefreshLeatrixBar and ns.AddonUp("Leatrix_Plus")
		if leatrix then ns.RefreshLeatrixBar() end
		C_Timer.After(1, function()
			onTaxi = ns.Flag(UnitOnTaxi("player")) and true or false
			if onTaxi and leatrix then ns.RefreshLeatrixBar() end
		end)
	elseif event == "PLAYER_CONTROL_GAINED" then
		if onTaxi then
			onTaxi = false
			if ns.CardOn("arrival") then C_Timer.After(0.5, Landed) else destination = nil end
		end
	elseif event == "PLAYER_UPDATE_RESTING" then
		if ns.CardOn("rested") then RestChanged() else resting = ns.Flag(IsResting()) end
	elseif event == "ACHIEVEMENT_EARNED" then
		local id, already = ...
		if ns.CardOn("achievement") and Plain(id) and not already then
			local card = AchievementCard(id)
			if card then ns.Cards.Fire("achievement", card) end
		end
	elseif event == "NEW_MOUNT_ADDED" or event == "NEW_PET_ADDED" then
		if GetTime() - loginAt < 30 or not ns.CardOn("collect") then return end
		if event == "NEW_MOUNT_ADDED" then NewMount(...) else NewPet(...) end
	elseif event == "SKILL_LINES_CHANGED" then
		SkillsChanged()
	elseif event == "QUEST_COMPLETE" then
		RewardShown()
	elseif event == "QUEST_TURNED_IN" then
		if ns.CardOn("quest") then TurnedIn(...) else reward = nil end
	elseif event == "ENCOUNTER_END" then
		local encounterID, encounterName, _, _, success = ...
		EncounterEnd(encounterID, encounterName, success)
	elseif event == "LFG_COMPLETION_REWARD" then
		FinderDone()
	elseif event == "PLAYER_LOGOUT" then
		local run = RunInside()
		if run then run.left = time() end
	elseif event == "GROUP_LEFT" then
		-- (The dungeon with that group's over for you, unless you're still in it: then as you go out.)
		local run = RunStore().dungeonRun
		if run then run.over = true end
	elseif event == "PLAYER_DEAD" then
		local run = RunInside()
		if run and not run.done then run.deaths = run.deaths + 1 end
		streak = 0
		dead = true
	elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
		C_Timer.After(0, AliveCheck)
	elseif event == "UNIT_HEALTH" or event == "UNIT_FLAGS" then
		TargetDied()
	elseif event == "PLAYER_TARGET_CHANGED" then
		Spot("target")
		if WatchWanted() then Watch() end
	elseif event == "UPDATE_MOUSEOVER_UNIT" then
		Spot("mouseover")
	elseif event == "NAME_PLATE_UNIT_ADDED" then
		Spot((...), true)
	elseif event == "START_TIMER" then
		local kind, remaining = ...
		local pvp = Enum and Enum.StartTimerType and Enum.StartTimerType.PvPBeginTimer or 0
		if ns.CardOn("battleground") and kind == pvp and Plain(remaining) then
			C_Timer.After(remaining, MatchStarts)
		end
	elseif event == "PVP_MATCH_ACTIVE" then
		if ns.CardOn("battleground") then MatchStarts() end
	elseif event == "UPDATE_BATTLEFIELD_STATUS" or event == "PVP_MATCH_COMPLETE" then
		if ns.CardOn("battleground") then MatchEnds() end
	elseif event == "PLAYER_PVP_KILLS_CHANGED" then
		-- (Not one the combat log just told of.)
		if ns.CardOn("streak") then
			C_Timer.After(0.3, function()
				if GetTime() - logKillAt > 1 then Killed() end
			end)
		end
	elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
		if not (ns.CardOn("streak") and CombatLogGetCurrentEventInfo) then return end
		local _, sub, _, source, _, _, _, dest, victim = CombatLogGetCurrentEventInfo()
		-- (A secret field is left out, said once: == and :find on one error, in a handler that runs
		-- for every combat log event. Plain: one issecretvalue call per event, three on a kill.)
		if issecretvalue and issecretvalue(sub) then return ns.NoteSecretSkip("Kill streak combat log") end
		if sub == "PARTY_KILL" then
			if issecretvalue and (issecretvalue(source) or issecretvalue(dest)) then
				return ns.NoteSecretSkip("Kill streak combat log")
			end
			if source == UnitGUID("player") and type(dest) == "string" and dest:find("^Player%-") then
				logKillAt = GetTime()
				Killed(Plain(victim) and Plain(victim):match("^[^%-]+"))
			end
		end
	end
end))
end) -- (ns.Module "visions")
