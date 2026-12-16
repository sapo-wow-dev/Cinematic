-- Cinematic: chat. Which new messages briefly show the chat window (by message
-- type and by channel), and typing detection.
local _, ns = ...
local CreateFrame, hooksecurefunc, C_Timer = ns.TimedFile("UI/Chat.lua")
local L = ns.L

function ns.IsChatActive()
	return ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() ~= nil
end

-- Chat messages that briefly reveal the chat window they land in (only that
-- window and its tabs: not the input bar or the rest of the UI).
-- Message types the player can switch on or off individually (db.chatPeekTypes,
-- missing = the type's default, on unless it says otherwise: their Always
-- column; their rows' other columns are below). Numbered channels
-- are chosen one by one instead (db.chatPeekChannelList by channel name,
-- missing = db.chatPeekChannels). "game" types are game events rather than
-- conversation; the noisy ones default off.
ns.CHAT_PEEK_TYPES = {
	{ key = "say", label = L["Say"], events = { "CHAT_MSG_SAY" } },
	{ key = "yell", label = L["Yell"], events = { "CHAT_MSG_YELL" } },
	{ key = "emote", label = L["Emotes"], events = { "CHAT_MSG_EMOTE", "CHAT_MSG_TEXT_EMOTE" } },
	{ key = "whisper", label = L["Whispers"], events = { "CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER",
		"CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER_INFORM" } },
	{ key = "party", label = L["Party"], events = { "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER" } },
	{ key = "raid", label = L["Raid"], events = { "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER" } },
	{ key = "raidwarning", label = L["Raid warnings"], events = { "CHAT_MSG_RAID_WARNING" } },
	-- The ping system's chat line ("Attack" on a target...). Clients without pings
	-- never send the event, so the row just never fires there.
	{ key = "pings", label = L["Pings"], tip = L["Someone in your group pings (attack, assist, warning...)."],
		events = { "CHAT_MSG_PING" } },
	{ key = "instance", label = L["Instance"],
		events = { "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER" } },
	{ key = "guild", label = L["Guild"], events = { "CHAT_MSG_GUILD" } },
	{ key = "officer", label = L["Officer"], events = { "CHAT_MSG_OFFICER" } },
	{ key = "npc", label = L["NPC speech"], events = {
		"CHAT_MSG_MONSTER_SAY", "CHAT_MSG_MONSTER_YELL", "CHAT_MSG_MONSTER_WHISPER",
		"CHAT_MSG_MONSTER_EMOTE" } },
	{ key = "boss", label = L["Boss emotes"],
		events = { "CHAT_MSG_RAID_BOSS_EMOTE", "CHAT_MSG_RAID_BOSS_WHISPER" } },
	-- Anyone's line naming or linking a quest in your log, in any chat or
	-- channel, even ones that are off above; see MentionsYourQuest below.
	{ key = "quests", label = L["Your quests"],
		tip = L["Someone links or names a quest you're on, in any chat."], events = {} },

	-- Guild members' comings and goings arrive as system messages; see IsGuildLine below.
	{ key = "guildmembers", label = L["Guild members"], section = "game",
		tip = L["Guild members coming online, going offline, joining and leaving."],
		events = {} },
	-- Group members' comings and goings likewise; see IsGroupLine below.
	{ key = "groupmembers", label = L["Group members"], section = "game",
		tip = L["People joining and leaving your group."], events = {} },
	-- Server announcements ("[SERVER] Shutdown in 9:00"); see the AddMessage hook below.
	{ key = "server", label = L["Server messages"], section = "game",
		tip = L["Server shutdowns and restarts."], events = {} },
	-- Level ups arrive as a system message; see LEVEL_UP_WINDOW below.
	{ key = "levelup", label = L["Level ups"], section = "game", events = {} },
	-- /who replies (shift-clicking a name in the guild list, too); see WHO_WINDOW below.
	{ key = "who", label = L["/who results"], section = "game",
		tip = L["Replies to a /who, shift-clicking a name in the guild list too."], events = {} },
	{ key = "skill", label = L["Skill ups"], section = "game", default = false, events = { "CHAT_MSG_SKILL" } },
	{ key = "achievement", label = L["Achievements"], section = "game", default = false,
		events = { "CHAT_MSG_ACHIEVEMENT", "CHAT_MSG_GUILD_ACHIEVEMENT" } },
	{ key = "xp", label = L["Experience"], section = "game", default = false,
		events = { "CHAT_MSG_COMBAT_XP_GAIN" } },
	{ key = "reputation", label = L["Reputation"], section = "game", default = false,
		events = { "CHAT_MSG_COMBAT_FACTION_CHANGE" } },
	{ key = "honor", label = L["Honor"], section = "game", default = false,
		events = { "CHAT_MSG_COMBAT_HONOR_GAIN" } },
	{ key = "battleground", label = L["BG objectives"], section = "game",
		tip = L["Battleground assaults, captures and flags."],
		events = { "CHAT_MSG_BG_SYSTEM_ALLIANCE", "CHAT_MSG_BG_SYSTEM_HORDE", "CHAT_MSG_BG_SYSTEM_NEUTRAL" } },
	-- Group loot rolls arrive as loot messages; see IsLootRollLine below.
	{ key = "rolls", label = L["Loot rolls"], section = "game", default = false,
		tip = L["Need, greed and who won."], events = {} },
	{ key = "loot", label = L["All loot"], section = "game", default = false, events = { "CHAT_MSG_LOOT" } },
	{ key = "money", label = L["Money"], section = "game", default = false, events = { "CHAT_MSG_MONEY" } },
	{ key = "tradeskill", label = L["Other players' crafting"], section = "game", default = false,
		events = { "CHAT_MSG_TRADESKILLS" } },
	{ key = "system", label = L["All other system messages"], section = "game", default = false,
		events = { "CHAT_MSG_SYSTEM" } },
}
ns.OnLanguage(function() ns.TranslateFields(ns.CHAT_PEEK_TYPES, "label", "tip") end)
local PEEK_TYPE_DEFAULT = {}
for _, peekType in ipairs(ns.CHAT_PEEK_TYPES) do
	PEEK_TYPE_DEFAULT[peekType.key] = peekType.default ~= false
end

-- A type's Always tick on the Chat page (shows chat for it whenever).
function ns.IsPeekTypeAlways(key)
	local on = ns.db.chatPeekTypes[key]
	if on == nil then
		return PEEK_TYPE_DEFAULT[key]
	end
	return on
end
-- Each type is a row on the Chat page's grids ("chat:<type>"): its other
-- columns, roles and rule say when else it shows chat.
local PEEK_ROW = {}
for _, peekType in ipairs(ns.CHAT_PEEK_TYPES) do
	PEEK_ROW[peekType.key] = "chat:" .. peekType.key
end
-- Players' yells: not in cities, where people yell their trade all day
-- (user, 2026-11-17). NPCs' yells are the NPC speech row's.
ns.RULE_DEFAULTS[PEEK_ROW.yell] = "not city"
-- Each row's tab on the Chat page (Options.lua's tabs: Conversations 2, Game
-- Messages 3, Channels 4): a tab switched off (a right-click on it) turns its
-- rows off. They're list rows, not settings, so the switch tree never hung
-- them under it: the tab did nothing. Audit 2026-11-22.
local PEEK_TAB = {}
for _, peekType in ipairs(ns.CHAT_PEEK_TYPES) do
	PEEK_TAB[peekType.key] = peekType.section == "game" and "tabOn:Chat/page:3" or "tabOn:Chat/page:2"
end
ns.CHAT_CHANNELS_TAB = "tabOn:Chat/page:4"
local function TabOff(key)
	return key ~= nil and ns.db[key] == false
end
local function IsPeekTypeOn(key)
	return PEEK_ROW[key] ~= nil and not TabOff(PEEK_TAB[key])
		and ns.RowOnNow(PEEK_ROW[key], ns.IsPeekTypeAlways(key))
end

-- The level-up line is a plain system message among many, and matching its
-- text would break in other languages. So a system message arriving within
-- LEVEL_UP_WINDOW seconds of PLAYER_LEVEL_UP counts as the level-up line.
ns.LEVEL_UP_WINDOW = 2
ns.levelUpUntil = 0
-- /who replies are system messages too, so likewise: ones arriving within
-- WHO_WINDOW seconds of a /who being sent (typed, or by shift-clicking a name).
local WHO_WINDOW = 3
local whoUntil = 0
local function WhoSent()
	whoUntil = GetTime() + WHO_WINDOW
end
if C_FriendList and C_FriendList.SendWho then
	hooksecurefunc(C_FriendList, "SendWho", WhoSent)
end
if _G.SendWho then
	hooksecurefunc("SendWho", WhoSent)
end
local EVENT_PEEK_TYPE = {}
-- A community's stream is a channel row on the Chat page (named "Community:<club>:<stream>" by
-- GetChannelList), but its lines come as their own event. The game runs both through the same
-- window match and the same arguments (ChatFrameOverrides.lua, the channelList loop). Reported
-- 2026-12-16: the Always tick on a community did nothing.
local CHANNEL_LINE = { CHAT_MSG_CHANNEL = true, CHAT_MSG_COMMUNITIES_CHANNEL = true }
local CHAT_PEEK_EVENTS = { "CHAT_MSG_CHANNEL", "CHAT_MSG_COMMUNITIES_CHANNEL" }
for _, peekType in ipairs(ns.CHAT_PEEK_TYPES) do
	for _, event in ipairs(peekType.events) do
		EVENT_PEEK_TYPE[event] = peekType.key
		CHAT_PEEK_EVENTS[#CHAT_PEEK_EVENTS + 1] = event
	end
end

-- Roll lines are told apart from other loot lines by the game's own
-- (localised) format strings, turned into patterns. Missing ones (not on this
-- client) are skipped.
local LOOT_ROLL_FORMATS = {
	"LOOT_ROLL_NEED", "LOOT_ROLL_NEED_SELF", "LOOT_ROLL_GREED", "LOOT_ROLL_GREED_SELF",
	"LOOT_ROLL_DISENCHANT", "LOOT_ROLL_DISENCHANT_SELF", "LOOT_ROLL_TRANSMOG", "LOOT_ROLL_TRANSMOG_SELF",
	"LOOT_ROLL_PASSED", "LOOT_ROLL_PASSED_SELF", "LOOT_ROLL_PASSED_AUTO", "LOOT_ROLL_PASSED_AUTO_FEMALE",
	"LOOT_ROLL_PASSED_SELF_AUTO", "LOOT_ROLL_ALL_PASSED",
	"LOOT_ROLL_ROLLED_NEED", "LOOT_ROLL_ROLLED_NEED_ROLE_BONUS", "LOOT_ROLL_ROLLED_GREED",
	"LOOT_ROLL_ROLLED_DE", "LOOT_ROLL_ROLLED_TRANSMOG", "LOOT_ROLL_WON", "LOOT_ROLL_YOU_WON",
}
local lootRollPatterns

-- (capture: the first %s slot captured, for the name it holds.)
local function FormatToPattern(format, capture)
	-- Mark the %s / %d / %1$s slots, escape the rest, then fill the slots in.
	local pattern = format:gsub("%%%d*%$?([sd])", "\1%1")
	pattern = pattern:gsub("[%^%$%(%)%.%[%]%*%+%-%?%%]", "%%%0")
	if capture then
		pattern = pattern:gsub("\1s", "(.-)", 1)
	end
	pattern = pattern:gsub("\1s", ".+"):gsub("\1d", "%%d+")
	return "^" .. pattern .. "$"
end

-- A whisper to someone not online: the game sends only this system line back,
-- no line of your whisper.
local function IsWhisperToNoOne(text)
	local format = _G.ERR_CHAT_PLAYER_NOT_FOUND_S
	return type(format) == "string" and type(text) == "string" and not (issecretvalue and issecretvalue(text))
		and text:find(FormatToPattern(format)) ~= nil
end

local function IsLootRollLine(text)
	if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then
		return false
	end
	if not lootRollPatterns then
		lootRollPatterns = {}
		for _, name in ipairs(LOOT_ROLL_FORMATS) do
			local format = _G[name]
			if type(format) == "string" and format:find("%", 1, true) then
				lootRollPatterns[#lootRollPatterns + 1] = FormatToPattern(format)
			end
		end
	end
	for _, pattern in ipairs(lootRollPatterns) do
		if text:find(pattern) then
			return true
		end
	end
	return false
end

-- Guild members coming online, going offline, joining, leaving, removed,
-- promoted or demoted: told apart from other system messages the same way.
-- Coming online and going offline use the same lines as friends', so a name
-- on your friends list only counts if it's in the guild roster too (the
-- roster may leave out offline members, so a name not on it isn't enough).
local GUILD_FORMATS = {
	"ERR_FRIEND_ONLINE_SS", "ERR_FRIEND_OFFLINE_S", "ERR_GUILD_JOIN_S", "ERR_GUILD_LEAVE_S",
	"ERR_GUILD_REMOVE_SS", "ERR_GUILD_PROMOTE_SSS", "ERR_GUILD_DEMOTE_SSS", "ERR_GUILD_LEADER_CHANGED_SS",
}
local FRIEND_LINES = { ERR_FRIEND_ONLINE_SS = true, ERR_FRIEND_OFFLINE_S = true }
local guildPatterns

-- "Name-Realm" (or a link's "Name:12") -> "Name".
local function ShortName(name)
	return name:match("^[^%-:]+") or name
end

local function IsFriend(name)
	if not (C_FriendList and C_FriendList.GetFriendInfo) then
		return false
	end
	local ok, info = pcall(C_FriendList.GetFriendInfo, name)
	return ok and info ~= nil
end

local function InGuildRoster(name)
	local ok, total = pcall(GetNumGuildMembers)
	if not ok or type(total) ~= "number" then
		return false
	end
	for i = 1, total do
		local member = GetGuildRosterInfo(i)
		if type(member) == "string" and ShortName(member) == name then
			return true
		end
	end
	return false
end

local function IsGuildLine(text)
	if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) or not IsInGuild() then
		return false
	end
	if not guildPatterns then
		guildPatterns = {}
		for _, name in ipairs(GUILD_FORMATS) do
			local format = _G[name]
			if type(format) == "string" and format:find("%", 1, true) then
				guildPatterns[#guildPatterns + 1] = { pattern = FormatToPattern(format, true), friendLine = FRIEND_LINES[name] }
			end
		end
	end
	for _, line in ipairs(guildPatterns) do
		local name = text:match(line.pattern)
		if name then
			if not line.friendLine then
				return true
			end
			name = ShortName(name)
			return not IsFriend(name) or InGuildRoster(name)
		end
	end
	return false
end

-- Party, raid and instance group members joining and leaving, and you
-- joining, leaving or being removed, the group disbanding or becoming a
-- raid: system messages, told apart by the game's own (localised) lines.
-- (Ones a client doesn't have are skipped.)
local GROUP_FORMATS = {
	"ERR_JOINED_GROUP_S", "ERR_LEFT_GROUP_S", "ERR_RAID_MEMBER_ADDED_S", "ERR_RAID_MEMBER_REMOVED_S",
	"ERR_INSTANCE_GROUP_ADDED_S", "ERR_INSTANCE_GROUP_REMOVED_S", "ERR_LEFT_GROUP_YOU", "ERR_UNINVITE_YOU",
	"ERR_RAID_YOU_JOINED", "ERR_RAID_YOU_LEFT", "ERR_GROUP_DISBANDED", "ERR_PARTY_CONVERTED_TO_RAID",
}
local groupPatterns

local function IsGroupLine(text)
	if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then
		return false
	end
	if not groupPatterns then
		groupPatterns = {}
		for _, name in ipairs(GROUP_FORMATS) do
			local format = _G[name]
			if type(format) == "string" and format ~= "" then
				groupPatterns[#groupPatterns + 1] = FormatToPattern(format)
			end
		end
	end
	for _, pattern in ipairs(groupPatterns) do
		if text:find(pattern) then
			return true
		end
	end
	return false
end

-- Players' lines that a quest of yours in them shows chat for (the "quests"
-- type): links to it (|Hquest:<id>), or its name typed out as whole words,
-- case ignored. Names shorter than QUEST_NAME_MIN letters count only as links
-- ("Bounty" turns up in too much chat). The log is read again after it changes.
local QUEST_LINE_EVENTS = {
	CHAT_MSG_SAY = true, CHAT_MSG_YELL = true, CHAT_MSG_EMOTE = true,
	CHAT_MSG_WHISPER = true, CHAT_MSG_BN_WHISPER = true,
	CHAT_MSG_PARTY = true, CHAT_MSG_PARTY_LEADER = true, CHAT_MSG_RAID = true, CHAT_MSG_RAID_LEADER = true,
	CHAT_MSG_RAID_WARNING = true, CHAT_MSG_INSTANCE_CHAT = true, CHAT_MSG_INSTANCE_CHAT_LEADER = true,
	CHAT_MSG_GUILD = true, CHAT_MSG_OFFICER = true, CHAT_MSG_CHANNEL = true,
}
local QUEST_NAME_MIN = 6
local yourQuests -- { ids = { [questID] = true }, names = { lower-case name, ... } }, nil = read again

local function ReadYourQuests()
	local ids, names = {}, {}
	local function Add(title, questID)
		if type(questID) == "number" then
			ids[questID] = true
		end
		if type(title) == "string" and #title >= QUEST_NAME_MIN then
			names[#names + 1] = title:lower()
		end
	end
	pcall(function()
		if C_QuestLog and C_QuestLog.GetInfo and C_QuestLog.GetNumQuestLogEntries then
			for i = 1, C_QuestLog.GetNumQuestLogEntries() do
				local info = C_QuestLog.GetInfo(i)
				if info and not info.isHeader and not info.isHidden then
					Add(info.title, info.questID)
				end
			end
		elseif GetQuestLogTitle and GetNumQuestLogEntries then
			for i = 1, GetNumQuestLogEntries() do
				local title, _, _, isHeader, _, _, _, questID = GetQuestLogTitle(i)
				if title and not isHeader then
					Add(title, questID)
				end
			end
		end
	end)
	return { ids = ids, names = names }
end

do
	local questWatch = CreateFrame("Frame")
	for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN",
			"PLAYER_ENTERING_WORLD" }) do
		pcall(questWatch.RegisterEvent, questWatch, event)
	end
	questWatch:SetScript("OnEvent", function() yourQuests = nil end)
end

-- (A letter or digit on either side: part of a longer word, not the name.)
local function WholeWordAt(text, first, last)
	return not text:sub(first - 1, first - 1):find("%w") and not text:sub(last + 1, last + 1):find("%w")
end

local function MentionsYourQuest(text)
	if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then
		return false
	end
	yourQuests = yourQuests or ReadYourQuests()
	for id in text:gmatch("|Hquest:(%d+)") do
		if yourQuests.ids[tonumber(id)] then
			return true
		end
	end
	if #yourQuests.names == 0 then
		return false
	end
	local lower = text:lower()
	for _, name in ipairs(yourQuests.names) do
		local start = 1
		while true do
			local first, last = lower:find(name, start, true)
			if not first then
				break
			end
			if WholeWordAt(lower, first, last) then
				return true
			end
			start = first + 1
		end
	end
	return false
end

-- A channel's Always tick on the Chat page.
function ns.IsChannelPeekOn(name)
	local on = ns.db.chatPeekChannelList[name]
	if on == nil then
		return ns.db.chatPeekChannels
	end
	return on
end
-- ...and whether a message in it shows chat now: its row ("chan:<name>")
-- says when else, as the message types' do.
local CHANNEL_ROW = setmetatable({}, { __index = function(keys, name)
	local key = "chan:" .. name
	keys[name] = key
	return key
end })
function ns.ChannelRowKey(name)
	return CHANNEL_ROW[name]
end
-- General: not in cities, like players' yells (user, 2026-11-17). Rows go by
-- the game's own channel name, so also the client's word for it (zone channel
-- 1) where that isn't "General".
ns.RULE_DEFAULTS[CHANNEL_ROW.General] = "not city"
do
	local getName = C_ChatInfo and C_ChatInfo.GetChannelShortcutForChannelID
	local ok, name = false, nil
	if getName then ok, name = pcall(getName, 1) end
	if ok and type(name) == "string" and name ~= "" and not (issecretvalue and issecretvalue(name)) then
		ns.RULE_DEFAULTS[CHANNEL_ROW[name]] = "not city"
	end
end
local function IsChannelPeekNow(name)
	return not TabOff(ns.CHAT_CHANNELS_TAB) and ns.RowOnNow(CHANNEL_ROW[name], ns.IsChannelPeekOn(name))
end

-- Channels the player has joined, by name (e.g. "General", "Trade"). Depending
-- on the client GetChannelList returns id, name pairs or id, name, disabled
-- triples, so walk it by type.
function ns.GetJoinedChannels()
	local list, values = {}, { GetChannelList() }
	local i = 1
	while i <= #values do
		if type(values[i]) == "number" and type(values[i + 1]) == "string" then
			list[#list + 1] = values[i + 1]
			i = i + ((type(values[i + 2]) == "boolean") and 3 or 2)
		else
			i = i + 1
		end
	end
	return list
end

-- "1. General - Elwynn Forest" -> "General", to match GetChannelList's names.
-- Some clients don't pass the channel's base name with the message, and some
-- (Classic) pass it with the zone still attached, so trim either.
local function ChannelBaseName(baseName, channelString)
	local name = (baseName and baseName ~= "") and baseName or channelString or ""
	name = name:gsub("^%d+%.%s*", ""):gsub("%s+%-%s+.*$", "")
	return name
end

-- The Chat page's rows use GetChannelList's names, which a message's can
-- differ from ("Trade (Services)" for "Services"): when the name isn't one
-- of them, the channel's number finds it. (Cached: only found names.)
local channelAliases = {}
local function ChannelPeekName(number, baseName, channelString)
	local name = ChannelBaseName(baseName, channelString)
	if channelAliases[name] then
		return channelAliases[name]
	end
	if type(number) ~= "number" or (issecretvalue and issecretvalue(number)) then
		return name
	end
	local values = { GetChannelList() }
	for i = 1, #values - 1 do
		if values[i] == number and type(values[i + 1]) == "string" then
			channelAliases[name] = values[i + 1]
			return values[i + 1]
		end
	end
	return name
end
ns.chatPeekUntil = {} -- [chat frame] = GetTime() when it may fade again
ns.chatPeekHolders = {} -- [frame] = true: holds a peeking chat window (Frames.lua)
-- [chat frame] = the frame that draws its lines instead, where an addon draws
-- them on a panel of its own (EllesmereUI's chat): peeking the window brings
-- that panel up too, or nothing shows. Filled by the Addon Frame Links
-- (FrameLinks.lua), as the window part's pick says.
ns.chatPeekPanels = {}
-- Whether a chat window's lines show: the window, or its linked panel (Glass
-- keeps the game's windows hidden and draws the selected tab's lines on its
-- own frame: Support/Glass.lua).
-- A docked tab that isn't the selected one doesn't count, whatever its
-- IsShown says: a line landing only there (the Combat Log tab's crafting
-- lines) brought up the dock on the selected tab, with nothing new in it
-- (player report, 2026-11-21, with Glass). Only while the selected tab itself
-- shows, in its window or its linked panel: Glass keeps the game's windows
-- hidden, and its frame for an unselected tab can say shown.
local function TabShows(chatFrame)
	if ns.Flag(chatFrame:IsShown()) then return true end
	local panel = ns.chatPeekPanels[chatFrame]
	return panel ~= nil and ns.Flag(panel:IsShown())
end
local function OtherDockTabSelected(chatFrame)
	if not chatFrame.isDocked then return false end
	local dock = rawget(_G, "GENERAL_CHAT_DOCK")
	local GetSelected = rawget(_G, "FCFDock_GetSelectedWindow")
	if not (dock and GetSelected) then return false end
	local ok, selected = pcall(GetSelected, dock)
	return ok and type(selected) == "table" and selected ~= chatFrame and selected.IsShown ~= nil
		and TabShows(selected) or false
end
function ns.ChatWindowShown(chatFrame)
	if OtherDockTabSelected(chatFrame) then return false end
	return TabShows(chatFrame)
end
function ns.MarkChatHolders(frame)
	local panel = ns.chatPeekPanels[frame]
	if panel then
		ns.chatPeekHolders[panel] = true
		ns.MarkChatHolders(panel)
	end
	local parent = frame:GetParent()
	while parent and parent ~= UIParent do
		ns.chatPeekHolders[parent] = true
		parent = parent:GetParent()
	end
end
ns.chatTypingUntil = 0 -- typing shows the whole chat group without leaving cinematic

-- Only a window you'd see peeks: a docked tab that isn't the selected one is
-- hidden, and peeking it would bring up just the dock's tabs.
-- (The frames' pass at once, Core.lua, only for a window not already up: a
-- busy city's channels kept waking it for windows already peeking.)
-- "Show just those messages" (db.chatPeekLinesOnly): instead of the window,
-- a copy of the line that peeked shows where the window sits, on a message
-- frame of ours (one per window, over it), and fades after the reveal time.
-- The line is read back from the window once the game has added it (filters
-- run just before), as the window drew it: name, channel, colors, timestamp.
-- A line that can't be found or read there (another addon rewrote it, a
-- secret text) peeks the whole window as before. The copies go as soon as
-- the window itself comes up (hovered, typed in, out of CineMode).
local LINE_LOOKBACK = 20 -- newest window lines searched for the one that peeked
local lineCopies = {} -- [chat frame] = { frame = our message frame, untilTime = when its last line is gone }
local copyWatch = CreateFrame("Frame")
local PeekWindow

local function Plain(value)
	return type(value) == "string" and not (issecretvalue and issecretvalue(value))
end

-- A line's text as it reads on screen: colors, link codes, icons taken out.
local function StripCodes(s)
	return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")
		:gsub("|T.-|t", ""):gsub("|A.-|a", ""))
end

-- The message's own words between its links: another addon may rewrite a
-- link (Questie turns [Quest] into [[32+] Quest]), the words stay as typed.
local function PlainParts(text)
	local parts = {}
	-- (An achievement's text has "%s" where the window shows the player's
	-- name: words on either side of it, like a link's.)
	for part in (StripCodes((text:gsub("|H.-|h.-|h", "\n"):gsub("%%s", "\n"))) .. "\n"):gmatch("([^\n]*)\n") do
		local words = part:match("^%s*(.-)%s*$")
		if #words >= 2 then parts[#parts + 1] = words end
	end
	return parts
end

-- Whether a window line is the message, read loosely: it has every one of
-- the message's own words, and is by its author when there's one.
local function LooseMatch(line, parts, name)
	local shown = StripCodes(line)
	if name and not (line:find("|Hplayer:" .. name, 1, true) or shown:find(name, 1, true)) then
		return false
	end
	for _, part in ipairs(parts) do
		if not shown:find(part, 1, true) then return false end
	end
	return true
end

-- A window's line as it drew it, with its color: the newest of its last
-- lines with text in it, else (an addon rewrote its links) the newest one by
-- its author with all its own words (nil if none, or it can't be read).
-- since: how many lines came in since the message did (nil: not known), so
-- an older line with its words is never taken for it (another addon's filter
-- blocked it, audit 2026-11-23).
local function FindWindowLine(chatFrame, text, author, since)
	if not (chatFrame.GetNumMessages and chatFrame.GetMessageInfo) then return nil end
	local count = chatFrame:GetNumMessages()
	if not (type(count) == "number" and not (issecretvalue and issecretvalue(count))) then return nil end
	local last = math.max(1, count - LINE_LOOKBACK + 1)
	if since then last = math.max(last, count - since + 1) end
	if last > count then return nil end
	for i = count, last, -1 do
		local line, r, g, b = chatFrame:GetMessageInfo(i)
		if Plain(line) and line:find(text, 1, true) then
			return line, r, g, b
		end
	end
	local name = Plain(author) and author:match("^[^-]+") or nil
	if name == "" then name = nil end
	local parts = PlainParts(text)
	if not name and #parts == 0 then return nil end
	for i = count, last, -1 do
		local line, r, g, b = chatFrame:GetMessageInfo(i)
		if Plain(line) and LooseMatch(line, parts, name) then
			return line, r, g, b
		end
	end
end

local function CopyFrame(chatFrame)
	local copy = lineCopies[chatFrame]
	if copy then return copy end
	local frame = CreateFrame("ScrollingMessageFrame", nil, UIParent)
	frame:EnableMouse(false)
	frame:SetInsertMode(_G.SCROLLING_MESSAGE_FRAME_INSERT_MODE_BOTTOM or "BOTTOM")
	frame:SetMaxLines(LINE_LOOKBACK)
	frame:SetFading(true)
	frame:SetFontObject(ChatFontNormal)
	if ns.WhyRegister then
		ns.WhyRegister(frame, L["Chat message"], "Chat", {
			L["Show just those messages is on, so a message that would bring up chat shows here by itself, " ..
				"without the chat window"] })
	end
	-- (Hidden till its first line: a new frame starts shown, and ShowCopy
	-- takes the window's alpha as base only for a hidden one.)
	frame:Hide()
	copy = { frame = frame, untilTime = 0, base = 0 }
	lineCopies[chatFrame] = copy
	return copy
end

-- Lays our frame over the window (or the panel that draws its lines) with the
-- window's font and look, before a line goes in. (Font set only when it
-- changed: set again after lines are in, Russian ones turn to boxes.)
-- How far in from the window's left and right edges its lines draw (0, 0 if
-- it can't be read): read off one of its own line font strings.
local function LineInsets(chatFrame)
	local fontString = type(chatFrame.visibleLines) == "table" and chatFrame.visibleLines[1]
	if not (fontString and fontString.GetLeft) then return 0, 0 end
	local left, right = fontString:GetLeft(), fontString:GetRight()
	local frameLeft, frameRight = chatFrame:GetLeft(), chatFrame:GetRight()
	for _, v in ipairs({ left or false, right or false, frameLeft or false, frameRight or false }) do
		if type(v) ~= "number" or (issecretvalue and issecretvalue(v)) then return 0, 0 end
	end
	local scale = fontString:GetEffectiveScale() / chatFrame:GetEffectiveScale()
	return math.max(0, left * scale - frameLeft), math.max(0, frameRight - right * scale)
end

-- (Its lines wrap where the window's do: same text width, scale, indent and
-- spacing, or the copy and the window's own line don't match as they cross.)
local function DressCopy(copy, chatFrame)
	local frame, panel = copy.frame, ns.chatPeekPanels[chatFrame]
	local shown = panel or chatFrame
	frame:ClearAllPoints()
	local scale = shown:GetEffectiveScale() / UIParent:GetEffectiveScale()
	if type(scale) == "number" and scale > 0 and not (issecretvalue and issecretvalue(scale)) then
		frame:SetScale(scale)
	end
	local left, right = 0, 0
	if not panel then left, right = LineInsets(chatFrame) end
	frame:SetPoint("TOPLEFT", shown, "TOPLEFT", left, 0)
	frame:SetPoint("BOTTOMRIGHT", shown, "BOTTOMRIGHT", -right, 0)
	if chatFrame.GetIndentedWordWrap and frame.SetIndentedWordWrap then
		frame:SetIndentedWordWrap(ns.Flag(chatFrame:GetIndentedWordWrap()) and true or false)
	end
	if chatFrame.GetSpacing and frame.SetSpacing then
		local spacing = chatFrame:GetSpacing()
		if type(spacing) == "number" and not (issecretvalue and issecretvalue(spacing)) then frame:SetSpacing(spacing) end
	end
	frame:SetFrameStrata(shown:GetFrameStrata())
	frame:SetFrameLevel(shown:GetFrameLevel() + 5)
	local file, size, flags = chatFrame:GetFont()
	if Plain(file) and (copy.file ~= file or copy.size ~= size or copy.flags ~= flags) then
		frame:SetFont(file, size, flags or "")
		copy.file, copy.size, copy.flags = file, size, flags
	end
	if chatFrame.GetJustifyH then frame:SetJustifyH(chatFrame:GetJustifyH()) end
	local x, y = chatFrame:GetShadowOffset()
	if type(x) == "number" then frame:SetShadowOffset(x, y) end
	local hold = ns.HoldTime("chatPeekTime")
	frame:SetTimeVisible(hold)
	-- (Fading out like the window would: the Fade out time.)
	frame:SetFadeDuration(math.max(0.2, tonumber(ns.FadeOutTime()) or 0.5))
	copy.untilTime = GetTime() + hold + frame:GetFadeDuration()
end

-- How far up the window (or the panel drawing its lines) is now: 0 to 1, nil
-- if it can't be read.
local function WindowAlpha(chatFrame)
	local shown = chatFrame
	if not ns.Flag(chatFrame:IsVisible()) then
		shown = ns.chatPeekPanels[chatFrame]
		if not (shown and ns.Flag(shown:IsVisible())) then return 0 end
	end
	local alpha = shown:GetEffectiveAlpha()
	if type(alpha) == "number" and not (issecretvalue and issecretvalue(alpha)) then return alpha end
end

-- How many lines a window has (nil if it can't be read).
local function WindowCount(chatFrame)
	if not chatFrame.GetNumMessages then return nil end
	local count = chatFrame:GetNumMessages()
	if type(count) == "number" and not (issecretvalue and issecretvalue(count)) then return count end
end

-- Where a window's lines are up to: its newest line and the one before it.
-- Its line count alone can't tell a newer line came in once the window is
-- full: the game keeps 128 lines per window, and the count stays 128 (audit
-- 2026-11-23). (nil if it can't be read.)
local function WindowMark(chatFrame)
	local count = WindowCount(chatFrame)
	if not (count and chatFrame.GetMessageInfo) then return nil end
	local newest = count > 0 and chatFrame:GetMessageInfo(count) or nil
	local prev = count > 1 and chatFrame:GetMessageInfo(count - 1) or nil
	if (count > 0 and not Plain(newest)) or (count > 1 and not Plain(prev)) then return nil end
	return { count = count, newest = newest, prev = prev }
end

-- How many lines came into a window since its mark: the mark's two lines
-- found again, newest first (nil if it can't tell: unreadable, cleared, or
-- more than LINE_LOOKBACK new ones).
local function LinesSince(chatFrame, mark)
	local count = mark and WindowCount(chatFrame)
	if not count or count < mark.count then return nil end
	if mark.count == 0 then return count end
	local function Is(i, want)
		local line = i >= 1 and chatFrame:GetMessageInfo(i) or nil
		if want == nil then return line == nil end
		return Plain(line) and line == want
	end
	for k = 0, math.min(LINE_LOOKBACK, count - 1) do
		if Is(count - k, mark.newest) and Is(count - k - 1, mark.prev) then return k end
	end
	return nil
end

-- Whether the copy's lines still sit where the window draws its own: no
-- line came into the window after the last one copied (loot, another
-- channel) and it's scrolled to the bottom.
local function CopyLinesUp(chatFrame, copy)
	if not (copy.mark and LinesSince(chatFrame, copy.mark) == 0) then return false end
	if chatFrame.AtBottom and not ns.Flag(chatFrame:AtBottom()) then return false end
	return true
end

local QUICK_FADE = 0.1 -- seconds a copy takes to go when its lines don't match the window's
local SWAP_AT = 0.98 -- how far up the window is when a copy on its lines goes

-- While copies are up: gone once their time is over, or when the window
-- itself comes up (hovered, typed in). No cross-fade (two half see-through
-- layers of the same text, user 2026-11-23): when their lines sit on the
-- window's own they stay whole while it comes up under them (hovered: in
-- ns.CHAT_HOVER_FADE_IN, Frames.lua) and go once it's up, so the words never
-- dim; when they don't (a newer line came in under the copied one) they go
-- in a quick fade as soon as the window starts coming up.
-- (Every frame only while it matters, 2026-12-03, the rest sleep: a window
-- coming up under a copy (the frames pass wakes it, ns.WakeChatCopies) or a
-- copy in its quick fade, and COPY_FAST after a wake or a new line. Else a
-- look every COPY_SLOW, or at a copy's end if sooner: up 61% of frames
-- standing still in a city, 0.019 ms a frame, run q4350. A window coming up
-- some other way (UIParent's alpha) is seen at the next slow look.
-- ns.perfOld.chatCopies: every frame while a copy's up, as before.)
local COPY_FAST, COPY_SLOW = 0.3, 0.25
local copyLoop = { run = nil, up = false, fastUntil = 0, lookAt = nil }
local function CopyLoopOn(on)
	if (copyWatch:GetScript("OnUpdate") ~= nil) ~= on then
		copyWatch:SetScript("OnUpdate", on and copyLoop.run or nil)
	end
end
-- (The slow look: one function, no closure a look; through the loop's
-- protected wrapper, so an error counts toward its breaker as before.)
local function SlowCopyLook()
	copyLoop.lookAt = nil
	if copyLoop.up and copyWatch:GetScript("OnUpdate") == nil then copyLoop.run(copyWatch, 0) end
end
local function WatchCopies()
	local now, any, moving, due = GetTime(), false, false, math.huge
	for chatFrame, copy in pairs(lineCopies) do
		if copy.frame:IsShown() then
			local alpha = WindowAlpha(chatFrame) or 1
			local base = copy.base or 0
			local rise = (alpha - base) / math.max(0.05, 1 - base)
			local fade = 1
			if not copy.quickFrom and rise > 0.02 and not CopyLinesUp(chatFrame, copy) then
				copy.quickFrom, copy.quickAlpha = now, copy.frame:GetAlpha()
			end
			if copy.quickFrom then
				fade = (copy.quickAlpha or 1) * (1 - (now - copy.quickFrom) / QUICK_FADE)
			end
			local seen = not ns.ChatPeekLinesOnly() or now >= copy.untilTime
				or not ns.ChatWindowShown(chatFrame) or alpha >= SWAP_AT or fade <= 0
			if seen then
				copy.frame:Clear()
				copy.frame:Hide()
				copy.quickFrom = nil
			else
				copy.frame:SetAlpha(fade)
				any = true
				if copy.quickFrom or rise > 0.02 then moving = true end
				if copy.untilTime < due then due = copy.untilTime end
			end
		end
	end
	copyLoop.up = any
	if not any then
		CopyLoopOn(false)
		return
	end
	if moving or now < copyLoop.fastUntil or (ns.perfOld and ns.perfOld.chatCopies) then
		CopyLoopOn(true)
		return
	end
	CopyLoopOn(false)
	local at = math.min(now + COPY_SLOW, due)
	if not copyLoop.lookAt or at < copyLoop.lookAt then
		copyLoop.lookAt = at
		-- (A frame at least: a copy's end a hair away looked again at once, round after round.)
		C_Timer.After(math.max(0.02, at - now), SlowCopyLook)
	end
end
local OnCopyWatch = ns.Profiled("Chat line copies", WatchCopies)
-- (Its protected loop made once, then off: put back and taken off as above.)
ns.SetOnUpdate(copyWatch, OnCopyWatch)
copyLoop.run = copyWatch:GetScript("OnUpdate")
copyWatch:SetScript("OnUpdate", nil)
-- A chat window starting to come up (the frames pass, Frames.lua), or a new
-- copy: every frame for COPY_FAST. Nothing while no copy's up.
function ns.WakeChatCopies()
	if not copyLoop.up then return end
	copyLoop.fastUntil = GetTime() + COPY_FAST
	CopyLoopOn(true)
end
function ns.ChatCopiesLooping() return copyWatch:GetScript("OnUpdate") ~= nil end -- (tests)

-- Whether two frames cover some of the same screen (false if unreadable).
local function Overlap(a, b)
	local al, ab, aw, ah = a:GetRect()
	local bl, bb, bw, bh = b:GetRect()
	for _, v in ipairs({ al, ab, aw, ah, bl, bb, bw, bh }) do
		if type(v) ~= "number" or (issecretvalue and issecretvalue(v)) then return false end
	end
	return al < bl + bw and bl < al + aw and ab < bb + bh and bb < ab + ah
end

-- The message filters run once per window the message goes to: a line two
-- windows both show (System in two tabs, or two windows an addon draws on one
-- panel) is copied once where they overlap, not once per window.
local SAME_LINE_TIME = 1 -- seconds a line counts as the same message
local function CopiedNearby(chatFrame, text)
	local shown, now = ns.chatPeekPanels[chatFrame] or chatFrame, GetTime()
	for other, copy in pairs(lineCopies) do
		if other ~= chatFrame and copy.lastText == text and now - (copy.lastTime or 0) < SAME_LINE_TIME
				and copy.frame:IsShown() and copy.place and Overlap(copy.place, shown) then
			return true
		end
	end
	return false
end

local function ShowCopy(chatFrame, line, r, g, b, text)
	if CopiedNearby(chatFrame, text or line) then
		if ns.chatFilterWatch then ns.chatFilterWatch(chatFrame, "copied nearby", text or line) end
		return
	end
	local copy = CopyFrame(chatFrame)
	copy.lastText, copy.lastTime = text or line, GetTime()
	copy.place = ns.chatPeekPanels[chatFrame] or chatFrame
	DressCopy(copy, chatFrame)
	-- (A copy already up keeps its base: the window has only risen since.)
	if not copy.frame:IsShown() then
		copy.base = math.min(WindowAlpha(chatFrame) or 0, 0.9)
		copy.frame:SetAlpha(1)
	end
	copy.frame:Show()
	copy.frame:AddMessage(line, r, g, b)
	if ns.chatFilterWatch then ns.chatFilterWatch(chatFrame, "copied", text or line) end
	-- (The window's line count once this line is in it: a newer one after
	-- means the copy no longer sits on the window's lines. Nil when this line
	-- isn't the window's newest already: another came in the same frame.)
	local count = WindowCount(chatFrame)
	local newest = count and count > 0 and chatFrame.GetMessageInfo and chatFrame:GetMessageInfo(count)
	copy.count = Plain(newest) and newest == line and count or nil
	copy.mark = copy.count and WindowMark(chatFrame) or nil
	-- (Its loop made once, at load: set per chat line, each made a new
	-- protected wrapper, as FadeDetached's walk did.)
	copyLoop.up = true
	ns.WakeChatCopies()
end

-- Whether a peek shows just its line (the setting, with the Chat page on).
-- Whether chat is just the game's own windows: no other addon draws the
-- window (a "chatwindow" link claim: EllesmereUI, ElvUI, Glass) or replaces it
-- (Chattynator). Lines-only peeks only then: over another addon's window the
-- copy showed next to its own line, two lines (EllesmereUI, 2026-11-20).
-- DaylightUI's chat keeps the game's windows at alpha 0 under a window of its
-- own (or restyles them, its classic style): the copy showed over it, every
-- new line twice (a player, 2026-11-24).
local OTHER_CHAT_ADDONS = { "Chattynator", "DaylightUI_Chat", "Glass" }
function ns.ChatIsDefault()
	if ns.LinkClaimants and ns.LinkClaimants("chatwindow") then return false end
	local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	if IsLoaded then
		for _, name in ipairs(OTHER_CHAT_ADDONS) do
			if IsLoaded(name) then return false end
		end
	end
	return true
end

function ns.ChatPeekLinesOnly()
	return ns.db and ns.db.chatPeekLinesOnly and ns.PageOn("handleChat") and ns.ChatIsDefault()
		and true or false
end

-- A peek in lines-only mode. formatted: text is the window's line already
-- (server lines); else it's the message's own text, and the window's line
-- holding it is looked up once the game has added it (the next frame).
local function PeekLine(chatFrame, text, formatted, author)
	if formatted then
		local line, r, g, b = FindWindowLine(chatFrame, text) -- (for its color)
		ShowCopy(chatFrame, line or text, r, g, b, text)
		return
	end
	-- (Where the window is up to before the game adds it: only lines after
	-- that can be this message's.)
	local mark = WindowMark(chatFrame)
	C_Timer.After(0, function()
		local line, r, g, b = FindWindowLine(chatFrame, text, author, LinesSince(chatFrame, mark))
		if line then
			ShowCopy(chatFrame, line, r, g, b, text)
		else
			if ns.chatFilterWatch then ns.chatFilterWatch(chatFrame, "line not found", text) end
			PeekWindow(chatFrame) -- (not found: the whole window, as before)
		end
	end)
end

-- (text, formatted: the line that peeked, for Show just those messages;
-- author: who sent it, to find it in the window when an addon rewrote it.)
PeekWindow = function(chatFrame, text, formatted, author)
	if chatFrame.IsShown and ns.ChatWindowShown(chatFrame) then
		if text ~= nil and Plain(text) and text ~= "" and ns.ChatPeekLinesOnly()
				and not (ns.ChatSeen and ns.ChatSeen(chatFrame)) then
			PeekLine(chatFrame, text, formatted, author)
			return
		end
		local now = GetTime()
		if (ns.chatPeekUntil[chatFrame] or 0) <= now then ns.framesWake = "chat message" end
		ns.chatPeekUntil[chatFrame] = now + ns.HoldTime("chatPeekTime")
	elseif ns.chatFilterWatch then
		ns.chatFilterWatch(chatFrame, "window not shown", text)
	end
end

-- For /cine debug chatreveal (dev copy): peeks a line already in the window,
-- as a server line does, and reads back its copy's state.
function ns.ChatTestPeek(chatFrame, line)
	PeekWindow(chatFrame, line, true)
end
-- For /cine debug chattab (dev copy): a window's alpha as the peek reads it.
function ns.ChatTestAlpha(chatFrame) return WindowAlpha(chatFrame) end
function ns.ChatCopyState(chatFrame)
	local copy = lineCopies[chatFrame]
	if not copy then return nil end
	local n = copy.frame.GetNumMessages and copy.frame:GetNumMessages()
	local lines = {}
	for i = 1, type(n) == "number" and n or 0 do lines[i] = copy.frame:GetMessageInfo(i) end
	return { shown = copy.frame:IsShown(), alpha = copy.frame:GetAlpha(), quick = copy.quickFrom ~= nil, lines = lines,
		line = type(n) == "number" and n > 0 and copy.frame:GetMessageInfo(n) or nil,
		count = copy.count, windowCount = WindowCount(chatFrame), windowAlpha = WindowAlpha(chatFrame),
		base = copy.base, linesUp = CopyLinesUp(chatFrame, copy) }
end

-- Shows a chat window for at least seconds, whatever the Chat page's peek
-- settings (our own lines worth reading: the update notice).
function ns.PeekChat(chatFrame, seconds)
	if chatFrame and ns.ChatWindowShown(chatFrame) then
		local untilTime = GetTime() + math.max(seconds, ns.HoldTime("chatPeekTime"))
		ns.chatPeekUntil[chatFrame] = math.max(ns.chatPeekUntil[chatFrame] or 0, untilTime)
		ns.framesWake = "chat notice" -- (the frames' pass at once: Core.lua)
	end
end

-- A chat window scrolled up to read older lines stays up, and fades after the
-- peek time once it's back at the bottom. (Run by the frames' pass itself,
-- which reads the hold straight after: it wakes the next pass only as the
-- hold starts. Woken every time, a window left scrolled up could run the
-- whole pass every other frame. 2026-11-15.)
function ns.HoldScrolledChat(now)
	for i = 1, NUM_CHAT_WINDOWS or 10 do
		local chatFrame = _G["ChatFrame" .. i]
		local atBottom
		local panel = chatFrame and ns.chatPeekPanels[chatFrame]
		local panelAtBottom = panel and ns.chatPanelAtBottom[panel]
		if panelAtBottom and ns.ChatWindowShown(chatFrame) then
			-- (An addon whose panel scrolls its own lines says where it is:
			-- Chattynator, its window hidden but still "shown".)
			local ok, bottom = pcall(panelAtBottom, panel)
			if ok then atBottom = bottom end
		elseif chatFrame and chatFrame.AtBottom and ns.Flag(chatFrame:IsShown()) then
			atBottom = chatFrame:AtBottom()
		elseif chatFrame and ns.ChatWindowShown(chatFrame) then
			-- (Glass keeps the window hidden and scrolls its own frame, the
			-- window's panel: its state says whether it's at the bottom.)
			local state = panel and rawget(panel, "state")
			if type(state) == "table" then atBottom = state.scrollAtBottom end
		end
		if chatFrame then
			-- (Only a plain false: a secret answer mustn't keep chat up for good.)
			if not (issecretvalue and issecretvalue(atBottom)) and atBottom == false then
				if (ns.chatPeekUntil[chatFrame] or 0) <= now then ns.framesWake = "chat scrolled up" end
				ns.chatPeekUntil[chatFrame] = now + ns.HoldTime("chatPeekTime")
				-- (Still scrolled up? Looked at again in half a second, the pass's
				-- old pace, so the peek time counts from the scroll back down:
				-- Core.lua's ns.WakeFramesAt.)
				if ns.WakeFramesAt then ns.WakeFramesAt(now + 0.5, "end: chat scrolled up") end
			end
		end
	end
end

-- With "Hide your messages" (db.chatHideOwn), your own lines don't peek: your
-- emotes ("You bow.", the campfire button's sit or kneel), says, party lines...
-- You know you did them. Told by the sender's GUID, or by name where a client
-- doesn't pass one. With "Except lines with no bubble" (db.chatOwnNoBubble), a
-- line you typed still peeks unless its bubble shows: Enter otherwise shows
-- you nothing at all.

-- Whispers you sent: these name who they went to, not you.
local SENT_LINES = { CHAT_MSG_WHISPER_INFORM = true, CHAT_MSG_BN_WHISPER_INFORM = true }
-- Lines you type (not your emotes, or your loot and the like): the game setting
-- for their bubble, or true for none ever.
local TYPED_LINES = {
	CHAT_MSG_SAY = "chatBubbles", CHAT_MSG_YELL = "chatBubbles",
	CHAT_MSG_PARTY = "chatBubblesParty", CHAT_MSG_PARTY_LEADER = "chatBubblesParty",
	CHAT_MSG_WHISPER_INFORM = true, CHAT_MSG_BN_WHISPER_INFORM = true,
	CHAT_MSG_RAID = true, CHAT_MSG_RAID_LEADER = true, CHAT_MSG_RAID_WARNING = true,
	CHAT_MSG_INSTANCE_CHAT = true, CHAT_MSG_INSTANCE_CHAT_LEADER = true,
	CHAT_MSG_GUILD = true, CHAT_MSG_OFFICER = true, CHAT_MSG_CHANNEL = true,
}

local function IsFromPlayer(author, guid)
	if type(guid) == "string" and guid ~= "" and not (issecretvalue and issecretvalue(guid)) then
		return guid == UnitGUID("player")
	end
	if type(author) ~= "string" or (issecretvalue and issecretvalue(author)) then
		return false
	end
	-- (Forever: the author is "First Last", or "First-Last"; UnitName's
	-- first return alone, "First", never matched it.)
	if ns.SURNAMES then return ns.NameKey(author) == ns.UnitNameKey("player") end
	local name = UnitName("player")
	local realm = GetNormalizedRealmName and GetNormalizedRealmName()
	return author == name or (realm ~= nil and author == name .. "-" .. realm)
end

-- With "Hide speech you can see as a bubble" (db.chatHideBubbled), speech you
-- can see as a bubble on screen (a yell from someone in view) doesn't need the
-- chat window: such a line waits BUBBLE_WAIT seconds for its
-- bubble (it shows a frame or so after the message), and peeks only if none
-- with its text showed on screen. Bubbles kept from addons (in instances, on
-- retail) can't be read: a new one turning up counts as the line's. Bubbles
-- switched off peek as before. With "Show speech from behind
-- you" (db.chatSpeechBehind, with the Chat bubbles page on), one with no
-- bubble shows low on the screen instead (Speech.lua), while its chat window
-- is faded, and never keeps chat up.
local BUBBLE_SPEECH = {
	CHAT_MSG_SAY = true, CHAT_MSG_YELL = true, CHAT_MSG_MONSTER_SAY = true, CHAT_MSG_MONSTER_YELL = true,
}
local BUBBLE_WAIT = 0.3
local waiting = {} -- { chatFrame, text, until }
-- A speaker saying more while their bubble is still up gets the same bubble
-- back (the Headless Horseman's summoning lines): kept from addons, no new
-- one turns up to count. A speaker whose line was taken as bubbled that way
-- keeps their bubble for SPEAKER_BUBBLE seconds, while no bubble has gone.
local SPEAKER_BUBBLE = 8
local bubbledSpeakers = {} -- [GUID or name] = { when, unreadable bubbles then }
local bubbleWatch = CreateFrame("Frame")

-- A chat window you can't read now: faded or fading (in CineMode), or hidden
-- with the UI.
local function ChatUnseen(chatFrame)
	if not ns.Flag(chatFrame:IsVisible()) then
		-- (Its lines on a linked panel instead, Glass's: that one's seen or not.)
		local panel = ns.chatPeekPanels[chatFrame]
		if not (panel and ns.Flag(panel:IsVisible())) then
			return true
		end
		chatFrame = panel
	end
	local alpha = chatFrame:GetEffectiveAlpha()
	return type(alpha) == "number" and not (issecretvalue and issecretvalue(alpha)) and alpha < 0.95
end
-- (The window up enough to read: its own lines show, no copies needed.)
function ns.ChatSeen(chatFrame)
	return not ChatUnseen(chatFrame)
end

-- /cine debug speech: prints what happens to each say and yell.
local function SpeechTrace(text)
	if ns.speechWatch then
		ns.Print("speech: " .. text)
	end
end

local function SpeakOrPeek(line)
	local chatFrame = line[1]
	if ns.speechWatch then
		SpeechTrace(("no bubble on screen; %s shown %s visible %s alpha %s; option %s"):format(
			tostring(chatFrame:GetName()), tostring(chatFrame:IsShown()), tostring(chatFrame:IsVisible()),
			tostring(chatFrame:GetEffectiveAlpha()), tostring(ns.db.chatSpeechBehind)))
	end
	-- (Audit 2026-11-25: with the switches the bubbles page is under, ns.BubblesOn.)
	if not (ns.BubblesOn and ns.BubblesOn(ns.db) and ns.db.chatSpeechBehind and ns.ShowSpeechBehind
			and ns.ChatWindowShown(chatFrame)) then
		PeekWindow(chatFrame, line[2], nil, line[5])
	elseif ChatUnseen(chatFrame) then
		ns.ShowSpeechBehind(line[4], line[5], line[2], line[6])
		if ns.HideOffScreenBubble then ns.HideOffScreenBubble(line[2]) end
	end
	-- (Otherwise chat is up and the line is in it. Either way it doesn't keep
	-- chat up: in a busy place the speech never stops, and chat never faded.)
end

-- Who said a line: their GUID, else their name (nil if neither can be read).
local function Speaker(line)
	local guid, author = line[6], line[5]
	if type(guid) == "string" and guid ~= "" and not (issecretvalue and issecretvalue(guid)) then
		return guid
	end
	if type(author) == "string" and not (issecretvalue and issecretvalue(author)) then
		return author
	end
end

-- Whether the line's speaker still has a bubble kept from addons up (one
-- taken as theirs a moment ago, with none gone since).
local function SpeakerBubbleUp(line, now, unreadable)
	local speaker = Speaker(line)
	local seen = speaker and bubbledSpeakers[speaker]
	if not seen then
		return false
	end
	if now - seen[1] >= SPEAKER_BUBBLE or unreadable < seen[2] then
		bubbledSpeakers[speaker] = nil
		return false
	end
	return true
end

local function NoteSpeakerBubble(line, now, unreadable)
	local speaker = Speaker(line)
	if speaker then
		bubbledSpeakers[speaker] = { now, unreadable }
	end
end

local function WatchBubbles()
	local now = GetTime()
	for i = #waiting, 1, -1 do
		local line = waiting[i]
		local unreadable = ns.UnreadableBubbles and ns.UnreadableBubbles() or 0
		if ns.IsBubbleOnScreen and ns.IsBubbleOnScreen(line[2]) then
			SpeechTrace("its bubble is on screen")
			table.remove(waiting, i)
		elseif unreadable > line[7] then
			-- (A bubble kept from addons turned up after it: taken as its own.)
			SpeechTrace("a bubble kept from addons showed up")
			NoteSpeakerBubble(line, now, unreadable)
			table.remove(waiting, i)
		elseif now >= line[3] and unreadable > 0 and SpeakerBubbleUp(line, now, unreadable) then
			SpeechTrace("its speaker's bubble kept from addons is still up")
			NoteSpeakerBubble(line, now, unreadable)
			table.remove(waiting, i)
		elseif now >= line[3] then
			table.remove(waiting, i)
			if line[8] then
				PeekWindow(line[1], line[2], nil, line[5]) -- (your own line: chat, not speech from behind you)
			else
				SpeakOrPeek(line)
			end
		end
	end
	if #waiting == 0 then
		ns.SetOnUpdate(bubbleWatch, nil)
	end
end
local OnBubbleWatch = ns.Profiled("Bubble watch", WatchBubbles)

local function PeekUnlessBubble(chatFrame, event, text, author, guid)
	-- (An emote never has a bubble: with "Show emotes" too, it shows with the
	-- off-screen bubbles while its chat window is faded, as speech does.)
	if ns.SPEECH_EMOTES and ns.SPEECH_EMOTES[event] and ns.db.chatSpeechEmotes and ns.db.chatHideBubbled
			and type(text) == "string" and not (issecretvalue and issecretvalue(text)) then
		SpeakOrPeek({ chatFrame, text, 0, event, author, guid })
		return
	end
	-- (Its kind off on the Chat bubbles page: no bubble to wait for.)
	local kind = ns.BUBBLE_KIND_OF and ns.BUBBLE_KIND_OF[event]
	if not (ns.db.chatHideBubbled and BUBBLE_SPEECH[event] and type(text) == "string" and not (issecretvalue and issecretvalue(text))
			and GetCVarBool and GetCVarBool("chatBubbles") and not (kind and ns.BubbleKindOff(kind))) then
		if BUBBLE_SPEECH[event] then
			SpeechTrace(("not waiting for a bubble (hide bubbled %s, bubbles CVar %s)"):format(
				tostring(ns.db.chatHideBubbled), tostring(GetCVar("chatBubbles"))))
		end
		PeekWindow(chatFrame, text, nil, author)
		return
	end
	waiting[#waiting + 1] = { chatFrame, text, GetTime() + BUBBLE_WAIT, event, author, guid,
		ns.UnreadableBubbles and ns.UnreadableBubbles() or 0 }
	ns.SetOnUpdate(bubbleWatch, OnBubbleWatch)
end

-- A line you typed, with Hide your messages on and its exception ticked: peeks
-- unless its bubble shows, whatever Hide speech you can see as a bubble says.
-- bubbleCVar: from TYPED_LINES.
local function PeekOwnLine(chatFrame, event, text, author, guid, bubbleCVar)
	local kind = ns.BUBBLE_KIND_OF and ns.BUBBLE_KIND_OF[event]
	if bubbleCVar == true or type(text) ~= "string" or (issecretvalue and issecretvalue(text))
			or not (GetCVarBool and GetCVarBool(bubbleCVar)) or (kind and ns.BubbleKindOff(kind)) then
		PeekWindow(chatFrame, text, nil, author)
		return
	end
	waiting[#waiting + 1] = { chatFrame, text, GetTime() + BUBBLE_WAIT, event, author, guid,
		ns.UnreadableBubbles and ns.UnreadableBubbles() or 0, true }
	ns.SetOnUpdate(bubbleWatch, OnBubbleWatch)
end

-- Whether a chat window shows a channel's line. Every window gets every
-- channel line, and the game runs the filters before it drops the line from a
-- window without that channel (ChatFrameOverrides.lua, the channelList loop
-- after ProcessMessageEventFilters): a tab with the channels taken out came
-- up for each General line, with nothing new in it (player report,
-- 2026-11-23). The game's own match: the zone channel's number, else the
-- name. Anything unreadable (no list, a secret value) counts as shown.
local function ShowsChannel(chatFrame, channelString, zoneChannelID, channelBaseName)
	local list, zones = rawget(chatFrame, "channelList"), rawget(chatFrame, "zoneChannelList")
	if type(list) ~= "table" then return true end
	local function Secret(v) return issecretvalue and issecretvalue(v) end
	if Secret(channelString) or Secret(zoneChannelID) or Secret(channelBaseName) then return true end
	local length = type(channelString) == "string" and #channelString or nil
	local zoneID = type(zoneChannelID) == "number" and zoneChannelID or 0
	local name = type(channelBaseName) == "string" and channelBaseName:upper() or nil
	for index, value in pairs(list) do
		if type(value) == "string" and (not length or length > #value) then
			if (zoneID > 0 and type(zones) == "table" and zones[index] == zoneID) or (name and value:upper() == name) then
				return true
			end
		end
	end
	return false
end
-- For the offline checks.
ns.ChatShowsChannel = ShowsChannel
-- For /cine debug chattab: the Channels row a line goes by, and whether it's on now.
function ns.ChatChannelRowNow(number, baseName, channelString)
	local name = ChannelPeekName(number, baseName, channelString)
	return name, IsChannelPeekNow(name)
end

-- Whether a peek can show nothing: true only with the chat window's row, its
-- tabs', buttons' and background's at Always with no rule (up all through
-- CineMode: nothing to bring up), no Mouseover group brought up by a chat
-- message with a member that can fade, and Show speech from behind you off
-- (it shows lines while chat is hidden with the UI too). Worked out once per
-- settings change (ns.SettingsGate): the filter runs on every chat line. (An
-- error in it: false, peeks as before.) 2026-12-03, Tools/inert-plan.md.
local ChatStaysUp = ns.SettingsGate(function()
	local db = ns.db
	if db.chatSpeechBehind then return false end
	if not ns.AlwaysTickOn("chat") or not ns.AlwaysTickOn("chatbackground") then return false end
	for _, key in ipairs(ns.CHAT_PART_ROWS or {}) do
		if not ns.AlwaysTickOn(key) then return false end
	end
	if ns.PageOn("mouseover") and ns.GetHoverGroups then
		for _, group in ipairs(ns.GetHoverGroups() or {}) do
			if not group.off and type(group.triggers) == "table" and group.triggers.chat then
				for _, member in ipairs(group.members or {}) do
					if not ns.AlwaysTickOn(member) then return false end
				end
			end
		end
	end
	return true
end)

-- An addon that replaces the chat runs the filters with a frame of its own,
-- not a chat window (Chattynator: its message frame, the game's windows
-- hidden and deaf). A support file adds a finder: fn(frame) returns the chat
-- window that frame stands for, or nil. Asked once per frame the filters
-- see (kept, weak): one table lookup a line after that.
local filterWindow = setmetatable({}, { __mode = "k" }) -- [frame] = window, or false
local filterFinders = {}
function ns.AddChatFilterFinder(fn)
	filterFinders[#filterFinders + 1] = fn
	wipe(filterWindow) -- (frames seen before it: asked again)
end
local function FilterWindow(frame)
	local window = filterWindow[frame]
	if window == nil then
		window = false
		for i = 1, #filterFinders do
			local ok, found = pcall(filterFinders[i], frame)
			if ok and type(found) == "table" then window = found break end
		end
		filterWindow[frame] = window
	end
	return window or frame
end

-- Message filters run once per chat window that gets the message, which tells
-- us which window to reveal (a channel's line: every window, see ShowsChannel).
-- Never filters anything out.
local function ChatPeekFilter(chatFrame, event, text, author, _, channelString, _, _, zoneChannelID, channelNumber,
		channelBaseName, _, _, guid)
	-- (/cine debug chattab: every call seen, Prat's stand-in frame's too. Nil otherwise.)
	if ns.chatFilterWatch then ns.chatFilterWatch(chatFrame, event, text) end
	-- (WIM runs the filters with its own table, not a chat window: nothing to peek.)
	if type(chatFrame) ~= "table" or not chatFrame.IsShown then return false end
	chatFrame = FilterWindow(chatFrame)
	if not ns.db.chatPeek or not ns.PageOn("handleChat") or ChatStaysUp() then
		if BUBBLE_SPEECH[event] then SpeechTrace("\"Show chat when a message arrives\" or the Chat page is off, or chat is up at Always") end
		return false
	end
	-- (A window without the channel never draws the line, yours included.)
	if CHANNEL_LINE[event] and not ShowsChannel(chatFrame, channelString, zoneChannelID, channelBaseName) then
		return false
	end
	local wanted
	local hiddenOwn = ns.db.chatHideOwn and (SENT_LINES[event] or IsFromPlayer(author, guid))
	local typedOwn = hiddenOwn and ns.db.chatOwnNoBubble and TYPED_LINES[event]
	if typedOwn then
		wanted = true -- (rows that are off are for other people's lines)
	elseif hiddenOwn then
		wanted = false
	elseif event == "CHAT_MSG_SYSTEM" and (ns.db.chatOwnNoBubble or not ns.db.chatHideOwn)
			and IsWhisperToNoOne(text) then
		wanted = true
	elseif QUEST_LINE_EVENTS[event] and IsPeekTypeOn("quests") and not IsFromPlayer(author, guid)
			and MentionsYourQuest(text) then
		wanted = true
	elseif CHANNEL_LINE[event] then
		wanted = IsChannelPeekNow(ChannelPeekName(channelNumber, channelBaseName, channelString))
	elseif event == "CHAT_MSG_SYSTEM" and GetTime() < ns.levelUpUntil and IsPeekTypeOn("levelup") then
		wanted = true
	elseif event == "CHAT_MSG_SYSTEM" and GetTime() < whoUntil and IsPeekTypeOn("who") then
		wanted = true
	elseif event == "CHAT_MSG_LOOT" and IsPeekTypeOn("rolls") and IsLootRollLine(text) then
		wanted = true
	elseif event == "CHAT_MSG_SYSTEM" and IsPeekTypeOn("guildmembers") and IsGuildLine(text) then
		wanted = true
	elseif event == "CHAT_MSG_SYSTEM" and IsPeekTypeOn("groupmembers") and IsGroupLine(text) then
		wanted = true
	else
		wanted = IsPeekTypeOn(EVENT_PEEK_TYPE[event])
	end
	if wanted and typedOwn then
		PeekOwnLine(chatFrame, event, text, author, guid, typedOwn)
	elseif wanted then
		PeekUnlessBubble(chatFrame, event, text, author, guid)
	elseif BUBBLE_SPEECH[event] then
		SpeechTrace(event .. " not shown here (your own line, or that message type is off on the Chat page)")
	end
	return false
end

-- For /cine debug chattab (dev copy): a line run through the peek filter as
-- the game runs it for that window.
function ns.ChatTestFilter(...) return ChatPeekFilter(...) end

-- Server announcements don't arrive as a chat event addons can filter, so
-- look at the newest lines in each chat window for ones starting with the
-- game's own (localised) "[SERVER]" prefix. Checked a few times a second
-- rather than by hooking AddMessage: hooking a game frame's methods breaks
-- the game's own calls to them ("attempt to call a nil value"). (2026-12-03:
-- hooked with hooksecurefunc, which runs after the game's own AddMessage
-- and leaves it in place, as Keep chat history's hook does, UI/ChatCopy.lua;
-- below.)
local SERVER_CHECK_INTERVAL = 0.25
local LINES_CHECKED = 10 -- newest lines looked at each check, at most
local serverWatch = {} -- [chat frame] = { newest = newest line already looked at, server = last [SERVER] line peeked for }

local function Readable(text)
	return type(text) == "string" and not (issecretvalue and issecretvalue(text))
end

local function CheckServerLines(chatFrame, watch, peekOn)
	local count = chatFrame:GetNumMessages()
	local newest
	for i = count, math.max(1, count - LINES_CHECKED + 1), -1 do
		local text = chatFrame:GetMessageInfo(i)
		if Readable(text) then
			if text == watch.newest then
				break
			end
			newest = newest or text
			local prefix = SERVER_MESSAGE_PREFIX or "[SERVER]"
			if peekOn and watch.newest ~= nil and text ~= watch.server and text:find(prefix, 1, true) then
				watch.server = text
				PeekWindow(chatFrame, text, true)
			end
		end
	end
	-- (The first check only notes where chat is up to: no peeking at old lines.)
	watch.newest = newest or watch.newest or false
end

local function WatchServerMessages()
	for i = 1, (NUM_CHAT_WINDOWS or 10) do
		local chatFrame = _G["ChatFrame" .. i]
		if chatFrame and chatFrame.GetNumMessages and chatFrame.GetMessageInfo then
			serverWatch[chatFrame] = {}
		end
	end
	if not next(serverWatch) then
		return
	end
	local watcher = CreateFrame("Frame")
	-- (Runs only while server messages peek: no loop at all otherwise. Off,
	-- where chat's up to is forgotten, so turning it on peeks at nothing old.)
	-- (On ns too: Dev/PerfTest.lua step 15 weighs one look.)
	function ns.ServerMessageLook()
		local peekOn = ns.db.chatPeek and ns.PageOn("handleChat") and IsPeekTypeOn("server")
		for chatFrame, watch in pairs(serverWatch) do
			CheckServerLines(chatFrame, watch, peekOn)
		end
	end
	-- (That look 4 times a second now only with ns.perfOld.serverHook, as
	-- before, for the bench. Else (2026-12-03, the rest sleep) each chat
	-- window's AddMessage hooked (hooksecurefunc, as Keep chat history's,
	-- UI/ChatCopy.lua: the game's own calls go on as they were; the trouble
	-- above was a method replaced): each new line, as it's added, looked at
	-- for the prefix. Every line pays one kept answer compared (the settings
	-- below, ns.SettingsGate) and, while on, one plain find; the row's place
	-- rules (IsPeekTypeOn) only for a server line. Hooked once its settings
	-- are first on (at login, or as they're turned on: SETTINGS_CHANGED),
	-- never with them off. Nothing runs between lines.)
	local function OldWay() return ns.perfOld and ns.perfOld.serverHook or false end
	ns.FeatureLoop(watcher, ns.Profiled("Server message watch", function()
		ns.ServerMessageLook()
	end), function()
		local on = OldWay() and ns.db and ns.db.chatPeek and ns.PageOn("handleChat") and not ChatStaysUp()
			and IsPeekTypeOn("server") and true or false
		-- (Forgotten only on the old way's own: the hook keeps watch.server,
		-- the last line peeked for, and forgets it as its settings go off,
		-- below. Cleared here each second, a server line said twice peeked
		-- twice: offline 2026-12-03, chatserverrestmatrix.lua.)
		if not on and OldWay() then
			for _, watch in pairs(serverWatch) do watch.newest, watch.server = nil, nil end
		end
		return on
	end, SERVER_CHECK_INTERVAL)
	local ServerOn = ns.SettingsGate(function()
		return ns.db and ns.db.chatPeek and ns.PageOn("handleChat") and not ChatStaysUp() and PEEK_ROW.server ~= nil
			and true or false
	end)
	local OnLine = ns.Profiled("Server message hook", function(chatFrame, text)
		if not ServerOn() or ns.chatRestoring or OldWay() or not Readable(text) then return end
		if not text:find(SERVER_MESSAGE_PREFIX or "[SERVER]", 1, true) then return end
		local watch = serverWatch[chatFrame]
		if not watch or text == watch.server or not IsPeekTypeOn("server") then return end
		ns.NoteLoopWake("Server message watch", "server line")
		watch.server = text
		PeekWindow(chatFrame, text, true)
	end)
	local hooked = false
	local function HookLines()
		if hooked or not ServerOn() then return end
		hooked = true
		for chatFrame in pairs(serverWatch) do
			-- (The game's own hooksecurefunc: OnLine is timed already, ns.Profiled.)
			if type(chatFrame.AddMessage) == "function" then _G.hooksecurefunc(chatFrame, "AddMessage", OnLine) end
		end
	end
	HookLines()
	ns.Listen("SETTINGS_CHANGED", function()
		HookLines()
		-- (Off: the last line peeked for forgotten, as the old look forgot
		-- it, so the same line after turning it on again peeks. Read from
		-- the settings alone, the row's Always tick and its tab: its place
		-- rules (ns.RowOnNow) not asked at every settings change.)
		if not OldWay() and not (ServerOn() and not TabOff(PEEK_TAB.server) and ns.IsPeekTypeAlways("server")) then
			for _, watch in pairs(serverWatch) do watch.server = nil end
		end
	end)
end

-- Whisper tabs (the ones the game opens for each conversation) with a whisper
-- you haven't read: the game flashes such a tab until you click it, so its
-- flash starting and stopping says when. (The tab's own "alerting" field
-- isn't set on every client.) [chat frame] = true.
local unreadWhispers = {}

local function IsWhisperTab(chatFrame)
	return chatFrame ~= nil and chatFrame.isTemporary
		and (chatFrame.chatType == "WHISPER" or chatFrame.chatType == "BN_WHISPER")
end

if FCF_StartAlertFlash and FCF_StopAlertFlash then
	hooksecurefunc("FCF_StartAlertFlash", function(chatFrame)
		if IsWhisperTab(chatFrame) then
			unreadWhispers[chatFrame] = true
		end
	end)
	-- (Also called for any tab you click, flashing or not.)
	hooksecurefunc("FCF_StopAlertFlash", function(chatFrame)
		-- (Read: what it kept up lets go now, not at the frames' safety timer.)
		if unreadWhispers[chatFrame] then ns.framesWake = "whisper read" end
		unreadWhispers[chatFrame] = nil
	end)
end

-- Whether a whisper tab is waiting to be read. Closed tabs drop out.
function ns.HasUnreadWhisper()
	for chatFrame in pairs(unreadWhispers) do
		local tab = _G[chatFrame:GetName() .. "Tab"]
		if IsWhisperTab(chatFrame) and tab and ns.Flag(tab:IsShown()) then
			return true
		end
		unreadWhispers[chatFrame] = nil
	end
	return false
end

-- LocalDefense warnings ("Dun Algaz is under attack!") also show as a title
-- where the zone name appears (the Cards page's Under attack: chatAttackAlert). The channel is told by its
-- zone channel number, which every language shares, or else its English name;
-- the game sends these with no sender, so players' lines there are skipped.
-- The same place repeats at most once every ATTACK_REPEAT seconds.
do
	local LOCAL_DEFENSE_ID = 22
	local ATTACK_REPEAT = 90
	local shownAt = {} -- [text] = GetTime() it last showed

	local function OnChannelMessage(_, _, text, _, _, channelString, _, _, zoneChannelID, _, channelBaseName,
			_, _, guid)
		if not ns.Setting("chatAttackAlert") or not Readable(text) then
			return
		end
		if guid ~= nil and not (Readable(guid) and guid == "") then
			return -- (a player, not the game)
		end
		if not (type(zoneChannelID) == "number" and not (issecretvalue and issecretvalue(zoneChannelID))
				and zoneChannelID == LOCAL_DEFENSE_ID)
			and ChannelBaseName(Readable(channelBaseName) and channelBaseName or nil,
				Readable(channelString) and channelString or nil) ~= "LocalDefense" then
			return
		end
		local now = GetTime()
		if shownAt[text] and now - shownAt[text] < ATTACK_REPEAT then
			return
		end
		shownAt[text] = now
		ns.ShowAlertTitle(text)
	end

	local frame = CreateFrame("Frame")
	frame:RegisterEvent("CHAT_MSG_CHANNEL")
	frame:SetScript("OnEvent", ns.Profiled("Attack alert", OnChannelMessage))
end

-- A chat tab's tooltip ("General Tab") without its green "<Right click for
-- Tab Settings>" line (chatHideTabHint, with the Chat page on).
-- After the game shows it, it's set again with every line but the green
-- "<...>" ones. (Our own Show, to fit it: rebuilding.)
do
	local rebuilding = false

	local function IsTabHint(fs)
		local text = fs and fs:GetText()
		if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) or not text:find("^<.*>$") then
			return false
		end
		local r, g, b = fs:GetTextColor()
		if issecretvalue and (issecretvalue(r) or issecretvalue(g) or issecretvalue(b)) then
			return false
		end
		local c = _G.GREEN_FONT_COLOR
		local gr, gg, gb = c and c.r or 0.1, c and c.g or 1, c and c.b or 0.1
		return math.abs(r - gr) < 0.03 and math.abs(g - gg) < 0.03 and math.abs(b - gb) < 0.03
	end

	-- A nameplate's tooltip: the game's locked friendly plates in dungeons
	-- (forbidden, so GetName can't be asked) and open plates' frames.
	-- (plateHideTipHint, hidden setting, on by default.)
	local function NameOf(frame)
		local ok, name = pcall(frame.GetName, frame)
		return ok and type(name) == "string" and not (issecretvalue and issecretvalue(name)) and name or nil
	end

	local function PlateOwner(owner)
		if type(owner) ~= "table" then return false, "no owner" end
		-- (Straight through pcall, not a closure made for each tooltip. 2026-12-03.)
		local okF, reachable = pcall(ns.Reachable, owner)
		if okF and not reachable then return true, "forbidden" end
		local frame = owner
		for _ = 1, 3 do
			local name = NameOf(frame)
			if name and name:find("^NamePlate") then return true, name end
			local ok, parent = pcall(frame.GetParent, frame)
			if not ok or type(parent) ~= "table" then break end
			frame = parent
		end
		return false, NameOf(owner) or "unnamed"
	end

	-- What the last tooltip with a hint line was (/cine debug tiphint).
	local last
	local skipLogged -- (a secret line left the tooltip as it is: said once a session)

	local function DropTabHint(tooltip)
		local owner = tooltip:GetOwner()
		local name = owner and NameOf(owner)
		local isTab = type(name) == "string" and name:find("^ChatFrame%d+Tab$")
			and ns.db.chatHideTabHint and ns.PageOn("handleChat")
		local isPlate, why = false, "no"
		if not isTab and ns.db.plateHideTipHint ~= false then
			isPlate, why = PlateOwner(owner)
		end
		local count = tooltip:NumLines()
		local hinted = false
		for i = 1, count do
			if IsTabHint(_G["GameTooltipTextLeft" .. i]) then hinted = true break end
		end
		if hinted then
			last = { owner = why, plate = isPlate, tab = isTab and true or false, lines = count,
				mouseover = ns.Flag(UnitExists("mouseover")), result = "not ours" }
		end
		if not (isTab or isPlate) then
			return
		end
		if last and hinted then last.result = "kept (a line couldn't be copied)" end
		local keep, dropped = {}, false
		for i = 1, count do
			local fs = _G["GameTooltipTextLeft" .. i]
			if IsTabHint(fs) then
				dropped = true
			else
				local text = fs and fs:GetText()
				-- (A secret line can't be copied or searched: left as it is. A type check lets
				-- one through, and the :find below errored on it. 2026-12-16.)
				if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then
					if not skipLogged and type(text) == "string" then
						skipLogged = true
						ns.Log("safety", "Tooltip hint removal: a secret tooltip line was left as it is (once a session)")
					end
					return
				end
				keep[#keep + 1] = { text, fs:GetTextColor() }
			end
		end
		-- (Blank spacer lines left at the bottom go too.)
		while #keep > 1 and not keep[#keep][1]:find("%S") do
			keep[#keep] = nil
		end
		if not dropped or #keep == 0 then
			return
		end
		tooltip:SetText(keep[1][1], keep[1][2], keep[1][3], keep[1][4])
		for i = 2, #keep do
			local line = keep[i]
			tooltip:AddLine(line[1], line[2], line[3], line[4], true)
		end
		tooltip:Show()
		if last and hinted then last.result = "dropped" end
	end

	hooksecurefunc(GameTooltip, "Show", function(tooltip)
		-- (Neither hint taken out: nothing to do, not even the lines read.
		-- Two lookups, on every tooltip shown. 2026-12-03, Tools/inert-plan.md.)
		local db = ns.db
		if rebuilding or not db
				or (db.plateHideTipHint == false and not (db.chatHideTabHint and ns.PageOn("handleChat"))) then
			return
		end
		rebuilding = true
		local ok, err = pcall(DropTabHint, tooltip)
		if not ok and last then last.result = "error: " .. tostring(err) end
		rebuilding = false
	end)

	-- /cine debug tiphint: the last tooltip that had a green "<...>" line.
	function ns.TipHintDebug()
		ns.Print(("tiphint: setting plateHideTipHint %s, chatHideTabHint %s, in combat %s, client %s"):format(
			tostring(ns.db.plateHideTipHint ~= false), tostring(ns.db.chatHideTabHint),
			tostring(InCombatLockdown()), ns.isRetail and "retail" or "classic/Forever"))
		if not last then
			ns.Print("tiphint: no tooltip with a hint line seen since /reload (hover the NPC's plate first)")
			return
		end
		ns.Print(("tiphint: owner %s, plate %s, chat tab %s, %d lines, mouseover unit %s -> %s"):format(
			tostring(last.owner), tostring(last.plate), tostring(last.tab), last.lines,
			tostring(last.mouseover), tostring(last.result)))
	end
end

function ns.RegisterChatPeek()
	local addFilter = ChatFrame_AddMessageEventFilter
		or (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
	if not addFilter then
		return
	end
	for _, event in ipairs(CHAT_PEEK_EVENTS) do
		addFilter(event, ns.Profiled("Chat filter", ChatPeekFilter))
	end
	WatchServerMessages()
end
