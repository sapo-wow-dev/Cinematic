-- Range Vision and a spell with a least range (Charge, 8-25 yards), on each
-- kind of client (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-12-range-too-close-classic.md):
--   python -I Tools/offline/run.py Tools/offline/rangetooclosematrix.lua [forever|retail] < /dev/null
-- game: the client's own, or (forever's run) another Classic game, ns.isForever
-- off. Each cell: what it shows, and whether the game was asked for its
-- interact distance in a fight (blocked there on retail, not known elsewhere).
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, RH, Run = env.ns, env.RH, env.Run
ns.IsCineModeOn = function() return false end
-- luacheck: push ignore 111 112 113 121 122
local SPELLS = { [100] = { name = "Charge", min = 8, max = 25 }, [777] = { name = "Sinister Strike", max = 5 } }
local bars, yards, fight, inFight = {}, 10, false, 0
GetActionInfo = function(slot) if bars[slot] then return "spell", bars[slot] end end
C_Spell.GetSpellInfo = function(id)
	local spell = SPELLS[id]
	if spell then return { name = spell.name, spellID = id, minRange = spell.min or 0, maxRange = spell.max } end
end
C_Spell.GetSpellName = function(id) return SPELLS[id] and SPELLS[id].name end
C_Spell.IsSpellHarmful = function(id) return SPELLS[id] ~= nil end
C_Spell.IsSpellInRange = function(id, unit)
	local spell = SPELLS[id]
	if unit == "target" and env.target.exists and spell then return yards <= spell.max and yards >= (spell.min or 0) end
end
InCombatLockdown = function() return fight end
CheckInteractDistance = function(_, index)
	if fight then inFight = inFight + 1 end
	if fight and client == "retail" then return nil end
	return yards <= (index == 3 and 10 or index == 2 and 11 or 28)
end
-- luacheck: pop
env.Only("rangeLookTrail:chevrons")
Matrix.Run({
	name = "range-too-close", fixed = { client = client },
	dims = { { "game", client == "retail" and { "own" } or { "own", "otherclassic" } }, { "fight", { "no", "yes" } },
		{ "yards", { "3", "6", "20", "40" } }, { "melee", { "yes", "no" } } },
	cell = function(c)
		ns.isForever = client == "forever" and c.game == "own"
		bars = { 100, c.melee == "yes" and 777 or nil }
		fight, yards = false, tonumber(c.yards)
		env.now = env.now + 120
		for _, event in ipairs({ "SPELLS_CHANGED", "ACTIONBAR_SLOT_CHANGED" }) do env.wow.Fire(event) end
		ns.RangeHintPickSpell(100)
		env.Target(false)
		Run(0.3)
		fight, inFight = c.fight == "yes", 0
		env.Target(true)
		ns.RangeHintRefresh()
		Run(1.5)
		local you = RH.Places().You
		return ("%s%s"):format(you.show and "out of range" or "quiet", inFight > 0 and ", asked in a fight" or "")
	end,
	-- (In a fight with the interact distance not asked: your melee says you're
	-- close, so 6 yards, past it and under Charge's least, reads out of range.)
	expect = function(c)
		local far = c.yards == "40"
		local forever = client == "forever" and c.game == "own"
		if c.fight == "yes" and not forever then
			far = far or c.yards == "6" or (c.yards == "3" and c.melee == "no")
		end
		local asks = forever and c.fight == "yes" and c.yards ~= "20"
		return (far and "out of range" or "quiet") .. (asks and ", asked in a fight" or "")
	end,
})
