-- A saved rule as the updates of 2026-12-29 left it, read back into the dropdowns (UI/GridRows.lua's ns.ReadGridRule; B316;
-- card Tools/audits/2026-12-29-rule-back.md; the audit kit's matrix):
--   python -I Tools/offline/run.py Tools/offline/rulebackmatrix.lua [forever|retail] < /dev/null
-- was: the rule before the updates. reader: a frame's row, or one that goes by the fight alone. Each cell: what's ticked, or
-- "stays a rule"; and "DIFFERS" where the ticks, as a rule, don't say what the rule did.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function() end)
local WORDS = { "combat", "nocombat", "enemy", "friendly", "city", "inn", "world" }
local GRID = {}
for _, word in ipairs(WORDS) do GRID[word] = true end
-- (Every state those words can be in together: a fight, the Calm Timer or neither; a target; a place; a flight.)
local states = {}
for _, fight in ipairs({ "none", "fight", "calm" }) do
	for _, target in ipairs({ "none", "enemy", "friendly" }) do
		for _, place in ipairs({ "world", "city", "inn" }) do
			for _, taxi in ipairs({ false, true }) do
				states[#states + 1] = { always = true, combat = fight == "fight", calm = fight == "calm", nocombat = fight == "none",
					enemy = target == "enemy", friendly = target == "friendly", target = target ~= "none",
					city = place == "city", inn = place == "inn", world = taxi or place == "world", taxi = taxi }
			end
		end
	end
end
local RULES = { "city", "inn", "city or inn", "combat", "enemy", "friendly or city", "enemy or combat", "always or enemy", "enemy or nocombat" }
dofile("Tools/offline/matrix.lua").Run({
	name = "rule-back", fixed = { client = client }, dims = { { "reader", { "frame", "fight alone" } }, { "was", RULES } },
	cell = function(c)
		local alone = c.reader == "fight alone"
		local rule = ns.OneConditionKept(ns.TargetWordsKept(c.was, alone), alone)
		local always, ticked = ns.ReadGridRule(rule, GRID, alone)
		if always == nil then return "stays a rule" end
		local words = {}
		for _, word in ipairs(WORDS) do if ticked[word] then words[#words + 1] = word end end
		local a, b = ns.CompileRule(rule), ns.CompileRule(ns.GridRule(always, words, alone))
		local differs = false
		for _, facts in ipairs(states) do
			if (a(facts) and true or false) ~= (b(facts) and true or false) then differs = true end
		end
		return (always and "always " or "") .. table.concat(words, " ") .. (differs and " DIFFERS" or "")
	end,
	expect = function(c)
		-- (The target ticks are out of the Calm Timer too on a frame's row, those rules aren't: the ticks would say something else.)
		if c.reader == "frame" and (c.was == "enemy" or c.was == "friendly or city" or c.was == "enemy or nocombat") then return "stays a rule" end
		return ({ city = "city", inn = "inn", ["city or inn"] = "city inn", combat = "combat", enemy = "enemy", ["friendly or city"] = "friendly city",
			["enemy or combat"] = "combat enemy", ["always or enemy"] = "always enemy", ["enemy or nocombat"] = "nocombat enemy" })[c.was]
	end,
})
