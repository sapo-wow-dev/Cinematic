-- /cine debug boatcards: the boat and zeppelin cards as built
-- (Visions/BoatRide.lua). Ride a boat: departure card, ride timer, arrival
-- card, dock countdown. /cine debug zeppelincards: the same on a zeppelin.
-- Dev copy only.
local _, ns = ...

local fired = {} -- this run's ride cards, in order
local docked = {} -- ...and its dock cards
local hooked = false
local function Hook()
	if hooked or not (ns.Cards and ns.Cards.Fire) then return end
	hooked = true
	hooksecurefunc(ns.Cards, "Fire", function(id, card)
		if id == "boatDeparture" or id == "boatArrival" then fired[#fired + 1] = { id = id, card = card, at = GetTime() } end
		if id == "boatDock" then docked[#docked + 1] = card end
	end)
end

local function Says(card) return ("%q / %q / %q"):format(tostring(card.meta), tostring(card.name), tostring(card.sub)) end
local function Riding() local ride = ns.BoatRide.State() return ride end
local function LineUp()
	local line = ns.FlightLineFrame
	return line ~= nil and line:IsShown() and line:GetAlpha() > 0.8
end

-- One ride, from a docked ship to the other end. `kind`: "boat" or "zeppelin".
-- How far a place is from each berth near it: a tower's two lines sit about
-- BoatRide.lua's 60 yards apart, so a line not told is read from this.
local function Berths(r, when, map, x, y)
	local near = {}
	for path, list in pairs(ns.BOAT_DOCKS or {}) do
		for i, berth in ipairs(list) do
			if map and x and berth[1] == map then
				local d = math.sqrt((berth[2] - x) ^ 2 + (berth[3] - y) ^ 2)
				if d < 400 then near[#near + 1] = ("%d/%d %.0f yd"):format(path, i, d) end
			end
		end
	end
	table.sort(near)
	r:Log(("berths %s (map %s, %s, %s): %s"):format(when, tostring(map), x and ("%.0f"):format(x) or "?",
		y and ("%.0f"):format(y) or "?", #near > 0 and table.concat(near, ", ") or "none within 400 yd"))
end

-- Waits for a dock card `want` takes, logging your yards to each berth every 2 s.
local function WaitDock(r, what, want)
	local had, logged = #docked, 0
	local got = r:WaitFor(what, { handsOff = false, buttons = { "No card came" }, check = function()
		if GetTime() - logged >= 2 then
			logged = GetTime()
			local x, y, _, map = UnitPosition("player")
			Berths(r, "walking", map, x, y)
		end
		for i = had + 1, #docked do
			if want(docked[i]) then return true end
		end
		return false
	end })
	local x, y, _, map = UnitPosition("player")
	Berths(r, "as the wait ended", map, x, y)
	for i = had + 1, #docked do r:Log("dock card: " .. Says(docked[i])) end
	return got ~= "button" and docked[#docked] or nil
end

-- "the X zeppelin": where the tower's other one goes from where you stand (the
-- dock you just left: the nearest berth).
local ENDS = { [285] = { "Grom'gol", "Orgrimmar" }, [301] = { "Grom'gol", "Undercity" },
	[302] = { "Orgrimmar", "Undercity" } }
local function OtherZeppelin()
	local x, y, _, map = UnitPosition("player")
	local best, here, stop
	for path in pairs(ENDS) do
		for i, berth in ipairs((ns.BOAT_DOCKS or {})[path] or {}) do
			local d = x and berth[1] == map and (berth[2] - x) ^ 2 + (berth[3] - y) ^ 2
			if d and (not best or d < best) then best, here, stop = d, path, i end
		end
	end
	if not here then return "the other zeppelin" end
	for path, ends in pairs(ENDS) do
		for i, berth in ipairs((ns.BOAT_DOCKS or {})[path] or {}) do
			local mine = ns.BOAT_DOCKS[here][stop]
			if path ~= here and berth[1] == mine[1]
				and (berth[2] - mine[2]) ^ 2 + (berth[3] - mine[3]) ^ 2 <= 100 * 100 then
				return "the " .. ends[3 - i] .. " zeppelin"
			end
		end
	end
	return "the other zeppelin"
end

local function Ride(r, kind)
	-- (Both rows must be able to show before you sail: q6269 rode a whole
	-- crossing with Card Vision off and no card could come, 2026-12-20.)
	local _, why = ns.CardAllowed("boatDeparture")
	if not r:Verdict(ns.CardOn("boatDock") and ns.CardOn("boatDeparture") and ns.CardOn("boatArrival"),
		kind .. ": the three boat rows can show (" .. tostring(why or "yes") .. ")") then return end
	wipe(fired)
	wipe(docked)
	ns.BoatRide.Ungreet() -- (the card again, if you're there already)
	r:WaitFor(("Go to a %s dock. Don't board yet."):format(kind),
		{ handsOff = false, check = function() return docked[1] ~= nil or Riding() ~= nil end })
	local dock = docked[1]
	do
		local x, y, _, map = UnitPosition("player")
		Berths(r, "where the dock wait ended", map, x, y)
	end
	if dock then r:Log("dock card: " .. Says(dock)) end
	r:Verdict(dock ~= nil, kind .. ": dock card as you come to the dock")
	if dock and not Riding() then
		r:Sleep(1.5)
		r:Shot(kind .. " dock card")
	end
	-- (The countdown, if this dock's ship has been seen: the time alone,
	-- draining while it waits.)
	local _, filled, said = ns.BoatLine()
	if said then
		r:Sleep(3)
		local _, later, now = ns.BoatLine()
		local _, dockPath, dockStop = ns.BoatRide.State()
		r:Log(("countdown: %s filled %s, then %s filled %s (dock %s/%s)"):format(said, tostring(filled), tostring(now),
			tostring(later), tostring(dockPath), tostring(dockStop)))
		-- (Rounded by default; to the second or not at all as Time left says.)
		local form = ns.db.cardDepartureClock
		local good = said == "<1 min" or said:find("^%d+ min$") ~= nil
		if form == "clock" then good = said:find("^~?%d+:%d%d$") ~= nil elseif form == "none" then good = said == "" end
		r:Verdict(good, kind .. ": the countdown is the time alone (" .. said .. ", Time left " .. tostring(form) .. ")")
		r:Verdict(LineUp(), kind .. ": countdown at the dock")
		r:Shot(kind .. " countdown", { behind = ns.FlightLineFrame })
	else
		r:Skip(kind .. ": no countdown, this dock's ship not seen yet")
	end
	r:WaitFor("Board it and stay aboard.",{ handsOff = false, check = function() return Riding() ~= nil end })
	local boarded = GetTime()
	local ride = Riding()
	r:Log(("boarded: path=%s from stop %s, departed %s, exact=%s"):format(tostring(ride.path), tostring(ride.i),
		tostring(ride.departServer), tostring(ride.exact)))
	Berths(r, "where you boarded", ns.BoatRide.Calm())
	r:Verdict(ride.path ~= nil, kind .. ": the line was told from where you boarded")
	r:Sleep(1.5)
	local departure = fired[1]
	if departure then r:Log("departure card: " .. Says(departure.card)) end
	r:Verdict(departure ~= nil and departure.id == "boatDeparture", kind .. ": departure card fired")
	if departure then r:Shot(kind .. " departure card") end
	local trip = ride.path and ns.BoatRide.Trip(ride.path, ride.i)
	if trip then
		r:WaitFor("Stay aboard.", { handsOff = true, check = function() return LineUp() or not Riding() end })
		r:Verdict(LineUp(), kind .. ": ride timer line up")
		if LineUp() then
			r:Shot(kind .. " ride timer", { behind = ns.FlightLineFrame })
			-- (Still up after the shot: q579b's had faded before its picture.)
			r:Verdict(LineUp(), kind .. ": ride timer still up after its shot (alpha " ..
				("%.2f"):format(ns.FlightLineFrame:GetAlpha()) .. ")")
		end
		-- (Its second showing: the last seconds of the crossing.)
		r:WaitFor("Stay aboard.", { handsOff = true, check = function() return not LineUp() or not Riding() end })
		r:WaitFor("Stay aboard.", { handsOff = true, check = function() return LineUp() or not Riding() end })
		local back = Riding() ~= nil and LineUp()
		r:Verdict(back, kind .. ": ride timer back near the end")
		if back then r:Shot(kind .. " ride timer at the end", { behind = ns.FlightLineFrame }) end
	else
		r:Skip(kind .. ": no crossing time yet, so no ride timer this first time")
	end
	r:WaitFor("Stay aboard until it docks. Nothing to do.", { handsOff = true, check = function() return not Riding() end })
	r:Sleep(1.5)
	local took = ride.path and ns.BoatRide.Data().trips[ride.path .. ":" .. ride.i]
	r:Log(("landed after %.1f s aboard; crossing saved=%s"):format(GetTime() - boarded, tostring(took)))
	local arrival = fired[#fired]
	if arrival then r:Log("arrival card: " .. Says(arrival.card)) end
	r:Verdict(arrival ~= nil and arrival.id == "boatArrival", kind .. ": arrival card fired")
	r:Verdict(arrival ~= nil and arrival.card.meta == ns.L["Arrived"], kind .. ": no time on the arrival card")
	r:Verdict(#fired == 2, kind .. ": two cards in all (" .. #fired .. ")")
	if arrival then r:Shot(kind .. " arrival card") end
	-- (Off the ship: nothing of the ride left on screen, no new dock card. A
	-- tower gives up to three before you board.)
	local atLanding = #docked
	r:WaitFor("Step off onto the dock.", { handsOff = false, check = function()
		local moving = (GetUnitSpeed("player") or 0) > 0
		return moving
	end })
	r:Sleep(4)
	r:Verdict(ns.BoatLine() == nil and not LineUp(), kind .. ": no line or countdown once you're off")
	r:Verdict(#docked == atLanding, kind .. ": no dock card again after landing (" .. #docked - atLanding .. " new)")
	r:Shot(kind .. " after stepping off")
	-- (A tower's other zeppelin: its card as you walk over to it.)
	if kind == "zeppelin" then
		local where = OtherZeppelin()
		local other = WaitDock(r, "Walk to where you board " .. where .. " and stand still.",
			function(card) return card.meta == ns.L["Zeppelin to"] end)
		r:Verdict(other ~= nil, kind .. ": the other dock's card after the ride")
		if other then
			r:Sleep(1.5)
			r:Shot(kind .. " other dock card")
		end
	end
end

ns.TestKit.Define({
	name = "boatcards",
	key = "boatCardsTest",
	title = "Boat and zeppelin cards",
	about = "the departure and arrival cards, ride timer and dock countdown on a real boat",
	needs = "A boat dock; walk about the deck as it leaves (about 5 minutes, mostly riding)",
	cineMode = true,
	settings = { "cards", "cardBoatDockOn", "cardBoatDepartureOn", "cardBoatArrivalOn", "cardBoatLine",
		"cardBoatCountdown", "shareData", "cardDepartureLineEdges" },
	files = { "Visions/BoatRide.lua", "Visions/FlightLine.lua" },
	steps = {
		{ key = "menu", title = "the new settings", proven = "boatcards run 7: the share switch and the three rows",
			run = function(r)
			if not r:Verdict(ns.BoatRide ~= nil, "boat cards loaded (Forever, Visions)") then return end
			Hook()
			for _, key in ipairs({ "cards", "cardBoatDockOn", "cardBoatDepartureOn", "cardBoatArrivalOn", "cardBoatLine",
				"cardBoatCountdown", "shareData" }) do
				r:Set(key, true)
			end
			r:Set("cardDepartureLineEdges", 8) -- (the line's start and end, what the boat step checks)
			ns.BoatWake()
			r:Verdict(ns.OpenSettingByKey("shareData") and true or false, "the share switch is on General's Settings tab")
			r:Sleep(1)
			r:Shot("General page with the share switch", { behind = SettingsPanel })
			r:Verdict(ns.OpenSettingByKey("cardBoatDepartureOn") and true or false, "the Boat departure row is on Card Vision")
			r:Sleep(1)
			r:Shot("Card Vision page", { behind = SettingsPanel })
			ns.TestKit.CloseSettings()
		end },
		{ key = "boat", title = "ride a boat", run = function(r)
			if not ns.BoatRide then return r:Skip("boat cards not loaded") end
			Hook()
			ns.BoatWake()
			ns.TestSteps.Cine(r, true)
			Ride(r, "boat")
		end },
	},
})

-- A zeppelin tower's two docks, on foot: one card for both as you come up, then
-- each dock's own as you stand by it. Logs your yards to each berth every 2 s,
-- so a dock spot further than BoatRide.lua's 15 yards shows in the log.
ns.TestKit.Define({
	name = "zeppelindocks",
	key = "zeppelinDocksTest",
	title = "Zeppelin tower cards",
	about = "the cards at a tower with two zeppelins, on foot",
	needs = "Start at the foot of a zeppelin tower (Orgrimmar is fine). No ride: don't board",
	cineMode = true,
	settings = { "cards", "cardBoatDockOn" },
	files = { "Visions/BoatRide.lua" },
	steps = {
		{ key = "tower", title = "walk a tower's two docks", run = function(r)
			if not ns.BoatRide then return r:Skip("boat cards not loaded") end
			Hook()
			r:Set("cards", true)
			r:Set("cardBoatDockOn", true)
			ns.BoatWake()
			ns.TestSteps.Cine(r, true)
			wipe(docked)
			ns.BoatRide.Ungreet()
			local function Both(card) return card.meta == ns.L["Zeppelins to"] end
			local function One(card) return card.meta == ns.L["Zeppelin to"] end
			local both = WaitDock(r, "Go up the tower. Don't board.", Both)
			r:Verdict(both ~= nil, "one card for both docks as you come up")
			if both then
				r:Sleep(1.5)
				r:Shot("tower card")
			end
			local first = WaitDock(r, "Stand still at one zeppelin's boarding spot.", One)
			r:Verdict(first ~= nil, "standing at one dock: its own card")
			if first then
				r:Sleep(1.5)
				r:Shot("first dock card")
			end
			local second = WaitDock(r, "Now stand still at the other one.", function(card)
				return One(card) and not (first and card.name == first.name)
			end)
			r:Verdict(second ~= nil, "the other dock: its own card")
			if second then
				r:Sleep(1.5)
				r:Shot("second dock card")
			end
		end },
	},
})

-- Zeppelins on their own, after boats (the user, 2026-12-20). The tram isn't
-- built: it's not in the game's route tables.
ns.TestKit.Define({
	name = "zeppelincards",
	key = "zeppelinCardsTest",
	title = "Zeppelin cards",
	about = "the same cards, timer and countdown from a zeppelin tower",
	needs = "A zeppelin tower: Orgrimmar, Undercity or Grom'gol (one ride, mostly waiting)",
	cineMode = true,
	settings = { "cards", "cardBoatDockOn", "cardBoatDepartureOn", "cardBoatArrivalOn", "cardBoatLine", "cardBoatCountdown" },
	files = { "Visions/BoatRide.lua", "Visions/FlightLine.lua" },
	steps = {
		{ key = "zeppelin", title = "ride a zeppelin", run = function(r)
			if not ns.BoatRide then return r:Skip("boat cards not loaded") end
			Hook()
			for _, key in ipairs({ "cards", "cardBoatDockOn", "cardBoatDepartureOn", "cardBoatArrivalOn", "cardBoatLine",
				"cardBoatCountdown" }) do
				r:Set(key, true)
			end
			ns.BoatWake()
			ns.TestSteps.Cine(r, true)
			Ride(r, "zeppelin")
		end },
	},
})
