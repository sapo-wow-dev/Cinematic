-- A community's lines (support case 2026-12-16: communities ticked Always on the
-- Chat page's Channels tab, chat never came up when someone wrote). The game sends
-- them as CHAT_MSG_COMMUNITIES_CHANNEL, not CHAT_MSG_CHANNEL, with the same
-- arguments and the same window match (ChatFrameOverrides.lua). Checks that
--   1. the peek filter is registered for that event,
--   2. a community line on a window that has it reaches the peek with its Always tick on,
--   3. ...and not with the tick off, nor on a window without that community,
--   4. a plain channel line (General) still does as before.
--   python -I Tools/offline/run.py Tools/offline/chatcommunities.lua [forever|retail] < /dev/null
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db

local function Upvalue(fn, name)
	for i = 1, 200 do
		local key, value = debug.getupvalue(fn, i)
		if not key then return end
		if key == name then return value, i end
	end
end
local problems = {}
local function Check(ok, what)
	print((ok and "PASS  " or "FAIL  ") .. what)
	if not ok then problems[#problems + 1] = what end
end

-- 1. Registered for both events.
local registered = {}
local oldAdd = _G.ChatFrame_AddMessageEventFilter
_G.ChatFrame_AddMessageEventFilter = function(event) registered[event] = true end
if _G.ChatFrameUtil then _G.ChatFrameUtil.AddMessageEventFilter = nil end
pcall(ns.RegisterChatPeek)
_G.ChatFrame_AddMessageEventFilter = oldAdd
Check(registered.CHAT_MSG_COMMUNITIES_CHANNEL == true, "peek filter registered for CHAT_MSG_COMMUNITIES_CHANNEL")
Check(registered.CHAT_MSG_CHANNEL == true, "peek filter still registered for CHAT_MSG_CHANNEL")

local Filter = Upvalue(ns.ChatTestFilter, "ChatPeekFilter")
local index
if Filter then index = select(2, Upvalue(Filter, "PeekUnlessBubble")) end
if not index then
	print("FAIL: ChatPeekFilter or its PeekUnlessBubble not found")
	os.exit(1)
end
local peeks = 0
debug.setupvalue(Filter, index, function() peeks = peeks + 1 end)

local COMMUNITY = "Community:2163831900:1"
_G.GetChannelList = function() return 1, "General", false, 2, "Trade", false, 3, COMMUNITY, false end

local window = wow.CreateFrame("Frame", "CommunityTab")
window.channelList = { "General", "Trade", COMMUNITY }
window.zoneChannelList = { 1, 2, 0 }
local other = wow.CreateFrame("Frame", "NoCommunityTab")
other.channelList = { "General" }
other.zoneChannelList = { 1 }
db.handleFrames, db.handleChat, db.chatPeek = true, true, true
db.chatHideOwn, db.chatHideBubbled = false, false

local function Community(frame)
	peeks = 0
	-- (The channel string "3. Community:..." is a GUESS at the real line's shape: the game's own
	-- match needs it longer than the name, so it must be numbered like a channel's. The in-game
	-- run proves the real one.)
	Filter(frame, "CHAT_MSG_COMMUNITIES_CHANNEL", "hello", "Someone-Realm", "", "3. " .. COMMUNITY, "", "", 0, 3, COMMUNITY,
		0, 0, "Player-1-00000001")
	return peeks > 0
end

-- 2. Tick on: the line brings chat up.
db.chatPeekChannelList[COMMUNITY] = true
Check(Community(window), "community line, tick on, window has it: peeks")
-- 3. Tick off, or a window that doesn't have the community.
db.chatPeekChannelList[COMMUNITY] = false
Check(not Community(window), "community line, tick off: no peek")
db.chatPeekChannelList[COMMUNITY] = true
Check(not Community(other), "community line, window without it: no peek")

-- 4. General, as before.
db.chatPeekChannelList.General = true
peeks = 0
Filter(window, "CHAT_MSG_CHANNEL", "hi", "Someone-Realm", "", "1. General - Elwynn Forest", "", "", 1, 1,
	"General - Elwynn Forest", 0, 0, "Player-1-00000001")
Check(peeks > 0, "General line still peeks")

print(#problems == 0 and "community lines reach the peek" or (#problems .. " check(s) failed"))
os.exit(#problems == 0 and 0 or 1)
