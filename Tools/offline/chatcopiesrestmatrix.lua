-- Chat's copied lines (Show just those messages, UI/Chat.lua's copy watch)
-- at rest, old code against new (the rest sleep, 2026-12-03), offline (Lua
-- 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/chatcopiesrestmatrix.lua [forever|retail] < /dev/null
-- Each run in its own process: "old" (ns.perfOld.chatCopies: the watch every
-- frame while a copy's up) and "new" (every frame only while a window comes
-- up under a copy or a copy fades, woken by the frames pass through
-- ns.WakeChatCopies; else a look every quarter second, or at a copy's end).
-- After each path (a line copied; standing still with it up; the window
-- coming up under it, its line on the window's own or a newer line under it;
-- its time running out; the window coming up with no wake), whether the copy
-- shows and its alpha must read the same in both (FAIL: the new asleep where
-- the old acted). Standing still 2 s with a copy up: the new's watch runs at
-- most 10 times, the old's every frame. PASS or FAIL.
local client = arg and arg[1] or "forever"
local which = arg and arg[2]
local clock = dofile("Tools/offline/restclock.lua")

if which ~= "old" and which ~= "new" then
	local oldRuns, newRuns = clock.Compare("Tools/offline/chatcopiesrestmatrix.lua", client)
	clock.RestCheck("copy up, standing still", oldRuns, newRuns, 10, 50)
	clock.Done()
	return
end

-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(stub)
	clock.Install()
	-- (Our copy frame: its alpha kept, to read back.)
	stub.Methods.SetAlpha = function(self, alpha) self._a = alpha end
	stub.Methods.GetAlpha = function(self) return self._a or 1 end
	stub.Methods.SetFadeDuration = function(self, seconds) self._fadeTime = seconds end
	stub.Methods.GetFadeDuration = function(self) return self._fadeTime or 0 end
end)
-- luacheck: pop
if which == "old" then ns.perfOld = { chatCopies = true } end
clock.Watch(wow, { "UI/Chat.lua" })

local db = ns.db
db.handleFrames, db.handleChat, db.chatPeek, db.chatPeekLinesOnly = true, true, true, true
ns.BumpSettings()

-- A game chat window: its lines (newest last), alpha and scroll.
local cf = wow.CreateFrame("ScrollingMessageFrame", "ChatCopiesRestWindow", UIParent)
cf._lines, cf._fade, cf._bottom = {}, 0, true
rawset(cf, "AddMessage", function(self, line, r, g, b) table.insert(self._lines, { line, r or 1, g or 1, b or 1 }) end)
rawset(cf, "GetNumMessages", function(self) return #self._lines end)
rawset(cf, "GetMessageInfo", function(self, i)
	local entry = self._lines[i]
	if entry then return entry[1], entry[2], entry[3], entry[4] end
end)
rawset(cf, "GetEffectiveAlpha", function(self) return self._fade end)
rawset(cf, "AtBottom", function(self) return self._bottom end)
cf:Show()
for i = 1, 10 do cf:AddMessage(("[10:%02d] [Zed]: filler %d"):format(i, i)) end

local function Says(name)
	local st = ns.ChatCopyState and ns.ChatCopyState(cf)
	clock.Obs(name, st and st.shown and ("shown %.2f"):format(st.alpha or -1) or "hidden")
end
local n = 0
local function Peek()
	n = n + 1
	local line = ("[11:%02d] [Bob]: hello %d"):format(n % 60, n)
	cf:AddMessage(line)
	ns.ChatTestPeek(cf, line)
	clock.Frame()
end
-- (The frames pass bringing the window up: it wakes the watch, then the
-- window's alpha climbs over its 0.1 s.)
local function Rise(wake)
	if wake then ns.WakeChatCopies() end
	-- (No wake: only a moment after is read; the new sees it up to COPY_SLOW later.)
	cf._fade = 0.5
	clock.Frame()
	if wake then Says("window half up") end
	clock.Advance(0.05)
	cf._fade = 1
	clock.Frame()
	if wake then Says("window up") end
	clock.Advance(0.3)
	Says((wake and "" or "no wake: ") .. "window up a moment")
end
local function Down()
	cf._fade = 0
	clock.Advance(0.5)
end

Says("start")
Peek()
Says("a line copied")
clock.Advance(0.5)
clock.Reset()
clock.Advance(2)
clock.Runs("copy up, standing still", "UI/Chat.lua")
Says("standing still with a copy up")
-- On its line: held whole, gone once the window's up.
Rise(true)
Down()
-- A newer line under it: the quick fade as the window starts to come up.
Peek()
clock.Advance(1)
cf:AddMessage("[11:30] [Ann]: you receive loot")
clock.Advance(1)
Rise(true)
Down()
-- Its time running out, standing still.
Peek()
local hold = ns.HoldTime and ns.HoldTime("chatPeekTime") or 10
clock.Advance(hold + 3)
Says("its time out")
-- The window up with nothing to wake the watch (UIParent's alpha, say):
-- the old saw it next frame, the new at its next slow look.
Peek()
clock.Advance(1)
Rise(false)
Down()
clock.Check("no errors in Chat's loops", not tostring(clock.lastError or ""):find("Chat", 1, true), clock.lastError)
clock.Done()
