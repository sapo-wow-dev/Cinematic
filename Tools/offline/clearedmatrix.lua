-- The Dungeon cleared card (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/clearedmatrix.lua [forever|retail] < /dev/null
-- The run it tells of, kept through a death run back, a /reload and a disconnect, new after a reset, another dungeon or a
-- long time away; first clears and best times; its words and lines by the settings; and a player from before keeping
-- VICTORY ACHIEVED with its lines (live, saved profiles, backups, older shared codes). Says PASS or FAIL per check.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local clock, where, journal, finderMap = 1000000, nil, true, false
local timers = {}
CinematicDB = { profile = "Cinema", liveProfile = "Cinema", combatOnEnter = true, plateNameFriendsV2 = true,
	profiles = { Mine = { combatOnEnter = true }, Theirs = { clearedWords = "custom", cardClearedBosses = true } },
	profileResetPoints = { Cinema = { combatOnEnter = true } } }
local PLACES = { mines = { "The Deadmines", "party", 36 }, stocks = { "The Stockade", "party", 34 },
	core = { "Molten Core", "raid", 409 }, gulch = { "Warsong Gulch", "pvp", 489 }, strat = { "Stratholme", "party", 329 }, monastery = { "Scarlet Monastery", "party", 189 },
	thanes = { "Hall of Thanes", "party", 9999 } }
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return clock end
	time = function() return clock end
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	INSTANCE_RESET_SUCCESS = "%s has been reset."
	IsInInstance = function() return where ~= nil, where and PLACES[where][2] or "none" end
	GetInstanceInfo = function()
		if where then return PLACES[where][1], PLACES[where][2], 1, "Normal", 5, 0, false, PLACES[where][3] end
		return "Westfall", "none", 0, "", 0, 0, false, 0
	end
	C_Map.GetBestMapForUnit = function() return 291 end
	EJ_GetInstanceForMap = function() return journal and not finderMap and 63 or 0 end
	C_EncounterJournal = C_EncounterJournal or {}
	C_EncounterJournal.GetInstanceForGameMap = function() return journal and 63 or nil end
	EJ_SelectInstance = function() end
	EJ_GetCurrentInstance = function() return 0 end
	EJ_GetEncounterInfoByIndex = function(i) if i <= 3 then return "Boss " .. i, "", i, 0, "", 0, 100 + i end end
end)
local fails = 0
local function Check(name, got, want)
	local ok = got == want
	if not ok then fails = fails + 1 end
	print(("%s %s (%s%s)"):format(ok and "PASS" or "FAIL", name, tostring(got), ok and "" or ", wanted " .. tostring(want)))
end
local db = ns.db

-- 1: a player from before.
Check("from before: VICTORY ACHIEVED kept", db.clearedWords, "victory")
Check("...no bosses", db.cardClearedBosses, false)
Check("...time and deaths", db.cardClearedTime and db.cardClearedDeaths, true)
Check("...a saved profile", db.profiles.Mine.clearedWords, "victory")
Check("...its bosses", db.profiles.Mine.cardClearedBosses, false)
Check("...a pick stays", db.profiles.Theirs.clearedWords .. tostring(db.profiles.Theirs.cardClearedBosses), "customtrue")
Check("...a reset point left", db.profileResetPoints.Cinema.clearedWords, nil)
Check("the start: the dungeon's name", ns.DEFAULTS.clearedWords, "name")
local old = { profileBackups = { a = { { settings = {} } } }, deletedProfiles = { { backups = { { settings = {} } } } } }
ns.ClearedWordsForOld(old)
Check("...a backup", old.profileBackups.a[1].settings.clearedWords, "victory")
Check("...a deleted profile's backup", old.deletedProfiles[1].backups[1].settings.clearedWords, "victory")
db.clearedWords = nil
ns.RunMigrations()
Check("...once", db.clearedWords, nil)
local function Read(since)
	return ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = { styleFont = "x" } })).settings
end
Check("a code from before", Read(20270125).clearedWords, "victory")
Check("a code from now", Read(20270126).clearedWords, nil)

-- 2: the runs.
db.enabled, db.cards, db.cardClearedOn, db.cardBossDownOn, db.cardSouls_cleared = true, true, true, true, "souls"
local out
ns.Cards.Fire = function(id, card)
	if id ~= "cleared" and id ~= "bossDown" then return end
	out[#out + 1] = id == "bossDown" and "boss" or ("%s | %s | %s"):format(card.meta or "-", card.name, card.sub)
end
local function World(login, reload) wow.Fire("PLAYER_ENTERING_WORLD", login or false, reload or false) end
local function Go(place) where = place; World() end
local function Min(n) clock = clock + n * 60 end
local function Kill(...) for _, n in ipairs({ ... }) do wow.Fire("ENCOUNTER_END", 100 + n, "Boss " .. n, 1, 5, 1) end end
local function Die() wow.Fire("PLAYER_DEAD") end
local function Timers() local list = timers; timers = {}; for _, fn in ipairs(list) do pcall(fn) end end
local function Settings(words, own) -- (a new install's)
	db.clearedWords, db.clearedText = words or "name", own or ""
	db.cardClearedTime, db.cardClearedBosses, db.cardClearedDeaths, db.cardSouls_cleared = true, true, true, "souls"
	wow.Fire("GROUP_LEFT")
end
local function Case(name, want, fn)
	out, where, journal, finderMap = {}, nil, true, false
	ns.chardb.dungeonRun, ns.chardb.dungeonsCleared, ns.chardb.dungeonTimes = nil, nil, nil
	Settings()
	World()
	fn()
	Check(name, table.concat(out, " || "), want)
end
local function Known(seconds) -- (cleared before, in this time)
	ns.chardb.dungeonsCleared, ns.chardb.dungeonTimes = { [36] = true, [409] = true }, { ["36:1"] = seconds, ["409:1"] = seconds }
end
Case("first clear", "boss || boss || First clear | The Deadmines | 34 min · 3 bosses · no deaths", function()
	Go("mines"); Min(34); Kill(1, 2, 3) end)
Case("faster: best time", "Best time | The Deadmines | 20 min · 3 bosses · 1 death", function()
	Known(1800); Go("mines"); Kill(1, 2); out = {}; Die(); Min(20); Kill(3) end)
Case("slower: cleared", "Cleared | The Deadmines | 40 min · 3 bosses · 2 deaths", function()
	Known(1800); Go("mines"); Kill(1, 2); out = {}; Die(); Die(); Min(40); Kill(3) end)
Case("bosses skipped, faster: no best time", "Cleared | The Deadmines | 5 min · 1 of 3 bosses · no deaths", function()
	Known(1800); Go("mines"); Min(5); Kill(3) end)
Case("...and not kept as the best", "1800", function()
	Known(1800); Go("mines"); Min(5); Kill(3); out = { tostring(ns.chardb.dungeonTimes["36:1"]) } end)
Case("a boss after the last: its own card", "First clear | The Deadmines | 5 min · 1 of 3 bosses · no deaths || boss", function()
	Go("mines"); Min(5); Kill(3); Kill(2) end)
Case("died, released outside, back in", "First clear | The Deadmines | 35 min · 3 bosses · 1 death", function()
	Go("mines"); Min(30); Kill(1, 2); Die(); Go(nil); Min(1); Go("mines"); Min(4); out = {}; Kill(3) end)
Case("a death outside isn't the dungeon's", "First clear | The Deadmines | 3 min · 3 bosses · no deaths", function()
	Go("mines"); Kill(1, 2); Go(nil); Die(); Min(3); Go("mines"); out = {}; Kill(3) end)
Case("a /reload", "First clear | The Deadmines | 30 min · 3 bosses · 1 death", function()
	Go("mines"); Kill(1, 2); Die(); Min(25); wow.Fire("PLAYER_LOGOUT"); World(false, true); Min(5); out = {}; Kill(3) end)
Case("a disconnect, back in 5 min", "First clear | The Deadmines | 30 min · 3 bosses · no deaths", function()
	Go("mines"); Kill(1, 2); Min(20); wow.Fire("PLAYER_LOGOUT"); Min(5); World(true); Min(5); out = {}; Kill(3) end)
Case("the game crashed: what isn't known left out", "First clear | The Deadmines | ", function()
	Go("mines"); Kill(1, 2); Min(20); World(true); Min(5); out = {}; Kill(3) end)
Case("...no best time from it", "nil", function()
	Known(nil); Go("mines"); World(true); Min(1); Kill(1, 2, 3); out = { tostring(ns.chardb.dungeonTimes["36:1"]) } end)
Case("a floor's loading screen", "First clear | The Deadmines | 10 min · 3 bosses · no deaths", function()
	Go("mines"); Min(5); Kill(1, 2); World(); Min(5); out = {}; Kill(3) end)
Case("20 min away: a new run, its bosses not said", "First clear | The Deadmines | 4 min · no deaths", function()
	Go("mines"); Kill(1, 2); Go(nil); Min(20); Go("mines"); Min(4); out = {}; Kill(3) end)
Case("reset outside: a new run", "First clear | The Deadmines | 4 min · 1 of 3 bosses · no deaths", function()
	Go("mines"); Kill(1, 2); Die(); Go(nil); wow.Fire("CHAT_MSG_SYSTEM", "The Deadmines has been reset."); Go("mines")
	Min(4); out = {}; Kill(3) end)
Case("another's reset: the same run", "First clear | The Deadmines | 4 min · 3 bosses · no deaths", function()
	Go("mines"); Kill(1, 2); Go(nil); wow.Fire("CHAT_MSG_SYSTEM", "The Stockade has been reset."); Go("mines")
	Min(4); out = {}; Kill(3) end)
Case("left the group, back in: a new run", "First clear | The Deadmines | 4 min · no deaths", function()
	Go("mines"); Min(20); Die(); wow.Fire("GROUP_LEFT"); Go(nil); Go("mines"); Min(4); Kill(3) end)
Case("again after a clear", "Best time | The Deadmines | 4 min · 3 bosses · no deaths", function()
	Go("mines"); Die(); Min(9); Kill(1, 2, 3); Go(nil); Go("mines"); Min(4); Kill(1, 2); out = {}; Kill(3) end)
Case("another dungeon between", "First clear | The Stockade | 6 min · 3 bosses · no deaths", function()
	Go("mines"); Die(); Min(9); Go(nil); Go("stocks"); Min(6); Kill(1, 2); out = {}; Kill(3) end)
Case("a battleground between", "First clear | The Deadmines | 9 min · 3 bosses · no deaths", function()
	Go("mines"); Kill(1, 2); Go("gulch"); Die(); Min(9); Go("mines"); out = {}; Kill(3) end)
Case("a raid's last evening: fewer bosses not said", "Cleared | Molten Core | 30 min · no deaths", function()
	Known(60); Go("core"); Min(30); Kill(3) end)
Case("known by the dungeon, not the map", "First clear | The Deadmines | 8 min · 1 of 3 bosses · no deaths", function()
	finderMap = true; Go("mines"); Min(8); Kill(3) end)
Case("not in the Journal", "boss", function() journal = false; Go("mines"); Kill(3) end)
Case("...the finder says it's done", "First clear | The Deadmines | 8 min · 2 bosses · no deaths", function()
	journal = false; Go("mines"); Min(8); Kill(1, 2); out, timers = {}, {}; wow.Fire("LFG_COMPLETION_REWARD"); Timers() end)
Case("...and one card with the last boss's", "First clear | The Deadmines | 8 min · 1 of 3 bosses · no deaths", function()
	Go("mines"); Min(8); timers = {}; wow.Fire("LFG_COMPLETION_REWARD"); Kill(3); Timers() end)
-- (The Journal empty, as on Forever: the last boss from our own list.)
local function End(...) for _, id in ipairs({ ... }) do wow.Fire("ENCOUNTER_END", id, "Boss", 1, 5, 1) end end
local function Listed(name, want, fn) Case("our list: " .. name, want, function() journal = false; fn() end) end
Listed("VanCleef", "boss || First clear | The Deadmines | 34 min · 2 bosses · no deaths", function() Go("mines"); Min(34); End(161, 167) end)
Listed("one boss that isn't last", "boss", function() Go("mines"); End(161) end)
Listed("another dungeon's last boss", "boss", function() Go("mines"); End(592) end)
Listed("a dungeon not in it", "boss", function() Go("thanes"); End(167) end)
Listed("quicker, as many bosses: best time", "Best time | The Deadmines | 20 min · 2 bosses · no deaths", function()
	Go("mines"); Min(30); End(161, 167); Go(nil); Go("mines"); Min(20); End(161); out = {}; End(167) end)
Listed("quicker, fewer bosses: no best time", "Cleared | The Deadmines | 5 min · 1 boss · no deaths", function()
	Go("mines"); Min(30); End(161, 167); Go(nil); Go("mines"); Min(5); out = {}; End(167) end)
Listed("...and slower with as many after: none", "Cleared | The Deadmines | 31 min · 2 bosses · no deaths", function()
	Go("mines"); Min(30); End(161, 167); Go(nil); Go("mines"); Min(5); End(167); Go(nil); Go("mines"); Min(31); End(161); out = {}; End(167) end)
Listed("a wing's first clear is its own", "First clear | Scarlet Monastery | 9 min · 1 boss · no deaths", function()
	Go("monastery"); Min(8); End(447); Go(nil); Go("monastery"); Min(9); out = {}; End(448) end)
Listed("both wings in one go: a card each",
	"First clear | Stratholme | 20 min · 1 boss · no deaths || First clear | Stratholme | 45 min · 2 bosses · no deaths", function()
	Go("strat"); Min(20); End(478); Min(25); End(484) end)
Listed("...the second's time not kept", "nil", function()
	Go("strat"); Min(20); End(478); Min(25); End(484); out = { tostring(ns.chardb.dungeonTimes["329/484:1"]) } end)
Listed("its end told twice: one card", "First clear | The Deadmines | 5 min · 1 boss · no deaths || boss", function()
	Go("mines"); Min(5); End(167); End(167) end)
Listed("a crash: no numbers", "First clear | The Deadmines | ", function() Go("mines"); World(true); Min(5); End(167) end)
Case("our list left alone where the Journal knows", "boss", function() Go("mines"); End(167) end)
Case("a wipe: nothing", "", function() Go("mines"); wow.Fire("ENCOUNTER_END", 103, "Boss 3", 1, 5, 0) end)
Case("its card off: the boss's", "boss", function()
	db.cardClearedOn = false; Go("mines"); Kill(3); db.cardClearedOn = true end)

-- 3: its words and lines.
local RUN = { name = "The Deadmines", seconds = 2040, deaths = 1, down = 5, count = 5, record = "first" }
local function Said(card) return ("%s | %s | %s"):format(card.meta or "-", card.name, card.sub) end
local function Look(card) return ("%s %s %s"):format(tostring(card.look.combatStyle), tostring(card.look.combatCaps),
	tostring(card.look.combatOffsetY)) end
Settings()
local card = ns.ClearedCard(RUN)
Check("the name's banner", Look(card), "banner true 0.15")
db.cardOffsetY = 0.3
Check("...moved by you", Look(card), "banner true 0.3")
db.cardOffsetY = 0
Settings("custom", " RUN COMPLETE ")
Check("custom words", Said(ns.ClearedCard(RUN)), "First clear | RUN COMPLETE | The Deadmines · 34 min · 5 bosses · 1 death")
Settings("custom", "  ")
Check("...left empty: the name", Said(ns.ClearedCard(RUN)), "First clear | The Deadmines | 34 min · 5 bosses · 1 death")
Settings("victory")
db.cardClearedBosses = false
card = ns.ClearedCard(RUN)
Check("from before: as it was", Said(card), "- | VICTORY ACHIEVED | The Deadmines · 34 min · 1 death")
Check("...where it was", Look(card), "banner false 0")
db.cardSouls_cleared = "usual"
Check("from before, its card: as it was", Said(ns.ClearedCard(RUN)), "Cleared | The Deadmines | 34 min · 1 death")
Settings()
db.cardSouls_cleared = "usual"
card = ns.ClearedCard(RUN)
Check("its card", Said(card), "First clear | The Deadmines | 34 min · 5 bosses · 1 death")
Check("...its own look", card.look, nil)
Settings()
db.cardClearedTime, db.cardClearedBosses, db.cardClearedDeaths = false, false, false
Check("all its lines off", Said(ns.ClearedCard(RUN)), "First clear | The Deadmines | ")
print(fails == 0 and "all passed" or fails .. " FAILED")
if fails > 0 then os.exit(1) end
