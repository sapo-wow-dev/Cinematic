-- Cinematic: EnhanceQoL's chat window (its module EnhanceQoLChatSocial, a load
-- on demand addon EnhanceQoL loads at login). Optional and off by default
-- (its Chat Window settings, db.chatPrototypeEnabled): on, it draws the main
-- chat window itself, a frame named EQOLChatFramePrototype (an unnamed one
-- for each detached tab, kept in chat.detachedWindows and a pool), all
-- children of EQOLChatLinkReceiver, a hidden helper frame (alpha 0) that
-- only receives hyperlink clicks. The game's chat windows and tabs are
-- parked in a hidden frame and their events turned off (ChatFrame1 keeps
-- whispers, and the filters run with it as the frame); the game's input box
-- (ChatFrame1EditBox) and chat menu button (ChatFrameMenuButton, in its
-- toolbar) are moved into the window.
--
-- How we handle it (Tools/addon-kit/addons/EnhanceQoLChat.md):
--  - Each window ignores its parent's alpha, and sets its own (its idle
--    fade, back to full when woken): found by a scanner, faded with the Chat
--    window row with its SetAlpha followed, so its own fade still plays under
--    ours. The prompt line (its "input", shown while Input always visible is
--    on) ignores the window's alpha too: faded with the chat as well.
--  - Its main window is the main chat window's panel (FrameLinks.lua): a
--    message peeking the main window brings it up, its body goes with the Chat
--    page's Background, its scroll holds chat up, and typing brings it up with
--    the game's input box (a child of the window, so it fades with it).
--  - It keeps its own chat log and copy box: Keep chat history and the Copy
--    chat button stand aside while the window is on (Addon Conflicts rows).
-- The game's chat menu button and the other chat buttons it moves in keep
-- their own rows, faded wherever they sit.
--
-- Why the Load button refused EQOLChatLinkReceiver on the Find frames tab: it
-- holds the game's chat menu button (in the window's toolbar), a row of its
-- own. The receiver is a helper, not the window: the window is found here.
local _, ns = ...
local _, hooksecurefunc = ns.TimedFile("Support/EnhanceQoLChat.lua")
local L = ns.L
local ADDON = "EnhanceQoLChatSocial"
local LABEL = "EnhanceQoL chat window"

-- Advanced Frames page (no columns: it follows the Chat page).
table.insert(ns.ADDON_NOTES, {
	addon = ADDON, label = LABEL,
	works = L["Follows the Chat page"],
	about = L["EnhanceQoL's chat window fades and comes up as the Chat page says."],
})

local EMPTY = {}

-- Its chat object: the window's maker (addon.ChatFramePrototype), on its
-- addon table (the global EnhanceQoL). Read raw: nothing of its is called.
local function Chat()
	local root = rawget(_G, "EnhanceQoL")
	local chat = type(root) == "table" and rawget(root, "ChatFramePrototype")
	if type(chat) == "table" and rawget(chat, "active") == true then return chat end
	return nil
end

local function Window(frame)
	return type(frame) == "table" and ns.Reachable(frame) and frame or nil
end

-- A frame's nesting worked out again when its "ignore the parent's alpha"
-- flips (the prompt line, with Input always visible): once per frame that did
-- in that frame.
local renestQueued = false
local function RenestSoon()
	if renestQueued then return end
	renestQueued = true
	C_Timer.After(0, function()
		renestQueued = false
		if ns.RecomputeNesting then ns.Guard(ns.RecomputeNesting) end
	end)
end
local ignoreHooked = setmetatable({}, { __mode = "k" })
local claimed = setmetatable({}, { __mode = "k" }) -- window -> true: its link claim made

local function AtBottom(chat)
	local offset = chat and rawget(chat, "offset")
	if type(offset) == "number" and not (issecretvalue and issecretvalue(offset)) then return offset == 0 end
	return nil
end

-- Kept answers: a window found stays found (ns.IsFaded, weak) and its link
-- claimed once; a pass is a few table reads and no garbage.
local function Fade(frame, own)
	if frame and not ns.IsFaded(frame) then ns.AddFoundFrame(frame, "chat", own, own) end
end

local function FindChat()
	local chat = Chat()
	if not chat then return end
	local window = Window(rawget(chat, "frame"))
	if window then
		Fade(window, true)
		local input = Window(rawget(chat, "input"))
		if input then
			Fade(input, true) -- (its alpha followed: run q8089, a SetAlpha(1) on it showed it for 2 s under a hidden row)
			if not ignoreHooked[input] and type(input.SetIgnoreParentAlpha) == "function" then
				ignoreHooked[input] = true
				hooksecurefunc(input, "SetIgnoreParentAlpha", RenestSoon)
			end
		end
		if not claimed[window] then
			claimed[window] = true
			local body = Window(rawget(chat, "body"))
			ns.ClaimLinkPart(ADDON, "chatwindow", window, {
				window = _G.ChatFrame1,
				backdrop = body and { body } or nil,
				atBottom = function() return AtBottom(chat) end,
				input = _G.ChatFrame1EditBox,
			})
		end
	end
	-- Detached tabs: a window each, in use or pooled for the next one.
	for _, detached in pairs(rawget(chat, "detachedWindows") or EMPTY) do
		Fade(Window(detached), true)
	end
	for _, detached in ipairs(rawget(chat, "detachedPool") or EMPTY) do
		Fade(Window(detached), true)
	end
end

ns.WhenAddonLoads(ADDON, function()
	ns.AddScanner(FindChat)
	-- Its own log and copy box (while the window's on) against ours.
	local function Theirs() return Chat() and LABEL or nil end
	ns.AddFeatureYield("chatHistory", Theirs, { key = "chatHistoryEqolChat", addon = LABEL, label = "Chat history", group = "windows",
		about = "Your chat lines kept over a /reload or relog: Cinematic's Keep chat history, or the EnhanceQoL chat window's own log",
		ours = function() return ns.Setting("chatHistory") end })
	ns.AddFeatureYield("chatCopyButton", Theirs, { key = "chatCopyButtonEqolChat", addon = LABEL, label = "Copy chat", group = "windows",
		about = "Copying chat lines: Cinematic's Copy chat button, or the EnhanceQoL chat window's own copy button",
		ours = function() return ns.Setting("chatCopyButton") end })
end)

-- The addon kit's expectations (Tools/addon-kit/diff.py): with its window on, the
-- game's chat windows are parked in a hidden frame and its buttons sit in the
-- window's own toolbar slots (read from its files, run q8089 for the parents).
ns.AddonKitExpect("EnhanceQoLChatSocial", "chat.linesOnly", "*", "its window draws the lines, not the game's chat")
ns.AddonKitExpect("EnhanceQoLChatSocial", "link.chatwindow", "*", "its window is the main window's panel")
ns.AddonKitExpect("EnhanceQoLChatSocial", "touch.ChatFrame_", "*", "parked in its hidden frame: its window draws the lines")
ns.AddonKitExpect("EnhanceQoLChatSocial", "touch.ChatFrame_Tab", "*", "parked in its hidden frame: its own tabs")
ns.AddonKitExpect("EnhanceQoLChatSocial", "touch.GeneralDockManager", "*", "parked in its hidden frame")
ns.AddonKitExpect("EnhanceQoLChatSocial", "frame.chattabs", "*", "parked in its hidden frame")
ns.AddonKitExpect("EnhanceQoLChatSocial", "*.chatmenu", "*", "moved to its toolbar slot")
ns.AddonKitExpect("EnhanceQoLChatSocial", "*.chatchannels", "*", "its toolbar replaces the channel button")
ns.AddonKitExpect("EnhanceQoLChatSocial", "*.chatquickjoin", "*", "moved to its toolbar slot")
ns.AddonKitExpect("EnhanceQoLChatSocial", "touch.ChatFrameMenuButton", "*", "moved to its toolbar slot")
ns.AddonKitExpect("EnhanceQoLChatSocial", "touch.ChatFrameChannelButton", "*", "its toolbar replaces the channel button")
ns.AddonKitExpect("EnhanceQoLChatSocial", "touch.QuickJoinToastButton", "*", "moved to its toolbar slot")
ns.AddonKitExpect("EnhanceQoLChatSocial", "frame.chattts", "TextToSpeechButtonFrame.*", "parked in its hidden frame with the game's chat")
ns.AddonKitExpect("EnhanceQoLChatSocial", "touch.TextToSpeechButtonFrame", "*", "parked in its hidden frame with the game's chat")
