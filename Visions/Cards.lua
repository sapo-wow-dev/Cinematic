-- Cards: every moment that puts words on your screen, one kind of card on
-- one page (Battle Vision's and Story Vision's moments before). Each moment
-- is an event (CARD_EVENTS). The code that hears it (CombatVision.lua's
-- fights and bosses, ZoneCard.lua, Recap.lua, Tint.lua's time of day and
-- death, Chat.lua's attacks) calls ns.Cards.Fire(id, card), and this file
-- does the rest: the page's switch and the event's own tick, its Show in row
-- (GridRows.lua's, "card:<id>"), its look, and one card at a time on the
-- screen (a more important one cuts in, a less important one waits), drawn
-- by CombatVision.lua (ns.PlayCard).
--
-- The look: each event's own settings where it has them (card<Field>_<id>;
-- "default": its parent's, else the style it starts from's), over the style
-- it starts from: your changes to it (cardLook<Field>_<style>; "default":
-- as it comes), over its ready-made look (STYLES), over the base look
-- (card<Field>: not on the page, kept at its defaults). Setting by setting:
-- an event can have its own color and still follow its style's font. (The
-- CardsPage.lua pages edit them.)

local _, ns = ...
local CreateFrame, _, C_Timer = ns.TimedFile("Visions/Cards.lua")
ns.Module("visions", function() -- (the rest of this file: only with Visions loaded, Modules.lua)
local L = ns.L
local DEFAULTS = ns.DEFAULTS

DEFAULTS.cards = true      -- the page's switch
-- (The Death and Duel rows on to start with since 2026-12-10, with every card
-- row: Migrations.lua's cardsOnNewV1.)
DEFAULTS.cardDeathOn = true -- the Death row: YOU DIED as the death camera starts
DEFAULTS.timeOfDayChange = true -- the Time of day row: its name and sound as it changes
DEFAULTS.cardDuelOn = true -- the Duel row: your own duels
-- Its moments, each a tick on its Settings tab (Effects.lua hears them), and
-- its words.
DEFAULTS.cardDuelAsk = true    -- you challenge someone
DEFAULTS.cardDuelAsked = true  -- someone challenges you
DEFAULTS.cardDuelStart = true  -- it starts
DEFAULTS.cardDuelResult = true -- you win or lose
DEFAULTS.duelTextStart = "Duel"
DEFAULTS.duelTextWon = "Victory"
DEFAULTS.duelTextLost = "Defeat"
-- Souls banners (a souls-like's VICTORY ACHIEVED, as Death's YOU DIED): the
-- words Boss defeated, Rare felled and Revived show (SOULS_WORDS' or
-- "custom": <id>Text), and whether Duel, Battleground, Dungeon cleared and
-- Kill streak's wins and losses show as one ("souls") or as they were.
DEFAULTS.bossDownWords = "victory"
DEFAULTS.bossDownText = ""
DEFAULTS.felledWords = "felled"
DEFAULTS.felledText = ""
DEFAULTS.revivedWords = "restored"
DEFAULTS.revivedText = ""
for _, id in ipairs({ "duel", "battleground", "cleared", "streak" }) do DEFAULTS["cardSouls_" .. id] = "usual" end
DEFAULTS.cardSouls_cleared = "souls" -- (the run's end: the one big banner, its bosses' small in the top bar)
-- (Its big words: "name" the dungeon's, "victory" VICTORY ACHIEVED as before 2026-12-28, "custom" clearedText; and what
-- the line under them says. A player from before keeps theirs: Migrations.lua's clearedWordsKeptV1.)
DEFAULTS.clearedWords = "name"
DEFAULTS.clearedText = ""
DEFAULTS.cardClearedTime = true
DEFAULTS.cardClearedBosses = true
DEFAULTS.cardClearedDeaths = true

local BOOK = "Interface\\Icons\\INV_Misc_Book_09"
local MAP = "Interface\\Icons\\INV_Misc_Map_01"
local ROW = "card:" -- (each event's Show in row: ROW .. id)
local WAIT_MAX = 6  -- seconds a card waits behind a more important one before it's dropped
local NOW_MAX = 2   -- ...a now card (Error messages), at most: the game's own red line's time
local CALM_AFTER = 5 -- seconds out of a fight before the cards held through it show (back in it: longer)
local HELD_MAX = 300 -- a card held through a fight longer than this is dropped

-- The events, in the page's order: name, its row's tick (on: a setting of
-- its own, kept from before the page), priority (a higher one cuts in, the
-- same replaces, a lower one waits), its icon, the one it follows for its
-- look (parent) and the one it needs on to show at all (needs). has = false:
-- the client can't tell (no row). inFight: what it does in a fight to start
-- with ("show", "wait" till after it, "skip"; cardFight_<id>), none: always
-- shows (it's about the fight). (CardMoments.lua hears the ones from Level up
-- on.)
local EVENTS = {
	{ id = "combatIn", name = "Entering combat", on = "combatOnEnter", priority = 50,
		icon = "Interface\\Icons\\Ability_DualWield", fight = true },
	-- (In place of Entering combat's card when the fight's against players:
	-- CombatVision.lua. Its look is Entering combat's until it has its own.
	-- In its place: Entering combat unticked, none plays, release review
	-- 2026-11-23, fix card 2026-11-23-pvp-card-needs-combat.md.)
	{ id = "combatPvp", name = "Entering a PvP fight", on = "cardCombatPvpOn", priority = 50,
		icon = "Interface\\Icons\\Ability_Warrior_OffensiveStance", parent = "combatIn", needs = "combatIn", fight = true },
	{ id = "combatOut", name = "Leaving combat", on = "combatOnLeave", priority = 50, icon = 132320, fight = true },
	-- (The game's red error line, "Ability is not ready yet.", in its place:
	-- CardMoments.lua. Letterbox only; the newest replaces the last, and one
	-- that can't show now leaves the game's line, never waits.)
	-- (now: shown now or never, never queued: a "not ready" shown seconds late,
	-- behind a card that cut in or another addon's wait, said a ready spell
	-- wasn't, the user 2026-12-08.)
	{ id = "error", name = "Error messages", on = "cardErrorOn", priority = 15,
		icon = "Interface\\Icons\\INV_Misc_QuestionMark", inFight = "show", now = true },
	{ id = "boss", name = "Boss", on = "cardBossOn", priority = 80,
		icon = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull", fight = true },
	-- (Over Dungeon cleared's: the kill's own banner first, the run's after.)
	{ id = "bossDown", name = "Boss defeated", on = "cardBossDownOn", priority = 85,
		icon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01", inFight = "wait" },
	{ id = "cleared", name = "Dungeon cleared", on = "cardClearedOn", priority = 75,
		icon = "Interface\\Icons\\Achievement_Dungeon_ClassicDungeonMaster",
		has = EJ_GetInstanceForMap ~= nil, inFight = "wait" },
	{ id = "zone", name = "Zone", on = "storyZoneCard", priority = 40, icon = MAP, inFight = "skip" },
	{ id = "subzone", name = "Subzone", on = "storyZoneSubzones", priority = 40, icon = MAP, parent = "zone",
		needs = "zone", inFight = "skip" },
	-- (A notch over Zone's: it cuts in on the card it'd come with.)
	{ id = "discover", name = "New place discovered", on = "cardDiscoverOn", priority = 45,
		icon = "Interface\\Icons\\INV_Misc_Spyglass_03", parent = "zone", inFight = "show" },
	-- (Discovered's card for a whole zone new to you, Westfall, Duskwood: big,
	-- in its own look. Subzones, dungeons and raids stay Discovered's.)
	{ id = "newZone", name = "New zone discovered", on = "cardNewZoneOn", priority = 45,
		icon = "Interface\\Icons\\INV_Misc_Map02", parent = "discover", needs = "discover", inFight = "show" },
	-- (Over Zone's and Subzone's: a city hop crosses subzones as it takes off,
	-- their cards would keep it waiting till it's dropped.)
	{ id = "departure", name = "Flight departure", on = "cardDepartureOn", priority = 42,
		icon = "Interface\\Icons\\Ability_Mount_Gryphon_01", parent = "zone", inFight = "show" },
	{ id = "arrival", name = "Flight arrival", on = "cardArrivalOn", priority = 30,
		icon = "Interface\\Icons\\Ability_Mount_Gryphon_01", parent = "zone", inFight = "show" },
	-- (Boats and zeppelins, told by your place moving: BoatRide.lua.)
	{ id = "boatDock", name = "Boat dock", on = "cardBoatDockOn", priority = 28,
		icon = "Interface\\Icons\\INV_Misc_Spyglass_02", parent = "zone", has = ns.isForever, inFight = "show" },
	{ id = "boatDeparture", name = "Boat departure", on = "cardBoatDepartureOn", priority = 42,
		icon = "Interface\\Icons\\INV_Misc_Spyglass_02", parent = "zone", has = ns.isForever, inFight = "show" },
	{ id = "boatArrival", name = "Boat arrival", on = "cardBoatArrivalOn", priority = 30,
		icon = "Interface\\Icons\\INV_Misc_Spyglass_02", parent = "zone", has = ns.isForever, inFight = "show" },
	{ id = "rested", name = "Rested", on = "cardRestedOn", priority = 25,
		icon = "Interface\\Icons\\Spell_Nature_Sleep", inFight = "show" },
	-- (Not a card that comes and goes: a line in the top bar while you lie in a
	-- Cozy Sleeping Bag, its Well-Rested stacks and their time: SleepingBag.lua.)
	{ id = "sleepBag", name = "Sleeping bag", on = "cardSleepBagOn", priority = 25,
		icon = "Interface\\Icons\\INV_Misc_Bag_EnchantedRunecloth", has = not ns.isRetail },
	{ id = "login", name = "Last time", on = "storyRecap", priority = 35, icon = BOOK, inFight = "show" },
	{ id = "time", name = "Time of day", on = "timeOfDayChange", priority = 20,
		icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", inFight = "wait" },
	{ id = "levelUp", name = "Level up", on = "cardLevelUpOn", priority = 70,
		icon = "Interface\\Icons\\Spell_Holy_SurgeOfLight", inFight = "wait" },
	{ id = "achievement", name = "Achievement", on = "cardAchievementOn", priority = 65,
		icon = "Interface\\Icons\\Achievement_General", has = GetAchievementInfo ~= nil, inFight = "wait" },
	-- (An achievement's steps getting done: CardMoments.lua.)
	{ id = "explore", name = "Explore progress", on = "cardExploreOn", priority = 35,
		icon = "Interface\\Icons\\INV_Misc_Map_01", has = GetAchievementCriteriaInfo ~= nil, inFight = "wait" },
	{ id = "almost", name = "Almost there", on = "cardAlmostOn", priority = 50,
		icon = "Interface\\Icons\\Achievement_Quests_Completed_08", has = GetAchievementCriteriaInfo ~= nil,
		inFight = "wait" },
	{ id = "step", name = "Achievement step", on = "cardStepOn", priority = 30,
		icon = "Interface\\Icons\\INV_Misc_Note_01", has = GetAchievementCriteriaInfo ~= nil, inFight = "wait" },
	{ id = "reputation", name = "Reputation", on = "cardReputationOn", priority = 45,
		icon = "Interface\\Icons\\INV_Misc_Note_02", inFight = "wait" },
	{ id = "collect", name = "New mount or pet", on = "cardCollectOn", priority = 45,
		icon = "Interface\\Icons\\Ability_Mount_RidingHorse",
		has = C_MountJournal ~= nil or C_PetJournal ~= nil, inFight = "wait" },
	{ id = "profession", name = "Profession rank", on = "cardProfessionOn", priority = 45,
		icon = "Interface\\Icons\\Trade_BlackSmithing", inFight = "wait" },
	-- (A hunter's beast or a warlock's demon taught something, or a hunter
	-- picking it up off a beast: retail's pets learn nothing.)
	{ id = "petAbility", name = "Pet ability", on = "cardPetAbilityOn", priority = 45,
		icon = "Interface\\Icons\\Ability_Hunter_BeastTraining", has = ns.isForever, inFight = "wait" },
	{ id = "quest", name = "Story quest", on = "cardQuestOn", priority = 55,
		icon = "Interface\\Icons\\INV_Misc_Book_07", inFight = "wait" },
	-- (The game's yellow "Handful of Oats: 5/8" line as a quest's objective
	-- counts up, in its place: CardMoments.lua. Shown in a fight, where kill
	-- counts go up.)
	{ id = "questProgress", name = "Quest progress", on = "cardQuestProgressOn", priority = 30,
		icon = "Interface\\Icons\\INV_Misc_Note_06", inFight = "show" },
	{ id = "rare", name = "Rare spotted", on = "cardRareOn", priority = 60,
		icon = "Interface\\Icons\\Ability_Hunter_MarkedForDeath", inFight = "show" },
	{ id = "felled", name = "Rare felled", on = "cardFelledOn", priority = 62,
		icon = "Interface\\Icons\\Ability_BackStab", inFight = "show" },
	{ id = "attack", name = "Under attack", on = "chatAttackAlert", priority = 60,
		icon = "Interface\\Icons\\Ability_Warrior_BattleShout" },
	-- (Combat's priority: a duel's cards and its fight's replace each other,
	-- the newest showing.)
	{ id = "duel", name = "Duel", on = "cardDuelOn", priority = 50,
		icon = "Interface\\Icons\\Ability_Warrior_Challange" },
	{ id = "battleground", name = "Battleground", on = "cardBattlegroundOn", priority = 60,
		icon = "Interface\\Icons\\Ability_Warrior_OffensiveStance", inFight = "show" },
	{ id = "streak", name = "Kill streak", on = "cardStreakOn", priority = 55,
		icon = "Interface\\Icons\\Ability_Warrior_Rampage", fight = true },
	{ id = "death", name = "Death", on = "cardDeathOn", priority = 100,
		icon = "Interface\\Icons\\Ability_Rogue_FeignDeath" },
	{ id = "revived", name = "Revived", on = "cardRevivedOn", priority = 100,
		icon = "Interface\\Icons\\Spell_Holy_Resurrection" },
}
for i = #EVENTS, 1, -1 do
	if EVENTS[i].has == false then table.remove(EVENTS, i) end
end
ns.CARD_EVENTS = EVENTS
local BY_ID = {}
for _, event in ipairs(EVENTS) do BY_ID[event.id] = event end
ns.CARD_BY_ID = BY_ID

-- The Events tab's groups, in its order, a title over each (as the emote
-- page's moments). An event left out of them goes in the last.
ns.CARD_GROUPS = {
	{ name = "Combat", "combatIn", "combatPvp", "combatOut", "error", "attack", "streak", "death", "revived" },
	{ name = "Bosses and rares", "boss", "bossDown", "cleared", "rare", "felled" },
	{ name = "Places", "zone", "subzone", "discover", "newZone", "rested", "sleepBag" },
	{ name = "Travel", "departure", "arrival", "boatDock", "boatDeparture", "boatArrival" },
	{ name = "Your story", "login", "time", "quest", "questProgress" },
	{ name = "Progress", "levelUp", "achievement", "explore", "almost", "step", "reputation", "collect", "profession",
		"petAbility" },
	{ name = "Player vs. player", "duel", "battleground" },
}
-- The events in the tab's order, each with its group's name (event.group).
function ns.CardEventsGrouped()
	local list, placed = {}, {}
	for _, group in ipairs(ns.CARD_GROUPS) do
		for _, id in ipairs(group) do
			local event = BY_ID[id]
			if event and not placed[id] then
				placed[id] = true
				event.group = group.name
				list[#list + 1] = event
			end
		end
	end
	for _, event in ipairs(EVENTS) do
		if not placed[event.id] then
			event.group = ns.CARD_GROUPS[#ns.CARD_GROUPS].name
			list[#list + 1] = event
		end
	end
	return list
end

-- The look's settings: each field, the card drawing's settings it gives
-- (CombatVision.lua's: going in, coming out), and the base look's value.
local FIELDS = {
	{ "Place", { "combatPlace" }, "third" },     -- "screen", "top" or "bottom" bar, "third"
	{ "Align", { "combatAlign" }, "center" },    -- in a bar: "left", "center" or "right"
	{ "OffsetX", { "combatOffsetX" }, 0 },       -- moved right (left below 0), a share of the screen's width
	{ "OffsetY", { "combatOffsetY" }, 0 },       -- ...and up, a share of its height
	{ "BarScale", { "combatBarScale" }, 0.5 },   -- in a bar: the words' height, a share of the bar's
	{ "BarFallback", { "combatBarFallback" }, "third" }, -- in a bar with no letterbox up: "bar" (one of its own), "words" (the same spot, no bar), "third", "screen", "none" (not shown)
	{ "Style", { "combatStyle" }, "chapter" },   -- "title", "subtitle", "chapter" or "banner"
	{ "Anim", { "combatAnim" }, "track" },       -- "fade", "reveal", "track", "type" or "slam"
	{ "Font", { "combatFont" }, "general" },     -- QUEST_ITEM_FONTS (general: General's)
	{ "Size", { "combatSize" }, 36 },            -- the words' height on the screen
	{ "Caps", { "combatCaps" }, false },         -- the words in capitals
	{ "Stack", { "combatStack" }, false },       -- ...each word on a line of its own
	{ "Outline", { "combatOutline" }, -1 },      -- 0 none, 1 thin, 2 thick (-1: General's)
	{ "OutlineR", { "combatOutlineR" }, 0 },
	{ "OutlineG", { "combatOutlineG" }, 0 },
	{ "OutlineB", { "combatOutlineB" }, 0 },
	{ "Shadow", { "combatShadow" }, "general" }, -- "game", "on" or "none" (general: General's)
	{ "R", { "combatInR", "combatOutR" }, 1 },   -- the words' color, the zone's gold (the lines under it lighter)
	{ "G", { "combatInG", "combatOutG" }, 0.82 },
	{ "B", { "combatInB", "combatOutB" }, 0 },
	{ "Hold", { "combatHoldIn", "combatHoldOut" }, 3 }, -- seconds it stays, between its fades
	{ "Pulse", { "combatPulseIn", "combatPulseOut" }, 0 }, -- the screen's edges flash, this strong
	{ "PulseR", { "combatPulseInR", "combatPulseOutR" }, 0.89 },
	{ "PulseG", { "combatPulseInG", "combatPulseOutG" }, 0.79 },
	{ "PulseB", { "combatPulseInB", "combatPulseOutB" }, 0.34 },
	-- The small lines over and under the words: their font ("same": the
	-- words'), their size (times the one they'd have) and color ("auto": the
	-- words' in a lighter shade under, a pale gray over; "custom": SmallR...).
	{ "SmallFont", { "combatSmallFont" }, "same" },
	{ "SmallSize", { "combatSmallSize" }, 1 },
	{ "SmallColor", { "combatSmallColor" }, "auto" },
	{ "SmallR", { "combatSmallR" }, 0.8 },
	{ "SmallG", { "combatSmallG" }, 0.78 },
	{ "SmallB", { "combatSmallB" }, 0.72 },
	{ "IconShow", { "combatIconShowIn", "combatIconShowOut" }, false }, -- an icon before the words
	{ "Icon", { "combatIconIn", "combatIconOut" }, "event" }, -- ...a file or ID ("event": the event's own)
}
ns.CARD_FIELDS = FIELDS
local FIELD_OF = {}
for _, field in ipairs(FIELDS) do
	for _, key in ipairs(field[2]) do FIELD_OF[key] = field[1] end
end

-- The styles an event can start from, ready made: its settings that differ
-- from the base look's (the rest follow it). The Lower third is the base
-- look itself (the Zone name's); then the looks the events had on Battle
-- Vision's and Story Vision's Style tabs, each event starting from its own;
-- the rest the presets those tabs had.
local STYLES = {
	-- The four families every card starts in, one font (General's) and one
	-- thin outline among them, their place and color telling what kind of
	-- moment it is: Milestone (rare and big: the middle of the screen, gold),
	-- Place (where you are: the lower third, pale gold), Ticker (small news:
	-- the top bar's left end, pale gold, gold small lines) and Danger (the
	-- top bar's middle, red). Respite is Danger's calm other side.
	{ id = "milestone", name = "Milestone", look = { Place = "screen", Style = "title", Anim = "fade", Size = 44,
		Outline = 1, Hold = 3.5, SmallSize = 1.4, R = 1, G = 0.82, B = 0.35, PulseR = 1, PulseG = 0.82,
		PulseB = 0.35 } },
	-- (A rare: seldom, so its own and the biggest of them, the letters
	-- closing in, in the blue of a rare item's name (lighter, to read on
	-- a bright sky), the edges flashing.)
	{ id = "rare", name = "Rare", look = { Place = "screen", Style = "title", Anim = "track", Size = 60,
		Outline = 1, Hold = 4.5, SmallSize = 1.3, Pulse = 0.35, IconShow = true, R = 0.35, G = 0.65, B = 1,
		PulseR = 0, PulseG = 0.44, PulseB = 0.87 } },
	-- (Its words drawn at the chapter line's 65%: 52 for them to read.)
	{ id = "place", name = "Place", look = { Size = 52, Outline = 1, SmallSize = 1.3, R = 0.95, G = 0.88, B = 0.65,
		PulseR = 0.95, PulseG = 0.88, PulseB = 0.65 } },
	-- (Ticker, Danger and Triumph with no letterbox up: the words alone at the bar's own spot, 2026-12-27. The lower
	-- third from v2.1.60 on: a player saw Quest progress low on the left, where its page says the top bar.)
	{ id = "ticker", name = "Ticker", look = { Place = "top", Align = "left", BarScale = 0.55, BarFallback = "words",
		Style = "title", Anim = "fade", Outline = 1, Hold = 2.5, SmallColor = "custom", SmallR = 1, SmallG = 0.82,
		SmallB = 0.35, R = 0.95, G = 0.88, B = 0.65 } },
	{ id = "danger", name = "Danger", look = { Place = "top", BarScale = 0.62, BarFallback = "words", Style = "title",
		Anim = "fade", Size = 34, Outline = 1, R = 0.89, G = 0.13, B = 0.22, Hold = 1.5, Pulse = 0.03 } },
	{ id = "third", name = "Lower third", look = { Outline = 0 } },
	{ id = "combat", name = "Combat", look = { Place = "top", BarScale = 0.62, BarFallback = "bar", Style = "title",
		Anim = "fade", Size = 34, R = 0.89, G = 0.13, B = 0.22, Hold = 1, Pulse = 0.03 } },
	{ id = "respite", name = "Respite", look = { Place = "top", BarScale = 0.62, BarFallback = "bar", Style = "title",
		Anim = "fade", Size = 34, Outline = 1, R = 0.71, G = 0.73, B = 0.51, Hold = 1, Pulse = 0.01, PulseR = 0.71, PulseG = 0.73,
		PulseB = 0.51 } }, -- (#B5BA81)
	{ id = "boss", name = "Boss", look = { BarScale = 0.62, Size = 44, Outline = 0, R = 0.85, G = 0.71, B = 0.35,
		Hold = 2.5, PulseR = 0.85, PulseG = 0.71, PulseB = 0.35 } },
	{ id = "journal", name = "Journal", look = { Anim = "type", Size = 30, Outline = 0, Hold = 10, R = 0.85, G = 0.78,
		B = 0.6 } },
	{ id = "title", name = "Title", look = { Place = "screen", Style = "title", Anim = "fade", Size = 32, Hold = 4,
		R = 1, G = 0.86, B = 0.6 } },
	{ id = "alert", name = "Alert", look = { Place = "screen", Style = "title", Anim = "fade", Size = 32, Hold = 4,
		R = 1, G = 0.3, B = 0.2 } },
	{ id = "death", name = "Death", look = { Style = "banner", Anim = "fade", Size = 60, Hold = 4,
		R = 0.72, G = 0.11, B = 0.14 } },
	-- (Death's gold other side: a win, or coming back.)
	{ id = "victory", name = "Victory", look = { Style = "banner", Anim = "fade", Size = 60, Hold = 4,
		R = 0.93, G = 0.76, B = 0.3 } },
	-- (Victory's small one, for a win on the way to the big one: a boss down
	-- mid-dungeon, in the top bar's middle, out of the way.)
	{ id = "triumph", name = "Triumph", look = { Place = "top", BarScale = 0.62, BarFallback = "words", Style = "title",
		Anim = "fade", Size = 34, Outline = 1, Hold = 2.5, R = 0.93, G = 0.76, B = 0.3, PulseR = 0.93, PulseG = 0.76,
		PulseB = 0.3 } },
	{ id = "film", name = "Film", look = { Place = "screen", Style = "title", Anim = "fade", Font = "morpheus",
		Size = 40 } },
	{ id = "reel", name = "Reel", look = { Place = "bottom", Style = "title", Anim = "reveal" } },
	-- (A thin dark outline and bigger small lines: Morpheus is thin, and
	-- hard to read on a bright sky without them.)
	{ id = "storybook", name = "Storybook", look = { Place = "screen", Font = "morpheus", Outline = 1, Shadow = "on",
		Anim = "type", Size = 40, SmallSize = 1.4, R = 0.96, G = 0.88, B = 0.7 } },
	{ id = "minimal", name = "Minimal", look = { Place = "screen", Style = "subtitle", Font = "friz", Anim = "fade" } },
	{ id = "arcade", name = "Arcade", look = { Place = "screen", Style = "title", Font = "skurri", Size = 46,
		Outline = 2, Pulse = 0.9, IconShow = true, R = 0.94, G = 0.62, B = 0.15, PulseR = 0.94, PulseG = 0.62,
		PulseB = 0.15 } },
	-- (A place's name big, as a game's chapter title: capitals, a word to a
	-- line, slammed onto the middle of the screen. In Milestone's font (General's),
	-- gold and thin outline, so it matches the other cards: 2026-11-25, its own
	-- white Outfit Bold read as plain white text beside the game's look.)
	{ id = "headline", name = "Headline", look = { Place = "screen", Style = "title", Anim = "slam",
		Size = 96, Caps = true, Stack = true, Outline = 1, Hold = 3.5, SmallSize = 1.2,
		R = 1, G = 0.82, B = 0.35, PulseR = 1, PulseG = 0.82, PulseB = 0.35 } },
	{ id = "quiet", name = "Quiet", look = { Place = "top", Align = "right", Style = "chapter", BarScale = 0.45,
		Hold = 2 } },
}
ns.CARD_STYLES = STYLES
local STYLE_BY_ID = {}
for _, style in ipairs(STYLES) do STYLE_BY_ID[style.id] = style end
ns.CARD_STYLE_BY_ID = STYLE_BY_ID
-- The style each event starts from ("follow": the one its parent starts
-- from).
local BASES = { combatIn = "danger", combatPvp = "follow", combatOut = "respite", error = "danger", attack = "danger", death = "death",
	levelUp = "milestone", achievement = "milestone", cleared = "milestone", discover = "milestone",
	newZone = "headline", quest = "milestone", battleground = "place",
	zone = "place", subzone = "follow", departure = "follow", arrival = "follow", boatDock = "follow", boatDeparture = "follow", boatArrival = "follow",
	login = "place", boss = "place", duel = "place",
	time = "milestone",
	reputation = "ticker", collect = "ticker", explore = "ticker", almost = "ticker", step = "ticker", profession = "ticker", petAbility = "ticker", rested = "ticker", sleepBag = "ticker", questProgress = "ticker",
	streak = "ticker", rare = "rare", bossDown = "triumph", felled = "victory", revived = "victory" }
-- (What each started from before the families, for the update moving
-- yours onto them: Core.lua's cardsV7.)
ns.CARD_OLD_BASES = { combatIn = "combat", boss = "boss", zone = "third", login = "journal", time = "title",
	attack = "alert", duel = "third", cleared = "boss", discover = "storybook", rested = "quiet", levelUp = "title",
	achievement = "title", reputation = "quiet", collect = "quiet", profession = "quiet", quest = "journal",
	rare = "alert", battleground = "title", streak = "combat" }
for _, field in ipairs(FIELDS) do
	DEFAULTS["card" .. field[1]] = field[3]
	for _, event in ipairs(EVENTS) do DEFAULTS["card" .. field[1] .. "_" .. event.id] = "default" end
	for _, style in ipairs(STYLES) do DEFAULTS["cardLook" .. field[1] .. "_" .. style.id] = "default" end
end
for _, event in ipairs(EVENTS) do DEFAULTS["cardBase_" .. event.id] = BASES[event.id] end
for _, event in ipairs(EVENTS) do
	if event.inFight then DEFAULTS["cardFight_" .. event.id] = event.inFight end
end
DEFAULTS.cardAlign_rested = "center" -- (the Ticker's top bar, in its middle)
DEFAULTS.cardAlign_streak = "center"
if BY_ID.petAbility then DEFAULTS.cardIconShow_petAbility = true end -- (the ability's own icon)
-- (The Sleeping bag line was always in the middle, whatever Align said, till
-- 2026-12-11: it still starts there. Migrations.lua's sleepBagAlignV1.)
DEFAULTS.cardAlign_sleepBag = "center"
-- (VITALITY RESTORED starts in the middle, as the other banners on the Victory style: 15% higher
-- in v2.1.73 and v2.1.74 for new installs and Resets, who keep it, Migrations.lua's cardSpotsKeptV1.)
-- (Entering and Leaving combat with no letterbox up: not shown, since
-- 2026-11-19; they were the middle of the screen. Migrations.lua's
-- combatCardsBarOnlyV1.)
DEFAULTS.cardBarFallback_combatIn = "none"
DEFAULTS.cardBarFallback_combatOut = "none"
-- (...and with no edge pulse: their styles' is left for the other cards on them.)
DEFAULTS.cardPulse_combatIn = 0
DEFAULTS.cardPulse_combatOut = 0
-- (Error messages: no letterbox up, the words alone at the bar's own spot,
-- since 2026-12-20; a player from before keeps "none", the game's red line:
-- Migrations.lua's errorCardNoBarKeptV1. No pulse.)
DEFAULTS.cardBarFallback_error = "words"
DEFAULTS.cardPulse_error = 0

-- (cardScale, all the cards bigger or smaller at once, is gone since
-- 2026-11-18: each card type has its Size on the Events tab, and the update
-- folded yours into them, Migrations.lua's cardScaleV1.)
-- Each row's Always (its Show in row's: ns.CINE_SHOW_SETTING), on to start with.
for _, event in ipairs(EVENTS) do
	DEFAULTS["cardAlways_" .. event.id] = true
	DEFAULTS["tabOn:Card:" .. event.id .. ":sounds"] = true -- (its sound's switch)
	ns.CINE_SHOW_SETTING[ROW .. event.id] = "cardAlways_" .. event.id
end
-- The font, outline and shadow start on the Style hub's General page's.
do
	local shared = ns.SHARED_STYLE
	local suffixes = { "" }
	for _, event in ipairs(EVENTS) do suffixes[#suffixes + 1] = "_" .. event.id end
	for _, suffix in ipairs(suffixes) do
		shared["cardFont" .. suffix] = { kind = "font", own = "game" }
		shared["cardOutline" .. suffix] = { kind = "outline", own = 1 }
		shared["cardShadow" .. suffix] = { kind = "shadow", own = "game" }
	end
	for _, style in ipairs(STYLES) do
		shared["cardLookFont_" .. style.id] = { kind = "font", own = "game" }
		shared["cardLookOutline_" .. style.id] = { kind = "outline", own = 1 }
		shared["cardLookShadow_" .. style.id] = { kind = "shadow", own = "game" }
	end
end

-- A look setting's key for an event (nil: the base look's).
local function Key(field, id)
	return id and "card" .. field .. "_" .. id or "card" .. field
end
ns.CardKey = Key

-- A style's setting's key (your change to it).
local function StyleKey(field, style)
	return "cardLook" .. field .. "_" .. style
end
ns.CardStyleKey = StyleKey

-- Whether a style has a setting changed from how it comes.
function ns.CardStyleIsOwn(style, field, db)
	local value = (db or ns.db or DEFAULTS)[StyleKey(field, style)]
	return value ~= nil and value ~= "default"
end

-- Whether an event has a setting of its own (else it follows).
-- (One it comes with isn't yours: Rested's place in the middle of the bar.)
function ns.CardIsOwn(id, field, db)
	local key = Key(field, id)
	local value = (db or ns.db or DEFAULTS)[key]
	return value ~= nil and value ~= "default" and value ~= DEFAULTS[key]
end

-- The style an event starts from (a STYLES id): its own, else its
-- parent's. ("default", the Default style's, was the Lower third's look.)
-- source: the settings to read (else the saved ones).
function ns.CardBase(id, source)
	source = source or ns.GetDB() or DEFAULTS
	local event = BY_ID[id]
	while event do
		local base = source["cardBase_" .. event.id]
		if base ~= nil and base ~= "follow" then return STYLE_BY_ID[base] and base or "third" end
		event = BY_ID[event.parent]
	end
	return "third"
end

-- The events that start from a style (a subzone following the zone's too).
function ns.CardStyleUsers(style)
	local list = {}
	for _, event in ipairs(EVENTS) do
		if ns.CardBase(event.id) == style then list[#list + 1] = event end
	end
	return list
end

-- A style's setting from source: your change, else as it comes, else the
-- base look's.
local function ResolveStyle(source, style, field)
	local value = source[StyleKey(field, style)]
	if value ~= nil and value ~= "default" then return value end
	local look = STYLE_BY_ID[style] and STYLE_BY_ID[style].look
	if look and look[field] ~= nil then return look[field] end
	return source[Key(field)]
end

-- A look setting from source for an event (nil: the base look's): its own,
-- else its parent's, else the style it starts from's.
-- An event's sound switched off ("sounds"; its Settings and Style tabs had a switch each too till the page was one,
-- 2026-12-26: Migrations.lua's ns.CardPageForImport).
function ns.CardPartOff(id, part)
	return id ~= nil and ns.db ~= nil and ns.db[("tabOn:Card:%s:%s"):format(id, part)] == false
end
local function Resolve(source, id, field)
	local event = BY_ID[id]
	while event do
		local value = source[Key(field, event.id)]
		if value ~= nil and value ~= "default" then return value end
		event = BY_ID[event.parent]
	end
	if not id then return source[Key(field)] end
	return ResolveStyle(source, ns.CardBase(id, source), field)
end

-- A look setting's value for an event, as it shows (General's where it's on
-- General). The defaults while Style's off.
function ns.CardValue(id, field)
	return Resolve(ns.StyleLook("cards"), id, field)
end

-- Whether an event's card shows a setting you picked, its own or its card
-- type's, not the one it comes with (Style off: none does).
function ns.CardPicked(id, field)
	local source = ns.StyleLook("cards")
	local event = BY_ID[id]
	while event do
		if ns.CardIsOwn(event.id, field, source) then return true end
		event = BY_ID[event.parent]
	end
	return ns.CardStyleIsOwn(ns.CardBase(id, source), field, source)
end

-- A look setting as saved, for the options' controls (General's "general"
-- kept).
function ns.CardRaw(id, field)
	return Resolve(ns.GetDB() or DEFAULTS, id, field)
end

-- A style's setting as saved, for the Card Types tab's controls (shipped: as it
-- comes, your changes left out).
function ns.CardStyleRaw(style, field, shipped)
	if shipped then
		local look = STYLE_BY_ID[style] and STYLE_BY_ID[style].look
		if look and look[field] ~= nil then return look[field] end
		return DEFAULTS[Key(field)]
	end
	return ResolveStyle(ns.GetDB() or DEFAULTS, style, field)
end

-- A style's look as the card drawing reads it, for the Card Types tab's preview
-- (each made once). id: the event whose card it plays (for its icon).
-- (A field's value as the drawing reads it: the event's icon for "event";
-- sized: times the Visions' text scale, for a card on the screen.)
local function Drawn(field, value, id, sized)
	if field == "Icon" and value == "event" then value = BY_ID[id] and BY_ID[id].icon or MAP end
	if field == "Outline" then value = tonumber(value) or 0 end
	if sized and field == "Size" then
		value = (tonumber(value) or 36) * ns.VisionTextScale()
	end
	return value
end

local styleLooks = {}
function ns.CardStyleLook(style, id)
	local look = styleLooks[style .. ":" .. (id or "")]
	if not look then
		look = setmetatable({}, { __index = function(_, key)
			local field = FIELD_OF[key]
			if not field then return nil end
			return Drawn(field, ResolveStyle(ns.StyleLook("cards"), style, field), id)
		end })
		styleLooks[style .. ":" .. (id or "")] = look
	end
	return look
end

-- ...and as a real card of id's draws it, sized as the cards are: a card
-- playing in another style than its event's (a souls banner on a Duel card).
local cardLooks = {}
function ns.CardStyleCardLook(style, id)
	local look = cardLooks[style .. ":" .. (id or "")]
	if not look then
		look = setmetatable({}, { __index = function(_, key)
			local field = FIELD_OF[key]
			if not field then return nil end
			return Drawn(field, ResolveStyle(ns.StyleLook("cards"), style, field), id, true)
		end })
		cardLooks[style .. ":" .. (id or "")] = look
	end
	return look
end

-- An event's look as the card drawing reads it (its settings' names:
-- FIELDS), made once for each.
local looks = {}
function ns.CardLook(id)
	local look = looks[id or ""]
	if not look then
		look = setmetatable({}, { __index = function(_, key)
			local field = FIELD_OF[key]
			if not field then return nil end
			return Drawn(field, ns.CardValue(id, field), id, true)
		end })
		looks[id or ""] = look
	end
	return look
end

-- An event's look with some of its settings swapped for one card ({ field =
-- value }, by FIELDS' names): a moment that can't show where its event's
-- others do (a battleground's result, with the game's scoreboard in the
-- middle of the screen).
function ns.CardLookWith(id, swap)
	local own = {}
	for _, field in ipairs(FIELDS) do
		if swap[field[1]] ~= nil then
			for _, key in ipairs(field[2]) do own[key] = swap[field[1]] end
		end
	end
	return setmetatable(own, { __index = ns.CardLook(id) })
end

-- Whether an event's row is ticked (the page on, and what it needs).
function ns.CardOn(id)
	local event = BY_ID[id]
	if not (event and ns.Setting("cards") and ns.Setting(event.on)) then return false end
	if ns.FeatureYieldedTo("card:" .. id) then return false end -- (another addon's own is on)
	return not event.needs or ns.CardOn(event.needs)
end

-- Whether an event's card may show now, and why not: its row ticked, and its
-- Show in row (read with the rules' entering or leaving true for a fight's
-- edge).
function ns.CardAllowed(id, edge)
	local event = BY_ID[id]
	if not event then return false, "no such card" end
	-- (The second return: what stops it, for the Why window, and whether
	-- another addon's version is what does: "yield".)
	if not ns.Setting("cards") then return false, L["Card Vision is off"] end
	if not ns.Setting(event.on) then
		-- (Ticked, but a switch over it is off. Its situation's tab on the
		-- Events page was one, 2026-11-23 till 2026-12-11: those tabs are gone,
		-- Migrations.lua's ns.CardTabsToTicks.)
		local db = ns.GetDB()
		if db and db[event.on] then
			return false, L["%s is ticked, but a switch over it is off"]:format(L[event.name])
		end
		return false, L["%s is unticked"]:format(L[event.name])
	end
	local other = ns.FeatureYieldReason("card:" .. id)
	if other then return false, other, "yield" end
	if event.needs and not ns.CardOn(event.needs) then
		return false, L["%s is unticked"]:format(L[BY_ID[event.needs].name])
	end
	ns.combatEdge = edge
	local ok, shows = pcall(ns.RowOnNow, ROW .. id, nil, true)
	ns.combatEdge = nil
	if not ok then return false, L["Its Show in row couldn't be read"] end
	if not shows then return false, L["Its Show in row says not here and now"] end
	return true
end

-- A card's moment on the Why window's Recent tab (not a Test button's).
-- (Kept on the card too, outcome and why, so the one firing it can log what
-- came of it: the Discovered card's line, CardMoments.lua.)
local function Note(card, outcome, status, text)
	card.outcome, card.why = outcome, text
	if card.forced or not ns.WhyMoment then return end
	local event = BY_ID[card.id]
	ns.WhyMoment("card", "card:" .. tostring(card.id), L[event and event.name or "Card"], outcome, status, text, "Card Vision")
end

-- The real cards (overlays, kept with the UI hidden), one at a time in each
-- spot: with CineMode's letterbox up, each of its bars' three places (top
-- left, middle and right; the bottom's the same) is a spot of its own, so a
-- Ticker card in the top left, an error in the top middle and a Zone card low
-- on the screen all play at once (the user, 2026-12-07). Everywhere else (the
-- lower third, the middle, a banner) is the one main spot: Zone, Subzone and
-- Discovered never together. No letterbox: every card in the main spot, as
-- before, since a card in a bar draws its own bar then and two would stack.
-- In a spot, as ever: a more important card cuts in, a less important one
-- waits, the same replaces; but a bar's places hold a row of cards side by
-- side where they fit (Rows, below, 2026-12-10).
-- (slot: { spot, frame, current, waiting }; each made the first time a card
-- needs it, its frame with it.)
local slots = {}
local function Slot(spot)
	local slot = slots[spot]
	if not slot then
		slot = { spot = spot, waiting = {} }
		slots[spot] = slot
	end
	return slot
end
local main = Slot("main")
ns.Cards = {}
-- A card slot's frame: the whole window, or the game's screen with Offhand's
-- span (Support/Offhand.lua: ns.GameScreen), so a card centers on the screen the
-- game is on and its band stops at its edge (a player, 2026-12-18: effects
-- spilled onto the second monitor). Refit by ns.RefitWorldCovers.
local function FitCard(frame)
	local screen = ns.GameScreen and ns.GameScreen() or nil
	if frame.cardScreen == screen and frame.cardFitted then return end
	frame.cardScreen, frame.cardFitted = screen, true
	frame:ClearAllPoints()
	if screen then
		frame:SetPoint("TOPLEFT", screen, "TOPLEFT")
		frame:SetPoint("BOTTOMRIGHT", screen, "BOTTOMRIGHT")
	else
		frame:SetAllPoints(UIParent)
	end
end
function ns.RefitCards()
	for _, slot in pairs(slots) do
		if slot.frame then FitCard(slot.frame) end
	end
end
local function Screen(slot)
	if not slot.frame then
		-- (The main spot's keeps its old name: /cine find and the tests' shots.)
		local frame = CreateFrame("Frame", slot.spot == "main" and "CinematicCard" or ("CinematicCard_" .. slot.spot),
			UIParent)
		FitCard(frame)
		frame:SetFrameStrata("LOW")
		frame:EnableMouse(false)
		ns.AddOverlay(frame)
		slot.frame = frame
	end
	return slot.frame
end
-- The spot a card plays in. In a bar only while CineMode's letterbox is up
-- there: CombatVision.lua's Setup draws it in the letterbox then, not in a bar
-- of its own (the same test as its). A banner or a picture: the middle.
local function SpotOf(id, card, look)
	look = look or card.look or ns.CardLook(id)
	local place = look.combatPlace
	if (place ~= "top" and place ~= "bottom") or card.picture or look.combatStyle == "banner" then return "main" end
	if not (ns.db.letterbox and ns.PageSetting("letterboxPage") and ns.lastCinematic and ns.LetterboxHeight) then
		return "main"
	end
	local w, h = ns.CoverSize()
	if select(place == "top" and 1 or 2, ns.LetterboxHeight(ns.LetterboxLook(), w, h)) < 1 then return "main" end
	local align = look.combatAlign
	return place .. "_" .. ((align == "left" or align == "right") and align or "center")
end
-- Whether any other spot has a card up (its sound left out then: one at a time).
-- (One being cut, fading out, doesn't count: it's going, and kept as current
-- only till its fade ends. Left, the Quest progress done card in the middle,
-- its count card cut at the left, was silent. Checkup 2026-12-10.)
local function OthersUp(slot)
	for _, other in pairs(slots) do
		if other ~= slot and other.current then
			local cue = other.frame and other.frame.cue
			if not (cue and cue.cutAt) then return true end
		end
	end
	return false
end

-- Rows (the user, 2026-12-10: "multiple cards side by side if needed"; the
-- Rested card drew over the Sleeping bag line, and an error had to give way
-- to Entering combat). With the letterbox up, each bar's place holds a row:
-- a card coming to a busy place plays beside the ones up (its lanes: <spot>,
-- <spot>_2, <spot>_3) in place of cutting in or waiting, if the row still
-- fits on the screen and clear of the bar's other places. The middle's row
-- spreads evenly round the middle, the left's grows to the right, the
-- right's to the left, the oldest card first from the side it grows from.
-- When one goes the rest stay put. One that doesn't fit: the rules as ever
-- (cut in, wait, or an error left to the game), against its own event's card
-- in the row, else the least important one. A row's waiting cards are its
-- first lane's. Lines that aren't cards join a row too (the Sleeping bag
-- line: ns.Cards.RowMember): moved with it, put away while there's no room
-- (cards first). Worked out only as a card shows or goes, never a frame.
local LANES = 3          -- cards a row holds at most
local ROW_GAP = 0.025    -- the room between cards in a row, a share of the screen's width...
local ROW_GAP_MIN = 24   -- ...this much at least
local ROW_EDGE = 16      -- a row keeps this far in from the screen's sides
local rows = {}          -- spot -> { spot, align, side, lanes = { slot... }, members = { member... }, list = {} }
local members = {}       -- key -> member (ns.Cards.RowMember)
local rowsLaid = 0       -- counts every row laid out again (Arrange): a try's answer kept till then (Beside)
local function RowOf(spot)
	if spot == "main" then return nil end
	local row = rows[spot]
	if not row then
		local side, align = spot:match("^(%a+)_(%a+)$")
		row = { spot = spot, side = side, align = align, lanes = { Slot(spot) }, members = {}, list = {}, probe = {},
			tried = {} }
		row.lanes[1].row = row
		rows[spot] = row
	end
	return row
end
-- A lane with no card in it (a new one made, up to LANES), or nil.
local function FreeLane(row)
	for _, lane in ipairs(row.lanes) do
		if not lane.current then return lane end
	end
	if #row.lanes >= LANES then return nil end
	local lane = Slot(row.spot .. "_" .. (#row.lanes + 1))
	lane.row = row
	row.lanes[#row.lanes + 1] = lane
	return lane
end
local function RowBusy(row)
	for _, lane in ipairs(row.lanes) do
		if lane.current then return true end
	end
	return false
end
-- Whether left to right (with gap round it) would touch a card or line of
-- another row in the same bar.
local function Crowds(row, left, right, gap)
	for _, other in pairs(rows) do
		if other ~= row and other.side == row.side then
			for _, lane in ipairs(other.lanes) do
				if lane.current and lane.left then
					local shift = lane.shift or 0
					if lane.left + shift < right + gap and lane.right + shift > left - gap then return true end
				end
			end
			for _, member in ipairs(other.members) do
				if member.on and not member.blocked and member.left then
					if member.left + member.shift < right + gap and member.right + member.shift > left - gap then
						return true
					end
				end
			end
		end
	end
	return false
end
-- (Oldest first; at the same moment, a line before a card: it was there.)
local function BySince(a, b)
	if a.since ~= b.since then return a.since < b.since end
	return (a.Span and 0 or 1) < (b.Span and 0 or 1)
end
-- A Mac's camera notch in the top bar's way (Keep cards clear of the camera
-- notch ticked; the game drawing the UI under it, ns.NotchRect): its left and
-- right with gap round them, if any of list's words start above its bottom
-- (a line, whose top isn't known, counts). Else nil. (The user, 2026-12-11: a
-- player's error card read "You ... now.", its middle under the camera.)
local function NotchInWay(row, list, gap)
	if row.side ~= "top" or not (ns.db and ns.db.cardNotchClear and ns.NotchRect) then return nil end
	local left, right, bottom = ns.NotchRect()
	if not left then return nil end
	for i = 1, #list do
		local top = list[i].top
		if not top or top < bottom then return left - gap, right + gap end
	end
	return nil
end
-- Where a row from start, total wide, goes clear of the notch: just left or
-- just right of it, the nearer first, on the screen and off the bar's other
-- rows; nil if neither fits.
local function BesideNotch(row, start, total, notchLeft, notchRight, gap, width)
	local first, second = notchLeft - total, notchRight
	if math.abs(second - start) < math.abs(first - start) then first, second = second, first end
	if first >= ROW_EDGE and first + total <= width - ROW_EDGE and not Crowds(row, first, first + total, gap) then
		return first
	end
	if second >= ROW_EDGE and second + total <= width - ROW_EDGE and not Crowds(row, second, second + total, gap) then
		return second
	end
	return nil
end
-- Lays out row.list's entries (each with left, right: as if unmoved; top:
-- where its words start, the top bar's; since): each one's shift, or false if
-- they don't fit (one alone always does, where it'd be by itself, or beside
-- the notch if it's in the way and there's room: its words (wordsLeft,
-- wordsRight), not the line its style draws, 60% of the screen wide, which
-- fits on neither side: a player's Victory stayed under the camera,
-- 2026-12-11). dry: only whether they fit, nothing set.
local function Lay(row, list, dry)
	local n = #list
	if n == 0 then return true end
	local width = ns.CoverSize()
	local gap = math.max(ROW_GAP_MIN, width * ROW_GAP)
	local notchLeft, notchRight = NotchInWay(row, list, gap)
	if n == 1 and not notchLeft then
		if not dry then list[1].shift = 0 end
		return true
	end
	if n > 1 then table.sort(list, BySince) end
	local total = -gap
	for i = 1, n do total = total + (list[i].right - list[i].left) + gap end
	local start
	if n == 1 then
		local one = list[1]
		start = one.wordsLeft or one.left
		total = (one.wordsRight or one.right) - start
	elseif row.align == "left" then
		start = list[1].left
	elseif row.align == "right" then
		start = list[1].right - total
	else
		start = (width - total) / 2
	end
	if notchLeft and start < notchRight and start + total > notchLeft then
		start = BesideNotch(row, start, total, notchLeft, notchRight, gap, width)
		if not start then
			-- (No room either side: a row doesn't fit; one alone stays where
			-- it'd be by itself.)
			if n > 1 then return false end
			start = list[1].wordsLeft or list[1].left
		end
	elseif n > 1 and (start < ROW_EDGE or start + total > width - ROW_EDGE or Crowds(row, start, start + total, gap)) then
		return false
	end
	if dry then return true end
	if n == 1 then
		list[1].shift = start - (list[1].wordsLeft or list[1].left)
		return true
	end
	-- (The right's row from its right end: its oldest card there.)
	local x = start
	for i = 1, n do
		local entry = row.align == "right" and list[n + 1 - i] or list[i]
		entry.shift = x - entry.left
		x = x + (entry.right - entry.left) + gap
	end
	return true
end
-- Each card and line of row put in its place: fresh (a card just starting)
-- straight there, the rest sliding. strict: fresh must fit beside the others,
-- else nothing moves and it's false. Lines that don't fit are put away
-- (blocked) before any card is.
local alone = {} -- (Arrange's one card laid out by itself)
local ShrinkToFit -- (below: it starts the card again)
local function Arrange(row, fresh, strict)
	local list = row.list
	wipe(list)
	for _, lane in ipairs(row.lanes) do
		lane.left, lane.right, lane.top = nil, nil, nil
		if lane.current and lane.frame then
			local left, right, top, wordsLeft, wordsRight = ns.CardSpan(lane.frame)
			if left then
				lane.left, lane.right, lane.top, lane.wordsLeft, lane.wordsRight = left, right, top, wordsLeft, wordsRight
				list[#list + 1] = lane
			elseif strict then
				-- (A card up whose size can't be read (a secret name in a fight):
				-- nothing goes beside it.)
				return false
			end
		end
	end
	local cards = #list
	for _, member in ipairs(row.members) do
		member.left, member.right = nil, nil
		if member.on then
			local left, right = member.Span()
			if left then
				member.left, member.right = left, right
				list[#list + 1] = member
			end
		end
	end
	local fits = Lay(row, list)
	if not fits and #list > cards then
		-- (No room for the lines: the cards alone. Lay sorted the list by age,
		-- so the lines are picked out, not the last ones: an older line was
		-- kept and the newest card dropped, going beside with no room.
		-- Checkup 2026-12-10.)
		local kept = 0
		for i = 1, #list do
			local entry = list[i]
			list[i] = nil
			if not entry.Span then
				kept = kept + 1
				list[kept] = entry
			end
		end
		fits = Lay(row, list)
	end
	if not fits then
		if strict then return false end
		-- (Cards already up that no longer fit: each where it'd be alone, so
		-- beside a notch too, not back under it (shift 0 was: the release
		-- review 2026-12-11). One table kept for it: rare, no garbage.)
		for i = 1, #list do
			alone[1] = list[i]
			if not Lay(row, alone) then list[i].shift = 0 end
		end
		alone[1] = nil
	end
	if fresh and not strict and #list == 1 and list[1] == fresh then ShrinkToFit(row, fresh, list) end
	for _, lane in ipairs(row.lanes) do
		if lane.left then
			ns.ShiftCard(lane.frame, lane.shift or 0, lane == fresh)
		else
			lane.shift = 0
		end
	end
	-- (A line placed in the list; one up but left out is put away.)
	local placed = fits and #list > cards
	for _, member in ipairs(row.members) do
		if member.on and member.left and not placed then
			member.blocked, member.shift = true, 0
		elseif not (member.on and member.left) then
			member.blocked, member.shift = false, 0
		else
			member.blocked = false
		end
	end
	rowsLaid = rowsLaid + 1
	return true
end
-- Whether row's cards would fit side by side with skip's left out (a card up
-- the one just started would replace): nothing moved. (The cards only, as
-- Arrange's strict: lines give way.)
local function FitsWithout(row, skip)
	local list = row.probe
	wipe(list)
	for _, lane in ipairs(row.lanes) do
		if lane ~= skip and lane.current and lane.frame then
			local left, right, top, wordsLeft, wordsRight = ns.CardSpan(lane.frame)
			if not left then return false end
			lane.left, lane.right, lane.top, lane.wordsLeft, lane.wordsRight = left, right, top, wordsLeft, wordsRight
			list[#list + 1] = lane
		end
	end
	return Lay(row, list, true)
end

local Show, Next
-- A card started in slot (drawn, still faded out), its "next" made once.
local function Start(slot, card)
	slot.current, slot.since = card, GetTime()
	card.spot = slot.spot
	local look = card.look or ns.CardLook(card.id) -- (look: the Card Types tab's Test, a style's)
	slot.next = slot.next or function() Next(slot) end
	local width, height = ns.CoverSize()
	ns.PlayCard(Screen(slot), look, width, height, 1, card, slot.next)
end
-- A card just started alone in lane (list its row's, laid out), its words too
-- wide for either side of a Mac's camera notch and so still under it: started
-- again smaller, just enough for the roomier side, or to start below the
-- notch in a tall bar, whichever leaves them bigger (the user, 2026-12-12).
-- Never under FIT_MIN, a share of the screen's height: one that'd need less
-- stays as it was. (Measured again each try: a font's width doesn't shrink
-- quite as its size does.) Only a card caught under a notch gets past the
-- first lines, once as it starts.
local FIT_MIN = 0.011 -- (the default letterbox's words are 0.0186)
local FIT_TRIES = 3
local function UnderNotch(lane, notchLeft, notchRight)
	local left = (lane.wordsLeft or lane.left) + (lane.shift or 0)
	local right = (lane.wordsRight or lane.right) + (lane.shift or 0)
	return left < notchRight - 0.5 and right > notchLeft + 0.5, right - left
end
local function StartAt(row, lane, list, fit)
	lane.current.fit = fit
	Start(lane, lane.current)
	lane.left, lane.right, lane.top, lane.wordsLeft, lane.wordsRight = ns.CardSpan(lane.frame)
	Lay(row, list)
end
function ShrinkToFit(row, lane, list)
	local width, screenHeight = ns.CoverSize()
	local gap = math.max(ROW_GAP_MIN, width * ROW_GAP)
	local notchLeft, notchRight = NotchInWay(row, list, gap)
	if not notchLeft then return end
	local under, words = UnderNotch(lane, notchLeft, notchRight)
	if not under then return end
	local cue, card = lane.frame.cue, lane.current
	local least = screenHeight * FIT_MIN
	local leftRoom, rightRoom = notchLeft - ROW_EDGE, width - ROW_EDGE - notchRight
	if Crowds(row, ROW_EDGE, notchLeft, gap) then leftRoom = 0 end
	if Crowds(row, notchRight, width - ROW_EDGE, gap) then rightRoom = 0 end
	local room = math.max(leftRoom, rightRoom)
	for _ = 1, FIT_TRIES do
		-- (Still not clear though it'd fit: nothing smaller would help.)
		local fit = room / words
		local size = cue.barSize
		if size and lane.top then
			local _, _, bottom = ns.NotchRect()
			local below = (lane.top + size / 2 - bottom) * 2 / size -- (the words round the bar's middle)
			if below > fit and words * below <= width - ROW_EDGE * 2 then fit = below end
		end
		if fit >= 1 or not size or math.floor(size * fit) < least then break end
		StartAt(row, lane, list, (card.fit or 1) * fit)
		if not NotchInWay(row, list, gap) then return end -- (smaller, it starts below the notch)
		under, words = UnderNotch(lane, notchLeft, notchRight)
		if not under then return end
	end
	if card.fit then StartAt(row, lane, list, nil) end
end
-- ...and said: Inspect's note, and its sound.
local function Announce(slot, card)
	Note(card, L["shown"], "on", card.afterFight and L["Held through a fight, shown once it was over"]
		or (card.queuedAt and L["Waited for the card before it to finish"]) or L["Its moment came"])
	-- (Its own sound, or its event's rules: CombatSoundRules.lua.)
	-- (Not with its sound off, nor with another spot's card up: the
	-- first one's sound only, so a fight's burst of cards doesn't stack them.)
	if not ns.CardPartOff(card.id, "sounds") and not OthersUp(slot) then
		if card.sound then pcall(card.sound) elseif ns.PlayCardCueSound then pcall(ns.PlayCardCueSound, card.id) end
	end
end
function Show(slot, card)
	card.fit = nil
	Start(slot, card)
	if slot.row then Arrange(slot.row, slot) end
	Announce(slot, card)
end
-- card beside the ones up in row, in lane (free) if it fits: true. Else put
-- away unseen, nothing moved: false, and (skip: a lane up it would replace)
-- whether it would fit in skip's place. instead: only that asked, never
-- beside (its own event's card up: it replaces that one).
-- (A no room is kept till a row is laid out again: the same card again (a
-- fight's run of the same red line) isn't drawn, measured and put away each
-- time, nor logged. Checkup 2026-12-10.)
local function Beside(row, lane, card, skip, instead)
	local width = ns.CoverSize()
	local look = card.look or ns.CardLook(card.id)
	local name, sub = card.name, card.sub
	local plain = not (issecretvalue and (issecretvalue(name) or issecretvalue(sub)))
	local tried = row.tried
	if plain and tried.at == rowsLaid and tried.id == card.id and tried.name == name and tried.sub == sub
		and tried.look == look and tried.width == width and tried.skip == skip and tried.instead == instead then
		return false, tried.without
	end
	card.fit = nil
	Start(lane, card)
	local fits = not instead and Arrange(row, lane, true)
	local without
	if not fits and skip then without = FitsWithout(row, skip) end
	-- (Each try in the log, its row's spans: why one did or didn't go beside.
	-- Once per card that comes to a busy place and row laid out.)
	local spans = ""
	for _, other in ipairs(instead and row.probe or row.list) do
		spans = spans .. (" %s %.0f-%.0f"):format(other.current and other.current.id or other.key or "?",
			other.left or -1, other.right or -1)
	end
	ns.Log("card", ("%s beside the cards up in %s: %s;%s, screen %.0f%s"):format(card.id, row.spot,
		instead and "replaces its own" or fits and "fits" or "no room", spans, width,
		skip and (" (in %s's place: %s)"):format(tostring(skip.current and skip.current.id),
			without and "fits" or "no room") or ""))
	if fits then
		Announce(lane, card)
		return true
	end
	lane.current, card.spot = nil, row.spot
	if lane.frame and ns.ClearCard then ns.ClearCard(lane.frame) end
	if plain then
		tried.at, tried.id, tried.name, tried.sub, tried.look = rowsLaid, card.id, name, sub, look
		tried.width, tried.skip, tried.instead, tried.without = width, skip, instead, without
	end
	return false, without
end
-- The card done (or cut short): the next one waiting in its spot, if not
-- waiting too long (one held through a fight waits its turn however long).
-- In a row: beside the cards still up if it fits, else it waits on for the
-- next to go; the rest stay where they are.
function Next(slot)
	slot.current = nil
	local row = slot.row
	if row then rowsLaid = rowsLaid + 1 end -- (a card gone: what fits now is asked anew)
	local waiting = row and row.lanes[1].waiting or slot.waiting
	while #waiting > 0 do
		local card = waiting[1]
		-- (A now card: only the quick cut it cut in on, never longer than the
		-- game's own line stays, 2 s.)
		local event = BY_ID[card.id]
		local maxWait = event and event.now and NOW_MAX or WAIT_MAX
		if card.afterFight or GetTime() - card.at <= maxWait then
			if row and RowBusy(row) then
				table.remove(waiting, 1)
				if Beside(row, slot, card) then return end
				table.insert(waiting, 1, card)
				break
			end
			table.remove(waiting, 1)
			Show(slot, card)
			return
		end
		table.remove(waiting, 1)
		Note(card, L["dropped"], "off", L["It waited too long behind other cards"])
	end
	-- (A card going leaves the ones still up where they are: they slid as it
	-- faded out. Laid out again only when the row is empty of cards, or as
	-- the next card or line comes.)
	if row then
		local up = false
		for _, lane in ipairs(row.lanes) do
			if lane.current then up = true break end
		end
		if up then slot.shift = 0 else Arrange(row) end
	end
end

-- Cards held through a fight (its In a fight: Wait till after), the newest
-- of each event's: they show CALM_AFTER seconds out of it, so a feign death
-- or vanish straight back into the fight holds them on. fightAt: the last
-- moment seen in one.
local held, fightAt, checking = {}, -math.huge, false
local function Fighting()
	if (InCombatLockdown and InCombatLockdown()) or ns.Flag(UnitAffectingCombat("player")) then
		fightAt = GetTime()
		return true
	end
	return false
end
-- In a fight, or not yet CALM_AFTER seconds out of one.
local function Unsettled()
	return Fighting() or GetTime() - fightAt < CALM_AFTER
end
local function Release()
	local list = {}
	for id, card in pairs(held) do
		held[id] = nil
		if GetTime() - card.heldAt <= HELD_MAX then
			list[#list + 1] = card
		else
			Note(card, L["dropped"], "off", L["The fight went on too long for it"])
		end
	end
	-- (The most important first, the rest waiting behind it in turn.)
	table.sort(list, function(a, b) return BY_ID[a.id].priority > BY_ID[b.id].priority end)
	for _, card in ipairs(list) do
		card.afterFight = true
		ns.Cards.Fire(card.id, card)
	end
end
local function Check()
	checking = false
	if not next(held) then return end
	-- (Event audit 2026-12-07: in a fight it waits for the fight's end, not a
	-- 1 s look: PLAYER_REGEN_ENABLED below checks again (fights:OnEvent). Out
	-- of one, one timer for the calm's end: a known time, no event for it.
	-- Only the combat flag on with no lockdown (no PLAYER_REGEN_ENABLED to
	-- come for sure): its 1 s look as before.)
	if Fighting() then
		if not (InCombatLockdown and InCombatLockdown()) then
			checking = true
			C_Timer.After(1, Check)
		end
		return
	end
	local wait = CALM_AFTER - (GetTime() - fightAt)
	if wait > 0 then
		checking = true
		C_Timer.After(math.max(wait, 0.1), Check)
	else
		Release()
	end
end
local fights = CreateFrame("Frame")
fights:RegisterEvent("PLAYER_REGEN_ENABLED")
fights:SetScript("OnEvent", function()
	fightAt = GetTime()
	if next(held) and not checking then Check() end
end)

-- Waits another addon's support adds (Support/): fn(id, card) gives why the
-- card waits now (another addon's own title on screen), or nil.
local cardWaits, CARD_WAIT_MAX = {}, 8
function ns.AddCardWait(fn)
	cardWaits[#cardWaits + 1] = fn
end

-- Its look in a letterbox bar, with No letterbox: Don't show, and no
-- letterbox up: no card.
local function NoBar(id, card)
	local look = card and card.look or ns.CardLook(id)
	return look.combatBarFallback == "none" and (look.combatPlace == "top" or look.combatPlace == "bottom")
		and not (ns.LetterboxUp and ns.LetterboxUp()) or false
end
-- (Asked by the ones firing a card by force, or skipping the game's own for it.)
ns.Cards.NoBar, ns.Cards.Unsettled = NoBar, Unsettled
-- Why an event's card can't show here and now, or nil: Cinematic stopped for
-- the session, its row or Show in row, its look's letterbox bar with none up.
-- Fire's own refusals, asked before firing (ZoneCard.lua: the game's zone
-- name shows in place of a card kept away here. Not a fight's In a fight
-- row, nor another addon's wait: Fire's alone).
function ns.Cards.Refusal(id, card)
	if ns.IsSuspended() then return L["Cinematic is stopped for this session: /cine resume starts it again."] end
	local allowed, why = ns.CardAllowed(id)
	if not allowed then return why or L["Its Show in row says not here and now"] end
	if NoBar(id, card) then
		return L["It goes in the letterbox's bar, and no letterbox is up (No letterbox: Don't show)"]
	end
	return nil
end

-- An event's card: card { name, sub, meta, picture..., sound = function()
-- played with it, delay = seconds before it fires, edge and cine for a
-- fight's }. force: whatever the page says (a Test, or already asked:
-- ns.CardAllowed). True if it shows or waits to.
function ns.Cards.Fire(id, card, force)
	local event = BY_ID[id]
	if not (event and card) then return false end
	if card.delay and card.delay > 0 then
		local delay = card.delay
		card.delay = nil
		C_Timer.After(delay, function() ns.Cards.Fire(id, card, force) end)
		return true
	end
	card.id, card.forced = id, force and true or nil
	if not force then
		-- (Cinematic stopped for the session, ns.Suspend: no card, nor its sound.
		-- A fight's card and its cue played after a stop: the simprobe run,
		-- 2026-12-01. A Test from its page still shows.)
		if ns.IsSuspended() then
			Note(card, L["skipped"], "off", L["Cinematic is stopped for this session: /cine resume starts it again."])
			return false
		end
		local allowed, why, yield = ns.CardAllowed(id, card.edge)
		if not allowed then
			Note(card, L["skipped"], yield and "held" or "off", why)
			return false
		end
		-- (Something else on screen it would land on: it waits, asked again
		-- every half second, for at most CARD_WAIT_MAX seconds in all.)
		card.waitStart = card.waitStart or GetTime()
		local waited = GetTime() - card.waitStart
		-- (A now card never waits for another addon: the game's line is left.)
		if event.now then
			for _, wait in ipairs(cardWaits) do
				local ok, reason = pcall(wait, id, card)
				if ok and reason then
					Note(card, L["skipped"], "off", reason)
					return false
				end
			end
		elseif waited < CARD_WAIT_MAX then
			for _, wait in ipairs(cardWaits) do
				local ok, reason = pcall(wait, id, card)
				if ok and reason then
					if not card.waitNoted then
						card.waitNoted = true
						Note(card, L["waiting"], "held", reason)
						ns.Log("card", ("%s waits: %s"):format(id, tostring(reason)))
					end
					C_Timer.After(0.5, function() ns.Cards.Fire(id, card, force) end)
					return true
				end
			end
		end
		-- (The wait over, or given up: said once, on its way to show.)
		if card.waitNoted and not card.waitDone then
			card.waitDone = true
			ns.Log("card", ("%s: waited %.1f s, %s"):format(id, waited,
				waited < CARD_WAIT_MAX and "shows now" or "gave up waiting, shows anyway"))
		end
	end
	-- (In a bar, No letterbox: Don't show, and no letterbox up: none.)
	if not force and NoBar(id, card) then
		Note(card, L["skipped"], "off", L["It goes in the letterbox's bar, and no letterbox is up (No letterbox: Don't show)"])
		return false
	end
	-- (In a fight or just out of one: shown now, held till after, or not at all.)
	local inFight = not force and not card.afterFight and event.inFight and ns.db["cardFight_" .. id]
	if inFight and inFight ~= "show" and Unsettled() then
		if inFight ~= "wait" then
			Note(card, L["skipped"], "off", L["In a fight: its In a fight is set to Don't show"])
			return false
		end
		card.id, card.heldAt = id, GetTime()
		held[id] = card
		Note(card, L["held"], "held", L["In a fight: its In a fight is set to Wait till after"])
		if not checking then Check() end
		return true
	end
	card.id, card.priority, card.at = id, event.priority, GetTime()
	-- (Its spot: what's playing there is all it waits for or cuts in on.)
	local slot = Slot(SpotOf(id, card))
	card.spot = slot.spot
	local row = RowOf(slot.spot)
	local noRoom = false
	if row then
		-- (A bar's row: its own event's card up there is the one it replaces;
		-- else beside the cards up if it fits; else the least important one
		-- up is the one it cuts in on or waits for.)
		local same, least
		for _, lane in ipairs(row.lanes) do
			local up = lane.current
			if up and up.id == id then same = lane break end
			if up and (not least or up.priority < least.current.priority) then least = lane end
		end
		if not (same or least) then
			Show(row.lanes[1], card)
			return true
		end
		-- (It cuts in only if it fits in the row in the place of the one it
		-- cuts: else that one vanished early and it never showed, waiting
		-- behind the rest of the row till dropped. Checkup 2026-12-10. Asked
		-- only when it would cut, with a lane free to draw it in; its own
		-- event's card the only one up, it always fits.)
		local victim = same or least
		local cuts = not (victim.current.priority > card.priority or card.afterFight)
		local free = (not same or cuts) and FreeLane(row)
		if free then
			local others = false
			for _, lane in ipairs(row.lanes) do
				if lane ~= victim and lane.current then others = true break end
			end
			if not same then
				local fits, without = Beside(row, free, card, cuts and others and victim or nil)
				if fits then return true end
				noRoom = cuts and others and not without
			elseif others then
				local _, without = Beside(row, free, card, victim, true)
				noRoom = not without
			end
		end
		slot = victim
		card.spot = slot.spot
	end
	local current, waiting, screen = slot.current, row and row.lanes[1].waiting or slot.waiting, slot.frame
	-- (A more important one playing, or this one held through a fight, or no
	-- room for it in the row: it waits, in place of one of its own.)
	if current and (current.priority > card.priority or card.afterFight or noRoom) then
		local playing = BY_ID[current.id]
		local why = noRoom and L["No room for it beside the cards up in its bar"]
			or L["%s is playing, and it comes first"]:format(L[playing and playing.name or "Card"])
		-- (A now card doesn't wait its turn: left to the game.)
		if event.now then
			Note(card, L["skipped"], "off", why)
			return false
		end
		for i = #waiting, 1, -1 do
			if waiting[i].id == id then table.remove(waiting, i) end
		end
		waiting[#waiting + 1] = card
		card.queuedAt = GetTime()
		if not card.afterFight then Note(card, L["waiting"], "held", why) end
		return true
	end
	-- (One playing: it fades out quickly first, then this one shows.)
	if current and screen and screen:GetScript("OnUpdate") then
		-- (A now card waiting on that cut would be pushed behind this one:
		-- dropped instead, its moment gone.)
		for i = #waiting, 1, -1 do
			local other = BY_ID[waiting[i].id]
			if waiting[i].id == id or (other and other.now) then table.remove(waiting, i) end
		end
		table.insert(waiting, 1, card)
		card.outcome, card.why = "shows next", "the card up now fades out first" -- (for the log)
		ns.CutCard(screen)
		return true
	end
	Show(slot, card)
	return true
end

-- The main spot's card on screen now (or nil) and those waiting behind it,
-- in turn (Zone, Discovered...: ZoneCard.lua's and the flights' "is mine
-- still up"). card: that card's own spot's instead. (Don't change them.)
function ns.Cards.Queue(card)
	local slot = card and card.spot and slots[card.spot] or main
	-- (A bar's row keeps its waiting cards in its first lane.)
	return slot.current, slot.row and slot.row.lanes[1].waiting or slot.waiting
end

-- Each spot with a card up or waiting: { spot = { current, waiting } }, the
-- real tables (don't change them), for the Why window and /cine debug cards.
function ns.Cards.Spots()
	return slots
end

-- The card of id's playing now in any spot, or nil.
function ns.Cards.Playing(id)
	for _, slot in pairs(slots) do
		if slot.current and slot.current.id == id then return slot.current end
	end
	return nil
end

-- What's playing now in the spot a card of id's would take (nil: none), and
-- that spot's name: Error messages asks first, as it never waits.
local NO_CARD = {}
function ns.Cards.InSpot(id, card)
	local spot = SpotOf(id, card or NO_CARD)
	local row = rows[spot]
	if row then
		-- (A row: its own event's card up there, else its least important one.)
		local least
		for _, lane in ipairs(row.lanes) do
			local up = lane.current
			if up and up.id == id then return up, spot end
			if up and (not least or up.priority < least.priority) then least = up end
		end
		return least, spot
	end
	local slot = slots[spot]
	return slot and slot.current, spot
end

-- The cards held through a fight now ({ id = card }), and seconds till they
-- show (nil: none held, or still in the fight), for /cine debug cards.
function ns.Cards.Held()
	if not next(held) then return held, nil end
	return held, not Fighting() and math.max(0, CALM_AFTER - (GetTime() - fightAt)) or nil
end

-- An event's card cut short if it's playing, dropped if it's waiting, in
-- whichever spot.
function ns.Cards.Cut(id)
	for _, slot in pairs(slots) do
		local waiting = slot.waiting
		for i = #waiting, 1, -1 do
			if waiting[i].id == id then table.remove(waiting, i) end
		end
		if slot.current and slot.current.id == id then ns.CutCard(slot.frame) end
	end
end

-- (A safety stop: the cards on screen put away, none waiting behind them.
-- Left, one stayed frozen if its drawing was what failed. Audit 2026-11-25.)
ns.OnSafetyStop(function()
	for _, slot in pairs(slots) do
		wipe(slot.waiting)
		slot.current, slot.shift = nil, 0
		if slot.frame and ns.ClearCard then ns.ClearCard(slot.frame) end
	end
	for _, member in pairs(members) do member.shift, member.blocked = 0, false end
	rowsLaid = rowsLaid + 1
end)

-- The main spot's card playing now ({ id, name... }), for Inspect (Why.lua).
-- The bars' spots: ns.Cards.Spots, ns.Cards.Playing.
function ns.Cards.Current()
	return main.current
end

-- A line of another file's that sits in a bar's place with the cards (the
-- Sleeping bag line), joining its row: key, the row's spot ("top_center"),
-- and span() giving its left and right on the screen as if unmoved (nil:
-- not drawn yet). Made once.
function ns.Cards.RowMember(key, spot, span)
	if members[key] then return end
	local member = { key = key, spot = spot, Span = span, on = false, since = 0, shift = 0, blocked = false }
	members[key] = member
	local row = RowOf(spot)
	row.members[#row.members + 1] = member
end
-- The line up in its place (on), or not: the row laid out again on a change.
function ns.Cards.RowJoin(key, on)
	local member = members[key]
	on = on and true or false
	if not member or member.on == on then return end
	member.on, member.since = on, GetTime()
	if not on then member.shift, member.blocked = 0, false end
	Arrange(RowOf(member.spot))
end
-- Its size changed (new words): the row laid out again.
function ns.Cards.RowChanged(key)
	local member = members[key]
	if member and member.on then Arrange(RowOf(member.spot)) end
end
-- Where the line goes: its shift aside, and whether it's put away for now
-- (no room beside the cards).
function ns.Cards.RowShift(key)
	local member = members[key]
	if not member then return 0, false end
	return member.shift, member.blocked
end
-- Whether the main spot's card plays in a top bar of its own (no letterbox
-- up), in its middle, or the end at says ("left", "right"): a line there
-- gives way to it.
function ns.Cards.TopMiddleCard(at)
	local cue = main.current and main.frame and main.frame.cue
	if not (cue and cue.barSide == "TOP" and cue.look) then return false end
	local align = cue.look.combatAlign
	return ((align == "left" or align == "right") and align or "center") == (at or "center")
end

-- Each event's made-up card, for the Test buttons and the previews: each
-- file hearing an event puts its own in (ns.CardSamples[id] = function()).
ns.CardSamples = ns.CardSamples or {}
local samples = ns.CardSamples
samples.combatIn = function()
	return { name = ns.CardWords("combatTextIn"),
		sound = function() ns.PlayCombatCueSound("enter") end }
end
samples.combatPvp = function()
	return { name = ns.CardWords("combatTextPvp"),
		sound = function() ns.PlayCombatCueSound("enter") end }
end
samples.combatOut = function()
	return { name = ns.CardWords("combatTextOut"),
		sound = function() ns.PlayCombatCueSound("leave") end }
end
samples.boss = function()
	local card = ns.BossSampleCard()
	card.sound = function() ns.PlayCombatCueSound("enter") end
	return card
end

-- Each souls event's words to pick from, in its Settings tab's order (%s:
-- its name in capitals; the first one's while it isn't known).
ns.SOULS_WORDS = {
	bossDown = { { "victory", "VICTORY ACHIEVED" }, { "vanquished", "FOE VANQUISHED" },
		{ "felled", "ENEMY FELLED" }, { "named", "%s FELLED" } },
	felled = { { "felled", "ENEMY FELLED" }, { "vanquished", "FOE VANQUISHED" }, { "named", "%s FELLED" } },
	revived = { { "restored", "VITALITY RESTORED" }, { "returned", "RETURNED FROM DEATH" } },
}
-- A souls event's words (great: a raid's or world boss's, ENEMY FELLED
-- growing to GREAT ENEMY FELLED), and whether the name's in them.
function ns.SoulsWords(id, name, great)
	local db = ns.GetDB() or DEFAULTS
	local pick = db[id .. "Words"]
	if pick == "custom" then
		local own = type(db[id .. "Text"]) == "string" and db[id .. "Text"]:match("^%s*(.-)%s*$") or ""
		if own ~= "" then return own, false end
	end
	local list = ns.SOULS_WORDS[id]
	local words = list[1][2]
	for _, entry in ipairs(list) do
		if entry[1] == pick then words = entry[2] end
	end
	if words:find("%s", 1, true) then
		if name and name ~= "" then return L[words]:format(name:upper()), true end
		words = list[1][2]
	end
	if great and words == "ENEMY FELLED" then words = "GREAT ENEMY FELLED" end
	return L[words], false
end

-- A win's (or lost: a loss's) card as a souls banner if its event says so
-- (its Settings tab's Banner): words big, its own small line under them, in
-- the Victory style's look (Death's for a loss).
function ns.SoulsCard(id, card, words, lost)
	if (ns.GetDB() or DEFAULTS)["cardSouls_" .. id] ~= "souls" then return card end
	card.name, card.meta = L[words], nil
	card.look = ns.CardStyleCardLook(lost and "death" or "victory", id)
	return card
end

-- The Duel card at a moment: "ask" (you challenge), "asked" (you're
-- challenged), "start", "won" or "lost". other: the other duelist's name
-- (nil: not known); fled: the loser ran.
local DUEL_MOMENT = { ask = "cardDuelAsk", asked = "cardDuelAsked", start = "cardDuelStart", won = "cardDuelResult",
	lost = "cardDuelResult" }
ns.DUEL_MOMENT = DUEL_MOMENT
-- (Each with its moment's sound: its rule on the Sounds tab.)
function ns.DuelCard(moment, other, fled)
	local name = other or L["Duel"]
	local card
	if moment == "ask" then
		card = { name = name, sub = L["You challenge them to a duel"] }
	elseif moment == "asked" then
		card = { name = name, sub = L["Challenges you to a duel"] }
	elseif moment == "start" then
		local me = UnitName("player") or ""
		card = { name = other and L["%s vs %s"]:format(me, other) or me, sub = ns.CardWords("duelTextStart") }
	elseif moment == "won" then
		card = { name = ns.CardWords("duelTextWon"),
			sub = fled and L["%s fled"]:format(name) or L["Over %s"]:format(name) }
	else
		card = { name = ns.CardWords("duelTextLost"),
			sub = fled and L["You fled from %s"]:format(name) or L["By %s"]:format(name) }
	end
	if moment == "won" then
		ns.SoulsCard("duel", card, "VICTORY ACHIEVED")
	elseif moment == "lost" then
		ns.SoulsCard("duel", card, "DEFEATED", true)
	end
	card.sound = function() ns.PlayCardCueSound("duel", moment) end
	return card
end
-- (Made up: your target's name if it's a player.)
local function SampleRival()
	local other = UnitExists("target") and UnitIsPlayer("target") and UnitName("target") or "Unholy"
	if issecretvalue and issecretvalue(other) then other = "Unholy" end
	return other
end
samples.duel = function() return ns.DuelCard("won", SampleRival()) end

-- A card with moments plays each in turn on its Test (the Duel card's).
ns.CardSequences = {}
ns.CardSequences.duel = function()
	local other = SampleRival()
	local list = {}
	for _, moment in ipairs({ "ask", "asked", "start", "won", "lost" }) do
		list[#list + 1] = ns.DuelCard(moment, other)
	end
	return list
end

function ns.CardSample(id)
	local make = samples[id]
	return make and make() or { name = L[BY_ID[id] and BY_ID[id].name or "Cards"] }
end

-- Test: an event's made-up card on your screen now, whatever the page says.
-- A card with moments plays each in turn, its hold and 2 seconds apart; its
-- Test again meanwhile stops it (ns.CardTestRunning: its button says Stop).
local testRun
function ns.CardTestRunning(id)
	if id == "sleepBag" then return ns.SleepBagTestRunning ~= nil and ns.SleepBagTestRunning() end
	return testRun ~= nil and testRun.id == id
end
function ns.CardTest(id)
	-- (Sleeping bag's: a made-up stay in the bag on its own line, SleepingBag.lua.)
	if id == "sleepBag" then
		if ns.SleepBagTest then ns.SleepBagTest() end
		return
	end
	local sequence = ns.CardSequences[id]
	if testRun then
		local was = testRun.id
		testRun.stopped, testRun = true, nil
		ns.Cards.Cut(was)
		if was == id then return end
	end
	-- (Flight departure's Test plays its progress line too, on a made-up flight: FlightLine.lua.)
	if (id == "departure" or id == "boatDeparture") and ns.FlightLineTest then ns.FlightLineTest(id) end
	if not sequence then
		ns.Cards.Fire(id, ns.CardSample(id), true)
		return
	end
	local run, list, i = { id = id }, sequence(), 0
	testRun = run
	local function Step()
		if run.stopped then return end
		i = i + 1
		if not list[i] then
			testRun = nil
			return
		end
		ns.Cards.Fire(id, list[i], true)
		C_Timer.After((tonumber(ns.CardLook(id).combatHoldIn) or 3) + 2, Step)
	end
	Step()
end

-- Battle Vision's and Story Vision's settings, onto the Cards page's: their
-- switches into the rows' ticks, their Show in rows to the rows', and each
-- look setting you'd changed onto its event (the font, outline and shadow
-- Story Vision's moments shared, onto the base look: ns.SpreadCardBase
-- moves them onto the events after). t: the saved
-- settings, or a saved profile (only what it has); main: the saved ones.
local OLD_LOOKS = {
	combatIn = { Place = { "combatPlace", "top" }, BarScale = { "combatBarScale", 0.62 },
		Align = { "combatAlign", "center" }, Style = { "combatStyle", "title" }, Anim = { "combatAnim", "fade" },
		BarFallback = { "combatBarFallback", "bar" }, Font = { "combatFont", "general" }, Size = { "combatSize", 34 },
		Outline = { "combatOutline", -1 }, Shadow = { "combatShadow", "general" },
		OutlineRGB = { "combatOutline", { 0, 0, 0 } }, RGB = { "combatIn", { 0.89, 0.13, 0.22 } },
		Hold = { "combatHoldIn", 1 }, Pulse = { "combatPulseIn", 0.03 },
		PulseRGB = { "combatPulseIn", { 0.89, 0.79, 0.34 } }, IconShow = { "combatIconShowIn", false },
		Icon = { "combatIconIn", "Interface\\Icons\\Ability_DualWield" } },
	combatOut = { Place = { "combatPlace", "top" }, BarScale = { "combatBarScale", 0.62 },
		Align = { "combatAlign", "center" }, Style = { "combatStyle", "title" }, Anim = { "combatAnim", "fade" },
		BarFallback = { "combatBarFallback", "bar" }, Font = { "combatFont", "general" }, Size = { "combatSize", 34 },
		Outline = { "combatOutline", -1 }, Shadow = { "combatShadow", "general" },
		OutlineRGB = { "combatOutline", { 0, 0, 0 } }, RGB = { "combatOut", { 0.49, 0.67, 0.73 } },
		Hold = { "combatHoldOut", 1 }, Pulse = { "combatPulseOut", 0.01 },
		PulseRGB = { "combatPulseOut", { 0.49, 0.67, 0.73 } }, IconShow = { "combatIconShowOut", false },
		Icon = { "combatIconOut", 132320 } },
	boss = { Place = { "combatBossPlace", "third" }, BarScale = { "combatBossBarScale", 0.62 },
		Align = { "combatBossAlign", "center" }, Style = { "combatBossStyle", "chapter" },
		Anim = { "combatBossAnim", "track" }, BarFallback = { "combatBossBarFallback", "third" },
		Font = { "combatBossFont", "general" }, Size = { "combatBossSize", 44 }, Outline = { "combatBossOutline", -1 },
		Shadow = { "combatBossShadow", "general" }, OutlineRGB = { "combatBossOutline", { 0, 0, 0 } },
		RGB = { "combatBoss", { 0.85, 0.71, 0.35 } }, Hold = { "combatBossHold", 2.5 }, Pulse = { "combatBossPulse", 0 },
		PulseRGB = { "combatBossPulse", { 0.85, 0.71, 0.35 } }, IconShow = { "combatBossIconShow", false },
		Icon = { "combatBossIcon", "Interface\\TargetingFrame\\UI-TargetingFrame-Skull" } },
	zone = { Place = { "storyZonePlace", "third" }, Align = { "storyZoneAlign", "center" },
		Style = { "storyZoneStyle", "chapter" }, Anim = { "storyZoneAnim", "track" }, Size = { "storyZoneSize", 36 },
		Hold = { "storyZoneHold", 3 }, RGB = { "storyZone", { 1, 0.82, 0 } }, IconShow = { "storyZoneIcon", false } },
	login = { Place = { "storyRecapPlace", "third" }, Align = { "storyRecapAlign", "center" },
		Style = { "storyRecapStyle", "chapter" }, Anim = { "storyRecapAnim", "type" }, Size = { "storyRecapSize", 30 },
		Hold = { "storyRecapHold", 10 }, RGB = { "storyRecap", { 0.85, 0.78, 0.6 } },
		IconShow = { "storyRecapBook", false } },
	time = { Hold = { "storyTimeHold", 4 }, RGB = { "storyTime", { 1, 0.86, 0.6 } } },
	attack = { Hold = { "storyAttackHold", 4 }, RGB = { "storyAttack", { 1, 0.3, 0.2 } } },
	death = { Hold = { "storyBannerHold", 4 }, RGB = { "storyBanner", { 0.72, 0.11, 0.14 } } },
	[""] = { Font = { "storyFont", "general" }, Outline = { "storyOutline", -1 }, Shadow = { "storyShadow", "general" },
		OutlineRGB = { "storyOutline", { 0, 0, 0 } } },
}
-- (A color's three settings: the old ones' prefix and R, G, B; new ones' names.)
local TRIPLES = { RGB = { "R", "G", "B" }, OutlineRGB = { "OutlineR", "OutlineG", "OutlineB" },
	PulseRGB = { "PulseR", "PulseG", "PulseB" } }
local OLD_ROWS = { ["vision:combat"] = { "combatIn", "combatOut" }, ["vision:boss"] = { "boss" } }
local STORY_ROWS = { "storyRecap", "storyZoneCard", "timeOfDayMessage", "timeOfDayChange", "chatAttackAlert",
	"cardDeathOn" }

function ns.MigrateCards(t, main)
	-- Each look setting changed from its old default: onto the event (or the
	-- base look).
	for id, olds in pairs(OLD_LOOKS) do
		local suffix = id ~= "" and "_" .. id or ""
		for name, old in pairs(olds) do
			local triple = TRIPLES[name]
			if triple then
				local values, changed = {}, false
				for i, channel in ipairs({ "R", "G", "B" }) do
					values[i] = t[old[1] .. channel]
					if values[i] ~= nil and values[i] ~= old[2][i] then changed = true end
				end
				if changed then
					for i, field in ipairs(triple) do
						if values[i] ~= nil then t["card" .. field .. suffix] = values[i] end
					end
				end
			else
				local value = t[old[1]]
				if value ~= nil and value ~= old[2] then
					-- (Last time under the zone name: a place of its own then; now a tick.)
					if name == "Place" and value == "zone" then
						t.storyRecapUnder = true
					else
						t["card" .. name .. suffix] = value
					end
				end
			end
		end
	end
	-- Battle Vision's Show in rows, each onto its events'; its Always too.
	for old, ids in pairs(OLD_ROWS) do
		for _, list in pairs(t) do
			if type(list) == "table" and list[old] ~= nil then
				for _, id in ipairs(ids) do list[ROW .. id] = list[old] end
			end
		end
	end
	if t.combatAlways ~= nil then
		t.cardAlways_combatIn, t.cardAlways_combatOut = t.combatAlways, t.combatAlways
	end
	if t.combatBossAlways ~= nil then t.cardAlways_boss = t.combatBossAlways end
	-- The death banner's None: its row unticked (its words as they were, else YOU DIED).
	if t.deathBannerStyle ~= nil then
		t.cardDeathOn = t.deathBannerStyle ~= "none"
		if t.deathBannerStyle == "none" then t.deathBannerStyle = "youdied" end
	end
	if not main then return end
	-- The two pages' switches: Battle Vision's into its rows' ticks, Story
	-- Vision's into its; the page on if either was.
	local battle, story = t.combatVision == true, t.storyVision ~= false
	if not battle then
		t.combatOnEnter, t.combatOnLeave, t.cardBossOn = false, false, false
	else
		if t.combatOnEnter == nil then t.combatOnEnter = true end
		if t.combatOnLeave == nil then t.combatOnLeave = true end
		t.cardBossOn = t.combatBossPull ~= false or t.combatBossTarget == true or t.combatBossNear == true
	end
	if not story then
		for _, key in ipairs(STORY_ROWS) do t[key] = false end
	end
	t.cards = battle or story
end

-- Entering and Leaving combat were one Combat card for a while (1.9.12),
-- going in and coming out its ticks (combatOnEnter, combatOnLeave); two
-- again. Its look, starting style, Always and Show in rows onto both
-- (Leaving's starting style stays Respite unless Combat's was changed); its
-- row and ticks onto their rows' ticks. t: the saved settings or a saved
-- profile (only what it has; raw).
function ns.SplitCombatCard(t)
	local function Copy(old, inKey, outKey)
		local value = rawget(t, old)
		if value == nil then return end
		if rawget(t, inKey) == nil then t[inKey] = value end
		if outKey and rawget(t, outKey) == nil then t[outKey] = value end
		t[old] = nil
	end
	for _, field in ipairs(FIELDS) do
		Copy(Key(field[1], "combat"), Key(field[1], "combatIn"), Key(field[1], "combatOut"))
	end
	local base = rawget(t, "cardBase_combat")
	Copy("cardBase_combat", "cardBase_combatIn", base ~= "combat" and "cardBase_combatOut" or nil)
	Copy("cardAlways_combat", "cardAlways_combatIn", "cardAlways_combatOut")
	for _, list in pairs(t) do
		if type(list) == "table" and list[ROW .. "combat"] ~= nil then
			local value = list[ROW .. "combat"]
			if list[ROW .. "combatIn"] == nil then list[ROW .. "combatIn"] = value end
			if list[ROW .. "combatOut"] == nil then list[ROW .. "combatOut"] = value end
			list[ROW .. "combat"] = nil
		end
	end
	-- (Its ticks were on to start with; the rows start off.)
	local on, enter, leave = rawget(t, "cardCombatOn"), rawget(t, "combatOnEnter"), rawget(t, "combatOnLeave")
	if on == true then
		t.combatOnEnter, t.combatOnLeave = enter ~= false, leave ~= false
	elseif on == false then
		t.combatOnEnter, t.combatOnLeave = false, false
	elseif enter ~= nil or leave ~= nil then
		t.combatOnEnter, t.combatOnLeave = nil, nil
	end
	t.cardCombatOn = nil
end

-- The Default style (the base look, on the Style tab until 1.9.13) is gone
-- from the page, and the Lower third is a style of its own: each card's
-- setting that would look different now (one it took from the Default
-- style, changed or not) becomes its own, so nothing does; the base look
-- back at its defaults, and a starting style of "default" the Lower third.
-- t: the saved settings, a saved profile or an imported one (only what it
-- has; raw).
local OLD_OWN = { cardOutline_zone = 0 } -- (own settings' old defaults: a profile without one had that)
function ns.SpreadCardBase(t)
	local function Get(key)
		local value = rawget(t, key)
		if value == nil then return DEFAULTS[key] end
		return value
	end
	for _, event in ipairs(EVENTS) do
		local baseKey = "cardBase_" .. event.id
		local base = Get(baseKey)
		-- (A subzone following the zone: it gets it from there.)
		if not (event.parent and base == "follow") then
			-- (Before: the Default style's ("default", "third" for a while) had no
			-- look of its own: the base look's.)
			local was = (base ~= "default" and base ~= "third" and STYLE_BY_ID[base]) and STYLE_BY_ID[base].look or {}
			local now = STYLE_BY_ID[base == "default" and "third" or base]
			now = now and now.look or {}
			for _, field in ipairs(FIELDS) do
				local name = field[1]
				local own = rawget(t, Key(name, event.id))
				if own == nil then own = OLD_OWN[Key(name, event.id)] or DEFAULTS[Key(name, event.id)] end
				if own == nil or own == "default" then
					local before = was[name]
					if before == nil then before = Get(Key(name)) end
					local after = now[name]
					if after == nil then after = DEFAULTS[Key(name)] end
					if before ~= after then t[Key(name, event.id)] = before end
				end
			end
		end
		if base == "default" then t[baseKey] = "third" end
	end
	-- (The zone's no outline, its own for a while: the Lower third's now.)
	local zoneOutline = rawget(t, "cardOutline_zone")
	if zoneOutline == nil then zoneOutline = OLD_OWN.cardOutline_zone end
	if zoneOutline == 0 and Get("cardBase_zone") == "third" then t.cardOutline_zone = nil end
	for _, field in ipairs(FIELDS) do t[Key(field[1])] = nil end
end
end) -- (ns.Module "visions")
