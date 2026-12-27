-- Every Cards page row on to start with (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/cardsondefault.lua < /dev/null
-- 2026-12-10, the user's screenshot: after the new Welcome every card row on
-- the Cards page was unticked, so turning Card Vision on (off to start with)
-- showed almost nothing. Now every row is on for a new install and a Reset
-- (New zone too, by its own step newZoneOnNewV1: left out of v2.1.50's); a
-- player from before keeps each as it was (Migrations.lua cardsOnNewV1, as
-- discoverOnNewV1). On the
-- stand-in: the defaults, the update on a player from before (their settings,
-- their own profile's copy off where unset, a copy that had a row on kept, a
-- built-in's copy off only where its own modules left it off, a backup off,
-- a reset point untouched, once), a Reset bringing them on, Blank Slate on
-- and Auto-Hide UI off, a share code from before, and Card Vision on showing
-- the rows' cards.
-- Says PASS or FAIL per check.
-- (Optional first argument: another .toc to load, to run it on older code.)

-- luacheck: push ignore 111 112 113 121 122 212
-- (A player from before: on their own profile, with a copy that had Level
-- up on, a built-in's copy (Balanced: milestone cards on, story cards not), a
-- backup and a reset point.)
CinematicDB = {
	-- (cardsV1: Battle and Story Vision's move onto the Cards page, done long
	-- before; else it works Death's row out of the death banner's words.)
	profile = "Mine", liveProfile = "Mine", plateNameFriendsV2 = true, cardsV1 = true,
	profiles = { Mine = { tintStrength = 0.5 }, Theirs = { cardLevelUpOn = true }, Balanced = { tintStrength = 0.4 } },
	profileResetPoints = { Mine = { tintStrength = 0.5 } },
	profileBackups = { Mine = { { settings = { tintStrength = 0.5 } } } },
}
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1])
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local db = ns.db
-- (The boat cards' three, 2026-12-20: the same for them, by their own step.)
local KEYS = {}
for _, list in ipairs({ ns.CARDS_ON_NEW or {}, ns.BOAT_CARDS_ON_NEW or {}, ns.PET_CARD_ON_NEW or {} }) do
	for _, key in ipairs(list) do KEYS[#KEYS + 1] = key end
end
Check("the rows' list is there", #KEYS >= 27, #KEYS)
Check("the boat cards' update marked done", db.boatCardsOnNewV1 == true)
Check("the Pet ability card's update marked done", db.petCardOnNewV1 == true)

-- 1: every row of the Cards page on to start with, New zone too.
local rows = 0
for _, event in ipairs(ns.CARD_EVENTS or {}) do
	local key = event.on
	if key and event.has ~= false and ns.DEFAULTS[key] ~= nil then
		rows = rows + 1
		Check(event.id .. " row on to start with (" .. key .. ")", ns.DEFAULTS[key] == true, tostring(ns.DEFAULTS[key]))
	end
end
Check("the Cards page's rows found", rows >= 30, rows)
Check("New zone on to start with", ns.DEFAULTS.cardNewZoneOn == true, tostring(ns.DEFAULTS.cardNewZoneOn))

-- 2: the update, on a player from before.
Check("not taken for a new install", ns.newInstall ~= true, tostring(ns.newInstall))
Check("the update marked done", db.cardsOnNewV1 == true)
-- (New zone: its own step, the same way. A player from before has it off
-- in their live settings already (newZoneOffV1 wrote it); their own
-- profile's copy and a backup without it are pinned off.)
Check("New zone update marked done", db.newZoneOnNewV1 == true)
Check("New zone: player from before keeps it off", db.cardNewZoneOn == false, tostring(db.cardNewZoneOn))
Check("New zone: ...in their own profile's copy", db.profiles.Mine.cardNewZoneOn == false,
	tostring(db.profiles.Mine.cardNewZoneOn))
Check("New zone: ...in a backup", db.profileBackups.Mine[1].settings.cardNewZoneOn == false,
	tostring(db.profileBackups.Mine[1].settings.cardNewZoneOn))
Check("New zone: ...not in a reset point", db.profileResetPoints.Mine.cardNewZoneOn == nil,
	tostring(db.profileResetPoints.Mine.cardNewZoneOn))
for _, key in ipairs(KEYS) do
	Check(key .. ": player from before keeps it off", db[key] == false, tostring(db[key]))
	Check(key .. ": ...in their own profile's copy", db.profiles.Mine[key] == false, tostring(db.profiles.Mine[key]))
	Check(key .. ": ...in a backup", db.profileBackups.Mine[1].settings[key] == false,
		tostring(db.profileBackups.Mine[1].settings[key]))
	Check(key .. ": ...not in a reset point", db.profileResetPoints.Mine[key] == nil,
		tostring(db.profileResetPoints.Mine[key]))
end
Check("a copy that had Level up on keeps it", db.profiles.Theirs.cardLevelUpOn == true)
Check("a copy's other rows off", db.profiles.Theirs.cardRestedOn == false, tostring(db.profiles.Theirs.cardRestedOn))
-- (Balanced: its milestone-cards module turned Level up on before; Rested not.)
Check("a built-in's copy: its modules' on left alone", db.profiles.Balanced.cardLevelUpOn == nil,
	tostring(db.profiles.Balanced.cardLevelUpOn))
Check("a built-in's copy: its old off kept", db.profiles.Balanced.cardRestedOn == false,
	tostring(db.profiles.Balanced.cardRestedOn))
db.cardLevelUpOn = true
ns.RunMigrations()
Check("ticked after the update: stays on", db.cardLevelUpOn == true)

-- 3: a Reset brings them on (their reset point from before the update).
ns.SwitchProfileLayout = function() end
ns.SaveProfile()
ns.ResetProfile()
for _, key in ipairs(KEYS) do
	Check(key .. ": Reset: on", ns.Setting(key) == true, tostring(ns.Setting(key)))
end
Check("New zone: Reset: on", ns.Setting("cardNewZoneOn") == true, tostring(ns.Setting("cardNewZoneOn")))

-- 4: the built-ins. Blank Slate (the new Welcome's default, the user's
-- case): Card Vision's page off, its rows on, so turning it on shows them.
-- Auto-Hide UI: still off. Balanced: on.
local blank, autohide, balanced = ns.ProfileBase("Blank Slate"), ns.ProfileBase("Auto-Hide UI"),
	ns.ProfileBase("Balanced")
for _, key in ipairs(KEYS) do
	Check(key .. ": Blank Slate on", blank[key] == true, tostring(blank[key]))
	Check(key .. ": Auto-Hide UI off", autohide[key] == false, tostring(autohide[key]))
	Check(key .. ": Balanced on", balanced[key] == true, tostring(balanced[key]))
end

-- 5: a share code from before (defaultsSince 20261209) left them out as off.
local code = {}
ns.CardsOnForImport(code)
Check("share code from before: rows off", code.cardRestedOn == false and code.combatOnEnter == false,
	tostring(code.cardRestedOn) .. "/" .. tostring(code.combatOnEnter))
local mine = { cardRestedOn = true }
ns.CardsOnForImport(mine)
Check("share code from before: its own on kept", mine.cardRestedOn == true)
-- (New zone: a code from before 20261211 left it out as off.)
local zoneCode = {}
ns.CardsOnForImport(zoneCode, ns.NEW_ZONE_ON_NEW)
Check("share code from before: New zone off", zoneCode.cardNewZoneOn == false, tostring(zoneCode.cardNewZoneOn))

-- (The boat cards: a code from before had no rows for them.)
local boatCode = {}
ns.CardsOnForImport(boatCode, ns.BOAT_CARDS_ON_NEW)
Check("share code from before: boat cards off", boatCode.cardBoatDockOn == false
	and boatCode.cardBoatDepartureOn == false and boatCode.cardBoatArrivalOn == false)
-- (The Gains card: on for a new install and a reset, off for a code from before 20261223.)
local gainsCode = {}
ns.CardsOnForImport(gainsCode, ns.GAINS_CARD_ON_NEW)
Check("share code from before: Gains card off", gainsCode.gainsCard == false, tostring(gainsCode.gainsCard))
local gainsMine = { gainsCard = true }
ns.CardsOnForImport(gainsMine, ns.GAINS_CARD_ON_NEW)
Check("share code from before: its own Gains on kept", gainsMine.gainsCard == true)
Check("the Gains card is on to start with, its update marked done", ns.DEFAULTS.gainsCard == true and db.gainsCardOnNewV1 == true,
	tostring(ns.DEFAULTS.gainsCard) .. "/" .. tostring(db.gainsCardOnNewV1))
Check("Auto-Hide UI turns the Gains card off", autohide.gainsCard == false, tostring(autohide.gainsCard))

-- 6: Card Vision turned on: each row's card on.
db.cards = true
for _, id in ipairs({ "levelUp", "rested", "streak", "death", "duel", "combatIn", "boss", "revived" }) do
	Check(id .. " card on with Card Vision on", ns.CardOn(id) == true, tostring(ns.CardOn(id)))
end

-- 7: no letterbox up, no card draws bars of its own on the shipped look: a top bar
-- shows its words alone at the same spot (Ticker, Danger, Triumph, a battleground's
-- result: 2026-12-27, the lower third from 2026-12-16 till then; Error messages:
-- 2026-12-20), Entering/Leaving combat show nothing.
-- (This save is a player from before: the update kept their bar, so the shipped look is
-- read with its pins taken off. cardownbarupdate.lua checks the pins.)
for _, style in ipairs({ "ticker", "danger", "triumph" }) do db["cardLookBarFallback_" .. style] = nil end
for _, id in ipairs({ "attack", "reputation", "collect", "explore", "almost", "step", "profession", "rested",
	"sleepBag", "questProgress", "streak", "bossDown" }) do
	local value = ns.CardValue(id, "BarFallback")
	print(("CELL cardsondefault | shipped look event=%s: %s"):format(id, tostring(value)))
	Check(id .. ": its words alone at the same spot with no letterbox", value == "words", tostring(value))
end
for _, id in ipairs({ "combatIn", "combatOut" }) do
	local value = ns.CardValue(id, "BarFallback")
	print(("CELL cardsondefault | shipped look event=%s: %s"):format(id, tostring(value)))
	Check(id .. ": not shown with no letterbox", value == "none", tostring(value))
end

-- (The Reset above brought the new default: Error messages' words alone, 2026-12-20.)
Check("error: its words alone with no letterbox", ns.CardValue("error", "BarFallback") == "words",
	tostring(ns.CardValue("error", "BarFallback")))

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
