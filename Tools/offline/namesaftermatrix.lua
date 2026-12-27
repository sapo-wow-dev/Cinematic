-- Every name an existing player has, before and after Name Style's one page (the audit kit's matrix,
-- Tools/offline/matrix.lua; plan Tools/names-one-page-plan.md, "Existing players"):
--   python -I Tools/audit.py diff "Tools/offline/namesaftermatrix.lua forever" "Tools/offline/namesaftermatrix.lua retail" --base <ref>
--   ... "Tools/offline/namesaftermatrix.lua forever <SavedVariables file>": the author's own profiles instead.
-- The saves are profiles of one player from before the update (its migrations run on them), each put on as
-- picking it does: one per old name theme picked by hand, one following each main theme, a main theme's
-- names picked by hand, service icons, each Show as and Brackets, kinds with settings of their own, every
-- built-in profile. "code-...": three of them again, as an older shared code imported.
-- Each cell, one kind of name: the row it goes by, its settings as they come out, the color it's drawn in,
-- and the line under it (its words or icon, its place, color and opacity).
-- The rule: nothing an existing player sees changes (no pins but that no cell errors).
-- luacheck: push ignore 111 112 113 121 122

local client = arg and arg[1] or "forever"
local savedPath = arg and arg[2]

local SAVES, ORDER = {}, {}
local function Save(name, settings)
	SAVES[name], ORDER[#ORDER + 1] = settings, name
end
local MAIN = { "main" }
if not savedPath then
	Save("untouched", {})
	for _, key in ipairs({ "bold", "subtle", "storybook", "subtitle", "lantern", "game" }) do
		Save("own-" .. key, { nameTheme = key })
	end
	Save("icons", { nameServiceIcons = true })
	Save("icons-big", { nameServiceIcons = true, nameServiceIconScale = 1.5, nameServiceShow = "name", nameServiceInn = true })
	Save("icons-lantern", { nameServiceIcons = true, nameTheme = "lantern", nameServiceInn = true })
	Save("brackets", { nameServiceBrackets = true, nameServiceBracketsWithName = false })
	Save("brackets-always", { nameServiceBrackets = true, nameServiceBracketsWithName = true, nameServiceShow = "name" })
	Save("kinds", { nameLookFriendsSizePx = 26, nameLookEnemiesColour = "class", nameLookHostileNPCsHostile = "custom",
		nameLookHostileNPCsHostileR = 0.2, nameLookServiceNPCsGlow = "soft", nameLookFriendlyNPCsLine2Color = "gold",
		plateNameOutline = 2, plateNameShadow = true, nameLookServiceInnSizePx = 15 })
	Save("kinds-theme", { nameTheme = "subtitle", nameLookFriendsColour = "class", nameLookTargetSizePx = 30 })
	Save("off", { plateNameStyle = false, nameTheme = "storybook" })
end

local now = 1000
local at
local UNIT = "nameplate3"
local INN, VENDOR, NONE = "<Innkeeper>", "<Baker>", false
local WHO = {
	friend = { reaction = 5, player = true, class = "MAGE", kind = "Friends" },
	pvp = { reaction = 5, player = true, class = "MAGE", kind = "Friends", pvp = true },
	group = { reaction = 5, player = true, class = "PRIEST", kind = "Friends", group = true },
	ally = { reaction = 5, player = true, class = "PALADIN", kind = "Friends", ally = true },
	enemy = { reaction = 2, player = true, class = "ROGUE", kind = "Enemies" },
	hostile = { reaction = 2, kind = "EnemyNPCs", title = NONE },
	neutral = { reaction = 4, kind = "NeutralNPCs", title = NONE },
	npc = { reaction = 5, kind = "FriendlyNPCs", title = NONE },
	inn = { reaction = 5, kind = "FriendlyNPCs", title = INN },
	vendor = { reaction = 5, kind = "FriendlyNPCs", title = VENDOR },
	target = { reaction = 2, kind = "EnemyNPCs", title = NONE, target = true },
	targetinn = { reaction = 5, kind = "FriendlyNPCs", title = INN, target = true },
}
local WHO_NAMES = { "friend", "pvp", "group", "ally", "enemy", "hostile", "neutral", "npc", "inn", "vendor", "target",
	"targetinn" }

local function Install()
	GetTime = function() return now end
	issecretvalue = function() return false end
	InCombatLockdown = function() return false end
	UnitGUID = function(unit)
		if unit == UNIT and at then return at.player and "Player-1-0000" .. (at.ally and "AAAA" or "BBBB") or "Creature-0-1-2-3-4" end
		if unit == "player" then return "Player-1-0001" end
	end
	UnitIsPlayer = function(unit) return unit == "player" or unit == UNIT and at and at.player or false end
	UnitReaction = function(unit) return unit == UNIT and at and at.reaction or nil end
	UnitCanAttack = function(a, b) return (a == UNIT or b == UNIT) and at and at.reaction < 4 or false end -- (both ways)
	UnitIsFriend = function(_, unit) return unit == UNIT and at and at.reaction > 4 or false end
	UnitPlayerControlled = function(unit) return unit == UNIT and at and at.player or false end
	UnitIsPVP = function(unit) return unit == UNIT and at and at.pvp or false end
	UnitExists = function(unit) return unit == "player" or unit == UNIT end
	UnitIsUnit = function(a, b) return a == b or b == "target" and a == UNIT and at and at.target or false end
	UnitClass = function(unit) if unit == UNIT and at and at.class then return at.class, at.class, 1 end return "Druid", "DRUID", 11 end
	UnitName = function(unit) return unit == UNIT and "Alysse" or "Me" end
	UnitPlayerOrPetInParty = function(unit) return unit == UNIT and at and at.group or false end
	UnitPlayerOrPetInRaid = function() return false end
	UnitSelectionColor = function(_, extended)
		if at.reaction <= 3 then return 1, 0, 0 end
		if at.reaction == 4 then return 1, 1, 0 end
		if not at.player or at.pvp then return 0, 1, 0 end
		if extended then return 0.376, 0.376, 1 end
		return 0, 0, 1
	end
	GetFileIDFromPath = function() return 1 end -- (every icon's file there)
	GetGuildInfo = function() return "Night Watch" end
	C_RecentAllies = { IsRecentAllyByGUID = function(guid) return guid == "Player-1-0000AAAA" end,
		GetRecentAllies = function() return {} end }
	RECENT_ALLY_FONT_COLOR = { r = 0.325, g = 0.788, b = 1 }
end

local function Up(fn, wanted)
	for i = 1, 255 do
		local name, value = debug.getupvalue(fn, i)
		if not name then return nil end
		if name == wanted then return value, i end
	end
end
-- (A file's own function, however deep: looked for through what its functions hold.)
local function Find(from, wanted, seen, depth)
	if seen[from] or depth > 6 then return nil end
	seen[from] = true
	for i = 1, 255 do
		local name, value = debug.getupvalue(from, i)
		if not name then break end
		if type(value) == "function" then
			if name == wanted then return value end
			local found = Find(value, wanted, seen, depth + 1)
			if found then return found end
		end
	end
end

if savedPath then
	local saved = {}
	local chunk = assert(loadfile(savedPath))
	setfenv(chunk, saved)
	chunk()
	CinematicDB = assert(saved.CinematicDB or saved.CinematicDevDB, "no settings in " .. savedPath)
	ORDER[1] = "live"
	for name in pairs(CinematicDB.profiles or {}) do
		if name ~= (CinematicDB.liveProfile or CinematicDB.profile) then ORDER[#ORDER + 1] = name end
	end
	table.sort(ORDER)
else
	-- (Its main themes and built-ins aren't known before the load: one load to ask.)
	local ask = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
	for _, info in ipairs(ask.StyleThemeList and ask.StyleThemeList() or {}) do
		if info.key ~= "game" then
			Save("follow-" .. info.key, { styleTheme = info.key })
			MAIN[#MAIN + 1] = info.key
		end
	end
	Save("picked-" .. MAIN[2], { nameTheme = MAIN[2] })
	Save("picked-" .. MAIN[3], { nameTheme = MAIN[3], styleTheme = MAIN[2] })
	for _, profile in ipairs(ask.BUILTIN_PROFILES or {}) do
		Save(profile.name, {})
		SAVES[profile.name].builtin = true
	end
	local profiles = { Live = {} }
	for name, settings in pairs(SAVES) do
		if not settings.builtin then
			profiles[name] = {}
			for key, value in pairs(settings) do profiles[name][key] = value end
		end
	end
	-- (From before the update: today's own steps done, the ones after it not.)
	CinematicDB = { profile = "Live", liveProfile = "Live", profileChosen = true, plateNameFriendsV2 = true, nameThemeGameV1 = true,
		nameInheritV1 = true, nameSizePxV1 = true, nameExactPxV1 = true, profiles = profiles }
	ORDER[#ORDER + 1] = "live"
	for _, code in ipairs({ "code-own", "code-follow", "code-untouched" }) do ORDER[#ORDER + 1] = code end
end

local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
assert(not ns.newInstall, "loaded as a new install")
local db = ns.db
local live = {}
for key, value in pairs(db) do live[key] = value end
if ns.MapTabContainers then ns.MapTabContainers() end

local DrawName = Find(ns.PlatePartsApplyForTest or ns.ApplyPlateNow, "DrawName", {}, 0)
	or Find(ns.UpdatePlateParts, "DrawName", {}, 0)
assert(DrawName, "DrawName not found")
local texts = assert(Up(ns.RedressPlateName, "texts"), "texts not found")
local Refresh = assert(Up(ns.SetPlateGuild, "Refresh"), "Refresh not found")
local PlateTitle = function() return at.title or nil end
local function Stand(fn)
	local _, i = Up(fn, "PlateTitle")
	if i then debug.setupvalue(fn, i, PlateTitle) end
end
Stand(Up(Refresh, "LineText"))
Stand(ns.PlateServiceMatch)
Stand(ns.PlateServiceKind)
ns.PlateKind = function() return at.kind end
ns.plateGuildLevel = 1

local function N(value) return type(value) == "number" and ("%.3g"):format(value) or tostring(value) end
local function Rgb(r, g, b)
	if type(r) ~= "number" then return "?" end
	return ("%02x%02x%02x"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

-- A text that keeps what it's given.
local function Record(text)
	rawset(text, "SetTextColor", function(self, r, g, b) self.rgb = { r, g, b } end)
	rawset(text, "GetTextColor", function(self) local c = self.rgb or { 1, 1, 1 } return c[1], c[2], c[3] end)
	rawset(text, "SetVertexColor", function() end)
	rawset(text, "GetFont", function() return "Fonts\\FRIZQT__.TTF", 20, "" end)
	rawset(text, "GetScale", function() return 1 end)
	rawset(text, "GetEffectiveScale", function() return 1 end)
	rawset(text, "SetShadowOffset", function(self, x, y) self.shadow = N(x) .. "," .. N(y) end)
	rawset(text, "GetShadowOffset", function(self)
		local x, y = (self.shadow or "0,0"):match("^(.-),(.*)$")
		return tonumber(x), tonumber(y)
	end)
	rawset(text, "GetShadowColor", function() return 0, 0, 0, 1 end)
	rawset(text, "SetPoint", function(self, point, to, other, x, y)
		self.points = self.points or {}
		self.points[#self.points + 1] = point .. ">" .. (to == self.nameText and "name" or "?") .. "." .. tostring(other) .. ":" .. N(x)
			.. "," .. N(y)
	end)
	rawset(text, "ClearAllPoints", function(self) self.points = {} end)
	rawset(text, "SetAlpha", function(self, alpha) self.alphaSet = alpha end)
	return text
end

local settings = {}
for setting in pairs(ns.NAME_LOOK_GAME) do settings[#settings + 1] = setting end
table.sort(settings)
local COLORED = { Hostile = "custom", Neutral = "custom", Friendly = "custom", Friends = "custom", Colour = "one", Glow = "soft",
	Back = "band", BackBorder = "line", OutlineColor = "custom", Line2Color = "custom", Line2OutlineColor = "custom" }

local on
local function Put(save)
	if on == save then return end
	on = save
	local from
	if save == "live" then
		from = live
	elseif save:find("^code%-") then
		from = ns.CodeForTest(save)
	else
		from = ns.ProfileSettings(save)
	end
	for key in pairs(db) do
		if type(key) == "string" and (key:find("^nameLook") or key:find("^plateName") or key:find("^nameService") or key:find("^nameTheme")
			or key:find("^style")) and not key:find("V1$") then db[key] = nil end
	end
	for key, value in pairs(from) do if key ~= "profiles" and key ~= "profile" and key ~= "liveProfile" then db[key] = value end end
	-- (A theme's names are seen with Style's and the page's switches on; "off" has its own off.)
	db.styleGeneral = true
	if save ~= "off" and not savedPath then db.plateNameStyle = true end
	db.handleNames, db.handlePlates = true, true
	if ns.BumpSettings then ns.BumpSettings() end
end

-- An older shared code (written before the update), read as an import reads it.
local CODES = { ["code-own"] = "own-storybook", ["code-follow"] = "follow-" .. tostring(MAIN[2]), ["code-untouched"] = "untouched" }
function ns.CodeForTest(which)
	local data = { format = 1, name = "x", npcWord = "target", defaultsSince = 20261225, settings = {} }
	for key, value in pairs(SAVES[CODES[which]]) do data.settings[key] = value end
	local stand = { Decode = function() return ("x"):rep(20) end, Checksum = function() return ("x"):rep(8) end, Read = function() return data end }
	local was = {}
	for name, fn in pairs(stand) do
		local old, i = Up(ns.ReadSharedProfile, name)
		assert(i, name .. " not found")
		was[i] = old
		debug.setupvalue(ns.ReadSharedProfile, i, fn)
	end
	local info, why = ns.ReadSharedProfile("CINE1:x")
	for i, old in pairs(was) do debug.setupvalue(ns.ReadSharedProfile, i, old) end
	assert(info and info.settings, "the shared code wasn't read: " .. tostring(why))
	local whole = {}
	for key, value in pairs(ns.DEFAULTS) do whole[key] = value end
	for key, value in pairs(info.settings) do whole[key] = value end
	return whole
end

local function Cell(c)
	Put(c.save)
	now = now + 10
	at = WHO[c.who]
	if ns.NameRowsChanged then ns.NameRowsChanged() end
	if ns.ServiceKindsChanged then ns.ServiceKindsChanged() end
	local plate = wow.CreateFrame("Frame")
	local frame = wow.CreateFrame("Button", nil, plate)
	plate.UnitFrame, plate.namePlateUnitToken, frame.unit = frame, UNIT, UNIT
	frame.name = Record(frame:CreateFontString())
	rawset(frame.name, "GetText", function() return "Alysse" end)
	local text = Record(frame:CreateFontString())
	text.nameText = frame.name
	text.size, text.y, text.plate, text.dirty = 1, 0, plate, true
	texts[frame] = text
	ns.PlateNameText = function() return text end
	local lines = {}
	local create = frame.CreateFontString
	rawset(frame, "CreateFontString", function(self, ...)
		local line = Record(create(self, ...))
		line.nameText = text
		lines[#lines + 1] = line
		return line
	end)
	local out = {}
	local row = ns.NameRowOf(frame, UNIT)
	out[#out + 1] = "row=" .. row
	for _, setting in ipairs(settings) do
		if not setting:find("Size$") then
			local value, from = ns.NameLookValue(row, setting)
			out[#out + 1] = setting .. "=" .. N(value) .. (COLORED[setting] == value and from ~= "game" and Rgb(ns.NameLookColor(row, setting)) or "")
		end
	end
	DrawName(text, frame.name, UNIT)
	out[#out + 1] = "drawn=" .. Rgb(text:GetTextColor()) .. " shadow=" .. tostring(text.shadow) .. " dressed="
		.. tostring(text.cineDress and text.cineDress.on or false)
	-- (With its name, and its title alone.)
	for _, share in ipairs({ 1, 0 }) do
		ns.SetPlateGuild(plate, 1, share)
		local shown = {}
		for _, line in ipairs(lines) do
			if line.alphaSet and line.alphaSet > 0.05 and line._text then
				shown[#shown + 1] = tostring(line._text):gsub("|", "!") .. "@" .. table.concat(line.points or {}, "+") .. "#" .. Rgb(line:GetTextColor())
					.. "%" .. N(line.alphaSet)
			end
		end
		out[#out + 1] = (share == 1 and "under=" or "alone=") .. (#shown > 0 and table.concat(shown, " & ") or "none")
	end
	ns.SetPlateGuild(plate, 0, 0)
	texts[frame] = nil
	return (table.concat(out, " "):gsub("%s+", " "))
end

-- (Tools/offline/namethemepick.lua: the same stand-in names, for what's new.)
if rawget(_G, "NAMES_KIT") then
	NAMES_KIT.ns, NAMES_KIT.Cell, NAMES_KIT.WHO_NAMES, NAMES_KIT.Put = ns, Cell, WHO_NAMES, Put
	return
end
local cells = dofile("Tools/offline/matrix.lua").Run({
	name = "names-after",
	fixed = { client = client },
	dims = { { "save", ORDER }, { "who", WHO_NAMES } },
	cell = Cell,
})
local fails = 0
for _, cell in ipairs(cells) do if cell.outcome:find("^error:") then fails = fails + 1 end end
print(fails == 0 and "PASS names-after: no cell errors" or ("FAIL names-after: %d cells error"):format(fails))
-- luacheck: pop
