-- Dev copy only: every flight you take, for fitting flight times offline
-- (Tools/tests/flight-estimate.md, Q12). From the pick to the landing it saves
-- the route, the stops the map listed (node ids), the table's estimate, the
-- seconds it really took and the position every 2 seconds, into
-- CinematicDB.flightLog (the last 80 flights, on the next /reload or logout).
-- Nothing to run: just fly. Costs nothing between flights; during one, a
-- half-second timer (one UnitOnTaxi read), a position read every 2 s.
local _, ns = ...

local KEEP = 80        -- flights kept
local TICK = 0.5       -- seconds between checks
local SAMPLE_EVERY = 4 -- ticks between position reads (2 s)
local PICK_WINDOW = 60 -- seconds from the pick to a takeoff
local AWAY_MAX = 60    -- a /reload longer than this isn't resumed
local BACK_WAIT = 10   -- seconds after a /reload for the flight to show again

local function Plain(v)
	if issecretvalue and issecretvalue(v) then return nil end
	if type(v) == "number" then return v end
end

-- The node ids a route goes through, "3134>3133>3131" ("?" where the map gives none).
local function Via(slot, hops)
	if not (hops and hops >= 1 and C_TaxiMap and GetTaxiMapID and TaxiGetNodeSlot) then return nil end
	local bySlot = {}
	for _, node in ipairs(C_TaxiMap.GetAllTaxiNodes(GetTaxiMapID()) or {}) do
		if node.slotIndex then bySlot[node.slotIndex] = node.nodeID end
	end
	local ids = { tostring(bySlot[TaxiGetNodeSlot(slot, 1, true)] or "?") }
	for hop = 1, hops do ids[hop + 1] = tostring(bySlot[TaxiGetNodeSlot(slot, hop, false)] or "?") end
	return table.concat(ids, ">")
end

local ticker, flight

local function Stop()
	if ticker then ticker:Cancel() end
	ticker, flight = nil, nil
	if CinematicDB then CinematicDB.flightPending = nil end
end

local function Save(entry)
	CinematicDB = CinematicDB or {}
	local log = CinematicDB.flightLog
	if not log then log = {}; CinematicDB.flightLog = log end
	log[#log + 1] = entry
	while #log > KEEP do table.remove(log, 1) end
	-- (said in chat and the dev log at once: the file is only written on /reload)
	local line = ("flight logged #%d: %s, %s s (table %s s), %d position(s)"):format(
		#log, entry.route or "?", entry.took, entry.table or "none", select(2, entry.pos:gsub(";", ";")) + 1)
	print("|cff66ccffCinematic|r " .. line)
	if ns.Log then ns.Log("flightlog", line) end
end

local function Tick()
	local f = flight
	if not f then return Stop() end
	local onTaxi = UnitOnTaxi("player")
	local now = GetTime()
	if f.resumed then -- (back from a /reload: the taxi may not show at once)
		if onTaxi then f.resumed = nil
		else
			if now - f.resumed > BACK_WAIT then Stop() end
			return
		end
	end
	if not f.start then
		if onTaxi then
			f.start, f.ticks = now, 0
		elseif now - f.picked > PICK_WINDOW then
			Stop() -- (picked and never flew)
		end
		return
	end
	if onTaxi then
		f.ticks, f.seen = f.ticks + 1, now
		if f.ticks % SAMPLE_EVERY == 1 then
			local ok, north, west = pcall(UnitPosition, "player")
			north, west = ok and Plain(north), ok and Plain(west)
			if north and west then f.pos[#f.pos + 1] = ("%d,%d"):format(north + 0.5, west + 0.5) end
		end
		return
	end
	Save({
		at = date("%Y-%m-%d %H:%M"), client = ns.isRetail and "retail" or (ns.isForever and "forever" or "other"),
		build = select(2, GetBuildInfo()), route = f.route, via = f.via, hops = f.hops,
		table = f.estimate and ("%.1f"):format(f.estimate) or nil, tableFromPath = f.fromPath or nil,
		took = ("%.1f"):format(now - f.start), pos = table.concat(f.pos, ";"),
	})
	Stop()
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function()
	if not TakeTaxiNode then return end
	hooksecurefunc("TakeTaxiNode", function(index)
		local from
		for i = 1, (NumTaxiNodes and NumTaxiNodes() or 0) do
			if TaxiNodeGetType(i) == "CURRENT" then from = TaxiNodeName(i) end
		end
		local to = TaxiNodeName(index)
		if not (from and to) then return end
		local hops = GetNumRoutes and GetNumRoutes(index) or 0
		local estimate, fromPath
		if ns.EstimateFlightSeconds then
			local ok, seconds, path = pcall(ns.EstimateFlightSeconds, index)
			if ok then estimate, fromPath = seconds, path end
		end
		local okVia, via = pcall(Via, index, hops)
		if ns.Log then ns.Log("flightlog", ("pick: %s > %s, %d hop(s), table %s"):format(from, to, hops, estimate and ("%.1f s"):format(estimate) or "none")) end
		if ticker then ticker:Cancel() end
		flight = { route = from .. " > " .. to, via = okVia and via or nil, hops = hops, estimate = estimate,
			fromPath = fromPath, picked = GetTime(), who = UnitName and UnitName("player"), pos = {} }
		-- (kept in the saved variables: a /reload mid-flight carries it over)
		CinematicDB = CinematicDB or {}
		CinematicDB.flightPending = flight
		ticker = C_Timer.NewTicker(TICK, Tick)
	end)
	local f = CinematicDB and CinematicDB.flightPending
	if not f then return end
	if f.start and f.seen and GetTime() - f.seen < AWAY_MAX and f.who == (UnitName and UnitName("player")) then
		flight, f.resumed = f, GetTime()
		ticker = C_Timer.NewTicker(TICK, Tick)
		if ns.Log then ns.Log("flightlog", "resumed after a /reload: " .. (f.route or "?")) end
	else
		CinematicDB.flightPending = nil
	end
end)
