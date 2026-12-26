-- /cine debug petlearn: what the game tells an addon as your pet learns an
-- ability (planning a card for it, Tools/tests/pet-ability-card.md). Steps:
--   1 book   the game's "learned" wordings, your pet and its spellbook: plain
--            or secret, ranks, icons (nothing to do)
--   2 learn  you teach your pet ONE new ability, any way (a warlock's
--            grimoire, a hunter's Beast Training) or, a hunter, learn one off
--            a tamed beast: every line, event and spellbook change around it
--   3 swap   another demon out (a hunter: dismiss and call): what a mere swap
--            looks like, so a card never takes it for something learned
-- Only listens: nothing is changed. Into CinematicDB.petLearnTestLog.
local _, ns = ...

local MAX = 500 -- lines kept a step
local SETTLED = 5 -- seconds a pet's been out before a new spell in its book counts as learned

local function Secret(value) return issecretvalue ~= nil and issecretvalue(value) end
local function Text(value)
	if Secret(value) then return "SECRET" end
	return (tostring(value):gsub("|", "||"))
end
-- One call's answer, nil when it errors.
local function Ask(fn, ...)
	if not fn then return nil end
	local ok, a, b = pcall(fn, ...)
	if ok then return a, b end
end

local STRINGS = { "ERR_LEARN_ABILITY_S", "ERR_LEARN_SPELL_S", "ERR_LEARN_PASSIVE_S", "ERR_PET_LEARN_ABILITY_S",
	"ERR_PET_LEARN_SPELL_S" }
-- A game wording as a pattern catching its name.
local function Pattern(format)
	return "^" .. format:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"):gsub("%%%%s", "(.+)") .. "$"
end
-- Which of the wordings a line is, and the name in it.
local function Learned(line)
	if type(line) ~= "string" or Secret(line) then return nil end
	for _, key in ipairs(STRINGS) do
		local format = _G[key]
		local name = type(format) == "string" and line:match(Pattern(format))
		if name then return key, (name:match("|h%[?(.-)%]?|h") or name) end
	end
end

local function PetKey()
	local guid = Ask(UnitGUID, "pet")
	if guid == nil then return nil end
	return Secret(guid) and "SECRET" or guid
end

-- The pet's spellbook: spell ID -> { name, rank, passive, icon }, and how many.
local function Book()
	local book, count = {}, 0
	local C, bank = C_SpellBook, Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet
	local number = C and Ask(C.HasPetSpells)
	if type(number) ~= "number" or Secret(number) then return book, 0, Text(number) end
	for slot = 1, number do
		local info = Ask(C.GetSpellBookItemInfo, slot, bank)
		if type(info) == "table" then
			local id = info.spellID or info.actionID
			if Secret(id) or id == nil then id = "slot " .. slot .. " " .. Text(id) end
			book[id] = { name = info.name, rank = info.subName, passive = info.isPassive, icon = info.iconID }
			count = count + 1
		end
	end
	return book, count, Text(number)
end
local function Spell(id, spell)
	return ("%s %s (%s) passive %s icon %s"):format(Text(id), Text(spell.name), Text(spell.rank), Text(spell.passive),
		Text(spell.icon))
end

local EVENTS = { "CHAT_MSG_SYSTEM", "UI_INFO_MESSAGE", "LEARNED_SPELL_IN_SKILL_LINE", "SPELLS_CHANGED",
	"PET_BAR_UPDATE", "PET_UI_UPDATE", "SPELL_PUSHED_TO_ACTIONBAR", "TRAINER_SHOW", "TRAINER_UPDATE", "TRAINER_CLOSED",
	"MERCHANT_SHOW", "MERCHANT_CLOSED", "BAG_UPDATE_DELAYED" }
local UNIT_EVENTS = { UNIT_PET = "player", UNIT_PET_TRAINING_POINTS = "pet" }

-- Listens till stopped: add(line) for each thing seen. watch.learned: what
-- said a pet ability was learned; watch.swapped: a different pet is out.
local function Listen(add)
	local watch = CreateFrame("Frame")
	local pet, since, book = PetKey(), GetTime(), (Book())
	local first, readSoon = pet, false
	-- (The book read a moment after what may have changed it, once for many.)
	local function Read(why)
		readSoon = false
		local key, now, count = PetKey(), Book()
		if key ~= pet then
			add(("pet %s -> %s (book: %d spells) after %s"):format(Text(pet), Text(key), count, why))
			if key and key ~= first then watch.swapped = true end
			pet, since, book = key, GetTime(), now
			return
		end
		for id, spell in pairs(now) do
			if not book[id] then
				local out = GetTime() - since
				add(("book + %s, pet out %.1f s, after %s"):format(Spell(id, spell), out, why))
				if out >= SETTLED and pet then watch.learned = "book" end
			end
		end
		for id, spell in pairs(book) do
			if not now[id] then add(("book - %s after %s"):format(Spell(id, spell), why)) end
		end
		book = now
	end
	local function InBook(name)
		for _, spell in pairs((Book())) do
			if not Secret(spell.name) and spell.name == name then return true end
		end
		return false
	end
	for _, event in ipairs(EVENTS) do pcall(watch.RegisterEvent, watch, event) end
	for event, unit in pairs(UNIT_EVENTS) do pcall(watch.RegisterUnitEvent, watch, event, unit) end
	pcall(watch.RegisterUnitEvent, watch, "UNIT_SPELLCAST_SUCCEEDED", "player", "pet")
	watch:SetScript("OnEvent", function(_, event, a, b, c)
		if event == "CHAT_MSG_SYSTEM" or event == "UI_INFO_MESSAGE" then
			local line = event == "UI_INFO_MESSAGE" and b or a
			local key, name = Learned(line)
			if key then
				local known = InBook(name)
				add(("%s %s: %s | name on the pet now: %s"):format(event, key, Text(line), tostring(known)))
				if known or key:find("PET", 1, true) then watch.learned = watch.learned or "line" end
			elseif Secret(line) then
				add(event .. " SECRET")
			elseif type(line) == "string" and line:lower():find("learn", 1, true) then
				add(("%s (none of the wordings): %s"):format(event, Text(line)))
			end -- (any other line's left out: they carry players' names)
		elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
			local name, rank
			if not Secret(c) and C_Spell then name, rank = Ask(C_Spell.GetSpellName, c), Ask(C_Spell.GetSpellSubtext, c) end
			add(("%s %s %s %s (%s)"):format(event, Text(a), Text(c), Text(name), Text(rank)))
		elseif event == "MERCHANT_SHOW" then
			add(event)
			for i = 1, (Ask(_G.GetMerchantNumItems) or 0) do
				local item = Ask(GetMerchantItemID, i)
				local spell, id = Ask(C_Item and C_Item.GetItemSpell, item)
				if spell then add(("  sells item %s: teaches or casts %s %s"):format(Text(item), Text(spell), Text(id))) end
			end
		elseif event == "TRAINER_SHOW" then
			add(("%s %s services, first %s"):format(event, Text(Ask(_G.GetNumTrainerServices)),
				Text(Ask(_G.GetTrainerServiceInfo, 1))))
		else
			add(("%s %s %s"):format(event, a ~= nil and Text(a) or "", b ~= nil and Text(b) or ""))
		end
		if event ~= "UNIT_SPELLCAST_SUCCEEDED" and not readSoon then
			readSoon = true
			C_Timer.After(0.1, function() if not watch.off then Read(event) end end)
		end
	end)
	function watch.Stop()
		watch.off = true
		watch:UnregisterAllEvents()
	end
	return watch
end

-- A step's listening: its lines timed into the log, till done(watch) or a button.
local function Record(r, ask, button, done)
	local start, count = GetTime(), 0
	local watch = Listen(function(line)
		count = count + 1
		if count <= MAX then r:Log(("%7.2f %s"):format(GetTime() - start, line)) end
	end)
	local woke = r:WaitFor(ask, { check = function() return done(watch) end, buttons = { button } })
	r:Sleep(4) -- (what comes after it)
	watch.Stop()
	r:Log(("%d lines, %d kept"):format(count, math.min(count, MAX)))
	return watch, woke
end

local function HasPetClass(r)
	local _, class = UnitClass("player")
	if class == "WARLOCK" or class == "HUNTER" then return class end
	r:Skip("not a warlock or hunter: " .. Text(class))
end

ns.TestKit.Define({
	name = "petlearn", key = "petLearnTest", title = "Pet ability recorder",
	about = "records what the game says as your pet learns an ability, and as you swap pets",
	needs = "a warlock (or a hunter of level 10 or more) with a pet out, by a demon trainer, able to buy one grimoire your demon hasn't learned",
	gamepad = false,
	context = function()
		return ("pet %s, book %s"):format(Text(PetKey()), select(3, Book()))
	end,
	steps = {
		{ key = "book", title = "the wordings and your pet's spellbook", run = function(r)
			if not HasPetClass(r) then return end
			for _, key in ipairs(STRINGS) do r:Log(key .. " = " .. Text(_G[key])) end
			r:Probe("UnitGUID(pet)", UnitGUID, "pet")
			r:Probe("UnitName(pet)", UnitName, "pet")
			r:Probe("UnitCreatureFamily(pet)", _G.UnitCreatureFamily, "pet")
			r:Probe("PetHasSpellbook", _G.PetHasSpellbook)
			local info = _G.C_PetInfo
			if info then r:Probe("GetPetTrainingPoints", info.GetPetTrainingPoints) end
			local book, count, said = Book()
			r:Log(("HasPetSpells %s, %d read"):format(said, count))
			for id, spell in pairs(book) do r:Log("  " .. Spell(id, spell)) end
			if not PetKey() then return r:Skip("no pet out") end
			r:Verdict(count > 0, "the pet's spellbook reads: " .. count .. " spells")
		end },
		{ key = "learn", title = "your pet learns one ability", run = function(r)
			local class = HasPetClass(r)
			if not class then return end
			local watch = Record(r, class == "WARLOCK"
				and "Buy one grimoire from a demon trainer and use it, with that demon out."
				or "Teach your pet one new ability with Beast Training.", "Can't do it",
				function(w) return w.learned end)
			if not watch.learned then return r:Skip("nothing learned") end
			r:Pass("told by: " .. watch.learned)
		end },
		{ key = "swap", title = "a different pet out", run = function(r)
			local class = HasPetClass(r)
			if not class then return end
			local watch = Record(r, class == "WARLOCK" and "Summon a different demon."
				or "Dismiss your pet, then call it back.", "Can't do it", function(w)
				if class == "HUNTER" then
					if not PetKey() then w.gone = true end
					return w.gone and PetKey() ~= nil
				end
				return w.swapped
			end)
			if not (watch.swapped or watch.gone) then return r:Skip("no swap") end
			r:Verdict(not watch.learned, "a swap alone doesn't read as learned"
				.. (watch.learned and (" (said by: " .. watch.learned .. ")") or ""))
		end },
	},
})
