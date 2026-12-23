-- Wheel Zoom's Action stops 5 / 10 / 15 yd for new installs and Resets only (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/wheelstopsdefault.lua [forever|retail] < /dev/null
-- 2026-12-23, the user: "make the defaults for wheel 5,10,15 yards". Before:
-- Medium 12, Far 22. Migrations.lua (wheelStopsOldV1) writes the old yards
-- where unset into a player's settings, saved copies and backups, not reset
-- points, not a new install, and with Cameras left out only once it's back.
-- A share code from before 20261224 gets them where it has none. Once.
-- Says PASS or FAIL per check.

-- luacheck: push ignore 111 112 113 121 122 212
local M, F = "wheelZoomMedium", "wheelZoomFar"
local function Backup(settings) return { { time = 1, why = "save", settings = settings } } end
CinematicDB = {
	profile = "Mine", liveProfile = "Mine", combatOnEnter = true, plateNameFriendsV2 = true,
	[M] = 12, [F] = 22,
	profiles = { Mine = { combatOnEnter = true }, Theirs = { [M] = 8 }, Cinema = { combatOnEnter = true } },
	profileResetPoints = { Theirs = { combatOnEnter = true } },
	profileBackups = { Mine = Backup({ combatOnEnter = true }) },
	deletedProfiles = { { name = "Gone", time = 1, backups = Backup({ combatOnEnter = true }) } },
}
local ns = dofile("Tools/offline/load.lua")(arg and arg[1] or "forever")
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local db = ns.db
local function Is(name, t, a, b)
	Check(name, t[M] == a and t[F] == b, tostring(t[M]) .. "/" .. tostring(t[F]))
end

ns.SwitchProfileLayout = function() end -- (no Edit Mode here)

-- 1: the defaults, 5 / 10 / 15.
Check("defaults 5 / 10 / 15", ns.DEFAULTS.wheelZoomBehind == 5 and ns.DEFAULTS[M] == 10 and ns.DEFAULTS[F] == 15)

-- 2: the update, on a player from before.
Check("not taken for a new install", ns.newInstall ~= true)
Check("the update marked done", db.wheelStopsOldV1 == true)
Is("their settings as they were", db, 12, 22)
local pretend = { profile = "Mine", liveProfile = "Mine", profiles = { Mine = {}, Theirs = { [M] = 8 }, Cinema = {} },
	profileResetPoints = { Theirs = {} }, profileBackups = { Mine = Backup({}) }, deletedProfiles = { { backups = Backup({}) } } }
ns.WheelStopsOldForOld(pretend)
Is("their settings where unset", pretend, 12, 22)
Is("...their own profile's copy", pretend.profiles.Mine, 12, 22)
Is("...a copy with Medium of its own keeps it", pretend.profiles.Theirs, 8, 22)
Is("...Cinema's copy", pretend.profiles.Cinema, 12, 22)
Is("...not a reset point", pretend.profileResetPoints.Theirs, nil, nil)
Is("...a backup", pretend.profileBackups.Mine[1].settings, 12, 22)
Is("...a deleted profile's backup", pretend.deletedProfiles[1].backups[1].settings, 12, 22)
Is("at login: Cinema, loaded, as it was", ns.ProfileSettings("Cinema"), 12, 22)

-- 3: changed after the update: stays.
db[M], db[F] = 9, 14
ns.RunMigrations()
Is("changed after the update: stays", db, 9, 14)

-- 4: a Reset brings the new ones.
ns.ResetProfile()
Is("Reset: 10 / 15", db, 10, 15)

-- 5: Cameras left out waits; a new install: never.
db.wheelStopsOldV1, db.profiles.Later = nil, {}
local isLoaded = ns.ModuleLoaded
ns.ModuleLoaded = function(name) return name ~= "cameras" and isLoaded(name) end
ns.RunMigrations()
Check("Cameras left out: not done, nothing written", db.wheelStopsOldV1 == nil and db.profiles.Later[M] == nil)
ns.ModuleLoaded = isLoaded
ns.RunMigrations()
Check("Cameras back: done", db.wheelStopsOldV1 == true)
Is("...the copy from before keeps the old", db.profiles.Later, 12, 22)
db.wheelStopsOldV1, db.profiles.Fresh = nil, {}
ns.newInstall = true
ns.RunMigrations()
ns.newInstall = false
Check("a new install: done", db.wheelStopsOldV1 == true)
Is("...nothing written", db.profiles.Fresh, nil, nil)

-- 6: a share code from before has the old; one from now, the defaults.
local function Read(since, settings)
	settings.styleFont = "x"
	return ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = settings })).settings
end
Is("a code from before: 12 / 22", Read(20261223, {}), 12, 22)
Is("...its own picks kept", Read(20261223, { [M] = 7 }), 7, 22)
Is("a code from now: as the defaults", Read(20261224, {}), nil, nil)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
