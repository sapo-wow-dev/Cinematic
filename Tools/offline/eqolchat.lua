-- Support/EnhanceQoLChat.lua on a stand-in EnhanceQoL chat window (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/eqolchat.lua [forever|retail] < /dev/null
-- B44 (2026-12-13): EnhanceQoL 13.30 can draw the chat window itself
-- (EQOLChatFramePrototype under the hidden EQOLChatLinkReceiver, detached tabs in windows of
-- their own); Cinematic's Chat window row didn't hide it and the Find frames tab's Load refused
-- the receiver. Checks, on the stand-in (the real one: Dev/EnhanceQoLChatSupportTest.lua):
--   1 window off: nothing found, nothing claimed, our chat history and copy button play
--   2 window on: the window and its prompt line found, faded by the Chat window row; the window
--     claimed as the main window's panel (its input box's holder, its scroll read, its body)
--   3 a detached tab's window, in use or pooled, found on the next pass
--   4 our chat history and copy button stand aside only while the window is on
--   5 a pass with everything found adds no frame and makes (almost) no garbage
--   6 the Load refusal for the receiver names Interface > Chat and its /cine find id
-- PASS or FAIL per check.
-- luacheck: ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

ns.Print = function() end
ns.db.handleFrames = true
ns.db.handleChat = true
ns.db.handleAddonFrames = true
ns.db.chatHistory = true
ns.db.chatCopyButton = true
pcall(ns.SyncSwitches)

-- The stand-in: the receiver, the window under it, its prompt line and body, the game's chat.
local receiver = CreateFrame("Frame", "EQOLChatLinkReceiver", UIParent)
local window = CreateFrame("Frame", "EQOLChatFramePrototype", receiver)
local prompt = CreateFrame("Button", nil, window)
local body = CreateFrame("Frame", nil, window)
CreateFrame("Button", "ChatFrameMenuButton", window) -- (parked in its toolbar)
local chat = { active = false, frame = window, input = prompt, body = body, offset = 0,
	detachedWindows = {}, detachedPool = {} }
rawset(_G, "EnhanceQoL", { ChatFramePrototype = chat })
local IsLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(name) return name == "EnhanceQoLChatSocial" or IsLoaded(name) end
-- (How each frame was handed over: the prompt line must follow its own alpha, or its
-- SetAlpha(1) wake shows it under a hidden row: run q8089, B44, 2 s at 1.00.)
local handed = {}
local plainFound = ns.AddFoundFrame
ns.AddFoundFrame = function(frame, group, own, hook)
	handed[frame] = { own = own, hook = hook }
	return plainFound(frame, group, own, hook)
end
-- (Its scanner, caught as the support file adds it, for the garbage check.)
local scanner
local plainAdd = ns.AddScanner
ns.AddScanner = function(fn)
	scanner = fn
	return plainAdd(fn)
end
wow.Fire("ADDON_LOADED", "EnhanceQoLChatSocial")
ns.AddScanner = plainAdd

local function Faded(frame)
	return ns.IsFaded(frame) and true or false
end
local function Managed(frame)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame then return entry end
	end
end

-- 1: off.
Check("0 its scanner was added when the module loaded", scanner ~= nil)
ns.BuildManagedList()
Check("1 window off: not found", not Faded(window) and not Faded(prompt))
Check("1 window off: no claim", ns.chatPeekPanels[_G.ChatFrame1] ~= window)
Check("1 window off: our history and copy play", ns.FeatureYieldedTo("chatHistory") == nil
	and ns.FeatureYieldedTo("chatCopyButton") == nil)

-- 2: on.
chat.active = true
ns.BuildManagedList()
ns.ApplyFrameLinks() -- (the game does it a frame after a claim: C_Timer.After(0))
Check("2 window on: window and prompt line found", Faded(window) and Faded(prompt))
local entry = Managed(window)
Check("2 window is a Chat window row frame", entry ~= nil and entry.group == "chat", entry and entry.group)
Check("2 prompt line is one too", Managed(prompt) ~= nil and Managed(prompt).group == "chat")
Check("2 prompt line follows its own alpha and its hook (it ignores the window's)", handed[prompt] ~= nil and handed[prompt].own == true and handed[prompt].hook == true)
Check("2 claimed as the main window's panel", ns.chatPeekPanels[_G.ChatFrame1] == window)
Check("2 and its input box's holder", ns.chatPeekPanels[_G.ChatFrame1EditBox] == window)
Check("2 scroll read: at the bottom", ns.chatPanelAtBottom[window] and ns.chatPanelAtBottom[window]() == true)
chat.offset = 4
Check("2 scrolled up reads false", ns.chatPanelAtBottom[window]() == false)
chat.offset = 0
Check("2 its body goes with the Background", type(ns.chatLinkBackdrop[window]) == "table"
	and ns.chatLinkBackdrop[window][1] == body)
Check("2 chat isn't the game's own", ns.ChatIsDefault() == false)

-- 3: detached tabs, in use and pooled.
local tabWindow = CreateFrame("Frame", nil, receiver)
local pooled = CreateFrame("Frame", nil, receiver)
chat.detachedWindows[{}] = tabWindow
chat.detachedPool[1] = pooled
ns.BuildManagedList()
Check("3 detached window found", Faded(tabWindow))
Check("3 pooled window found (faded before it's reused)", Faded(pooled))

-- 4: yields.
Check("4 Keep chat history stands aside while on", ns.FeatureYieldedTo("chatHistory") ~= nil)
Check("4 Copy chat button stands aside while on", ns.FeatureYieldedTo("chatCopyButton") ~= nil)

-- 5: a pass with all found.
local count = #ns.managed
ns.BuildManagedList()
Check("5 a second pass adds no frame", #ns.managed == count, #ns.managed .. " vs " .. count)
if scanner then
	collectgarbage("collect")
	collectgarbage("stop")
	local before = collectgarbage("count")
	for _ = 1, 200 do scanner() end
	local grew = collectgarbage("count") - before
	collectgarbage("restart")
	Check("5 200 passes of its scanner make under 2 KB", grew < 2, ("%.2f KB"):format(grew))
end

-- 6: the Load refusal.
local held = ns.HeldBuiltIn(receiver)
local said = ns.HeldRowMessage("EQOLChatLinkReceiver", held)
Check("6 the receiver holds a built-in frame (the chat menu button)", held ~= nil)
Check("6 the refusal names the row's place and id", type(said) == "string" and said:find("Interface > Chat", 1, true)
	and said:find("/cine find row:chatmenu", 1, true) and not said:find("HUD page", 1, true), said)

-- Window off again (a reload in the game): our history and copy are back.
chat.active = false
Check("1b window off again: history and copy play", ns.FeatureYieldedTo("chatHistory") == nil
	and ns.FeatureYieldedTo("chatCopyButton") == nil)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
