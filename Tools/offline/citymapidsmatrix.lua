-- Capitals on retail by the map you're on (Core.lua: ns.IsInCity, ns.CityMapZone; the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-10-city-map-ids.md):
--   python -I Tools/offline/run.py Tools/offline/citymapidsmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/citymapidsmatrix.lua retail --base <ref>
-- The maps as retail 12.1.7 has them (run q6290, Tools/tests/city-capitals.md): each with
-- its kind (3 zone, 4 dungeon, 5 micro, 6 orphan) and parent. The zone's text a capital's
-- name (the gate before any map is read) or not. What's right: a capital's zone map and
-- its floors, Dalaran's (Northrend 125, 126; Broken Isles 626-629) and Oribos's
-- (1670-1673) floors are the city; same-name maps of other use (Stormwind's orphan
-- 1012, WoD's Shattrath 594, Dalaran 501 and 2305) are not.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local MAPS = {
	[13] = { "Eastern Kingdoms", 2, 947 }, [12] = { "Kalimdor", 2, 947 }, [947] = { "Azeroth", 1, 0 },
	[84] = { "Stormwind City", 3, 13 }, [1012] = { "Stormwind City", 6, 13 },
	[127] = { "Crystalsong Forest", 3, 113 }, [113] = { "Northrend", 2, 947 },
	[125] = { "Dalaran", 4, 127 }, [126] = { "Dalaran", 4, 127 },
	[619] = { "Broken Isles", 2, 947 }, [627] = { "Dalaran", 4, 619 }, [628] = { "Dalaran", 4, 619 },
	[501] = { "Dalaran", 4, 13 }, [2305] = { "Dalaran", 4, 947 },
	[1550] = { "The Shadowlands", 2, 946 }, [1670] = { "Oribos", 4, 1550 }, [1671] = { "Oribos", 4, 1550 },
	[572] = { "Draenor", 2, 946 }, [594] = { "Shattrath City", 6, 572 },
	[2112] = { "Valdrakken", 3, 2025 }, [2025] = { "Thaldraszus", 3, 1978 }, [1978] = { "Dragon Isles", 2, 947 },
}
local AREAS = { [1519] = "Stormwind City", [4395] = "Dalaran", [7502] = "Dalaran", [10565] = "Oribos",
	[3703] = "Shattrath City", [13862] = "Valdrakken" }
local mapNow, zoneText = 84, "Stormwind City"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	C_Map = C_Map or {}
	C_Map.GetBestMapForUnit = function() return mapNow end
	C_Map.GetMapInfo = function(id)
		local m = MAPS[id]
		return m and { mapID = id, name = m[1], mapType = m[2], parentMapID = m[3] } or nil
	end
	C_Map.GetAreaInfo = function(id) return AREAS[id] end
	GetRealZoneText = function() return zoneText end
	IsInInstance = function() return false, "none" end
end)

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "city-map-ids",
	fixed = { client = client },
	dims = {
		{ "map", { "84", "1012", "125", "126", "627", "628", "501", "2305", "1670", "1671", "594", "2112" } },
		{ "zone", { "capital", "other" } },
	},
	cell = function(c)
		mapNow = tonumber(c.map)
		local info = MAPS[mapNow]
		zoneText = c.zone == "capital" and info[1] or "Somewhere Else"
		ns.cityNames, ns.cityByMap = nil, {}
		return ns.IsInCity() and "city" or "not"
	end,
	pins = {
		{ "", "not" },
		{ "map=84 zone=capital", "city" }, { "map=2112 zone=capital", "city" },
		{ "map=125 zone=capital", "city" }, { "map=126 zone=capital", "city" },
		{ "map=627 zone=capital", "city" }, { "map=628 zone=capital", "city" },
		{ "map=1670 zone=capital", "city" }, { "map=1671 zone=capital", "city" },
	},
})
-- luacheck: pop
