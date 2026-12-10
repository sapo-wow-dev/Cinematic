-- A French client's channel lines on a docked tab of their own (support
-- case 2026-12-10: a "spam" tab with Général, Commerce, DéfenseLocale and
-- CommerceLocal, selected, and lines not bringing chat up). Each real-shaped
-- line goes through the game's chat filter (ChatPeekFilter, UI/Chat.lua) for
-- that tab: it must match the tab (ShowsChannel), find its row by the
-- GetChannelList name, and reach the peek. A channel name with accents and a
-- " - <zone or language>" suffix, as the client sends them.
--   python -I Tools/offline/run.py Tools/offline/chatchannelsfr.lua [forever|retail] < /dev/null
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
local Filter = Upvalue(ns.ChatTestFilter, "ChatPeekFilter")
local index
if Filter then index = select(2, Upvalue(Filter, "PeekUnlessBubble")) end
if not index then
	print("FAIL: ChatPeekFilter or its PeekUnlessBubble not found")
	os.exit(1)
end
local peeks = 0
debug.setupvalue(Filter, index, function() peeks = peeks + 1 end)
_G.GetChannelList = function() return 1, "Général", false, 2, "Commerce", false, 3, "DéfenseLocale", false,
	4, "CommerceLocal", false, 5, "CommerceLocal", false end

local spam = wow.CreateFrame("Frame", "FrenchSpamTab")
spam.channelList = { "Général", "Commerce", "DéfenseLocale", "CommerceLocal", "CommerceLocal" }
spam.zoneChannelList = { 1, 2, 22, 42, 46 }
db.handleFrames, db.handleChat, db.chatPeek = true, true, true
db.chatHideOwn, db.chatHideBubbled = false, false
for _, n in ipairs(spam.channelList) do db.chatPeekChannelList[n] = true end

-- { channel string, zone id, number, base name as sent }
local LINES = {
	{ "1. Général - Marche de l'Ouest", 1, 1, "Général - Marche de l'Ouest" },
	{ "2. Commerce - Français 32", 2, 2, "Commerce - Français 32" },
	{ "2. Commerce", 2, 2, "Commerce" },
	{ "3. DéfenseLocale - Forgefer", 22, 3, "DéfenseLocale - Forgefer" },
	{ "4. CommerceLocal - Forgefer", 42, 4, "CommerceLocal - Forgefer" },
	-- (As the game sent it in run q3fc2: the row is "CommerceLocal", the line
	-- says "Commerce (local)", so only the number finds the row.)
	{ "5. Commerce (local) - Forgefer", 46, 5, "Commerce (local) - Forgefer" },
}
for _, l in ipairs(LINES) do
	peeks = 0
	local shows = ns.ChatShowsChannel(spam, l[1], l[2], l[4])
	Filter(spam, "CHAT_MSG_CHANNEL", "WTS stuff", "Someone-Realm", "", l[1], "", "", l[2], l[3], l[4], 0, 0,
		"Player-1-00000001")
	local ok = shows and peeks > 0
	print(("%s  %-32s shows %-5s peek %s"):format(ok and "PASS" or "FAIL", l[1], tostring(shows), tostring(peeks > 0)))
	if not ok then problems[#problems + 1] = l[1] end
end
print(#problems == 0 and "all French channel lines reach the peek" or (#problems .. " line(s) didn't"))
os.exit(#problems == 0 and 0 or 1)
