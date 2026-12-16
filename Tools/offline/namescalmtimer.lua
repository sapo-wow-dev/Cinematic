-- Names on plates through the Calm Timer (Effects.lua ns.plates.NamesOnPlates,
-- 2026-12-03, the user's OK), offline:
--   python -I Tools/offline/run.py Tools/offline/namescalmtimer.lua [forever|retail] < /dev/null
-- Enemy players' plates shown in fights, not out of them (the open world):
-- in a fight their names are left on plates (the game's names on); just after,
-- the plates stay up through the Calm Timer, and now the names with them
-- (before: off at the fight's end, back at the next pull, 12 SetCVar writes,
-- recording forever-1796346838); once it's over, both go. A kind not shown
-- in fights never lingers. Old way (ns.perfOld.namesDropAtCalm): off at the
-- fight's end.
local client = arg and arg[1] or "forever"
local now, lingering = 100, false
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return now end
end)
-- (Its rows by their ticks alone, not by the game's own options: Respect Blizzard setting off.)
ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.db.followFriendlyNPCs, ns.db.followEnemyNames, ns.db.followFriendlyNames,
	ns.db.followFriendlyNPCNames = false, false, false, false, false, false
-- luacheck: pop
ns.FightLingering = function() return lingering end

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local db = ns.db
db.plateCombatEnemies, db.plateCinematicEnemies, db.plateAlwaysEnemies = true, false, false
db.plateGroupEnemies, db.plateCombatPvPEnemies, db.plateTargetEnemyEnemies = false, false, false
ns.PlateTabOff = function() return false end -- (the Enemies tab on: our rows, not the game's own)
ns.IsPvPFlagged = function() return false end
local function Ask(key, inCombat)
	now = now + 1 -- (a new frame: the per-frame answers asked afresh)
	return ns.plates.NamesOnPlates(key, inCombat)
end

for _, old in ipairs({ false, true }) do
	ns.perfOld = old and { namesDropAtCalm = true } or nil
	local way = old and "old way: " or ""
	lingering = false
	Check(way .. "in a fight: enemy names on their plates", Ask("Enemies", true) == true)
	lingering = true
	Check(way .. "the Calm Timer: " .. (old and "off (as before)" or "still on, as the plates"),
		Ask("Enemies", false) == not old)
	db.plateCombatEnemies = false
	Check(way .. "the Calm Timer: a kind not shown in fights stays off", Ask("Enemies", false) == false)
	db.plateCombatEnemies = true
	lingering = false
	Check(way .. "the Calm Timer over: off", Ask("Enemies", false) == false)
end
ns.perfOld = nil

print(("namescalmtimer: %d failed"):format(fails))
if fails > 0 then os.exit(1) end
