-- Enemy players' names on Always (2026-12-27, the user): the start for new installs and Resets only. A player from before
-- keeps what they had, up while PvP flagged and in battlegrounds (Migrations.lua's enemyNamesAlwaysV1, ns.EnemyNamesForImport),
-- and their own pick. PASS or FAIL.
--   python -I Tools/offline/many.py "enemynamestart forever" "enemynamestart retail" "enemynamestart forever new" "enemynamestart retail new"
-- luacheck: ignore 111 112 113 121 122
local client, new = arg and arg[1] or "forever", arg and arg[2] == "new"
local fails = 0
local function Is(name, now, want)
	if now ~= want then fails = fails + 1 end
	print((now == want and "PASS " or "FAIL ") .. client .. (new and ", new" or "") .. ": " .. name
		.. (now == want and "" or (" (%s, not %s)"):format(tostring(now), tostring(want))))
end
local function Store(always) return { combatFadeDelay = 3, nameAlwaysEnemies = always } end
if not new then
	CinematicDB = Store()
	for key, value in pairs({ profile = "Live", liveProfile = "Live", profileChosen = true,
		profiles = { Live = Store(), Unset = Store(), Picked = Store(true), Wrapped = { settings = Store() } },
		profileResetPoints = { Unset = Store() }, profileBackups = { Unset = { { settings = Store() } } },
		deletedProfiles = { Gone = { backups = { { settings = Store(true) } } } } }) do CinematicDB[key] = value end
	-- (Saved by the version right before this one: every older once-only step done, ours not.)
	local steps = assert(io.open("Migrations.lua", "rb"))
	for key in steps:read("*a"):gmatch("%f[%w]db%.([%a]+V%d+) = true") do
		if key ~= "enemyNamesAlwaysV1" then CinematicDB[key] = true end
	end
	steps:close()
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db, S = ns.db, ns.ShowRow
Is("the default", ns.DEFAULTS.nameAlwaysEnemies, true)
Is("their minions' as they were", ns.DEFAULTS.nameAlwaysEnemyMinions, false)
Is("the update marked done", db.enemyNamesAlwaysV1, true)
Is("no update failed", ns.migrationErrors and table.concat(ns.migrationErrors, "; "), nil)
for _, entry in ipairs(ns.lazySettingsPages) do if entry.name == "Nameplates" then entry.Make("enemynamestart") end end
local function Row() return ns.showPages.Nameplates.lineOf.enemies.rows.names end
-- What the Profiles page's "(changed)" goes by: what they keep from before isn't a change, a new player's own pick is.
local function Changed(key)
	local said, print_ = "", ns.Print
	ns.Print = function(text) said = said .. "\n" .. tostring(text) end
	ns.ProfileChangedDebug()
	ns.Print = print_
	return said:find("\n" .. key .. " = ", 1, true) ~= nil
end
if new then
	Is("a new install: Always", db.nameAlwaysEnemies, true)
	Is("...and the page says so", S.Read(Row()), "always")
	db.nameAlwaysEnemies = false
	Is("...turned off: a change", Changed("nameAlwaysEnemies"), true)
	db.nameAlwaysEnemies = true
else
	local yards = db.plateNearYards
	db.plateNearYards = 30
	Is("kept from before: no change of theirs", Changed("nameAlwaysEnemies") or Changed("plateNearYards"), false)
	db.plateNearYards = 25
	Is("...another distance: one", Changed("plateNearYards"), true)
	db.plateNearYards = yards
	Is("live: as it was", db.nameAlwaysEnemies, false)
	Is("...the page says when, as before", S.Read(Row()), "when")
	Is("...PvP and battlegrounds still ticked", db.nameInPvPEnemies and db.nameInBGsEnemies, true)
	Is("a profile that says nothing", db.profiles.Unset.nameAlwaysEnemies, false)
	Is("...in a wrapped copy", db.profiles.Wrapped.settings.nameAlwaysEnemies, false)
	Is("a pick of their own", db.profiles.Picked.nameAlwaysEnemies, true)
	Is("a reset point: what they saved", db.profileResetPoints.Unset.nameAlwaysEnemies, false)
	Is("a backup", db.profileBackups.Unset[1].settings.nameAlwaysEnemies, false)
	Is("a deleted profile's backup, its own pick", db.deletedProfiles.Gone.backups[1].settings.nameAlwaysEnemies, true)
	db.nameAlwaysEnemies = true
	ns.RunMigrations()
	Is("Always picked after the update: stays", db.nameAlwaysEnemies, true)
	db.nameAlwaysEnemies = false
	ns.SwitchProfileLayout = function() end -- (no Edit Mode here)
	ns.ResetProfile()
	Is("a Reset brings Always", db.nameAlwaysEnemies, true)
end
local function Read(since, always)
	local settings = Store(always)
	settings.styleFont = "x"
	return ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = settings })).settings.nameAlwaysEnemies
end
Is("a code from before: as it was", Read(20270123), false)
Is("...its own pick", Read(20270123, true), true)
Is("a code from now: nothing filled in", Read(20270124), nil)
print(fails == 0 and "ALL PASS" or fails .. " FAIL")
os.exit(fails == 0 and 0 or 1)
