-- Corpse test check (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/corpse.lua < /dev/null
-- /cine debug deadmob (Dev/CorpseTest.lua, dev copy, a kit test) with pretend
-- time: a stand-in run through every step with a stand-in mob: targeted
-- alive, killed, the fight ends, moused over, picked by soft interact,
-- looted. Checked: it's a kit test and the old start function is gone, each
-- step asks in turn, the corpse's reads are logged, a secret name is logged
-- as <secret> and counted as not read, the combat log's death is noticed, a
-- RESULT per question at the end, soft interact put back and the events let
-- go; typed again mid-run, it stops cleanly. Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	issecretvalue = function(value) return value == SECRET end
end)

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- The world: who each unit name points at, the fight, the clock.
local MOB = "Creature-0-1-2-3-4-5"
local mob = { guid = MOB, name = "Flesh Eating Worm", dead = false }
local units = {}
local combat, now = false, 100
local timers, tickers = {}, {}
local cvars = { SoftTargetInteract = "0" }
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
		now = now + 0.05
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for i = #tickers, 1, -1 do
			local t = tickers[i]
			if t.cancelled then table.remove(tickers, i)
			elseif t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end
InCombatLockdown = function() return combat end
GetCVar = function(name) return cvars[name] end
SetCVar = function(name, value) cvars[name] = tostring(value) end
UnitGUID = function(unit) return units[unit] and units[unit].guid end
UnitExists = function(unit) return units[unit] ~= nil end
UnitName = function(unit) return units[unit] and units[unit].name end
UnitIsDead = function(unit) return units[unit] and units[unit].dead or false end
UnitCanAttack = function(_, unit) return units[unit] ~= nil and not units[unit].dead end
UnitLevel = function() return 12 end
CanLootUnit = function() return true, true end
C_NamePlate = { GetNamePlates = function() return {} end, GetNamePlateForUnit = function() return nil end }
C_TooltipInfo = { GetUnit = function(unit)
	return units[unit] and { lines = { { leftText = units[unit].name }, { leftText = "Skinnable" } } }
end }
C_Console = { GetAllCommands = function() return { { command = "nameplateShowDead" }, { command = "Sound" } } end }
Screenshot = function() end
local combatLogInfo
CombatLogGetCurrentEventInfo = function() return unpack(combatLogInfo) end
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
-- luacheck: pop

local function Log() return CinematicDB.corpseLog or {} end
local function Has(text)
	for _, line in ipairs(Log()) do if line:find(text, 1, true) then return line end end
end
local function Fire(event, ...) wow.Fire(event, ...) end
-- /cine debug deadmob: the kit's run, also while Slash.lua's old branch is there.
local function Slash()
	local started, Start = false, ns.TestKit.Start
	ns.TestKit.Start = function(...) started = true return Start(...) end
	ns.HandleSlash("debug deadmob")
	if not started then ns.TestKitRun("deadmob") end
	ns.TestKit.Start = Start
end

CinematicDB = CinematicDB or {}
Check("a kit test", ns.TestKit.Has("deadmob") ~= nil)
Check("its log is corpseLog", ns.TestKit.Has("deadmob").key == "corpse")
Check("the old start function is gone", ns.CorpseTest == nil)
-- (/cine debug corpse is the older corpse-run report: the test is deadmob.)
pcall(ns.HandleSlash, "debug corpse") -- (the report itself needs more of the game than the stand-in has)
Check("/cine debug corpse stays the corpse-run report", not ns.TestKit.Running() and CinematicDB.corpseLog == nil)

-- (Frames listening for the loot window before the run: other parts of the addon.)
local function Listening()
	local count = 0
	for _, frame in ipairs(wow.frames) do if frame._events.LOOT_OPENED then count = count + 1 end end
	return count
end
local listenersBefore = Listening()

-- 1. A whole run.
Slash()
Advance(0.3)
Check("start logged", Has("start: Forever") ~= nil)
Check("Dead and Corpse settings listed", Has("nameplateShowDead=") ~= nil)
Check("soft interact held on", cvars.SoftTargetInteract == "3", cvars.SoftTargetInteract)
-- (Forever: asking for the combat log is a forbidden action with secret values.)
Check("combat log skipped with secret values", Has("COMBAT_LOG_EVENT_UNFILTERED=skipped") ~= nil)
local cleu = false
for _, frame in ipairs(wow.frames) do if frame._events.COMBAT_LOG_EVENT_UNFILTERED then cleu = true end end
Check("no frame of the test registered the combat log", not cleu)
Check("step 1 asks for a kill", Has("asked: Target an enemy you can kill quickly, and KILL it") ~= nil)
units.target = mob
combat = true
Advance(0.5)
Check("the kill kept", Has("the kill: Flesh Eating Worm " .. MOB) ~= nil)
mob.dead = true
Advance(0.5)
Check("the death seen on the target", Has("the kill died (target reads dead)") ~= nil)
Check("corpse read as target when it died", Has("just dead target: exists true, name Flesh Eating Worm") ~= nil)
Check("step 2 waits for the fight", Has("asked: Killed. Finish the fight") ~= nil)
units.target = nil -- (auto loot clears the target before the fight ends)
combat = false
Advance(5)
Check("target gone after the fight logged", Has("the corpse wasn't your target after the fight") ~= nil)
Check("its tooltip logged", Has("'Skinnable'") ~= nil)
Check("a screenshot", Has("screenshot corpse targeted") ~= nil)
Check("step 3 asks for the mouse", Has("asked: Press ESC to clear your target, then hold the MOUSE") ~= nil)
units.mouseover = { guid = MOB, name = SECRET, dead = true } -- (a secret name: counted as not read)
Advance(5)
Check("mouseover logged, name secret", Has("corpse as mouseover mouseover: exists true, name <secret>") ~= nil)
units.mouseover = nil
Check("step 4 asks for the right-click", Has("asked: Move the mouse OFF the body") ~= nil)
units.softinteract = mob
Advance(0.5)
Check("soft interact pick logged", Has("soft interact picked the kill's corpse in step soft") ~= nil)
Fire("LOOT_OPENED")
Advance(0.5)
Check("loot window moves on", Has("asked: Close the loot window") ~= nil)
Fire("LOOT_CLOSED")
Advance(4)
Check("result: target", Has("RESULT target: the corpse's name reads as your target") ~= nil)
Check("result: mouseover not read", Has("RESULT mouseover: no name read on mouseover") ~= nil)
Check("result: soft", Has("RESULT soft: soft interact picked the corpse (soft)") ~= nil)
Check("result: no death line", Has("RESULT death: no death line for it in the combat log") ~= nil)
Check("result: plate", Has("RESULT plate: no plate on the corpse") ~= nil)
Check("DONE", Has("DONE: ") ~= nil and not ns.TestKit.Running(), Log()[#Log()])
Check("soft interact put back", cvars.SoftTargetInteract == "0", cvars.SoftTargetInteract)
Check("events let go", Listening() == listenersBefore, Listening() .. " vs " .. listenersBefore)
Check("no errors logged", not Has("error:") and not Has("Lua error"), Has("error"))

-- 2. A client without secret values: the combat log's death line moves it on.
issecretvalue = nil -- luacheck: ignore 121
units = { target = { guid = MOB, name = "Flesh Eating Worm", dead = false } }
Slash()
Advance(0.5)
Check("combat log registered without secret values", Has("COMBAT_LOG_EVENT_UNFILTERED=true") ~= nil)
combatLogInfo = { 0, "UNIT_DIED", false, nil, nil, 0, 0, MOB, "Flesh Eating Worm" }
Fire("COMBAT_LOG_EVENT_UNFILTERED")
Check("the death line noticed", Has("log UNIT_DIED: Flesh Eating Worm " .. MOB .. " (the kill)") ~= nil)
Advance(0.5)
Check("it moves on to the fight's end", Has("--- step calm") ~= nil)
Slash()
Advance(0.5)

-- 3. Typed again mid-run: stops.
units = { target = { guid = "Creature-9", name = "Rotted One", dead = false } }
Slash()
Advance(0.5)
Slash()
Advance(0.5)
Check("stopped early", Has("STOPPED: ") ~= nil and not ns.TestKit.Running())
Check("no results when stopped", not Has("RESULT"))
Check("soft interact put back after a stop", cvars.SoftTargetInteract == "0", cvars.SoftTargetInteract)

for _, warning in ipairs(wow.warnings) do
	if warning:find("CorpseTest", 1, true) then Check("load: " .. warning, false) end
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
