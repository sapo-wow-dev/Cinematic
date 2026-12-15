-- Name Style's Color by default, the update for players from before
-- (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/namecolourdefault.lua < /dev/null
-- Color by with nothing above it setting one is The game's for a new install and
-- Reset, and How they see you for a player who had Cinematic before it
-- (Migrations.lua's nameColourDefaultV1, plateNameColourDefault "see"): loads
-- with saved settings from before (a saved profile copy, a wrapped one and a
-- reset point too), then checks every row of All names and a kind's row reads
-- How they see you, a row set by hand stays, a name theme's own Color by still
-- wins, and the update runs once. Then a new install reads The game's. Says
-- PASS or FAIL per check. (Optional first argument: another .toc, for older code.)
-- luacheck: push ignore 111 112 113
CinematicDB = {
	profile = "Cinema", liveProfile = "Cinema", plateNameFriendsV2 = true,
	plateNameColour = "inherit",
	profiles = { Mine = { plateNameColour = "inherit" }, Theirs = { plateNameColourDefault = "game" },
		Wrapped = { settings = { plateNameColour = "inherit" } } },
	profileResetPoints = { Cinema = { plateNameColour = "inherit" } },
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
Check("the default is The game's (new installs, Reset)", ns.DEFAULTS.plateNameColourDefault == "game",
	tostring(ns.DEFAULTS.plateNameColourDefault))
Check("player from before: see", db.plateNameColourDefault == "see", tostring(db.plateNameColourDefault))
Check("...All names reads How they see you", ns.NameLookValue(nil, "Colour") == true,
	tostring((ns.NameLookValue(nil, "Colour"))))
Check("...a kind's row too", ns.NameLookValue("Friends", "Colour") == true, tostring((ns.NameLookValue("Friends", "Colour"))))
Check("...in a saved profile copy", db.profiles.Mine.plateNameColourDefault == "see",
	tostring(db.profiles.Mine.plateNameColourDefault))
Check("...in a wrapped profile copy", db.profiles.Wrapped.settings.plateNameColourDefault == "see",
	tostring(db.profiles.Wrapped.settings.plateNameColourDefault))
Check("...a copy that had it set keeps it", db.profiles.Theirs.plateNameColourDefault == "game",
	tostring(db.profiles.Theirs.plateNameColourDefault))
Check("...in a reset point", db.profileResetPoints.Cinema.plateNameColourDefault == "see",
	tostring(db.profileResetPoints.Cinema.plateNameColourDefault))
Check("the update marked done", db.nameColourDefaultV1 == true)
-- (A row set by hand, a name theme's own: still win over the fallback.)
db.nameLookFriendsColour = "class"
Check("...a row set by hand stays", ns.NameLookValue("Friends", "Colour") == "class")
db.nameLookFriendsColour = nil
-- (Chosen again by them after: the update doesn't come back.)
db.plateNameColourDefault = "game"
ns.RunMigrations()
Check("set again after the update: stays", db.plateNameColourDefault == "game")
Check("...then reads The game's", ns.NameLookValue(nil, "Colour") == "game", tostring((ns.NameLookValue(nil, "Colour"))))

-- A new install: nothing saved, marked done and left alone.
CinematicDB = nil
local fresh = dofile("Tools/offline/load.lua")("forever", arg and arg[1])
Check("a new install is taken as one", fresh.newInstall == true, tostring(fresh.newInstall))
Check("...reads The game's", fresh.NameLookValue(nil, "Colour") == "game", tostring((fresh.NameLookValue(nil, "Colour"))))
Check("...friendly players' row too", fresh.NameLookValue("Friends", "Colour") == "game")
Check("...marked done, no see", fresh.db.nameColourDefaultV1 == true and fresh.db.plateNameColourDefault == "game",
	tostring(fresh.db.plateNameColourDefault))

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
