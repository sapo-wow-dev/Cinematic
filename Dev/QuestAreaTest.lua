-- /cine debug questarea: when does Forever's minimap draw a quest's area, and
-- when only the gold arrow on its rim? Quest areas (Minimap page, Reveal) on
-- Forever reads the quest log, not the minimap (the sweep gets no answer
-- there): a quest counts as on the minimap when its spot from
-- C_QuestLog.GetQuestsOnMap is within the view radius + 25 yards
-- (NodeSweep.lua QuestsOnMinimap). 2026-12-05 in Stranglethorn: Tiger Mastery
-- (91 yd) and Panther Mastery (180 yd) brought it up, view radius 233 yd, yet
-- the minimap drew no area, only a gold arrow on its rim.
-- A kit test (Dev/TestKit.lua), hands off, standing where you are. Steps:
--   1 look       every quest on the map: its spot, our yards (and the quick
--                corners way, /cine debug tracking's line), the game's own
--                distance (GetDistanceSqToQuest), inside its area
--                (C_Minimap.IsInsideQuestBlob), watched, super tracked, done,
--                its blob count, and the clock hour it lies at on the
--                minimap (to match the arrow); a shot of the minimap
--   2 watch      the quests Quest areas counts now, their watch flipped
--                (watched <-> not): a shot, the reads again; flipped back
--   3 supertrack the super tracking moved to the nearest other unfinished
--                quest, then to none: a shot each (does the drawn area go
--                with it?); put back
--   4 inside     you walk into the super tracked quest's drawn area: the
--                game says you're inside, Quest areas keeps the minimap up
--                for it, by name (the one walk)
--   5 fix        nothing super tracked: no unfinished quest counts; the Why
--                line names what keeps the minimap up
-- Watch and super tracking are put back at the end, or at the next login
-- after a /reload mid-run (putBack). Ledger: Tools/tests/quest-area-reveal.md.
-- Into CinematicDB.questAreaTestLog. Dev copy only (CinematicDev.toc).
local _, ns = ...

local REACH = 25 -- yards past the view radius Quest areas counts an area (NodeSweep.lua QUEST_AREA_REACH)

local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local function Num(v) return type(v) == "number" and not Secret(v) end

-- Where you are in world yards (x north, y west), or nil and why.
local function Here()
	local mapID = C_Map.GetBestMapForUnit("player")
	if not Num(mapID) then return nil, "no map here" end
	local pos = C_Map.GetPlayerMapPosition(mapID, "player")
	if not pos then return nil, "no position on the map here" end
	local continent, world = C_Map.GetWorldPosFromMapPos(mapID, pos)
	if not (world and Num(world.x) and Num(world.y)) then return nil, "no world position" end
	return { map = mapID, continent = continent, x = world.x, y = world.y }
end

-- The clock hour a spot north / west of you lies at on the minimap (12 up),
-- with the minimap turning with you when rotateMinimap is on.
local function Clock(north, west)
	local deg = math.deg(math.atan2(-west, north)) -- (clockwise from north)
	if GetCVar("rotateMinimap") == "1" then
		local ok, facing = pcall(GetPlayerFacing)
		if ok and Num(facing) then deg = deg + math.deg(facing) end -- (facing turns left)
	end
	local hour = math.floor((deg % 360) / 30 + 0.5) % 12
	return hour == 0 and 12 or hour
end

local function Watched(id)
	local ok, kind = pcall(C_QuestLog.GetQuestWatchType, id)
	if not ok then return "err" end
	return kind == nil and "no" or kind == 1 and "manual" or kind == 0 and "auto" or tostring(kind)
end

local function SuperTracked()
	local ok, id = pcall(C_SuperTrack.GetSuperTrackedQuestID)
	return ok and Num(id) and id ~= 0 and id or nil
end

-- Every quest on your map now, one line each; the ones Quest areas counts.
local function Look(r, label)
	local here, why = Here()
	if not here then
		r:Log(label .. ": CAN'T TELL: " .. why)
		return nil
	end
	local okRadius, radius = pcall(C_Minimap.GetViewRadius)
	radius = okRadius and Num(radius) and radius or nil
	local okZoom, zoom = pcall(Minimap.GetZoom, Minimap)
	r:Log(("%s: map %d, view radius %s yd, zoom %s, rotateMinimap %s, questPOI %s, map for POIs %s, super tracked %s"):format(
		label, here.map, radius and ("%.0f"):format(radius) or "?", okZoom and tostring(zoom) or "?",
		tostring(GetCVar("rotateMinimap")), tostring(GetCVar("questPOI")),
		tostring(select(2, pcall(C_QuestLog.GetMapForQuestPOIs))), tostring(SuperTracked())))
	if ns.QuestRevealReport then r:Log(label .. ": tracking line: " .. tostring(ns.QuestRevealReport())) end
	local quests = C_QuestLog.GetQuestsOnMap(here.map)
	if type(quests) ~= "table" then
		r:Log(label .. ": GetQuestsOnMap gave " .. type(quests))
		return nil
	end
	local counted, all, any = {}, {}, {}
	local blobCount = _G.GetQuestPOIBlobCount
	for _, q in ipairs(quests) do
		local id = q.questID
		if Num(id) and Num(q.x) and Num(q.y) then
			local _, world = C_Map.GetWorldPosFromMapPos(here.map, CreateVector2D(q.x, q.y))
			local north, west = world and world.x - here.x, world and world.y - here.y
			local yards = north and math.sqrt(north ^ 2 + west ^ 2)
			local okD, distSq, onContinent = pcall(C_QuestLog.GetDistanceSqToQuest, id)
			local game = okD and Num(distSq) and math.sqrt(distSq)
			local okIn, inside = pcall(C_Minimap.IsInsideQuestBlob, id)
			local done = C_QuestLog.IsComplete(id) == true
			local okB, blobs = pcall(blobCount or error, id)
			-- (As Quest areas counts since run q183a: a turn-in in the view, or
			-- the super tracked quest's spot in it (+REACH) or you inside its area.)
			local super = SuperTracked()
			local counts = yards and radius and (done and yards <= radius
				or id == super and (yards <= radius + REACH or (okIn and inside == true))) or false
			local entry = { id = id, title = C_QuestLog.GetTitleForQuestID(id) or tostring(id), yards = yards,
				counts = counts }
			all[#all + 1] = entry
			if counts and not done then counted[#counted + 1] = entry end
			if counts then any[#any + 1] = entry end
			r:Log(("  %s (%d): spot %.4f, %.4f; ours %s yd at %s o'clock; game's %s yd (on continent %s); inside area %s; watched %s; done %s; inProgress %s; indicator %s; depth %s; objectives %s; blobs %s; Quest areas counts it %s"):format(
				entry.title, id, q.x, q.y, yards and ("%.0f"):format(yards) or "?",
				north and tostring(Clock(north, west)) or "?", game and ("%.0f"):format(game) or tostring(distSq),
				tostring(onContinent), okIn and tostring(inside) or "err", Watched(id), tostring(done),
				tostring(q.inProgress), tostring(q.isMapIndicatorQuest), tostring(q.childDepth),
				tostring(q.numObjectives), blobCount and (okB and tostring(blobs) or "err") or "no such function",
				tostring(counts)))
		end
	end
	table.sort(counted, function(a, b) return a.yards < b.yards end)
	table.sort(any, function(a, b) return a.yards < b.yards end)
	r:Log(("%s: %d quests on the map, %d areas Quest areas counts, %d counted in all (turn-ins too)"):format(label,
		#all, #counted, #any))
	return counted, all, any
end

local function MinimapShot(r, label)
	r:Shot(label, { behind = Minimap })
end

ns.TestKit.Define({
	name = "questarea",
	key = "questAreaTest",
	title = "Minimap quest areas: area or rim arrow",
	about = "when the minimap draws a quest's area and when only its rim arrow; hands off, where you stand",
	needs = "Out in the open world with quests nearby (where a gold arrow sits on the minimap's rim)",
	-- (No gamepad gate: the minimap draws quest areas the same with either input.)
	files = { "UI/NodeSweep.lua" },
	context = function()
		local zone = GetZoneText and GetZoneText() or "?"
		return ("zone %s; Quest areas %s, Quest turn-ins %s; quests-only reveal %s"):format(zone,
			tostring(ns.db.minimapRevealAreas), tostring(ns.db.minimapRevealTurnIns),
			tostring(ns.CanRevealQuestsOnly and ns.CanRevealQuestsOnly()))
	end,
	putBack = function(extra)
		local said = {}
		for key, was in pairs(extra) do
			local id = tonumber(key:match("^watch:(%d+)$") or "")
			if id then
				if was == "no" then C_QuestLog.RemoveQuestWatch(id) else C_QuestLog.AddQuestWatch(id) end
				said[#said + 1] = ("watch %d %s"):format(id, was == "no" and "off" or "on")
			end
		end
		if extra.superTracked ~= nil then
			C_SuperTrack.SetSuperTrackedQuestID(extra.superTracked == "<nil>" and 0 or extra.superTracked)
			said[#said + 1] = "super tracked " .. tostring(extra.superTracked)
		end
		return #said > 0 and table.concat(said, ", ") or "nothing changed"
	end,
	steps = {
		{ key = "look", proven = "questarea run q7525: 8 quests read, our yards = the game's", title = "every quest on the map, and the minimap", run = function(r)
			local counted, all = Look(r, "look")
			MinimapShot(r, "minimap as it is")
			if not all then return r:Fail("couldn't read the quests on this map") end
			r:Verdict(#all > 0, ("%d quests read, %d counted by Quest areas"):format(#all, #(counted or {})))
		end },
		{ key = "watch", proven = "questarea run q65d6: watch flipped and back, super tracking put back", title = "the counted quests' watch flipped", run = function(r)
			local counted = Look(r, "before")
			-- (Run q7525: Tiger Mastery was done by then, a turn-in, and this step
			-- skipped. Only an unfinished quest has an area to draw.)
			if not counted or #counted == 0 then
				return r:Skip("no unfinished quest's spot is within the minimap's view here: stand nearer one")
			end
			-- (Run qfd20: taking the super tracked quest off the tracker dropped
			-- its super tracking too, and this step didn't put it back: the
			-- player's was lost. Kept first, put back here and in putBack.)
			local superWas = SuperTracked()
			r:Keep("superTracked", superWas or "<nil>")
			local flipped = {}
			for i = 1, math.min(3, #counted) do
				local q = counted[i]
				local was = Watched(q.id)
				r:Keep("watch:" .. q.id, was)
				local ok, did
				if was == "no" then ok, did = pcall(C_QuestLog.AddQuestWatch, q.id)
				else ok, did = pcall(C_QuestLog.RemoveQuestWatch, q.id) end
				q.was = was
				flipped[#flipped + 1] = q
				r:Log(("%s: watched %s -> %s (call %s %s)"):format(q.title, was, Watched(q.id), tostring(ok), tostring(did)))
			end
			r:Sleep(1.5)
			Look(r, "flipped")
			MinimapShot(r, "watch flipped")
			local changed = 0
			for _, q in ipairs(flipped) do
				local was = q.was
				if (Watched(q.id) == "no") ~= (was == "no") then changed = changed + 1 end
				if was == "no" then C_QuestLog.RemoveQuestWatch(q.id) else C_QuestLog.AddQuestWatch(q.id) end
			end
			r:Sleep(1)
			if SuperTracked() ~= superWas then
				r:Log(("super tracking %s after the watch flip (was %s): put back"):format(tostring(SuperTracked()),
					tostring(superWas)))
				pcall(C_SuperTrack.SetSuperTrackedQuestID, superWas or 0)
				r:Sleep(1)
			end
			Look(r, "put back")
			r:Verdict(changed == #flipped, ("%d of %d watches flipped, then put back"):format(changed, #flipped))
			r:Verdict(SuperTracked() == superWas, ("super tracking back as it was (%s)"):format(tostring(superWas)))
		end },
		-- (Run q7525: the gold rim arrow is the super tracked quest's, rule
		-- forever.minimap.supertrack-rim-arrow. Run q6808: with Panther Mastery
		-- super tracked, its area was drawn around you though its spot was 332 yd
		-- off, and no other quest's area showed. Asked now, wherever you stand:
		-- does the area go with the super tracking? A shot with the super
		-- tracking moved to another unfinished quest, one with none.)
		{ key = "supertrack", proven = "questarea run q183a: the area and arrow follow the super tracking", title = "super tracking moved, then none", run = function(r)
			local _, all = Look(r, "before")
			if not all then return r:Fail("couldn't read the quests on this map") end
			local was = SuperTracked()
			r:Keep("superTracked", was or "<nil>")
			local other
			for _, q in ipairs(all) do
				if q.id ~= was and not C_QuestLog.IsComplete(q.id) and (not other or q.yards < other.yards) then other = q end
			end
			local moved
			if other then
				pcall(C_SuperTrack.SetSuperTrackedQuestID, other.id)
				r:Sleep(1.5)
				moved = SuperTracked() == other.id
				Look(r, "super tracked " .. other.title)
				MinimapShot(r, "super tracked " .. other.title)
			else
				r:Log("no other unfinished quest on this map to move the super tracking to")
			end
			pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
			r:Sleep(1.5)
			local cleared = SuperTracked() == nil
			Look(r, "super tracked none")
			MinimapShot(r, "super tracked none")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, was or 0)
			r:Sleep(1)
			r:Log(("super tracked put back: %s (was %s)"):format(tostring(SuperTracked()), tostring(was)))
			r:Verdict((moved or not other) and cleared and SuperTracked() == was,
				("moved to %s %s, cleared %s, put back"):format(other and other.title or "-", tostring(moved), tostring(cleared)))
		end },
		-- (Run q183a: only the super tracked quest's area is drawn, and it
		-- reaches far past its spot. Quest areas now also counts it while
		-- you're inside it, by C_Minimap.IsInsideQuestBlob, false at every look
		-- so far, never inside one. One walk: into the drawn outline.)
		{ key = "inside", proven = "questarea run q5d28: inside true in the middle, minimap up, named", title = "inside the super tracked quest's area", run = function(r)
			local id = SuperTracked()
			if not id or C_QuestLog.IsComplete(id) then
				return r:Skip("no unfinished quest is super tracked: super track one whose area is near (its blue outline)")
			end
			if not (ns.CanRevealQuestsOnly and ns.CanRevealQuestsOnly()) then
				return r:Skip("Quest areas doesn't use the quest log on this client (the sweep answers, or no quest APIs)")
			end
			local title = C_QuestLog.GetTitleForQuestID(id) or tostring(id)
			Look(r, "outside")
			-- (Run qe2ff: "I'm inside it" clicked standing on the outline's edge
			-- (its shot), IsInsideQuestBlob false: no answer. Now the middle, and
			-- the button only for "it never said so".)
			local how = r:WaitFor(("Walk to the MIDDLE of %s's blue outline on the minimap, well inside its edge, then stop."):format(title), {
				buttons = { "I'm in the middle: nothing happened" },
				check = function()
					local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, id)
					return ok and isIn == true and not ns.playerMoving and "inside" or nil
				end })
			local okIn, isIn = pcall(C_Minimap.IsInsideQuestBlob, id)
			r:Log(("woke by %s; IsInsideQuestBlob(%d) %s %s"):format(tostring(how), id, tostring(okIn), tostring(isIn)))
			r:Sleep(2) -- (the next quest look: on stopping, NodeSweep.lua questLook.Due)
			Look(r, "inside")
			MinimapShot(r, "inside " .. title)
			local up, names = false, nil
			if ns.MinimapRevealWhy then up, names = ns.MinimapRevealWhy(GetTime()) end
			r:Log(("reveal now: up %s, by %s"):format(tostring(up), tostring(names)))
			r:Verdict(okIn and isIn == true, "the game says you're inside the super tracked quest's area")
			r:Verdict(up and type(names) == "string" and names:find(title, 1, true) ~= nil,
				("Quest areas keeps the minimap up for %s, named"):format(title))
		end },
		-- (The fix itself, where you stand: with nothing super tracked no
		-- unfinished quest counts; the Why line names what keeps it up.)
		{ key = "fix", proven = "questarea run q5d28: none super tracked, none counts; Why line named", title = "nothing super tracked: no quest area counts", run = function(r)
			if not (ns.CanRevealQuestsOnly and ns.CanRevealQuestsOnly()) then
				return r:Skip("Quest areas doesn't use the quest log on this client (the sweep answers, or no quest APIs)")
			end
			local was = SuperTracked()
			r:Keep("superTracked", was or "<nil>")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
			r:Sleep(1)
			local report = ns.QuestRevealReport and ns.QuestRevealReport() or ""
			r:Log("tracking line: " .. tostring(report))
			r:Verdict(not report:find("area, [%d]+ yd[^)]*reveals"),
				"no unfinished quest's area counts with nothing super tracked")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, was or 0)
			r:Sleep(1)
			local why = ns.WhyTriggerNowForTest and ns.WhyTriggerNowForTest("tracking")
			r:Log(("put back: super tracked %s; Why's line: %s"):format(tostring(SuperTracked()), tostring(why)))
			if why ~= nil then
				local up, names = ns.MinimapRevealWhy(GetTime())
				r:Verdict(not (up and names) or why:find(names, 1, true) ~= nil, "the Why line names what keeps it up")
			end
		end },
	},
})
