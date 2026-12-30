-- /cine debug flightestimate: the flight time estimate (Camera.lua
-- ns.EstimateFlightSeconds, ns.NoteFlightEstimate; Tools/tests/flight-estimate.md)
-- in game, and the departure card's "about N min" on a first flight. Stand at a flight master and open its map. Steps:
--   1 compare   every route from here: the estimate next to our own timed flight
--               (the median, 75th and worst error), PASS/FAIL
--   2 flight    one flight: the shortest route from here with more than one hop (else
--               the shortest of all); a time saved for it is held out, you fly it:
--               the flight must take what the card says (3%, Retail 4.5%), the estimate must be made as it is picked, the flight must know its
--               time left from it, the departure card and the line must say it, the real time
--               against the estimate is logged; your time is put back at the end
-- Into CinematicDB.flightEstimateTestLog. Dev copy only.
local _, ns = ...

local function Median(list)
	table.sort(list)
	return list[math.ceil(#list / 2)]
end

local function Plain(v)
	if issecretvalue and issecretvalue(v) then return nil end
	if type(v) == "number" then return v end
end

-- The node ids a route flies through, "5>2>6" ("?" where the map gives none).
local function Via(slot, hops)
	if hops < 1 or not (C_TaxiMap and GetTaxiMapID) then return "-" end
	local bySlot = {}
	for _, node in ipairs(C_TaxiMap.GetAllTaxiNodes(GetTaxiMapID())) do
		if node.slotIndex then bySlot[node.slotIndex] = node.nodeID end
	end
	local ids = { tostring(bySlot[TaxiGetNodeSlot(slot, 1, true)] or "?") }
	for hop = 1, hops do ids[hop + 1] = tostring(bySlot[TaxiGetNodeSlot(slot, hop, false)] or "?") end
	return table.concat(ids, ">")
end

local from, held -- (the start's name; the route to fly: { key =, slot =, name =, hops =, saved = or nil, estimate = })

ns.TestKit.Define({
	name = "flightestimate",
	key = "flightEstimateTest",
	title = "Flight estimate",
	about = "the estimated flight time against our timed flights, then one real flight on an estimate alone",
	cineMode = true, -- (cards only show in CineMode: the step turns it on, qec69)
	needs = "Stand at a flight master (on Forever, Stormwind is good: it has a two-hop route), open its flight map, then take the flight the test names",
	files = { "Dev/FlightEstimateTest.lua", "Camera/Camera.lua", "Camera/FlightData.lua", "Camera/FlightDataRetail.lua" },
	-- (r:Keep'd below: a held route's time, put back at the end, on a stop or at the next login.)
	putBack = function(extra)
		local key, saved = extra.heldRoute, extra.heldTime
		if type(key) == "string" and type(saved) == "number" then
			ns.db.flightTimes[key] = saved
			return ("the time of %s put back: %.1f"):format(key, saved)
		end
	end,
	steps = {
		{ key = "compare", title = "the estimate against our timed flights",
			gameOnly = "needs a flight master's map (played on a pretend one by Tools/offline/flightestimatetest.lua)", run = function(r)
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
			local made, none, errors, pick = 0, 0, {}, nil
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
					-- (Flown next: more hops than one first, then the shortest.)
					local _, fromPath = ns.EstimateFlightSeconds(i)
					if ok and est and fromPath and kind == "REACHABLE" and (not pick
						or (hops > 1 and pick.hops == 1)
						or ((hops > 1) == (pick.hops > 1) and est < pick.estimate)) then
						pick = { key = key, slot = i, name = name, hops = hops, saved = saved, estimate = est, via = Via(i, hops) }
					end
					r:Log(("route to slot %d %s (%s, %d hops, %s): estimate %s, timed %s%s"):format(i, tostring(name), tostring(kind),
						hops, Via(i, hops), ok and est and ("%.1f"):format(est) or (ok and "none" or "ERROR " .. tostring(est)),
						saved and ("%.1f"):format(saved) or "none", err and (" error %+.0f%%"):format(err * 100) or ""))
				end
			end
			held = pick
			table.sort(errors)
			if #errors > 0 then
				r:Log(("error against our timed flights, %d routes (from the game's path lengths): median %.0f%%, 75th %.0f%%, worst %.0f%%"):format(
					#errors, Median(errors) * 100, errors[math.max(1, math.ceil(#errors * 0.75))] * 100, errors[#errors] * 100))
			end
			r:Verdict(made > 0, ("estimates made: %d routes (%d with none)"):format(made, none))
			if #errors > 0 then
				r:Verdict(Median(errors) <= 0.02 and errors[#errors] <= 0.05,
					("estimates within 2%% at the median and 5%% at worst of our timed flights (%d compared)"):format(#errors))
			else
				r:Log("no timed route to compare from this master yet: the flight below gives the speed")
			end
		end },
		{ key = "flight", title = "one flight on an estimate alone",
			gameOnly = "needs a real flight (played on a pretend one by Tools/offline/flightestimatetest.lua)", run = function(r)
			if not held then return r:Skip("step 1 found no route with a path estimate here") end
			if held.saved then
				r:Keep("heldRoute", held.key)
				r:Keep("heldTime", held.saved)
				ns.db.flightTimes[held.key] = nil
				r:Log(("holding out the time of %s (%.1f s); its estimate is %.1f s, %d hop(s)"):format(
					held.key, held.saved, held.estimate, held.hops))
			else
				r:Log(("%s was never timed; its estimate is %.1f s, %d hop(s)"):format(held.key, held.estimate, held.hops))
			end
			ns.flightEstimates[held.key] = nil
			if ns.TestSteps and ns.TestSteps.Cine then ns.TestSteps.Cine(r, true) end
			r:Log(("CineMode %s, the departure card row on %s"):format(tostring(ns.IsCineModeOn and ns.IsCineModeOn()),
				tostring(ns.CardOn and ns.CardOn("departure"))))
			local took = r:WaitFor(("Take the flight to %s (about %.0f s)."):format(held.name, held.estimate),
				{ check = function() return UnitOnTaxi("player") and "took off" end })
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
			local line = ns.FlightDuration and ns.FlightDuration()
			r:Verdict(line ~= nil and math.abs(line - held.estimate) < 1, "the flight line has the path's time (" .. tostring(line) .. ")")
			local shown = ns.FlightLineFrame
			r:Verdict(shown ~= nil and shown:IsShown() and shown:GetAlpha() > 0.5, ("the flight line is on screen (alpha %s)"):format(
				shown and ("%.2f"):format(shown:GetAlpha()) or "none"))
			local card = ns.FlightCardTime and ns.FlightCardTime()
			r:Log(("card time %s s, from the path lengths %s; departure card: %s"):format(tostring(card),
				tostring(ns.flightFromPath[held.key]), tostring(ns.departureTrace and ns.departureTrace.text)))
			r:Verdict(ns.flightFromPath[held.key] == true and card ~= nil and math.abs(card - held.estimate) < 1,
				("the departure card has the path's time (%s against %.1f)"):format(tostring(card), held.estimate))
			local card_said = ns.departureTrace and ns.departureTrace.text
			r:Verdict(type(card_said) == "string" and card_said:find("^fired") ~= nil, "the departure card fired: " .. tostring(card_said))
			r:Shot("departure card with a first flight's time")
			local start = ns.flight.start
			-- Read the position all the way (as flighttrace does), so a miss says path or speed (Retail, q64d7:
			-- 89 s over a table path that said 104 s, the speed at takeoff 30.2 yd/s).
			local rows, px, py, walked = {}, nil, nil, 0
			while UnitOnTaxi("player") do
				local ok, north, west = pcall(UnitPosition, "player")
				north, west = ok and Plain(north), ok and Plain(west)
				if north and west then
					rows[#rows + 1] = { GetTime() - start, north, west }
					if px then walked = walked + math.sqrt((north - px) ^ 2 + (west - py) ^ 2) end
					px, py = north, west
				end
				r:Sleep(0.5)
			end
			local moves = {}
			for i = 3, #rows do -- (over one second, to keep a read's jitter out)
				local a, b = rows[i - 2], rows[i]
				moves[#moves + 1] = math.sqrt((b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2) / (b[1] - a[1])
			end
			table.sort(moves)
			local first, last = rows[1], rows[#rows]
			r:Log(("walked %.0f yd by %d reads against the table's %.0f yd; straight line %.0f yd; cruise (median) %s yd/s, top %s yd/s"):format(
				walked, #rows, held.estimate * 30.3, first and last and math.sqrt((last[2] - first[2]) ^ 2 + (last[3] - first[3]) ^ 2) or 0,
				moves[1] and ("%.1f"):format(moves[math.ceil(#moves / 2)]) or "?", moves[1] and ("%.1f"):format(moves[#moves]) or "?"))
			for i = 1, #rows, 8 do
				r:Log(("trace t=%.1f north=%.1f west=%.1f"):format(rows[i][1], rows[i][2], rows[i][3]))
			end
			local flew = GetTime() - start -- (today's seconds: the talent and all)
			-- (The speed the path's yards imply: the table's yards are the estimate at 30.3 yd/s.)
			r:Log(("the flight's speed from the path lengths: %.2f yd/s (%.0f yd in %.1f s, %d hop(s), %s)"):format(
				held.estimate * 30.3 / flew, held.estimate * 30.3, flew, held.hops, held.via))
			r:Sleep(1.5)
			local close = ns.isRetail and 4.5 or 3 -- (Retail's stops are fitted less closely, Q12)
			r:Verdict(card ~= nil and math.abs(flew - card) / flew <= close / 100,
				("the flight took what the card said, within %s%% (%.1f s against %s, %d hop(s))"):format(
				tostring(close), flew, card and ("%.1f"):format(card) or "nothing", held.hops))
			local real = ns.db.flightTimes[held.key]
			r:Log(("landed; the flight measured %s s by our marks (started %s), the estimate was %.1f s%s"):format(
				real and ("%.1f"):format(real) or "nothing", start and ("%.1f"):format(start) or "?", held.estimate,
				real and (" (%+.0f%%)"):format((held.estimate - real) / real * 100) or ""))
			r:Verdict(real ~= nil, "the landing saved this flight's time")
		end },
	},
})
