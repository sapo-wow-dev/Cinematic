-- Dev/CommunityChatTest.lua replayed on the stand-in before its in-game run:
-- a pretend community in a pretend ChatFrame1, the five steps through the kit with
-- pretend time. Up with the tick on, down with it off, the real-line step skips with
-- no line, the tick and rule put back. (Alpha and the window's OnEvent are stand-ins.)
--   python -I Tools/offline/run.py Tools/offline/communitychatrun.lua [forever|retail] < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(log, pattern)
	for _, line in ipairs(log or {}) do if line:find(pattern) then return line end end
end

local now = 100
local timers, tickers = {}, {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end
		end
	end
end
Screenshot = function() end
local cine = true
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end

local COMMUNITY = "Community:2163831900:1"
-- (arg 2 "real": the community is in the channel list and the window. Default: a
-- character in no community, as run q208c: the test adds a stand-in stream.)
local real = arg and arg[2] == "real"
GetChannelList = function()
	if real then return 1, "General", false, 2, COMMUNITY, false end
	return 1, "General", false
end
NUM_CHAT_WINDOWS = 1
local window = wow.CreateFrame("Frame", "ChatFrame1")
window.channelList = real and { "General", COMMUNITY } or { "General" }
window.zoneChannelList = { 1, 0 }
window.AddChannel = function(self, name) self.channelList[#self.channelList + 1] = name self.zoneChannelList[#self.channelList] = 0 end
window.RemoveChannel = function(self, name)
	for i, v in pairs(self.channelList) do if v == name then self.channelList[i] = nil end end
end
window.IsEventRegistered = function() return true end
window.GetNumMessages = function() return 0 end
local handlerCalls = 0
window.GetScript = function()
	return function(cf, event, text, ...)
		handlerCalls = handlerCalls + 1
		ns.chatTestPeeks = (ns.chatTestPeeks or 0)
		ns.ChatTestFilter(cf, event, text, ...)
	end
end
_G.ChatFrame1 = window
ns.db.handleFrames, ns.db.handleChat, ns.db.chatPeek = true, true, true
ns.db.chatHideOwn, ns.db.chatHideBubbled = false, false
ns.db.chatPeekChannelList[COMMUNITY] = nil
local NAME = real and COMMUNITY or "Community:1:1"
-- (Alpha: faded, up while the window's peek hold runs.)
ns.ChatTestAlpha = function(cf) return (ns.chatPeekUntil[cf] or 0) > now and 1 or 0.1 end
ns.ChatTestFilter = ns.ChatTestFilter or function() end
ns.ChatCopyState = nil

ns.HandleSlash("debug communitychat")
Advance(2)
Advance(300)
local log = CinematicDB.communityChatTestLog
local done = Has(log, "DONE: ")
print(done)
Check("finished DONE", done ~= nil)
Check("the community found in ChatFrame1", Has(log, "using " .. NAME .. " in ChatFrame1") ~= nil, Has(log, "using"))
Check("stand-in stream only when no real community", (Has(log, "stand%-in stream Community") ~= nil) == (not real))
Check("stand-in stream taken off the window and its tick gone", real or (not (function()
	for _, v in pairs(window.channelList) do if v == NAME then return true end end
end)() and ns.db.chatPeekChannelList[NAME] == nil))
Check("the line went through the window's handler", handlerCalls >= 3, handlerCalls)
Check("up: tick on comes up", Has(log, "verdict PASS up: tick on: chat came up") ~= nil, Has(log, "tick on"))
Check("down: tick off stays down", Has(log, "verdict PASS down: tick off: chat stayed down") ~= nil, Has(log, "tick off"))
Check("bare shape logged, no verdict", Has(log, "bare name only: chat came") ~= nil)
Check("real step skips with no real line", Has(log, "SKIP real:") ~= nil, Has(log, "real community"))
Check("tick put back (was unset)", ns.db.chatPeekChannelList[COMMUNITY] == nil, ns.db.chatPeekChannelList[COMMUNITY])
Check("CineMode back on", cine == true)
if fails > 0 then for _, l in ipairs(log or {}) do print(l) end end
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
