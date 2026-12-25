-- Combat Text Style's texts (CombatTextStyle.lua draws them, CombatTextPage.lua
-- is their page): every kind of text the game sends, in a tree. Each one
-- starts out the same as its group, its group the same as All texts; a
-- setting changed on one is its own from then on, the rest still its
-- group's (as the Names rows'). Clear puts it back to its group's. (2026-11-18: in place of a tab per text,
-- the player's call: anything about any text, changed on its own.)
--
-- Settings: ct_<text>_<setting> (ns.CombatTexts.Key), except All texts'
-- font, edge and size, which keep their older names (combatTextFont...,
-- a theme's settings name them). Nothing saved for a text: its built-in
-- look (a swing's white), else its group's, setting by setting.
--
-- A crit's group is the hit it crits: a fire spell's crit, not set on its
-- own, looks as Fire does; one of its own looks as Spell crits says.
-- Spells and abilities' Crits has a row for each school and Abilities
-- (2026-11-19, the player's call: a fire spell's crit is Fire's color, only
-- bigger): each is Crits' (its place, motion, crit size), then its hit's.
--
-- Spells and abilities are one group (2026-11-18, the player's call: both
-- are something you cast or press), and each of the two (Swings, Spells and
-- abilities) has its own Misses, with only the words it can get: a spell
-- can't be dodged, a swing can't be resisted. A miss looks as its Misses
-- group: white under Swings, yellow under Spells and abilities.

local _, ns = ...
-- A text's own setting's default for profiles, sharing and backups (Core's MarkRowDefault):
-- a value of its kind that a player's never is, so every one saved is kept and a shared one
-- comes in; nil for any other key. A text's own look (ct_<text>_<setting>: its color, font,
-- place, motion, a miss's word) and a spell's (ct_sp:<name>_<setting>, and its Show, crits'
-- color and ticks) have no default: nothing saved is its group's.
-- (2026-12-16: until then only spells', and only with Style loaded, so a text's own look stayed
-- on as another profile loaded and codes and backups left it out; with Style left out, spells'
-- too. Above Style's code: data only. A text is known by its Show's default, Modules.lua's copy
-- with Style left out. Card Tools/audits/2026-12-16-ct-cast-profiles.md.)
local OWN_KIND = { Pop = false, Font = "", Edge = "", Start = "", Move = "", Word = "" }
for _, setting in ipairs({ "R", "G", "B", "Size", "CritScale", "CastSize", "Y", "X", "Climb", "Time",
	"CastTime", "Fade" }) do
	OWN_KIND[setting] = math.huge
end
local SPELL_KIND = { Show = true, Ticks = "", CR = math.huge, CG = math.huge, CB = math.huge }
function ns.CombatTextOwnDefault(key)
	if type(key) ~= "string" or key:sub(1, 3) ~= "ct_" then return nil end
	local id, setting = key:match("^ct_(.+)_(%u%a*)$")
	if not id then return nil end
	if id:sub(1, 3) == "sp:" then
		if setting == "Word" then return nil end
		return OWN_KIND[setting] == nil and SPELL_KIND[setting] or OWN_KIND[setting]
	end
	if id == "all" or ns.DEFAULTS["ct_" .. id .. "_Show"] == nil then return nil end
	return OWN_KIND[setting]
end

ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)
local DEFAULTS = ns.DEFAULTS
local L = ns.L

local CT = {}
ns.CombatTexts = CT

local WHITE = { 1, 1, 1 }
local SPELL = { 1, 0.867, 0 } -- (the game's, read off a screenshot: 255, 221, 0)
local HEAL = { 0.1, 1, 0.1 }
CT.SPELL = SPELL

-- The parts of a text's look, and their settings.
local PARTS = {
	Color = { "R", "G", "B" },
	-- (CritScale: a crit's size, times a hit's. CastSize, CastTime: how much
	-- bigger and longer a spell's number is for each second of its cast,
	-- 2026-11-18; 0, or a cast not known, leaves it as it is.)
	Text = { "Font", "Size", "CritScale", "CastSize", "Edge" },
	Place = { "Y", "X", "Start" },
	Motion = { "Move", "Climb", "Time", "CastTime", "Fade", "Pop" },
}
CT.PARTS = PARTS
local PART_OF = {}
for part, list in pairs(PARTS) do
	for _, setting in ipairs(list) do PART_OF[setting] = part end
end

-- All texts' (the start of every text): the game's look, as matched by eye
-- (CombatTextStyle.lua's notes), and the player's picks of 2026-11-18 (10 px
-- up, crits 50).
local ROOT = { R = 1, G = 0.867, B = 0, Font = "game", Size = 1, CritScale = 1.3, CastSize = 0, Edge = "game", Y = 10, X = 0,
	Start = "name", Move = "up", Climb = 1, Time = 1, CastTime = 0, Fade = 0.6, Pop = false }
-- (A cast's growth goes no further than this: a long cast's number at most
-- half again as big, and as long.)
CT.CAST_MAX = 1.5
-- A crit's place and motion, as the game's: over the plate's bar, barely
-- climbing, staying longer, popping in.
local CRIT_PLACE = { Y = 50, X = 0, Start = "bar" }
-- (Not which way it moves: the hit it crits', 2026-11-18, the player's call.)
local CRIT_MOTION = { Climb = 0.2, Time = 1.5, Fade = 0.6, Pop = true }
local function Color(c) return { R = c[1], G = c[2], B = c[3] } end

-- The tree, in the page's order. own: its parts that are its own from the
-- start, with their values. theme: the theme color it takes (a style theme's
-- combatText list) while its color isn't one the player picked. sample: what
-- the preview shows for it. word: a miss word's (the game's own string).
local NODES = {
	{ id = "all", label = "All texts", tip = "What every text starts from." },
	{ id = "damage", parent = "all", label = "Damage", tip = "Your hits on enemies." },
	{ id = "swing", parent = "damage", label = "Swings", tip = "Your melee auto attacks.",
		own = { Color = Color(WHITE) }, theme = "hit", sample = "11", damage = true },
	{ id = "swingGlance", parent = "swing", label = "Glancing", tip = "A weaker swing against a higher-level mob.",
		sample = "7", damage = true },
	{ id = "swingCrit", parent = "swing", label = "Swing crits", tip = "Your swings' crits.", crit = true,
		sample = "29", damage = true },
	{ id = "miss", parent = "swing", label = "Misses", tip = "Swings that didn't land, in the game's words.",
		misses = true },
	{ id = "spell", parent = "damage", label = "Spells and abilities", tip = "Everything you cast or press.",
		own = { Color = Color(SPELL) }, theme = "spell", sample = "23", damage = true },
	{ id = "ability", parent = "spell", label = "Abilities", tip = "Your physical abilities, like Claw.",
		sample = "27", damage = true },
	{ id = "spellHoly", parent = "spell", label = "Holy", school = 2, color = { 1, 0.9, 0.5 }, sample = "21", damage = true },
	{ id = "spellFire", parent = "spell", label = "Fire", school = 4, color = { 1, 0.5, 0.1 }, sample = "24", damage = true },
	-- (Nature yellow-green since 2026-11-19: green read as a heal, then brown
	-- read as Holy's gold, the user's call.)
	{ id = "spellNature", parent = "spell", label = "Nature", school = 8, color = { 0.6, 0.9, 0.2 }, sample = "19",
		damage = true },
	{ id = "spellFrost", parent = "spell", label = "Frost", school = 16, color = { 0.45, 0.85, 1 }, sample = "22", damage = true },
	{ id = "spellShadow", parent = "spell", label = "Shadow", school = 32, color = { 0.65, 0.4, 1 }, sample = "25", damage = true },
	{ id = "spellArcane", parent = "spell", label = "Arcane", school = 64, color = { 1, 0.5, 0.95 }, sample = "26", damage = true },
	{ id = "spellCrit", parent = "spell", label = "Crits", tip = "Your spells' and abilities' crits.", crit = true,
		sample = "46", damage = true },
	{ id = "spellMiss", parent = "spell", label = "Misses", tip = "Spells and abilities that didn't land, in the game's words.",
		misses = true },
	-- (Your pet's hits, 2026-11-19: smaller than yours to start, each in its
	-- hit's color (a swing's white, a Firebolt's Fire), as viaGroup: its look
	-- first, then the hit's.)
	{ id = "pet", parent = "damage", label = "Your pet", tip = "Your pet's hits, smaller than yours.",
		own = { Text = { Size = 0.7 } }, pet = true, viaGroup = true, sample = "9", damage = true },
	{ id = "petCrit", parent = "pet", label = "Pet crits", tip = "Your pet's crits.", crit = true, critOf = "pet",
		pet = true, sample = "18", damage = true },
	{ id = "heal", parent = "all", label = "Heals", tip = "Your heals on friendly nameplates.",
		own = { Color = Color(HEAL) }, theme = "heal", sample = "18" },
	{ id = "healCrit", parent = "heal", label = "Heal crits", tip = "Your heals' crits.", crit = true, sample = "37" },
}
-- Crits' rows: one for each hit under Spells and abilities (critOf: the
-- hit it crits), after Crits.
do
	local at
	for index, node in ipairs(NODES) do
		if node.id == "spellCrit" then at = index end
	end
	for _, of in ipairs({ { "Ability", "ability", "Abilities" }, { "Holy", "spellHoly" }, { "Fire", "spellFire" },
		{ "Nature", "spellNature" }, { "Frost", "spellFrost" }, { "Shadow", "spellShadow" }, { "Arcane", "spellArcane" } }) do
		at = at + 1
		table.insert(NODES, at, { id = "spellCrit" .. of[1], parent = "spellCrit", label = of[3] or of[1], crit = true,
			critOf = of[2], sample = "46", damage = true })
	end
end
-- Each Misses group's words, in the game's order, after its group: a
-- swing's (missDodge...), a spell's or ability's (spellMissDodge...).
-- spellOnly: never a swing's.
local WORDS = {
	{ "Miss", "MISS" }, { "Dodge", "DODGE" }, { "Parry", "PARRY" }, { "Block", "BLOCK" },
	{ "Resist", "RESIST", spellOnly = true }, { "Immune", "IMMUNE" }, { "Evade", "EVADE" }, { "Absorb", "ABSORB" },
	{ "Deflect", "DEFLECT" }, { "Reflect", "REFLECT", spellOnly = true },
}
for _, group in ipairs({ "miss", "spellMiss" }) do
	local at
	for index, node in ipairs(NODES) do
		if node.id == group then at = index end
	end
	for _, word in ipairs(WORDS) do
		if group == "spellMiss" or not word.spellOnly then
			at = at + 1
			table.insert(NODES, at, { id = group .. word[1], parent = group, word = word[2], label = word[1],
				spellOnly = word.spellOnly })
		end
	end
end
CT.NODES = NODES
local NODE = {}
for index, node in ipairs(NODES) do
	node.index = index
	NODE[node.id] = node
	if node.crit and (not node.critOf or node.pet) then node.own = { Place = CRIT_PLACE, Motion = CRIT_MOTION } end
	if node.misses then node.own = { Place = { Y = 0, X = 0, Start = "name" } } end
end
CT.NODE = NODE
-- (Each one's depth in the tree and its children, for the page's list.)
for _, node in ipairs(NODES) do
	local parent = node.parent and NODE[node.parent]
	node.depth = parent and parent.depth + 1 or 0
	if parent then
		parent.children = parent.children or {}
		parent.children[#parent.children + 1] = node.id
	end
end
-- A miss word's node, by the game's word ("DODGE"): a swing's, and a
-- spell's (SPELL_WORD_NODE); a school's.
CT.WORD_NODE, CT.SPELL_WORD_NODE, CT.SCHOOL_NODE = {}, {}, {}
for _, node in ipairs(NODES) do
	if node.word and node.parent == "miss" then CT.WORD_NODE[node.word] = node.id end
	if node.word and node.parent == "spellMiss" then CT.SPELL_WORD_NODE[node.word] = node.id end
	if node.school then CT.SCHOOL_NODE[node.school] = node.id end
end

-- A setting's key.
local LEGACY = { all = { Font = "combatTextFont", Edge = "combatTextEdge", Size = "combatTextSize" } }
function CT.Key(id, setting)
	local legacy = LEGACY[id] and LEGACY[id][setting]
	return legacy or ("ct_" .. id .. "_" .. setting)
end
local Key = CT.Key

-- The defaults: All texts' settings, whether each text shows, and the few
-- that only one text has. A text's own look isn't in DEFAULTS: nothing saved
-- is its group's, as the Names rows (2026-11-18, the player's call), and a
-- text's built-in look (a swing's white, a crit's place) its own until set.
for _, setting in ipairs({ "R", "G", "B", "Font", "Size", "CritScale", "CastSize", "Edge", "Y", "X", "Start", "Move",
	"Climb", "Time", "CastTime", "Fade", "Pop" }) do
	DEFAULTS[Key("all", setting)] = ROOT[setting]
end
for _, node in ipairs(NODES) do
	DEFAULTS[Key(node.id, "Show")] = true
end
DEFAULTS[Key("all", "Together")] = "side"  -- hits landing together: "side" (side by side), "stack", "top" (on top of each other)
DEFAULTS[Key("all", "Tags")] = false       -- a hit that partly landed tagged: "(Glancing)", "(Blocked)"
DEFAULTS[Key("all", "Numbers")] = "full"   -- how amounts are written (retail only): CT.NUMBER_STYLES

-- How amounts are written (All texts' Number style, the user's ask
-- 2026-11-19: 22,245 as 22.2K, or 22, or scaled down). Amounts are secret in
-- fights: only the game's AbbreviateNumbers, given rules of ours, can write
-- them shorter (/cine debug numbers: honored on secret amounts on retail and
-- Forever; retail only for now, the user's call). Each rule as the game's own
-- data, biggest first: { breakpoint, letter, divide by, decimals' divisor }.
-- Rounds down; a hit under the divisor of a scale-down shows 0.
CT.NUMBER_STYLES = {
	{ "full", "22,245" },
	{ "short", "22.2K", { { 1000000, "M", 100000, 10 }, { 1000, "K", 100, 10 } } },
	{ "whole", "22K", { { 1000000, "M", 1000000, 1 }, { 1000, "K", 1000, 1 } } },
	{ "bare", "22", { { 1000, "", 1000, 1 } } },
	{ "d10", "/10", { { 1, "", 10, 1 } } },
	{ "d100", "/100", { { 1, "", 100, 1 } } },
	{ "d1000", "/1000", { { 1, "", 1000, 1 } } },
}

-- Each text's built-in look: its own parts, setting by setting.
local BUILTIN = {}
for _, node in ipairs(NODES) do
	if node.own then
		local flat = {}
		for _, values in pairs(node.own) do
			for setting, value in pairs(values) do flat[setting] = value end
		end
		BUILTIN[node.id] = flat
	end
end
CT.BUILTIN = BUILTIN

-- (CT.plain: a sample being made in the game's own look, whatever is saved: the page's stage.)
-- A setting as it applies: its usual while a switch over it is off.
local function Value(key)
	local db = ns.db
	if not db or CT.plain or (ns.MasterOff and ns.MasterOff(key, db)) then return DEFAULTS[key] end
	local value = db[key]
	if value == nil then return DEFAULTS[key] end
	return value
end
CT.Value = Value
-- A text's own saved value (nil: none; nil too while a switch over it is off).
local function Saved(id, setting)
	local key = Key(id, setting)
	local db = ns.db
	if not db or CT.plain or (ns.MasterOff and ns.MasterOff(key, db)) then return nil end
	return db[key]
end

-- The text a setting comes from, up to All texts: the first set there, or
-- built in. via: the hit a crit crits (a crit group's next step in place of
-- its own parent; a school's crit row: its own hit, critOf).
local function Parent(id, via)
	local node = NODE[id]
	if (node.crit or node.viaGroup) and not node.critOf and via and via ~= id and NODE[via] then return via end
	return node.parent
end
CT.Parent = Parent
-- The next step up, and the via left for the steps after it (a crit group
-- uses it up).
local function Up(step, via)
	local node = NODE[step]
	local up = Parent(step, via)
	if (node.crit or node.viaGroup) and not node.critOf then via = nil end
	return up, via
end
-- Gives the value and the text it's from ("all" for All texts').
function CT.Get(id, setting, via)
	-- (A spell's row, the Spells tab's: its own, else its school's text's.)
	local spell = CT.SpellName(id)
	if spell then
		local own = CT.SpellOwn(spell, setting)
		if own ~= nil then return own, id end
		return CT.Get(CT.SpellBase(spell), setting, via)
	end
	via = via or (NODE[id] and NODE[id].critOf)
	local step = id
	for _ = 1, 12 do
		if not step or step == "all" then break end
		local value = Saved(step, setting)
		if value ~= nil then return value, step end
		local built = BUILTIN[step] and BUILTIN[step][setting]
		if built ~= nil then return built, step end
		step, via = Up(step, via)
	end
	return Value(Key("all", setting)), "all"
end
function CT.From(id, setting, via)
	return select(2, CT.Get(id, setting, via))
end
-- What a text would have with nothing of its own: its built-in, else its
-- group's.
function CT.Usual(id, setting)
	local spell = CT.SpellName(id)
	if spell then
		-- (Its crits' color: its own color; its ticks: as its hits.)
		local at = ({ CR = 1, CG = 2, CB = 3 })[setting]
		if at then return CT.Color(id)[at], id end
		if setting == "Ticks" then return "same", id end
		return CT.Get(CT.SpellBase(spell), setting)
	end
	local built = BUILTIN[id] and BUILTIN[id][setting]
	if built ~= nil then return built, id end
	if id == "all" then return DEFAULTS[Key("all", setting)], "all" end
	return CT.Get(Parent(id), setting, NODE[id] and NODE[id].critOf)
end

-- A text's color ({ r, g, b }). via: the hit a crit crits. A built-in
-- color: the style theme's, if it has one for it.
function CT.Color(id, via)
	local spell = CT.SpellName(id)
	if spell then return CT.SpellColor(spell) or CT.Color(CT.SpellBase(spell), via) end
	via = via or (NODE[id] and NODE[id].critOf)
	local step = id
	for _ = 1, 12 do
		local node = step and NODE[step]
		if not node then break end
		local r = Saved(step, "R")
		if r ~= nil then return { r, Saved(step, "G") or r, Saved(step, "B") or r } end
		local built = BUILTIN[step]
		if built and built.R ~= nil then
			local theme = node.theme and ns.ActiveStyleTheme and ns.ActiveStyleTheme()
			local own = theme and theme.combatText and theme.combatText[node.theme]
			return own or { built.R, built.G, built.B }
		end
		if step == "all" then return { Value(Key("all", "R")), Value(Key("all", "G")), Value(Key("all", "B")) } end
		step, via = Up(step, via)
	end
	return SPELL
end

-- Whether a text shows: its own switch, and every group over it (a crit's
-- or a Misses group's: not its hit's, they have their own, for crits and
-- misses only).
-- sample: the page's preview, which plays with the page off (a text's own
-- switch and its tab, right-clicked off, still count).
local function SwitchOn(key, sample)
	local db = ns.db
	if not db then return false end
	if sample then return CT.plain or db[key] ~= false end
	if ns.MasterOff and ns.MasterOff(key, db) then return false end
	local value = db[key]
	if value == nil then value = DEFAULTS[key] end
	return value ~= false
end
-- Which row of the General tab's Who draws the numbers a text is under:
-- your pet's, your heals or your damage (misses with it).
local function Kind(id)
	local step = id
	for _ = 1, 12 do
		local node = NODE[step]
		if not node then break end
		if node.pet then return "pet" end
		if step == "heal" then return "heal" end
		if step == "damage" then return "damage" end
		step = node.parent
	end
	return "damage"
end
CT.Kind = Kind
local BY_KEY = { damage = "combatTextDamageBy", heal = "combatTextHealBy", pet = "combatTextPetBy" }
CT.BY_KEY = BY_KEY
function CT.Shows(id, _, sample) -- (_: the hit, unused: a crit has its own switch)
	local db = ns.db
	if not db then return false end
	-- (Its row drawn by the game, or none: not ours. The preview plays them all.)
	-- (ns.CombatTextBy: your pet's "group" is ours alone, the game's in a group.)
	local kind = id ~= "all" and Kind(id)
	local by = kind and (ns.CombatTextBy and ns.CombatTextBy(kind) or Value(BY_KEY[kind]) or "ours")
	if not sample and kind and by ~= "ours" then return false end
	if not SwitchOn(Key(id, "Show"), sample) then return false end
	local child, step = NODE[id], NODE[id].parent
	for _ = 1, 10 do
		if not step then break end
		local own = (child.crit and not child.critOf) or child.misses -- (a crit or Misses group: not its hit's switch)
		if not own and not SwitchOn(Key(step, "Show"), sample) then return false end
		child, step = NODE[step], NODE[step].parent
	end
	return true
end

-- A miss word: the player's own word, else the game's (gameOnly: the game's).
function CT.Word(id, gameOnly)
	local own = not gameOnly and Saved(id, "Word")
	if type(own) == "string" and own:match("%S") then return own end
	local node = NODE[id]
	if node.word then
		local word = _G[node.word]
		if type(word) == "string" and not (issecretvalue and issecretvalue(word)) then return word end
		return node.word:sub(1, 1) .. node.word:sub(2):lower() -- utf8: ascii (a token, ASCII)
	end
	return ""
end

-- A text's name, for the page ("Misses").
function CT.Label(id)
	local spell = CT.SpellName(id)
	if spell then return spell end
	local node = NODE[id]
	return node and L[node.label] or id
end

-- Every look setting, by part (the Look panel's tabs).
CT.LOOK_SETTINGS = {}
for _, list in pairs(PARTS) do
	for _, setting in ipairs(list) do CT.LOOK_SETTINGS[#CT.LOOK_SETTINGS + 1] = setting end
end
CT.PART_OF = PART_OF

-- Its parts that have something of its own (the row's button: "Own: Color").
function CT.OwnParts(id)
	local db = ns.db
	local own, seen = {}, {}
	if not db then return own end
	for _, setting in ipairs(CT.LOOK_SETTINGS) do
		local key = Key(id, setting)
		local value = db[key]
		local set = value ~= nil and (id ~= "all" or value ~= DEFAULTS[key])
		local part = PART_OF[setting]
		if set and not seen[part] then
			seen[part] = true
			own[#own + 1] = part
		end
	end
	local word = db[Key(id, "Word")]
	if type(word) == "string" and word:match("%S") and not seen.Text then own[#own + 1] = "Text" end
	-- (A spell's crits' color is Color; its ticks, Text.)
	if CT.SpellName(id) then
		for _, setting in ipairs(CT.SPELL_EXTRA) do
			local part = setting == "Ticks" and "Text" or "Color"
			if db[Key(id, setting)] ~= nil and not seen[part] then
				seen[part] = true
				own[#own + 1] = part
			end
		end
	end
	table.sort(own)
	return own
end
function CT.Changed(id) return #CT.OwnParts(id) > 0 end

-- Back to its group's (All texts: to the game's). Whether it shows stays.
function CT.Reset(id)
	local db = ns.db
	if not db then return end
	for _, setting in ipairs(CT.LOOK_SETTINGS) do db[Key(id, setting)] = nil end
	db[Key(id, "Word")] = nil
	if CT.SpellName(id) then
		for _, setting in ipairs(CT.SPELL_EXTRA) do db[Key(id, setting)] = nil end
	end
end

-- A field for the page's controls: what applies, its own once set (the
-- same as it'd have anyway saved as none, as the Names rows' are).
function CT.Field(id, setting)
	local key = Key(id, setting)
	-- (A spell's crits' color, all three its own together; its ticks.)
	local spell = CT.SpellName(id)
	if spell and CT.SPELL_EXTRA_OF[setting] then
		return {
			key = key,
			get = function()
				local own = CT.SpellOwn(spell, setting)
				if own ~= nil then return own end
				return (CT.Usual(id, setting))
			end,
			set = function(value)
				local db = ns.GetDB()
				if value == (CT.Usual(id, setting)) then value = nil end
				if setting ~= "Ticks" and value ~= nil then
					local now = CT.SpellCritColor(spell)
					for i, each in ipairs({ "CR", "CG", "CB" }) do
						if db[Key(id, each)] == nil then db[Key(id, each)] = now[i] end
					end
				end
				db[key] = value
			end,
		}
	end
	if not PART_OF[setting] then return key end
	return {
		key = key,
		get = function() return (CT.Get(id, setting)) end,
		set = function(value)
			local db = ns.GetDB()
			if id ~= "all" then
				-- (What it'd have anyway, its built-in or its group's: none of its own.)
				if value == (CT.Usual(id, setting)) then value = nil end
				-- (A color: all three its own together.)
				if PART_OF[setting] == "Color" and value ~= nil then
					local now = CT.Color(id)
					for i, each in ipairs(PARTS.Color) do
						if db[Key(id, each)] == nil then db[Key(id, each)] = now[i] end
					end
				end
			end
			db[key] = value
		end,
	}
end

-- Spells (2026-11-25, the Spells tab, the player's ask: a color for each
-- spell). The game never says which spell hit; CombatTextStyle.lua matches
-- your casts to their hits (TakeCast, TakeTick). A spell on the tab's list
-- (ns.db.combatTextSpells, per profile: { [name] = { school, kind, icon,
-- ticks } }, kind "damage", "heal" or "pet") has its own settings over the
-- text its hit is drawn as: ct_sp:<name>_<setting>, nothing saved its
-- school's. Keyed by name: every rank of a spell is one. Over a look's
-- settings: its crits' color (CR, CG, CB; none: its color), its ticks
-- (Ticks: "same", or "small" for a smaller number) and Show.
CT.SPELLS_TAB = "tabOn:Combat Text Style/page:3"
DEFAULTS[CT.SPELLS_TAB] = true -- (Your spells' switch, kept by its old name)
ns.SetPageMaster({ CT.SPELLS_TAB }, "combatTextStyle")
CT.SPELL_EXTRA = { "CR", "CG", "CB", "Ticks" }
CT.SPELL_EXTRA_OF = { CR = true, CG = true, CB = true, Ticks = true }
CT.TICK_SMALL = 0.75 -- (a tick's size, "small", times its hit's)
CT.SEEN_MAX = 60     -- (spells kept in the Add list's "hit with" part, per character)
local SPELL_PREFIX = "sp:"
function CT.SpellId(name) return SPELL_PREFIX .. name end
function CT.SpellName(id)
	if type(id) ~= "string" or id:sub(1, 3) ~= SPELL_PREFIX then return nil end
	return id:sub(4)
end
local function SpellList(make)
	local db = ns.db
	if not db then return nil end
	if type(db.combatTextSpells) ~= "table" then
		if not make then return nil end
		db.combatTextSpells = {}
	end
	return db.combatTextSpells
end
function CT.SpellInfo(name)
	local list = type(name) == "string" and SpellList()
	local info = list and list[name]
	return type(info) == "table" and info or nil
end
-- Whether the Spells tab is on (right-clicked off: every spell its
-- school's look, Tab is a container).
function CT.SpellsOn()
	local db = ns.db
	return db ~= nil and db[CT.SPELLS_TAB] ~= false
end
-- Whether this spell's own look applies: on the list, the tab on.
function CT.SpellActive(name)
	return CT.SpellsOn() and CT.SpellInfo(name) ~= nil
end
-- Its own value of a setting (nil: none, or the tab off).
function CT.SpellOwn(name, setting)
	if not CT.SpellActive(name) then return nil end
	return ns.db[Key(CT.SpellId(name), setting)]
end
-- The text its hits are drawn as with nothing of its own: its school's
-- (Abilities for physical, Spells and abilities for mixed or not known yet),
-- Heals, or Your pet.
function CT.SpellBase(name)
	local info = CT.SpellInfo(name)
	if not info then return "spell" end
	if info.kind == "heal" then return "heal" end
	if info.kind == "pet" then return "pet" end
	local school = tonumber(info.school)
	if school == 1 then return "ability" end
	return school and CT.SCHOOL_NODE[school] or "spell"
end
-- Its own color ({ r, g, b }), or nil.
function CT.SpellColor(name)
	local r = CT.SpellOwn(name, "R")
	if r == nil then return nil end
	return { r, CT.SpellOwn(name, "G") or r, CT.SpellOwn(name, "B") or r }
end
-- Its crits' color: its own, else its color (own or its school's).
function CT.SpellCritColor(name)
	local r = CT.SpellOwn(name, "CR")
	if r ~= nil then return { r, CT.SpellOwn(name, "CG") or r, CT.SpellOwn(name, "CB") or r } end
	return CT.Color(CT.SpellId(name))
end
-- Whether its numbers show (its own switch; the tab off: as its school's).
function CT.SpellShows(name)
	if not CT.SpellActive(name) then return true end
	return ns.db[Key(CT.SpellId(name), "Show")] ~= false
end
-- A crit's text for a text its hits are drawn as (Fire's: Fire crits).
function CT.CritOf(base)
	if base == "heal" then return "healCrit" end
	if base == "pet" then return "petCrit" end
	if base == "swing" or base == "swingGlance" then return "swingCrit" end
	for _, node in ipairs(NODES) do
		if node.critOf == base and not node.pet then return node.id end
	end
	return "spellCrit"
end

-- The list: add (its row goes under its school, its look its school's
-- till changed) and remove (its look and switch forgotten).
function CT.AddSpell(name, info)
	if type(name) ~= "string" or not name:match("%S") then return false end
	local list = SpellList(true)
	if not list then return false end
	local had = list[name]
	info = info or {}
	list[name] = {
		school = tonumber(info.school) or (had and had.school) or nil,
		kind = (info.kind == "heal" or info.kind == "pet") and info.kind or (had and had.kind) or "damage",
		icon = info.icon or (had and had.icon) or nil,
		ticks = info.ticks or (had and had.ticks) or nil,
	}
	return true
end
function CT.RemoveSpell(name)
	local list = SpellList()
	if not (list and list[name]) then return false end
	local id = CT.SpellId(name)
	CT.Reset(id)
	ns.db[Key(id, "Show")] = nil
	list[name] = nil
	return true
end
-- The list in the tab's order: grouped (Fire, Shadow... in the tree's
-- order, then Spells and abilities, Heals, Your pet), by name in a group.
-- Gives { { base, { names } }... }.
function CT.SpellGroups()
	local list = SpellList() or {}
	local byBase = {}
	for name in pairs(list) do
		local base = CT.SpellBase(name)
		byBase[base] = byBase[base] or {}
		table.insert(byBase[base], name)
	end
	local order = {}
	for _, node in ipairs(NODES) do
		if node.school then order[#order + 1] = node.id end
	end
	for _, id in ipairs({ "ability", "spell", "heal", "pet" }) do order[#order + 1] = id end
	local groups = {}
	for _, base in ipairs(order) do
		local names = byBase[base]
		if names then
			table.sort(names)
			groups[#groups + 1] = { base, names }
		end
	end
	return groups
end
function CT.SpellCount()
	local count = 0
	for _ in pairs(SpellList() or {}) do count = count + 1 end
	return count
end

-- Spells you've hit with, per character (the Add list's first part):
-- CinematicCharDB.combatTextSeen = { [name] = { school, kind, icon, hits,
-- at, ticks } }, the oldest dropped past SEEN_MAX. A spell on the list
-- learns its school here too (its row moves under it, keeping its look).
-- from: { name, icon, school, tick }; kind: CT.Kind's.
function CT.NoteSeen(from, kind)
	if type(from) ~= "table" or type(from.name) ~= "string" then return end
	if type(CinematicCharDB) ~= "table" then CinematicCharDB = {} end -- luacheck: ignore 111
	local seen = CinematicCharDB.combatTextSeen
	if type(seen) ~= "table" then
		seen = {}
		CinematicCharDB.combatTextSeen = seen
	end
	local school = tonumber(from.school)
	local entry = seen[from.name]
	if not entry then
		entry = { hits = 0 }
		seen[from.name] = entry
		local count, oldest, oldestAt = 0, nil, math.huge
		for name, each in pairs(seen) do
			count = count + 1
			local at = type(each) == "table" and tonumber(each.at) or 0
			if name ~= from.name and at < oldestAt then oldest, oldestAt = name, at end
		end
		if count > CT.SEEN_MAX and oldest then seen[oldest] = nil end
	end
	entry.hits = (tonumber(entry.hits) or 0) + 1
	entry.at = time and time() or 0
	entry.kind = kind == "heal" and "heal" or kind == "pet" and "pet" or "damage"
	if school and not from.tick then entry.school = school end
	if school and from.tick then entry.tickSchool = school end
	if from.icon then entry.icon = from.icon end
	if from.tick then entry.ticks = true end
	-- (On the list: its school once known, and whether it ticks.)
	local info = CT.SpellInfo(from.name)
	if info then
		if not info.school and (entry.school or entry.tickSchool) then info.school = entry.school or entry.tickSchool end
		if from.tick then info.ticks = true end
		if not info.icon and from.icon then info.icon = from.icon end
		-- (Audit 2026-11-25: its kind too. One added from the spellbook is a
		-- damage spell till seen, so a heal stayed one: under its school,
		-- previewed and colored as damage. Seen as a heal or your pet's, it's
		-- that; one listed as either stays so.)
		if info.kind == "damage" and (entry.kind == "heal" or entry.kind == "pet") then info.kind = entry.kind end
	end
end
function CT.Seen()
	local seen = type(CinematicCharDB) == "table" and CinematicCharDB.combatTextSeen
	return type(seen) == "table" and seen or {}
end

end) -- (ns.Module "style")
