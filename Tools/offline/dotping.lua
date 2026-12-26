-- Ping the dot it finds by kind (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/dotping.lua < /dev/null
-- 2026-12-01: the box (minimapNodePing) became ticks per kind of dot
-- (minimapDotPing: ore, herb, treasure, unknown). Checks: the update from the
-- box (unticked = none ticked; ticked or never set = the default, ore and herbs),
-- in saved profile copies and reset points too, once; a new install keeps the
-- default; NodeSweep.lua's cursor.DotKinds for named, two-name, unnamed and
-- three-node dots with one, two and no tracking on; PingWanted against the
-- ticks; Mark pings only for a ticked kind. Says PASS or FAIL per check.
-- (Optional first argument: another .toc, for older code.)
-- luacheck: push ignore 111 112 113
CinematicDB = {
	profile = "Cinema", liveProfile = "Cinema", handleMinimap = true, plateNameFriendsV2 = true,
	minimapNodePing = false,
	profiles = { Off = { minimapNodePing = false }, On = { minimapNodePing = true },
		Wrapped = { settings = { minimapNodePing = false } }, Set = { minimapNodePing = false, minimapDotPing = "herb" } },
	profileResetPoints = { Cinema = { minimapNodePing = false } },
}
-- luacheck: pop
-- (As WoW Forever's game from 70862 on: the minimap's pretend mouse unanswered,
-- so the cursor sweep, Nearby Dots, NodeSweep.lua NO_ANSWER_FROM; and what
-- the cursor sweep and the quest reveal need, for the page built so.)
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	-- luacheck: push ignore 111 112 113 121 122
	GetBuildInfo = function() return "1.60.1", "71139", "", 16001 end
	C_QuestLog = C_QuestLog or {}
	C_QuestLog.GetQuestsOnMap = C_QuestLog.GetQuestsOnMap or function() return {} end
	C_Map = C_Map or {}
	C_Map.GetWorldPosFromMapPos = C_Map.GetWorldPosFromMapPos or function() return nil end
	Minimap.AdjustPointsOffset = Minimap.AdjustPointsOffset or function() end
	Minimap.SetIconScale = Minimap.SetIconScale or function() end
	-- luacheck: pop
end)

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- The update from the box.
local db = ns.db
Check("the default: ore and herbs", ns.DEFAULTS.minimapDotPing == "ore,herb",
	tostring(ns.DEFAULTS.minimapDotPing))
Check("no minimapNodePing default left", ns.DEFAULTS.minimapNodePing == nil)
Check("box unticked: none ticked", db.minimapDotPing == "", tostring(db.minimapDotPing))
Check("...in a saved profile copy", db.profiles.Off.minimapDotPing == "", tostring(db.profiles.Off.minimapDotPing))
Check("...in a wrapped copy", db.profiles.Wrapped.settings.minimapDotPing == "",
	tostring(db.profiles.Wrapped.settings.minimapDotPing))
Check("...in a reset point", db.profileResetPoints.Cinema.minimapDotPing == "",
	tostring(db.profileResetPoints.Cinema.minimapDotPing))
Check("box ticked: left unset (the default, ore and herbs)", db.profiles.On.minimapDotPing == nil,
	tostring(db.profiles.On.minimapDotPing))
Check("ticks set already: kept", db.profiles.Set.minimapDotPing == "herb", tostring(db.profiles.Set.minimapDotPing))
Check("the update marked done", db.dotPingKindsV1 == true)
db.minimapDotPing = "ore"
ns.RunMigrations()
Check("set after the update: stays", db.minimapDotPing == "ore", tostring(db.minimapDotPing))
local fresh, newInstall, realDb = { minimapNodePing = false }, ns.newInstall, ns.db
ns.newInstall, ns.db = true, fresh
ns.RunMigrations()
ns.db, ns.newInstall = realDb, newInstall
Check("new install: left at the default", fresh.minimapDotPing == nil and fresh.dotPingKindsV1 == true,
	tostring(fresh.minimapDotPing))

-- Which kinds a dot is.
Check("NodeSweep's DotKinds is there", type(ns.DotKinds) == "function" and type(ns.DotPingWanted) == "function")
if type(ns.DotKinds) ~= "function" then
	print(fails .. " FAIL")
	os.exit(1)
end
local DOT = ns.CURSOR_DOT_NAMES.dot
local SPELL = { ore = 2580, herb = 2383, treasure = 2481 }
local tracking = {}
-- luacheck: push ignore 111 112 113 121 122
C_Minimap = C_Minimap or {}
C_Minimap.GetNumTrackingTypes = function() return #tracking end
C_Minimap.GetTrackingInfo = function(i) return { spellID = SPELL[tracking[i]], active = true } end
-- luacheck: pop
local function Kinds(set)
	local list = {}
	for kind in pairs(set) do list[#list + 1] = kind end
	table.sort(list)
	return table.concat(list, ",")
end
local function Fit(...)
	local fit = {}
	for _, kind in ipairs({ ... }) do fit[#fit + 1] = { name = "x", kind = kind } end
	return { fits = { fit } }
end
local CASES = {
	-- { what, tracking, name, result, kinds wanted }
	{ "named ore", {}, DOT, Fit("ore"), "ore" },
	{ "named herb, tracking ore", { "ore" }, DOT, Fit("herb"), "herb" },
	{ "chest", {}, DOT, Fit("treasure"), "treasure" },
	{ "two nodes ore + herb", {}, DOT, Fit("ore", "herb"), "herb,ore" },
	{ "two fits (or)", {}, DOT, { fits = { { { kind = "ore" } }, { { kind = "herb" } } } }, "herb,ore" },
	{ "no name, tracking herbs", { "herb" }, DOT, nil, "herb" },
	{ "no name, tracking none", {}, DOT, nil, "unknown" },
	{ "no name, tracking two", { "ore", "herb" }, DOT, nil, "unknown" },
	-- (Read but no name fits: "unknown", not the kind you track. A quest
	-- giver's "!" is heard so and was pinged as herbs, the user 2026-12-07.)
	{ "no name fits, tracking ore", { "ore" }, DOT, { fits = {} }, "unknown" },
	{ "no name fits, tracking herbs", { "herb" }, DOT, { fits = {}, w = 1329.65, h = 140.48 }, "unknown" },
	{ "three nodes, tracking herbs", { "herb" }, DOT, { fits = {}, many = 3 }, "unknown" },
	-- (Since 3b392ae2 a tall tooltip isn't "3 nodes": a dot it can't name.)
	{ "three nodes, tracking two", { "ore", "herb" }, DOT, { fits = {}, many = 3 }, "unknown" },
	{ "three nodes, tracking none", {}, DOT, { fits = {}, many = 3 }, "unknown" },
	-- (A plain name, ns.NodeKind's: not offline, it reads the quest log.)
}
for _, case in ipairs(CASES) do
	tracking = case[2]
	local got = Kinds(ns.DotKinds(case[3], case[4]))
	Check("kinds: " .. case[1], got == case[5], got)
end
tracking = {}

-- The ticks.
for _, case in ipairs({
	{ "", { ore = true }, false }, { "herb", { ore = true }, false }, { "herb", { herb = true }, true },
	{ "herb", { ore = true, herb = true }, true }, { "ore,treasure", { treasure = true }, true },
	{ "unknown", { unknown = true }, true }, { "ore,herb,treasure", { unknown = true }, false },
}) do
	db.minimapDotPing = case[1]
	local got = ns.DotPingWanted(case[2])
	Check(("ticked %q, dot %s: ping %s"):format(case[1], Kinds(case[2]), tostring(case[3])), got == case[3], tostring(got))
end

-- Mark: pings only a ticked kind.
local pinged = 0
-- luacheck: push ignore 112 122
Minimap.PingLocation = function() pinged = pinged + 1 end
-- luacheck: pop
db.minimapDotPing = "herb"
local last = ns.DotMarkTry(DOT, Fit("ore"))
Check("Mark: an ore find with herbs ticked doesn't ping", pinged == 0 and last.pinged == false, pinged)
last = ns.DotMarkTry(DOT, Fit("herb"))
Check("Mark: a herb find pings", pinged == 1 and last.pinged == true and last.kinds == "herb", pinged)
-- A quest giver's "!" as the log heard it (2026-12-07 11:26:16: width 1329.65,
-- height 140.48, 0 fits), Find Herbs on, ore and herbs ticked: no ping.
tracking = { "herb" }
db.minimapDotPing = "ore,herb"
last = ns.DotMarkTry(DOT, { fits = {}, w = 1329.65, h = 140.48 })
Check("Mark: a dot no name fits (a quest giver's !) doesn't ping, herbs tracked",
	pinged == 1 and last.pinged == false and last.kinds == "unknown", last.kinds)
tracking = {}

-- The Minimap page as WoW Forever builds it (the cursor sweep): Nearby Dots, a line of its own with its chips, each
-- found by /cine find.
Check("built as the cursor sweep's client", not ns.CanSweepMinimap() and ns.CanRevealQuestsOnly()
	and ns.CanCursorSweepMinimap())
db.minimapDotPing, db.minimapNodesByCursor = "ore,herb,treasure,unknown", true
for _, entry in ipairs(ns.lazySettingsPages) do if entry.name == "HUD:minimap" then entry.Make("dotping test") end end
local P = ns.showPages["HUD:minimap"]
P.MakeAll()
local dots = P.lineOf.dots
Check("a Nearby Dots line", dots ~= nil)
if dots then
	local ping
	for _, field in ipairs(dots.event.fields) do
		if field.records and field.records[1] == "minimapDotPing" then ping = field.items end
	end
	Check("Ping the dot it finds: a chip per kind", ping ~= nil and #ping == 4)
	ping[2].click(false)
	Check("ping: Herbs off saves the rest", db.minimapDotPing == "ore,treasure,unknown", db.minimapDotPing)
	Check("ping: and reads so", not ping[2].on() and ping[1].on())
	ping[2].click(true)
	Check("ping: Herbs on again", db.minimapDotPing == "ore,herb,treasure,unknown", db.minimapDotPing)
	ns.ShowRow.SetEvent(dots.event, false)
	Check("Nearby Dots off: saved, its kinds kept", db.minimapNodesByCursor == false and db.minimapDotPing == "ore,herb,treasure,unknown")
	ns.ShowRow.SetEvent(dots.event, true)
	Check("Nearby Dots on again", db.minimapNodesByCursor == true)
end
if ns.FindEntryOf then
	for _, key in ipairs({ "minimapNodesByCursor", "minimapRevealTurnIns", "minimapRevealAreas",
		"minimapRevealMapPin", "minimapDotSwitch", "minimapRevealParts", "minimapDotUnknown",
		"row:" .. ns.MINIMAP_REVEAL_ROW, "row:" .. ns.MINIMAP_DOTS_ROW }) do
		local entry = ns.FindEntryOf(key)
		Check("/cine find " .. key .. " finds it", entry ~= nil and entry.edges ~= nil)
	end
end
if ns.SettingIds then
	local with = ns.SettingIds()
	local listed = table.concat(with, "\n")
	for _, key in ipairs({ "minimapDotUnknown", "minimapRevealTurnIns", "row:" .. ns.MINIMAP_DOTS_ROW }) do
		Check("setting ids list " .. key, listed:find(key .. " |", 1, true) ~= nil)
	end
end

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
