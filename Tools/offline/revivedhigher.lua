-- Vitality restored starts higher (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/revivedhigher.lua < /dev/null
-- The Revived card starts Move up 15% (Cards.lua, 2026-12-23); the other cards on its Victory
-- style stay in the middle. A player from before keeps what they had (Migrations.lua's
-- revivedHigherKeptV1): saved settings and saved profiles get "default" where not set (it follows
-- the Victory style's Move up, then every card's, as before: the middle unless they moved those),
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
Check("player from before: follows its card type, as before", db.cardOffsetY_revived == "default", tostring(db.cardOffsetY_revived))
Check("...as shown: the middle", ns.CardValue("revived", "OffsetY") == 0, tostring(ns.CardValue("revived", "OffsetY")))
do -- (a player who moved every card, or the Victory style's, keeps that place too)
	local base, look = db.cardOffsetY, db.cardLookOffsetY_victory
	db.cardOffsetY = 0.2
	Check("...with every card moved up 20%: this one too", ns.CardValue("revived", "OffsetY") == ns.CardValue("felled", "OffsetY")
		and ns.CardValue("revived", "OffsetY") == 0.2, tostring(ns.CardValue("revived", "OffsetY")))
	db.cardLookOffsetY_victory = 0.25
	Check("...with the Victory style moved: as its other cards", ns.CardValue("revived", "OffsetY") == ns.CardValue("felled", "OffsetY"),
		tostring(ns.CardValue("revived", "OffsetY")) .. " / " .. tostring(ns.CardValue("felled", "OffsetY")))
	db.cardOffsetY, db.cardLookOffsetY_victory = base, look
end
Check("...a saved profile", db.profiles.Mine.cardOffsetY_revived == "default", tostring(db.profiles.Mine.cardOffsetY_revived))
Check("...a profile's \"default\"", db.profiles.Dflt.cardOffsetY_revived == "default", tostring(db.profiles.Dflt.cardOffsetY_revived))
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

-- A share code or backup: "default" is a value it may hold; one from before the change gets it where unset.
Check("the word is a value a profile may hold", ns.KnownProfileSetting("cardOffsetY_revived", "default") and true or false)
local function Read(since, settings)
	settings.styleFont = "x"
	return ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = settings })).settings.cardOffsetY_revived
end
Check("a code from before: as its card type", Read(20261223, {}) == "default", tostring(Read(20261223, {})))
Check("...its own pick kept", Read(20261223, { cardOffsetY_revived = 0.3 }) == 0.3)
Check("a code from now: the new start", Read(20261224, {}) == nil, tostring(Read(20261224, {})))

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
