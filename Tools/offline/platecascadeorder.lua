-- Does the ORDER the held-set code writes plate settings in matter, if the game rewrites a
-- Minions setting's pets, guardians and totems when it is written? (offline)
--   python -I Tools/offline/run.py Tools/offline/platecascadeorder.lua < /dev/null
-- The real ns.ApplyCVarSet on a stand-in whose Minions settings do / don't cascade to their
-- three kids, with the player's values from q9138, a crowd-like set written and let go in four
-- forced orders (parents or kids first, each way). Loads the addon ONCE (many loads are
-- gigabytes). Findings (2026-12-16): on the code at HEAD with the cascade, "parents first,
-- both ways" gives q0b35's failure exactly (EnemyTotems and FriendlyPlayerPets 0->1) and the
-- kids-first orders give FriendlyPlayerGuardians and FriendlyPlayerTotems 1->0 as q9138 did,
-- so q9138's four are a mix of the two orders; with Core.lua's two-pass fix (reads first,
-- Minions first) every order puts yours back exactly. A model, not the game: whether the game
-- cascades is what /cine debug platecascade finds out.
-- luacheck: push ignore 111 112 113 121 122 212 431
local PAIRS = {
	{ "nameplateShowEnemyMinions", "nameplateShowEnemyPets", "nameplateShowEnemyGuardians", "nameplateShowEnemyTotems" },
	{ "nameplateShowFriendlyPlayerMinions", "nameplateShowFriendlyPlayerPets", "nameplateShowFriendlyPlayerGuardians", "nameplateShowFriendlyPlayerTotems" },
}
-- (The player's own values: the log's crowd set line at 02:18:17.06 for the rest, the kit's snapshot for the four.)
local YOURS = {
	nameplateShowEnemyMinions = "0", nameplateShowEnemyPets = "1", nameplateShowEnemyGuardians = "1", nameplateShowEnemyTotems = "0",
	nameplateShowFriendlyPlayerMinions = "0", nameplateShowFriendlyPlayerPets = "0", nameplateShowFriendlyPlayerGuardians = "1",
	nameplateShowFriendlyPlayerTotems = "1",
	nameplateShowAll = "1", nameplateShowEnemies = "0", nameplateShowEnemyMinus = "0", nameplateShowFriendlyNPCs = "1",
	nameplateShowFriendlyPlayers = "1",
}
local ALSO_VALUE = { nameplateShowOnlyNameForFriendlyPlayerUnits = "0", nameplateMaxDistance = "100", nameplatePlayerMaxDistance = "100" }
local names = {}
for k in pairs(YOURS) do names[#names + 1] = k end
table.sort(names)

-- (The addon loaded ONCE: 300 loads is gigabytes. Each run resets the pretend settings.)
local cvars, cascade = {}, false
local ns = dofile("Tools/offline/load.lua")("forever", "Cinematic.toc", function()
	InCombatLockdown = function() return false end
	local realGet, realSet = GetCVar, SetCVar
	GetCVar = function(name) if cvars[name] ~= nil then return cvars[name] end return realGet(name) end
	SetCVar = function(name, value)
		if cvars[name] == nil then return realSet(name, value) end
		value = tostring(value)
		cvars[name] = value
		WROTE = (WROTE or 0) + 1
		if TRACE then TRACE[#TRACE + 1] = name:gsub("nameplateShow", "") .. "=" .. value end
		if cascade then
			for _, p in ipairs(PAIRS) do
				if p[1] == name then for i = 2, 4 do cvars[p[i]] = value end end
			end
		end
	end
end)
local function Run(order)
	for k, v in pairs(YOURS) do cvars[k] = v end
	local values = {}
	for _, k in ipairs(order) do values[k] = (ALSO_VALUE or {})[k] or "1" end
	local set = ns.CVarSet("order test", "an offline order check", { secure = true, playerWins = true, values = values })
	ns.ApplyCVarSet(set, true)
	ns.ApplyCVarSet(set, false)
	local wrong = {}
	for _, k in ipairs(names) do
		if cvars[k] ~= YOURS[k] then wrong[#wrong + 1] = ("%s %s->%s"):format(k:gsub("nameplateShow", ""), YOURS[k], cvars[k]) end
	end
	return table.concat(wrong, "; ")
end

-- The orders the set is written in (pairs() on its values, and again as it lets go): a
-- table's walk is the game's to choose, so each order is forced here by a stand-in pairs.
local ALL = { "nameplateShowAll", "nameplateShowEnemies", "nameplateShowEnemyPlayers",
	"nameplateShowEnemyMinions", "nameplateShowEnemyPets", "nameplateShowEnemyGuardians", "nameplateShowEnemyTotems",
	"nameplateShowEnemyMinus", "nameplateShowFriends", "nameplateShowFriendlyPlayers", "nameplateShowFriendlyNPCs",
	"nameplateShowFriendlyMinions", "nameplateShowFriendlyPets", "nameplateShowFriendlyGuardians",
	"nameplateShowFriendlyTotems", "nameplateShowFriendlyPlayerMinions", "nameplateShowFriendlyPlayerPets",
	"nameplateShowFriendlyPlayerGuardians", "nameplateShowFriendlyPlayerTotems" }
local function Rank(k, kidsFirst)
	local kid = k:find("Pets$") or k:find("Guardians$") or k:find("Totems$")
	local parent = k:find("Minions$")
	if kidsFirst then return kid and 1 or (parent and 3 or 2) end
	return parent and 1 or (kid and 3 or 2)
end
local function Ordered(kidsFirst)
	local list = {}
	for _, k in ipairs(ALL) do list[#list + 1] = k end
	table.sort(list, function(a, b)
		local ra, rb = Rank(a, kidsFirst), Rank(b, kidsFirst)
		if ra ~= rb then return ra < rb end
		return a < b
	end)
	return list
end
local realPairs = pairs
local forced
pairs = function(t)
	if forced and type(t) == "table" and rawget(t, "nameplateShowAll") == "1" and rawget(t, "nameplateMaxDistance") then
		local i = 0
		return function()
			i = i + 1
			local k = forced[i]
			if k then return k, t[k] end
		end, t, nil
	end
	return realPairs(t)
end
local ORDERS = { { "parents first, both ways", false, false }, { "kids first, both ways", true, true },
	{ "parents first on set, kids first on let go", false, true }, { "kids first on set, parents first on let go", true, false } }
local MORE = { nameplateShowOnlyNameForFriendlyPlayerUnits = "0", nameplateMaxDistance = "100", nameplatePlayerMaxDistance = "100" }
for _, on in ipairs({ false, true }) do
	cascade = on
	print(("== the game %s"):format(on and "CASCADES" or "doesn't cascade"))
	for _, o in ipairs(ORDERS) do
		for k, v in pairs(YOURS) do cvars[k] = v end
		local values = {}
		for _, k in ipairs(ALL) do values[k] = "1" end
		for k, v in realPairs(MORE) do values[k] = v end
		local set = ns.CVarSet("order test", "an offline order check", { secure = true, playerWins = true, values = values })
		local more = {}
		for k in realPairs(MORE) do more[#more + 1] = k end
		forced = Ordered(o[2]); for _, k in ipairs(more) do forced[#forced + 1] = k end
		TRACE = {}
		ns.ApplyCVarSet(set, true)
		print("   set order:", table.concat(TRACE, " "), "| saved EnemyTotems", ns.db.savedCVars.nameplateShowEnemyTotems, "now", cvars.nameplateShowEnemyTotems, "EnemyMinions saved", ns.db.savedCVars.nameplateShowEnemyMinions)
		TRACE = {}
		forced = Ordered(o[3]); for _, k in ipairs(more) do forced[#forced + 1] = k end
		ns.ApplyCVarSet(set, false)
		print("   let go order:", table.concat(TRACE, " "))
		TRACE = nil
		forced = nil
		print("   writes so far", WROTE, "EnemyTotems now", cvars.nameplateShowEnemyTotems, "saved", ns.db.savedCVars and ns.db.savedCVars.nameplateShowEnemyTotems)
		local wrong = {}
		for _, k in ipairs(names) do
			if cvars[k] ~= YOURS[k] then wrong[#wrong + 1] = ("%s %s->%s"):format((k:gsub("nameplateShow", "")), YOURS[k], cvars[k]) end
		end
		print(("  %-46s %s"):format(o[1], #wrong == 0 and "yours back exactly" or table.concat(wrong, "; ")))
	end
end
print("q9138 (the game): EnemyTotems 0->1; FriendlyPlayerPets 0->1; FriendlyPlayerGuardians 1->0; FriendlyPlayerTotems 1->0")
pairs = realPairs
-- luacheck: pop
