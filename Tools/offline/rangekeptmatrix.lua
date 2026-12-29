-- Range Vision's kept answers about your spells (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-28-range-spells-kept.md):
--   python -I Tools/offline/run.py Tools/offline/rangekeptmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/rangekeptmatrix.lua forever --base <ref>
-- Each spell's name, ranges and whether it's an attack are kept till your
-- spells or talents change, where every look at your bars asked the game again.
-- range-kept, each cell: the attack Auto goes by and whether an enemy at 33
--   yards says out of range, after a change. change: a talent gives Frostbolt
--   36 yards; its rank changes to 36 (spells changed); a new spell (Fireball,
--   35) learned and put on the bars, the game knowing it at once, or only a
--   second after the bars did (late); Frostbolt taken off the bars; nothing.
--   asleep: Range Vision off through the change, or not. macro: the attack
--   in a macro, or on a button.
-- Then, not cells: the calls 40 bar changes make, kept and not.
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, RH, Run = env.ns, env.RH, env.Run
ns.IsCineModeOn = function() return false end
local P = RH.Places()
local SPELLS, byName, bars, macros, yards
local asked, harmful = 0, 0
local function Spells(frost, fire)
	SPELLS = { [116] = { name = "Frostbolt", max = frost }, [2136] = { name = "Fire Blast", max = 20 },
		[133] = fire and { name = "Fireball", max = 35 } or nil }
	byName = {}
	for id, spell in pairs(SPELLS) do byName[spell.name] = id end
end
Spells(30)
bars, macros, yards = {}, {}, 33
GetActionInfo = function(slot)
	local on = bars[slot]
	if type(on) == "string" then return "macro", slot end
	if on then return "spell", on end
end
GetMacroInfo = function(i) if macros[i] then return "m" .. i, 1, macros[i] end end
C_Spell.GetSpellInfo = function(id)
	asked = asked + 1
	id = byName[id] or id
	local spell = SPELLS[id]
	if spell then return { name = spell.name, spellID = id, minRange = 0, maxRange = spell.max } end
end
C_Spell.GetSpellName = function(id) return SPELLS[id] and SPELLS[id].name end
C_Spell.IsSpellHarmful = function(id) harmful = harmful + 1 return SPELLS[id] ~= nil end
C_Spell.IsSpellInRange = function(id, unit)
	local spell = SPELLS[id]
	if unit == "target" and env.target.exists and spell then return yards <= spell.max end
end
CheckInteractDistance = function() return false end
local function Set(list)
	bars, macros = {}, {}
	for i, on in ipairs(list) do
		bars[i] = on
		if type(on) == "string" then macros[i] = "#showtooltip\n/cast [harm] " .. on end
	end
end
local function Fire(...) for _, event in ipairs({ ... }) do env.wow.Fire(event) end end
local function Enemy()
	env.Target(false)
	Run(0.3)
	env.Target(true)
	ns.RangeHintRefresh()
	Run(0.5)
end
env.Only("rangeLookTrail:chevrons")
ns.RangeHintPickSpell("auto")
local TALENTS = client == "retail" and "PLAYER_TALENT_UPDATE" or "CHARACTER_POINTS_CHANGED"

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "range-kept",
	fixed = { client = client },
	dims = {
		{ "change", { "none", "talent", "rank", "learned", "late", "removed" } },
		{ "asleep", { "no", "yes" } },
		{ "macro", { "no", "yes" } },
	},
	cell = function(c)
		local frost, fire, blast = 116, 133, 2136
		if c.macro == "yes" then frost, fire, blast = "Frostbolt", "Fireball", "Fire Blast" end
		Spells(30)
		Set({ frost, blast })
		env.now = env.now + 120
		Fire("UPDATE_MACROS", "SPELLS_CHANGED", "ACTIONBAR_SLOT_CHANGED")
		Enemy()
		local before = (P.You.show and "out " or "in ") .. tostring(SPELLS[P.You.spell] and SPELLS[P.You.spell].name)
		if c.asleep == "yes" then
			ns.db.handleRangeHint = false
			if ns.BumpSettings then ns.BumpSettings() end
			ns.RangeHintRefresh()
			Run(0.5)
		end
		if c.change == "talent" then
			Spells(36)
			Fire(TALENTS)
		elseif c.change == "rank" then
			Spells(36)
			Fire("SPELLS_CHANGED")
		elseif c.change == "learned" then
			Spells(30, true)
			Set({ frost, blast, fire })
			Fire("SPELLS_CHANGED", "UPDATE_MACROS", "ACTIONBAR_SLOT_CHANGED")
		elseif c.change == "late" then
			-- (On the bars first, looked at, the game not knowing it yet.)
			Set({ blast, fire })
			Fire("UPDATE_MACROS", "ACTIONBAR_SLOT_CHANGED")
			Enemy()
			Spells(30, true)
			Fire("UPDATE_MACROS", "ACTIONBAR_SLOT_CHANGED")
		elseif c.change == "removed" then
			Set({ blast })
			Fire("UPDATE_MACROS", "ACTIONBAR_SLOT_CHANGED")
		end
		env.now = env.now + 120
		if c.asleep == "yes" then
			ns.db.handleRangeHint = true
			if ns.BumpSettings then ns.BumpSettings() end
		end
		Enemy()
		return before .. " > " .. (P.You.show and "out " or "in ")
			.. tostring(SPELLS[P.You.spell] and SPELLS[P.You.spell].name)
	end,
	pins = {
		{ "change=none", "out Frostbolt > out Frostbolt" },
		{ "change=talent", "out Frostbolt > in Frostbolt" },
		{ "change=rank", "out Frostbolt > in Frostbolt" },
		{ "change=learned", "out Frostbolt > in Fireball" },
		{ "change=late", "out Frostbolt > in Fireball" },
		{ "change=removed", "out Frostbolt > out Fire Blast" },
	},
})

-- What 40 bar changes with an enemy up cost, asked and kept.
local function Count(old)
	ns.perfOld = { rangeKept = old or nil }
	Spells(30, true)
	local list = {}
	for i = 1, 60 do list[i] = ({ 116, 133, 2136 })[i % 3 + 1] end
	Set(list)
	Fire("UPDATE_MACROS", "SPELLS_CHANGED", "ACTIONBAR_SLOT_CHANGED")
	Enemy()
	asked, harmful = 0, 0
	for _ = 1, 40 do
		Fire("ACTIONBAR_SLOT_CHANGED")
		Run(0.3)
	end
	return asked, harmful
end
local oldInfo, oldHarm = Count(true)
local newInfo, newHarm = Count(false)
print(("%s 40 bar changes, 60 attacks on the bars: %d spell tables and %d attack questions asked, %d and %d before"):format(
	(newInfo * 20 <= oldInfo) and "PASS" or "NOTE", newInfo, newHarm, oldInfo, oldHarm))
-- luacheck: pop
