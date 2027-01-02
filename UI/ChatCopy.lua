-- Cinematic: copying chat. A small icon in the bottom right of each chat
-- window (while the mouse is over it) opens that window's lines as text, to
-- select and copy with Ctrl+C. Addons can't put text on the clipboard, so a
-- box to copy from is as close as it gets (chatCopyButton, Quality of life).
-- Chat history at the end of the file: lines kept across a reload or logout.
local ADDON_NAME, ns = ...
local _, timedHook, C_Timer = ns.TimedFile("UI/ChatCopy.lua")
local L = ns.L
-- (Copy and history are Quality of Life's, Modules.lua, 2026-12-05: left
-- out, none of this runs; the lines saved stay for when it's back.)
ns.Module("qol", function()

local BUTTON_SIZE = 16
local ICON = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\Quill" -- (Media/make_quill.py)
local PORTRAIT = "Interface\\Icons\\INV_Misc_Note_01"
local CHECK_INTERVAL = 0.1
-- Copy chat button and Keep chat history, each off while another addon's
-- own version plays instead (its Addon Conflicts row, ns.FeatureYieldedTo):
-- Chattynator keeps its own log and copy box, the game's windows hidden.
local function FeatureOn(key)
	return ns.Setting(key) and not (ns.FeatureYieldedTo and ns.FeatureYieldedTo(key)) and true or false
end
local buttons = {} -- [chat frame] = its copy button
local window
local rawView -- /cine debug chatcopy: the window shows each line's codes as text

function ns.ToggleChatCopyRaw()
	rawView = not rawView
	return rawView
end

local function Readable(text)
	return type(text) == "string" and not (issecretvalue and issecretvalue(text))
end

local function Number(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value or nil
end

local function Hex(r, g, b)
	return ("|cff%02x%02x%02x"):format(r * 255 + 0.5, g * 255 + 0.5, b * 255 + 0.5)
end

-- Retail's named colours (|cnIQ4: an item quality, |cnNAME_COLOR: a global
-- colour) as plain colour codes, which a text box shows.
local function NamedColour(name)
	local quality = tonumber(name:match("^IQ(%d+)$") or "")
	local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality] or _G[name]
	if type(color) == "table" and Number(color.r) and Number(color.g) and Number(color.b) then
		return Hex(color.r, color.g, color.b)
	end
	return ""
end

-- A chat line without its links, icons and protected Battle.net names
-- (which can't be copied); links keep their shown text.
local function Strip(text)
	text = text:gsub("|T.-|t", "")
		:gsub("|A.-|a", "")
		:gsub("|K.-|k", "?")
		:gsub("|H.-|h(.-)|h", "%1")
		:gsub("|cn([^:]*):", NamedColour)
	return text
end

-- The line in its chat colour, keeping coloured bits (class-coloured names,
-- links) inside it; their |r goes back to the line's colour, as it does in
-- chat. Colours stack in text and too many stop showing, so only one is open
-- at a time: each coloured bit closes the line's colour first.
local function Coloured(text, r, g, b)
	local colour = Hex(r, g, b)
	text = text:gsub("|c(%x%x%x%x%x%x%x%x)", "\001%1")
		:gsub("|r", "|r" .. colour)
		:gsub("\001(%x%x%x%x%x%x%x%x)", "|r|c%1")
	return colour .. text .. "|r"
end

-- Types the chat settings show as one: your side of a whisper, leaders' lines.
local SAME_TYPE = {
	WHISPER_INFORM = "WHISPER", BN_WHISPER_INFORM = "BN_WHISPER",
	PARTY_LEADER = "PARTY", RAID_LEADER = "RAID", INSTANCE_CHAT_LEADER = "INSTANCE_CHAT",
}
local OTHER = "OTHER" -- lines without a chat type (addons' prints)
local CINEMATIC = "CINEMATIC" -- ...of those, ours

-- A chat line's type ("SAY", "CHANNEL6"...): chat adds a line with its
-- ChatTypeInfo id and event after the colour. A channel line read as just
-- CHANNEL takes its number from the "[6. Trade]" at its start.
local function LineType(idToType, id, event, plain)
	local chatType = idToType[Number(id) or false]
	if not chatType and Readable(event) then
		chatType = event:match("^CHAT_MSG_(.+)")
	end
	chatType = chatType or OTHER
	-- Our own prints (ns.Print), after a timestamp if there is one.
	local own = chatType == OTHER and plain:find("Cinematic:", 1, true)
	if own and own <= 16 then
		chatType = CINEMATIC
	end
	if chatType == "CHANNEL" then
		local number = plain:match("%[(%d+)%. ")
		chatType = number and "CHANNEL" .. number or chatType
	end
	return SAME_TYPE[chatType] or chatType
end

-- A type's name for the dropdown: a channel's own name ("6. Trade - City"),
-- the chat settings' name, or the type spelled out.
local function TypeName(chatType)
	if chatType == OTHER then
		return L["Other"]
	elseif chatType == CINEMATIC then
		return "Cinematic"
	end
	local number = chatType:match("^CHANNEL(%d+)$")
	if number then
		local _, name = GetChannelName(tonumber(number))
		return number .. ". " .. (Readable(name) and name ~= "" and name or CHANNEL or "Channel")
	end
	local name = _G["CHAT_MSG_" .. chatType]
	if Readable(name) and name ~= "" then
		return name
	end
	return (chatType:lower():gsub("_", " "):gsub("^%l", string.upper))
end

-- Each line as { plain, coloured, type }.
local function ChatLines(chatFrame)
	local idToType = {}
	for chatType, info in pairs(ChatTypeInfo or {}) do
		if type(info) == "table" and Number(info.id) then
			idToType[info.id] = chatType
		end
	end
	local lines = {}
	for i = 1, chatFrame:GetNumMessages() do
		local text, r, g, b, id, _, _, event = chatFrame:GetMessageInfo(i)
		if Readable(text) then
			local raw = text
			text = Strip(text)
			local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
			r, g, b = Number(r), Number(g), Number(b)
			local line = {
				plain = plain,
				coloured = r and g and b and Coloured(text, r, g, b) or plain,
				type = LineType(idToType, id, event, plain),
			}
			if rawView then
				-- (|| shows a code as text rather than using it)
				line.raw = ("%s  {id %s, event %s, color %s}"):format(raw:gsub("|", "||"),
					tostring(id), Readable(event) and event or "?",
					r and g and b and Hex(r, g, b):sub(3) or "none") -- utf8: ascii (a hex color)
			end
			lines[#lines + 1] = line
		end
	end
	return lines
end

-- The dropdown's choices: All, then each type in the lines (with how many),
-- by name.
local function TypeChoices(lines)
	local counts, choices = {}, {}
	for _, line in ipairs(lines) do
		if not counts[line.type] then
			choices[#choices + 1] = { value = line.type, name = TypeName(line.type) }
		end
		counts[line.type] = (counts[line.type] or 0) + 1
	end
	table.sort(choices, function(a, b) return a.name < b.name end)
	for _, choice in ipairs(choices) do
		choice.text = ("%s (%d)"):format(choice.name, counts[choice.value])
	end
	table.insert(choices, 1, { text = ("%s (%d)"):format(L["All"], #lines) })
	return choices
end

-- The lines of the type picked (nil: all), as one text.
local function Shown(lines, chatType, colours)
	local shown = {}
	for _, line in ipairs(lines) do
		if not chatType or line.type == chatType then
			shown[#shown + 1] = line.raw or colours and line.coloured or line.plain
		end
	end
	return table.concat(shown, "\n")
end

-- Fills the box from the lines, the type picked and the Colours tick,
-- scrolled to the newest.
local function Refresh()
	window.text = Shown(window.lines or {}, window.chatType, ns.Setting("chatCopyColours"))
	window.box:SetText(window.text)
	C_Timer.After(0, function()
		window.scroll:SetVerticalScroll(window.scroll:GetVerticalScrollRange())
	end)
end

-- The game's window: metal frame with a portrait, title bar, close button
-- and a sunken inset (ButtonFrameTemplate); a plain bordered box where a
-- client hasn't got it.
local function CreateFrameWindow()
	local ok, frame = pcall(CreateFrame, "Frame", "CinematicChatCopyWindow", UIParent, "ButtonFrameTemplate")
	if ok and frame and frame.Inset then
		-- (the template's portrait is masked round already)
		local portrait = frame.GetPortrait and frame:GetPortrait()
			or frame.PortraitContainer and frame.PortraitContainer.portrait or frame.portrait
		if frame.SetPortraitToAsset then
			frame:SetPortraitToAsset(PORTRAIT)
		elseif portrait and SetPortraitToTexture then
			SetPortraitToTexture(portrait, PORTRAIT)
		elseif portrait then
			portrait:SetTexture(PORTRAIT)
		end
		if portrait then portrait:Show() end
		local titleText = frame.TitleContainer and frame.TitleContainer.TitleText or frame.TitleText
		frame.SetTitleText = function(_, text)
			if frame.SetTitle then frame:SetTitle(text) elseif titleText then titleText:SetText(text) end
		end
		local close = frame.CloseButton
		if close then
			close:SetScript("OnClick", function() frame:Hide() end)
		end
		frame.Inset:ClearAllPoints()
		frame.Inset:SetPoint("TOPLEFT", 4, -60)
		frame.Inset:SetPoint("BOTTOMRIGHT", -6, 28)
		return frame
	end
	frame = CreateFrame("Frame", "CinematicChatCopyWindow", UIParent, BackdropTemplateMixin and "BackdropTemplate")
	frame:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 16,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOP", 0, -10)
	frame.SetTitleText = function(_, text) title:SetText(text) end
	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)
	local inset = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate")
	inset:SetPoint("TOPLEFT", 10, -60)
	inset:SetPoint("BOTTOMRIGHT", -10, 32)
	inset:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	inset:SetBackdropColor(0, 0, 0, 0.6)
	frame.Inset = inset
	return frame
end

-- Retail's slim scroll bar (ScrollFrameTemplate), else the older one with arrows.
local function CreateScroll(parent)
	local ok, scroll = pcall(CreateFrame, "ScrollFrame", nil, parent, "ScrollFrameTemplate")
	if ok and scroll and scroll.ScrollBar then
		scroll:SetPoint("TOPLEFT", 8, -6)
		scroll:SetPoint("BOTTOMRIGHT", -22, 6)
		return scroll
	end
	if ok and scroll then scroll:Hide() end
	scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 8, -6)
	scroll:SetPoint("BOTTOMRIGHT", -28, 6)
	return scroll
end

local function PlayWindowSound(name)
	local sound = SOUNDKIT and SOUNDKIT[name]
	if sound then PlaySound(sound) end
end

local function CreateWindow()
	window = CreateFrameWindow()
	window:SetSize(640, 440)
	window:SetPoint("CENTER", 0, 40)
	window:SetFrameStrata("DIALOG")
	window:SetToplevel(true)
	window:EnableMouse(true)
	window:SetMovable(true)
	window:SetClampedToScreen(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", window.StopMovingOrSizing)
	window:HookScript("OnShow", function() PlayWindowSound("IG_CHARACTER_INFO_OPEN") end)
	window:HookScript("OnHide", function() PlayWindowSound("IG_CHARACTER_INFO_CLOSE") end)
	tinsert(UISpecialFrames, "CinematicChatCopyWindow") -- Escape closes it

	local holder = window.Inset
	local scroll = CreateScroll(holder)
	local box = CreateFrame("EditBox", nil, scroll)
	box:SetMultiLine(true)
	box:SetMaxLetters(0)
	box:SetAutoFocus(false)
	box:SetFontObject(ChatFontNormal)
	box:SetWidth(550)
	box:SetScript("OnEscapePressed", function() window:Hide() end)
	-- Read-only: any typing puts the text back.
	box:SetScript("OnTextChanged", function(self, user)
		if user then
			self:SetText(window.text)
		end
	end)
	scroll:SetScrollChild(box)
	scroll:SetScript("OnSizeChanged", function(_, width) box:SetWidth(width) end)
	holder:EnableMouse(true)
	holder:SetScript("OnMouseDown", function() box:SetFocus() end)
	window.box, window.scroll = box, scroll

	local selectAll = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
	selectAll:SetSize(120, 22)
	selectAll:SetPoint("BOTTOMRIGHT", -8, 4)
	selectAll:SetText(L["Select all"])
	selectAll:SetScript("OnClick", function()
		box:SetFocus()
		box:HighlightText()
	end)
	selectAll:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(L["Select all"])
		GameTooltip:AddLine(L["Drag over the lines you want (or Select all), then press Ctrl+C to copy them."], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	selectAll:SetScript("OnLeave", GameTooltip_Hide)

	-- The filters sit in the bar under the title, right of the portrait.
	-- Colours: copying keeps the colour codes, so untick it for plain text.
	local colours = CreateFrame("CheckButton", nil, window, "UICheckButtonTemplate")
	colours:SetSize(24, 24)
	colours:SetPoint("TOPRIGHT", -80, -31)
	local coloursLabel = window:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	coloursLabel:SetPoint("LEFT", colours, "RIGHT", 2, 0)
	coloursLabel:SetText(L["Colors"])
	colours:SetScript("OnClick", function(self)
		ns.db.chatCopyColours = self:GetChecked() and true or false
		Refresh()
	end)
	colours:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
		GameTooltip:SetText(L["Colors"])
		GameTooltip:AddLine(L["Shows lines in their chat colors; untick to copy plain text."], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	colours:SetScript("OnLeave", GameTooltip_Hide)
	window.colours = colours

	-- Show: only the lines of one type, from the types in the window now
	-- (none on clients without the modern dropdown).
	local ok, dropdown = pcall(CreateFrame, "DropdownButton", nil, window, "WowStyle1DropdownTemplate")
	if ok and dropdown and dropdown.SetupMenu then
		ns.PadDropdown(dropdown) -- (the gamepad UI on: our own menu window, Skin.lua)
		local label = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		label:SetPoint("TOPLEFT", 70, -38)
		label:SetText(L["Show:"])
		dropdown:SetWidth(260)
		dropdown:SetPoint("LEFT", label, "RIGHT", 8, 0)
		dropdown:SetupMenu(function(_, rootDescription)
			for _, choice in ipairs(TypeChoices(window.lines or {})) do
				rootDescription:CreateRadio(choice.text,
					function() return window.chatType == choice.value end,
					function()
						window.chatType = choice.value
						Refresh()
					end)
			end
			if ns.ScrollMenu then ns.ScrollMenu(rootDescription) end
		end)
		window.dropdown = dropdown
	end
end

-- Opens a chat window's lines, scrolled to the newest (nothing selected, so
-- the colours show; drag over lines or Select all).
local function ShowCopy(chatFrame)
	if not window then CreateWindow() end
	local name = chatFrame.name
	if not Readable(name) and FCF_GetChatWindowInfo and chatFrame.GetID then
		name = FCF_GetChatWindowInfo(chatFrame:GetID())
	end
	window:SetTitleText(Readable(name) and name ~= "" and L["Copy chat: %s"]:format(name) or L["Copy chat"])
	window.lines = ChatLines(chatFrame)
	window.chatType = nil -- each opening starts on All
	if window.dropdown then window.dropdown:GenerateMenu() end
	window.colours:SetChecked(ns.Setting("chatCopyColours") and true or false)
	window:Show()
	Refresh()
end

local function CreateButton(chatFrame)
	local button = CreateFrame("Button", nil, chatFrame)
	button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
	button:SetFrameLevel(chatFrame:GetFrameLevel() + 10)
	button:SetNormalTexture(ICON)
	button:SetPushedTexture(ICON)
	button:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	button:GetPushedTexture():SetVertexColor(0.7, 0.7, 0.7)
	button:SetScript("OnClick", function() ShowCopy(chatFrame) end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
		GameTooltip:SetText(L["Copy chat"])
		GameTooltip:AddLine(L["Opens this chat window's lines to copy."], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)
	button:Hide()
	buttons[chatFrame] = button
	return button
end

-- Where a chat window's lines show: the window, or the frame another addon
-- draws them on while it keeps the window hidden (Glass: its frame is the
-- window's linked panel, Support/Glass.lua). Only the selected tab's panel:
-- Glass's frame for a tab you aren't on can say shown. nil: nowhere now.
local function LinesFrame(chatFrame)
	if ns.Flag(chatFrame:IsVisible()) then return chatFrame end
	local panel = ns.chatPeekPanels and ns.chatPeekPanels[chatFrame]
	if panel and ns.Flag(panel:IsVisible()) and ns.ChatWindowShown and ns.ChatWindowShown(chatFrame) then
		return panel
	end
end

-- Bottom right, left of the scroll-to-bottom arrow while that's up. On a
-- panel the button sits on the panel (a child of the hidden window would
-- never show).
local function PlaceButton(button, chatFrame, place)
	local arrow = place == chatFrame and chatFrame.ScrollToBottomButton or nil
	local anchor = arrow and ns.Flag(arrow:IsShown()) and arrow or nil
	if button.anchor == anchor and button.place == place and button.placed then
		return
	end
	button.anchor, button.place, button.placed = anchor, place, true
	if button:GetParent() ~= place then
		button:SetParent(place)
		button:SetFrameLevel(place:GetFrameLevel() + 10)
	end
	button:ClearAllPoints()
	if anchor then
		button:SetPoint("RIGHT", anchor, "LEFT", -2, 0)
	else
		button:SetPoint("BOTTOMRIGHT", place, "BOTTOMRIGHT", -2, 2)
	end
end

-- Each chat window's button shows while the mouse is over the window (new
-- whisper windows get one when they first open).
local function Update(enabled)
	for _, frameName in ipairs(CHAT_FRAMES or {}) do
		local chatFrame = _G[frameName]
		if chatFrame and chatFrame.GetMessageInfo then
			local button = buttons[chatFrame]
			local place = enabled and LinesFrame(chatFrame)
			local show = place
				and (ns.MouseOver(place) or button and ns.Flag(button:IsMouseOver())) -- dont-ok: pin-hover-mouseover-refused (the button is ours)
			if show then
				button = button or CreateButton(chatFrame)
				PlaceButton(button, chatFrame, place)
			end
			if button and button:IsShown() ~= (show and true or false) then
				button:SetShown(show)
			end
		end
	end
end

-- (For the dev copy's tests, Dev/GlassSupportTest.lua: each window's button
-- and one look now, as the loop below takes.)
ns.chatCopyButtons = buttons
function ns.ChatCopyCheck() Update(FeatureOn("chatCopyButton")) end

-- When to look (2026-12-03, the rest sleep; it looked 10 times a second
-- whenever the button was on, run qa976). Chat windows take no mouse
-- (FloatingChatFrameTemplate enableMouse="false"; Glass's line frames too),
-- so no OnEnter ever comes. The game checks hover itself every frame
-- (FCF_OnUpdate) and fades a window in once the mouse rests on it 0.2 s
-- (FCF_FadeInChatFrame: chatFrame.hasBeenFaded, till it fades out 1 s after
-- the mouse leaves). That wakes the loop, which runs while a shown window
-- is faded in, an addon's chat says it's hovered (ns.ChatCopyHover: Glass,
-- which hides the game's windows, Support/Glass.lua) or a button's up.
-- Otherwise asleep: no loop at all. Hooked only once the button's on (off
-- for players: nothing hooked). ns.perfOld.chatCopyButton: every 0.1 s
-- while it's on, as before.
local watcher = CreateFrame("Frame")
local hoveredBy = {} -- [who] = true: that addon's chat has the mouse over it
-- (Addons with a hover check of their own add a function: called once the
-- button's on, till it says true (hooked), with ns.ChatCopyHover to call.)
ns.chatHoverWatchers = ns.chatHoverWatchers or {}
local hooked, watchersDone = false, {}

-- Fixed names for the CPU recording (ns.NoteLoopWake).
local function Wake(why)
	ns.NoteLoopWake("Chat copy button", why)
	ns.WakeFeatureLoop(watcher)
end
function ns.ChatCopyHover(who, hovered)
	hoveredBy[who] = hovered and true or nil
	Wake(hovered and "chat hovered" or "chat left")
end

-- (Each sweep while on, a flag's check once all are in.)
local function HookHover()
	if not hooked and type(rawget(_G, "FCF_FadeInChatFrame")) == "function" then
		hooked = true
		timedHook("FCF_FadeInChatFrame", function() Wake("chat faded in") end)
	end
	for i, add in ipairs(ns.chatHoverWatchers) do
		if not watchersDone[i] then
			local ok, done = pcall(add, ns.ChatCopyHover)
			watchersDone[i] = ok and done and true or nil
		end
	end
end

local function Wanted()
	if ns.db and FeatureOn("chatCopyButton") then
		HookHover()
		-- (A client without the game's fade-in: looking all the time, as before.)
		if not hooked or (ns.perfOld and ns.perfOld.chatCopyButton) or next(hoveredBy) then return true end
		for _, frameName in ipairs(CHAT_FRAMES or {}) do
			local chatFrame = _G[frameName]
			-- (Shown only: a window hidden while faded in, a tab switched, never
			-- fades out, its flag left on.)
			if chatFrame and chatFrame.hasBeenFaded and ns.Flag(chatFrame:IsShown()) then return true end
		end
	end
	for _, button in pairs(buttons) do
		if button:IsShown() then return true end
	end
	return false
end
-- (For the offline check, Tools/offline/chatcopybuttonrest.lua.)
ns.ChatCopyWanted = Wanted

ns.FeatureLoop(watcher, ns.Profiled("Chat copy button", function()
	Update(FeatureOn("chatCopyButton"))
end), Wanted, CHECK_INTERVAL)

-- Chat history (chatHistory): each chat window's newest lines, by character
-- in CinematicCharDB.chatHistory[window number], come back at login and
-- /reload. A line is { time, text, "rrggbb" or false, chat type id or false }.
-- Written as lines arrive, so there's nothing to do at logout and a crash
-- loses nothing. 200 lines a window is about 50KB, a day's limit on top: the
-- saved file stays small however long you play. Restored lines keep their
-- first time, so they still age out a day after they were said.
local HISTORY_LINES = 200
local HISTORY_AGE = 24 * 60 * 60
local HISTORY_LONGEST = 1000 -- (longer: an addon's dump, not chat)

-- Battle.net names are tokens that mean someone else next session.
local function HistoryText(text)
	text = text:gsub("|HBNplayer:.-|h(.-)|h", "%1"):gsub("|K.-|k", "?")
	return text
end

local function SaveLine(index, text, r, g, b, id)
	if not FeatureOn("chatHistory") or not Readable(text) or text == "" or #text > HISTORY_LONGEST then
		return
	end
	local history = ns.chardb.chatHistory
	if not history then
		history = {}
		ns.chardb.chatHistory = history
	end
	local lines = history[index]
	if not lines then
		lines = {}
		history[index] = lines
	end
	r, g, b = Number(r), Number(g), Number(b)
	lines[#lines + 1] = { time(), HistoryText(text), r and g and b and Hex(r, g, b):sub(5) or false, Number(id) or false } -- utf8: ascii (a hex color)
	if #lines > HISTORY_LINES then
		table.remove(lines, 1)
	end
end

-- The lines young enough to keep, the newest HISTORY_LINES of them.
local function FreshLines(lines)
	local fresh = {}
	local oldest = time() - HISTORY_AGE
	for _, line in ipairs(lines) do
		if type(line) == "table" and type(line[1]) == "number" and line[1] >= oldest and type(line[2]) == "string" then
			fresh[#fresh + 1] = line
		end
	end
	while #fresh > HISTORY_LINES do
		table.remove(fresh, 1)
	end
	return fresh
end

-- The format for a restored line's time (chatHistoryTime), as the game's clock
-- shows it, or nil: off, or the game's Chat Timestamps put the time in the
-- line already.
local function TimeFormat()
	local gameStamp = C_CVar.GetCVar("showTimestamps")
	if not ns.Setting("chatHistoryTime") or (gameStamp and gameStamp ~= "none") then
		return nil
	end
	return C_CVar.GetCVarBool("timeMgrUseMilitaryTime") and "%H:%M" or "%I:%M %p"
end

local function Restore(chatFrame, lines)
	local timeFormat = TimeFormat()
	-- (Old copies, not new lines: the dev error box skips them, ErrorWindow.lua.)
	ns.chatRestoring = true
	for _, line in ipairs(lines) do
		local colour = line[3]
		local text = timeFormat and ("|cff999999[%s]|r %s"):format(date(timeFormat, line[1]), line[2]) or line[2]
		if type(colour) == "string" then
			chatFrame:AddMessage(text, tonumber(colour:sub(1, 2), 16) / 255, tonumber(colour:sub(3, 4), 16) / 255,
				tonumber(colour:sub(5, 6), 16) / 255, line[4] or nil)
		else
			chatFrame:AddMessage(text, nil, nil, nil, line[4] or nil)
		end
	end
	ns.chatRestoring = nil
	if #lines > 0 then
		chatFrame:AddMessage(L["Earlier chat is above this line"], 0.6, 0.6, 0.6)
	end
end

-- Each chat window's AddMessage hooked the first time Keep chat history is on
-- (at login, or as it's turned on: the settings changing, ns.BumpSettings).
-- Off, as it starts (players), nothing is hooked: no call on any chat line.
-- (Hooks can't be taken off: turned off later, SaveLine's own check.)
-- 2026-12-03, Tools/inert-plan.md.
local historyHooked = false
local function HookHistory()
	if historyHooked or not FeatureOn("chatHistory") then return end
	historyHooked = true
	for index = 1, NUM_CHAT_WINDOWS or 10 do
		local chatFrame = _G["ChatFrame" .. index]
		if chatFrame and index ~= 2 then -- (2: the combat log, all noise)
			hooksecurefunc(chatFrame, "AddMessage", ns.Profiled("Chat history", function(_, text, r, g, b, id)
				SaveLine(index, text, r, g, b, id)
			end))
		end
	end
end
ns.Listen("SETTINGS_CHANGED", HookHistory)

-- (Quality of Life turned on later than login: no old lines brought into a chat in use, nor the tab below; the
-- SETTINGS_CHANGED that follows hooks both.)
local historyLoader = CreateFrame("Frame")
historyLoader:RegisterEvent("PLAYER_LOGIN")
historyLoader:SetScript("OnEvent", function()
	-- (Its tick off: nothing stays on disk. Its page off, the tick still on:
	-- kept as saved, not shown or added to, till the page is on again. It
	-- was wiped by the page too, and shown with it off. Audit 2026-11-25.)
	local on = FeatureOn("chatHistory")
	if ns.db and not ns.db.chatHistory then
		ns.chardb.chatHistory = nil
	end
	local history = on and ns.chardb.chatHistory or nil
	for index = 1, NUM_CHAT_WINDOWS or 10 do
		local chatFrame = _G["ChatFrame" .. index]
		if chatFrame and index ~= 2 then -- (2: the combat log, all noise)
			if history and type(history[index]) == "table" then
				history[index] = FreshLines(history[index])
				ns.Guard(Restore, chatFrame, history[index])
			end
		end
	end
	-- (After restoring, so those lines aren't saved twice.)
	HookHistory()
end)

-- /cine debug chathistory
function ns.ChatHistoryReport()
	local history = ns.chardb and ns.chardb.chatHistory
	ns.Print(("Chat history: setting %s, %d lines a window, %d hours"):format(
		tostring(FeatureOn("chatHistory")), HISTORY_LINES, HISTORY_AGE / 3600))
	local total = 0
	for index, lines in pairs(history or {}) do
		local bytes = 0
		for _, line in ipairs(lines) do
			bytes = bytes + #line[2] + 60 -- (60: the time, color and the file's table marks)
		end
		total = total + bytes
		local age = lines[1] and (time() - lines[1][1]) / 3600 or 0
		ns.Print(("  window %d (%s): %d lines, oldest %.1f hours, about %.1f KB"):format(index,
			tostring(GetChatWindowInfo and GetChatWindowInfo(index) or "?"), #lines, age, bytes / 1024))
	end
	ns.Print(("  about %.1f KB in this character's saved file"):format(total / 1024))
end

-- Keep the chat tab picked (chatKeepTab): the docked chat tab you had picked
-- is picked again after a login or /reload. The game saves no picked tab: at
-- load FloatingChatFrame_Update docks each window and picks window 1
-- (FCF_DockFrame(chatFrame, docked, id == 1)), and with chat faded in
-- CineMode a player's own channels tab went unpicked unseen (player report
-- 2026-12-10, run q2d2b). Saved by character in CinematicCharDB.chatTab =
-- { id, name } as the pick changes (a hook on FCFDock_SelectWindow, hooked
-- the first time the tick is on: off, nothing runs); picked again once,
-- when the game has docked window 1 and the saved one. The name guards a
-- tab closed or renamed since: no pick then. Nothing per chat line.
local tabPending = false -- (from login till the saved tab is picked or given up: the game's own picks not saved)
local tabHooked = false

local function SaveTab(dock, chatFrame)
	if tabPending or not ns.Setting("chatKeepTab") or dock ~= rawget(_G, "GENERAL_CHAT_DOCK") then return end
	local id = chatFrame and chatFrame.GetID and chatFrame:GetID()
	-- (Whisper tabs the game makes are gone after a reload: the last real one kept.)
	if type(id) ~= "number" or id < 1 or id > (NUM_CHAT_WINDOWS or 10) or chatFrame.isTemporary
		or chatFrame ~= _G["ChatFrame" .. id] then
		return
	end
	local name = GetChatWindowInfo(id)
	local saved = ns.chardb.chatTab
	if not saved then
		saved = {}
		ns.chardb.chatTab = saved
	end
	saved.id, saved.name = id, Readable(name) and name or nil
end

local function HookTab()
	local Select = rawget(_G, "FCFDock_SelectWindow")
	if tabHooked or not ns.chardb or not ns.Setting("chatKeepTab") or type(Select) ~= "function" then return end
	tabHooked = true
	hooksecurefunc("FCFDock_SelectWindow", ns.Profiled("Keep the chat tab", SaveTab))
	-- (Turned on now: the tab picked now is the one a reload brings back.)
	local dock = rawget(_G, "GENERAL_CHAT_DOCK")
	local GetSelected = rawget(_G, "FCFDock_GetSelectedWindow")
	if dock and GetSelected and not tabPending then SaveTab(dock, GetSelected(dock)) end
end
ns.Listen("SETTINGS_CHANGED", HookTab)

-- The saved tab, or nil and why not. Waits ("wait") till the game has
-- docked window 1 (its windows' settings read, its pick of window 1 made),
-- then the saved window: closed, renamed or undocked since, no pick.
local function SavedTab()
	local saved = ns.chardb and ns.chardb.chatTab
	local id = type(saved) == "table" and saved.id
	if type(id) ~= "number" then return nil, "none saved" end
	local first = rawget(_G, "ChatFrame1")
	if not (first and first.isDocked) then return nil, "wait" end
	local chatFrame = _G["ChatFrame" .. id]
	local name, _, _, _, _, _, _, _, docked = GetChatWindowInfo(id)
	if not chatFrame or not Readable(name) or name == "" then return nil, "gone" end
	if saved.name and name ~= saved.name then return nil, "renamed" end
	if not (docked and chatFrame.isDocked) then return nil, "not docked" end
	return chatFrame
end

local tabLoader = CreateFrame("Frame")
local function TryRestoreTab(giveUp)
	if not tabPending then return end
	local chatFrame, why = SavedTab()
	if not chatFrame and why == "wait" and not giveUp then return end
	tabPending = false
	tabLoader:UnregisterAllEvents()
	local dock = rawget(_G, "GENERAL_CHAT_DOCK")
	local GetSelected = rawget(_G, "FCFDock_GetSelectedWindow")
	if chatFrame and dock and GetSelected and GetSelected(dock) ~= chatFrame then
		-- (FCF_SelectDockFrame: as clicking the tab does, its flash stopped too.)
		local SelectFrame = rawget(_G, "FCF_SelectDockFrame") or rawget(_G, "FCFDock_SelectWindow")
		if SelectFrame == rawget(_G, "FCF_SelectDockFrame") then ns.Guard(SelectFrame, chatFrame)
		elseif SelectFrame then ns.Guard(SelectFrame, dock, chatFrame) end
	end
	ns.chatTabRestored = chatFrame and chatFrame:GetName() or why -- (/cine debug chattab reads it)
end

tabLoader:RegisterEvent("PLAYER_LOGIN")
tabLoader:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then
		tabLoader:UnregisterEvent("PLAYER_LOGIN")
		-- (Its tick off: nothing stays on disk, as Keep chat history.)
		if ns.db and not ns.db.chatKeepTab then ns.chardb.chatTab = nil end
		if ns.Setting("chatKeepTab") and ns.chardb.chatTab then
			tabPending = true
			tabLoader:RegisterEvent("UPDATE_CHAT_WINDOWS")
			tabLoader:RegisterEvent("PLAYER_ENTERING_WORLD")
			-- (Docked by then or never: the game's picks saved again after.)
			C_Timer.After(10, function() TryRestoreTab(true) end)
		end
		HookTab()
	end
	TryRestoreTab(false)
end)
-- (Offline checks: a second login in one load, Tools/offline/chatkeeptabmatrix.lua.)
function ns.ChatTabResetLogin()
	tabPending = false
	tabLoader:RegisterEvent("PLAYER_LOGIN")
end
end) -- (ns.Module "qol")
