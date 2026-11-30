-- Nearby Dots' Only nodes you can gather, the update for players from before
-- (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/dotgatherupdate.lua < /dev/null
-- On to start for a new install; off for a player who had Cinematic before it
-- (Migrations.lua's dotGatherOffV1, the release review 2026-11-30): loads with
-- saved settings from before (saved profile copies and a reset point too),
-- then checks it's off in each, a copy that had it on keeps it on, and the
-- update runs once. Says PASS or FAIL per check.
-- (Optional first argument: another .toc, for older code.)
-- luacheck: push ignore 111 112 113
CinematicDB = {
	profile = "Cinema", liveProfile = "Cinema", handleMinimap = true, plateNameFriendsV2 = true,
	profiles = { Mine = { handleMinimap = true }, Theirs = { minimapDotGatherOnly = true },
		Wrapped = { settings = { handleMinimap = true } } },
	profileResetPoints = { Cinema = { handleMinimap = true } },
}
-- luacheck: pop
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1])

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local db = ns.db
Check("not taken for a new install", ns.newInstall ~= true, tostring(ns.newInstall))
Check("the default is on (new installs)", ns.DEFAULTS.minimapDotGatherOnly == true,
	tostring(ns.DEFAULTS.minimapDotGatherOnly))
Check("player from before: off", db.minimapDotGatherOnly == false, tostring(db.minimapDotGatherOnly))
Check("...in a saved profile copy", db.profiles.Mine.minimapDotGatherOnly == false,
	tostring(db.profiles.Mine.minimapDotGatherOnly))
Check("...in a wrapped profile copy", db.profiles.Wrapped.settings.minimapDotGatherOnly == false,
	tostring(db.profiles.Wrapped.settings.minimapDotGatherOnly))
Check("...a copy that had it on keeps it on", db.profiles.Theirs.minimapDotGatherOnly == true,
	tostring(db.profiles.Theirs.minimapDotGatherOnly))
Check("...in a reset point", db.profileResetPoints.Cinema.minimapDotGatherOnly == false,
	tostring(db.profileResetPoints.Cinema.minimapDotGatherOnly))
Check("the update marked done", db.dotGatherOffV1 == true)
-- (Ticked by them after: the update doesn't come back.)
db.minimapDotGatherOnly = true
ns.RunMigrations()
Check("ticked after the update: stays on", db.minimapDotGatherOnly == true)

-- A new install: the update leaves it at the default.
local fresh = {}
local newInstall = ns.newInstall
ns.newInstall = true
local realDb = ns.db
ns.db = fresh
ns.RunMigrations()
ns.db, ns.newInstall = realDb, newInstall
Check("new install: left unset (reads the default, on)", fresh.minimapDotGatherOnly == nil
	and fresh.dotGatherOffV1 == true, tostring(fresh.minimapDotGatherOnly))

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
