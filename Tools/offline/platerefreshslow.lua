-- The filtered plates' timed refresh, slower while nothing needs it (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/platerefreshslow.lua [forever|retail] < /dev/null
-- Effects.lua's plates pass redid every filtered plate every 0.5 s "in case"
-- (FilteredInputsChanged's timer, spread by ns.plates.StartRoll): in a calm
-- city 40 plates twice a second for nothing (/perf 2026-12-03). Now every 2 s
-- while the other in-case checks are slow (ns.SlowChecks), 0.5 s in a fight
-- and with settings open, and a quest log change (Quest Vision's mob names)
-- brings one within 0.5 s. Checked, CineMode, default settings, 40 plates:
-- rolls a second calm (old code, ns.perfOld.plateRefreshEvery, and new), in a
-- fight, settings open, and the next roll after QUEST_LOG_UPDATE. PASS or FAIL.
local client = arg and arg[1] or "forever"
local now, fight, settingsOpen = 1000, false, false
local plates = {}
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return fight end
	UnitAffectingCombat = function() return fight end
end)
for i = 1, 40 do
	local plate = CreateFrame("Frame")
	plate.namePlateUnitToken = "nameplate" .. i
	plate.UnitFrame = CreateFrame("Frame", nil, plate)
	plate.UnitFrame.unit = plate.namePlateUnitToken
	plates[i] = plate
end
C_NamePlate = C_NamePlate or {}
C_NamePlate.GetNamePlates = function()
	local list = {}
	for i = 1, #plates do list[i] = plates[i] end
	return list
end
C_NamePlate.GetNamePlateForUnit = function(unit)
	local i = tonumber(type(unit) == "string" and unit:match("^nameplate(%d+)$") or "")
	return i and plates[i] or nil
end
UnitExists = function(unit) return type(unit) == "string" and unit:find("^nameplate") ~= nil end
-- luacheck: pop

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
Check(ns.plates and ns.plates.FilteredWait and ns.plates.RefreshSoon, "the timed refresh's wait found")
if not (ns.plates and ns.plates.FilteredWait) then return print("1 FAILED") end
ns.db.handlePlates = true
-- (The Calm Timer as a player from before 2026-12-17 has it, 60 s: the plates stay filtered through the
-- 40 s settling run below. At the new default, 30 s, they are unfiltered by then and nothing rolls.)
ns.db.calmTime = 60
ns.SettingsPanelShown = function() return settingsOpen end

local rolls, rollAt = 0, {}
local StartRoll = ns.plates.StartRoll
ns.plates.StartRoll = function(...)
	rolls = rolls + 1
	rollAt[#rollAt + 1] = now
	return StartRoll(...)
end
local STEP = 0.03
-- (A city: a plate leaves and another comes about 7 times a second, as the
-- replay bench's Stormwind walk. Their events wake the pass once the timed
-- refresh is due: that, not the pass's own pace, set its 0.5 s.)
local churnAt = 0
local function Run(seconds)
	rolls = 0
	for i = #rollAt, 1, -1 do rollAt[i] = nil end
	local stop = now + seconds
	while now < stop do
		now = now + STEP
		if now >= churnAt then
			churnAt = now + 0.14
			local unit = "nameplate" .. math.random(1, 40)
			wow.Fire("NAME_PLATE_UNIT_REMOVED", unit)
			wow.Fire("NAME_PLATE_UNIT_ADDED", unit)
		end
		ns.UpdatePlates(true, STEP)
	end
	return rolls / seconds
end
math.randomseed(7)

ns.perfOld = ns.perfOld or {}
Run(5) -- (settled)
ns.perfOld.plateRefreshEvery = true
local old = Run(20)
ns.perfOld.plateRefreshEvery = nil
Run(3)
local calm = Run(20)
Check(old >= 1.6, ("old code: the timed refresh about twice a second calm (%.2f a second)"):format(old))
Check(calm > 0.3 and calm <= 0.6, ("calm: about every 2 s (%.2f a second)"):format(calm))

settingsOpen = true
Run(3)
local open = Run(10)
settingsOpen = false
Check(open >= 1.6, ("settings open: twice a second, as before (%.2f a second)"):format(open))

fight = true
wow.Fire("PLAYER_REGEN_DISABLED")
Run(3)
local inFight = Run(10)
fight = false
wow.Fire("PLAYER_REGEN_ENABLED")
Check(inFight >= 1.6 or inFight == 0, ("in a fight: as before, never slower (%.2f a second)"):format(inFight))

-- Calm again, well settled: a quest log change brings a roll within 0.5 s.
Run(40)
Run(0.3) -- (just after a roll would be unlikely; clear the counts)
local at = now
wow.Fire("QUEST_LOG_UPDATE")
Run(0.6)
local soon = rollAt[1]
Check(soon ~= nil and soon - at <= 0.53, ("a quest log change: a roll %.2f s after it"):format(soon and soon - at or -1))
-- (And not one every pass while it keeps firing: still at most every 0.5 s.)
local storm = 0
for _ = 1, 40 do
	wow.Fire("QUEST_LOG_UPDATE")
	storm = storm + Run(0.1) * 0.1
end
Check(storm <= 9, ("quest log changes 10 a second for 4 s: %d rolls (at most every 0.5 s)"):format(storm))

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
if failed > 0 then os.exit(1) end
