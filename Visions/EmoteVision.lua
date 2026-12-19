-- Emote Vision: when someone buffs you, brings you back to life, emotes at
-- you, summons you, trades with you, levels up in your group, or you clear a
-- dungeon or finish a duel, a small card shows who it was and what they did,
-- with up to three emotes to answer in one click (each moment's picked on
-- its page: /thank, /bow, the same emote back...). It never shows in a
-- fight: a moment from one waits for the fight to end and is dropped if it's
-- grown old by then. One card at a time, the rest queued; repeats from the
-- same person (the same moment) ignored for a while, so a raid's buffer
-- doesn't flood you. Its look follows Visions Style (font, outline, shadow,
-- border). Its pages are at the bottom.

local _, ns = ...
local CreateFrame, hooksecurefunc, C_Timer = ns.TimedFile("Visions/EmoteVision.lua")
-- (Its Nameplates tab off with Emote Vision, whichever parts load: the switch
-- tree's shape the same. Audit 2026-11-25)
ns.SetPageMaster({ "emoteVisionPlates" }, "emoteVision")
ns.Module("visions", function() -- (the rest of this file: only with Visions loaded, Modules.lua)
local L = ns.L

local DEFAULTS = ns.DEFAULTS
DEFAULTS.emoteVision = false           -- at all (its page's switch)
-- (Each moment's Show in row's Always, emoteVisionAlways<Id>: with the rows, below.)
DEFAULTS.emoteVisionStill = false      -- only while you stand still (moving: it waits)
DEFAULTS.emoteVisionRepeats = true     -- the same person's same moment again ignored...
DEFAULTS.emoteVisionRepeatMins = 1     -- ...for this many minutes
DEFAULTS.emoteVisionGroupBuffs = false -- buffs from your own party or raid ignored (no card)
DEFAULTS.emoteVisionHold = 10          -- seconds a card stays (paused while the mouse is over it)
DEFAULTS.emoteVisionPadGrab = "PADRSTICK" -- gamepad: the button that lets the face buttons pick the card's emotes
DEFAULTS.emoteVisionPlates = true     -- its Nameplates tab (the cards that need a plate: plates = true) at all
-- (Its master: set above ns.Module. Audit 2026-11-25)
DEFAULTS.emoteSettings = true         -- its Settings tab at all (that tab's switch; off: its settings as they start)
DEFAULTS.emoteStyle = true            -- its Look tab at all (that tab's switch; off: the starting look and spot)
DEFAULTS.emoteVisionScale = 1
DEFAULTS.emoteVisionPortrait = true    -- their face (or class icon) on the card
DEFAULTS.emoteVisionPlayerMenu = true  -- an Emote section on a player's right-click menu
DEFAULTS.emoteVisionMenuEmotes = "HELLO,THANK,CHEER,LAUGH" -- ...the ones on it (the rest: More Emotes)
DEFAULTS.emoteVisionSpot = "speech"   -- "speech": just above the lines from behind you (Speech.lua's spot); "own": X, Y
DEFAULTS.emoteVisionX = 0              -- ...own: from the bottom middle of the screen (dragging it with Move)
DEFAULTS.emoteVisionY = 260
-- (The campfire card's: its fire button at the cursor too, Campfire.lua's.)
DEFAULTS.emoteVisionCampfireButton = true
-- (The Camp Benefits card's: a timer in the top bar while you rest by the
-- fire for it, SleepingBag.lua's line.)
DEFAULTS.emoteVisionCampTimer = true
-- (Its look: on Visions Style to start with, StylePages.lua's "emote" prefix.)
DEFAULTS.emoteFont = "general"
DEFAULTS.emoteTextSize = 1
DEFAULTS.emoteOutline = -1
DEFAULTS.emoteShadow = "general"
DEFAULTS.emoteBorder = "general"
DEFAULTS.emoteBorderSize = 1
DEFAULTS.emoteBorderR, DEFAULTS.emoteBorderG, DEFAULTS.emoteBorderB = 0, 0, 0
ns.SHARED_STYLE.emoteFont = { kind = "font", own = "game" }
ns.SHARED_STYLE.emoteOutline = { kind = "outline", own = 0 }
ns.SHARED_STYLE.emoteShadow = { kind = "shadow", own = "game" }
ns.SHARED_STYLE.emoteBorder = { kind = "border", own = "thin" }
ns.SHARED_STYLE.emoteBorderSize = { kind = "borderSize", follows = "emoteBorder" }
for _, channel in ipairs({ "R", "G", "B" }) do
	ns.SHARED_STYLE["emoteBorder" .. channel] = { kind = "border" .. channel, follows = "emoteBorder" }
end

-- The common emotes, the add menu's first list: their tokens (DoEmote) and
-- names. The game says each one's own words in chat. (All the game's, and
-- its voice emotes, come from its own lists: GameEmotes.)
local EMOTES = {
	{ "THANK", "Thank" }, { "BOW", "Bow" }, { "SALUTE", "Salute" }, { "KNEEL", "Kneel" }, { "CURTSEY", "Curtsey" },
	{ "CHEER", "Cheer" }, { "APPLAUD", "Applaud" }, { "CONGRATULATE", "Congratulate" }, { "WAVE", "Wave" },
	{ "HELLO", "Hello" }, { "WELCOME", "Welcome" }, { "BYE", "Bye" }, { "SMILE", "Smile" }, { "GRIN", "Grin" },
	{ "WINK", "Wink" }, { "LAUGH", "Laugh" }, { "GIGGLE", "Giggle" }, { "HUG", "Hug" }, { "KISS", "Kiss" },
	{ "LOVE", "Love" }, { "DANCE", "Dance" }, { "FLEX", "Flex" }, { "ROAR", "Roar" }, { "APOLOGIZE", "Sorry" },
	{ "HIGHFIVE", "High five" },
}
local EMOTE_NAMES = {}
for _, each in ipairs(EMOTES) do EMOTE_NAMES[each[1]] = each[2] end
local SAME = "SAME" -- (in a list: "Same back", the emote they did at you)
local MAX_EMOTES = 6   -- buttons a card can have (three to a row)

-- The game's emotes: every one it has a slash command for (EMOTE<n>_TOKEN
-- and _CMD1, its own numbering: several hundred; the chat menu's Emote list,
-- EmoteList, is only a short pick of them), and its voice ones (the Voice
-- Emote list, TextEmoteSpeechList), each token's command ("/thank", in your
-- language). Made once, when first asked.
local EMOTE_INDEX_MOST = 1000 -- (the numbering has gaps: looked through this far)
local gameEmotes
local function GameEmotes()
	if gameEmotes then return gameEmotes end
	gameEmotes = { text = {}, voice = {}, command = {}, isVoice = {} }
	local last = math.max(tonumber(_G.MAXEMOTEINDEX) or 0, EMOTE_INDEX_MOST)
	for i = 1, last do
		local token = _G["EMOTE" .. i .. "_TOKEN"]
		local command = _G["EMOTE" .. i .. "_CMD1"]
		if type(token) == "string" and type(command) == "string" and not gameEmotes.command[token] then
			gameEmotes.command[token] = command
			gameEmotes.text[#gameEmotes.text + 1] = token
		end
	end
	local voice = _G.TextEmoteSpeechList
	if type(voice) == "table" then
		for _, token in ipairs(voice) do
			if type(token) == "string" then
				gameEmotes.voice[#gameEmotes.voice + 1] = token
				gameEmotes.isVoice[token] = true
			end
		end
	end
	return gameEmotes
end

-- An emote's command ("/thank") and its name on a card's button ("Thank").
local function Command(token)
	return GameEmotes().command[token] or ("/" .. token:lower())
end
local function EmoteName(token)
	if token == SAME then return L["Same back"] end
	if EMOTE_NAMES[token] then return L[EMOTE_NAMES[token]] end
	local word = Command(token):gsub("^/", "")
	return word:sub(1, 1):upper() .. word:sub(2)
end

-- What each emote does, from recording every one of them played at no one
-- (retail, 2026-11-03, /cine debug emotescan): moves your character, makes a
-- sound (voice ones: the game's own list), loops till you move (or
-- CancelEmote), or holds a pose till you /stand or move. Not listed: chat
-- words only. (Another race, or with a target, may differ a little.)
local EMOTE_MOVES, EMOTE_SOUND, EMOTE_LOOPS = {}, {}, {}
for token in ("ANGRY APPLAUD ATTACKMYTARGET BASHFUL BEG BLAME BLUSH BOGGLE BOOP BOW BYE CACKLE CHARGE CHEER " ..
	"CHICKEN CHUCKLE CLAP COMMEND CONFUSED CONGRATULATE COWER CRY CURIOUS CURTSEY DANCE DRINK EAT FLEE FLEX FLIRT " ..
	"FOLLOW FORTHEALLIANCE FORTHEHORDE GASP GIGGLE GLOAT GOLFCLAP GREET GROVEL GROWL GUFFAW HAIL HEALME HELLO " ..
	"HELPME HUZZAH IMPRESSED INCOMING INSULT JOKE KISS KNEEL LAUGH LAYDOWN LEAN LOST MAGNIFICENT MASSAGE MERCY " ..
	"MOURN OBJECT OOM OOPS OPENFIRE PANIC PEER PLEAD POINT PONDER PRAY PROUD PUZZLE QUACK RASP READ ROAR ROFL " ..
	"RUDE SALUTE SCARED SHOUT SHRUG SHY SING SIT SLEEP SNARL SURRENDER TALK TALKEX TALKQ TAUNT THANK TRAIN " ..
	"VICTORY VIOLIN WAIT WAVE WELCOME WHOA YW"):gmatch("%S+") do EMOTE_MOVES[token] = true end
for token in ("APOLOGIZE APPLAUD BORED CACKLE CHICKEN CHUCKLE CLAP COMMEND CRY GIGGLE GLOAT GOLFCLAP GUFFAW " ..
	"IMPRESSED KISS LAUGH MOURN OOPS ROAR ROFL SIGH TAUNT THREATEN VIOLIN WHISTLE WHOA YAWN YW"):gmatch("%S+") do
	EMOTE_SOUND[token] = true
end
for token, how in pairs({ DANCE = "loops", COWER = "loops", KNEEL = "holds", LAYDOWN = "holds", SIT = "holds",
	SLEEP = "holds", LEAN = "holds", READ = "holds" }) do EMOTE_LOOPS[token] = how end
-- ...of the ones that move you, the full-body ones (the whole character changes
-- pose: kneels, sits, lies, bows, dances, cowers, flexes...), picked by eye from
-- the recordings; the rest are gestures (hands, arms, head).
local EMOTE_BODY = {}
for token in ("ANGRY BASHFUL BEG BLUSH BOW CHEER CHICKEN COWER CURTSEY DANCE FLEX GROVEL HUZZAH INSULT KNEEL " ..
	"LAYDOWN LEAN MERCY MOURN PLEAD PRAY ROAR RUDE SCARED SHY SIT SLEEP SURRENDER VICTORY"):gmatch("%S+") do
	EMOTE_BODY[token] = true
end

-- An emote's tags as colored words after its name: full body or gesture,
-- voice or sound, loops or holds (none: chat words only).
local function EmoteTags(token)
	local tags = {}
	if EMOTE_BODY[token] then tags[#tags + 1] = "|cff7fd88f" .. L["full body"] .. "|r"
	elseif EMOTE_MOVES[token] then tags[#tags + 1] = "|cff7fd88f" .. L["gesture"] .. "|r" end
	if GameEmotes().isVoice[token] then tags[#tags + 1] = "|cff8fb8ff" .. L["voice"] .. "|r"
	elseif EMOTE_SOUND[token] then tags[#tags + 1] = "|cff8fb8ff" .. L["sound"] .. "|r" end
	if EMOTE_LOOPS[token] then tags[#tags + 1] = "|cffffb060" .. L[EMOTE_LOOPS[token]] .. "|r" end
	return table.concat(tags, " ")
end

-- Words-only emotes (no gesture, sound or voice: nothing to see or hear) a
-- card's button or the page's > button plays show with the speech from
-- behind you too, when that's on with its emotes (the Chat page's): your
-- own line as the game words it, caught from chat for a moment after the click.
local ECHO_WAIT = 2
local echoUntil
local lastEcho -- (for /cine debug emotevision: the last button's emote and what came of it)
local function WordsOnly(token)
	return not (EMOTE_MOVES[token] or EMOTE_SOUND[token] or GameEmotes().isVoice[token])
end
local function SpeechBehindOn()
	local db = ns.db
	return db and db.handleBubbles and db.chatSpeechBehind and db.chatSpeechEmotes and ns.ShowSpeechBehind and true
end
-- (A button about to play token: wait for its line if it's words only.)
local function ArmEcho(token, test)
	local db = ns.db or {}
	lastEcho = { token = token, at = GetTime(), test = test, words = WordsOnly(token),
		speech = ("bubbles page %s, behind you %s, emotes too %s"):format(tostring(db.handleBubbles),
			tostring(db.chatSpeechBehind), tostring(db.chatSpeechEmotes)) }
	if not test and lastEcho.words and SpeechBehindOn() then echoUntil = GetTime() + ECHO_WAIT end
end
-- (CHAT_MSG_TEXT_EMOTE: your own, while one's awaited.)
local function EchoOwn(text, author, guid)
	local function Clean(value)
		if issecretvalue and issecretvalue(value) then return nil end
		return value
	end
	-- (The game's line for a card button's emote, in the log: who it went to.)
	if lastEcho and not lastEcho.test and not lastEcho.logged and GetTime() - lastEcho.at < 2
		and Clean(guid) == Clean(UnitGUID("player")) then
		lastEcho.logged = true
		ns.Log("emote", "the game's line: " .. tostring(Clean(text)))
	end
	if not echoUntil or GetTime() > echoUntil then return end
	text, author, guid = Clean(text), Clean(author), Clean(guid)
	if type(text) ~= "string" or guid ~= Clean(UnitGUID("player")) then
		if lastEcho then lastEcho.other = ("%s (guid %s)"):format(tostring(text), tostring(guid)) end
		return
	end
	echoUntil = nil
	if lastEcho then lastEcho.caught = text end
	ns.ShowSpeechBehind("CHAT_MSG_TEXT_EMOTE", author, text, guid)
end

-- Plays an emote to try it (the page's > buttons, a right-click in the
-- picker): at no one, so your target isn't bothered. (Same back: nothing to play.)
local function TryEmote(token)
	if not token or token == SAME then return end
	ArmEcho(token)
	pcall(DoEmote, token, "none")
end

-- A moment's emotes, saved as "THANK,BOW,SALUTE" (emoteVision<Id>Emotes).
local function ParseEmotes(text)
	local list = {}
	for token in tostring(text or ""):gmatch("[%w_]+") do
		if #list < MAX_EMOTES then list[#list + 1] = token:upper() end
	end
	return list
end

-- The moments, in the page's order: id, its switch, name, tip, the emotes
-- it starts with (its list: emoteVision<Id>Emotes), whether it can play the
-- same back, and a pretend one for Test.
local MOMENTS = {
	{ id = "Buff", on = "emoteVisionBuffs", name = "Someone buffs you", emotes = { "THANK", "BOW", "SALUTE" },
		-- (Its Show in row: World to start with. Not cities, where its plates (and
		-- offscreen plates) for a crowd cost too much, 2026-11-19; not dungeons,
		-- raids or battlegrounds.)
		places = { "worldShow" },
		plates = true, -- (the game names the caster only through a unit: a plate for strangers)
		tip = "A buff of a minute or more someone else puts on you (Fortitude, Arcane Intellect, a blessing...). " ..
			"Not heals over time.",
		sample = { name = "Aelwyn", class = "PRIEST", line = "gave you %s", spell = "Power Word: Fortitude",
			icon = "Interface\\Icons\\Spell_Holy_WordFortitude" } },
	{ id = "Res", on = "emoteVisionRes", name = "You're brought back to life", emotes = { "THANK", "KNEEL", "CHEER" },
		tip = "Someone resurrects you and you accept.",
		sample = { name = "Thornbrook", class = "DRUID", line = "brought you back to life" } },
	{ id = "Emote", on = "emoteVisionEmotes", name = "Someone emotes at you", emotes = { SAME, "WAVE", "SMILE" },
		same = true, tip = "Someone waves, bows, hugs or the like at you: buttons that answer it (Thank for a " ..
			"congratulation) while this list is as it started. Same back: the one they did, or its answer.",
		sample = { name = "Pip", class = "MAGE", line = "waves at you.", same = "WAVE" } },
	{ id = "Summon", on = "emoteVisionSummon", name = "You're summoned", emotes = { "THANK", "WAVE" },
		tip = "You accept a warlock's or meeting stone's summon. Shows once you're there.",
		sample = { name = "Velmora", class = "WARLOCK", line = "summoned you" } },
	{ id = "Trade", on = "emoteVisionTrade", name = "A trade goes through", emotes = { "THANK", "BOW" },
		tip = "A trade with someone finishes (both of you clicked Trade).",
		sample = { name = "Brakka", class = "WARRIOR", line = "traded with you" } },
	{ id = "Level", on = "emoteVisionLevel", name = "Someone in your group levels up",
		emotes = { "CONGRATULATE", "CHEER", "APPLAUD" }, near = true,
		tip = "Your party or raid's members, not you. Only when they're near you.",
		sample = { name = "Brakka", class = "WARRIOR", line = "reached level %d", level = 42 } },
	{ id = "Dungeon", on = "emoteVisionDungeon", name = "You clear a dungeon", emotes = { "THANK", "BOW", "CHEER" },
		journal = true, maxAge = 300, soon = true, tip = "When your group kills the dungeon's last boss. The emotes go to everyone, not one person.",
		sample = { name = "The Deadmines", line = "cleared with your group", group = true,
			icon = "Interface\\Icons\\INV_Misc_Key_03" } },
	{ id = "Duel", on = "emoteVisionDuel", name = "A duel ends", emotes = { "BOW", "SALUTE", "CONGRATULATE" },
		tip = "Whether you won or lost, and whoever it was against.",
		sample = { name = "Kargash", class = "ROGUE", line = "lost a duel to you" } },
	{ id = "Join", on = "emoteVisionJoin", name = "Someone joins your group", emotes = { "WELCOME", "WAVE", "HELLO" },
		near = true, tip = "Someone new in your party or raid (not a whole raid filling at once), near you.",
		sample = { name = "Thornbrook", class = "DRUID", line = "joined your group" } },
	{ id = "Leave", on = "emoteVisionLeave", name = "Someone leaves your group", emotes = { "BYE", "WAVE", "THANK" },
		near = true, tip = "Someone near you leaves your party or raid.",
		sample = { name = "Velmora", class = "WARLOCK", line = "left your group" } },
	{ id = "Joined", on = "emoteVisionJoined", name = "You join a group", emotes = { "HELLO", "WAVE" },
		tip = "You join someone's party or raid with one of them near you: the emotes go to everyone, or " ..
			"to them if it's just the two of you.",
		sample = { name = "Your group", line = "you joined a group", group = true,
			icon = "Interface\\Icons\\INV_Misc_GroupNeedMore" } },
	{ id = "Achievement", on = "emoteVisionAchievement", name = "Someone earns an achievement", plates = true,
		places = { "worldShow", "instanceShow", "bgShow" }, -- (everywhere but cities, as Buff's: plates cost there)
		emotes = { "CONGRATULATE", "CHEER", "APPLAUD" },
		near = true, tip = "Someone near you earns an achievement (a stranger, someone in your group or in " ..
			"your guild).",
		sample = { name = "Aelwyn", class = "PRIEST", line = "earned %s", spell = "Explore Elwynn Forest" } },
	{ id = "Boss", on = "emoteVisionBoss", name = "Your group kills a boss", emotes = { "CHEER", "ROAR", "VICTORY" },
		maxAge = 300, soon = true, tip = "A boss down in a dungeon or raid with your group (each one, not just the last): the emotes go to " ..
			"everyone.",
		sample = { name = "Edwin VanCleef", line = "defeated with your group", group = true,
			icon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01" } },
	{ id = "Guild", on = "emoteVisionGuild", name = "You run into a guild member", emotes = { "WAVE", "HELLO", "HUG" },
		plates = true,
		places = { "worldShow", "instanceShow", "bgShow" }, -- (everywhere but cities, as Buff's: plates cost there)
		tip = "Someone from your guild (not in your group) comes into view: with friendly nameplates on, as " ..
			"soon as you see them; otherwise when you mouse over or target them. Once an hour per person.",
		sample = { name = "Brakka", class = "WARRIOR", line = "is in your guild" } },
	{ id = "Ally", on = "emoteVisionAlly", name = "You run into a recent ally", emotes = { "WAVE", "HELLO", "SALUTE" },
		plates = true,
		places = { "worldShow", "instanceShow", "bgShow" }, -- (everywhere but cities, as Buff's: plates cost there)
		ally = true,
		tip = "Someone you grouped with lately (the game's Recent Allies, not in your group now) comes into " ..
			"view: with friendly nameplates on, as soon as you see them; otherwise when you mouse over or " ..
			"target them. Once an hour per person.",
		sample = { name = "Thornbrook", class = "DRUID", line = "grouped with you before" } },
	{ id = "Eyes", on = "emoteVisionEyes", name = "Eyes meet", emotes = { "WAVE", "WINK", "SMILE" },
		tip = "You and a stranger (not in your group or guild) target each other for 10 seconds straight. " ..
			"Once you've looked away, it can happen again.",
		sample = { name = "Velmora", class = "WARLOCK", line = "is looking back at you" } },
	{ id = "Stalked", on = "emoteVisionStalked", name = "An enemy stalks you", emotes = { "THREATEN", "RUDE", "LAUGH" },
		rule = "not combat and not bg", -- (its When to start with: no Always, not in battlegrounds or arenas)
		tip = "An enemy player keeps you targeted for 5 seconds while you're out of a fight, not in " ..
			"battlegrounds (needs enemy nameplates on). Once they've looked away, it can happen again.",
		sample = { name = "Kargash", class = "ROGUE", line = "is stalking you" } },
	{ id = "YouLevel", on = "emoteVisionYouLevel", name = "You level up",
		-- (Was Cheer, Dance, Flex, then Cheer, Congratulate, Commend: Migrations
		-- youLevelEmotesV1/V2. Emotes whose line names no one: no emote can go
		-- to yourself, rule forever.emote.doemote-player-unit.)
		emotes = { "CHEER", "VICTORY", "FLEX" },
		tip = "You reach a new level: the emotes are your own celebration, at no one.",
		sample = { name = "You", line = "reached level %d", level = 42, group = true, atSelf = true,
			icon = "Interface\\Icons\\Spell_Holy_SurgeOfLight" } },
	{ id = "Campfire", on = "emoteVisionCampfire", name = "You hover a campfire", emotes = { "SIT", "KNEEL", "LAYDOWN" },
		campfire = true, -- (its open section: the fire's reach and names, CampfireSettings)
		anyMode = true, -- (outside CineMode too, whatever Allow outside CineMode says: ns.EmoteVisionOnFor)
		tip = "Stand still and hover a campfire near the middle of the screen to sit by it in one click (CineMode or not).",
		sample = { name = "Campfire", line = "rest a while by the fire", group = true,
			icon = "Interface\\Icons\\Spell_Fire_Fire" } },
	{ id = "CampBenefits", on = "emoteVisionCampBenefits", name = "You get Camp Benefits", emotes = { "STAND" },
		camp = true, -- (only where the game has Camp Benefits: ns.HasCampBenefits)
		anyMode = true,
		tip = "Camp Benefits arrives while you rest by a Welcoming Campfire: stand up when you're ready (CineMode or not).",
		sample = { name = "Camp Benefits", line = "rested and ready", group = true,
			icon = "Interface\\Icons\\Spell_Fire_Fire" } },
}
-- (No Encounter Journal, as on Classic Era: no telling a dungeon's last boss,
-- so no Dungeon moment there.)
if not (EJ_GetInstanceForMap and EJ_GetEncounterInfoByIndex) then
	for i = #MOMENTS, 1, -1 do
		if MOMENTS[i].journal then table.remove(MOMENTS, i) end
	end
end
-- (No Recent Allies on this client: no Ally moment.)
if not (C_RecentAllies and C_RecentAllies.IsRecentAllyByGUID) then
	for i = #MOMENTS, 1, -1 do
		if MOMENTS[i].ally then table.remove(MOMENTS, i) end
	end
end
-- The moments in groups, the page's order: a header over each group's.
-- (One not listed goes at the end, in the last group.)
local MOMENT_GROUPS = {
	{ name = "Help from others", "Buff", "Res", "Summon", "Trade" },
	{ name = "Meeting people", "Emote", "Eyes", "Stalked", "Guild", "Ally", "Achievement", "Duel" },
	{ name = "Your group", "Join", "Leave", "Joined", "Level", "Boss", "Dungeon" },
	{ name = "Yourself", "YouLevel", "Campfire", "CampBenefits" },
}
do
	local byId, ordered = {}, {}
	for _, moment in ipairs(MOMENTS) do byId[moment.id] = moment end
	for _, group in ipairs(MOMENT_GROUPS) do
		for _, id in ipairs(group) do
			local moment = byId[id]
			if moment then
				moment.group = group.name
				ordered[#ordered + 1] = moment
				byId[id] = nil
			end
		end
	end
	for _, moment in ipairs(MOMENTS) do
		if byId[moment.id] then
			moment.group = MOMENT_GROUPS[#MOMENT_GROUPS].name
			ordered[#ordered + 1] = moment
		end
	end
	MOMENTS = ordered
end
local MOMENT = {}
for _, moment in ipairs(MOMENTS) do
	MOMENT[moment.id] = moment
	DEFAULTS[moment.on] = not moment.off
	moment.key = "emoteVision" .. moment.id .. "Emotes"
	DEFAULTS[moment.key] = table.concat(moment.emotes, ",")
end

-- Whether a moment of kind (its id) can come now: the page on, and CineMode
-- on unless Allow outside CineMode is ticked. The campfire cards (anyMode)
-- come outside CineMode too, as the Campfire button they took over from did.
function ns.EmoteVisionOnFor(kind)
	if ns.Setting("emoteVision") then return true end
	local moment = kind and MOMENT[kind]
	return moment and moment.anyMode and ns.PageSetting("emoteVision") and true or false
end

-- The campfire card's fire button at the cursor (Campfire.lua): with the
-- card on, its own tick on. And the emotes it picks from (the card's).
function ns.CampfireButtonOn()
	local db = ns.db
	return db and db.emoteVisionCampfireButton and db[MOMENT.Campfire.on] and ns.EmoteVisionOnFor("Campfire") or false
end
function ns.EmoteVisionEmotes(kind)
	local list = {}
	for token in tostring(ns.db and ns.db[MOMENT[kind].key] or ""):gmatch("[%w_]+") do
		if token:upper() ~= "SAME" then list[#list + 1] = token:upper() end
	end
	return list
end

-- Where: a Show in row for each moment ("emote:<id>", its Always
-- emoteVisionAlways<Id>), Always ticked to start with (a fight still holds a
-- card back: WhyWaiting); unticked, Out of combat is. An outside moment's
-- (Buff): World and City, no Always. A soon moment (a boss kill's, 2026-12-16)
-- has one too, Always ticked to start with: it still waits for the fight and
-- its "after" time, as it did before it had a row.
-- And above them all, one row for the whole page (ns.EMOTE_MASTER_KEY, its Always
-- emoteVisionAllAlways): every moment waits for it too (WhyWaiting). Its start
-- is "not bg" (no battlegrounds or arenas) for new installs and a Reset only;
-- a player from before keeps it unset, Migrations.lua's emoteAllRuleOldV1.
local function RowKey(id) return "emote:" .. id end
local function AlwaysKey(id) return "emoteVisionAlways" .. id end
-- (Fields of ns, not locals: this chunk is at the local cap.)
ns.EMOTE_MASTER_KEY, ns.EMOTE_MASTER_ALWAYS = "emote:all", "emoteVisionAllAlways"
DEFAULTS[ns.EMOTE_MASTER_ALWAYS] = true
ns.CINE_SHOW_SETTING[ns.EMOTE_MASTER_KEY] = ns.EMOTE_MASTER_ALWAYS
ns.RULE_DEFAULTS[ns.EMOTE_MASTER_KEY] = "not bg"
for _, moment in ipairs(MOMENTS) do
	local key = RowKey(moment.id)
	DEFAULTS[AlwaysKey(moment.id)] = not (moment.outside or moment.rule or moment.places)
	ns.CINE_SHOW_SETTING[key] = AlwaysKey(moment.id)
	if moment.rule then
		ns.RULE_DEFAULTS[key] = moment.rule
	elseif moment.places then
		-- (Its own place columns to start with: Migrations.lua's emotePlateCardsCitiesV1.)
		for _, list in ipairs(moment.places) do ns.LIST_DEFAULTS[list][key] = true end
	elseif moment.outside then
		ns.LIST_DEFAULTS.worldShow[key] = true
		ns.LIST_DEFAULTS.cityShow[key] = true
	else
		ns.LIST_DEFAULTS.quietShow[key] = true
	end
end
-- (Dev's emoterowgate.lua: every moment has its row.)
function ns.EmoteVisionRowKeys()
	local keys = { ns.EMOTE_MASTER_KEY }
	for _, moment in ipairs(MOMENTS) do keys[#keys + 1] = RowKey(moment.id) end
	return keys
end
-- The one row all the moments had before (its Always: emoteVisionAlways).
local OLD_ROW = "emote:vision"
-- The rules that row was once given (not written by you).
local GIVEN_RULES = { ["not combat"] = true, ["not combat and world"] = true,
	["not combat and (world or city)"] = true }
-- Any of these on it is a choice of yours. (Not quietShow: Out of combat is
-- its start.)
local CHOICE_LISTS = { "combatShow", "calmShow", "camShow", "enemyShow", "friendlyShow", "bgShow",
	"worldShow", "cityShow", "groupShow", "instanceShow", "rowFollow" }
local ROW_LISTS = { "combatShow", "calmShow", "quietShow", "camShow", "enemyShow", "friendlyShow",
	"bgShow", "worldShow", "cityShow", "groupShow", "instanceShow", "rowFollow" }
-- The old row onto each moment's, then gone. t: the live settings or a saved
-- profile. Left as it came (Always, no rule or ticks of yours): each moment's
-- own start (Buff's: not in instances). Your own choices: onto every row.
local function SplitOldRow(t)
	local rules = type(t.frameRules) == "table" and t.frameRules or nil
	local rule = rules and rules[OLD_ROW]
	local own = type(rule) == "string" and rule:find("%S") and not GIVEN_RULES[rule] and true or false
	for _, list in ipairs(CHOICE_LISTS) do
		if type(t[list]) == "table" and t[list][OLD_ROW] then own = true end
	end
	if t.emoteVisionAlways == false then own = true end
	for _, moment in ipairs(MOMENTS) do
		if own and not moment.soon then
			local key = RowKey(moment.id)
			t[AlwaysKey(moment.id)] = t.emoteVisionAlways == true
			for _, list in ipairs(ROW_LISTS) do
				if type(t[list]) == "table" and t[list][OLD_ROW] ~= nil then t[list][key] = t[list][OLD_ROW] end
			end
			if rules and rule and not GIVEN_RULES[rule] then rules[key] = rule end
		end
	end
	for _, list in ipairs(ROW_LISTS) do
		if type(t[list]) == "table" then t[list][OLD_ROW] = nil end
	end
	if rules then rules[OLD_ROW] = nil end
	t.emoteVisionAlways = nil
end
local function SetUpOnce()
	local db = ns.db
	if not db then return end
	-- (The Your group wipes card is gone: its leftovers too.)
	db.emoteVisionWipeOnV1, db.emoteVisionWipe, db.emoteVisionWipeEmotes, db.emoteVisionAlwaysWipe = nil, nil, nil, nil
	-- (Repeats were ignored for 10 minutes to start with, then 1: moved once
	-- if still 10.)
	if not db.emoteVisionRepeatV2 then
		db.emoteVisionRepeatV2 = true
		if db.emoteVisionRepeatMins == 10 then db.emoteVisionRepeatMins = 1 end
	end
	-- (One Show in row for all the moments, then one each: split, saved
	-- profiles too. Once.)
	if not db.emoteVisionRowsV1 then
		db.emoteVisionRowsV1 = true
		db.emoteVisionAlwaysV1, db.emoteVisionRuleV1, db.emoteVisionRuleV2 = nil, nil, nil
		SplitOldRow(db)
		for _, saved in pairs(db.profiles or {}) do
			if type(saved) == "table" then SplitOldRow(saved) end
		end
	end
end

local WIDTH = 300
local FADE_IN, FADE_OUT = 0.25, 0.4
local AGAIN_SOON = 5       -- with repeats not ignored: the same moment this soon is still one (a doubled event)
local MAX_AGE = 20         -- a queued moment older than this (a long fight) is dropped
local MAX_QUEUE = 4
local KILL_WAIT = 2        -- a boss kill's card: this many seconds after the kill (and out of the fight)
local SPEECH_GAP = 24      -- the card this far above the box where speech from behind you shows
local MIN_BUFF = 60        -- a buff shorter than this (a heal over time, a shield) isn't a card
local GOLD = { 1, 0.82, 0 }
local BORDER_GOLD = { 0.55, 0.42, 0.16 }

-- An emote at you, by the words in it (English), for Same back.
local EMOTE_WORDS = {
	{ "thank", "THANK" }, { "high", "HIGHFIVE" }, { "wave", "WAVE" }, { "bow", "BOW" }, { "hug", "HUG" },
	{ "cheer", "CHEER" }, { "greet", "HELLO" }, { "hello", "HELLO" }, { "salute", "SALUTE" }, { "smile", "SMILE" },
	{ "kiss", "KISS" }, { "dance", "DANCE" }, { "applaud", "APPLAUD" }, { "clap", "APPLAUD" },
	{ "curtsey", "CURTSEY" }, { "congratulat", "CONGRATULATE" }, { "welcome", "WELCOME" }, { "farewell", "BYE" },
	{ "goodbye", "BYE" }, { "grin", "GRIN" }, { "wink", "WINK" }, { "laugh", "LAUGH" }, { "giggle", "GIGGLE" },
	{ "love", "LOVE" }, { "flex", "FLEX" }, { "roar", "ROAR" }, { "apolog", "APOLOGIZE" }, { "kneel", "KNEEL" },
}
-- Each emote at you, its answers: the card's buttons while the Emote list is
-- still its start (a list of yours is kept). Its first one is also what Same
-- back plays (a congratulation isn't congratulated back: thanked).
local PRAISED = { "THANK", "BOW", "BLUSH" }
local EMOTE_REPLIES = {
	THANK = { "YW", "BOW", "SMILE" },
	HIGHFIVE = { "HIGHFIVE", "CHEER", "GRIN" },
	WAVE = { "WAVE", "HELLO", "SMILE" },
	BOW = { "BOW", "SALUTE", "SMILE" },
	HUG = { "HUG", "SMILE", "BLUSH" },
	CHEER = PRAISED, APPLAUD = PRAISED, CONGRATULATE = PRAISED,
	HELLO = { "HELLO", "WAVE", "SMILE" },
	SALUTE = { "SALUTE", "BOW", "WAVE" },
	SMILE = { "SMILE", "WAVE", "WINK" },
	KISS = { "BLUSH", "KISS", "GIGGLE" },
	DANCE = { "DANCE", "CHEER", "APPLAUD" },
	CURTSEY = { "BOW", "CURTSEY", "SMILE" },
	WELCOME = { "THANK", "WAVE", "SMILE" },
	BYE = { "BYE", "WAVE", "SMILE" },
	GRIN = { "GRIN", "WINK", "LAUGH" },
	WINK = { "WINK", "BLUSH", "GIGGLE" },
	LAUGH = { "LAUGH", "GIGGLE", "GRIN" },
	GIGGLE = { "GIGGLE", "WINK", "SMILE" },
	LOVE = { "BLUSH", "HUG", "LOVE" },
	FLEX = { "APPLAUD", "FLEX", "LAUGH" },
	ROAR = { "ROAR", "FLEX", "CHEER" },
	APOLOGIZE = { "FORGIVE", "HUG", "SMILE" },
	KNEEL = { "BOW", "SALUTE", "BLUSH" },
}
EMOTE_NAMES.YW, EMOTE_NAMES.BLUSH, EMOTE_NAMES.FORGIVE = "You're welcome", "Blush", "Forgive"

local card, queue, lastFrom = nil, {}, {}
local showing -- (the moment on the card: { kind, name, unit, guid, class, line, same, group, test })
local moving   -- (Move: the card held up to drag)
local editModeCard = false -- (the game's Edit Mode held it up: its blue look)
local resFrom  -- (who offered to bring you back: { name, at })
local summonFrom -- (who's summoning you: { name, at })
local tradeWith  -- (who the trade window's with: { name, guid, class })
local levels = {} -- (your group's levels, by GUID: who went up)
local dead = false

local function Plain(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

local function DB() return ns.GetDB() or DEFAULTS end

-- (Look tab's Enable Page off: the words and frame at their defaults.)
local function Look()
	return ns.StyleLook("emoteVision", ns.db ~= nil and not ns.StyleOn("emoteStyle")) -- (Audit 2026-11-25: Enable Style's too)
end

-- A setting of the Settings or Look tab as its Enable Page leaves it
-- (emoteSettings, emoteStyle): off, its default; others as saved. (On ns:
-- this file's main chunk is at Lua's 200-local cap.)
do
	local TAB = {}
	for _, key in ipairs({ "emoteVisionStill", "emoteVisionRepeats", "emoteVisionRepeatMins", "emoteVisionGroupBuffs",
		"emoteVisionHold", "emoteVisionPadGrab", "emoteVisionPlayerMenu", "emoteVisionMenuEmotes" }) do
		TAB[key] = "emoteSettings"
	end
	-- (Its spot, emoteVisionSpot/X/Y, isn't here: it's on the Works Everywhere
	-- tab, under Emote Vision's own switch, so a drag sticks with Look off.
	-- It sat on Look and snapped back with Look or Enable Style off, 2026-11-29.)
	for _, key in ipairs({ "emoteVisionLook", "emoteVisionPortrait", "emoteVisionScale" }) do
		TAB[key] = "emoteStyle"
	end
	function ns.EmoteOpt(key)
		local tab = TAB[key]
		if tab and ns.db and not ns.PageOn(tab) then
			-- (Who had Cinematic before the Quest window look keeps the old default.)
			if key == "emoteVisionLook" and ns.db.emoteLookOldDefault then return "classic" end
			return DEFAULTS[key]
		end
		return DB()[key]
	end
end

local function Fighting()
	return InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
end

-- The unit someone is now, if any (their face, and the emote aimed at them).
-- (By name: "Name" or, from another realm, "Name-Realm".)
local function UnitFor(guid, name)
	if not guid and not name then return nil end
	-- (Forever: by the whole "First Last", however it came: "Lilith" alone
	-- matched any Lilith near you, and "Lilith Hexenveil" matched no one.
	-- Only for a name with no GUID: a res, a summon, a duel.)
	local key = not guid and ns.SURNAMES and ns.NameKey(name)
	local function Is(unit)
		local each = Plain(UnitGUID(unit))
		if guid then return each == guid end
		if not each then return false end
		if key then return ns.UnitNameKey(unit) == key end
		local own, realm = UnitName(unit)
		own, realm = Plain(own), Plain(realm)
		return own == name or (type(own) == "string" and type(realm) == "string" and realm ~= ""
			and own .. "-" .. realm == name)
	end
	for _, unit in ipairs({ "target", "mouseover", "focus" }) do
		if Is(unit) then return unit end
	end
	if guid and UnitTokenFromGUID then
		local ok, token = pcall(UnitTokenFromGUID, guid)
		if ok and Plain(token) then return token end
	end
	local group = IsInRaid() and "raid" or "party"
	for i = 1, IsInRaid() and 40 or 4 do
		if Is(group .. i) then return group .. i end
	end
	for i = 1, 40 do
		if Is("nameplate" .. i) then return "nameplate" .. i end
	end
end

-- Whether the one a card is about is still there. The game only says for
-- someone it has a unit for (your group, your target, focus or mouseover, a
-- nameplate): out of its sight, gone. With no unit: gone if they had a
-- nameplate since the moment and have none now (a nameplate also goes when
-- they're out of the camera's view, unless Show Offscreen Nameplates is on);
-- never seen on one, no telling: still there. Not asked in a fight (the game
-- hides who's who then), nor for a group's card or a test's.
local away = {}
local GONE_AFTER = 1.5 -- gone this long before a card's dropped (a nameplate can blink)
-- (true: they have a nameplate; false: none; nil: no telling, a plate's owner hidden.)
function away.Plate(guid)
	if not guid then return nil end
	local unknown
	for i = 1, 40 do
		local unit = "nameplate" .. i
		local raw = UnitGUID(unit)
		if raw ~= nil then
			local each = Plain(raw)
			if each == guid then return true end
			if each == nil then unknown = true end
		end
	end
	if unknown then return nil end
	return false
end
function away.Gone(moment)
	if not moment or moment.group or moment.test then return false end
	local guid = moment.guid
	local plate = away.Plate(guid)
	if plate then moment.plated = true end
	local unit = UnitFor(guid, moment.fullName or moment.name)
	if unit then
		local seen = UnitIsVisible(unit)
		if issecretvalue and issecretvalue(seen) then return false end
		return not seen
	end
	return moment.plated == true and plate == false
end
-- (Gone for GONE_AFTER now: the card's dropped. moment.goneSince: since when.)
function away.Left(moment)
	if not moment or Fighting() or not away.Gone(moment) then
		if moment then moment.goneSince = nil end
		return false
	end
	moment.goneSince = moment.goneSince or GetTime()
	return GetTime() - moment.goneSince >= GONE_AFTER
end

-- The emotes a moment's buttons play, as its list says (same: the one done
-- at you, for Same back; none of them twice). own: a list to use instead.
-- Whether this client has the emote (one picked on another client, or a
-- default newer than it, isn't a button: it would do nothing). With no list
-- of the game's to ask (its globals gone), all are kept.
local function HasEmote(token)
	local game = GameEmotes()
	if #game.text == 0 then return true end
	return game.command[token] ~= nil or game.isVoice[token] == true
end

local function EmotesFor(kind, same, own)
	local moment = MOMENT[kind]
	local list, seen = {}, {}
	for _, token in ipairs(own or ParseEmotes(moment and DB()[moment.key])) do
		if token == SAME then token = same end
		if token and not seen[token] and HasEmote(token) then
			seen[token] = true
			list[#list + 1] = token
		end
	end
	return list
end

---------------------------------------------------------------------------
-- The card, in one of six styles (emoteVisionLook, its Style tab):
--   classic    a dark panel, its border Visions Style's, buttons in a row
--   parchment  a letter: cream paper, a brown double edge, the name in
--              Morpheus, a red seal round the face, the emotes underlined words
--   bubble     the game's own chat bubble (as speech from behind you), its
--              tail at their face beside it, the emotes small tabs
--   subtitle   no panel: outlined words, the emotes gold words in a row
--   banner     a dark band between two gold lines, the moment's heading
--              over the name (A KINDNESS...), the emotes in gold boxes
--   wheel      their face in a dark disc, the emotes round it, as our wheels
-- layout: "left" (face on the left, words beside it), "center" (no face,
-- everything centered) or "wheel"; buttons: "panel" (the game's buttons),
-- "link" (words), "tab" (words on a dark tab) or "box" (words in a frame).
local LOOKS = {
	-- (The old Classic: kept as it was, for the players who have it picked. Classic is the
	-- one under it, from 2026-12-18: a rounded panel, the emotes as rounded buttons in a
	-- rounded tray, and nothing hanging in the air.)
	classic = { layout = "left", width = 300, panel = "visions", buttons = "panel", bar = GOLD, close = true },
	classic2 = { layout = "left", width = 300, panel = "rounded", worn = true, back = "parchment", trayBack = "tray", buttons = "panel", tray = true, fitText = true, bar = GOLD, barInset = 6, castColor = { 1, 0.82, 0.35 },
		close = true, closeAt = { -7, -7 }, tab = { 0.17, 0.13, 0.07, 1 }, tabEdge = { 0.85, 0.68, 0.25 }, link = GOLD },
	-- (Its words nearly black-brown: lighter browns were hard to read on the paper.)
	parchment = { layout = "left", width = 290, fitText = true, buttons = "pill", tab = { 0.5, 0.34, 0.14, 0.35 }, close = true,
		tabEdge = { 0.3, 0.18, 0.06 },
		panel = { paper = true, edge = { 0.36, 0.22, 0.09 } },
		name = { 0.14, 0.08, 0.02 }, line = { 0.2, 0.12, 0.04 }, link = { 0.16, 0.08, 0.02 },
		ring = { 0.6, 0.16, 0.13 }, bar = { 0.42, 0.29, 0.14 }, rule = { 0.62, 0.5, 0.31 },
		nameFont = "Fonts\\MORPHEUS.TTF", noShadow = true },
	bubble = { layout = "left", width = 316, fitText = true, panel = "bubble", buttons = "pill", tab = { 0.1, 0.1, 0.12, 0.85 }, tabEdge = { 0.8, 0.8, 0.82 },
		faceOut = 58, barInset = 14,
		line = { 1, 1, 1 }, link = GOLD, bar = { 0.75, 0.75, 0.75 } },
	subtitle = { layout = "center", width = 320, fitText = true, panel = "shade", buttons = "pill", tab = { 0, 0, 0, 0.55 }, tabEdge = { 0.6, 0.48, 0.18 },
		outline = true, name = { 1, 1, 1 }, link = GOLD, bar = { 1, 0.82, 0, 0.5 }, barShare = 0.3 },
	-- (The banner, from 2026-12-18: the same rounded dark panel as Classic with its heading over the
	-- name and no face; its two straight gold lines went with the square corners.)
	banner = { layout = "center", width = 280, fitText = true, buttons = "pill", heading = true, close = true, closeAt = { -7, -7 },
		tab = { 0.16, 0.12, 0.06, 1 }, tabEdge = { 0.85, 0.68, 0.25 }, headingColor = { 0.79, 0.64, 0.29 },
		panel = "rounded",
		name = { 1, 1, 1 }, line = { 0.75, 0.71, 0.6 }, link = { 0.79, 0.64, 0.29 }, bar = { 0.79, 0.64, 0.29 } },
	-- (The game's quest window, at a card's size: its portrait frame, their name in the title
	-- bar, the words on a burnt parchment (the quest window's own, mirrored to fit, had a
	-- blotch in its middle). See ns.EmoteQuestFrame. Its emotes in a bronze-rimmed tray on the
	-- stone warmed to leather: bare grey stone looked out of place, the user, 2026-12-19.)
	quest = { layout = "quest", width = 300, buttons = "panel", bar = GOLD, close = true, closeAt = { 3, -3 }, closeScale = 1,
		tray = true, trayBack = "trayQuest", castColor = { 1, 0.82, 0.35 },
		face = 72, name = { 1, 0.82, 0 }, line = { 0.14, 0.08, 0.02 },
		lineFont = "Fonts\\MORPHEUS.TTF" },
	wheel = { layout = "wheel", width = 200, fitText = true, buttons = "pill", fit = true, face = 56, outline = true,
		tab = { 0.1, 0.08, 0.05, 0.95 }, tabEdge = { 0.85, 0.68, 0.25 }, link = GOLD },
}
-- The game's own loot and toast art (demo looks, 2026-12-18): layout "art" draws
-- one piece of a game sheet (art: file, the sheet's size, box = its pixels
-- l, t, r, b, scale) with the face, words and emote tabs on it. frame: a second
-- piece over the face. faceAt, text (x of the words, heading's y, name's y) are
-- in the piece's own pixels; padTop: room above it for a frame that sticks out.
-- stack: the emotes in a column on the art (x, y, w, h, pitch), as loot rows.
-- A client without the sheet shows Classic (ns.EmoteArtOk).
do
	local LOOT = "Interface\\LootFrame\\LootToast"
	local EDGE, EDGE_BROWN = { 0.6, 0.47, 0.2 }, { 0.5, 0.36, 0.14 }
	local WORDS = { 0.9, 0.75, 0.35 }
	-- (Item received: silver, as its frame: the rim, the buttons' edges and words.)
	local SILVER, SILVER_EDGE = { 0.82, 0.84, 0.89 }, { 0.55, 0.57, 0.62 }
	local PILL_BLACK = { 0.11, 0.1, 0.1, 1 }
	local TRAY_SILVER = { fill = { 0.04, 0.04, 0.04, 0.95 }, edge = SILVER_EDGE }
	-- (The emotes as rounded buttons in a rounded tray under the art, as Classic's; the rows of
	-- the loot window stay on its art. The tray a shade darker than its buttons.)
	local PILL_DARK, PILL_BROWN = { 0.15, 0.12, 0.08, 1 }, { 0.25, 0.17, 0.08, 1 }
	-- (The cosmetic toast's own: its purple, from the toast's glass and rollers; the tray under it was
	-- the dark gold one every toast had, "doesn't match", the user, 2026-12-18.)
	local PILL_PURPLE, EDGE_PURPLE = { 0.2, 0.09, 0.28, 1 }, { 0.72, 0.5, 0.9 }
	local TRAY_PURPLE = { fill = { 0.11, 0.045, 0.16, 0.95 }, edge = EDGE_PURPLE }
	local TRAY_DARK, TRAY_BROWN ={ fill = { 0.04, 0.03, 0.02, 0.95 }, edge = EDGE }, { fill = { 0.1, 0.065, 0.03, 0.95 }, edge = EDGE_BROWN }
	LOOKS.lootgold = { layout = "art", textBottom = 60, buttons = "pill", tab = PILL_DARK, tabEdge = EDGE, tray = TRAY_DARK, link = WORDS, bar = WORDS,
		castColor = { 1, 0.78, 0.12 }, trayBack = "trayLoot", tabBack = "buttonLoot",
		art = { file = LOOT, w = 1024, h = 256, box = { 585, 82, 818, 135 }, scale = 1.3 }, padTop = 4,
		frame = { file = LOOT, w = 1024, h = 256, box = { 750, 146, 808, 203 }, scale = 0.9, x = 10, y = 9 },
		face = 40, faceAt = { 16, 15 }, text = { x = 74, hy = 8, ny = 28 }, heading = true, headingColor = WORDS,
		name = { 1, 1, 1 }, line = { 0.85, 0.8, 0.7 } }
	LOOKS.lootsilver = { layout = "art", textBottom = 78, buttons = "pill", tab = PILL_BLACK, tabEdge = SILVER_EDGE, tray = TRAY_SILVER, link = SILVER, bar = SILVER,
		castColor = { 0.82, 0.86, 0.94 }, trayBack = "traySilver", tabBack = "buttonSilver", rim = SILVER,
		art = { file = LOOT, w = 1024, h = 256, box = { 300, 158, 556, 235 }, scale = 1.2 },
		frame = { file = LOOT, w = 1024, h = 256, box = { 949, 3, 1006, 60 }, scale = 0.95, x = 18, y = 19 },
		face = 40, faceAt = { 25, 26 }, text = { x = 90, hy = 14, ny = 38 }, textRight = 24, heading = true,
		headingFixed = "You received", headingColor = { 0.9, 0.88, 0.8 },
		name = { 0.78, 0.45, 1 }, line = { 0.85, 0.8, 0.7 } }
	LOOKS.recipe = { layout = "art", textBottom = 69, buttons = "pill", tab = PILL_BROWN, tabEdge = EDGE, tray = TRAY_BROWN, link = WORDS, bar = WORDS,
		castColor = { 0.9, 0.62, 0.3 }, trayBack = "trayRecipe", tabBack = "buttonRecipe",
		art = { file = "Interface\\LootFrame\\RecipeToast", w = 512, h = 128, box = { 3, 5, 312, 90 }, scale = 1 },
		face = 52, faceAt = { 21, 14 }, text = { x = 88, hy = 10, ny = 30 }, textRight = 24, heading = true, headingColor = WORDS,
		name = { 1, 1, 1 }, line = { 0.9, 0.85, 0.75 } }
	LOOKS.scroll = { layout = "art", textBottom = 66, buttons = "pill", tab = PILL_BROWN, tabEdge = EDGE, tray = TRAY_BROWN, link = WORDS, bar = WORDS,
		castColor = { 1, 0.82, 0.38 }, trayBack = "trayScroll", tabBack = "buttonScroll",
		art = { file = "Interface\\AchievementFrame\\UI-Achievement-Alert-Background", w = 512, h = 128,
			box = { 2, 2, 312, 90 }, scale = 1 },
		frame = { file = "Interface\\AchievementFrame\\UI-Achievement-IconFrame", w = 128, h = 128,
			box = { 6, 6, 68, 68 }, scale = 0.8, x = 14, y = 18 },
		face = 40, faceAt = { 19, 23 }, text = { x = 84, ny = 32 }, textRight = 34,
		name = { 1, 1, 1 }, line = { 0.95, 0.9, 0.8 } }
	LOOKS.lootwin = { layout = "art", textBottom = 83, buttons = "pill", itemRows = true, tab = { 0.07, 0.06, 0.05, 0.95 }, tabEdge = { 0.5, 0.5, 0.55 },
			link = { 0.4, 1, 0.4 }, bar = WORDS,
		art = { file = "Interface\\LootFrame\\UI-LootPanel", w = 256, h = 256, box = { 3, 3, 192, 254 }, scale = 1 },
		face = 52, faceAt = { 12, 12 }, text = { x = 14 }, nameAt = { 73, 15, 84 }, nameSize = 8.5, lineAt = { 76, 40, 100 },
		stack = { x = 23, y = 77, w = 148, h = 21, pitch = 25 },
		name = { 1, 1, 1 }, line = { 0.85, 0.8, 0.7 } }
	LOOKS.cosmetic = { layout = "art", textBottom = 75, buttons = "pill", tab = PILL_PURPLE, tabEdge = EDGE_PURPLE, tray = TRAY_PURPLE, link = { 0.95, 0.85, 1 }, bar = EDGE_PURPLE,
		castColor = { 0.78, 0.55, 1 }, trayBack = "trayPurple", tabBack = "buttonPurple", rim = { 0.85, 0.62, 1 },
		art = { file = "Interface\\LootFrame\\CosmeticToast", w = 512, h = 128, box = { 2, 3, 302, 106 }, scale = 1 },
		face = 52, faceAt = { 34, 25 }, text = { x = 96, hy = 26, ny = 40 }, textRight = 38, nameSize = 14, heading = true,
		headingColor = { 0.92, 0.75, 1 }, name = { 1, 1, 1 }, line = { 0.9, 0.85, 0.95 } }
end
-- The timer as a slim cast bar in the card's color (the looks with a tray, style.castColor),
-- from the game's own cast bar art; a client without it keeps the thin line. On ns: this
-- chunk is at the local cap. The atlases are looked up once; the textures made once a card.
ns.EMOTE_CAST = { height = 8, fill = "ui-castingbar-filling-standard", back = "ui-castingbar-background",
	frame = "ui-castingbar-frame", pip = "ui-castingbar-pip" }
function ns.EmoteCastArt()
	local art = ns.EMOTE_CAST
	if art.info == nil then
		local info = C_Texture and C_Texture.GetAtlasInfo
		local fill, pip = info and info(art.fill), info and info(art.pip)
		art.info = fill and pip and info(art.back) and info(art.frame) and fill.leftTexCoord
			and { fill = fill, pip = pip } or false
	end
	return art.info
end
-- The timer with left (1 whole, 0 gone) of its width: the cast fill is cut, not squeezed.
function ns.EmoteDrain(c, left)
	c.bar:SetWidth(math.max(1, (c.barWidth or 100) * left))
	local fill = c.barFill
	if fill then
		c.bar:SetTexCoord(fill.leftTexCoord, fill.leftTexCoord + (fill.rightTexCoord - fill.leftTexCoord) * left,
			fill.topTexCoord, fill.bottomTexCoord)
	end
end
-- Dresses c.bar (placed and sized by the layout) as the style's timer.
function ns.EmoteCastBar(c, style)
	local art = style.castColor and style.bar and ns.EmoteCastArt()
	local back, edge, pip = c.castBack, c.castFrame, c.castPip
	if not art then
		if c.barFill then
			c.barFill = nil
			c.bar:SetTexCoord(0, 1, 0, 1)
			c.bar:SetDesaturated(false)
			c.bar:SetVertexColor(1, 1, 1, 1)
		end
		if style.bar then c.bar:SetColorTexture(style.bar[1], style.bar[2], style.bar[3], 0.8) end
		c.bar:SetHeight(2)
		if back then back:Hide() edge:Hide() pip:Hide() end
		return
	end
	local names, color = ns.EMOTE_CAST, style.castColor
	if not back then
		back = c.front:CreateTexture(nil, "ARTWORK", nil, -1)
		edge = c.front:CreateTexture(nil, "ARTWORK", nil, 1)
		pip = c.front:CreateTexture(nil, "OVERLAY")
		back:SetAtlas(names.back)
		edge:SetAtlas(names.frame)
		pip:SetAtlas(names.pip)
		pip:SetDesaturated(true)
		back:SetPoint("BOTTOMLEFT", c.bar, "BOTTOMLEFT")
		edge:SetPoint("TOPLEFT", back, "TOPLEFT", -1, 1)
		edge:SetPoint("BOTTOMRIGHT", back, "BOTTOMRIGHT", 1, -1)
		pip:SetPoint("CENTER", c.bar, "RIGHT")
		pip:SetSize(16 * (art.pip.width or 6) / (art.pip.height or 22), 16)
		c.castBack, c.castFrame, c.castPip = back, edge, pip
	end
	c.barFill = art.fill
	c.bar:SetTexture(art.fill.file)
	c.bar:SetDesaturated(true)
	c.bar:SetVertexColor(color[1], color[2], color[3], 1)
	c.bar:SetHeight(names.height)
	pip:SetVertexColor(color[1], color[2], color[3], 1)
	back:SetSize(c.barWidth or 100, names.height)
	back:Show() edge:Show() pip:Show()
	ns.EmoteDrain(c, 1)
end

-- A text smaller a point at a time till it fits: its words no wider than room
-- and, with a bottom, its last line ending above it (top: where it starts,
-- the same way). At a big text size the art looks' line wrapped onto the
-- emotes or sat on the art's border (run q6936, 2026-12-18). Not under 7.
-- Not a local: this chunk is at the cap.
function ns.EmoteFitText(text, room, top, bottom)
	local file, size, flags = text:GetFont()
	if not (file and size) then return end
	-- (A line: narrower first, down to half its size; past that it may wrap, so
	-- long as it ends above the bottom. A name: narrower, down to 7, never wrapped.)
	local least = bottom and size * 0.5 or 7
	for _ = 1, 12 do
		if size <= 7 then return end
		local wide = size > least and text:GetUnboundedStringWidth() > room + 0.5
		if not (wide or (bottom and top + text:GetStringHeight() > bottom)) then return end
		size = size - 1
		ns.SetTextFont(text, file, size, flags)
	end
end
-- Whether this client has a look's sheet (asked once, kept): the game's own
-- art isn't on every client. Nothing to ask with: yes.
function ns.EmoteArtOk(style)
	if style.artOk == nil then
		local ok = true
		if C_Texture and C_Texture.GetFileIDFromPath then
			ok = C_Texture.GetFileIDFromPath(style.art.file) ~= nil
		end
		style.artOk = ok
	end
	return style.artOk
end
-- A piece of a sheet on texture: its pixel box as tex coords, at scale.
function ns.EmoteArtPiece(texture, piece)
	local box = piece.box
	texture:SetTexture(piece.file)
	texture:SetTexCoord(box[1] / piece.w, box[3] / piece.w, box[2] / piece.h, box[4] / piece.h)
	local w, h = math.floor((box[3] - box[1]) * piece.scale + 0.5), math.floor((box[4] - box[2]) * piece.scale + 0.5)
	texture:SetSize(w, h)
	return w, h
end
-- (Classic iron: Classic's card on pitted iron.)
LOOKS.classiciron = {}
for key, value in pairs(LOOKS.classic2) do LOOKS.classiciron[key] = value end
LOOKS.classiciron.back = "iron"
LOOKS.classiciron.trayBack = "trayIron"
local LOOK_ORDER = { "classic2", "classiciron", "quest", "classic", "parchment", "bubble", "subtitle", "banner", "wheel",
	"lootgold", "lootsilver", "recipe", "scroll", "lootwin", "cosmetic" }
local LOOK_NAMES = { classic2 = "Classic", classiciron = "Classic iron", quest = "Quest window", classic = "Classic (old)", parchment = "Parchment letter", bubble = "Speech bubble",
	subtitle = "Subtitle", banner = "Banner", wheel = "Wheel", lootgold = "Loot toast", lootsilver = "Item received",
	recipe = "Recipe toast", scroll = "Achievement scroll", lootwin = "Loot window", cosmetic = "Cosmetic toast" }
local LOOK_TIPS = {
	classic2 = "Burnt parchment in a worn metal rim, and the emotes as rounded buttons in a tray under the words.",
	classiciron = "As Classic, on pitted iron.",
	quest = "The game's quest window at a card's size: their face in the ring, their name in the title bar, " ..
		"the words on torn parchment.",
	classic = "The first Classic: a dark panel with the Visions Style border and the emotes as the game's buttons.",
	parchment = "A letter on the game's mail paper with a brown edge, their face in a red seal, and the emotes " ..
		"on brown tabs.",
	bubble = "The game's own chat bubble, as speech from behind you, pointing at their face.",
	subtitle = "Outlined words on a dark band that fades out at both ends, like movie subtitles, with the " ..
		"emotes on dark tabs. Their face isn't shown.",
	banner = "A dark panel with a heading like A KINDNESS or SAVED above the name. " ..
		"Their face isn't shown.",
	wheel = "Their face in a dark disc with the emotes around it, like Cinematic's wheels.",
	lootgold = "The game's loot toast with a gold edge: their face in the item frame, the emotes on tabs below.",
	lootsilver = "The game's Item received toast in silver, their face in a purple item frame.",
	recipe = "The game's recipe toast, a brown bar with a round window for their face.",
	scroll = "The game's gold achievement banner, their face in the achievement frame.",
	lootwin = "The game's loot window: their face in the ring, the emotes as loot rows.",
	cosmetic = "The game's purple cosmetic toast, for the big moments.",
}
-- (The Quest window card for new installs and resets, since 2026-12-19. A saved look stays.)
DEFAULTS.emoteVisionLook = "quest"
-- The banner's heading over the name, by moment.
local HEADINGS = { Buff = "A KINDNESS", Res = "SAVED", Emote = "A GREETING", Summon = "SUMMONED",
	Trade = "A FAIR TRADE", Level = "LEVEL UP", Dungeon = "VICTORY", Duel = "THE DUEL", Join = "WELCOME",
	Leave = "FAREWELL", Joined = "WELL MET", Achievement = "WELL DONE", Boss = "VICTORY",
	YouLevel = "LEVEL UP", Guild = "WELL MET", Ally = "WELL MET", Eyes = "EYES MEET", Stalked = "STALKED", Campfire = "A WARM FIRE" }
local BUTTON_W, BUTTON_H, BUTTON_GAP, ROW_GAP = 84, 24, 8, 6
-- The face's glow: circles this far out past the face, and how strong each.
local GLOW_STEPS = { { 4, 0.35 }, { 6, 0.25 }, { 8, 0.17 }, { 10, 0.1 }, { 12, 0.06 } }
local WHEEL_DISC, WHEEL_REACH = 170, 74 -- the wheel's disc, and how far out its emotes sit (on its edge)

local ROMAN = not ({ ruRU = true, koKR = true, zhCN = true, zhTW = true })[GetLocale and GetLocale() or ""]
local function StyleText(text, look, outline)
	text.base = text.base or { text:GetFont() }
	local file, size, flags = text.base[1], text.base[2], text.base[3]
	if not (file and size) then return end
	if ROMAN then file = ns.StyleFontFile(look.emoteFont) or file end
	flags = ns.OutlinedFlags(flags, look.emoteOutline)
	-- (No panel behind it: an outline always, to read over the world.)
	if outline and not tostring(flags or ""):find("OUTLINE") then flags = "OUTLINE" end
	ns.SetTextFont(text, file, size * (tonumber(look.emoteTextSize) or 1) * ns.VisionTextScale(), flags)
	ns.SetTextShadow(text, look.emoteShadow)
end
local function Color(text, color)
	if color then text:SetTextColor(color[1], color[2], color[3], 1) end
end

local Hide, Next

local function LookNow()
	local style = LOOKS[ns.EmoteOpt("emoteVisionLook")] or LOOKS.classic2
	if style.art and not ns.EmoteArtOk(style) then return LOOKS.classic2 end
	if style.layout == "quest" and not ns.EmoteQuestOk() then return LOOKS.classic2 end
	return style
end

local function Place()
	local scale = tonumber(ns.EmoteOpt("emoteVisionScale")) or 1
	card:SetScale(scale)
	card:ClearAllPoints()
	-- (To start with: its left edge on theirs, a little above their box.)
	if ns.EmoteOpt("emoteVisionSpot") ~= "own" and ns.SpeechBehindSpot then
		local left, bottom, _, height = ns.SpeechBehindSpot()
		if type(left) == "number" and type(bottom) == "number" then
			-- (Whole units: a card between pixels draws its thin edges broken.)
			card:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", math.floor(left / scale + 0.5),
				math.floor((bottom + height + SPEECH_GAP) / scale + 0.5))
			return
		end
	end
	card:SetPoint("BOTTOM", UIParent, "BOTTOM", math.floor((tonumber(ns.EmoteOpt("emoteVisionX")) or 0) / scale + 0.5),
		math.floor((tonumber(ns.EmoteOpt("emoteVisionY")) or 260) / scale + 0.5))
end

-- A rounded box in the addon's own round panel art (Style's ns.RoundBox: a fill and a thin
-- line, both with round corners), for Classic's panel, tray and buttons. Gives whether it
-- drew; false (Style left out, art missing) and the caller sets a backdrop instead. The
-- game's backdrop edges have studs for corners, none round. (A field of ns: the main
-- chunk is at the 200-local cap.)
ns.EMOTE_TRAY = { fill = { 0, 0, 0, 0.45 }, edge = { 0.62, 0.48, 0.18, 1 } } -- (Classic's tray)
function ns.EmoteRounded(frame, fill, edge, corner)
	if not (ns.RoundBox and ns.RoundBox(frame, fill, edge, corner)) then
		if frame.roundFlat then frame.roundFlat:Hide() end
		return false
	end
	if not frame.emoteRound then
		frame.emoteRound = true
		frame:SetBackdrop(nil) -- (once: the old edge and fill gone, the round art in their place)
	end
	return true
end

-- Classic's border: the chamfered metal box on the game's minimap border
-- sheet (the zone name's), tinted bronze: its corners kept their shape, its
-- sides stretched. The art brings its own light and dark. color: Visions
-- Style's line color in place of the bronze. on false: taken off. Gives
-- whether it drew (false: a client without the sheet keeps the plain line).
-- 8 textures made once a card; nothing per frame.
-- (box: the art's pixels on the sheet; corner: of those, a corner's side;
-- size: that corner on the card; out: how far past the card's edge.)
ns.EMOTE_WORN = { art = { file = "Interface\\Minimap\\UI-Minimap-Border" },
	box = { 84, 1, 254, 26 }, sheet = 256, corner = 10, size = 14, out = 2.5,
	color = { 1, 0.83, 0.54 } }
local function MakeWornEdge(panel)
	local worn = ns.EMOTE_WORN
	local l, t, r, b = worn.box[1], worn.box[2], worn.box[3], worn.box[4]
	local c, size = worn.corner, worn.sheet
	local across = { l / size, (l + c) / size, (r - c) / size, r / size }
	local down = { t / size, (t + c) / size, (b - c) / size, b / size }
	local pieces = {}
	for row = 1, 3 do
		for column = 1, 3 do
			if not (row == 2 and column == 2) then
				local piece = panel:CreateTexture(nil, "BORDER")
				piece:SetTexture(worn.art.file)
				piece:SetTexCoord(across[column], across[column + 1], down[row], down[row + 1])
				if ns.ThemeNoSnap then ns.ThemeNoSnap(piece) end
				pieces[#pieces + 1] = piece
			end
		end
	end
	local tl, top, tr, left, right, bl, bottom, br = unpack(pieces)
	local out = worn.out
	tl:SetPoint("TOPLEFT", -out, out)
	tr:SetPoint("TOPRIGHT", out, out)
	bl:SetPoint("BOTTOMLEFT", -out, -out)
	br:SetPoint("BOTTOMRIGHT", out, -out)
	for _, piece in ipairs({ tl, tr, bl, br }) do piece:SetSize(worn.size, worn.size) end
	local function Between(piece, a, aPoint, z, zPoint)
		piece:SetPoint("TOPLEFT", a, aPoint)
		piece:SetPoint("BOTTOMRIGHT", z, zPoint)
	end
	Between(top, tl, "TOPRIGHT", tr, "BOTTOMLEFT")
	Between(left, tl, "BOTTOMLEFT", bl, "TOPRIGHT")
	Between(right, tr, "BOTTOMLEFT", br, "TOPRIGHT")
	Between(bottom, bl, "TOPRIGHT", br, "BOTTOMLEFT")
	return pieces
end
function ns.EmoteWornEdge(panel, on, color)
	if not (on and ns.EmoteArtOk(ns.EMOTE_WORN)) then
		for _, piece in ipairs(panel.wornEdge or {}) do piece:Hide() end
		return false
	end
	panel.wornEdge = panel.wornEdge or MakeWornEdge(panel)
	color = color or ns.EMOTE_WORN.color
	for _, piece in ipairs(panel.wornEdge) do
		piece:SetDesaturated(true)
		piece:SetVertexColor(color[1], color[2], color[3], 1)
		piece:Show()
	end
	return true
end

-- The weathered backgrounds, under the worn border: burnt parchment or pitted
-- iron on Classic's card (back), a darker grain on a look's tray (trayBack) and
-- scorched parchment on its rounded emotes (tabBack). The game's own art,
-- tinted, over the border art's dark inside and just within its line, its
-- corners cut as the border's. Iron tiles; the parchment's burnt edges are part
-- of its art, so it is nine-sliced and keeps their width. Drawn again only when
-- the frame's size or look changes; textures made once, nothing per frame:
-- about 45 on a card or a tray, 13 (iron), 15 on each button.
do
	local PAPER = "Interface\\AchievementFrame\\UI-Achievement-Parchment-Horizontal"
	-- (near, far: the inset from the left and top, from the right and bottom;
	-- cut: the corner's; slice: the burnt edge in the art, and on the frame;
	-- least: no side as short as this.)
	local function Paper(tint, corner, more)
		local back = { art = { file = PAPER .. (more and more.colored and "" or "-Desaturated") },
			w = 512, h = 256, slice = { art = 65, card = corner }, tint = tint, least = corner * 2 }
		if more and more.button then back.near, back.far, back.cut = 2, 2, 1 end
		return back
	end
	local function Iron(tint, least)
		return { art = { file = "Interface\\BankFrame\\Bank-Background" }, w = 256, h = 256,
			tint = { tint, tint, tint }, least = least }
	end
	ns.EMOTE_BACKS = {
		parchment = Paper({ 0.829, 0.674, 0.492 }, 32),
		iron = Iron(0.595, 64),
		tray = Paper({ 0.62, 0.44, 0.26 }, 16),
		-- (Each game-art look's own, its card's color: one brown under all four
		-- "still dont match color wise", the user, 2026-12-19.)
		trayLoot = Paper({ 0.26, 0.27, 0.3 }, 16),
		traySilver = Paper({ 0.25, 0.28, 0.39 }, 16),
		trayRecipe = Paper({ 0.85, 0.55, 0.33 }, 16),
		trayScroll = Paper({ 0.98, 0.79, 0.33 }, 16),
		trayIron = Iron(0.4, 16),
		trayPurple = Paper({ 0.5, 0.3, 0.66 }, 16),
		-- (The quest window's: its own stone, warmed.)
		trayQuest = { art = { file = "Interface\\FrameGeneral\\UI-Background-Rock" }, w = 1024, h = 1024,
			tint = { 1, 0.7, 0.42 }, least = 16 },
		buttonLoot = Paper({ 0.29, 0.29, 0.34 }, 9, { button = true }),
		buttonSilver = Paper({ 0.27, 0.31, 0.43 }, 9, { button = true }),
		buttonRecipe = Paper({ 0.94, 0.6, 0.36 }, 9, { button = true }),
		buttonScroll = Paper({ 1, 0.86, 0.36 }, 9, { button = true }),
		buttonPurple = Paper({ 0.38, 0.2, 0.52 }, 9, { button = true }),
	}
end
do
	-- (Card units: the inset from the left and top, from the right and bottom, the corner's
	-- cut; and the art's pixels per unit.)
	local NEAR, FAR, CUT, TEXEL = 1.5, 3.5, 6, 1.2
	local function HideFrom(pieces, first)
		for i = first, #pieces do pieces[i]:Hide() end
	end
	-- The art's cells across or down: { from, to (card), from, to (art, 0-1) }.
	local function Cells(back, long, art)
		local s = back.slice
		if not s then return { { 0, long, 0, long * TEXEL / art } } end
		local e = s.art / art
		return { { 0, s.card, 0, e }, { s.card, long - s.card, e, 1 - e }, { long - s.card, long, 1 - e, 1 } }
	end
	local function Draw(panel)
		local back = panel.backKind and ns.EMOTE_BACKS[panel.backKind]
		if not back then return end
		local wide, high = panel:GetWidth() or 0, panel:GetHeight() or 0
		if wide <= back.least or high <= back.least then return end -- (not sized yet)
		local near, far, cut = back.near or NEAR, back.far or FAR, back.cut or CUT
		if panel.backDrawn == panel.backKind and panel.backWide == wide and panel.backHigh == high then return end
		panel.backDrawn, panel.backWide, panel.backHigh = panel.backKind, wide, high
		-- The cut corners as one-unit strips, and the middle.
		local rows = { { near, wide - far, near + cut, high - far - cut } }
		for i = 0, cut - 1 do
			rows[#rows + 1] = { near + cut - i, wide - far - cut + i, near + i, near + i + 1 }
			rows[#rows + 1] = { near + cut - i, wide - far - cut + i, high - far - i - 1, high - far - i }
		end
		local across, down = Cells(back, wide, back.w), Cells(back, high, back.h)
		local pieces, used = panel.backPieces, 0
		for _, r in ipairs(rows) do
			for _, a in ipairs(across) do
				for _, d in ipairs(down) do
					local x0, x1 = math.max(r[1], a[1]), math.min(r[2], a[2])
					local y0, y1 = math.max(r[3], d[1]), math.min(r[4], d[2])
					if x1 > x0 and y1 > y0 then
						used = used + 1
						local t = pieces[used]
						if not t then
							t = panel:CreateTexture(nil, "ARTWORK")
							pieces[used] = t
						end
						local u, v = (a[4] - a[3]) / (a[2] - a[1]), (d[4] - d[3]) / (d[2] - d[1])
						t:SetTexture(back.art.file, "REPEAT", "REPEAT")
						t:SetTexCoord(a[3] + (x0 - a[1]) * u, a[3] + (x1 - a[1]) * u,
							d[3] + (y0 - d[1]) * v, d[3] + (y1 - d[1]) * v)
						t:SetVertexColor(back.tint[1], back.tint[2], back.tint[3], 1)
						t:ClearAllPoints()
						t:SetPoint("TOPLEFT", panel, "TOPLEFT", x0, -y0)
						t:SetSize(x1 - x0, y1 - y0)
						t:Show()
					end
				end
			end
		end
		panel.backUsed = used
		HideFrom(pieces, used + 1)
	end
	-- kind: a name in ns.EMOTE_BACKS; nil or false takes it off. A client without
	-- the art keeps the plain dark fill.
	function ns.EmoteCardBack(panel, kind)
		local back = kind and ns.EMOTE_BACKS[kind]
		if not (back and ns.EmoteArtOk(back)) then
			if panel.backKind then
				panel.backKind, panel.backDrawn, panel.backUsed = nil, nil, 0
				HideFrom(panel.backPieces, 1)
			end
			return
		end
		panel.backKind, panel.backPieces = kind, panel.backPieces or {}
		if not panel.backHooked then
			panel.backHooked = true
			panel:HookScript("OnSizeChanged", Draw)
		end
		Draw(panel)
	end
end

-- The Quest window look's frame, all the game's own art: the rock the quest
-- window is filled with, a burnt parchment, and its metal frame (with the
-- portrait ring, or without). Made on a card the first time the look is laid out
-- on it; pieces are placed again only when the card's height changes. Nothing per
-- frame. A client without the art shows Classic.
do
	local CORNER = "UI-Frame-PortraitMetal-CornerTopLeft"
	local ROCK = "Interface\\FrameGeneral\\UI-Background-Rock"
	-- (The parchment with its burnt edge, 512 x 256: the edge in the art's
	-- pixels, and on the card.)
	local PAPER = "Interface\\AchievementFrame\\UI-Achievement-Parchment-Horizontal"
	local EDGE_ART, EDGE = 65, 20
	-- (The frame drawn this much bigger than the game's: a taller title bar.)
	local UP = 1.25
	-- (The frame's bottom corners, cut short: at the game's full height they
	-- ran up past the top ones on a card this low and left a step under the ring.)
	local FOOT = 32
	local function Info(atlas)
		local a = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
		if a and type(a.width) == "number" then return a end
	end
	local ok
	function ns.EmoteQuestOk()
		if not ok then ok = (_G.NineSliceUtil and Info(CORNER)) and true or false end
		return ok
	end
	-- The parchment, burnt on all four sides: the art cut in nine, so its edge
	-- keeps its width at any size. 9 textures.
	local function Paper(quest, x, y, w, h)
		if quest.paperW == w and quest.paperH == h then return end
		quest.paperW, quest.paperH = w, h
		local edge = math.min(EDGE, h / 2)
		local eu, ev = EDGE_ART / 512, EDGE_ART / 256
		local cols = { { 0, edge, 0, eu }, { edge, w - edge, eu, 1 - eu }, { w - edge, w, 1 - eu, 1 } }
		local rows = { { 0, edge, 0, ev }, { edge, h - edge, ev, 1 - ev }, { h - edge, h, 1 - ev, 1 } }
		local n = 0
		for _, c in ipairs(cols) do
			for _, r in ipairs(rows) do
				n = n + 1
				local piece = quest.paper[n]
				if not piece then
					piece = quest:CreateTexture(nil, "BORDER")
					piece:SetTexture(PAPER)
					quest.paper[n] = piece
				end
				piece:SetTexCoord(c[3], c[4], r[3], r[4])
				piece:ClearAllPoints()
				piece:SetPoint("TOPLEFT", quest, "TOPLEFT", x + c[1], -(y + r[1]))
				piece:SetSize(c[2] - c[1], r[2] - r[1])
			end
		end
	end
	-- One of the frame's corners, only its top or bottom part, high units of it.
	local function Crop(piece, atlas, high, bottom)
		local a = piece and Info(atlas)
		if not a then return end
		high = math.min(high, a.height)
		local share = (a.bottomTexCoord - a.topTexCoord) * high / a.height
		piece:SetTexture(a.file or a.filename)
		piece:SetTexCoord(a.leftTexCoord, a.rightTexCoord, bottom and a.bottomTexCoord - share or a.topTexCoord,
			bottom and a.bottomTexCoord or a.topTexCoord + share)
		piece:SetSize(a.width, high)
	end
	local function Edge(quest, portrait, high)
		local edge = quest.edges[portrait]
		if not edge then
			edge = CreateFrame("Frame", nil, quest)
			edge:SetAllPoints()
			edge:SetScale(UP) -- (on the card's own corners: only its offsets and pieces grow)
			edge:SetFrameLevel(quest:GetFrameLevel() + 2)
			pcall(_G.NineSliceUtil.ApplyLayoutByName, edge, portrait and "PortraitFrameTemplate" or "ButtonFrameTemplateNoPortrait")
			quest.edges[portrait] = edge
		end
		if edge.high ~= high then
			edge.high = high
			-- (The frame stands 16 above the card and 3 below it, in its own units.)
			local top = high / UP + 19 - FOOT
			Crop(edge.TopLeftCorner, portrait and CORNER or "UI-Frame-Metal-CornerTopLeft", top)
			Crop(edge.TopRightCorner, "UI-Frame-Metal-CornerTopRight", top)
			Crop(edge.BottomLeftCorner, "UI-Frame-Metal-CornerBottomLeft", FOOT, true)
			Crop(edge.BottomRightCorner, "UI-Frame-Metal-CornerBottomRight", FOOT, true)
		end
		return edge
	end
	-- card: laid out as high as height, its parchment from y down.
	function ns.EmoteQuestFrame(card, portrait, height, width, y)
		local quest = card.quest
		if not quest then
			quest = CreateFrame("Frame", nil, card)
			quest:SetAllPoints()
			quest:SetFrameLevel(card:GetFrameLevel() + 1)
			quest.paper, quest.edges = {}, {}
			local rock = quest:CreateTexture(nil, "BACKGROUND")
			rock:SetPoint("TOPLEFT", 2, -2)
			rock:SetPoint("BOTTOMRIGHT", -2, 2)
			rock:SetTexture(ROCK, "REPEAT", "REPEAT")
			rock:SetHorizTile(true)
			rock:SetVertTile(true)
			rock:SetVertexColor(1, 0.65, 0.38) -- (dark leather, with the frame's bronze and the page)
			card.quest = quest
		end
		-- (Down to the bottom rim: the tray and the timer line lie on it.)
		Paper(quest, 9, y, width - 17, height - y - 5)
		portrait = portrait and true or false
		if quest.edges[not portrait] then quest.edges[not portrait]:Hide() end
		Edge(quest, portrait, height):Show()
		quest:Show()
	end
end

-- The panel behind the words, as the style says (classic: Visions Style's
-- border).
local function Panel(style)
	local panel = card.panel
	if not style.worn then
		ns.EmoteWornEdge(panel, false)
		ns.EmoteCardBack(panel)
	end
	if panel.emoteRound and style.panel ~= "rounded" then
		-- (Another look's panel: the round art off, its own backdrop set below.)
		panel.emoteRound = false
		if ns.HideThemeSlice then ns.HideThemeSlice(panel) end
		if panel.roundFlat then panel.roundFlat:Hide() end
	end
	panel:SetShown(style.panel ~= nil and style.panel ~= "bubble" and style.panel ~= "shade")
	card.bubble:SetShown(style.panel == "bubble")
	if panel.wash then panel.wash:SetShown(type(style.panel) == "table" and style.panel.paper == true) end
	for _, half in ipairs(card.shade) do half:SetShown(style.panel == "shade") end
	for _, half in ipairs(card.backing) do half:SetShown(style.layout == "wheel") end
	local lineColor -- (Classic's: Visions Style's line color, its tray's rim too)
	if style.panel == "visions" then
		local kind, size, r, g, b = ns.StyleBorder(Look(), "emoteBorder", BORDER_GOLD)
		if kind == "line" then
			panel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8",
				edgeSize = size })
			panel:SetBackdropBorderColor(r, g, b, 1)
		elseif kind == "game" then
			panel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8",
				edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
				insets = { left = 3, right = 3, top = 3, bottom = 3 } })
			panel:SetBackdropBorderColor(BORDER_GOLD[1], BORDER_GOLD[2], BORDER_GOLD[3], 1)
		else
			panel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
		end
		panel:SetBackdropColor(0.04, 0.04, 0.05, 0.9)
	elseif style.panel == "rounded" then
		-- (Rounded corners: the game's tooltip edge, its color Visions Style's line color if
		-- that has one, else the gold. The fill sits inside the curve.)
		-- (The game's gold dialog border in its own color: the thin tooltip line tinted gold
		-- was too faint on screen, lab edge ink 0.47 against 1.3, run q2d9e.)
		-- (2026-12-18, run 7: that edge's corners are square studs. Now the addon's round art, a
		-- bright gold line, corners 12; the game's gold dialog edge only where that art is out.)
		local kind, _, r, g, b = ns.StyleBorder(Look(), "emoteBorder", BORDER_GOLD)
		local line = kind == "line" and { r, g, b, 1 } or { 0.95, 0.76, 0.26, 1 }
		local worn = style.worn and ns.EmoteArtOk(ns.EMOTE_WORN)
		if worn then line = { 0, 0, 0, 0 } end
		local rounded = ns.EmoteRounded(panel, { 0.04, 0.04, 0.05, 0.92 }, line, 12)
		lineColor = kind == "line" and { r, g, b } or nil
		ns.EmoteWornEdge(panel, rounded and worn, lineColor)
		ns.EmoteCardBack(panel, rounded and worn and style.back)
		if not rounded then
			panel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8",
				edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", edgeSize = 16,
				insets = { left = 5, right = 5, top = 5, bottom = 5 } })
			if kind == "line" then panel:SetBackdropBorderColor(r, g, b, 1)
			else panel:SetBackdropBorderColor(1, 1, 1, 1) end
			panel:SetBackdropColor(0.04, 0.04, 0.05, 0.92)
		end
	elseif type(style.panel) == "table" and style.panel.paper then
		-- (The letter's: the paper of the game's quest window (2026-12-18, the user: the mail
		-- paper was too bright), the rounded tooltip edge in brown. The paper is a piece of
		-- QuestBG without its torn edge, drawn inside the edge; the backdrop only draws the edge.)
		panel:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16,
			insets = { left = 4, right = 4, top = 4, bottom = 4 } })
		local edge = style.panel.edge
		panel:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1)
		if not panel.wash then
			panel.wash = panel:CreateTexture(nil, "BORDER")
			panel.wash:SetPoint("TOPLEFT", 4, -4)
			panel.wash:SetPoint("BOTTOMRIGHT", -4, 4)
		end
		panel.wash:SetTexture("Interface\\QuestFrame\\QuestBG")
		panel.wash:SetTexCoord(0.03, 0.55, 0.03, 0.61)
		panel.wash:SetVertexColor(1, 1, 1, 1)
	elseif type(style.panel) == "table" then
		local own = style.panel
		if own.edge then
			panel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8",
				edgeSize = own.edgeSize or 1 })
			panel:SetBackdropBorderColor(own.edge[1], own.edge[2], own.edge[3], 1)
		else
			panel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
		end
		panel:SetBackdropColor(own.bg[1], own.bg[2], own.bg[3], own.bg[4] or 1)
	end
	for _, line in ipairs({ card.lineTop, card.lineBottom }) do
		line:SetShown(style.lines ~= nil)
		if style.lines then line:SetColorTexture(style.lines[1], style.lines[2], style.lines[3], 1) end
	end
	card.rule:SetShown(style.rule ~= nil)
	if style.rule then card.rule:SetColorTexture(style.rule[1], style.rule[2], style.rule[3], 0.45) end
	card.tray:SetShown(style.tray ~= nil)
	if style.tray then
		-- (A look's own tray colors, or Classic's. Colors set again, the art kept: nothing per frame.)
		local own = type(style.tray) == "table" and style.tray
		-- (The worn rim in place of the thin line, the grain inside it.)
		local worn = style.trayBack and ns.EmoteArtOk(ns.EMOTE_WORN)
		local edge = own and own.edge or ns.EMOTE_TRAY.edge
		if worn then edge = { edge[1], edge[2], edge[3], 0 } end
		local rounded = ns.EmoteRounded(card.tray, own and own.fill or ns.EMOTE_TRAY.fill, edge, 9)
		ns.EmoteWornEdge(card.tray, rounded and worn, style.rim or lineColor)
		ns.EmoteCardBack(card.tray, rounded and worn and style.trayBack)
	end
	card.disc:SetShown(style.layout == "wheel")
	card.discEdge:SetShown(style.layout == "wheel")
	card.art:SetShown(style.layout == "art")
	if style.layout ~= "art" then card.artFrame:Hide() end
	if card.quest and style.layout ~= "quest" then card.quest:Hide() end
end

-- Plays emote at the one on the card ("none": at no one, for the group's
-- cards; a test: says so in chat instead).
local function Answer(token)
	local moment = showing
	if not moment then return end
	ArmEcho(token, moment.test)
	if moment.test then
		ns.Print(moment.atSelf and L["Emote Vision test: you'd %s."]:format(Command(token))
			or L["Emote Vision test: you'd %s %s."]:format(Command(token), moment.name))
	elseif moment.atSelf then
		-- (Your own level up: at no one, never your target. No emote can go to
		-- yourself: "player", your name and you targeted all play the at-no-one
		-- line (Forever, /cine debug levelemote 2026-11-21), so the card's
		-- emotes are ones whose line names no one.)
		local ok, err = pcall(DoEmote, token, "none")
		ns.Log("emote", ("%s card %s: DoEmote(%s, none) %s"):format(moment.kind, token, token,
			ok and "ok" or ("error " .. tostring(err))))
	elseif moment.group then
		pcall(DoEmote, token, "none")
		-- (By a fire: the campfire card's own camera, not the emote's.)
		if moment.kind == "Campfire" and ns.SatByButton then ns.SatByButton() end
	else
		local name = moment.fullName or moment.name
		-- (moment.noUnit: /cine debug fakebuff, as if their plate had gone.)
		local unit = not moment.noUnit and UnitFor(moment.guid, name) or nil
		-- (No unit for them, e.g. a stranger's plate gone behind the camera: a
		-- line of your own, "/e thanks Rinthar Darichheals.", which can't go to
		-- everyone around. No gesture: an emote with no one plays its own line
		-- too, "thanks everyone". For now only from /cine debug fakebuff e, while
		-- the game's emote by name is tried first: it has the gesture.)
		local own = not unit and moment.ownLine and ns.EmoteOwnLine(token, moment.name)
		if own then
			local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
			ns.EmoteOwnWatch()
			local ok, err = pcall(send, own, "EMOTE")
			ns.Log("emote", ("%s card %s: for %s (guid %s), no unit: /e %s %s (by %s)"):format(moment.kind, token,
				tostring(name), tostring(moment.guid), own, ok and "ok" or ("error " .. tostring(err)),
				send == SendChatMessage and "SendChatMessage" or "C_ChatInfo.SendChatMessage"))
			Hide()
			return
		end
		-- (Out of your sight, the game can't find them and plays it at everyone
		-- around you instead: say so and play nothing. With no unit for them at
		-- all, e.g. a stranger with no nameplate, there's no telling: by name.)
		local seen = unit and ns.Flag(UnitIsVisible(unit))
		-- (In the log: a stranger's Thank once went to everyone around, with
		-- nothing to say what it was played at.)
		local why = ("%s card %s: for %s (guid %s), unit %s (%s), visible %s, target %s"):format(moment.kind,
			token, tostring(name), tostring(moment.guid), tostring(unit),
			tostring(unit and Plain(UnitName(unit))), tostring(seen), tostring(Plain(UnitName("target"))))
		if unit and not seen then
			ns.Log("emote", why .. ": too far, nothing played")
			ns.Print(L["Emote Vision: %s is too far away now."]:format(moment.name))
		else
			-- (By name on Forever: the game's "Rinthar Darichheals", not our
			-- "Rinthar-Darichheals", which it knew no one by and thanked everyone
			-- around: a plate gone behind the camera, 2 s after the buff.)
			local byName = name
			if not unit and not ns.isRetail and not ns.isClassicEra and type(name) == "string" then
				byName = (name:gsub("%-", " ", 1))
			end
			local ok, err = pcall(DoEmote, token, unit or byName)
			ns.Log("emote", ("%s: DoEmote(%s, %s) %s"):format(why, token, tostring(unit or byName),
				ok and "ok" or ("error " .. tostring(err))))
		end
	end
	Hide()
end

-- A word button (the styles but Classic's): its words, a tab or frame behind
-- them if the style has one, a line under them for the letter's.
local function WordButton()
	local button = CreateFrame("Button", nil, card.front)
	-- (Two above the front: its round box (a level under) is then over the art's own textures,
	-- which sit on the front, as the loot window's rows on its art.)
	button:SetFrameLevel(card.front:GetFrameLevel() + 2)
	button.text = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	button.text:SetPoint("CENTER")
	button.back = button:CreateTexture(nil, "BACKGROUND")
	button.back:SetAllPoints()
	button.edges = {}
	for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" },
		{ "TOPRIGHT", "BOTTOMRIGHT" } }) do
		local edge = button:CreateTexture(nil, "BORDER")
		edge:SetPoint(side[1])
		edge:SetPoint(side[2])
		-- (At least one real pixel at any UI scale: a 1-unit line can round to
		-- nothing, leaving the frame broken.)
		local set = PixelUtil and (i <= 2 and PixelUtil.SetHeight or PixelUtil.SetWidth)
		if set then set(edge, 1, 1) elseif i <= 2 then edge:SetHeight(1) else edge:SetWidth(1) end
		button.edges[i] = edge
	end
	-- (Classic's rounded button: a backdrop under the words, its curve the game's tooltip edge.)
	button.pill = CreateFrame("Frame", nil, button, "BackdropTemplate")
	button.pill:SetAllPoints()
	button.pill:SetFrameLevel(math.max(0, button:GetFrameLevel() - 1))
	button.pill:EnableMouse(false)
	button.pill:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
	button.pill:Hide()
	-- (The loot window's rows: a loot slot, the game's slot border round a small icon, before the words.)
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetTexture("Interface\\Icons\\INV_Letter_02")
	button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	button.icon:SetSize(17, 17)
	button.icon:SetPoint("LEFT", button, "LEFT", 3, 0)
	button.slot = button:CreateTexture(nil, "OVERLAY")
	button.slot:SetTexture("Interface\\Buttons\\UI-Quickslot2")
	button.slot:SetSize(31, 31)
	button.slot:SetPoint("CENTER", button.icon, "CENTER")
	button.icon:Hide()
	button.slot:Hide()
	button.under =button:CreateTexture(nil, "ARTWORK")
	button.under:SetHeight(1)
	button.under:SetPoint("TOPLEFT", button.text, "BOTTOMLEFT", 0, -1)
	button.under:SetPoint("TOPRIGHT", button.text, "BOTTOMRIGHT", 0, -1)
	button:SetScript("OnEnter", function(self) self.text:SetAlpha(0.7) end)
	button:SetScript("OnLeave", function(self) self.text:SetAlpha(1) end)
	button:SetScript("OnClick", function(self) Answer(self.token) end)
	return button
end

-- A click on their face targets them, to see who it was. Addons can't target,
-- only a click may: their face is covered by a secure button (as Combat
-- Vision's rare portraits are), out of fights only (a secure button can't
-- move, show or hide in one), off as one starts. It has no parent, so the card
-- stays free to move; placed by the face's place on the screen, as the card
-- fades or moves.
local nameLink = {}
function nameLink.Button()
	if nameLink.button then return nameLink.button end
	local button = CreateFrame("Button", "CinematicEmoteTargetButton", nil, "SecureActionButtonTemplate")
	button:SetFrameStrata("FULLSCREEN")
	button:SetAttribute("type", "macro")
	button:SetAttribute("macrotext", "")
	-- (Both the press and the release, as the game's own action buttons since
	-- 10.0: the secure template acts on the one ActionButtonUseKeyDown picks,
	-- stuck on the press on Forever, and skips the other. The release alone,
	-- with useOnKeyDown off, came to the button and did nothing (tested).
	-- Left only: a right-click goes on to the card, closing it.)
	button:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
	button:SetScript("OnEnter", function(self)
		if card and card.spotOf then card.spotOf:SetAlpha(0.75) end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(L["Click to target %s"]:format(self.who or ""), 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function()
		if card then
			card.portrait:SetAlpha(1)
			card.name:SetAlpha(1)
		end
		GameTooltip:Hide()
	end)
	-- (What a click did, in the log: the target before, just after and a moment
	-- later, so a click that targets no one shows why.)
	button:HookScript("PreClick", function(self, which, down)
		self.before = Plain(UnitName("target"))
		ns.Log("emote", ("Target click %s %s: aims %s %s, useOnKeyDown %s, target before %s"):format(
			tostring(which), down and "down" or "up", tostring(self:GetAttribute("type")),
			tostring(self:GetAttribute("macrotext")),
			tostring(self:GetAttribute("useOnKeyDown")), tostring(self.before)))
	end)
	button:HookScript("PostClick", function()
		ns.Log("emote", ("Target click done: target now %s (exists %s)"):format(
			tostring(Plain(UnitName("target"))), tostring(ns.Flag(UnitExists("target")))))
		C_Timer.After(0.5, function()
			ns.Log("emote", ("Target click, half a second on: target %s"):format(tostring(Plain(UnitName("target")))))
		end)
	end)
	button:HookScript("OnClick", function(self)
		nameLink.clicked = { at = GetTime(), macro = self:GetAttribute("macrotext") }
		-- (Its time starts again: room to answer them, now you've seen who.)
		if card and card:IsShown() then
			-- (From fully faded in: from 0 it'd fade in all over again.)
			card.age, card.leaving = FADE_IN, nil
			card:SetAlpha(1)
		end
	end)
	button:SetScript("OnMouseUp", function(_, which)
		if which == "RightButton" then Hide() end
	end)
	-- (PLAYER_REGEN_DISABLED comes just before the lockdown: still free to hide.)
	button:RegisterEvent("PLAYER_REGEN_DISABLED")
	button:SetScript("OnEvent", function(self)
		self.who = nil
		self:Hide()
		if card then
			card.portrait:SetAlpha(1)
			card.name:SetAlpha(1)
		end
	end)
	button:Hide()
	nameLink.button = button
	return button
end
-- Who a click on the moment's face would target (a player's, not your
-- group's or a test's sample), or nil.
function nameLink.Wanted(moment)
	local who = moment and not moment.group and (moment.fullName or moment.name)
	local guid = moment and moment.guid
	if who and not (moment.test and not moment.tried) and (not guid or guid:find("^Player%-")) then return who end
end
-- Sets it up for the moment on the card, or puts it away.
function nameLink.Arm(moment)
	local button = nameLink.button
	local who = card and card.targetable and nameLink.Wanted(moment)
	if who then
		if InCombatLockdown() then return end
		button = nameLink.Button()
		button.who, button.whoFull, button.guid = moment.name, who, moment.guid
		nameLink.Aim(button)
	elseif button and not InCombatLockdown() then
		button.who, button.guid = nil, nil
		button:Hide()
	end
end
-- Aims it at them by name, each way it may be written: on Forever "Thoros
-- Risenhart" comes as "Thoros" and "Risenhart" (a realm's place), so
-- "Thoros", "Thoros-Risenhart" and "Thoros Risenhart"; elsewhere "Name-Realm".
-- Exact names only, so no one else is picked; one that finds no one leaves
-- the target as it is. Not by unit: /target [@nameplate3] targeted no one on
-- Forever, even typed in chat (tested; by name works); "mouseover" is no one with the mouse
-- on the button.
function nameLink.Aim(button)
	local full = button.whoFull or button.who or ""
	local first, rest = full:match("^([^%-]+)%-(.+)$")
	local lines = {}
	if first then
		-- ("First Last" last, so it wins when it finds them: "First" alone
		-- can find another player with that first name.)
		lines[1] = "/targetexact " .. first
		lines[2] = "/targetexact " .. full
		lines[3] = "/targetexact " .. first .. " " .. rest
	else
		lines[1] = "/targetexact " .. full
	end
	local macro = table.concat(lines, "\n")
	if button:GetAttribute("macrotext") ~= macro then button:SetAttribute("macrotext", macro) end
end
-- Where a click targets them from (card.spot, an empty texture): their face,
-- or on a card without one their name, its words only (not the whole width
-- the name may have). Its glow round it: circles round a face, ovals round a
-- name. Set after the card's laid out.
function nameLink.Fit(face)
	local spot = card.spot
	spot:ClearAllPoints()
	if face then
		spot:SetPoint("CENTER", card.portrait, "CENTER")
		local size = card.portrait:GetWidth()
		spot:SetSize(size, size)
		card.spotOf = card.portrait
	else
		local w, h = card.name:GetStringWidth(), card.name:GetStringHeight()
		local justify = card.name:GetJustifyH()
		if justify == "LEFT" then
			spot:SetPoint("CENTER", card.name, "LEFT", w / 2, 0)
		elseif justify == "RIGHT" then
			spot:SetPoint("CENTER", card.name, "RIGHT", -w / 2, 0)
		else
			spot:SetPoint("CENTER", card.name, "CENTER")
		end
		spot:SetSize(w + 8, h + 4)
		card.spotOf = card.name
	end
	local w, h = spot:GetSize()
	for i, circle in ipairs(card.glow) do
		local out = GLOW_STEPS[i][1]
		-- (Round a name: flat, in its own row, and faint; as strong as the
		-- face's it stacked into a solid lump over the heading.)
		if face then circle:SetSize(w + out * 2, h + out * 2) else circle:SetSize(w + out * 3, h + out * 0.5) end
	end
	card.glowStrength = face and 0.5 or 0.4
end
-- Over the spot wherever the card is now; hidden while the card's faded most
-- of the way, moved for Edit Mode, or gone.
-- The spot's glow: breathing while a click on it would target them (out of
-- fights, not yet your target), else off.
local GLOW_BREATH = 1.6 -- seconds a breath
function nameLink.Glow()
	local glow = card and card.glow
	if not glow then return end
	local button = nameLink.button
	local on = button and button.who and card.spotOf and card.spotOf:IsShown() and not InCombatLockdown()
		and Plain(UnitGUID("target")) ~= button.guid
	local breath = on and 0.4 + 0.6 * (0.5 + 0.5 * math.sin(GetTime() * 2 * math.pi / GLOW_BREATH))
	for i, circle in ipairs(glow) do
		if not on then
			if circle:IsShown() then circle:Hide() end
		else
			if not circle:IsShown() then circle:Show() end
			circle:SetAlpha(GLOW_STEPS[i][2] * breath * (card.glowStrength or 1))
		end
	end
end
function nameLink.Place()
	nameLink.Glow()
	local button = nameLink.button
	if not button or InCombatLockdown() then return end
	local face = card and card.spot
	local x, y
	if face and card.spotOf and card.spotOf:IsShown() then x, y = face:GetCenter() end
	if not (button.who and x and card.spotOf:IsVisible() and card:GetAlpha() > 0.3 and not moving)
		or UnitAffectingCombat("player") then
		button:Hide()
		return
	end
	local ui = UIParent:GetEffectiveScale()
	local k = face:GetEffectiveScale() / ui
	button:SetScale(ui)
	button:ClearAllPoints()
	button:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * k, y * k)
	button:SetSize(face:GetWidth() * k, face:GetHeight() * k)
	if not button:IsShown() then button:Show() end
end
-- In gamepad mode the card can be answered with the pad, no mouse needed,
-- while taking as little from the game as can be: only the grab button
-- (clicking the right stick in: the ping, little used) while the card is up.
-- Pressing it grabs the face buttons: bottom (A on an Xbox pad) picks the
-- first emote, left (X) the second, top (Y) the third; right (B) targets them
-- (the face click's secure button, a press of ours: addons can't target), or
-- closes a card with no one to target. They're given back once one's picked, the
-- grab button's pressed again, you move, GRAB_FOR sec pass, or the card goes.
-- Override bindings (as X-to-fish's: the gamepad bar takes presses itself),
-- out of fights only (bindings can't change in one): all given back as one starts.
nameLink.pad = { keys = { "PAD1", "PAD3", "PAD4" }, targetKey = "PAD2", bound = false, GRAB_FOR = 6 }
-- The grab buttons to pick from (emoteVisionPadGrab), on the Settings tab: not
-- the face buttons, which pick the emotes once grabbed.
nameLink.pad.GRABS = {
	{ value = "PADRSTICK", text = "Right stick click" },
	{ value = "PADLSTICK", text = "Left stick click" },
	{ value = "PADDDOWN", text = "D-pad down" },
	{ value = "PADDUP", text = "D-pad up" },
	{ value = "PADDLEFT", text = "D-pad left" },
	{ value = "PADDRIGHT", text = "D-pad right" },
}
function nameLink.pad.GrabKey()
	local key = ns.EmoteOpt("emoteVisionPadGrab")
	for _, choice in ipairs(nameLink.pad.GRABS) do
		if choice.value == key then return key, choice.text end
	end
	return "PADRSTICK", "Right stick click"
end
function nameLink.pad.On()
	return ns.IsGamePadOn and ns.IsGamePadOn() and not InCombatLockdown()
end
-- The game's own name for a button, as the pad prints it ("" if none). A pad it can't name gets
-- its "Generic" icons, numbers (the user's card read 1 3 4, 2026-12-19): the letters then.
function nameLink.pad.Label(key)
	local text = ns.PadButtonText and ns.PadButtonText(key) or ""
	local n = text:match("Gamepad_Gen_([1-4])_")
	return n and _G["KEY_PAD" .. n .. "_LTR"] or text
end
function nameLink.pad.Make()
	if nameLink.pad.owner then return end
	nameLink.pad.owner = CreateFrame("Frame")
	-- (PLAYER_REGEN_DISABLED comes just before the lockdown: still free to unbind.)
	nameLink.pad.owner:RegisterEvent("PLAYER_REGEN_DISABLED")
	nameLink.pad.owner:SetScript("OnEvent", function() nameLink.pad.Clear() end)
	-- (Down and up both: a binding's click comes on the one the game picks;
	-- each acts on the first only.)
	local function Make(name, run)
		local button = CreateFrame("Button", name, UIParent)
		button:Hide()
		button:RegisterForClicks("AnyDown", "AnyUp")
		button:SetScript("OnClick", function(self, _, down)
			if down == false and self.downSeen then self.downSeen = nil return end
			self.downSeen = down and true or nil
			ns.Log("emote", ("Pad press %s (%s): card shown %s, leaving %s"):format(self:GetName(),
				tostring(down), tostring(showing and card and card:IsShown() and true), tostring(card and card.leaving)))
			if not (showing and card and card:IsShown()) or card.leaving then return end
			run(self)
		end)
		return button
	end
	nameLink.pad.grab = Make("CinematicEmotePadGrab", function()
		if nameLink.pad.grabbed then nameLink.pad.Release() else nameLink.pad.Grab() end
	end)
	nameLink.pad.buttons = {}
	for i = 1, #nameLink.pad.keys do
		nameLink.pad.buttons[i] = Make("CinematicEmotePad" .. i, function(self)
			if self.token then Answer(self.token) else Hide() end
			nameLink.pad.Clear()
		end)
	end
	nameLink.pad.close = Make("CinematicEmotePadClose", function()
		Hide()
		nameLink.pad.Clear()
	end)
end
-- Whether B targets them now: the face click's button is aimed at someone.
function nameLink.pad.CanTarget()
	local button = nameLink.button
	return button and button.who and true or false
end
-- The line under the card saying what the pad does now.
function nameLink.pad.Hint()
	if not card.padHint then
		card.padHint = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		card.padHint:SetPoint("TOP", card, "BOTTOM", 0, -4)
		card.padHint:SetTextColor(1, 1, 1, 0.85)
	end
	local text
	if nameLink.pad.grabbed then
		local b = nameLink.pad.Label(nameLink.pad.targetKey)
		b = b ~= "" and b or L["Right face button"]
		text = (nameLink.pad.CanTarget() and L["Pick an emote, %s targets them, or move to cancel"]
			or L["Pick an emote, %s closes, or move to cancel"]):format(b)
	elseif nameLink.pad.bound and not nameLink.pad.yielded then
		local key, name = nameLink.pad.GrabKey()
		local grab = nameLink.pad.Label(key)
		text = L["%s: answer with the face buttons"]:format(grab ~= "" and grab or L[name])
	end
	card.padHint:SetText(text or "")
	card.padHint:SetShown(text ~= nil)
end
-- icon (the pad's button as markup) no taller than high, in text's font: the
-- game draws an inline icon bigger with the font, so at 150% A, X and Y ran
-- into the row above (run qe24d). Measured as drawn (it's square: its width),
-- then its markup's two sizes brought down by the same share. A plain letter
-- is left as it is. Only with the pad on: three measures a card.
function nameLink.pad.Fit(text, icon, high)
	text:SetText(icon)
	local drawn = text:GetUnboundedStringWidth()
	if not (drawn and drawn > high) then return icon end
	local share = high / drawn
	return (icon:gsub("(|A:[^:|]+:)(%d+):(%d+)", function(head, h, w)
		return head .. math.floor(h * share) .. ":" .. math.floor(w * share)
	end))
end
-- Our bindings win over the game's, its chords (LB + RB + Y views your buffs) and its views' own
-- buttons included (run qa0e7): with a shoulder or trigger held, or the controller in a view, the
-- card holds none.
function nameLink.pad.Busy()
	if ns.PadShoulderHeld and ns.PadShoulderHeld() then return true end
	return (ns.PadFocusFrame and ns.PadFocusFrame()) ~= nil
end
function nameLink.pad.BindGrab()
	SetOverrideBindingClick(nameLink.pad.owner, true, (nameLink.pad.GrabKey()), nameLink.pad.grab:GetName())
end
-- Gives every button back while busy, the grab button taken again after.
function nameLink.pad.Yield(busy)
	if busy == (nameLink.pad.yielded or false) or InCombatLockdown() then return end
	nameLink.pad.yielded = busy
	if busy then
		ClearOverrideBindings(nameLink.pad.owner)
		nameLink.pad.grabbed = false
	else
		nameLink.pad.BindGrab()
	end
	ns.Log("emote", "Pad: " .. (busy and "buttons given to the game" or "grab button taken again"))
	nameLink.pad.Hint()
end
-- With the card up: binds only the grab button, the face buttons kept for
-- these card buttons (in order) till it's pressed.
function nameLink.pad.Bind(list)
	nameLink.pad.Clear()
	nameLink.pad.list = list
	if list and #list > 0 and nameLink.pad.On() then
		nameLink.pad.Make()
		nameLink.pad.BindGrab()
		nameLink.pad.bound = true
		nameLink.pad.Yield(nameLink.pad.Busy()) -- (a card arriving while a view is open takes nothing)
	end
	ns.Log("emote", ("Pad: card up, grab button %s %s (gamepad on %s, fight %s, %d emotes)"):format(
		(nameLink.pad.GrabKey()), nameLink.pad.bound and "bound" or "not bound",
		tostring(ns.IsGamePadOn and ns.IsGamePadOn()), tostring(InCombatLockdown()), list and #list or 0))
	nameLink.pad.Hint()
end
function nameLink.pad.Grab()
	if not (nameLink.pad.bound and nameLink.pad.list) or nameLink.pad.yielded or InCombatLockdown() then return end
	local list = nameLink.pad.list
	for i, key in ipairs(nameLink.pad.keys) do
		local button = nameLink.pad.buttons[i]
		button.token = list[i] and list[i].token
		if button.token then SetOverrideBindingClick(nameLink.pad.owner, true, key, button:GetName()) end
	end
	-- (B: targets them, or with no one to target closes the card. Their target
	-- button's own click resets the grab's time: room to answer them after.)
	local target = nameLink.pad.CanTarget() and nameLink.button
	if target and not target.padHooked then
		target.padHooked = true
		target:HookScript("OnClick", function() nameLink.pad.grabAge = 0 end)
	end
	SetOverrideBindingClick(nameLink.pad.owner, true, nameLink.pad.targetKey,
		(target or nameLink.pad.close):GetName(), "LeftButton")
	nameLink.pad.grabbed, nameLink.pad.grabAge = true, 0
	-- (Its time runs on, its bar still going down; grabbed near its end, it
	-- gets a few seconds back to pick in.)
	local hold = tonumber(ns.EmoteOpt("emoteVisionHold")) or 10
	if card and card.age and card.age > hold - 4 then card.age = math.max(FADE_IN, hold - 4) end
	ns.Log("emote", ("Pad: grabbed: %s; %s %s"):format(nameLink.pad.Report(), nameLink.pad.targetKey,
		target and "targets " .. tostring(target.who) or "closes"))
	nameLink.pad.Hint()
end
-- The face buttons back to the game, the grab button kept.
function nameLink.pad.Release()
	if not nameLink.pad.grabbed or InCombatLockdown() then return end
	for _, key in ipairs(nameLink.pad.keys) do SetOverrideBinding(nameLink.pad.owner, true, key, nil) end
	SetOverrideBinding(nameLink.pad.owner, true, nameLink.pad.targetKey, nil)
	nameLink.pad.grabbed = false
	ns.Log("emote", ("Pad: face buttons given back (after %.1f sec, moving %s)"):format(nameLink.pad.grabAge or 0,
		tostring(ns.Flag(IsPlayerMoving()))))
	nameLink.pad.Hint()
end
-- Each frame of the card's: the grab ends as you move or its time's up.
function nameLink.pad.Tick(elapsed)
	if not nameLink.pad.bound then return end
	nameLink.pad.Yield(nameLink.pad.Busy())
	if not nameLink.pad.grabbed then return end
	nameLink.pad.grabAge = nameLink.pad.grabAge + elapsed
	if nameLink.pad.grabAge >= nameLink.pad.GRAB_FOR or ns.Flag(IsPlayerMoving())
		or (ns.PadMovementHeld and ns.PadMovementHeld()) then
		nameLink.pad.Release()
	end
end
-- What each pad button does now (its binding, ours or the game's), for the log.
function nameLink.pad.Report()
	local parts = {}
	local keys = { (nameLink.pad.GrabKey()) }
	for _, key in ipairs(nameLink.pad.keys) do keys[#keys + 1] = key end
	keys[#keys + 1] = nameLink.pad.targetKey
	for _, key in ipairs(keys) do
		local ok, action = pcall(GetBindingAction, key, true)
		parts[#parts + 1] = ("%s=%s"):format(key, ok and tostring(action) or "?")
	end
	return table.concat(parts, " ")
end
-- Everything back to the game.
function nameLink.pad.Clear()
	nameLink.pad.list, nameLink.pad.yielded = nil, false
	if nameLink.pad.bound and not InCombatLockdown() then
		ClearOverrideBindings(nameLink.pad.owner)
		nameLink.pad.bound, nameLink.pad.grabbed = false, false
	end
	if card and card.padHint then nameLink.pad.Hint() end
end

-- (For the debug commands: the face's click button's state, and its last click.)
function nameLink.Report(prefix)
	local button, shown = nameLink.button, card and card.portrait
	if not button then
		ns.Print(prefix .. "Face click: not made yet (no card you could target from since login)")
		return
	end
	local x, y = button:GetCenter()
	local tx, ty
	if shown then tx, ty = shown:GetCenter() end
	local focus = ns.MouseFocus()
	local clicked = nameLink.clicked
	ns.Print(("%sFace click: shown %s, who %s, aims at %q, at %s,%s size %dx%d, strata %s level %d; "
		.. "face shown %s at %s,%s; key down %s; mouse on %s; last click %s"):format(prefix,
		tostring(button:IsShown()), tostring(button.who), tostring(button:GetAttribute("macrotext")),
		tostring(x and math.floor(x)), tostring(y and math.floor(y)), button:GetWidth(), button:GetHeight(),
		button:GetFrameStrata(), button:GetFrameLevel(), tostring(shown and shown:IsVisible()),
		tostring(tx and math.floor(tx)), tostring(ty and math.floor(ty)), tostring(GetCVarBool("ActionButtonUseKeyDown")),
		tostring(ns.FrameName(focus)),
		clicked and ("%q %.0f s ago"):format(tostring(clicked.macro), GetTime() - clicked.at) or "none"))
	ns.Print(("%sPad: gamepad on %s, bound %s, grabbed %s, can target %s; %s"):format(prefix,
		tostring(ns.IsGamePadOn and ns.IsGamePadOn()), tostring(nameLink.pad.bound), tostring(nameLink.pad.grabbed),
		tostring(nameLink.pad.CanTarget()), nameLink.pad.Report()))
end

-- parent: a page preview's own card (ns.MakeEmoteVisionPreview): its parts
-- only, on parent, made on card for the moment and given back, the real card
-- put back (nil, made later as ever); none of its scripts, mover or Why.
local function Create(parent)
	local real = card
	card = CreateFrame("Frame", not parent and "CinematicEmoteVision" or nil, parent or UIParent)
	card:SetSize(WIDTH, 96)
	if not parent then
		card:SetFrameStrata("DIALOG")
		card:SetClampedToScreen(true)
		card:EnableMouse(true)
		card:SetMovable(true)
		card:RegisterForDrag("LeftButton")
	end
	card:Hide()

	-- (What's behind the words: a panel, the game's chat bubble, a banner's
	-- lines, a letter's rule, a wheel's disc. Each style shows its own.)
	card.panel = CreateFrame("Frame", nil, card, "BackdropTemplate")
	card.panel:SetFrameLevel(card:GetFrameLevel() + 1)
	card.bubble = ns.MakeGameBubble and ns.MakeGameBubble(card) or CreateFrame("Frame", nil, card)
	card.bubble:SetFrameLevel(card:GetFrameLevel() + 1)
	-- (The tray behind the emotes, Classic's: a rounded box they sit in, so none hangs in the air.)
	card.tray = CreateFrame("Frame", nil, card, "BackdropTemplate")
	card.tray:SetFrameLevel(card:GetFrameLevel() + 2)
	if not ns.EmoteRounded(card.tray, ns.EMOTE_TRAY.fill, ns.EMOTE_TRAY.edge, 9) then
		card.tray:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
			edgeSize = 12, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
		card.tray:SetBackdropColor(0, 0, 0, 0.4)
		card.tray:SetBackdropBorderColor(1, 1, 1, 1)
	end
	card.tray:Hide()
	-- (Its tail turned to point left, at the face: its texture's corners moved
	-- round a quarter turn and its width and height swapped, as Speech.lua turns
	-- its tails. SetRotation turns it inside its own box, squashing it.)
	local tail = card.bubble.tail
	if tail then
		local c = { tail:GetTexCoord() } -- upper left, lower left, upper right, lower right: x, y each
		if #c >= 8 then
			-- (A quarter turn clockwise: its bottom, the tip, becomes its left side.)
			tail:SetTexCoord(c[3], c[4], c[7], c[8], c[1], c[2], c[5], c[6])
			local w, h = tail:GetSize()
			if w and h and w > 0 and h > 0 then tail:SetSize(h, w) end
		end
	end
	-- (Everything else on a frame above them: a backdrop or the bubble's art,
	-- frames of their own, would cover what's drawn on the card itself.)
	card.front = CreateFrame("Frame", nil, card)
	card.front:SetAllPoints()
	card.front:SetFrameLevel(card:GetFrameLevel() + 5)
	local front = card.front
	-- (The game-art looks' piece, and the frame over their face: see LOOKS.lootgold.)
	card.art = front:CreateTexture(nil, "BACKGROUND")
	card.art:Hide()
	card.artFrame = front:CreateTexture(nil, "OVERLAY")
	card.artFrame:Hide()
	card.lineTop = front:CreateTexture(nil, "ARTWORK")
	card.lineBottom = front:CreateTexture(nil, "ARTWORK")
	card.rule = front:CreateTexture(nil, "ARTWORK")
	card.rule:SetHeight(1)
	-- (The subtitle's: a dark band behind the words, fading out to both ends,
	-- as a film's subtitles have. Flat where the client can't fade a texture.)
	-- (Darker: 0.6 left the words and the scene behind them mixing, the user, 2026-12-18.)
	-- The wheel's backing: the same fade, but only behind its name and line (placed as it is laid out).
	local function Fade(dark, flat, whole)
		local halves = {}
		for i, side in ipairs({ "LEFT", "RIGHT" }) do
			local half = card:CreateTexture(nil, "BACKGROUND")
			half:SetColorTexture(1, 1, 1, 1)
			if whole then
				half:SetPoint("TOP")
				half:SetPoint("BOTTOM")
				half:SetPoint(side)
				half:SetPoint(i == 1 and "RIGHT" or "LEFT", card, "CENTER")
			end
			local fromA, toA = i == 1 and 0 or dark, i == 1 and dark or 0
			if not (CreateColor and pcall(half.SetGradient, half, "HORIZONTAL", CreateColor(0, 0, 0, fromA),
				CreateColor(0, 0, 0, toA))) then
				half:SetColorTexture(0, 0, 0, flat)
			end
			half:Hide()
			halves[i] = half
		end
		return halves
	end
	card.shade = Fade(0.85, 0.6, true)
	card.backing = Fade(0.8, 0.55)
	card.discEdge = card:CreateTexture(nil, "BACKGROUND", nil, -1)
	card.discEdge:SetColorTexture(0.79, 0.64, 0.29, 0.7) -- (a whole circle under the disc: only its rim shows)
	card.disc = card:CreateTexture(nil, "BACKGROUND")
	card.disc:SetColorTexture(0.05, 0.05, 0.06, 0.9) -- (dark enough that the gold under it doesn't tint it)

	card.portrait = front:CreateTexture(nil, "ARTWORK")
	card.portrait:SetSize(40, 40)
	-- (A ring round it in their class's color: a circle a little bigger, under it.)
	card.ring = front:CreateTexture(nil, "BORDER")
	card.ring:SetSize(44, 44)
	card.ring:SetPoint("CENTER", card.portrait, "CENTER")
	card.ring:SetColorTexture(1, 1, 1, 1)
	-- (A soft glow round the ring, in its color, breathing while a click on the
	-- face would target them: see nameLink.Place.)
	-- Round: circles a little bigger each and fainter, added together (the
	-- game's action-button glow is square round a round face).
	card.spot = front:CreateTexture(nil, "BACKGROUND") -- (no picture: just a place, see nameLink.Fit)
	card.glow = {}
	for i = 1, #GLOW_STEPS do
		local circle = front:CreateTexture(nil, "BACKGROUND")
		circle:SetPoint("CENTER", card.spot, "CENTER")
		circle:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
		circle:SetBlendMode("ADD")
		circle:Hide()
		card.glow[i] = circle
	end
	-- (All round: mask textures, not SetMask, which forbids the icons' tex coords.)
	if card.CreateMaskTexture then
		for _, texture in ipairs({ card.portrait, card.ring, card.disc, card.discEdge }) do
			local mask = texture:GetParent():CreateMaskTexture()
			mask:SetAllPoints(texture)
			mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE",
				"CLAMPTOBLACKADDITIVE")
			texture:AddMaskTexture(mask)
		end
	end

	card.heading = front:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	card.name = front:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	card.name:SetWordWrap(false)
	card.line = front:CreateFontString(nil, "OVERLAY", "GameFontNormal")

	card.close = CreateFrame("Button", nil, front, "UIPanelCloseButton")
	card.close:SetScale(0.7)
	card.close:SetScript("OnClick", function() Hide() end)

	card.buttons, card.words = {}, {}
	for i = 1, MAX_EMOTES do
		-- (The game's own button, not ns.PanelButton: that one wears the settings
		-- menu's look, flat in HD, and changed mid-card as the menu look was
		-- read again, 2026-11-19. The card's styles have their own looks.)
		local button = CreateFrame("Button", nil, front, "UIPanelButtonTemplate")
		button:SetSize(BUTTON_W, BUTTON_H)
		button:SetScript("OnClick", function(self) Answer(self.token) end)
		card.buttons[i] = button
		card.words[i] = WordButton()
	end

	card.bar = front:CreateTexture(nil, "ARTWORK")
	card.bar:SetHeight(2)
	if parent then
		-- (A preview's: its buttons take no clicks, they'd answer the real card's moment.)
		for i = 1, MAX_EMOTES do
			card.buttons[i]:EnableMouse(false)
			card.words[i]:EnableMouse(false)
		end
		card.close:EnableMouse(false)
		local made = card
		card = real
		return made
	end

	-- (Edit Mode's look, as the other boxes it shows (Damage Vision's): the
	-- card's art faded out under a blue box with its name; the box takes the
	-- mouse, so the card's buttons can't be pressed unseen.)
	local cover = CreateFrame("Frame", nil, card, "BackdropTemplate")
	cover:SetAllPoints()
	cover:SetFrameLevel(card:GetFrameLevel() + 20)
	cover:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8",
		edgeSize = 1 })
	if ns.EditModeLook then ns.EditModeLook(cover, true) end
	cover:SetFrameStrata(card:GetFrameStrata())
	cover:EnableMouse(true)
	cover:RegisterForDrag("LeftButton")
	cover:SetScript("OnDragStart", function() card:GetScript("OnDragStart")(card) end)
	cover:SetScript("OnDragStop", function() card:GetScript("OnDragStop")(card) end)
	cover:SetScript("OnMouseUp", function(_, button)
		if button ~= "RightButton" then return end
		local db = ns.GetDB()
		db.emoteVisionX, db.emoteVisionY, db.emoteVisionSpot =
			ns.DEFAULTS.emoteVisionX, ns.DEFAULTS.emoteVisionY, ns.DEFAULTS.emoteVisionSpot
		Place()
		if ns.RefreshOptions then pcall(ns.RefreshOptions) end
	end)
	cover.label = cover:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	cover.label:SetPoint("CENTER")
	cover:Hide()
	card.cover = cover
	-- (On while Edit Mode holds the card up; off for every other card.)
	function card.UpdateCover()
		local on = (editModeCard and moving) and true or false
		cover.label:SetText(ns.EditModeName(L["Emote Vision\nDrag to move, right-click to reset"]))
		cover:SetShown(on)
		local alpha = on and 0 or 1
		card.panel:SetAlpha(alpha)
		card.bubble:SetAlpha(alpha)
		card.tray:SetAlpha(alpha)
		if card.quest then card.quest:SetAlpha(alpha) end
		card.front:SetAlpha(alpha)
		card.disc:SetAlpha(alpha)
		card.discEdge:SetAlpha(alpha)
		for _, half in ipairs(card.shade) do half:SetAlpha(alpha) end
		for _, half in ipairs(card.backing) do half:SetAlpha(alpha) end
	end

	-- (Moving it: any card dragged where you want it, Move's or a real one, kept
	-- from the bottom middle; one fading away is brought back first.)
	card:SetScript("OnDragStart", function(self)
		self.leaving, self.dragging = nil, true
		self:SetAlpha(1)
		self:StartMoving()
	end)
	card:SetScript("OnDragStop", function(self)
		self.dragging = nil
		self:StopMovingOrSizing()
		if self.SetUserPlaced then self:SetUserPlaced(false) end
		local left, right, bottom = self:GetLeft(), self:GetRight(), self:GetBottom()
		if type(left) == "number" and type(bottom) == "number" then
			local scale = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
			local db = ns.GetDB()
			db.emoteVisionX = math.floor((left + right) / 2 * scale - UIParent:GetWidth() / 2 + 0.5)
			db.emoteVisionY = math.floor(bottom * scale + 0.5)
			db.emoteVisionSpot = "own"
		end
		Place()
		if ns.RefreshOptions then pcall(ns.RefreshOptions) end
	end)
	card:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" then Hide() end
	end)

	-- (Its loop turned off for failing: the card hidden outright (Hide only
	-- starts a fade this loop runs) and the queue dropped, or the next card
	-- would come up frozen too. It stayed up, taking clicks. Audit 2026-11-25.)
	local function Clear()
		moving, showing = nil, nil
		wipe(queue)
		if card.dragging then card:StopMovingOrSizing() end
		card.leaving, card.dragging = nil, nil
		card:SetAlpha(0)
		card:Hide() -- (its OnHide puts the target button and the pad's buttons away)
	end
	ns.SetOnUpdate(card, function(self, elapsed)
		nameLink.Place()
		if moving or self.dragging then self:SetAlpha(1) return end
		-- (The mouse over it: its time stands still.)
		nameLink.pad.Tick(elapsed)
		if not ns.Flag(self:IsMouseOver()) then self.age = self.age + elapsed end
		local hold = tonumber(ns.EmoteOpt("emoteVisionHold")) or 10
		local age = self.age
		if self.leaving then
			self.leaving = self.leaving + elapsed
			if self.leaving >= FADE_OUT then
				self:Hide()
				return
			end
			self:SetAlpha(1 - self.leaving / FADE_OUT)
			return
		end
		self:SetAlpha(math.min(1, age / FADE_IN))
		ns.EmoteDrain(self, 1 - math.min(1, age / hold))
		if age >= hold then self.leaving = 0 return end
		-- (Twice a second: are they still there? Gone: the card goes too.)
		self.sinceThere = (self.sinceThere or 0) + elapsed
		if self.sinceThere >= 0.5 then
			self.sinceThere = 0
			if showing and away.Left(showing) then
				ns.Log("emote", showing.kind .. " card closed: they left")
				self.leaving = 0
			end
		end
	end, Clear)
	card:SetScript("OnHide", function()
		showing = nil
		nameLink.Arm(nil)
		nameLink.pad.Clear()
		if not moving then C_Timer.After(0.3, function() Next() end) end
	end)

	if ns.WhyRegister then
		ns.WhyRegister(card, L["Emote Vision"], "Emote Vision", function()
			return { showing and (showing.test or showing.tried) and L["its test"]
				or L["someone did something for you (or at you)"] }
		end)
	end
end

-- The face: their portrait when in sight, else their class's icon, else the
-- moment's own icon.
local function Face(moment)
	-- (Only while the unit is still them and in sight: the game draws no face
	-- for one out of sight, and a token like nameplate3 can be someone else by
	-- now. Either left the card a bare ring, colored by their class.)
	local unit = moment.unit and Plain(UnitExists(moment.unit)) and moment.unit
	if unit and not (ns.Flag(UnitIsVisible(unit))
		and (not moment.guid or Plain(UnitGUID(unit)) == moment.guid)) then
		unit = nil
	end
	card.portrait:SetTexture(nil) -- (so a face that fails to draw isn't mistaken for the last card's picture)
	if unit and pcall(SetPortraitTexture, card.portrait, unit) and card.portrait:GetTexture() then
		card.portrait:SetTexCoord(0, 1, 0, 1)
	elseif moment.class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[moment.class] then
		card.portrait:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
		-- (Zoomed in a little: the icon's own square frame showed inside the
		-- round mask, 2026-11-19.)
		local left, right, top, bottom = unpack(CLASS_ICON_TCOORDS[moment.class])
		local inX, inY = (right - left) * 0.1, (bottom - top) * 0.1
		card.portrait:SetTexCoord(left + inX, right - inX, top + inY, bottom - inY)
	else
		card.portrait:SetTexture(moment.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
		card.portrait:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	end
end

-- One button in the style's look: its panel button (panelButton) or word
-- (word), labeled text, its width set; the other one hidden. Gives it.
local function StyleButton(style, look, panelButton, word, text, icon)
	panelButton:Hide()
	word:Hide()
	local button
	if style.buttons == "panel" then
		button = panelButton
		StyleText(button:GetFontString(), look)
		if icon then text = nameLink.pad.Fit(button:GetFontString(), icon, BUTTON_H) .. " " .. text end
		button:SetText(text)
		-- (fit: as wide as its name, the wheel's, not all the same width; the
		-- others all BUTTON_W, wider for a name that wouldn't fit in it)
		local need = math.ceil(button:GetFontString():GetStringWidth()) + 22
		button.width = style.fit and math.max(56, need) or math.max(BUTTON_W, need)
		button:SetWidth(button.width)
	else
		button = word
		StyleText(button.text, look, style.outline)
		-- (As high as its button below, or its row where the look stacks them.)
		if icon then text = nameLink.pad.Fit(button.text, icon, style.stack and style.stack.h or BUTTON_H - 2) .. " " .. text end
		button.text:SetText(text)
		Color(button.text, style.link)
		local tab, box, pill = style.buttons == "tab", style.buttons == "box", style.buttons == "pill"
		local rounded
		button.back:SetShown(tab)
		local back = style.tab or { 0, 0, 0, 0.45 }
		if tab then button.back:SetColorTexture(back[1], back[2], back[3], back[4]) end
		button.pill:SetShown(pill)
		if pill then
			local edge = style.tabEdge or GOLD
			rounded = ns.EmoteRounded(button.pill, back, edge, 6)
			if not rounded then
				button.pill:SetBackdropColor(back[1], back[2], back[3], back[4])
				button.pill:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1)
			end
		end
		-- (A frame: the banner's boxes, or a tab's own edge, the letter's.)
		local color = style.tabEdge or style.link or GOLD
		for _, edge in ipairs(button.edges) do
			edge:SetShown(box or (style.tabEdge ~= nil and not pill))
			edge:SetColorTexture(color[1], color[2], color[3], 0.9)
		end
		button.under:SetShown(style.underline == true)
		button.under:SetColorTexture(color[1], color[2], color[3], 0.8)
		-- (A loot row: the slot and its icon, the words after them; any other: the words in the middle.)
		local item = style.itemRows == true
		button.icon:SetShown(item)
		button.slot:SetShown(item)
		button.text:ClearAllPoints()
		if item then button.text:SetPoint("LEFT", button, "LEFT", 27, 0) else button.text:SetPoint("CENTER") end
		button.width = math.ceil(button.text:GetStringWidth()) + ((tab or box or pill) and 22 or 8)
		if pill then button.width = math.max(68, button.width) end -- (rounded ones not tiny)
		button:SetSize(button.width, BUTTON_H - 2)
		if pill then ns.EmoteCardBack(button.pill, rounded and style.tabBack) end
	end
	return button
end

-- The emotes' buttons as the style has them, each with its token and width.
local function EmoteButtons(style, emotes, look)
	local list = {}
	-- (In gamepad mode the first four show the face button that picks them.)
	local padOn = nameLink.pad.On()
	for i = 1, MAX_EMOTES do
		local token = emotes[i]
		if token then
			local glyph = padOn and i <= #nameLink.pad.keys and nameLink.pad.Label(nameLink.pad.keys[i]) or ""
			local button = StyleButton(style, look, card.buttons[i], card.words[i], EmoteName(token), glyph ~= "" and glyph or nil)
			button.token = token
			list[#list + 1] = button
		else
			card.buttons[i]:Hide()
			card.words[i]:Hide()
		end
	end
	return list
end

-- buttons in rows of three, each row centered on middle; gives the height.
local function Rows(buttons, middle, top, room)
	-- (Rows of up to three, fewer where long names wouldn't fit in room.)
	local lines, line, used = {}, {}, 0
	for _, button in ipairs(buttons) do
		local need = button.width + (#line > 0 and BUTTON_GAP or 0)
		if #line > 0 and (#line == 3 or used + need > room) then
			lines[#lines + 1], line, used = line, {}, 0
			need = button.width
		end
		line[#line + 1] = button
		used = used + need
	end
	if #line > 0 then lines[#lines + 1] = line end
	for row, each in ipairs(lines) do
		local total = 0
		for _, button in ipairs(each) do total = total + button.width + BUTTON_GAP end
		local x = math.floor(middle - (total - BUTTON_GAP) / 2 + 0.5) -- (whole pixels: crisp edges)
		for _, button in ipairs(each) do
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", card, "TOPLEFT", x, -top - (row - 1) * (BUTTON_H + ROW_GAP))
			button:Show()
			x = x + button.width + BUTTON_GAP
		end
	end
	return #lines * BUTTON_H + (#lines - 1) * ROW_GAP
end

-- (The card's layout, on card: Show's, and a page preview's own card put on card for
-- the call, ns.MakeEmoteVisionPreview. Gives whether the face shows and the
-- buttons. On ns: this file's main chunk is at Lua's 200-local cap.)
function ns.EmoteVisionLay(moment, emotes)
	local style, look = LookNow(), Look()
	Panel(style)

	-- Words: Visions Style's look, then the style's own colors (and font).
	for _, text in ipairs({ card.name, card.line, card.heading }) do StyleText(text, look, style.outline) end
	if style.nameFont and ROMAN then
		local _, size, flags = card.name:GetFont()
		ns.SetTextFont(card.name, style.nameFont, (size or 16) + 2, flags)
	end
	if style.nameSize then
		local file, _, flags = card.name:GetFont()
		if file then ns.SetTextFont(card.name, file, style.nameSize * (tonumber(look.emoteTextSize) or 1) * ns.VisionTextScale(), flags) end
	end
	if style.noShadow then
		for _, text in ipairs({ card.name, card.line }) do text:SetShadowOffset(0, 0) end
	end
	card.name:SetText(moment.name)
	card.line:SetText(moment.line)
	local class = moment.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[moment.class]
	if style.name then Color(card.name, style.name)
	elseif class then card.name:SetTextColor(class.r, class.g, class.b, 1)
	else Color(card.name, { 1, 1, 1 }) end
	Color(card.line, style.line or GOLD)
	local ring = style.ring or (class and { class.r, class.g, class.b }) or GOLD
	card.ring:SetVertexColor(ring[1], ring[2], ring[3], 1)
	for _, circle in ipairs(card.glow) do circle:SetVertexColor(ring[1], ring[2], ring[3]) end
	card.heading:SetShown(style.heading == true)
	if style.heading then
		card.heading:SetText(L[style.headingFixed or HEADINGS[moment.kind] or "A KINDNESS"])
		Color(card.heading, style.headingColor or style.lines or GOLD)
	end
	local face = ns.EmoteOpt("emoteVisionPortrait") and style.layout ~= "center"
	-- (Its size: the style's, the wheel's bigger in its middle.)
	local faceSize = style.face or 40
	card.portrait:SetSize(faceSize, faceSize)
	card.ring:SetSize(faceSize + 4, faceSize + 4)
	card.portrait:SetShown(face)
	-- (In case they were left dimmed by a hover.)
	card.portrait:SetAlpha(1)
	card.name:SetAlpha(1)
	-- (The game-art looks and the quest window have their own frames round the face.)
	card.ring:SetShown(face and style.layout ~= "art" and style.layout ~= "quest")
	if face then Face(moment) end
	card.close:SetShown(style.close == true)
	card.close:SetScale(style.closeScale or 0.7)
	local buttons = EmoteButtons(style, emotes, look)
	local width = style.width
	local height
	for _, text in ipairs({ card.name, card.line, card.heading }) do text:ClearAllPoints() end
	card.portrait:ClearAllPoints()
	card.bar:ClearAllPoints()
	card.bar:SetShown(style.bar ~= nil)
	-- (Dev's checks: the quest look's long line takes a second line, its page taller.)
	card.line.wrapOk = style.layout == "quest" or nil
	local cast = style.castColor and style.bar and ns.EmoteCastArt()

	if style.layout == "quest" then
		-- The quest window: the face in its ring at the top left corner, the name in
		-- the title bar, the line on the parchment, the game's buttons under it.
		if face then card.portrait:SetPoint("TOPLEFT", card, "TOPLEFT", -4, 9) end
		local titleLeft = face and 72 or 12
		local room = width - titleLeft - 36
		-- (The title bar: the name no bigger than it takes, narrower till it fits.)
		local file, size, flags = card.name:GetFont()
		if file and size and size > 17 then ns.SetTextFont(card.name, file, 17, flags) end
		card.name:SetWordWrap(false)
		card.name:SetJustifyH("CENTER")
		card.name:SetWidth(room)
		ns.EmoteFitText(card.name, room)
		card.name:SetPoint("TOPLEFT", card, "TOPLEFT", titleLeft, -math.floor(16 - card.name:GetStringHeight() / 2))

		card.line:SetText((tostring(moment.line or ""):gsub("^%l", string.upper)))
		file, size, flags = card.line:GetFont()
		if ROMAN and file and size then ns.SetTextFont(card.line, style.lineFont, size * 1.9, flags) end
		card.line:SetShadowOffset(0, 0)
		-- (In the card's middle where it fits clear of the face, else in the room beside it.)
		local left = face and 72 or 16 -- (the face's ring reaches down over the page)
		local right = left
		if face and card.line:GetUnboundedStringWidth() > width - 2 * left then right = 16 end
		card.line:SetJustifyH("CENTER")
		card.line:SetWidth(width - left - right)
		ns.EmoteFitText(card.line, width - left - right, 0, 1000) -- (no bottom: it may take a second line)
		local lineHigh = card.line:GetStringHeight()
		local paperTop, paperHigh = 31, math.max(64, math.ceil(lineHigh) + 40)
		card.line:SetPoint("TOPLEFT", card, "TOPLEFT", left, -math.floor(paperTop + (paperHigh - lineHigh) / 2 + 0.5))
		-- (The tray under the page, the emotes 6 inside it, then the timer line.)
		local trayTop = paperTop + paperHigh + 4
		local rowsHigh = Rows(buttons, width / 2, trayTop + 6, width - 46)
		card.tray:ClearAllPoints()
		card.tray:SetPoint("TOPLEFT", card, "TOPLEFT", 17, -trayTop)
		card.tray:SetPoint("TOPRIGHT", card, "TOPRIGHT", -17, -trayTop)
		card.tray:SetHeight(rowsHigh + 12)
		height = math.floor(trayTop + rowsHigh + 12 + (cast and 24 or 15) + 0.5) -- (a cast bar is taller)
		ns.EmoteQuestFrame(card, face, height, width, paperTop)
		local barSide = cast and 22 or 18 -- (in with the tray, the page showing round both)
		card.barWidth = width - barSide * 2
		card.bar:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", barSide, cast and 11 or 8)
		card.close:ClearAllPoints()
		card.close:SetPoint("TOPRIGHT", card, "TOPRIGHT", style.closeAt[1], style.closeAt[2])
	elseif style.layout == "left" then
		-- Face on the left (outside the panel for the bubble), the words beside it.
		local out = style.faceOut or 0
		local inside = out > 0 and out or 0 -- (where the panel starts)
		if face then card.portrait:SetPoint("TOPLEFT", card, "TOPLEFT", out > 0 and 4 or 12, -10) end
		local left = inside + ((face and out == 0) and 62 or 14)
		card.name:SetJustifyH("LEFT")
		card.line:SetJustifyH("LEFT")
		card.name:SetPoint("TOPLEFT", card, "TOPLEFT", left, -12)
		card.name:SetPoint("RIGHT", card, "RIGHT", -24, 0)
		card.line:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -3)
		card.line:SetPoint("RIGHT", card, "RIGHT", -12, 0)
		-- (fitText: at a big text size the name is a point smaller at a time till it's whole.)
		if style.fitText then
			ns.EmoteFitText(card.name, width - left - 24)
			ns.EmoteFitText(card.line, width - left - 12)
		end
		local top = 14 + card.name:GetStringHeight() + 3 + card.line:GetStringHeight()
		if face and out == 0 then top = math.max(top, 56) end
		top = top + 8
		if style.rule then
			card.rule:ClearAllPoints()
			card.rule:SetPoint("TOPLEFT", card, "TOPLEFT", inside + 14, -top + 2)
			card.rule:SetPoint("TOPRIGHT", card, "TOPRIGHT", -14, -top + 2)
			top = top + 6
		end
		-- (A tray: the rows inside a rounded box of their own, a little in from the panel's edge.)
		local trayTop = top
		if style.tray then top = top + 6 end
		local rowsHigh = Rows(buttons, inside + (width - inside) / 2, top, width - inside - 40 - (style.barInset or 0) * 2)
		top = top + rowsHigh
		if style.tray then
			card.tray:ClearAllPoints()
			card.tray:SetPoint("TOPLEFT", card, "TOPLEFT", inside + 10, -trayTop)
			card.tray:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -trayTop)
			card.tray:SetHeight(rowsHigh + 12)
			top = top + 6
		end
		local barIn = style.barInset or 0 -- (the bubble's: clear of its rounded edge)
		height = top + 14 + barIn / 2 + (cast and 5 or 0) -- (a cast bar is taller than the line)
		card.panel:ClearAllPoints()
		card.panel:SetPoint("TOPLEFT", card, "TOPLEFT", inside, 0)
		card.panel:SetPoint("BOTTOMRIGHT")
		card.bubble:ClearAllPoints()
		card.bubble:SetPoint("TOPLEFT", card, "TOPLEFT", inside, 0)
		card.bubble:SetPoint("BOTTOMRIGHT")
		if card.bubble.tail then
			card.bubble.tail:ClearAllPoints()
			card.bubble.tail:SetPoint("RIGHT", card.bubble, "LEFT", card.bubble.tailInto or 3, 0)
			card.bubble.tail:SetPoint("TOP", card, "TOP", 0, -24)
		end
		local barSide = cast and 16 or 8 + barIn
		card.barWidth = width - inside - barSide * 2
		card.bar:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", inside + barSide, cast and 9 or 5 + barIn / 2)
		card.close:ClearAllPoints()
		-- (closeAt: the close button inside the panel's rounded corner, not sticking out past it.)
		card.close:SetPoint("TOPRIGHT", card, "TOPRIGHT", style.closeAt and style.closeAt[1] or 2,
			style.closeAt and style.closeAt[2] or 2)
	elseif style.layout == "center" then
		-- No face: a heading (the banner's), the name and line, the buttons,
		-- all centered.
		local top = 10
		card.heading:SetJustifyH("CENTER")
		if style.heading then
			card.heading:SetPoint("TOP", card, "TOP", 0, -top)
			top = top + card.heading:GetStringHeight() + 3
		end
		card.name:SetJustifyH("CENTER")
		card.line:SetJustifyH("CENTER")
		card.name:SetPoint("TOP", card, "TOP", 0, -top)
		card.name:SetWidth(width - 40)
		top = top + card.name:GetStringHeight() + 3
		card.line:SetPoint("TOP", card, "TOP", 0, -top)
		card.line:SetWidth(width - 24)
			if style.fitText then
				ns.EmoteFitText(card.name, width - 40)
				ns.EmoteFitText(card.line, width - 24)
			end
		top = top + card.line:GetStringHeight() + 10
		top = top + Rows(buttons, width / 2, top, width - 24)
		height = top + 14
		card.panel:ClearAllPoints()
		card.panel:SetAllPoints()
		card.lineTop:ClearAllPoints()
		card.lineTop:SetPoint("TOPLEFT")
		card.lineTop:SetPoint("TOPRIGHT")
		card.lineTop:SetHeight(2)
		card.lineBottom:ClearAllPoints()
		card.lineBottom:SetPoint("BOTTOMLEFT")
		card.lineBottom:SetPoint("BOTTOMRIGHT")
		card.lineBottom:SetHeight(2)
		card.barWidth = width * (style.barShare or 1) - (style.barShare and 0 or 16)
		card.bar:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", (width - card.barWidth) / 2, 6)
		card.close:ClearAllPoints()
		card.close:SetPoint("TOPRIGHT", card, "TOPRIGHT", style.closeAt and style.closeAt[1] or 2, style.closeAt and style.closeAt[2] or 2)
	elseif style.layout == "art" then
		-- One piece of the game's own art (LOOKS.lootgold) with the face, words and
		-- tabs on it; the emotes in rows under it, or in a column on it (stack).
		local pad = style.padTop or 0
		local aw, ah = ns.EmoteArtPiece(card.art, style.art)
		width = aw
		card.art:ClearAllPoints()
		card.art:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -pad)
		local framed = face and style.frame
		card.artFrame:SetShown(framed and true or false)
		if framed then
			ns.EmoteArtPiece(card.artFrame, style.frame)
			card.artFrame:ClearAllPoints()
			card.artFrame:SetPoint("TOPLEFT", card, "TOPLEFT", style.frame.x, -(pad + style.frame.y))
		end
		if face then card.portrait:SetPoint("TOPLEFT", card, "TOPLEFT", style.faceAt[1], -(pad + style.faceAt[2])) end
		local text = style.text
		local left = face and text.x or 16
		local right = style.textRight or 14
		card.heading:SetJustifyH("LEFT")
		card.name:SetJustifyH("LEFT")
		card.line:SetJustifyH("LEFT")
		if style.heading then card.heading:SetPoint("TOPLEFT", card, "TOPLEFT", left, -(pad + text.hy)) end
		local nameTop
		if style.nameAt then
			nameTop = style.nameAt[2]
			-- (The loot window's name sits in its pill, centered.)
			card.name:SetJustifyH("CENTER")
			card.name:SetPoint("TOPLEFT", card, "TOPLEFT", style.nameAt[1], -(pad + style.nameAt[2]))
			card.name:SetWidth(style.nameAt[3])
		else
			nameTop = text.ny
			if style.heading then nameTop = math.max(nameTop, text.hy + card.heading:GetStringHeight() + 2) end
			card.name:SetPoint("TOPLEFT", card, "TOPLEFT", left, -(pad + nameTop))
			card.name:SetPoint("RIGHT", card, "RIGHT", -right, 0)
		end
		-- (At a big text size the words are smaller a point at a time till the name
		-- and the line fit their room, and the line ends above the art's border.)
		-- (The loot window's name slot is small: a long name takes a second line there, smaller only
		-- if two lines still don't fit above its line; every other look's name is one line.)
		card.name:SetWordWrap(style.nameAt and true or false)
		card.name.wrapOk = style.nameAt and true or nil -- (Dev's checks: its second line is shown)
		if style.nameAt then
			ns.EmoteFitText(card.name, style.nameAt[3] * 1.8, nameTop, nameTop + 16) -- (16: the art's name slot, measured on its sheet: x 70 to 157, y 14 to 30)
		else
			-- (A name: smaller on one line down to 70%; if it still doesn't fit it takes a second line,
			-- smaller only as far as the line under it still ends above the art's border.)
			local room = aw - left - right
			local file, size, flags = card.name:GetFont()
			if file and size then
				local least = math.max(7, size * 0.7)
				while size > least and card.name:GetUnboundedStringWidth() > room + 0.5 do
					size = size - 1
					ns.SetTextFont(card.name, file, size, flags)
				end
				if card.name:GetUnboundedStringWidth() > room + 0.5 then
					card.name:SetWordWrap(true)
					card.name.wrapOk = true
					-- (A name whose first piece is wider than its room is not wrapped but cut with "..." (run qc031:
					-- "Someone Longername-Tarren Mill" at 150%): smaller till it shows on two lines.)
					while size > 7 and card.name:GetStringHeight() < size * 1.5 and card.name:GetUnboundedStringWidth() > room + 0.5 do
						size = size - 1
						ns.SetTextFont(card.name, file, size, flags)
					end
					local _, lineSize = card.line:GetFont()
					local bottom = style.textBottom or 1e9
					while size > 7 and card.name:GetStringHeight() > 0 and nameTop + card.name:GetStringHeight() + 2 + (lineSize or 12) * 0.7 > bottom do
						size = size - 1
						ns.SetTextFont(card.name, file, size, flags)
					end
				end
			end
		end
		local lineTop = style.lineAt and style.lineAt[2] or (nameTop + card.name:GetStringHeight() + 2)
		if style.lineAt then
			card.line:SetPoint("TOPLEFT", card, "TOPLEFT", style.lineAt[1], -(pad + style.lineAt[2]))
			card.line:SetWidth(style.lineAt[3])
		else
			card.line:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -2)
			card.line:SetPoint("RIGHT", card, "RIGHT", -right, 0)
		end
		ns.EmoteFitText(card.line, style.lineAt and style.lineAt[3] or (aw - left - right), lineTop, style.textBottom)
		card.textBottom = style.textBottom -- (Dev's checks read it)
		local barIn, barY
		if style.stack then
			local stack = style.stack
			for i, button in ipairs(buttons) do
				button.width = stack.w
				button:SetSize(stack.w, stack.h)
				-- (The row is a fixed size: a big text size shrinks its word till it clears the pill's ends.)
				ns.EmoteFitText(button.text, stack.w - (style.itemRows and 33 or 12))
				button:ClearAllPoints()
				button:SetPoint("TOPLEFT", card, "TOPLEFT", stack.x, -(pad + stack.y + (i - 1) * stack.pitch))
				button:Show()
			end
			height = pad + ah
			barIn = 14
		else
			local top = pad + ah + 6
			if style.tray then
				-- (The rows in a rounded tray under the art, a little in from its sides.)
				local trayTop = top - 2
				local rowsHigh = Rows(buttons, aw / 2, top + 6, aw - 36)
				card.tray:ClearAllPoints()
				card.tray:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -trayTop)
				card.tray:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -trayTop)
				-- (The tray takes the drain line too: it floated in the air under the tray, 2026-12-18.)
				card.tray:SetHeight(rowsHigh + (cast and 26 or 20))
				top = trayTop + rowsHigh + (cast and 28 or 22)
				barY = cast and 14 or 13
			else
				top = top + Rows(buttons, aw / 2, top, aw - 16)
			end
			height = top + (barY and 6 or 12)
			barIn = barY and (cast and 17 or 14) or 8
		end
		card.barWidth = aw - barIn * 2
		card.bar:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", barIn, barY or (style.stack and 8 or 4))
		card.panel:ClearAllPoints()
		card.panel:SetAllPoints()
	else
		-- The wheel: a disc, the face in its middle and the name under it, the
		-- emotes round it (the first at the top), the line under the disc.
		-- (First how far out each emote sits, out from the middle till its nearest
		-- corner clears the face's ring by a little: big words' buttons sat on it,
		-- 2026-11-19. The card then as wide as the widest of them: at 150% and with
		-- six emotes the side ones stuck out past its edge, 2026-12-18.)
		local midY, width0, half = width / 2, width, width / 2
		local clear = (face and faceSize / 2 + 2 or 0) + 4
		local reaches = {}
		for i, button in ipairs(buttons) do
			local angle = math.pi / 2 - (i - 1) * 2 * math.pi / #buttons
			local cos, sin = math.cos(angle), math.sin(angle)
			local halfW, halfH = button.width / 2, button:GetHeight() / 2
			local reach = WHEEL_REACH
			for _ = 1, 60 do
				local nx = math.max(0, math.abs(cos * reach) - halfW)
				local ny = math.max(0, math.abs(sin * reach) - halfH)
				if nx * nx + ny * ny >= clear * clear then break end
				reach = reach + 1
			end
			reaches[i] = reach
			half = math.max(half, math.abs(cos * reach) + halfW + 4)
		end
		width = math.floor(half * 2 + 0.5)
		local middle = width / 2
		card.discEdge:ClearAllPoints()
		card.discEdge:SetSize(WHEEL_DISC + 4, WHEEL_DISC + 4)
		card.discEdge:SetPoint("CENTER", card, "TOPLEFT", middle, -midY)
		card.disc:ClearAllPoints()
		card.disc:SetSize(WHEEL_DISC, WHEEL_DISC)
		card.disc:SetPoint("CENTER", card, "TOPLEFT", middle, -midY)
		if face then
			card.portrait:SetPoint("CENTER", card, "TOPLEFT", middle, -midY)
		end
		-- (The name under the disc, whole: inside it a long one was cut short; no
		-- wider than the card, a long one smaller.)
		card.name:SetJustifyH("CENTER")
		card.name:SetWidth(width - 8)
		if style.fitText then ns.EmoteFitText(card.name, width - 8) end
		card.name:SetPoint("TOP", card, "TOPLEFT", middle, -width0 - 2)
		-- (Each out from the middle till its nearest corner clears the face's
		-- ring by a little: big words' buttons sat on it, 2026-11-19.)
		for i, button in ipairs(buttons) do
			local angle = math.pi / 2 - (i - 1) * 2 * math.pi / #buttons
			button:ClearAllPoints()
			button:SetPoint("CENTER", card, "TOPLEFT", middle + math.cos(angle) * reaches[i], -midY + math.sin(angle) * reaches[i])
			button:Show()
		end
		card.line:SetJustifyH("CENTER")
		card.line:SetWidth(width - 8)
		if style.fitText then ns.EmoteFitText(card.line, width - 8) end
		card.line:SetPoint("TOP", card.name, "BOTTOM", 0, -2)
		height = width0 + 14 + card.name:GetStringHeight() + card.line:GetStringHeight() -- (room under the line: it sat on the edge)
		-- (A dark band, faded out to both sides, behind the name and the line: they sat on the
		-- scene and were hard to read, the user, 2026-12-18.)
		local top, bottom = width0 - 2, height - 4
		for i, half in ipairs(card.backing) do
			half:ClearAllPoints()
			half:SetPoint("TOPLEFT", card, "TOPLEFT", i == 1 and 0 or width / 2, -top)
			half:SetPoint("BOTTOMRIGHT", card, "TOPLEFT", i == 1 and width / 2 or width, -bottom)
		end
	end
	-- (Whole pixels: the bubble's and the letter's tiled edges went crooked, seams
	-- showing, on a size from the words' heights.)
	card:SetSize(math.floor(width + 0.5), math.floor(height + 0.5))
	ns.EmoteCastBar(card, style)
	return face, buttons
end

-- The card for moment: its face, name, line and buttons (its emotes as its
-- list says now), in the style picked, laid out to fit. False if it has no
-- buttons to show.
local function Show(moment)
	local emotes = EmotesFor(moment.kind, moment.same, moment.emotes)
	if #emotes == 0 then return false end
	if not card then Create() end
	showing = moment
	-- (A click on their face targets them: only set up out of fights, as its
	-- secure button can only be then.)
	card.targetable = nameLink.Wanted(moment) and not InCombatLockdown()
	local face, buttons = ns.EmoteVisionLay(moment, emotes)
	Place()
	nameLink.Fit(face)
	nameLink.Arm(moment)
	nameLink.pad.Bind(buttons)
	card.age, card.leaving = 0, nil
	card.UpdateCover()
	card:SetAlpha(0)
	card:Show()
	return true
end

function Hide()
	nameLink.pad.Clear() -- (the face buttons back at once, not after the fade)
	moving = nil -- (closed while moving it: let go too)
	if card and card:IsShown() and not card.leaving then card.leaving = 0 end
end

-- Whether it shows here now (its page, its Show in row, standing still if
-- it says so).
-- (Why not, for the log: nil when it can. A boss kill's own card (kind.soon):
-- out of the fight and its "after" time come, then its Show in row as any
-- moment's: Always to start with, so no calm to wait for unless you untick it.)
local function WhyWaiting(moment)
	if not ns.EmoteVisionOnFor(moment and moment.kind) then return "page off (or CineMode off)" end
	if Fighting() then return "in a fight" end
	-- (No emoting while dead or a ghost: a card waits until you're back.)
	if ns.Flag(UnitIsDeadOrGhost("player")) then return "dead" end
	if ns.EmoteOpt("emoteVisionStill") and ns.playerMoving then return "moving" end
	local kind = moment and MOMENT[moment.kind]
	if not kind then return nil end
	-- (A boss kill's card: its "after" time first, then its row as any.)
	if kind.soon and moment.after and GetTime() < moment.after then return "just killed" end
	-- (The page's one row over them all, then the moment's own.)
	local allOk, allHere = pcall(ns.RowOnNow, ns.EMOTE_MASTER_KEY, nil, true)
	if not (allOk and allHere) then return "the Emote Vision Show in row says no (the place, the calm after a fight, or its rule)" end
	local ok, here = pcall(ns.RowOnNow, RowKey(kind.id), nil, true)
	if not (ok and here) then return "its Show in row says no (the place, the calm after a fight, or its rule)" end
end
local function Allowed(moment)
	return WhyWaiting(moment) == nil
end
-- (Dev's and the offline emoteallrow.lua: why a moment { kind, after } waits.)
function ns.EmoteVisionWhy(moment) return WhyWaiting(moment) end

-- The next queued moment once it can show (out of a fight and the calm
-- after it, standing still...); the old ones dropped. Asks again each
-- second while any wait.
local retry
function Next()
	if card and card:IsShown() then return end
	local now = GetTime()
	for i = #queue, 1, -1 do
		local kind = MOMENT[queue[i].kind]
		if now - queue[i].at > (kind and kind.maxAge or MAX_AGE) then
			ns.Log("emote", ("%s card dropped unseen: waited too long (%s)"):format(queue[i].kind,
				WhyWaiting(queue[i]) or "nothing now"))
			table.remove(queue, i)
		elseif away.Left(queue[i]) then
			ns.Log("emote", queue[i].kind .. " card dropped unseen: they left")
			table.remove(queue, i)
		end
	end
	-- (One who may have just left, goneSince: held back till that's sure.)
	while queue[1] and not queue[1].goneSince and Allowed(queue[1]) do
		local moment = table.remove(queue, 1)
		if Show(moment) then
			ns.Log("emote", moment.kind .. " card shown")
			-- (Repeats count from a card shown: one dropped unseen doesn't hold the next back.)
			if moment.key then lastFrom[moment.key] = GetTime() end
			return
		end
		ns.Log("emote", moment.kind .. " card not shown: none of its emotes on this client")
	end
	-- (Why the first one waits, logged once per reason.)
	local why = queue[1] and WhyWaiting(queue[1])
	if why and queue[1].waitLogged ~= why then
		queue[1].waitLogged = why
		ns.Log("emote", ("%s card waiting: %s"):format(queue[1].kind, why))
	end
	if queue[1] and not retry then
		retry = C_Timer.NewTimer(1, function()
			retry = nil
			Next()
		end)
	end
end

-- A moment worth a card: its kind (MOMENTS' id), who, what (its line).
-- The same person's same moment again within the page's minutes of its card
-- showing is ignored (with that off, only a doubled event's), and so is one
-- already waiting in the queue.
local function Fire(moment)
	if not ns.EmoteVisionOnFor(moment.kind) then return end
	local db = DB()
	local kind = MOMENT[moment.kind]
	if not (kind and db[kind.on]) then return end
	if kind.plates and not ns.PageOn("emoteVisionPlates") then return end
	local who = moment.guid or moment.name
	if not who then return end
	local key = moment.kind .. ":" .. who
	local now = GetTime()
	local wait = ns.EmoteOpt("emoteVisionRepeats") and (tonumber(ns.EmoteOpt("emoteVisionRepeatMins")) or 10) * 60 or AGAIN_SOON
	if lastFrom[key] and now - lastFrom[key] < wait then
		ns.Log("emote", ("%s card skipped: same one %d sec ago (wait %d)"):format(moment.kind, math.floor(now - lastFrom[key]), math.floor(wait)))
		return
	end
	for _, each in ipairs(queue) do
		if each.key == key then return end
	end
	if #queue >= MAX_QUEUE then ns.Log("emote", moment.kind .. " card skipped: queue full") end
	moment.key, moment.at = key, now
	if #queue < MAX_QUEUE then queue[#queue + 1] = moment end
	Next()
end

-- Whether unit is near enough to see your emote (in view of you, as the game
-- draws them: about 100 yards).
local function Near(unit)
	return unit ~= nil and ns.Flag(UnitIsVisible(unit)) and true or false
end

-- Whether anyone in your group is near you.
local function GroupNear()
	local group = IsInRaid() and "raid" or "party"
	for i = 1, IsInRaid() and 40 or 4 do
		local unit = group .. i
		if not ns.Flag(UnitIsUnit(unit, "player")) and Near(unit) then return true end
	end
	return false
end

-- Their class (for the name's color and the icon), from their GUID.
local function ClassOf(guid, unit)
	if unit then
		local _, class = UnitClass(unit)
		if Plain(class) then return class end
	end
	if guid and GetPlayerInfoByGUID then
		local ok, _, class = pcall(GetPlayerInfoByGUID, guid)
		if ok and Plain(class) then return class end
	end
end

-- (A name without its realm, for the card.)
local function Short(name)
	return name and (name:match("^([^%-]+)") or name)
end
-- The name a card shows, from "Name-Second": on Forever (one big realm) the
-- second part is their last name, shown too ("Ah Noyd"); elsewhere it's
-- another realm's, left off.
-- (On nameLink, not a local of its own: this file is at Lua's cap of 200.)
function nameLink.Shown(name)
	if ns.isRetail or ns.isClassicEra or type(name) ~= "string" then return Short(name) end
	return (name:gsub("%-", " ", 1))
end
-- A card emote as your own /e line at them ("thanks Rinthar Darichheals."),
-- for when the game has no unit for them; nil for an emote with none here
-- (that one goes by name, as before). (On ns: the card's Answer comes before
-- nameLink in this file.)
nameLink.OWN_LINES = {
	THANK = "thanks %s.", BOW = "bows before %s.", SALUTE = "salutes %s with respect.",
	KNEEL = "kneels before %s.", CHEER = "cheers at %s.", WAVE = "waves at %s.", BYE = "waves goodbye to %s.",
	HELLO = "greets %s with a hearty hello!", GREET = "greets %s warmly.", WELCOME = "welcomes %s.",
	CONGRATULATE = "congratulates %s.", APPLAUD = "applauds at %s. Bravo!", SMILE = "smiles at %s.",
	BLUSH = "blushes at %s.", HUG = "hugs %s.", HIGHFIVE = "gives %s a high five!", CURTSEY = "curtsies before %s.",
	YW = "tells %s they're welcome.", ROAR = "roars with bestial vigor at %s.", LAUGH = "laughs with %s.",
}
function ns.EmoteOwnLine(token, name)
	local line = nameLink.OWN_LINES[token]
	if not line or type(name) ~= "string" or name == "" or name == "?" then return nil end
	return L[line]:format(name)
end
-- What the game made of that /e line, in the log for 3 s: your own line back
-- (CHAT_MSG_EMOTE), or a block or error instead. (A send once came back "ok"
-- and nothing showed.)
function ns.EmoteOwnWatch()
	local watch = nameLink.ownWatch
	if not watch then
		watch = CreateFrame("Frame")
		watch:SetScript("OnEvent", function(self, event, ...)
			if GetTime() > (self.untilAt or 0) then return end
			local a, b = ...
			if event == "CHAT_MSG_EMOTE" then
				local guid = select(12, ...)
				if Plain(guid) ~= Plain(UnitGUID("player")) then return end
				a, b = Plain(a), Plain(b)
			end
			ns.Log("emote", ("/e watch: %s %s %s"):format(event, tostring(Plain(a)), tostring(Plain(b))))
		end)
		for _, event in ipairs({ "CHAT_MSG_EMOTE", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN",
			"CHAT_MSG_SYSTEM", "UI_ERROR_MESSAGE", "CHAT_MSG_RESTRICTED" }) do
			pcall(watch.RegisterEvent, watch, event)
		end
		nameLink.ownWatch = watch
	end
	watch.untilAt = GetTime() + 3
	C_Timer.After(3.1, function() ns.Log("emote", "/e watch: done") end)
end

-- Someone by name (and GUID, if known) as a moment of kind: their unit,
-- class and line.
local function FireFor(kind, name, guid, line, extra)
	local unit = UnitFor(guid, name)
	-- (Emotes only reach those near you: someone far away is no moment.)
	if MOMENT[kind] and MOMENT[kind].near and not Near(unit) then return end
	guid = guid or (unit and Plain(UnitGUID(unit)))
	-- (The second part of their name, when it came without it: on Forever (one
	-- big realm) players have a first and last name, and UnitName gives the
	-- last one where a realm would be; elsewhere it's another realm's. A
	-- guildie seen on a plate came as just "Xiao", and the Target button's
	-- /targetexact found no one. The button tries "Xiao Last" from this.)
	-- (Forever names that came whole, "First Last" (a duel line, maybe chat),
	-- kept as "First-Last" like the rest: the surname was added a second time.)
	if ns.SURNAMES and type(name) == "string" and name:find(" ", 1, true) then name = name:gsub(" ", "-", 1) end
	if unit and type(name) == "string" and not name:find("-", 1, true) then
		local _, realm = UnitName(unit)
		realm = Plain(realm)
		if type(realm) == "string" and realm ~= "" then name = name .. "-" .. realm:gsub(" ", "") end
	end
	local moment = extra or {}
	moment.kind, moment.name, moment.unit, moment.guid = kind, nameLink.Shown(name), unit, guid
	moment.fullName = name -- (with its realm, if from another: who the emote goes to)
	moment.class = moment.class or ClassOf(guid, unit)
	moment.line = line
	Fire(moment)
end

---------------------------------------------------------------------------
-- The moments.

-- Whether the one with this GUID is in your party or raid.
local function InGroup(guid)
	if not IsInGroup() then return false end
	local group = IsInRaid() and "raid" or "party"
	for i = 1, IsInRaid() and 40 or 4 do
		if Plain(UnitGUID(group .. i)) == guid then return true end
	end
	return false
end

-- A buff someone else put on you (a minute or more: not a heal over time).
local lastBuff -- (for /cine debug emote: the last buff seen, and what came of it)
local function Buffed(aura, refresh)
	local unit = Plain(aura.sourceUnit)
	local name = Plain(aura.name)
	local duration = Plain(aura.duration)
	local function Skip(why)
		lastBuff = ("%s%s from %s: %s"):format(tostring(name), refresh and " (refreshed)" or "", tostring(unit), why)
		-- (In the log too, but your own buffs, every cast, are left out: a
		-- stranger's buff with no card left nothing to go on after a /reload.)
		if why ~= "yours" then ns.Log("emote", "buff seen: " .. lastBuff) end
	end
	if not (unit and name and type(duration) == "number" and duration >= MIN_BUFF) then
		if unit then return Skip("under a minute or unreadable") end
		-- (A stranger's caster is named only through their plate: whether
		-- friendly players' plates were on, and why, for /cine log.)
		local p = ns.plates or {}
		local plates, friends = 0, 0
		for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
			plates = plates + 1
			local each = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
			if type(each) == "string" and not (issecretvalue and issecretvalue(each)) and ns.Flag(UnitIsPlayer(each))
				and ns.Flag(UnitIsFriend("player", each)) then
				friends = friends + 1
			end
		end
		return Skip(("no caster unit (CineMode %s, place %s, cards want plates %s, friendly plates held on %s, "
			.. "nameplateShowFriendlyPlayers %s, plates up %d, friendly players' %d)"):format(tostring(ns.lastCinematic),
			tostring(ns.PlateSuffix and ns.PlateSuffix() or "open world"), tostring(ns.EmoteWantsPlates()),
			tostring(p.FRIEND_PLAYER_CVARS and p.FRIEND_PLAYER_CVARS.active), tostring(GetCVar("nameplateShowFriendlyPlayers")),
			plates, friends))
	end
	if Plain(aura.isHelpful) == false then return Skip("not a buff") end
	if unit == "player" or unit == "pet" or unit == "vehicle" or ns.Flag(UnitIsUnit(unit, "player")) then
		return Skip("yours")
	end
	local guid = Plain(UnitGUID(unit))
	-- (By GUID: UnitIsPlayer can say false for players after a buff on Forever.)
	if not (guid and guid:find("^Player%-")) then return Skip("not a player") end
	if ns.EmoteOpt("emoteVisionGroupBuffs") and InGroup(guid) then return Skip("your group's, ignored") end
	Skip("card")
	-- (With their last name, as FireFor's: "Waffle" alone, on Forever where
	-- they're "Waffle Hd", and the face click's /targetexact found no one.)
	local first, last = UnitName(unit)
	first, last = Plain(first), Plain(last)
	local full = first
	if type(first) == "string" and type(last) == "string" and last ~= "" and not first:find("-", 1, true) then
		full = first .. "-" .. last:gsub(" ", "")
	end
	Fire({ kind = "Buff", name = nameLink.Shown(full) or "?", fullName = full, unit = unit, guid = guid,
		class = ClassOf(guid, unit), icon = Plain(aura.icon), line = L["gave you %s"]:format(name) })
end

-- Whether one of the Nameplates tab's cards could show here now. They need
-- the other player as a unit (a buff's caster, a guildie or ally coming into
-- view, an achiever near you), for strangers a plate, so CineMode keeps
-- friendly players' plates on for them (FriendWants).
function ns.EmoteWantsPlates()
	if not (ns.db and ns.Setting("emoteVision") and ns.PageOn("emoteVisionPlates")) then return false end
	local db = DB()
	for _, moment in ipairs(MOMENTS) do
		if moment.plates and db[moment.on] then
			local ok, here = pcall(ns.RowOnNow, RowKey(moment.id), nil, true)
			if ok and here then return true end
		end
	end
	return false
end

-- The cards that need plates, for the dev copy's Plate Switches page: each
-- one's name, Show row key and whether it's ticked.
function ns.EmotePlateMoments()
	local out, db = {}, DB()
	for _, moment in ipairs(MOMENTS) do
		if moment.plates then
			out[#out + 1] = { name = moment.name, key = RowKey(moment.id), on = db and db[moment.on] and true or false }
		end
	end
	return out
end

-- Old clients' auras with no list of the new ones: what's new since last time.
local seenAuras
local function ScanOld(silent)
	if not UnitAura then return end
	local now = {}
	for i = 1, 40 do
		local name, icon, _, _, duration, expires, source = UnitAura("player", i, "HELPFUL")
		if not name then break end
		local key = tostring(name) .. ":" .. tostring(source) .. ":" .. tostring(expires)
		now[key] = true
		if not silent and seenAuras and not seenAuras[key] and source then
			Buffed({ sourceUnit = source, name = name, duration = duration, icon = icon })
		end
	end
	seenAuras = now
end

-- New clients: each of your buffs' end time, by its instance id, to tell a
-- refresh (someone casting it again while it's on you: an update, not a new
-- buff) by its end time jumping on. Learnt again, quietly, after a fight or
-- a full update.
local ends = {}
local function EndOf(aura)
	local at = type(aura) == "table" and Plain(aura.expirationTime)
	return type(at) == "number" and at or nil
end
local function LearnEnds()
	wipe(ends)
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
	for i = 1, 80 do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
		if not (ok and type(aura) == "table") then break end
		local id = Plain(aura.auraInstanceID)
		if id then ends[id] = EndOf(aura) end
	end
end

local auraSeen = { events = 0 } -- (for /cine debug emotevision: what the game's aura events looked like)
local function Count(list)
	if issecretvalue and issecretvalue(list) then return "?" end
	return type(list) == "table" and #list or 0
end
local function AurasChanged(info)
	auraSeen.events = auraSeen.events + 1
	-- (isFullUpdate too: a removal-only update has no lists, and its isFullUpdate is secret in a fight,
	-- so the note's tostring of it errored on every aura change. 2026-12-16, Tools/secret-guard-review.md.)
	local secret = type(info) == "table" and issecretvalue
		and (issecretvalue(info.addedAuras) or issecretvalue(info.updatedAuraInstanceIDs) or issecretvalue(info.isFullUpdate))
	auraSeen.last = type(info) ~= "table" and "no info (old client: scanned)"
		or secret and "secret" or ("full %s, added %s, updated %s, removed %s"):format(tostring(info.isFullUpdate),
			Count(info.addedAuras), Count(info.updatedAuraInstanceIDs), Count(info.removedAuraInstanceIDs))
	-- (In a fight they're secret on retail: learnt again, quietly, after it.)
	if Fighting() then
		auraSeen.last = auraSeen.last .. "; skipped, fighting"
		return
	end
	-- (A battleground's or arena's match, a dungeon's boss or key hides auras with no fight on: the game
	-- says so, plain yes/no, rule forever.pvpmatch.auras-secret, 2026-12-16. Skipped quietly; learnt
	-- again at the first update after.)
	local hidden = C_Secrets and C_Secrets.ShouldAurasBeSecret
	if hidden and hidden() then
		auraSeen.last = (auraSeen.last or "") .. "; skipped, the game hides auras (restriction)"
		auraSeen.relearn = true
		return
	end
	if auraSeen.relearn then
		auraSeen.relearn = nil
		LearnEnds()
		return
	end
	if type(info) ~= "table" then
		ScanOld(false)
		return
	end
	-- (Can be secret out of a fight too, in instances: skipped then.)
	local full, added, updated, removed = info.isFullUpdate, info.addedAuras, info.updatedAuraInstanceIDs,
		info.removedAuraInstanceIDs
	if issecretvalue and (issecretvalue(full) or issecretvalue(added) or issecretvalue(updated)
		or issecretvalue(removed)) then return end
	if full then
		LearnEnds()
		return
	end
	if type(removed) == "table" then
		for _, id in ipairs(removed) do ends[id] = nil end
	end
	if type(added) == "table" then
		for _, aura in ipairs(added) do
			if type(aura) == "table" then
				local id = Plain(aura.auraInstanceID)
				if id then ends[id] = EndOf(aura) end
				Buffed(aura)
			end
		end
	end
	if type(updated) == "table" and C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID then
		for _, id in ipairs(updated) do
			local ok, aura = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, "player", id)
			if ok and type(aura) == "table" and Plain(aura.isHelpful) ~= false then
				local was, now = ends[id], EndOf(aura)
				ends[id] = now
				-- (Its end a second or more on: cast again, a refresh. Not a
				-- stack's change or a tick, which leave the end as it was.)
				if was and now and now > was + 1 then Buffed(aura, true) end
			end
		end
	end
end

-- Back from death, raised by someone who offered (not a spirit healer or your
-- own soulstone: no one to thank, or the soulstone's buff did already).
local function AliveCheck()
	local now = ns.Flag(UnitIsDeadOrGhost("player")) and true or false
	if dead and not now and resFrom and GetTime() - resFrom.at < 120 then
		FireFor("Res", resFrom.name, nil, L["brought you back to life"],
			{ icon = "Interface\\Icons\\Spell_Holy_Resurrection" })
	end
	if not now then resFrom = nil end
	dead = now
end

-- An emote aimed at you: "Pip waves at you." (the word "you" in it, or the
-- language's own: L["you"]).
local YOU = L["you"]
local function AtYou(text)
	local lower = text:lower()
	if lower:find("%f[%a]you%f[%A]") then return true end
	return YOU ~= "you" and lower:find("%f[%a]" .. YOU:lower() .. "%f[%A]") ~= nil
end
-- Emotes between you and someone lately (either way): Eyes meet stays quiet
-- for them, you've already said hello. (Theirs at you by GUID; yours as
-- lines, matched on their name when you look at each other.)
-- (On ns, not a local: this file is at Lua's cap of 200.)
ns.emoteLately = { seconds = 300, theirs = {}, own = {} }
function ns.emoteLately.Emoted(guid, name)
	local now, theirs, own = GetTime(), ns.emoteLately.theirs, ns.emoteLately.own
	if guid and theirs[guid] and now - theirs[guid] < ns.emoteLately.seconds then return true end
	if type(name) ~= "string" or name == "" then return false end
	for i = #own, 1, -1 do
		if now - own[i].at >= ns.emoteLately.seconds then
			table.remove(own, i)
		elseif own[i].text:find(name, 1, true) then
			return true
		end
	end
	return false
end
local function Emoted(text, author, guid)
	text, author, guid = Plain(text), Plain(author), Plain(guid)
	if type(text) ~= "string" or type(author) ~= "string" then return end
	if guid == Plain(UnitGUID("player")) then
		local own = ns.emoteLately.own
		own[#own + 1] = { text = text, at = GetTime() }
		if #own > 20 then table.remove(own, 1) end
		return
	end
	if guid and not guid:find("^Player%-") then return end
	if not AtYou(text) then return end
	if guid then ns.emoteLately.theirs[guid] = GetTime() end
	-- (Which one it was, for Same back.)
	local same, lower = nil, text:lower()
	for _, pair in ipairs(EMOTE_WORDS) do
		if lower:find(pair[1], 1, true) then
			same = pair[2]
			break
		end
	end
	-- (Their name off the front of the line: with its last name where the
	-- line has it, else the first alone.)
	local line = text
	for _, name in ipairs({ nameLink.Shown(author), Short(author) }) do
		if line:sub(1, #name) == name then
			line = line:sub(#name + 1):gsub("^%s+", "")
			break
		end
	end
	-- (Their whole name for who the emote goes to: the card shows it short.)
	-- (Its answers: the buttons while the list is its start; Same back plays
	-- the first.)
	local replies = EMOTE_REPLIES[same]
	local key = MOMENT.Emote.key
	local list = DB()[key]
	local own = list ~= nil and list ~= DEFAULTS[key]
	FireFor("Emote", author, guid, line, { same = replies and replies[1] or same,
		emotes = not own and replies or nil })
end

-- A summon you accepted: its card a moment later, once you're there (after
-- the loading screen, if there is one).
local loading -- (a loading screen up)
local arriving -- (a summon accepted: { name, at }, its card once you're there)
local function SummonerName()
	local get = C_SummonInfo and C_SummonInfo.GetSummonConfirmSummoner or GetSummonConfirmSummoner
	if not get then return nil end
	local ok, name = pcall(get)
	return ok and Plain(name) or nil
end
local function Arrived()
	if loading or not arriving then return end
	local from = arriving
	arriving = nil
	if GetTime() - from.at < 180 then FireFor("Summon", from.name, nil, L["summoned you"]) end
end
local function Summoned()
	local from = summonFrom
	summonFrom = nil
	if not (from and GetTime() - from.at < 180) then return end
	arriving = { name = from.name, at = GetTime() }
	C_Timer.After(3, Arrived)
end
if C_SummonInfo and C_SummonInfo.ConfirmSummon then
	hooksecurefunc(C_SummonInfo, "ConfirmSummon", Summoned)
elseif ConfirmSummon then
	hooksecurefunc("ConfirmSummon", Summoned)
end

-- Your group's levels, learnt again (who's in it now); one gone up: a card.
local function GroupUnits()
	local units = {}
	if IsInRaid() then
		for i = 1, 40 do units[#units + 1] = "raid" .. i end
	else
		for i = 1, 4 do units[#units + 1] = "party" .. i end
	end
	return units
end
local function LearnLevels()
	wipe(levels)
	for _, unit in ipairs(GroupUnits()) do
		local guid = Plain(UnitGUID(unit))
		local level = Plain(UnitLevel(unit))
		if guid and type(level) == "number" and level > 0 then levels[guid] = level end
	end
end
local function LevelChanged(unit)
	-- (A secret unit can't be searched: left, as an error left it. 2026-12-16.)
	if issecretvalue and issecretvalue(unit) then return ns.NoteSecretSkip("Emote Vision level events") end
	if not (type(unit) == "string" and (unit:find("^party%d") or unit:find("^raid%d"))) then return end
	if ns.Flag(UnitIsUnit(unit, "player")) then return end
	local guid = Plain(UnitGUID(unit))
	local level = Plain(UnitLevel(unit))
	if not (guid and type(level) == "number" and level > 0) then return end
	local was = levels[guid]
	levels[guid] = level
	if was and level > was then
		FireFor("Level", Plain(UnitName(unit)), guid, L["reached level %d"]:format(level))
	end
end

-- Who's in your group (GUID -> name and class), to tell who joined and who
-- left. Learnt quietly at login and on loading screens.
local roster, grouped
local function Roster()
	local now = {}
	for _, unit in ipairs(GroupUnits()) do
		local guid = Plain(UnitGUID(unit))
		if guid and not ns.Flag(UnitIsUnit(unit, "player")) then
			now[guid] = { name = Plain(UnitName(unit)), class = ClassOf(guid, unit) }
		end
	end
	return now
end
local function RosterChanged(quiet)
	local now, inGroup = Roster(), IsInGroup() and true or false
	local was, wasGrouped = roster, grouped
	roster, grouped = now, inGroup
	if quiet or not was then return end
	if inGroup and not wasGrouped then
		if not GroupNear() then return end -- (joined from across the world: no one to greet)
		-- (Just the two of you: the card and its emotes are for them. A name not
		-- known yet: the group's card.)
		local guid, who = next(now)
		if guid and not next(now, guid) and who.name and who.name ~= _G.UNKNOWNOBJECT then
			FireFor("Joined", who.name, guid, L["grouped with you"], { class = who.class })
			return
		end
		Fire({ kind = "Joined", name = L["Your group"], line = L["you joined a group"], group = true,
			icon = "Interface\\Icons\\INV_Misc_GroupNeedMore" })
		return
	end
	if not (inGroup and wasGrouped) then return end -- (you left: everyone did, for you)
	-- (A few at a time: a raid filling or emptying at once isn't a moment each.)
	local joined, left = {}, {}
	for guid, who in pairs(now) do if not was[guid] then joined[#joined + 1] = { guid, who } end end
	for guid, who in pairs(was) do if not now[guid] then left[#left + 1] = { guid, who } end end
	if #joined <= 2 then
		for _, each in ipairs(joined) do
			if each[2].name then
				FireFor("Join", each[2].name, each[1], L["joined your group"], { class = each[2].class })
			end
		end
	end
	if #left <= 2 then
		for _, each in ipairs(left) do
			if each[2].name then
				FireFor("Leave", each[2].name, each[1], L["left your group"], { class = each[2].class })
			end
		end
	end
end

-- A boss fight's end in a group, in a dungeon or raid: the last boss's kill
-- (the card for all of you; in a dungeon: the Dungeon moment's, a moment
-- later; earlier bosses: no card). A wipe: no card (you can't emote dead).
local function EncounterEnded(encounterID, encounterName, success)
	encounterID, success = Plain(encounterID), Plain(success)
	local _, kind = IsInInstance()
	ns.Log("emote", ("boss fight ended: encounter %s, success %s, in group %s, instance %s"):format(
		tostring(encounterID or "secret"), tostring(success or "secret"), tostring(IsInGroup() and true or false),
		tostring(kind)))
	if not (encounterID and IsInGroup()) then return end
	if kind ~= "party" and kind ~= "raid" then return end
	local name = Plain(encounterName)
	if not name and EJ_GetEncounterInfo then name = Plain((EJ_GetEncounterInfo(encounterID))) end
	name = name or L["A boss"]
	if success ~= 1 then return end
	-- Only the last boss gets a card: the ones before it pass quietly (where
	-- the Journal doesn't know the place, every kill still gets one).
	local last
	local place = Plain((GetInstanceInfo()))
	if ns.EncounterIndex then
		local index, count = ns.EncounterIndex(encounterID)
		last = index and index == count
		ns.Log("emote", ("boss %s of %s in %s (Journal): %s"):format(tostring(index), tostring(count),
			tostring(place), last and "the last, card" or index and "not the last, no card" or "unknown, card"))
		if index and not last then return end
	end
	if kind ~= "party" then last = nil end
	-- (Shown 2 seconds after the kill, once out of the fight: no calm to wait for.)
	local after = GetTime() + KILL_WAIT
	if last and place and place ~= "" and MOMENT.Dungeon and DB()[MOMENT.Dungeon.on] then
		Fire({ kind = "Dungeon", name = place, line = L["cleared with your group"], group = true,
			icon = "Interface\\Icons\\INV_Misc_Key_03", after = after })
		return
	end
	Fire({ kind = "Boss", name = name, line = L["defeated with your group"], group = true,
		icon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01", after = after })
end

-- An achievement someone else earned (near you, your group, your guild):
-- "Aelwyn has earned the achievement [Explore Elwynn Forest]!".
local function Achieved(text, author, guid)
	text, author, guid = Plain(text), Plain(author), Plain(guid)
	if type(text) ~= "string" or type(author) ~= "string" then return end
	if guid and guid == Plain(UnitGUID("player")) then return end
	if ns.NameKey(author) == ns.UnitNameKey("player") then return end
	local what = text:match("%[(.-)%]") or L["an achievement"]
	FireFor("Achievement", author, guid, L["earned %s"]:format(what))
end

-- Someone you know (your guild's, or a recent ally) seen near you: on a
-- nameplate showing, your mouseover or your target. Each one once an hour,
-- whatever the repeats setting (a guild city would flood you otherwise).
local MET_AGAIN = 3600
local met = {}
-- In your guild: the game's UnitIsInMyGuild AND on your guild list. (Forever,
-- 2026-12-07: UnitIsInMyGuild said yes to a Horde player near an Alliance
-- one, Lilith Hexenveil; the list's only Lilith was another, Lilith Landon.)
-- The game's no first, so most units never reach the list; the list is read
-- once after each GUILD_ROSTER_UPDATE (guildStale), into two kept sets, by
-- GUID and by name. Not loaded yet (0 members): asked for, and no one counts
-- till it comes. (On nameLink: this file is at Lua's cap of 200 locals.)
nameLink.guildIds, nameLink.guildNames, nameLink.guildStale = {}, {}, true
function nameLink.ReadGuild()
	local ids, names = nameLink.guildIds, nameLink.guildNames
	wipe(ids) wipe(names)
	local total = GetNumGuildMembers and Plain((GetNumGuildMembers())) or 0
	if type(total) ~= "number" then total = 0 end
	for i = 1, total do
		local name, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, id = GetGuildRosterInfo(i)
		name, id = Plain(name), Plain(id)
		if type(id) == "string" and id ~= "" then ids[id] = true end
		if type(name) == "string" and name ~= "" then names[name] = true end
	end
	nameLink.guildStale = total == 0
	if total == 0 and IsInGuild() and C_GuildInfo and C_GuildInfo.GuildRoster then
		pcall(C_GuildInfo.GuildRoster)
	end
	return total
end
function nameLink.InGuild(unit, guid)
	if not (UnitIsInMyGuild and ns.Flag(UnitIsInMyGuild(unit))) then return false end
	if nameLink.guildStale then nameLink.ReadGuild() end
	if guid and nameLink.guildIds[guid] then return true end
	-- (By name, where the list has no GUIDs: Forever lists "First Last" and
	-- UnitName gives first, last; retail "Name-Realm", the realm nil at home.)
	local first, rest = UnitName(unit)
	first, rest = Plain(first), Plain(rest)
	if type(first) ~= "string" then return false end
	local names = nameLink.guildNames
	if type(rest) == "string" and rest ~= "" then
		return names[first .. " " .. rest] or names[first .. "-" .. rest] or false
	end
	local realm = GetNormalizedRealmName and Plain(GetNormalizedRealmName())
	return names[first] or (type(realm) == "string" and names[first .. "-" .. realm]) or false
end
function ns.EmoteVisionInGuild(unit) return nameLink.InGuild(unit, Plain(UnitGUID(unit))) end
local function Known(unit)
	local guid = nameLink.Guid(unit)
	if not (guid and guid:find("^Player%-")) then return end
	if guid == nameLink.MyGuid() then return end
	if ns.Flag(UnitInParty(unit)) or ns.Flag(UnitInRaid(unit)) then return end
	if nameLink.InGuild(unit, guid) then return guid, "Guild" end
	if MOMENT.Ally then
		local ok, ally = pcall(C_RecentAllies.IsRecentAllyByGUID, guid)
		if ok and ns.Flag(ally) then return guid, "Ally" end
	end
end
-- (A plate can show before the game has their name and look: "Unknown" and
-- a blank face. Asked again a second later, a few times, still the same one.)
local SPOTTED_TRIES = 5
local function Spotted(unit, tries)
	if loading then return end
	-- (Guild and Ally both off: no unit read at all. Two settings read.)
	local db = DB()
	if not (db[MOMENT.Guild.on] or (MOMENT.Ally and db[MOMENT.Ally.on])) then return end
	-- (Who first, the fight after: most plates are no one you know, and the
	-- fight was two reads for each, /perf 2026-12-06. ns.perfOld.plateReads: as before.)
	local old = ns.perfOld and ns.perfOld.plateReads
	if old and Fighting() then return end
	local guid, kind = Known(unit)
	if not guid or not DB()[MOMENT[kind].on] then return end
	if not old and Fighting() then return end
	local now = GetTime()
	if met[guid] and now - met[guid] < MET_AGAIN then return end
	local name = Plain(UnitName(unit))
	if type(name) ~= "string" or name == "" or name == _G.UNKNOWNOBJECT then
		tries = (tries or 0) + 1
		if tries < SPOTTED_TRIES then
			C_Timer.After(1, function()
				if Plain(UnitGUID(unit)) == guid then Spotted(unit, tries) end
			end)
		end
		return
	end
	met[guid] = now
	FireFor(kind, name, guid,
		kind == "Guild" and L["is in your guild"] or L["grouped with you before"])
end

-- Eyes meet: you and a stranger (a player not in your group or guild)
-- targeting each other for EYES_MEET seconds straight, out of a fight.
-- Either of you looking away starts it over; one card per look. None when
-- either of you emoted at the other in the last 5 minutes (ns.emoteLately.Emoted).
local EYES_MEET = 10
local gaze      -- (who you're looking at who's looking back: { guid, since, done })
local gazeTicker
local function LookingBack()
	local guid = Plain(UnitGUID("target"))
	if not (guid and guid:find("^Player%-")) or guid == Plain(UnitGUID("player")) then return end
	if ns.Flag(UnitInParty("target")) or ns.Flag(UnitInRaid("target")) then return end
	if nameLink.InGuild("target", guid) then return end
	if not ns.Flag(UnitIsUnit("targettarget", "player")) then return end
	-- (The whole name: on Forever "Lilith" found your wave at another Lilith.)
	if ns.emoteLately.Emoted(guid, ns.UnitNameKey("target")) then return end
	return guid
end
local function WatchGaze()
	local on = ns.Setting("emoteVision") and DB()[MOMENT.Eyes.on]
	local target = Plain(UnitGUID("target"))
	if not (on and target and target:find("^Player%-")) then
		-- (No one to look at: stop asking until you target someone.)
		gaze = nil
		if gazeTicker then gazeTicker:Cancel() gazeTicker = nil end
		return
	end
	local guid = not loading and not Fighting() and LookingBack()
	if not guid then gaze = nil return end
	if not gaze or gaze.guid ~= guid then
		gaze = { guid = guid, since = GetTime() }
		return
	end
	if gaze.done or GetTime() - gaze.since < EYES_MEET then return end
	gaze.done = true
	FireFor("Eyes", Plain(UnitName("target")), guid, L["is looking back at you"])
end
-- (Your target changed: watch them, twice a second, while it's a player.)
local function GazeTargetChanged()
	gaze = nil
	-- (Eyes off and no look being timed: nothing read. 2026-12-03.)
	if not gazeTicker and not DB()[MOMENT.Eyes.on] then return end
	WatchGaze()
	-- (By GUID, not UnitIsPlayer: that can say false for players on Forever.)
	local target = Plain(UnitGUID("target"))
	if target and target:find("^Player%-") and not gazeTicker and ns.Setting("emoteVision")
		and DB()[MOMENT.Eyes.on] then
		gazeTicker = C_Timer.NewTicker(0.5, WatchGaze)
	end
end

-- An enemy stalks you: an enemy player's nameplate (nameplateN) with you as
-- its target for 5 seconds straight, while you're out of a fight. Their
-- looking away (UNIT_TARGET) or plate going starts it over; one card per
-- look. (On nameLink, not locals: this file is at Lua's cap of 200.)
nameLink.stalk = {} -- (enemies with you targeted, by GUID: { since, done })
-- (A unit's GUID: a new plate's read once for Spotted and Stalking, its event
-- handler setting guidUnit; your own read once. ns.perfOld.plateReads: each
-- read as before. On nameLink: the main chunk's at Lua's 200 locals.)
function nameLink.Guid(unit)
	if unit == nameLink.guidUnit and not (ns.perfOld and ns.perfOld.plateReads) then
		if not nameLink.guidAsked then nameLink.guid, nameLink.guidAsked = Plain(UnitGUID(unit)), true end
		return nameLink.guid
	end
	return Plain(UnitGUID(unit))
end
function nameLink.MyGuid()
	if ns.perfOld and ns.perfOld.plateReads then return Plain(UnitGUID("player")) end
	nameLink.myGuid = nameLink.myGuid or Plain(UnitGUID("player"))
	return nameLink.myGuid
end
-- (Its When row asked here too, not just as the card waits: one from a
-- battleground would otherwise wait and show once you're out. Made once, not a closure a plate.)
function nameLink.StalkHere()
	local ok, here = pcall(ns.RowOnNow, RowKey("Stalked"), nil, true)
	return ok and here
end
function nameLink.Stalking(unit, event)
	if type(unit) ~= "string" or not MOMENT.Stalked then return end
	local stalk = nameLink.stalk
	-- (Its tick off and no one timed: nothing read. 2026-12-03.)
	if not DB()[MOMENT.Stalked.on] and next(stalk) == nil then return end
	if not unit:find("^nameplate%d+$") then return end
	local guid = nameLink.Guid(unit)
	if not guid then return end
	if event == "NAME_PLATE_UNIT_REMOVED" then stalk[guid] = nil return end
	-- (Players only: an NPC's plate goes no further, before the settings and the When row are asked. Most
	-- plates in a city, ~16 a second turning there. 2026-12-03.)
	if not guid:find("^Player%-") then stalk[guid] = nil return end
	local on = ns.Setting("emoteVision") and DB()[MOMENT.Stalked.on] and ns.EmoteVisionOnFor("Stalked")
	local looking = on and not loading and not Fighting() and nameLink.StalkHere()
		and ns.Flag(UnitCanAttack("player", unit)) and ns.Flag(UnitIsUnit(unit .. "target", "player"))
	if not looking then stalk[guid] = nil return end
	if stalk[guid] then return end -- (already timing them, or carded for this look)
	local STALK_TIME = 5
	local look = { since = GetTime() }
	stalk[guid] = look
	C_Timer.After(STALK_TIME, function()
		if stalk[guid] ~= look then return end
		-- (Their plate's number can change: found again by GUID.)
		local now = UnitFor(guid)
		if not now or loading or Fighting() or not nameLink.StalkHere() or not ns.Flag(UnitIsUnit(now .. "target", "player")) then
			stalk[guid] = nil
			return
		end
		look.done = true
		ns.Log("emote", ("Stalked: %s had you targeted %d s"):format(tostring(Plain(UnitName(now))), STALK_TIME))
		FireFor("Stalked", Plain((UnitName(now))), guid, L["is stalking you"])
	end)
end

-- Your own level up: a card of your own celebration (its emotes at no one).
-- (On ns, for /cine debug levelemote: the main chunk is at Lua's local cap.)
function ns.EmoteVisionLevelMoment(level)
	local _, class = UnitClass("player")
	return { kind = "YouLevel", name = Short(Plain(UnitName("player"))) or L["You"], class = Plain(class),
		unit = "player", line = L["reached level %d"]:format(level), group = true, atSelf = true }
end
local function LeveledUp(level)
	level = Plain(level)
	if type(level) ~= "number" then return end
	Fire(ns.EmoteVisionLevelMoment(level))
end
-- (/cine debug levelemote: a button press on the card.)
function ns.EmoteVisionAnswerFor(moment, token)
	showing = moment
	Answer(token)
end

-- A campfire the cursor rests on (Campfire.lua's CAMPFIRE_REST, name its
-- tooltip's first line): a card to sit, kneel or lie down by it. Once a
-- minute at most, whatever the repeat setting says.
local CAMPFIRE_AGAIN = 60
local campfireAt = -math.huge
function ns.EmoteVisionCampfireOn()
	return ns.EmoteVisionOnFor("Campfire") and DB()[MOMENT.Campfire.on] and true or false
end
local campfireSkip -- (the last reason one wasn't fired, logged once)
function ns.EmoteVisionCampfire(name)
	local now = GetTime()
	local skip = (loading and "loading screen") or (Fighting() and "in a fight")
		or (not ns.EmoteVisionCampfireOn() and "page or moment off")
		or (now - campfireAt < CAMPFIRE_AGAIN and ("one %d s ago"):format(now - campfireAt)) or nil
	if skip then
		if campfireSkip ~= skip and not skip:find("^one ") then ns.Log("emote", "campfire card skipped: " .. skip) end
		campfireSkip = skip
		return
	end
	campfireSkip = nil
	campfireAt = now
	ns.Log("emote", "campfire card fired: " .. tostring(name))
	Fire({ kind = "Campfire", name = type(name) == "string" and name or L["Campfire"],
		line = L["rest a while by the fire"], group = true, icon = "Interface\\Icons\\Spell_Fire_Fire" })
end
ns.Listen("CAMPFIRE_REST", ns.EmoteVisionCampfire, ns.EmoteVisionCampfireOn)
-- Moved away from the fire (Campfire.lua's CAMPFIRE_LEFT), or up again after
-- Camp Benefits (CAMP_BENEFITS_DONE): the card of kind fades, and one still
-- waiting is dropped.
local function CampfireCardDone(kind, why)
	for i = #queue, 1, -1 do
		if queue[i].kind == kind then
			table.remove(queue, i)
			ns.Log("emote", kind .. " card dropped unseen: " .. why)
		end
	end
	if showing and showing.kind == kind and not showing.test and card and card:IsShown() and not card.leaving then
		ns.Log("emote", kind .. " card going: " .. why)
		Hide()
	end
end
ns.Listen("CAMPFIRE_LEFT", function() CampfireCardDone("Campfire", "moved away from the fire") end,
	ns.EmoteVisionCampfireOn)
ns.Listen("CAMPFIRE_SAT", function() CampfireCardDone("Campfire", "sat down by the fire button") end,
	ns.EmoteVisionCampfireOn)
-- Camp Benefits arrived or renewed as you rest by a Welcoming Campfire
-- (Campfire.lua's CAMP_BENEFITS): a card to stand up when you choose, in
-- place of standing you up. Gone once you're up or moving.
do
	local function CampOn()
		return ns.EmoteVisionOnFor("CampBenefits") and DB()[MOMENT.CampBenefits.on] and ns.HasCampBenefits() and true or false
	end
	ns.Listen("CAMP_BENEFITS", function()
		if loading or Fighting() then
			ns.Log("emote", "Camp Benefits card skipped: " .. (loading and "loading screen" or "in a fight"))
			return
		end
		ns.Log("emote", "Camp Benefits card fired")
		Fire({ kind = "CampBenefits", name = L["Camp Benefits"], line = L["rested and ready"], group = true,
			icon = "Interface\\Icons\\Spell_Fire_Fire" })
	end, CampOn)
	ns.Listen("CAMP_BENEFITS_DONE", function() CampfireCardDone("CampBenefits", "up again") end, CampOn)
	-- (Its timer as you rest by the fire: SleepingBag.lua's line.)
	function ns.CampTimerOn()
		return CampOn() and DB().emoteVisionCampTimer and true or false
	end
end

-- Your duel's end (Effects.lua's duel line): moment "won" or "lost", other
-- the one you fought.
function ns.EmoteVisionDuel(moment, other)
	if type(other) ~= "string" then return end
	FireFor("Duel", other, nil, moment == "won" and L["lost a duel to you"] or L["beat you in a duel"])
end

local watcher = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "RESURRECT_REQUEST", "PLAYER_DEAD",
	"PLAYER_ALIVE", "PLAYER_UNGHOST", "CHAT_MSG_TEXT_EMOTE", "PLAYER_STOPPED_MOVING", "CONFIRM_SUMMON",
	"TRADE_SHOW", "UI_INFO_MESSAGE", "GROUP_ROSTER_UPDATE", "UNIT_LEVEL", "ENCOUNTER_END", "LOADING_SCREEN_ENABLED",
	"LOADING_SCREEN_DISABLED", "CHAT_MSG_ACHIEVEMENT", "CHAT_MSG_GUILD_ACHIEVEMENT", "PLAYER_LEVEL_UP" }) do
	pcall(watcher.RegisterEvent, watcher, event)
end
-- Each part only for its own moment's tick (the user, 2026-12-03: the page
-- on with nothing ticked costs what it off does, Tools/inert-plan.md): your
-- buffs (UNIT_AURA, and their scans after fights) for Buff; the group's
-- roster for Join, Leave and Joined, its levels for Level; plates, the
-- mouse and your target for Guild and Ally (Spotted), Eyes and Stalked.
-- The busy events are listened to only then (NameLinkSync, as the settings
-- change and at each PLAYER_ENTERING_WORLD), and what a part keeps is let go
-- as its tick goes, learnt again quietly as it's back. (On nameLink, not
-- locals: this file is at Lua's cap of 200.)
function nameLink.Ticked(id)
	local moment = MOMENT[id]
	return moment and DB()[moment.on] and true or false
end
nameLink.listening = {}
function nameLink.ListenIf(on, event, unit)
	local listening = nameLink.listening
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
function nameLink.Sync()
	if not ns.db then return end -- (again at PLAYER_ENTERING_WORLD, the settings loaded)
	local page = ns.PageSetting("emoteVision") and true or false
	local T = nameLink.Ticked
	local spot = page and (T("Guild") or T("Ally"))
	local eyes, stalk, buff = page and T("Eyes"), page and T("Stalked"), page and T("Buff")
	nameLink.ListenIf(spot or stalk, "NAME_PLATE_UNIT_ADDED")
	nameLink.ListenIf(stalk, "NAME_PLATE_UNIT_REMOVED")
	nameLink.ListenIf(stalk, "UNIT_TARGET")
	nameLink.ListenIf(spot, "UPDATE_MOUSEOVER_UNIT")
	nameLink.ListenIf(spot or eyes, "PLAYER_TARGET_CHANGED")
	-- (The guild list read again after it changes: Guild and Eyes check it.)
	local guild = spot or eyes
	nameLink.ListenIf(guild, "GUILD_ROSTER_UPDATE")
	nameLink.ListenIf(guild, "PLAYER_GUILD_UPDATE")
	if not guild then nameLink.guildStale = true end
	nameLink.ListenIf(buff, "UNIT_AURA", "player")
	-- (Let go, so a tick back later learns afresh rather than comparing with
	-- long ago: a buff, a join or a level from then isn't a moment now.)
	if not buff then seenAuras = nil wipe(ends) end
	if not (page and (T("Join") or T("Leave") or T("Joined"))) then roster = nil end
	if not (page and T("Level")) then wipe(levels) end
	if not stalk then wipe(nameLink.stalk) end
end
ns.Listen("SETTINGS_CHANGED", nameLink.Sync)
nameLink.Sync() -- (now, if the settings are in: else at PLAYER_ENTERING_WORLD)
-- (Learnt again, quietly: each part only with its moment ticked. aurasOnly:
-- after a fight, the buffs alone, as before.)
function nameLink.Relearn(aurasOnly)
	local T = nameLink.Ticked
	if T("Buff") then
		ScanOld(true)
		LearnEnds()
	end
	if aurasOnly then return end
	nameLink.guildStale = true -- (the list read again at its next use)
	if T("Level") then LearnLevels() end
	if T("Join") or T("Leave") or T("Joined") then RosterChanged(true) end
end
-- (For tests: whether an event is listened to now.)
function ns.EmoteVisionListening(event) return nameLink.listening[event] or false end
watcher:SetScript("OnEvent", function(_, event, ...)
	-- (Emote Vision off, or held to CineMode out of it: only the cheap state
	-- kept (loading, dead, the setup once), and the queue's next look, for
	-- the campfire cards that come anyway. No auras, roster or levels read:
	-- learnt again, quietly, as it's back on. Audit 2026-11-25.)
	if event == "PLAYER_ENTERING_WORLD" then nameLink.Sync() end
	if not ns.Setting("emoteVision") then
		if event == "LOADING_SCREEN_ENABLED" then
			loading = true
		elseif event == "LOADING_SCREEN_DISABLED" then
			loading = nil
		elseif event == "PLAYER_DEAD" then
			dead = true
		elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
			C_Timer.After(0, AliveCheck)
		elseif event == "PLAYER_STOPPED_MOVING" then
			C_Timer.After(0.2, Next)
		elseif event == "PLAYER_REGEN_ENABLED" then
			C_Timer.After(1, Next)
		elseif event == "PLAYER_ENTERING_WORLD" then
			SetUpOnce()
			dead = ns.Flag(UnitIsDeadOrGhost("player")) and true or false
		end
		if not nameLink.wasOff then
			nameLink.wasOff = true
			wipe(nameLink.stalk)
		end
		return
	end
	if nameLink.wasOff then
		nameLink.wasOff = nil
		nameLink.Relearn()
	end
	if event == "UNIT_AURA" then
		if nameLink.Ticked("Buff") then AurasChanged(select(2, ...)) end
	elseif event == "UNIT_TARGET" or event == "NAME_PLATE_UNIT_REMOVED" then
		nameLink.Stalking(Plain((...)), event)
	elseif event == "CHAT_MSG_TEXT_EMOTE" then
		local text, author = ...
		EchoOwn(text, author, (select(12, ...)))
		Emoted(text, author, (select(12, ...)))
	elseif event == "RESURRECT_REQUEST" then
		local name = Plain((...))
		if type(name) == "string" then resFrom = { name = name, at = GetTime() } end
	elseif event == "CONFIRM_SUMMON" then
		local name = SummonerName()
		if name then summonFrom = { name = name, at = GetTime() } end
	elseif event == "TRADE_SHOW" then
		local name, guid = Plain(UnitName("NPC")), Plain(UnitGUID("NPC"))
		tradeWith = name and { name = name, guid = guid, class = ClassOf(guid, "NPC") } or nil
	elseif event == "UI_INFO_MESSAGE" then
		-- ((type, message) on newer clients, (message) on older ones.)
		local first, second = ...
		local done = ERR_TRADE_COMPLETE
		if tradeWith and done and (Plain(first) == done or Plain(second) == done) then
			local with = tradeWith
			tradeWith = nil
			FireFor("Trade", with.name, with.guid, L["traded with you"], { class = with.class })
		end
	elseif event == "GUILD_ROSTER_UPDATE" or event == "PLAYER_GUILD_UPDATE" then
		nameLink.guildStale = true
	elseif event == "UNIT_LEVEL" then
		if nameLink.Ticked("Level") then LevelChanged(...) end
	elseif event == "GROUP_ROSTER_UPDATE" then
		-- (Each only for its moments: Level's levels, the joins' and leaves' roster.)
		if nameLink.Ticked("Level") then LearnLevels() end
		if nameLink.Ticked("Join") or nameLink.Ticked("Leave") or nameLink.Ticked("Joined") then
			RosterChanged(loading)
		end
	elseif event == "ENCOUNTER_END" then
		local encounterID, encounterName, _, _, success = ...
		EncounterEnded(encounterID, encounterName, success)
	elseif event == "CHAT_MSG_ACHIEVEMENT" or event == "CHAT_MSG_GUILD_ACHIEVEMENT" then
		local text, author = ...
		Achieved(text, author, (select(12, ...)))
	elseif event == "PLAYER_LEVEL_UP" then
		LeveledUp((...))
	elseif event == "NAME_PLATE_UNIT_ADDED" or event == "UPDATE_MOUSEOVER_UNIT" or event == "PLAYER_TARGET_CHANGED" then
		-- (A new plate's GUID read once for both below, nameLink.Guid.)
		local added = event == "NAME_PLATE_UNIT_ADDED" and Plain((...)) or nil
		nameLink.guidUnit, nameLink.guidAsked = added, false
		if ns.Setting("emoteVision") then
			local unit = added or (event == "UPDATE_MOUSEOVER_UNIT" and "mouseover" or "target")
			if unit then Spotted(unit) end
		end
		-- (A new plate may already have you targeted.)
		if added then nameLink.Stalking(added, event) end
		nameLink.guidUnit, nameLink.guid = nil, nil
		if event == "PLAYER_TARGET_CHANGED" then GazeTargetChanged() end
	elseif event == "LOADING_SCREEN_ENABLED" then
		loading = true
	elseif event == "LOADING_SCREEN_DISABLED" then
		loading = nil
		if arriving then C_Timer.After(2, Arrived) end
	elseif event == "PLAYER_DEAD" then
		dead = true
	elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
		C_Timer.After(0, AliveCheck)
	elseif event == "PLAYER_STOPPED_MOVING" then
		C_Timer.After(0.2, Next) -- (once ns.playerMoving has caught up)
	elseif event == "PLAYER_REGEN_ENABLED" then
		nameLink.Relearn(true) -- (the buffs, with Buff ticked)
		C_Timer.After(1, Next)
	elseif event == "PLAYER_ENTERING_WORLD" then
		SetUpOnce()
		dead = ns.Flag(UnitIsDeadOrGhost("player")) and true or false
		nameLink.Relearn()
	end
end)

---------------------------------------------------------------------------
-- The page's test and mover.

-- Test: each moment's pretend card in turn (the next moment ticked on), or
-- the one whose id is given (a moment's own Test button, ticked on or not).
local nextSample = 1
function ns.TestEmoteVision(id)
	local db = DB()
	local kind = id and MOMENT[id]
	for _ = 1, kind and 0 or #MOMENTS do
		local each = MOMENTS[nextSample]
		nextSample = nextSample % #MOMENTS + 1
		if db[each.on] and #EmotesFor(each.id, each.sample.same) > 0 and not (each.camp and not ns.HasCampBenefits()) then
			kind = each
			break
		end
	end
	kind = kind or MOMENTS[1]
	local sample = kind.sample
	moving = nil
	if card then card:Hide() end
	local line = L[sample.line]
	if sample.spell then line = line:format(L[sample.spell]) elseif sample.level then line = line:format(sample.level) end
	local moment = { kind = kind.id, name = L[sample.name], class = sample.class, icon = sample.icon, test = true,
		line = line, same = sample.same, group = sample.group, atSelf = sample.atSelf }
	-- (Someone targeted: the card's theirs, its face and name, and its buttons
	-- really emote at them; a group's card stays the group's.)
	local name = not sample.group and ns.Flag(UnitExists("target")) and not ns.Flag(UnitIsUnit("target", "player"))
		and Plain(UnitName("target"))
	if name then
		local guid = Plain(UnitGUID("target"))
		moment.name, moment.unit, moment.guid, moment.test, moment.tried = name, "target", guid, nil, true
		-- (With their last name, as a real card has it: see FireFor.)
		local _, last = UnitName("target")
		last = Plain(last)
		if type(last) == "string" and last ~= "" then
			moment.fullName = name .. "-" .. last:gsub(" ", "")
			moment.name = nameLink.Shown(moment.fullName)
		end
		moment.class = guid and guid:find("^Player%-") and ClassOf(guid, "target") or nil
	end
	if not Show(moment) then
		-- (No moment with emotes on: the first one's as they come, so Test
		-- still shows one; a moment's own Test, its own as they come.)
		local first = id and MOMENT[id] or MOMENTS[1]
		moment.kind, moment.emotes = first.id, ParseEmotes(DEFAULTS[first.key])
		Show(moment)
	end
end

-- Move: the card held up to drag where you want it; again to let go.
function ns.MoveEmoteVision()
	if moving then
		moving = nil
		Hide()
		return
	end
	ns.TestEmoteVision()
	moving = true
	if card then card:SetAlpha(1) end
end
function ns.EmoteVisionMoving() return moving and true or false end
function ns.EmoteVisionCard() return card end -- (for /cine debug emotespot)

-- The game's Edit Mode (Core.lua's ns.OnEditMode): a card held up to drag
-- while it's open, if the page is on; let go as it closes.
ns.OnEditMode(function()
	if ns.Setting("emoteVision") and not moving then
		ns.MoveEmoteVision()
		editModeCard = moving and true or false
		if card then card.UpdateCover() end
	end
end, function()
	if editModeCard and moving then
		ns.MoveEmoteVision()
	end
	editModeCard = false
end)

-- The card up now, and taken away (Show me's Stop).
function ns.EmoteCardShown()
	return card ~= nil and card:IsShown()
end
function ns.HideEmoteCard()
	if card then card:Hide() end
end
-- (Dev's EmoteFitTest.lua: a card for moment shown as Show lays it out, and
-- the card, to measure its buttons. Not a local: this chunk is at the cap.)
function ns.EmoteFitShow(moment)
	moving = nil
	if card then card:Hide() end
	return Show(moment), card
end

function ns.RefreshEmoteVision()
	if not card then return end
	if not ns.Setting("emoteVision") then
		-- (Out of CineMode, the campfire cards (anyMode) stay; the rest go.)
		for i = #queue, 1, -1 do
			if not ns.EmoteVisionOnFor(queue[i].kind) then table.remove(queue, i) end
		end
		if not (showing and not showing.test and ns.EmoteVisionOnFor(showing.kind)) then
			moving = nil
			card:Hide()
			return
		end
	end
	-- (Up: drawn again in the look now, its time and fade kept.)
	if card:IsShown() and showing and not card.leaving then
		local age, wasMoving = card.age, moving
		Show(showing)
		card.age, moving = age, wasMoving
		card:SetAlpha(1)
	end
end

-- /cine debug emotescan [first]: every emote of the game's in turn, at no
-- one, for a recording to tell which animate and which make a sound. Each
-- one's number, command and token big at the top of the screen (shown with
-- the UI hidden too), a square in the top left switching color with each,
-- and a log in CinematicDB.emoteScan (each one's GetTime, and the clock's at
-- the start). Between them, /stand, so a dance or a sit doesn't carry on.
-- Again to stop.
-- /cine debug emotestop [emote]: which way stops a looping emote (/dance,
-- /map, /read...). It plays the emote, then tries each way 4 seconds apart,
-- saying in chat which it's trying: watch which one ends it. Again to stop.
local STOP_STEP = 4
local stopTest
function ns.EmoteStopTest(arg)
	if stopTest then
		stopTest:Cancel()
		stopTest = nil
		ns.Print("emotestop: stopped.")
		return
	end
	local token = (arg and arg ~= "" and arg or "DANCE"):upper():gsub("^/", "")
	local function Try(name, run)
		return { name = name, run = run }
	end
	local steps = {
		Try("/" .. token:lower() .. " (start it)", function() DoEmote(token, "none") end),
		Try("CancelEmote()", function()
			if not CancelEmote then error("no CancelEmote on this client") end
			CancelEmote()
		end),
		Try("/" .. token:lower() .. " (start it again)", function() DoEmote(token, "none") end),
		Try("/stand", function() DoEmote("STAND", "none") end),
		Try("/" .. token:lower() .. " (start it again)", function() DoEmote(token, "none") end),
		Try("/" .. token:lower() .. " again (does a second one toggle it off?)", function() DoEmote(token, "none") end),
		Try("/" .. token:lower() .. " (start it again)", function() DoEmote(token, "none") end),
		Try("another emote, /wave", function() DoEmote("WAVE", "none") end),
		Try("/" .. token:lower() .. " (start it again)", function() DoEmote(token, "none") end),
		Try("/sit then /stand", function()
			DoEmote("SIT", "none")
			C_Timer.After(1, function() DoEmote("STAND", "none") end)
		end),
	}
	ns.Print(("emotestop: %s, then each way to stop it, %d seconds apart. CancelEmote %s. Again to stop."):format(
		"/" .. token:lower(), STOP_STEP, CancelEmote and "is here" or "is NOT on this client"))
	local n = 0
	stopTest = C_Timer.NewTicker(STOP_STEP, function()
		n = n + 1
		local step = steps[n]
		if not step then
			stopTest:Cancel()
			stopTest = nil
			ns.Print("emotestop: done. Which ones stopped it?")
			return
		end
		local ok, why = pcall(step.run)
		local verb = step.name:find("start it") and "" or "trying "
		ns.Print(("emotestop %d/%d: %s%s%s"):format(n, #steps, verb, step.name, ok and "" or (" - failed: " .. tostring(why))))
	end)
end

local SCAN_STEP = 5    -- seconds each emote gets
local SCAN_STAND = 4   -- ...the /stand this far into it
local SCAN_CANCEL = 0.5 -- ...CancelEmote() this long before it
local SCAN_READY = 5   -- seconds before the first, to start recording
-- "/cine debug emotescan more": what the full scan left to check, 10 seconds
-- each (a loop shows as still going near the end): the ones a stuck /kneel
-- spoilt (#60-68), and the ones still moving at 4 seconds, maybe looping.
local SCAN_MORE = { "KNEEL", "LAUGH", "LAYDOWN", "MASSAGE", "MOON", "MOURN", "NO", "NOD", "NOSEPICK",
	"DANCE", "SHY", "BASHFUL", "BLUSH", "COWER", "FLIRT", "READ", "LEAN", "MAP", "SIT", "SLEEP", "GOING", "STARE",
	"ROLLEYES" }
local SCAN_MORE_STEP = 10
local scan
function ns.EmoteScan(arg)
	if scan then
		scan.timer:Cancel()
		scan.frame:Hide()
		if scan.wasOn and ns.SetEnabled then ns.SetEnabled(true) end
		ns.Print(("emotescan: stopped at %d of %d."):format(scan.at, #scan.list))
		scan = nil
		return
	end
	if Fighting() then
		ns.Print("emotescan: not in a fight.")
		return
	end
	-- (The game's text emotes, then the voice ones not among them.)
	local game, list, seen = GameEmotes(), {}, {}
	for _, group in ipairs({ game.text, game.voice }) do
		for _, token in ipairs(group) do
			if not seen[token] then
				seen[token] = true
				list[#list + 1] = token
			end
		end
	end
	if #list == 0 then
		ns.Print("emotescan: this client has no emote lists (EmoteList, TextEmoteSpeechList).")
		return
	end
	-- (arg: "first" or "first last", to play again only a stretch of them;
	-- "more", SCAN_MORE's, longer each.)
	local step, stand = SCAN_STEP, SCAN_STAND
	local first = 1
	if arg == "more" then
		list, step, stand = {}, SCAN_MORE_STEP, SCAN_MORE_STEP - 1
		for _, token in ipairs(SCAN_MORE) do list[#list + 1] = token end
	else
		local from, to = tostring(arg or ""):match("^(%d*)%s*(%d*)$")
		first = math.max(1, math.min(#list, tonumber(from) or 1))
		local last = math.max(first, math.min(#list, tonumber(to) or #list))
		for k = #list, last + 1, -1 do list[k] = nil end
	end
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetAllPoints(UIParent)
	frame:SetFrameStrata("FULLSCREEN_DIALOG")
	if ns.AddOverlay then ns.AddOverlay(frame) end
	local back = frame:CreateTexture(nil, "BACKGROUND")
	back:SetColorTexture(0, 0, 0, 0.75)
	back:SetPoint("TOP", 0, -40)
	back:SetSize(900, 70)
	local text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
	text:SetFont((text:GetFont()), 32, "OUTLINE")
	text:SetPoint("CENTER", back, "CENTER")
	local square = frame:CreateTexture(nil, "OVERLAY")
	square:SetSize(60, 60)
	square:SetPoint("TOPLEFT", 20, -20)
	local db = ns.GetDB()
	db.emoteScan = { started = date("%Y-%m-%d %H:%M:%S"), startedAt = GetTime(), step = step,
		stand = stand, ready = SCAN_READY, client = select(4, GetBuildInfo()), emotes = {} }
	-- (Cinematic off while it runs, back on after: its AFK and cozy cameras
	-- would swing round you as you stand there and /sit, /dance...)
	local wasOn = ns.db and ns.db.enabled and true or false
	if wasOn and ns.SetEnabled then ns.SetEnabled(false) end
	scan = { list = list, at = first - 1, frame = frame, wasOn = wasOn }
	text:SetText(("Emote scan: %d emotes from #%d, %d sec each. Starting in %d..."):format(#list - first + 1, first,
		step, SCAN_READY))
	square:SetColorTexture(1, 1, 1, 1)
	ns.Print(("emotescan: %d emotes (%d of them voice ones), from #%d, %d sec each; about %d min. /cine debug " ..
		"emotescan again to stop."):format(#list, #game.voice, first, step,
		math.ceil((#list - first + 1) * step / 60)))
	ns.Print(("emotescan: between emotes, %s then /stand (looping ones like /dance stop only if it works)."):format(
		CancelEmote and "CancelEmote()" or "no CancelEmote() on this client, only"))
	local function Step()
		if not scan then return end
		scan.at = scan.at + 1
		local i = scan.at
		local token = list[i]
		if not token then
			text:SetText(("Emote scan: done, %d emotes."):format(#list))
			square:SetColorTexture(1, 1, 1, 1)
			ns.Print("emotescan: done. The log is in CinematicDB.emoteScan (saved on /reload or logout).")
			scan.timer:Cancel()
			if scan.wasOn and ns.SetEnabled then ns.SetEnabled(true) end
			C_Timer.After(5, function() frame:Hide() end)
			scan = nil
			return
		end
		local voice = game.isVoice[token] and "  voice" or ""
		text:SetText(("#%d / %d    %s    %s%s"):format(i, #list, Command(token), token, voice))
		if i % 2 == 0 then square:SetColorTexture(1, 0, 1, 1) else square:SetColorTexture(0, 1, 0, 1) end
		local fighting = Fighting()
		db.emoteScan.emotes[#db.emoteScan.emotes + 1] = { i = i, token = token, command = Command(token),
			voice = game.isVoice[token] or nil, at = GetTime(), skipped = fighting or nil }
		if not fighting then pcall(DoEmote, token, "none") end
		-- (Then stopped: a looping one, /dance or /map, carries on through the
		-- next emotes and even /stand, till you move; the game's CancelEmote
		-- ends it. /stand after, for /sit, /kneel and /laydown.)
		-- (Half a second apart: in the same moment, /stand didn't take after
		-- /kneel, and the next eight emotes played from one knee.)
		C_Timer.After(stand - SCAN_CANCEL, function()
			if not (scan and scan.at == i) or Fighting() then return end
			if CancelEmote then pcall(CancelEmote) end
		end)
		C_Timer.After(stand, function()
			if not (scan and scan.at == i) or Fighting() then return end
			pcall(DoEmote, "STAND", "none")
		end)
	end
	scan.timer = C_Timer.NewTimer(SCAN_READY, function()
		Step()
		if scan then scan.timer = C_Timer.NewTicker(step, Step) end
	end)
end

-- /cine debug emotevision: what it would do now, and why.
function ns.EmoteVisionDebug()
	local db = DB()
	nameLink.Report("emotevision: ")
	-- (Each row's answer now: the moments that say no.)
	local no = {}
	local function Ask(label, key)
		local ok, here = pcall(ns.RowOnNow, key, nil, true)
		if not ok then
			no[#no + 1] = label .. " (error)"
		elseif not here then
			no[#no + 1] = label
		end
	end
	Ask("ALL", ns.EMOTE_MASTER_KEY)
	for _, moment in ipairs(MOMENTS) do Ask(moment.id, RowKey(moment.id)) end
	ns.Print(("emotevision: page %s; Show in says no for %s; place %s; fighting %s; moving %s (still only %s); " ..
		"queued %d; card %s"):format(
		tostring(ns.Setting("emoteVision")), #no > 0 and table.concat(no, ", ") or "none", tostring(ns.GetPlaceType()),
		tostring(Fighting()), tostring(ns.playerMoving), tostring(db.emoteVisionStill), #queue,
		card and card:IsShown() and tostring(showing and showing.name) or "hidden"))
	ns.Print(("  repeats ignored %s (%s min); dead %s; res offer %s; summon offer %s; trade with %s; group levels %d"):format(
		tostring(db.emoteVisionRepeats), tostring(db.emoteVisionRepeatMins), tostring(dead),
		resFrom and resFrom.name or "none", summonFrom and summonFrom.name or "none",
		tradeWith and tradeWith.name or "none", (function() local n = 0 for _ in pairs(levels) do n = n + 1 end return n end)()))
	local moments = {}
	for _, each in ipairs(MOMENTS) do
		local list = EmotesFor(each.id, each.same and "WAVE" or nil)
		moments[#moments + 1] = each.id .. (db[each.on] and "" or " (off)") .. ": " .. table.concat(list, ",")
	end
	ns.Print("  " .. table.concat(moments, "; "))
	ns.Print(("  player menu: option %s; %s"):format(tostring(db.emoteVisionPlayerMenu), ns.EmotePlayerMenuDebug()))
	local known = 0
	for _ in pairs(ends) do known = known + 1 end
	ns.Print(("  aura events %d, last: %s; buffs' end times known %d"):format(auraSeen.events,
		auraSeen.last or "none", known))
	ns.Print("  last buff: " .. (lastBuff or "none yet") ..
		(" (refreshes tracked: %s; friendly player plates %s, held for the Nameplates tab's cards %s)"):format(
			C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID and "yes" or "no, old client",
			tostring(GetCVar("nameplateShowFriendlyPlayers")),
			tostring(ns.plates and ns.plates.friendWants and ns.plates.friendWants.plateCards)))
	if lastEcho then
		ns.Print(("  last button: %s %d s ago; test %s; words only %s; %s; own line caught: %s%s"):format(
			lastEcho.token, GetTime() - lastEcho.at, tostring(lastEcho.test), tostring(lastEcho.words),
			lastEcho.speech, tostring(lastEcho.caught or "no"),
			lastEcho.other and ("; other emote line: " .. lastEcho.other) or ""))
	else
		ns.Print("  last button: none clicked since /reload")
	end
	local target = Plain(UnitGUID("target"))
	if target then
		local ally = "no API"
		if C_RecentAllies and C_RecentAllies.IsRecentAllyByGUID then
			local okAlly, value = pcall(C_RecentAllies.IsRecentAllyByGUID, target)
			ally = okAlly and tostring(Plain(value)) or ("error: " .. tostring(value))
		end
		ns.Print(("  target %s: unit %s; guild %s; recent ally %s; known as %s; met %s"):format(
			tostring(Plain(UnitName("target"))), tostring(UnitFor(target)),
			(UnitIsInMyGuild and tostring(Plain(UnitIsInMyGuild("target"))) or "no API") ..
				", on the list " .. tostring(nameLink.InGuild("target", target)), ally,
			tostring((select(2, Known("target")))), met[target] and ("%d s ago"):format(GetTime() - met[target]) or "never"))
	end
end

-- /cine debug fakeemote [emote]: a player near you (your target, mouseover,
-- a nameplate's or your group's) "waves at you" (or the emote given), as if
-- the game said so in chat: their card, as a real one would come. Nothing is
-- played or said, and the once-an-hour wait for them is skipped.
local FAKE_LINES = {
	wave = "waves at you.", bow = "bows before you.", hug = "hugs you.", thank = "thanks you.",
	cheer = "cheers at you.", hello = "greets you warmly.", greet = "greets you warmly.", dance = "dances with you.",
	kiss = "blows you a kiss.", salute = "salutes you with respect.", smile = "smiles at you.",
	wink = "winks at you.", laugh = "laughs at you.", applaud = "applauds at you. Bravo!",
	flex = "flexes at you.", roar = "roars with bestial vigor at you.", love = "loves you.",
}
function ns.EmoteVisionFake(word)
	word = (word or "wave"):lower()
	local units = { "target", "mouseover" }
	for i = 1, 40 do units[#units + 1] = "nameplate" .. i end
	local group = IsInRaid() and "raid" or "party"
	for i = 1, IsInRaid() and 40 or 4 do units[#units + 1] = group .. i end
	local found
	for _, unit in ipairs(units) do
		if ns.Flag(UnitExists(unit)) and ns.Flag(UnitIsPlayer(unit)) and not ns.Flag(UnitIsUnit(unit, "player"))
			and ns.Flag(UnitIsVisible(unit)) then
			local name, realm = UnitName(unit)
			name, realm = Plain(name), Plain(realm)
			local guid = Plain(UnitGUID(unit))
			if type(name) == "string" and guid then
				found = { unit = unit, guid = guid, name = name,
					full = (type(realm) == "string" and realm ~= "") and (name .. "-" .. realm) or name }
				break
			end
		end
	end
	if not found then
		ns.Print("fakeemote: no player near you (target one, or stand where their nameplate shows)")
		return
	end
	local text = found.name .. " " .. (FAKE_LINES[word] or (word .. "s at you."))
	ns.Print(("fakeemote: %s (%s, %s): \"%s\"; Emote Vision %s, its emotes row %s, waiting: %s"):format(found.full,
		found.unit, found.guid, text, ns.Setting("emoteVision") and "on" or "off",
		DB().emoteVisionEmotes and "on" or "off",
		tostring(WhyWaiting({ kind = "Emote" }) or "no")))
	lastFrom["Emote:" .. found.guid] = nil
	Emoted(text, found.full, found.guid)
	C_Timer.After(1, function() nameLink.Report("fakeemote: ") end)
end

-- /cine debug fakebuff [e]: a player near you "buffs" you: their Buff card,
-- its buttons acting as if their plate had gone (no unit): the game's emote
-- at them by name, or with e your own /e line. A click plays it for real.
function ns.EmoteVisionFakeBuff(mode)
	local units = { "target", "mouseover" }
	for i = 1, 40 do units[#units + 1] = "nameplate" .. i end
	local found
	for _, unit in ipairs(units) do
		if ns.Flag(UnitExists(unit)) and ns.Flag(UnitIsPlayer(unit)) and not ns.Flag(UnitIsUnit(unit, "player")) then
			local first, last = UnitName(unit)
			first, last = Plain(first), Plain(last)
			local guid = Plain(UnitGUID(unit))
			if type(first) == "string" and guid then
				local full = first
				if type(last) == "string" and last ~= "" then full = first .. "-" .. last:gsub(" ", "") end
				found = { unit = unit, guid = guid, full = full }
				break
			end
		end
	end
	if not found then
		ns.Print("fakebuff: no player near you (target one, or stand where their nameplate shows)")
		return
	end
	ns.Print(("fakebuff: %s (%s), Emote Vision %s, Buff row %s, waiting: %s; click Thank on the card"):format(
		found.full, found.unit, ns.Setting("emoteVision") and "on" or "off", DB().emoteVisionBuffs and "on" or "off",
		tostring(WhyWaiting({ kind = "Buff" }) or "no")))
	lastFrom["Buff:" .. found.guid] = nil
	Fire({ kind = "Buff", name = nameLink.Shown(found.full) or "?", fullName = found.full, guid = found.guid,
		class = ClassOf(found.guid, found.unit), noUnit = true, ownLine = mode == "e",
		line = L["gave you %s"]:format("Fake Blessing") })
end

---------------------------------------------------------------------------
-- The pages (Visions, World): Vision (when it shows) and Style (how it
-- looks), two folder tabs.

local function Tabs(content, title, picked)
	local panel = ns.PageTabs(content, {
		{ L["Works Everywhere"], "Emote Vision", L["Turn it on, pick which moments show a card and the emotes on each, and where it sits."] },
		{ L["Nameplates Required"], "Emote Vision Nameplates", L["Cards that need the other player's nameplate. CineMode keeps it for them."] },
		{ L["Settings"], "Emote Vision Settings", L["Which cards to skip, how long they stay, and the player menu."] },
		{ L["Look"], "Emote Vision Style", L["Its style, words, frame, face and size."] },
	}, picked)
	title:ClearAllPoints()
	title:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 8, -14)
end

-- Its Test button (not a page control: it works with the page off too).
local function TestButton(parent)
	local test = ns.PanelButton(parent)
	test:SetSize(100, 22)
	test:SetText(L["Test"])
	test:SetScript("OnClick", function() ns.TestEmoteVision() end)
	return test
end
local TEST_TIP = "Shows a pretend card for each moment in turn (close the settings to see it). With someone " ..
	"targeted it's theirs, and its buttons really emote at them; with no one, they only say in chat what they'd do."

local function On() return ns.GetDB() and ns.GetDB().emoteVision end
local function Changed() ns.RefreshEmoteVision() end

-- The moments and their emotes, as the Sounds tabs' rules and sounds: a band
-- for each moment (its tick and name), its emotes under it (^ to move one up,
-- x to take it off), Add an emote under them (the picker below: search,
-- filters, every emote of the game's, and Same back for an emote at you).
local GRID_W, HEAD_H, ROW_H = 520, 24, 22
local function SmallButton(parent, text, width)
	local button = ns.PanelButton(parent)
	button:SetSize(width or 22, 20)
	button:SetText(text)
	return button
end

-- The emote picker (Add an emote): a window beside the button, a search box
-- (name or command), filter buttons (by what the emote does, the tags'
-- groups), and every emote of the game's in a scrolling list, its tags on
-- the right. A click adds it to the card, and the window stays open for more
-- (up to MAX_EMOTES); ones already on it are greyed.
local PICK_W, PICK_ROWS, PICK_ROW_H, PICK_TOP = 420, 14, 22, 112
local FILTERS = {
	{ "all", "All" }, { "common", "Common" }, { "body", "Full body" }, { "gesture", "Gesture" },
	{ "voice", "Voice" }, { "sound", "Sound" }, { "loops", "Loops or holds" }, { "chat", "Chat only" },
}
local FILTER_TIPS = {
	all = "Every emote.", common = "The ones most used to answer someone: thank, bow, wave, cheer...",
	body = "Your whole character changes pose: kneels, sits, lies down, bows, dances, cowers, flexes...",
	gesture = "Hands, arms and head while you stand: a wave, a point, a salute, a laugh...",
	voice = "Says something out loud (the game's voice emotes).", sound = "Makes a sound, not a voice line: a laugh, a roar, a whistle...",
	loops = "Keeps going (a dance) or holds a pose (kneeling, sitting) till you move.",
	chat = "Only a line in chat: nothing on your character.",
}
local function FilterPasses(filter, token)
	if token == SAME then return filter == "all" or filter == "common" end
	if filter == "common" then return EMOTE_NAMES[token] ~= nil end
	if filter == "body" then return EMOTE_BODY[token] == true end
	if filter == "gesture" then return EMOTE_MOVES[token] == true and not EMOTE_BODY[token] end
	if filter == "voice" then return GameEmotes().isVoice[token] == true end
	if filter == "sound" then return EMOTE_SOUND[token] == true and not GameEmotes().isVoice[token] end
	if filter == "loops" then return EMOTE_LOOPS[token] ~= nil end
	if filter == "chat" then
		return not (EMOTE_MOVES[token] or EMOTE_SOUND[token] or GameEmotes().isVoice[token])
	end
	return true
end

local picker
local function Picker()
	if picker then return picker end
	local f = CreateFrame("Frame", "CinematicEmotePicker", UIParent, "BackdropTemplate")
	picker = f
	f:SetSize(PICK_W, PICK_TOP + PICK_ROWS * PICK_ROW_H + 30)
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
	f:SetBackdropColor(0.05, 0.05, 0.06, 0.97)
	f:SetBackdropBorderColor(BORDER_GOLD[1], BORDER_GOLD[2], BORDER_GOLD[3], 1)
	f:Hide()
	f.filter, f.offset, f.items = "all", 0, {}

	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.title:SetPoint("TOPLEFT", 14, -12)
	f.title:SetPoint("RIGHT", -30, 0)
	f.title:SetJustifyH("LEFT")
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)

	-- Search: what's typed, in an emote's name or command.
	f.search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
	f.search:SetSize(220, 20)
	f.search:SetPoint("TOPLEFT", 20, -36)
	f.search:SetAutoFocus(false)
	f.hint = f.search:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	f.hint:SetPoint("LEFT", 2, 0)
	f.hint:SetText(L["Search"])
	f.search:SetScript("OnTextChanged", function(self)
		f.hint:SetShown(self:GetText() == "")
		f.offset = 0
		f.Refresh()
	end)
	f.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	f.count = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.count:SetPoint("LEFT", f.search, "RIGHT", 12, 0)

	-- The filters, four to a row.
	f.chips = {}
	for i, each in ipairs(FILTERS) do
		local chip = SmallButton(f, L[each[2]], (PICK_W - 40) / 4 - 4)
		chip:SetPoint("TOPLEFT", 16 + ((i - 1) % 4) * ((PICK_W - 40) / 4), -62 - math.floor((i - 1) / 4) * 23)
		chip.key = each[1]
		chip:SetScript("OnClick", function(self)
			f.filter, f.offset = self.key, 0
			f.Refresh()
		end)
		chip:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(L[each[2]], 1, 1, 1)
			GameTooltip:AddLine(L[FILTER_TIPS[each[1]]], nil, nil, nil, true)
			GameTooltip:Show()
		end)
		chip:SetScript("OnLeave", GameTooltip_Hide)
		f.chips[i] = chip
	end

	-- The list: PICK_ROWS rows, the mouse wheel or the bar beside them scrolls.
	f.rows = {}
	for i = 1, PICK_ROWS do
		local row = CreateFrame("Button", nil, f)
		row:SetSize(PICK_W - 44, PICK_ROW_H)
		row:SetPoint("TOPLEFT", 16, -PICK_TOP - (i - 1) * PICK_ROW_H)
		local light = row:CreateTexture(nil, "HIGHLIGHT")
		light:SetAllPoints()
		light:SetColorTexture(1, 0.82, 0, 0.12)
		row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		row.name:SetPoint("LEFT", 6, 0)
		row.name:SetJustifyH("LEFT")
		row.tags = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		-- (> at its right end plays it, as a right-click on the row does.)
		row.play = SmallButton(row, ">")
		row.play:SetSize(20, 18)
		row.play:SetPoint("RIGHT", -2, 0)
		row.play:SetScript("OnClick", function() TryEmote(row.token) end)
		row.play:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(L["Play it, to see it (at no one)."], 1, 1, 1, 1, true)
			GameTooltip:Show()
		end)
		row.play:SetScript("OnLeave", GameTooltip_Hide)
		row.tags:SetPoint("RIGHT", row.play, "LEFT", -6, 0)
		row.tags:SetJustifyH("RIGHT")
		row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		row:SetScript("OnClick", function(self, button)
			if button == "RightButton" then
				TryEmote(self.token)
			elseif self.token and f.play then
				f.play(self.token)
				f:Hide()
			elseif self.token and not self.taken and f.add then
				f.add(self.token)
				f.Refresh()
			end
		end)
		row:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(EmoteName(self.token), 1, 1, 1)
			local menu = f.moment and f.moment.menu
			GameTooltip:AddLine(f.play and L["Click: play it at them. Right-click: play it at no one."]
				or menu and self.taken and L["Already on the menu (or the menu is full). Right-click: play it."]
				or menu and L["Click: add it to the menu. Right-click: play it."]
				or self.taken and L["Already on this card (or the card is full). Right-click: play it."]
				or L["Click: add it to the card. Right-click: play it."], nil, nil, nil, true)
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", GameTooltip_Hide)
		f.rows[i] = row
	end
	f.bar = CreateFrame("Slider", nil, f)
	f.bar:SetOrientation("VERTICAL")
	f.bar:SetPoint("TOPRIGHT", -12, -PICK_TOP)
	f.bar:SetSize(14, PICK_ROWS * PICK_ROW_H)
	local track = f.bar:CreateTexture(nil, "BACKGROUND")
	track:SetAllPoints()
	track:SetColorTexture(1, 1, 1, 0.06)
	f.bar:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
	f.bar:SetValueStep(1)
	if f.bar.SetObeyStepOnDrag then f.bar:SetObeyStepOnDrag(true) end
	f.bar:SetScript("OnValueChanged", function(_, value)
		value = math.floor(value + 0.5)
		if value ~= f.offset then
			f.offset = value
			f.Draw()
		end
	end)
	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(_, delta)
		local most = math.max(0, #f.items - PICK_ROWS)
		f.offset = math.max(0, math.min(most, f.offset - delta * 3))
		f.bar:SetValue(f.offset)
		f.Draw()
	end)
	f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	f.empty:SetPoint("TOP", 0, -PICK_TOP - 20)
	f.empty:SetText(L["No emotes match."])

	-- The rows from offset on, each its name, command and tags; one on the card greyed.
	function f.Draw()
		local list = f.getList and f.getList() or {}
		local have = {}
		for _, token in ipairs(list) do have[token] = true end
		local full = #list >= MAX_EMOTES
		for i, row in ipairs(f.rows) do
			local token = f.items[f.offset + i]
			row:SetShown(token ~= nil)
			if token then
				row.token = token
				row.taken = have[token] or full
				local name = EmoteName(token)
				if token == SAME then
					name = name .. "  |cff808080" .. L["(the emote they did at you)"] .. "|r"
				else
					name = name .. "  |cff808080" .. Command(token) .. "|r"
				end
				row.name:SetText(name)
				row.tags:SetText(token ~= SAME and EmoteTags(token) or "")
				row.play:SetShown(token ~= SAME)
				row.name:SetAlpha(row.taken and 0.4 or 1)
				row.tags:SetAlpha(row.taken and 0.4 or 1)
			end
		end
		f.empty:SetShown(#f.items == 0)
		local menu = f.moment and f.moment.menu
		f.count:SetText(f.play and ""
			or menu and full and ("|cffff6060" .. L["%d of %d: the menu is full"]:format(#list, MAX_EMOTES) .. "|r")
			or menu and L["%d of %d on the menu"]:format(#list, MAX_EMOTES)
			or full and ("|cffff6060" .. L["%d of %d: the card is full"]:format(#list, MAX_EMOTES) .. "|r")
			or L["%d of %d on this card"]:format(#list, MAX_EMOTES))
	end

	-- The emotes the search and filter leave, sorted by command (Same back first).
	function f.Refresh()
		local find = f.search:GetText():lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("^/", "")
		local game, all, seen = GameEmotes(), {}, {}
		for _, group in ipairs({ game.text, game.voice }) do
			for _, token in ipairs(group) do
				if not seen[token] then
					seen[token] = true
					all[#all + 1] = token
				end
			end
		end
		for _, each in ipairs(EMOTES) do
			if not seen[each[1]] then
				seen[each[1]] = true
				all[#all + 1] = each[1]
			end
		end
		table.sort(all, function(a, b) return Command(a) < Command(b) end)
		if f.moment and f.moment.same then table.insert(all, 1, SAME) end
		wipe(f.items)
		for _, token in ipairs(all) do
			local text = (EmoteName(token) .. " " .. (token ~= SAME and Command(token) or "")):lower()
			if FilterPasses(f.filter, token) and (find == "" or text:find(find, 1, true)) then
				f.items[#f.items + 1] = token
			end
		end
		local most = math.max(0, #f.items - PICK_ROWS)
		f.offset = math.min(f.offset, most)
		f.bar:SetMinMaxValues(0, most)
		f.bar:SetShown(most > 0)
		f.bar:SetValue(f.offset)
		for _, chip in ipairs(f.chips) do
			local on = chip.key == f.filter
			if on then chip:LockHighlight() else chip:UnlockHighlight() end
			local text = chip:GetFontString()
			if text then
				if on then text:SetTextColor(1, 0.82, 0) else text:SetTextColor(1, 1, 1) end
			end
		end
		f.Draw()
	end

	if ns.CloseWithSettings then ns.CloseWithSettings(f) end
	return f
end

-- Opens the picker beside owner for moment: getList() gives its emotes now,
-- add(token) adds one.
function ns.OpenEmotePicker(owner, moment, getList, add)
	local f = Picker()
	f.moment, f.getList, f.add, f.play, f.offset = moment, getList, add, nil, 0
	f.title:SetText(L["Add an emote: %s"]:format(L[moment.name]))
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", owner, "TOPRIGHT", 12, 80)
	f:Show()
	f.Refresh()
end

-- The Emote section on a player's right-click menu: the ones picked on the
-- Settings tab, then More Emotes for the other common ones and All Emotes...
-- for the picker. Always added at
-- the menu's end: the game's own lines stay where it put them, as moving them
-- from here could taint them (Edit Mode, Report Player). Not for you, enemies
-- or anyone who isn't around to emote at (a friend list name far away).
-- Not for your group either: with it on a party member's menu, the game's
-- Set Role and Trade there failed ("Interface action failed because of an
-- AddOn") till a /reload (player report, 2026-11-16), so the party and raid
-- menus aren't hooked and group members are left out of the others.
do
	local TAGS = { "MENU_UNIT_PLAYER", "MENU_UNIT_FRIEND", "MENU_UNIT_TARGET" }
	local hooked, last = 0, "none yet"

	-- Who the menu's for: their unit, GUID and name. nil and why not, for no one to emote at.
	local function MenuPlayer(context)
		local name = Plain(context.name)
		local server = Plain(context.server)
		if type(name) == "string" and type(server) == "string" and server ~= "" and not name:find("-", 1, true) then
			name = name .. "-" .. server
		end
		local unit = Plain(context.unit) or UnitFor(nil, name)
		if not unit then return nil, "no unit" end
		-- (A locked plate's menu, friendly plates in dungeons: not ours to add
		-- to. Rows of ours there jumbled the whole menu, 2026-11-29.)
		local owner = context.ownerFrame
		if owner ~= nil and not ns.Reachable(owner) then return nil, "locked frame" end
		local guid = Plain(UnitGUID(unit))
		-- (By GUID: UnitIsPlayer can say false for players on Forever. In
		-- instances the GUID is secret, even out of fights: then a player is
		-- one UnitIsPlayer or UnitPlayerControlled says is, never another's
		-- pet. Else an escort NPC got the Emote rows, 2026-11-29.)
		-- (UnitPlayerControlled stands in only where UnitIsPlayer can say false
		-- for players, not on retail: there it let guardians and totems in,
		-- and your own pet everywhere. Release review 2026-11-29.)
		if guid then
			if not guid:find("^Player%-") then return nil, "not a player" end
		elseif not (ns.Flag(UnitIsPlayer(unit)) or (not ns.isRetail and ns.Flag(UnitPlayerControlled(unit))))
			or ns.Flag(_G.UnitIsOtherPlayersPet and _G.UnitIsOtherPlayersPet(unit))
			or ns.Flag(UnitIsUnit(unit, "pet")) then
			return nil, "not a player (GUID secret)"
		end
		if ns.Flag(UnitIsUnit(unit, "player")) then return nil, "you" end
		if ns.Flag(UnitCanAttack("player", unit)) then return nil, "enemy" end
		if ns.Flag(UnitInParty(unit)) or ns.Flag(UnitInRaid(unit)) then return nil, "in your group" end
		return { unit = unit, guid = guid, name = Plain(UnitName(unit)) or name }
	end

	-- (The unit again by GUID: the menu's "target" may be someone else by the
	-- picker's click. Out of sight the game would play it at everyone around.)
	local function PlayAt(who, token)
		local unit = who.unit
		if who.guid then unit = UnitFor(who.guid) end
		if not unit or not ns.Flag(UnitIsVisible(unit)) then
			ns.Print(L["Emote Vision: %s is too far away now."]:format(who.name or L["That player"]))
			return
		end
		ArmEcho(token)
		pcall(DoEmote, token, unit)
	end

	local function OpenAllEmotes(who)
		local f = Picker()
		f.moment, f.getList, f.add, f.offset = nil, nil, nil, 0
		f.play = function(token) PlayAt(who, token) end
		f.title:SetText(L["Emote at %s"]:format(who.name or L["That player"]))
		f:ClearAllPoints()
		f:SetPoint("CENTER", UIParent, "CENTER")
		f:Show()
		f.Refresh()
	end

	local function AddSection(tag, root, context)
		-- (Hooking runs this at once on the last menu built: no context then.)
		if not root or type(context) ~= "table" then return end
		if not (ns.Setting("emoteVision") and ns.EmoteOpt("emoteVisionPlayerMenu")) then return end
		local who, why = MenuPlayer(context)
		last = tag .. ": " .. (who and ("added for " .. tostring(who.unit)) or tostring(why))
		if not who then return end
		ns.MenuDivider(root)
		ns.MenuTitle(root, L["Emote"])
		local quick = {}
		for _, token in ipairs(ParseEmotes(ns.EmoteOpt("emoteVisionMenuEmotes"))) do
			quick[token] = true
			if HasEmote(token) then
				root:CreateButton(EmoteName(token), function() PlayAt(who, token) end)
			end
		end
		local more = root:CreateButton(L["More Emotes"])
		for _, each in ipairs(EMOTES) do
			local token = each[1]
			if not quick[token] and HasEmote(token) then
				more:CreateButton(EmoteName(token), function() PlayAt(who, token) end)
			end
		end
		more:CreateButton(L["All Emotes..."], function() OpenAllEmotes(who) end)
		local constants = _G.MenuConstants
		if more.SetGridMode and constants and constants.VerticalGridDirection then
			more:SetGridMode(constants.VerticalGridDirection, 2)
		else
			ns.ScrollMenu(more)
		end
	end

	-- The Settings tab's list of the emotes on the menu itself: each with > to
	-- try it, ^ to move it up and x to take it off (back under More Emotes),
	-- Add an emote under them.
	local PICKER = { name = "Player menu", menu = true }
	function ns.EmoteMenuList(kit, content, stack)
		local box = CreateFrame("Frame", nil, content)
		box:SetSize(GRID_W, 40)
		stack:Add(box, "label")
		local note = kit.Label(box, "GameFontHighlightSmall",
			L["On the menu itself, in this order. The rest stay under More Emotes."])
		note:SetPoint("TOPLEFT", 2, 0)
		local Rebuild
		local function List() return ParseEmotes(DB().emoteVisionMenuEmotes) end
		local function Save(list)
			ns.GetDB().emoteVisionMenuEmotes = table.concat(list, ",")
			Rebuild()
		end
		local rows = {}
		local function Row(n)
			if rows[n] then return rows[n] end
			local row = CreateFrame("Frame", nil, box)
			row:SetSize(GRID_W, ROW_H)
			row.name = kit.Label(row, "GameFontHighlightSmall", "")
			row.name:SetPoint("LEFT", 0, 0)
			row.name:SetWidth(300)
			row.name:SetJustifyH("LEFT")
			row.name:SetWordWrap(false)
			row.play = SmallButton(row, ">")
			row.play:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
			row.up = SmallButton(row, "^")
			row.up:SetPoint("LEFT", row.play, "RIGHT", 4, 0)
			row.remove = SmallButton(row, "x")
			row.remove:SetPoint("LEFT", row.up, "RIGHT", 4, 0)
			kit.Tooltip(row.play, L["Play it, to see it (at no one)."])
			kit.Tooltip(row.up, L["Move this emote up the menu."])
			kit.Tooltip(row.remove, L["Take it off the menu."])
			rows[n] = row
			return row
		end
		local add = SmallButton(box, L["Add an emote"], 120)
		kit.Tooltip(add, L["Adds an emote to the menu, up to six."])
		add:SetScript("OnClick", function(self)
			ns.OpenEmotePicker(self, PICKER, List, function(token)
				local list = List()
				for _, each in ipairs(list) do if each == token then return end end
				if #list >= MAX_EMOTES then return end
				list[#list + 1] = token
				Save(list)
			end)
		end)
		local defaults = SmallButton(box, L["Back to the defaults"], 160)
		kit.Tooltip(defaults, L["Puts the menu's emotes back to the defaults."])
		defaults:SetPoint("LEFT", add, "RIGHT", 8, 0)
		defaults:SetScript("OnClick", function()
			ns.GetDB().emoteVisionMenuEmotes = DEFAULTS.emoteVisionMenuEmotes
			Rebuild()
		end)

		function Rebuild()
			local open = (On() and DB().emoteVisionPlayerMenu) and true or false
			local list = List()
			for _, row in ipairs(rows) do row:Hide() end
			local y = 18
			for k, token in ipairs(list) do
				local row = Row(k)
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", box, "TOPLEFT", 2, -y)
				row:Show()
				y = y + ROW_H
				row.name:SetText(EmoteName(token) .. "  |cff808080" .. Command(token) .. "|r  " .. EmoteTags(token))
				row.name:SetAlpha(open and 1 or 0.5)
				row.play:SetScript("OnClick", function() TryEmote(token) end)
				row.up:SetEnabled(open and k > 1)
				row.remove:SetEnabled(open)
				row.up:SetScript("OnClick", function()
					local now = List()
					now[k], now[k - 1] = now[k - 1], now[k]
					Save(now)
				end)
				row.remove:SetScript("OnClick", function()
					local now = List()
					table.remove(now, k)
					Save(now)
				end)
			end
			add:ClearAllPoints()
			add:SetPoint("TOPLEFT", box, "TOPLEFT", 2, -y - 4)
			add:SetEnabled(open and #list < MAX_EMOTES)
			defaults:SetEnabled(open)
			box:SetHeight(y + 30)
			if kit.FitContentHeight then kit.FitContentHeight(content) end
		end

		-- (Rebuilt as the page shows and as settings change: a profile, the tick.)
		box.Refresh = function()
			if content:IsVisible() then Rebuild() end
		end
		box.pageSwitch = false
		kit.AddControl(box)
		Rebuild()
	end

	-- Whether this client has the game's menus to add to (no: no option either).
	function ns.EmotePlayerMenuAvailable() return hooked > 0 end
	-- (Who a unit menu's Emote rows would be for, and why not: /cine debug emotemenu.)
	function ns.EmoteMenuPlayer(context) return MenuPlayer(context) end
	function ns.EmotePlayerMenuDebug()
		return ("hooked %d of %d menus; last %s"):format(hooked, #TAGS, last)
	end

	if Menu and Menu.ModifyMenu then
		for _, tag in ipairs(TAGS) do
			local ok = pcall(Menu.ModifyMenu, tag, function(_, root, context)
				ns.Guard(AddSection, tag, root, context)
			end)
			if ok then hooked = hooked + 1 end
		end
	end
end
local function MomentsGrid(kit, content, stack, plates)
	-- (plates: the Nameplates tab's, the moments with plates = true; else the rest.)
	local function Here(moment) return (moment.plates or false) == (plates or false) end
	-- (Its page on: Emote Vision's switch, and the Nameplates tab's for its own.)
	local function Live() return On() and (not plates or ns.PageOn("emoteVisionPlates")) end
	local box = CreateFrame("Frame", nil, content)
	box:SetSize(GRID_W, 40)
	stack:Add(box, "label")

	local Rebuild
	local function List(moment) return ParseEmotes(DB()[moment.key]) end
	local function Save(moment, list)
		ns.GetDB()[moment.key] = table.concat(list, ",")
		Changed()
		Rebuild()
	end

	-- Add an emote: the picker window, for moment (token added at the end,
	-- none twice).
	local function AddMenu(owner, moment)
		ns.OpenEmotePicker(owner, moment, function() return List(moment) end, function(token)
			local list = List(moment)
			for _, each in ipairs(list) do if each == token then return end end
			if #list >= MAX_EMOTES then return end
			list[#list + 1] = token
			Save(moment, list)
		end)
	end

	-- Each moment's Show in row, a When line at the top of its open section, as
	-- a scene's or a card's drawer has it (a boss kill's too, 2026-12-16). Its
	-- lists kept for the page's Reset.
	local grid = ns.GRID_KIT
	local WHEN_OPTS = { anyFight = true, quiet = true, omit = { enemyShow = true, friendlyShow = true } }
	local WHEN_LAYOUT = { groups = { ns.GRID_COMBAT, ns.GRID_LOCATION }, edit = true }
	local WHEN_LABEL_W = 60
	local whens = {}
	for _, moment in ipairs(MOMENTS) do
		if Here(moment) then
			local key = RowKey(moment.id)
			kit.RecordKey(content, AlwaysKey(moment.id))
			for _, list in ipairs({ "combatShow", "calmShow", "quietShow", "camShow", "enemyShow", "friendlyShow",
				"bgShow", "worldShow", "cityShow", "groupShow", "instanceShow", "frameRules" }) do
				kit.RecordKey(content, list)
				grid.RecordRow(content, list, key)
			end
		end
	end
	local function When(moment)
		if not ns.GRID_MENUS then return nil end
		if whens[moment.id] then return whens[moment.id] end
		local key, alwaysKey = RowKey(moment.id), AlwaysKey(moment.id)
		local function Key() return key end
		local function SetAlways(value) ns.GetDB()[alwaysKey] = value end
		local parts = ns.ListRowParts(Key, ns.FRAME_COLUMNS, nil, SetAlways, WHEN_OPTS)
		local label = kit.Label(box, "GameFontNormalSmall", L["When"])
		local row = ns.GridRow(grid, box, WHEN_LABEL_W, WHEN_LAYOUT, {
			always = { isOn = function() return ns.GetDB()[alwaysKey] and true or false end, set = SetAlways,
				tip = L["Shows wherever you are, but never in a fight. A card that comes up in a fight waits for it to end."] },
			menus = parts.menus,
			rule = { key = Key, label = function() return L[moment.name] end, grid = parts.grid,
				words = parts.words, apply = parts.apply },
			enabled = function() return Live() and DB()[moment.on] and true or false end,
			changed = Changed,
		})
		whens[moment.id] = { label = label, row = row }
		return whens[moment.id]
	end

	-- The campfire moment's own settings, in its open section under When (once
	-- the Campfire button's, on the Quality of Life page). Built once.
	-- (Its keys the page's from the start, for its Reset: the frame's made
	-- only when first opened.)
	for _, key in ipairs({ "emoteVisionCampfireButton", "campfireReach", "campfireReachGrow", "campfireNames" }) do
		kit.RecordKey(content, key)
	end
	local fire
	local function FireSettings()
		if fire then return fire end
		fire = CreateFrame("Frame", nil, box)
		fire.recordAs = content
		fire:SetSize(GRID_W - 26, 142)
		local function Live() return On() and DB()[MOMENT.Campfire.on] and true or false end
		local button = kit.Check(fire, "emoteVisionCampfireButton", L["Fire button at the cursor"],
			L["A fire icon under the cursor too: click it to do one of this card's emotes."])
		button:SetPoint("TOPLEFT", fire, "TOPLEFT", 0, 0)
		kit.GreyUnless(button, Live)
		local reach = kit.Slider(fire, "campfireReach", L["Cursor reach from the middle"], 5, 50, 1, "%d%%", 100)
		reach:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 4, -20)
		kit.Tooltip(reach, L["How close to the middle of the screen the cursor must be on a campfire."])
		kit.GreyUnless(reach, Live)
		local grow = kit.Check(fire, "campfireReachGrow", L["Reach widens the longer you hover"],
			L["The longer you hover a campfire, the further from the middle it may be."])
		grow:SetPoint("TOPLEFT", reach, "BOTTOMLEFT", -4, -8)
		kit.GreyUnless(grow, Live)
		local label = kit.Label(fire, "GameFontHighlightSmall", L["Campfire names:"])
		label:SetPoint("TOPLEFT", grow, "BOTTOMLEFT", 4, -6)
		local names = kit.ListBox(fire, "campfireNames", 300,
			L["Words in a name that mark it as a campfire, separated by commas."])
		names:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 2, -4)
		kit.GreyUnless(names, Live)
		return fire
	end

	-- The Camp Benefits moment's own setting, in its open section under When.
	kit.RecordKey(content, "emoteVisionCampTimer")
	local camp
	local function CampSettings()
		if camp then return camp end
		camp = CreateFrame("Frame", nil, box)
		camp.recordAs = content
		camp:SetSize(GRID_W - 26, 30)
		local function Live() return On() and DB()[MOMENT.CampBenefits.on] and true or false end
		local timer = kit.Check(camp, "emoteVisionCampTimer", L["Show a timer while you rest"],
			L["A bar in the top bar fills up over the minute Camp Benefits takes."])
		timer:SetPoint("TOPLEFT", camp, "TOPLEFT", 0, 0)
		kit.GreyUnless(timer, Live)
		return camp
	end

	local heads, rows, groupTitles = {}, {}, {}
	-- (Each moment closed to start, its emotes summed up on its band; open:
	-- its rows and Add an emote under it. Kept while the settings stay open.)
	local opened = {}
	local function Head(i)
		if heads[i] then return heads[i] end
		local head = CreateFrame("Frame", nil, box)
		head:SetSize(GRID_W, HEAD_H)
		local band = head:CreateTexture(nil, "BACKGROUND")
		band:SetAllPoints()
		band:SetColorTexture(1, 1, 1, 0.05)
		head.toggle = SmallButton(head, "+")
		head.toggle:SetPoint("LEFT", 2, 0)
		kit.Tooltip(head.toggle, L["Open or close this moment's emotes."])
		head.check = CreateFrame("CheckButton", nil, head, "UICheckButtonTemplate")
		if ns.SkinCheck then ns.SkinCheck(head.check) end
		head.check:SetSize(24, 24)
		head.check:SetPoint("LEFT", head.toggle, "RIGHT", 2, 0)
		head.name = kit.Label(head, "GameFontNormal", "")
		head.name:SetPoint("LEFT", head.check, "RIGHT", 2, 0)
		head.count = kit.Label(head, "GameFontDisableSmall", "")
		head.count:SetPoint("RIGHT", -8, 0)
		-- (Its Test: this moment's pretend card. Works with the page off too.)
		head.test = SmallButton(head, L["Test"], 44)
		head.test:SetPoint("RIGHT", head.count, "LEFT", -8, 0)
		kit.Tooltip(head.test, L["Shows this moment's card; with someone targeted, its buttons emote at them."])
		head.summary = kit.Label(head, "GameFontDisableSmall", "")
		head.summary:SetPoint("LEFT", head.name, "RIGHT", 10, 0)
		head.summary:SetPoint("RIGHT", head.test, "LEFT", -8, 0)
		head.summary:SetJustifyH("LEFT")
		head.summary:SetWordWrap(false)
		-- (A click on the band itself opens or closes it too.)
		head:EnableMouse(true)
		head:SetScript("OnMouseUp", function(self) if self.toggle:IsEnabled() then self.toggle:Click() end end)
		head.add = SmallButton(box, L["Add an emote"], 120)
		kit.Tooltip(head.add, L["Adds an emote button to this card, up to six."])
		heads[i] = head
		return head
	end
	local function Row(n)
		if rows[n] then return rows[n] end
		local row = CreateFrame("Frame", nil, box)
		row:SetSize(GRID_W - 26, ROW_H)
		row.name = kit.Label(row, "GameFontHighlightSmall", "")
		row.name:SetPoint("LEFT", 0, 0)
		row.name:SetWidth(300)
		row.name:SetJustifyH("LEFT")
		row.name:SetWordWrap(false)
		row.play = SmallButton(row, ">")
		row.play:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
		row.up = SmallButton(row, "^")
		row.up:SetPoint("LEFT", row.play, "RIGHT", 4, 0)
		row.remove = SmallButton(row, "x")
		row.remove:SetPoint("LEFT", row.up, "RIGHT", 4, 0)
		kit.Tooltip(row.play, L["Play it, to see it (at no one)."])
		kit.Tooltip(row.up, L["Move this emote up: its button comes first."])
		kit.Tooltip(row.remove, L["Take it off this card."])
		rows[n] = row
		return row
	end

	local defaults = SmallButton(box, L["Back to the defaults"], 160)
	kit.Tooltip(defaults, L["Puts every moment's emotes back to the defaults."])
	defaults:SetScript("OnClick", function()
		local db = ns.GetDB()
		for _, moment in ipairs(MOMENTS) do
			if Here(moment) then db[moment.key] = DEFAULTS[moment.key] end
		end
		Changed()
		Rebuild()
	end)

	function Rebuild()
		local db = DB()
		local pageOn = Live() and true or false
		for _, head in ipairs(heads) do head:Hide() head.add:Hide() end
		for _, row in ipairs(rows) do row:Hide() end
		for _, title in ipairs(groupTitles) do title:Hide() end
		for _, when in pairs(whens) do when.label:Hide() when.row:Hide() end
		if fire then fire:Hide() end
		if camp then camp:Hide() end
		-- (Camp Benefits' only where the game has it.)
		local listed = {}
		for _, moment in ipairs(MOMENTS) do
			if Here(moment) and not (moment.camp and not ns.HasCampBenefits()) then listed[#listed + 1] = moment end
		end
		local y, n, lastGroup, g = 0, 0, nil, 0
		for i, moment in ipairs(listed) do
			-- (A header over each group's moments.)
			if moment.group ~= lastGroup then
				lastGroup, g = moment.group, g + 1
				if g > 1 then y = y + 10 end
				local title = groupTitles[g] or kit.Label(box, "GameFontNormal", "")
				groupTitles[g] = title
				title:SetFontObject(pageOn and "GameFontNormal" or "GameFontDisable")
				title:SetText(L[moment.group])
				title:ClearAllPoints()
				title:SetPoint("TOPLEFT", box, "TOPLEFT", 2, -y)
				title:Show()
				y = y + 20
			end
			local head = Head(i)
			head.momentId = moment.id -- (the page's preview: its card for the band pointed at)
			if heads.OnBand then heads.OnBand(head) end -- (a band new since the page was made: watched too)
			head:ClearAllPoints()
			head:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -y)
			head:Show()
			y = y + HEAD_H + 2
			local momentOn = db[moment.on] and true or false
			-- (Its font before its text: the other way, Russian letters show as boxes.)
			head.name:SetFontObject(pageOn and momentOn and "GameFontNormal" or "GameFontDisable")
			head.name:SetText(L[moment.name])
			head.check:SetChecked(momentOn)
			head.check:SetEnabled(pageOn)
			head.check:SetScript("OnClick", function(self)
				ns.GetDB()[moment.on] = self:GetChecked() and true or false
				Changed()
				Rebuild()
			end)
			kit.Tooltip(head.check, L[moment.tip])
			local list = List(moment)
			head.count:SetText(("%d/%d"):format(#list, MAX_EMOTES))
			head.test:SetScript("OnClick", function() ns.TestEmoteVision(moment.id) end)
			local open = pageOn and momentOn
			local expanded = opened[moment.id] and true or false
			head.toggle:SetText(expanded and "-" or "+")
			head.toggle:SetScript("OnClick", function()
				opened[moment.id] = not opened[moment.id]
				Rebuild()
			end)
			local names = {}
			for _, token in ipairs(list) do names[#names + 1] = EmoteName(token) end
			head.summary:SetText(not expanded and table.concat(names, ", ") or "")
			-- (Open: its When line first, then its emotes.)
			local when = expanded and When(moment)
			if when then
				when.row:ClearAllPoints()
				when.row:SetPoint("TOPLEFT", box, "TOPLEFT", 26 + WHEN_LABEL_W, -y - 2)
				when.label:ClearAllPoints()
				when.label:SetPoint("LEFT", when.row, "LEFT", -WHEN_LABEL_W, 0)
				when.label:SetFontObject(open and "GameFontNormalSmall" or "GameFontDisableSmall")
				when.label:SetText(L["When"])
				when.label:Show()
				when.row:Show()
				when.row:Refresh()
				y = y + 28
			end
			-- (The campfire's: its reach and names, then its emotes.)
			if expanded and moment.campfire then
				local settings = FireSettings()
				settings:ClearAllPoints()
				settings:SetPoint("TOPLEFT", box, "TOPLEFT", 26, -y)
				settings:Show()
				y = y + settings:GetHeight()
			end
			-- (Camp Benefits': its timer tick.)
			if expanded and moment.id == "CampBenefits" then
				local settings = CampSettings()
				settings:ClearAllPoints()
				settings:SetPoint("TOPLEFT", box, "TOPLEFT", 26, -y)
				settings:Show()
				y = y + settings:GetHeight()
			end
			for k, token in ipairs(expanded and list or {}) do
				n = n + 1
				local row = Row(n)
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", box, "TOPLEFT", 26, -y)
				row:Show()
				y = y + ROW_H
				local text = EmoteName(token)
				if token ~= SAME then text = text .. "  |cff808080" .. Command(token) .. "|r  " .. EmoteTags(token) end
				if token == SAME then
					text = text .. "  |cff808080" .. L["(the emote they did at you)"] .. "|r"
				end
				row.name:SetText(text)
				row.name:SetAlpha(open and 1 or 0.5)
				row.play:SetShown(token ~= SAME)
				row.play:SetScript("OnClick", function() TryEmote(token) end)
				row.up:SetEnabled(open and k > 1)
				row.remove:SetEnabled(open)
				row.up:SetScript("OnClick", function()
					local now = List(moment)
					now[k], now[k - 1] = now[k - 1], now[k]
					Save(moment, now)
				end)
				row.remove:SetScript("OnClick", function()
					local now = List(moment)
					table.remove(now, k)
					Save(moment, now)
				end)
			end
			if not expanded then
				y = y + 2
			elseif #list == 0 then
				n = n + 1
				local row = Row(n)
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", box, "TOPLEFT", 26, -y)
				row:Show()
				row.name:SetText("|cff808080" .. L["No emotes: no card"] .. "|r")
				row.play:Hide()
				row.up:Hide()
				row.remove:Hide()
				y = y + ROW_H
			else
				for k = n - #list + 1, n do rows[k].up:Show() rows[k].remove:Show() end
			end
			if expanded then
				head.add:ClearAllPoints()
				head.add:SetPoint("TOPLEFT", box, "TOPLEFT", 26, -y)
				head.add:Show()
				head.add:SetEnabled(open and #list < MAX_EMOTES)
				head.add:SetScript("OnClick", function(self) AddMenu(self, moment) end)
				y = y + 28
			end
		end
		defaults:ClearAllPoints()
		defaults:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -y - 4)
		defaults:SetEnabled(pageOn)
		box:SetHeight(y + 30)
		if kit.FitContentHeight then kit.FitContentHeight(content) end
	end

	-- (Rebuilt as the page shows and as settings change: a profile, Reset.)
	box.Refresh = function()
		if content:IsVisible() then Rebuild() end
	end
	box.pageSwitch = false
	kit.AddControl(box)
	Rebuild()
	return heads -- (each moment's band, its momentId: the page's preview watches them)
end

local LookTiles -- (below, with its pictures)

-- The Vision page's preview (HealVisionFrames.lua's ns.MakeVisionPreview; the
-- user, 2026-12-11: a live "what it does" preview on each Vision's main tab):
-- a card of its own, made by Create(parent) from the real card's parts and
-- laid out by the same ns.EmoteVisionLay (the real card put back after each
-- call), for a moment's sample (as Test makes it, no one targeted), its
-- buttons its emote list as saved (EmotesFor: the order, the count, none the
-- client lacks). Nothing pointed at: the moments of this tab that are on and
-- have emotes in turn, each fading in, its bar running down over How long it
-- stays (emoteVisionHold, paused with the mouse on it) and fading out, as the
-- real card does. A moment's band pointed at: its card held, greyed if it's off.
-- Cost: a tick (10 a second while the page shows) sets the card's alpha and
-- bar; it's laid out again only as its moment, emote list, style or face
-- changes (EmotesFor's list kept per saved list). Nothing made per tick.
function ns.MakeEmoteVisionPreview(parent)
	if not ns.MakeVisionPreview then return nil end
	local AREA_W, AREA_H = 316, 190
	local p, holder, own, edges, first
	local samples, lists = {}, {} -- (each moment's sample card; its emotes, by its saved list)
	local at, age, leaving, held = 0, 0, nil, nil -- (the cycle: which, how old, fading out; the moment shown)
	local laid = {} -- (what the card was last laid out for)
	-- (ns.HasCampBenefits asks the game each call while you don't have it:
	-- asked once a read, twice a second, not each tick.)
	local camp = ns.HasCampBenefits and ns.HasCampBenefits()
	local function Here(moment)
		return not moment.plates and not (moment.camp and not camp)
	end
	for _, moment in ipairs(MOMENTS) do
		if not first and Here(moment) then first = moment end
	end
	local function Sample(moment)
		local made = samples[moment.id]
		if made then return made end
		local sample = moment.sample
		local line = L[sample.line]
		if sample.spell then line = line:format(L[sample.spell]) elseif sample.level then line = line:format(sample.level) end
		made = { kind = moment.id, name = L[sample.name], class = sample.class, icon = sample.icon, test = true,
			line = line, same = sample.same, group = sample.group, atSelf = sample.atSelf }
		samples[moment.id] = made
		return made
	end
	-- (Its buttons' emotes: EmotesFor's, kept till its saved list changes.)
	local function Emotes(moment)
		local saved = DB()[moment.key]
		local kept = lists[moment.id]
		if not kept or kept.saved ~= saved then
			kept = { saved = saved, list = EmotesFor(moment.id, moment.sample.same) }
			lists[moment.id] = kept
		end
		return kept.list
	end
	local function Shows(moment)
		return DB()[moment.on] and #Emotes(moment) > 0
	end
	-- The next moment on from the one after i (0: none on).
	local function NextOn(i)
		for step = 1, #MOMENTS do
			local j = (i + step - 1) % #MOMENTS + 1
			local moment = MOMENTS[j]
			if Here(moment) and Shows(moment) then return j end
		end
		return 0
	end
	-- The card laid out for moment (again only when something of it changed).
	local function Lay(moment)
		local emotes = Emotes(moment)
		local style, face, on = ns.EmoteOpt("emoteVisionLook"), ns.EmoteOpt("emoteVisionPortrait"), DB()[moment.on]
		if laid.id == moment.id and laid.emotes == emotes and laid.style == style and laid.face == face and laid.on == on
			and not laid.again then
			return
		end
		laid.id, laid.emotes, laid.style, laid.face, laid.on, laid.again = moment.id, emotes, style, face, on, nil
		local real = card
		card = own
		local ok, err, buttons = pcall(ns.EmoteVisionLay, Sample(moment), emotes)
		card = real
		laid.buttons = ok and buttons or nil
		if not ok then geterrorhandler()(err) end
		-- (Fitted to its room: a wheel or a long list is taller.)
		local w, h = own:GetSize()
		own:SetScale(math.min(1, AREA_W / math.max(w, 1), AREA_H / math.max(h, 1)))
		-- (Its spot set again each layout: run q682c logged the card shown, sized
		-- 300x102, with no rect, so nowhere on screen. Only when it's laid out.)
		own:ClearAllPoints()
		own:SetPoint("CENTER", holder, "CENTER")
	end

	local function Step(_, dt)
		if held then return end
		if leaving then
			leaving = leaving + dt
			if leaving >= FADE_OUT then
				leaving, age = nil, 0
				at = NextOn(at)
			end
			return
		end
		if not ns.Flag(own:IsMouseOver()) then age = age + dt end -- (the mouse on it: its time stands still)
		if age >= (tonumber(ns.EmoteOpt("emoteVisionHold")) or 10) then leaving = 0 end
	end

	local function Paint(self)
		local moment = self.hover and MOMENT[self.hover]
		held = moment
		if not moment then
			if at == 0 or not (MOMENTS[at] and Here(MOMENTS[at]) and Shows(MOMENTS[at])) then
				local was = at
				at = NextOn(at)
				if at ~= was then age, leaving = 0, nil end
			end
			moment = MOMENTS[at] or first
		end
		Lay(moment)
		-- (No rect on the card: its spot set again and counted, for the test.
		-- Runs q682c and qcab2 logged it shown with no rect; GetLeft is a read.)
		if not own:GetLeft() then
			self.emoteGuard = (self.emoteGuard or 0) + 1
			holder:ClearAllPoints()
			holder:SetPoint("TOPLEFT", self, "TOPLEFT", 10, -10)
			own:ClearAllPoints()
			own:SetPoint("CENTER", holder, "CENTER")
		end
		own:Show()
		local hold = tonumber(ns.EmoteOpt("emoteVisionHold")) or 10
		local alpha, left = 1, 1
		if not held then
			if at == 0 then
				alpha = 0.35 -- (none on: the first, greyed)
			elseif leaving then
				alpha = self.paused and 1 or 1 - leaving / FADE_OUT
				left = 0
			else
				-- (Paused: shown whole. Its time stands still, so a card paused
				-- as it came in stayed unseen: run qb077's shot, at 0 s.)
				alpha = self.paused and 1 or math.min(1, age / FADE_IN)
				left = 1 - math.min(1, age / hold)
			end
		elseif not Shows(moment) then
			alpha = 0.35 -- (off, or no emotes: no card)
		end
		own:SetAlpha(alpha)
		ns.EmoteDrain(own, left)
		ns.VisionPreviewLight(edges, held ~= nil)
		self.shownId, self.shownOff = moment.id, not Shows(moment)
	end
	-- (Twice a second, as the settings are read: how many moments have a card.)
	local function OnRead(self)
		-- (Asked every 10th read (5 s), and as the page shows: each ask makes a
		-- closure in Campfire.lua while you don't have it.)
		laid.reads = (laid.reads or 0) % 10 + 1
		if laid.reads == 1 then camp = ns.HasCampBenefits and ns.HasCampBenefits() end
		local count = 0
		for _, each in ipairs(MOMENTS) do
			if Here(each) and Shows(each) then count = count + 1 end
		end
		self.onCount = count
		if self.statusCount ~= count then
			self.statusCount = count
			self:SetStatus(L["Moments with a card: %d"]:format(count))
		end
	end

	local function Explain(self, hover)
		local moment = hover and MOMENT[hover]
		if moment then
			local name = L[moment.name]
			if not DB()[moment.on] then return L["%s is off: no card (shown grayed)."]:format(name) end
			local n = #Emotes(moment)
			if n == 0 then return L["%s has no emotes, so no card (shown grayed)."]:format(name) end
			return L["%s: its card, with your %d emotes as buttons, in your order. One click answers."]:format(name, n)
		end
		return L["When someone does something for you or at you, a card lets you answer with one click. It stays %d seconds while its bar runs down. Point at a moment to see its card."]
			:format(tonumber(ns.EmoteOpt("emoteVisionHold")) or 10)
	end

	p = ns.MakeVisionPreview(parent, function(key) return DB()[key] end, {
		width = 560, height = 230, textLeft = AREA_W + 30, keys = {}, Step = Step, Paint = Paint, Explain = Explain,
		OnRead = OnRead,
		buttons = { { L["Next card"], L["Shows the next moment's card."], function()
			leaving, age = nil, 0
			at = NextOn(at)
		end } },
	})
	holder = CreateFrame("Frame", nil, p.stage)
	holder:SetSize(AREA_W, AREA_H)
	holder:SetPoint("TOPLEFT", p, "TOPLEFT", 10, -10)
	edges = ns.VisionPreviewOutline(holder)
	local real = card
	local ok, made = pcall(Create, holder)
	card = real
	if not ok then
		geterrorhandler()(made)
		return nil
	end
	own = made
	own:SetPoint("CENTER", holder, "CENTER")
	-- (The preview's card stays put: no dragging it off the page.)
	own:SetMovable(false)
	own:RegisterForDrag()
	if own.cover then own.cover:RegisterForDrag() end
	-- (Shown again: laid out afresh, the Look tab's changes in.)
	p:HookScript("OnShow", function() laid.again, laid.reads = true, 0 end)

	-- (The test's: Dev/HealAurasTest.lua's EMOTE section.)
	function p:Card() return own, laid.buttons end
	function p:Lit() return edges.on == true end
	function p:Holder() return holder end
	function p:Advance()
		leaving, age = nil, 0
		at = NextOn(at)
		return MOMENTS[at] and MOMENTS[at].id
	end
	return p
end

-- Vision: turning it on, where (Show in), and the moments and their emotes.
function ns.CreateEmoteVisionPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Emote Vision"])
	Tabs(content, title, 1)
	local intro = kit.PageIntro(content, title,
		L["When someone emotes at you, a small card lets you answer with one click."])
	local switch = kit.PageSwitch(content, "emoteVision", L["Enable Page"],
		L["Turns all Emote Vision cards on or off."], intro, Changed)
	-- (Everything below is made the first time the page is needed, not at
	-- login: Options.lua's lazyPages, 2026-12-03. Not indented a step more.)
	local function MakeBody()
	local stack = kit.Stack(switch, "check")
	-- Where: the one Show in row over every moment (the default one, as Damage
	-- Vision's): "not bg" to start with for new installs. Each moment's own
	-- When line is in its section below, and has to say yes too.
	local header = stack:Header(content, L["Show in"])
	local lastRow = ns.ShowTable(content, header, {
		opts = { anyFight = true }, underHeader = true,
		{ key = ns.EMOTE_MASTER_KEY, label = L["Emote Vision"], alwaysKey = ns.EMOTE_MASTER_ALWAYS,
			alwaysOn = function() return ns.GetDB()[ns.EMOTE_MASTER_ALWAYS] end,
			setAlways = function(value) ns.GetDB()[ns.EMOTE_MASTER_ALWAYS] = value Changed() end,
			alwaysTip = L["Shows wherever you are, but never in a fight. A card that comes up in a fight waits for it to end."],
			apply = Changed },
	}, L["Emote Vision"])
	stack:Continue(lastRow, "label")
	-- The preview (ns.MakeEmoteVisionPreview, above): under the switch, the
	-- moments under it; a moment's band pointed at shows its card.
	local preview = ns.MakeEmoteVisionPreview(content)
	if preview then
		stack:Add(preview, "label")
		ns.AttachVisionPreview(preview, L["Emote Vision"])
	end

	-- (Where each moment shows: its When line, in its section below.)
	-- (Each moment's own Test is on its band.)
	stack:Header(content, L["Moments"])
	stack:Help(content, L["Pick the moments that show a card and the emotes on it."])
	local heads = MomentsGrid(kit, content, stack)
	if preview then
		-- (Each band watched once, as it's first laid out: Camp Benefits' comes
		-- later, once the game has it (checkup 2026-12-11, card
		-- Tools/audits/2026-12-11-vision-preview-gate.md). A band keeps its moment:
		-- Camp Benefits is the last listed, so the ones before never shift.)
		local watched = {}
		function heads.OnBand(head)
			if watched[head] then return end
			watched[head] = true
			preview:Watch(head, head.momentId)
		end
		for _, head in ipairs(heads) do heads.OnBand(head) end
		-- (/cine debug vispreview: Dev/HealAurasTest.lua's EMOTE section.)
		ns.RegisterVisionPreview("emote", { preview = preview, page = "Emote Vision" })
	end

	-- Where it sits: its X and Y (yours, once typed or dragged), Move to drag
	-- it, Reset to put it back above speech from behind you. (Here, not on
	-- Look: only this page's switch gates it, on whenever a card can show, so
	-- a drag always sticks.)
	stack:Header(content, L["Position"])
	local b = ns.VisionRows(kit, content, stack, Changed)
	local XY_TIP = L["How far right and up the card sits."]
	local row, name = b.Row(L["Emote Vision:"])
	local line = kit.BoxLine(content) -- (the page's: its Reset puts them back)
	line:SetPoint("LEFT", name, "RIGHT", 4, 0)
	kit.RecordKey(content, "emoteVisionSpot")
	local function Own()
		ns.GetDB().emoteVisionSpot = "own"
		Changed()
	end
	line:Box("X", "emoteVisionX", -2000, 2000, 1, "%d", 1, XY_TIP, Own, 52)
	local yBox = line:Box("Y", "emoteVisionY", 0, 1600, 1, "%d", 1, XY_TIP, Own, 52)
	local move = b.Button(row, L["Move"], 90, L["Lets you drag the card; click Done when finished."], function()
		ns.MoveEmoteVision()
	end)
	move:SetPoint("LEFT", yBox, "RIGHT", 16, 0)
	ns.SetOnUpdate(move, function(self) self:SetText(ns.EmoteVisionMoving() and L["Done"] or L["Move"]) end)
	local reset = b.Button(row, L["Reset"], 90, L["Puts the card back in its starting spot."], function()
		local db = ns.GetDB()
		db.emoteVisionX, db.emoteVisionY = DEFAULTS.emoteVisionX, DEFAULTS.emoteVisionY
		db.emoteVisionSpot = DEFAULTS.emoteVisionSpot
		Changed()
		kit.Refresh()
	end)
	reset:SetPoint("LEFT", move, "RIGHT", 8, 0)

	canvas:SetScript("OnShow", kit.PageShown(kit.Refresh, content))
	end
	ns.LazyPageBody(canvas, "Emote Vision", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Emote Vision")
end

-- Nameplates: the cards that need the other player's plate (plates = true).
-- No Always on its row in the hub: CineMode keeps friendly players' plates
-- for them; outside it they come only while your own plates show.
function ns.CreateEmoteVisionPlatesPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Emote Vision"])
	Tabs(content, title, 2)
	local intro = kit.PageIntro(content, title,
		L["These cards need the other player's nameplate. CineMode keeps friendly players' nameplates for them, hidden; outside it they show only while your friendly nameplates are on."])
	local switch = kit.PageSwitch(content, "emoteVisionPlates", L["Enable Page"],
		L["Turns these cards on or off."], intro, Changed)
	-- (Made the first time the page is needed, not at login: Options.lua's lazyPages, 2026-12-03.)
	ns.LazyPageBody(canvas, "Emote Vision Nameplates", function()
		local stack = kit.Stack(switch, "check")
		stack:Header(content, L["Moments"])
		MomentsGrid(kit, content, stack, true)

		canvas:SetScript("OnShow", kit.PageShown(kit.Refresh, content))
	end)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Emote Vision Nameplates")
end

-- Settings: when the cards show, and for how long.
function ns.CreateEmoteVisionSettingsPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Emote Vision"])
	Tabs(content, title, 3)
	local intro = kit.PageIntro(content, title,
		L["When the cards show and for how long."])
	-- (Off: every setting here as it starts: Opt.)
	local switch = kit.PageSwitch(content, "emoteSettings", L["Enable Page"],
		L["When on, the cards show as this page says. When off, they act as if every setting here were at " ..
			"its default, and this page keeps your settings for when you turn it back on."], intro, Changed)
	-- (Everything below is made the first time the page is needed, not at
	-- login: Options.lua's lazyPages, 2026-12-03. Not indented a step more.)
	local function MakeBody()
	local stack = kit.Stack(switch, "check")
	local b = ns.VisionRows(kit, content, stack, Changed)

	stack:Header(content, L["When"])
	b.Toggles(L["Only:"], {
		{ "emoteVisionStill", L["Only while you stand still"], L["While you're moving the card waits, and " ..
			"shows once you stop (if that's within 20 seconds)."] },
	}, On)
	b.Toggles(L["Repeats:"], {
		{ "emoteVisionRepeats", L["Ignore repeats from the same person"], L["Ignores the same person doing the same thing again for a few minutes."] },
	}, On)
	b.Toggles(L["Buffs:"], {
		{ "emoteVisionGroupBuffs", L["Ignore buffs from your group"], L["Only buffs from strangers bring up a card, not buffs from your party or raid."] },
	}, On)
	b.Number(L["Ignored for:"], "emoteVisionRepeatMins", 1, 60, 1, 1, L["min"], L["How long a repeat is ignored for."],
		function(db) return db.emoteVision and db.emoteVisionRepeats end)
	b.Number(L["Stays for:"], "emoteVisionHold", 3, 20, 1, 1, L["sec"],
		L["How long a card stays; hovering holds it."], On)
	-- (Gamepad: the button that lets the face buttons answer a card.)
	local grabList = {}
	for _, choice in ipairs(nameLink.pad.GRABS) do
		grabList[#grabList + 1] = { value = choice.value, text = L[choice.text] }
	end
	local grab = kit.Dropdown(content, "emoteVisionPadGrab", grabList, 200, Changed)
	if grab then
		local grabName = stack:Add(kit.Label(content, "GameFontHighlight", L["Gamepad answer button:"]), "label")
		-- (As tall as its dropdown, so the dropdown keeps clear of the row above.)
		grabName:SetHeight(30)
		grabName:SetJustifyV("MIDDLE")
		grab:SetPoint("LEFT", grabName, "RIGHT", 10, 0)
		kit.GreyUnless(grab, On)
		kit.Tooltip(grab, L["In gamepad mode, press this to answer a card with the face buttons."])
	end
	if ns.EmotePlayerMenuAvailable() then
		stack:Header(content, L["Player menu"])
		b.Toggles(L["Menu:"], {
			{ "emoteVisionPlayerMenu", L["Emotes on the right-click menu"], L["Adds an Emote section to the right-click menu on friendly players."] },
		}, On)
		ns.EmoteMenuList(kit, content, stack)
	end

	canvas:SetScript("OnShow", kit.PageShown(kit.Refresh, content))
	end
	ns.LazyPageBody(canvas, "Emote Vision Settings", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Emote Vision Settings")
end

-- The six styles as picture tiles (as Damage Vision's types): a little card
-- in each one's look, a click picks it. Draw: its textures on the tile's
-- picture area, 100 x 40.
local function Rect(area, layer, r, g, b, a, w, h, point, x, y)
	local tex = area:CreateTexture(nil, layer)
	tex:SetColorTexture(r, g, b, a)
	tex:SetSize(w, h)
	tex:SetPoint(point or "CENTER", area, point or "CENTER", x or 0, y or 0)
	return tex
end
local function Dot(area, layer, r, g, b, size, point, x, y)
	local tex = area:CreateTexture(nil, layer)
	tex:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
	tex:SetVertexColor(r, g, b)
	tex:SetSize(size, size)
	tex:SetPoint(point or "CENTER", area, point or "CENTER", x or 0, y or 0)
	return tex
end
local function ClassicTile(r, g, b)
	return function(area)
		Rect(area, "BACKGROUND", 0.55, 0.42, 0.16, 1, 92, 38)
		Rect(area, "BORDER", r, g, b, 1, 90, 36)
		Dot(area, "ARTWORK", 0.85, 0.85, 0.85, 12, "TOPLEFT", 8, -5)
		Rect(area, "ARTWORK", 1, 1, 1, 0.9, 40, 3, "TOPLEFT", 24, -7)
		Rect(area, "ARTWORK", 1, 0.82, 0, 0.9, 54, 3, "TOPLEFT", 24, -13)
		Rect(area, "ARTWORK", 0.25, 0.2, 0.1, 1, 80, 11, "BOTTOM", 0, 4)
		for i = 0, 2 do Rect(area, "OVERLAY", 0.1, 0.09, 0.07, 1, 22, 6, "BOTTOMLEFT", 12 + i * 25, 6) end
	end
end
local LOOK_DRAW = {
	classic2 = ClassicTile(0.22, 0.14, 0.07),
	classiciron = ClassicTile(0.14, 0.14, 0.14),
	quest = function(area)
		Rect(area, "BACKGROUND", 0.45, 0.33, 0.14, 1, 92, 40)
		Rect(area, "BORDER", 0.17, 0.15, 0.13, 1, 88, 36)
		Rect(area, "ARTWORK", 0.6, 0.45, 0.22, 1, 84, 16, "TOPLEFT", 8, -11)
		Dot(area, "OVERLAY", 0.45, 0.33, 0.14, 17, "TOPLEFT", 0, 1)
		Dot(area, "OVERLAY", 0.85, 0.85, 0.85, 12, "TOPLEFT", 2, -1)
		Rect(area, "OVERLAY", 1, 0.82, 0, 0.9, 36, 3, "TOPLEFT", 36, -5)
		Rect(area, "OVERLAY", 0.14, 0.08, 0.02, 1, 46, 3, "TOPLEFT", 28, -16)
		for i = 0, 2 do Rect(area, "ARTWORK", 0.4, 0.08, 0.08, 1, 24, 8, "BOTTOMLEFT", 9 + i * 27, 5) end
	end,
	classic = function(area)
		Rect(area, "BACKGROUND", 0.55, 0.42, 0.16, 1, 92, 40)
		Rect(area, "BORDER", 0.04, 0.04, 0.05, 1, 90, 38)
		Dot(area, "ARTWORK", 0.85, 0.85, 0.85, 12, "TOPLEFT", 8, -5)
		Rect(area, "ARTWORK", 1, 1, 1, 0.9, 40, 3, "TOPLEFT", 24, -7)
		Rect(area, "ARTWORK", 1, 0.82, 0, 0.9, 54, 3, "TOPLEFT", 24, -13)
		for i = 0, 2 do Rect(area, "ARTWORK", 0.4, 0.08, 0.08, 1, 22, 8, "TOPLEFT", 12 + i * 25, -24) end
	end,
	parchment = function(area)
		Rect(area, "BACKGROUND", 0.42, 0.29, 0.13, 1, 92, 40)
		Rect(area, "BORDER", 0.9, 0.83, 0.64, 1, 88, 36)
		Dot(area, "ARTWORK", 0.6, 0.16, 0.13, 13, "TOPLEFT", 8, -5)
		Rect(area, "ARTWORK", 0.23, 0.15, 0.06, 1, 40, 3, "TOPLEFT", 25, -7)
		Rect(area, "ARTWORK", 0.42, 0.29, 0.14, 1, 52, 2, "TOPLEFT", 25, -13)
		Rect(area, "ARTWORK", 0.62, 0.5, 0.31, 1, 74, 1, "TOPLEFT", 9, -21)
		for i = 0, 2 do Rect(area, "ARTWORK", 0.42, 0.27, 0.1, 0.4, 20, 7, "TOPLEFT", 13 + i * 24, -26) end
	end,
	bubble = function(area)
		Dot(area, "ARTWORK", 0.85, 0.85, 0.85, 14, "LEFT", 0, 0)
		Rect(area, "BACKGROUND", 0.85, 0.85, 0.85, 0.9, 78, 38, "RIGHT", 0, 0)
		Rect(area, "BORDER", 0.12, 0.12, 0.13, 0.95, 76, 36, "RIGHT", -1, 0)
		Rect(area, "BORDER", 0.85, 0.85, 0.85, 0.9, 6, 6, "LEFT", 16, 0) -- (its tail, at the face)
		Rect(area, "ARTWORK", 1, 1, 1, 0.9, 50, 3, "TOPLEFT", 30, -8)
		for i = 0, 2 do Rect(area, "ARTWORK", 0, 0, 0, 0.6, 18, 7, "TOPLEFT", 30 + i * 21, -24) end
	end,
	subtitle = function(area)
		Rect(area, "BACKGROUND", 0, 0, 0, 0.45, 84, 36)
		Rect(area, "ARTWORK", 1, 1, 1, 0.95, 60, 3, "CENTER", 0, 8)
		Rect(area, "ARTWORK", 1, 0.82, 0, 0.9, 44, 2, "CENTER", 0, 2)
		for i = -1, 1 do Rect(area, "ARTWORK", 1, 0.82, 0, 1, 14, 2, "CENTER", i * 22, -8) end
		Rect(area, "ARTWORK", 1, 0.82, 0, 0.6, 36, 1, "CENTER", 0, -15)
	end,
	banner = function(area)
		Rect(area, "BACKGROUND", 0.04, 0.04, 0.05, 1, 100, 38)
		Rect(area, "BORDER", 0.79, 0.64, 0.29, 1, 100, 2, "TOP")
		Rect(area, "BORDER", 0.79, 0.64, 0.29, 1, 100, 2, "BOTTOM", 0, 1)
		Rect(area, "ARTWORK", 0.79, 0.64, 0.29, 1, 26, 2, "TOP", 0, -6)
		Rect(area, "ARTWORK", 1, 1, 1, 1, 40, 4, "TOP", 0, -12)
		for i = -1, 1 do
			Rect(area, "ARTWORK", 0.79, 0.64, 0.29, 1, 18, 8, "TOP", i * 22, -24)
			Rect(area, "OVERLAY", 0.04, 0.04, 0.05, 1, 16, 6, "TOP", i * 22, -25)
		end
	end,
	wheel = function(area)
		Dot(area, "BACKGROUND", 0.79, 0.64, 0.29, 38)
		Dot(area, "BORDER", 0.1, 0.1, 0.11, 36)
		Dot(area, "ARTWORK", 0.85, 0.85, 0.85, 15)
		for i = 0, 5 do
			local angle = math.pi / 2 - i * math.pi / 3
			Rect(area, "OVERLAY", 0.45, 0.08, 0.06, 1, 10, 5, "CENTER", math.cos(angle) * 16, math.sin(angle) * 16)
			Rect(area, "OVERLAY", 1, 0.82, 0, 1, 6, 1, "CENTER", math.cos(angle) * 16, math.sin(angle) * 16)
		end
	end,
}
-- (The game-art looks: their own piece of art, fitted to the picture area.)
for key, style in pairs(LOOKS) do
	if style.art then
		LOOK_DRAW[key] = function(area)
			local tex = area:CreateTexture(nil, "ARTWORK")
			local w, h = ns.EmoteArtPiece(tex, style.art)
			local fit = math.min(100 / w, 40 / h, 1)
			tex:SetSize(math.max(1, math.floor(w * fit)), math.max(1, math.floor(h * fit)))
			tex:SetPoint("CENTER")
		end
	end
end
function LookTiles(kit, content, stack)
	local grid = CreateFrame("Frame", nil, content)
	local rows = math.ceil(#LOOK_ORDER / 3)
	grid:SetSize(400, rows * 80 + (rows - 1) * 10)
	stack:Add(grid, "label", 2)
	for i, key in ipairs(LOOK_ORDER) do
		local tile = CreateFrame("Button", nil, grid)
		tile:SetSize(124, 80)
		tile:SetPoint("TOPLEFT", ((i - 1) % 3) * 134, -math.floor((i - 1) / 3) * 90)
		local back = tile:CreateTexture(nil, "BACKGROUND")
		back:SetAllPoints()
		back:SetColorTexture(0, 0, 0, 0.45)
		local lit = tile:CreateTexture(nil, "BORDER")
		lit:SetAllPoints()
		lit:SetColorTexture(1, 0.82, 0, 0.08)
		local area = CreateFrame("Frame", nil, tile)
		area:SetSize(100, 40)
		area:SetPoint("TOP", 0, -10)
		LOOK_DRAW[key](area)
		local name = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		name:SetPoint("BOTTOM", 0, 8)
		name:SetText(L[LOOK_NAMES[key]])
		local edges = ns.MakeStyleEdges(tile)
		kit.Tooltip(tile, L[LOOK_TIPS[key]])
		tile:SetScript("OnClick", function()
			ns.GetDB().emoteVisionLook = key
			Changed()
			kit.Refresh()
		end)
		tile.Refresh = function()
			local picked = (ns.GetDB() or DEFAULTS).emoteVisionLook == key
			ns.DressStyleEdges(edges, picked and 2 or 1, picked and 1 or 0.4, picked and 0.82 or 0.4,
				picked and 0 or 0.4, 1)
			lit:SetShown(picked)
			name:SetTextColor(picked and 1 or 0.8, picked and 0.82 or 0.8, picked and 0 or 0.8)
			tile:SetAlpha((not ns.db or ns.PageOn("emoteStyle")) and 1 or 0.5) -- (and no clicks: its page's switch)
		end
		kit.AddControl(tile)
	end
end

-- Look: its style as picture tiles (as Damage Vision's types) and the Test,
-- its words, frame and face, and where it sits.
function ns.CreateEmoteVisionStylePanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Emote Vision"])
	Tabs(content, title, 4)
	local intro = kit.PageIntro(content, title,
		L["Pick its style, look and size."])
	-- (Off: the card's style, words, frame and size as they start: Look and Opt.)
	local switch = kit.PageSwitch(content, "emoteStyle", L["Enable Page"],
		L["When on, the cards look as this page says. When off, they use their default look and size, " ..
			"and this page keeps your settings for when you turn it back on."], intro, Changed)
	-- (Everything below is made the first time the page is needed, not at
	-- login: Options.lua's lazyPages, 2026-12-03. Not indented a step more.)
	local function MakeBody()
	local stack = kit.Stack(switch, "check")
	local rows = ns.StyleRows(kit, content, stack, Changed, "emoteVision")
	local b = ns.VisionRows(kit, content, stack, Changed)

	stack:Header(content, L["Style"])
	LookTiles(kit, content, stack)
	local tests = b.Row("")
	local test = TestButton(tests)
	test:SetPoint("LEFT")
	kit.Tooltip(test, L[TEST_TIP])

	stack:Header(content, L["Words"])
	rows.Font("emoteFont")
	b.Number(L["Size:"], "emoteTextSize", 70, 150, 5, 100, "%", L["The words' size compared to their normal size."], On)
	rows.Outline("emoteOutline", L["Outline"], 2, { [0] = L["None"], L["Thin"], L["Thick"] })
	b.Choices(L["Shadow:"], "emoteShadow", {
		{ "general", ns.SharedStyleSource("emoteShadow") }, { "game", L["The game's"] }, { "on", L["Shadow"] },
		{ "none", L["None"] },
	}, On)

	stack:Header(content, L["Frame"])
	rows.Border(L["Border:"], "emoteBorder", { game = L["The game's"] })
	b.Toggles(L["Show:"], {
		{ "emoteVisionPortrait", L["Their face"], L["Their portrait on the card (their class's icon when " ..
			"they're out of sight)."] },
	}, On)

	-- (Its scale; where it sits is on the Works Everywhere tab.)
	b.Number(L["Scale:"], "emoteVisionScale", 50, 150, 5, 100, "%", L["The whole card at once."], On)

	canvas:SetScript("OnShow", kit.PageShown(kit.Refresh, content))
	end
	ns.LazyPageBody(canvas, "Emote Vision Style", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Emote Vision Style")
end
end) -- (ns.Module "visions")
