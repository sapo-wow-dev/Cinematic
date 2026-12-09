-- The Icons tab's rows off to start with (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/plateiconsdefault.lua < /dev/null
-- 2026-12-09, the user's shot of Nameplates > Icons: "make this default for the
-- new welcome screen settings. both default and cinematic layout. i want all
-- rows off". Before, enemy class, tank and healer icons were Always. Now every
-- row off for a new install and a Reset (welcomeforever.lua checks the window's
-- both layouts); a player from before keeps them (Migrations.lua
-- plateIconsOldOnV1): their settings and saved copies where unset and the old
-- base had them on, a built-in whose modules turn them off (Cinema) and reset
-- points untouched, once. Says PASS or FAIL per check.
-- (Optional first argument: another .toc to load, to run it on older code.)

-- luacheck: push ignore 111 112 113 121 122 212
-- (A player from before: on their own profile, a copy that had Enemy class
-- off, the Cinema and Subtle built-ins' copies and a reset point. Their live
-- settings hold the old defaults, written at their last login. The icons'
-- older updates done, as they are for anyone from before: plateIconsAlwaysV1
-- writes Always into every saved copy, Cinema's too.)
CinematicDB = {
	profile = "Mine", liveProfile = "Mine", combatOnEnter = true, plateNameFriendsV2 = true,
	plateIconsAlwaysV1 = true, plateIconShowInV1 = true, markCineAlwaysV1 = true,
	plateIconAlwaysClassEnemy = true, plateIconAlwaysRoleTank = true, plateIconAlwaysRoleHealer = true,
	profiles = { Mine = { combatOnEnter = true }, Theirs = { plateIconAlwaysClassEnemy = false },
		Cinema = { combatOnEnter = true }, Subtle = { combatOnEnter = true } },
	profileResetPoints = { Mine = { combatOnEnter = true } },
}
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1])
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local db = ns.db
local PARTS = { "ClassFriendly", "ClassEnemy", "RoleTank", "RoleHealer", "RoleDamager" }
local OLD_ON = { "ClassEnemy", "RoleTank", "RoleHealer" }

-- 1: every row off for a new install.
for _, part in ipairs(PARTS) do
	local key = "plateIconAlways" .. part
	Check(key .. " off to start with (DEFAULTS)", ns.DEFAULTS[key] == false, tostring(ns.DEFAULTS[key]))
end

-- 2: the update, on a player from before.
Check("not taken for a new install", ns.newInstall ~= true, tostring(ns.newInstall))
Check("Subtle is a built-in here", ns.IsBuiltinProfile("Subtle"))
for _, part in ipairs(OLD_ON) do
	local key = "plateIconAlways" .. part
	Check(key .. ": player from before keeps it on", db[key] == true, tostring(db[key]))
	Check(key .. ": ...in their own profile's copy", db.profiles.Mine[key] == true, tostring(db.profiles.Mine[key]))
	Check(key .. ": ...in a built-in's copy whose base had it on (Subtle)", db.profiles.Subtle[key] == true,
		tostring(db.profiles.Subtle[key]))
	Check(key .. ": ...not in Cinema's copy (its nameplates turn it off)", db.profiles.Cinema[key] == nil,
		tostring(db.profiles.Cinema[key]))
	Check(key .. ": ...not in a reset point", db.profileResetPoints.Mine[key] == nil,
		tostring(db.profileResetPoints.Mine[key]))
end
for _, part in ipairs({ "ClassFriendly", "RoleDamager" }) do
	local key = "plateIconAlways" .. part
	Check(key .. ": off before, not written", db.profiles.Mine[key] == nil, tostring(db.profiles.Mine[key]))
end
Check("a copy that had Enemy class off keeps it off", db.profiles.Theirs.plateIconAlwaysClassEnemy == false)
Check("...its others kept on", db.profiles.Theirs.plateIconAlwaysRoleTank == true)
Check("the defaults put back after the update", ns.DEFAULTS.plateIconAlwaysClassEnemy == false
	and ns.DEFAULTS.plateIconAlwaysRoleTank == false and ns.DEFAULTS.plateIconAlwaysRoleHealer == false)
Check("the update marked done", db.plateIconsOldOnV1 == true)
db.plateIconAlwaysClassEnemy = false
ns.RunMigrations()
Check("unticked after the update: stays off", db.plateIconAlwaysClassEnemy == false)

-- 3: a Reset brings every row off (their own profile, with its reset point
-- from before the update, then with none).
ns.SwitchProfileLayout = function() end
local function AllOff()
	local on = {}
	for _, part in ipairs(PARTS) do
		if ns.Setting("plateIconAlways" .. part) ~= false then on[#on + 1] = part end
	end
	return #on == 0, table.concat(on, ",")
end
for _, part in ipairs(OLD_ON) do db["plateIconAlways" .. part] = true end
ns.SaveProfile()
ns.ResetProfile()
Check("Reset to a reset point from before: every row off", AllOff())
for _, part in ipairs(OLD_ON) do db["plateIconAlways" .. part] = true end
ns.SaveProfile()
db.profileResetPoints.Mine = nil
ns.ResetProfile()
Check("Reset with no reset point: every row off", AllOff())

-- (The checkup 2026-12-09: the old base is handed in, ns.DEFAULTS never
-- changed, even while it works: anything reading it then saw the old ones.)
do
	local raw, seen = ns.RawProfileBase, {}
	ns.RawProfileBase = function(...)
		seen[#seen + 1] = tostring(ns.DEFAULTS.plateIconAlwaysClassEnemy)
		return raw(...)
	end
	ns.PlateIconsOnForOld({ profile = "Mine", profiles = { Mine = {}, Cinema = {} } })
	ns.RawProfileBase = raw
	local changed = false
	for _, value in ipairs(seen) do changed = changed or value ~= "false" end
	Check("ns.DEFAULTS unchanged while it works", #seen > 0 and not changed, table.concat(seen, ","))
end

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
