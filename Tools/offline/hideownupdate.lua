-- Chat's Hide your messages, the update for players from before
-- (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/hideownupdate.lua < /dev/null
-- The tick is off for a new install and Reset, and stays on for a player who
-- had Cinematic before it (Migrations.lua's hideOwnOnV1): loads with saved
-- settings from before (saved profile copies and a reset point too), then
-- checks it's on in each, a copy that had it off keeps it off, and the
-- update runs once. Says PASS or FAIL per check.
-- (Optional first argument: another .toc, for older code.)
-- luacheck: push ignore 111 112 113
CinematicDB = {
	profile = "Cinema", liveProfile = "Cinema", handleChat = true, plateNameFriendsV2 = true,
	profiles = { Mine = { handleChat = true }, Theirs = { chatHideOwn = false },
		Wrapped = { settings = { handleChat = true } } },
	profileResetPoints = { Cinema = { handleChat = true } },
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
Check("the default is off (new installs, Reset)", ns.DEFAULTS.chatHideOwn == false,
	tostring(ns.DEFAULTS.chatHideOwn))
Check("its exception's default unchanged (on)", ns.DEFAULTS.chatOwnNoBubble == true)
Check("player from before: on", db.chatHideOwn == true, tostring(db.chatHideOwn))
Check("...in a saved profile copy", db.profiles.Mine.chatHideOwn == true, tostring(db.profiles.Mine.chatHideOwn))
Check("...in a wrapped profile copy", db.profiles.Wrapped.settings.chatHideOwn == true,
	tostring(db.profiles.Wrapped.settings.chatHideOwn))
Check("...a copy that had it off keeps it off", db.profiles.Theirs.chatHideOwn == false,
	tostring(db.profiles.Theirs.chatHideOwn))
Check("...in a reset point", db.profileResetPoints.Cinema.chatHideOwn == true,
	tostring(db.profileResetPoints.Cinema.chatHideOwn))
Check("the update marked done", db.hideOwnOnV1 == true)
-- (Unticked by them after: the update doesn't come back.)
db.chatHideOwn = false
ns.RunMigrations()
Check("unticked after the update: stays off", db.chatHideOwn == false)

-- A new install: the update leaves it at the default.
local fresh = {}
local newInstall = ns.newInstall
ns.newInstall = true
local realDb = ns.db
ns.db = fresh
ns.RunMigrations()
ns.db, ns.newInstall = realDb, newInstall
Check("new install: left unset (reads the default, off)", fresh.chatHideOwn == nil and fresh.hideOwnOnV1 == true,
	tostring(fresh.chatHideOwn))

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
