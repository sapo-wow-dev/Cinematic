-- Chat Style (Style/ChatStyle.lua) on stand-in chat windows: each channel name choice on every kind of line and back to
-- the full names; what must stay whole (a zone notice, a locked line, the combat log, a line something else wrote since);
-- the background, tabs and letters on and back as they were; nothing hooked or written while it changes nothing; another
-- chat addon's; what a line costs.
--   python -I Tools/offline/many.py --clients chatstyle
-- arg 2: kit (Dev/ChatStyleTest.lua's window steps, in pretend time)
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 432 631
local client = arg and arg[1] or "forever"
local fails, tried = 0, 0
local function Check(ok, text, more)
	tried = tried + 1
	if not ok then fails = fails + 1 print("FAIL " .. text .. (more ~= nil and " (" .. tostring(more) .. ")" or "")) end
end

local PARTS = { "Background", "TopLeftTexture", "BottomLeftTexture", "TopRightTexture", "BottomRightTexture", "LeftTexture",
	"RightTexture", "BottomTexture", "TopTexture" }
local TAB = { "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight", "HighlightLeft", "HighlightMiddle", "HighlightRight" }
local writes, hooks, timers = 0, 0, {}
local SECRET = "|Hchannel:channel:2|h[2. Trade - City]|h [Xal]: locked"
-- A window as the game's code holds one: its lines newest first, its font an object of its own.
local function Texture(file)
	local t = { file = file, alpha = 1 }
	function t:GetTexture() return self.file end
	function t:SetTexture(to) writes = writes + 1 self.file = to end
	function t:SetTextureSliceMargins(cut) self.slice = cut end
	function t:ClearTextureSlice() self.slice = nil end
	function t:SetAlpha(to) writes = writes + 1 self.alpha = to end
	function t:GetAlpha() return self.alpha end
	function t:GetParent() return { GetEffectiveAlpha = function() return ns_cine and 0 or 1 end } end
	return t
end
local function Window(id, ns)
	local name = "ChatFrame" .. id
	local w = { name = name, isDocked = id, shown = true, dirty = 0, font = { "Fonts\\ARIALN.TTF", 14, "" }, shadow = { 1, -1, 0, 0, 0, 1 } }
	local list = {}
	w.historyBuffer = { GetNumElements = function() return #list end, GetEntryAtIndex = function(_, i) return list[#list - i + 1] end }
	w.list = list
	function w:AddMessage(message, r, g, b) list[#list + 1] = { message = message, r = r, g = g, b = b, timestamp = #list } end
	function w:MarkDisplayDirty() self.dirty = self.dirty + 1 end
	function w:IsShown() return self.shown end
	function w:GetName() return name end
	function w:GetScript() return function() end end
	function w:GetObjectType() return "ScrollingMessageFrame" end
	function w:GetID() return id end
	function w:GetFont() return self.font[1], self.font[2], self.font[3] end
	function w:SetFont(file, size, flags) writes = writes + 1 self.font, self.family = { file, size, flags }, nil end
	function w:SetFontObject(object)
		writes = writes + 1
		self.family = object.members and object or nil
		self.font = object.members and { object.members[1].file, object.members[1].height, object.members[1].flags } or { "Fonts\\ARIALN.TTF", 14, "" }
		if not object.members then self.shadow = { 1, -1, 0, 0, 0, 1 } end
	end
	-- (A family's own alignment: the middle, no indent, till it's told.)
	function w:GetJustifyH() if self.family then return self.family.justify or "CENTER" end return "LEFT" end
	function w:GetIndentedWordWrap() if self.family then return self.family.indent or false end return true end
	function w:GetShadowOffset() return self.shadow[1], self.shadow[2] end
	function w:GetShadowColor() return self.shadow[3], self.shadow[4], self.shadow[5], self.shadow[6] end
	function w:SetShadowOffset(x, y) self.shadow[1], self.shadow[2] = x, y end
	function w:SetShadowColor(r, g, b, a) self.shadow[3], self.shadow[4], self.shadow[5], self.shadow[6] = r, g, b, a end
	for _, part in ipairs(PARTS) do _G[name .. part] = Texture("art:" .. part) end
	local tab = { words = { color = { 1, 0.82, 0 } } }
	for _, part in ipairs(TAB) do tab[part] = Texture("tab:" .. part) end
	function tab.words:SetTextColor(r, g, b) self.color = { r, g, b } end
	function tab:GetFontString() return self.words end
	function tab:CreateTexture()
		local line = Texture()
		function line:SetHeight() end
		function line:SetPoint() end
		function line:SetShown(on) self.shown = on end
		function line:IsShown() return self.shown and true or false end
		function line:Hide() self.shown = false end
		function line:SetColorTexture(r, g, b) self.color = { r, g, b } end
		return line
	end
	_G[name], _G[name .. "Tab"] = w, tab
	return w, tab
end

local selected
local ns, wow = dofile("Tools/offline/load.lua")(client, arg and arg[2] == "kit" and "CinematicDev.toc" or "Cinematic.toc", function()
	CHAT_FRAMES = { "ChatFrame1", "ChatFrame2", "ChatFrame3" }
	CHAT_FRAME_TEXTURES = PARTS
	NUM_CHAT_WINDOWS = 0 -- (the Chat page's own hooks: not what's checked)
	for id = 1, 3 do Window(id) end
	selected = ChatFrame1
	GENERAL_CHAT_DOCK = {}
	FCFDock_GetSelectedWindow = function() return selected end
	NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 }
	CHAT_RAID_LEADER_GET = "|Hchannel:RAID|h[Raid Leader]|h %s: "
	ChatFontNormal = { GetFontObjectForAlphabet = function() end }
	FCFTab_UpdateColors = function(tab)
		local c = tab.selectedColorTable or NORMAL_FONT_COLOR
		tab.words:SetTextColor(c.r, c.g, c.b)
	end
	FCF_SetChatWindowFontSize = function(_, w, size) local file, _, flags = w:GetFont() w:SetFont(file, size, flags) end
	FCF_OpenTemporaryWindow = function()
		CHAT_FRAMES[#CHAT_FRAMES + 1] = "ChatFrame11"
		return (Window(11))
	end
	CreateFontFamily = function(_, members) return { members = members, SetShadowOffset = function() end, SetShadowColor = function() end,
		SetJustifyH = function(self, to) self.justify = to end, SetIndentedWordWrap = function(self, to) self.indent = to end,
		GetFontObjectForAlphabet = function() end } end
	issecretvalue = function(v) return v == SECRET end
	hooksecurefunc = function(object, name, fn)
		if type(object) == "string" then object, name, fn = _G, object, name end
		local before = object[name]
		if type(object.name) == "string" and object.name:find("^ChatFrame") then hooks = hooks + 1 end
		object[name] = function(...)
			local got = { before(...) }
			fn(...)
			return unpack(got)
		end
	end
end)
C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
local function Tick() local due = timers timers = {} for _, fn in ipairs(due) do fn() end end
local db, one, two = ns.GetDB(), ChatFrame1, ChatFrame2
C_ChatInfo = C_ChatInfo or {}
local zones = { ["4"] = 2 } -- (channel 4: a Trade by another name, as other languages have it)
C_ChatInfo.GetChannelInfoFromIdentifier = function(id) return zones[id] and { zoneChannelID = zones[id] } or nil end
ns.StyleFontFile = function(value) return value ~= "game" and "Fonts\\Marcellus-Ours.ttf" or nil end
db.styleGeneral, db.showInChat = true, true
local function Set(key, value)
	db[key] = value
	ns.BumpSettings()
	ns.RefreshChatStyle()
end

-- The in-game test's own window steps (Dev/ChatStyleTest.lua), in pretend time.
if arg and arg[2] == "kit" then
	local now, due = 1000, {}
	GetTime = function() return now end
	debugprofilestop = function() return os.clock() * 1000 end
	C_Timer.After = function(delay, fn) due[#due + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { at = now + every, every = every, fn = fn, Cancel = function(self) self.off = true end }
		due[#due + 1] = t
		return t
	end
	Screenshot = function() end
	debugstack = function() return "" end
	StaticPopup_Visible, StaticPopup_Hide = function() end, function() end
	ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
	local fight = false
	ns.IsCineModeOn = function() return ns_cine end
	Cinematic_ToggleCineMode = function() ns_cine = not ns_cine ns.lastCinematic = ns_cine end
	ns.lastCinematic, ns.noRealLayout, ns_cine = false, true, false
	ns.ChatTestAlpha = function() return ns_cine and 0 or 1 end
	ns.ChatTestPeek = function() end
	ns.ChatCopyState = function() return { shown = true, line = one.list[#one.list].message } end
	InCombatLockdown = function() return fight end
	GetChannelList = function() return 1, "General", false, 2, "Trade", false end
	FCFDock_SelectWindow = function(_, w)
		selected = w
		for id = 1, 3 do FCFTab_UpdateColors(_G["ChatFrame" .. id .. "Tab"], w == _G["ChatFrame" .. id]) end
	end
	C_ChatInfo.SendChatMessage = function() FCF_OpenTemporaryWindow().isTemporary = true ChatFrame11.chatType = "WHISPER" one:AddMessage("To [Me]: Cinetest hello") end
	ns.HandleSlash("debug chatstyle 3 4 5 6 7 8 9 10 11")
	local log, done, began
	for _ = 1, 8000 do
		now = now + 0.05
		for i = #due, 1, -1 do
			local t = due[i]
			if t.off then table.remove(due, i)
			elseif t.at <= now then
				if t.every then t.at = now + t.every else table.remove(due, i) end
				t.fn(t)
			end
		end
		log = CinematicDB.chatStyleTestLog
		-- (Step 11: into a fight a while after it asks, out of it 8 s on.)
		if not began then
			for _, each in ipairs(log or {}) do if each:find("need fight: not yet", 1, true) then began = now end end
		else
			fight = now > began + 3 and now < began + 11
		end
		for _, each in ipairs(log or {}) do done = done or each:find("DONE: ", 1, true) and each end
		if done then break end
	end
	for _, each in ipairs(log or {}) do if not each:find("  set ", 1, true) then print("  | " .. each:sub(1, 260)) end end
	Check(done and done:find(" 0 fail", 1, true) and done:find("errors +0", 1, true), "the in-game test's window steps finish, nothing failed", tostring(done))
	print(("%s chatstyle %s kit: %d tried, %d failed"):format(fails == 0 and "PASS" or "FAIL", client, tried, fails))
	if fails > 0 then os.exit(1) end
	return
end

-- { the line, name, letter, number, none } (nil: stays whole)
local G, T = "|Hchannel:channel:1|h[", "|Hchannel:channel:2|h["
local LINES = {
	{ G .. "1. General - Wetlands]|h [Ana]: hi", G .. "General]|h [Ana]: hi", G .. "Gen]|h [Ana]: hi", G .. "1]|h [Ana]: hi", "[Ana]: hi" },
	{ "14:05 " .. T .. "2. Trade - City]|h [Bo]: wts", "14:05 " .. T .. "Trade]|h [Bo]: wts", "14:05 " .. T .. "T]|h [Bo]: wts",
		"14:05 " .. T .. "2]|h [Bo]: wts", "14:05 [Bo]: wts" },
	{ "|cff999999[2:05 PM]|r " .. T .. "2. Trade - City]|h [Bo]: old", "|cff999999[2:05 PM]|r " .. T .. "Trade]|h [Bo]: old",
		"|cff999999[2:05 PM]|r " .. T .. "T]|h [Bo]: old", "|cff999999[2:05 PM]|r " .. T .. "2]|h [Bo]: old", "|cff999999[2:05 PM]|r [Bo]: old" },
	{ "|Hchannel:channel:3|h[3. LocalDefense - Wetlands]|h [Cy]: a", "|Hchannel:channel:3|h[LocalDefense]|h [Cy]: a",
		"|Hchannel:channel:3|h[LD]|h [Cy]: a", "|Hchannel:channel:3|h[3]|h [Cy]: a", "[Cy]: a" },
	{ "|Hchannel:channel:4|h[4. Commerce - Capitale]|h [Di]: b", "|Hchannel:channel:4|h[Commerce]|h [Di]: b",
		"|Hchannel:channel:4|h[T]|h [Di]: b", "|Hchannel:channel:4|h[4]|h [Di]: b", "[Di]: b" },
	{ "|Hchannel:channel:6|h[6. mychannel]|h [Ed]: c", "|Hchannel:channel:6|h[mychannel]|h [Ed]: c", "|Hchannel:channel:6|h[6]|h [Ed]: c",
		"|Hchannel:channel:6|h[6]|h [Ed]: c", "[Ed]: c" },
	{ "|Hchannel:GUILD|h[Guild]|h [Fi]: d", "|Hchannel:GUILD|h[Guild]|h [Fi]: d", "|Hchannel:GUILD|h[G]|h [Fi]: d", "|Hchannel:GUILD|h[G]|h [Fi]: d", "[Fi]: d" },
	{ "|Hchannel:RAID|h[Raid Leader]|h [Gy]: e", "|Hchannel:RAID|h[Raid Leader]|h [Gy]: e", "|Hchannel:RAID|h[RL]|h [Gy]: e",
		"|Hchannel:RAID|h[RL]|h [Gy]: e", "[Gy]: e" },
	{ "|Hchannel:GUILD|h[Guilde]|h [Fi]: 100 % %d", "|Hchannel:GUILD|h[Guilde]|h [Fi]: 100 % %d", "|Hchannel:GUILD|h[G]|h [Fi]: 100 % %d",
		"|Hchannel:GUILD|h[G]|h [Fi]: 100 % %d", "[Fi]: 100 % %d" },
	{ "Changed Channel: " .. G .. "1. General - Wetlands]|h" }, { "[Hal] whispers: see |Hchannel:channel:1|h[1. General]|h" },
	{ "[Ida] says: 12:30?" }, { "" }, { SECRET },
}
local MODES = { "name", "letter", "number", "none" }
local function Lines(w, column, label)
	for i, line in ipairs(LINES) do
		local want, is = line[column] or line[1], w.list[i].message
		Check(is == want, label .. ", line " .. i, is)
	end
end
local function Add(w) for _, line in ipairs(LINES) do w:AddMessage(line[1], 1, 0.75, 0.75) end end

-- On, nothing changed: nothing hooked, nothing written.
writes, hooks = 0, 0
Set("chatStyle", true)
Check(hooks == 0 and writes == 0 and not ns.ChatStyleLive(), "on but unchanged: no hook, no write", hooks .. ", " .. writes)
Add(one)
Lines(one, 1, "unchanged")
-- Old lines change with the setting, new ones as they come, all back again; from each choice to each.
for i, mode in ipairs(MODES) do
	Set("chatLookNames", mode)
	Lines(one, i + 1, mode .. ", lines there already")
	local times = {}
	for n, entry in ipairs(one.list) do times[n] = entry.timestamp end
	wipe(one.list)
	Add(one)
	Lines(one, i + 1, mode .. ", new lines")
	for _, other in ipairs(MODES) do Set("chatLookNames", other) end
	Set("chatLookNames", mode)
	Lines(one, i + 1, mode .. ", through the others and back")
	for n, entry in ipairs(one.list) do Check(entry.timestamp == times[n], mode .. ": a line keeps its time", n) end
end
Check(one.dirty > 0, "the window is drawn again")
Set("chatLookNames", "full")
Lines(one, 1, "full again")
Set("chatLookNames", "letter")
Set("chatStyle", false)
Lines(one, 1, "the page off")
one:AddMessage(LINES[1][1])
Check(one.list[#one.list].message == LINES[1][1], "off: a new line stays whole")
Set("chatStyle", true)
-- The combat log, a window not open, a line something else wrote.
two:AddMessage(LINES[1][1])
Set("chatLookNames", "name")
Check(two.list[1].message == LINES[1][1], "the combat log is left alone", two.list[1].message)
ChatFrame3.isDocked, ChatFrame3.shown = nil, false
ChatFrame3:AddMessage(LINES[1][1])
Check(ChatFrame3.list[1].message == LINES[1][1], "a window that isn't open: left as the game fills it")
one.list[1].message = "someone else's"
Set("chatLookNames", "full")
Check(one.list[1].message == "someone else's", "a line written by something else since: left alone")
-- Our links still say what they're for.
Check(ns.ChatShortTag("|Hchannel:channel:2|h[2. Trade - City]|h ", "letter"):find("^|Hchannel:channel:2|h"), "the short tag is the same link")

-- The background.
for _, back in ipairs({ "soft", "round", "none", "game" }) do
	Set("chatLookBack", back)
	local main, edge = _G.ChatFrame1Background, _G.ChatFrame1LeftTexture
	local want = back == "game" and "art:Background" or ns.CHAT_BACKS[back] or nil
	Check(main.file == want, back .. ": the background", main.file)
	Check(edge.file == (back == "game" and "art:LeftTexture" or nil), back .. ": its edges", edge.file)
	Check((main.slice ~= nil) == (back == "round"), back .. ": corners kept their size only for Rounded", main.slice)
	Check(main.alpha == 1, back .. ": its opacity is never ours", main.alpha)
end

-- The tabs.
local tab, other = ChatFrame1Tab, ChatFrame3Tab
Set("chatLookTabs", "plain")
local state = ns.ChatStyleState()
local function Hidden(t) for _, part in ipairs(TAB) do if t[part].alpha ~= 0 then return false end end return true end
Check(Hidden(tab) and Hidden(other), "plain: no tab art")
ChatFrame3.isDocked = 3
FCFTab_UpdateColors(tab, true) FCFTab_UpdateColors(other, false)
Check(state.tabLines[tab].shown and not state.tabLines[other].shown, "plain: a line under the picked tab alone")
Check(tab.words.color[3] == 1 and other.words.color[1] < 0.8, "plain: the picked one white, the rest grey")
selected = ChatFrame3
FCFTab_UpdateColors(tab, false) FCFTab_UpdateColors(other, true)
Check(state.tabLines[other].shown and not state.tabLines[tab].shown, "plain: the line follows the picked tab")
other.selectedColorTable = { r = 1, g = 0.5, b = 1 }
FCFTab_UpdateColors(other, true)
Check(other.words.color[2] == 0.5 and state.tabLines[other].color[2] == 0.5, "plain: a whisper's tab keeps its color")
Set("chatLookTabs", "game")
Check(tab.Left.alpha == 1 and tab.HighlightRight.alpha == 1 and not state.tabLines[other].shown, "the game's tabs again")
Check(tab.words.color[2] == 0.82 and other.words.color[2] == 0.5, "...with the game's word colors")
FCFTab_UpdateColors(tab, true)
Check(not state.tabLines[tab].shown, "...and no line comes back")

-- The letters: a font of ours, put on again after the game sets a size; all of it back.
Set("chatLookFont", "ours")
Check(one.family and one.font[1] == "Fonts\\Marcellus-Ours.ttf" and one.font[2] == 14, "a font: a family at the game's size", one.font[1])
Check(one.family and #one.family.members == 5 and one.family.members[2].file ~= "Fonts\\Marcellus-Ours.ttf", "...the other alphabets the game's")
Check(one:GetJustifyH() == "LEFT" and one:GetIndentedWordWrap(), "...from the left, a second row indented, as the game's")
Check(ns.ChatFontFamily(one) == one.family, "...and our copy of a line gets the same")
FCF_SetChatWindowFontSize(nil, one, 20)
Check(not one.family, "(the game's size sets a plain file)")
Tick()
Check(one.family and one.font[2] == 20, "the game's size, ours again after it", one.font[2])
Set("chatLookFont", "game")
Set("chatLookOutline", 2) Set("chatLookShadow", "none")
Check(one.font[1] == "Fonts\\ARIALN.TTF" and one.font[3] == "THICKOUTLINE" and one.font[2] == 20 and one.shadow[1] == 0, "outline and no shadow on the game's font", one.font[3])
Set("chatLookOutline", 0) Set("chatLookShadow", "on")
Check(one.font[1] == "Fonts\\ARIALN.TTF" and one.font[3] == "" and one.font[2] == 20 and one.shadow[1] == 1 and ns.ChatFontFamily(one) == nil, "all the game's again")
writes = 0
FCF_SetChatWindowFontSize(nil, one, 14)
Tick()
Check(writes == 1, "...and we no longer follow its size", writes)

-- A whisper's own window, made later.
Set("chatLookBack", "round") Set("chatLookTabs", "plain") Set("chatLookNames", "letter") Set("chatLookFont", "ours")
FCF_OpenTemporaryWindow()
Tick()
Check(ChatFrame11Background.file == ns.CHAT_BACKS.round and ChatFrame11Tab.Left.alpha == 0 and ChatFrame11.family, "a whisper's own window is dressed")
ChatFrame11:AddMessage(LINES[7][1])
Check(ChatFrame11.list[1].message == LINES[7][3], "...its lines too", ChatFrame11.list[1].message)
-- Another chat addon: all of it stands aside.
local up = ns.AddonUp
ns.AddonUp = function(name) return name == "Prat-3.0" or up(name) end
ns.BumpSettings() ns.RefreshChatStyle()
Check(_G.ChatFrame1Background.file == "art:Background" and tab.Left.alpha == 1 and not one.family and not ns.ChatStyleLive(), "Prat running: ours stands aside")
ns.AddonUp = up
ns.BumpSettings() ns.RefreshChatStyle()

-- What a line costs.
local line = ns.ChatStyleState().OnLine
local entry = {}
local fake = { isDocked = 1, historyBuffer = { GetEntryAtIndex = function() return entry end } }
for _, each in ipairs({ { "a tagged line", LINES[2][1] }, { "a line with none", LINES[12][1] } }) do
	local n = 20000
	entry = { message = each[2] }
	line(fake)
	collectgarbage() collectgarbage("stop")
	local kb, at = collectgarbage("count"), os.clock()
	for _ = 1, n do
		entry.message = each[2]
		ns.ChatStyleState().tags[entry] = nil
		line(fake)
	end
	local ms, garbage = (os.clock() - at) * 1000 / n, (collectgarbage("count") - kb) * 1024 / n
	collectgarbage("restart")
	print(("COST %s: %.4f ms, %.0f bytes (the check's own table counted)"):format(each[1], ms, garbage))
	Check(ms < 0.05, each[1] .. ": cheap", ms)
end
print(("%s chatstyle %s: %d tried, %d failed"):format(fails == 0 and "PASS" or "FAIL", client, tried, fails))
if fails > 0 then os.exit(1) end
