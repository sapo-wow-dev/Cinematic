-- Buff running out's least length and own lists (2026-12-29): who had it on keeps what counted, over a minute and none of
-- New buff's Except; off, it starts as a new install's (Migrations.lua's ns.BuffEndingKeepForImport):
--   python -I Tools/offline/run.py Tools/offline/buffendingkeep.lua [forever|retail] < /dev/null
-- The live settings, saved profiles (their own switch, or their base's), backups, and a shared code's.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client)
local fails, checks = 0, 0
local function Is(got, want, what)
	checks = checks + 1
	if got ~= want then
		fails = fails + 1
		print(("  FAIL %s: got %s, want %s"):format(what, tostring(got), tostring(want)))
	end
end
local START = ns.DEFAULTS.buffPeekIgnore
local KEPT = "Plainsrunning, Violet Flames" -- (of the start's, the ones that could count)
local function Both(store, minutes, never, what)
	Is(store.buffEndingLongMinutes, minutes, what .. ", least length")
	Is(store.buffEndingNever, never, what .. ", Never")
	Is(store.buffEndingAlways, nil, what .. ", Always")
end
local Keep = ns.BuffEndingKeepForImport

local store = { buffEnding = true, buffPeekIgnore = START .. ", Well Fed, 21562" }
Keep(store)
Both(store, 1, KEPT .. ", Well Fed, 21562", "on, with two of their own")
Is(store.buffPeekIgnore, START .. ", Well Fed, 21562", "New buff's Except is left alone")
store = { buffEnding = true }
Keep(store)
Both(store, 1, KEPT, "on, the list as it came")
store = { buffEnding = true, buffPeekIgnore = "" }
Keep(store)
Both(store, 1, "", "on, the list emptied")
store = { buffEnding = false, buffPeekIgnore = "Well Fed" }
Keep(store)
Both(store, nil, nil, "off")
store = {}
Keep(store)
Both(store, nil, nil, "a copy silent on it")
store = {}
Keep(store, { buffEnding = true, buffPeekIgnore = "Well Fed" })
Both(store, 1, "Well Fed", "on by its base")
store = { buffEnding = false }
Keep(store, { buffEnding = true })
Both(store, nil, nil, "off over its base")

-- The step itself: once, everywhere; not for a new install.
local function Save()
	local db = ns.db
	db.buffEndingListsV1, db.buffEnding, db.buffPeekIgnore = nil, true, "Well Fed"
	db.buffEndingLongMinutes, db.buffEndingAlways, db.buffEndingNever = 10, "", ""
	db.profiles = { Mine = { buffEnding = true, buffPeekIgnore = "Thorns" }, Other = { buffEnding = false } }
	db.profileBackups = { Mine = { { settings = { buffEnding = true, buffPeekIgnore = "Song" } } } }
	return db
end
local db = Save()
ns.newInstall = false
ns.RunMigrations()
Is(db.buffEndingLongMinutes, 1, "live, least length")
Is(db.buffEndingNever, "Well Fed", "live, Never")
Is(db.profiles.Mine.buffEndingNever, "Thorns", "a saved profile")
Is(db.profiles.Other.buffEndingLongMinutes, nil, "a saved profile with it off")
Is(db.profileBackups.Mine[1].settings.buffEndingNever, "Song", "a backup")
db.buffEndingLongMinutes, db.buffEndingNever = 20, "Mine now"
ns.RunMigrations()
Is(db.buffEndingLongMinutes, 20, "once: their pick since stays")
Is(db.buffEndingNever, "Mine now", "once: their list since stays")
db = Save()
ns.newInstall = true
ns.RunMigrations()
Is(db.buffEndingLongMinutes, 10, "a new install starts at 10")

print(("buffendingkeep %s: %d checks, %s"):format(client, checks, fails == 0 and "ALL PASS" or fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
