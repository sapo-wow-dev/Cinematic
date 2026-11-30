-- /cine debug whosehit: one recorder run at training dummies (retail first)
-- to learn whether anything tells your hits from strangers' with no combat
-- log lines (retail sent none, 2026-11-19). The /cine debug combattext
-- recorder (Diagnostics.lua) logs every plate hit, log line and cast; this
-- adds the game's damage meter events (they fired on every hit on Forever,
-- and the meter counts only you and your group).
--
-- A kit test (Dev/TestKit.lua). Steps:
--   1 start  the recorder on, the meter events hooked (hands off)
--   2 quiet  25 s: DON'T attack, near dummies others are hitting: what
--            strangers' hits bring (PASS: none drawn)
--   3 alone  25 s: hit a dummy no one else is hitting: what your hits bring
--            (PASS: yours drawn)
--   4 busy   25 s: hit the dummies others are hitting: both at once (PASS:
--            yours drawn)
--   5 stop   the recorder stopped, its WHOSEHIT lines closed
-- No hits on plates in a step: a SKIP (redo by busy dummies). The whole
-- recording stays in the recorder's own log (ns.db.combatTextLog, WHOSEHIT
-- lines); the kit's log, with the verdicts, is CinematicDB.whoseHitLog.
-- Dev copy only.
local _, ns = ...

local STEP = 25 -- seconds per step
local LINES = 25000 -- the recorder's cap (4000 filled in 26 s at busy dummies, 2026-11-19)
local METER_EVENTS = { "DAMAGE_METER_COMBAT_SESSION_UPDATED", "DAMAGE_METER_CURRENT_SESSION_UPDATED",
	"DAMAGE_METER_RESET" }

local running -- (the meter and hit listener while a run goes)
local count = { hits = 0, drawn = 0, idle = 0, offClass = 0 } -- this step's

local function State(value)
	if ns.Check.Secret(value) then return "<secret>" end
	return tostring(value)
end

local function Ask(path, ...)
	local fn = ns.Check.Api(path)
	if not fn then return "none" end
	return State(fn(...))
end

local function Rec(text)
	local rec = ns.combatTextRecord
	if rec then rec(text) end
end

-- The recorder and the listener stopped (the end, or a stopped run).
local function StopAll(why)
	if running then
		running:UnregisterAllEvents()
		running = nil
	end
	if ns.combatTextRecord then
		Rec("WHOSEHIT stopped: " .. why)
		ns.CombatTextProbe() -- (the recorder: run again stops it)
		return true
	end
end

local function Start(r)
	if ns.combatTextRecord then ns.CombatTextProbe() end -- (one already running: stopped, fresh one below)
	ns.CombatTextProbe(LINES)
	local rec = ns.combatTextRecord
	if not rec then return r:Fail("the recorder didn't start") end
	r:Keep("recorder", true)
	-- (Counted as the recorder hears them, for each step's verdict.)
	local original = rec
	ns.combatTextRecord = function(text)
		if type(text) == "string" then
			if text:find("^DRAWN ") then count.drawn = count.drawn + 1
			elseif text:find("weren't dealing damage", 1, true) then count.idle = count.idle + 1
			elseif text:find("OFF-CLASS LEFT OUT", 1, true) then count.offClass = count.offClass + 1 end
		end
		return original(text)
	end
	local Check = ns.Check
	local line = ("WHOSEHIT start: meter available %s, log restricted %s, log filtered events on %s, in a group %s"):format(
		Ask("C_DamageMeter.IsDamageMeterAvailable"), Ask("C_CombatLog.IsCombatLogRestricted"),
		Ask("C_CombatLog.AreFilteredEventsEnabled"), State(IsInGroup and IsInGroup()))
	Rec(line)
	r:Log(line)
	running = CreateFrame("Frame")
	local events = {}
	for _, event in ipairs(METER_EVENTS) do
		events[#events + 1] = event .. "=" .. tostring(Check.RegisterEvent(running, event))
	end
	Rec("WHOSEHIT meter events: " .. table.concat(events, ", "))
	r:Log("meter events: " .. table.concat(events, ", "))
	-- (Hits on plates, counted for the verdicts: the recorder logs them itself.)
	Check.RegisterEvent(running, "UNIT_COMBAT")
	running:SetScript("OnEvent", function(_, event, ...)
		if event == "UNIT_COMBAT" then
			local unit = ...
			if type(unit) == "string" and not Check.Secret(unit) and unit:find("^nameplate") then
				count.hits = count.hits + 1
			end
			return
		end
		local parts = {}
		for i = 1, math.min(select("#", ...), 6) do
			local value = select(i, ...)
			parts[#parts + 1] = type(value) .. ":" .. State(value)
		end
		Rec(("METER %s (%s)"):format(event, table.concat(parts, " | ")))
	end)
	r:Pass("recorder on, " .. LINES .. " lines at most")
end

-- One timed step: what it should show since the retail fix (no log: the
-- meter's fighting gate and the strict school check, CombatTextStyle.lua).
local function Timed(index, name, text, handsOff)
	return function(r)
		if not ns.combatTextRecord then return r:Skip("the recorder isn't on (step 1 didn't run)") end
		Rec(("WHOSEHIT STEP %d %s begins"):format(index, name))
		count.hits, count.drawn, count.idle, count.offClass = 0, 0, 0, 0
		r:Prompt(text, ("%d s, then the next step."):format(STEP), STEP, nil, handsOff)
		r:Sleep(STEP)
		Rec(("WHOSEHIT STEP %d %s ends"):format(index, name))
		local c = count
		local said
		if c.hits == 0 then
			said = "NO HITS ON PLATES SEEN (redo: stand by dummies others are hitting)"
			r:Skip(("%s: no hits on plates seen (redo: stand by dummies others are hitting)"):format(name))
		elseif name == "QUIET" then
			said = c.drawn == 0 and ("PASS: none of %d strangers' hits drawn"):format(c.hits)
				or ("FAIL: %d numbers drawn while you didn't attack (%d hits)"):format(c.drawn, c.hits)
			r:Verdict(c.drawn == 0, ("%s: %d drawn of %d strangers' hits"):format(name, c.drawn, c.hits))
		else
			said = c.drawn > 0 and ("PASS: %d numbers drawn; left out %d while idle, %d off-class"):format(c.drawn,
				c.idle, c.offClass)
				or ("FAIL: none of your numbers drawn (%d hits, %d left out idle, %d off-class)"):format(c.hits, c.idle,
				c.offClass)
			r:Verdict(c.drawn > 0, ("%s: %d numbers drawn (%d hits, left out %d idle, %d off-class)"):format(name,
				c.drawn, c.hits, c.idle, c.offClass))
		end
		Rec(("WHOSEHIT VERDICT step %d %s: %s"):format(index, name, said))
	end
end

ns.TestKit.Define({
	name = "whosehit",
	key = "whoseHit",
	title = "Whose hit",
	about = "your hits told from strangers' with no log lines: 3 timed steps at training dummies",
	needs = "Training dummies other players are hitting, one no one is hitting nearby",
	files = { "Style/CombatTextStyle.lua", "Diagnostics.lua" },
	putBack = function(extra)
		if extra.recorder and StopAll("the run's end") then return "the recorder stopped" end
		if running then StopAll("the run's end") end
		return "nothing to put back"
	end,
	steps = {
		{ key = "start", title = "the recorder on", handsOff = true, run = Start },
		{ key = "quiet", title = "strangers' hits only", seconds = STEP,
			run = Timed(1, "QUIET", "DON'T attack. Stand near dummies other players are hitting.") },
		{ key = "alone", title = "your hits only", seconds = STEP,
			run = Timed(2, "ALONE", "Attack a dummy NO ONE else is hitting.") },
		{ key = "busy", title = "both at once", seconds = STEP,
			run = Timed(3, "BUSY", "Attack the dummies other players are hitting.") },
		{ key = "stop", title = "the recorder stopped", handsOff = true, run = function(r)
			local log = ns.db.combatTextLog
			r:Verdict(StopAll("all steps done") ~= nil, ("recorder stopped, %d lines in its log (read_log.py combatTextLog)")
				:format(type(log) == "table" and #log or 0))
		end },
	},
})
