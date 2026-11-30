-- /cine debug mappin: one run proving the minimap's map pin follows the
-- Minimap page's Map pin boxes in the cursor sweep (Forever since its
-- 2026-11-12 patch: every minimap name is secret, so any dot it can't
-- explain counts as a node, brings the minimap up and gets pinged; Shortest
-- Path Forever's journeys put the game's map pin on each hop).
-- A kit test (Dev/TestKit.lua). Steps:
--   1 place: the pin placed 25 yards ahead of you (your own pin kept to put
--      back); where it landed against your facing logged at step 2's sweep;
--   2 your pin: Map pin ticked: the sweep's points around the pin hear a
--      plain dot;
--   3 box off: Map pin unticked: they hear a known dot (left out), none plain;
--   4-5 real, box off / box on: the real thing, only where step 3 heard no
--      other dot and gathering tracking is on (else SKIP, saying why): Nearby
--      Dots left to sweep on its own for 10 s, the minimap stays hidden with
--      the box unticked and comes up with it ticked;
--   6 SPF journey: with Shortest Path Forever loaded and no journey of yours
--      under way: a journey of its own to that spot (its public API), both
--      boxes ticked: SPF's pin is a known dot; then cancelled.
-- Judged by points, not dots: secret dots share one name, so dots near each
-- other merge into one middle (the first run's false FAIL, 2026-11-21).
-- What it changes (the boxes, your pin, its journey) is put back by the kit
-- at the end, or at the next login after a /reload mid-run. CineMode turned
-- on by the test (back as it was after); the one thing for you: the mouse
-- resting over the open world. Log: mapPinLog (the sweep's lines go there
-- too). Dev copy only (CinematicDev.toc).
local ADDON_NAME, ns = ...

local AHEAD = 25    -- yards ahead of you the test's pin goes
local OWNER = "Cinematic map pin test"
local WATCH = 10    -- seconds the real steps watch the minimap

local state -- this run's: { spot, facing, otherDots, placementLogged, cant }

local function SPF()
	local api = type(_G.ShortestPathForever) == "table" and _G.ShortestPathForever.API
	return ns.SPFLoaded and ns.SPFLoaded() and type(api) == "table" and api or nil
end

local function CineOn() return ns.IsCineModeOn and ns.IsCineModeOn() and true or false end

-- A point AHEAD yards in front of you on your map, or nil and why.
local function SpotAhead()
	local mapID = C_Map.GetBestMapForUnit("player")
	local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
	if not pos then return nil, "no position on the map here" end
	local continent, here = C_Map.GetWorldPosFromMapPos(mapID, pos)
	if not here then return nil, "no world position" end
	local okFacing, facing = pcall(GetPlayerFacing)
	if not okFacing or type(facing) ~= "number" or (issecretvalue and issecretvalue(facing)) then
		facing = nil
	end
	state.facing = facing
	facing = facing or 0
	-- (World x is north, y west; facing 0 is north, turning left.)
	local world = CreateVector2D(here.x + AHEAD * math.cos(facing), here.y + AHEAD * math.sin(facing))
	local okMap, onMap, mapPos = pcall(C_Map.GetMapPosFromWorldPos, continent, world, mapID)
	if not (okMap and onMap and mapPos) then return nil, "the spot ahead isn't on this map" end
	return { map = onMap, x = mapPos.x, y = mapPos.y }
end

-- The sweep's points that hear the pin (within a dot's reach of our worked-out
-- spot), by the name each heard there. (Secret dots share one name, so dots
-- near each other merge into one middle: points, not dots, tell.)
local function PointsAtPin(points, spot)
	local byName, count, nearest = {}, 0, nil
	for _, point in ipairs(points) do
		local yards = math.sqrt((point.north - spot.north) ^ 2 + (point.west - spot.west) ^ 2)
		if yards <= points.reach then
			byName[point.name] = (byName[point.name] or 0) + 1
			count = count + 1
			nearest = math.min(nearest or yards, yards)
		end
	end
	return byName, count, nearest
end

-- One step's sweep came back: its verdict from the dots heard.
local function Judge(r, key, known, verdict, dots)
	local spot = ns.MapPinSpot()
	local names = ns.CURSOR_DOT_NAMES
	if not dots or not dots.reach then return r:Fail("sweep didn't finish: " .. tostring(verdict)) end
	if not spot then return r:Fail("no map pin spot (pin gone, or on another map)") end
	local byName, count, nearest = PointsAtPin(dots, spot)
	-- (Plain dots anywhere else: step 3 tells whether the pin is the only
	-- thing that could bring the minimap up, for the real reveal steps.)
	local elsewhere = 0
	for _, point in ipairs(dots) do
		if point.name == names.dot then elsewhere = elsewhere + 1 end
	end
	elsewhere = elsewhere - (byName[names.dot] or 0)
	if key == "box off" then state.otherDots = elsewhere end
	-- (Where the pin went against where you face: 0 = straight ahead.)
	if not state.placementLogged then
		state.placementLogged = true
		local bearing = math.deg(math.atan2(spot.west, spot.north)) % 360
		local facingDeg = state.facing and math.deg(state.facing) % 360
		local off = facingDeg and math.abs((bearing - facingDeg + 180) % 360 - 180)
		r:Log(("placement: pin %.1f yd away at bearing %.0f (0 north, 90 west); you faced %s; off by %s"):format(
			math.sqrt(spot.north ^ 2 + spot.west ^ 2), bearing,
			facingDeg and ("%.0f"):format(facingDeg) or "unreadable", off and ("%.0f"):format(off) or "?"))
	end
	r:Log(("plain dot points away from the pin: %d"):format(elsewhere))
	local parts = {}
	for name, n in pairs(byName) do parts[#parts + 1] = ("%s x%d"):format(name, n) end
	r:Log(("pin spot %.1f yd north, %.1f yd west; %d points within %.0f yd of it (nearest %s yd): %s; known dot now %s"):format(
		spot.north, spot.west, count, dots.reach, nearest and ("%.1f"):format(nearest) or "-",
		#parts > 0 and table.concat(parts, ", ") or "none", tostring(ns.MapPinIsKnownDot())))
	local want, other = names.dot, names.known
	if known then want, other = names.known, names.dot end
	if count == 0 then return r:Fail("the pin wasn't heard at any point") end
	if not byName[want] then return r:Fail(("the pin heard only as %q, wanted %q"):format(other, want)) end
	if byName[other] then
		return r:Fail(("the pin heard as both (%d %q, %d %q)"):format(byName[want], want, byName[other], other))
	end
	r:Pass(("heard at %d points as %s"):format(byName[want], known and "a known dot (left out)" or "a dot (reveals)"))
end

-- CineMode on (the sweep runs there), then the sweep and its verdict.
local function Sweep(r, key, say, known)
	if not CineOn() and _G.Cinematic_ToggleCineMode then
		_G.Cinematic_ToggleCineMode()
		r:Log("CineMode turned ON by the test")
	end
	local got
	function ns.MapPinSweepDone(verdict, dots)
		ns.MapPinSweepDone = nil
		got = { verdict, dots }
	end
	local ok, err = pcall(ns.CursorSweepTest, "mappin")
	if not ok then
		ns.MapPinSweepDone = nil
		return r:Fail("sweep error: " .. tostring(err))
	end
	r:WaitFor(say .. ": rest the mouse over the open world, don't move.",
		{ handsOff = true, check = function() return got end })
	Judge(r, key, known, got[1], got[2])
end

-- The real thing: reveals on (the test's own sweeps pause them), the
-- minimap's alpha watched for WATCH seconds as Nearby Dots sweeps on its
-- own. Only where step 3 heard no other dot (else something else could bring
-- it up) and with gathering tracking on (else Nearby Dots doesn't sweep).
local function Watch(r, say, reveal)
	-- (Every reason at once: run 2 said only "no tracking", though 79 points
	-- heard a quest area too, so tracking alone wouldn't have let it run.)
	local reasons = {}
	if not ns.db.minimapNodesByCursor then reasons[#reasons + 1] = "Nearby Dots is off (Minimap page)" end
	if ns.IsGatheringTrackingOn and not ns.IsGatheringTrackingOn() then
		reasons[#reasons + 1] = "no ore, herb or treasure tracking on (Nearby Dots doesn't sweep without it)"
	end
	if state.otherDots == nil then
		reasons[#reasons + 1] = "step 3 didn't run"
	elseif state.otherDots > 0 then
		reasons[#reasons + 1] = ("%d points heard other dots here (a quest area, a node): somewhere with none"):format(
			state.otherDots)
	end
	if #reasons > 0 then return r:Skip(table.concat(reasons, "; ")) end
	local started, peak, upAt = GetTime(), 0, nil
	r:WaitFor(say .. ": rest the mouse over the open world.", { handsOff = true, seconds = WATCH, check = function()
		local into = GetTime() - started
		local alpha = Minimap:GetEffectiveAlpha()
		if alpha > peak then
			peak = alpha
			if alpha > 0.5 and not upAt then
				upAt = into
				r:Log(("minimap up at %.1f s"):format(into))
			end
		end
		-- (Up: done early. Hidden: the whole window.)
		return into >= WATCH or (reveal and upAt ~= nil)
	end })
	local up = upAt ~= nil
	r:Verdict(up == reveal, up and ("minimap came up at %.1f s"):format(upAt)
		or ("minimap stayed hidden %d s (peak alpha %.2f)"):format(WATCH, peak))
end

local function Placed(r)
	if not state then return r:Skip("no pin placed (step 1 left out)") end
	if state.cant then return r:Skip(state.cant) end
	return true
end

ns.TestKit.Define({
	name = "mappin",
	key = "mapPin",
	title = "Map pin in the sweep",
	about = "the minimap's map pin follows the Minimap page's Map pin boxes in the cursor sweep",
	needs = "Open world, out of a fight, nothing else on the minimap near you; gathering tracking on for steps 4-5",
	cineMode = true, -- (the sweep runs in CineMode: the test turns it on)
	settings = { "minimapRevealMapPin", "minimapRevealMapPinSkipSPF" },
	files = { "UI/NodeSweep.lua", "Options.lua", "Core.lua" },
	finish = function()
		ns.MapPinSweepDone = nil
		if ns.CursorTestingOff then ns.CursorTestingOff() end
		state = nil
	end,
	putBack = function(extra)
		extra = extra or {}
		local said = {}
		local api = SPF()
		if extra.spf == true and api then
			local ok, cancelled = pcall(api.Cancel, OWNER)
			said[#said + 1] = "SPF test journey cancelled " .. tostring(ok and cancelled)
		end
		if extra.placed == true then
			local pin = extra.pin
			if type(pin) == "table" and pin.uiMapID then
				pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(pin.uiMapID, pin.x, pin.y))
				said[#said + 1] = "your map pin put back"
			else
				pcall(C_Map.ClearUserWaypoint)
				said[#said + 1] = "test pin cleared (you had none)"
			end
			if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
				pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, extra.tracked == true)
			end
		end
		local was = extra.cineWas
		if was ~= nil and was ~= "<nil>" and CineOn() ~= was and _G.Cinematic_ToggleCineMode then
			_G.Cinematic_ToggleCineMode()
			said[#said + 1] = "CineMode " .. (was and "on" or "off") .. " again"
		end
		return #said > 0 and table.concat(said, ", ") or "nothing of its own to put back"
	end,
	steps = {
		{ key = "place", title = "the pin 25 yards ahead", run = function(r)
			state = {}
			r:Keep("cineWas", CineOn())
			local okVersion, version = pcall(C_AddOns.GetAddOnMetadata, ADDON_NAME, "Version")
			local api = SPF()
			r:Log(("start: version %s, build %s, cursor sweep %s, SPF %s (journey %s), boxes: Map pin %s, Not for SP %s"):format(
				okVersion and tostring(version) or "?", tostring((select(4, GetBuildInfo()))),
				tostring(ns.CanCursorSweepMinimap and ns.CanCursorSweepMinimap()),
				api and "loaded" or "not loaded", api and tostring(api.Active()) or "-",
				tostring(ns.db.minimapRevealMapPin), tostring(ns.db.minimapRevealMapPinSkipSPF)))
			if not (ns.CanCursorSweepMinimap and ns.CanCursorSweepMinimap()) then
				state.cant = "this client doesn't use the cursor sweep (names readable, or no sweep)"
				return r:Skip(state.cant)
			end
			local saved = C_Map.GetUserWaypoint()
			r:Keep("pin", saved and saved.position and { uiMapID = saved.uiMapID, x = saved.position.x, y = saved.position.y }
				or "<nil>")
			r:Keep("tracked", C_SuperTrack and C_SuperTrack.IsSuperTrackingUserWaypoint
				and C_SuperTrack.IsSuperTrackingUserWaypoint() == true or false)
			local spot, why = SpotAhead()
			if not spot then
				state.cant = "CAN'T TELL: " .. why
				return r:Skip(state.cant)
			end
			state.spot = spot
			r:Keep("placed", true)
			local placed = C_Map.CanSetUserWaypointOnMap(spot.map)
				and C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(spot.map, spot.x, spot.y))
			r:Log(("pin placed %d yd ahead: map %s, %.4f, %.4f (%s); your old pin %s"):format(AHEAD, tostring(spot.map),
				spot.x, spot.y, tostring(placed), saved and "saved to put back" or "none"))
			if C_Map.GetUserWaypoint() == nil then
				state.cant = "CAN'T TELL: the game wouldn't take a map pin here"
				return r:Skip(state.cant)
			end
			r:Pass("the test's map pin is up")
		end },
		{ key = "your pin", title = "your map pin, Map pin ticked", run = function(r)
			if Placed(r) ~= true then return end
			r:Set("minimapRevealMapPin", true)
			Sweep(r, "your pin", "your map pin, Map pin ticked", false)
		end },
		{ key = "box off", title = "Map pin unticked", run = function(r)
			if Placed(r) ~= true then return end
			r:Set("minimapRevealMapPin", false)
			Sweep(r, "box off", "Map pin unticked", true)
		end },
		{ key = "real, box off", title = "the minimap stays hidden (Map pin unticked)", run = function(r)
			if Placed(r) ~= true then return end
			r:Set("minimapRevealMapPin", false)
			Watch(r, "watching the minimap stay hidden (Map pin unticked)", false)
		end },
		{ key = "real, box on", title = "the minimap comes up for the pin (Map pin ticked)", run = function(r)
			if Placed(r) ~= true then return end
			r:Set("minimapRevealMapPin", true)
			Watch(r, "watching the minimap come up for the pin (Map pin ticked)", true)
		end },
		{ key = "SPF journey", title = "a Shortest Path journey, Not for Shortest Path ticked", run = function(r)
			if Placed(r) ~= true then return end
			local api = SPF()
			if not api then return r:Skip("Shortest Path Forever isn't loaded") end
			if api.Active() then return r:Skip("a journey of yours is under way (left alone)") end
			r:Set("minimapRevealMapPin", true)
			r:Set("minimapRevealMapPinSkipSPF", true)
			C_Map.ClearUserWaypoint()
			local okGo, went = pcall(api.Navigate, OWNER, state.spot.map, state.spot.x, state.spot.y, "Cinematic test")
			r:Log(("SPF Navigate: %s %s"):format(tostring(okGo), tostring(went)))
			if okGo and went then r:Keep("spf", true) end
			local started = GetTime()
			local up = r:WaitFor("Starting a Shortest Path journey: waiting for its pin.", { handsOff = true, seconds = 15,
				check = function()
					if C_Map.GetUserWaypoint() and api.Active() then return "up" end
					if GetTime() - started >= 15 then return "none" end
				end })
			if up ~= "up" then
				return r:Fail(("SPF put no map pin up in 15 s (guided %s, pin %s)"):format(tostring(api.Active()),
					tostring(C_Map.GetUserWaypoint())))
			end
			r:Log(("SPF's pin is up after %.1f s (journey guided %s)"):format(GetTime() - started, tostring(api.Active())))
			Sweep(r, "SPF journey", "a Shortest Path journey, Not for Shortest Path ticked", true)
		end },
	},
})
