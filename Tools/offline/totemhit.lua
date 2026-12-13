-- Totem test check (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/totemhit.lua < /dev/null
-- /cine debug totemhit (Dev/TotemHitTest.lua, dev copy, a kit test) on a
-- stand-in with pretend time: a shaman targets a dummy, drops a totem, its
-- hits land (no line, left out), then attacks too. Checked: it's a kit test
-- and the old start function is gone, a non-shaman gets a SKIP a step and
-- nothing started, each step moves on, the verdicts count lines, drawn and
-- left out (the numbers' one a kit FAIL here: none drawn), the Combat Text
-- settings are held and put back (the kit's undo), CineMode off for the run
-- and back, the recorder stopped; typed again mid-run, it stops cleanly.
-- luacheck: push ignore 111 112 113 121 122 212
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local now, combat, class = 100, false, "SHAMAN"
local target, totem = nil, nil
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
UnitClass = function() return "Shaman", class end
UnitCanAttack = function(_, unit) return unit == "target" and target ~= nil end
UnitIsUnit = function(a, b)
	return target ~= nil and (((a == "nameplate1" or a == "nameplate2target") and b == "target") or a == b)
end
local TOTEM_GUID = "Creature-2523"
UnitName = function(unit)
	if unit == "nameplate2" then return totem end
	return unit == "target" and target or nil
end
UnitGUID = function(unit)
	if unit == "nameplate2" then return totem and TOTEM_GUID end
	if unit == "target" or unit == "nameplate2target" then return target and "Creature-1" or nil end
end
C_Spell = { GetSpellName = function(id) return ({ [3599] = "Searing Totem", [3606] = "Attack" })[id] end }
local cvars = { nameplateShowFriends = "0", nameplateShowFriendlyTotems = "0" }
GetCVar = function(name) return cvars[name] end
SetCVar = function(name, value) cvars[name] = tostring(value) end
C_CVar = { GetCVar = GetCVar, SetCVar = SetCVar }
UnitExists = function() return false end
C_NamePlate = { GetNamePlateForUnit = function(unit) return unit == "target" and target and {} or nil end,
	GetNamePlates = function() return {} end }
GetTotemInfo = function(slot)
	if slot == 1 and totem then return true, totem, 90, 60 end
	return false
end
Screenshot = function() end
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
local cine = true
ns.IsCineModeOn = function() return cine end
_G.Cinematic_ToggleCineMode = function() cine = not cine end
-- (A run that turns CineMode off waits 1.5 s before its first step, for your
-- game settings to come back, Dev/TestKit.lua since 48cec31c: passed here.)
do
	local Slash = ns.HandleSlash
	ns.HandleSlash = function(text)
		local was = cine
		Slash(text)
		if was and not cine then Advance(1.6) end
	end
end
-- (The recorder: a stand-in keeping its lines.)
local recLines, recording, recArgs = {}, false, nil
ns.CombatTextProbe = function(lines, seconds)
	if recording then recording, ns.combatTextRecord = false, nil return end
	recording, recArgs = true, { lines, seconds }
	recLines = {}
	ns.combatTextRecord = function(text) recLines[#recLines + 1] = text end
end
ns.RefreshCombatTextStyle = function() end
-- luacheck: pop

local function Has(text)
	for _, line in ipairs(recLines) do if line:find(text, 1, true) then return line end end
end
local function Log() return CinematicDB.totemHitLog or {} end
local function InLog(text)
	for _, line in ipairs(Log()) do if line:find(text, 1, true) then return line end end
end
local function Fire(event, ...) wow.Fire(event, ...) end
-- /cine debug totemhit: the kit's run, also while Slash.lua's old branch is there.
local function Slash()
	local started, Start = false, ns.TestKit.Start
	ns.TestKit.Start = function(...) started = true return Start(...) end
	ns.HandleSlash("debug totemhit")
	if not started then ns.TestKitRun("totemhit") end
	ns.TestKit.Start = Start
end
-- A hit on the dummy's plate, and what our numbers made of it.
local function Hit(school, drawn)
	Fire("UNIT_COMBAT", "nameplate1", "WOUND", "", 50, school)
	ns.combatTextRecord(drawn and "DRAWN unit=nameplate1" or "LEFT OUT")
	Advance(2)
end

Check("a kit test", ns.TestKit.Has("totemhit") ~= nil)
Check("its own log key (not combatTextLog)", ns.TestKit.Has("totemhit").key == "totemHit")
Check("the old start function is gone", ns.TotemHitTest == nil)

-- 0. Not a shaman: a SKIP a step, nothing started.
class = "MAGE"
Slash()
Advance(1)
Check("a mage: each step a SKIP", InLog("DONE: 0 pass, 0 fail, 3 skip") ~= nil, Log()[#Log()])
Check("a mage: no recorder", not recording)
class = "SHAMAN"

-- 1. A whole run.
ns.db.combatTextStyle, ns.db.combatTextPetBy = false, "game"
Slash()
Advance(0.3)
Check("recorder started long", recording and recArgs[2] == 1800, recArgs and recArgs[2])
Check("style held on", ns.db.combatTextStyle == true and ns.db.combatTextPetBy == "ours")
Check("CineMode off for the run", cine == false)
Check("totem plates held on", cvars.nameplateShowFriendlyTotems == "1", cvars.nameplateShowFriendlyTotems)
Check("start logged", Has("TOTEMHIT start: Forever") ~= nil)
Check("start in the kit's log too", InLog("TOTEMHIT start: Forever") ~= nil)
Check("step 1 asks for a dummy", InLog("asked: Target a training dummy") ~= nil)
target = "Training Dummy"
Advance(0.5)
Check("on to the totem step", Has("--- step totem") ~= nil)
Check("step 2 asks for a totem", InLog("asked: Stand about 20 yards") ~= nil)
totem = "Searing Totem"
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 3599)
Fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
Check("totem plate found", Has("your totem's plate: nameplate2 Searing Totem " .. TOTEM_GUID) ~= nil)
Advance(0.5)
Check("totem seen", Has("totems now: 1=Searing Totem") ~= nil)
Check("step 2 says don't attack, hands off", InLog("hands off: DON'T attack") ~= nil)
Advance(2)
Hit(1, false) -- (a swing: not the totem's)
for i = 1, 8 do
	if i > 1 then Fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate2", "cast-t", 3606) end
	now = now + 0.5
	Hit(4, false)
	if i == 7 then Fire("COMBAT_LOG_MESSAGE", "x") end
end
Advance(0.5)
Check("verdict: one log line", Has("VERDICT totem log: 1 combat log lines came with 8 totem hits") ~= nil, Has("totem log"))
-- (Our own numbers may draw one as the pretend timers run: fewer than 8 is a FAIL.)
local numbers = Has("VERDICT totem numbers: FAIL: ")
Check("verdict: numbers left out", numbers and numbers:find("drawn for 8 totem hits, 9 left out", 1, true) ~= nil, numbers)
Check("the numbers' verdict a kit FAIL", InLog("verdict FAIL totem: totem numbers: FAIL: ") ~= nil)
Check("verdict: totem casts", Has("VERDICT totem casts: 7 cast events from your totems (Attack 3606 x7)") ~= nil)
Check("verdict: matched", Has("VERDICT totem match: 7 of 8 totem hits landed within 3 s of a totem cast") ~= nil)
Check("verdict: target", Has("VERDICT totem target: its target read on 7 of 7 casts, 7 of them your target") ~= nil)
Check("verdict: schools", Has("VERDICT totem schools: 1 x1, 4 x8") ~= nil)
Check("on to both", Has("--- step both") ~= nil)
for _ = 1, 4 do Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-2", 403) end
for _ = 1, 12 do Hit(4, true) end
Advance(1)
Check("verdict: both", Has("VERDICT both: 12 hits on the dummy, 4 casts of yours, 0 log lines, 12 drawn") ~= nil,
	Has("VERDICT both"))
local done = InLog("DONE: ")
Check("DONE, the one FAIL the numbers'", done and done:find("0 pass, 1 fail, 0 skip", 1, true) ~= nil, done)
Check("settings put back", ns.db.combatTextStyle == false and ns.db.combatTextPetBy == "game")
Check("CineMode put back", cine == true)
Check("totem plates put back", cvars.nameplateShowFriendlyTotems == "0", cvars.nameplateShowFriendlyTotems)
Check("recorder stopped", not recording)
Check("done in the recorder's log", Has("TOTEMHIT done;") ~= nil)
Check("no errors logged", not Has("error") and not InLog("Lua error"))

-- 2. Typed again mid-run: stops, all put back.
target, totem = nil, nil
Slash()
Advance(0.5)
Slash()
Advance(0.5)
Check("stopped early", Has("stopped early") ~= nil and InLog("STOPPED: ") ~= nil)
Check("no verdicts when stopped", not Has("VERDICT"))
Check("settings put back after a stop", ns.db.combatTextStyle == false and ns.db.combatTextPetBy == "game")
Check("recorder stopped after a stop", not recording)

for _, warning in ipairs(wow.warnings) do
	if warning:find("TotemHit", 1, true) then Check("load: " .. warning, false) end
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
