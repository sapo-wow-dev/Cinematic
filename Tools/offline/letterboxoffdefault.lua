-- The Letterbox Off to start with (Welcome window, Letterbox page; dev tool, offline, Lua 5.1 via
-- Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/letterboxoffdefault.lua [forever|retail] < /dev/null
-- 2026-12-18, the user: "turn off letterbox by default. new installs/resets only". A new install and
-- a Reset read Off; a player from before keeps it on (Migrations.lua letterboxOffV1,
-- ns.LetterboxOnKeep): on where the setup left it out and its old base had it on, what was saved
-- where saved, a built-in whose modules turn it off (No letterbox) untouched. Says PASS or FAIL.
-- luacheck: push ignore 111 112 113
local client = arg and arg[1] or "forever"
local K = "letterbox"
CinematicDB = {
	profile = "Balanced", liveProfile = "Balanced",
	profiles = { Mine = { combatFadeDelay = 3 }, Theirs = { [K] = false }, Wrapped = { settings = { combatFadeDelay = 3 } } },
	profileResetPoints = { Balanced = { combatFadeDelay = 3 } },
	profileBackups = { Mine = { { settings = { combatFadeDelay = 3 } } } },
	deletedProfiles = { { name = "Gone", time = 1, backups = { { time = 1, settings = { combatFadeDelay = 3 } } } } },
}
-- luacheck: pop
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local db = ns.db
ns.SwitchProfileLayout = function() end -- (the stand-in has no Edit Mode)
-- (Since 2026-12-26 by the page's own switch, letterboxPage, so the page says so; the row's switch starts ready.)
local PAGE = "letterboxPage"
Check("the default is Off", ns.DEFAULTS[PAGE] == false and ns.DEFAULTS[K] == true)
Check("not taken for a new install", ns.newInstall ~= true)
Check("player from before: live settings stay on", db[K] == true and db[PAGE] == true, tostring(db[K]))
Check("...a saved copy that left it out: on", db.profiles.Mine[K] == true)
Check("...in a wrapped copy", db.profiles.Wrapped.settings[K] == true)
Check("...one saved Off keeps it", db.profiles.Theirs[PAGE] == false)
Check("...in a reset point", db.profileResetPoints.Balanced[K] == true)
Check("...in a backup", db.profileBackups.Mine[1].settings[K] == true)
Check("...in a deleted profile's backup", db.deletedProfiles[1].backups[1].settings[K] == true)
Check("...a shared code from before: on",
	(function() local s = {} ns.LetterboxOnForImport(s) return s[K] == true end)())
Check("...a shared code that says Off: Off",
	(function() local s = { [K] = false } ns.LetterboxOnForImport(s) return s[K] == false end)())
Check("the update marked done", db.letterboxOffV1 == true)
db[K] = false
ns.RunMigrations()
Check("turned off after the update: stays", db[K] == false)

-- The Show in row starts as before (shown), whatever the switch starts as: with it "nowhere" the
-- switch on did nothing, bars never came (the user, in game, 2026-12-18).
Check("the Show in row starts shown (quiet places)", ns.LIST_DEFAULTS.quietShow["effect:letterbox"] == true,
	tostring(ns.LIST_DEFAULTS.quietShow["effect:letterbox"]))
Check("...Cinema's row is Always as before", ns.ProfileBase("Cinema").letterboxAlways == true,
	tostring(ns.ProfileBase("Cinema").letterboxAlways))
Check("...and its switch reads the new default, Off", ns.ProfileBase("Cinema")[PAGE] == false,
	tostring(ns.ProfileBase("Cinema")[PAGE]))
Check("...Subtle's too (a module turns bars on)", ns.ProfileBase("Subtle").letterbox ~= nil)

-- A built-in whose modules turn it off had it off by its base: left alone.
local raw = ns.RawProfileBase
ns.RawProfileBase = function(name, over)
	local base = raw(name, over)
	base[K] = false
	return base
end
local settings = {}
ns.LetterboxOnKeep({ liveProfile = "Cinema", profile = "Cinema", profiles = { Cinema = settings } })
Check("a profile whose base had it off: untouched", settings[K] == nil)
ns.RawProfileBase = raw

-- Saved copies of built-ins with every page off had the Letterbox page off: still off, with no key of its own; one
-- with it on and the bars' row off (Balanced) keeps its key (Migrations.lua effectPagesV1).
CinematicDB = { profile = "Balanced", liveProfile = "Balanced", letterboxOffV1 = true, letterbox = false,
	profiles = { ["Blank Slate"] = { combatFadeDelay = 3 }, ["Auto-Hide UI"] = { combatFadeDelay = 3 }, Balanced = { combatFadeDelay = 3 } } }
local old = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
old.SwitchProfileLayout = ns.SwitchProfileLayout
for _, name in ipairs({ "Blank Slate", "Auto-Hide UI" }) do
	local copy = old.db.profiles[name]
	Check(name .. ": the page was off and stays off, its key too", copy[PAGE] == false and not copy.letterboxKeyAlone,
		("page %s, key alone %s"):format(tostring(copy[PAGE]), tostring(copy.letterboxKeyAlone)))
end
Check("Balanced: no bars, its key still works", old.db.profiles.Balanced[PAGE] == false and old.db.profiles.Balanced.letterboxKeyAlone == true)
Check("the defaults are back after it", old.DEFAULTS[PAGE] == false and old.DEFAULTS[K] == true)

-- A new install: nothing saved, Off, left alone.
CinematicDB = nil
local fresh = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
Check("a new install is taken as one", fresh.newInstall == true)
Check("...reads Off", fresh.db[PAGE] == false, tostring(fresh.db[PAGE]))
Check("...marked done", fresh.db.letterboxOffV1 == true)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
