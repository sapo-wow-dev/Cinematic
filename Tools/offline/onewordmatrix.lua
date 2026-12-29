-- Each rule word is one condition (2026-12-29): the words, and rules saved before, on the old code and the new (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-29-cql-one-condition.md):
--   python -I Tools/offline/run.py Tools/offline/onewordmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/onewordmatrix.lua --base <ref>
-- ask: a word as it is now, or "saved": a list of rules from before, each through the update's rewrite where the code has
-- one, answered in one line (0 or 1 each): no state may change it.
-- Each cell the real facts (ns.RuleFactsFor), the game stood in.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client)

local now, c = 5000, nil
local UNITS = {
	none = false,
	hostile = { attack = true, reaction = 2 },
	neutral = { attack = true, reaction = 4 },
	friend = { friend = true, reaction = 5 },
	foePlayer = { player = true, attack = true, reaction = 2 },
	shyPlayer = { player = true, reaction = 2 }, -- (an enemy player you can't attack yet)
	corpse = { attack = true, reaction = 2, dead = true },
	deadFriend = { player = true, friend = true, reaction = 5, dead = true },
	boss = { attack = true, reaction = 2, rank = "worldboss" },
}
local unit
GetTime = function() return now end
InCombatLockdown = function() return c ~= nil and c.fight == "fight" end
UnitAffectingCombat = function(u) return u == "player" and InCombatLockdown() end
ns.InCalm = function() return c ~= nil and c.fight == "calm" end
UnitExists = function(u) return u == "player" or u == "target" and unit and true or false end
UnitGUID = function(u) return u == "target" and unit and "Creature-0-0-0-0-5-" .. c.target or nil end
UnitIsUnit = function(a, b) return a == b end
UnitIsDeadOrGhost = function(u) return u == "target" and unit and unit.dead or false end
UnitIsPlayer = function(u) return u == "player" or unit and unit.player or false end
UnitCanAttack = function(_, u) return u == "target" and unit and unit.attack or false end
UnitIsFriend = function(_, u) return u == "target" and unit and unit.friend or false end
UnitReaction = function() return unit and unit.reaction or 5 end
UnitClassification = function(u) return u == "target" and unit and unit.rank or "normal" end
UnitLevel = function() return 10 end
UnitOnTaxi = function() return c ~= nil and c.travel == "flight" end
ns.HasTarget = function() return unit and true or false end
ns.IsInCity = function() return c ~= nil and c.place == "city" end
IsResting = function() return c ~= nil and c.place ~= "world" end
HasFullControl = function() return not UnitOnTaxi("player") end
IsEncounterInProgress = function() return false end
ns.PlayerSpeedNow = function() return UnitOnTaxi("player") and 30 or 0 end
ns.IsRPWalking = function() return c ~= nil and c.travel == "rpwalk" end
ns.IsAutoRunning = function() return c ~= nil and c.travel == "autorun" end

local WORDS = { "combat", "nocombat", "calm", "boss", "targetboss", "enemy", "hostile", "neutral", "player", "npc", "city", "inn", "world",
	"moving", "fast", "controlled", "autorun", "rpwalk", "taxi" }
local SAVED = {
	"combat", "not combat", "combat or calm", "combat and not calm", "not (combat or city)", "combat and enemy", "calm and combat",
	"boss", "not boss", "boss or combat", "boss and not enemy", "not combat and boss",
	"hostile", "neutral", "not hostile", "hostile and player", "npc and (hostile or neutral)", "enemy and hostile", "dead or hostile",
	"player", "npc", "player and not hostile",
	"city", "inn", "city or inn", "not city", "world or city", "not (city or inn) and not combat", "city and not taxi", "taxi or city",
	"moving", "not moving", "moving and not autorun", "fast", "controlled", "not controlled and combat", "autorun", "not autorun",
	"rpwalk", "autorun and not rpwalk", "autorun or rpwalk", "moving and (autorun or city)", "taxi and moving",
}
local tests = { frame = {}, alone = {} }
for reader, list in pairs(tests) do
	for i, rule in ipairs(SAVED) do
		list[i] = assert(ns.CompileRule(ns.OneConditionKept and ns.OneConditionKept(rule, reader == "alone") or rule), rule)
	end
end
for _, word in ipairs(WORDS) do assert(ns.CompileRule(word)) end
local ROW = { frame = "micro", alone = "npcWhen" }
assert(ns.RuleFightAlone(ROW.alone) and not ns.RuleFightAlone(ROW.frame))

-- The facts of a state, worked out once for all its cells.
local lastKey, facts
local function Facts(cell)
	local key = table.concat({ cell.reader, cell.fight, cell.target, cell.place, cell.travel }, " ")
	if key ~= lastKey then
		lastKey, c, unit, now = key, cell, UNITS[cell.target], now + 5
		ns.playerMoving = cell.travel ~= "still"
		ns.placeWatch.fresh = false
		ns.RefreshRuleFacts()
		facts = {}
		for word, value in pairs(ns.RuleFactsFor(ROW[cell.reader])) do facts[word] = value end
	end
	return facts
end

-- What each word says now, and what it said (a rule from before still does).
local function Truth(cell, before)
	local foe = cell.target
	local alive = foe ~= "corpse" and foe ~= "deadFriend"
	local red, yellow = foe == "hostile" or foe == "foePlayer" or foe == "corpse" or foe == "boss", foe == "neutral" or foe == "shyPlayer"
	local fight, calm, flight = cell.fight == "fight", cell.fight == "calm", cell.travel == "flight"
	local enemy, player = (red or yellow) and alive, foe == "foePlayer" or foe == "shyPlayer" or foe == "deadFriend"
	return {
		combat = fight or before and calm and cell.reader == "frame", nocombat = not fight and not calm, calm = calm,
		boss = foe == "boss" and (fight or before), targetboss = foe == "boss",
		enemy = enemy, hostile = red and (alive or not before), neutral = yellow,
		player = player, npc = foe ~= "none" and not player,
		city = cell.place == "city" and not (before and flight), inn = cell.place == "inn" and not (before and flight),
		world = cell.place ~= "city" or flight and true,
		moving = cell.travel ~= "still" and not (before and flight), fast = flight and not before, controlled = flight and not before,
		autorun = cell.travel == "autorun" or before and cell.travel == "rpwalk", rpwalk = cell.travel == "rpwalk", taxi = flight,
		dead = false,
	}
end
local asks = { "saved" }
for _, word in ipairs(WORDS) do asks[#asks + 1] = word end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "oneword",
	fixed = { client = client },
	dims = {
		{ "reader", { "frame", "alone" } }, { "fight", { "quiet", "fight", "calm" } },
		{ "target", { "none", "hostile", "neutral", "friend", "foePlayer", "shyPlayer", "corpse", "deadFriend", "boss" } },
		{ "place", { "world", "city", "inn" } }, { "travel", { "still", "run", "autorun", "rpwalk", "flight" } }, { "ask", asks },
	},
	cell = function(cell)
		local is = Facts(cell)
		if cell.ask ~= "saved" then return is[ns.RULE_WORDS[cell.ask]] and "true" or "false" end
		local out = {}
		for i, test in ipairs(tests[cell.reader]) do out[i] = test(is) and "1" or "0" end
		return table.concat(out)
	end,
	expect = function(cell)
		if cell.ask ~= "saved" then return Truth(cell)[cell.ask] and "true" or "false" end
		local was, out = Truth(cell, true), {}
		for i, rule in ipairs(SAVED) do out[i] = ns.CompileRule(rule)(was) and "1" or "0" end
		return table.concat(out)
	end,
})
-- luacheck: pop
