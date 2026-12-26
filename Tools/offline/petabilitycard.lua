-- The Pet ability card (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/petabilitycard.lua < /dev/null
-- Visions/CardMoments.lua's Pet ability: the game's learned lines (all four
-- wordings, a rank in the name, a link, another language's order) to a card
-- with the ability's name, rank and icon; each tick on its own; a hunter's own
-- new spell, a demon swap, a secret line and other lines: none; only a hunter
-- or warlock with the card on listens; off for a player from before; not on
-- retail. PASS or FAIL per check.
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local class, petName = "WARLOCK", "Gelloz"
local book, timers = {}, {}
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
-- luacheck: push ignore 111 112 113 121 122 212
local function Game()
	issecretvalue = function(value) return value == SECRET end
	ERR_LEARN_SPELL_S = "You have learned a new spell: %s."
	ERR_LEARN_ABILITY_S = "You have learned a new ability: %s."
	ERR_PET_LEARN_SPELL_S = "Your pet has learned a new spell: %s."
	ERR_PET_LEARN_ABILITY_S = "%s wurde von Eurem Tier erlernt." -- (the name first)
	UnitClass = function() return class, class end
	UnitName = function(unit) if unit == "pet" then return petName end return "Sapo" end
	Enum = Enum or {}
	Enum.SpellBookSpellBank = { Player = 0, Pet = 1 }
	C_SpellBook = C_SpellBook or {}
	C_SpellBook.HasPetSpells = function() return #book > 0 and #book or nil end
	C_SpellBook.GetSpellBookItemInfo = function(slot, bank) return bank == 1 and book[slot] or nil end
end
local ns = dofile("Tools/offline/load.lua")("forever", nil, Game)
C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
-- luacheck: pop
local function RunTimers()
	local due = timers
	timers = {}
	for _, fn in ipairs(due) do fn() end
end

local fired
ns.Cards.Fire = function(id, card) fired = { id = id, card = card } return true end
-- The card a line gives (nil: none). learned: what the pet's book has by the time it's read.
local function Say(text, learned)
	fired, timers = nil, {}
	ns.PetAbilityLine(text)
	if learned then book = learned end
	RunTimers()
	return fired and fired.id == "petAbility" and fired.card or nil
end
local STANCE = { name = "Passive", subName = "Pet Stance", iconID = 1 }
local SHIELD = { name = "Fire Shield", subName = "Rank 1", iconID = 135806 }
local CHARGE = { name = "Charge", subName = "Rank 2", iconID = 132184 }
local db = ns.db
for _, key in ipairs({ "cards", "cardPetAbilityOn", "cardPetAbilityYou", "cardPetAbilityPet" }) do db[key] = true end

-- 1: the card.
Check("in the Progress group", (function()
	for _, event in ipairs(ns.CardEventsGrouped()) do
		if event.id == "petAbility" then return event.group == "Progress" end
	end
end)() == true)
book = { STANCE }
local card = Say("Your pet has learned a new spell: Fire Shield (Rank 1).", { STANCE, SHIELD })
Check("a grimoire: the ability and rank", card and card.name == "Fire Shield (Rank 1)", card and card.name)
Check("...whose", card and card.meta == "Gelloz learned", card and card.meta)
Check("...its own icon, read once the book has it", card and card.look and card.look.combatIconIn == 135806,
	card and card.look and card.look.combatIconIn)
Check("...shown", card and card.look and card.look.combatIconShowIn == true)
Check("...the rest of its look as the card's", card and card.look
	and card.look.combatPlace == ns.CardLook("petAbility").combatPlace)
db.cardIcon_petAbility = "Interface\\Icons\\Trade_Fishing"
card = Say("Your pet has learned a new spell: Fire Shield (Rank 1).")
Check("an icon you picked stays", card and card.look == nil
	and ns.CardLook("petAbility").combatIconIn == "Interface\\Icons\\Trade_Fishing")
db.cardIcon_petAbility = "default"
card = Say("Fire Shield (Rank 1) wurde von Eurem Tier erlernt.")
Check("another language's order", card and card.name == "Fire Shield (Rank 1)", card and card.name)
petName = nil
card = Say("Your pet has learned a new spell: Fire Shield (Rank 1).", { STANCE })
Check("no pet name, not in the book: still the card", card and card.meta == "Your pet learned" and card.look == nil)
petName = "Gelloz"

-- 2: a hunter.
class = "HUNTER"
card = Say("You have learned a new spell: |cff71d5ff|Hspell:7371|h[Charge]|h|r.", { STANCE, CHARGE })
Check("off a beast: the link's name, the book's rank", card and card.name == "Charge (Rank 2)", card and card.name)
Check("...yours", card and card.meta == "You learned", card and card.meta)
Check("...its icon", card and card.look and card.look.combatIconIn == 132184)
Check("a spell of the hunter's own: none", Say("You have learned a new spell: Raptor Strike (Rank 2).") == nil)
card = Say("Your pet has learned a new spell: Charge (Rank 2).")
Check("Beast Training: the pet's", card and card.meta == "Gelloz learned", card and card.meta)

-- 3: each tick on its own.
db.cardPetAbilityYou = false
Check("You learn one off: none", Say("You have learned a new spell: [Charge].") == nil)
Check("...your pet's still", Say("Your pet has learned a new spell: Charge (Rank 2).") ~= nil)
db.cardPetAbilityYou, db.cardPetAbilityPet = true, false
Check("Your pet learns one off: none", Say("Your pet has learned a new spell: Charge (Rank 2).") == nil)
Check("...yours still", Say("You have learned a new ability: Charge.") ~= nil)
db.cardPetAbilityPet = true

-- 4: what isn't one.
Check("another line: none", Say("Rested.") == nil and #timers == 0)
Check("a secret line: none, no error", Say(SECRET) == nil)
class = "WARLOCK"
Check("a warlock's own new spell: none", Say("You have learned a new spell: Charge.") == nil)

-- 5: who listens.
local function Hearing(who, on)
	class, db.cardPetAbilityOn = who, on
	ns.settingsStamp = (ns.settingsStamp or 0) + 1
	ns.Signal("SETTINGS_CHANGED")
	return ns.PetAbilityHearing()
end
Check("a warlock listens", Hearing("WARLOCK", true) == true)
Check("...not with the card off", Hearing("WARLOCK", false) == false)
Check("a hunter listens", Hearing("HUNTER", true) == true)
Check("another class doesn't", Hearing("MAGE", true) == false)

-- 6: the Test button's two, and its defaults.
local both = ns.CardSequences.petAbility()
Check("Test plays both moments", #both == 2 and both[1].meta == "Gelloz learned" and both[2].meta == "You learned")
Check("on for a new install", ns.DEFAULTS.cardPetAbilityOn == true and ns.DEFAULTS.cardPetAbilityYou == true
	and ns.DEFAULTS.cardPetAbilityPet == true)
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
