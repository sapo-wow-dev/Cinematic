-- The flight nodes dump test (Dev/FlightNodesTest.lua) on a stand-in flight map,
-- through the real test kit with pretend time:
--   python -I Tools/offline/run.py Tools/offline/flightnodes.lua < /dev/null
-- Pretend maps (a continent each). Checks: the step logs every node with world
-- yards and every route with its hops and our measured time, the summary line
-- counts are right, every verdict passes; a route with no hops doesn't fail; a map whose new-API name differs from the old one FAILs its verdict
-- (the key a saved route is made by must be the same name). PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(log, pattern)
	for _, line in ipairs(log or {}) do
		if line:find(pattern) then return line end
	end
end

-- A pretend flight map: slot 1 is where you stand.
local function Map(id, names, hops, tweak)
	local m = { id = id, names = names, hops = hops, newNames = tweak or {} }
	return m
end

local function RunClient(client)
	print("== " .. client)
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	local now = 100
	local timers, tickers = {}, {}
	GetTime = function() return now end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
		tickers[#tickers + 1] = t
		return t
	end
	local function Advance(seconds)
		local stop = now + seconds
		while now < stop do
			now = now + 0.1
			local due = {}
			for i = #timers, 1, -1 do
				if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
			end
			for i = #due, 1, -1 do due[i].fn() end
			for _, t in ipairs(tickers) do
				if not t.cancelled and t.next <= now then
					t.next = now + t.every
					t.fn(t)
				end
			end
		end
	end
	Screenshot = function() end
	C_EditMode = C_EditMode or {}
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	local cine = true
	ns.IsCineModeOn = function() return cine end
	Cinematic_ToggleCineMode = function() cine = not cine end
	ns.PadTestBox = function() end
	ns.PadTestBoxHide = function() end
	local Slash = ns.HandleSlash
	ns.HandleSlash = function(text)
		local was = cine
		Slash(text)
		if was and not cine then Advance(1.6) end
	end

	-- The game's flight map calls, on whichever pretend map is "open".
	local open
	local function Vec(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
	NumTaxiNodes = function() return open and #open.names or 0 end
	TaxiNodeName = function(i) return open.names[i] end
	TaxiNodeGetType = function(i) return i == 1 and "CURRENT" or "REACHABLE" end
	TaxiNodePosition = function(i) return 0.1 * i, 0.2 * i end
	TaxiNodeCost = function(i) return 100 * i end
	GetNumRoutes = function(i) return #open.hops[i] end
	TaxiGetNodeSlot = function(i, h, source) return open.hops[i][h][source and 1 or 2] end
	GetTaxiMapID = function() return open and open.id end
	GetRealZoneText = function() return "Pretend" end
	GetSubZoneText = function() return "Here" end
	CloseTaxiMap = function() open = nil end
	C_TaxiMap = { GetAllTaxiNodes = function(mapID)
		local out = {}
		for i, name in ipairs(open.names) do
			out[i] = { nodeID = 1000 * open.id + i, slotIndex = i, state = i == 1 and 0 or 1, name = open.newNames[i] or name,
				position = Vec(0.1 * i, 0.2 * i), isMapLayerTransition = false }
		end
		return out
	end }
	C_Map = C_Map or {}
	C_Map.GetWorldPosFromMapPos = function(mapID, v) return mapID, Vec(v.x * 10000, v.y * 8000) end

	local a = Map(1415, { "Stormwind, Elwynn", "Lakeshire, Redridge", "Booty Bay, Stranglethorn" },
		{ {}, { { 1, 2 } }, { { 1, 2 }, { 2, 3 } } })
	ns.db.flightTimes = { ["Stormwind, Elwynn > Lakeshire, Redridge"] = 113.2 }

	open = a
	ns.HandleSlash("debug flightnodes")
	Advance(5)
	local log = CinematicDB.flightNodesTestLog
	Check("step 1 summary: 3 slots, 3 nodes, 3 with world yards, names agree 3, 2 routes, 1 measured",
		Has(log, "map summary: map 1415, 3 slots, 3 nodes, 3 with world yards, names agree 3 differ 0, 2 routes, 1 with our measured time, 0 with no hops") ~= nil,
		Has(log, "map summary"))
	Check("a node line has its world yards", Has(log, "node id=1415003 slot=3 .* worldXY%(north,west%)=3000.0,4800.0") ~= nil, Has(log, "node id=1415003"))
	Check("a legacy line has the taxi spot and cost", Has(log, "legacy slot=2 type=REACHABLE taxiXY=0.2000,0.4000 cost=200 name=Lakeshire, Redridge") ~= nil)
	Check("a two-hop route lists both hops", Has(log, "to slot=3 type=REACHABLE hops=2 %[1>2 2>3%]") ~= nil, Has(log, "to slot=3"))
	Check("our measured time sits beside its route", Has(log, "to slot=2 .*ourMeasured=113.2") ~= nil, Has(log, "to slot=2"))
	Check("no FAIL in step 1", Has(log, "verdict FAIL") == nil, Has(log, "verdict FAIL"))

	local done = Has(log, "DONE: ")
	Check("finished, 7 pass 0 fail", done and done:find("7 pass, 0 fail", 1, true) ~= nil, done)
	-- Routes with no hops listed (most DISTANT nodes in game) don't fail it.
	local nohops = Map(1414, { "Auberdine, Darkshore", "Astranaar, Ashenvale", "Moonglade" }, { {}, { { 1, 2 } }, {} })
	open = nohops
	ns.HandleSlash("debug flightnodes")
	Advance(5)
	local log3 = CinematicDB.flightNodesTestLog
	Check("a route with no hops is logged and doesn't fail", Has(log3, "map summary: map 1414, 3 slots, 3 nodes, 3 with world yards, names agree 3 differ 0, 2 routes, 0 with our measured time, 1 with no hops") ~= nil
		and Has(log3, "verdict FAIL") == nil, Has(log3, "map summary"))

	-- A name the new API spells another way: its verdict FAILs.
	open = Map(1415, { "Stormwind, Elwynn", "Lakeshire, Redridge" }, { {}, { { 1, 2 } } }, { [2] = "Lakeshire" })
	ns.HandleSlash("debug flightnodes")
	Advance(5)
	local log2 = CinematicDB.flightNodesTestLog
	Check("a differing name FAILs its verdict and shows both names",
		Has(log2, "verdict FAIL here: the new API's names") ~= nil and Has(log2, "%[legacy name: Lakeshire, Redridge%]") ~= nil,
		Has(log2, "names"))
end

RunClient("forever")
RunClient("retail")
print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
