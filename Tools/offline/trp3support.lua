-- Total RP 3 support checks (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/trp3support.lua < /dev/null
--   python -I Tools/offline/run.py Tools/offline/trp3support.lua without < /dev/null
-- With Total RP 3 on for this character (a stand-in TRP3_API: its register,
-- profiles, callback): its two fade rows; the Names grid's TRP3 players row
-- next to Recent allies, off by default; ns.IsTRP3Player's answers (a profile
-- of their own: yes; its default profile or unknown: no), kept per GUID and
-- asked again after its REGISTER_DATA_UPDATED; Effects' per-plate check for
-- the row (friendly players only); and the row ticked keeping friendly
-- players' plates on in CineMode while TRP3 is up.
-- "without": TRP3 not on for this character: no row, no answers.
-- Says PASS or FAIL per check.

local without = arg and arg[1] == "without"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- (On for this character as our files load: it loads after us. Read with no
-- character, as the game's Forever client.)
-- (Loaded only from check 7 on: AddonSupport.lua keeps the game's call as
-- it loads, so it's this one from the start, its answer flipped later.)
local ENABLED, LOADED = { totalRP3 = not without }, {}
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	rawset(C_AddOns, "GetAddOnEnableState", function(name, character)
		if character ~= nil then return 0 end
		return ENABLED[name] and 2 or 0
	end)
	rawset(C_AddOns, "IsAddOnLoadable", function(name) return ENABLED[name] == true end)
	rawset(C_AddOns, "IsAddOnLoaded", function(name) return LOADED[name] == true end)
end)
local db = ns.db

local function GroupAt(key)
	for i, group in ipairs(ns.NAME_GROUPS) do
		if group.key == key then return i, group end
	end
end
local function InList(list, value)
	for _, v in ipairs(list) do if v == value then return true end end
	return false
end

if without then
	Check("without 1 no TRP3 players row", GroupAt("TRP3Players") == nil)
	Check("without 2 not a unit names row", not InList(ns.UNIT_NAME_ROWS, "TRP3Players"))
	Check("without 3 TRP3_NAMES_ON off", ns.TRP3_NAMES_ON == false, tostring(ns.TRP3_NAMES_ON))
	Check("without 4 no answers", ns.IsTRP3Player("nameplate1") == nil)
	Check("without 5 its fade rows still listed (the Addons page lists them, installed or not)", (function()
		local n = 0
		for _, known in ipairs(ns.ADDON_FRAMES) do if known.addon == "totalRP3" then n = n + 1 end end
		return n == 2
	end)())
	print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
	os.exit(fails == 0 and 0 or 1)
end

-- 1-4: the rows.
local at, group = GroupAt("TRP3Players")
local allies = GroupAt("RecentAllies")
Check("1 TRP3 players row, right after Recent allies", at ~= nil and allies ~= nil and at == allies + 1,
	tostring(at) .. " after " .. tostring(allies))
Check("2 its row: names on plates only, a unit row of friendly players, indented", group ~= nil and group.plate
	and group.plateOnly and group.unitRow and group.indent and group.ofKind == "Friends" and #group.cvars == 0)
Check("3 a unit names row", InList(ns.UNIT_NAME_ROWS, "TRP3Players"))
Check("4 off by default (Always and Keep)", db.nameAlwaysTRP3Players == false and db.nameKeepTRP3Players == false,
	tostring(db.nameAlwaysTRP3Players) .. "/" .. tostring(db.nameKeepTRP3Players))
local rows = {}
for _, known in ipairs(ns.ADDON_FRAMES) do
	if known.addon == "totalRP3" then rows[known.key] = known.names and known.names[1] end
end
Check("5 fade rows: its toolbar and its target bar", rows.trp3Toolbar == "TRP3_ToolbarFrame"
	and rows.trp3TargetBar == "TRP3_TargetFrame")

-- 6: before it's loaded, no answers (nothing of its reached).
Check("6 not loaded yet: no answer", ns.IsTRP3Player("nameplate1") == nil)

-- A stand-in Total RP 3: three players by plate. Its register knows Aerin
-- (a profile of her own) and Bram (its default profile, ending "*"); Cole
-- it hasn't heard from yet.
local GUIDS = { nameplate1 = "Player-1-000000A1", nameplate2 = "Player-1-000000B2", nameplate3 = "Player-1-000000C3" }
local IDS = { nameplate1 = "Aerin-Realm", nameplate2 = "Bram-Realm", nameplate3 = "Cole-Realm" }
local characters = { ["Aerin-Realm"] = { profileID = "0123abc" }, ["Bram-Realm"] = { profileID = "0456def*" } }
local asks, callbacks = 0, {}
rawset(_G, "UnitGUID", function(unit) return GUIDS[unit] end)
rawset(_G, "TRP3_Addon", {})
rawset(_G, "TRP3_API", {
	utils = { str = { getUnitID = function(unit) asks = asks + 1 return IDS[unit] end } },
	register = {
		isUnitIDKnown = function(id) return characters[id] ~= nil end,
		getUnitIDProfileID = function(id) return characters[id] and characters[id].profileID end,
	},
	profile = { isDefaultProfile = function(id) return id:sub(-1) == "*" end },
	RegisterCallback = function(_, event, fn) callbacks[event] = fn end,
})
-- (Its plates' subtext update and the two lines it draws: the stand-in's
-- update shows them both, as TRP3 does with its Full title and guild on.)
rawset(_G, "hooksecurefunc", function(target, name, post)
	local original = target[name]
	target[name] = function(...)
		local a, b, c = original(...)
		post(...)
		return a, b, c
	end
end)
local trpPlate = { namePlateUnitToken = "nameplate1", UnitFrame = {} }
trpPlate.UnitFrame.TRP3_Title = CreateFrame("Frame", nil, UIParent)
trpPlate.UnitFrame.TRP3_Guild = CreateFrame("Frame", nil, UIParent)
rawset(_G, "TRP3_BlizzardNamePlates", {
	UpdateNamePlateSubText = function(_, plate)
		plate.UnitFrame.TRP3_Title:Show()
		plate.UnitFrame.TRP3_Guild:Show()
	end,
	UpdateAllNamePlates = function(self) self:UpdateNamePlateSubText(trpPlate) end,
})
LOADED.totalRP3 = true
wow.Fire("ADDON_LOADED", "totalRP3")

Check("7 a profile of their own: yes", ns.IsTRP3Player("nameplate1") == true)
Check("8 its default profile: no", ns.IsTRP3Player("nameplate2") == false)
Check("9 not heard from: no", ns.IsTRP3Player("nameplate3") == false)
local before = asks
for _ = 1, 50 do ns.IsTRP3Player("nameplate1") ns.IsTRP3Player("nameplate3") end
Check("10 kept per GUID: asked once each", asks == before, asks - before .. " more asks")
Check("11 its data-updated callback set", type(callbacks.REGISTER_DATA_UPDATED) == "function")
characters["Cole-Realm"] = { profileID = "0789aaa" }
if callbacks.REGISTER_DATA_UPDATED then callbacks.REGISTER_DATA_UPDATED("Cole-Realm") end
Check("12 after its new data: asked again, now yes", ns.IsTRP3Player("nameplate3") == true)
Check("13 a secret or no GUID: no answer, not kept", ns.IsTRP3Player("nameplate9") == nil)
Check("14 anyone here while it's up", ns.TRP3PlayersHere() == true)

-- 15-16: Effects' per-plate check (InUnitRow, a local: found through
-- the plate functions' upvalues).
local function FindUp(fn, wanted, seen)
	seen = seen or {}
	if type(fn) ~= "function" or seen[fn] then return nil end
	seen[fn] = true
	for i = 1, 200 do
		local name, value = debug.getupvalue(fn, i)
		if not name then break end
		if name == wanted and type(value) == "function" then return value end
		local found = FindUp(value, wanted, seen)
		if found then return found end
	end
end
local InUnitRow
for _, fn in pairs(ns.plates) do
	InUnitRow = FindUp(fn, "InUnitRow")
	if InUnitRow then break end
end
Check("15 found the plates' row check", InUnitRow ~= nil)
if InUnitRow then
	Check("16 a roleplayer's plate counts, a friendly player only", InUnitRow("TRP3Players", "nameplate1", "Friends")
		== true and InUnitRow("TRP3Players", "nameplate2", "Friends") == false
		and InUnitRow("TRP3Players", "nameplate1", "Enemies") == false)
end

-- 17-19: friendly players' plates held on for the row in CineMode
-- (FriendWants), only while it's ticked. The Friendly players row unticked
-- for it, so only this row can hold them.
local function Players()
	ns.plates.friendWants.at = -math.huge
	local _, _, players = ns.plates.FriendWants("World")
	return players, ns.plates.friendWants.trp3
end
for key in pairs(db) do
	if type(key) == "string" and (key:match("^name%a+Friends$") or key:match("^plate%a+Friends$"))
		and db[key] == true then
		db[key] = false
	end
end
-- (The Names page's "follow the game" box for friendly names off: with it on, the game's own
-- UnitNameFriendlyPlayerName holds the row back, Plates/FollowGame.lua HoldsName, and checks
-- 17-18 read false in this stand-in game. They failed since at least 6b647cd1; found 2026-12-16.)
db.followFriendlyNames = false
db.nameAlwaysTRP3Players = false
local off, offWant = Players()
db.nameAlwaysTRP3Players = true
local on, onWant = Players()
Check("17 ticked: the row wants them", onWant == true and offWant == false, tostring(onWant) .. "/" .. tostring(offWant))
Check("18 ticked: friendly players' plates held on", on == true, tostring(on))
Check("19 unticked: not held on", off == false, tostring(off))

-- 20-22: its bars faded by their rows once on (run q6a85: its target bar's
-- row on and hidden, the bar stayed at alpha 1.00). Its two bars made as it
-- makes them (on UIParent), both rows on, a scan, then each row hidden.
local bars = { trp3Toolbar = "TRP3_ToolbarFrame", trp3TargetBar = "TRP3_TargetFrame" }
for _, name in pairs(bars) do
	if not rawget(_G, name) then CreateFrame("Frame", name, UIParent):Show() end
end
db.handleAddonFrames = true -- (the Addons page on, as by default)
db.addonFrames.trp3Toolbar, db.addonFrames.trp3TargetBar = true, true
ns.BuildManagedList()
local function EntryOf(name)
	for _, entry in ipairs(ns.managed) do if entry.name == name then return entry end end
end
local groups = {}
for key, name in pairs(bars) do
	local entry = EntryOf(name)
	groups[key] = entry and entry.group or "not managed"
end
Check("20 each bar managed under its own row", groups.trp3Toolbar == "addon:trp3Toolbar"
	and groups.trp3TargetBar == "addon:trp3TargetBar", groups.trp3Toolbar .. " / " .. groups.trp3TargetBar)
local hidden = {}
for key, name in pairs(bars) do
	-- (Its force key is its group, "addon:<key>", as the addon test's: run
	-- q6a85's probe used the bare key and hid nothing.)
	db.frameForce["addon:" .. key] = "hide"
	ns.RefreshFrameForce()
	local entry = EntryOf(name)
	hidden[key] = entry and ns.FrameForcedTarget(entry, 1) or "not managed"
	db.frameForce["addon:" .. key] = nil
	ns.RefreshFrameForce()
end
Check("21 its toolbar's row hidden: aimed at 0", hidden.trp3Toolbar == 0, tostring(hidden.trp3Toolbar))
Check("22 its target bar's row hidden: aimed at 0", hidden.trp3TargetBar == 0, tostring(hidden.trp3TargetBar))

-- 23-33: the line under a roleplayer's name (nameTRP3FullTitle,
-- nameTRP3Guild): TRP3's Full title and guild, in its colors.
local profiles = {
	["Aerin-Realm"] = { title = "  Blessed by   Elune ", guildName = "The Celestial Order" },
	["Cole-Realm"] = { title = "", guildName = nil },
}
local realGuild, builds = nil, 0
local Player = {}
Player.__index = Player
function Player:GetFullTitle() return self.p and self.p.title end
function Player:GetCustomGuildMembership() return { name = self.p and self.p.guildName } end
rawset(_G, "AddOn_TotalRP3", { Player = { CreateFromCharacterID = function(id)
	builds = builds + 1
	return setmetatable({ p = profiles[id] }, Player)
end } })
rawset(_G, "TRP3_NamePlatesSettings", { CustomizeGuild = true, TooltipFullTitleColor = "ffffffff",
	TooltipGuildNameColor = "ffffd200" })
rawset(_G, "TRP3_NamePlatesUtil", {
	GenerateCroppedTitleText = function(text) return (text:gsub("%s+", " ")) end,
	GenerateCroppedGuildName = function(text) return text end,
})
rawget(_G, "TRP3_API").CreateColorFromHexString = function(hex)
	return { WrapTextInColorCode = function(_, text) return "|c" .. hex .. text .. "|r" end }
end
rawset(_G, "GetGuildInfo", function() return realGuild end)
ns.TRP3PlayersChanged()
Check("23 ticks off: no line of ours", ns.TRP3LineText("nameplate1") == nil)
db.nameTRP3FullTitle = true
Check("24 Full title ticked: its title in its color, spaces tidied",
	ns.TRP3LineText("nameplate1") == "|cffffffffBlessed by Elune|r", tostring(ns.TRP3LineText("nameplate1")))
db.nameTRP3Guild = true
Check("25 both ticked: title, then guild, in their colors",
	ns.TRP3LineText("nameplate1") == "|cffffffffBlessed by Elune|r\n|cffffd200The Celestial Order|r",
	tostring(ns.TRP3LineText("nameplate1")))
db.nameTRP3FullTitle = false
Check("26 only the guild ticked: the guild alone",
	ns.TRP3LineText("nameplate1") == "|cffffd200The Celestial Order|r", tostring(ns.TRP3LineText("nameplate1")))
db.nameTRP3FullTitle = true
Check("27 not a roleplayer: none, so the game's guild line stays",
	ns.TRP3LineText("nameplate2") == nil and ns.TRP3LineText("nameplate9") == nil)
local built = builds
for _ = 1, 100 do ns.TRP3LineText("nameplate1") end
Check("28 kept per player: built once", builds == built, builds - built .. " more builds")
rawget(_G, "TRP3_NamePlatesSettings").TooltipFullTitleColor = "ff00ff00"
Check("29 its colors changed: the line follows",
	(ns.TRP3LineText("nameplate1") or ""):find("|cff00ff00Blessed", 1, true) ~= nil)
-- A roleplayer with no title and no profile guild: the game's guild, late.
ns.TRP3PlayersChanged()
Check("30 nothing to say yet: none", ns.TRP3LineText("nameplate3") == nil)
realGuild = "Real Guild"
wow.Advance = wow.Advance
Check("31 the game's guild is used when the profile has none (asked again after 2 s)",
	(function()
		local now = GetTime()
		rawset(_G, "GetTime", function() return now + 3 end)
		local text = ns.TRP3LineText("nameplate3")
		rawset(_G, "GetTime", function() return now end)
		return text and text:find("Real Guild", 1, true) ~= nil
	end)())
-- 32-33: its own two lines held hidden while ours shows (after its update).
trpPlate.UnitFrame.TRP3_Title:Show() trpPlate.UnitFrame.TRP3_Guild:Show()
rawget(_G, "TRP3_BlizzardNamePlates"):UpdateNamePlateSubText(trpPlate)
Check("32 ticked: its own two lines hidden after its update",
	not trpPlate.UnitFrame.TRP3_Title:IsShown() and not trpPlate.UnitFrame.TRP3_Guild:IsShown())
-- 32b: Forever's plates have no namePlateUnitToken (secret probe q6b2f): the
-- unit is on the unit frame only, and its lines must be held hidden there too.
local foreverPlate = { UnitFrame = { unit = "nameplate1", TRP3_Title = trpPlate.UnitFrame.TRP3_Title,
	TRP3_Guild = trpPlate.UnitFrame.TRP3_Guild } }
foreverPlate.UnitFrame.TRP3_Title:Show() foreverPlate.UnitFrame.TRP3_Guild:Show()
rawget(_G, "TRP3_BlizzardNamePlates"):UpdateNamePlateSubText(foreverPlate)
Check("32b ticked, plate with no namePlateUnitToken (unit on its frame): its two lines hidden",
	not foreverPlate.UnitFrame.TRP3_Title:IsShown() and not foreverPlate.UnitFrame.TRP3_Guild:IsShown())
db.nameTRP3FullTitle, db.nameTRP3Guild = false, false
ns.TRP3LineTicksChanged()
Check("33 ticks off: its lines come back, as with no help from us",
	trpPlate.UnitFrame.TRP3_Title:IsShown() and trpPlate.UnitFrame.TRP3_Guild:IsShown())

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
