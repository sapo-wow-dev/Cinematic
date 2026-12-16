-- Friendly plates in dungeons and raids Hidden to start with (Nameplates page; dev tool, offline,
-- Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/plateinstancekeep.lua [forever|retail] < /dev/null
-- A new install and a Reset read Hidden; a player from before keeps what they had
-- (Migrations.lua plateInstanceHiddenV1, ns.PlateInstanceKeep): Target where the old base had
-- Target and the setup left it out, what was saved where saved, Cinema's and Shoulder Cam's
-- (Hidden in their base) untouched. (2026-12-16: the first build wrote Target into those two as
-- well; Tools/upgrade-check.py caught it.) Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113
local client = arg and arg[1] or "forever"
local F, N = "plateInstanceFriends", "plateInstanceFriendlyNPCs"
CinematicDB = {
	profile = "Balanced", liveProfile = "Balanced", plateNameFriendsV2 = true, targetNameCinemaV1 = true, plateInstanceModesV1 = true,
	profiles = { Mine = { combatFadeDelay = 3 }, Theirs = { [F] = "always" }, Cinema = { combatFadeDelay = 3 },
		["Shoulder Cam"] = { combatFadeDelay = 3 }, Wrapped = { settings = { combatFadeDelay = 3 } } },
	profileResetPoints = { Balanced = { combatFadeDelay = 3 }, Cinema = { combatFadeDelay = 3 } },
	profileBackups = { Mine = { { settings = { combatFadeDelay = 3 } } } },
	deletedProfiles = { { name = "Gone", time = 1, backups = { { time = 1, settings = { combatFadeDelay = 3 } } } } },
}
-- luacheck: pop
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Both(t, want) return t[F] == want and t[N] == want end

local db = ns.db
ns.SwitchProfileLayout = function() end -- (the stand-in has no Edit Mode)
Check("the default is Hidden", ns.DEFAULTS[F] == "hide" and ns.DEFAULTS[N] == "hide")
Check("not taken for a new install", ns.newInstall ~= true)
Check("player from before: live settings stay Target", Both(db, "target"), tostring(db[F]))
Check("...a saved copy that left them out: Target", Both(db.profiles.Mine, "target"))
Check("...in a wrapped copy", Both(db.profiles.Wrapped.settings, "target"))
Check("...one saved otherwise keeps it", db.profiles.Theirs[F] == "always" and db.profiles.Theirs[N] == "target")
Check("...Cinema's copy follows its base (Hidden)", Both(db.profiles.Cinema, nil), tostring(db.profiles.Cinema[F]))
Check("...Shoulder Cam's too", Both(db.profiles["Shoulder Cam"], nil), tostring(db.profiles["Shoulder Cam"][F]))
Check("...in a reset point", Both(db.profileResetPoints.Balanced, "target"))
Check("...Cinema's reset point follows its base", Both(db.profileResetPoints.Cinema, nil))
Check("...in a backup", Both(db.profileBackups.Mine[1].settings, "target"))
Check("...in a deleted profile's backup", Both(db.deletedProfiles[1].backups[1].settings, "target"))
Check("...a shared code from before: Target",
	(function() local s = {} ns.PlateInstanceTargetForImport(s) return Both(s, "target") end)())
Check("the update marked done", db.plateInstanceHiddenV1 == true)
Check("Cinema's base reads Hidden", Both(ns.RawProfileBase("Cinema"), "hide"))
ns.SetProfile("Cinema")
Check("loading Cinema: Hidden, as before", Both(db, "hide"), tostring(db[F]))
ns.SetProfile("Mine")
Check("loading your own: Target, as before", Both(db, "target"), tostring(db[F]))
db[F] = "always"
ns.RunMigrations()
Check("changed after the update: stays", db[F] == "always")

-- A new install: nothing saved, Hidden, left alone.
CinematicDB = nil
local fresh = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
Check("a new install is taken as one", fresh.newInstall == true)
Check("...reads Hidden", Both(fresh.db, "hide"), tostring(fresh.db[F]))
Check("...marked done", fresh.db.plateInstanceHiddenV1 == true)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
