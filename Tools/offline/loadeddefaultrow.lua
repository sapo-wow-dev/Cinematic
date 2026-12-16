-- Advanced Frames > Loaded: the Default row's start (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/loadeddefaultrow.lua [forever|retail] < /dev/null
-- A new install's Default row starts In combat and Enemy target ticked, Always
-- off (Core.lua, after ns.EnsureTables). A player from before keeps their row
-- as it was: Always on to start with, nothing ticked.
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local function Rows(ns)
	local key = ns.EXTRA_DEFAULT_KEY
	return key, ns.IsCombatShowOn(key), ns.IsEnemyShowOn(key), ns.IsFriendlyShowOn(key), ns.db.addonDefaultAlways
end

-- 1: a new install (no saved settings).
CinematicDB = nil
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local key, combat, enemy, friendly, always = Rows(ns)
Check("taken for a new install", ns.newInstall == true, tostring(ns.newInstall))
Check("the Default row's key is there", key == "extradefault", tostring(key))
Check("new install: In combat ticked", combat == true, tostring(combat))
Check("new install: Enemy target ticked", enemy == true, tostring(enemy))
Check("new install: Friendly target not ticked", not friendly, tostring(friendly))
Check("new install: Always off", always == false, tostring(always))

-- 2: a player from before (settings saved, Default row never touched).
CinematicDB = { profile = "Mine", liveProfile = "Mine", plateNameFriendsV2 = true, cardsV1 = true,
	profiles = { Mine = { tintStrength = 0.5 } } }
local old = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local key2, combat2, enemy2, friendly2, always2 = Rows(old)
Check("player from before: not a new install", old.newInstall ~= true, tostring(old.newInstall))
Check("player from before: In combat as it was", not combat2, tostring(combat2))
Check("player from before: Enemy target as it was", not enemy2, tostring(enemy2))
Check("player from before: Friendly target as it was", not friendly2, tostring(friendly2))
Check("player from before: Always on as it was", always2 == true, tostring(always2))
Check("player from before: row not written", old.db.combatShow[key2] == nil and (old.db.enemyShow or {})[key2] == nil)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
-- luacheck: pop
