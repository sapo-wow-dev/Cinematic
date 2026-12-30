-- The in-game flight estimate test (Dev/FlightEstimateTest.lua) through the real test kit with
-- pretend time and a pretend flight map:
--   python -I Tools/offline/run.py Tools/offline/flightestimatetest.lua < /dev/null
-- Step 1 compares the estimates with two timed routes; step 2 holds the shortest timed route out,
-- a pretend flight is taken (the pick hook, Cinematic's route and start set as its tick would),
-- and the verdicts say the estimate was made, the flight knew its time left, the card shows none,
-- the landing saved a time; the held time is put back at the end. PASS or FAIL per check.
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
	local fire = {}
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
			for i = #fire, 1, -1 do
				if fire[i].at <= now then table.remove(fire, i).fn() end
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

	local function Vec(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
	local spot = { { 0, 0 }, { 1881, 0 }, { 2775, 1000 }, { 9000, 9000 } }
	local names = { "Stormwind", "Sentinel Hill", "Lakeshire", "Far Away" }
	local hops = { {}, { { 1, 2 } }, { { 1, 3 } }, {} }
	NumTaxiNodes = function() return 4 end
	TaxiNodeName = function(i) return names[i] end
	TaxiNodeGetType = function(i) return i == 1 and "CURRENT" or (i == 4 and "DISTANT" or "REACHABLE") end
	GetNumRoutes = function(i) return #hops[i] end
	TaxiGetNodeSlot = function(i, h, source) return hops[i][h][source and 1 or 2] end
	GetTaxiMapID = function() return 1463 end
	C_TaxiMap = { GetAllTaxiNodes = function()
		local out = {}
		for i = 1, 4 do out[i] = { slotIndex = i, nodeID = i, name = names[i], position = Vec(spot[i][1] / 10000, spot[i][2] / 10000) } end
		return out
	end }
	C_Map = C_Map or {}
	C_Map.GetWorldPosFromMapPos = function(mapID, v) return mapID, Vec(v.x * 10000, v.y * 10000) end
	IsPlayerSpell = function() return false end
	local taxi
	TakeTaxiNode = function() end
	hooksecurefunc = function(name, fn) taxi = fn end
	ns.HookTaxiRoutes()
	local onTaxi = false
	UnitOnTaxi = function() return onTaxi end
	UnitPosition = function() return now * 30, 5000 end -- (30 yd a second north)
	local before = { ["Stormwind > Sentinel Hill"] = 78.4, ["Stormwind > Lakeshire"] = 113.2 }
	ns.db.flightTimes = { ["Stormwind > Sentinel Hill"] = 78.4, ["Stormwind > Lakeshire"] = 113.2 }
	ns.flightEstimates = {}
	-- (Path lengths that match the two timed routes.)
	ns.FLIGHT_YARDS = { [10002] = math.floor(78.4 * 30.3), [10003] = math.floor(113.2 * 30.3) }
	ns.FLIGHT_CORNERS = {}

	-- Cinematic's own tick does this in game: the route and start on takeoff, the time at landing.
	local FLY = 78
	local function Takeoff()
		onTaxi = true
		ns.departureTrace = { text = "fired: Sentinel Hill, route known", at = now }
		ns.flight = { route = "Stormwind > Sentinel Hill", start = now }
		ns.FlightLineFrame = { IsShown = function() return true end, GetAlpha = function() return 1 end } -- (its look: flightlinedefault.lua)
		fire[#fire + 1] = { at = now + FLY, fn = function()
			onTaxi = false
			ns.db.flightTimes["Stormwind > Sentinel Hill"] = FLY + 0.5
			ns.flight = {}
		end }
	end
	ns.lastCinematic = true -- (the step waits for the game to follow CineMode)
	ns.HandleSlash("debug flightestimate")
	Advance(10) -- (CineMode's settle before the flight is asked for)
	local log = CinematicDB.flightEstimateTestLog
	Check("step 1 compared two timed routes", Has(log, "error against our timed flights, 2 routes") ~= nil, Has(log, "error against"))
	Check("a route with no hops listed gets 'none'", Has(log, "slot 4 Far Away .*estimate none") ~= nil, Has(log, "slot 4"))
	Check("step 2 picks the shortest route and holds its time out", Has(log, "holding out the time of Stormwind > Sentinel Hill %(78.4 s%)") ~= nil
		and ns.db.flightTimes["Stormwind > Sentinel Hill"] == nil, Has(log, "holding out"))
	taxi(2) -- (the pick)
	Takeoff()
	Advance(FLY + 8)
	log = CinematicDB.flightEstimateTestLog
	local done = Has(log, "DONE: ")
	Check("finished, no FAIL", done and done:find(", 0 fail", 1, true) ~= nil and Has(log, "verdict FAIL") == nil, done)
	Check("the estimate was made at the pick", Has(log, "verdict PASS flight: the estimate was made") ~= nil)
	Check("the flight knew its time left", Has(log, "verdict PASS flight: the flight knew its time left") ~= nil, Has(log, "flight knows"))
	Check("the line has the path's time", Has(log, "verdict PASS flight: the flight line has the path") ~= nil)
	Check("the card has the path's time", Has(log, "verdict PASS flight: the departure card has the path") ~= nil, Has(log, "card time"))
	Check("the flight took what the card said", Has(log, "verdict PASS flight: the flight took what the card said") ~= nil,
		Has(log, "flight took"))
	Check("the flight's walked path logged at 30 yd/s", Has(log, "walked 2[12]%d%d yd by %d+ reads.*cruise %(median%) 30%.0 yd/s") ~= nil, Has(log, "walked"))
	Check("the landing's time logged against the estimate", Has(log, "landed; the flight measured 78.5 s") ~= nil, Has(log, "landed"))
	Check("the held time is put back", math.abs((ns.db.flightTimes["Stormwind > Sentinel Hill"] or 0) - before["Stormwind > Sentinel Hill"]) < 1e-9,
		ns.db.flightTimes["Stormwind > Sentinel Hill"])
	Check("the other route untouched", ns.db.flightTimes["Stormwind > Lakeshire"] == 113.2)
end

RunClient("forever")
print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
