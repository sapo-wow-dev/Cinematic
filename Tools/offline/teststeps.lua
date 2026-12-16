-- The test steps library (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/teststeps.lua < /dev/null
-- Dev/TestSteps.lua alone, on a pretend run (r) and pretend time: Steps.Cine on,
-- off and never-comes; Steps.Need already met, met after a wait, given up, and
-- with the live line and the 10 s log; the crowd need on a plate whose
-- namePlateUnitToken is nil (Forever's, q0863: the case that stalled btpsupport
-- twice); WatchParts passing, catching a wrong alpha and a part never seen;
-- FriendRows. PASS or FAIL per check; exit 1 on a FAIL.
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local now = 0
local timers, tickers = {}, {}
GetTime = function() return now end
C_Timer = {
	After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end,
	NewTicker = function(every, fn)
		local t = { every = every, next = now + every, fn = fn }
		function t:Cancel() self.off = true end
		tickers[#tickers + 1] = t
		return t
	end,
}
local function Advance(seconds)
	local stop = now + seconds
	while now < stop - 1e-9 do
		now = now + 0.05
		for i = #timers, 1, -1 do
			if timers[i] and timers[i].at <= now then local t = table.remove(timers, i) t.fn() end
		end
		for _, t in ipairs(tickers) do
			if not t.off and t.next <= now then t.next = now + t.every t.fn() end
		end
	end
end

local running
local ns = { db = {}, Flag = function(v) return v end, Reachable = function() return true end }
ns.TestKit = { Running = function() return running end }
local cine, follows = false, true
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function()
	cine = not cine
	if follows then ns.lastCinematic = cine end
end
local plates, fight, target = {}, false, false
C_NamePlate = { GetNamePlates = function() return plates end }
UnitIsPlayer = function() return true end
UnitExists = function() return target end
UnitCanAttack = function() return true end
InCombatLockdown = function() return fight end
assert(loadfile("Dev/TestSteps.lua"))("Cinematic", ns)
local Steps = ns.TestSteps

-- A pretend run: Sleep and WaitFor yield to the driver, which moves time.
local function NewRun()
	local r = { logs = {}, subs = {}, verdicts = {}, kept = {}, sets = {}, press = nil }
	function r:Log(t) self.logs[#self.logs + 1] = t end
	function r:Sub(t) self.subs[#self.subs + 1] = t end
	function r:Keep(k, v) self.kept[k] = v end
	function r:Set(k, v) self.sets[k] = v ns.db[k] = v end
	function r:Fail(t) self.failed = t self.verdicts[#self.verdicts + 1] = { false, t } return false end
	function r:Verdict(ok, t) self.verdicts[#self.verdicts + 1] = { ok, t } return ok end
	function r:Sleep(s) local till = now + s while now < till - 1e-9 do coroutine.yield() end end
	function r:WaitFor(text, opts)
		self.asked, self.opts = text, opts
		while true do
			if self.press then return "button", self.press end
			if opts.check then local ok, v = pcall(opts.check) if ok and v then return v end end
			coroutine.yield()
		end
	end
	return r
end
-- fn(r) runs as the step; `at` = { seconds, fn } things the world does meanwhile.
local function Drive(r, fn, world, limit)
	running = r
	local result
	local co = coroutine.create(function() result = { fn(r) } end)
	local start = now
	local fired = {}
	while coroutine.status(co) ~= "dead" and now - start < (limit or 120) do
		for i, w in ipairs(world or {}) do
			if not fired[i] and now - start >= w[1] then fired[i] = true w[2]() end
		end
		local ok, err = coroutine.resume(co)
		assert(ok, err)
		Advance(0.05)
	end
	running = nil
	return coroutine.status(co) == "dead", result
end

-- Cine --------------------------------------------------------------------------
do
	local r = NewRun()
	local done, res = Drive(r, function(run) return Steps.Cine(run, true, { keep = "cineWas" }) end)
	Check("Cine on: done, true, CineMode on", done and res[1] == true and cine == true)
	Check("Cine on: the kit may not turn it back off (cineAllowed)", r.cineAllowed == true)
	Check("Cine on: what it was kept", r.kept.cineWas == false)
	local r2 = NewRun()
	done, res = Drive(r2, function(run) return Steps.Cine(run, false) end)
	Check("Cine off: true, CineMode off, cineAllowed cleared", done and res[1] == true and cine == false and r2.cineAllowed == nil)
	follows = false
	local r3 = NewRun()
	done, res = Drive(r3, function(run) return Steps.Cine(run, true, { timeout = 5 }) end)
	Check("Cine that never comes: false and a FAIL saying so", done and res[1] == false and r3.failed and r3.failed:find("never came on"), r3.failed)
	follows = true
	cine, ns.lastCinematic = false, false
end

-- Needs: already met -----------------------------------------------------------
do
	local r = NewRun()
	local done, res = Drive(r, function(run) return Steps.Need(run, "outOfFight") end)
	Check("Need already met: true, no prompt", done and res[1] == true and r.asked == nil, r.logs[1])
	Check("Need already met: says so in the log", r.logs[1] and r.logs[1]:find("already"), r.logs[1])
end
-- ... met after a wait, with the live line and the 10 s log
do
	fight = true
	local r = NewRun()
	local done, res = Drive(r, function(run) return Steps.Need(run, "outOfFight", { ask = "Leave the fight first." }) end,
		{ { 25, function() fight = false end } })
	Check("Need met after a wait: true", done and res[1] == true)
	Check("Need asks with the words given", r.asked == "Leave the fight first.")
	Check("Need always offers Can't do it", r.opts.buttons[1] == "Can't do it")
	Check("Need shows its live line under the box", #r.subs >= 20 and r.subs[1]:find("in a fight"), r.subs[1])
	local still = 0
	for _, l in ipairs(r.logs) do if l:find("still waiting") then still = still + 1 end end
	Check("Need logs what it sees every 10 s (25 s: 2)", still == 2, still)
	Check("Need logs when it was met", r.logs[#r.logs]:find("met after 2"), r.logs[#r.logs])
	-- ... and its tickers are gone
	local live = 0
	for _, t in ipairs(tickers) do if not t.off then live = live + 1 end end
	Check("Need leaves no ticker running", live == 0, live)
end
-- ... given up
do
	fight = true
	local r = NewRun()
	local done, res = Drive(r, function(run) return Steps.Need(run, "outOfFight") end,
		{ { 3, function() r.press = "Can't do it" end } })
	Check("Need given up: false", done and res[1] == false)
	Check("Need given up: says so", r.logs[#r.logs]:find("you couldn't"), r.logs[#r.logs])
	fight = false
end
-- ... a stopped run's ticker ends
do
	fight = true
	local r = NewRun()
	Drive(r, function(run) return Steps.Need(run, "outOfFight") end, { { 3, function() r.stopped = true running = nil end } }, 6)
	Advance(3)
	local live = 0
	for _, t in ipairs(tickers) do if not t.off then live = live + 1 end end
	Check("Need: a stopped run's ticker cancels itself", live == 0, live)
	fight = false
end
-- ... the world's own needs
do
	fight = false
	local r = NewRun()
	local _, res = Drive(r, function(run) return Steps.Need(run, "fight") end, { { 2, function() fight = true end } })
	Check("Need fight: met when a fight starts", res and res[1] == true)
	fight = false
	local r2 = NewRun()
	_, res = Drive(r2, function(run) return Steps.Need(run, "enemyTarget") end, { { 2, function() target = true end } })
	Check("Need enemyTarget: met when an enemy is targeted", res and res[1] == true)
	target = false
end

-- instance: a dungeon, a battleground, either
do
	local inside, kind = false, nil
	IsInInstance = function() return inside, kind end
	local yes, line = Steps.Read("instance", { kind = "dungeon" })
	Check("instance: not in one is no, and says so", yes == false and line:find("not in an instance"), line)
	inside, kind = true, "pvp"
	yes = Steps.Read("instance", { kind = "dungeon" })
	Check("instance dungeon: a battleground is no", yes == false)
	yes = Steps.Read("instance", { kind = "bg" })
	Check("instance bg: a battleground is yes", yes == true)
	yes = Steps.Read("instance")
	Check("instance any: a battleground is yes", yes == true)
	kind = "party"
	yes, line = Steps.Read("instance", { kind = "dungeon" })
	Check("instance dungeon: a party instance is yes, the line names it", yes == true and line:find("inside a party"), line)
	yes = Steps.Read("instance", { kind = "bg" })
	Check("instance bg: a party instance is no", yes == false)
	local r = NewRun()
	inside = false
	local _, res = Drive(r, function(run) return Steps.Need(run, "instance", { kind = "dungeon" }) end,
		{ { 2, function() inside, kind = true, "raid" end } })
	Check("instance Need: met when you walk into a dungeon", res and res[1] == true)
end

-- crowd: the plate with no namePlateUnitToken (Forever's) ------------------------
local function Plate(unitOnFrame, token, nameUp)
	local plate = { UnitFrame = { unit = unitOnFrame }, namePlateUnitToken = token, up = nameUp }
	return plate
end
do
	local part = function(plate) return plate.up end
	plates = { Plate("nameplate1", nil, false), Plate("nameplate2", nil, false) }
	local r = NewRun()
	local _, res = Drive(r, function(run) return Steps.Need(run, "crowd", { part = part, partName = "its target name" }) end,
		{ { 4, function() plates[2].up = true end } })
	Check("crowd: found on a plate whose namePlateUnitToken is nil (unit from its frame)", res and res[1] == true)
	local waited
	for _, l in ipairs(r.logs) do if l:find("not yet") then waited = l end end
	Check("crowd: its line counts plates, players, parts", waited and waited:find("2 plates, 2 reachable, 2 players, 0 with its target name up"), waited)
	-- a plate with neither token nor frame unit is not counted, and says so
	plates = { { UnitFrame = {}, up = true } }
	local r2 = NewRun()
	_, res = Drive(r2, function(run) return Steps.Need(run, "crowd", { part = part }) end, { { 2, function() r2.press = "Can't do it" end } })
	Check("crowd: a plate with no unit at all is 0 reachable, given up cleanly", res and res[1] == false and r2.logs[1]:find("0 reachable"), r2.logs[1])
	plates = {}
end

do
	plates = { Plate("nameplate1", nil, true) }
	local yes, line, info = Steps.Read("crowd", { part = function(plate) return plate.up end })
	Check("Read: crowd seen without waiting, with its line and numbers", yes == true and info.players == 1 and line:find("1 plates"), line)
	plates = {}
end

-- WatchParts --------------------------------------------------------------------
do
	local function Part(alpha, shown) return { GetAlpha = function() return alpha end, IsShown = function() return shown end } end
	local function Spec(share) return { parts = function(plate, fn) if plate.part then fn("target name", plate.part) end end,
		share = function() return share end } end
	plates = { { UnitFrame = { unit = "nameplate1" }, part = Part(0, true) } }
	local r = NewRun()
	Drive(r, function(run) return Steps.WatchParts(run, Spec(0), "hidden", 1, "hidden", "target name", true) end)
	Check("WatchParts: a part at its hidden bar's strength passes", r.verdicts[1] and r.verdicts[1][1] == true, r.verdicts[1] and r.verdicts[1][2])
	plates[1].part = Part(1, true)
	local r2 = NewRun()
	Drive(r2, function(run) return Steps.WatchParts(run, Spec(0), "hidden", 1, "hidden", "target name", true) end)
	Check("WatchParts: a part up over a hidden bar FAILS and names it", r2.verdicts[1] and r2.verdicts[1][1] == false
		and r2.verdicts[1][2]:find("wrong, worst target name at 1.00, its bar at 0.00"), r2.verdicts[1] and r2.verdicts[1][2])
	plates[1].part = nil
	local r3 = NewRun()
	Drive(r3, function(run) return Steps.WatchParts(run, Spec(0), "hidden", 1, "hidden", "target name", true) end)
	Check("WatchParts: the needed part never seen FAILS (nothing proven)", r3.failed and r3.failed:find("nothing proven"), r3.failed)
	plates[1].part = Part(0.5, true)
	local r4 = NewRun()
	Drive(r4, function(run) return Steps.WatchParts(run, Spec(1), "shown", 1, "shown", nil, true) end)
	Check("WatchParts: a part at half over a full bar FAILS", r4.verdicts[1] and r4.verdicts[1][1] == false)
	plates = {}
end

-- FriendRows ---------------------------------------------------------------------
do
	ns.db = { plateAlwaysFriends = true, nameAlwaysFriends = false, nameKeepFriends = true }
	local r = NewRun()
	Drive(r, function(run) Steps.FriendRows(run, false, true) end)
	Check("FriendRows: everything off, then only the name on", r.sets.plateAlwaysFriends == false and r.sets.nameKeepFriends == false
		and r.sets.nameAlwaysFriends == true)
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)
