-- /cine debug privateauras (Dev/PrivateAurasTest.lua) offline, Forever stand-in, pretend time
-- (Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/privateauras.lua < /dev/null
-- The watch step counts only the Blizzard_PrivateAurasUI errors of the session (by line), the last step
-- reads the three counts and says which state still has them (as is / every other addon off / parts
-- left out), steps asked one by one the way a Reload resumes them, the parts set false and back.
-- PASS or FAIL per check.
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
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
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
Screenshot = function() end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
IsInInstance = function() return true, "party" end
GetNumGroupMembers = function() return 4 end
local entries = {}
ns.DevErrorEntries = function() return entries end
local function Err(line, count)
	entries[#entries + 1] = { kind = "error", count = count,
		message = (".../Blizzard_PrivateAurasUI/Blizzard_PrivateAurasUI.lua:%d: attempt to index field 'x' (a nil value)"):format(line) }
end
Err(617, 1)
Err(408, 3)
entries[#entries + 1] = { kind = "error", count = 5, message = "Interface/AddOns/Other/Other.lua:1: not ours" }

local function StopRun() local run = ns.TestKit.Running() if run then ns.TestKit.Finish(run, false) end end
Check("0: the test is listed", ns.TestKit.Has("privateauras") ~= nil)

-- Run qcf91: begun in a fight, the box had no Reload button (a secure button can't be made in a fight) and
-- the user's typed /reload cut the run off. A Reload step now waits for the fight to end, then asks.
local fight = true
InCombatLockdown = function() return fight end
ns.HandleSlash("debug privateauras 1")
Advance(5)
local log0 = CinematicDB.privateAurasTestLog
Check("in a fight: it asks to leave the fight, and has not asked to click Reload", Has(log0, "need outOfFight: not yet") ~= nil
	and Has(log0, "asked: Click Reload") == nil, Has(log0, "need outOfFight"))
fight = false
Advance(5)
log0 = CinematicDB.privateAurasTestLog
Check("out of the fight: it asks to click Reload", Has(log0, "asked: Click Reload") ~= nil, Has(log0, "asked"))
StopRun()
Advance(2)
ns.HandleSlash("debug privateauras 2")
Advance(40)
local log = CinematicDB.privateAurasTestLog
local d = CinematicDB.privateAurasTestData and CinematicDB.privateAurasTestData.asis
Check("watch counts only its file's errors: 4 (617 x1, 408 x3), not the other addon's", d and d.total == 4 and d.kinds == "line 408 x3, line 617 x1",
	d and (tostring(d.total) .. " / " .. tostring(d.kinds)))
Check("the line says so in the log", Has(log, "asis: Blizzard_PrivateAurasUI errors this session: 4") ~= nil, Has(log, "asis"))

CinematicDB.privateAurasTestData = { asis = { total = 4, kinds = "x" }, alone = { total = 0, kinds = "none" }, partsoff = { total = 0, kinds = "none" } }
ns.db.loadVisions, ns.db.loadStyle = true, true
ns.HandleSlash("debug privateauras 7")
Advance(5)
log = CinematicDB.privateAurasTestLog
Check("answer: gone with every other addon off -> another addon's", Has(log, "gone with every other addon off") ~= nil)
Check("the parts are set true again in the last step", ns.db.loadVisions == true and ns.db.loadCameras == true)

-- Run q924f was skipped: steps 8 to 11 asked for a group and the user plays alone in a dungeon. Now no group is
-- asked; each pass logs how often the raid aura sets took hold, and an old run's numbers never reach the answer.
StopRun()
Advance(2)
GetNumGroupMembers = function() return 0 end
InCombatLockdown = function() return false end
IsInGroup = function() return false end
ns.HandleSlash("debug privateauras 8")
Advance(8)
Check("run 5: alone, step 8 goes straight to asking for the fight, no party asked",
	Has(CinematicDB.privateAurasTestLog, "Hit any mob") ~= nil and Has(CinematicDB.privateAurasTestLog, "Join a party") == nil,
	Has(CinematicDB.privateAurasTestLog, "asked"))
StopRun()
Advance(2)
CinematicDB.privateAurasTestData = { fighton = { total = 9, kinds = "old", delta = 9 } }
ns.HandleSlash("debug privateauras 8")
Advance(3)
Check("run 5: a new run clears the earlier run's fight numbers", CinematicDB.privateAurasTestData.fighton == nil
	or CinematicDB.privateAurasTestData.fighton.total ~= 9, tostring(CinematicDB.privateAurasTestData.fighton and CinematicDB.privateAurasTestData.fighton.total))
StopRun()
Advance(2)

-- Run 4: the raid aura CVar switching held off while privateAurasHold is set, passed through otherwise.
local set = ns.CVarSet("Raid raidbuffs off", "test", { values = { raidFramesDisplayBuffs = "0" }, playerWins = true })
local other = ns.CVarSet("Some other set", "test", { values = { raidFramesDisplayDebuffs = "0" } })
CinematicDB.privateAurasHold = true
ns.privateAurasHeld = 0
ns.ApplyCVarSet(set, true)
Check("held: the raid aura set is not applied and is counted", not set.active and ns.privateAurasHeld == 1, tostring(set.active) .. " / " .. tostring(ns.privateAurasHeld))
local okOther = pcall(ns.ApplyCVarSet, other, true)
Check("held: a set that is not a raid aura one still goes through", okOther and other.active == true and ns.privateAurasHeld == 1, tostring(other.active))
CinematicDB.privateAurasHold = nil
local okRaid = pcall(ns.ApplyCVarSet, set, true)
Check("not held: the raid aura set is applied", okRaid and set.active == true, tostring(set.active))
CinematicDB.privateAurasTestData = { fighton = { total = 3, kinds = "line 408 x3", delta = 3, held = 0, takes = 2 }, fightoff = { total = 0, kinds = "none", delta = 0, held = 4 } }
StopRun()
Advance(2)
ns.HandleSlash("debug privateauras 11")
Advance(8)
Check("answer: errors on, none held off -> our switching is in it", Has(CinematicDB.privateAurasTestLog, "our raid aura CVar switching is in it") ~= nil, table.concat(CinematicDB.privateAurasTestLog or {}, " | "):sub(-700))
StopRun()
Advance(2)
CinematicDB.privateAurasTestData = { fighton = { total = 2, kinds = "line 617 x2", delta = 2, held = 0, takes = 0 }, fightoff = { total = 1, kinds = "x", delta = 1, held = 3, takes = 0 } }
ns.HandleSlash("debug privateauras 11")
Advance(8)
Check("answer: errors while the switching never took hold (alone) -> not our switching",
	Has(CinematicDB.privateAurasTestLog, "never took hold in that pass") ~= nil)
Check("the hold is cleared after the last step", CinematicDB.privateAurasHold == nil)

-- Run 7 (lab1 to lab8): the state the session is left in. Typed /reload errors every time in a party, the kit's
-- Reload button (the same macro /reload) never did: each arm leaves a session in one state and the next login is
-- measured; the last step reads the seven arms.
local function LabData(counts)
	local lab = {}
	local names = { "ON", "OFF", "ON hold", "ON no Visions/Cameras", "ON no Style/Atmosphere/QoL", "OFF again", "ON again" }
	for i, c in ipairs(counts) do lab[i] = { name = names[i], leave = "x", total = c, kinds = c > 0 and "line 408 x" .. c or "none" } end
	return { lab = lab }
end
local function LabRun(step, data)
	StopRun()
	Advance(2)
	CinematicDB.privateAurasTestData = data
	ns.HandleSlash("debug privateauras " .. step)
	Advance(30)
	return CinematicDB.privateAurasTestLog
end
GetNumGroupMembers = function() return 4 end
InCombatLockdown = function() return false end
IsInGroup = function() return true end
CinematicDB.privateAurasHold = nil
local labLog = LabRun("lab8", LabData({ 2, 0, 0, 0, 0, 0, 2 }))
Check("lab8: ON errors, OFF clean, hold clean -> Frames.lua's switching", Has(labLog, "hold clean: Frames.lua's raid aura switching") ~= nil,
	table.concat(labLog or {}, " | "):sub(-500))
labLog = LabRun("lab8", LabData({ 2, 0, 2, 0, 2, 0, 2 }))
Check("lab8: hold errors, gone without Visions and Cameras -> those two", Has(labLog, "one of those two parts") ~= nil)
labLog = LabRun("lab8", LabData({ 2, 0, 2, 2, 0, 0, 2 }))
Check("lab8: hold errors, gone without Style/Atmosphere/QoL -> those three", Has(labLog, "one of those three parts") ~= nil)
labLog = LabRun("lab8", LabData({ 2, 0, 2, 2, 2, 0, 2 }))
Check("lab8: both part groups error -> CineMode's own state", Has(labLog, "CineMode's own state") ~= nil)
labLog = LabRun("lab8", LabData({ 2, 2, 2, 2, 2, 2, 2 }))
Check("lab8: OFF errors too -> not the state left", Has(labLog, "OFF errors too") ~= nil)
local savedEntries = {}
for i, e in ipairs(entries) do savedEntries[i] = e end
for i = #entries, 1, -1 do entries[i] = nil end
labLog = LabRun("lab8", LabData({ 0, 0, 0, 0, 0, 0, 0 }))
for i, e in ipairs(savedEntries) do entries[i] = e end
Check("lab8: nothing errors -> not reproduced, a typed reload with CinematicDev off next", Has(labLog, "no arm errored") ~= nil)
labLog = LabRun("lab8", { lab = { [7] = { name = "ON again", leave = "x", total = 1, kinds = "k" } } })
Check("lab8: an arm missing -> no reading, no guess", Has(labLog, "an arm didn't run, no reading") ~= nil)
-- A step after a reload measures the arm before it (and aborts, not guesses, with none).
labLog = LabRun("lab2", {})
Check("lab2 with no arm 1 numbers: aborts, says why", Has(labLog, "earlier arm's numbers are missing") ~= nil,
	table.concat(labLog or {}, " | "):sub(-300))
entries[#entries + 1] = { kind = "error", count = 2, message = ".../Blizzard_PrivateAurasUI/Blizzard_PrivateAurasUI.lua:408: attempt to index field 'debuffs' (a nil value)" }
labLog = LabRun("lab2", { lab = { { name = "ON", leave = "cine true" } } })
Check("lab2: measures arm 1 from this login and logs ARM 1 with what it left with", Has(labLog, "ARM 1 ON: left with %[cine true%]; this login: %d+ error") ~= nil,
	table.concat(labLog or {}, " | "):sub(-500))
Check("lab2: the arm's numbers are kept for the answer", CinematicDB.privateAurasTestData.lab[1].total ~= nil)
-- Run 8 (cv1 to cv5): the raid aura setting at the Reload.
local function CvData(counts)
	local cv = {}
	local names = { "ON as it comes", "ON, sets let go before the Reload", "OFF, sets forced on", "ON as it comes again" }
	for i, c in ipairs(counts) do cv[i] = { name = names[i], leave = "x", total = c, kinds = c > 0 and "line 408 x" .. c or "none" } end
	return { cv = cv }
end
local savedAll = {}
for i, e in ipairs(entries) do savedAll[i] = e end
for i = #entries, 1, -1 do entries[i] = nil end
Check("cv5: the setting at the Reload is it, CineMode or not", Has(LabRun("cv5", CvData({ 5, 0, 5, 5 })), "left at 0 at the Reload is it, CineMode or not") ~= nil)
Check("cv5: clean when let go, clean when forced with CineMode off -> needs CineMode's state too",
	Has(LabRun("cv5", CvData({ 5, 0, 0, 5 })), "needs CineMode's state with it") ~= nil)
Check("cv5: let go and still errors -> not the setting", Has(LabRun("cv5", CvData({ 5, 5, 0, 5 })), "not the setting left at 0") ~= nil)
Check("cv5: ON as it comes never errors -> not reproduced", Has(LabRun("cv5", CvData({ 0, 0, 0, 0 })), "not reproduced in this run") ~= nil)
Check("cv5: an arm missing -> no reading", Has(LabRun("cv5", { cv = { [4] = { name = "x", leave = "x", total = 0, kinds = "none" } } }), "an arm didn't run") ~= nil)
for i, e in ipairs(savedAll) do entries[i] = e end
LabRun("cv2", { cv = { { name = "ON as it comes", leave = "cine true" } } })
Check("cv2: measures arm 1 into its own slot, not the lab one", CinematicDB.privateAurasTestData.cv[1].total ~= nil and CinematicDB.privateAurasTestData.lab == nil)
StopRun()
Advance(2)
CinematicDB.privateAurasHold = nil

if fails > 0 then error(fails .. " check(s) failed") end
print("ALL PASS")
-- luacheck: pop
