-- Card own-bar update check (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/cardownbarupdate.lua < /dev/null
-- Ticker, Danger, Triumph and a battleground's result draw no bar of their own with no
-- letterbox up (2026-12-16; where they show: cardnobarmatrix.lua). A player from before keeps the bar of its own
-- (Migrations.lua's cardOwnBarKeptV1): loads with saved settings from before (a saved
-- profile and a reset point too), checks each style's No letterbox is "bar" where it
-- followed the shipped look, a pick of theirs stays, the result card's flag is on, and
-- the update runs once. A new install gets none. Says PASS or FAIL per check.
-- (Optional first argument: another .toc to load, to run it on older code.)
-- luacheck: push ignore 111 112 113
CinematicDB = {
	profile = "Cinema", liveProfile = "Cinema", combatOnEnter = true, plateNameFriendsV2 = true,
	cardLookBarFallback_danger = "screen",
	profiles = { Mine = { combatOnEnter = true }, Theirs = { cardLookBarFallback_ticker = "third" } },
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
local EVENTS = { "attack", "reputation", "collect", "explore", "almost", "step", "profession", "rested",
	"sleepBag", "questProgress", "streak", "bossDown" }
local function Cells(who)
	for _, id in ipairs(EVENTS) do
		print(("CELL cardownbarupdate | %s event=%s: %s"):format(who, id, tostring(ns.CardValue(id, "BarFallback"))))
	end
end
Check("not taken for a new install", ns.newInstall ~= true, tostring(ns.newInstall))
Check("player from before: Ticker keeps its own bar", db.cardLookBarFallback_ticker == "bar", db.cardLookBarFallback_ticker)
Check("...Triumph", db.cardLookBarFallback_triumph == "bar", db.cardLookBarFallback_triumph)
Check("...a pick of theirs stays (Danger: screen)", db.cardLookBarFallback_danger == "screen", db.cardLookBarFallback_danger)
Check("...as shown: an event on Ticker", ns.CardValue("reputation", "BarFallback") == "bar", ns.CardValue("reputation", "BarFallback"))
Check("...Entering combat still not shown", ns.CardValue("combatIn", "BarFallback") == "none", ns.CardValue("combatIn", "BarFallback"))
Check("...the result card's flag", db.cardResultOwnBar == true)
Check("...a saved profile: Danger", db.profiles.Mine.cardLookBarFallback_danger == "bar", db.profiles.Mine.cardLookBarFallback_danger)
Check("...a profile's pick stays (Ticker: third)", db.profiles.Theirs.cardLookBarFallback_ticker == "third",
	db.profiles.Theirs.cardLookBarFallback_ticker)
Check("...a reset point: Triumph", db.profileResetPoints.Cinema.cardLookBarFallback_triumph == "bar",
	db.profileResetPoints.Cinema.cardLookBarFallback_triumph)
Check("the update marked done", db.cardOwnBarKeptV1 == true)
Cells("player from before")
-- (Changed by them after: the update doesn't come back.)
db.cardLookBarFallback_ticker = "third"
ns.RunMigrations()
Check("picked after the update: stays", db.cardLookBarFallback_ticker == "third")

-- A new install: the shipped look, no bar.
for _, key in ipairs({ "cardLookBarFallback_ticker", "cardLookBarFallback_danger", "cardLookBarFallback_triumph" }) do
	db[key] = nil
end
db.cardResultOwnBar, db.cardOwnBarKeptV1, ns.newInstall = nil, nil, true
ns.RunMigrations()
Check("new install: no bar of its own (Ticker)", db.cardLookBarFallback_ticker == nil, db.cardLookBarFallback_ticker)
Check("...no result flag", db.cardResultOwnBar == nil)
Check("...marked done", db.cardOwnBarKeptV1 == true)
Cells("new install")

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
