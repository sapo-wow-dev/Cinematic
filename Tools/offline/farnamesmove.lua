-- Far names' old start, 0.8, moved to two thirds for everyone on it (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/farnamesmove.lua [forever|retail] < /dev/null
-- 2026-12-25, the user: "Both clients, far names at two thirds". Migrations.lua (farNamesTwoThirdsV1): the live
-- settings and every kind of saved copy, once; 1, 0.9 and 0.65 were only ever picked, and stay.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
CinematicDB = { profile = "Mine", liveProfile = "Mine", combatOnEnter = true, plateNameFarStep = 0.8,
	profiles = { Mine = { combatOnEnter = true, plateNameFarStep = 0.8 }, Theirs = { plateNameFarStep = 0.9 }, None = {} } }
local ns = dofile("Tools/offline/load.lua")(client)
local fails = 0
local function Check(name, got, want)
	local ok = got == want
	if not ok then fails = fails + 1 end
	print(("%s %s (%s%s)"):format(ok and "PASS" or "FAIL", name, tostring(got), ok and "" or ", wanted " .. tostring(want)))
end
local db = ns.db
Check("the start", ns.DEFAULTS.plateNameFarStep, 0.67)
Check("the update marked done", db.farNamesTwoThirdsV1, true)
Check("the live settings", db.plateNameFarStep, 0.67)
Check("their saved profile", db.profiles.Mine.plateNameFarStep, 0.67)
Check("a profile with a pick of its own keeps it", db.profiles.Theirs.plateNameFarStep, 0.9)
Check("one without: still none", db.profiles.None.plateNameFarStep, nil)

local function Old(value) return { plateNameFarStep = value } end
local function Backup() return { { settings = Old(0.8) } } end
local old = { plateNameFarStep = 0.65, profiles = { c = { settings = Old(0.8) }, d = Old(1) }, profileResetPoints = { a = Old(0.8) },
	profileBackups = { a = Backup() }, deletedProfiles = { { backups = Backup() } } }
ns.FarNamesMove(old)
Check("0.65 live stays", old.plateNameFarStep, 0.65)
Check("a profile's settings", old.profiles.c.settings.plateNameFarStep, 0.67)
Check("Same size stays", old.profiles.d.plateNameFarStep, 1)
Check("a reset point", old.profileResetPoints.a.plateNameFarStep, 0.67)
Check("a backup", old.profileBackups.a[1].settings.plateNameFarStep, 0.67)
Check("a deleted profile's backup", old.deletedProfiles[1].backups[1].settings.plateNameFarStep, 0.67)

db.plateNameFarStep = 0.8
ns.RunMigrations()
Check("80% picked after the update: stays", db.plateNameFarStep, 0.8)
print(fails == 0 and "ALL PASS" or fails .. " FAILED")
if fails > 0 then os.exit(1) end
-- luacheck: pop
