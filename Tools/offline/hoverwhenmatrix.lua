-- A Mouseover group's Show in row replaced its When button (offline, Lua 5.1):
--   python -I Tools/offline/run.py Tools/offline/hoverwhenmatrix.lua [forever|retail] < /dev/null
-- Fix cards Tools/audits/2026-12-17-hover-group-off-blocks.md and
-- Tools/audits/2026-12-17-hover-when-to-show-in.md. Four parts:
--  1. The old When (Any time, Only out of combat, Only in combat) against the
--     new Show in rule, in a fight and out of one, both ways a rule gets
--     there (the migration, and a group met with its when still on it): every
--     cell must say what the old test (group.when ~= offWhen) said.
--  2. The mouse and the groups: a frame is blocked from coming up under the
--     mouse only when it is in groups and every one is Off (On; Off; deleted
--     or in none; Off and On: On wins).
--  3. The migration over every shape: live, each saved profile, each reset
--     point; once; nothing else touched; defaults in use untouched.
--  4. Names: a group of yours renamed keeps its Show in row.
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local fight = false
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return 100 end
	InCombatLockdown = function() return fight end
	UnitAffectingCombat = function() return fight end
end)
-- luacheck: pop
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local db = ns.db
db.frameRules = db.frameRules or {}
local WHENS = { "none", "calm", "combat" }

-- 1. Old When against the new rule (a matrix, Tools/offline/matrix.lua: the
-- audit kit runs it on the old code too, where the cell asks the old test).
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "hover-when-rule",
	fixed = { client = client },
	dims = {
		{ "via", { "migrated", "carried" } },
		{ "when", { "none", "calm", "combat" } },
		{ "fight", { "fighting", "out" } },
	},
	cell = function(c)
		local fighting = c.fight == "fighting"
		wipe(db.frameRules)
		local group = { name = "t", members = { "minimap" }, when = c.when ~= "none" and c.when or nil }
		db.hoverGroups = { group }
		if c.via == "migrated" then
			db.hoverWhenV1 = nil
			ns.RunMigrations()
		end
		if not ns.HoverGroupWorks then -- (the old code: its own test)
			local offWhen = fighting and "calm" or "combat"
			return (not group.off and group.when ~= offWhen) and "works" or "idle"
		end
		return ns.HoverGroupWorks(group, fighting) and "works" or "idle"
	end,
	expect = function(c)
		-- (The old test: group.when ~= offWhen, offWhen "calm" in a fight.)
		local offWhen = c.fight == "fighting" and "calm" or "combat"
		return (c.when == "none" or c.when ~= offWhen) and "works" or "idle"
	end,
})
for _, via in ipairs({ "migrated", "carried" }) do
	for _, when in ipairs(WHENS) do
		wipe(db.frameRules)
		local group = { name = "t", members = { "minimap" }, when = when ~= "none" and when or nil }
		db.hoverGroups = { group }
		if via == "migrated" then
			db.hoverWhenV1 = nil
			ns.RunMigrations()
		end
		ns.HoverGroupWorks(group, false)
		Check(("%s %s: when gone after the ask"):format(via, when), group.when == nil)
	end
end
-- A group turned Off never works, whatever its row.
do
	db.hoverGroups = { { name = "off", members = { "minimap" }, off = true } }
	Check("Off group: not working", ns.HoverGroupWorks(db.hoverGroups[1], false) == false)
end
-- The Raid Frame Manager's default: out of combat only (it was when = "calm").
do
	db.hoverGroups = nil
	wipe(db.frameRules)
	ns.SeedRuleDefaults = ns.SeedRuleDefaults
	for key, text in pairs(ns.RULE_DEFAULTS) do
		if db.frameRules[key] == nil then db.frameRules[key] = text end
	end
	local manager
	for _, group in ipairs(ns.GetHoverGroups()) do
		if group.preset == "raidmanager" then manager = group end
	end
	Check("default Raid Frame Manager group has no when", manager and manager.when == nil)
	Check("default Raid Frame Manager: out of combat works", manager and ns.HoverGroupWorks(manager, false) == true)
	Check("default Raid Frame Manager: in a fight, not", manager and ns.HoverGroupWorks(manager, true) == false)
end

-- 2. The mouse and the groups.
do
	local function Groups(...) db.hoverGroups = { ... } end
	local function G(name, members, off) return { name = name, members = members, off = off } end
	Groups(G("a", { "quests", "buffs" }), G("b", { "minimap" }, true))
	Check("On group's frame: comes up", ns.HoverRowBlocked("quests") == false)
	Check("Off group's frame: blocked", ns.HoverRowBlocked("minimap") == true)
	Check("in no group: comes up on its own", ns.HoverRowBlocked("chat") == false)
	Groups(G("a", { "quests" }, true), G("b", { "quests" }))
	Check("Off and On: On wins", ns.HoverRowBlocked("quests") == false)
	Groups(G("a", { "quests" }, true), G("b", { "quests" }, true))
	Check("Off and Off: blocked", ns.HoverRowBlocked("quests") == true)
	Groups(G("a", { "quests" }, true))
	table.remove(db.hoverGroups, 1)
	Check("group deleted: its frame comes up on its own", ns.HoverRowBlocked("quests") == false)
	db.hoverGroups = nil
	Check("defaults in use: a default's frame comes up", ns.HoverRowBlocked("quests") == false)
end

-- 2b. What the page's try-it stage says comes up (ns.HoverComesUp).
do
	local function Up(...) db.hoverGroups = { ... } end
	local function G(name, members, off) return { name = name, members = members, off = off } end
	local out = {}
	Up(G("a", { "quests", "buffs" }), G("b", { "minimap" }, true))
	Check("stage: On group brings its others", ns.HoverComesUp("quests", false, wipe(out)) == "group" and out[1] == "buffs")
	Check("stage: Off group brings nothing", ns.HoverComesUp("minimap", false, wipe(out)) == "blocked")
	Check("stage: in no group, alone", ns.HoverComesUp("chat", false, wipe(out)) == "alone")
	Up(G("a", { "quests", "buffs" }), G("b", { "quests", "bags" }, true))
	Check("stage: Off + On, the On one's frames only",
		ns.HoverComesUp("quests", false, wipe(out)) == "group" and #out == 1 and out[1] == "buffs")
	Up(G("a", { "quests", "buffs" }))
	db.frameRules["hover:a"] = "combat"
	Check("stage: a group not working here, alone", ns.HoverComesUp("quests", false, wipe(out)) == "alone")
	Check("stage: the same in a fight, its frames", ns.HoverComesUp("quests", true, wipe(out)) == "group")
	db.frameRules["hover:a"] = nil
end

-- 3. The migration over every shape.
do
	local function Shape(whenA, whenB)
		return { hoverGroups = { { name = "a", members = { "minimap" }, when = whenA },
			{ name = "b", preset = "raidmanager", members = { "raidmanager" }, when = whenB } }, frameRules = {} }
	end
	db.hoverGroups = nil
	db.profiles = { One = Shape("calm", nil), Two = Shape("combat", "calm"), Three = { frameRules = {} },
		Four = { hoverGroups = { { name = "a", members = {}, when = nil } } } }
	db.profileResetPoints = { One = Shape("combat", nil) }
	db.frameRules = {}
	db.hoverWhenV1 = nil
	ns.RunMigrations()
	Check("migration ran once", db.hoverWhenV1 == true)
	local one, two = db.profiles.One, db.profiles.Two
	Check("profile: calm -> not combat", one.frameRules["hover:a"] == "not combat", one.frameRules["hover:a"])
	Check("profile: manager with no when -> its own empty rule (Any time kept)",
		one.frameRules["hover:raidmanager"] == "", tostring(one.frameRules["hover:raidmanager"]))
	Check("profile: combat -> combat", two.frameRules["hover:a"] == "combat", two.frameRules["hover:a"])
	Check("profile: manager calm -> not combat", two.frameRules["hover:raidmanager"] == "not combat",
		two.frameRules["hover:raidmanager"])
	Check("profile: no when left on a group", one.hoverGroups[1].when == nil and two.hoverGroups[1].when == nil)
	Check("reset point: combat -> combat", db.profileResetPoints.One.frameRules["hover:a"] == "combat")
	Check("a profile with no groups: untouched", next(db.profiles.Three.frameRules) == nil
		and db.profiles.Three.hoverGroups == nil)
	Check("a group with no when: no rule written", db.profiles.Four.frameRules == nil)
	local before = one.frameRules["hover:a"]
	one.hoverGroups[1].when = "combat" -- (a later shape: not read again by the migration)
	ns.RunMigrations()
	Check("not run again", one.frameRules["hover:a"] == before)
	one.hoverGroups[1].when = nil
end

-- 4. A group of yours renamed keeps its Show in row.
do
	local group = { name = "mine", members = { "minimap" } }
	db.hoverGroups = { group }
	db.frameRules = { ["hover:mine"] = "combat" }
	db.combatShow = { ["hover:mine"] = true }
	local from = ns.HoverGroupRowKey(group)
	group.name = "yours"
	local to = ns.HoverGroupRowKey(group)
	Check("key follows the name", from == "hover:mine" and to == "hover:yours", from .. " -> " .. to)
	ns.RenameHoverGroupRow(db, from, to)
	Check("rename: rule moved", db.frameRules["hover:yours"] == "combat" and db.frameRules["hover:mine"] == nil)
	Check("rename: ticks moved", db.combatShow["hover:yours"] == true and db.combatShow["hover:mine"] == nil)
	Check("rename: still works as ruled", ns.HoverGroupWorks(group, true) == true
		and ns.HoverGroupWorks(group, false) == false)
end

print(fails == 0 and "PASS hoverwhenmatrix" or ("FAIL hoverwhenmatrix: " .. fails))
if fails > 0 then os.exit(1) end
