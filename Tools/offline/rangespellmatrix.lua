-- Range Vision: which attack it goes by, what it says with a least range, and
-- a switch from one enemy to another (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-12-range-vision-engine.md):
--   python -I Tools/offline/run.py Tools/offline/rangespellmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/rangespellmatrix.lua forever --base <ref>
-- A real distance here (yards), each spell answering from its own ranges and
-- the interact distances from theirs, blocked in fights on retail.
--
-- range-auto: the attack Auto goes by, for what's on the bars.
-- range-least: a spell with a least range (8-25 yards), by distance, in a
--   fight or not, on a button or in a macro, a melee attack on the bars or
--   not. "shown" = out of range on screen, "quiet" = nothing, its why after.
--   The words "Too far / Too close" picked (Forever): too close says so.
--   listed: whether another feature had Frames.lua read your bars (it then
--   knows the least range): the answer is the same either way.
-- range-switch: straight from an enemy on one side of the range to one on the
--   other (or the same), each of Show's four choices. Coming in and going out
--   are crossings: never for a switch.
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, RH, Run = env.ns, env.RH, env.Run
ns.IsCineModeOn = function() return false end
local P = RH.Places()

-- luacheck: push ignore 111 112 113 121 122
local SPELLS = {
	[116] = { name = "Frostbolt", max = 30 }, [2136] = { name = "Fire Blast", max = 20 },
	[100] = { name = "Charge", min = 8, max = 25 }, [777] = { name = "Sinister Strike", max = 5 },
}
local byName = {}
for id, spell in pairs(SPELLS) do byName[spell.name] = id end
local bars, macros, yards, fight = {}, {}, 10, false
GetActionInfo = function(slot)
	local on = bars[slot]
	if type(on) == "string" then return "macro", slot end
	if on then return "spell", on end
end
GetMacroInfo = function(i) if macros[i] then return "m" .. i, 1, macros[i] end end
C_Spell.GetSpellInfo = function(id)
	id = byName[id] or id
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
	if fight and client == "retail" then return nil end
	return yards <= (index == 3 and 10 or index == 2 and 11 or 28)
end
-- luacheck: pop

local function Bars(list)
	bars, macros = {}, {}
	for i, on in ipairs(list) do
		bars[i] = on
		if type(on) == "string" then macros[i] = "#showtooltip\n/cast [harm] " .. on end
	end
	env.now = env.now + 120 -- (Frames.lua keeps its own list a minute)
	for _, event in ipairs({ "UPDATE_MACROS", "SPELLS_CHANGED", "ACTIONBAR_SLOT_CHANGED" }) do env.wow.Fire(event) end
end
local function Enemy()
	env.Target(false)
	Run(0.3)
	env.Target(true)
	ns.RangeHintRefresh()
	Run(0.5)
end

env.Only("rangeLookTrail:chevrons")
ns.db.styleGeneral, ns.db.rangeHintStyle = true, true -- (the words picked are the page's)
ns.RangeHintPickSpell("auto")
local BARS = {
	none = {}, ranged = { 116 }, melee = { 777 }, rangedmacro = { "Frostbolt" }, meleemacro = { "Sinister Strike" },
	mixed = { 777, "Frostbolt", 2136 }, both = { 116, "Frostbolt" },
}
Matrix.Run({
	name = "range-auto", fixed = { client = client },
	dims = { { "bars", { "none", "ranged", "melee", "rangedmacro", "meleemacro", "mixed", "both" } } },
	cell = function(c)
		fight, yards = false, 40
		Bars(BARS[c.bars])
		Enemy()
		return (P.You.show and "shown " or "quiet ") .. tostring(SPELLS[P.You.spell] and SPELLS[P.You.spell].name)
	end,
	pins = {
		{ "bars=none", "quiet nil" },
		{ "bars=ranged", "shown Frostbolt" }, { "bars=rangedmacro", "shown Frostbolt" }, { "bars=both", "shown Frostbolt" },
		{ "bars=mixed", "shown Frostbolt" },
		{ "bars=melee", "shown Sinister Strike" }, { "bars=meleemacro", "shown Sinister Strike" },
	},
})

local AT = { melee = 3, between = 15, far = 35 }
Matrix.Run({
	name = "range-least", fixed = { client = client },
	dims = { { "listed", { "no", "yes" } }, { "words", { "other", "farclose" } }, { "via", { "button", "macro" } }, { "melee", { "yes", "no" } }, { "fight", { "no", "yes" } },
		{ "at", { "melee", "between", "far" } } },
	cell = function(c)
		fight = false
		ns.RangeHintPickSpell(100)
		local list = { c.via == "button" and 100 or "Charge" }
		if c.melee == "yes" then list[2] = 777 end
		Bars(list)
		if c.listed == "yes" then ns.AggroRangeChecks() end
		ns.db.rangeHintText = c.words == "farclose" and "farclose" or nil
		fight, yards = c.fight == "yes", AT[c.at]
		Enemy()
		local said = (P.You.show and "shown: " or "quiet: ") .. tostring(P.You.why)
		fight, ns.db.rangeHintText = false, nil
		return said
	end,
	expect = function(c)
		if c.at == "between" then return "quiet: in range" end
		-- (Retail in a fight with no other attack to go by: the game says nothing
		-- that tells too far from too close, its "no" stands.)
		if client == "retail" and c.fight == "yes" and c.melee == "no" then return "shown: out of range" end
		if c.at == "far" then return "shown: out of range" end
		return c.words == "farclose" and client == "forever" and "shown: too close" or "quiet: in range"
	end,
})

Matrix.Run({
	name = "range-switch", fixed = { client = client },
	dims = { { "when", { "out", "in", "arrive", "leave" } }, { "from", { "in", "out" } }, { "to", { "in", "out" } } },
	cell = function(c)
		fight = false
		Bars({ 116 })
		ns.RangeHintPickSpell(116)
		ns.db.rangePlaceWhenYou = c.when
		yards = c.from == "in" and 20 or 40
		Enemy()
		Run(3)
		yards = c.to == "in" and 20 or 40
		env.Target(true) -- (another enemy, no moment without one)
		Run(0.2)
		local shown = P.You.show
		ns.db.rangePlaceWhenYou = "out"
		return shown and "shown" or "quiet"
	end,
	pins = {
		{ "", "quiet" },
		{ "when=out to=out", "shown" },
		{ "when=in to=in", "shown" },
	},
})
