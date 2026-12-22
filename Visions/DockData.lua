-- Written by Tools/dock-data.py from WoW Forever's own TaxiPath and TaxiPathNode tables
-- (build 1.60.1.71542). Don't edit by hand. Read by BoatRide.lua.
-- Every transport path that waits: [path id] = the berths it stops at, in order, each
-- { map continent, x, y, wait seconds } with x, y as UnitPosition's first two numbers.
local _, ns = ...
if not ns.isForever then return end
ns.BOAT_DOCKS = {
	[241] = { {1,-1006,-3842,60}, {0,-14278,583,60} }, -- from node 34 to node 35
	[285] = { {0,-12464,232,60}, {1,1361,-4631,60} }, -- from node 47 to node 35
	[292] = { {0,-3905,-586,60}, {1,-4016,-4741,60} }, -- from node 50 to node 36
	[293] = { {1,8532,1024,60}, {1,6594,760,60} }, -- from node 51 to node 50
	[295] = { {0,-3709,-575,60}, {1,6406,823,60} }, -- from node 50 to node 51
	[301] = { {0,-12407,212,60}, {0,2063,235,60} }, -- from node 35 to node 20
	[302] = { {1,1318,-4658,60}, {0,2062,293,60} }, -- from node 35 to node 24
	[303] = { {1,-4197,3287,30}, {1,-4348,2444,60}, {1,-4197,3287,30} }, -- from node 54 to node 24
	[436] = { {0,3133,-3434,60} }, -- from node 78 to node 24
	[11167] = { {0,-3709,-575,60}, {0,-1103,-555,60}, {1,6406,823,60} }, -- from node 0 to node 0
	[11391] = { {1,-6933,-4951,60}, {0,-8232,-5801,60} }, -- from node 0 to node 0
	[11398] = { {0,545,424,60}, {2991,1848,569,60} }, -- from node 0 to node 0
	[11457] = { {1,-802,367,60}, {2991,1952,1017,60} }, -- from node 0 to node 0
	[11616] = { {1,6548,942,60}, {0,-8654,1344,60} }, -- from node 0 to node 0
}
