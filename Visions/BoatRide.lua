-- Boat and zeppelin cards (WoW Forever): the Boat dock, departure and arrival
-- cards, the ride timer and the dock countdown (both on FlightLine.lua's
-- line).The game says nothing about a ship, so it's told by where you are
-- (rule forever.transport.ship-reads): aboard is your place moving EXCESS
-- yards a second faster than your own speed for RISE seconds, from a dock in
-- DockData.lua. Times are learned from your own rides (CinematicDB.boatData),
-- and, with General's Share data with other Cinematic players on, a departure
-- you watched goes to your guild and party.
-- Cost: nothing while the three rows and sharing are off. On: one look every
-- FAR seconds away from a dock, every NEAR by one or aboard; away from a dock
-- a look makes no table or string, at one with a sighting a few short strings.

local _, ns = ...
if not ns.isForever then return end
local _, _, C_Timer = ns.TimedFile("Visions/BoatRide.lua")
ns.Module("visions", function() -- (the rest of this file: only with Visions loaded, Modules.lua)
local L = ns.L
local DEFAULTS = ns.DEFAULTS

-- (The three rows: on for a new install and a Reset, the user, 2026-12-20;
-- a player from before keeps them off, Migrations.lua.)
DEFAULTS.cardBoatDockOn = true
DEFAULTS.cardBoatDepartureOn = true
DEFAULTS.cardBoatArrivalOn = true
DEFAULTS.cardBoatLine = true      -- (the ride timer, while the departure row is ticked)
DEFAULTS.cardBoatCountdown = true -- (the dock countdown, the same)

local DOCKS = ns.BOAT_DOCKS
local GetServerTime = _G.GetServerTime
local NEAR, FAR = 0.5, 3   -- seconds between looks
local CLOSE = 300          -- yards from a dock the near looks start
local BERTH = 60           -- yards from a berth that count as at it
local EXCESS = 6           -- yards a second over your own speed: a ship under you
local RISE = 3             -- seconds of it before you're aboard
local CALM = 1.5           -- ...and under this it isn't moving
local DOCKED = 4           -- seconds of calm that end a ride
local JUMP = 150           -- yards in one look: a teleport, not a ship
local TOWER = 100          -- yards: two lines' berths this near are one tower's
local AT = 15              -- yards from a berth that count as standing at that one of the two
local STAY = 2             -- ...for this many seconds (running past doesn't count)
local FIRST_TURN = 10      -- seconds after the tower's card before its two take turns (the climb)
local TURN = 8             -- seconds each turn has
local TURNS = 4            -- two rounds, then quiet
local DOCK_EXTRA = 3       -- seconds a ship sits at a dock over its table wait (63 for 60)
local ABOUT_AFTER = 3600   -- a sighting this old reads "about"
local STALE = 6 * 3600     -- ...and this old is not shown (a restart may have come)
local TOLERANCE = 3        -- seconds a departure may be off the schedule
local PREFIX = "CineBoat"

-- Each line's kind and our names for its berths, in DockData.lua's order. A
-- line not here (or a berth without a name) is named once you've arrived there:
-- the game's own zone words are kept.
local LINES = {
	[241] = { "boat", "Ratchet, The Barrens", "Booty Bay, Stranglethorn Vale" },
	[285] = { "zeppelin", "Grom'gol, Stranglethorn Vale", "Orgrimmar, Durotar" },
	[292] = { "boat", "Menethil Harbor, Wetlands", "Theramore, Dustwallow Marsh" },
	[293] = { "boat", "Rut'theran Village, Teldrassil", "Auberdine, Darkshore" },
	-- (Not 295, Menethil-Auberdine direct: the boat goes round by Southshore.)
	[11167] = { "boat", "Menethil Harbor, Wetlands", "Southshore, Hillsbrad Foothills", "Auberdine, Darkshore" },
	[301] = { "zeppelin", "Grom'gol, Stranglethorn Vale", "Undercity, Tirisfal Glades" },
	[302] = { "zeppelin", "Orgrimmar, Durotar", "Undercity, Tirisfal Glades" },
	[303] = { "boat", "Feathermoon Stronghold, Feralas", "The Forgotten Coast, Feralas" },
	[11391] = { "boat", "Steamwheedle Port, Tanaris", "Powderfuse Port, Riverglades" },
	[11398] = { "airship", "Dalaran City", "Zephras Isle" },
	[11457] = { "airship", "Skywatcher Plateau, Mulgore", "Zephras Isle" },
	[11616] = { "boat", "Auberdine, Darkshore", "Stormwind Harbor, Stormwind City" },
}
-- Crossing times we measured, [path][from berth] (boatprobe, 2026-12-20).
local MEASURED = { [11391] = { 73.4, 71.5 } }
local MEASURED_LOOP = { [11391] = 271 }

-- Each path's berths without a repeat (303 waits twice at one berth): the
-- ship goes 1, 2, ... n, 1.
local STOPS = {} -- (303 waits twice at one berth: one stop, the waits added)
local function Same(a, b) return a and a[1] == b[1] and a[2] == b[2] and a[3] == b[3] end
for path, list in pairs(DOCKS or {}) do
	local stops = {}
	for _, berth in ipairs(list) do
		local same = (Same(stops[#stops], berth) and stops[#stops]) or (#stops > 1 and Same(stops[1], berth) and stops[1])
		if same then
			same[4] = same[4] + berth[4]
		else
			stops[#stops + 1] = { berth[1], berth[2], berth[3], berth[4] }
		end
	end
	if #stops > 1 then STOPS[path] = stops end
end

-- A tower's other dock, by path * 10 + stop: { path, stop }. Both lines ones we
-- know, going different places (the zeppelins at Orgrimmar, Undercity and
-- Grom'gol: 51 to 60 yards apart).
local PARTNER = {}
for path, stops in pairs(STOPS) do
	for i = 1, #stops do
		local a = stops[i]
		for other, theirs in pairs(STOPS) do
			for k = 1, #theirs do
				local b = theirs[k]
				if other ~= path and LINES[path] and LINES[other] and a[1] == b[1]
					and (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2 <= TOWER * TOWER then
					PARTNER[path * 10 + i] = { other, k }
				end
			end
		end
	end
end

local function Secret(value) return issecretvalue ~= nil and value ~= nil and issecretvalue(value) end

local function Data()
	CinematicDB = CinematicDB or {}
	local data = CinematicDB.boatData
	if type(data) ~= "table" then data = {}; CinematicDB.boatData = data end
	data.trips = data.trips or {}
	data.ports = data.ports or {}
	data.seen = data.seen or {}
	data.loops = data.loops or {} -- [path] = { seconds, over how many round trips }
	return data
end

-- The nearest stop to a place: its yards, path and index (nil: none on this map).
local function Nearest(map, x, y)
	local best, bestPath, bestStop
	for path, stops in pairs(STOPS) do
		for i = 1, #stops do
			local berth = stops[i]
			if berth[1] == map then
				local dx, dy = berth[2] - x, berth[3] - y
				local d = dx * dx + dy * dy
				-- (Menethil's pier is in two lines: the one we have names for.)
				if not best or d < best or (d == best and LINES[path]) then best, bestPath, bestStop = d, path, i end
			end
		end
	end
	return best and math.sqrt(best), bestPath, bestStop
end

local function Next(path, i) return i % #STOPS[path] + 1 end

local function Trip(path, i)
	return Data().trips[path .. ":" .. i] or (MEASURED[path] and MEASURED[path][i])
end

local function Wait(path, i) return STOPS[path][i][4] + DOCK_EXTRA end

-- A round trip (nil until every leg's time is known).
local function Loop(path)
	local measured = Data().loops[path]
	if measured then return measured[1] end
	if MEASURED_LOOP[path] then return MEASURED_LOOP[path] end
	local total = 0
	for i = 1, #STOPS[path] do
		local trip = Trip(path, i)
		if not trip then return nil end
		total = total + trip + Wait(path, i)
	end
	return total
end

local function PortName(path, i)
	-- (Ours first, so a place reads the same on every card, qc211.)
	local line = LINES[path]
	return line and line[i + 1] and L[line[i + 1]] or Data().ports[path .. ":" .. i]
end

local function PlaceParts(place)
	local name, sub = (place or ""):match("^(.-),%s*(.+)$")
	if not name then return place or "", "" end
	return name, sub
end

local function Meta(path)
	local kind = LINES[path] and LINES[path][1]
	return kind == "boat" and L["Sailing to"] or (kind == "zeppelin" or kind == "airship") and L["Flying to"] or L["Heading to"]
end

-- At a dock: what the port after it is.
local function ToWords(path)
	local kind = LINES[path] and LINES[path][1]
	return kind == "boat" and L["Boat to"] or kind == "zeppelin" and L["Zeppelin to"]
		or kind == "airship" and L["Airship to"] or L["Dock for"]
end

local function DepartureCard(meta, place, seconds)
	local name, sub = PlaceParts(place)
	if seconds then
		local how = ns.TimeSaid(seconds)
		sub = sub ~= "" and (sub .. ns.DOT .. how) or how
	end
	return { meta = meta, name = name, sub = sub }
end

-- (No time on it: once you've arrived you're done tracking it, the user,
-- 2026-12-20.)
local function ArrivalCard(place)
	local name, sub = PlaceParts(place)
	return { meta = L["Arrived"], name = name, sub = sub }
end

local function DockCard(path, place, due)
	local name, sub = PlaceParts(place)
	local meta = ToWords(path)
	if due then sub = sub ~= "" and (sub .. ns.DOT .. due) or due end
	return { meta = meta, name = name, sub = sub }
end

ns.CardSamples = ns.CardSamples or {}
ns.CardSamples.boatDock = function()
	return DockCard(241, L["Booty Bay, Stranglethorn Vale"], L["leaves in %s"]:format(ns.TimeSaid(45)))
end
ns.CardSamples.boatDeparture = function() return DepartureCard(L["Sailing to"], L["Booty Bay, Stranglethorn Vale"], 73) end
ns.CardSamples.boatArrival = function() return ArrivalCard(L["Booty Bay, Stranglethorn Vale"]) end

---------------------------------------------------------------------------
-- Sharing: "1 path stop serverTime", a departure you watched.
local lastFrom = {} -- [sender] = when they were last heard

local function Sharing() return ns.db and ns.db.shareData and true or false end

-- Puts a sighting in: path's ship left stop i at `at` (server time). Grade
-- "exact" (you watched it), "arrival" (worked back from landing) or "shared".
local function Saw(path, i, at, grade)
	local data = Data()
	local old = data.seen[path]
	local loop = Loop(path)
	if old and grade == "shared" then
		if at <= old.at then return false end
		-- (Yours is trusted over another's for an hour, unless both agree.)
		if old.grade ~= "shared" and at - old.at < ABOUT_AFTER and loop then
			local off = (at - old.at) % loop
			if old.i == i and math.min(off, loop - off) > TOLERANCE then return false end
		end
	end
	-- (Two departures you watched from one berth time the round trip far closer
	-- than the legs do: the further apart, the closer.)
	if old and loop and grade == "exact" and old.grade == "exact" and old.i == i then
		local diff = at - old.at
		local n = math.floor(diff / loop + 0.5)
		local had = data.loops[path]
		if n >= 1 and diff < STALE and math.abs(diff - n * loop) <= TOLERANCE + n and (not had or n >= had[2]) then
			data.loops[path] = { diff / n, n }
		end
	end
	data.seen[path] = { i = i, at = at, grade = grade }
	return true
end

local function Send(path, i, at)
	if not (Sharing() and C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
	local text = ("1 %d %d %d"):format(path, i, at)
	if IsInGuild and IsInGuild() then pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, "GUILD") end
	if IsInGroup and IsInGroup() and not IsInRaid() then pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, "PARTY") end
end

local function Heard(prefix, text, _, sender)
	if Secret(prefix) or prefix ~= PREFIX or not Sharing() then return end
	if Secret(text) or Secret(sender) or type(text) ~= "string" or #text > 40 or type(sender) ~= "string" then return end
	if sender:match("^[^-]+") == UnitName("player") then return end
	local path, i, at = text:match("^1 (%d+) (%d+) (%d+)$")
	path, i, at = tonumber(path), tonumber(i), tonumber(at)
	if not (path and STOPS[path] and STOPS[path][i]) then return end
	local now = GetServerTime()
	if at > now + 5 or at < now - STALE then return end
	if now - (lastFrom[sender] or 0) < 5 then return end
	lastFrom[sender] = now
	Saw(path, i, at, "shared")
end

---------------------------------------------------------------------------
-- The countdown at a dock: when the next ship leaves stop k of a path, from
-- the last sighting. Returns the server time and the loop, or nil.
local function NextLeaves(path, k, now)
	local seen = Data().seen[path]
	if not seen or now - seen.at > STALE then return nil end
	local loop = Loop(path)
	if not loop or not STOPS[path][seen.i] then return nil end
	local at, i = seen.at, seen.i
	while i ~= k do
		at = at + Trip(path, i) + Wait(path, Next(path, i))
		i = Next(path, i)
	end
	at = at + math.ceil((now - at) / loop) * loop
	return at, loop, now - seen.at > ABOUT_AFTER
end

-- ...as you'd wait for it: seconds to it (nil: no sighting to go by), whether
-- the ship is away, the loop, the wait and whether the sighting is old.
local function Due(path, stop, now)
	local leaves, loop, about = NextLeaves(path, stop, now)
	if not leaves then return nil end
	local rest, wait = leaves - now, Wait(path, stop)
	local away = rest > wait
	if away then rest = rest - wait end
	rest = math.floor(rest)
	return rest, away, loop, wait, about
end

-- (Never "Powderfuse Port · arrives in": it read as where you were, the user,
-- 2026-12-20. "Boat to" says it's where the ship goes, "here in" when it comes.)
local function DueWords(rest, away, about)
	local clock = ns.TimeSaid(rest)
	if about then clock = L["about"] .. " " .. clock end
	return (away and L["here in %s"] or L["leaves in %s"]):format(clock)
end

---------------------------------------------------------------------------
-- Watching.
local enabled, running, loading = false, false, false
local lastT, lastX, lastY, lastMap                -- the look before
local calmX, calmY, calmMap, calmServer, calmClock, calmStill -- where and when it last wasn't moving
local riseAt, calmSince, stillSince               -- since when the speed says so
local ride     -- { path, i, departServer, departClock, exact, named } (path nil: a ship we can't place)
local dockPath, dockStop                          -- the dock you're at (not riding)
local greeted = {} -- [path * 10 + stop]: its dock card is done, until you're CLOSE away
-- A ride just ended: no dock card or countdown until you're CLOSE away (the
-- user, 2026-12-20: "we are done with the boat cards once we get off"), but a
-- tower's other dock, which you walk over to on purpose. The dock you landed at
-- (path * 10 + stop), or true when that's not known.
local landed
-- At a tower: the dock you're standing by (path * 10 + stop) and since when,
-- whether that makes the countdown's dock certain, and the turns to come.
local atKey, atSince
local sure = true
local turnAt, turnsLeft

local function Enabled()
	if not (ns.db and next(STOPS)) then return false end
	-- (Sharing is on by default, the user, 2026-12-21: by itself it runs nothing,
	-- so a player with no boat card on sends and pays nothing.)
	return ns.Setting("cards") and (ns.CardOn("boatDock") or ns.CardOn("boatDeparture") or ns.CardOn("boatArrival"))
end

local function Ungreet()
	for key in pairs(greeted) do greeted[key] = nil end
	turnAt, turnsLeft = nil, nil
end

-- One dock's card: where its ship goes and, after a sighting, when.
local function ShowDock(path, stop)
	local place = PortName(path, Next(path, stop))
	if not place then return end
	local rest, away, _, _, about = Due(path, stop, GetServerTime())
	ns.Cards.Fire("boatDock", DockCard(path, place, rest and DueWords(rest, away, about)))
end

-- A tower's two docks in a steady order (the same from either one).
local function Pair(path, stop)
	local other = PARTNER[path * 10 + stop]
	local mine = PortName(path, Next(path, stop))
	local theirs = PortName(other[1], Next(other[1], other[2]))
	if not (mine and theirs) then return nil end
	mine, theirs = PlaceParts(mine), PlaceParts(theirs)
	if theirs < mine then return theirs, mine, other[1], other[2], path, stop end
	return mine, theirs, path, stop, other[1], other[2]
end

-- Whether this dock may show: always, until a ride ends.
local function Open(key)
	if not landed then return true end
	local other = landed ~= true and PARTNER[landed]
	return other and key == other[1] * 10 + other[2] or false
end

-- At a tower (no telling which platform you're on: the game gives no height):
-- one card naming both, then, once you've had time to climb, the two docks'
-- own take turns (only with a time to say of each); standing by one of them
-- ends that and shows its card.
local function GreetTower(d)
	local key = dockPath * 10 + dockStop
	local other = PARTNER[key]
	local tower = -math.min(key, other[1] * 10 + other[2])
	local now = GetTime()
	if d <= AT then
		if sure and not greeted[key] then
			greeted[key], greeted[tower] = true, true
			turnAt, turnsLeft = nil, nil
			ShowDock(dockPath, dockStop)
		end
		return
	end
	if landed then return end -- (off a ride: no card for both, you know the tower)
	-- (Nothing due: most looks up there end here, with no string made.)
	if greeted[tower] and not (turnAt and now >= turnAt) then return end
	local first, second, path1, stop1, path2, stop2 = Pair(dockPath, dockStop)
	if not first then return end
	if not greeted[tower] then
		greeted[tower] = true
		turnAt, turnsLeft = now + FIRST_TURN, TURNS
		local kind = LINES[dockPath][1]
		ns.Cards.Fire("boatDock", { meta = kind == "zeppelin" and L["Zeppelins to"] or L["Boats to"],
			name = first .. ns.DOT .. second, sub = "" })
	elseif turnAt and now >= turnAt then
		local server = GetServerTime()
		if Due(path1, stop1, server) and Due(path2, stop2, server) then
			if turnsLeft % 2 == 0 then ShowDock(path1, stop1) else ShowDock(path2, stop2) end
			turnsLeft = turnsLeft - 1
			turnAt = turnsLeft > 0 and now + TURN or nil
		end
	end
end

-- The card as you come to a dock: once a visit.
local function Greet(d)
	if not d or d > CLOSE then
		landed = nil
		if next(greeted) then Ungreet() end
		return
	end
	if not dockPath or riseAt or not ns.CardOn("boatDock") then return end
	local key = dockPath * 10 + dockStop
	if not Open(key) then return end
	if PARTNER[key] then return GreetTower(d) end
	if greeted[key] then return end
	greeted[key] = true
	ShowDock(dockPath, dockStop)
end

-- At a tower the dock is certain only once you've stood by it.
local function Settle(d)
	local key = dockPath and dockPath * 10 + dockStop
	if not key or not PARTNER[key] then
		atKey, sure = nil, true
		return
	end
	if d > AT then
		atKey, sure = nil, false
		return
	end
	if atKey ~= key then atKey, atSince = key, GetTime() end
	sure = GetTime() - atSince >= STAY
end

local function Forget()
	lastT, riseAt, calmSince, stillSince, calmServer, dockPath, atKey = nil, nil, nil, nil, nil, nil, nil
end

-- Boarded: which line, from where you were before it moved.
local function Board()
	-- (late: how far into the crossing it was noticed; the line's start counts
	-- from there.)
	ride = { departServer = calmServer, departClock = calmClock, exact = calmStill, late = GetTime() - calmClock }
	local d, path, i = Nearest(calmMap, calmX, calmY)
	if not d or d > BERTH then return end
	-- (Another berth about as near, going somewhere else: not told apart until
	-- you land.)
	for other, stops in pairs(STOPS) do
		for k = 1, #stops do
			local berth = stops[k]
			if (other ~= path or k ~= i) and berth[1] == calmMap then
				local dx, dy = berth[2] - calmX, berth[3] - calmY
				if math.sqrt(dx * dx + dy * dy) < d + 20 then
					local mine, theirs = STOPS[path][Next(path, i)], stops[Next(other, k)]
					if mine[1] ~= theirs[1] or math.abs(mine[2] - theirs[2]) > BERTH or math.abs(mine[3] - theirs[3]) > BERTH then
						ride.from, ride.map = true, calmMap
						ride.x, ride.y = calmX, calmY
						return
					end
				end
			end
		end
	end
	ride.path, ride.i = path, i
	if ride.exact then
		Saw(path, i, ride.departServer, "exact")
		Send(path, i, ride.departServer)
	end
	Data().ride = { path = path, i = i, at = ride.departServer }
	local place = PortName(path, Next(path, i))
	if place and ns.CardOn("boatDeparture") then
		ns.Cards.Fire("boatDeparture", DepartureCard(Meta(path), place, Trip(path, i)))
	end
	if ns.FlightLineStart then ns.FlightLineStart() end
end

-- Whether (map, x, y) is by the berth this ride goes to.
local function AtEnd(map, x, y)
	if not ride.path then return false end
	local berth = STOPS[ride.path][Next(ride.path, ride.i)]
	if berth[1] ~= map then return false end
	local dx, dy = berth[2] - x, berth[3] - y
	return dx * dx + dy * dy <= 4 * BERTH * BERTH
end

-- Landed at (map, x, y), having stopped `stopped` seconds ago.
local function Land(map, x, y, stopped)
	local path, i = ride.path, ride.i
	-- (A ship not told apart at boarding: the line whose next berth this is.)
	if not path and ride.from then
		for other, stops in pairs(STOPS) do
			for k = 1, #stops do
				local from, to = stops[k], stops[Next(other, k)]
				if from[1] == ride.map and to[1] == map and math.abs(from[2] - ride.x) < BERTH and math.abs(from[3] - ride.y) < BERTH
					and math.abs(to[2] - x) < BERTH and math.abs(to[3] - y) < BERTH then
					path, i = other, k
				end
			end
		end
	end
	if not path then return end
	local j = Next(path, i)
	local berth = STOPS[path][j]
	if berth[1] ~= map or math.sqrt((berth[2] - x) ^ 2 + (berth[3] - y) ^ 2) > BERTH * 2 then return end
	local data = Data()
	local now = GetServerTime() - stopped
	local took = ride.departClock and GetTime() - stopped - ride.departClock
	if took and took > 20 and took < 900 then
		if ride.exact then
			data.trips[path .. ":" .. i] = math.floor(took * 10 + 0.5) / 10
		elseif Trip(path, i) then
			Saw(path, i, math.floor(now - Trip(path, i)), "arrival")
		end
	end
	-- The game's words there are kept for a berth we have no name for.
	local sub, zone = GetSubZoneText(), GetZoneText()
	local words
	if not Secret(sub) and not Secret(zone) and zone and zone ~= "" then
		words = zone
		if sub and sub ~= "" then
			words = sub ~= zone and (sub .. ", " .. zone) or zone
			data.ports[path .. ":" .. j] = words
		end
	end
	local place = PortName(path, j) or words
	if place and ns.CardOn("boatArrival") then ns.Cards.Fire("boatArrival", ArrivalCard(place)) end
	return path * 10 + j
end

local function EndRide()
	ride = nil
	Data().ride = nil
end

-- One look; returns the seconds till the next.
local function Look()
	if loading then return NEAR end
	if IsInInstance() or UnitOnTaxi("player") or (IsFlying and IsFlying()) then
		Forget()
		ride = nil
		return FAR
	end
	-- (A fall or a jump: that look is left out.)
	if IsFalling and IsFalling() then lastT = nil; return NEAR end
	local x, y, _, map = UnitPosition("player")
	local own = GetUnitSpeed("player")
	if not x or not y or Secret(x) or Secret(y) or Secret(map) or Secret(own) then lastT = nil; return NEAR end
	local now = GetTime()
	local world
	if lastT and map == lastMap then
		local dx, dy, dt = x - lastX, y - lastY, now - lastT
		local moved = math.sqrt(dx * dx + dy * dy)
		if dt > 0 and dt < 2 * FAR and moved < JUMP then world = moved / dt end
	end
	lastT, lastX, lastY, lastMap = now, x, y, map
	local d
	if not ride then
		local path, stop
		d, path, stop = Nearest(map, x, y)
		dockPath, dockStop = nil, nil
		if d and d <= BERTH then dockPath, dockStop = path, stop end
		-- (Here, not after: the look that lands you has no d yet.)
		Settle(d)
		Greet(d)
	end
	if world then
		local excess = world - own
		if ride then
			-- (Ashore or docked: it hasn't moved under you for a while. Timed from
			-- when it stood still, or, walking off, from when it was calm.)
			-- (At the other end, anything short of being carried counts: walking
			-- off, turning and stopping kept the ride going, the user.)
			if math.abs(excess) < CALM or (excess < EXCESS and AtEnd(map, x, y)) then
				calmSince = calmSince or now
				if world < 0.3 then stillSince = stillSince or now end
				if now - calmSince >= DOCKED then
					local at = Land(map, x, y, now - (stillSince or calmSince))
					EndRide()
					landed = at or true
					Ungreet() -- (a card from before the ride may show anew)
					calmSince, stillSince, calmServer = nil, nil, nil
				end
			else
				calmSince, stillSince = nil, nil
			end
		elseif excess > EXCESS then
			riseAt = riseAt or now
			if now - riseAt >= RISE and calmServer then
				riseAt = nil
				dockPath = nil
				Board()
			end
		else
			riseAt = nil
			-- (Standing and creeping is the ship starting: the spot before stays.)
			if excess <= 1 and (own > 0 or world < 0.3) then
				calmX, calmY, calmMap = x, y, map
				calmServer, calmClock = GetServerTime(), now
				calmStill = own == 0
			end
		end
	end
	if dockPath and sure and Open(dockPath * 10 + dockStop) and ns.db.cardBoatCountdown and ns.FlightLineStart and NextLeaves(dockPath, dockStop, GetServerTime()) then
		ns.FlightLineStart()
	end
	return (ride or riseAt or (d and d < CLOSE)) and NEAR or FAR
end

local function Tick()
	if not Enabled() then
		running, enabled = false, false
		Forget()
		ride = nil
		return
	end
	C_Timer.After(Look(), Tick)
end

local frame = CreateFrame("Frame")
local function Wake()
	if running or not Enabled() then return end
	running = true
	if not enabled then
		enabled = true
		-- (A /reload on the way over: the ride picks up.)
		local saved = Data().ride
		if saved and STOPS[saved.path] and GetServerTime() - (saved.at or 0) < 300 then
			ride = { path = saved.path, i = saved.i, departServer = saved.at,
				departClock = GetTime() - (GetServerTime() - saved.at) }
		end
	end
	if Sharing() and C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
		C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
		frame:RegisterEvent("CHAT_MSG_ADDON")
	end
	Tick()
end
ns.BoatWake = Wake

frame:SetScript("OnEvent", function(_, event, ...)
	if event == "CHAT_MSG_ADDON" then
		Heard(...)
		return
	end
	if event == "LOADING_SCREEN_ENABLED" then loading = true return end
	if event == "LOADING_SCREEN_DISABLED" then loading, lastT = false, nil end
	Wake()
end)
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS",
	"PLAYER_STARTED_MOVING", "LOADING_SCREEN_ENABLED", "LOADING_SCREEN_DISABLED" }) do
	frame:RegisterEvent(event)
end

---------------------------------------------------------------------------
-- What FlightLine.lua's line shows: its length, how much of it is filled
-- (seconds), and for the dock countdown its words (nil: nothing of ours). It
-- fills up on the way and while the ship is coming, and drains while it waits
-- at the dock; the words are the time alone (the user, 2026-12-20: "all the
-- text is too much"). Asked every frame while the line is up: the words are
-- remade once a second.
local saidFor, saidRest, said
function ns.BoatLine()
	if not (ns.db and ns.CardOn("boatDeparture")) then return nil end
	if ride then
		if not (ns.db.cardBoatLine and ride.path) then return nil end
		local trip = Trip(ride.path, ride.i)
		if not trip then return nil end
		local gone = GetTime() - ride.departClock
		if gone >= trip then return nil end -- (time's up: you're there)
		return trip, gone
	end
	if not (dockPath and sure and ns.db.cardBoatCountdown and Open(dockPath * 10 + dockStop)) then return nil end
	local now = GetServerTime()
	local rest, away, loop, wait, about = Due(dockPath, dockStop, now)
	if not rest then return nil end
	if saidFor ~= dockPath * 10 + dockStop + (away and 0.5 or 0) or saidRest ~= rest then
		saidFor, saidRest = dockPath * 10 + dockStop + (away and 0.5 or 0), rest
		local how = ns.db.cardDepartureClock
		-- ("~": an old sighting, worth saying only of a time to the second.)
		said = how == "none" and "" or (about and how == "clock" and "~" or "") .. ns.TimeSaid(rest)
	end
	if not away then return wait, rest, said end
	local length = loop - wait
	return length, length - rest, said
end

-- Seconds the ride had been going as its line first could show (0: none).
function ns.BoatLate() return ride and ride.late or 0 end

-- For tests (Tools/offline/boatride.lua): the pieces, as they are.
ns.BoatRide = { Look = Look, Heard = Heard, Saw = Saw, NextLeaves = NextLeaves, Loop = Loop, Trip = Trip,
	Data = Data, Forget = Forget, Ungreet = Ungreet, State =function() return ride, dockPath, dockStop end,
	Calm = function() return calmMap, calmX, calmY end,
	Loading = function(value) loading = value; if not value then lastT = nil end end }
end) -- (ns.Module "visions")
