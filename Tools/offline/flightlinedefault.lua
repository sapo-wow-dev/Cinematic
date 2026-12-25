-- The flight's progress line up the whole way for new installs and Resets only (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/flightlinedefault.lua [forever|retail] < /dev/null
-- 2026-12-25, the user, after a player only found the line by hovering it. Before: its first and last 8 s.
-- Migrations.lua (flightLineEdgesOldV1) writes the 8 where unset into a player's settings, saved copies and
-- backups, not for a new install. A share code from before 20261226 gets it where it has none. Once.
-- Says PASS or FAIL per check.

-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local K = "cardDepartureLineEdges"
CinematicDB = { profile = "Mine", liveProfile = "Mine", combatOnEnter = true, [K] = 8,
	profiles = { Mine = { combatOnEnter = true }, Theirs = { [K] = 0 } } }
local ns = dofile("Tools/offline/load.lua")(client)

local fails = 0
local function Check(name, got, want)
	local ok = got == want
	if not ok then fails = fails + 1 end
	print(("%s %s (%s%s)"):format(ok and "PASS" or "FAIL", name, tostring(got), ok and "" or ", wanted " .. tostring(want)))
end
local db = ns.db

-- 1: the default, and a player from before.
Check("the default: the whole way", ns.DEFAULTS[K], 0)
Check("not taken for a new install", ns.newInstall and true or false, false)
Check("the update marked done", db.flightLineEdgesOldV1, true)
Check("their setting as it was", db[K], 8)
Check("their saved profile's", db.profiles.Mine[K], 8)
Check("a profile already on Off keeps it", db.profiles.Theirs[K], 0)

-- 2: every kind of saved copy.
local function Backup() return { { settings = {} } } end
local old = { profiles = { a = {}, b = { [K] = 3 }, c = { settings = {} } }, profileResetPoints = { a = {} },
	profileBackups = { a = Backup() }, deletedProfiles = { { backups = Backup() } } }
ns.FlightLineEdgesKeepOld(old)
Check("live, unset", old[K], 8)
Check("a profile", old.profiles.a[K], 8)
Check("a profile's own pick", old.profiles.b[K], 3)
Check("a profile's settings", old.profiles.c.settings[K], 8)
Check("a reset point", old.profileResetPoints.a[K], 8)
Check("a backup", old.profileBackups.a[1].settings[K], 8)
Check("a deleted profile's backup", old.deletedProfiles[1].backups[1].settings[K], 8)

-- 3: changed after the update: stays.
db[K] = 5
ns.RunMigrations()
Check("changed after the update: stays", db[K], 5)

-- 4: a share code from before, and one from now.
local function Read(since, settings)
	settings.styleFont = "x"
	return ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = settings })).settings[K]
end
Check("a code from before", Read(20261225, {}), 8)
Check("...its own pick kept", Read(20261225, { [K] = 0 }), 0)
Check("a code from now: as the default", Read(20261226, {}), nil)

-- 5: the line itself, a minute into a two minute flight, the mouse elsewhere.
local line = ns.FlightLineFrame
local alpha
line.SetAlpha = function(_, a) alpha = a end
line.GetWidth = function() return 100 end
line.GetLeft = function() return nil end -- (never hovered)
ns.OnTaxi = function() return true end
ns.FlightDuration = function() return 120, 60 end
ns.CardAllowed = function() return true end
ns.Setting = function() return true end
ns.lastCinematic = true
local function Shown(edges)
	db[K] = edges
	for _ = 1, 40 do line._scripts.OnUpdate(line, 0.1) end
	return alpha
end
db.cardDepartureLine = true
Check("mid-flight at 0: up", Shown(0), 1)
Check("mid-flight at 8: away", Shown(8), 0)

-- 6: a new install.
CinematicDB = nil
local fresh = dofile("Tools/offline/load.lua")(client)
Check("a new install: the whole way", fresh.db[K], 0)
Check("...the update marked done", fresh.db.flightLineEdgesOldV1, true)
-- luacheck: pop

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
