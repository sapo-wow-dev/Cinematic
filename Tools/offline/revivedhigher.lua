-- Vitality restored starts higher (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/revivedhigher.lua < /dev/null
-- The Revived card starts Move up 15% (Cards.lua, 2026-12-23); the other cards on its Victory
-- style stay in the middle. A player from before keeps the middle (Migrations.lua's
-- revivedHigherKeptV1): saved settings and saved profiles get 0 where not set (or "default"),
-- a pick of theirs stays, a reset point is left, once; a new install gets the higher one.
-- Says PASS or FAIL per check.
-- (Optional first argument: another .toc to load, to run it on older code.)
-- luacheck: push ignore 111 112 113
CinematicDB = {
	profile = "Cinema", liveProfile = "Cinema", combatOnEnter = true, plateNameFriendsV2 = true,
	profiles = { Mine = { combatOnEnter = true }, Theirs = { cardOffsetY_revived = 0.3 },
		Dflt = { cardOffsetY_revived = "default" } },
	profileResetPoints = { Cinema = { combatOnEnter = true } },
}
-- luacheck: pop
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1])

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local db = ns.db
Check("the new default is 15%", ns.DEFAULTS.cardOffsetY_revived == 0.15, tostring(ns.DEFAULTS.cardOffsetY_revived))
Check("not taken for a new install", ns.newInstall ~= true, tostring(ns.newInstall))
Check("player from before: keeps the middle", db.cardOffsetY_revived == 0, tostring(db.cardOffsetY_revived))
Check("...as shown", ns.CardValue("revived", "OffsetY") == 0, tostring(ns.CardValue("revived", "OffsetY")))
Check("...a saved profile", db.profiles.Mine.cardOffsetY_revived == 0, tostring(db.profiles.Mine.cardOffsetY_revived))
Check("...a profile's \"default\"", db.profiles.Dflt.cardOffsetY_revived == 0, tostring(db.profiles.Dflt.cardOffsetY_revived))
Check("...a pick of theirs stays", db.profiles.Theirs.cardOffsetY_revived == 0.3)
Check("...a reset point is left (its Reset brings the new one)", db.profileResetPoints.Cinema.cardOffsetY_revived == nil)
Check("...marked done", db.revivedHigherKeptV1 == true)
Check("...Felled stays in the middle", ns.CardValue("felled", "OffsetY") == 0, tostring(ns.CardValue("felled", "OffsetY")))
Check("...Boss down too", ns.CardValue("bossDown", "OffsetY") == 0, tostring(ns.CardValue("bossDown", "OffsetY")))

-- Runs once: a later pick of the player's (back to the default) isn't put back to 0.
db.cardOffsetY_revived = nil
ns.RunMigrations()
Check("runs once", db.cardOffsetY_revived == nil, tostring(db.cardOffsetY_revived))
-- (Core.lua fills a key still unset from the defaults after the updates: done here by hand.)
db.cardOffsetY_revived = ns.DEFAULTS.cardOffsetY_revived
Check("...filled from the defaults: the card starts higher", ns.CardValue("revived", "OffsetY") == 0.15,
	tostring(ns.CardValue("revived", "OffsetY")))

-- A new install writes nothing and gets the higher one.
db.cardOffsetY_revived, db.revivedHigherKeptV1, ns.newInstall = nil, nil, true
ns.RunMigrations()
Check("new install: nothing written", db.cardOffsetY_revived == nil, tostring(db.cardOffsetY_revived))
Check("...marked done", db.revivedHigherKeptV1 == true)
db.cardOffsetY_revived = ns.DEFAULTS.cardOffsetY_revived
Check("...filled from the defaults: starts higher", ns.CardValue("revived", "OffsetY") == 0.15,
	tostring(ns.CardValue("revived", "OffsetY")))

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
