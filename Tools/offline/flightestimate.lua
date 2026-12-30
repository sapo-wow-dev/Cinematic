-- A route's estimated flight time (Camera.lua ns.EstimateFlightSeconds, ns.NoteFlightEstimate,
-- KnownFlightTime) on a pretend flight map, both clients:
--   python -I Tools/offline/run.py Tools/offline/flightestimate.lua < /dev/null
-- Forever only (retail and Classic Era give nothing: not measured there). One hop = straight yards
-- x 1.27 / 30.3; two hops add; no hops listed, a map-crossing node or a throwing API give nil, and
-- the hook never throws. Your own timed flight wins over the estimate; the estimate takes the
-- speed scale and the talent like a timed one; the departure card and line (FlightDuration)
-- show a timed flight or the path lengths' estimate, never the straight line's; a /reload in the
-- air keeps the path estimate; no time is saved for an estimate. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Near(a, b, tol) return type(a) == "number" and math.abs(a - b) <= (tol or 0.05) end

local function RunClient(client)
	print("== " .. client)
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	local forever = client == "forever"
	local now = 1000
	GetTime = function() return now end
	local function Vec(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
	-- slot: 1 A (here), 2 B 3000 yd north, 3 C 4000 yd west of B (2 hops), 4 D (no hops listed), 5 E (map crossing)
	local spot = { { 0, 0 }, { 3000, 0 }, { 3000, 4000 }, { 9000, 9000 }, { 100, 100 } }
	local names = { "A", "B", "C", "D", "E" }
	local hops = { {}, { { 1, 2 } }, { { 1, 2 }, { 2, 3 } }, {}, { { 1, 5 } } }
	local throws = false
	GetTaxiMapID = function() return 1463 end
	NumTaxiNodes = function() return 5 end
	TaxiNodeName = function(i) return names[i] end
	TaxiNodeGetType = function(i) return i == 1 and "CURRENT" or "REACHABLE" end
	GetNumRoutes = function(i) if throws then error("api gone") end return #hops[i] end
	TaxiGetNodeSlot = function(i, h, source) return hops[i][h][source and 1 or 2] end
	C_TaxiMap = { GetAllTaxiNodes = function()
		local out = {}
		for i = 1, 5 do
			out[i] = { slotIndex = i, name = names[i], position = Vec(spot[i][1] / 10000, spot[i][2] / 10000),
				isMapLayerTransition = i == 5 }
		end
		return out
	end }
	C_Map = C_Map or {}
	-- (the pretend map is 10000 yd across, so a position times 10000 is its yards)
	C_Map.GetWorldPosFromMapPos = function(mapID, v) return mapID, Vec(v.x * 10000, v.y * 10000) end
	local talent = false
	IsPlayerSpell = function(id) return talent and id == 1225490 end
	local taxi
	TakeTaxiNode = function() end
	hooksecurefunc = function(name, fn) taxi = fn end
	ns.HookTaxiRoutes()

	local one, two = 3000 * 1.27 / 30.3, 7000 * 1.27 / 30.3
	if forever then
		Check("one hop: straight yards x 1.27 / 30.3", Near(ns.EstimateFlightSeconds(2), one), ns.EstimateFlightSeconds(2))
		Check("two hops add", Near(ns.EstimateFlightSeconds(3), two), ns.EstimateFlightSeconds(3))
		Check("no hops listed: nil (more than one hop is unknown)", ns.EstimateFlightSeconds(4) == nil)
		Check("a node crossing maps: nil", ns.EstimateFlightSeconds(5) == nil)
	else
		Check("not Forever: nil", ns.EstimateFlightSeconds(2) == nil)
	end

	-- The pick (the secure hook on TakeTaxiNode).
	ns.db.flightTimes = {}
	ns.flightEstimates = {}
	taxi(2)
	Check("a pick of an unflown route keeps its estimate", forever and Near(ns.flightEstimates["A > B"], one) or (not forever and ns.flightEstimates["A > B"] == nil),
		ns.flightEstimates["A > B"])
	ns.flight = { route = "A > B", start = now }
	local left = ns.FlightTimeLeft()
	Check("the flight knows when it lands from the estimate", forever and Near(left, one) or (not forever and left == nil), left)
	Check("the card and line show no straight-line estimate (FlightDuration nil)", ns.FlightDuration() == nil)
	now = now + 20
	left = ns.FlightTimeLeft()
	Check("time left counts down", forever and Near(left, one - 20) or (not forever and left == nil), left)
	now = now - 20
	if forever then
		talent = true
		Check("the talent shortens it by 1/1.2", Near(ns.FlightTimeLeft(), one / 1.2), ns.FlightTimeLeft())
		talent = false
		ns.db.flightSpeedScale = 1.1
		Check("the speed scale lengthens it", Near(ns.FlightTimeLeft(), one * 1.1), ns.FlightTimeLeft())
		ns.db.flightSpeedScale = nil
	end
	Check("nothing saved for an estimate", next(ns.db.flightTimes) == nil)

	-- Your own timed flight wins, the estimate goes.
	ns.db.flightTimes["A > B"] = 100
	taxi(2)
	Check("a timed route has no estimate", ns.flightEstimates["A > B"] == nil)
	Check("your time wins", Near(ns.FlightTimeLeft(), 100), ns.FlightTimeLeft())
	Check("a timed flight shows on the card and line", ns.FlightDuration() == 100, ns.FlightDuration())

	-- A route nobody can estimate, and an API that throws: no error out of the hook.
	taxi(4)
	Check("no hops listed: no estimate kept", ns.flightEstimates["A > D"] == nil)
	throws = true
	local ok, err = pcall(taxi, 3)
	Check("a throwing API doesn't throw out of the hook", ok, err)
	Check("and keeps no estimate", ns.flightEstimates["A > C"] == nil)
	throws = false

	-- With the game's path lengths for every hop (FlightData.lua): those, the corner through B
	-- taken off, and the departure card says it; a hop with no length falls back to the line.
	local get = C_TaxiMap.GetAllTaxiNodes
	C_TaxiMap.GetAllTaxiNodes = function(...)
		local out = get(...)
		for i = 1, #out do out[i].nodeID = i end
		return out
	end
	ns.FLIGHT_YARDS = { [10002] = 3300, [20003] = 4400 }
	ns.FLIGHT_CORNERS = { [100020003] = 200 }
	local path, fromPath = ns.EstimateFlightSeconds(2)
	Check("one hop: the path's length / 30.3", Near(path, 3300 / 30.3) and fromPath == true, path)
	path = ns.EstimateFlightSeconds(3)
	Check("two hops add, less the corner", Near(path, 7500 / 30.3), path)
	ns.FLIGHT_SECONDS = { [10003] = 89.2 }
	path, fromPath = ns.EstimateFlightSeconds(3)
	Check("a route with flown seconds: those", Near(path, 89.2) and fromPath == true, path)
	ns.FLIGHT_SECONDS = nil
	ns.db.flightTimes, ns.flightEstimates, ns.flightFromPath = {}, {}, {}
	ns.flight = {}
	taxi(3)
	ns.flight = { route = "A > C", start = now }
	Check("the card says the path's time", Near(ns.FlightCardTime(), 7500 / 30.3), ns.FlightCardTime())
	Check("the line has the same time", ns.FlightDuration() == ns.FlightCardTime(), ns.FlightDuration())
	talent = true
	Check("the card's takes the talent", Near(ns.FlightCardTime(), 7500 / 30.3 / 1.2), ns.FlightCardTime())
	talent = false
	ns.db.flightTimes["A > C"] = 100
	Check("a timed flight wins on the card", ns.FlightCardTime() == 100, ns.FlightCardTime())
	ns.db.flightTimes = {}
	ns.FLIGHT_YARDS[20003] = nil
	local seconds, exact = ns.EstimateFlightSeconds(3)
	if forever then
		Check("a hop with no length: the straight line", Near(seconds, two) and exact == false, seconds)
	else
		-- (The straight line and its factor are Forever's: Retail says nothing.)
		Check("a hop with no length, on Retail: no estimate", seconds == nil, seconds)
	end
	taxi(3)
	Check("and the card says nothing of it", ns.FlightCardTime() == nil, ns.FlightCardTime())
	Check("nor the line", ns.FlightDuration() == nil, ns.FlightDuration())

	-- The real takeoff and a /reload on the way (UpdateTaxi): the path estimate is saved with the
	-- flight and read back; a straight-line one isn't; landing forgets it and saves the real time.
	local onTaxi = false
	ns.OnTaxi = function() return onTaxi end
	local function Fly(slot)
		onTaxi, ns.wasOnTaxi, ns.flight = false, false, {}
		taxi(slot)
		onTaxi = true
		ns.UpdateTaxi()
	end
	local function Reload()
		local fresh = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
		GetTime = function() return now end
		fresh.db.flightTimes, fresh.db.currentFlight = ns.db.flightTimes, ns.db.currentFlight
		fresh.OnTaxi = function() return onTaxi end
		fresh.wasOnTaxi = true -- (what login sets)
		fresh.UpdateTaxi()
		return fresh
	end
	Fly(3)
	Check("a rough estimate isn't saved with the flight", ns.db.currentFlight and ns.db.currentFlight.route == "A > C"
		and ns.db.currentFlight.estimate == nil)
	now = now + 30
	Check("after a /reload the rough one still shows no line", Reload().FlightDuration() == nil)
	ns.FLIGHT_YARDS[20003] = 4400
	Fly(3)
	Check("the path estimate is saved with the flight", ns.db.currentFlight and Near(ns.db.currentFlight.estimate, 7500 / 30.3),
		ns.db.currentFlight and ns.db.currentFlight.estimate)
	now = now + 30
	local back = Reload()
	local total, gone = back.FlightDuration()
	Check("after a /reload the line goes on from there", Near(total, 7500 / 30.3) and gone == 30, total)
	now = now + 220
	onTaxi = false
	back.UpdateTaxi()
	Check("landing saves the real time", Near(back.db.flightTimes["A > C"], 250), back.db.flightTimes["A > C"])
	Check("and forgets the flight", back.db.currentFlight == nil)
	ns.db.currentFlight = { route = "A > C", start = now - 10, estimate = 999 }
	onTaxi = true
	Check("a timed route wins over a saved estimate", Reload().FlightDuration() == 250)
	C_TaxiMap.GetAllTaxiNodes = get
end

RunClient("forever")
RunClient("retail")
print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
