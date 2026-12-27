-- Two cards start where they were again (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/revivedhigher.lua [forever|retail] < /dev/null
-- Vitality restored starts in the middle, as the other cards on its Victory style, and a finished objective top left
-- (2026-12-26, the user). v2.1.73 and v2.1.74 started Vitality 15% higher, v2.1.50 to v2.1.74 the objective in the
-- middle, for new installs and Resets. A player from before those keeps what they had (revivedHigherKeptV1,
-- questDoneCenterOffV1); one who had them as the start keeps them (cardSpotsKeptV1): live settings, saved profiles,
-- backups, older shared codes. Not reset points: a Reset brings the start. A pick of theirs stays. Once.
-- Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local V, Q = "cardOffsetY_revived", "cardQuestDoneCenter"
CinematicDB = {
	profile = "Cinema", liveProfile = "Cinema", combatOnEnter = true, plateNameFriendsV2 = true,
	profiles = { Mine = { combatOnEnter = true }, Theirs = { [V] = 0.3 }, Dflt = { [V] = "default" } },
	profileResetPoints = { Cinema = { combatOnEnter = true } },
}
local ns = dofile("Tools/offline/load.lua")(client)

local fails = 0
local function Check(name, got, want)
	local ok = got == want
	if not ok then fails = fails + 1 end
	print(("%s %s (%s%s)"):format(ok and "PASS" or "FAIL", name, tostring(got), ok and "" or ", wanted " .. tostring(want)))
end
local function Shown(id) return ns.CardValue(id, "OffsetY") end

-- 1: the start, and a player from before either change.
local db = ns.db
Check("the start: Vitality as its card type", ns.DEFAULTS[V], "default")
Check("the start: a finished objective top left", ns.DEFAULTS[Q], false)
Check("not taken for a new install", ns.newInstall and true or false, false)
Check("player from before: Vitality as its card type", db[V], "default")
Check("...as shown: the middle", Shown("revived"), 0)
Check("...level with Felled", Shown("felled"), 0)
do -- (a player who moved every card, or the Victory style's, keeps that place too)
	local base, look = db.cardOffsetY, db.cardLookOffsetY_victory
	db.cardOffsetY = 0.2
	Check("...with every card moved up 20%: this one too", Shown("revived"), 0.2)
	db.cardLookOffsetY_victory = 0.25
	Check("...with the Victory style moved: as its other cards", Shown("revived"), Shown("felled"))
	db.cardOffsetY, db.cardLookOffsetY_victory = base, look
end
Check("...the objective top left", db[Q], false)
Check("...a saved profile: Vitality", db.profiles.Mine[V], "default")
Check("...a saved profile: the objective", db.profiles.Mine[Q], false)
Check("...a profile's \"default\"", db.profiles.Dflt[V], "default")
Check("...a pick of theirs stays", db.profiles.Theirs[V], 0.3)
Check("...a reset point left: Vitality", db.profileResetPoints.Cinema[V], nil)
Check("...a reset point left: the objective", db.profileResetPoints.Cinema[Q], nil)
Check("...marked done", db.cardSpotsKeptV1, true)

-- 2: every kind of saved copy of a player who had the newer spots as the start.
local function Backup(settings) return { { settings = settings or {} } } end
local had = { [V] = 0.15, [Q] = true, profiles = { a = {}, b = { [V] = 0, [Q] = false }, c = { settings = {} } },
	profileResetPoints = { a = {} }, profileBackups = { a = Backup(), b = Backup({ [V] = "default" }) },
	deletedProfiles = { { backups = Backup() } } }
ns.CardSpotsKeepForOld(had)
local function Both(name, copy, v, q)
	Check(name .. ": Vitality", copy[V], v)
	Check(name .. ": the objective", copy[Q], q)
end
Both("had them, live", had, 0.15, true)
Both("...a profile", had.profiles.a, 0.15, true)
Both("...a profile's own picks", had.profiles.b, 0, false)
Both("...a profile's settings", had.profiles.c.settings, 0.15, true)
Both("...a reset point left", had.profileResetPoints.a, nil, nil)
Both("...a backup", had.profileBackups.a[1].settings, 0.15, true)
Both("...a backup's own pick", had.profileBackups.b[1].settings, "default", true)
Both("...a deleted profile's backup", had.deletedProfiles[1].backups[1].settings, 0.15, true)

-- 3: once. A later Reset or pick isn't put back.
db[V], db[Q] = nil, nil
ns.RunMigrations()
Both("runs once", db, nil, nil)

-- 4: shared codes. ("default" and a number are both values one may hold.)
Check("the word is a value a profile may hold", ns.KnownProfileSetting(V, "default") and true or false, true)
Check("...and a number", ns.KnownProfileSetting(V, 0.15) and true or false, true)
local function Read(since, settings)
	settings.styleFont = "x"
	return ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = settings })).settings
end
Check("a code from before v2.1.73: Vitality as its card type", Read(20261223, {})[V], "default")
Both("a code from v2.1.74", Read(20261225, {}), 0.15, true)
Both("...its own picks kept", Read(20261225, { [V] = 0.3, [Q] = false }), 0.3, false)
Check("...its Settings of its own off: the card type's, as it showed",
	Read(20261225, { ["tabOn:Card:revived:style"] = false })[V], "default")
Both("a code from now: the start", Read(20270121, {}), nil, nil)

-- 5: a real load of a player who installed on v2.1.74, both updates from then done.
CinematicDB = { profile = "Mine", liveProfile = "Mine", combatOnEnter = true, plateNameFriendsV2 = true, [V] = 0.15, [Q] = true,
	revivedHigherKeptV1 = true, questDoneCenterOffV1 = true, ["tabOn:Card:revived:style"] = true,
	profiles = { Mine = { combatOnEnter = true }, Off = { combatOnEnter = true, ["tabOn:Card:revived:style"] = false } } }
ns = dofile("Tools/offline/load.lua")(client)
Both("installed on v2.1.74, live", ns.db, 0.15, true)
Check("...as shown: 15% higher", Shown("revived"), 0.15)
Both("...their other profile", ns.db.profiles.Mine, 0.15, true)
Check("...a profile with its Settings of its own off: the middle, as it showed", ns.db.profiles.Off[V], "default")

-- 6: a new install.
CinematicDB = nil
ns = dofile("Tools/offline/load.lua")(client)
Both("a new install", ns.db, "default", false)
Check("...as shown: the middle", Shown("revived"), 0)
Check("...marked done", ns.db.cardSpotsKeptV1, true)
-- luacheck: pop

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
