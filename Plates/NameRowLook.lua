-- Name Style's rows: All names (the page's own plateName<setting> keys),
-- then a row per kind of unit whose names plates draw (ns.NAME_GROUPS'
-- plate rows), each with settings of its own (nameLook<row><setting>).
-- A setting goes row -> All names -> the name theme (NameThemes.lua) -> the
-- game's: a row's or All names' "inherit" hands it on. Colors (<setting>R, G, B) come from the same
-- place as the setting that picks them (Outline color's Custom, say).
-- PlateParts draws names by it (ns.NameLookValue), PlateGuild the line
-- under them; the Name Style page edits it (Options.lua).

local _, ns = ...
local CreateFrame = ns.TimedFile("Plates/NameRowLook.lua")
-- (Loaded with Style left out too, Modules.lua: plates draw names by it; with
-- Style out its switches read off and a name is the game's.)
local L = ns.L

-- The rows, in the page's order: key (NAME_GROUPS' key; "all": All names),
-- label, and the row each goes by where it sets nothing (parent; none:
-- Default). In order of what they go by (2026-11-16), each under the row it
-- inherits from; depth: how far down (Default 0). Which row a unit takes is
-- decided elsewhere (its group), not by this order.
ns.NAME_ROWS = {
	{ key = "all", label = L["Default"] }, -- (All names until 2026-11-16: the Default row, as the other Style pages')
	{ key = "Target", label = L["Your target"] },
	{ key = "Friends", label = L["Friendly players"] },
	{ key = "GroupMembers", label = L["Group members"], parent = "Friends" },
	{ key = "GroupMinions", label = L["Group members' minions"], parent = "GroupMembers" },
	{ key = "FriendlyMinions", label = L["Friendly players' minions"], parent = "Friends" },
	{ key = "Enemies", label = L["Enemy players"] },
	{ key = "EnemyMinions", label = L["Enemy players' minions"], parent = "Enemies" },
	{ key = "HostileNPCs", label = L["Hostile NPCs"] },
	{ key = "NeutralNPCs", label = L["Neutral NPCs"] },
	{ key = "FriendlyNPCs", label = L["Friendly NPCs"] },
	{ key = "ServiceNPCs", label = L["Service NPCs"], parent = "FriendlyNPCs" },
	-- (Each kind of service NPC by its title, under Service NPCs, 2026-11-16:
	-- PlateGuild's SERVICE_KINDS, "Service" .. its key.)
	{ key = "ServiceVendor", label = L["Vendors"], parent = "ServiceNPCs", service = "Vendor" },
	{ key = "ServiceRepair", label = L["Repair"], parent = "ServiceNPCs", service = "Repair" },
	{ key = "ServiceTrainer", label = L["Trainers"], parent = "ServiceNPCs", service = "Trainer" },
	{ key = "ServiceProfession", label = L["Professions"], parent = "ServiceNPCs", service = "Profession" },
	{ key = "ServiceFlight", label = L["Flight masters"], parent = "ServiceNPCs", service = "Flight" },
	{ key = "ServiceInn", label = L["Innkeepers"], parent = "ServiceNPCs", service = "Inn" },
	{ key = "ServiceBank", label = L["Bankers and auctioneers"], parent = "ServiceNPCs", service = "Bank" },
	{ key = "ServiceStable", label = L["Stable masters"], parent = "ServiceNPCs", service = "Stable" },
	{ key = "ServiceOther", label = L["Other titles"], parent = "ServiceNPCs", service = "Other" },
	{ key = "ServiceQuest", label = L["Quest givers"], parent = "ServiceNPCs", service = "Quest" },
}
-- Recent allies (WoW Forever's Recent Allies list, 2026-12-03): the game's
-- names over heads show them in a light blue; ours, up instead in CineMode,
-- do too by this row. Not on retail (no row: hidden, not greyed: Core.lua's
-- ns.RECENT_ALLIES_ON).
if ns.RECENT_ALLIES_ON then
	for i, row in ipairs(ns.NAME_ROWS) do
		if row.key == "GroupMinions" then
			table.insert(ns.NAME_ROWS, i + 1, { key = "RecentAllies", label = L["Recent allies"], parent = "Friends" })
			break
		end
	end
end
local ROW_PARENT, ROW_LABEL = {}, {}
for _, row in ipairs(ns.NAME_ROWS) do ROW_PARENT[row.key] = row.parent end
for _, row in ipairs(ns.NAME_ROWS) do
	local depth, at = 0, row.key
	while at ~= "all" do
		depth = depth + 1
		at = ROW_PARENT[at] or "all"
	end
	row.depth = depth
end
ns.NAME_ROW_PARENT = ROW_PARENT
-- A row's label by key (as shown).
function ns.NameRowLabel(key)
	if not next(ROW_LABEL) then
		for _, row in ipairs(ns.NAME_ROWS) do ROW_LABEL[row.key] = row.label end
	end
	return ROW_LABEL[key]
end
ns.OnLanguage(function()
	ns.TranslateFields(ns.NAME_ROWS, "label")
	ROW_LABEL = {}
end)

-- The settings a row can hand on, and what the game's look gives each (the
-- last step). Font "usual": General's font while the Style hub is on (as
-- these names have always had), else the plate's own.
-- (MinPx: 14 since 2026-12-25, 8 before: far names, two thirds of near, were too small to read, the user. Not
-- picked, it holds only what distance takes off: a name smaller than it up close keeps its size, ns.NameMinPx.)
local GAME = {
	Font = "usual", Size = 1, Alpha = 1, MinPx = 14, MaxPx = 24, Outline = 0, OutlineColor = "black", Shadow = false, ShadowAlpha = 1,
	Colour = true, Friends = "blue", Enemies = "react", Hostile = "game", Neutral = "game", Friendly = "game",
	Glow = "none", Back = "none", BackAlpha = 0.6, Line2Size = 1, Line2Color = "name",
	-- (2026-11-16: the glow's opacity and size; the band's border, its thickness.)
	GlowAlpha = 0.7, GlowSize = 1, BackBorder = "none", BackBorderSize = 1,
	-- (2026-11-17, the Name / Second line / Behind panel: the second line's
	-- own opacity, and its own letters once it stops matching the name; the
	-- glow and band round the name alone or both lines.)
	Line2Match = true, Line2Alpha = 1, Line2Font = "usual", Line2Outline = 0, Line2OutlineColor = "black",
	Line2Shadow = false, Line2ShadowAlpha = 1, GlowAround = "both", BackAround = "both",
	-- (2026-12-18, the user: "pixels only, forget %": a name's size and its second line's in whole pixels.
	-- Size and Line2Size above are the old percentages, read no more (the plates still ask for them by
	-- those names: NameLookValue hands them back as px / 20, below); cleared at login by
	-- MigrateNamePixels. Line2Px: its own pixels, 20 like the name's.)
	SizePx = 20, Line2Px = 20,
	-- (2026-12-25: a player's class and role icon in front of the name, off: NameIcons.lua. RoleIcon: none,
	-- tankheal, all. IconScale: times the name's own height.)
	ClassIcon = false, RoleIcon = "none", IconScale = 1,
}
-- A name drawn at 100% is this many pixels (Fixed's measured height, Tools/tests/name-sizing.md Q2-Q4).
local PX_BASE = 20
ns.NAME_PX_BASE = PX_BASE
ns.NAME_LOOK_GAME = GAME
-- The least pixels a name is held at whatever its size (MinPx's start till 2026-12-25).
local PX_LEAST = 8
-- The Min size a name is held at, in pixels: one picked, as it is; the start (soft), no more than the name's size
-- up close (near, in pixels) or its Max, so it never makes a name bigger than it was picked. No garbage.
function ns.NameMinPx(minPx, soft, near, maxPx)
	if not soft or not minPx then return minPx end
	if near and near < minPx then minPx = near end
	if maxPx and maxPx > 0 and maxPx < minPx then minPx = maxPx end
	return minPx > PX_LEAST and minPx or PX_LEAST
end
-- The colors, by the setting that picks them, as they start.
local COLORS = {
	OutlineColor = { 0, 0, 0 }, Colour = { 1, 1, 1 }, Hostile = { 1, 0.25, 0.2 }, Neutral = { 1, 0.9, 0.3 },
	Friendly = { 0.4, 1, 0.4 }, Friends = { 0.4, 0.4, 1 }, Glow = { 1, 0.82, 0 }, Back = { 0, 0, 0 }, BackBorder = { 1, 0.82, 0 },
	Line2OutlineColor = { 0, 0, 0 }, Line2Color = { 0.72, 0.72, 0.72 },
}
ns.NAME_LOOK_COLORS = COLORS
-- (A color's keys: Outline color's are <prefix>OutlineR..., the rest
-- <prefix><setting>R...)
local function ColorBase(setting) return setting == "OutlineColor" and "Outline" or setting end

-- All names' keys: today's settings (plateNameColour...) and the new ones,
-- every one "inherit" to start (D12: the game's shows through); their
-- colors as COLORS has them.
for setting in pairs(GAME) do ns.DEFAULTS["plateName" .. setting] = "inherit" end
for setting, color in pairs(COLORS) do
	local base = ColorBase(setting)
	ns.DEFAULTS["plateName" .. base .. "R"], ns.DEFAULTS["plateName" .. base .. "G"],
		ns.DEFAULTS["plateName" .. base .. "B"] = color[1], color[2], color[3]
end
-- (Every kind's own settings as they start: "inherit", the colors as All
-- names'. Profiles and the modules ask this for keys with no default:
-- Core's MarkRowDefault.)
local ROW_DEFAULTS = {}
for _, row in ipairs(ns.NAME_ROWS) do
	if row.key ~= "all" then
		for setting in pairs(GAME) do ROW_DEFAULTS["nameLook" .. row.key .. setting] = "inherit" end
		for setting, color in pairs(COLORS) do
			local base = ColorBase(setting)
			for i, part in ipairs({ "R", "G", "B" }) do ROW_DEFAULTS["nameLook" .. row.key .. base .. part] = color[i] end
		end
	end
end
-- (Recent allies' own, not "inherit": the game's light blue whatever the
-- rows above say (class colors on Friendly players or Default don't cover
-- them, as they don't the game's). Default and Reset bring it back.)
if ns.RECENT_ALLIES_ON then
	ROW_DEFAULTS.nameLookRecentAlliesColour, ROW_DEFAULTS.nameLookRecentAlliesFriends = true, "ally"
end
function ns.NameRowDefault(key) return ROW_DEFAULTS[key] end
-- Whether a value is of the kind a name setting holds (GAME's: Size a number, Shadow on or off), or
-- "inherit"; false for any other key. An import or a backup asks it where a value isn't of its
-- default's type (Profiles.lua's KnownProfileSetting): the default is the word "inherit", so every
-- number and on/off was dropped. Colour takes words too ("class", "one").
-- (Cost: only for a value refused by type, on an import or a restore.)
function ns.NameValueFits(key, value)
	if not (key:find("^plateName") or key:find("^nameLook")) then return false end
	for _, row in ipairs(ns.NAME_ROWS) do
		local prefix = row.key == "all" and "plateName" or "nameLook" .. row.key
		local setting = key:sub(1, #prefix) == prefix and key:sub(#prefix + 1)
		if setting and GAME[setting] ~= nil then
			return value == "inherit" or type(value) == type(GAME[setting])
				or setting == "Colour" and type(value) == "string"
		end
	end
	return false
end
-- (A row's settings' keys, for its page's RecordKey.)
function ns.NameRowKeys(row)
	local list = {}
	local prefix = row == "all" and "plateName" or "nameLook" .. row
	for setting in pairs(GAME) do list[#list + 1] = prefix .. setting end
	for setting in pairs(COLORS) do
		local base = ColorBase(setting)
		for _, part in ipairs({ "R", "G", "B" }) do list[#list + 1] = prefix .. base .. part end
	end
	table.sort(list)
	return list
end

-- A setting's key on a row.
function ns.NameLookKey(row, setting)
	return (row == "all" and "plateName" or "nameLook" .. row) .. setting
end

local function Raw(row, setting)
	local key = ns.NameLookKey(row, setting)
	local value = ns.db and ns.db[key]
	if value == nil then
		if row == "all" then return ns.DEFAULTS[key] end
		value = ROW_DEFAULTS[key]
		-- (Recent allies, no color picked: a theme that has one for them, NameThemes.lua's allies, before
		-- their own light blue.)
		if value ~= "inherit" and row == "RecentAllies" and (setting == "Friends" or setting == "Colour") then
			local theme = ns.NameThemeNow and ns.NameThemeNow()
			if theme and theme.allies then return "inherit" end
		end
	end
	return value
end

-- A setting as a row has it: row -> All names -> the name theme -> the
-- game's. Gives the value and where it's from: the row's key, "all",
-- "theme" or "game". row nil: All names'.
-- over: { setting = value } on top of the row's own (the Look panel's
-- preview: never saved; "inherit" there hands on as saved).
-- (Up the rows it inherits from before Default (2026-11-16): Service NPCs
-- by Friendly NPCs', Group members by Friendly players'...: NAME_ROWS' parent.)
-- (Your target over its own kind's row, 2026-11-16: "Target:HostileNPCs"
-- is your target that's a hostile NPC: Your target's, then Hostile NPCs' and
-- the rows above it, then Default's.)
local function Resolve(row, setting, over)
	local under
	if type(row) == "string" then
		local target, kind = row:match("^(Target):(.+)$")
		if target then row, under = target, kind end
	end
	local at = row ~= "all" and row or nil
	while at do
		local value
		if at == row and over then value = over[setting] end
		if value == nil then value = Raw(at, setting) end
		if value ~= "inherit" then return value, at end
		at = ROW_PARENT[at] or (at == row and under) or nil
	end
	-- (over only for All names' own panel. Not "row == 'all' and over and ...":
	-- for a kind's row that's false, not nil, and every setting came out false.)
	local value
	if row == "all" and over then value = over[setting] end
	if value == nil then value = Raw("all", setting) end
	if value ~= "inherit" then return value, "all" end
	local themed = ns.NameThemeLook and ns.NameThemeLook()
	if themed then
		local themeValue = themed[setting]
		-- (A theme's Size is a multiple of the game's: its pixels are that times 20.)
		if themeValue == nil and setting == "SizePx" and themed.Size then themeValue = themed.Size * PX_BASE end
		if themeValue ~= nil then return themeValue, "theme" end
	end
	return GAME[setting], "game"
end
-- (Size and Line2Size, the multiples the plates draw by, from the pixels a row has: Size is its
-- SizePx over 20; Line2Size its Line2Px over its name's SizePx. One more
-- chain walk for those two settings, nothing kept, no garbage.)
function ns.NameLookValue(row, setting, over)
	if setting == "Size" then
		local px, from = Resolve(row, "SizePx", over)
		return (tonumber(px) or PX_BASE) / PX_BASE, from
	elseif setting == "Line2Size" then
		local px, from = Resolve(row, "Line2Px", over)
		px = tonumber(px) or 0
		local name = tonumber((Resolve(row, "SizePx", over))) or PX_BASE
		if px <= 0 or name <= 0 then return 1, from end
		return px / name, from
	end
	return Resolve(row, setting, over)
end

-- A color as the row has it: from the same place as the setting that picks
-- it (a row's Custom outline: that row's color). over as NameLookValue's.
function ns.NameLookColor(row, setting, over)
	local _, from = ns.NameLookValue(row, setting, over)
	local color = COLORS[setting]
	if from == "game" then return color[1], color[2], color[3] end
	local base = ColorBase(setting)
	if from == "theme" then
		local themed = ns.NameThemeLook()
		return tonumber(themed[base .. "R"]) or color[1], tonumber(themed[base .. "G"]) or color[2],
			tonumber(themed[base .. "B"]) or color[3]
	end
	local function Part(i, part)
		local value
		if over and from == (row or "all") then value = over[base .. part] end
		if value == nil then value = ns.db and ns.db[ns.NameLookKey(from, base .. part)] end
		return tonumber(value) or color[i]
	end
	return Part(1, "R"), Part(2, "G"), Part(3, "B")
end

-- Whether any kind's row has a setting of its own (none: every name goes by
-- All names, no unit sorted). Worked out again after a change.
local anyOwn
function ns.NameRowsChanged()
	anyOwn = nil
	if ns.NameIconsChanged then ns.NameIconsChanged() end
	if ns.ResetNameRows then ns.ResetNameRows() end
end
function ns.NameRowsOwn()
	if anyOwn == nil then
		anyOwn = false
		local db = ns.db or {}
		for key, default in pairs(ROW_DEFAULTS) do
			if default == "inherit" and db[key] ~= nil and db[key] ~= "inherit" then
				anyOwn = true
				break
			end
		end
	end
	return anyOwn
end

-- Which row a unit's name goes by: your target, a group member or their
-- minion, a Service NPC, else its kind's row; "all" when the game won't say
-- (secret values). Kept per unit frame until the target, the group or the
-- plate's unit changes.
local function Known(value) return not (issecretvalue and issecretvalue(value)) end
local function Ask(fn, ...)
	local ok, value = pcall(fn, ...)
	return ok and Known(value) and value and true or false
end
local KIND_ROW = {
	Friends = "Friends", FriendlyMinions = "FriendlyMinions", Enemies = "Enemies", EnemyMinions = "EnemyMinions",
	EnemyNPCs = "HostileNPCs", NeutralNPCs = "NeutralNPCs", EnemyMinor = "HostileNPCs", NeutralMinor = "NeutralNPCs",
	FriendlyNPCs = "FriendlyNPCs",
}
local rowOf = setmetatable({}, { __mode = "k" }) -- [unit frame] = { unit, row, friend }

-- Recent allies: whether a unit is on your Recent Allies list, kept by GUID
-- ([guid] = true/false, wiped as the list changes: plate passes never ask the
-- game twice). nil: the game won't say (a secret GUID), not kept.
-- (ns: the Names grid's row asks it too, Effects.lua.)
local allyOf, allyCount = {}, 0
function ns.IsRecentAlly(unit)
	if not ns.RECENT_ALLIES_ON then return false end
	local okGuid, guid = pcall(UnitGUID, unit)
	if not (okGuid and Known(guid) and type(guid) == "string") then return nil end
	local kept = allyOf[guid]
	if kept ~= nil then return kept end
	-- (ns.recentAllyStandIn: the in-game test's one ally, { guid, location },
	-- in place of the list. Ours, not C_RecentAllies' calls swapped: that
	-- would taint the game's own table for the session. Dev/NamesTest.lua.)
	local standIn = ns.recentAllyStandIn
	local ok, yes
	if standIn then ok, yes = true, guid == standIn.guid else ok, yes = pcall(C_RecentAllies.IsRecentAllyByGUID, guid) end
	if not ok or not Known(yes) then return nil end
	yes = yes and true or false
	-- (Every player seen in a session: started afresh past 500.)
	if allyCount >= 500 then wipe(allyOf) allyCount = 0 end
	allyOf[guid], allyCount = yes, allyCount + 1
	return yes
end
-- Whether an online ally is in your zone (their currentLocation, as
-- GetRealZoneText words it; hidden (nil) counts as here): the Names grid's
-- Recent allies row turns friendly player plates on only then (Effects.lua's
-- FriendWants). Worked out again only after the list, an ally or your zone
-- changed (GetRecentAllies builds a table per ally), not per pass.
local alliesHere, hereStale = 0, true
function ns.RecentAllyHere()
	if not ns.RECENT_ALLIES_ON then return false end
	if hereStale then
		hereStale = false
		alliesHere = 0
		local zone = GetRealZoneText and GetRealZoneText()
		local standIn = ns.recentAllyStandIn
		local ok, list
		if standIn then
			ok, list = true, { { stateData = { isOnline = true, currentLocation = standIn.location } } }
		else
			ok, list = pcall(C_RecentAllies.GetRecentAllies)
		end
		if ok and type(list) == "table" then
			for _, ally in ipairs(list) do
				local state = type(ally) == "table" and ally.stateData
				local online = state and state.isOnline
				local at = state and state.currentLocation
				if Known(online) and online and Known(at) and (at == nil or at == zone) then
					alliesHere = alliesHere + 1
				end
			end
		end
	end
	return alliesHere > 0
end
function ns.RecentAlliesCount() return alliesHere end -- (the test's log)

-- No row edited: only a friendly player that's an ally is sorted (Recent
-- allies), every other name "all" as before. friend: a friendly player's
-- answer, which a group change can turn. keep: false while the game won't say.
local function AllyRow(unit)
	local kind = ns.PlateKind and ns.PlateKind(unit)
	if not kind then return "all", false, false end
	if kind ~= "Friends" then return "all", true, false end
	if Ask(UnitPlayerOrPetInParty, unit) or Ask(UnitPlayerOrPetInRaid, unit) then return "all", true, true end
	local ally = ns.IsRecentAlly(unit)
	if ally == nil then return "all", false, true end
	return ally and "RecentAllies" or "all", true, true
end

local function KindRow(plate, unit)
	local kind = ns.PlateKind and ns.PlateKind(unit)
	if not kind then return "all" end
	if (kind == "Friends" or kind == "FriendlyMinions") and not Ask(UnitIsUnit, unit, "pet")
		and (Ask(UnitPlayerOrPetInParty, unit) or Ask(UnitPlayerOrPetInRaid, unit)) then
		return kind == "Friends" and "GroupMembers" or "GroupMinions"
	end
	-- (After the group's: an ally in your group is a group member. A secret
	-- GUID: Friendly players', not kept (unsure), asked again next time.)
	if kind == "Friends" and ns.RECENT_ALLIES_ON then
		local ally = ns.IsRecentAlly(unit)
		if ally then return "RecentAllies" end
		if ally == nil then return "Friends", true end
	end
	if (kind == "FriendlyNPCs" or kind == "NeutralNPCs" or kind == "NeutralMinor") and ns.PlateServiceMatch then
		local ok, match = pcall(ns.PlateServiceMatch, plate, unit)
		if ok and match then
			-- (Its kind's row by its title, else Service NPCs': PlateGuild.lua.)
			local okKind, service = pcall(ns.PlateServiceKind or function() end, plate, unit)
			return okKind and service and "Service" .. service or "ServiceNPCs"
		end
	end
	return KIND_ROW[kind] or "all"
end
-- (Your target: on top of its kind's row, "Target:<row>" (NameLookValue).)
-- (Second value: unsure, not to be kept.)
local function Sort(plate, unit)
	if Ask(UnitIsUnit, unit, "target") then
		local under, unsure = KindRow(plate, unit)
		return under ~= "all" and "Target:" .. under or "Target", unsure
	end
	return KindRow(plate, unit)
end
function ns.NameRowOf(unitFrame, unit)
	if not unit then return "all" end
	local own = ns.NameRowsOwn()
	if not own and not ns.RECENT_ALLIES_ON then return "all" end
	local kept = rowOf[unitFrame]
	if kept and kept.unit == unit then return kept.row end
	local row, keep, friend
	if own then
		local unsure
		row, unsure = Sort(unitFrame and unitFrame:GetParent(), unit)
		-- (Not kept while the game won't say: asked again next time.)
		keep, friend = row ~= "all" and not unsure, true
	else
		row, keep, friend = AllyRow(unit)
	end
	if keep and unitFrame then
		-- (The plate's table filled again, not a new one each time.)
		kept = kept or {}
		kept.unit, kept.row, kept.friend = unit, row, friend
		rowOf[unitFrame] = kept
	end
	return row
end
local watcher = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "GROUP_ROSTER_UPDATE", "NAME_PLATE_UNIT_ADDED",
	"NAME_PLATE_UNIT_REMOVED" }) do
	watcher:RegisterEvent(event)
end
-- (The Recent Allies list's: a list change sorts names again; an ally's
-- state or your zone, only whether one's here.)
local LIST_EVENTS = { RECENT_ALLIES_CACHE_UPDATE = true, RECENT_ALLIES_DATA_READY = true }
local HERE_EVENTS = { RECENT_ALLY_DATA_UPDATED = true, ZONE_CHANGED_NEW_AREA = true, PLAYER_ENTERING_WORLD = true }
if ns.RECENT_ALLIES_ON then
	for _, list in ipairs({ LIST_EVENTS, HERE_EVENTS }) do
		for event in pairs(list) do pcall(watcher.RegisterEvent, watcher, event) end
	end
end
-- The list changed (and the test's stand-in ally, Dev/NamesTest.lua): every
-- answer asked again, names drawn anew.
function ns.RecentAlliesChanged()
	wipe(allyOf)
	allyCount, hereStale = 0, true
	if not next(rowOf) then return end
	wipe(rowOf)
	if ns.RefreshPlateNameStyle then ns.RefreshPlateNameStyle() end
end
watcher:SetScript("OnEvent", function(_, event, unit)
	if HERE_EVENTS[event] then
		hereStale = true
		return
	end
	if LIST_EVENTS[event] then return ns.RecentAlliesChanged() end
	if not next(rowOf) then return end
	-- (A plate coming or going: only its own row asked again, its name drawn
	-- anew. Every plate's, each of the ~100 a second turning in a crowd, was
	-- the top cost there: 2026-11-17.)
	if event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED" then
		if issecretvalue and issecretvalue(unit) then return ns.NoteSecretSkip("Name row look plate events") end
		local get = C_NamePlate and C_NamePlate.GetNamePlateForUnit
		local plate = get and get(unit)
		local unitFrame = plate and plate.UnitFrame
		if unitFrame and rowOf[unitFrame] then
			rowOf[unitFrame] = nil
			if event == "NAME_PLATE_UNIT_ADDED" and ns.DirtyPlateName then
				ns.DirtyPlateName(plate)
				if ns.ApplyPlateNow then ns.ApplyPlateNow(plate) end
			end
		end
		return
	end
	-- (No row edited, only allies sorted: your target changes nothing, and a
	-- group change only friendly players' rows. Before, with none kept, this
	-- never ran: no names restyled at each target change for allies' sake.)
	if not ns.NameRowsOwn() then
		if event == "PLAYER_TARGET_CHANGED" then return end
		local friend = false
		for _, kept in pairs(rowOf) do
			if kept.friend then friend = true break end
		end
		if not friend then return end
	end
	wipe(rowOf)
	-- (Our names drawn again, in their new rows' looks.)
	if ns.RefreshPlateNameStyle then ns.RefreshPlateNameStyle() end
end)
function ns.ResetNameRows() wipe(rowOf) end

-- D12: today's settings with an "inherit" value of their own now: a value
-- still at the old default goes to it (nothing seen changes: the game's
-- look gives the same), in every profile. Once.
local OLD = { plateNameColour = true, plateNameFriends = "blue", plateNameOutline = 0, plateNameSize = 1,
	plateNameAlpha = 1, plateNameShadow = false, plateNameShadowAlpha = 1 }
function ns.MigrateNameInherit()
	local db = ns.db
	if not db or db.nameInheritV1 then return end
	local function Move(t)
		if type(t) ~= "table" then return end
		for key, old in pairs(OLD) do
			if t[key] == old then t[key] = nil end
		end
	end
	Move(db)
	for _, saved in pairs(db.profiles or {}) do
		if type(saved) == "table" then Move(type(saved.settings) == "table" and saved.settings or saved) end
	end
	db.nameInheritV1 = true
end

-- 2026-12-18 (the user: "pixels only, forget %"): every saved Size (a share of 100%) becomes
-- whole pixels, round(share x 20), in SizePx; every saved Line2Size (a share of its name) becomes
-- Line2Px, round(share x that row's name px, migrated); the old keys are cleared. A row that only
-- went by a parent's second line (a share of ITS name) gets a Line2Px of its own where the parent's
-- pixels would draw a different size on it. Declared: the rounding to whole pixels. One saved
-- table (a profile's settings, a reset point, a backup's): nameSizePxV1 marks the whole addon done.
-- Not run per frame or per plate: once at login, a few dozen keys per table.
function ns.MigrateNamePixelsTable(t)
	if type(t) ~= "table" then return 0 end
	local changed = 0
	local themed = ns.NameThemeLook and ns.NameThemeLook(t.nameTheme or "main") or nil
	local function Prefix(row) return row == "all" and "plateName" or "nameLook" .. row end
	local function Num(value) value = tonumber(value) if value and value > 0 then return value end end
	local function Up(at) if at == "all" then return nil end return ROW_PARENT[at] or "all" end
	-- (What a row had before: the first row up its chain with a share of its own, else the theme's, else 1.)
	local function OldShare(row, setting)
		local at = row
		while at do
			local share = Num(t[Prefix(at) .. setting])
			if share then return share end
			at = Up(at)
		end
		return themed and Num(themed[setting]) or 1
	end
	local function Round(value) return math.max(1, math.floor(value + 0.5)) end
	local function NamePx(row)
		local at = row
		while at do
			local px = Num(t[Prefix(at) .. "SizePx"])
			if px then return px end
			at = Up(at)
		end
		return themed and themed.Size and Round(themed.Size * PX_BASE) or PX_BASE
	end
	local oldLine = {}
	for _, each in ipairs(ns.NAME_ROWS) do oldLine[each.key] = OldShare(each.key, "Line2Size") end
	for _, each in ipairs(ns.NAME_ROWS) do
		local key = Prefix(each.key) .. "Size"
		local share = Num(t[key])
		if share then t[Prefix(each.key) .. "SizePx"] = Round(share * PX_BASE) changed = changed + 1 end
		if t[key] ~= nil then t[key] = nil end
	end
	-- (Rows in the order they go by: a parent's pixels are in place before the rows under it.)
	for _, each in ipairs(ns.NAME_ROWS) do
		local row = each.key
		local key = Prefix(row) .. "Line2Size"
		local own = Num(t[key])
		if own then t[Prefix(row) .. "Line2Px"] = Round(own * NamePx(row)) changed = changed + 1 end
		if t[key] ~= nil then t[key] = nil end
		-- (What it draws now against what it drew: a row with no share of its own, under one with
		-- pixels, is the case; its own pixels where they'd differ.)
		local wanted = Round(oldLine[row] * NamePx(row))
		local at, now = row, nil
		while at and not now do
			now = Num(t[Prefix(at) .. "Line2Px"])
			at = Up(at)
		end
		now = now or PX_BASE
		if now ~= wanted then t[Prefix(row) .. "Line2Px"] = wanted changed = changed + 1 end
	end
	return changed
end
function ns.MigrateNamePixels()
	local db = ns.db
	if not db or db.nameSizePxV1 then return end
	ns.MigrateNamePixelsTable(db)
	for _, saved in pairs(db.profiles or {}) do
		if type(saved) == "table" then
			ns.MigrateNamePixelsTable(saved)
			ns.MigrateNamePixelsTable(saved.settings)
		end
	end
	for _, point in pairs(db.profileResetPoints or {}) do ns.MigrateNamePixelsTable(point) end
	for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do
		for _, backup in pairs(type(list) == "table" and list or {}) do
			if type(backup) == "table" then ns.MigrateNamePixelsTable(backup.settings) end
		end
	end
	for _, gone in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
		for _, backup in pairs(type(gone) == "table" and type(gone.backups) == "table" and gone.backups or {}) do
			if type(backup) == "table" then ns.MigrateNamePixelsTable(backup.settings) end
		end
	end
	db.nameSizePxV1 = true
end

-- 2026-12-18 (the Name Style Size tab rework, Tools/names-rework-plan.md): "Flat pixels" became "Exact
-- pixels". A name was Letter height (plateNameFlatPx) x its row's Size over 20, held inside Min and Max;
-- now it is its row's Size in pixels, and Min, Max and Letter height take no part. A saved table with Size
-- by "flat" gets each row's SizePx (and Line2Px, the same size share of its name) rewritten to the pixels
-- it drew, held inside the row's Min and Max, so every name keeps its size. Declared: the rounding to
-- whole pixels, and a row held by Min or Max keeps the held size. Other tables are not touched.
-- Not run per frame or per plate: once at login, a few dozen keys per table.
function ns.MigrateNameExactPxTable(t)
	if type(t) ~= "table" or t.plateNameSizeBy ~= "flat" then return 0 end
	local flatPx = tonumber(t.plateNameFlatPx) or 16
	if flatPx <= 0 then flatPx = 16 end
	local themed = ns.NameThemeLook and ns.NameThemeLook(t.nameTheme or "main") or nil
	local function Prefix(row) return row == "all" and "plateName" or "nameLook" .. row end
	local function Up(at) if at == "all" then return nil end return ROW_PARENT[at] or "all" end
	local function Round(value) return math.max(1, math.floor(value + 0.5)) end
	-- (A row's number up its chain: its own, the parent's..., the theme's, the game's; zero counts, Max off is 0.)
	local function Chain(row, setting, game)
		local at = row
		while at do
			local value = tonumber(t[Prefix(at) .. setting])
			if value then return value end
			at = Up(at)
		end
		local themeValue = themed and tonumber(themed[setting])
		if themeValue ~= nil then return themeValue end
		return game
	end
	local function OldName(row)
		local at = row
		while at do
			local px = tonumber(t[Prefix(at) .. "SizePx"])
			if px and px > 0 then return px end
			at = Up(at)
		end
		return themed and themed.Size and Round(themed.Size * PX_BASE) or PX_BASE
	end
	local function OldLine(row) return Chain(row, "Line2Px", PX_BASE) end
	local drawn = {}
	for _, each in ipairs(ns.NAME_ROWS) do
		local row = each.key
		local px = flatPx * OldName(row) / PX_BASE
		local min, max = Chain(row, "MinPx", PX_LEAST), Chain(row, "MaxPx", GAME.MaxPx)
		if max > 0 and px > max then px = max end
		if min > 0 and px < min then px = min end
		drawn[row] = { name = Round(px), line = Round(px * OldLine(row) / OldName(row)) }
	end
	local changed = 0
	-- (Rows in the order they go by: a parent's pixels are in place before the rows under it.)
	for _, each in ipairs(ns.NAME_ROWS) do
		local row = each.key
		for _, setting in ipairs({ "SizePx", "Line2Px" }) do
			local want = drawn[row][setting == "SizePx" and "name" or "line"]
			local at, now = row, nil
			while at and not now do
				now = tonumber(t[Prefix(at) .. setting])
				if now and now <= 0 then now = nil end
				at = Up(at)
			end
			if not now then
				now = setting == "SizePx" and (themed and themed.Size and Round(themed.Size * PX_BASE) or PX_BASE) or PX_BASE
			end
			if now ~= want or row == "all" then
				if t[Prefix(row) .. setting] ~= want then changed = changed + 1 end
				t[Prefix(row) .. setting] = want
			end
		end
	end
	return changed
end
function ns.MigrateNameExactPx()
	local db = ns.db
	if not db or db.nameExactPxV1 then return end
	local function Each(fn)
		fn(db)
		for _, saved in pairs(db.profiles or {}) do
			if type(saved) == "table" then
				fn(saved)
				fn(saved.settings)
			end
		end
		for _, point in pairs(db.profileResetPoints or {}) do fn(point) end
		for _, list in pairs(type(db.profileBackups) == "table" and db.profileBackups or {}) do
			for _, backup in pairs(type(list) == "table" and list or {}) do
				if type(backup) == "table" then fn(backup.settings) end
			end
		end
		for _, gone in pairs(type(db.deletedProfiles) == "table" and db.deletedProfiles or {}) do
			for _, backup in pairs(type(gone) == "table" and type(gone.backups) == "table" and gone.backups or {}) do
				if type(backup) == "table" then fn(backup.settings) end
			end
		end
	end
	Each(ns.MigrateNameExactPxTable)
	db.nameExactPxV1 = true
end

-- The second line's letters as a row has them (the plates' and the Name
-- Style preview's, 2026-11-17): the name's while it matches the name
-- (Line2Match), else its own. S(setting): the row's value. Gives { font,
-- outline, rim (an outline in a color of its own), colorSetting (the rim's:
-- NameLookColor's), shadow, shadowAlpha, alpha }.
-- (into: a table to fill and hand back instead of a new one, for a caller on
-- a hot path that uses it at once: the plates' guild line, every frame of a
-- fade. Audit 2026-11-22.)
function ns.NameLine2Look(S, into)
	local own = S("Line2Match") == false
	local prefix = own and "Line2" or ""
	local outline = tonumber(S(prefix .. "Outline")) or 0
	local look = into or {}
	look.own = own
	look.font = S(prefix .. "Font")
	look.outline = outline
	look.rim = outline > 0 and S(prefix .. "OutlineColor") == "custom"
	look.colorSetting = prefix .. "OutlineColor"
	look.shadow = S(prefix .. "Shadow") == true
	look.shadowAlpha = tonumber(S(prefix .. "ShadowAlpha")) or 1
	look.alpha = tonumber(S("Line2Alpha")) or 1
	return look
end

-- A name's glow, band and the band's border, placed round its text (the
-- plates' and the Name Style preview's, 2026-11-16). parts: { glow, back,
-- edges (four textures, made here) } on owner; S(setting): the row's value;
-- Color(setting): its r, g, b. width, height: the text's, scaled.
-- below: the second line under it, { width, height, nameHidden } scaled,
-- or nil: the glow and band round what shows while GlowAround / BackAround
-- say so ("both", What shows): both lines, or the line alone while the name
-- is hidden (a Service NPC's title shown alone; your target's name comes in
-- over it). A piece round the line alone gets .followsLine: it fades with
-- the line, not the hidden name (PlateParts' DressShown). 2026-11-17.
-- front: a player's icons before the name, { width, height, gap } scaled, or nil: What shows goes round them too.
-- (Glow strength past 100%: a second glow over the first, 2026-11-17.)
function ns.DressNameParts(owner, parts, text, width, height, S, Color, below, front)
	local glow, back = S("Glow"), S("Back")
	-- (Round both lines: as wide as the wider, as tall as both, its middle
	-- between them. The line hangs 1 under the name. Round the line alone:
	-- its middle a half name, the gap and a half line down. Gives the box,
	-- how far down its middle is, the glow's padding and whether it's the
	-- line's alone.)
	local function Lines(around)
		if below and around ~= "name" then
			if below.nameHidden then
				local y = below.inPlace and (below.height - height) / 2 or -(height / 2 + 1 + below.height / 2)
				return below.width, below.height, y, below.height, true
			end
			-- (In front of the name, a service NPC's icon: as wide as the two with the gap, its middle left of
			-- the name's.)
			if below.side then
				local more = below.width + below.side
				return width + more, math.max(height, below.height), 0, height, false, -more / 2
			end
			return math.max(width, below.width), height + below.height + 1, -(below.height + 1) / 2, height, false
		end
		return width, height, 0, height, false
	end
	-- (And a player's icons: out to their left edge, and as tall as they are where that's more.)
	local function Box(around)
		local w, h, y, pad, lineOnly, x = Lines(around)
		if not front or around == "name" or lineOnly then return w, h, y, pad, lineOnly, x end
		local left, right = math.max(w / 2, width / 2 + front.gap + front.width), w / 2
		local top, bottom = math.max(h / 2 + y, front.height / 2), math.max(h / 2 - y, front.height / 2)
		return left + right, top + bottom, (top - bottom) / 2, pad, false, (right - left) / 2
	end
	parts.glow:SetShown(glow ~= "none")
	local strength = tonumber(S("GlowAlpha")) or 0.7
	if strength > 1 and glow ~= "none" and not parts.glow2 then
		local layer, sub = parts.glow:GetDrawLayer()
		parts.glow2 = owner:CreateTexture(nil, layer, nil, sub)
		parts.glow2:SetTexture(ns.NAME_GLOW)
		parts.glow2:SetBlendMode("ADD")
	end
	if parts.glow2 then parts.glow2:SetShown(glow ~= "none" and strength > 1) end
	if glow ~= "none" then
		local r, g, b = Color("Glow")
		local size = tonumber(S("GlowSize")) or 1
		local w, h, y, pad, lineOnly, x = Box(S("GlowAround"))
		local pieces = { parts.glow }
		if strength > 1 then pieces[2] = parts.glow2 end
		for i, piece in ipairs(pieces) do
			piece:SetVertexColor(r, g, b, i == 1 and math.min(1, strength) or strength - 1)
			piece:ClearAllPoints()
			piece:SetPoint("CENTER", text, "CENTER", x or 0, y)
			piece:SetSize(w + pad * 3 * size, (h + pad * 2) * size)
			piece.followsLine = lineOnly
		end
	end
	parts.back:SetShown(back ~= "none")
	if back ~= "none" then
		local r, g, b = Color("Back")
		local w, h, y, _, lineOnly, x = Box(S("BackAround"))
		parts.back:SetColorTexture(r, g, b, tonumber(S("BackAlpha")) or 0.6)
		parts.back:ClearAllPoints()
		parts.back:SetPoint("CENTER", text, "CENTER", x or 0, y)
		parts.back:SetSize(w + 14, h + 6)
		parts.back.followsLine = lineOnly
	end
	-- (The band's border: a line round it, its thickness and color.)
	local edged = back ~= "none" and S("BackBorder") == "line"
	if edged and not parts.edges then
		parts.edges = {}
		for i = 1, 4 do parts.edges[i] = owner:CreateTexture(nil, "BACKGROUND", nil, 3) end
	end
	for i, edge in ipairs(parts.edges or {}) do
		edge:SetShown(edged)
		edge.followsLine = parts.back.followsLine -- (faded with the band)
		if edged then
			local r, g, b = Color("BackBorder")
			local thick = math.max(1, tonumber(S("BackBorderSize")) or 1)
			edge:SetColorTexture(r, g, b, 1)
			edge:ClearAllPoints()
			if i <= 2 then
				edge:SetPoint(i == 1 and "BOTTOMLEFT" or "TOPLEFT", parts.back, i == 1 and "TOPLEFT" or "BOTTOMLEFT", -thick, 0)
				edge:SetPoint(i == 1 and "BOTTOMRIGHT" or "TOPRIGHT", parts.back, i == 1 and "TOPRIGHT" or "BOTTOMRIGHT", thick, 0)
				edge:SetHeight(thick)
			else
				edge:SetPoint(i == 3 and "TOPRIGHT" or "TOPLEFT", parts.back, i == 3 and "TOPLEFT" or "TOPRIGHT", 0, 0)
				edge:SetPoint(i == 3 and "BOTTOMRIGHT" or "BOTTOMLEFT", parts.back, i == 3 and "BOTTOMLEFT" or "BOTTOMRIGHT", 0, 0)
				edge:SetWidth(thick)
			end
		end
	end
end
