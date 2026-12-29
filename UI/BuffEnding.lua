-- Cinematic: Buff running out (Buffs & Debuffs page, buffEnding, off to start).
--
-- A long buff comes back, alone, once it has less than buffEndingSeconds left,
-- until it ends or is cast again. A player kept missing it (2026-12-27).
-- "Long": lasts at least buffEndingLongMinutes in full (10 to start; ONLY_LIST:
-- none by its length), over a minute, and at least twice the time picked. The
-- ones on Always count however short, from half their time at most (a 90 second
-- one isn't up from its cast); the ones on Never don't.
--
-- Your long buffs are kept by their instance ID: read whole at login, after a
-- fight and on a full refresh, else only what each aura change names. The
-- frames pass (Frames.lua) asks here each time and is told when the next one
-- is due (ns.WakeFramesAt), so nothing runs in between. Off: no events.
--
-- In a fight the game keeps your buffs' times secret (rule
-- forever.auras.fight-apis-error), so nothing shows then, and they're read
-- again once it's over.
local _, ns = ...

local LEAST = 60 -- seconds: a buff no longer than this isn't a long one
local ONLY_LIST = 61 -- buffEndingLongMinutes, the slider's end: only the ones on Always
ns.BUFF_ENDING_ONLY_LIST = ONLY_LIST
local SUGGEST_LEAST = 30 -- seconds: a shorter one isn't worth suggesting
local RETRY = 5 -- seconds between tries while the game keeps your buffs secret out of a fight

local state = ns.buffEnding -- { icons, up, enchant } (Frames.lua)
local entries = {} -- instance ID, or "main" / "off" -> { ends, lasts, icon, spell, name }
local watcher
local watching = false
local stale = true -- what's kept can't be trusted: a fight, or secret
local triedAt = 0
local enchantsRead = false -- the weapon enchants looked at before: a new one was just put on
local dirty, settingsSeen = true, nil
local nextAt, upUntil = math.huge, 0

local function IsSecret(value) return issecretvalue and issecretvalue(value) or false end
local function Fighting() return InCombatLockdown() or ns.Flag(UnitAffectingCombat("player")) end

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
	if type(ends) ~= "number" or type(lasts) ~= "number" or ends <= 0 or lasts <= 0
		or lasts <= LEAST and not Listed("buffEndingAlways", aura.spellId, name) then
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
	dirty = true
	return true
end

-- A weapon enchant isn't an aura, and the game says only what it has left. Its
-- full time: what it had as it was put on; there already at login, long if it
-- still has over a minute.
local function TrackEnchant(key, slot, has, left)
	local entry = entries[key]
	if IsSecret(has) or IsSecret(left) then return end
	if not has or type(left) ~= "number" then
		if entry then
			entries[key], dirty = nil, true
		end
		return
	end
	left = left / 1000
	local ends = GetTime() + left
	local icon = GetInventoryItemTexture("player", slot)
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
	dirty = true
end
local function ReadEnchants()
	if not GetWeaponEnchantInfo then return end
	local hasMain, mainLeft, _, _, hasOff, offLeft = GetWeaponEnchantInfo()
	TrackEnchant("main", 16, hasMain, mainLeft)
	TrackEnchant("off", 17, hasOff, offLeft)
	enchantsRead = true
end

-- Every buff read afresh. False: the game keeps them secret.
local alwaysRead -- (Always as it was then: a short one just put on it isn't kept yet)
local function ReadAll()
	alwaysRead = ns.db.buffEndingAlways
	for id, entry in pairs(entries) do
		if not entry.enchant then entries[id] = nil end
	end
	for i = 1, 80 do
		local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
		if not aura then break end
		if not Track(aura) then return false end
	end
	ReadEnchants()
	return true
end
local function Scan()
	triedAt = GetTime()
	if Fighting() then
		stale = true
		return
	end
	local ok, readable = pcall(ReadAll)
	stale = not (ok and readable)
	Changed()
end
local function ScanIfStale()
	if watching and stale then Scan() end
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
		end
	end
	return true
end

local function OnEvent(_, event, _, info)
	if event == "PLAYER_REGEN_DISABLED" then
		stale = true
	elseif event == "PLAYER_REGEN_ENABLED" then
		-- (Twice: they may still be secret in the first moment after a fight.)
		ns.TimedAfter("UI/BuffEnding.lua", 0.5, ScanIfStale)
		ns.TimedAfter("UI/BuffEnding.lua", 2, ScanIfStale)
	elseif event == "PLAYER_ENTERING_WORLD" then
		stale = true
		ns.TimedAfter("UI/BuffEnding.lua", 0, ScanIfStale)
	elseif Fighting() then
		stale = true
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
	stale, enchantsRead = true, false
	wipe(entries)
	if not on then return end
	watcher:RegisterUnitEvent("UNIT_AURA", "player")
	watcher:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
	pcall(watcher.RegisterEvent, watcher, "WEAPON_ENCHANT_CHANGED")
	watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
	watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
	watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
	Scan()
end

-- Which ones show now (state.icons: picture -> when it's over), until when,
-- and when the next is due.
local function Work(now)
	if alwaysRead ~= ns.db.buffEndingAlways then
		local ok, readable = pcall(ReadAll)
		if not (ok and readable) then
			stale, upUntil = true, 0
			return
		end
	end
	local icons, most = state.icons, tonumber(ns.db.buffEndingSeconds) or 120
	-- (One no longer due fades out from now, as a new buff whose time is up.)
	for icon, untilAt in pairs(icons) do
		if untilAt > now then icons[icon] = now elseif now - untilAt > 10 then icons[icon] = nil end
	end
	nextAt, upUntil, state.enchant = math.huge, 0, false
	local test = ns.buffEndingTest -- (the test's: { icon, shift }, seconds taken off that one)
	for id, entry in pairs(entries) do
		local ends = entry.ends - (test and test.icon == entry.icon and test.shift or 0)
		local always = Listed("buffEndingAlways", entry.spell, entry.name)
		local under = always and math.min(most, entry.lasts / 2) or most
		if entry.ends <= now then
			entries[id] = nil
		elseif ends > now and entry.icon and (always or LongEnough(entry.lasts))
			and not Listed("buffEndingNever", entry.spell, entry.name) then
			if ends - under > now then
				nextAt = math.min(nextAt, ends - under)
			else
				icons[entry.icon] = math.max(icons[entry.icon] or 0, ends)
				upUntil, nextAt = math.max(upUntil, ends), math.min(nextAt, ends)
				state.enchant = state.enchant or entry.enchant or false
			end
		end
	end
	dirty, settingsSeen = false, ns.settingsStamp
end

-- Each frames pass (Frames.lua), after it knows the fight: state.up, whether
-- one shows now. (Off: one read and a compare.)
function ns.BuffEndingPass(now, cinematic, fighting)
	local on = ns.db.buffEnding and ns.PageOn("handleBuffs") and true or false
	if on ~= watching then Watch(on) end
	if not on or not cinematic or fighting or stale or ns.OnTaxi() then
		state.up = false
		return
	end
	if dirty or now >= nextAt or settingsSeen ~= ns.settingsStamp then Work(now) end
	state.up = upUntil > now
	if nextAt < math.huge then ns.WakeFramesAt(nextAt, "buff running out") end
end

-- The page's suggestions: your buffs with a timer now, by name, on neither
-- list, that a click would change: for Always the ones that don't count yet,
-- for Never the ones that do. Only while the page draws its line, and read at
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
			found[#found + 1] = { name = name, spell = aura.spellId, lasts = lasts }
		end
	end
	yours = found
end
function ns.BuffEndingSuggest(always)
	if GetTime() - yoursAt >= 1 and not Fighting() then
		yoursAt = GetTime()
		pcall(ReadYours)
	end
	local out = {}
	for _, buff in ipairs(yours) do
		local name = buff.name:lower()
		-- (A comma parts the list's entries: one with it in its name can't be on it.)
		if LongEnough(buff.lasts) ~= always and not buff.name:find(",", 1, true)
			and not Listed("buffEndingAlways", buff.spell, name) and not Listed("buffEndingNever", buff.spell, name) then
			out[#out + 1] = buff.name
		end
	end
	return out
end

-- (For the tests: worked out again; and what's kept.)
function ns.BuffEndingAgain() Changed() end
function ns.BuffEndingState() return entries, stale, nextAt, upUntil, watching end
