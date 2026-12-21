-- The game's path lengths (Camera/FlightData.lua, ns.EstimateFlightSeconds) against the flights
-- timed on Forever, each through its stops:
--   python -I Tools/offline/run.py Tools/offline/flightlengths.lua < /dev/null
-- The stops are the direct path, else the chain the map lists (Lakeshire's) or the shortest one.
-- Sentinel Hill to Ironforge misses by 15% (it flew longer than the two paths together: other stops,
-- not seen); the rest must be within 3%.
-- Run after Tools/flight-data.py. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 631
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- { timed seconds, { node ids flown through } }
local ROUTES = {
	{ 357.2, { 5, 2, 6 } }, -- Lakeshire to Ironforge, the stops as the map listed them (qec69)
	{ 153.4, { 28, 33 } }, -- Astranaar, Ashenvale to Stonetalon Peak, Stonetalon Mountains
	{ 148.1, { 28, 64 } }, -- Astranaar, Ashenvale to Talrendis Point, Azshara
	{ 175.9, { 26, 28 } }, -- Auberdine, Darkshore to Astranaar, Ashenvale
	{ 84.5, { 26, 27 } }, -- Auberdine, Darkshore to Rut'theran Village, Teldrassil
	{ 361.6, { 19, 12, 5, 3276 } }, -- Booty Bay, Stranglethorn to Farholde Keep, Riverglades
	{ 59.7, { 12, 5 } }, -- Darkshire, Duskwood to Lakeshire, Redridge
	{ 93.2, { 12, 4 } }, -- Darkshire, Duskwood to Sentinel Hill, Westfall
	{ 87.8, { 12, 2 } }, -- Darkshire, Duskwood to Stormwind, Elwynn
	{ 358.0, { 3276, 5, 12, 19 } }, -- Farholde Keep, Riverglades to Booty Bay, Stranglethorn
	{ 499.3, { 41, 37, 33, 28 } }, -- Feathermoon, Feralas to Astranaar, Ashenvale
	{ 273.9, { 6, 2, 4 } }, -- Ironforge, Dun Morogh to Sentinel Hill, Westfall
	{ 264.7, { 6, 14 } }, -- Ironforge, Dun Morogh to Southshore, Hillsbrad
	{ 210.3, { 6, 2 } }, -- Ironforge, Dun Morogh to Stormwind, Elwynn
	{ 101.3, { 6, 8 } }, -- Ironforge, Dun Morogh to Thelsamar, Loch Modan
	{ 60.9, { 5, 12 } }, -- Lakeshire, Redridge to Darkshire, Duskwood
	{ 133.5, { 5, 4 } }, -- Lakeshire, Redridge to Sentinel Hill, Westfall
	{ 112.8, { 5, 2 } }, -- Lakeshire, Redridge to Stormwind, Elwynn
	{ 415.6, { 5, 2, 6, 8 } }, -- Lakeshire, Redridge to Thelsamar, Loch Modan
	{ 113.1, { 7, 16 } }, -- Menethil Harbor, Wetlands to Refuge Pointe, Arathi
	{ 260.1, { 7, 6, 2 } }, -- Menethil Harbor, Wetlands to Stormwind, Elwynn
	{ 141.8, { 49, 26 } }, -- Moonglade to Auberdine, Darkshore
	{ 260.8, { 27, 26, 28 } }, -- Rut'theran Village, Teldrassil to Astranaar, Ashenvale
	{ 85.5, { 27, 26 } }, -- Rut'theran Village, Teldrassil to Auberdine, Darkshore
	{ 376.0, { 27, 26, 37 } }, -- Rut'theran Village, Teldrassil to Nijel's Point, Desolace
	{ 384.4, { 27, 26, 64 } }, -- Rut'theran Village, Teldrassil to Talrendis Point, Azshara
	{ 96.7, { 4, 12 } }, -- Sentinel Hill, Westfall to Darkshire, Duskwood
	{ 366.0, { 4, 2, 6 } }, -- Sentinel Hill, Westfall to Ironforge, Dun Morogh
	{ 129.8, { 4, 5 } }, -- Sentinel Hill, Westfall to Lakeshire, Redridge
	{ 81.5, { 4, 2 } }, -- Sentinel Hill, Westfall to Stormwind, Elwynn
	{ 468.3, { 14, 6, 2, 12 } }, -- Southshore, Hillsbrad to Darkshire, Duskwood
	{ 205.9, { 14, 6 } }, -- Southshore, Hillsbrad to Ironforge, Dun Morogh
	{ 110.3, { 14, 7 } }, -- Southshore, Hillsbrad to Menethil Harbor, Wetlands
	{ 74.1, { 14, 16 } }, -- Southshore, Hillsbrad to Refuge Pointe, Arathi
	{ 244.4, { 2, 19 } }, -- Stormwind, Elwynn to Booty Bay, Stranglethorn
	{ 116.6, { 2, 12 } }, -- Stormwind, Elwynn to Darkshire, Duskwood
	{ 244.3, { 2, 5, 3276 } }, -- Stormwind, Elwynn to Farholde Keep, Riverglades
	{ 258.8, { 2, 6 } }, -- Stormwind, Elwynn to Ironforge, Dun Morogh
	{ 113.2, { 2, 5 } }, -- Stormwind, Elwynn to Lakeshire, Redridge
	{ 342.8, { 2, 6, 7 } }, -- Stormwind, Elwynn to Menethil Harbor, Wetlands
	{ 78.4, { 2, 4 } }, -- Stormwind, Elwynn to Sentinel Hill, Westfall
	{ 152.8, { 64, 28 } }, -- Talrendis Point, Azshara to Astranaar, Ashenvale
	{ 109.1, { 8, 6 } }, -- Thelsamar, Loch Modan to Ironforge, Dun Morogh
}
local OFF = { ["4>6"] = true }

local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
local stops
GetTaxiMapID = function() return 1463 end
GetNumRoutes = function() return #stops - 1 end
TaxiGetNodeSlot = function(_, hop, source) return source and hop or hop + 1 end
C_TaxiMap = { GetAllTaxiNodes = function()
	local out = {}
	for i, id in ipairs(stops) do out[i] = { slotIndex = i, nodeID = id } end
	return out
end }

local within, worst, off = 0, 0, 0
for _, route in ipairs(ROUTES) do
	local timed = route[1]
	stops = route[2]
	local seconds, fromPath = ns.EstimateFlightSeconds(#stops)
	local key = stops[1] .. ">" .. stops[#stops]
	local err = seconds and fromPath and (seconds - timed) / timed
	if OFF[key] then
		off = off + 1
	elseif not err or math.abs(err) > 0.03 then
		Check(key .. " within 3%", false, ("%s s against %.1f"):format(tostring(seconds), timed))
	else
		within, worst = within + 1, math.max(worst, math.abs(err))
	end
end
Check("routes within 3% of the timed flight", within == #ROUTES - off and within >= 42,
	("%d of %d, worst %.1f%%"):format(within, #ROUTES, worst * 100))

-- Retail (build 12.1.7.71586), the flights Dev/FlightLogger.lua and the test recorded.
local RETAIL = {
	{ 61.1, { 3134, 3133 } }, -- Tranquillien to Fairbreeze
	{ 411.8, { 3133, 3134, 68, 383, 384, 670 } }, -- Fairbreeze to Strahnbrad
	{ 100.6, { 670, 13, 667, 668 } }, -- Strahnbrad to Southpoint Gate
	{ 101.1, { 1537, 56, 599 } }, -- Shattered Landing to Bogpaddle
	{ 819.3, { 599, 70, 21, 635, 68, 3134, 3133, 3131 } }, -- Bogpaddle to Sanctum of Light
	{ 88.6, { 3131, 3133, 3134 } }, -- Sanctum of Light to Tranquillien
	{ 89.2, { 3134, 3133, 3131 } }, -- Tranquillien to Sanctum of Light
	{ 166.1, { 3134, 3128, 3129 } }, -- Tranquillien to Shadebasin Watch
}
ns = dofile("Tools/offline/load.lua")("retail", "CinematicDev.toc")
for _, route in ipairs(RETAIL) do
	stops = route[2]
	local seconds = ns.EstimateFlightSeconds(#stops)
	Check(("retail %d>%d within 4.5%%"):format(stops[1], stops[#stops]),
		seconds and math.abs(seconds - route[1]) / route[1] <= 0.045,
		("%.1f s against %.1f"):format(seconds or 0, route[1]))
end
print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
