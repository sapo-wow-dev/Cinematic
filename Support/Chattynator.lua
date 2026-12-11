-- Cinematic: Chattynator, a chat addon that replaces the game's chat. It
-- parks the game's chat windows and tabs in a hidden frame and turns their
-- events off (ChatFrame1 keeps whispers only), listens to chat itself and
-- draws its own windows: unnamed frames, children of its named
-- ChattynatorHyperlinkHandler (held at alpha 0), each with a tab bar
-- (.TabsBar, its tabs in .Tabs) and a button bar the game's chat buttons are
-- moved into (QuickJoinToastButton / FriendsMicroButton, the menu, channel
-- and voice buttons: they keep their own rows, faded wherever they sit). It
-- keeps the game's input box, ChatFrame1EditBox, under its first window.
--
-- How we handle it (Tools/addon-kit/addons/Chattynator.md):
--  - Each window ignores its parent's alpha and sets its own every 0.08 s
--    (its idle fade, and back to full for a new line, the mouse or typing):
--    found by a scanner, faded with the Chat window row with its SetAlpha
--    hooked, so its own fade still plays under ours.
--  - Its first window is the main chat window's panel (FrameLinks.lua): a
--    message peeking the main window brings it up, its background goes with
--    the Chat page's Background, its scroll holds chat up, and typing brings
--    it up with the input box (it copies its alpha onto the box).
--  - It runs the game's message filters with its own message frame, not a
--    chat window: that frame stands for the main window in our peek filter
--    (ns.AddChatFilterFinder, UI/Chat.lua).
--  - A flashing tab ignores its parent's alpha (its Dark and Boxed looks):
--    each tab is faded with the chat too, and the fade's nesting worked out
--    again as a tab starts or stops flashing.
--  - It keeps its own chat log and copy box: Keep chat history and the Copy
--    chat button stand aside (Addon Conflicts rows).
-- Its other windows (a second one is the player's to add) fade with the
-- chat the same way; a message brings up the first only, which tab a line
-- lands in being its own business.
local _, ns = ...
local _, hooksecurefunc = ns.TimedFile("Support/Chattynator.lua")
local L = ns.L
local LABEL = "Chattynator"

-- Advanced Frames page (no columns: it follows the Chat page).
table.insert(ns.ADDON_NOTES, {
	addon = "Chattynator", label = LABEL,
	works = L["Follows the Chat page"],
	about = L["Chattynator's chat windows fade and come up as the Chat page says."],
})

-- A window of its: the pool's frames under its handler, each with its
-- message area and tab bar. (Released ones have ID 0 and are hidden.)
local function IsWindow(frame)
	return type(frame) == "table" and type(rawget(frame, "ScrollingMessages")) == "table"
		and type(rawget(frame, "TabsBar")) == "table" and ns.Reachable(frame)
end

local function AtBottom(window)
	local messages = rawget(window, "ScrollingMessages")
	if type(messages) == "table" and type(messages.AtBottom) == "function" then
		return messages:AtBottom()
	end
	return nil
end

-- A tab starting or stopping its flash: whether its window's fade reaches it
-- changes (it ignores its parent's alpha while it flashes). Worked out again
-- only when that flips, once for every tab that did in that frame.
local flashHooked = setmetatable({}, { __mode = "k" })
local lastIgnoring = setmetatable({}, { __mode = "k" })
local nestingQueued = false
local function RenestSoon()
	if nestingQueued then return end
	nestingQueued = true
	C_Timer.After(0, function()
		nestingQueued = false
		if ns.RecomputeNesting then ns.Guard(ns.RecomputeNesting) end
	end)
end
local function OnFlashing(tab)
	local ignoring = tab.IsIgnoringParentAlpha and tab:IsIgnoringParentAlpha()
	if issecretvalue and issecretvalue(ignoring) then return end
	ignoring = ignoring and true or false
	if lastIgnoring[tab] ~= ignoring then
		lastIgnoring[tab] = ignoring
		RenestSoon()
	end
end

local function FindChat()
	local handler = _G.ChattynatorHyperlinkHandler
	if type(handler) ~= "table" or type(handler.GetChildren) ~= "function" then return end
	for _, window in ipairs({ handler:GetChildren() }) do
		local id = IsWindow(window) and window:GetID() or 0
		if id > 0 then
			if not ns.IsFaded(window) then ns.AddFoundFrame(window, "chat", true, true) end
			if id == 1 then
				local background = rawget(window, "background") -- (its look's: a texture, or a frame)
				ns.ClaimLinkPart("Chattynator", "chatwindow", window, {
					window = _G.ChatFrame1,
					backdrop = type(background) == "table" and { background } or nil,
					atBottom = AtBottom,
					input = _G.ChatFrame1EditBox,
				})
			end
			local tabs = rawget(window.TabsBar, "Tabs")
			for _, tab in ipairs(type(tabs) == "table" and tabs or {}) do
				if type(tab) == "table" and ns.Reachable(tab) then
					if not ns.IsFaded(tab) then ns.AddFoundFrame(tab, "chat", true, false) end
					if not flashHooked[tab] and type(tab.SetFlashing) == "function" then
						flashHooked[tab] = true
						hooksecurefunc(tab, "SetFlashing", OnFlashing)
					end
				end
			end
		end
	end
end

-- Its message frame (private, met only as the filters' first argument): its
-- own methods, mixed into the frame (Core/Messages.lua), tell it apart.
local function MessageFrameWindow(frame)
	if type(rawget(frame, "GetMessageRaw")) == "function" and type(rawget(frame, "SetIncomingType")) == "function" then
		return _G.DEFAULT_CHAT_FRAME or _G.ChatFrame1
	end
	return nil
end

ns.WhenAddonLoads("Chattynator", function()
	ns.AddChatFilterFinder(MessageFrameWindow)
	ns.AddScanner(FindChat)
	-- Its own log and copy box (always there: not settings of its) against ours.
	local function Theirs() return LABEL end
	ns.AddFeatureYield("chatHistory", Theirs, { addon = LABEL, label = "Chat history", group = "windows",
		about = "Your chat lines kept over a /reload or relog: Cinematic's Keep chat history, or Chattynator's own log",
		ours = function() return ns.Setting("chatHistory") end })
	ns.AddFeatureYield("chatCopyButton", Theirs, { addon = LABEL, label = "Copy chat", group = "windows",
		about = "Copying chat lines: Cinematic's Copy chat button, or Chattynator's own copy button and /copy",
		ours = function() return ns.Setting("chatCopyButton") end })
end)

-- The addon kit's expectations (Tools/addon-kit/diff.py), from reading v247
-- on Forever, proven by addon kit run qd06c (2026-12-11: 18 differ as declared, 0 FAIL).
-- It claims the chat: the game's windows and tabs parked in a hidden frame.
ns.AddonKitExpect("Chattynator", "chat.linesOnly", "chatIsDefault", "false: its windows draw the lines")
ns.AddonKitExpect("Chattynator", "chat.linesOnly", "linesOnly", "false: a message brings up its window, no copy")
ns.AddonKitExpect("Chattynator", "link.chatwindow", "*", "its first window is the main window's panel")
ns.AddonKitExpect("Chattynator", "touch.ChatFrame_", "*", "parked in its hidden frame: its windows draw the lines")
ns.AddonKitExpect("Chattynator", "touch.ChatFrame_Tab", "*", "parked in its hidden frame: its own tabs")
-- The game's chat buttons, moved into its button bar (they keep their rows).
-- (No FriendsMicroButton on Forever, and the tab bar and input box probe as
-- without it: run qd06c.)
ns.AddonKitExpect("Chattynator", "*.chatmenu", "*", "moved to its button bar")
ns.AddonKitExpect("Chattynator", "*.chatchannels", "*", "moved to its button bar")
ns.AddonKitExpect("Chattynator", "*.chatquickjoin", "*", "moved to its button bar")
ns.AddonKitExpect("Chattynator", "*.chatdeafen", "*", "moved to its button bar")
ns.AddonKitExpect("Chattynator", "touch.ChatFrameMenuButton", "*", "moved to its button bar")
ns.AddonKitExpect("Chattynator", "touch.ChatFrameChannelButton", "*", "moved to its button bar")
ns.AddonKitExpect("Chattynator", "touch.ChatFrameToggleVoiceDeafenButton", "*", "moved to its button bar")
ns.AddonKitExpect("Chattynator", "touch.QuickJoinToastButton", "*", "moved to its button bar")
-- (Its log and copy box yields are its own rows' probes: no declaration.)
