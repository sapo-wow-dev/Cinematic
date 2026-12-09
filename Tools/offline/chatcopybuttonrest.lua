-- The Copy chat button's loop (UI/ChatCopy.lua) at rest, old code against
-- new (the rest sleep, 2026-12-03), offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/chatcopybuttonrest.lua [forever|retail] < /dev/null
-- Each run in its own process: "old" (ns.perfOld.chatCopyButton: a look
-- every 0.1 s while the button's on, run qa976: 9.5 a second) and "new"
-- (asleep till the game fades a chat window in, FCF_FadeInChatFrame, or
-- Glass says its chat is hovered; awake while the window stays faded in,
-- Glass's hovered or a button's up). Chat windows take no mouse, so no
-- OnEnter comes (FloatingChatFrameTemplate enableMouse="false"). The game's
-- own hover check (FCF_OnUpdate) is played here by hand: the fade-in once
-- the mouse rests on the window, the fade-out a second after it leaves.
-- After each path (mouse away; on the window, faded in; resting there; gone;
-- back on within the second, no new fade-in; Glass's panel hovered and left;
-- the button turned off) the button must read the same in both (FAIL: the
-- new asleep where the old acted). Mouse away 3 s: the new runs 0 times,
-- the old about 30; the same after leaving, with Glass too. Prints "PASS " and
-- "FAIL " lines (restclock.lua), so Tools/prerelease.py runs it.
-- luacheck: globals FCF_FadeInChatFrame FCF_FadeOutChatFrame
local client = arg and arg[1] or "forever"
local which = arg and arg[2]
local clock = dofile("Tools/offline/restclock.lua")

if which ~= "old" and which ~= "new" then
	local oldRuns, newRuns = clock.Compare("Tools/offline/chatcopybuttonrest.lua", client)
	for _, label in ipairs({ "mouse away", "after leaving", "Glass, mouse away", "Glass, after leaving", "turned off" }) do
		clock.RestCheck(label, oldRuns, newRuns, 0, label == "turned off" and 0 or 20)
	end
	clock.Done()
	return
end

-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	-- (A fresh install with Load Quality of Life ticked: a new install starts
	-- without it since 2026-12-09, Modules.lua's OFF_FOR_NEW, as check.lua.)
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
	clock.Install()
	CHAT_FRAMES = { "ChatFrame1" }
	-- (The game's, as far as the flag goes: FloatingChatFrame.lua.)
	FCF_FadeInChatFrame = function(chatFrame) chatFrame.hasBeenFaded = true end
	FCF_FadeOutChatFrame = function(chatFrame) chatFrame.hasBeenFaded = nil end
end)
-- luacheck: pop
if which == "old" then ns.perfOld = { chatCopyButton = true } end
clock.Watch(wow, { "UI/ChatCopy.lua" })
local new = which == "new"

local mouse -- "chat", "panel" or nil
local cf = wow.CreateFrame("ScrollingMessageFrame", "ChatFrame1", UIParent)
rawset(cf, "GetNumMessages", function() return 0 end)
rawset(cf, "GetMessageInfo", function() end)
rawset(cf, "IsMouseOver", function() return mouse == "chat" end)
cf:Show()

local db = ns.db
db.handleQuality = true -- (its page: Quality of life)
local fadeIn = FCF_FadeInChatFrame
db.chatCopyButton = false
ns.BumpSettings()
clock.Advance(1.1)
-- (Off, as for players: nothing hooked, inert-plan.md.)
clock.Check(which .. ": off, the game's fade-in not hooked", FCF_FadeInChatFrame == fadeIn)
db.chatCopyButton = true
ns.BumpSettings()
clock.Advance(1.1) -- (the sweep: on within the second)
if new then
	clock.Check("the game's fade-in hooked once the button's on", FCF_FadeInChatFrame ~= fadeIn)
end

local function Says(name)
	local button = ns.chatCopyButtons[cf]
	clock.Obs(name, button and button:IsShown() and "shown" or "hidden")
end
local function Asleep(name, want)
	if new then clock.Check(name, (ns.ChatCopyWanted() and true or false) == want) end
end
-- The mouse away from the window, a while.
local function Rest(label)
	clock.Reset()
	clock.Advance(3)
	clock.Runs(label, "UI/ChatCopy.lua")
end

Says("start")
Asleep("asleep with the mouse away", false)
Rest("mouse away")
Says("mouse away")

-- On the window: the game fades it in once the mouse rests there 0.2 s.
mouse = "chat"
clock.Advance(0.25)
FCF_FadeInChatFrame(cf)
Asleep("awake once the game fades the window in", true)
clock.Advance(0.15)
Says("on the window, faded in")
clock.Advance(1)
Says("resting on the window")
-- Gone: the button goes; the game fades the window out a second later.
mouse = nil
clock.Advance(0.3)
Says("mouse left")
clock.Advance(0.7)
FCF_FadeOutChatFrame(cf)
clock.Advance(1.1)
Asleep("asleep again after leaving", false)
Rest("after leaving")

-- Back on within the second, still faded in: no new fade-in, the flag keeps it awake.
mouse = "chat"
clock.Advance(0.25)
FCF_FadeInChatFrame(cf)
clock.Advance(0.3)
mouse = nil
clock.Advance(0.3)
Says("off it a moment")
mouse = "chat"
clock.Advance(0.2)
Says("back on within the second")
mouse = nil
clock.Advance(0.3)
FCF_FadeOutChatFrame(cf)
clock.Advance(1.1)

-- Glass: the game's window hidden, its lines on Glass's panel, hover from its bus.
local glass = { listeners = {} }
function glass:Subscribe(kind, fn)
	self.listeners[kind] = self.listeners[kind] or {}
	table.insert(self.listeners[kind], fn)
end
function glass:Dispatch(kind)
	for _, fn in ipairs(self.listeners[kind] or {}) do fn() end
end
rawset(_G, "Glass", glass)
wow.Fire("ADDON_LOADED", "Glass")
local panel = wow.CreateFrame("Frame", nil, UIParent)
rawset(panel, "IsMouseOver", function() return mouse == "panel" end)
panel:Show()
cf:Hide()
ns.chatPeekPanels[cf] = panel
clock.Advance(1.1) -- (the sweep: Glass's bus listened to)
if new then
	clock.Check("Glass's hover listened to", glass.listeners["Glass/MOUSE_ENTER"] ~= nil
		and #glass.listeners["Glass/MOUSE_ENTER"] == 1)
end
Asleep("Glass: asleep with the mouse away", false)
Rest("Glass, mouse away")
mouse = "panel"
glass:Dispatch("Glass/MOUSE_ENTER")
Asleep("Glass: awake on its hover", true)
clock.Advance(0.15)
Says("Glass's panel hovered")
mouse = nil
glass:Dispatch("Glass/MOUSE_LEAVE")
clock.Advance(0.3)
Says("Glass's panel left")
clock.Advance(1.1)
Asleep("Glass: asleep after leaving", false)
Rest("Glass, after leaving")

-- Turned off with the mouse on it: the button goes, the loop with it.
mouse = "panel"
glass:Dispatch("Glass/MOUSE_ENTER")
clock.Advance(0.2)
Says("hovered before turning off")
db.chatCopyButton = false
ns.BumpSettings()
clock.Advance(1.2)
Says("turned off")
Rest("turned off")

clock.Check("no errors in the Copy chat loop", not tostring(clock.lastError or ""):find("ChatCopy", 1, true), clock.lastError)
clock.Done()
