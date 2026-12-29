-- Rules' words are one condition each (2026-12-29); every rule from before says what it did:
--   python -I Tools/offline/run.py Tools/offline/onecondition.lua [forever|retail] < /dev/null
-- 1 ns.OneConditionKept's texts, named ones, and 5000 random rules in every state of the words it changes, old meaning
-- against new; 2 the held ones, second by second; 3 every place a rule is kept, and codes; 4 the ticks, as a rule and back,
-- in every state, on a frame's row and one read by the fight alone; 5 a fight's sounds and cards, at its edges; 6 the
-- editor's held brackets. (The words through the real facts: onewordmatrix.lua, on the old code too.)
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
local Kept = ns.OneConditionKept

-- 1. Each state twice: the facts as they are, and as they were.
local states = { [true] = {}, [false] = {} }
for _, alone in ipairs({ true, false }) do
	for _, at in ipairs({ "quiet", "fight", "calm" }) do
		for _, foe in ipairs({ "none", "red", "yellow", "deadred", "deadyellow", "friend", "boss" }) do
			for _, way in ipairs({ "still", "run", "autorun", "rpwalk", "flight", "stunned" }) do
				for _, place in ipairs({ "world", "city", "inn" }) do
					local enemy, flight = foe == "red" or foe == "yellow" or foe == "boss", way == "flight"
					local is = { calm = at == "calm", nocombat = at == "quiet", combat = at == "fight", enemy = enemy, target = foe ~= "none",
						friendly = foe ~= "none" and not enemy, hostile = foe == "red" or foe == "deadred" or foe == "boss",
						neutral = foe == "yellow" or foe == "deadyellow", targetboss = foe == "boss", boss = foe == "boss" and at == "fight",
						taxi = flight, moving = way ~= "still" and way ~= "stunned", fast = flight, controlled = flight or way == "stunned",
						autorun = way == "autorun", rpwalk = way == "rpwalk", city = place == "city", inn = place == "inn",
						world = place ~= "city" or flight, group = at == "calm" }
					local was = {}
					for k, v in pairs(is) do was[k] = v end
					was.combat = at == "fight" or at == "calm" and not alone
					was.boss = foe == "boss"
					was.hostile, was.neutral = is.hostile and enemy, is.neutral and enemy
					was.autorun = is.autorun or is.rpwalk
					for _, word in ipairs({ "moving", "fast", "controlled", "city", "inn" }) do was[word] = is[word] and not flight end
					for _, prefix in ipairs({ "hover", "focus" }) do
						for _, word in ipairs({ "enemy", "hostile", "neutral" }) do is[prefix .. word], was[prefix .. word] = is[word], was[word] end
					end
					table.insert(states[alone], { is, was, at .. " " .. foe .. " " .. way .. " " .. place })
				end
			end
		end
	end
end
local function Same(rule)
	for _, alone in ipairs({ true, false }) do
		local text = Kept(rule, alone)
		local old, new = ns.CompileRule(rule), ns.CompileRule(text)
		if not (old and new) then return Is(false, true, "reads: " .. rule .. " -> " .. text) end
		Is(Kept(text, alone), text, "once is enough: " .. rule)
		local off
		for _, s in ipairs(states[alone]) do
			if (old(s[2]) and true or false) ~= (new(s[1]) and true or false) then off = off or s[3] end
		end
		Is(off, nil, rule .. " -> " .. text .. (alone and ", the fight alone" or ", with the Calm Timer"))
	end
end
for _, each in ipairs({
	-- { rule, its text on a frame's row, its text where the fight is the fight alone (nil: the same) }
	{ "combat", "combat or calm", "combat" }, { "Combat", "Combat or calm", "Combat" },
	{ "not combat", "nocombat", "not combat" }, { "!combat", "nocombat", "!combat" },
	{ "combat or calm", "combat or calm" }, { "(calm or city and not taxi) or combat", "(calm or city and not taxi) or combat or calm", "(calm or city and not taxi) or combat" },
	{ "combat and not calm", "combat and not calm" }, { "nocombat and combat", "nocombat and combat" },
	{ "enemy and not combat", "enemy and nocombat", "enemy and not combat" },
	{ "boss", "boss or (enemy and targetboss)" }, { "not boss", "not (boss or (enemy and targetboss))" },
	{ "targetboss", "targetboss" },
	{ "hostile", "hostile and enemy" }, { "hoverhostile", "hoverhostile and hoverenemy" },
	{ "focusneutral or neutral", "(focusneutral and focusenemy) or (neutral and enemy)" }, { "enemy and hostile", "enemy and hostile" },
	{ "player and npc", "player and npc" },
	{ "moving", "moving and not taxi" }, { "moving and not taxi", "moving and not taxi" }, { "not taxi and (fast or group)", "not taxi and (fast or group)" },
	{ "city or taxi", "city or taxi" }, { "world or city", "world or city" }, { "world and city", "world and city and not taxi" },
	{ "not city", "not (city and not taxi)" }, { "inn", "inn and not taxi" }, { "controlled", "controlled and not taxi" },
	{ "group and combat", "group and (combat or calm)", "group and combat" }, { "group or (combat)", "group or (combat or calm)", "group or (combat)" },
	{ "autorun", "autorun or rpwalk" }, { "autorun or rpwalk", "autorun or rpwalk" }, { "autorun and not rpwalk", "autorun and not rpwalk" },
	{ "rpwalk", "rpwalk" }, { "taxi", "taxi" }, { "world", "world" },
	{ "combat[secs:5]", "(combat or calm)[secs:5]", "(combat and (combat or calm)[secs:5])" },
	{ "autorun[secs:15]", "(autorun or rpwalk)[secs:15]" }, { "boss[secs:3]", "(boss or (enemy and targetboss))[secs:3]" },
	{ "nocombat[secs:5]", "nocombat[secs:5]" },
	-- (Not words of ours, or not read.)
	{ 'zone:"combat city" or aura:5', 'zone:"combat city" or aura:5' }, { "", "" }, { "combat $ oops", "combat $ oops" },
}) do
	Is(Kept(each[1], false), each[2], "a frame's row: " .. each[1])
	Is(Kept(each[1], true), each[3] or each[2], "the fight alone: " .. each[1])
	Is(Kept(each[2], false), each[2], "once is enough: " .. each[1])
	Is(Kept(each[3] or each[2], true), each[3] or each[2], "once is enough, alone: " .. each[1])
	if ns.CompileRule(each[1]) and not each[1]:find("[%[:]") then Same(each[1]) end
end
Is(Kept(nil, true), nil, "no rule")
math.randomseed(20261229)
local WORDS = { "combat", "nocombat", "calm", "boss", "enemy", "hostile", "neutral", "moving", "fast", "controlled", "city", "inn", "world",
	"taxi", "autorun", "rpwalk", "group", "hoverhostile", "focusneutral" }
local function Random(depth)
	local kind = depth > 0 and math.random(6) or 1
	if kind <= 2 then return WORDS[math.random(#WORDS)] end
	if kind == 3 then return "not " .. WORDS[math.random(#WORDS)] end
	if kind == 4 then return (math.random(3) == 1 and "not " or "") .. "(" .. Random(depth - 1) .. ")" end
	return Random(depth - 1) .. (kind == 5 and " and " or " or ") .. Random(depth - 1)
end
for _ = 1, 5000 do Same(Random(4)) end

-- 2. Held: the brackets' own count, against the old word's.
do
	local now, moment, way = 1000, "quiet", "still"
	GetTime = function() return now end
	InCombatLockdown = function() return moment == "fight" end
	UnitAffectingCombat = function(u) return u == "player" and moment == "fight" end
	ns.InCalm = function() return moment == "calm" end
	ns.OnTaxi = function() return false end
	ns.IsRPWalking = function() return way == "rpwalk" end
	ns.IsAutoRunning = function() return way == "autorun" end
	local since = {}
	local function Hold(name, on)
		if not on then since[name] = nil return false end
		since[name] = since[name] or now
		return now - since[name] >= 5
	end
	local frame, alone = ns.CompileRule(Kept("combat[secs:5]", false)), ns.CompileRule(Kept("combat[secs:5]", true))
	local auto, calmly = ns.CompileRule(Kept("autorun[secs:5]", false)), ns.CompileRule(Kept("nocombat[secs:5]", false))
	for t = 0, 70 do
		now = 1000 + t
		moment = (t >= 10 and t < 13 or t >= 30 and t < 40) and "fight" or (t >= 13 and t < 17 or t >= 40 and t < 48) and "calm" or "quiet"
		way = t >= 3 and t < 6 and "autorun" or t >= 6 and t < 20 and "rpwalk" or t >= 22 and t < 25 and "autorun" or "still"
		ns.playerMoving = way ~= "still"
		local held = Hold("combat", moment ~= "quiet")
		local autoHeld, calmHeld = Hold("auto", way ~= "still"), Hold("nocombat", moment == "quiet")
		for _, key in ipairs({ "micro", "npcWhen" }) do
			local facts = ns.RuleFactsFor(key)
			local test = key == "micro" and frame or alone
			Is(test(facts) and true or false, held and (key == "micro" or moment == "fight"), ("combat[secs:5] on %s at %d s"):format(key, t))
			Is(auto(facts) and true or false, autoHeld, ("autorun[secs:5] on %s at %d s"):format(key, t))
			Is(calmly(facts) and true or false, calmHeld, ("nocombat[secs:5] on %s at %d s"):format(key, t))
		end
	end
	for _, bad in ipairs({ "(combat[secs:5] or calm)[secs:5]", "(entering or combat)[secs:5]", "(combat or calm)[secs:]", "((combat)[secs:2])[secs:3]" }) do
		Is(ns.CompileRule(bad), nil, "doesn't read: " .. bad)
	end
	Is(ns.CompileRule("not (combat or calm)[secs:2] and city") ~= nil, true, "held brackets after not, before and")
end

-- 3. Every place a rule is kept.
local FRAME, ALONE = "(combat or calm) and city and not taxi", "combat and city and not taxi"
local Store
function Store(deep)
	local rule = "combat and city"
	return {
		frameRules = { player = rule, ["plate:YourTarget"] = rule, ["name:Friends"] = rule, npcWhen = rule, healVision = rule,
			["hover:mine"] = rule, ["card:zone"] = rule, ["card:combatOut"] = "boss or city", ["card:boss"] = "boss" },
		rowWas = { ["player/rule"] = { ["frameRules|player"] = rule, ["combatShow|player"] = true } },
		cameraRows = { ["1.cond"] = rule, ["1.name"] = rule },
		cooldownPlaceGroups = { { id = 1, name = rule, cql = rule }, { id = 2, places = { any = true } } },
		combatSounds = "in#boss#6140@100;kill#boss#;wipe#boss#;in#city#700@100;out#boss#698@100",
		cardSounds_zone = "show#" .. rule .. "#1@100;show##", cardTimeSounds = "dawn#" .. rule .. "#8352@100;dusk##3605@100",
		padStash = not deep and { pad = Store(true) } or nil,
	}
end
local Whole
function Whole(t, what)
	local r = t.frameRules
	Is(r.player, FRAME, what .. ": a frame's row")
	Is(r["card:zone"], FRAME, what .. ": a card's")
	for _, key in ipairs({ "plate:YourTarget", "name:Friends", "npcWhen", "healVision", "hover:mine" }) do Is(r[key], ALONE, what .. ": " .. key) end
	Is(r["card:combatOut"], "boss or (enemy and targetboss) or (city and not taxi)", what .. ": the fight's end card")
	Is(r["card:boss"], "boss or (enemy and targetboss)", what .. ": the boss card")
	Is(t.rowWas["player/rule"]["frameRules|player"], FRAME, what .. ": a rule put by")
	Is(t.rowWas["player/rule"]["combatShow|player"], true, what .. ": a tick put by")
	Is(t.cameraRows["1.cond"], ALONE, what .. ": a trigger's Only if")
	Is(t.cameraRows["1.name"], "combat and city", what .. ": a camera's name")
	Is(t.cooldownPlaceGroups[1].cql, ALONE, what .. ": a Cooldown Manager group's")
	Is(t.cooldownPlaceGroups[1].name, "combat and city", what .. ": its name")
	Is(t.combatSounds, "in#boss#6140@100;kill#boss#;wipe#boss#;in#city and not taxi#700@100;out#boss or (enemy and targetboss)#698@100",
		what .. ": a fight's sounds")
	Is(t.cardSounds_zone, "show#" .. ALONE .. "#1@100;show##", what .. ": a card's sounds")
	Is(t.cardTimeSounds, "dawn#" .. ALONE .. "#8352@100;dusk##3605@100", what .. ": the times of day's sounds")
	if t.padStash then Whole(t.padStash.pad, what .. ", the gamepad's copy") end
end
Is((function() local s = { frameRules = { ["effect:inn"] = "inn", ["effect:haze"] = "inn" } } ns.OneConditionForImport(s)
	return s.frameRules["effect:inn"] .. ", " .. s.frameRules["effect:haze"] end)(), "inn, inn and not taxi", "a row's own start rule stays")
local db = ns.db
for key, value in pairs(Store()) do db[key] = value end
db.profiles, db.profileResetPoints = { Mine = Store() }, { Mine = Store() }
db.profileBackups = { Mine = { { settings = Store() } } }
db.deletedProfiles = { { backups = { { settings = Store() } } } }
db.oneConditionV1, ns.newInstall = nil, false
ns.RunMigrations()
Is(db.oneConditionV1, true, "the update ran")
for _ = 1, 2 do
	Whole(db, "live")
	Whole(db.profiles.Mine, "a saved profile")
	Whole(db.profileResetPoints.Mine, "a reset point")
	Whole(db.profileBackups.Mine[1].settings, "a backup")
	Whole(db.deletedProfiles[1].backups[1].settings, "a deleted profile's backup")
	db.oneConditionV1 = nil -- (twice: nothing more)
	ns.RunMigrations()
end
for _, since in ipairs({ 20270130, 20270131 }) do
	local read = ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = { frameRules = { player = "combat and city" } } }))
	Is(read and read.settings.frameRules.player, since < 20270131 and FRAME or "combat and city", "a shared code of " .. since)
end
for _, mark in ipairs({ "none", "one" }) do
	local read = ns.ReadCameraShare(ns.PackCameraShare({ kind = "trigger", name = "M", npcWord = "target", targetWord = "fights",
		oneWord = mark == "one" and mark or nil, source = "event:X", triggers = { t1 = "event:X" },
		defs = { t1 = { name = "X", cond = "combat and city" } }, ["until"] = "move", camera = "cozy" }))
	Is(read and read.defs and read.defs[1] and read.defs[1].cond, mark == "none" and ALONE or "combat and city", "a shared camera trigger, marked " .. mark)
end
-- (Shipped rules: written the new way already.)
for key, rule in pairs(ns.RULE_DEFAULTS) do
	if type(rule) == "string" and rule ~= "inn" then Is(Kept(rule, ns.RuleFightAlone(key)), rule, "the start rule of " .. key) end
end

-- 4. The ticks: what they did, as a rule and back.
local TICKS = { "combat", "nocombat", "enemy", "friendly", "city", "inn", "world", "group" }
local GRID = {}
for _, word in ipairs(TICKS) do GRID[word] = true end
for _, alone in ipairs({ true, false }) do
	for bits = 1, 2 ^ #TICKS - 1 do
		local words, on, left = {}, {}, bits
		for _, word in ipairs(TICKS) do
			if left % 2 == 1 then words[#words + 1], on[word] = word, true end
			left = math.floor(left / 2)
		end
		local text = ns.GridRule(false, words, alone)
		local always, ticked = ns.ReadGridRule(text, GRID, alone)
		Is(always, false, "back to ticks: " .. text)
		for _, word in ipairs(TICKS) do Is(ticked and ticked[word] or false, on[word] or false, word .. " from " .. text) end
		local test, off = ns.CompileRule(text), nil
		for _, s in ipairs(states[alone]) do
			-- (A tick: the old word's answer, enemy and friendly out of fights only.)
			local was, want = s[2], false
			for _, word in ipairs(words) do
				want = want or was[word] and not ((word == "enemy" or word == "friendly") and was.combat) or false
			end
			if (test(s[1]) and true or false) ~= want then off = off or s[3] end
		end
		Is(off, nil, "the ticks' answer: " .. text)
	end
end
for _, each in ipairs({ { "combat", false }, { "calm", false }, { "city", false }, { "city", true }, { "calm", true }, { "(city and not combat)", true } }) do
	Is((ns.ReadGridRule(each[1], GRID, each[2])), nil, "stays a rule: " .. each[1])
end
Is((ns.ReadGridRule("combat", GRID, true)), false, "the fight alone, where the tick is")
Is((ns.ReadGridRule("world or city", GRID, false)), false, "city beside world")

-- 5. A fight's edges: the sounds' and cards' rules, old and rewritten, the same.
do
	local target
	UnitIsUnit = function(a, b) return a == b end
	IsEncounterInProgress = function() return false end
	UnitExists = function(u) return u == "player" or u == "target" and target ~= nil end
	UnitCanAttack = function(_, u) return u == "target" and target ~= nil end
	UnitIsDeadOrGhost = function() return false end
	UnitGUID = function(u) return u == "target" and target and "Creature-0-0-0-0-7-1" or nil end
	UnitClassification = function(u) return u == "target" and target or "normal" end
	ns.HasTarget = function() return target ~= nil end
	for _, edge in ipairs({ "enter", "leave" }) do
		for _, foe in ipairs({ "worldboss", "none" }) do
			target = foe ~= "none" and foe or nil
			-- (As the game: in the fight as it starts, out of it as it ends.)
			InCombatLockdown = function() return false end
			UnitAffectingCombat = function(u) return u == "player" and edge == "enter" end
			ns.InCalm = function() return edge == "leave" end
			ns.combatEdge = edge
			ns.RefreshRuleFacts()
			local facts = ns.RuleFactsNow()
			local side = edge == "enter" and "in" or "out"
			Is(ns.CompileRule(Kept("boss", true, side))(facts) and true or false, foe == "worldboss", "boss sounds, " .. edge .. ", " .. foe)
			Is(ns.CompileRule(Kept("boss", false, true))(ns.RuleFactsFor("card:boss")) and true or false, foe == "worldboss",
				"boss card, " .. edge .. ", " .. foe)
			ns.combatEdge = nil
		end
	end
end

-- 6. The editor: held brackets stay whole.
for _, rule in ipairs({ "(combat or calm)[secs:5]", "city and (combat or calm)[secs:5]", "not (autorun or rpwalk)[secs:15] or city" }) do
	local plain = ns.ColoredRule(rule):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	Is(plain, rule, "colored: the same words")
end
-- luacheck: pop
print(fails == 0 and ("ALL PASS (%d checks, %s)"):format(checks, client) or ("%d of %d FAILED (%s)"):format(fails, checks, client))
if fails > 0 then os.exit(1) end
