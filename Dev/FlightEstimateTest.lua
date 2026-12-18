-- /cine debug flightestimate: the flight time estimate (Camera.lua
-- ns.EstimateFlightSeconds, ns.NoteFlightEstimate; Tools/tests/flight-estimate.md)
-- in game. Stand at a flight master and open its map. Steps:
--   1 compare   every route from here: the estimate next to our own timed flight
--               (the median, 75th and worst error; they are the routes the factor
--               was taken from), PASS/FAIL
--   2 flight    the shortest timed route from here has its time held out, you fly it:
--               the estimate must be made as it is picked, the flight must know its
--               time left from it (the card and line must not show it), the real time
--               against the estimate is logged; your time is put back at the end
-- Into CinematicDB.flightEstimateTestLog. Dev copy only.
local _, ns = ...

local function Median(list)
	table.sort(list)
	return list[math.ceil(#list / 2)]
end

local from, held -- (the start's name; the route held out: { key =, slot =, name =, saved =, estimate = })

ns.TestKit.Define({
	name = "flightestimate",
	key = "flightEstimateTest",
	title = "Flight estimate",
	about = "the estimated flight time against our timed flights, then one real flight on an estimate alone",
	needs = "Stand at a flight master (one with timed routes), open its flight map, then take the shortest flight the test names (about 80 s)",
	files = { "Dev/FlightEstimateTest.lua", "Camera/Camera.lua" },
	-- (r:Keep'd below: a held route's time, put back at the end, on a stop or at the next login.)
	putBack = function(extra)
		local key, saved = extra.heldRoute, extra.heldTime
		if type(key) == "string" and type(saved) == "number" then
			ns.db.flightTimes[key] = saved
			return ("the time of %s put back: %.1f"):format(key, saved)
		end
	end,
	steps = {
		{ key = "compare", title = "the estimate against our timed flights", run = function(r)
			if not ns.EstimateFlightSeconds then return r:Fail("ns.EstimateFlightSeconds is not there") end
			if (NumTaxiNodes and NumTaxiNodes() or 0) == 0 then
				r:WaitFor("Open a flight master's map (click the flight master). This only reads the map.",
					{ events = { "TAXIMAP_OPENED" } })
				r:Sleep(0.5)
			end
			for i = 1, NumTaxiNodes() do
				if TaxiNodeGetType(i) == "CURRENT" then from = TaxiNodeName(i) end
			end
			r:Log(("from %s, taxi map %s, Forever %s"):format(tostring(from), tostring(GetTaxiMapID and GetTaxiMapID()),
				tostring(ns.isForever)))
			local made, none, errors, shortest = 0, 0, {}, nil
			for i = 1, NumTaxiNodes() do
				local kind = TaxiNodeGetType(i)
				if kind ~= "CURRENT" and kind ~= "NONE" then
					local name = TaxiNodeName(i)
					local ok, est = pcall(ns.EstimateFlightSeconds, i)
					local key = from .. " > " .. tostring(name)
					local saved = ns.db.flightTimes[key]
					local hops = GetNumRoutes(i)
					if ok and est then made = made + 1 else none = none + 1 end
					local err = ok and est and saved and (est - saved) / saved
					if err then errors[#errors + 1] = math.abs(err) end
					if ok and est and saved and hops >= 1 and (not shortest or saved < shortest.saved) then
						shortest = { key = key, slot = i, name = name, saved = saved, estimate = est }
					end
					r:Log(("route to slot %d %s (%s, %d hops): estimate %s, timed %s%s"):format(i, tostring(name), tostring(kind),
						hops, ok and est and ("%.1f"):format(est) or (ok and "none" or "ERROR " .. tostring(est)),
						saved and ("%.1f"):format(saved) or "none", err and (" error %+.0f%%"):format(err * 100) or ""))
				end
			end
			held = shortest
			table.sort(errors)
			if #errors > 0 then
				r:Log(("error against our timed flights, %d routes (the ones the factor came from): median %.0f%%, 75th %.0f%%, worst %.0f%%"):format(
					#errors, Median(errors) * 100, errors[math.max(1, math.ceil(#errors * 0.75))] * 100, errors[#errors] * 100))
			end
			r:Verdict(made > 0, ("estimates made: %d routes (%d with none)"):format(made, none))
			r:Verdict(#errors == 0 or (Median(errors) <= 0.20 and errors[#errors] <= 0.40),
				("estimates within 20%% at the median and 40%% at worst of our timed flights (%d compared)"):format(#errors))
			r:Verdict(#errors > 0, ("this master has timed routes to compare (%d)"):format(#errors))
		end },
		{ key = "flight", title = "one flight on an estimate alone", run = function(r)
			if not held then return r:Skip("step 1 found no timed route with an estimate here") end
			r:Keep("heldRoute", held.key)
			r:Keep("heldTime", held.saved)
			ns.db.flightTimes[held.key] = nil
			ns.flightEstimates[held.key] = nil
			r:Log(("holding out the time of %s (%.1f s); its estimate is %.1f s"):format(held.key, held.saved, held.estimate))
			local took = r:WaitFor(("Take the flight to %s (about %.0f s). Its timed length is held out for the test and put back after."):format(
				held.name, held.saved), { check = function() return UnitOnTaxi("player") and "took off" end })
			r:Prompt("Flying: hands off", nil, nil, nil, true)
			r:Sleep(2.5) -- (Cinematic notes the takeoff on its own tick)
			local route = ns.flight and ns.flight.route
			r:Log(("took off (%s); Cinematic's route %s, estimate kept %s"):format(tostring(took), tostring(route),
				tostring(ns.flightEstimates[held.key])))
			if route ~= held.key then
				r:Log("a different route was flown: waiting for the landing, nothing checked")
				r:WaitFor("Flying (not the route the test named): hands off", { handsOff = true, check = function() return not UnitOnTaxi("player") and "landed" end })
				return r:Skip("flew " .. tostring(route))
			end
			local left = ns.FlightTimeLeft and ns.FlightTimeLeft()
			local elapsed = GetTime() - (ns.flight.start or GetTime())
			r:Log(("flight knows %s s left at %.1f s in (the estimate %.1f s); FlightDuration %s"):format(
				left and ("%.1f"):format(left) or "nothing", elapsed, held.estimate, tostring(ns.FlightDuration and ns.FlightDuration())))
			r:Verdict(ns.flightEstimates[held.key] ~= nil, "the estimate was made as the route was picked")
			r:Verdict(left ~= nil and math.abs(left - (held.estimate - elapsed)) < 3,
				("the flight knew its time left from the estimate (%s against %.1f)"):format(left and ("%.1f"):format(left) or "nil",
				held.estimate - elapsed))
			r:Verdict(ns.FlightDuration == nil or ns.FlightDuration() == nil, "the card and line show no estimate (FlightDuration is nil)")
			local start = ns.flight.start
			r:WaitFor("Flying: hands off", { handsOff = true, check = function() return not UnitOnTaxi("player") and "landed" end })
			r:Sleep(1.5)
			local real = ns.db.flightTimes[held.key]
			r:Log(("landed; the flight measured %s s by our marks (started %s), the estimate was %.1f s%s"):format(
				real and ("%.1f"):format(real) or "nothing", start and ("%.1f"):format(start) or "?", held.estimate,
				real and (" (%+.0f%%)"):format((held.estimate - real) / real * 100) or ""))
			r:Verdict(real ~= nil, "the landing saved this flight's time")
		end },
	},
})
