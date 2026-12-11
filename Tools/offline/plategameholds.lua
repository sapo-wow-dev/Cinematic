-- The game's own nameplate settings picked on Nameplate Style's tabs (PlateHealthStyle.lua's
-- ns.GAME_PLATE_SETTINGS, the plan 2026-12-10: "respect" versions):
--   python -I Tools/offline/run.py Tools/offline/plategameholds.lua [forever|retail] < /dev/null
-- A tick held alone (your other ticks untouched), yours put back as it lets go: its tab's
-- switch off, The game's picked, a logout, /cine stop. Your change in the game's Options:
-- yours stays, ours turns to The game's. In a fight: waits for its end. A number the same
-- through ns.ApplyCVarSet. Nothing written while every setting is The game's.

local client = arg and arg[1] or "forever"
local cvars = { nameplateEnemyNpcAuraDisplay = { true, true, false }, nameplateSize = "2" }
local writes = 0
local fight = false
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	local gameGet, gameSet = GetCVar, SetCVar
	local function Encode(bits) local s = "" for i = 1, 3 do s = s .. (bits[i] and "1" or "0") end return s end
	GetCVar = function(name)
		local v = cvars[name]
		if type(v) == "table" then return Encode(v) end
		if v ~= nil then return v end
		return gameGet(name)
	end
	SetCVar = function(name, value)
		if cvars[name] ~= nil then writes = writes + 1 cvars[name] = tostring(value) return end
		return gameSet(name, value)
	end
	C_CVar = C_CVar or {}
	C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
	C_CVar.GetCVarBitfield = function(name, index)
		local v = cvars[name]
		if type(v) ~= "table" then return nil end
		return v[index] and true or false
	end
	C_CVar.SetCVarBitfield = function(name, index, on)
		local v = cvars[name]
		writes = writes + 1
		v[index] = on and true or false
	end
	InCombatLockdown = function() return fight end
	-- luacheck: pop
end
local ns, W = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
local fails = 0
local function Check(name, ok, got)
	if ok then print("PASS " .. name) else fails = fails + 1 print("FAIL " .. name .. " (got " .. tostring(got) .. ")") end
end
local NPC = cvars.nameplateEnemyNpcAuraDisplay
local function Bits() return (NPC[1] and "1" or "0") .. (NPC[2] and "1" or "0") .. (NPC[3] and "1" or "0") end
db.styleGeneral, db.handlePlateStyle, db.plateAuras = true, true, true
-- (Nameplates' own switch, the plate looks' feature since 813c496b: off on a fresh
-- install till a profile's picked.)
db.handlePlates = true

-- 0. All The game's: nothing written.
writes = 0
ns.ApplyStyleHolds()
Check("0 all The game's: nothing written", writes == 0, writes)

-- 1. Creatures' buffs Off: only that tick, yours saved.
db.plateGameNpcBuffs = "off"
ns.ApplyStyleHolds()
Check("1 buffs tick off, the rest yours", Bits() == "010", Bits())
Check("1 yours saved (on)", db.savedCVarBits and db.savedCVarBits.nameplateEnemyNpcAuraDisplay[1] == true)

-- 2. The tab's switch off: yours back.
db.plateAuras = false
ns.ApplyStyleHolds()
Check("2 tab off: yours back", Bits() == "110", Bits())
Check("2 nothing saved left", next(db.savedCVarBits.nameplateEnemyNpcAuraDisplay) == nil)
db.plateAuras = true
ns.ApplyStyleHolds()
Check("2b tab on again: held", Bits() == "010", Bits())

-- 3. Your change in the game's Options: yours stays, ours turns to The game's.
NPC[1] = true
W.Fire("CVAR_UPDATE", "nameplateEnemyNpcAuraDisplay")
Check("3 your change stays", Bits() == "110", Bits())
Check("3 ours The game's", db.plateGameNpcBuffs == "game", db.plateGameNpcBuffs)
ns.ApplyStyleHolds()
Check("3b not taken again", Bits() == "110", Bits())

-- 3c. A change with no CVAR_UPDATE heard: seen the next time the holds are worked out.
db.plateGameNpcBuffs = "off"
ns.ApplyStyleHolds()
Check("3c held", Bits() == "010", Bits())
NPC[1] = true
ns.ApplyStyleHolds()
Check("3c silent change stays", Bits() == "110", Bits())
Check("3c ours The game's", db.plateGameNpcBuffs == "game", db.plateGameNpcBuffs)

-- 4. In a fight: waits for its end.
fight = true
db.plateGameNpcCrowd = "on"
ns.ApplyStyleHolds()
Check("4 in a fight: not written", Bits() == "110", Bits())
fight = false
W.Fire("PLAYER_REGEN_ENABLED")
Check("4b at the fight's end: held", Bits() == "111", Bits())

-- 5. Logout: yours back.
W.Fire("PLAYER_LOGOUT")
Check("5 logout: yours back", Bits() == "110", Bits())
W.Fire("PLAYER_LOGIN")
Check("5b login: held again", Bits() == "111", Bits())

-- 6. /cine stop: yours back; resume: held.
ns.Suspend("plategameholds")
Check("6 stop: yours back", Bits() == "110", Bits())
ns.Resume()
ns.ApplyStyleHolds()
Check("6b resume: held", Bits() == "111", Bits())
db.plateGameNpcCrowd = "game"
ns.ApplyStyleHolds()
Check("6c The game's: yours back", Bits() == "110", Bits())

-- 7. A number: Plate size held and given back at logout.
db.plateGameSize = 4
ns.ApplyStyleHolds()
Check("7 size held", cvars.nameplateSize == "4", cvars.nameplateSize)
W.Fire("PLAYER_LOGOUT")
Check("7b logout: yours back", cvars.nameplateSize == "2", cvars.nameplateSize)
db.plateGameSize = "game"
ns.ApplyStyleHolds()
Check("7c The game's: yours", cvars.nameplateSize == "2", cvars.nameplateSize)

-- 8. Default's switch off: every tab's let go (the masters).
db.plateGameNpcDebuffs = "off"
ns.ApplyStyleHolds()
Check("8 held", Bits() == "100", Bits())
db.handlePlateStyle = false
ns.ApplyStyleHolds()
Check("8b Default off: yours back", Bits() == "110", Bits())
db.handlePlateStyle, db.plateGameNpcDebuffs = true, "game"
ns.ApplyStyleHolds()

ns.db, CinematicDB = db, db
print(fails == 0 and "ALL PASS" or ("plategameholds " .. client .. ": " .. fails .. " FAIL"))
