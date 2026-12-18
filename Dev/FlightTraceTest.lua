-- /cine debug flighttrace: records one flight, to find what makes a route take
-- longer in one direction than the other (Tools/tests/flight-estimate.md Q7: five
-- pairs differ 22 to 34% by direction, one hop each way). Take the flight; the
-- test reads your position and speed four times a second from takeoff to landing
-- and says, in the log:
--   path length against the straight line (a longer path),
--   cruise speed, the top speed, how long it sat below 3 yd/s at the start and
--   end (waiting at the ends), the elapsed time from our own takeoff and landing marks
--   against the position's start and stop (are the marks late or early),
--   the time Cinematic saved for the route (ns.db.flightTimes) and the talent.
-- Nothing to do while it flies. Into CinematicDB.flightTraceTestLog. Dev copy only.
local _, ns = ...

local SAMPLE = 0.25 -- seconds between reads
local TALENT = 1225490 -- Frequent Flier (Camera.lua TalentFlightScale)

local function Plain(v)
	if issecretvalue and issecretvalue(v) then return nil end
	if type(v) == "number" then return v end
end

local function Read()
	local ok, north, west, height = pcall(UnitPosition, "player")
	north, west, height = ok and Plain(north), ok and Plain(west), ok and Plain(height)
	local okSpeed, speed = pcall(GetUnitSpeed, "player")
	return north, west, height, okSpeed and Plain(speed) or nil
end

local function Median(list)
	if #list == 0 then return nil end
	table.sort(list)
	return list[math.ceil(#list / 2)]
end

ns.TestKit.Define({
	name = "flighttrace",
	key = "flightTraceTest",
	title = "Flight trace",
	about = "records one flight's position and speed to find why a route takes longer one way: path, speed or waiting",
	needs = "Stand at a flight master and take a flight (Stormwind to Darkshire is the one to explain; any route gives a trace)",
	files = { "Dev/FlightTraceTest.lua" },
	context = function()
		return ("flight trace: Frequent Flier %s, flightSpeedScale %s"):format(
			tostring(IsPlayerSpell and IsPlayerSpell(TALENT) or false), tostring(ns.db.flightSpeedScale))
	end,
	steps = {
		{ key = "fly", title = "take a flight, read the whole of it", run = function(r)
			if not UnitOnTaxi("player") then
				r:WaitFor("Take a flight (Stormwind to Darkshire, Duskwood if you can). The test reads your position while it flies; after takeoff, hands off.",
					{ check = function() return UnitOnTaxi("player") and "took off" end })
			end
			local takeoff = GetTime()
			local route, noted, saved -- read a second in: Cinematic's tick sets ns.flight.route / start after takeoff (q9435 logged route nil)
			r:Prompt("Flying: hands off, the test is reading your position", nil, nil, nil, true)

			local n, hidden = 0, 0
			local t0 = takeoff
			local px, py
			local path, maxSpeed, apiMax = 0, 0, 0
			local segSpeeds, first, last = {}, nil, nil
			local rows = {} -- {t, n, w, h, speed}
			while UnitOnTaxi("player") do
				local north, west, height, speed = Read()
				local t = GetTime() - t0
				n = n + 1
				if not noted and t >= 1 then
					noted = true
					route = ns.flight and ns.flight.route
					saved = route and ns.db.flightTimes and ns.db.flightTimes[route]
					r:Log(("takeoff at our clock %.2f; Cinematic's own mark: route %s, start %s (%s s before takeoff)"):format(
						takeoff, tostring(route), tostring(ns.flight and ns.flight.start),
						ns.flight and ns.flight.start and ("%.2f"):format(takeoff - ns.flight.start) or "?"))
					r:Log(("route %s, our saved time %s s (as if without the talent), Frequent Flier %s, flightSpeedScale %s"):format(
						tostring(route), tostring(saved), tostring(IsPlayerSpell and IsPlayerSpell(TALENT) or false),
						tostring(ns.db.flightSpeedScale)))
				end
				if north and west then
					rows[#rows + 1] = { t, north, west, height, speed }
					first = first or rows[#rows]
					last = rows[#rows]
					if px then
						local d = math.sqrt((north - px) ^ 2 + (west - py) ^ 2)
						path = path + d
					end
					px, py = north, west
				else
					hidden = hidden + 1
				end
				if speed and speed > apiMax then apiMax = speed end
				r:Sleep(SAMPLE)
			end
			local landing = GetTime()
			local elapsed = landing - takeoff
			-- Segment speeds over about one second (four reads), to keep the read's jitter out.
			local step = math.floor(1 / SAMPLE + 0.5)
			local lead, tail, cruiseFrom, cruiseTo = 0, 0, nil, nil
			for i = 1 + step, #rows do
				local a, b = rows[i - step], rows[i]
				local v = math.sqrt((b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2) / (b[1] - a[1])
				segSpeeds[#segSpeeds + 1] = v
				if v > maxSpeed then maxSpeed = v end
				if v >= 3 then
					cruiseFrom = cruiseFrom or a[1]
					cruiseTo = b[1]
				end
			end
			if cruiseFrom then lead = cruiseFrom; tail = (rows[#rows] and rows[#rows][1] or elapsed) - cruiseTo end
			local straight = (first and last) and math.sqrt((last[2] - first[2]) ^ 2 + (last[3] - first[3]) ^ 2) or 0
			local cruise = Median(segSpeeds)
			-- A line every 2 seconds, to draw the path from afterwards.
			for i = 1, #rows, math.floor(2 / SAMPLE) do
				local x = rows[i]
				r:Log(("trace t=%.2f north=%.1f west=%.1f height=%s apiSpeed=%s"):format(x[1], x[2], x[3],
					x[4] and ("%.1f"):format(x[4]) or "?", x[5] and ("%.1f"):format(x[5]) or "?"))
			end
			if last then
				r:Log(("trace t=%.2f north=%.1f west=%.1f (the last read)"):format(last[1], last[2], last[3]))
			end
			r:Sleep(1.5) -- (Cinematic notes the landing on its own tick, then saves the time)
			local recorded = route and ns.db.flightTimes and ns.db.flightTimes[route]
			r:Log(("flight %s: %d reads, %d unreadable (secret or nil), elapsed %.1f s (our marks: takeoff to the first read with UnitOnTaxi false)"):format(
				tostring(route), n, hidden, elapsed))
			r:Log(("path %.0f yd, straight line start to end %.0f yd, path/straight %.2f; start (%.1f, %.1f) end (%.1f, %.1f) as north, west"):format(
				path, straight, straight > 0 and path / straight or 0,
				first and first[2] or 0, first and first[3] or 0, last and last[2] or 0, last and last[3] or 0))
			r:Log(("speed: cruise (median of one second moves) %s yd/s, top %.1f yd/s, API GetUnitSpeed top %.1f, mean path/elapsed %.1f yd/s; below 3 yd/s at the start %.1f s, at the end %.1f s"):format(
				cruise and ("%.1f"):format(cruise) or "?", maxSpeed, apiMax, elapsed > 0 and path / elapsed or 0, lead, tail))
			r:Log(("saved before %s s, saved now %s s (as if without the talent: x%.3f with it), this flight %.1f s"):format(
				tostring(saved), tostring(recorded), IsPlayerSpell and IsPlayerSpell(TALENT) and 1 / 1.2 or 1, elapsed))
			r:Verdict(n >= 20, ("read the flight: %d reads in %.1f s"):format(n, elapsed))
			r:Verdict(hidden == 0 and #rows == n, ("every position read was a plain number (%d unreadable)"):format(hidden))
			r:Verdict(straight > 100, ("it moved: straight line %.0f yd"):format(straight))
		end },
	},
})
