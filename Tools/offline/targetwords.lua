-- Rules' enemy, friendly and target count in fights too (2026-12-29); the ticks and every rule from before do what they did:
--   python -I Tools/offline/run.py Tools/offline/targetwords.lua [forever|retail] < /dev/null
-- 1 the words themselves, every kind of target, in a fight, in the Calm Timer and out; 2 rules from before, as
-- ns.TargetWordsKept leaves them, against what they said (named ones and 6000 random ones, with combat the fight alone and
-- with the Calm Timer in it); 3 every place a rule is kept, and codes; 4 the ticks, and their rule in the editor and back.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client)
local fails, checks = 0, 0
local function Is(got, want, what)
	checks = checks + 1
	if got ~= want then
		fails = fails + 1
		if fails <= 25 then print(("  FAIL %s: got %s, want %s"):format(what, tostring(got), tostring(want))) end
	end
end

-- 1. The words, through the real facts.
local now, moment, unit = 5000, "quiet", nil
GetTime = function() return now end
InCombatLockdown = function() return moment == "fight" end
UnitAffectingCombat = function(u) return u == "player" and moment == "fight" end
ns.InCalm = function() return moment == "calm" end
UnitExists = function(u) return u == "player" or u == "target" and unit ~= nil end
UnitGUID = function(u) return u == "target" and unit and "Unit-" .. unit.name or nil end
UnitIsUnit = function(a, b) return a == b end
UnitIsDeadOrGhost = function(u) return u == "target" and unit and unit.dead or false end
UnitIsPlayer = function(u) return u == "player" or unit and unit.player or false end
UnitCanAttack = function(_, u) return u == "target" and unit and unit.attack or false end
UnitIsFriend = function(_, u) return u == "target" and unit and unit.friend or false end
UnitReaction = function() return unit and unit.reaction or 5 end
ns.HasTarget = function() return unit ~= nil end
local TARGETS = {
	{ name = "none" },
	{ name = "hostile NPC", attack = true, reaction = 2, enemy = true },
	{ name = "neutral NPC", attack = true, reaction = 4, enemy = true },
	{ name = "friendly NPC", friend = true, reaction = 5 },
	{ name = "enemy player", player = true, attack = true, reaction = 2, enemy = true },
	{ name = "enemy player with no flag", player = true, reaction = 2, enemy = true },
	{ name = "friendly player", player = true, friend = true, reaction = 5 },
	{ name = "dead mob", attack = true, reaction = 2, dead = true },
}
local MOMENTS = { "quiet", "fight", "calm" }
-- (The facts as they were: the three words out of real fights only.)
local function Was(facts)
	local was = {}
	for k, v in pairs(facts) do was[k] = v end
	if moment == "fight" then was.enemy, was.friendly, was.target = false, false, false end
	return was
end
local states = {} -- { new facts, old facts, alone, what }
for _, target in ipairs(TARGETS) do
	for _, at in ipairs(MOMENTS) do
		for _, alone in ipairs({ true, false }) do
			moment, unit, now = at, target.name ~= "none" and target or nil, now + 5
			ns.RefreshRuleFacts()
			local facts = alone and ns.RuleFactsNow() or ns.RuleFacts(at ~= "quiet", at == "fight")
			local what = target.name .. ", " .. at .. (alone and "" or ", the Calm Timer as combat")
			Is(facts.enemy, target.enemy or false, "enemy: " .. what)
			Is(facts.friendly, unit ~= nil and not target.enemy, "friendly: " .. what)
			Is(facts.target, unit ~= nil, "target: " .. what)
			Is(facts.combat, at == "fight", "combat: " .. what)
			Is(facts.enemy, (facts.hostile or facts.neutral) and not facts.targetdead or false, "enemy is hostile or neutral, alive: " .. what)
			local copy = {}
			for k, v in pairs(facts) do copy[k] = v end
			-- (ns.TargetWordsKept's rules are from when a row's own combat had the Calm Timer in it: ns.OneConditionKept
			-- comes after it, onecondition.lua.)
			copy.combat = at == "fight" or at == "calm" and not alone
			states[#states + 1] = { copy, Was(copy), alone, what }
		end
	end
end
Is(#states, #TARGETS * 6, "states")

-- 2. A rule from before says what it said.
local Kept = ns.TargetWordsKept
local function Same(rule)
	for _, alone in ipairs({ true, false }) do
		local text = Kept(rule, alone)
		local old, new = ns.CompileRule(rule), ns.CompileRule(text)
		if not (old and new) then return Is(false, true, "reads: " .. rule .. " -> " .. text) end
		for _, s in ipairs(states) do
			if s[3] == alone then
				local was, is = old(s[2]) and true or false, new(s[1]) and true or false
				if was ~= is then return Is(is, was, rule .. " -> " .. text .. " | " .. s[4]) end
			end
		end
		Is(true, true)
		Is(Kept(text, alone), text, "once is enough: " .. text)
	end
end
for _, each in ipairs({
	-- { rule, its text where combat is the fight alone, its text with the Calm Timer in it (nil: the same) }
	{ "enemy", "(enemy and not combat)", "(enemy and (calm or not combat))" },
	{ "Target", "(Target and not combat)", "(Target and (calm or not combat))" },
	{ "not enemy", "not (enemy and not combat)", "not (enemy and (calm or not combat))" },
	{ "enemy & group", "(enemy and not combat) & group", "(enemy and (calm or not combat)) & group" },
	-- (Settled by the fight: left alone.)
	{ "combat or enemy", "combat or enemy" }, { "enemy or friendly or combat or city", "enemy or friendly or combat or city" },
	{ "(not combat and enemy)", "(not combat and enemy)" }, { "nocombat and (enemy or group)", "nocombat and (enemy or group)" },
	{ "(enemy or group) and not combat", "(enemy or group) and not combat" }, { "(enemy and group) or combat", "(enemy and group) or combat" },
	{ "calm and enemy", "calm and enemy" },
	-- (Not words of ours.)
	{ 'zone:"enemy land" or hoverenemy or hostile', 'zone:"enemy land" or hoverenemy or hostile' },
	{ "enemyplayer or hostilenpc", "enemyplayer or hostilenpc" }, { "", "" }, { "enemy $ oops", "enemy $ oops" },
	-- (Not settled, near misses.)
	{ "combat and group or enemy", "combat and group or (enemy and not combat)", "combat and group or (enemy and (calm or not combat))" },
	{ "not combat or enemy", "not combat or (enemy and not combat)", "not combat or (enemy and (calm or not combat))" },
	{ "enemy[secs:5]", "(enemy[secs:5] and (calm[secs:5] or nocombat))" },
}) do
	Is(Kept(each[1], true), each[2], "fight alone: " .. each[1])
	Is(Kept(each[1], false), each[3] or each[2], "Calm Timer too: " .. each[1])
	Is(Kept(each[3] or each[2], false), each[3] or each[2], "once is enough: " .. each[1])
	if ns.CompileRule(each[1]) and not each[1]:find("%[") then Same(each[1]) end
end
math.randomseed(20261229)
local WORDS = { "enemy", "friendly", "target", "combat", "calm", "nocombat", "city", "hostile" }
local function Random(depth)
	local kind = depth > 0 and math.random(6) or 1
	if kind <= 2 then return WORDS[math.random(#WORDS)] end
	if kind == 3 then return "not " .. WORDS[math.random(#WORDS)] end
	if kind == 4 then return (math.random(3) == 1 and "not " or "") .. "(" .. Random(depth - 1) .. ")" end
	return Random(depth - 1) .. (kind == 5 and " and " or " or ") .. Random(depth - 1)
end
for _ = 1, 6000 do Same(Random(4)) end
-- (Held: against the old count, a second at a time, the Calm Timer as long as the hold.)
do
	local new = ns.CompileRule(Kept("enemy[secs:5]", true))
	local since = {}
	local function Hold(name, on, t)
		if not on then since[name] = nil return false end
		since[name] = since[name] or t
		return t - since[name] >= 5
	end
	for t = 0, 60 do
		local fight, calm, enemy = t >= 12 and t < 25, t >= 25 and t < 33, t >= 3 and t < 45 or t >= 47
		local old = Hold("old", enemy and not fight, t)
		local facts = { combat = fight, calm = calm, nocombat = not fight and not calm }
		facts["enemy[secs:5]"], facts["calm[secs:5]"] = Hold("enemy", enemy, t), Hold("calm", calm, t)
		Is(new(facts) and true or false, old, "enemy[secs:5] at " .. t .. " s")
	end
end

-- 3. Every place a rule is kept.
local FRAME, ALONE = "(enemy and (calm or not combat))", "(enemy and not combat)"
local function Store()
	return {
		frameRules = { player = "enemy", ["plate:YourTarget"] = "enemy", ["name:Friends"] = "enemy", npcWhen = "enemy",
			healVision = "enemy", ["hover:mine"] = "enemy", ["card:combatIn"] = "enemy", ["card:boss"] = "enemy", ["card:zone"] = "enemy" },
		rowWas = { ["player/rule"] = { ["frameRules|player"] = "enemy", ["combatShow|player"] = true } },
		cameraRows = { ["1.cond"] = "enemy", ["1.name"] = "enemy" },
		cooldownPlaceGroups = { { id = 1, name = "enemy", cql = "enemy" }, { id = 2, places = { any = true } } },
		combatSounds = "in#enemy#700@100", cardSounds_zone = "show#enemy#1@100;show##", cardTimeSounds = "dawn#enemy#8352@100;dusk##3605@100",
	}
end
local function Whole(t, what)
	local r = t.frameRules
	Is(r.player, FRAME, what .. ": a frame's row")
	Is(r["card:zone"], FRAME, what .. ": a card's")
	for _, key in ipairs({ "plate:YourTarget", "name:Friends", "npcWhen", "healVision", "hover:mine" }) do Is(r[key], ALONE, what .. ": " .. key) end
	Is(r["card:combatIn"], "enemy", what .. ": a fight's card, always counted")
	Is(r["card:boss"], "enemy", what .. ": the boss card, always counted")
	Is(t.rowWas["player/rule"]["frameRules|player"], FRAME, what .. ": a rule put by")
	Is(t.rowWas["player/rule"]["combatShow|player"], true, what .. ": a tick put by")
	Is(t.cameraRows["1.cond"], ALONE, what .. ": a trigger's Only if")
	Is(t.cameraRows["1.name"], "enemy", what .. ": a camera's name")
	Is(t.cooldownPlaceGroups[1].cql, ALONE, what .. ": a Cooldown Manager group's")
	Is(t.cooldownPlaceGroups[1].name, "enemy", what .. ": its name")
	Is(t.combatSounds, "in#enemy#700@100", what .. ": a fight's sounds, always counted")
	Is(t.cardSounds_zone, "show#" .. ALONE .. "#1@100;show##", what .. ": a card's sounds")
	Is(t.cardTimeSounds, "dawn#" .. ALONE .. "#8352@100;dusk##3605@100", what .. ": the times of day's sounds")
end
local db = ns.db
for key, value in pairs(Store()) do db[key] = value end
db.profiles, db.profileResetPoints = { Mine = Store() }, { Mine = Store() }
db.profileBackups = { Mine = { { settings = Store() } } }
db.deletedProfiles = { { backups = { { settings = Store() } } } }
db.targetWordsV1, ns.newInstall = nil, false
ns.RunMigrations()
Is(db.targetWordsV1, true, "the update ran")
for _ = 1, 2 do
	Whole(db, "live")
	Whole(db.profiles.Mine, "a saved profile")
	Whole(db.profileResetPoints.Mine, "a reset point")
	Whole(db.profileBackups.Mine[1].settings, "a backup")
	Whole(db.deletedProfiles[1].backups[1].settings, "a deleted profile's backup")
	ns.RunMigrations() -- (again: nothing more)
end
for _, since in ipairs({ 20270129, 20270130 }) do
	local read = ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = { frameRules = { player = "enemy" } } }))
	Is(read and read.settings.frameRules.player, since < 20270130 and FRAME or "enemy", "a shared code of " .. since)
end
for _, mark in ipairs({ "none", "fights" }) do
	local read = ns.ReadCameraShare(ns.PackCameraShare({ kind = "trigger", name = "M", npcWord = "target", targetWord = mark == "fights" and mark or nil,
		source = "event:X", triggers = { t1 = "event:X" }, defs = { t1 = { name = "X", cond = "enemy" } }, ["until"] = "move", camera = "cozy" }))
	Is(read and read.defs and read.defs[1] and read.defs[1].cond, mark == "none" and ALONE or "enemy", "a shared camera trigger, marked " .. mark)
end

-- 4. The ticks: out of fights as before, and the same as a rule, in the editor and back.
local GRID = { combat = true, nocombat = true, enemy = true, friendly = true, city = true }
for _, each in ipairs({ { { "enemy" }, "(enemy and nocombat)" }, { { "enemy", "friendly" }, "(enemy and nocombat) or (friendly and nocombat)" },
	{ { "combat", "enemy" }, "combat or calm or enemy" }, { { "city", "friendly" }, "(city and not taxi) or (friendly and nocombat)" } }) do
	local text = ns.GridRule(false, each[1])
	Is(text, each[2], "the ticks' words")
	local always, ticked = ns.ReadGridRule(text, GRID)
	Is(always, false, "back to ticks: " .. text)
	local n = 0
	for _ in pairs(ticked or {}) do n = n + 1 end
	Is(n, #each[1], "as many: " .. text)
	for _, word in ipairs(each[1]) do Is(ticked and ticked[word], true, word .. " ticked again: " .. text) end
end
Is(ns.ReadGridRule("enemy", GRID), nil, "a bare enemy stays a rule: it counts in fights")
Is(ns.ReadGridRule("target or city", GRID), nil, "a bare target too")
Is(ns.ReadGridRule("(enemy and not city)", GRID), nil, "another and isn't a tick")
local ROW = "micro"
db.frameRules[ROW] = nil
for _, list in ipairs({ "cineShow", "combatShow", "calmShow", "quietShow", "camShow", "enemyShow", "friendlyShow", "worldShow", "cityShow",
	"bgShow", "groupShow", "instanceShow" }) do
	db[list] = db[list] or {}
	db[list][ROW] = false
end
if db.rowFollow then db.rowFollow[ROW] = nil end
for _, combat in ipairs({ false, true }) do
	for _, foe in ipairs({ true, false }) do
		db.combatShow[ROW], db.enemyShow[ROW], db.friendlyShow[ROW] = combat, foe, not foe
		local rule = ns.CompileRule(ns.RowTicksRule(ROW))
		for _, target in ipairs(TARGETS) do
			for _, at in ipairs({ "quiet", "fight" }) do
				moment, unit, now = at, target.name ~= "none" and target or nil, now + 5
				local fits = unit ~= nil and (target.enemy or false) == foe
				local want = at == "fight" and combat or at == "quiet" and fits or false
				db.frameRules[ROW] = nil
				Is(ns.RowOnNow(ROW, false, true), want, ("ticks, %s, %s"):format(target.name, at))
				Is(rule(ns.RuleFactsFor(ROW)) and true or false, want, ("their rule, %s, %s"):format(target.name, at))
			end
		end
	end
end
-- luacheck: pop
print(fails == 0 and ("ALL PASS (%d checks, %s)"):format(checks, client) or ("%d of %d FAILED (%s)"):format(fails, checks, client))
if fails > 0 then os.exit(1) end
