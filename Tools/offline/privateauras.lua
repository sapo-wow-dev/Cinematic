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

-- Run qa16d read "group 0" in every step: steps 8 to 11 now wait for a group before a fight pass.
StopRun()
Advance(2)
local members = 0
GetNumGroupMembers = function() return members end
InCombatLockdown = function() return false end
ns.HandleSlash("debug privateauras 8")
Advance(8)
Check("run 4: alone, step 8 asks to join a party and does not ask for a fight",
	Has(CinematicDB.privateAurasTestLog, "Join a party first") ~= nil and Has(CinematicDB.privateAurasTestLog, "Hit any mob") == nil,
	Has(CinematicDB.privateAurasTestLog, "asked"))
members = 4
Advance(5)
Check("run 4: once in a group, it asks for the fight", Has(CinematicDB.privateAurasTestLog, "Hit any mob") ~= nil, Has(CinematicDB.privateAurasTestLog, "asked"))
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
CinematicDB.privateAurasTestData = { fighton = { total = 3, kinds = "line 408 x3", delta = 3, held = 0 }, fightoff = { total = 0, kinds = "none", delta = 0, held = 4 } }
StopRun()
Advance(2)
ns.HandleSlash("debug privateauras 11")
Advance(8)
Check("answer: errors on, none held off -> our switching is in it", Has(CinematicDB.privateAurasTestLog, "our raid aura CVar switching is in it") ~= nil, table.concat(CinematicDB.privateAurasTestLog or {}, " | "):sub(-700))
Check("the hold is cleared after the last step", CinematicDB.privateAurasHold == nil)

if fails > 0 then error(fails .. " check(s) failed") end
print("ALL PASS")
-- luacheck: pop
