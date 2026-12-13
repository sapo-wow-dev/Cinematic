-- /cine debug minimaptarget (Dev/MinimapTargetTest.lua) offline, on Forever:
--   python -I Tools/offline/run.py Tools/offline/minimaptarget.lua < /dev/null
-- A stand-in tracking list with a hidden Target filter (on): step 1 finds it,
-- step 2 waits for a soft-only target, times A nothing / B a same-value
-- SetTracking / C a shot, then shots with the filter off and on (a shot that
-- loses the soft target is retaken, every softenemy change logged); at the end the filter is
-- as it was; a plain run leaves the proven step 1 out. Then a run stopped while the
-- filter is off puts it back. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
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

local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	Enum = Enum or {}
	Enum.MinimapTrackingFilter = { Target = 16384, Focus = 32768 } -- (read when the test file loads)
end)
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
local shots = 0
Screenshot = function() shots = shots + 1 end
local cine = true
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
-- (A run that turns CineMode off waits 1.5 s before its first step, for your
-- game settings to come back, Dev/TestKit.lua since 48cec31c: passed here.)
do
	local Slash = ns.HandleSlash
	ns.HandleSlash = function(text)
		local was = cine
		Slash(text)
		if was and not cine then Advance(1.4) end -- (up to its first step: the OFF watch is one tick)
	end
end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end

local list = {
	{ filterID = 1, name = "Auctioneer", active = false },
	{ filterID = 16384, active = true },
	{ filterID = 32768, active = true },
	{ filterID = 2, name = "Find Herbs", spellID = 2383, active = false }, -- (off: step 3 turns it on, run q307c)
}
local sets = 0
C_Minimap = C_Minimap or {}
C_Minimap.GetNumTrackingTypes = function() return #list end
C_Minimap.GetTrackingFilter = function(i) return list[i] and { filterID = list[i].filterID } end
C_Minimap.GetTrackingInfo = function(i) return list[i] and { name = list[i].name, active = list[i].active, spellID = list[i].spellID } end
C_Minimap.SetTracking = function(i, on) sets = sets + 1 list[i].active = on and true or false end
C_Minimap.IsFilteredOut = function() return false end
C_Minimap.GetDefaultTrackingValue = function() return true end
local units = { softenemy = false, target = true }
UnitExists = function(unit) return units[unit] == true end
UnitGUID = function(unit) return units[unit] and ("Creature-" .. unit) or nil end
UnitName = function(unit) return units[unit] and "Skeletal Warder" or nil end
UnitIsUnit = function(a, b) return units[a] == true and units[b] == true end

-- Step 3's sweeps, as the real ones: one starts every 1.5 s (last.at), its
-- names set 0.5 s later as it ends; the mark is "other" with the target rule
-- off (ns.devTargetKindOff) and "target" with it on. An "other" brings the
-- minimap up for 3 s (sweep.reveals: it does, as the user thinks).
-- sweep.why: no sweep runs; sweep.alpha: the minimap held at that alpha;
-- sweep.by: what holds it up (a quest's reveal, as run q0c04). What last
-- brought it up stays, as the real revealedBy.
local sweep = { reveals = true, upUntil = -1, revealedFor = {} }
local function SweepLast()
	if sweep.why then return nil, 1, nil, sweep.why end
	local start = math.floor(now / 1.5) * 1.5
	local kind = ns.devTargetKindOff and "other" or "target"
	local names = now - start >= 0.5 and ("Skeletal Warder (" .. kind .. ")") or nil
	if names and kind == "other" and sweep.reveals and not sweep.revealedFor[start] then
		-- (Held up till let go, as Nearby Dots holds a found dot while you
		-- stand by it: run q8376.)
		sweep.revealedFor[start], sweep.upUntil, sweep.lastBy = true, math.huge, "Skeletal Warder"
	end
	return names, start, sweep.by or sweep.lastBy, nil
end
ns.MinimapSweepLast = SweepLast
ns.CursorSweepLetGo = function() sweep.upUntil = -1 end
Minimap.GetEffectiveAlpha = function() return sweep.alpha or (sweep.upUntil > now and 1 or 0) end
ns.CanCursorSweepMinimap = function() return true end
ns.IsGatheringTrackingOn = function() return list[4] ~= nil and list[4].active == true end
ns.MinimapSweepState = function()
	return ("sweep idle (on true, next in 0.0s, waits: %s), reveal held no"):format(sweep.why or "nothing")
end
UnitCanAttack = function(_, unit) return units[unit] == true end

-- A whole (full) run; the soft target is lost during the OFF shot's first
-- try (as in run qf0e1), so that shot is asked for and taken again.
local loseAt = 3
Screenshot = function()
	shots = shots + 1
	if shots == loseAt then units.softenemy = false end
	-- (Shot 1 flickers: off and back during the shot, as run q4589's shot C.)
	if shots == 1 and loseAt > 0 then
		units.softenemy = false
		C_Timer.After(0.3, function() units.softenemy = true end)
	end
end
ns.HandleSlash("debug minimaptarget full")
Advance(3)
local log = CinematicDB.minimapTargetTestLog
Check("step 1 finds the Target filter", Has(log, "PASS read: the Target filter is in the tracking list: index 2, active true") ~= nil,
	Has(log, "Target filter is in"))
Check("tracking list lines", Has(log, "tracking 2: filterID=16384") ~= nil)
Check("waits while you still have a target", Has(log, "DONE: ") == nil and sets == 0)
units.target, units.softenemy = false, true
Advance(20)
log = CinematicDB.minimapTargetTestLog
Check("lost soft target: shot taken again", Has(log, "soft target changed or was lost during the shot") ~= nil)
Check("lost soft target: waits for it", Has(log, "DONE: ") == nil, Has(log, "DONE: "))
units.softenemy = true
Advance(20)
log = CinematicDB.minimapTargetTestLog
local done = Has(log, "DONE: ")
Check("finished DONE, 10 pass 0 fail", done and done:find("10 pass, 0 fail", 1, true) ~= nil, done)
Check("reveal: CineMode turned on by the step (run q95c4: the kit had it off)",
	Has(log, "CineMode turned ON by the test") ~= nil)
Check("reveal OFF: the names that brought it up logged", Has(log, "rule OFF.-heard: Skeletal Warder %(other%)") ~= nil,
	Has(log, "rule OFF sweep"))
Check("reveal OFF: the minimap came up (the cause)",
	Has(log, "PASS reveal: rule OFF %(as before the fix%): the minimap came up for your target %(alpha at most 1.00,") ~= nil,
	Has(log, "rule OFF %(as"))
Check("reveal OFF: the mark heard as other", Has(log, "rule OFF: the mark heard as other") ~= nil)
Check("reveal ON: two sweeps, heard as target", Has(log, "rule ON sweep 2 %(.-%) heard: Skeletal Warder %(target%)") ~= nil
	and Has(log, "PASS reveal: rule ON: the mark heard as your target.s") ~= nil, Has(log, "rule ON sweep"))
Check("reveal ON: waited for the minimap to fade after OFF", Has(log, "didn't fade in 10 s") == nil)
Check("reveal ON: stayed faded", Has(log, "PASS reveal: rule ON: the minimap stayed faded %(alpha at most 0.00%)") ~= nil,
	Has(log, "rule ON: the minimap stayed"))
Check("reveal: the soft target watched", Has(log, "rule ON: softenemy Skeletal Warder held") ~= nil, Has(log, "rule ON: soft"))
Check("reveal: the rule back on after", ns.devTargetKindOff == nil)
Check("reveal: the OFF dot let go between the watches (run q8376)", Has(log, "the OFF watch's found dot let go") ~= nil)
Check("reveal ON: heard as your target's, a verdict", Has(log, "PASS reveal: rule ON: the mark heard as your target's") ~= nil)
Check("reveal: Find Herbs turned on for the step", Has(log, "gathering tracking turned on: Find Herbs %(index 4%): ok=true") ~= nil
	and Has(log, "PASS reveal: ore, herb or treasure tracking on") ~= nil,
	Has(log, "gathering tracking turned"))
Check("reveal: Find Herbs off again after", list[4].active == false and Has(log, "gathering tracking 4 off again: ok=true") ~= nil)
Check("reveal: tracking and waits logged", Has(log, "rule OFF: gathering tracking on true") ~= nil
	and Has(log, "rule OFF 0.1 s: the sweep waits for: nothing") ~= nil, Has(log, "waits for"))
Check("reveal: the reveal logged as it came", Has(log, "rule OFF .- s: the minimap brought up by Skeletal Warder") ~= nil,
	Has(log, "brought up by"))
Check("reveal OFF: credited to the target", Has(log, "came up for your target %(alpha at most 1.00, by Skeletal Warder%)") ~= nil)
Check("reveal: faded before each watch", Has(log, "PASS reveal: the minimap faded before each watch") ~= nil)
Check("reveal: other reveals off for the step, put back", Has(log, "minimapRevealTurnIns") ~= nil
	and CinematicDB.minimapTargetTestUndo == nil and ns.db.minimapRevealTurnIns == true, ns.db.minimapRevealTurnIns)
Check("A, B, C lines", Has(log, "A: nothing done, soft target kept%? true") ~= nil
	and Has(log, "B: SetTracking to the same value, soft target kept%? true") ~= nil
	and Has(log, "C: a shot, no tracking call, soft target kept%? true") ~= nil, Has(log, "C: "))
Check("softenemy changes logged", Has(log, "softenemy changed: Creature%-softenemy %-> nil") ~= nil)
Check("five shots (flicker and loss retaken)", shots == 5, shots)
Check("flicker during shot C: retaken", Has(log, "Target filter as is %(C%) %(try 2%)") ~= nil)
Check("OFF shot try 2", Has(log, "Target filter OFF %(try 2%)") ~= nil)
Check("turned off for the OFF shot", Has(log, "SetTracking%(2, false%): ok=true") ~= nil)
Check("Target filter on again", list[2].active == true)
Check("undo cleared", CinematicDB.minimapTargetTestUndo == nil)
Check("CineMode back on", cine == true)

-- A plain run leaves the proven read step out.
loseAt = -1
ns.HandleSlash("debug minimaptarget")
Advance(25)
Check("plain run: every step proven (qad0d), nothing runs", Has(CinematicDB.minimapTargetTestLog, "PASS read:") == nil
	and Has(CinematicDB.minimapTargetTestLog, "PASS soft:") == nil and Has(CinematicDB.minimapTargetTestLog, "PASS reveal:") == nil
	and Has(CinematicDB.minimapTargetTestLog, "DONE: 0 pass, 0 fail") ~= nil, Has(CinematicDB.minimapTargetTestLog, "DONE: "))

-- Not the cause: the mark doesn't bring it up even with the rule off.
sweep.reveals = false
ns.HandleSlash("debug minimaptarget 3")
Advance(40)
log = CinematicDB.minimapTargetTestLog
Check("not the cause: OFF fails", Has(log, "FAIL reveal: rule OFF %(as before the fix%): the minimap came up") ~= nil,
	Has(log, "rule OFF %(as"))
Check("not the cause: ON passes", Has(log, "PASS reveal: rule ON: the minimap stayed faded") ~= nil)
sweep.reveals = true

-- Something else holds the minimap up (run q0c04: a quest's reveal): not
-- the target's, so OFF fails too, and the faded check names what held it.
sweep.alpha, sweep.by = 1, "The Defias Brotherhood (Gryan Stoutmantle)"
ns.HandleSlash("debug minimaptarget 3")
Advance(60)
log = CinematicDB.minimapTargetTestLog
Check("held up: not faded, named", Has(log, "FAIL reveal: the minimap faded before each watch %(OFF false, ON false; else held up by The Defias") ~= nil,
	Has(log, "faded before each"))
Check("held up: OFF not credited to the target", Has(log, "FAIL reveal: rule OFF %(as before the fix%)") ~= nil, Has(log, "rule OFF %(as"))
Check("held up: ON fails", Has(log, "FAIL reveal: rule ON: the minimap stayed faded %(alpha at most 1.00%)") ~= nil)
Check("held up: no sweep counted", Has(log, "FAIL reveal: rule ON: a sweep finished %(0%)") ~= nil)
sweep.alpha, sweep.by = nil, nil

-- A hard target and no soft one (run q95c4: stuck waiting for a soft one).
units.target, units.softenemy = true, false
ns.HandleSlash("debug minimaptarget 3")
Advance(40)
log = CinematicDB.minimapTargetTestLog
Check("hard target: not stuck, watched", Has(log, "rule ON: target Skeletal Warder held") ~= nil, Has(log, "rule ON: "))
Check("hard target: passes", Has(log, "DONE: 6 pass, 0 fail") ~= nil, Has(log, "DONE: "))
units.target, units.softenemy = false, true

-- No sweep runs (run qaa6b: "you're turning the camera"): each watch waits
-- its 15 s and logs mouselook's share and the reason; no finished sweep fails.
sweep.why = "you're turning the camera"
IsMouselooking = function() return true end
ns.HandleSlash("debug minimaptarget 3")
Advance(60)
log = CinematicDB.minimapTargetTestLog
Check("no sweep: fails a sweep finished", Has(log, "FAIL reveal: rule ON: a sweep finished %(0%)") ~= nil, Has(log, "a sweep finished"))
Check("no sweep: mouselook counted, 15 s watched",
	Has(log, "0 sweep%(s%) started, 0 finished; mouselook 150 of 150 ticks") ~= nil, Has(log, "rule ON: "))
Check("no sweep: the reason logged", Has(log, "couldn't sweep: you're turning the camera") ~= nil)
Check("no sweep: the wait reason logged with its time", Has(log, "rule OFF 0.1 s: the sweep waits for: you're turning the camera") ~= nil,
	Has(log, "waits for"))
IsMouselooking = function() return false end
sweep.why = nil

-- The soft target lost in every watch: watched again, then a fail.
local flip = C_Timer.NewTicker(0.5, function() units.softenemy = not units.softenemy end)
ns.HandleSlash("debug minimaptarget 3")
Advance(60)
flip:Cancel()
units.softenemy = true
Advance(40)
log = CinematicDB.minimapTargetTestLog
Check("lost every watch: watched again", Has(log, "lost during the watch: watched again") ~= nil)
Check("lost every watch: ends", Has(log, "DONE: ") ~= nil or Has(log, "STOPPED") ~= nil, Has(log, "DONE: "))

-- No gathering tracking to turn on: Forever's sweep never runs, so skipped.
local herbs = table.remove(list, 4)
ns.HandleSlash("debug minimaptarget 3")
Advance(5)
log = CinematicDB.minimapTargetTestLog
Check("no gathering tracking: fails, said why", Has(log, "FAIL reveal: this character has Find Herbs, Find Minerals or Find Treasure") ~= nil,
	Has(log, "FAIL"))
local character = ns.TestKit.Has("minimaptarget").character
local charOk, charWords = character()
Check("no gathering tracking: the queue's character check says no, and what", charOk == false
	and charWords == "a character with Find Herbs or Find Minerals (Herbalism or Mining)", charWords)
Check("no gathering tracking: the queue holds it", select(2, ns.TestQueue.Place({ test = "minimaptarget" })) == false
	and ns.TestQueue.Place({ test = "minimaptarget" }) == charWords)
list[4] = herbs
Check("with Find Herbs: the character check passes, the queue runs it", character() == true
	and select(2, ns.TestQueue.Place({ test = "minimaptarget" })) == true)

-- Stopped during the OFF watch: the rule back on.
ns.HandleSlash("debug minimaptarget 3")
for _ = 1, 100 do
	if ns.devTargetKindOff then break end
	Advance(0.1)
end
Check("mid OFF watch: the rule off", ns.devTargetKindOff == true)
ns.HandleSlash("debug minimaptarget")
Check("stopped: the rule back on", ns.devTargetKindOff == nil)

-- Stopped while the filter is off: put back.
ns.HandleSlash("debug minimaptarget 2")
local function Off() return list[2].active == false end
for _ = 1, 100 do
	if Off() then break end
	Advance(0.1)
end
Check("mid-run: filter off", Off())
ns.HandleSlash("debug minimaptarget")
Check("stopped: filter put back on", list[2].active == true)
Check("stopped: put back line", Has(CinematicDB.minimapTargetTestLog, "Target filter put back to true") ~= nil)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
-- luacheck: pop
