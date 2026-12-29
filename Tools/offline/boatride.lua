-- Visions/BoatRide.lua on a pretend ship: run with
--   python -I Tools/offline/run.py Tools/offline/boatride.lua
-- A crossing with walking on deck and a loading screen, the dock countdown,
-- the way back, a run along the dock, a teleport, shared sightings, the
-- switches off.

-- luacheck: push ignore 111 112 113 121 122 212
local failed = 0
local function check(ok, what)
	print((ok and "PASS " or "FAIL ") .. what)
	if not ok then failed = failed + 1 end
end

---------------------------------------------------------------------------
local now, server = 100, 1800000000
local me = { x = 0, y = 0, map = 0, own = 0, nil_read = false }
local queue, sent, fired, handler = {}, {}, {}, nil
local docked = {}
local zone, subzone = "Riverglades", "Powderfuse Port"

GetTime = function() return now end
GetServerTime = function() return math.floor(server + now) end
UnitPosition = function()
	if me.nil_read then return nil end
	return me.x, me.y, 0, me.map
end
GetUnitSpeed = function() return me.own end
UnitName = function() return "Me" end
IsInInstance = function() return false end
UnitOnTaxi = function() return false end
IsFlying, IsFalling = function() return false end, function() return false end
IsInGuild = function() return true end
IsInGroup, IsInRaid = function() return false end, function() return false end
GetZoneText = function() return zone end
GetSubZoneText = function() return subzone end
C_ChatInfo = { SendAddonMessage = function(_, text, channel) sent[#sent + 1] = channel .. " " .. text end,
	RegisterAddonMessagePrefix = function() end }
CreateFrame = function()
	return { SetScript = function(_, _, f) handler = f end, RegisterEvent = function() end }
end

local function load(db, forever)
	queue, sent, fired, docked = {}, {}, {}, {}
	CinematicDB = {}
	local ns = { isForever = forever ~= false, DEFAULTS = {}, db = db, CardSamples = {},
		DOT = " · ", L = setmetatable({}, { __index = function(_, k) return k end }), Cards = {} }
	ns.TimedFile = function() return nil, nil, { After = function(d, f) queue[#queue + 1] = { at = now + d, f = f } end } end
	ns.Module = function(_, f) f() end
	ns.Setting = function(k) if k == "cards" then return true end return db[k] end
	ns.CardOn = function(id)
		if id == "boatDock" then return db.cardBoatDockOn end
		return db[id == "boatDeparture" and "cardBoatDepartureOn" or "cardBoatArrivalOn"]
	end
	-- (The dock card apart: the ride's two are counted in `fired`.)
	ns.Cards.Fire = function(id, card)
		local list = id == "boatDock" and docked or fired
		list[#list + 1] = { id = id, card = card, at = now }
	end
	ns.FlightClock = function(s) return ("%d:%02d"):format(math.floor(s / 60), math.floor(s % 60)) end
	-- (CardMoments.lua's, as it is there.)
	ns.TimeSaid = function(s)
		if db.cardDepartureClock == "clock" then return ns.FlightClock(s) end
		return s < 60 and "<1 min" or ("%d min"):format(math.floor(s / 60 + 0.5))
	end
	ns.FlightLineStart = function() end
	assert(loadfile("Visions/DockData.lua"))("Cinematic", ns)
	assert(loadfile("Visions/BoatRide.lua"))("Cinematic", ns)
	return ns
end

local function step(seconds, move)
	local stop = now + seconds
	while now < stop - 1e-6 do
		now = now + 0.1
		if move then move(0.1) end
		for i = #queue, 1, -1 do
			local timer = queue[i]
			if timer and timer.at <= now then
				table.remove(queue, i)
				timer.f()
			end
		end
	end
end
local function event(name, ...) handler(nil, name, ...) end

local POWDER = { map = 0, x = -8232, y = -5801 }
local WHEEDLE = { map = 1, x = -6933, y = -4951 }

-- A crossing of `length` seconds from one berth to the other, walking about on
-- deck if `walk`, the loading screen from 34 s to 44 s.
local function speedAt(t, length) return math.max(0, math.min(30, 3 * t, 3 * (length - t))) end
local function travelled(t, length)
	local d = 0
	for s = 0, t - 0.05, 0.1 do d = d + speedAt(s, length) * 0.1 end
	return d
end
local function cross(from, to, length, walk)
	local t, deck, dir = 0, 0, 1
	local loading = false
	step(length, function(dt)
		t = t + dt
		me.own = 0
		if walk and t > 15 and t < 55 then
			me.own = 7
			deck = deck + 7 * dt * dir
			if math.abs(deck) > 12 then dir = -dir end
		end
		if t < 34 then
			me.map, me.x, me.y = from.map, from.x - travelled(t, length), from.y + deck
		elseif t < 44 then
			if not loading then loading = true; me.nil_read = true; event("LOADING_SCREEN_ENABLED") end
		else
			if loading then
				loading = false
				me.nil_read = false
				me.map = to.map
				zone, subzone = "Tanaris", "Steamwheedle Port"
				if to == POWDER then zone, subzone = "Riverglades", "Powderfuse Port" end
				if to.zone then zone, subzone = to.zone, "" end
				event("LOADING_SCREEN_DISABLED")
			end
			me.map, me.x, me.y = to.map, to.x + (travelled(length, length) - travelled(t, length)), to.y + deck
		end
	end)
	me.own, me.map, me.x, me.y = 0, to.map, to.x, to.y + deck
end

---------------------------------------------------------------------------
local db = { cardBoatDepartureOn = true, cardBoatArrivalOn = true, cardBoatLine = true, cardBoatCountdown = true,
	shareData = true }
local ns = load(db)
local boat = ns.BoatRide

me.map, me.x, me.y = POWDER.map, POWDER.x, POWDER.y
event("PLAYER_ENTERING_WORLD")
step(20)
check(#fired == 0 and ns.BoatLine() == nil, "standing at a dock never ridden from: no card, no countdown")
local left = GetServerTime()
local midway -- the ride timer part way over
do
	local t = now + 20
	queue[#queue + 1] = { at = t, f = function() local d, g = ns.BoatLine(); midway = { d, g } end }
end
cross(POWDER, WHEEDLE, 71.5, true)
check(midway and midway[1] == 71.5 and midway[2] > 15 and midway[2] < 25,
	"ride timer: the measured crossing, " .. tostring(midway and midway[2]) .. " s in")
local first = fired[1]
check(first and first.id == "boatDeparture" and first.card.name == "Steamwheedle Port" and first.card.meta == "Sailing to",
	"departure card names the other port")
check(first and first.card.sub:find("Tanaris", 1, true) and first.card.sub:find("%d min"),
	"...with its zone and the measured time (" .. tostring(first and first.card.sub) .. ")")
check(first and first.at - (now - 71.5) < 12, "...within 12 s of leaving")
local seen = boat.Data().seen[11391]
check(seen and seen.i == 2 and seen.grade == "exact" and math.abs(seen.at - left) <= 2,
	"the departure is saved, exact, to " .. tostring(seen and seen.at - left) .. " s")
check(sent[1] and sent[1]:match("^GUILD 1 11391 2 %d+$"), "...and shared with the guild (" .. tostring(sent[1]) .. ")")
do
	check(ns.BoatLine() == nil, "the crossing's time is up: the ride timer is gone")
	check(ns.BoatLate() >= 3 and ns.BoatLate() < 12, "...noticed " .. tostring(ns.BoatLate()) .. " s after leaving")
end
step(8)
local arrival = fired[2]
check(arrival and arrival.id == "boatArrival" and arrival.card.name == "Steamwheedle Port", "arrival card as it docks")
check(arrival and arrival.card.meta == "Arrived", "...with no time on it")
local took = boat.Data().trips["11391:2"]
check(took and math.abs(took - 71.5) < 3, "the crossing is learned: " .. tostring(took) .. " s")
check(boat.Data().ports["11391:1"] == "Steamwheedle Port, Tanaris", "the port's name is kept from the game")
-- (A kept game word never renames a place we name ourselves, qc211.)
boat.Data().ports["11391:2"] = "Some Camp, Riverglades" -- ("the way back" below)
check(ns.BoatLine() == nil, "you're off: no line left up and no countdown")
-- (Leave the dock and come back.)
me.x = WHEEDLE.x + 1000
step(10)
me.x = WHEEDLE.x
step(5)
do
	local duration, filled, said = ns.BoatLine()
	check(said == "<1 min" or (said and said:find("^%d+ min$")), "countdown while it's in, rounded: " .. tostring(said))
	step(3)
	local _, later = ns.BoatLine()
	check(duration == 63 and later < filled, "...its bar drains as it waits")
	db.cardDepartureClock = "clock"
	step(1)
	local _, _, exact = ns.BoatLine()
	check(exact and exact:find("^%d+:%d%d$"), "Time left on Minutes and seconds: " .. tostring(exact))
	db.cardDepartureClock = "none"
	step(1)
	local _, _, none = ns.BoatLine()
	check(none == "", "Time left on Don't show: no time")
	db.cardDepartureClock = nil
end
-- (Stay past the next departure, then ride back.)
local due = boat.NextLeaves(11391, 1, GetServerTime())
step(due - GetServerTime())
fired = {}
cross(WHEEDLE, POWDER, 73.4, false)
step(8)
check(fired[1] and fired[1].card.name == "Powderfuse Port", "the way back: departure card")
check(fired[2] and fired[2].id == "boatArrival", "...and arrival card")
check(boat.Data().trips["11391:1"] and math.abs(boat.Data().trips["11391:1"] - 73.4) < 3, "...and its crossing learned")

-- Walking off the moment it docks, turning and stopping: the ride still ends.
do
	local n3 = load(db)
	zone, subzone = "Riverglades", "Powderfuse Port"
	me.map, me.x, me.y, me.own = POWDER.map, POWDER.x, POWDER.y, 0
	event("PLAYER_ENTERING_WORLD")
	step(10)
	cross(POWDER, WHEEDLE, 71.5, false)
	for _ = 1, 4 do
		me.own = 7
		step(1.5, function(dt) me.x = me.x + 7 * dt end)
		me.own = 0
		step(0.6)
		me.own = 7
		step(1.5, function(dt) me.y = me.y + 7 * dt end)
		me.own = 0
		step(0.6)
	end
	check(#fired == 2 and n3.BoatRide.State() == nil, "walking off with stops and turns: the ride ends (" .. #fired .. ")")
	ns, boat = n3, n3.BoatRide
end

-- Away on foot: a countdown only at the dock.
me.map, me.x, me.y, subzone = POWDER.map, POWDER.x + 500, POWDER.y, ""
step(10)
check(ns.BoatLine() == nil, "no countdown away from the dock")

-- A countdown once the ship is away.
me.x, me.y = POWDER.x, POWDER.y
step(10)
do
	local leaves = boat.NextLeaves(11391, 2, GetServerTime())
	step(leaves - GetServerTime() + 5)
	local _, filled, said = ns.BoatLine()
	step(3)
	local _, later = ns.BoatLine()
	check((said == "<1 min" or (said and said:find("^%d+ min$"))) and later > filled,
		"while it's away the bar fills: " .. tostring(said))
end

-- Running the dock at mount speed, and a teleport.
fired = {}
me.x, me.y = POWDER.x - 40, POWDER.y
step(10)
me.own = 14
step(8, function(dt) me.x = me.x + 14 * dt end)
me.own = 0
step(8)
check(#fired == 0, "running the dock on a mount fires nothing")
me.x, me.y = POWDER.x + 1000, POWDER.y
step(10)
check(#fired == 0, "a teleport fires nothing")

-- Shared sightings.
local at = GetServerTime()
local function hear(text, sender) boat.Heard("CineBoat", text, "GUILD", sender or "Friend-Realm"); now = now + 6 end
boat.Data().seen[11391] = nil
hear("1 11391 1 " .. at)
check(boat.Data().seen[11391] and boat.Data().seen[11391].grade == "shared", "a friend's sighting is taken")
boat.Data().seen[11391] = nil
for _, bad in ipairs({ "1 99 1 " .. at, "1 11391 7 " .. at, "1 11391 1 " .. (at + 500), "1 11391 1 " .. (at - 90000),
	"2 11391 1 " .. at, "junk", ("1"):rep(60) }) do
	hear(bad, "Other-Realm")
end
check(boat.Data().seen[11391] == nil, "a wrong line, berth, time or shape is refused")
hear("1 11391 1 " .. at, "Me-Realm")
check(boat.Data().seen[11391] == nil, "your own message coming back is left")
boat.Saw(11391, 1, at, "exact")
hear("1 11391 1 " .. (at + 40))
check(boat.Data().seen[11391].grade == "exact", "one that disagrees with yours is not taken")
db.shareData = false
boat.Data().seen[11391] = nil
hear("1 11391 1 " .. at)
check(boat.Data().seen[11391] == nil, "sharing off: nothing is taken")

-- A stale sighting.
boat.Data().seen[11391] = { i = 1, at = GetServerTime() - 7 * 3600, grade = "exact" }
check(boat.NextLeaves(11391, 1, GetServerTime()) == nil, "a sighting six hours old shows nothing")

-- The dock card: once as you come to a dock.
do
	local db2 = { cardBoatDockOn = true, cardBoatDepartureOn = true, cardBoatArrivalOn = true,
		cardBoatCountdown = true }
	local n2 = load(db2)
	me.map, me.x, me.y, me.own = POWDER.map, POWDER.x + 1000, POWDER.y, 0
	event("PLAYER_ENTERING_WORLD")
	step(10)
	check(#docked == 0, "no dock card away from a dock")
	me.x = POWDER.x + 20
	step(10)
	local card = docked[1] and docked[1].card
	check(#docked == 1 and card.name == "Steamwheedle Port" and card.meta == "Boat to" and card.sub == "Tanaris",
		"coming to a dock: one card, where it goes (" .. tostring(card and card.sub) .. ")")
	me.x = POWDER.x + 150
	step(10)
	me.x = POWDER.x
	step(10)
	check(#docked == 1, "stepping off the dock and back: no second card")
	zone, subzone = "Riverglades", "Powderfuse Port"
	cross(POWDER, WHEEDLE, 71.5, false)
	step(20)
	check(#docked == 1 and #fired == 2, "landing: the arrival card, no dock card (" .. #docked .. " dock, " ..
		#fired .. " ride: " .. tostring(docked[2] and docked[2].card.name) .. ")")
	me.x = WHEEDLE.x + 1000
	step(10)
	me.x = WHEEDLE.x
	step(10)
	card = docked[2] and docked[2].card
	check(#docked == 2 and card.name == "Powderfuse Port" and ((card.sub or ""):find("in %d+ min") or (card.sub or ""):find("in <1 min", 1, false)),
		"back after leaving: a card with the time (" .. tostring(card and card.sub) .. ")")
	me.x = WHEEDLE.x + 1000
	step(10)
	db2.cardBoatDockOn = false
	me.x = WHEEDLE.x
	step(10)
	check(#docked == 2, "its row off: no card")
	-- (Menethil's pier is on two lines in the tables, one of them unnamed.)
	db2.cardBoatDockOn = true
	me.map, me.x, me.y = 0, -3709, -575
	step(10)
	card = docked[3] and docked[3].card
	check(card and card.name == "Southshore", "Menethil's pier: the three-stop boat's next port (" ..
		tostring(card and card.name) .. ")")
	me.map, me.x, me.y = 1, -802, 367
	step(10)
	card = docked[4] and docked[4].card
	check(card and card.meta == "Airship to" and card.name == "Zephras Isle", "Mulgore's airship by its name (" ..
		tostring(card and card.meta) .. " " .. tostring(card and card.name) .. ")")
	n2.BoatRide.Forget()
end

-- A tower's two docks (Orgrimmar: Grom'gol's and Undercity's, 51 yards apart).
do
	local db3 = { cardBoatDockOn = true, cardBoatDepartureOn = true, cardBoatArrivalOn = true,
		cardBoatCountdown = true }
	local n3 = load(db3)
	local grom, under = { x = 1361, y = -4631 }, { x = 1318, y = -4658 }
	local function at(x, y, seconds) me.map, me.x, me.y, me.own = 1, x, y, 0; step(seconds) end
	local function between(seconds) at(1332, -4624, seconds) end
	at(1332, -3000, 1)
	event("PLAYER_ENTERING_WORLD")
	step(5)
	between(5)
	local card = docked[1] and docked[1].card
	check(#docked == 1 and card.meta == "Zeppelins to" and card.name == "Grom'gol · Undercity",
		"at a tower: one card for both (" .. tostring(card and card.name) .. ")")
	between(30)
	check(#docked == 1 and n3.BoatLine() == nil, "no times: no turns and no countdown")
	at(under.x, under.y, 1)
	between(2)
	check(#docked == 1, "running past a dock: no card")
	at(under.x, under.y, 5)
	card = docked[2] and docked[2].card
	check(#docked == 2 and card.name == "Undercity", "standing at one dock: its card (" ..
		tostring(card and card.name) .. ")")
	at(grom.x, grom.y, 5)
	check(#docked == 3 and docked[3].card.name == "Grom'gol", "...and the other's at the other")
	at(under.x, under.y, 5)
	check(#docked == 3, "back again: no repeat")

	-- With a time to say of each.
	at(1332, -3000, 5)
	local data = n3.BoatRide.Data()
	for _, path in ipairs({ 285, 302 }) do
		data.loops[path] = { 300, 1 }
		local stop = path == 285 and 2 or 1
		data.seen[path] = { i = stop, at = GetServerTime() - 100, grade = "exact" }
	end
	docked = {}
	between(9)
	check(#docked == 1, "the climb: only the tower's card (" .. #docked .. ")")
	between(60)
	local names = {}
	for i = 2, #docked do names[#names + 1] = docked[i].card.name end
	check(table.concat(names, " ") == "Grom'gol Undercity Grom'gol Undercity",
		"then they take turns, two rounds: " .. table.concat(names, " "))
	check((docked[2] and docked[2].card.sub or ""):find("in "), "...each with its time (" ..
		tostring(docked[2] and docked[2].card.sub) .. ")")
	check(n3.BoatLine() == nil, "between the docks: no countdown")
	at(under.x, under.y, 5)
	local _, _, said = n3.BoatLine()
	check(said ~= nil, "at one dock: its countdown (" .. tostring(said) .. ")")
	between(1)
	check(n3.BoatLine() == nil, "stepping back between: it goes")

	-- Landing where the game gives no subzone: our name for the port.
	docked, fired = {}, {}
	at(1332, -3000, 5)
	at(under.x, under.y, 5)
	cross({ map = 1, x = under.x, y = under.y }, { map = 0, x = 2062, y = 293, zone = "Tirisfal Glades" }, 100, false)
	step(8)
	local last = fired[#fired]
	check(last and last.id == "boatArrival" and last.card.name == "Undercity", "no subzone: the port's name (" ..
		tostring(last and last.card.name) .. ")")

	-- Off the ride: the other dock of that tower (Grom'gol's, 58 yards over).
	local function there(x, y, seconds) me.map, me.x, me.y, me.own = 0, x, y, 0; step(seconds) end
	docked = {}
	there(2062, 293, 8)
	there(2062, 264, 8)
	check(#docked == 0 and n3.BoatLine() == nil, "off the ride: nothing where you landed or between (" .. #docked .. ")")
	there(2063, 235, 6)
	check(#docked == 1 and docked[1].card.name == "Grom'gol", "the other dock: its card (" ..
		tostring(docked[1] and docked[1].card.name) .. ")")
	there(2062, 293, 8)
	there(2063, 235, 8)
	check(#docked == 1, "back and forth again: no repeat (" .. #docked .. ")")
	n3.BoatRide.Forget()
end

-- Everything off: no timer is set. Retail: the file does nothing.
load({ cardBoatDockOn = false, cardBoatDepartureOn = false, cardBoatArrivalOn = false, shareData = true })
event("PLAYER_ENTERING_WORLD")
check(#queue == 0, "rows off, sharing on: nothing runs")
ns = load(db, false)
check(ns.BoatRide == nil and ns.BOAT_DOCKS == nil, "retail: not loaded")

if failed > 0 then error(failed .. " FAILED") end
print("ALL PASS")
-- luacheck: pop
