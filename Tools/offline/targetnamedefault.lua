-- Your target's name up always (Nameplates page, Target: Names), on to start with
-- (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/targetnamedefault.lua < /dev/null
-- A new install and a Reset read it on in every profile; a player from before keeps
-- what they had (Migrations.lua targetNameDefaultV1, ns.TargetNameKeep): off where
-- the old base had it off and the setup left it out, on where it was saved on,
-- off where saved off, Cinema's and Shoulder Cam's (on in their base) untouched.
-- Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113
CinematicDB = {
	profile = "Balanced", liveProfile = "Balanced", plateNameFriendsV2 = true, targetNameCinemaV1 = true,
	profiles = { Mine = { plateNameColour = "inherit" }, Theirs = { nameAlwaysYourTarget = true },
		Off = { nameAlwaysYourTarget = false }, Cinema = { plateNameColour = "inherit" },
		Wrapped = { settings = { plateNameColour = "inherit" } } },
	profileResetPoints = { Balanced = { plateNameColour = "inherit" } },
	profileBackups = { Mine = { { settings = { plateNameColour = "inherit" } } } },
}
-- luacheck: pop
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1])

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local db = ns.db
Check("the default is on", ns.DEFAULTS.nameAlwaysYourTarget == true, tostring(ns.DEFAULTS.nameAlwaysYourTarget))
Check("not taken for a new install", ns.newInstall ~= true)
Check("player from before: live setting stays off", db.nameAlwaysYourTarget == false, tostring(db.nameAlwaysYourTarget))
Check("...a saved copy that left it out: off", db.profiles.Mine.nameAlwaysYourTarget == false)
Check("...in a wrapped copy", db.profiles.Wrapped.settings.nameAlwaysYourTarget == false)
Check("...a copy that had it on reads on", db.profiles.Theirs.nameAlwaysYourTarget ~= false)
Check("...a copy that had it off keeps off", db.profiles.Off.nameAlwaysYourTarget == false)
Check("...Cinema's copy follows its base (on)", db.profiles.Cinema.nameAlwaysYourTarget == nil,
	tostring(db.profiles.Cinema.nameAlwaysYourTarget))
Check("...in a reset point", db.profileResetPoints.Balanced.nameAlwaysYourTarget == false)
Check("...in a backup", db.profileBackups.Mine[1].settings.nameAlwaysYourTarget == false)
Check("...a shared code from before: off", (function() local s = {} ns.TargetNameOffForImport(s) return s.nameAlwaysYourTarget == false end)())
Check("the update marked done", db.targetNameDefaultV1 == true)
db.nameAlwaysYourTarget = true
ns.RunMigrations()
Check("turned on after the update: stays", db.nameAlwaysYourTarget == true)
Check("Cinema's base reads on", ns.RawProfileBase("Cinema").nameAlwaysYourTarget == true)
Check("another built-in's base reads on", ns.RawProfileBase("Balanced").nameAlwaysYourTarget == true)

-- An older player whose once-only Cinema step hasn't run: it reads the old defaults too.
CinematicDB = { profile = "Balanced", liveProfile = "Balanced", plateNameFriendsV2 = true, profiles = {} }
local old = dofile("Tools/offline/load.lua")("forever", arg and arg[1])
Check("the old Cinema step (not run yet) leaves a non-Cinema profile off", old.db.nameAlwaysYourTarget == false,
	tostring(old.db.nameAlwaysYourTarget))

-- A new install: nothing saved, on, left alone.
CinematicDB = nil
local fresh = dofile("Tools/offline/load.lua")("forever", arg and arg[1])
Check("a new install is taken as one", fresh.newInstall == true)
Check("...reads on", fresh.db.nameAlwaysYourTarget == true, tostring(fresh.db.nameAlwaysYourTarget))
Check("...marked done", fresh.db.targetNameDefaultV1 == true)
Check("...a reset profile's base reads on", fresh.ResetBase and fresh.ResetBase().nameAlwaysYourTarget == true)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
