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
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end

local list = {
	{ filterID = 1, name = "Auctioneer", active = false },
	{ filterID = 16384, active = true },
	{ filterID = 32768, active = true },
}
local sets = 0
C_Minimap = C_Minimap or {}
C_Minimap.GetNumTrackingTypes = function() return #list end
C_Minimap.GetTrackingFilter = function(i) return list[i] and { filterID = list[i].filterID } end
C_Minimap.GetTrackingInfo = function(i) return list[i] and { name = list[i].name, active = list[i].active } end
C_Minimap.SetTracking = function(i, on) sets = sets + 1 list[i].active = on and true or false end
C_Minimap.IsFilteredOut = function() return false end
C_Minimap.GetDefaultTrackingValue = function() return true end
local units = { softenemy = false, target = true }
UnitExists = function(unit) return units[unit] == true end
UnitGUID = function(unit) return units[unit] and ("Creature-" .. unit) or nil end
UnitName = function(unit) return units[unit] and "Skeletal Warder" or nil end
UnitIsUnit = function(a, b) return units[a] == true and units[b] == true end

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
Check("finished DONE, 4 pass 0 fail", done and done:find("4 pass, 0 fail", 1, true) ~= nil, done)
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
Check("plain run: step 1 proven, left out", Has(CinematicDB.minimapTargetTestLog, "PASS read:") == nil
	and Has(CinematicDB.minimapTargetTestLog, "DONE: ") ~= nil, Has(CinematicDB.minimapTargetTestLog, "DONE: "))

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
