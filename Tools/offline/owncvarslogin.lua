-- The Nameplates rows' game settings at login and logout (offline, Lua 5.1
-- via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/owncvarslogin.lua < /dev/null
-- 2026-12-03: a Shaman's value of ours for nameplateShowFriendlyPlayers (1,
-- from a Friends row ticked long ago) was written again at every login,
-- though the rows (the account's) no longer write it: friendly player plates
-- on for the whole account, the perf runs on other characters measuring 40
-- plates or 0 by who logged in last. Pins:
--   1 a stale ours (no ticked row writes it) is dropped at login, yours kept
--     (fails on the code before 2026-12-03);
--   2 one a ticked row still writes is written again (unchanged);
--   3 the logout's give-back is logged;
--   4 two characters of one name with no realm name (WoW Forever's
--     GetRealmName came back empty) count as two;
--   5 only a Friends / Group members row ticked for the open world writes
--     friendly players' plates for the account (the user's call);
--   6 another place's column (battlegrounds') holds them on only there;
--     dungeons and raids out of CineMode not at all (2026-12-08).
-- Says PASS or FAIL per check.

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local STALE, KEPT = "nameplateShowFriendlyPlayers", "nameplateShowEnemyMinus"
local cvars = { [STALE] = "0", [KEPT] = "0", nameplateShowEnemies = "1", nameplateShowFriends = "1",
	nameplateShowAll = "1", Sound_MusicVolume = "1", Sound_EnableMusic = "1" }
local guid = "Player-1-0000AAAA"

local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	C_CVar = {
		SetCVar = function(name, value) if cvars[name] ~= nil then cvars[name] = tostring(value) end end,
		GetCVar = function(name) return cvars[name] end,
	}
	SetCVar = function(name, value) return C_CVar.SetCVar(name, value) end
	GetCVar = function(name) return cvars[name] end
	InCombatLockdown = function() return false end
	UnitName = function() return "Sapo" end
	GetRealmName = function() return "" end
	GetNormalizedRealmName = function() return "" end
	UnitGUID = function() return guid end
	-- (The Shaman: ours for both, from rows ticked once. The account: yours 0
	-- for both, every row feeding the Friends settings unticked everywhere
	-- (friendly minions' rows too: their parent is Friends), Minor enemies
	-- still ticked.)
	CinematicCharDB = { cvarsOurs = { [STALE] = "1", [KEPT] = "1" } }
	local db = { enabled = true, profileChosen = true, handlePlates = true,
		cvarsBefore = { [STALE] = "0", [KEPT] = "0" },
		plateAlwaysEnemyMinor = true,
		-- (Its rows by their ticks alone, not by the game's own options, which the account here has off: Respect
		-- Blizzard setting, on for everyone since 2026-12-15, holds a plate its option hides, Plates/FollowGame.lua.)
		followEnemyPlates = false, followFriendlyPlates = false, followFriendlyNPCs = false,
		followEnemyNames = false, followFriendlyNames = false, followFriendlyNPCNames = false }
	for _, prefix in ipairs({ "plateAlways", "plateGroup", "plateCombat", "plateCombatPvP", "plateCinematic",
		"plateInCities", "plateInInstances", "plateInPvP", "plateInBGs", "plateTargetEnemy", "plateTargetFriendly" }) do
		for _, row in ipairs({ "Friends", "GroupMembers", "FriendlyMinions", "GroupMinions", "MyPet" }) do
			db[prefix .. row] = false
		end
	end
	for _, kind in ipairs({ "Friends", "FriendlyMinions", "FriendlyNPCs" }) do db["plateInstance" .. kind] = "hide" end
	CinematicDB = db
	-- luacheck: pop
end

local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", Install)
local keep = ns.chardb or ns.db

-- 1 (fails on the old code: it wrote 1 again).
Check("1 stale ours not written again at login", cvars[STALE] == "0", cvars[STALE])
Check("1 stale ours dropped", keep.cvarsOurs == nil or keep.cvarsOurs[STALE] == nil,
	tostring(keep.cvarsOurs and keep.cvarsOurs[STALE]))
local logged = false
for _, line in ipairs(ns.db.log or {}) do
	if tostring(line):find(STALE .. ": ours (1) dropped at login", 1, true) then logged = true end
end
Check("1 the drop logged", logged)
Check("1 the rows say so", ns.plates.RowsStillWant(STALE) == false and ns.plates.RowsStillWant("UnitNameNPC") == nil)

-- 2 the Minor enemies row still writes its setting.
Check("2 ticked row's ours written again", cvars[KEPT] == "1", cvars[KEPT])
Check("2 kept as ours", keep.cvarsOurs and keep.cvarsOurs[KEPT] == "1")
Check("2 yours still kept for the logout", ns.db.cvarsBefore[KEPT] == "0", tostring(ns.db.cvarsBefore[KEPT]))

-- 4 the key: not "Sapo-" (empty realm), the GUID's.
local chars = ns.db.cvarsOursChars and ns.db.cvarsOursChars[KEPT] or {}
Check("4 no empty-realm key", chars["Sapo-"] == nil)
Check("4 this character's key has its GUID", chars["Sapo-" .. guid] == true)
guid = "Player-1-0000BBBB" -- (another Sapo: drops its own; the first's still counts)
ns.NoteOwnCVar(KEPT, "1")
ns.NoteOwnCVar(KEPT, nil)
Check("4 the other Sapo's drop leaves the first's yours", ns.db.cvarsBefore[KEPT] == "0",
	tostring(ns.db.cvarsBefore[KEPT]))
guid = "Player-1-0000AAAA"
ns.NoteOwnCVar(KEPT, "1") -- (one chardb stands in for both: the first's ours again)
ns.NoteOwnCVar(KEPT, "1") -- (one chardb stands in for both: the first's ours again)

-- 3 the logout puts yours back, with a line.
local logWas = #(ns.db.log or {})
ns.GiveBackOwnCVars()
Check("3 given back", cvars[KEPT] == "0", cvars[KEPT])
local line = false
for i = logWas + 1, #(ns.db.log or {}) do
	if tostring(ns.db.log[i]):find(KEPT .. " given back at logout: 0, ours 1", 1, true) then line = true end
end
Check("3 the give-back logged", line)

-- 5 what counts (the user's call, 2026-12-03): friendly players' plates are
-- written for the account only by a Friends or Group members row ticked for
-- the open world. Another place's column, Friendly plates in dungeons and
-- raids, or a minions row (Friends is their parent) no longer does: on the
-- old code each of these defaults wrote it, on everywhere out of CineMode.
for _, key in ipairs({ "plateAlwaysGroupMinions", "plateInInstancesFriends", "plateCombatPvPFriends",
	"plateInBGsFriends", "plateInInstancesGroupMembers" }) do
	ns.db[key] = true
	Check("5 " .. key .. " alone: not written for the account", ns.plates.RowsStillWant(STALE) == false)
	ns.db[key] = false
end
ns.db.plateInstanceFriends = "show"
Check("5 dungeons' Friendly players Shown alone: not written", ns.plates.RowsStillWant(STALE) == false)
cvars[STALE] = "0"
ns.EnablePlateRow("Friends")
Check("5 a Friends tick for another place: nameplateShowFriends on, friendly players left", cvars[STALE] == "0"
	and cvars.nameplateShowFriends == "1", cvars[STALE])
ns.EnablePlateRow("GroupMinions")
Check("5 a minions row: friendly players left", cvars[STALE] == "0", cvars[STALE])
ns.db.plateInstanceFriends = "hide"
for _, key in ipairs({ "plateAlwaysFriends", "plateInCitiesFriends", "plateGroupGroupMembers" }) do
	ns.db[key] = true
	Check("5 " .. key .. ": written for the account", ns.plates.RowsStillWant(STALE) == true)
	ns.db[key] = false
end

-- 6 held only where a row shows them (FriendPlayersHere: UpdatePlates'
-- FRIEND_PLAYER_CVARS out of CineMode's every-plate hold).
-- (2026-12-08: dungeons and raids no longer: out of CineMode the Friends
-- row's hidden dungeons column, default ticked, held them on there though
-- Friendly plates in dungeons and raids said Hidden. Battlegrounds' column.)
local suffix = "Instances"
ns.PlateSuffix = function() return suffix end
ns.db.plateInInstancesFriends = true
ns.plates.friendWants.at = -math.huge
ns.UpdatePlates(false, 0.1)
Check("6 in a dungeon, its hidden column ticked, out of CineMode: not held, yours", cvars[STALE] == "0"
	and not ns.plates.FRIEND_PLAYER_CVARS.active, cvars[STALE])
ns.db.plateInInstancesFriends = false
suffix = "BGs"
ns.db.plateInBGsFriends = true
ns.plates.friendWants.at = -math.huge
if ns.plates.seen then ns.plates.seen.at = nil end
ns.UpdatePlates(false, 0.1)
Check("6 in a battleground, its column ticked, out of CineMode: held on", cvars[STALE] == "1"
	and ns.plates.FRIEND_PLAYER_CVARS.active, cvars[STALE])
ns.db.plateInBGsFriends = false
suffix = ""
ns.plates.friendWants.at = -math.huge
if ns.plates.seen then ns.plates.seen.at = nil end
ns.UpdatePlates(false, 0.1)
Check("6 back in the open world: let go, yours back", cvars[STALE] == "0"
	and not ns.plates.FRIEND_PLAYER_CVARS.active, cvars[STALE])

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
