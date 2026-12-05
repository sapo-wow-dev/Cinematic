-- The yards rings (Frames.lua ns.UnitWithinYards, Enemies in ~30 yd and the
-- Smart rows' Within / Past) after a bar slot changes (the audit kit's
-- matrix, Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/ringslotmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/ringslotmatrix.lua --base <ref>
-- Bars: Bolt (harmful, 30), Shock (harmful, 20), Charge (harmful, 8-25: a
-- least range, never a ring), Heal (helpful, 40). Then one event: a slot's
-- event with nothing changed in it; a new spell put in a slot (Jab, 20: its
-- yards already Shock's; Lance, 36: new yards); a slot cleared (Bolt's: a
-- ring's spell; Charge's: not one); slot 0 (every slot); SPELLS_CHANGED.
-- Each cell, after the next ask: the harmful and helpful rings (yards:spell),
-- whether an enemy 35 yd away is within ~36, and how many whole reads of
-- the spellbook and bars it took (reads=).
-- The rule (user audit 2026-12-05): a slot's event looks at that slot alone;
-- the whole read only when the rings can change. The rings and answers the
-- same as before. Old code: ns.perfOld.ringSlot (the "old" dimension; on code
-- from before it, the same as old=no).
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 100
local SPELLS = {
	[101] = { name = "Bolt", max = 30, harmful = true },
	[102] = { name = "Shock", max = 20, harmful = true },
	[103] = { name = "Charge", min = 8, max = 25, harmful = true },
	[201] = { name = "Heal", max = 40, helpful = true },
	[104] = { name = "Jab", max = 20, harmful = true },
	[105] = { name = "Lance", max = 36, harmful = true },
}
local START = { 101, 102, 103, 201 }
local slots = {}
local units = { nameplate1 = { yards = 35, enemy = true } }
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	CheckInteractDistance = function() return nil end
	GetActionInfo = function(slot)
		if slots[slot] then return "spell", slots[slot] end
	end
	C_SpellBook = nil
	C_Spell = C_Spell or {}
	C_Spell.GetSpellInfo = function(id)
		local s = SPELLS[id]
		return s and { name = s.name, minRange = s.min or 0, maxRange = s.max }
	end
	C_Spell.GetSpellName = function(id) return SPELLS[id] and SPELLS[id].name end
	C_Spell.IsSpellHarmful = function(id) return SPELLS[id] and SPELLS[id].harmful or false end
	C_Spell.IsSpellHelpful = function(id) return SPELLS[id] and SPELLS[id].helpful or false end
	C_Spell.IsSpellInRange = function(id, unit)
		local s, u = SPELLS[id], units[unit]
		if not (s and u) then return nil end
		if s.harmful and not u.enemy or s.helpful and u.enemy then return nil end
		return u.yards <= s.max
	end
end)
ns.IsEnemyUnit = function(unit) return units[unit] and units[unit].enemy end
-- luacheck: pop

local function Rings(list)
	local parts = {}
	for _, ring in ipairs(list) do
		parts[#parts + 1] = ("%d:%s"):format(ring.yards, SPELLS[ring.id] and SPELLS[ring.id].name or tostring(ring.id))
	end
	return #parts > 0 and table.concat(parts, ",") or "none"
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "ring-slot",
	fixed = { client = client },
	dims = {
		{ "old", { "no", "yes" } },
		{ "event", { "same", "jab", "lance", "boltLeft", "chargeLeft", "all", "spells" } },
	},
	cell = function(c)
		ns.perfOld = c.old == "yes" and { ringSlot = true } or nil
		-- (A clean start: the starting bars read whole.)
		wipe(slots)
		for i, id in ipairs(START) do slots[i] = id end
		wow.Fire("SPELLS_CHANGED")
		now = now + 1
		ns.UnitWithinYards("nameplate1", 30)
		local reads = ns.ringCount.reads
		if c.event == "same" then
			wow.Fire("ACTIONBAR_SLOT_CHANGED", 2)
		elseif c.event == "jab" then
			slots[7] = 104
			wow.Fire("ACTIONBAR_SLOT_CHANGED", 7)
		elseif c.event == "lance" then
			slots[7] = 105
			wow.Fire("ACTIONBAR_SLOT_CHANGED", 7)
		elseif c.event == "boltLeft" then
			slots[1] = nil
			wow.Fire("ACTIONBAR_SLOT_CHANGED", 1)
		elseif c.event == "chargeLeft" then
			slots[3] = nil
			wow.Fire("ACTIONBAR_SLOT_CHANGED", 3)
		elseif c.event == "all" then
			wow.Fire("ACTIONBAR_SLOT_CHANGED", 0)
		elseif c.event == "spells" then
			wow.Fire("SPELLS_CHANGED")
		end
		now = now + 1
		local within = ns.UnitWithinYards("nameplate1", 36)
		local rings = ns.YardsRings()
		local out = ("harmful=%s helpful=%s within36=%s reads=%d"):format(Rings(rings.harmful), Rings(rings.helpful),
			tostring(within), ns.ringCount.reads - reads)
		ns.perfOld = nil
		return out
	end,
	pins = {
		-- (The rings and the answer: every cell as the old code's. Bolt 30 and
		-- Shock 20 the harmful rings (Charge has a least range), Heal 40 the
		-- helpful one; Lance adds 36 (the enemy at 35 then within ~36, by it);
		-- Bolt gone takes its 30 away (Shock 20 then nearest 36: not within).)
		{ "", "harmful=20:Shock,30:Bolt helpful=40:Heal within36=false reads=1" },
		{ "event=lance", "harmful=20:Shock,30:Bolt,36:Lance helpful=40:Heal within36=true reads=1" },
		{ "event=boltLeft", "harmful=20:Shock helpful=40:Heal within36=false reads=1" },
		-- (New: a slot's event that can't change the rings reads nothing.)
		{ "old=no event=same", "harmful=20:Shock,30:Bolt helpful=40:Heal within36=false reads=0" },
		{ "old=no event=jab", "harmful=20:Shock,30:Bolt helpful=40:Heal within36=false reads=0" },
		{ "old=no event=chargeLeft", "harmful=20:Shock,30:Bolt helpful=40:Heal within36=false reads=0" },
	},
})
