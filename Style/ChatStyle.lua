-- Interface > Chat > Style: how the game's chat windows look. Four things, each the game's to start with: the channel
-- names that start a line, the windows' background, their tabs, and the letters. Text size and the background's color
-- and opacity are the game's own (right-click a chat tab); when chat shows is the Chat page's. Its page:
-- Style/ChatPage.lua. Plan and what's proven: Tools/chat-style-plan.md, Tools/tests/chat-style.md.
-- Cost: on but unchanged, nothing (no hook, no write). Channel names: one plain find a line and window, and for a line
-- that has one a table read and one new string. The rest: only as a setting, a window or a tab changes. Nothing a frame.
-- The game's windows are never written on: what we know of them is in tables here.

local ADDON_NAME, ns = ...
local CreateFrame, hooksecurefunc = ns.TimedFile("Style/ChatStyle.lua")
ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)
local L = ns.L

local DEFAULTS = ns.DEFAULTS
DEFAULTS.chatStyle = false          -- the page's switch (off to start, the game's look: StylePages.lua's STYLE_GAME_OFF)
DEFAULTS.chatLookNames = "full"     -- channel names: "full", "name" [General], "letter" [Gen], "number" [1] or "none"
DEFAULTS.chatLookBack = "game"      -- the background: "game", "soft" (fades out to the right), "round" or "none"
DEFAULTS.chatLookTabs = "game"      -- the tabs: "game" or "plain" (words, a line under the picked one)
DEFAULTS.chatLookFont = "game"      -- the letters' font (ns.QUEST_ITEM_FONTS' names)
DEFAULTS.chatLookOutline = 0        -- ...outline: 0 the game's (none), 1 thin, 2 thick
DEFAULTS.chatLookShadow = "on"      -- ...shadow: "on" (the game's) or "none"

local function Look() return ns.StyleLook("chatStyle") end

-- Another chat addon drawing the chat: ours stands aside.
local function Ours()
	return not (ns.ChatIsDefault and not ns.ChatIsDefault()) and not ns.AddonUp("Prat-3.0")
		and not ns.AddonUp("EnhanceQoLChatSocial")
end
-- (Where the game's letters stay, its other alphabets: no font of ours, as tooltips'.)
local ROMAN = not ({ ruRU = true, koKR = true, zhCN = true, zhTW = true })[GetLocale and GetLocale() or ""]
ns.CHAT_FONT_PICK = ROMAN
local function FontFile(look) return ROMAN and look.chatLookFont ~= "game" and ns.StyleFontFile(look.chatLookFont) or nil end
local function TextDressed(look)
	return FontFile(look) ~= nil or (tonumber(look.chatLookOutline) or 0) > 0 or look.chatLookShadow == "none"
end
local Live, LiveAgain = ns.SettingsGate(function()
	if not (ns.StyleOn("chatStyle") and Ours()) then return false end
	local look = Look()
	return look.chatLookNames ~= "full" or look.chatLookBack ~= "game" or look.chatLookTabs ~= "game" or TextDressed(look)
end)
ns.ChatStyleLive = Live -- (StylePages.lua's ns.SettleStyleToGame: the page changes anything)

local function Readable(value) return value ~= nil and not (issecretvalue and issecretvalue(value)) end

-- Every chat window there is: whispers' own (ChatFrame11 and up) are in the game's list too.
local function EachWindow(fn)
	for _, name in ipairs(_G.CHAT_FRAMES or {}) do
		local chatFrame = _G[name]
		if chatFrame and chatFrame.GetFont then fn(chatFrame, name) end
	end
end

-- Channel names ---------------------------------------------------------------------------------------------
-- A line starts with its channel's link (a time before it, if the game or Keep chat history adds one):
-- "|Hchannel:channel:2|h[2. Trade - City]|h ", "|Hchannel:GUILD|h[Guild]|h ". Only the words in it change: the link
-- still opens its menu.
local ZONE_LETTERS = { [1] = "Gen", [2] = "T", [22] = "LD", [23] = "WD", [25] = "GR", [26] = "LFG" } -- (by zoneChannelID)
local NAME_LETTERS = { General = "Gen", Trade = "T", LocalDefense = "LD", WorldDefense = "WD", GuildRecruitment = "GR",
	LookingForGroup = "LFG" }
local TYPE_LETTERS = { GUILD = "G", OFFICER = "O", PARTY = "P", RAID = "R", INSTANCE_CHAT = "I", BATTLEGROUND = "BG" }

local function ZoneLetter(number, name)
	if NAME_LETTERS[name] then return NAME_LETTERS[name] end
	local info = C_ChatInfo and C_ChatInfo.GetChannelInfoFromIdentifier
	local ok, got = pcall(info or error, tostring(number))
	local id = ok and type(got) == "table" and got.zoneChannelID
	return Readable(id) and ZONE_LETTERS[id] or nil
end
-- A leader's link has the same type as the rest, its words its own: "[Raid Leader]" is RL.
local function TypeLetter(kind, words)
	local letter = TYPE_LETTERS[kind]
	if not letter then return nil end
	local own = _G["CHAT_" .. kind .. "_LEADER_GET"]
	if type(own) == "string" and own:find("[" .. words .. "]", 1, true) then letter = letter .. "L" end
	return letter
end
-- The words for a tag. (id: what its link says, "channel:2" or "GUILD"; words: what's between its brackets.)
local function Words(id, words, mode)
	local number, name = words:match("^(%d+)%.%s*(.+)$")
	name = (name or words):match("^(.-)%s+%-%s") or name or words -- (its zone off)
	if mode == "name" then return name end
	number = number or id:match("^channel:(%d+)$")
	if number then return mode == "letter" and ZoneLetter(number, name) or number end
	return TypeLetter(id, words) or name
end
-- A whole tag made short, kept by tag: a handful of channels, one more for each zone you pass through.
local TAG = "^|Hchannel:([^|]+)|h%[(.-)%]|h ?"
local shorts = {}
local function Short(tag, mode)
	if mode == "full" then return tag end
	if mode == "none" then return "" end
	local byMode = shorts[mode]
	if not byMode then byMode = {} shorts[mode] = byMode end
	local short = byMode[tag]
	if not short then
		local id, words = tag:match(TAG)
		short = ("|Hchannel:%s|h[%s]|h%s"):format(id, Words(id, words, mode), tag:sub(-1) == " " and " " or "")
		byMode[tag] = short
	end
	return short
end
ns.ChatShortTag = Short -- (the page's sample, Dev/ChatStyleTest.lua)

-- Where a line's tag starts and what it is. Only a time may stand before it: "Changed Channel: [...]" keeps its zone.
local LONGEST_TIME = 40
local function TagOf(text)
	local at = text:find("|Hchannel:", 1, true)
	if not at or at > LONGEST_TIME then return nil end
	if at > 1 and not text:sub(1, at - 1):find("%d:%d%d") then return nil end -- utf8: ascii (cut where the channel's "|H" starts)
	local from, to = text:find(TAG, at)
	return from and at or nil, from and text:sub(from, to) or nil
end

-- What each line we changed had: its tag (a string many lines share) and where it stood. Gone with the line.
local tags, spots = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local written = "full" -- (what every line we know of says now)
local function Rewrite(entry, from, to)
	local text = entry.message
	if not Readable(text) or type(text) ~= "string" then return false end
	local now
	local tag, at = tags[entry], spots[entry]
	if tag then
		now = Short(tag, from)
		if text:sub(at, at + #now - 1) ~= now then return false end -- (something else wrote it since: left alone)
	else
		if to == "full" then return false end
		at, tag = TagOf(text)
		if not at then return false end
		now = tag
		tags[entry], spots[entry] = tag, at
	end
	local new = Short(tag, to)
	if new == now then return false end
	entry.message = text:sub(1, at - 1) .. new .. text:sub(at + #now) -- utf8: ascii (cut where the channel's "|H" starts)
	return true
end
local function RewriteAll(chatFrame, from, to)
	local lines = chatFrame.historyBuffer
	if not (lines and lines.GetEntryAtIndex and lines.GetNumElements) then return end
	local changed = false
	for i = 1, lines:GetNumElements() do
		local entry = lines:GetEntryAtIndex(i)
		if entry and Rewrite(entry, from, to) then changed = true end
	end
	if changed and chatFrame.MarkDisplayDirty then chatFrame:MarkDisplayDirty() end
end

-- After the game added a line, before the window draws it (it draws on its next update). The combat log has none. A
-- window that isn't open is left alone: the game fills a whisper's own window while it makes it.
local lineHooked = {}
local OnLine = ns.Profiled("Chat Style: channel names", function(chatFrame)
	if written == "full" or not (chatFrame.isDocked or chatFrame:IsShown()) then return end
	local lines = chatFrame.historyBuffer
	local entry = lines and lines.GetEntryAtIndex and lines:GetEntryAtIndex(1)
	if entry then Rewrite(entry, written, written) end
end)
local function HookLines(chatFrame, name)
	if lineHooked[chatFrame] or name == "ChatFrame2" or type(chatFrame.AddMessage) ~= "function" then return end
	lineHooked[chatFrame] = true
	_G.hooksecurefunc(chatFrame, "AddMessage", OnLine) -- (the game's own: OnLine is timed already)
end
local function DressNames(mode)
	if mode == written and mode == "full" then return end
	local from = written
	written = mode
	EachWindow(function(chatFrame, name)
		if name == "ChatFrame2" then return end
		if mode ~= "full" then HookLines(chatFrame, name) end
		RewriteAll(chatFrame, from, mode)
	end)
end

-- The background ----------------------------------------------------------------------------------------------
-- Another picture in the game's own texture, its border's pieces emptied: its color, opacity, hover fade and
-- CineMode's fades go on by themselves, all of them set on that texture.
local ART = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\"
local BACKS = { soft = ART .. "ChatSoft", round = ART .. "ChatRound", none = false }
local SLICE = 12 -- (ChatRound's corners, kept their size)
ns.CHAT_BACKS, ns.CHAT_BACK_SLICE = BACKS, SLICE
local backOwn = {} -- [texture] = the game's picture
local backNow = {} -- [window] = the look it has
local function Slice(texture, cut)
	if cut then
		if texture.SetTextureSliceMargins then texture:SetTextureSliceMargins(cut, cut, cut, cut) end
	elseif texture.ClearTextureSlice then
		texture:ClearTextureSlice()
	end
end
ns.ChatBackSlice = Slice
local function DressBack(chatFrame, name, back)
	if BACKS[back] == nil then back = "game" end
	if (backNow[chatFrame] or "game") == back then return end
	backNow[chatFrame] = back
	for _, part in ipairs(ns.CHAT_BACKGROUND_TEXTURES) do
		local texture = _G[name .. part]
		if texture and texture.SetTexture then
			if backOwn[texture] == nil then backOwn[texture] = texture:GetTexture() or false end
			local main = part == "Background"
			if main then Slice(texture, back == "round" and SLICE or nil) end
			if back == "game" then
				-- (Its edges repeat along the window: the picture set again needs saying so.)
				local wrap = part:find("LeftTexture$") or part:find("RightTexture$") or part:find("TopTexture$") or part:find("BottomTexture$")
				if wrap then texture:SetTexture(backOwn[texture] or nil, "REPEAT", "REPEAT") else texture:SetTexture(backOwn[texture] or nil) end
			else
				texture:SetTexture(main and BACKS[back] or nil)
			end
		end
	end
end

-- The tabs ----------------------------------------------------------------------------------------------------
local TAB_ART = { "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight", "HighlightLeft", "HighlightMiddle",
	"HighlightRight" }
local PICKED, OTHER, GOLD = { 1, 1, 1 }, { 0.72, 0.72, 0.72 }, { 1, 0.82, 0 }
ns.CHAT_TAB_COLORS = { PICKED, OTHER, GOLD }
local tabLines, tabHooked = {}, false -- [tab] = our line; there: it's plain
local plainTabs = false
-- (As the game colors a tab: picked or not. A whisper's own color stays; its flash is the game's.)
local function ColorTab(tab, picked)
	local line = tabLines[tab]
	if not (line and plainTabs) then return end
	line:SetShown(picked and true or false)
	local own = tab.selectedColorTable
	local color = own and { own.r, own.g, own.b } or picked and PICKED or OTHER
	local words = tab:GetFontString()
	if words then words:SetTextColor(color[1], color[2], color[3]) end
	color = own and color or GOLD
	line:SetColorTexture(color[1], color[2], color[3], 1)
end
local function Picked(chatFrame)
	return not chatFrame.isDocked or not _G.FCFDock_GetSelectedWindow
		or chatFrame == _G.FCFDock_GetSelectedWindow(_G.GENERAL_CHAT_DOCK)
end
local function DressTab(chatFrame, name, plain)
	local tab = _G[name .. "Tab"]
	if not (tab and tab.GetFontString) or not plain and not tabLines[tab] then return end
	if not tabLines[tab] then
		local line = tab:CreateTexture(nil, "ARTWORK")
		line:SetHeight(1)
		line:SetPoint("BOTTOMLEFT", 10, 2)
		line:SetPoint("BOTTOMRIGHT", -10, 2)
		tabLines[tab] = line
	end
	for _, part in ipairs(TAB_ART) do
		local texture = tab[part]
		if texture and texture.SetAlpha then texture:SetAlpha(plain and 0 or 1) end
	end
	if plain then return ColorTab(tab, Picked(chatFrame)) end
	tabLines[tab]:Hide()
	local own, words, normal = tab.selectedColorTable, tab:GetFontString(), _G.NORMAL_FONT_COLOR
	local color = own or normal
	if words and color then words:SetTextColor(color.r, color.g, color.b) end
end
local function DressTabs(plain)
	if not plain and not plainTabs then return end
	plainTabs = plain
	if plain and not tabHooked and _G.FCFTab_UpdateColors then
		tabHooked = true
		hooksecurefunc("FCFTab_UpdateColors", ColorTab)
	end
	EachWindow(function(chatFrame, name) DressTab(chatFrame, name, plain) end)
end

-- The letters -------------------------------------------------------------------------------------------------
-- A font of ours is a family (ns.FontFamilyMembers), so Russian and Chinese words in chat still draw. The game's own
-- file with an outline, or no shadow, goes the way the game itself sets a text size. The size is always the game's.
local OUTLINES = { "OUTLINE", "THICKOUTLINE" }
local families, familyCount = {}, 0
local function Family(file, size, flags, shadow, justify, indent)
	local key = ("%s|%.1f|%s|%s|%s|%s"):format(file, size, flags, shadow, tostring(justify), tostring(indent))
	local family = families[key]
	if family ~= nil then return family or nil end
	familyCount = familyCount + 1
	local ok, made = pcall(CreateFontFamily, "CinematicChatFont" .. familyCount,
		ns.FontFamilyMembers(_G.ChatFontNormal or _G.GameFontNormal, file, size, flags))
	family = ok and made or false
	families[key] = family
	if family then
		-- (A new one has no shadow and writes from the middle: on each alphabet's own, and the whole. qba4f, 2026-12-28.)
		local function Shade(font)
			if not (font and font.SetShadowOffset) then return end
			if justify then font:SetJustifyH(justify) end
			if indent ~= nil then font:SetIndentedWordWrap(indent) end
			if shadow == "none" then return end
			font:SetShadowOffset(1, -1)
			font:SetShadowColor(0, 0, 0, 1)
		end
		pcall(Shade, family)
		for _, alphabet in ipairs(ns.FONT_ALPHABETS) do
			pcall(function() Shade(family:GetFontObjectForAlphabet(alphabet)) end)
		end
	end
	return family or nil
end
local fontOwn, fontNow = {}, {} -- [window] = the game's { file, outline, shadow }; the family it has now
local function Plain4(...)
	for i = 1, select("#", ...) do if not Readable((select(i, ...))) then return false end end
	return true
end
local function DressFont(chatFrame, look)
	local own = fontOwn[chatFrame]
	if not look and not own then return end
	local file, size, flags = chatFrame:GetFont()
	if not Plain4(file, size) then return end
	if not own then
		local x, y = chatFrame:GetShadowOffset()
		local r, g, b, a = chatFrame:GetShadowColor()
		if not Plain4(x, y, r, g, b, a) then return end
		local justify, indent = chatFrame:GetJustifyH(), chatFrame:GetIndentedWordWrap()
		if not Plain4(justify, indent) then justify, indent = "LEFT", true end
		own = { file, flags or "", x, y, r, g, b, a, justify, indent and true or false }
		fontOwn[chatFrame] = own
	end
	local outline = look and OUTLINES[tonumber(look.chatLookOutline) or 0] or own[2]
	local pick = look and FontFile(look)
	local family = pick and CreateFontFamily and Family(pick, size, outline, look.chatLookShadow, own[9], own[10])
	fontNow[chatFrame] = family or nil
	if family then
		chatFrame:SetFontObject(family)
		return
	end
	-- (As the game makes its own: its font object, then the file and size.)
	if _G.ChatFontNormal then chatFrame:SetFontObject(_G.ChatFontNormal) end
	chatFrame:SetFont(pick or own[1], size, outline)
	if look and look.chatLookShadow == "none" then
		chatFrame:SetShadowOffset(0, 0)
	else
		chatFrame:SetShadowOffset(own[3], own[4])
		chatFrame:SetShadowColor(own[5], own[6], own[7], own[8])
	end
	if not look then fontOwn[chatFrame] = nil end
end
-- The family a window's letters are in now, for our copy of a line (UI/Chat.lua's DressCopy). Nil: as its GetFont says.
function ns.ChatFontFamily(chatFrame) return fontNow[chatFrame] end

-- The game writes a window's font again with its size: ours goes back on after it.
local textOn = false
local waiting = false
local function TextAgain()
	if not textOn or waiting then return end
	waiting = true
	C_Timer.After(0, function()
		waiting = false
		if textOn then
			local look = Look()
			EachWindow(function(chatFrame) DressFont(chatFrame, look) end)
		end
	end)
end
local sizes, sizeHooked = CreateFrame("Frame"), false
sizes:SetScript("OnEvent", TextAgain)
local function DressText(look)
	textOn = look ~= nil
	if textOn then
		sizes:RegisterEvent("UPDATE_CHAT_WINDOWS")
		if not sizeHooked and _G.FCF_SetChatWindowFontSize then
			sizeHooked = true
			hooksecurefunc("FCF_SetChatWindowFontSize", TextAgain)
		end
	else
		sizes:UnregisterEvent("UPDATE_CHAT_WINDOWS")
	end
	EachWindow(function(chatFrame) DressFont(chatFrame, look) end)
end

-- All of it ---------------------------------------------------------------------------------------------------
local dressed, windowHooked = false, false
local function DressAll()
	local look = Live() and Look() or nil
	DressNames(look and look.chatLookNames or "full")
	EachWindow(function(chatFrame, name) DressBack(chatFrame, name, look and look.chatLookBack or "game") end)
	DressTabs(look ~= nil and look.chatLookTabs == "plain")
	DressText(look and TextDressed(look) and look or nil)
	dressed = look ~= nil
end
-- (Also after a profile loaded, a theme picked and at login: each a settings write.)
function ns.RefreshChatStyle()
	LiveAgain()
	if not Live() and not dressed then return end
	DressAll()
	-- (A whisper's own window is made as it's needed: dressed once the game is done with it.)
	if not windowHooked and _G.FCF_OpenTemporaryWindow then
		windowHooked = true
		hooksecurefunc("FCF_OpenTemporaryWindow", function()
			if dressed then C_Timer.After(0, function() if dressed then DressAll() end end) end
		end)
	end
end
local loggedIn = false
ns.Listen("SETTINGS_CHANGED", function()
	if loggedIn then ns.RefreshChatStyle() end
end)
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self)
	self:UnregisterAllEvents()
	loggedIn = true
	ns.RefreshChatStyle()
end)

-- For the tests (Tools/offline/chatstyle.lua, Dev/ChatStyleTest.lua): what's on now.
function ns.ChatStyleState()
	return { written = written, tags = tags, OnLine = OnLine, lineHooked = lineHooked, backOwn = backOwn, tabLines = tabLines,
		plainTabs = plainTabs, dressed = dressed }
end

-- The page's sample ---------------------------------------------------------------------------------------------
-- A chat window as the game draws it, five lines in it, in the look the settings say (ns.MakeChatSample(parent):
-- sample:Dress()). A line: its link, who, their class, what they say, the line's color (the channel's and guild's).
local CHANNEL, GUILD = { 1, 0.75, 0.75 }, { 0.25, 1, 0.25 }
local LINES = {
	{ "channel:2", "2. Trade - City", "Rexxar", "HUNTER", "LF1M tank, Deadmines", CHANNEL },
	{ "GUILD", "Guild", "Tyrande", "PRIEST", "evening all", GUILD },
	{ "channel:3", "3. LocalDefense - Wetlands", "Muradin", "WARRIOR", "two at the bridge", CHANNEL },
	{ "channel:1", "1. General - Wetlands", "Jaina", "MAGE", "is the boat to Theramore running?", CHANNEL },
	{ "channel:1", "1. General - Wetlands", "Uther", "PALADIN", "just left, next one in a few minutes", CHANNEL },
}
local WIDE, HIGH, SIZE, TAB_HIGH = 430, 120, 14, 32
local TAB_FILES = "Interface\\ChatFrame\\ChatFrameTab-"
local function MakeTab(sample, words, picked)
	local tab = CreateFrame("Frame", nil, sample)
	tab:SetSize(64, TAB_HIGH)
	tab.picked, tab.art = picked, {}
	local function Piece(file, layer, x1, x2, wide)
		local t = tab:CreateTexture(nil, layer)
		t:SetTexture(TAB_FILES .. file)
		t:SetHeight(TAB_HIGH)
		if wide then t:SetWidth(wide) end
		if x1 then t:SetPoint("BOTTOMLEFT", x1, 0) end
		if x2 then t:SetPoint("BOTTOMRIGHT", x2, 0) end
		if layer == "BORDER" then t:SetBlendMode("ADD") t:SetVertexColor(1, 0.5, 0.25) end -- (the game's own color for the picked one)
		tab.art[#tab.art + 1] = t
	end
	for _, kind in ipairs(picked and { "BG", "Selected" } or { "BG" }) do
		local layer = kind == "BG" and "BACKGROUND" or "BORDER"
		Piece(kind .. "Left", layer, -2, nil, 16)
		Piece(kind .. "Mid", layer, 14, -14)
		Piece(kind .. "Right", layer, nil, 2, 16)
	end
	tab.words = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	tab.words:SetPoint("CENTER", 0, -5)
	tab.words:SetText(words)
	tab.words.searchSkip = true
	tab:SetWidth(tab.words:GetStringWidth() + 40)
	tab.line = tab:CreateTexture(nil, "ARTWORK")
	tab.line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
	tab.line:SetHeight(1)
	tab.line:SetPoint("BOTTOMLEFT", 10, 2)
	tab.line:SetPoint("BOTTOMRIGHT", -10, 2)
	tab:SetAlpha(picked and 1 or 0.6) -- (the game's own, the mouse on chat)
	return tab
end
function ns.MakeChatSample(parent)
	local sample = CreateFrame("Frame", nil, parent)
	sample:SetSize(WIDE, HIGH)
	local back = sample:CreateTexture(nil, "BACKGROUND")
	back:SetPoint("TOPLEFT", -3, 3)
	back:SetPoint("BOTTOMRIGHT", 3, -6)
	sample.back = back
	local clip = CreateFrame("Frame", nil, sample)
	clip:SetAllPoints()
	if clip.SetClipsChildren then clip:SetClipsChildren(true) end
	sample.lines = {}
	for i = #LINES, 1, -1 do
		local text = clip:CreateFontString(nil, "OVERLAY", "ChatFontNormal")
		text:SetJustifyH("LEFT")
		text:SetWidth(WIDE)
		if text.SetIndentedWordWrap then text:SetIndentedWordWrap(true) end
		text.searchSkip = true
		if i == #LINES then text:SetPoint("BOTTOMLEFT") else text:SetPoint("BOTTOMLEFT", sample.lines[i + 1], "TOPLEFT") end
		sample.lines[i] = text
	end
	sample.tabs = { MakeTab(sample, _G.GENERAL or L["General"], true), MakeTab(sample, _G.COMBAT_LOG or L["Combat Log"], false) }
	sample.tabs[1]:SetPoint("BOTTOMLEFT", back, "TOPLEFT")
	sample.tabs[2]:SetPoint("LEFT", sample.tabs[1], "RIGHT", 1, 0)
	local ownFile, _, ownFlags = (_G.ChatFontNormal or _G.GameFontHighlight):GetFont()
	function sample:Dress()
		local look = Look()
		local kind = BACKS[look.chatLookBack] ~= nil and look.chatLookBack or "game"
		Slice(back, kind == "round" and SLICE or nil)
		back:SetTexture(BACKS[kind] or "Interface\\ChatFrame\\ChatFrameBackground")
		back:SetVertexColor(0, 0, 0)
		back:SetAlpha(kind == "none" and 0 or 0.4)
		local plain = look.chatLookTabs == "plain"
		for _, tab in ipairs(self.tabs) do
			for _, piece in ipairs(tab.art) do piece:SetShown(not plain) end
			tab.line:SetShown(plain and tab.picked)
			local color = not plain and GOLD or tab.picked and PICKED or OTHER
			tab.words:SetTextColor(color[1], color[2], color[3])
		end
		local outline = OUTLINES[tonumber(look.chatLookOutline) or 0] or ownFlags or ""
		local file = FontFile(look) or ownFile
		for i, text in ipairs(self.lines) do
			local line = LINES[i]
			local class = RAID_CLASS_COLORS and RAID_CLASS_COLORS[line[4]]
			local hex = class and type(class.colorStr) == "string" and class.colorStr or "ffffffff"
			local tag = Short(("|Hchannel:%s|h[%s]|h "):format(line[1], line[2]), look.chatLookNames or "full")
			tag = tag:gsub("|H.-|h(.-)|h", "%1") -- (its words alone: nothing to click here)
			text:SetText(("%s[|c%s%s|r]: %s"):format(tag, hex, line[3], line[5]))
			ns.SetTextFont(text, file, SIZE, outline, _G.ChatFontNormal)
			text:SetTextColor(line[6][1], line[6][2], line[6][3])
			ns.SetTextShadow(text, look.chatLookShadow == "none" and "none" or "on")
		end
	end
	return sample
end
end) -- (ns.Module "style")
