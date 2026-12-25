-- Combat Text's own look for a spell of yours (2026-11-25, the player's ask: "if i want a different color for each
-- spell i should be able to"): the spells that can be added, and all of them put back. CombatTextTexts.lua holds
-- their settings (CT.SpellOwn...); CombatTextStyle.lua matches your hits to your casts; the page is
-- Style/CombatTextMenu.lua's Your spells.
local _, ns = ...
ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)
local CT = ns.CombatTexts

-- (The older spellbook calls, on clients without C_SpellBook.)
local GetSpellBookItemInfo, HasPetSpells, BOOKTYPE_PET = _G.GetSpellBookItemInfo, _G.HasPetSpells, _G.BOOKTYPE_PET

local function SpellKey(name, setting) return CT.Key(CT.SpellId(name), setting) end
local function Put(name, setting, value) ns.GetDB()[SpellKey(name, setting)] = value end
-- Every spell of yours in your spellbook (and your pet's): { name, icon,
-- pet } each, by name. Retail and Forever's C_SpellBook, else the older
-- spellbook calls.
local function BookSpells()
	local list, seen = {}, {}
	local function Add(id, pet)
		-- (Not the auto attack: its swings are Swings, never a spell's. Run q62d6 listed "Attack".)
		if type(id) ~= "number" or id == 6603 then return end
		local name = ns.CombatTextSpellNameOf and ns.CombatTextSpellNameOf(id)
		if name and not seen[name] then
			seen[name] = true
			list[#list + 1] = { name = name, icon = ns.CombatTextSpellIconOf(id), pet = pet }
		end
	end
	if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
		pcall(function()
			local banks = Enum and Enum.SpellBookSpellBank
			local bank = banks and banks.Player or 0
			for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
				local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
				if info and not info.shouldHide then
					for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
						local item = C_SpellBook.GetSpellBookItemInfo(i, bank)
						if item and not item.isPassive and not item.isOffSpec then Add(item.spellID) end
					end
				end
			end
			local pets = C_SpellBook.HasPetSpells and C_SpellBook.HasPetSpells()
			if type(pets) == "number" and banks and banks.Pet then
				for i = 1, pets do
					local item = C_SpellBook.GetSpellBookItemInfo(i, banks.Pet)
					if item and not item.isPassive then Add(item.spellID, true) end
				end
			end
		end)
	elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemInfo then
		pcall(function()
			local book = BOOKTYPE_SPELL or "spell"
			for tab = 1, GetNumSpellTabs() do
				local _, _, offset, count = GetSpellTabInfo(tab)
				for i = (offset or 0) + 1, (offset or 0) + (count or 0) do
					local kind, id = GetSpellBookItemInfo(i, book)
					if kind == "SPELL" and not (IsPassiveSpell and IsPassiveSpell(i, book)) then Add(id) end
				end
			end
			local pets = HasPetSpells and HasPetSpells()
			if type(pets) == "number" then
				for i = 1, pets do
					local kind, id = GetSpellBookItemInfo(i, BOOKTYPE_PET or "pet")
					if (kind == "SPELL" or kind == "PETACTION") and id then Add(id, true) end
				end
			end
		end)
	end
	table.sort(list, function(a, b) return a.name < b.name end)
	return list
end
ns.CombatTextBookSpells = BookSpells -- (the test: what the Add list offers)

-- The Add list's entries: the spells you've hit with (most hits first),
-- then the spellbook's others; each { name, icon, info, hits, added }.
local function AddEntries(filter)
	filter = filter and filter:lower() or ""
	local function Fits(name) return filter == "" or name:lower():find(filter, 1, true) ~= nil end
	local hit, book, taken = {}, {}, {}
	for name, seen in pairs(CT.Seen()) do
		if type(seen) == "table" and Fits(name) then
			hit[#hit + 1] = { name = name, icon = seen.icon, hits = tonumber(seen.hits) or 0, added = CT.SpellInfo(name) ~= nil,
				info = { school = seen.school or seen.tickSchool, kind = seen.kind, icon = seen.icon, ticks = seen.ticks } }
			taken[name] = true
		end
	end
	table.sort(hit, function(a, b)
		if a.hits ~= b.hits then return a.hits > b.hits end
		return a.name < b.name
	end)
	for _, spell in ipairs(BookSpells()) do
		if not taken[spell.name] and Fits(spell.name) then
			book[#book + 1] = { name = spell.name, icon = spell.icon, added = CT.SpellInfo(spell.name) ~= nil,
				info = { kind = spell.pet and "pet" or "damage", icon = spell.icon, unknown = not spell.pet or nil } }
		end
	end
	return hit, book
end
ns.CombatTextAddEntries = AddEntries

-- Puts every spell's look and switch back (the list stays): the page's Reset.
function ns.ResetCombatTextSpells()
	for _, group in ipairs(CT.SpellGroups()) do
		for _, name in ipairs(group[2]) do
			CT.Reset(CT.SpellId(name))
			Put(name, "Show", nil)
		end
	end
end
end) -- (ns.Module "style")
