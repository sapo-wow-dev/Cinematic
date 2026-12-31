-- Cinematic: Buff running out (Buffs & Debuffs page, buffEnding, off to start).
--
-- A long buff comes back, alone, once it has less than buffEndingSeconds left,
-- until it ends or is cast again. A player kept missing it (2026-12-27).
-- "Long": lasts at least buffEndingLongMinutes in full (10 to start; ONLY_LIST:
-- none by its length), over a minute, and at least twice the time picked. The
-- ones on Always count however short, from half their time at most (a 90 second
-- one isn't up from its cast); the ones on Never don't. One on Always can have
-- a time of its own (buffEndingOwn), used as picked, and When missing: a gray
-- icon in the row's next empty place while it isn't on you, anyone's cast and
-- its group version counting (the user, 2026-12-29).
-- Groups (the user, the same day): one on Always can have others that count as
-- it (any: a shaman's shields), any one on you being enough; the gray icon is
-- the last one used, or the one picked (show). And a weapon can be on Always
-- ("@main", "@off"): whatever poison, oil, stone or imbue is on it counts.
-- Only if you can cast it (mine; the user: no Thorns on alts that aren't
-- druids): on a character who can't, it never shows, gray or running out.
-- The same for the ones that count by their length (buffEndingCastable; a
-- player, 2026-12-30): food and others' buffs don't, a weapon's always do.
--
-- On the page Always and Never are one list, Your buffs, each with a switch:
-- off is Never. A group switched off is never shown, all of it.
--
-- Your long buffs are kept by their instance ID: read whole at login, after a
-- fight and on a full refresh, else only what each aura change names. The
-- frames pass (Frames.lua) asks here each time and is told when the next one
-- is due (ns.WakeFramesAt), so nothing runs in between. Off: no events.
--
-- In a fight the game keeps your buffs' times secret (rule
-- forever.auras.fight-apis-error), so nothing shows then, and they're read
-- again once it's over. So too all through a battleground's match, a boss
-- encounter and a Mythic+ key, fight or not (forever.pvpmatch.auras-secret).
--
-- In fights (buffEndingInFights, WoW Forever, off to start; the user,
-- 2026-12-29): what was known as the fight began goes on. As one is due, the
-- game's own display is asked for it by its spell ID (UI/FightBuffs.lua) and
-- draws it with its real time, till its old end or till a cast of yours
-- changes your buffs. Someone else's recast can't be seen: it stays up till
-- the old end, with its new time. Nothing gray in a fight.
--
-- What's on a weapon can be read all along (queue qb5be): on WoW Forever your
-- weapons go on between a match's fights, while your buffs can't (handsOnly).
local _, ns = ...

local LEAST = 60 -- seconds: a buff no longer than this isn't a long one
local ONLY_LIST = 61 -- buffEndingLongMinutes, the slider's end: only the ones on Always
ns.BUFF_ENDING_ONLY_LIST = ONLY_LIST
local SUGGEST_LEAST = 30 -- seconds: a shorter one isn't worth suggesting
local RETRY = 5 -- seconds between tries while the game keeps your buffs secret out of a fight

local state = ns.buffEnding -- { icons, up, enchant } (Frames.lua)
local here = {} -- instance ID -> its name in small letters: every buff on you
local wanted, present = {}, {} -- the ones with When missing: { name, own, id, names, hand }; the names on you now
local groupOf, groups, groupsRead = {}, "", "" -- a group's other buffs -> its first, in small letters; as text, now and as last read
local cant, cantNow, spellsHeard = {}, "", false -- the names not to show here (mine, and you can't cast it); as text; SPELLS_CHANGED listened to
local neverToo = {} -- the other buffs of a group on Never, in small letters
local canCast = {} -- a long buff's name in small letters -> whether you can cast it: asked once, again as your spells change
local cased = {} -- a buff's name in small letters -> as it's written on the page (what the game is asked by)
local CAST_WINDOW = 0.5 -- seconds after a cast of yours in which a change can be its buff
local HANDS = { ["@main"] = 16, ["@off"] = 17 } -- a weapon on Always -> its slot
-- (A weapon's place on Always, "@main" or "@off", not a buff's name.)
function ns.IsBuffHand(key) return key:byte(1) == 64 end
ns.BUFF_HANDS = { { "@main", ns.L["Main hand"] }, { "@off", ns.L["Off hand"] } }
ns.OnLanguage(function() ns.TranslateFields(ns.BUFF_HANDS, 2) end) -- (this file loads before the language is known)
local handsWanted, held = false, {} -- When missing on a weapon; whether a weapon is in each slot
local entries = {} -- instance ID, or "main" / "off" -> { ends, lasts, icon, spell, name }
local watcher
local watching = false
local stale = true -- what's kept can't be trusted: a fight, or secret
local triedAt = 0
local enchantsRead = false -- the weapon enchants looked at before: a new one was just put on
local fightOn = false -- from a fight's start till your buffs are read again after it...
local fightOver -- ...and when it ended
local carrying = false -- ...with your buffs known as it began
local hiddenRead, handsOnly = false, false -- your buffs hidden with no fight on: the weapons read; any to show
local unread = {} -- a weapon the game keeps secret
local due, drawn = {}, false -- the spell IDs asked of the game's display; whether any is
local lastOf = {} -- a buff's name -> its entry, kept after it's gone (its full time, for a cast in a fight)
local castName, castSpell, castAt = nil, nil, -math.huge
local dirty, settingsSeen = true, nil
local nextAt, upUntil = math.huge, 0

local NONE = {}
local function IsSecret(value) return issecretvalue and issecretvalue(value) or false end
local function Fighting() return InCombatLockdown() or ns.Flag(UnitAffectingCombat("player")) end

local function InFights() return ns.FightEnding ~= nil and ns.db.buffEndingInFights == true end

local function Changed()
	dirty = true
	ns.framesWake = "buff running out" -- (the frames' pass at once: Core.lua)
	if ns.WakeTick then ns.WakeTick("buff running out") end
end

-- Always and Never, each read again only when its text changes.
local lists = {}
local function Listed(key, spell, name)
	local text, list = ns.db[key] or "", lists[key]
	if not list then
		list = {}
		lists[key] = list
	end
	if list.from ~= text then
		list.from = text
		list.ids, list.names = ns.SpellList(text)
	end
	return list.ids[spell or 0] or name and list.names[name] or false
end
-- Whether one counts by how long it lasts in full.
local function LongEnough(lasts)
	local least = tonumber(ns.db.buffEndingLongMinutes) or 10
	return least < ONLY_LIST and lasts > LEAST and lasts >= least * 60 and lasts >= 2 * (tonumber(ns.db.buffEndingSeconds) or 120)
end

local function OwnOf(name)
	local all = ns.db.buffEndingOwn
	return type(all) == "table" and name and all[name] or nil
end
-- A spell's picture by its ID, or by its name (that only for one you know).
local function Picture(spell)
	local ok, icon = pcall(C_Spell.GetSpellTexture, spell)
	return ok and not IsSecret(icon) and icon or nil
end
-- Whether a weapon is in this slot (a shield, a lantern: no).
local function Weapon(slot)
	local id = GetInventoryItemID("player", slot)
	return id and select(6, C_Item.GetItemInfoInstant(id)) == 2 or false
end
-- The other names a buff goes by (Prayer of Fortitude: UI/CooldownMissing.lua's list), in small letters, into names.
-- Its sets to choose from (armors, shields) aren't the same buff: those start a group (ns.BuffEndingChoices), to see.
local CHOICES = { [687] = true, [168] = true, [324] = true } -- (each set's first)
local function SetOf(name, choices)
	for _, set in ipairs(ns.COOLDOWN_BUFF_ALTERNATIVES or {}) do
		if (CHOICES[set[1]] or false) == choices then
			local names, mine = {}, false
			for _, id in ipairs(set) do
				local other = C_Spell.GetSpellName(id)
				if type(other) == "string" then
					if other:lower() == name then mine = true else names[#names + 1] = other end
				end
			end
			if mine then return names end
		end
	end
end
function ns.BuffEndingChoices(name) return SetOf(name:lower(), true) end
local function AddSame(names, name)
	names[#names + 1] = name
	for _, other in ipairs(SetOf(name, false) or {}) do names[#names + 1] = other:lower() end
end
-- Each on Always (or on another list, key): call(its name in small letters, its spell ID if it's there by it).
local function EachAlways(call, key)
	for entry in (ns.db[key or "buffEndingAlways"] or ""):gmatch("[^,]+") do
		entry = entry:match("^%s*(.-)%s*$")
		local id = tonumber(entry)
		local name = id and C_Spell.GetSpellName(id) or entry
		if name ~= "" then
			local key = name:lower()
			cased[key] = name
			call(key, id)
		end
	end
end
-- The groups, from the settings.
local function ReadGroups()
	wipe(groupOf)
	wipe(neverToo)
	groups = ""
	local all = ns.db.buffEndingOwn
	if type(all) ~= "table" or next(all) == nil then return end
	EachAlways(function(name)
		for _, other in ipairs(all[name] and all[name].any or {}) do
			groupOf[other:lower()], cased[other:lower()] = name, other
			groups = groups .. other .. ","
		end
	end)
	EachAlways(function(name)
		for _, other in ipairs(all[name] and all[name].any or NONE) do neverToo[other:lower()] = true end
	end, "buffEndingNever")
end
-- One's names: its own, its group's (any), and the others each goes by.
local function NamesOf(name, any)
	local names = {}
	AddSame(names, name)
	for _, other in ipairs(any or NONE) do AddSame(names, other:lower()) end
	return names
end
-- Whether you know one of these spells. (By name the game answers only for those: rule forever.spell.texture-by-name.)
local function KnowOne(names)
	for _, name in ipairs(names) do
		if Picture(cased[name] or name) then return true end
	end
	return false
end
-- For the page: whether you can cast it, or one of its group (any).
function ns.BuffEndingCastable(name, any) return KnowOne(NamesOf(name:lower(), any)) end
-- Whether one that counts by its length may show: with buffEndingCastable, only one you can cast (its group version too).
local function CastableOne(name)
	if not ns.db.buffEndingCastable or not name then return true end
	local can = canCast[name]
	if can == nil then
		can = KnowOne(NamesOf(name))
		canCast[name] = can
	end
	return can
end
-- Your spells changed: whether any answer did.
local function CastableAgain()
	local moved = false
	for name, was in pairs(canCast) do
		local can = KnowOne(NamesOf(name))
		if can ~= was then canCast[name], moved = can, true end
	end
	return moved
end
-- Your spells listened to only while one asks for it, or the long ones do.
local function HearSpells(on)
	on = on or ns.db.buffEndingCastable == true
	if spellsHeard == on or not watcher then return end
	spellsHeard = on
	wipe(canCast) -- (not listened to till now: they may have changed)
	if on then watcher:RegisterEvent("SPELLS_CHANGED") else watcher:UnregisterEvent("SPELLS_CHANGED") end
end
-- Read again as a setting changes and with all your buffs (spell names can come late at login); most have none.
local function ReadWanted()
	wipe(wanted)
	wipe(cant)
	handsWanted, cantNow = false, ""
	ReadGroups()
	local all = ns.db.buffEndingOwn
	if type(all) ~= "table" or next(all) == nil then HearSpells(false) return end
	local seen, mine = {}, false
	EachAlways(function(name, id)
		local own = all[name]
		if not (own and (own.missing or own.mine)) or seen[name] then return end
		seen[name] = true
		local names = NamesOf(name, own.any)
		mine = mine or own.mine or false
		if own.mine and not KnowOne(names) then
			-- (Its group version too, unless that's on Always itself.)
			for _, other in ipairs(names) do
				if other == name or not Listed("buffEndingAlways", nil, other) then cant[other] = true end
			end
			cantNow = cantNow .. name .. ","
			return
		end
		if not own.missing then return end
		wanted[#wanted + 1] = { name = name, own = own, id = id, names = names, hand = HANDS[name] }
		if HANDS[name] then handsWanted = true end
	end)
	HearSpells(mine)
end

-- One buff's data kept, or let go if it isn't a long one or on Always. False: secret.
local function Track(aura)
	local id, ends, lasts = aura.auraInstanceID, aura.expirationTime, aura.duration
	if IsSecret(id) or IsSecret(ends) or IsSecret(lasts) or IsSecret(aura.icon) or IsSecret(aura.name)
		or IsSecret(aura.spellId) or IsSecret(aura.isHarmful) then
		return false
	end
	if id == nil or aura.isHarmful then return true end
	local entry = entries[id]
	local name = type(aura.name) == "string" and aura.name:lower() or nil
	if here[id] ~= name then
		here[id] = name
		if #wanted > 0 then dirty = true end
	end
	local own = OwnOf(groupOf[name] or name)
	if own and (own.missing or own.any) and aura.icon then
		own.icons = own.icons or {}
		own.icons[name], own.last = aura.icon, name
	end
	if type(ends) ~= "number" or type(lasts) ~= "number" or ends <= 0 or lasts <= 0
		or lasts <= LEAST and not groupOf[name] and not Listed("buffEndingAlways", aura.spellId, name) then
		if entry then
			entries[id], dirty = nil, true
		end
		return true
	end
	if not entry then
		entry = {}
		entries[id] = entry
	elseif entry.ends == ends then
		return true
	end
	entry.ends, entry.lasts, entry.icon, entry.spell = ends, lasts, aura.icon, aura.spellId
	entry.name = name
	if name then lastOf[name] = entry end
	dirty = true
	return true
end

-- What's on a weapon now: whether anything, its ms left, its own picture. Secret: nil. The game keeps an oil or a stone
-- and a shaman's imbue apart, one entry each (its older call only knows the first kind): the one with the most left.
-- Cost: makes a table a weapon, as your equipment or a weapon's enchant changes.
local PERMANENT = 1 -- (Enum.ItemEnchantType)
local function OnWeapon(slot)
	if not C_Item.GetWeaponEnchantInfo then
		local hasMain, mainLeft, _, _, hasOff, offLeft = GetWeaponEnchantInfo()
		if slot == 17 then hasMain, mainLeft = hasOff, offLeft end
		if IsSecret(hasMain) or IsSecret(mainLeft) then return nil end
		return hasMain and type(mainLeft) == "number", mainLeft
	end
	local most, icon
	for _, one in pairs(C_Item.GetWeaponEnchantInfo(slot - 16)) do
		local has, left = one.hasEnchant, one.timeLeft
		if IsSecret(has) or IsSecret(left) or IsSecret(one.enchantIconID) or IsSecret(one.enchantType) then return nil end
		if has and one.enchantType ~= PERMANENT and type(left) == "number" and left > (most or 0) then
			most, icon = left, one.enchantIconID
		end
	end
	return most ~= nil, most, type(icon) == "number" and icon > 0 and icon or nil
end
-- Its picture kept, for one on Always: the last used, and one of the last four to pick from.
local function LearnHand(name, icon)
	local own = OwnOf(name)
	if not own or not icon then return end
	own.last, own.seen = icon, own.seen or {}
	for _, had in ipairs(own.seen) do if had == icon then return end end
	table.insert(own.seen, 1, icon)
	if #own.seen > 4 then own.seen[5] = nil end
end

-- A weapon enchant isn't an aura, and the game says only what it has left. Its
-- full time: what it had as it was put on; there already at login, long if it
-- still has over a minute.
local function TrackEnchant(key, slot)
	local entry = entries[key]
	local has, left, own = OnWeapon(slot)
	unread["@" .. key] = has == nil
	if has == nil then return end
	LearnHand("@" .. key, own)
	if not has then
		if entry then
			entries[key], dirty = nil, true
		end
		return
	end
	left = left / 1000
	local ends = GetTime() + left
	local icon = ns.WeaponEnchantIcon(slot, own) -- (as the buff row draws it)
	if entry and entry.icon == icon and math.abs(ends - entry.ends) < 1.5 then return end
	local lasts = left
	if not enchantsRead then
		lasts = left > LEAST and math.huge or left
	elseif entry and entry.icon == icon and ends < entry.ends then
		lasts = entry.lasts
	end
	entry = entry or {}
	entries[key] = entry
	entry.ends, entry.lasts, entry.icon, entry.enchant = ends, lasts, icon, true
	entry.name = "@" .. key
	dirty = true
end
-- (A weapon taken off or put on: only one in your hand can miss something.)
local function ReadHeld()
	for name, slot in pairs(HANDS) do
		local now = Weapon(slot)
		if held[name] ~= now then held[name], dirty = now, true end
	end
end
local function ReadEnchants()
	if not (C_Item.GetWeaponEnchantInfo or GetWeaponEnchantInfo) then return end
	TrackEnchant("main", 16)
	TrackEnchant("off", 17)
	enchantsRead = true
	if handsWanted then ReadHeld() end
end

-- Every buff read afresh. False: the game keeps them secret.
local alwaysRead -- (Always as it was then: a short one just put on it isn't kept yet)
local function ReadAll()
	-- (The first one asked for before anything is let go: a fight's are kept till they can be read again.)
	local first = C_UnitAuras.GetAuraDataByIndex("player", 1, "HELPFUL")
	if first and (IsSecret(first) or IsSecret(first.expirationTime)) then return false end
	alwaysRead = ns.db.buffEndingAlways
	wipe(here)
	ReadWanted()
	groupsRead = groups
	for id, entry in pairs(entries) do
		if not entry.enchant then entries[id] = nil end
	end
	for i = 1, 80 do
		local aura = i == 1 and first or i > 1 and C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
		if not aura then break end
		if not Track(aura) then return false end
	end
	pcall(ReadEnchants) -- (your buffs are kept whatever a weapon says; read again as it changes)
	return true
end
-- A fight: what's known goes on in it. (Seen first by the event, an aura change or the frames pass.)
local function BeginFight()
	if not fightOn then
		fightOn, fightOver = true, nil
		carrying = carrying or not stale
		hiddenRead, handsOnly, dirty = false, false, true
	end
	stale = true
end
-- Your buffs hidden with no fight on: your weapons read, the rest let go.
local function ReadHands()
	ReadWanted()
	for id, entry in pairs(entries) do
		if not entry.enchant then entries[id] = nil end
	end
	pcall(ReadEnchants)
	hiddenRead, handsOnly, dirty = true, handsWanted or entries.main ~= nil or entries.off ~= nil, true
end
local function Scan()
	triedAt = GetTime()
	if Fighting() then
		BeginFight()
		return
	end
	local hidden = ns.AurasHidden()
	-- (Still hidden in a fight's last moment, or in a match: told apart by trying again.)
	if hidden and fightOn and not (fightOver and GetTime() - fightOver >= 1.5) then return end
	if hidden and ns.isForever then
		local before = handsOnly or not stale or fightOn
		fightOn, carrying, stale = false, false, true
		if not hiddenRead then
			ReadHands()
			if before or handsOnly then Changed() end
		end
		return
	end
	-- (Hidden with no fight on: asked first, one cheap call, so a whole match costs no failed reads or frames passes.)
	local was, ok, readable = stale, false, false
	if not hidden then ok, readable = pcall(ReadAll) end
	stale = not (ok and readable)
	if not stale then fightOn, carrying, hiddenRead, handsOnly = false, false, false, false end
	if not (was and stale) then Changed() end
end
local function ScanIfStale()
	if watching and stale then Scan() end
end
-- The game began or stopped hiding your buffs: a match, a boss encounter or a key can end long after your last fight.
local function HiddenChanged()
	if watching and (stale or ns.AurasHidden()) then Scan() end
end

local function ReadChange(info)
	local added, updated, removed = info.addedAuras, info.updatedAuraInstanceIDs, info.removedAuraInstanceIDs
	if IsSecret(added) or IsSecret(updated) or IsSecret(removed) then return false end
	if added then
		for _, aura in ipairs(added) do
			if not Track(aura) then return false end
		end
	end
	-- (Only the ones kept: the rest aren't long, and each look makes a table.)
	if updated then
		for _, id in ipairs(updated) do
			if IsSecret(id) then return false end
			if entries[id] then
				local aura = C_UnitAuras.GetAuraDataByAuraInstanceID("player", id)
				if aura and not Track(aura) then return false end
			end
		end
	end
	if removed then
		for _, id in ipairs(removed) do
			if IsSecret(id) then return false end
			if entries[id] then
				entries[id], dirty = nil, true
			end
			if here[id] then
				here[id] = nil
				if #wanted > 0 then dirty = true end
			end
		end
	end
	return true
end

-- A cast of yours in a fight changed your buffs: it's back to its full time, and the others of its group and its other
-- names (a group's version) are over. (On someone else, in the moment your own buffs change: taken for yours.)
local sameOf = {}
local function OwnCast(now)
	local name, test = castName, ns.buffEndingTest
	castName = nil
	if test and test.friend then test.heard = true return end -- (the test's: as if a friend had cast it)
	local lead, same = groupOf[name] or name, sameOf[name]
	if not same then
		same = {}
		for _, other in ipairs(SetOf(name, false) or NONE) do same[other:lower()] = true end
		sameOf[name] = same
	end
	for id, entry in pairs(entries) do
		if not entry.enchant and (entry.name == name or same[entry.name] or (groupOf[entry.name] or entry.name) == lead) then
			entries[id], dirty = nil, true
		end
	end
	local entry = lastOf[name]
	if entry then
		entry.ends, entry.cast = now + entry.lasts, castSpell
		entries["cast " .. name], dirty = entry, true
	end
end
-- What an event says in a fight, with In fights on.
local function FightEvent(event, info, spell)
	if event == "UNIT_SPELLCAST_SUCCEEDED" then
		if IsSecret(spell) or not spell then return end
		local name = C_Spell.GetSpellName(spell)
		if type(name) == "string" and not IsSecret(name) then castName, castSpell, castAt = name:lower(), spell, GetTime() end
	elseif event == "UNIT_AURA" then
		-- (Its lists are secret then, but whether there is one isn't.)
		if castName and type(info) == "table" and GetTime() - castAt <= CAST_WINDOW
			and (type(info.addedAuras) ~= "nil" or type(info.updatedAuraInstanceIDs) ~= "nil") then
			OwnCast(GetTime())
		end
	else
		pcall(ReadEnchants)
	end
	if dirty then Changed() end
end

local function OnEvent(_, event, _, info, spell)
	if event == "PLAYER_REGEN_DISABLED" then
		local match = hiddenRead
		BeginFight()
		-- (Readable one last time: rule forever.auras.caster-readable-at-fight-start. Not in a match.)
		if InFights() and not match then
			local ok, readable = pcall(ReadAll)
			carrying = carrying or ok and readable or false
			Changed()
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		fightOver = GetTime()
		-- (Twice: they may still be secret in the first moment after a fight.)
		ns.TimedAfter("UI/BuffEnding.lua", 0.5, ScanIfStale)
		ns.TimedAfter("UI/BuffEnding.lua", 2, ScanIfStale)
	elseif event == "ADDON_RESTRICTION_STATE_CHANGED" then
		-- (Its answer isn't right yet as the event comes: Checks.lua.)
		ns.TimedAfter("UI/BuffEnding.lua", 0, HiddenChanged)
		ns.TimedAfter("UI/BuffEnding.lua", 0.5, HiddenChanged)
	elseif event == "SPELLS_CHANGED" then
		-- (One learned, or your spells there only now at login.)
		local was = cantNow
		ReadWanted()
		if CastableAgain() or cantNow ~= was then Changed() end
	elseif event == "PLAYER_ENTERING_WORLD" then
		stale = true
		ns.TimedAfter("UI/BuffEnding.lua", 0, ScanIfStale)
	elseif Fighting() then
		BeginFight()
		if InFights() then FightEvent(event, info, spell) end
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		return
	elseif stale and hiddenRead and event ~= "UNIT_AURA" then
		local before = handsOnly
		ReadHands()
		if before or handsOnly then Changed() end
	elseif stale then
		if GetTime() - triedAt >= RETRY then Scan() end
	elseif event ~= "UNIT_AURA" then
		if not pcall(ReadEnchants) then stale = true end
		if dirty then Changed() end
	elseif type(info) ~= "table" or IsSecret(info.isFullUpdate) or info.isFullUpdate then
		Scan()
	else
		local ok, readable = pcall(ReadChange, info)
		if not (ok and readable) then stale = true end
		if dirty or stale then Changed() end
	end
end

local function Watch(on)
	watching = on
	if not watcher then
		watcher = ns.TimedFrame("UI/BuffEnding.lua")
		watcher:SetScript("OnEvent", ns.Profiled("Buff running out", OnEvent))
	end
	watcher:UnregisterAllEvents()
	spellsHeard = false
	stale, enchantsRead = true, false
	fightOn, carrying, hiddenRead, handsOnly = false, false, false, false
	wipe(entries)
	if not on then return end
	watcher:RegisterUnitEvent("UNIT_AURA", "player")
	watcher:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
	if ns.FightEnding then watcher:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player") end
	pcall(watcher.RegisterEvent, watcher, "WEAPON_ENCHANT_CHANGED")
	pcall(watcher.RegisterEvent, watcher, "ADDON_RESTRICTION_STATE_CHANGED") -- (not on every client)
	watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
	watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
	watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
	Scan()
end

-- The gray icons, ours, one in each of the row's next empty places: the game lays its hidden icons out too
-- (BuffFrame.lua; seen in game, q233b). On the buff frame, so they fade and scale with it. copies: how many of the first
-- places Close the gaps' copies took; nil: after the last buff. Each frames pass while the row is up (Frames.lua); made
-- once, and moved only when their place changes.
local grays = {}
function ns.BuffMissingDraw(copies)
	local list = state.up and state.missing or NONE
	if #list == 0 and #grays == 0 then return end
	local frame = _G.BuffFrame
	local places = frame and frame.auraFrames
	if type(places) ~= "table" then return end
	local last = copies
	if not last and #list > 0 then
		last = 0
		while places[last + 1] and ns.Flag(places[last + 1]:IsShown()) do last = last + 1 end
	end
	for i = 1, math.max(#list, #grays) do
		local gray, place = grays[i], list[i] and places[last + i]
		if place then
			if not gray then
				gray = CreateFrame("Frame", nil, frame)
				gray.icon = gray:CreateTexture(nil, "ARTWORK")
				gray.icon:SetDesaturated(true)
				gray:SetAlpha(0.65)
				grays[i] = gray
			end
			if gray.place ~= place then
				gray.place = place
				gray:ClearAllPoints()
				gray:SetAllPoints(place)
				gray.icon:ClearAllPoints()
				gray.icon:SetAllPoints(place.Icon or place)
			end
			if gray.picture ~= list[i] then
				gray.picture = list[i]
				gray.icon:SetTexture(list[i])
				gray.icon:SetDesaturated(true)
			end
			gray:Show()
		elseif gray then
			gray:Hide()
		end
	end
end
-- (For the tests.)
function ns.BuffMissingIcons() return grays end

-- One's picture: its spell's (id, or a name you know), else as it was when last on you.
local function PictureOf(own, name, id) return Picture(id or cased[name] or name) or own and own.icons and own.icons[name] or nil end
-- The gray icon of one on Always: the one picked, else the last used, else the first of them with a picture known (a
-- weapon's: the weapon's own). Nil: none known yet.
local function GrayOf(name, own, id)
	if HANDS[name] then return own and (own.show or own.last) or GetInventoryItemTexture("player", HANDS[name]) end
	local function Of(one) return one and PictureOf(own, one, one == name and id or nil) end
	local picture = own and (Of(own.show) or Of(own.last)) or Of(name)
	for _, other in ipairs(not picture and own and own.any or NONE) do picture = picture or Of(other:lower()) end
	return picture
end
local function Has(want, now)
	if want.hand then
		local entry = entries[want.name:sub(2)] -- utf8: ascii ("@main", "@off")
		return not held[want.name] or unread[want.name] or entry ~= nil and entry.ends > now
	end
	for _, name in ipairs(want.names) do
		if present[name] then return true end
	end
	return false
end
-- The missing ones' pictures (state.missing). One with none known yet waits till it's been on you once.
local function FindMissing(now)
	local missing, n = state.missing, 0
	if #wanted > 0 then
		wipe(present)
		for _, name in pairs(here) do present[name] = true end
		for _, want in ipairs(wanted) do
			local picture = (want.hand or not handsOnly) and not Has(want, now) and GrayOf(want.name, want.own, want.id)
			if picture then
				n = n + 1
				missing[n] = picture
			end
		end
	end
	for i = #missing, n + 1, -1 do missing[i] = nil end
	-- (Just cast: its own icon comes in that place, so ours isn't left there to fade out over it.)
	for i = n + 1, #grays do grays[i]:Hide() end
end

-- One kept: when it's due (now or later) and when it's over. Nil: it doesn't count.
local function Times(entry, now)
	local test = ns.buffEndingTest -- (the test's: { icon, shift }, seconds taken off that one)
	local ends = entry.ends - (test and test.icon == entry.icon and test.shift or 0)
	if ends <= now or not entry.icon then return end
	local group = groupOf[entry.name]
	if cant[group or entry.name] then return end
	local always = group or Listed("buffEndingAlways", entry.spell, entry.name)
	-- (In two groups, one of them switched off: the one that's on counts.)
	if not always and (neverToo[entry.name] or not LongEnough(entry.lasts)) or Listed("buffEndingNever", entry.spell, entry.name) then return end
	if not (always or entry.enchant or CastableOne(entry.name)) then return end
	local most, own = tonumber(ns.db.buffEndingSeconds) or 120, always and OwnOf(group or entry.name)
	return ends - (own and own.under or always and math.min(most, entry.lasts / 2) or most), ends
end

-- With In fights: the ones that may run low in one, the soonest first, told to the game's display while it can still be
-- dressed for them (ns.FightEndingKnown). (Its tables are kept and reused.)
local known, underOf = {}, {}
local function Sooner(a, b)
	if a.from ~= b.from then return a.from < b.from end
	return a.spell < b.spell
end
local function TellKnown(now)
	local n = 0
	wipe(underOf) -- (one buff, one group: the same from two casters once)
	for _, entry in pairs(entries) do
		local from = not entry.enchant and entry.spell and not underOf[entry.spell] and Times(entry, now)
		if from then
			n = n + 1
			underOf[entry.spell] = true
			local one = known[n] or {}
			known[n] = one
			one.spell, one.icon, one.from, one.under = entry.spell, entry.icon, from, entry.ends - from
		end
	end
	for i = #known, n + 1, -1 do known[i] = nil end
	table.sort(known, Sooner)
	ns.FightEndingKnown(known, n)
	ns.FightHandsKnown(entries.main and entries.main.icon, entries.off and entries.off.icon)
end

-- Which ones show now (state.icons: picture -> when it's over), until when,
-- and when the next is due.
local function Work(now)
	if settingsSeen ~= ns.settingsStamp then
		ReadWanted()
		if handsWanted then pcall(ReadEnchants) end
	end
	if InFights() then ns.FightBuffsReady() end
	if not handsOnly and (alwaysRead ~= ns.db.buffEndingAlways or groupsRead ~= groups) then
		local ok, readable = pcall(ReadAll)
		if not (ok and readable) then
			stale, upUntil = true, 0
			return
		end
	end
	FindMissing(now)
	local icons = state.icons
	-- (One no longer due fades out from now, as a new buff whose time is up.)
	for icon, untilAt in pairs(icons) do
		if untilAt > now then icons[icon] = now elseif now - untilAt > 10 then icons[icon] = nil end
	end
	nextAt, upUntil, state.enchant = math.huge, 0, false
	for id, entry in pairs(entries) do
		local from, ends = Times(entry, now)
		if entry.ends <= now then
			entries[id] = nil
		elseif from then
			if from > now then
				nextAt = math.min(nextAt, from)
			else
				icons[entry.icon] = math.max(icons[entry.icon] or 0, ends)
				upUntil, nextAt = math.max(upUntil, ends), math.min(nextAt, ends)
				state.enchant = state.enchant or entry.enchant or false
			end
		end
	end
	if InFights() then TellKnown(now) end
	dirty, settingsSeen = false, ns.settingsStamp
end

-- The same in a fight: the ones due asked of the game's display. (Not with your buffs unknown: just your weapons.)
local function FightWork(now)
	if settingsSeen ~= ns.settingsStamp then ReadWanted() end
	wipe(state.icons)
	wipe(state.missing)
	wipe(due)
	wipe(underOf)
	nextAt, upUntil, state.enchant = math.huge, 0, false
	local main, off = false, false
	for id, entry in pairs(entries) do
		local from, ends = Times(entry, now)
		if entry.ends <= now then
			entries[id] = nil
		elseif from and (carrying or entry.enchant) then
			if from > now then
				nextAt = math.min(nextAt, from)
			else
				if entry.enchant then
					main, off = main or id == "main", off or id == "off"
				else
					due[#due + 1] = entry.spell
					underOf[entry.spell] = entry.ends - from
					if entry.cast and entry.cast ~= entry.spell then due[#due + 1] = entry.cast end
				end
				upUntil, nextAt = math.max(upUntil, ends), math.min(nextAt, ends)
			end
		end
	end
	table.sort(due) -- (the same ones, the same list: nothing is asked again)
	drawn = #due > 0 or main or off
	if not ns.FightEnding(due, main, off, underOf) then upUntil = 0 end
	dirty, settingsSeen = false, ns.settingsStamp
end
local function FightDone()
	drawn, dirty = false, true
	wipe(due)
	ns.FightEnding(due, false, false)
end

-- Each frames pass (Frames.lua), after it knows the fight: state.up, whether
-- one shows now. (Off: one read and a compare.)
function ns.BuffEndingPass(now, cinematic, fighting)
	local on = ns.db.buffEnding and ns.PageOn("handleBuffs") and true or false
	if on ~= watching then Watch(on) end
	if on and fighting and not fightOn then BeginFight() end
	-- (On till your buffs are read again after it, so none blinks out.)
	local fight = on and cinematic and (fighting or carrying and stale) and InFights() and not ns.OnTaxi()
	if drawn and not fight then FightDone() end
	if fight then
		if dirty or now >= nextAt or settingsSeen ~= ns.settingsStamp then FightWork(now) end
		state.running = upUntil > now
		state.up = state.running
		if nextAt < math.huge then ns.WakeFramesAt(nextAt, "buff running out") end
		return
	end
	-- (A weapon put on Always in a match: only your settings say so.)
	if on and hiddenRead and stale and settingsSeen ~= ns.settingsStamp then
		ReadHands()
		settingsSeen = ns.settingsStamp
	end
	if not on or not cinematic or fighting or stale and not handsOnly or ns.OnTaxi() then
		state.up, state.running = false, false
		return
	end
	local worked = dirty or now >= nextAt or settingsSeen ~= ns.settingsStamp
	if worked then Work(now) end
	local before = state.up
	state.running = upUntil > now
	state.up = state.running or #state.missing > 0 and not ns.Flag(UnitIsDeadOrGhost("player"))
	-- (Up already: the pass leaves its row standing, so the row is told.)
	if worked and before and state.up then ns.RedrawNewBuffs() end
	if nextAt < math.huge then ns.WakeFramesAt(nextAt, "buff running out") end
end

-- The page's suggestions: your buffs with a timer now, by name, on neither
-- list nor in a group (one that counts already can have a time of its own
-- there, and When missing), your weapons first; not for a group (inGroup). Only while the page draws its line, and read at
-- most once a second (a slider's drag draws it each step); in a fight, or kept
-- secret, the ones last read.
local yours, yoursAt = {}, -math.huge
local function ReadYours()
	local found, seen = {}, {}
	for i = 1, 80 do
		local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
		if not aura then break end
		local name, lasts = aura.name, aura.duration
		if IsSecret(name) or IsSecret(lasts) or IsSecret(aura.spellId) then return end
		if type(name) == "string" and name ~= "" and type(lasts) == "number" and lasts >= SUGGEST_LEAST and not seen[name] then
			seen[name] = true
			found[#found + 1] = { name = name, spell = aura.spellId, lasts = lasts, icon = aura.icon }
		end
	end
	yours = found
end
function ns.BuffEndingSuggest(inGroup)
	if GetTime() - yoursAt >= 1 and not Fighting() then
		yoursAt = GetTime()
		pcall(ReadYours)
	end
	local out = {}
	ReadGroups()
	for _, hand in ipairs(inGroup and NONE or ns.BUFF_HANDS) do
		if Weapon(HANDS[hand[1]]) and not Listed("buffEndingAlways", nil, hand[1]) and not Listed("buffEndingNever", nil, hand[1]) then
			out[#out + 1] = hand[2]
		end
	end
	for _, buff in ipairs(yours) do
		local name = buff.name:lower()
		-- (A comma parts the list's entries: one with it in its name can't be on it.)
		if not buff.name:find(",", 1, true) and not groupOf[name] and not neverToo[name]
			and not Listed("buffEndingAlways", buff.spell, name) and not Listed("buffEndingNever", buff.spell, name) then
			out[#out + 1] = buff.name
		end
	end
	return out
end

-- A buff's picture by its name, for the page: its spell's (by the ID it's on Always with, if it is), else as it was when
-- last seen on you. Nil: not known.
function ns.BuffEndingPicture(name)
	local key = name:lower()
	for _, buff in ipairs(yours) do
		if buff.name:lower() == key and not IsSecret(buff.icon) then return buff.icon end
	end
	local byID
	EachAlways(function(each, id) if each == key and id then byID = id end end)
	ReadGroups()
	return PictureOf(OwnOf(groupOf[key] or key), key, byID)
end
-- One on Always as it shows, by its name in small letters: gray (missing), or in color, running out. Nil: not known.
function ns.BuffEndingIcon(name, gray)
	local own = OwnOf(name)
	if HANDS[name] then return gray and GrayOf(name, own) or GetInventoryItemTexture("player", HANDS[name]) end
	local byID
	EachAlways(function(each, id) if each == name and id then byID = id end end)
	if gray then return GrayOf(name, own, byID) end
	return own and own.last and PictureOf(own, own.last, own.last == name and byID or nil) or ns.BuffEndingPicture(name)
end

-- (For the tests: worked out again; and what's kept.)
function ns.BuffEndingAgain() Changed() end
ns.BuffEndingOnWeapon = OnWeapon
function ns.BuffEndingState() return entries, stale, nextAt, upUntil, watching end
function ns.BuffEndingFight() return due, carrying, handsOnly, fightOn end
