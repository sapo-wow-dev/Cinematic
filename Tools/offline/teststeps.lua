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

-- InputScript: waits for you to stand still, then a long script that ignores Walk ----
do
	local oldMoving, oldStep, oldPlay = ns.playerMoving, ns.NewCameraScriptStep, ns.PlayCameraScript
	local played
	ns.playerMoving = true
	ns.NewCameraScriptStep = function(kind) return { kind = kind } end
	ns.PlayCameraScript = function(script) played = { script = script, at = now } return true end
	local r = NewRun()
	local started = now
	local done, res = Drive(r, function(run) return ns.TestSteps.InputScript(run, "Pretend") end,
		{ { 1, function() ns.playerMoving = false end } })
	Check("InputScript: done and played", done and res[1] == true and played ~= nil)
	Check("InputScript: waited while you were walking", played and played.at - started >= 1)
	Check("InputScript: Walk ignored, so only your input ends it", played and played.script.rules.walk == "ignore")
	Check("InputScript: long enough not to run out first", played and played.script.steps[1].secs >= 120)
	ns.playerMoving, ns.NewCameraScriptStep, ns.PlayCameraScript = oldMoving, oldStep, oldPlay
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

-- Num / Show / Gap: a secret number is a "number" to type(), so only issecretvalue tells ----
do
	-- (Pretend secret: a table the game would hand over as a number; the real
	-- thing errors on arithmetic, which Gap must never reach.)
	local secret = setmetatable({}, { __sub = function() error("attempt to perform arithmetic on a secret number value") end })
	local realType, realSecret = type, issecretvalue
	issecretvalue = function(v) return v == secret end
	type = function(v) if v == secret then return "number" end return realType(v) end
	Check("Num: a plain number comes back", Steps.Num(12.5) == 12.5)
	Check("Num: a secret number is nil, though type() says number", realType(secret) == "table" and type(secret) == "number"
		and Steps.Num(secret) == nil)
	Check("Num: a string and nil are nil", Steps.Num("3") == nil and Steps.Num(nil) == nil)
	Check("Show: plain, nil and secret as words", Steps.Show(2) == "2" and Steps.Show(nil) == "nil" and Steps.Show(secret) == "secret")
	Check("Gap: two plain numbers", Steps.Gap(10, 4) == 6 and Steps.Gap(4, 10) == 6)
	local ok, gap = pcall(Steps.Gap, secret, 5)
	Check("Gap: a secret number gives nil, no arithmetic error", ok and gap == nil, tostring(gap))
	ok, gap = pcall(Steps.Gap, 5, secret)
	Check("Gap: the same the other way round", ok and gap == nil, tostring(gap))
	local items = { { born = 0 }, { born = 1.293 }, { born = secret } }
	local pOk, i, _, _, closest = pcall(Steps.Together, items, 0.3)
	Check("Together: a secret time is skipped, no error", pOk and i == nil and closest and math.abs(closest - 1.293) < 1e-9, tostring(i))
	type, issecretvalue = realType, realSecret
end

-- RhythmOf: the rows of a card keep one step, no hole, a lone row in the middle (2026-12-21) ----
do
	local function Item(name, middle, left, right)
		return { name = name, l = left or 10, r = right or 100, t = middle + 5, b = middle - 5 }
	end
	local box = { l = 0, r = 200, t = 120, b = 0 }
	local even = { Item("a", 100), Item("b", 72), Item("c", 44), Item("d", 16) }
	Check("RhythmOf: rows one step apart are clear", #Steps.RhythmOf("card", box, even) == 0)
	local uneven = { Item("a", 100), Item("b", 68), Item("c", 40), Item("d", 12) }
	local lines = Steps.RhythmOf("card", box, uneven)
	Check("RhythmOf: one bigger step is named", #lines == 1 and lines[1]:find("a -> b", 1, true) ~= nil, lines[1] or "none")
	local hole = { Item("a", 100), Item("b", 40) }
	lines = Steps.RhythmOf("card", { l = 0, r = 200, t = 120, b = 0 }, hole, { maxGap = 44 })
	Check("RhythmOf: a hole between two rows is named", #lines == 1 and lines[1]:find("a hole", 1, true) ~= nil, lines[1] or "none")
	local low = Steps.RhythmOf("card", { l = 0, r = 200, t = 30, b = 0 }, { Item("x", 10) })
	Check("RhythmOf: a lone label low in its card is named", #low == 1 and low[1]:find("off the middle", 1, true) ~= nil, low[1] or "none")
	Check("RhythmOf: a lone label in the middle is clear", #Steps.RhythmOf("card", { l = 0, r = 200, t = 30, b = 0 }, { Item("x", 15) }) == 0)
	local out = Steps.RhythmOf("card", box, { Item("w", 60, 120, 230) })
	Check("RhythmOf: a thing past the card's edge is named", #out >= 1 and out[1]:find("reaches outside", 1, true) ~= nil, out[1] or "none")
	Check("RhythmOf: a text and its control on one row count as one row",
		#Steps.RhythmOf("card", box, { Item("a", 100), Item("a2", 99, 120, 190), Item("b", 72), Item("c", 44), Item("d", 16) }) == 0)
end

-- Together: the user's condition with its numbers (qfb48's pair 1.3 s apart must NOT match) ----
do
	local apart = { { born = 100.0 }, { born = 101.293 } }
	local i, j, gap, closest = Steps.Together(apart, 0.3)
	Check("Together: a pair 1.293 s apart is not 'together' (qfb48)", i == nil and gap == nil and math.abs(closest - 1.293) < 1e-9, closest)
	Check("Together: its line says how near it came", Steps.TogetherLine(i, j, gap, 0.3, closest) == "no pair born under 0.30 s apart (closest 1.293 s)",
		Steps.TogetherLine(i, j, gap, 0.3, closest))
	local near = { { born = 100.0 }, { born = 100.4 }, { born = 100.55 } }
	i, j, gap = Steps.Together(near, 0.3)
	Check("Together: the pair under 0.3 s is found (2 and 3, 0.15 s)", i == 2 and j == 3 and math.abs(gap - 0.15) < 1e-9, tostring(i) .. "," .. tostring(j))
	Check("Together: its line names the pair and the ask", Steps.TogetherLine(i, j, gap, 0.3) == "pair 2 and 3 born 0.150 s apart (asked: under 0.30 s)",
		Steps.TogetherLine(i, j, gap, 0.3))
	local unsorted = { { born = 5.1 }, { born = 9 }, { born = 5.0 } }
	local ui, uj = Steps.Together(unsorted, 0.3)
	Check("Together: any order", ui == 1 and uj == 3)
	i, j, gap, closest = Steps.Together({ { born = 1 } }, 0.3)
	Check("Together: one item is not a pair", i == nil and closest == nil and Steps.TogetherLine(i, j, gap, 0.3, closest):find("none, fewer than 2"))
	local ai, aj = Steps.Together({ { at = 1 }, { at = 1.1 } }, 0.3, "at")
	Check("Together: another time key", ai == 1 and aj == 2)
end

-- Collisions: overlapping, too-near and cut text found from plain rectangles ------------
do
	local function Fake(kind, l, r, t, b, text, parent, kids)
		local o = { kind = kind, text = text, parent = parent, kids = kids or {}, regions = {} }
		function o:GetObjectType() return self.kind end
		function o:IsShown() return true end
		function o:GetLeft() return l end
		function o:GetRight() return r end
		function o:GetTop() return t end
		function o:GetBottom() return b end
		-- (A text has none of its own: its parent's is read, as in game. All at one scale here, 2026-12-26.)
		if kind ~= "FontString" then function o:GetEffectiveScale() return self.scale or 1 end end
		function o:GetWidth() return r - l end
		function o:GetStringWidth() return r - l end
		function o:GetText() return self.text end
		function o:GetName() return nil end
		function o:GetParent() return self.parent end
		function o:GetChildren() return unpack(self.kids) end
		function o:GetRegions() return unpack(self.regions) end
		return o
	end
	local root = Fake("Frame", 0, 400, 100, 0)
	local unitA, unitB = Fake("Button", 0, 130, 100, 0, "", root), Fake("Button", 134, 264, 100, 0, "", root)
	root.kids = { unitA, unitB }
	unitA.regions = { Fake("FontString", 10, 125, 60, 40, "Stormwind Guard", unitA) }
	unitB.regions = { Fake("FontString", 135, 250, 60, 40, "Innkeeper Allison", unitB) }
	local lines = Steps.Collisions(root, { minGap = 12 })
	Check("Collisions: text nearer than the gap is named", #lines == 1 and lines[1]:find("nearer than 12"))
	unitA.regions[1] = Fake("FontString", 10, 128, 60, 40, "Stormwind Guard", unitA)
	unitB.regions[1] = Fake("FontString", 120, 250, 60, 40, "Innkeeper Allison", unitB)
	lines = Steps.Collisions(root, { minGap = 4 })
	local textPair = false
	for _, line in ipairs(lines) do if line:find("Stormwind") and line:find("Innkeeper") and line:find("overlap") then textPair = true end end
	Check("Collisions: text on text is an overlap", textPair)
	unitB.regions[1] = Fake("FontString", 150, 250, 60, 40, "Innkeeper Allison", unitB)
	lines = Steps.Collisions(root, { minGap = 4, inside = root })
	Check("Collisions: a clear page is empty", #lines == 0)
	unitB.regions[1] = Fake("FontString", 150, 450, 60, 40, "Innkeeper Allison", unitB)
	lines = Steps.Collisions(root, { inside = root })
	Check("Collisions: text outside its frame is named", #lines == 1 and lines[1]:find("outside"))
	local held = Fake("Button", 0, 100, 20, 0, "Open", root)
	held.regions = { Fake("FontString", 5, 95, 18, 2, "Open", held) }
	root.kids = { held }
	Check("Collisions: a button and its own label are not a pair", #Steps.Collisions(root) == 0)
end

-- AB -----------------------------------------------------------------------------
do
	local r = NewRun()
	ns.perfOld = nil
	local seen = {}
	local off, on, pct = Steps.AB(r, { flag = "scanGate", measure = function(label)
		seen[#seen + 1] = label .. ":" .. tostring(ns.perfOld and ns.perfOld.scanGate)
		return label == "off" and 50 or 20
	end })
	Check("AB: the old way is on for the off half only", seen[1] == "off:true" and seen[2] == "on:nil", table.concat(seen, " "))
	Check("AB: ns.perfOld is put back as it was", ns.perfOld == nil)
	Check("AB: the verdict passes and the % is right", r.verdicts[1][1] == true and off == 50 and on == 20 and pct == 60, pct)
	Check("AB: the log names the addons both halves shared", r.logs[1] and r.logs[1]:find("addons loaded for both halves", 1, true))
	ns.perfOld = { scanGate = false, other = true }
	Steps.AB(r, { flag = "scanGate", measure = function() return 1 end })
	Check("AB: an equal pair fails; a kept value and other keys survive", r.verdicts[2][1] == false and ns.perfOld.scanGate == false and ns.perfOld.other == true)
	ns.perfOld = nil
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)
