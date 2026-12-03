-- The replay bench's quest log, auras, map and unit cursors, from a recording
-- (Tools/sim/bench.lua installs it). The recorder (SimCore.lua) takes the
-- quest log, each tracked quest's objectives, the auras on you, your
-- target, focus and pet, and your map (place, its quests) when a recording
-- starts (scenario.questLog, scenario.auras, scenario.mapFacts), and a unit's cursor (the quest giver look,
-- SetUnitCursorTexture) with its other facts. Read as the game answers
-- them: a new table each call where the game makes one (GetInfo, an aura's
-- data, the objectives), so Cinematic's garbage from them counts as in the
-- game. A recording without them: an empty quest log, no auras, no cursor
-- (as before).
--
-- Before 2026-12-02 the bench's quest log was always empty and nobody had
-- auras: the player standing still in game had 24 tracked quests, and the
-- quest features' work (and garbage) never ran offline.
-- luacheck: push ignore 111 112 113 212 431
return function(bench, Read, Partial)
	local data, count = bench.data, bench.count
	local function Add(t, key)
		t[key] = (t[key] or 0) + 1
	end
	local function Has(name)
		return data.HasFunction(name) ~= false
	end
	local function Scenario()
		return bench.scenario or {}
	end
	local function Value(v)
		if v == "?" then return bench.SECRET end
		return v
	end
	local function Copy(t)
		local out = {}
		for k, v in pairs(t) do
			if type(v) ~= "table" then out[k] = Value(v) end
		end
		return out
	end

	-- The quest log ------------------------------------------------------------
	local function Log()
		local log = Scenario().questLog
		return type(log) == "table" and log or {}
	end
	local function ByID(id)
		for i, entry in ipairs(Log()) do
			if entry.questID == id and not entry.isHeader then return entry, i end
		end
	end
	-- (Every field the game's QuestInfo has, as GetInfo gives it: a recorded
	-- entry has the client's own.)
	local function Info(i)
		local entry = Log()[i]
		if not entry then return nil end
		local info = Copy(entry)
		info.objectives, info.watchType = nil, nil
		info.questLogIndex = i
		return info
	end
	local Q = {
		GetNumQuestLogEntries = Read("C_QuestLog.GetNumQuestLogEntries", function()
			local quests = 0
			for _, entry in ipairs(Log()) do
				if not entry.isHeader then quests = quests + 1 end
			end
			return #Log(), quests
		end),
		GetInfo = Read("C_QuestLog.GetInfo", Info, true),
		GetQuestIDForLogIndex = Read("C_QuestLog.GetQuestIDForLogIndex", function(i)
			local entry = Log()[i]
			return entry and not entry.isHeader and entry.questID or nil
		end),
		GetLogIndexForQuestID = Read("C_QuestLog.GetLogIndexForQuestID", function(id)
			local _, i = ByID(id)
			return i
		end),
		GetTitleForQuestID = Read("C_QuestLog.GetTitleForQuestID", function(id)
			local entry = ByID(id)
			return entry and entry.title or nil
		end),
		IsComplete = Read("C_QuestLog.IsComplete", function(id)
			local entry = ByID(id)
			return entry ~= nil and entry.isComplete == true
		end),
		IsOnQuest = Read("C_QuestLog.IsOnQuest", function(id) return ByID(id) ~= nil end),
		-- (A list of tables, new each call, as the game's. Each count as the
		-- recording last had it: "quest:<id>" facts, SimCore.lua LookQuests;
		-- the start's snapshot before any.)
		GetQuestObjectives = Read("C_QuestLog.GetQuestObjectives", function(id)
			local entry = ByID(id)
			local list = {}
			local now = bench.state.units["quest:" .. tostring(id)]
			local counts = {}
			if now and now.objectives ~= nil then
				for count in tostring(now.objectives):gmatch("[^,]+") do counts[#counts + 1] = tonumber(count) end
			end
			for k, objective in ipairs(entry and entry.objectives or {}) do
				local copy = Copy(objective)
				if counts[k] then
					copy.numFulfilled = counts[k]
					local need = tonumber(objective.numRequired)
					if need then copy.finished = counts[k] >= need end
				end
				list[k] = copy
			end
			return list
		end, true),
		GetQuestWatchType = Read("C_QuestLog.GetQuestWatchType", function(id)
			local entry = ByID(id)
			return entry and entry.watchType or nil
		end),
		GetNumQuestWatches = Read("C_QuestLog.GetNumQuestWatches", function()
			local n = 0
			for _, entry in ipairs(Log()) do
				if not entry.isHeader and entry.watchType ~= nil then n = n + 1 end
			end
			return n
		end),
		-- (The quests on your map as recorded (mapFacts), new tables each call;
		-- another map's, none.)
		GetQuestsOnMap = Read("C_QuestLog.GetQuestsOnMap", function(mapID)
			local facts = Scenario().mapFacts
			local list = {}
			if type(facts) == "table" and facts.mapID == mapID then
				for k, quest in ipairs(facts.questsOnMap or {}) do list[k] = Copy(quest) end
			end
			return list
		end, true),
		-- (Not recorded: no unit tied to a quest.)
		UnitIsRelatedToActiveQuest = Read("C_QuestLog.UnitIsRelatedToActiveQuest", function() return false end),
		IsQuestFlaggedCompleted = Read("C_QuestLog.IsQuestFlaggedCompleted", function() return false end),
		GetQuestTagInfo = Read("C_QuestLog.GetQuestTagInfo", function() return nil end),
	}
	_G.C_QuestLog = Partial("C_QuestLog", Q)
	-- (A quest's progress bar, where the client has one: the recording's percent.)
	if data.HasFunction("GetQuestProgressBarPercent") then
		_G.GetQuestProgressBarPercent = Read("GetQuestProgressBarPercent", function(id)
			local now = bench.state.units["quest:" .. tostring(id)]
			return now and tonumber(now.percent) or 0
		end)
	end
	if Has("GetNumQuestWatches") then _G.GetNumQuestWatches = Q.GetNumQuestWatches end
	-- (Nothing super tracked: not recorded.)
	_G.C_SuperTrack = Partial("C_SuperTrack", {
		GetSuperTrackedQuestID = Read("C_SuperTrack.GetSuperTrackedQuestID", function() return 0 end),
		IsSuperTrackingUserWaypoint = Read("C_SuperTrack.IsSuperTrackingUserWaypoint", function() return false end),
	})

	-- The map ------------------------------------------------------------------
	-- Your map and place on it as recorded (scenario.mapFacts, SimCore.lua
	-- Core.MapFacts); a recording without: no map (nil), as where the game
	-- has none. A position comes back as the game's does, a Vector2D: a new
	-- table with the mixin's 16 methods copied in (CreateFromMixins), about
	-- 2.5 KB of the caller's garbage each, as the game's (the API docs:
	-- vector2(Vector2DMixin)).
	local VECTOR = {}
	for _, method in ipairs({ "OnLoad", "IsEqualTo", "GetXY", "SetXY", "ScaleBy", "DivideBy", "Add", "Subtract", "Cross",
		"Dot", "IsZero", "GetLengthSquared", "GetLength", "Normalize", "RotateDirection", "Clone" }) do
		VECTOR[method] = function() end
	end
	VECTOR.OnLoad = function(v, x, y) v.x, v.y = x, y end
	VECTOR.SetXY = VECTOR.OnLoad
	VECTOR.GetXY = function(v) return v.x, v.y end
	local function Vector(x, y)
		local v = {}
		for name, fn in pairs(VECTOR) do v[name] = fn end
		v:OnLoad(x, y)
		return v
	end
	VECTOR.Clone = function(v) return Vector(v.x, v.y) end
	-- (The game's CreateVector2D is its Lua: Cinematic's garbage when it calls it.)
	if type(rawget(_G, "CreateVector2D")) ~= "function" then rawset(_G, "CreateVector2D", Vector) end
	local function Facts()
		local facts = Scenario().mapFacts
		return type(facts) == "table" and facts or nil
	end
	-- (Any point from the three corners recorded: the world's place is linear in the map's.)
	local function World(facts, mx, my)
		local a, b, c = facts.world00, facts.world10, facts.world01
		if type(a) ~= "table" or type(b) ~= "table" or type(c) ~= "table" then return nil end
		return a[1] + (b[1] - a[1]) * mx + (c[1] - a[1]) * my, a[2] + (b[2] - a[2]) * mx + (c[2] - a[2]) * my
	end
	_G.C_Map = Partial("C_Map", {
		GetBestMapForUnit = Read("C_Map.GetBestMapForUnit", function(unit)
			local facts = Facts()
			return facts and unit == "player" and facts.mapID or nil
		end),
		GetPlayerMapPosition = Read("C_Map.GetPlayerMapPosition", function(mapID, unit)
			local facts = Facts()
			if not (facts and facts.mapID == mapID and unit == "player" and facts.x) then return nil end
			return Vector(facts.x, facts.y)
		end, true),
		GetWorldPosFromMapPos = Read("C_Map.GetWorldPosFromMapPos", function(mapID, pos)
			local facts = Facts()
			if not (facts and facts.mapID == mapID and type(pos) == "table") then return nil end
			local x, y = World(facts, tonumber(pos.x) or 0, tonumber(pos.y) or 0)
			if not x then return nil end
			return facts.continentID, Vector(x, y)
		end, true),
		GetMapInfo = Read("C_Map.GetMapInfo", function(mapID)
			local facts = Facts()
			if not (facts and facts.mapID == mapID and type(facts.mapInfo) == "table") then return nil end
			return Copy(facts.mapInfo)
		end, true),
	})
	-- (The minimap's view radius and tracking menu, for bench.lua's
	-- C_Minimap: each entry a new table, as the game's; none recorded, none.)
	function bench.MapViewRadius()
		local facts = Facts()
		return facts and facts.viewRadius or nil
	end
	function bench.TrackingTypes()
		local facts = Facts()
		return facts and type(facts.tracking) == "table" and #facts.tracking or 0
	end
	function bench.TrackingInfo(i)
		local facts = Facts()
		local entry = facts and type(facts.tracking) == "table" and facts.tracking[i]
		return entry and Copy(entry) or nil
	end

	-- Auras --------------------------------------------------------------------
	-- (Each unit's as recorded at the start; one with none recorded, none.
	-- expiresIn: seconds left when the recording started, its end time put
	-- on the bench's clock.)
	local function List(unit)
		local auras = Scenario().auras
		local list = type(auras) == "table" and type(unit) == "string" and auras[unit]
		if not list then return {} end
		if unit ~= "player" then
			local u = bench.state.units[unit]
			if not (u and u.exists) then return {} end
		end
		return list
	end
	local function Match(aura, filter)
		filter = type(filter) == "string" and filter:upper() or "HELPFUL"
		local harmful = filter:find("HARMFUL", 1, true) ~= nil
		if harmful and not aura.isHarmful then return false end
		if not harmful and aura.isHarmful then return false end
		if filter:find("PLAYER", 1, true) and aura.sourceUnit ~= "player" then return false end
		return true
	end
	local function Data(aura)
		local out = Copy(aura)
		out.expiresIn = nil
		local left = tonumber(aura.expiresIn)
		out.expirationTime = left and left > 0 and (bench.start or bench.now) + left or 0
		return out
	end
	local function Nth(unit, index, filter)
		local n = 0
		for _, aura in ipairs(List(unit)) do
			if Match(aura, filter) then
				n = n + 1
				if n == index then return aura end
			end
		end
	end
	local function Find(unit, test)
		for _, aura in ipairs(List(unit)) do
			if test(aura) then return aura end
		end
	end
	-- (UnitAura's values from an aura: name, icon, count, dispel type,
	-- duration, end time, source, stealable, show personal, spell id...)
	local function Values(aura)
		if not aura then return nil end
		local d = Data(aura)
		return d.name, d.icon, d.applications or 0, d.dispelName, d.duration or 0, d.expirationTime, d.sourceUnit,
			d.isStealable or false, d.nameplateShowPersonal or false, d.spellId, d.canApplyAura or false,
			d.isBossAura or false, d.isFromPlayerOrPlayerPet or false, d.nameplateShowAll or false, d.timeMod or 1
	end
	local auras = {
		GetAuraDataByIndex = Read("C_UnitAuras.GetAuraDataByIndex", function(unit, index, filter)
			local aura = Nth(unit, index, filter)
			return aura and Data(aura) or nil
		end, true),
		GetBuffDataByIndex = Read("C_UnitAuras.GetBuffDataByIndex", function(unit, index, filter)
			local aura = Nth(unit, index, "HELPFUL" .. (filter and ("|" .. filter) or ""))
			return aura and Data(aura) or nil
		end, true),
		GetDebuffDataByIndex = Read("C_UnitAuras.GetDebuffDataByIndex", function(unit, index, filter)
			local aura = Nth(unit, index, "HARMFUL" .. (filter and ("|" .. filter) or ""))
			return aura and Data(aura) or nil
		end, true),
		GetAuraDataBySpellName = Read("C_UnitAuras.GetAuraDataBySpellName", function(unit, name, filter)
			local aura = Find(unit, function(a) return a.name == name and Match(a, filter) end)
			return aura and Data(aura) or nil
		end, true),
		GetPlayerAuraBySpellID = Read("C_UnitAuras.GetPlayerAuraBySpellID", function(id)
			local aura = Find("player", function(a) return a.spellId == id end)
			return aura and Data(aura) or nil
		end, true),
		GetAuraDataByAuraInstanceID = Read("C_UnitAuras.GetAuraDataByAuraInstanceID", function(unit, id)
			local aura = Find(unit, function(a) return a.auraInstanceID == id end)
			return aura and Data(aura) or nil
		end, true),
		-- (Slots: the aura's place in its unit's list.)
		GetAuraSlots = Read("C_UnitAuras.GetAuraSlots", function(unit, filter)
			local slots = {}
			for i, aura in ipairs(List(unit)) do
				if Match(aura, filter) then slots[#slots + 1] = i end
			end
			return nil, unpack(slots)
		end),
		GetAuraDataBySlot = Read("C_UnitAuras.GetAuraDataBySlot", function(unit, slot)
			local aura = List(unit)[slot]
			return aura and Data(aura) or nil
		end, true),
		GetUnitAuras = Read("C_UnitAuras.GetUnitAuras", function(unit, filter)
			local list = {}
			for _, aura in ipairs(List(unit)) do
				if Match(aura, filter) then list[#list + 1] = Data(aura) end
			end
			return list
		end, true),
		GetUnitAuraInstanceIDs = Read("C_UnitAuras.GetUnitAuraInstanceIDs", function(unit, filter)
			local list = {}
			for _, aura in ipairs(List(unit)) do
				if Match(aura, filter) then list[#list + 1] = aura.auraInstanceID end
			end
			return list
		end, true),
		IsAuraFilteredOutByInstanceID = Read("C_UnitAuras.IsAuraFilteredOutByInstanceID", function(unit, id, filter)
			local aura = Find(unit, function(a) return a.auraInstanceID == id end)
			return not (aura and Match(aura, filter))
		end),
	}
	-- (Any other: nothing, counted as asked. The stub answered a table, read
	-- as "found": the cozy campfire camera started, calibration 2026-12-01.)
	local function NoneFor(name, t)
		return setmetatable(t, { __index = function(_, key)
			if bench.counting then Add(count.asked, name .. "." .. tostring(key)) end
			return function() return nil end
		end })
	end
	_G.C_UnitAuras = NoneFor("C_UnitAuras", auras)
	_G.UnitAura = Read("UnitAura", function(unit, index, filter) return Values(Nth(unit, index, filter)) end)
	_G.UnitBuff = Read("UnitBuff", function(unit, index, filter)
		return Values(Nth(unit, index, "HELPFUL" .. (filter and ("|" .. filter) or "")))
	end)
	_G.UnitDebuff = Read("UnitDebuff", function(unit, index, filter)
		return Values(Nth(unit, index, "HARMFUL" .. (filter and ("|" .. filter) or "")))
	end)
	-- (The game's AuraUtil is Lua: its loops are the caller's work, each
	-- aura's data a new table, as C_UnitAuras gives it.)
	_G.AuraUtil = NoneFor("AuraUtil", {
		FindAuraByName = function(name, unit, filter)
			local aura = Find(unit, function(a) return a.name == name and Match(a, filter) end)
			return Values(aura)
		end,
		ForEachAura = function(unit, filter, maxCount, func, usePackedAura)
			local n = 0
			for _, aura in ipairs(List(unit)) do
				if Match(aura, filter) then
					n = n + 1
					if maxCount and n > maxCount then return end
					local stop
					if usePackedAura then stop = func(Data(aura)) else stop = func(Values(aura)) end
					if stop then return end
				end
			end
		end,
	})

	-- Spells and the Cooldown Manager -------------------------------------------
	-- The spells the Cooldown Manager's icons show, as recorded at the start
	-- (scenario.spells, SimCore.lua Core.Spells): their cooldown (its start
	-- put on the bench's clock), charges, power costs, usable, name, base
	-- cooldown; and each icon's Cooldown Manager info by its cooldown ID (the
	-- frame map's). A new table each call where the game makes one: the
	-- cooldown features ask several times a second (qdb57: ~19 KB a second
	-- standing still, none on the bench before 2026-12-02). Another spell:
	-- nothing, as the game says for one it doesn't know.
	local function Spell(id)
		local spells = Scenario().spells
		return type(spells) == "table" and type(id) == "number" and spells[id] or nil
	end
	local spellAPI = {
		GetSpellCooldown = Read("C_Spell.GetSpellCooldown", function(id)
			local s = Spell(id)
			if not (s and type(s.cooldown) == "table") then return nil end
			local cd = Copy(s.cooldown)
			cd.startIn = nil
			local startIn = tonumber(s.cooldown.startIn)
			cd.startTime = startIn and (bench.start or bench.now) + startIn or cd.startTime or 0
			return cd
		end, true),
		GetSpellCharges = Read("C_Spell.GetSpellCharges", function(id)
			local s = Spell(id)
			return s and type(s.charges) == "table" and Copy(s.charges) or nil
		end, true),
		GetSpellPowerCost = Read("C_Spell.GetSpellPowerCost", function(id)
			local s = Spell(id)
			if not (s and type(s.costs) == "table") then return nil end
			local list = {}
			for k, cost in ipairs(s.costs) do list[k] = Copy(cost) end
			return list
		end, true),
		IsSpellUsable = Read("C_Spell.IsSpellUsable", function(id)
			local s = Spell(id)
			if not s then return false, false end
			return Value(s.usable) == true, Value(s.noPower) == true
		end),
		GetSpellName = Read("C_Spell.GetSpellName", function(id)
			local s = Spell(id)
			return s and s.name or nil
		end),
		-- (Your spellbook's and bars' spells, recorded since 2026-12-02: their
		-- ranges, and whether each is harmful or helpful.)
		GetSpellInfo = Read("C_Spell.GetSpellInfo", function(id)
			local s = Spell(id)
			if not s then return nil end
			return { spellID = id, name = s.name, minRange = s.minRange or 0, maxRange = s.maxRange or 0,
				castTime = 0, iconID = 0, originalIconID = 0 }
		end, true),
		IsSpellHarmful = Read("C_Spell.IsSpellHarmful", function(id)
			local s = Spell(id)
			return s ~= nil and s.harmful == true
		end),
		IsSpellHelpful = Read("C_Spell.IsSpellHelpful", function(id)
			local s = Spell(id)
			return s ~= nil and s.helpful == true
		end),
		-- (A unit's answer as recorded with its other facts: "inRange",
		-- "id:1|id:0|id:?". Can't say (nil) for a spell or unit not recorded.)
		IsSpellInRange = Read("C_Spell.IsSpellInRange", function(id, unit)
			local u = type(unit) == "string" and bench.state.units[unit]
			local text = u and u.inRange
			if type(text) ~= "string" then return nil end
			if u._inRangeText ~= text then
				local map = {}
				for spell, answer in text:gmatch("(%d+):([01?])") do
					if answer ~= "?" then map[tonumber(spell)] = answer == "1" end
				end
				u._inRangeText, u._inRangeMap = text, map
			end
			return u._inRangeMap[id]
		end),
	}
	-- The game's range checks switched on and off per spell (a client that
	-- has it: Forever; RangeHint's event mode, RangeHint.lua eventMode, reads
	-- it with rawget). The answers come as the recorded
	-- SPELL_RANGE_CHECK_UPDATE events; the bench keeps which spells are on.
	-- (Missing before 2026-12-03, RangeHint polled every frame on the bench:
	-- RangeHint.lua:1113 73/s on q77f9, 0 in the game.)
	if Has("C_Spell.EnableSpellRangeCheck") then
		spellAPI.EnableSpellRangeCheck = Read("C_Spell.EnableSpellRangeCheck", function(spell, enable)
			bench.rangeChecks = bench.rangeChecks or {}
			bench.rangeChecks[spell] = enable and true or nil
		end)
	end
	-- A unit's interact distances, recorded out of fights (nil in one, as
	-- Cinematic never asks then: the game blocks it on plate tokens).
	_G.CheckInteractDistance = Read("CheckInteractDistance", function(unit, index)
		local u = type(unit) == "string" and bench.state.units[unit]
		local near = u and u["interact" .. tostring(index)]
		if type(near) == "boolean" then return near end
		return nil
	end)
	-- Your action bars' spells by slot ("spell", its ID), from each spell's
	-- recorded slots; an empty slot nothing.
	local function Slots()
		local spells = Scenario().spells
		if bench._slotsFor == spells then return bench._slots end
		local slots = {}
		for id, s in pairs(type(spells) == "table" and spells or {}) do
			for slot in tostring(s.slots or ""):gmatch("%d+") do slots[tonumber(slot)] = id end
		end
		bench._slotsFor, bench._slots = spells, slots
		return slots
	end
	_G.GetActionInfo = Read("GetActionInfo", function(slot)
		local id = Slots()[slot]
		if id then return "spell", id, "spell" end
	end)
	-- Your spellbook's active spells, as one line of them in their order.
	local function Book()
		local spells = Scenario().spells
		if bench._bookFor == spells then return bench._book end
		local list = {}
		for id, s in pairs(type(spells) == "table" and spells or {}) do
			if tonumber(s.book) then list[#list + 1] = { at = tonumber(s.book), id = id } end
		end
		table.sort(list, function(a, b) return a.at < b.at end)
		bench._bookFor, bench._book = spells, list
		return list
	end
	if Has("C_SpellBook.GetNumSpellBookSkillLines") then
		_G.C_SpellBook = Partial("C_SpellBook", {
			GetNumSpellBookSkillLines = Read("C_SpellBook.GetNumSpellBookSkillLines", function()
				return #Book() > 0 and 1 or 0
			end),
			GetSpellBookSkillLineInfo = Read("C_SpellBook.GetSpellBookSkillLineInfo", function(line)
				if line ~= 1 or #Book() == 0 then return nil end
				return { name = "General", itemIndexOffset = 0, numSpellBookItems = #Book(), iconID = 0 }
			end, true),
			GetSpellBookItemInfo = Read("C_SpellBook.GetSpellBookItemInfo", function(i)
				local entry = Book()[i]
				if not entry then return nil end
				return { spellID = entry.id, actionID = entry.id, isPassive = false, isOffSpec = false,
					itemType = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell or 1 }
			end, true),
		})
	end
	_G.C_Spell = Partial("C_Spell", spellAPI)
	if Has("GetSpellBaseCooldown") then
		_G.GetSpellBaseCooldown = Read("GetSpellBaseCooldown", function(id)
			local s = Spell(id)
			if not (s and s.baseCooldown) then return nil end
			return s.baseCooldown, 0
		end)
	end
	-- (Each icon's info by cooldown ID, from the frame map: looked up once.)
	local infoByID
	_G.C_CooldownViewer = Partial("C_CooldownViewer", {
		GetCooldownViewerCooldownInfo = Read("C_CooldownViewer.GetCooldownViewerCooldownInfo", function(id)
			if not infoByID then
				infoByID = {}
				for _, info in pairs(bench.opts.frameMap or {}) do
					local cooldownID = tonumber(info.cooldownID)
					if cooldownID and type(info.cooldownInfo) == "table" then infoByID[cooldownID] = info.cooldownInfo end
				end
			end
			local info = type(id) == "number" and infoByID[id]
			return info and Copy(info) or nil
		end, true),
	})

	-- A unit's cursor (SetUnitCursorTexture): the atlas or file the recording
	-- read for it (cursorAtlas, cursorFile) put on the texture; none, no
	-- cursor. (The quest giver look, Visions/QuestGlow.lua, reads it from
	-- every NPC plate.)
	if Has("SetUnitCursorTexture") then
		_G.SetUnitCursorTexture = Read("SetUnitCursorTexture", function(texture, unit)
			local u = type(unit) == "string" and (unit == "player" and bench.state.player or bench.state.units[unit])
			if type(texture) ~= "table" then return false end
			local atlas, file = u and Value(u.cursorAtlas), u and Value(u.cursorFile)
			if atlas == "nil" then atlas = nil end
			if file == "nil" then file = nil end
			-- (Put there as the game's C code does: not Cinematic's call.)
			rawset(texture, "_atlas", atlas)
			rawset(texture, "_texture", atlas == nil and file or nil)
			return atlas ~= nil or file ~= nil
		end)
	end
end
-- luacheck: pop
