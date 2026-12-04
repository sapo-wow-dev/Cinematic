-- A held setting written only when it changes the value (Core.lua SameCVar,
-- 2026-12-03 spike hunt), offline:
--   python -I Tools/offline/run.py Tools/offline/cvarsamewrite.lua [forever|retail] < /dev/null
-- The enemy names set as at a fight's end (log 20:13:29, recording
-- forever-1796346838): two of its settings already 0, four at 1. Taking hold
-- writes only the four; letting go (yours back) writes only those that
-- differ; one held by two sets and let go by one writes the other's value
-- only when it differs. Held and saved values kept as before either way.
-- Old way (ns.perfOld.cvarSameWrite): all six each time.
local client = arg and arg[1] or "forever"
local cvars = {}
local writes = 0
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetCVar = function(name) return cvars[name] or "1" end
	SetCVar = function(name, value)
		writes = writes + 1
		cvars[name] = tostring(value)
	end
	C_CVar = C_CVar or {}
	C_CVar.GetCVar = GetCVar
	C_CVar.SetCVar = SetCVar
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", Install)

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local NAMES = { "UnitNameHostleNPC", "UnitNameEnemyPlayerName", "UnitNameEnemyGuardianName", "UnitNameEnemyPetName",
	"UnitNameEnemyMinionName", "UnitNameEnemyTotemName" }
local function Reset()
	cvars.UnitNameHostleNPC, cvars.UnitNameEnemyTotemName = "0", "0"
	for i = 2, 5 do cvars[NAMES[i]] = "1" end
	wipe(ns.db.savedCVars)
	writes = 0
end
local function Set(label)
	local values = {}
	for _, name in ipairs(NAMES) do values[name] = 0 end
	return ns.CVarSet(label, "test", { values = values })
end

for _, old in ipairs({ false, true }) do
	ns.perfOld = old and { cvarSameWrite = true } or nil
	local way = old and "old way: " or ""
	Reset()
	local set = Set("names " .. tostring(old))
	ns.ApplyCVarSet(set, true)
	Check(way .. "taking hold: " .. (old and "all 6 written" or "only the 4 that change written"),
		writes == (old and 6 or 4), writes)
	local allZero = true
	for _, name in ipairs(NAMES) do allZero = allZero and cvars[name] == "0" end
	Check(way .. "taking hold: every one 0", allZero)
	Check(way .. "yours saved, the same ones too", ns.db.savedCVars.UnitNameHostleNPC == "0"
		and ns.db.savedCVars.UnitNameEnemyPlayerName == "1")
	writes = 0
	ns.ApplyCVarSet(set, false)
	Check(way .. "letting go: " .. (old and "all 6 written" or "only the 4 that change written"),
		writes == (old and 6 or 4), writes)
	Check(way .. "letting go: yours back", cvars.UnitNameEnemyPlayerName == "1" and cvars.UnitNameHostleNPC == "0"
		and next(ns.db.savedCVars) == nil)
end
ns.perfOld = nil

-- Two sets on one setting: the first letting go writes the other's value (the same: nothing).
Reset()
local a, b = Set("a"), Set("b")
ns.ApplyCVarSet(a, true)
ns.ApplyCVarSet(b, true)
writes = 0
ns.ApplyCVarSet(a, false)
Check("one of two letting go: the other's value is there already, nothing written", writes == 0, writes)
ns.ApplyCVarSet(b, false)
Check("the last letting go: yours back (4 written)", writes == 4 and cvars.UnitNameEnemyPetName == "1", writes)

-- A number held against the game's string ("1.5" and 1.5 the same).
cvars.cameraTestNumber = "1.5"
writes = 0
ns.ApplyCVarSet(ns.CVarSet("number", "test", { values = { cameraTestNumber = 1.5 } }), true)
Check("a number the same as the game's text: not written", writes == 0, writes)

print(("cvarsamewrite: %d failed"):format(fails))
if fails > 0 then os.exit(1) end
