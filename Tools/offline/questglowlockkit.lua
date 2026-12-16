-- /cine debug softtargetkbm lock (Dev/SoftTargetTest.lua LockStep), run offline on the keyboard and mouse
-- mode with Forever's plates (no namePlateUnitToken, the unit on plate.UnitFrame.unit, run q6b2f): a
-- quest object soft targeted, the glow comes, its lock must be found by the plates' list. Then the
-- retail shape (the field set) the same, and a game that gives the plate no unit at all: FAIL wanted.
--   python -I Tools/offline/run.py Tools/offline/questglowlockkit.lua < /dev/null
local clock = dofile("Tools/offline/restclock.lua")
local pad = dofile("Tools/offline/gamepadmode.lua")
local noUnit, noSoft = false, false
local plate = { UnitFrame = { unit = "nameplate1" } }
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function(w)
	clock.Install()
	pad.Install(w)
	-- luacheck: push ignore 111 112 113 121 122
	GetGameTime = function() return 12, 0 end
	UnitGUID = function(unit)
		if (unit == "softinteract" and not noSoft) or (unit == "nameplate1" and not noUnit) then return "GameObject-0-1-2-3-100-0" end
	end
	UnitName = function(unit) if unit == "softinteract" and not noSoft then return "Fishing Trap" end end
	UnitExists = function() return false end -- (an object: not a creature)
	UnitIsGameObject = function() return true end
	InCombatLockdown = function() return false end
	C_QuestLog = {
		GetNumQuestLogEntries = function() return 1 end,
		GetQuestIDForLogIndex = function() return 123 end,
		GetQuestObjectives = function() return { { type = "object", finished = false, text = "Crates: 0/5" } } end,
		UnitIsRelatedToActiveQuest = function() return true end,
	}
	C_NamePlate = {
		GetNamePlates = function() return { plate } end,
		GetNamePlateForUnit = function(unit) return unit == "softinteract" and plate or nil end,
	}
	-- luacheck: pop
end)
clock.Watch(wow, { "Visions/QuestGlow.lua" })
pad.Pad(false)
ns.IsCineModeOn = function() return false end
ns.Reachable = function() return true end
local failed = 0
local function Go(name, wantFails)
	CinematicDB.softTargetKbmTest = nil
	CinematicDB.softTargetKbmTestLog = nil
	ns.HandleSlash("debug softtargetkbm lock")
	clock.Advance(60)
	local pass, fail = 0, 0
	local log = CinematicDB.softTargetKbmTestLog or CinematicDB.softTargetTestLog or {}
	for _, line in ipairs(log) do
		line = tostring(line)
		if line:find("PASS") then pass = pass + 1 end
		if line:find("FAIL") then fail = fail + 1 print("  | " .. line) end
	end
	local ok = pass >= 1 and (fail > 0) == wantFails
	if wantFails == "nothing" then ok = fail > 0 end
	if not ok then failed = failed + 1 end
	print(("%s %s: %d pass, %d fail (log lines %d)"):format(ok and "PASS" or "FAIL", name, pass, fail, #log))
end
Go("Forever plate (unit on its frame only)", false)
plate.namePlateUnitToken = "nameplate1"
Go("retail plate (field set)", false)
plate.namePlateUnitToken, plate.UnitFrame.unit, noUnit = nil, nil, true
Go("a plate with no unit anywhere", "nothing")
plate.UnitFrame.unit, noUnit = "nameplate1", false
-- No glow (the glow of the cases before is still up in this stand-in, hidden here): the lock read still passes
-- and the game's answers for each check are logged, as information.
ns.QuestGlowShown = function() return false end
Go("soft target picked, no glow", false)
local said, facts = false, 0
for _, line in ipairs(CinematicDB.softTargetKbmTestLog or CinematicDB.softTargetTestLog or {}) do
	if tostring(line):find("waiting: wanted", 1, true) then said = true end
	if tostring(line):find("fact: ", 1, true) then facts = facts + 1 end
end
print((said and "PASS" or "FAIL") .. " no glow: the glow's why-line is logged")
print((facts >= 4 and "PASS" or "FAIL") .. " no glow: the facts of each check are logged (" .. facts .. " lines)")
if not said or facts < 4 then failed = failed + 1 end
-- Nothing soft targeted at all: the step says so and fails, after 45 s.
noSoft = true
Go("nothing soft targeted", "nothing")
if failed > 0 then os.exit(1) end
