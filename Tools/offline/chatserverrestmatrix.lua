-- Chat's server messages peek (UI/Chat.lua, its server message watch) at
-- rest (the rest sleep, 2026-12-03), offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/chatserverrestmatrix.lua [forever|retail] < /dev/null
-- Each run in its own process: "old" (ns.perfOld.serverHook: each chat
-- window's newest lines looked at 4 times a second) and "new" (each line
-- looked at as the window adds it: AddMessage hooked with hooksecurefunc).
-- After each wake path (a server line, another line, the same server line
-- again, a server line with Server messages unticked, ticked again, the
-- page's peek turned off), whether the window peeks must read the same in
-- both (FAIL: the new asleep where the old acted). Then 20 s with no line:
-- the new reads no window line. PASS or FAIL.
local client = arg and arg[1] or "forever"
local which = arg and arg[2]
local clock = dofile("Tools/offline/restclock.lua")

if which ~= "old" and which ~= "new" then
	local oldRuns, newRuns = clock.Compare("Tools/offline/chatserverrestmatrix.lua", client)
	clock.RestCheck("rest window reads", oldRuns, newRuns, 0, 50)
	clock.Done()
	return
end

local reads = 0
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(stub)
	clock.Install()
	NUM_CHAT_WINDOWS = 1
	local cf = stub.CreateFrame("ScrollingMessageFrame", "ChatFrame1", UIParent)
	cf._lines = {}
	rawset(cf, "AddMessage", function(self, line) table.insert(self._lines, line) end)
	rawset(cf, "GetNumMessages", function(self)
		reads = reads + 1
		return #self._lines
	end)
	rawset(cf, "GetMessageInfo", function(self, i)
		reads = reads + 1
		if self._lines[i] then return self._lines[i], 1, 1, 1 end
	end)
	rawset(cf, "AtBottom", function() return true end)
	cf:Show()
end)
-- luacheck: pop
if which == "old" then ns.perfOld = { serverHook = true } end
clock.Watch(wow, { "UI/Chat.lua" })

local db = ns.db
db.handleFrames, db.handleChat, db.chatPeek, db.chatPeekLinesOnly = true, true, true, false
db.chatPeekTypes.server = true
ns.BumpSettings()
wow.Fire("PLAYER_ENTERING_WORLD")
local cf = _G.ChatFrame1
cf:AddMessage("Welcome to the game")
clock.Advance(2)

local function Says(name)
	clock.Obs(name, ((ns.chatPeekUntil[cf] or 0) > clock.now) and "peeks" or "faded")
end
local function Line(text, wait)
	cf:AddMessage(text)
	clock.Advance(wait or 0.5)
end
local PREFIX = SERVER_MESSAGE_PREFIX or "[SERVER]" -- luacheck: ignore 113
local held = ns.HoldTime("chatPeekTime") + 1

Says("start")
Line(PREFIX .. " Restart in 15 minutes")
Says("a server line")
clock.Advance(held)
Line("[Bob]: hi there")
Says("another line")
Line(PREFIX .. " Restart in 15 minutes")
Says("the same server line again")
clock.Advance(held)
db.chatPeekTypes.server = false
ns.BumpSettings()
clock.Advance(0.5)
Line(PREFIX .. " Restart in 10 minutes")
Says("a server line, Server messages unticked")
clock.Advance(held)
db.chatPeekTypes.server = true
ns.BumpSettings()
-- (The old look starts at its next once-a-second sweep and takes the lines up
-- to then as seen: a line within that second never peeked. Waited out.)
clock.Advance(2)
Line(PREFIX .. " Restart in 5 minutes")
Says("a server line, ticked again")
clock.Advance(held)
db.chatPeek = false
ns.BumpSettings()
clock.Advance(0.5)
Line(PREFIX .. " Restart in 1 minute")
Says("a server line, peeks off")
db.chatPeek = true
ns.BumpSettings()
clock.Advance(held)
-- (The last server line peeked for, said again after peeks went off and on: forgotten, it peeks.)
Line(PREFIX .. " Restart in 5 minutes")
Says("the last server line again after peeks off and on")
clock.Advance(held)

-- No line for 20 s.
reads = 0
clock.Advance(20)
print(("RUNS rest window reads %d"):format(reads))
Line(PREFIX .. " Restart now")
Says("a server line after standing still")
clock.Check("no errors in Chat's loops", not tostring(clock.lastError or ""):find("Chat", 1, true), clock.lastError)
clock.Done()
