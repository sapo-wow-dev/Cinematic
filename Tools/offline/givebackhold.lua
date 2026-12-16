-- A plate setting the Nameplates rows wrote, given back at logout while a set
-- of ours holds it (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/givebackhold.lua < /dev/null
-- 2026-12-01: a Druid's logout (ns.GiveBackOwnCVars) wrote its own enemy
-- plates value (0) past CineMode's "All plates on" hold; the hold's change
-- check took it for the player's change ("changed to 0 outside the addon"),
-- forgot the value it kept, and the next hold saved the 0 as yours: from then
-- on every CineMode off switched enemy plates off, on every character. Now
-- the give-back puts yours in the hold's saved value. Runs the kit's own
-- check (Dev/CVarTraceTest.lua, ns.CVarTraceGiveBackCheck) and the chain
-- through a logout and the next login. Says PASS or FAIL per check.

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local CVAR = "nameplateShowEnemies"
local cvars = { [CVAR] = "1", nameplateShowAll = "1", Sound_MusicVolume = "1", Sound_EnableMusic = "1" }

local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	C_CVar = {
		SetCVar = function(name, value) if cvars[name] ~= nil then cvars[name] = tostring(value) end end,
		GetCVar = function(name) return cvars[name] end,
	}
	SetCVar = function(name, value) return C_CVar.SetCVar(name, value) end
	GetCVar = function(name) return cvars[name] end
	InCombatLockdown = function() return false end
	hooksecurefunc = function(a, b, c)
		local tbl, name, fn = a, b, c
		if type(a) == "string" then tbl, name, fn = _G, a, b end
		local orig = tbl[name]
		if type(orig) ~= "function" then return end
		tbl[name] = function(...)
			local r = { orig(...) }
			fn(...)
			return unpack(r)
		end
	end
	debugstack = function() return "Interface/AddOns/CinematicDev/Effects.lua:1: in function 'GiveBackOwnCVars'" end
	UnitName = function() return CHAR_NAME end
	GetRealmName = function() return "Realm" end
	-- (Saved per character as before 2026-12-01: a Druid's own 0, kept with
	-- its value of ours; the login moves it to the account.)
	CinematicCharDB = { cvarsBefore = { nameplateShowEnemyMinions = "0", UnitNameNPC = "1" },
		cvarsOurs = { nameplateShowEnemyMinions = "1" } }
	cvars.nameplateShowEnemyMinions, cvars.UnitNameNPC = "1", "1"
	-- (A player past the profile pick, Nameplates page on: their rows' values wanted.)
	-- (Its rows by their ticks alone, not by the game's own options: Respect Blizzard setting, on for everyone since
	-- 2026-12-15, writes none of them, Plates/FollowGame.lua.)
	CinematicDB = { enabled = true, profileChosen = true, handlePlates = true,
		followEnemyPlates = false, followFriendlyPlates = false, followFriendlyNPCs = false,
		followEnemyNames = false, followFriendlyNames = false, followFriendlyNPCNames = false }
	-- luacheck: pop
end
CHAR_NAME = "Druid" -- luacheck: ignore 111

local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", Install)
ns.db.cvarsLeftAlone = ns.db.cvarsLeftAlone or {}

-- 3: the player's own is the account's (the game keeps these per account).
-- 3a the login moved the Druid's old per-character one over (only where it
-- has a value of ours), and counted the Druid.
local druid = ns.chardb
Check("3a the Druid's own moved to the account", ns.db.cvarsBefore.nameplateShowEnemyMinions == "0"
	and druid.cvarsBefore == nil, tostring(ns.db.cvarsBefore.nameplateShowEnemyMinions))
Check("3a one with no value of ours left behind", ns.db.cvarsBefore.UnitNameNPC == nil,
	tostring(ns.db.cvarsBefore.UnitNameNPC))
local minionChars = ns.db.cvarsOursChars and ns.db.cvarsOursChars.nameplateShowEnemyMinions
Check("3a the Druid counted", minionChars ~= nil and minionChars["Druid-Realm"] == true)

-- 1: the kit's check, no hold of ours on it (the stand-in alone), then under a
-- real hold (as CineMode's "All plates on").
local ok, detail = ns.CVarTraceGiveBackCheck()
Check("1a kit check, the stand-in hold alone", ok == true, detail)
Check("1a nothing left changed", cvars[CVAR] == "1" and ns.db.savedCVars[CVAR] == nil and not ns.IsCVarHeld(CVAR),
	("%s saved %s held %s"):format(cvars[CVAR], tostring(ns.db.savedCVars[CVAR]), tostring(ns.IsCVarHeld(CVAR))))
local hold = { playerWins = true, values = { [CVAR] = "1" } }
ns.CVarSet("All plates on (stand-in)", "offline", hold)
cvars[CVAR] = "0" -- (yours: off)
ns.ApplyCVarSet(hold, true)
ok, detail = ns.CVarTraceGiveBackCheck()
Check("1b kit check under a real hold (yours 0, held at 1)", ok == true, detail)
Check("1b the real hold as it was", cvars[CVAR] == "1" and ns.db.savedCVars[CVAR] == "0" and ns.IsCVarHeld(CVAR),
	("%s saved %s held %s"):format(cvars[CVAR], tostring(ns.db.savedCVars[CVAR]), tostring(ns.IsCVarHeld(CVAR))))
ns.ApplyCVarSet(hold, false)
Check("1b let go: yours back", cvars[CVAR] == "0" and ns.db.savedCVars[CVAR] == nil, cvars[CVAR])

-- 2: the chain. Yours on (1). The rows wrote theirs (1) over a before of 0
-- (a character's own, from before the rows), then CineMode held it. Logout:
-- the give-back. The hold must stay, nothing logged as an outside change, and
-- yours (the before) is what letting go puts back.
cvars[CVAR] = "1"
local keep = ns.chardb or ns.db
ns.db.cvarsBefore, keep.cvarsOurs = { [CVAR] = "0" }, { [CVAR] = "1" }
ns.ApplyCVarSet(hold, true) -- (yours saved: 1, the rows' value)
local logWas = #(ns.db.log or {})
ns.GiveBackOwnCVars()
local outside = false
for i = logWas + 1, #(ns.db.log or {}) do
	if tostring(ns.db.log[i]):find("outside the addon", 1, true) then outside = true end
end
Check("2 the give-back under the hold: still held", ns.IsCVarHeld(CVAR))
Check("2 no outside change logged", not outside)
Check("2 the held value as it was", cvars[CVAR] == "1", cvars[CVAR])
Check("2 yours (the before) in the hold's saved value", ns.db.savedCVars[CVAR] == "0", tostring(ns.db.savedCVars[CVAR]))
Check("2 the rows' value still kept for the next login", keep.cvarsOurs[CVAR] == "1", tostring(keep.cvarsOurs[CVAR]))
ns.ApplyCVarSet(hold, false)
Check("2 let go: the before back", cvars[CVAR] == "0" and ns.db.savedCVars[CVAR] == nil, cvars[CVAR])

-- 3: the player's own is the account's (the game keeps these per account).
-- (3a, right after the load: above.)
-- 3b a Mage's rows write enemy plates on: the account's own taken once, and
-- the Mage's value of ours its own.
ns.db.cvarsBefore[CVAR], druid.cvarsOurs[CVAR] = nil, nil
if ns.db.cvarsOursChars then ns.db.cvarsOursChars[CVAR] = nil end
cvars[CVAR] = "1" -- (yours: on)
CHAR_NAME = "Mage" -- luacheck: ignore 111
ns.chardb = {}
local mage = ns.chardb
ns.EnablePlateRow("Enemies")
Check("3b the Mage's row: yours (1) kept for the account", ns.db.cvarsBefore[CVAR] == "1"
	and mage.cvarsBefore == nil and mage.cvarsOurs[CVAR] == "1", tostring(ns.db.cvarsBefore[CVAR]))
-- 3c the Druid's rows write it too, then the Druid unticks it (off, as yours
-- would be had it been the Druid's): the account's own stays the Mage's 1,
-- not the value the Druid found.
CHAR_NAME = "Druid" -- luacheck: ignore 111
ns.chardb = druid
cvars[CVAR] = "0" -- (as if a fade or another row had it off right then)
ns.EnablePlateRow("Enemies")
Check("3c the Druid's row: the account's own still 1", ns.db.cvarsBefore[CVAR] == "1",
	tostring(ns.db.cvarsBefore[CVAR]))
-- 3d the Druid logs out: yours (1) back, not a 0 of its own.
ns.GiveBackOwnCVars()
Check("3d the Druid's logout gives back the account's own", cvars[CVAR] == "1", cvars[CVAR])
-- 3e dropped by the Druid: kept for the Mage; dropped by the Mage too: forgotten.
ns.NoteOwnCVar(CVAR, nil)
Check("3e the Druid's dropped: still the Mage's", ns.db.cvarsBefore[CVAR] == "1")
CHAR_NAME = "Mage" -- luacheck: ignore 111
ns.chardb = mage
ns.NoteOwnCVar(CVAR, nil)
Check("3e the Mage's dropped: forgotten", ns.db.cvarsBefore[CVAR] == nil)
-- 3f yours set on the Game Settings page is the one given back after.
ns.EnablePlateRow("Enemies")
ns.SetYourCVar(CVAR, "0")
ns.GiveBackOwnCVars()
Check("3f yours from the Game Settings page stays yours through the logout", cvars[CVAR] == "0", cvars[CVAR])

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
