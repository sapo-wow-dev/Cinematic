-- The rules' value words (2026-11-25, Tools/cql-words-plan.md phase 4):
-- axis:value, one word for an axis with many values instead of a word each.
-- "zone:1453" (Stormwind City), "aura:465,19740" (either buff on you),
-- "subzone:"Lion's Pride Inn"" (quoted with spaces), "window:merchant".
-- Values are ids where the game has them, so a rule reads the same in every
-- language; the editor shows the name next to each (ns.ColoredRule). A value
-- this client doesn't know just reads false. Frames.lua's ns.CompileRule
-- reads the words; ns.AxisWords fills facts.axes each full working out, only
-- for the axes a rule names (and only the values named, where the lookup
-- costs: aura, mount).
local _, ns = ...
local CreateFrame = ns.TimedFile("RuleAxes.lua")
local L = ns.L

-- Each axis: read(set, wanted, prev) puts the values true now into set
-- (wanted: value -> true, the ones rules name; prev: last time's set),
-- Name(value) for the editor (nil: none known), Pick() a menu of
-- { word, label } (where you are, what you have), label.
local axes = {}
ns.RULE_AXES = axes
ns.axisWanted = {} -- (axis -> value -> true: named by a compiled rule)

local function Plain(value)
	return value ~= nil and not (issecretvalue and issecretvalue(value))
end
local function Call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c, d, e, f, g, h = pcall(fn, ...)
	if not ok then return nil end
	return a, b, c, d, e, f, g, h
end
local function SpellName(id)
	id = tonumber(id)
	if not id then return nil end
	local name = C_Spell and C_Spell.GetSpellName and Call(C_Spell.GetSpellName, id)
	if not Plain(name) and GetSpellInfo then name = (Call(GetSpellInfo, id)) end
	return Plain(name) and name or nil
end

-- zone: a uiMapID, true on that map or one inside it (a zone holds its towns).
local mapChain, mapChainFor = {}, nil
local function MapChain()
	local id = C_Map and C_Map.GetBestMapForUnit and Call(C_Map.GetBestMapForUnit, "player")
	if not Plain(id) then return {} end
	if id ~= mapChainFor then
		mapChain, mapChainFor = {}, id
		local seen = 0
		while id and id > 0 and seen < 12 do
			mapChain[#mapChain + 1] = id
			local info = Call(C_Map.GetMapInfo, id)
			id = info and Plain(info.parentMapID) and info.parentMapID or nil
			seen = seen + 1
		end
	end
	return mapChain
end
local function MapName(id)
	local info = C_Map and C_Map.GetMapInfo and Call(C_Map.GetMapInfo, tonumber(id))
	return info and Plain(info.name) and info.name or nil
end
axes.zone = {
	label = "Zone",
	read = function(set) for _, id in ipairs(MapChain()) do set[tostring(id)] = true end end,
	Name = MapName,
	Pick = function()
		local list = {}
		for _, id in ipairs(MapChain()) do list[#list + 1] = { "zone:" .. id, MapName(id) or tostring(id) } end
		return list
	end,
}

-- subzone: the text the game shows, in the language it was written in.
local function Subzone()
	local text = GetSubZoneText and Call(GetSubZoneText)
	return Plain(text) and text ~= "" and text or nil
end
axes.subzone = {
	label = "Subzone",
	events = { "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" },
	read = function(set) local text = Subzone() if text then set[text:lower()] = true end end,
	Pick = function()
		local text = Subzone()
		return text and { { ('subzone:"%s"'):format(text), text } } or {}
	end,
}

-- instance: the instance's id (dungeon, raid, battleground, delve...).
local function InstanceHere()
	local name, kind, _, _, _, _, _, id = Call(GetInstanceInfo)
	if Plain(kind) and kind ~= "none" and Plain(id) and type(id) == "number" then return id, Plain(name) and name or nil end
end
local instanceNames = {}
axes.instance = {
	label = "Instance",
	events = { "ZONE_CHANGED_NEW_AREA" },
	read = function(set) local id = InstanceHere() if id then set[tostring(id)] = true end end,
	Name = function(value)
		return instanceNames[value] or (GetRealZoneText and Plain(Call(GetRealZoneText, tonumber(value)))
			and Call(GetRealZoneText, tonumber(value))) or nil
	end,
	Pick = function()
		local id, name = InstanceHere()
		if not id then return {} end
		instanceNames[tostring(id)] = name
		return { { "instance:" .. id, name or tostring(id) } }
	end,
}

-- window: an NPC's or a service window open, by the game's interaction kind
-- (PLAYER_INTERACTION_MANAGER_FRAME_SHOW / _HIDE), lower case: merchant...
local windowNames, windowsOpen = {}, {}
-- (Made at the first event: the game's numbers, kind -> lower-case name.)
local function WindowName(kind)
	if not next(windowNames) and type(Enum) == "table" and type(Enum.PlayerInteractionType) == "table" then
		for name, value in pairs(Enum.PlayerInteractionType) do windowNames[value] = name:lower() end
	end
	return windowNames[kind]
end
do
	local watch = CreateFrame("Frame")
	pcall(watch.RegisterEvent, watch, "PLAYER_INTERACTION_MANAGER_FRAME_SHOW")
	pcall(watch.RegisterEvent, watch, "PLAYER_INTERACTION_MANAGER_FRAME_HIDE")
	watch:SetScript("OnEvent", function(_, event, kind)
		local name = WindowName(kind)
		if name then windowsOpen[name] = event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" or nil end
	end)
end
local WINDOW_PICKS = { { "merchant", "Vendor" }, { "gossip", "Gossip" }, { "questgiver", "Quest giver" },
	{ "banker", "Bank" }, { "trainer", "Trainer" }, { "taxinode", "Flight master" },
	{ "mailinfo", "Mailbox" }, { "auctioneer", "Auction house" }, { "tradepartner", "Trade" },
	{ "guildbanker", "Guild bank" }, { "transmogrifier", "Transmog" }, { "barbershop", "Barber" } }
axes.window = {
	label = "Window",
	events = { "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" },
	read = function(set) for name in pairs(windowsOpen) do set[name] = true end end,
	Name = function(value)
		for _, pick in ipairs(WINDOW_PICKS) do if pick[1] == value then return L[pick[2]] end end
	end,
	Pick = function()
		local list = {}
		for _, pick in ipairs(WINDOW_PICKS) do
			list[#list + 1] = { "window:" .. pick[1], L[pick[2]] .. (windowsOpen[pick[1]] and (" (" .. L["open now"] .. ")") or "") }
		end
		return list
	end,
}

-- aura: a buff or debuff on you, by spell id; only the ids rules name are
-- looked up. In a fight where the game won't say (Forever: memory
-- forever-fight-aura-apis), each keeps what it was before the fight.
axes.aura = {
	label = "Aura",
	-- (A fight's edges too: in one the game may not say, held; asked again as it ends.)
	unitEvents = { "UNIT_AURA" }, events = { "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" },
	read = function(set, wanted, prev)
		local get = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
		local fight = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
		for value in pairs(wanted or {}) do
			local id = tonumber(value)
			local ok, aura = false, nil
			if id and get then ok, aura = pcall(get, id) end
			if ok and Plain(aura) and aura ~= nil then
				set[value] = true
			elseif fight and (not ok or aura == nil) and prev and prev[value] then
				set[value] = true -- (held: the game may just not be saying)
			end
		end
	end,
	Name = SpellName,
	Pick = function()
		local list = {}
		local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
		for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
			for i = 1, 40 do
				local aura = get and Call(get, "player", i, filter)
				if not aura then break end
				local id, name = aura.spellId, aura.name
				if Plain(id) and Plain(name) then list[#list + 1] = { "aura:" .. id, name } end
			end
		end
		return list
	end,
}

-- form: your shapeshift form or stance, by its spell id.
local function Forms()
	local list = {}
	for i = 1, (GetNumShapeshiftForms and Call(GetNumShapeshiftForms) or 0) do
		local _, active, _, spellID = Call(GetShapeshiftFormInfo, i)
		if Plain(spellID) then list[#list + 1] = { id = spellID, active = Plain(active) and active } end
	end
	return list
end
axes.form = {
	label = "Form",
	events = { "UPDATE_SHAPESHIFT_FORM", "UPDATE_SHAPESHIFT_FORMS" },
	read = function(set) for _, form in ipairs(Forms()) do if form.active then set[tostring(form.id)] = true end end end,
	Name = SpellName,
	Pick = function()
		local list = {}
		for _, form in ipairs(Forms()) do list[#list + 1] = { "form:" .. form.id, SpellName(form.id) or tostring(form.id) } end
		return list
	end,
}

-- mount: the mount you're on, by its mount id; only the ids rules name.
local function MountInfo(id)
	local name, _, _, active = Call(C_MountJournal and C_MountJournal.GetMountInfoByID, tonumber(id))
	return Plain(name) and name or nil, Plain(active) and active or false
end
axes.mount = {
	label = "Mount",
	events = { "PLAYER_MOUNT_DISPLAY_CHANGED" },
	read = function(set, wanted)
		if not ns.Flag(IsMounted()) then return end
		for value in pairs(wanted or {}) do
			local _, active = MountInfo(value)
			if active then set[value] = true end
		end
	end,
	Name = function(value) return (MountInfo(value)) end,
	Pick = function()
		local ids = C_MountJournal and C_MountJournal.GetMountIDs and Call(C_MountJournal.GetMountIDs) or {}
		for _, id in ipairs(ids) do
			local name, active = MountInfo(id)
			if active then return { { "mount:" .. id, name or tostring(id) } } end
		end
		return {}
	end,
}

-- class, race (their file names, lower case) and spec (its id).
local CLASS_NAMES = _G.LOCALIZED_CLASS_NAMES_MALE or {}
axes.class = {
	label = "Class",
	events = {}, -- (never changes in a session: a loading screen only)
	read = function(set) local _, file = UnitClass("player") if file then set[file:lower()] = true end end,
	Name = function(value) return CLASS_NAMES[value:upper()] end,
	Pick = function()
		local list = {}
		for id = 1, (GetNumClasses and GetNumClasses() or 0) do
			local name, file = GetClassInfo(id)
			if name and file then list[#list + 1] = { "class:" .. file:lower(), name } end
		end
		return list
	end,
}
axes.race = {
	label = "Race",
	events = {},
	read = function(set) local _, file = UnitRace("player") if file then set[file:lower()] = true end end,
	Pick = function()
		local name, file = UnitRace("player")
		return file and { { "race:" .. file:lower(), name or file } } or {}
	end,
}
local function SpecHere()
	local index = (C_SpecializationInfo and C_SpecializationInfo.GetSpecialization or GetSpecialization)
	index = index and Call(index)
	local info = C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo or GetSpecializationInfo
	if Plain(index) and index and info then
		local id = Call(info, index)
		if Plain(id) and type(id) == "number" then return id end
	end
end
axes.spec = {
	label = "Spec",
	events = { "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_TALENT_UPDATE" },
	read = function(set) local id = SpecHere() if id then set[tostring(id)] = true end end,
	Name = function(value)
		local _, name = Call(GetSpecializationInfoByID, tonumber(value))
		return Plain(name) and name or nil
	end,
	Pick = function()
		local list = {}
		local count = (C_SpecializationInfo and C_SpecializationInfo.GetNumSpecializationsForClassID
			and Call(C_SpecializationInfo.GetNumSpecializationsForClassID, select(3, UnitClass("player"))))
			or (GetNumSpecializations and Call(GetNumSpecializations)) or 0
		local info = C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo or GetSpecializationInfo
		for i = 1, count do
			local id, name = Call(info, i)
			if Plain(id) and Plain(name) then list[#list + 1] = { "spec:" .. id, name } end
		end
		return list
	end,
}

-- camera: a Cinematic camera running, by its key (flight, idle, chatcam, script).
axes.camera = {
	label = "Camera",
	read = function(set)
		if ns.activeCam then set[tostring(ns.activeCam):lower()] = true end
		local scripted = ns.PlayingCameraKey and ns.PlayingCameraKey()
		if scripted then set[tostring(scripted):lower()] = true end
		if ns.PlayingCameraScript and ns.PlayingCameraScript() ~= nil then set.script = true end
		-- (Mouse Look on, Camera/MouseLook.lua: the picker offers camera:mouselook, 2026-12-17 the user's
		-- Vignette row on it never showed, as nothing here said it.)
		if ns.MouseLookOn and ns.MouseLookOn() then set.mouselook = true end
	end,
	Pick = function()
		local list = {}
		for _, cam in ipairs(ns.RULE_CAMERAS or {}) do
			local key = cam[2] or cam[1]:gsub("^cam_", "")
			list[#list + 1] = { "camera:" .. key, key }
		end
		return list
	end,
}

-- targetid: your target's NPC id (from its GUID; secret in instances: false there).
local function TargetNpcId()
	local guid = UnitGUID("target")
	if not Plain(guid) or type(guid) ~= "string" then return nil end
	local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
	if kind == "Creature" or kind == "Vehicle" then return id end
end
axes.targetid = {
	label = "Target NPC",
	events = { "PLAYER_TARGET_CHANGED" },
	read = function(set) local id = TargetNpcId() if id then set[id] = true end end,
	Name = function(value)
		if TargetNpcId() == value then local name = UnitName("target") return Plain(name) and name or nil end
	end,
	Pick = function()
		local id = TargetNpcId()
		local name = UnitName("target")
		return id and { { "targetid:" .. id, (Plain(name) and name or id) } } or {}
	end,
}

-- Each full working out of ns.RuleFacts: the axes a rule names (want:
-- its Want, by "axis:<name>"), others empty. facts.axisSig changes with
-- any of them, so the rows' kept answers are worked out again.
-- (Two sets an axis, swapped each working out: the one filled now and last
-- time's, which the aura axis reads (its fight hold). A new set an axis and
-- an "axis:<name>" string each working out was ~1.2 KB of garbage, 2026-12-04;
-- the words made once, AXIS_WORD. ns.perfOld.axisSets: fresh sets.)
local sets, spare, sigParts = {}, {}, {}
local AXIS_WORD = setmetatable({}, { __index = function(t, name)
	local word = "axis:" .. name
	t[name] = word
	return word
end })
-- (An axis with events (2026-12-06, the CQL audit: card
-- Tools/audits/2026-12-06-cql-event-axes.md): read again only after one of
-- them or a loading screen, for SETTLE seconds after (an answer the game sets
-- a moment after its event), when a rule names a value it hadn't, or when no
-- rule named it last time. Polled each full working out before, up to 10 a
-- second. Without events (zone: the map can change floors with none known;
-- camera: ours, no event): each working out, as before. stale[name]: read
-- it next time; settleTill[name]. ns.perfOld.eventWords: every axis polled.)
local SETTLE = 0.5
local stale, settleTill, axisOf = {}, {}, {}
do
	local watch = CreateFrame("Frame")
	local function Listen(event, unit, name)
		if not axisOf[event] then
			axisOf[event] = {}
			if unit then
				pcall(watch.RegisterUnitEvent, watch, event, unit)
			else
				pcall(watch.RegisterEvent, watch, event)
			end
		end
		axisOf[event][#axisOf[event] + 1] = name
	end
	for name, axis in pairs(axes) do
		stale[name], settleTill[name] = true, -math.huge
		if axis.events then
			Listen("PLAYER_ENTERING_WORLD", nil, name)
			for _, event in ipairs(axis.events) do Listen(event, nil, name) end
			for _, event in ipairs(axis.unitEvents or {}) do Listen(event, "player", name) end
		end
	end
	watch:SetScript("OnEvent", function(_, event)
		local till = GetTime() + SETTLE
		-- (Read at the next full working out, after the facts' hold, as when
		-- polled: UNIT_AURA comes many times a second in a fight.)
		for _, name in ipairs(axisOf[event]) do stale[name], settleTill[name] = true, till end
	end)
end
-- Whether two sets hold the same values.
local function SameSet(a, b)
	if a == nil or b == nil then return a == b end
	for value in pairs(a) do if not b[value] then return false end end
	for value in pairs(b) do if not a[value] then return false end end
	return true
end
-- (The signature made again only when a set changed: a string a value and
-- table.concat each working out while any value was true, 2026-12-06.)
local function MakeSig()
	wipe(sigParts)
	for name, set in pairs(sets) do
		for value in pairs(set) do sigParts[#sigParts + 1] = name .. ":" .. value end
	end
	table.sort(sigParts)
	return table.concat(sigParts, " ")
end
function ns.AxisWords(facts, want)
	facts.axes = facts.axes or {}
	local fresh = ns.perfOld and ns.perfOld.axisSets
	local pollAll = ns.perfOld and ns.perfOld.eventWords
	local now, changed = GetTime(), facts.axisSig == nil
	for name, axis in pairs(axes) do
		local prev = sets[name]
		local wanted = want(AXIS_WORD[name])
		if not wanted or not axis.events or stale[name] or now <= settleTill[name] or pollAll or prev == nil then
			local set = not fresh and spare[name]
			if set then wipe(set) else set = {} end
			if wanted then axis.read(set, ns.axisWanted[name], prev) end
			-- (Not named: read again once a rule names it.)
			stale[name] = not wanted
			if fresh or not SameSet(set, prev) then
				spare[name] = prev
				sets[name] = set
				changed = true
			else
				spare[name] = set
			end
		end
		facts.axes[name] = sets[name]
	end
	if changed then facts.axisSig = MakeSig() end
end

-- The words of a rule's axis token (Frames.lua's Tokens): its values marked
-- wanted. Gives a test of the facts, or nil and why not.
function ns.AxisTest(axisName, values)
	local axis = axes[axisName]
	if not axis then return nil, ("\"%s\" isn't a word it knows"):format(axisName .. ":") end
	if #values == 0 then return nil, ("%s: needs a value after it"):format(axisName) end
	ns.axisWanted[axisName] = ns.axisWanted[axisName] or {}
	for _, value in ipairs(values) do
		-- (A value no rule named before: its axis read again, the aura and
		-- mount axes look up only the values named.)
		if not ns.axisWanted[axisName][value] then stale[axisName] = true end
		ns.axisWanted[axisName][value] = true
	end
	return function(f)
		local set = f.axes and f.axes[axisName]
		if not set then return false end
		for _, value in ipairs(values) do
			if set[value] then return true end
		end
		return false
	end
end

-- A value's name for showing (nil: none known).
function ns.AxisValueName(axisName, value)
	local axis = axes[axisName]
	if not (axis and axis.Name) then return nil end
	local ok, name = pcall(axis.Name, value)
	return ok and name or nil
end
