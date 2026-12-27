-- The Chat Bubbles page and speech from behind you, gone 2026-12-26: whatever that page saved, a player's own two game
-- options are back a frame after one login and stay; nothing is written for one who had none saved; no loop is left. Their
-- look (Style > Chat Bubbles), gone 2026-12-27: a player who had one, or picks a theme, sees the game's bubbles with
-- nothing of ours on them; what they'd set stays saved. Both clients, one login a run:
--   python -I Tools/offline/run.py Tools/offline/bubblesgonematrix.lua [forever|retail] [none]
-- luacheck: ignore 111 112 113 121 122 143
local client, none = arg and arg[1] or "forever", arg and arg[2] == "none"
local timers, writes = {}, {}
local touched = 0 -- (every call that changes the bubble on screen)
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { delay, fn } end
	-- (As the page left a player: the game's option written over, theirs kept.)
	CinematicDB = { handleBubbles = true, chatSpeechBehind = true, chatHideBubbled = false,
		styleGeneral = true, bubblesStyle = true, bubblesBack = "dark", bubblesTextScale = 1.5,
		savedCVars = not none and { chatBubbles = "0", chatBubblesParty = "1" } or {} }
	local get, set = GetCVar, SetCVar
	local own = { chatBubbles = "1", chatBubblesParty = "0" }
	GetCVar = function(name) return own[name] or get(name) end
	SetCVar = function(name, value, ...)
		if not own[name] then return set(name, value, ...) end
		own[name] = tostring(value)
		writes[#writes + 1] = name .. "=" .. tostring(value)
	end
	C_CVar = C_CVar or {}
	C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
end)
local fails = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then fails = fails + 1 end
end
local function RunTimers()
	local now = timers
	timers = {}
	for _, each in ipairs(now) do pcall(each[2]) end
end
for _ = 1, 4 do RunTimers() end
if none then
	Check(#writes == 0, "none saved: neither option written (" .. table.concat(writes, ", ") .. ")")
	Check(GetCVar("chatBubbles") == "1" and GetCVar("chatBubblesParty") == "0", "none saved: the options as they were")
else
	Check(GetCVar("chatBubbles") == "0" and GetCVar("chatBubblesParty") == "1", ("yours are back: %s, %s"):format(
		tostring(GetCVar("chatBubbles")), tostring(GetCVar("chatBubblesParty"))))
	Check(ns.db.savedCVars.chatBubbles == nil and ns.db.savedCVars.chatBubblesParty == nil, "none kept by us any more")
	Check(#writes == 2, "each written once: " .. table.concat(writes, ", "))
end
-- Then it's yours: changed in the game's options, a later settings change or profile pass leaves it.
local count = #writes
SetCVar("chatBubbles", "1")
if ns.Refresh then ns.Refresh() end
for _ = 1, 4 do RunTimers() end
Check(GetCVar("chatBubbles") == "1" and #writes == count + 1, "changed by you after: it stays")
Check(ns.ApplyBubbles == nil and ns.CreateBubblesPage == nil, "the page and its loop are gone")
Check(ns.SHOW_PAGES["HUD:chat"] ~= nil and ns.PageOnScreen ~= nil, "Chat's page is there")
for _, old in ipairs({ "Chat bubbles", "Bubble Style" }) do
	ns.OpenOptions("Audio")
	ns.OpenOptions(old)
	Check(ns.PageOnScreen("HUD:chat"), old .. ": the old page's name opens Chat")
end
-- The look: a line said with a bubble up, then a theme picked and another line.
local bubble = CreateFrame("Frame", nil, WorldFrame)
local inside = CreateFrame("Frame", nil, bubble)
local words = inside:CreateFontString(nil, "ARTWORK")
rawset(words, "GetText", function() return "Hello there" end)
rawset(bubble, "GetChildren", function() return inside end)
rawset(inside, "GetRegions", function() return words end)
for _, part in ipairs({ bubble, inside, words }) do
	for _, name in ipairs({ "SetAlpha", "SetFont", "SetFontObject", "SetTextScale", "SetScale", "SetVertexColor",
		"SetShadowColor", "SetShadowOffset", "CreateTexture", "Hide" }) do
		rawset(part, name, function() touched = touched + 1 end)
	end
end
rawset(_G, "C_ChatBubbles", { GetAllChatBubbles = function() return { bubble } end })
local wow = ns.wow or _G.wow
for _, theme in ipairs({ "none", "codex", "sunset" }) do
	if theme ~= "none" and ns.ApplyStyleTheme then ns.ApplyStyleTheme(theme, true) end
	if wow and wow.Fire then wow.Fire("CHAT_MSG_SAY", "Hello there", "Player") end
	for _ = 1, 4 do RunTimers() end
	Check(touched == 0, ("a bubble up, theme %s: nothing of ours on it (%d changes)"):format(theme, touched))
end
Check(ns.BubbleSays(bubble, "Hello there"), "chat's check still reads a bubble's words")
Check(ns.db.bubblesBack == "dark" and ns.db.bubblesTextScale == 1.5, "what they'd set is still saved")
Check(ns.RefreshBubbleStyle == nil and ns.CreateBubbleStylePanel == nil and not ns.STYLE_PAGES["Bubble Style"], "the look and its page are gone")
for _, part in ipairs(ns.THEME_PARTS) do if part == "Bubbles" then Check(false, "a theme still has a Bubbles part") end end
for _, key in ipairs(ns.StyleThemeSettingKeys()) do
	if key:find("^bubbles") then Check(false, "a theme still writes " .. key) end
end
print(fails == 0 and "ALL PASS" or fails .. " FAILED")
if fails > 0 then os.exit(1) end
