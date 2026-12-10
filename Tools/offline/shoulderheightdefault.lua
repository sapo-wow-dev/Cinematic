-- Shoulder Cam's Vertical offset 25% for new installs and Resets only (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/shoulderheightdefault.lua < /dev/null
-- 2026-12-10, the user: "can we make vertical offset default to 25%. only new
-- installs/resets get this". Before: 0 (the setting came 2026-12-09, never
-- released). Migrations.lua (shoulderHeightOldV1) writes 0 where unset into a
-- player's settings and every saved copy, not reset points nor backups (a
-- Reset brings 25%), not a new install. A share code from before 20261210
-- gets 0 where it has none. Once. Says PASS or FAIL per check.
-- (Optional first argument: another .toc to load, to run it on older code.)

-- luacheck: push ignore 111 112 113 121 122 212
-- (A player from a release: no shoulderCamHeight anywhere. Their own profile,
-- a copy that picked 50%, the Subtle built-in's copy, a reset point, a backup.)
CinematicDB = {
	profile = "Mine", liveProfile = "Mine", combatOnEnter = true, plateNameFriendsV2 = true,
	profiles = { Mine = { combatOnEnter = true }, Theirs = { shoulderCamHeight = 0.5 },
		Subtle = { combatOnEnter = true } },
	profileResetPoints = { Mine = { combatOnEnter = true } },
	profileBackups = { Mine = { { time = 1, why = "save", settings = { combatOnEnter = true } } } },
}
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1])
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local db = ns.db
local K = "shoulderCamHeight"

-- 1: the new default, for a new install and a Reset.
Check("starts at 25% (DEFAULTS)", ns.DEFAULTS[K] == 0.25, tostring(ns.DEFAULTS[K]))

-- 2: the update, on a player from before.
Check("not taken for a new install", ns.newInstall ~= true, tostring(ns.newInstall))
Check("their settings keep 0", db[K] == 0, tostring(db[K]))
Check("...their own profile's copy", db.profiles.Mine[K] == 0, tostring(db.profiles.Mine[K]))
Check("...a built-in's copy (Subtle)", db.profiles.Subtle[K] == 0, tostring(db.profiles.Subtle[K]))
Check("...a copy that picked 50% keeps it", db.profiles.Theirs[K] == 0.5, tostring(db.profiles.Theirs[K]))
Check("...not a reset point", db.profileResetPoints.Mine[K] == nil, tostring(db.profileResetPoints.Mine[K]))
Check("...not a backup", db.profileBackups.Mine[1].settings[K] == nil, tostring(db.profileBackups.Mine[1].settings[K]))
-- (The Style hub's Interface pages, on by the old default, are written into
-- both, unlike this: a page dressed there keeps its look after a Reset or a
-- restore. Migrations.lua's ns.StyleGameOffForOld, card 2026-12-10-style-game-off-points.md.)
if ns.DEFAULTS.ufStyle ~= nil then
	Check("a reset point from before: its Style pages on (Unit Frames)", db.profileResetPoints.Mine.ufStyle == true,
		tostring(db.profileResetPoints.Mine.ufStyle))
	Check("...a backup from before too", db.profileBackups.Mine[1].settings.ufStyle == true,
		tostring(db.profileBackups.Mine[1].settings.ufStyle))
	Check("...not Combat Text Style (off before too)", db.profileResetPoints.Mine.combatTextStyle == nil
		and db.profileBackups.Mine[1].settings.combatTextStyle == nil)
end
Check("Mine, loaded, is 0", ns.ProfileSettings("Mine")[K] == 0, tostring(ns.ProfileSettings("Mine")[K]))
Check("the update marked done", db.shoulderHeightOldV1 == true)
db[K] = 0.25
db.profiles.Mine[K] = nil
ns.RunMigrations()
Check("changed after the update: stays", db[K] == 0.25 and db.profiles.Mine[K] == nil)

-- 3: a Reset brings 25% (with its reset point from before, then none).
ns.SwitchProfileLayout = function() end
db[K] = 0
ns.SaveProfile()
ns.ResetProfile()
Check("Reset to a reset point from before: 25%", db[K] == 0.25, tostring(db[K]))
db.profileResetPoints.Mine = nil
db[K] = 0.6
ns.SaveProfile()
ns.ResetProfile()
Check("Reset with no reset point: 25%", db[K] == 0.25, tostring(db[K]))

-- 4: a new install (or Reset addon): done, nothing written.
db.shoulderHeightOldV1, db.profiles.Fresh = nil, {}
ns.newInstall = true
ns.RunMigrations()
ns.newInstall = false
Check("a new install: done", db.shoulderHeightOldV1 == true)
Check("...nothing written", db.profiles.Fresh[K] == nil, tostring(db.profiles.Fresh[K]))

-- 5: a built-in whose base sets it otherwise (none today: a stand-in, 50% for Cinema): left to its base.
do
	local raw = ns.RawProfileBase
	ns.RawProfileBase = function(name, over)
		local base = raw(name, over)
		if name == "Cinema" then base[K] = 0.5 end
		return base
	end
	local pretend = { profile = "Mine", profiles = { Cinema = {}, Mine = {} } }
	ns.ShoulderHeightOldForOld(pretend)
	ns.RawProfileBase = raw
	Check("a built-in's base set otherwise: left to it", pretend.profiles.Cinema[K] == nil, tostring(pretend.profiles.Cinema[K]))
	Check("...the others 0", pretend.profiles.Mine[K] == 0 and pretend[K] == 0, tostring(pretend.profiles.Mine[K]))
end

-- 6: share codes. One from before 20261210 without it: 0. One made now: as is (25% left out = the default).
do
	local old = { combatOnEnter = true }
	ns.ShoulderHeightOldForImport(old)
	Check("a code from before: 0 where it has none", old[K] == 0, tostring(old[K]))
	local picked = { [K] = 0.5 }
	ns.ShoulderHeightOldForImport(picked)
	Check("...its own kept", picked[K] == 0.5, tostring(picked[K]))
	if ns.ShareProfile and ns.ReadSharedProfile then
		local code = ns.ShareProfile(ns.ActiveProfile and ns.ActiveProfile() or "Mine")
		local data = code and ns.ReadSharedProfile(code)
		local got = data and data.settings and data.settings[K]
		Check("a code made now: not given the old 0", got == nil or got == db[K], tostring(got))
	end
end

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
