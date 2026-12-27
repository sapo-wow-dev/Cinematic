-- A plate's second line (an NPC's title, a player's guild) with Name Style's
-- switches (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-11-25-guild-line-name-style.md):
--   python -I Tools/offline/run.py Tools/offline/guildlinestylematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/guildlinestylematrix.lua forever --base <ref>
-- A stand-in plate of a Baker (title <Baker>, its name hidden: a title shown
-- alone), Name Style's All names set: second line 150% and 50% opacity,
-- Brackets kept, Icons on or off. Enable Style on or off, Name Style's switch
-- on or off, the Names grid's Service NPCs tab on or off (Vendors ticked).
-- Each cell: the line's words (<Baker>, Baker, its icon, or none: an icon asked for, none
-- offline), its opacity (half = ours), its size set (big = ours) and whether
-- the Service NPCs row counts it (kept).
-- The rule (page off = every setting on it off; a tab is a container): Name
-- Style's look only with Enable Style and Name Style on (2026-12-06 to 12-10 Name Style alone); a kind's tick only
-- with its tab on.
local client = arg and arg[1] or "forever"
-- (Recent allies, below: Forever's C_RecentAllies stood in for before the
-- files load, as the game has it then. Retail gets one too: its rows must
-- stay out there anyway, ns.isRetail.)
local ALLY_GUID, STRANGER_GUID, SECRET = "Player-1-0000AAAA", "Player-1-0000BBBB", {}
local allyApi = { asks = 0, list = {} }
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	_G.C_RecentAllies = {
		IsRecentAllyByGUID = function(guid)
			allyApi.asks = allyApi.asks + 1
			return guid == ALLY_GUID
		end,
		GetRecentAllies = function() return allyApi.list end,
	}
	_G.RECENT_ALLY_FONT_COLOR = { r = 0.325, g = 0.788, b = 1 }
end)
local db = ns.db
local RealNameRowOf = ns.NameRowOf
if ns.MapTabContainers then ns.MapTabContainers() end -- (a timer in game)
local TAB = "tabOn:Nameplates:NamesService"

local function Up(fn, wanted)
	for i = 1, 80 do
		local name, value = debug.getupvalue(fn, i)
		if not name then break end
		if name == wanted then return value, i end
	end
end
local function Set(fn, wanted, value)
	local _, at = Up(fn, wanted)
	if at then debug.setupvalue(fn, at, value) end
	return at ~= nil
end
local Refresh = Up(ns.SetPlateGuild, "Refresh")
local LineText = Refresh and Up(Refresh, "LineText")
local ready = LineText and Set(LineText, "IsPlayer", function() return false end)
	and Set(LineText, "PlateTitle", function() return "<Baker>" end)
	and Set(ns.PlateServiceMatch, "PlateTitle", function() return "<Baker>" end)

local unitFrame = wow.CreateFrame("Frame")
local name = unitFrame:CreateFontString()
rawset(name, "GetFont", function() return "Fonts\\FRIZQT__.TTF", 12, "" end)
rawset(name, "GetFontObject", function() return nil end)
rawset(name, "GetShadowOffset", function() return 1, -1 end)
rawset(name, "GetShadowColor", function() return 0, 0, 0, 1 end)
rawset(name, "GetTextColor", function() return 1, 1, 1 end)
rawset(name, "GetScale", function() return 1 end)
local plate = wow.CreateFrame("Frame")
plate.UnitFrame, plate.namePlateUnitToken = unitFrame, "nameplate1"
unitFrame.name = name
ns.PlateNameText = function() return name end
ns.NameRowOf = function() return "all" end
local sized = false
ns.SetPlateNameFont = function(_, _, _, _, scale) sized = scale ~= 1 end
local lineAlpha
local create = unitFrame.CreateFontString
rawset(unitFrame, "CreateFontString", function(self, ...)
	local line = create(self, ...)
	rawset(line, "SetAlpha", function(_, alpha) lineAlpha = alpha end)
	return line
end)

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "guild-line-name-style",
	fixed = { client = client },
	dims = {
		{ "style", { "on", "off" } },
		{ "page", { "on", "off" } },
		{ "icons", { "on", "off" } },
		{ "tab", { "on", "off" } },
	},
	cell = function(c)
		if not ready then return "no stand-in" end
		db.styleGeneral, db.plateNameStyle = c.style == "on", c.page == "on"
		db[ns.NameLookKey("all", "Line2Px")], db[ns.NameLookKey("all", "Line2Alpha")] = 30, 0.5 -- (30 px of a 20 px name: 150%, as the old Line2Size 1.5)
		db.nameServiceBrackets, db.nameServiceBracketsWithName, db.nameServiceIcons = true, false, c.icons == "on"
		db.handleNames, db[TAB], db.nameServiceVendor = true, c.tab == "on", true
		if ns.ServiceKindsChanged then ns.ServiceKindsChanged() end
		sized, lineAlpha = false, nil
		ns.SetPlateGuild(plate, 1, 0)
		local line = ns.PlateLine2Text(plate)
		local words = line and (tostring(line._text):find("^|[AT]") and "icon" or line._text) or "none"
		local kept = ns.PlateServiceMatch(plate, "nameplate1") and "yes" or "no"
		local out = ("line=%s alpha=%s size=%s kept=%s"):format(words,
			line and (lineAlpha and lineAlpha < 0.9 and "half" or "full") or "-", line and (sized and "big" or "usual") or "-",
			kept)
		ns.SetPlateGuild(plate, 0, 0)
		db.styleGeneral, db.plateNameStyle, db[TAB] = true, true, true
		db[ns.NameLookKey("all", "Line2Px")], db[ns.NameLookKey("all", "Line2Alpha")] = nil, nil
		db.nameServiceBrackets, db.nameServiceBracketsWithName, db.nameServiceIcons = false, true, false
		return out
	end,
	pins = {
		-- (Name Style off: the game's look, no brackets (their default), no icons.)
		{ "tab=on", "line=Baker alpha=full size=usual kept=yes" },
		{ "tab=off", "line=Baker alpha=full size=usual kept=no" },
		-- (Name Style on with Enable Style on: its look. A Style page again since
		-- 2026-12-10 (Tools/audits/2026-12-10-name-style-back-in-style.md);
		-- 2026-12-06 to 12-10 page=on alone, and again since 2026-12-25, OK'd by the user:
		-- Tools/audits/2026-12-25-style-only-the-games-frames.md.)
		{ "page=on icons=off tab=on", "line=<Baker> alpha=half size=big kept=yes" },
		{ "page=on icons=off tab=off", "line=<Baker> alpha=half size=big kept=no" },
		-- (Icons on: a Vendor's icon; with its kind off (the tab), none: the name alone.)
		{ "page=on icons=on tab=on", "line=icon alpha=half size=big kept=yes" },
		{ "page=on icons=on tab=off", "line=none alpha=- size=- kept=no" },
	},
})

-- Recent allies (WoW Forever, 2026-12-03, Tools/recent-allies-plan.md): a
-- friendly player plate who's an ally, a stranger, an ally in your group,
-- one whose GUID is secret; no Name Style row edited or one edited; the rows
-- above (Friendly players, Default) in class colors or not. Each cell: the
-- row the name goes by, its color (hex, or class), how often the game was
-- asked whether it's an ally and how often its kind was worked out over two
-- draws (1: kept).
-- Retail: no Recent allies row anywhere.
ns.NameRowOf = RealNameRowOf
local realPlateKind = ns.PlateKind
local kinds = 0
local GUIDS = { ally = ALLY_GUID, stranger = STRANGER_GUID, groupally = ALLY_GUID, secret = SECRET }
local function Hex(c) return ("%02x%02x%02x"):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5),
	math.floor(c[3] * 255 + 0.5)) end
local EDIT = ns.NameLookKey("Enemies", "Size")
local results = {}
results[#results + 1] = Matrix.Run({
	name = "recent-allies-look",
	fixed = { client = client },
	dims = {
		{ "who", { "ally", "stranger", "groupally", "secret" } },
		{ "rows", { "none", "edited" } },
		{ "parents", { "plain", "class" } },
	},
	cell = function(c)
		ns.PlateKind = function() kinds = kinds + 1 return "Friends" end
		_G.UnitGUID = function() return GUIDS[c.who] end
		_G.issecretvalue = function(value) return value == SECRET end
		_G.UnitPlayerOrPetInParty = function() return c.who == "groupally" end
		_G.UnitPlayerOrPetInRaid = function() return false end
		_G.UnitIsUnit = function() return false end
		db[EDIT] = c.rows == "edited" and 1.2 or nil
		-- (Default's Color by in class colors; Friendly players' too once rows
		-- are edited: a row's own setting is an edit.)
		local classKeys = { ns.NameLookKey("all", "Colour") }
		if c.rows == "edited" then classKeys[2] = ns.NameLookKey("Friends", "Colour") end
		for _, key in ipairs(classKeys) do db[key] = c.parents == "class" and "class" or nil end
		ns.NameRowsChanged()
		ns.RecentAlliesChanged()
		allyApi.asks, kinds = 0, 0
		local frame = wow.CreateFrame("Frame")
		local row = ns.NameRowOf(frame, "nameplate2")
		ns.NameRowOf(frame, "nameplate2")
		local color
		local friends = ns.NameLookValue(row, "Friends")
		if ns.NameLookValue(row, "Colour") == "class" or friends == "class" then
			color = "class"
		else
			color = Hex(ns.PLATE_FRIEND_COLOURS[friends] or { 0, 0, 0 })
		end
		local out = ("row=%s color=%s asks=%d kinds=%d"):format(row, color, allyApi.asks, kinds)
		db[EDIT] = nil
		for _, key in ipairs(classKeys) do db[key] = nil end
		ns.NameRowsChanged()
		ns.PlateKind, _G.issecretvalue = realPlateKind, nil
		return out
	end,
	pins = client == "retail" and {
		{ "rows=none parents=plain", "row=all color=6666ff asks=0 kinds=0" },
		{ "rows=none parents=class", "row=all color=class asks=0 kinds=0" },
		{ "rows=edited parents=plain", "row=Friends color=6666ff asks=0 kinds=1" },
		{ "rows=edited parents=class", "row=Friends color=class asks=0 kinds=1" },
		{ "who=groupally rows=edited parents=plain", "row=GroupMembers color=6666ff asks=0 kinds=1" },
		{ "who=groupally rows=edited parents=class", "row=GroupMembers color=class asks=0 kinds=1" },
		{ "who=secret rows=edited parents=plain", "row=Friends color=6666ff asks=0 kinds=1" },
		{ "who=secret rows=edited parents=class", "row=Friends color=class asks=0 kinds=1" },
	} or {
		-- (An ally: its own row, the game's light blue, whatever the rows above
		-- say; asked once, kept.)
		{ "who=ally", "row=RecentAllies color=53c9ff asks=1 kinds=1" },
		-- (A stranger: as before (All names', or Friendly players' once a row is
		-- edited); asked once, kept.)
		{ "who=stranger rows=none parents=plain", "row=all color=6666ff asks=1 kinds=1" },
		{ "who=stranger rows=none parents=class", "row=all color=class asks=1 kinds=1" },
		{ "who=stranger rows=edited parents=plain", "row=Friends color=6666ff asks=1 kinds=1" },
		{ "who=stranger rows=edited parents=class", "row=Friends color=class asks=1 kinds=1" },
		-- (An ally in your group: a group member, never asked.)
		{ "who=groupally rows=none parents=plain", "row=all color=6666ff asks=0 kinds=1" },
		{ "who=groupally rows=none parents=class", "row=all color=class asks=0 kinds=1" },
		{ "who=groupally rows=edited parents=plain", "row=GroupMembers color=6666ff asks=0 kinds=1" },
		{ "who=groupally rows=edited parents=class", "row=GroupMembers color=class asks=0 kinds=1" },
		-- (A secret GUID: Friendly players' (or All names'), not kept: asked again.)
		{ "who=secret rows=none parents=plain", "row=all color=6666ff asks=0 kinds=2" },
		{ "who=secret rows=none parents=class", "row=all color=class asks=0 kinds=2" },
		{ "who=secret rows=edited parents=plain", "row=Friends color=6666ff asks=0 kinds=2" },
		{ "who=secret rows=edited parents=class", "row=Friends color=class asks=0 kinds=2" },
	},
})

-- The Names grid's Recent allies row (Show in): friendly player plates on in
-- CineMode only while an online ally is in your zone (the stand-in's zone:
-- Elwynn Forest), its Always ticked (the default) or not. Nothing else asks
-- for friendly player plates here. hidden: an ally whose location isn't shared.
local LISTS = {
	here = { { stateData = { isOnline = true, currentLocation = "Elwynn Forest" } } },
	elsewhere = { { stateData = { isOnline = true, currentLocation = "Burning Steppes" } } },
	offline = { { stateData = { isOnline = false, currentLocation = "Offline" } } },
	hidden = { { stateData = { isOnline = true } } },
	none = {},
}
results[#results + 1] = Matrix.Run({
	name = "recent-allies-showin",
	fixed = { client = client },
	dims = {
		{ "ally", { "here", "elsewhere", "offline", "hidden", "none" } },
		{ "ticked", { "yes", "no" } },
	},
	cell = function(c)
		allyApi.list = LISTS[c.ally]
		db.nameAlwaysRecentAllies = c.ticked == "yes"
		ns.RecentAlliesChanged()
		ns.plates.friendWants.at = -math.huge
		-- (Every other row's want off: the stand-in profile's own rows ask for
		-- friendly player plates already.)
		local Wanted = ns.plates.FriendRowWanted
		ns.plates.FriendRowWanted = function(rows, ...)
			if rows == ns.plates.FRIEND_ROWS.allies then return Wanted(rows, ...) end
			return false
		end
		local ok, _, _, players = pcall(ns.plates.FriendWants, nil)
		ns.plates.FriendRowWanted = Wanted
		if not ok then error(_) end
		local out = ("plates=%s"):format(players and "on" or "off")
		db.nameAlwaysRecentAllies = true
		allyApi.list = {}
		return out
	end,
	pins = client == "retail" and { { "", "plates=off" } } or {
		{ "", "plates=off" },
		{ "ally=here ticked=yes", "plates=on" },
		{ "ally=hidden ticked=yes", "plates=on" },
	},
})

-- The rows on each page: on Forever Name Style's and the Names grid's, the
-- Names grid's unit rows; none on retail.
local function Has(list, key)
	for _, each in ipairs(list or {}) do
		if (type(each) == "table" and each.key or each) == key then return true end
	end
	return false
end
local rowsOut = ("look=%s names=%s unitnames=%s default=%s"):format(tostring(Has(ns.NAME_ROWS, "RecentAllies")),
	tostring(Has(ns.NAME_GROUPS, "RecentAllies")), tostring(Has(ns.UNIT_NAME_ROWS, "RecentAllies")),
	tostring(ns.DEFAULTS.nameAlwaysRecentAllies))
local rowsWant = client == "retail" and "look=false names=false unitnames=false default=true"
	or "look=true names=true unitnames=true default=true"
print(("%s recent-allies-rows | client=%s: %s%s"):format(rowsOut == rowsWant and "PASS" or "FAIL", client, rowsOut,
	rowsOut == rowsWant and "" or (" (pinned: " .. rowsWant .. ")")))
local fails = rowsOut == rowsWant and 0 or 1
for _, cells in ipairs(results) do fails = fails + (cells.fails or 0) end
print(fails == 0 and "ALL PASS (recent allies)" or ("FAILS (recent allies): " .. fails))
