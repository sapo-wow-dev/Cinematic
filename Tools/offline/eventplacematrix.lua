-- The place (ns.GetPlaceType) by the game's events (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-11-25-event-fact-place.md):
--   python -I Tools/offline/run.py Tools/offline/eventplacematrix.lua [forever|retail] < /dev/null
-- Core.lua's ns.GetPlaceType asked the game where you are (the zone's name
-- against the capitals, IsInInstance, IsResting) every frame something
-- asked, ~21 callers: the rules, the per-place options, cards. The game
-- announces each change (ZONE_CHANGED*, PLAYER_ENTERING_WORLD after a
-- loading screen, PLAYER_UPDATE_RESTING). Each cell: where you start (the
-- open world, a capital, an inn, a dungeon, a raid, a battleground), on a
-- flight path or not, then nothing new or a move (to the open world; from
-- it, into a capital) with the game's events for it. The place right after,
-- still right a while later, and whether the game was asked again with
-- nothing new (polled). Right: the game's place (a capital or an inn: none
-- on a flight path), asked again only after its events.

local client = arg and arg[1] or "forever"
local now = 100
local where, taxi = "world", false
-- (lag: in an instance the zone's name still says the capital you came from,
-- past the settle: WoW Forever's name lags a loading screen (rule
-- forever.zone.stale-name-after-instance; q8012 read "Ironforge" in The Hall
-- of Thanes), and a dungeon can be named like a capital (WoW Forever's City
-- of Dalaran, on the capitals list till 2026-12-10: a player's grouped run
-- there read "city" throughout, as the capital was asked before the instance).)
local lag = false
local reads, counting = 0, false
local function Count() if counting then reads = reads + 1 end end
local INSTANCE = { dungeon = "party", raid = "raid", pvp = "pvp" }
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	GetRealZoneText = function()
		Count()
		return (where == "city" or (lag and INSTANCE[where])) and "Stormwind City" or "Elwynn Forest"
	end
	IsInInstance = function()
		Count()
		local kind = INSTANCE[where]
		return kind ~= nil, kind or "none"
	end
	IsResting = function() Count() return where == "inn" or where == "city" end
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
ns.cityNames = { ["Stormwind City"] = true }
ns.OnTaxi = function() return taxi end
-- The map you're on (ns.IsInCity goes by it since 2026-12-10): Forever's
-- numbers, Stormwind 1453 a zone (logged 2026-12-09). With lag the map says
-- the capital in an instance as well (the worst case, not yet measured).
local MAPS = {
	[1429] = { mapID = 1429, name = "Elwynn Forest", mapType = 3, parentMapID = 1415 },
	[1453] = { mapID = 1453, name = "Stormwind City", mapType = 3, parentMapID = 1415 },
	[9001] = { mapID = 9001, name = "The Mage Quarter", mapType = 5, parentMapID = 1453 },
	[2959] = { mapID = 2959, name = "City of Dalaran", mapType = 4, parentMapID = 1416 },
	[1416] = { mapID = 1416, name = "Alterac Mountains", mapType = 3, parentMapID = 1415 },
	[9002] = { mapID = 9002, name = "The Stockade", mapType = 4, parentMapID = 1453 },
}
local mapNow -- (set by the city-map matrix; nil = by place)
-- luacheck: push ignore 122
C_Map.GetBestMapForUnit = function()
	if mapNow ~= nil then return mapNow or nil end
	if where == "city" or (lag and INSTANCE[where]) then return 1453 end
	return INSTANCE[where] and 2959 or 1429
end
C_Map.GetMapInfo = function(id) return MAPS[id] end
-- luacheck: pop

-- The game's events for a move between two places.
local function Events(from, to)
	local fired = {}
	for _, place in ipairs({ from, to }) do
		local event = (INSTANCE[place] and "PLAYER_ENTERING_WORLD") or (place == "inn" and "PLAYER_UPDATE_RESTING")
			or "ZONE_CHANGED_NEW_AREA"
		if not fired[event] then fired[event] = true wow.Fire(event) end
	end
end
local function Place()
	return tostring(ns.GetPlaceType() or "none")
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "event-place",
	fixed = { client = client },
	dims = {
		{ "start", { "world", "city", "inn", "dungeon", "raid", "pvp" } },
		{ "taxi", { "no", "yes" } },
		{ "change", { "none", "move" } },
		{ "lag", { "no", "yes" } },
	},
	cell = function(c)
		lag = c.lag == "yes"
		-- Where the cell starts, the game's events as you got there.
		Events(where, c.start)
		where, taxi = c.start, c.taxi == "yes"
		Events(c.start, c.start)
		now = now + 1
		Place()
		if c.change == "move" then
			local to = c.start == "world" and "city" or "world"
			where = to
			Events(c.start, to)
		end
		now = now + 0.6 -- (past the settle after an event)
		local after = Place()
		counting, reads = true, 0
		for _ = 1, 3 do
			now = now + 1
			Place()
		end
		counting = false
		local later = Place()
		local want = (where == "world" or ((where == "city" or where == "inn") and taxi)) and "none" or where
		return ("after=%s later=%s right=%s polled=%s"):format(after, later, tostring(after == want and later == want),
			reads > 0 and "yes" or "no")
	end,
	pins = {
		-- (Right: the game's place, none on a flight from a capital or an inn,
		-- asked again only after its events.)
		{ "change=none start=world", "after=none later=none right=true polled=no" },
		{ "change=none start=city taxi=no", "after=city later=city right=true polled=no" },
		{ "change=none start=city taxi=yes", "after=none later=none right=true polled=no" },
		{ "change=none start=inn taxi=no", "after=inn later=inn right=true polled=no" },
		{ "change=none start=inn taxi=yes", "after=none later=none right=true polled=no" },
		{ "change=none start=dungeon", "after=dungeon later=dungeon right=true polled=no" },
		{ "change=none start=raid", "after=raid later=raid right=true polled=no" },
		{ "change=none start=pvp", "after=pvp later=pvp right=true polled=no" },
		{ "change=move", "after=none later=none right=true polled=no" },
		{ "change=move start=world taxi=no", "after=city later=city right=true polled=no" },
		-- (The capital's name lagging into a dungeon, raid or battleground: still
		-- the instance. Was city before 2026-12-10.)
		{ "change=none start=dungeon lag=yes", "after=dungeon later=dungeon right=true polled=no" },
		{ "change=none start=raid lag=yes", "after=raid later=raid right=true polled=no" },
		{ "change=none start=pvp lag=yes", "after=pvp later=pvp right=true polled=no" },
	},
})

-- The capital check itself (ns.IsInCity: the tint asks it every pass, the
-- place on each event). Each cell: where you stand, by the map the game
-- gives or with no map (the zone's name then). City of Dalaran is put on the
-- names list here on purpose: a dungeon named like a capital. Right: a capital
-- only in Stormwind or a room of it, never in an instance, whatever its name.
local SPOTS = {
	-- spot = { where, map, zone name }
	world = { "world", 1429, "Elwynn Forest" },
	city = { "city", 1453, "Stormwind City" },
	cityroom = { "city", 9001, "Stormwind City" },
	dalaran = { "dungeon", 2959, "City of Dalaran" },
	stockade = { "dungeon", 9002, "Stormwind City" },
	laggedin = { "dungeon", 1453, "Stormwind City" },
}
local zoneNow
GetRealZoneText = function() return zoneNow end -- luacheck: ignore 111 121 122
ns.cityNames = { ["Stormwind City"] = true, ["City of Dalaran"] = true }
Matrix.Run({
	name = "city-map",
	fixed = { client = client },
	dims = {
		{ "spot", { "world", "city", "cityroom", "dalaran", "stockade", "laggedin" } },
		{ "map", { "yes", "none" } },
	},
	cell = function(c)
		local spot = SPOTS[c.spot]
		where, lag, zoneNow = spot[1], false, spot[3]
		ns.cityByMap = {}
		mapNow = c.map == "yes" and spot[2] or false
		local first = ns.IsInCity()
		local again = ns.IsInCity() -- (kept per map: the same)
		mapNow = nil
		return ("capital=%s again=%s"):format(tostring(first), tostring(again))
	end,
	pins = {
		{ "", "capital=false again=false" },
		{ "spot=city", "capital=true again=true" },
		{ "spot=cityroom", "capital=true again=true" },
	},
})
