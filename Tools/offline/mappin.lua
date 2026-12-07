-- Map pin reveal check (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/mappin.lua < /dev/null
-- The game's map pin heard on the minimap ("Map Pin", MAP_PIN) is its own
-- kind, not Other icons: Reveal's Map pin box decides it, and with Shortest
-- Path Forever loaded and guiding a journey, Not for Shortest Path (on to
-- start with) keeps it from bringing the minimap up. Never a quest giver.
-- Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

MAP_PIN = "Map Pin"
GetNumGroupMembers = function() return 0 end
IsInRaid = function() return false end
UnitName = function(unit) return unit == "player" and "Sapo" or nil end
local spfLoaded, spfActive = false, false
C_AddOns = C_AddOns or {}
local oldLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(name)
	if name == "ShortestPathForever" then return spfLoaded end
	return oldLoaded and oldLoaded(name) or false
end
ShortestPathForever = { API = { Active = function() return spfActive end } }

local db = ns.GetDB and ns.GetDB() or ns.db
ns.db = db
local entry = { list = { 0, 0 } } -- (heard in the middle, not at the rim)
local function Reveals() return ns.NameRevealsMinimap("Map Pin", entry) == true end

Check("Map Pin is its own kind", ns.NodeKind("Map Pin") == "mappin", ns.NodeKind("Map Pin"))
Check("defaults: Map pin on", db.minimapRevealMapPin == true and ns.DEFAULTS.minimapRevealMapPin == true)
Check("defaults: Not for Shortest Path on", ns.DEFAULTS.minimapRevealMapPinSkipSPF == true)

db.minimapRevealIcons = false
db.minimapRevealMapPin = true
Check("your pin reveals with Other icons off", Reveals())
db.minimapRevealIcons = true
db.minimapRevealMapPin = false
Check("Map pin off: no reveal, Other icons on", not Reveals())
db.minimapRevealMapPin = true

spfLoaded, spfActive = true, false
Check("SPF loaded, no journey: your pin reveals", Reveals())
spfActive = true
Check("SPF guiding a journey: its pin doesn't reveal", not Reveals())
db.minimapRevealMapPinSkipSPF = false
Check("Not for Shortest Path off: SPF's pin reveals", Reveals())
db.minimapRevealMapPinSkipSPF = true
spfLoaded = false
Check("SPF not loaded: a pin reveals (API left behind ignored)", Reveals())

ShortestPathForever.API.Active = function() error("boom") end
spfLoaded = true
Check("SPF's API erroring: counts as yours", Reveals())

-- Your target's mark, heard by name (the game's hidden Target tracking
-- entry, the user 2026-12-05): its own kind, which reveals nothing, even
-- with Other icons on. Only a name that would be "other": a herb you face
-- stays a herb.
db.minimapRevealIcons = true
local units = { softenemy = "Skeletal Warder", target = "Peacebloom" }
C_Item = C_Item or {}
C_Item.GetItemNameByID = function(id) return id == 2447 and "Peacebloom" or nil end -- (herb names: the server's)
-- (A player as Forever's UnitName gives them: first, last; "First Last" kept whole.)
UnitName = function(unit)
	if unit == "player" then return "Sapo", "Corto" end
	local name = units[unit]
	-- (NPCs whole, "Skeletal Warder"; players split.)
	if name == "Grimtusk Ironhide" then return "Grimtusk", "Ironhide" end
	return name
end
wow.Fire("PLAYER_SOFT_ENEMY_CHANGED")
Check("target: your soft target is its own kind", ns.NodeKind("Skeletal Warder") == "target",
	ns.NodeKind("Skeletal Warder"))
Check("target: doesn't reveal, Other icons on", ns.NameRevealsMinimap("Skeletal Warder", entry) == false)
Check("target: another NPC still Other icons", ns.NodeKind("Kobold Vermin") == "other"
	and ns.NameRevealsMinimap("Kobold Vermin", entry) == true)
Check("target: a herb you target stays a herb", ns.NodeKind("Peacebloom") == "herb", ns.NodeKind("Peacebloom"))
Check("target: the pin you target stays the pin", (function()
	units.target = "Map Pin"
	wow.Fire("PLAYER_TARGET_CHANGED")
	return ns.NodeKind("Map Pin") == "mappin"
end)())
Check("target: a player's mark with a surname", (function()
	units.softenemy = "Grimtusk Ironhide"
	wow.Fire("PLAYER_SOFT_ENEMY_CHANGED")
	return ns.NodeKind("Grimtusk Ironhide") == "target"
end)())
-- (Forever, 2026-12-07: matched on the first word, a stranger sharing your
-- target's first name was "target", and one sharing yours "group".)
Check("target: a stranger sharing its first name isn't", ns.NodeKind("Grimtusk Stonefist") == "other",
	ns.NodeKind("Grimtusk Stonefist"))
wow.Fire("GROUP_ROSTER_UPDATE")
Check("group: you, by your whole name", ns.NodeKind("Sapo Corto") == "group", ns.NodeKind("Sapo Corto"))
Check("group: a stranger sharing your first name isn't", ns.NodeKind("Sapo Verde") == "other",
	ns.NodeKind("Sapo Verde"))
units.softenemy = nil
wow.Fire("PLAYER_SOFT_ENEMY_CHANGED")
Check("target: soft target gone, Other icons again", ns.NodeKind("Skeletal Warder") == "other")
units.target = nil
wow.Fire("PLAYER_TARGET_CHANGED")

-- The cursor sweep (Forever since 2026-11-12: names secret) leaves the pin's
-- dot out as a known spot by the same boxes.
ShortestPathForever.API.Active = function() return spfActive end
spfLoaded, spfActive = false, false
db.minimapRevealMapPin = true
Check("cursor sweep: your pin is a dot (reveals)", ns.MapPinIsKnownDot() == false)
db.minimapRevealMapPin = false
Check("cursor sweep: Map pin off, pin left out", ns.MapPinIsKnownDot() == true)
db.minimapRevealMapPin = true
spfLoaded, spfActive = true, true
Check("cursor sweep: SPF's pin left out", ns.MapPinIsKnownDot() == true)
db.minimapRevealMapPinSkipSPF = false
Check("cursor sweep: Not for Shortest Path off, SPF's pin a dot", ns.MapPinIsKnownDot() == false)
db.minimapRevealMapPinSkipSPF = true

-- Where it is: yards north and west of you, from the world positions.
local function V(x, y) return { x = x, y = y } end
local world = { [1429] = { continent = 0, pin = V(110, 205), you = V(100, 200) },
	[1411] = { continent = 1, you = V(5, 5) } }
local playerMap, pinMap = 1429, 1429
C_Map = C_Map or {}
C_Map.GetUserWaypoint = function() return pinMap and { uiMapID = pinMap, position = "pin" } or nil end
C_Map.GetBestMapForUnit = function() return playerMap end
C_Map.GetPlayerMapPosition = function() return "you" end
C_Map.GetWorldPosFromMapPos = function(map, pos)
	local m = world[map]
	return m.continent, m[pos]
end
local spot = ns.MapPinSpot()
Check("spot: 10 yd north, 5 yd west", spot and spot.north == 10 and spot.west == 5,
	spot and (spot.north .. ", " .. spot.west))
playerMap = 1411
Check("spot: pin on another continent = none", ns.MapPinSpot() == nil)
playerMap, pinMap = 1429, nil
Check("spot: no pin = none", ns.MapPinSpot() == nil)

-- Quest cam's quest givers: other and turn-ins only.
Check("Map Pin isn't Other", ns.NodeKind("Map Pin") ~= "other")
Check("another icon still Other", ns.NodeKind("Flight Master") == "other", ns.NodeKind("Flight Master"))

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
-- luacheck: pop
