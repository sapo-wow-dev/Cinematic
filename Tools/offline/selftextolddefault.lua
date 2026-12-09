-- Text on You's new defaults kept off players from before (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/selftextolddefault.lua < /dev/null
-- 2026-12-09 (53e3ccfd): Side, Motion and Merge repeats start as Over you,
-- The game's and off (before: Free side, Up, Merge on). The user, 2026-12-09:
-- "Keep old for existing". Their live settings hold the old ones already; a
-- saved profile holds only what differed from its base, so Migrations.lua
-- (selfTextOldV1) writes the old values where unset into their settings and
-- every saved copy (a built-in's too, unless its base sets them otherwise),
-- not reset points nor backups (a Reset brings the new ones), not a new
-- install, and with Style left out only once it's back. Once. Says PASS or
-- FAIL per check. (Fix card Tools/audits/2026-12-09-self-text-old-defaults.md.)
-- (Optional first argument: another .toc to load, to run it on older code.)

-- luacheck: push ignore 111 112 113 121 122 212
-- (A player from before: on their own profile, a copy that picked Split, the
-- Subtle built-in's copy, a reset point and a backup. Their live settings hold
-- the old defaults, written at their last login.)
CinematicDB = {
	profile = "Mine", liveProfile = "Mine", combatOnEnter = true, plateNameFriendsV2 = true,
	selfTextSide = "free", selfTextMotion = "up", selfTextMerge = true,
	profiles = { Mine = { combatOnEnter = true }, Theirs = { selfTextSide = "split" },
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
local OLD = { selfTextSide = "free", selfTextMotion = "up", selfTextMerge = true }
local NEW = { selfTextSide = "over", selfTextMotion = "game", selfTextMerge = false }
local function Shows(t)
	return ("%s/%s/%s"):format(tostring(t.selfTextSide), tostring(t.selfTextMotion), tostring(t.selfTextMerge))
end

-- 1: the new defaults, for a new install and a Reset.
for key, value in pairs(NEW) do
	Check(key .. " starts as " .. tostring(value) .. " (DEFAULTS)", ns.DEFAULTS[key] == value, tostring(ns.DEFAULTS[key]))
end

-- 2: the update, on a player from before.
Check("not taken for a new install", ns.newInstall ~= true, tostring(ns.newInstall))
Check("Subtle is a built-in here", ns.IsBuiltinProfile("Subtle"))
for key, old in pairs(OLD) do
	Check(key .. ": their settings keep it", db[key] == old, tostring(db[key]))
	Check(key .. ": ...their own profile's copy", db.profiles.Mine[key] == old, tostring(db.profiles.Mine[key]))
	Check(key .. ": ...a built-in's copy (Subtle)", db.profiles.Subtle[key] == old, tostring(db.profiles.Subtle[key]))
	Check(key .. ": ...not a reset point", db.profileResetPoints.Mine[key] == nil,
		tostring(db.profileResetPoints.Mine[key]))
	Check(key .. ": ...not a backup", db.profileBackups.Mine[1].settings[key] == nil,
		tostring(db.profileBackups.Mine[1].settings[key]))
end
Check("a copy that picked Split keeps it", db.profiles.Theirs.selfTextSide == "split")
Check("...its others the old ones", db.profiles.Theirs.selfTextMotion == "up" and db.profiles.Theirs.selfTextMerge == true)
Check("Theirs, loaded, is as before", Shows(ns.ProfileSettings("Theirs")) == "split/up/true",
	Shows(ns.ProfileSettings("Theirs")))
Check("the defaults the new ones after the update", Shows(ns.DEFAULTS) == "over/game/false", Shows(ns.DEFAULTS))
Check("the update marked done", db.selfTextOldV1 == true)
db.selfTextSide = "over"
db.profiles.Mine.selfTextMotion = nil
ns.RunMigrations()
Check("changed after the update: stays", db.selfTextSide == "over" and db.profiles.Mine.selfTextMotion == nil)

-- 3: a Reset brings the new ones (with its reset point from before, then none).
ns.SwitchProfileLayout = function() end
db.selfTextSide, db.selfTextMotion, db.selfTextMerge = "free", "up", true
ns.SaveProfile()
ns.ResetProfile()
Check("Reset to a reset point from before: the new ones", Shows(db) == "over/game/false", Shows(db))
db.profileResetPoints.Mine = nil
db.selfTextSide = "lanes"
ns.SaveProfile()
ns.ResetProfile()
Check("Reset with no reset point: the new ones", Shows(db) == "over/game/false", Shows(db))

-- 4: Style left out (a stand-in: its three defaults taken away): not done,
-- nothing written; done once it's back, the settings unset then too.
db.selfTextOldV1, db.profiles.Later = nil, {}
db.selfTextSide = nil
local kept = {}
for key in pairs(OLD) do kept[key], ns.DEFAULTS[key] = ns.DEFAULTS[key], nil end
ns.RunMigrations()
Check("Style left out: not done", db.selfTextOldV1 == nil)
Check("...nothing written", Shows(db.profiles.Later) == "nil/nil/nil" and db.selfTextSide == nil, Shows(db.profiles.Later))
for key, value in pairs(kept) do ns.DEFAULTS[key] = value end
ns.RunMigrations()
Check("Style back: done", db.selfTextOldV1 == true)
Check("...the copy from before gets the old ones", Shows(db.profiles.Later) == "free/up/true", Shows(db.profiles.Later))
Check("...the settings unset get the old Side", db.selfTextSide == "free", tostring(db.selfTextSide))

-- 5: a new install (or Reset addon): done, nothing written, even with Style left out.
db.selfTextOldV1, db.profiles.Fresh = nil, {}
ns.newInstall = true
for key in pairs(OLD) do ns.DEFAULTS[key] = nil end
ns.RunMigrations()
for key, value in pairs(kept) do ns.DEFAULTS[key] = value end
ns.newInstall = false
Check("a new install: done", db.selfTextOldV1 == true)
Check("...nothing written", Shows(db.profiles.Fresh) == "nil/nil/nil", Shows(db.profiles.Fresh))

-- 6: a built-in whose base sets one otherwise (none today: a stand-in base
-- with Side Lanes for Cinema): that one left to its base, the others old.
do
	local raw = ns.RawProfileBase
	ns.RawProfileBase = function(name, over)
		local base = raw(name, over)
		if name == "Cinema" then base.selfTextSide = "lanes" end
		return base
	end
	local pretend = { profile = "Mine", profiles = { Cinema = {} } }
	ns.SelfTextOldForOld(pretend)
	ns.RawProfileBase = raw
	Check("a built-in's base set otherwise: left to it", pretend.profiles.Cinema.selfTextSide == nil
		and pretend.profiles.Cinema.selfTextMotion == "up", Shows(pretend.profiles.Cinema))
end

-- 7: the old base handed in, ns.DEFAULTS never changed while it works.
do
	local raw, seen = ns.RawProfileBase, {}
	ns.RawProfileBase = function(...)
		seen[#seen + 1] = Shows(ns.DEFAULTS)
		return raw(...)
	end
	ns.SelfTextOldForOld({ profile = "Mine", profiles = { Mine = {}, Cinema = {} } })
	ns.RawProfileBase = raw
	local changed = false
	for _, value in ipairs(seen) do changed = changed or value ~= "over/game/false" end
	Check("ns.DEFAULTS unchanged while it works", #seen > 0 and not changed, table.concat(seen, ","))
end

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
