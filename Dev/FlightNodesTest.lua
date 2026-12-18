-- /cine debug flightnodes: reads the open flight map and logs what an offline
-- flight time estimate needs (Tools/tests/flight-estimate.md). It only reads;
-- nothing flies. Stand at any flight master and open its flight map. Steps:
--   1 here     the map you stand at: every node's slot, id, name, state, spot
--              on the taxi map, spot in world yards (GetWorldPosFromMapPos), and
--              for every destination the hops of the route (TaxiGetNodeSlot) with
--              our measured time beside it when we have one (PASS/FAIL)
-- One run reads one continent: the one you stand on. For another continent
-- stand at a flight master there and run it again (q1a70: a second step asking
-- for a trip was reported by the user).
-- Into CinematicDB.flightNodesTestLog. Dev copy only.
local _, ns = ...

local function Try(fn, ...)
	local ok, a, b, c = pcall(fn, ...)
	if ok then return a, b, c end
	return nil
end

local function XY(v)
	if type(v) ~= "table" then return nil end
	if v.GetXY then return v:GetXY() end
	return v.x, v.y
end

-- One map's dump. Returns the numbers the verdicts judge.
local function Dump(r, which)
	local mapID = GetTaxiMapID and Try(GetTaxiMapID)
	local count = NumTaxiNodes and NumTaxiNodes() or 0
	r:Log(("%s: taxi map id=%s, NumTaxiNodes=%d, zone=%s, subzone=%s"):format(which, tostring(mapID), count,
		tostring(GetRealZoneText()), tostring(GetSubZoneText())))
	local out = { mapID = mapID, count = count, worldOK = 0, nodes = 0, namesAgree = 0, namesDiffer = 0,
		routes = 0, measured = 0, noHops = 0, current = nil }
	if count == 0 then return out end

	-- The old taxi API: by slot. Names here are what ns.HookTaxiRoutes saves a route by.
	local byslot = {}
	for i = 1, count do
		local x, y = TaxiNodePosition(i)
		byslot[i] = { name = TaxiNodeName(i), type = TaxiNodeGetType(i) }
		if byslot[i].type == "CURRENT" then out.current = i end
		r:Log(("legacy slot=%d type=%s taxiXY=%.4f,%.4f cost=%s name=%s"):format(i, tostring(byslot[i].type),
			x or -1, y or -1, tostring(Try(TaxiNodeCost, i)), tostring(byslot[i].name)))
	end

	-- The newer one: node id, state and a spot on the map that GetWorldPosFromMapPos turns into yards.
	if mapID and C_TaxiMap and C_TaxiMap.GetAllTaxiNodes then
		local nodes = Try(C_TaxiMap.GetAllTaxiNodes, mapID) or {}
		for _, info in ipairs(nodes) do
			out.nodes = out.nodes + 1
			local px, py = XY(info.position)
			local continent, world = Try(C_Map.GetWorldPosFromMapPos, mapID, info.position)
			local wx, wy = XY(world)
			if wx then out.worldOK = out.worldOK + 1 end
			local legacy = byslot[info.slotIndex]
			local agree = legacy and legacy.name == info.name
			if agree then out.namesAgree = out.namesAgree + 1 else out.namesDiffer = out.namesDiffer + 1 end
			r:Log(("node id=%s slot=%s state=%s mapXY=%.4f,%.4f continent=%s worldXY(north,west)=%.1f,%.1f transition=%s name=%s%s"):format(
				tostring(info.nodeID), tostring(info.slotIndex), tostring(info.state), px or -1, py or -1,
				tostring(continent), wx or -1, wy or -1, tostring(info.isMapLayerTransition), tostring(info.name),
				agree and "" or (" [legacy name: " .. tostring(legacy and legacy.name) .. "]")))
		end
	end

	-- Routes from here: the hops (a slot's name, then each hop's from > to).
	local from = out.current and byslot[out.current].name
	for i = 1, count do
		local node = byslot[i]
		if i ~= out.current and node.type ~= "NONE" then
			local hops = GetNumRoutes and Try(GetNumRoutes, i) or 0
			local parts = {}
			for h = 1, hops do
				local s = Try(TaxiGetNodeSlot, i, h, true)
				local d = Try(TaxiGetNodeSlot, i, h, false)
				parts[#parts + 1] = ("%s>%s"):format(tostring(s), tostring(d))
			end
			local saved = from and ns.db.flightTimes and ns.db.flightTimes[from .. " > " .. tostring(node.name)]
			out.routes = out.routes + 1
			if saved then out.measured = out.measured + 1 end
			if hops == 0 then out.noHops = out.noHops + 1 end
			r:Log(("route from slot %s to slot=%d type=%s hops=%d [%s]%s name=%s"):format(tostring(out.current), i,
				tostring(node.type), hops, table.concat(parts, " "),
				saved and (" ourMeasured=%.1f"):format(saved) or "", tostring(node.name)))
		end
	end
	r:Log(("%s summary: map %s, %d slots, %d nodes, %d with world yards, names agree %d differ %d, %d routes, %d with our measured time, %d with no hops"):format(
		which, tostring(mapID), count, out.nodes, out.worldOK, out.namesAgree, out.namesDiffer, out.routes, out.measured, out.noHops))
	return out
end

local function Judge(r, out)
	r:Verdict(out.count > 0, "the flight map had nodes (" .. out.count .. ")")
	r:Verdict(out.mapID ~= nil, "GetTaxiMapID gave a map id: " .. tostring(out.mapID))
	r:Verdict(out.nodes == out.count, ("C_TaxiMap.GetAllTaxiNodes gave %d nodes of the %d slots"):format(out.nodes, out.count))
	r:Verdict(out.nodes > 0 and out.worldOK == out.nodes, ("every node got world yards: %d of %d"):format(out.worldOK, out.nodes))
	r:Verdict(out.namesDiffer == 0, ("the new API's names are the old TaxiNodeName's (what a saved route is keyed by): %d agree, %d differ"):format(
		out.namesAgree, out.namesDiffer))
	r:Verdict(out.current ~= nil, "a CURRENT node was found (the route's start)")
	-- (Hops are 0 for most DISTANT nodes, routes we have flown among them,
	-- q1a70: so none-listed is logged, not failed; only "none at all" fails.)
	r:Verdict(out.routes > 0 and out.noHops < out.routes, ("some routes listed their hops: %d routes, %d with none"):format(out.routes, out.noHops))
end

ns.TestKit.Define({
	name = "flightnodes",
	key = "flightNodesTest",
	title = "Flight nodes dump",
	about = "reads the open flight map: every node's world yards and each route's hops, for an offline flight time estimate",
	needs = "Stand at a flight master and open its flight map (any continent: run it again on another)",
	files = { "Dev/FlightNodesTest.lua" },
	context = function() return "flight nodes: reads only, nothing flies" end,
	steps = {
		{ key = "here", title = "the flight map you stand at", run = function(r)
			if (NumTaxiNodes and NumTaxiNodes() or 0) == 0 then
				r:WaitFor("Open a flight master's map (click the flight master). This only reads the map; nothing flies.",
					{ events = { "TAXIMAP_OPENED" } })
				r:Sleep(0.5) -- (the nodes are filled as the event goes out)
			end
			Judge(r, Dump(r, "map"))
		end },
	},
})
