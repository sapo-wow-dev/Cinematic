-- Names' Flight masters, Innkeepers, Bankers and Stable masters ticked for new installs and Resets only (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/servicekindsdefault.lua [forever|retail] < /dev/null
-- 2026-12-25, the user: an innkeeper showed nothing till targeted. Before: unticked.
-- Migrations.lua (serviceKindsOldV1) writes them off where unset into a player's settings, saved copies and
-- backups, not for a new install. A share code from before 20261226 gets them off where it has none. Once.
-- Says PASS or FAIL per check.

-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local KEYS = { "nameServiceFlight", "nameServiceInn", "nameServiceBank", "nameServiceStable" }
local INN = "nameServiceInn"
local live = { profile = "Mine", liveProfile = "Mine", combatOnEnter = true,
	profiles = { Mine = { combatOnEnter = true }, Theirs = { [INN] = true } } }
for _, key in ipairs(KEYS) do live[key] = false end
CinematicDB = live
local ns = dofile("Tools/offline/load.lua")(client)

local fails = 0
local function Check(name, got, want)
	local ok = got == want
	if not ok then fails = fails + 1 end
	print(("%s %s (%s%s)"):format(ok and "PASS" or "FAIL", name, tostring(got), ok and "" or ", wanted " .. tostring(want)))
end
-- (All four at once: "false false false false".)
local function Four(settings)
	local out = {}
	for i, key in ipairs(KEYS) do out[i] = tostring(settings[key]) end
	return table.concat(out, " ")
end
local OFF, ON, UNSET = "false false false false", "true true true true", "nil nil nil nil"
local db = ns.db

-- 1: the defaults, and a player from before.
Check("the defaults: ticked", Four(ns.DEFAULTS), ON)
Check("Other titles and Quest givers: still not", ns.DEFAULTS.nameServiceOther or ns.DEFAULTS.nameServiceQuest, false)
Check("not taken for a new install", ns.newInstall and true or false, false)
Check("the update marked done", db.serviceKindsOldV1, true)
Check("their settings as they were", Four(db), OFF)
Check("their saved profile's", Four(db.profiles.Mine), OFF)
Check("a profile with Innkeepers ticked keeps it", Four(db.profiles.Theirs), "false true false false")

-- 2: every kind of saved copy.
local function Backup() return { { settings = {} } } end
local old = { profiles = { a = {}, c = { settings = {} } }, profileResetPoints = { a = {} },
	profileBackups = { a = Backup() }, deletedProfiles = { { backups = Backup() } } }
ns.ServiceKindsKeepOld(old)
Check("live, unset", Four(old), OFF)
Check("a profile", Four(old.profiles.a), OFF)
Check("a profile's settings", Four(old.profiles.c.settings), OFF)
Check("a reset point", Four(old.profileResetPoints.a), OFF)
Check("a backup", Four(old.profileBackups.a[1].settings), OFF)
Check("a deleted profile's backup", Four(old.deletedProfiles[1].backups[1].settings), OFF)

-- 3: ticked after the update: stays.
db[INN] = true
ns.RunMigrations()
Check("ticked after the update: stays", db[INN], true)

-- 4: a share code from before, and one from now.
local function Read(since, settings)
	settings.styleFont = "x"
	return ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = settings })).settings
end
Check("a code from before", Four(Read(20261225, {})), OFF)
Check("...its own tick kept", Four(Read(20261225, { [INN] = true })), "false true false false")
Check("a code from now: as the default", Four(Read(20261226, {})), UNSET)

-- 5: a new install.
CinematicDB = nil
local fresh = dofile("Tools/offline/load.lua")(client)
Check("a new install: ticked", Four(fresh.db), ON)
Check("...the update marked done", fresh.db.serviceKindsOldV1, true)
-- luacheck: pop

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
