-- Enemy nameplates at any distance (2026-12-27, the user): the start for new installs and Resets only. A player from before
-- keeps 30 yards wherever nothing's said (Migrations.lua's enemyAnyDistanceV1, ns.EnemyDistanceForImport), and their own
-- pick. PASS or FAIL.
--   python -I Tools/offline/many.py "enemyanydistance forever" "enemyanydistance retail" "enemyanydistance forever new" "enemyanydistance retail new"
-- luacheck: ignore 111 112 113 121 122
local client, new = arg and arg[1] or "forever", arg and arg[2] == "new"
local fails = 0
local function Is(name, now, want)
	if now ~= want then fails = fails + 1 end
	print((now == want and "PASS " or "FAIL ") .. client .. (new and ", new" or "") .. ": " .. name
		.. (now == want and "" or (" (%s, not %s)"):format(tostring(now), tostring(want))))
end
local function Store(yards) return { combatFadeDelay = 3, plateNearYards = yards } end
if not new then
	CinematicDB = Store()
	for key, value in pairs({ profile = "Live", liveProfile = "Live", profileChosen = true,
		profiles = { Live = Store(), Unset = Store(), Picked = Store(15), Wrapped = { settings = Store() } },
		profileResetPoints = { Unset = Store() }, profileBackups = { Unset = { { settings = Store() } } },
		deletedProfiles = { Gone = { backups = { { settings = Store(40) } } } } }) do CinematicDB[key] = value end
	-- (Saved by the version right before this one: every older once-only step done, ours not.)
	local steps = assert(io.open("Migrations.lua", "rb"))
	for key in steps:read("*a"):gmatch("%f[%w]db%.([%a]+V%d+) = true") do
		if key ~= "enemyAnyDistanceV1" then CinematicDB[key] = true end
	end
	steps:close()
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
Is("the default", ns.DEFAULTS.plateNearYards, 0)
Is("Smart rows' own 30 yards untouched", ns.NEAR_YARDS, 30)
Is("the update marked done", db.enemyAnyDistanceV1, true)
Is("no update failed", ns.migrationErrors and table.concat(ns.migrationErrors, "; "), nil)
if new then
	Is("a new install starts at any distance", db.plateNearYards, 0)
else
	Is("live: 30 as it was", db.plateNearYards, 30)
	Is("a profile that says nothing", db.profiles.Unset.plateNearYards, 30)
	Is("...in a wrapped copy", db.profiles.Wrapped.settings.plateNearYards, 30)
	Is("a pick of their own", db.profiles.Picked.plateNearYards, 15)
	Is("a reset point: what they saved", db.profileResetPoints.Unset.plateNearYards, 30)
	Is("a backup", db.profileBackups.Unset[1].settings.plateNearYards, 30)
	Is("a deleted profile's backup, its own pick", db.deletedProfiles.Gone.backups[1].settings.plateNearYards, 40)
	db.plateNearYards = 0
	ns.RunMigrations()
	Is("Any picked after the update: stays", db.plateNearYards, 0)
	db.plateNearYards = 30
	ns.SwitchProfileLayout = function() end -- (no Edit Mode here)
	ns.ResetProfile()
	Is("a Reset brings Any", db.plateNearYards, 0)
end
local function Read(since, yards)
	local settings = Store(yards)
	settings.styleFont = "x"
	return ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = settings })).settings.plateNearYards
end
Is("a code from before: 30", Read(20270121), 30)
Is("...its own pick", Read(20270121, 20), 20)
Is("a code from now: nothing filled in", Read(20270122), nil)
print(fails == 0 and "ALL PASS" or fails .. " FAIL")
os.exit(fails == 0 and 0 or 1)
