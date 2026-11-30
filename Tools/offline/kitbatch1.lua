-- /cine debug shoulder on the test kit (Dev/ShoulderCamTest.lua), offline:
--   python -I Tools/offline/run.py Tools/offline/kitbatch1.lua [forever|retail] < /dev/null
-- A kit test with a step per word; the word typed runs its step alone; an
-- instant word (scan) and no word (help) reach DONE; cams (hands off, timed)
-- runs to its end with its boxes on the kit's box and its last box as the
-- DONE; typed again mid-run it stops, and its run is stopped too; a run's
-- PASS / UNSURE lines are the kit's verdicts, a refusal a FAIL. Driven
-- through ns.TestKitRun (what Slash.lua's kit branch calls) while Slash.lua's
-- old "shoulder <word>" branch is still there.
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
GetCVar = function(name) return cvars[name:lower()] or "0" end
SetCVar = function(name, value) cvars[name:lower()] = tostring(value) end
ConsoleExec = function() end
GetCameraZoom = function() return 8 end
InCombatLockdown = function() return false end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end

local def = ns.TestKit.Has("shoulder")
Check("a kit test", def ~= nil)
Check("ns.ShoulderTest kept (the sim and selffront call it)", type(ns.ShoulderTest) == "function")
Check("a step per word", def and def.stepOf and def.stepOf.selfdump and def.stepOf.sweep and def.stepOf.sizes ~= nil)

local function Run(words, seconds)
	ns.TestKitRun(words)
	Advance(seconds or 3)
	return CinematicDB.shoulderTestLog
end

-- An instant word: its step alone, DONE.
local log = Run("shoulder scan")
local done = Has(log, "DONE: ")
Check("scan: DONE, 1 pass", done and done:find("1 pass, 0 fail", 1, true) ~= nil, Has(log, "verdict FAIL") or done)
Check("scan: its step alone", Has(log, "1 of 45 step") ~= nil or Has(log, "step 2 scan") ~= nil)
Check("scan: no other step ran", Has(log, "step 1 help") == nil and Has(log, "step 3 frames") == nil)

-- No word: the help step.
log = Run("shoulder")
done = Has(log, "DONE: ")
Check("no word: the help step, DONE", Has(log, "step 1 help") ~= nil and done and done:find("1 pass, 0 fail", 1, true) ~= nil, done)
Check("no word: the words listed", Has(log, "said: shoulder: scan, frames") ~= nil)

-- A number in the words (shift 3, spot 35) isn't a step number.
log = Run("shoulder spot 35")
Check("spot 35: the spot step", Has(log, "step 13 spot") ~= nil and Has(log, "step 35") == nil)
Check("spot 35: set", math.abs((ns.db.shoulderCamSpot or 0) - 0.35) < 0.001, ns.db.shoulderCamSpot)

-- A timed hands-off run, to its end.
log = Run("shoulder cams", 15)
done = Has(log, "DONE: ")
Check("cams: DONE, no fail", done and done:find(" 0 fail", 1, true) ~= nil, done)
Check("cams: its boxes on the kit's box, hands off", Has(log, "hands off: Cams 1/") ~= nil)
Check("cams: its last box the kit's DONE", Has(log, "its last box: Cams run done") ~= nil)
Check("cams: a PASS when it ended", Has(log, "PASS cams: cams: its run ended") ~= nil)

-- Typed again mid-run: stopped, and its run with it.
ns.TestKitRun("shoulder cams")
Advance(0.5)
ns.TestKitRun("shoulder cams")
Advance(1)
log = CinematicDB.shoulderTestLog
Check("cams typed again: STOPPED", Has(log, "STOPPED: ") ~= nil)
local said
local base = ns.Print
ns.Print = function(text, ...) if tostring(text):find("already running") then said = true end return base(text, ...) end
ns.TestKitRun("shoulder cams")
Advance(15)
ns.Print = base
Check("cams typed again: its run stopped too (a new one starts)", not said)
Check("undo cleared", CinematicDB.shoulderTestUndo == nil)

-- A run's own lines as verdicts: partyself's UNSURE (a SKIP, once, not again
-- from its "verdicts:" line), ending as it starts; standin's "build PASS";
-- a run that won't start (selftarget, the Shoulder Cam off) a FAIL saying why.
log = Run("shoulder partyself")
done = Has(log, "DONE: ")
Check("partyself: its UNSURE a SKIP, once", done and done:find("0 pass, 0 fail, 1 skip", 1, true) ~= nil, done)
log = Run("shoulder standin")
Check("standin: its build PASS a verdict", Has(log, "verdict PASS standin: build PASS") ~= nil)
ns.TestKitRun("shoulder standin") -- (stopped)
Advance(1)
ns.db.shoulderCam = false
log = Run("shoulder selftarget")
Check("selftarget, Shoulder Cam off: FAIL, why", Has(log, "FAIL selftarget: it didn't start: .*turn on the Shoulder Cam") ~= nil)

-- A word nobody knows.
log = Run("shoulder nosuchword")
Check("an unknown word: FAIL", Has(log, "FAIL other: not a word") ~= nil)

if fails > 0 then
	for _, line in ipairs(CinematicDB.shoulderTestLog or {}) do print("  log: " .. line) end
end
print(fails == 0 and "all passed" or (fails .. " failed"))
-- luacheck: pop
if fails > 0 then os.exit(1) end
