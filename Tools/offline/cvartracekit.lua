-- /cine debug cvartrace on the test kit (Dev/CVarTraceTest.lua), offline:
--   python -I Tools/offline/run.py Tools/offline/cvartracekit.lua [forever|retail] < /dev/null
-- Step 1 unticks the plate options in CineMode, judges each, and puts them
-- and CineMode back; step 3 turns the trace's PASS / FAIL lines into the
-- kit's verdicts; the old command and its wrapper line are gone.
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(log, pattern)
	for _, line in ipairs(log or {}) do
		if line:find(pattern) then return line end
	end
end

local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local now = 100
local timers = {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
local tickers = {}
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
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end
local cvars = {}
local UNTICK = { "nameplateShowAll", "nameplateShowEnemies", "nameplateShowEnemyPlayers", "nameplateShowFriendlyNPCs",
	"nameplateShowFriends", "nameplateShowFriendlyPlayers" }
for _, name in ipairs(UNTICK) do cvars[name:lower()] = "1" end
GetCVar = function(name) return cvars[name:lower()] or "0" end
SetCVar = function(name, value) cvars[name:lower()] = tostring(value) end
ns.SetYourCVar = function(name, value) SetCVar(name, value) end
InCombatLockdown = function() return false end
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end

Check("the old command is gone", ns.CVarTraceTest == nil)
local wrapped = false
for _, entry in ipairs(ns.TestKitOld or {}) do if entry.cmd == "cvartrace" then wrapped = true end end
Check("not on the old tests' list", not wrapped)
Check("a kit test", ns.TestKit.Has("cvartrace") ~= nil)

-- Step 1.
ns.HandleSlash("debug cvartrace 1")
Advance(10)
local log = CinematicDB.cvarTraceTestLog
local done = Has(log, "DONE: ")
Check("step 1 DONE, 6 pass", done and done:find("6 pass, 0 fail", 1, true) ~= nil, done)
Check("a verdict per option", Has(log, "PASS .*nameplateShowFriendlyNPCs after CineMode let go") ~= nil)
local back = true
for _, name in ipairs(UNTICK) do if GetCVar(name) ~= "1" then back = false end end
Check("options put back at the end", back)
Check("CineMode off again, as it was", cine == false)
Check("undo cleared", CinematicDB.cvarTraceUndo == nil and CinematicDB.cvarTraceTestUndo == nil)

-- Step 3, the trace's lines judged.
CinematicDB.cvarTraceLog = { "31.00 PASS: nameplateShowAll after the login (unticked before it) stayed off",
	"32.00 FAIL: A, an other plate addon's write at login switches them back on: x=1",
	"33.00 B: Enemies the addon switched off is 1 (no Enemies row ticked here: not judged)" }
CinematicDB.cvarTraceDone = true
ns.HandleSlash("debug cvartrace 3")
Advance(5)
log = CinematicDB.cvarTraceTestLog
done = Has(log, "DONE: ")
Check("step 3: 1 pass, 1 fail from the trace", done and done:find("1 pass, 1 fail", 1, true) ~= nil, done)
Check("the B line logged", Has(log, "B: Enemies the addon") ~= nil)
if fails > 0 then
	for _, line in ipairs(log or {}) do print("  log: " .. line) end
end

print(fails == 0 and "all passed" or (fails .. " failed"))
-- luacheck: pop
if fails > 0 then os.exit(1) end
