-- Cinematic: a kind of nameplate's own values (Nameplates > Style, a part's type picker: Enemies,
-- Neutral, Friendly NPCs, Players), over All plates'. CinematicDB.plateTypes = { hostile = { [setting's
-- key] = value }, neutral, friendly, player }: the same keys and values All plates' settings have
-- (plateStyleWidth, plateCastHeight, styleOver_platePartBuffs = "hide"...; the Default row's Look by its
-- own names: LookTextSize...). A key not there: All plates'. The layouts keep their own table
-- (plateLayoutData, PlateLayout.lua), with the same four kinds.
-- Cost: while no kind has any, one kept yes/no (ns.PlateTypesOn) is all that's asked. With some, a
-- plate's kind is worked out once as its unit comes (or changes side) and kept.
-- (Before PlateParts.lua in the .toc files: it, PlateRowLook, PlateLayout and PlateCastStyle ask here.)
local _, ns = ...

ns.PLATE_TYPES = { "hostile", "neutral", "friendly", "player" }

local function Data()
	local data = ns.db and ns.db.plateTypes
	return type(data) == "table" and data or nil
end

-- Whether any kind has a value of its own, with Nameplate Style on.
-- (No Core.lua's gate: some offline tests load a plate file alone.)
local function Compute()
	local data = Data()
	if not data or not (ns.StyleOn and ns.StyleOn("handlePlateStyle")) then return false end
	for _, kind in ipairs(ns.PLATE_TYPES) do
		if type(data[kind]) == "table" and next(data[kind]) ~= nil then return true end
	end
	return false
end
local On, Again
if ns.SettingsGate then
	On, Again = ns.SettingsGate(Compute)
else
	On, Again = Compute, function() end
end
ns.PlateTypesOn = On

-- A preview's kind (PlateCopy.lua's samples, plate.kind).
local SAMPLE = { hostile = "hostile", neutral = "neutral", friendly = "friendly", player = "player",
	["enemy player"] = "player", ["friendly player"] = "player" }
-- A plate's kind, kept till its unit goes (nil: no kind has values, or the game won't say yet).
local kinds = setmetatable({}, { __mode = "k" })
function ns.PlateTypeOf(plate)
	if not plate or not On() then return nil end
	if plate.gamePlate or plate.gameCopy then return SAMPLE[plate.kind] or "hostile" end
	local kind = kinds[plate]
	if kind == nil then
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		if type(unit) ~= "string" or (issecretvalue and issecretvalue(unit)) then return nil end
		kind = ns.PlateLayoutKindOf and ns.PlateLayoutKindOf(unit) or nil
		kinds[plate] = kind
	end
	return kind
end
function ns.PlateTypeForget(plate) if plate then kinds[plate] = nil end end

-- A kind's own value (nil: All plates').
function ns.PlateTypeOwn(kind, key)
	local data = kind and Data()
	local mine = data and data[kind]
	if type(mine) ~= "table" then return nil end
	return mine[key]
end
-- A plate's, by its kind.
function ns.PlateTypeValue(plate, key)
	if not On() then return nil end
	return ns.PlateTypeOwn(ns.PlateTypeOf(plate), key)
end
-- Whether any kind has a value of its own for a key.
function ns.PlateTypeAny(key)
	if not On() then return false end
	local data = Data()
	if not data then return false end -- (Reset page: the values gone, the yes/no not asked again yet)
	for _, kind in ipairs(ns.PLATE_TYPES) do
		if type(data[kind]) == "table" and data[kind][key] ~= nil then return true end
	end
	return false
end
-- Set (nil: All plates' again); no empty tables left behind.
function ns.PlateTypeSet(kind, key, value)
	local db = ns.db
	if not (db and kind) then return end
	local data = Data()
	if not data then
		if value == nil then return end
		data = {}
		db.plateTypes = data
	end
	local mine = data[kind]
	if type(mine) ~= "table" then
		if value == nil then return end
		mine = {}
		data[kind] = mine
	end
	mine[key] = value
	if next(mine) == nil then data[kind] = nil end
	if next(data) == nil then db.plateTypes = nil end
	Again()
end

-- After a kind's values changed: every plate drawn again by them.
function ns.PlateTypesChanged()
	Again()
	wipe(kinds)
	if ns.PlateLooksChanged then ns.PlateLooksChanged() end
	if ns.RefreshTargetArrows then ns.RefreshTargetArrows() end
	if ns.ApplyAllPlates then ns.ApplyAllPlates() end
	if ns.RefreshPlateCastStyle then ns.RefreshPlateCastStyle() end
	if ns.RefreshPlateAuraLooks then ns.RefreshPlateAuraLooks() end
end

-- (A unit changing side (a duel, a charmed mob): its kind again.)
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("UNIT_FACTION")
watcher:SetScript("OnEvent", function(_, _, unit)
	if next(kinds) == nil then return end
	if type(unit) ~= "string" or (issecretvalue and issecretvalue(unit)) or not unit:find("^nameplate") then return end
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
	if not plate or kinds[plate] == nil then return end
	kinds[plate] = nil
	if ns.ApplyPlateNow then ns.ApplyPlateNow(plate) end
	if ns.RefreshPlateLook then ns.RefreshPlateLook(plate) end
end)
