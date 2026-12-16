-- A held set that writes a Minions setting: the game moves that side's pets,
-- guardians and totems with it, so the set's take and let go must not trust
-- what it reads after its own earlier writes (the test kit's crowd plate
-- setup put EnemyTotems and FriendlyPlayerPets back 0 -> 1 and
-- FriendlyPlayerGuardians and FriendlyPlayerTotems 1 -> 0, btpsupport runs
-- q0b35 and q9138, WoW Forever 2026-12-16: the detail log read
-- "nameplateShowEnemyTotems 1 -> 1" in the take, the written-over value was
-- kept as the player's own, and the put back wrote Minions 0 after the
-- guardians and totems it had just put back to 1).
--   python -I Tools/offline/run.py Tools/offline/minionscascadematrix.lua [forever|retail]
-- The stand-in game is friendretakematrix.lua's, with the cascade (the writer
-- is not named in the log: the order of its lines is what shows it).
-- luacheck: push ignore 111 112 113 121 122 212 211
local client = arg and arg[1] or "forever"
local cvars = {}
local cascade = true
local ns, W
local SIDES = {
	{ "nameplateShowEnemyMinions", { "nameplateShowEnemyPets", "nameplateShowEnemyGuardians", "nameplateShowEnemyTotems" } },
	{ "nameplateShowFriendlyPlayerMinions", { "nameplateShowFriendlyPlayerPets", "nameplateShowFriendlyPlayerGuardians",
		"nameplateShowFriendlyPlayerTotems" } },
}
local FOLLOW = {}
for _, side in ipairs(SIDES) do FOLLOW[side[1]] = side[2] end
local function Install(w)
	W = w
	local gameGet = GetCVar
	C_CVar = C_CVar or {}
	C_CVar.GetCVar = function(name)
		if cvars[name] ~= nil then return cvars[name] end
		return gameGet(name)
	end
	C_CVar.GetCVarInfo = function(name) return C_CVar.GetCVar(name), "0", true, false, false, false, false end
	C_CVar.SetCVar = function(name, value)
		value = tostring(value)
		local was = cvars[name]
		cvars[name] = value
		if was ~= value then
			W.Fire("CVAR_UPDATE", name, value)
			if cascade and FOLLOW[name] then
				for _, each in ipairs(FOLLOW[name]) do
					if cvars[each] ~= value then
						cvars[each] = value
						W.Fire("CVAR_UPDATE", each, value)
					end
				end
			end
		end
	end
	GetCVar = C_CVar.GetCVar
	SetCVar = function(name, value) return C_CVar.SetCVar(name, value) end
	GetTime = function() return 1000 end
	InCombatLockdown = function() return false end
end

local Matrix = dofile("Tools/offline/matrix.lua")
-- Sets with the Minions setting and its followers (an order of writes no one
-- chose: the set's values table, pairs).
local n = 0
local function MakeSet()
	n = n + 1
	local values = {}
	for _, side in ipairs(SIDES) do
		values[side[1]] = "1"
		for _, each in ipairs(side[2]) do values[each] = "1" end
	end
	return ns.CVarSet("Cascade check " .. n, "a check's set", { secure = true, playerWins = true, values = values })
end
local function Owns(c)
	-- (yours per side: Minions off with its followers each on or off, as Forever's defaults are: Minions 0, pets 1)
	local mine = {}
	for _, side in ipairs(SIDES) do
		mine[side[1]] = "0"
		mine[side[2][1]] = c.pets == "on" and "1" or "0"
		mine[side[2][2]] = c.guard == "on" and "1" or "0"
		mine[side[2][3]] = c.totem == "on" and "1" or "0"
	end
	return mine
end
Matrix.Run({
	name = "minions-cascade",
	fixed = { client = client },
	dims = {
		{ "cascade", { "no", "yes" } },
		{ "pets", { "off", "on" } },
		{ "guard", { "off", "on" } },
		{ "totem", { "off", "on" } },
	},
	cell = function(c)
		cascade = c.cascade == "yes"
		cvars = {}
		ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", Install)
		ns.db.savedCVars = {}
		for cvar, value in pairs(Owns(c)) do cvars[cvar] = value end
		local set = MakeSet()
		ns.ApplyCVarSet(set, true)
		local kept = {}
		for cvar in pairs(Owns(c)) do kept[cvar] = ns.db.savedCVars[cvar] end
		ns.ApplyCVarSet(set, false)
		local wrong = {}
		for cvar, value in pairs(Owns(c)) do
			if kept[cvar] ~= value then wrong[#wrong + 1] = "saved " .. cvar .. " " .. tostring(kept[cvar]) end
			if cvars[cvar] ~= value then wrong[#wrong + 1] = cvar .. " " .. tostring(cvars[cvar]) end
		end
		table.sort(wrong)
		return #wrong == 0 and "yours back" or table.concat(wrong, "; ")
	end,
	expect = function(c) return "yours back" end,
})
-- luacheck: pop
