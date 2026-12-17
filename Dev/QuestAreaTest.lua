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

local Steps = ns.TestSteps
local REACH = 25 -- yards past the view radius Quest areas counts an area (NodeSweep.lua QUEST_AREA_REACH)

local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local function Num(v) return type(v) == "number" and not Secret(v) end

-- CineMode on for the run (CineMode is always on for a player's report); what it was
-- is kept once, by the first step that turns it on (putBack: areaCine).
local function CineOn(r)
	local was = ns.IsCineModeOn and ns.IsCineModeOn() and true or false
	return Steps.Cine(r, true, not was and { keep = "areaCine" } or nil)
end

-- What's on screen of the minimap, against a UI at full (0 when it isn't shown).
local function Seen()
	if not ns.Flag(Minimap:IsVisible()) then return 0 end
	return (Num(Minimap:GetEffectiveAlpha()) and Minimap:GetEffectiveAlpha() or 1)
		/ math.max(Num(UIParent:GetEffectiveAlpha()) and UIParent:GetEffectiveAlpha() or 1, 0.01)
end
local MAP_ROWS = { "minimap", "minimapheader", "minimapzone", "minimaptracking", "minimapcalendar", "minimapclock",
	"minimapaddons" }
-- The minimap forced up or off in CineMode (every setting through r:Set: put back by the kit).
local function MapShows(r, up)
	local show = {}
	for key, value in pairs(ns.db.cineShow or {}) do show[key] = value end
	for _, key in ipairs(MAP_ROWS) do show[key] = up end
	r:Set("cineShow", show)
	r:Set("alwaysShowMinimap", up)
	-- (Run q0142: the user's profile "My setup" had Show in: Minimap OFF, so Cinematic made no
	-- entry for the minimap and nothing faded it in q2ad2, qe11a and q0142 (/cine debug minimap:
	-- "not faded by Cinematic now ... minimap page handled false"). The test sets it, as a
	-- player's report has it on.)
	r:Set("showInMinimap", true)
	ns.BumpSettings()
end
-- Waits up to `secs` for the minimap to be up (or gone); whether it came.
local function WaitMap(r, up, secs)
	for _ = 1, secs * 2 do
		local seen = Seen()
		if up and seen > 0.95 or not up and seen < 0.02 then return true end
		r:Sleep(0.5)
	end
	return false
end

-- The managed entry of a frame (Frames.lua's ns.managed).
local function EntryOf(frame)
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == frame then return entry end
	end
end
-- What Inspect (/cine why) says about the minimap now: its status and every reason, logged.
local function WhyMinimap(r, label)
	local entry = EntryOf(Minimap)
	if not (entry and ns.WhyExplainForTest) then r:Log(label .. ": no managed minimap entry or no Inspect") return end
	local ok, title, status, out = pcall(ns.WhyExplainForTest, entry)
	if not ok then r:Log(label .. ": Inspect errored: " .. tostring(title)) return end
	r:Log(("%s: Inspect says %s is %s"):format(label, tostring(title), tostring(status)))
	for _, item in ipairs(out or {}) do
		r:Log(("    %s: %s (%s%s)"):format(tostring(item.state), tostring(item.text), tostring(item.page),
			item.setting and (", " .. tostring(item.setting)) or ""))
	end
end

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

-- One write to the Minimap frame from a state with the quest rings drawn, no entry, CineMode off,
-- a shot before and after, then (unless last) the Reload button so the next probe starts from the
-- rings again: the loss is permanent until a /reload, so probes in one step contaminate each other.
local function CycleProbe(r, what, write, last)
	if ns.isRetail then return r:Skip("retail: not the report's client") end
	local target
	for _, q in ipairs(select(2, Look(r, "before")) or {}) do
		if not C_QuestLog.IsComplete(q.id) then
			local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, q.id)
			if ok and isIn == true then target = target or q end
		end
	end
	if not target then return r:Skip("not inside any unfinished quest's blue outline: stand inside one") end
	if not (ns.MinimapMaskValues and Minimap.SetMaskTexture and Minimap.SetIconScale and ns.BLOB_ALPHAS) then
		return r:Skip("the mask, icon or blob setters are not here")
	end
	local superWas = SuperTracked()
	r:Keep("superTracked", superWas or "<nil>")
	pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
	r:Set("showInMinimap", false)
	ns.BumpSettings()
	if not Steps.Cine(r, false, { keep = "areaCine" }) then return end
	local blank, back = ns.MinimapMaskValues()
	local function Mark(label)
		r:Sleep(2)
		local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, target.id)
		r:Log(("%s: on screen %.2f; inside %s %s"):format(label, Seen(), tostring(ok), tostring(isIn)))
		MinimapShot(r, label)
	end
	Mark(what .. " start (rings expected)")
	write(blank, back)
	Mark(what .. " after (rings gone = this write loses them)")
	pcall(C_SuperTrack.SetSuperTrackedQuestID, superWas or 0)
	r:Sleep(1)
	r:Verdict(SuperTracked() == superWas, ("super tracking back as it was (%s)"):format(tostring(superWas)))
	if not last then
		r:WaitFor("Reload, so the next write starts from the rings again", { check = function() return false end,
			buttons = { { kind = "reload" } } })
	end
end

-- The real fade (the player's flow): rings, the entry made, CineMode on, the map fades, shot (the outline
-- must be hidden), the map raised, shot (the rings must be back). Ends with the Reload button unless last.
local function RealFade(r, what, last)
	if ns.isRetail then return r:Skip("retail: not the report's client") end
	local target
	for _, q in ipairs(select(2, Look(r, "before")) or {}) do
		if not C_QuestLog.IsComplete(q.id) then
			local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, q.id)
			if ok and isIn == true then target = target or q end
		end
	end
	if not target then return r:Skip("not inside any unfinished quest's blue outline: stand inside one") end
	local superWas = SuperTracked()
	r:Keep("superTracked", superWas or "<nil>")
	pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
	local function Mark(label)
		r:Sleep(1)
		local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, target.id)
		local entry = EntryOf(Minimap)
		local left, bottom = Minimap:GetCenter()
		r:Log(("%s: on screen %.2f; entry %s; CineMode %s; inside %s %s; blobs hidden by us %s; shrunk %s parked full size %s; scale %.3f centre %s,%s"):format(
			label, Seen(), tostring(entry ~= nil), tostring(ns.IsCineModeOn and ns.IsCineModeOn()), tostring(ok), tostring(isIn),
			tostring(ns.minimapBlobsHidden), tostring(entry and entry.shrunk), tostring(entry and entry.parkedFullSize),
			Minimap:GetScale(), tostring(left and math.floor(left)), tostring(bottom and math.floor(bottom))))
		MinimapShot(r, label)
	end
	r:Set("showInMinimap", false)
	ns.BumpSettings()
	if not Steps.Cine(r, false, { keep = "areaCine" }) then return end
	r:Sleep(2)
	Mark(what .. ": F0 rings expected")
	MapShows(r, false)
	r:Sleep(1)
	if not Steps.Cine(r, true) then return end
	local waited = 0
	while Seen() > 0.05 and waited < 12 do r:Sleep(1) waited = waited + 1 end
	local faded = EntryOf(Minimap)
	r:Verdict(faded and faded.parkedFullSize == true and Seen() <= 0.05,
		"faded: the map is parked off screen and nothing of it is on screen")
	Mark(what .. ": F1 map faded (outline hidden?)")
	MapShows(r, true)
	waited = 0
	while Seen() < 0.95 and waited < 12 do r:Sleep(1) waited = waited + 1 end
	r:Sleep(3)
	Mark(what .. ": F2 map raised (rings back?)")
	local raised = EntryOf(Minimap)
	r:Verdict(raised and not raised.parkedFullSize and ns.minimapBlobsHidden == false, "raised: the map is back in its place")
	pcall(C_SuperTrack.SetSuperTrackedQuestID, superWas or 0)
	r:Sleep(1)
	r:Verdict(SuperTracked() == superWas, ("super tracking back as it was (%s)"):format(tostring(superWas)))
	if not last then
		-- (The entry must not exist at the next login: run q9a88's second pass began with the rings
		-- already lost, the entry made at login with CineMode on, "showInMinimap" still true.)
		r:Set("showInMinimap", false)
		ns.BumpSettings()
		r:WaitFor("Reload, so the next fade starts from the rings again", { check = function() return false end,
			buttons = { { kind = "reload" } } })
	end
end

-- The write for CycleProbe: the blob setters whose name matches the pattern, 0, half a second, back
-- to the values we restore (ns.BLOB_ALPHAS).
local function BlobWrite(r, pattern, midShot)
	return function()
		local names = {}
		for method in pairs(ns.BLOB_ALPHAS) do
			if (type(pattern) == "function" and pattern(method)) or (type(pattern) == "string" and method:find(pattern)) then
				names[#names + 1] = method
			end
		end
		table.sort(names)
		-- (Taken BEFORE the zero: our own hook on each setter records what Lua writes into
		-- ns.BLOB_ALPHAS, so reading it after the zero gives 0 back. The q2ede run's cycleblob did
		-- exactly that: its "back" wrote 0.)
		local saved = {}
		for _, method in ipairs(names) do saved[method] = ns.BLOB_ALPHAS[method] end
		r:Log(("writing %d setter(s): %s; back to %s"):format(#names, table.concat(names, ", "),
			tostring(saved[names[1]])))
		for _, method in ipairs(names) do pcall(Minimap[method], Minimap, 0) end
		r:Sleep(0.5)
		if midShot then
			r:Sleep(1)
			MinimapShot(r, midShot)
		end
		for _, method in ipairs(names) do pcall(Minimap[method], Minimap, saved[method]) end
		for _, method in ipairs(names) do ns.BLOB_ALPHAS[method] = saved[method] end
	end
end

ns.TestKit.Define({
	name = "questarea",
	key = "questAreaTest",
	title = "Minimap quest areas: area or rim arrow",
	about = "when the minimap draws a quest's area and when only its rim arrow; hands off, where you stand",
	needs = "Out in the open world with quests nearby (where a gold arrow sits on the minimap's rim)",
	-- (No gamepad gate: the minimap draws quest areas the same with either input.)
	files = { "UI/NodeSweep.lua" },
	settings = { "cineShow", "alwaysShowMinimap", "showInMinimap", "minimapRevealAreas", "minimapRevealTurnIns", "minimapRevealIcons",
		"minimapRevealNodes", "minimapRevealMapPin", "minimapQuestGivers" },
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
		-- (Step 6: the game's own switches and CineMode, put back after a /reload too.)
		if extra["cvar:questPOI"] ~= nil then
			pcall(SetCVar, "questPOI", extra["cvar:questPOI"])
			said[#said + 1] = "questPOI " .. tostring(extra["cvar:questPOI"])
		end
		local trackIndex = tonumber(extra.trackingIndex or "")
		if trackIndex and extra.trackingWas ~= nil and C_Minimap and C_Minimap.SetTracking then
			pcall(C_Minimap.SetTracking, trackIndex, extra.trackingWas == true or extra.trackingWas == "true")
			said[#said + 1] = "Quest POIs tracking " .. tostring(extra.trackingWas)
		end
		if extra.areaCine == false and ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then
			Cinematic_ToggleCineMode()
			said[#said + 1] = "CineMode off again"
		end
		if extra.redrawHold ~= nil then
			ns.devHoldMinimapRedraw = nil
			said[#said + 1] = "minimap redraw released"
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
			-- (Run q2ad2: this step ran with CineMode off and "keeps the minimap up" failed,
			-- reveal up false: the earlier runs had it on. A report is always with it on.)
			if not CineOn(r) then return end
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
		-- (B75, a player: the blue areas are gone with Cinematic on, with every other
		-- addon off, the map up (our hide flags false in his /cine debug minimap), his
		-- tracking menu at the default with Quest POIs on. Left: does one of the game's
		-- own two switches take the areas away by itself? questPOI (a character CVar,
		-- "the quest POI system will be used") and the minimap Tracking menu's Quest
		-- POIs entry. Stand INSIDE the super tracked quest's drawn area (the step 4 walk;
		-- run 4 and 6 together), CineMode on: each switch flipped, the area read by
		-- IsInsideQuestBlob and the blob count and a shot, then put back and read again.)
		{ key = "settings", title = "the game's own quest area switches: questPOI and the Quest POIs tracking", run = function(r)
			if ns.isRetail then return r:Skip("retail: not the report's client") end
			local id = SuperTracked()
			if not id or C_QuestLog.IsComplete(id) then
				return r:Skip("super track an unfinished quest and stand inside its blue outline (run steps 4 and 6 together)")
			end
			local okIn0, isIn0 = pcall(C_Minimap.IsInsideQuestBlob, id)
			if not (okIn0 and isIn0 == true) then
				return r:Skip("not inside the super tracked quest's area (IsInsideQuestBlob " .. tostring(isIn0) .. "): run 4 and 6 together")
			end
			if not CineOn(r) then return end
			local blobCount = _G.GetQuestPOIBlobCount
			local function Read(label)
				local okIn, isIn = pcall(C_Minimap.IsInsideQuestBlob, id)
				local okB, blobs = pcall(blobCount or error, id)
				local alpha = Minimap:IsVisible() and Minimap:GetEffectiveAlpha() or 0
				r:Log(("%s: inside area %s; blobs %s; minimap on screen %s; CineMode %s; questPOI %s; %s"):format(label,
					okIn and tostring(isIn) or "err", blobCount and (okB and tostring(blobs) or "err") or "no such function",
					Num(alpha) and ("%.2f"):format(alpha) or "?", tostring(ns.IsCineModeOn and ns.IsCineModeOn()),
					tostring(GetCVar("questPOI")), ns.MinimapIconState and ns.MinimapIconState() or "no state"))
				MinimapShot(r, label)
				return okIn and isIn, okB and blobs
			end
			Read("as it is")
			-- questPOI
			local was = GetCVar("questPOI")
			r:Keep("cvar:questPOI", was)
			local flip = was == "0" and "1" or "0"
			pcall(SetCVar, "questPOI", flip)
			r:Sleep(2.5)
			r:Verdict(GetCVar("questPOI") == flip, ("questPOI set to %s (was %s)"):format(flip, tostring(was)))
			local inFlip, blobsFlip = Read("questPOI " .. flip)
			pcall(SetCVar, "questPOI", was)
			r:Sleep(2.5)
			local inBack, blobsBack = Read("questPOI back to " .. tostring(was))
			r:Verdict(GetCVar("questPOI") == was, "questPOI put back")
			r:Log(("ANSWER questPOI %s: inside area %s, blobs %s; back to %s: inside area %s, blobs %s"):format(flip,
				tostring(inFlip), tostring(blobsFlip), tostring(was), tostring(inBack), tostring(blobsBack)))
			-- the Tracking menu's Quest POIs entry
			local want = Enum and Enum.MinimapTrackingFilter and Enum.MinimapTrackingFilter.QuestPOIs
			local index, active, name
			if want and C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetTrackingFilter then
				for i = 1, C_Minimap.GetNumTrackingTypes() do
					local ok, filter = pcall(C_Minimap.GetTrackingFilter, i)
					if ok and type(filter) == "table" and filter.filterID == want then
						local okI, info = pcall(C_Minimap.GetTrackingInfo, i)
						index, active, name = i, okI and type(info) == "table" and info.active == true, okI and type(info) == "table" and info.name
						break
					end
				end
			end
			if not index then
				r:Log("ANSWER tracking: no Quest POIs entry in this character's Tracking menu")
				return r:Skip("no Quest POIs tracking entry here (the questPOI half is above)")
			end
			r:Keep("trackingIndex", index)
			r:Keep("trackingWas", active)
			local okSet = pcall(C_Minimap.SetTracking, index, not active)
			r:Sleep(2.5)
			local _, nowInfo = pcall(C_Minimap.GetTrackingInfo, index)
			local nowActive = type(nowInfo) == "table" and nowInfo.active == true
			r:Verdict(okSet and nowActive == (not active), ("Quest POIs tracking (%s, index %d) set %s (was %s)"):format(
				tostring(name), index, tostring(not active), tostring(active)))
			local inT, blobsT = Read("Quest POIs tracking " .. tostring(not active))
			pcall(C_Minimap.SetTracking, index, active)
			r:Sleep(2.5)
			local _, backInfo = pcall(C_Minimap.GetTrackingInfo, index)
			local inB, blobsB = Read("Quest POIs tracking back to " .. tostring(active))
			r:Verdict(type(backInfo) == "table" and (backInfo.active == true) == active, "Quest POIs tracking put back")
			r:Log(("ANSWER tracking %s: inside area %s, blobs %s; back to %s: inside area %s, blobs %s"):format(
				tostring(not active), tostring(inT), tostring(blobsT), tostring(active), tostring(inB), tostring(blobsB)))
		end },
		-- (B75: the player has NOTHING super tracked (his /run: 1 nil), the areas gone with
		-- Cinematic on. Run q2ad2 and his screenshot show the game drawing SEVERAL areas
		-- at once, so Q7 (only the super tracked quest's) is wrong. Quest areas counts
		-- an unfinished quest only when it's super tracked (NodeSweep.lua QuestsOnMinimap,
		-- drawn = done or id == tracked): with nothing super tracked no area brings the
		-- faded minimap up, and the faded minimap hides the areas by design. Stand inside
		-- one or two quests' blue outlines (run 4 and 7 together). CineMode on, Reveal
		-- boxes ticked.
		--   P1 nothing super tracked: which areas the game says you are inside
		--   P2 the minimap off in CineMode: does our reveal keep it up (reveal state, seen)?
		--   P3 and are the areas then hidden by us (flags, a shot)?
		--   P4 the minimap forced up: areas drawn, our flags false (a shot)
		--   P6 the watch of one such quest taken off: does its area go (a shot)? put back
		--   P5 that quest super tracked, the minimap off again: does the reveal now keep it up?
		-- Super tracking, watch, CineMode and the settings put back.)
		{ key = "unselected", title = "nothing super tracked: are the areas drawn, does the map come up", run = function(r)
			if ns.isRetail then return r:Skip("retail: not the report's client") end
			local _, all = Look(r, "before")
			if not all then return r:Fail("couldn't read the quests on this map") end
			local function Inside()
				local list = {}
				for _, q in ipairs(all) do
					if not C_QuestLog.IsComplete(q.id) then
						local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, q.id)
						if ok and isIn == true then list[#list + 1] = q end
					end
				end
				return list
			end
			local function Names(list)
				local names = {}
				for _, q in ipairs(list) do names[#names + 1] = ("%s (%d)"):format(q.title, q.id) end
				return #names > 0 and table.concat(names, ", ") or "none"
			end
			local inside = Inside()
			if #inside == 0 then
				return r:Skip("not inside any unfinished quest's blue outline: stand inside one (best two), or run 4 and 7 together")
			end
			if not CineOn(r) then return end
			r:Set("minimapRevealAreas", true)
			r:Set("minimapRevealTurnIns", true)
			local superWas = SuperTracked()
			r:Keep("superTracked", superWas or "<nil>")
			local function Reveal()
				local up, names = false, nil
				if ns.MinimapRevealWhy then up, names = ns.MinimapRevealWhy(GetTime()) end
				return tostring(up), tostring(names)
			end
			-- P1
			pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
			r:Sleep(1.5)
			r:Verdict(SuperTracked() == nil, "nothing is super tracked now")
			inside = Inside()
			r:Log(("P1 nothing super tracked: the game says you are inside %d unfinished quest areas: %s"):format(#inside, Names(inside)))
			if #inside == 0 then return r:Fail("inside no area once the super tracking was cleared: moved?") end
			-- P2, P3
			MapShows(r, false)
			local gone = WaitMap(r, false, 20)
			local up, by = Reveal()
			r:Log(("P2 minimap off in CineMode, nothing super tracked: it went away %s; on screen %.2f; reveal up %s by %s"):format(
				tostring(gone), Seen(), up, by))
			r:Log("  tracking line: " .. tostring(ns.QuestRevealReport and ns.QuestRevealReport()))
			r:Log(("P3 areas hidden by us %s; %s"):format(tostring(ns.minimapBlobsHidden == true),
				ns.MinimapIconState and ns.MinimapIconState() or "no state"))
			r:Shot("P3 minimap faded, nothing super tracked")
			-- P4
			MapShows(r, true)
			r:Verdict(WaitMap(r, true, 20), "P4 the minimap is up")
			r:Sleep(1.5)
			inside = Inside()
			r:Log(("P4 minimap up, nothing super tracked: on screen %.2f; inside %d: %s; areas hidden by us %s"):format(Seen(),
				#inside, Names(inside), tostring(ns.minimapBlobsHidden == true)))
			MinimapShot(r, "P4 minimap up, nothing super tracked")
			-- P6
			local target = inside[1]
			if target then
				local was = Watched(target.id)
				r:Keep("watch:" .. target.id, was)
				if was == "no" then pcall(C_QuestLog.AddQuestWatch, target.id) else pcall(C_QuestLog.RemoveQuestWatch, target.id) end
				r:Sleep(2)
				local okIn, isIn = pcall(C_Minimap.IsInsideQuestBlob, target.id)
				r:Log(("P6 %s watched %s -> %s, nothing super tracked: inside its area %s %s"):format(target.title, was,
					Watched(target.id), tostring(okIn), tostring(isIn)))
				MinimapShot(r, "P6 watch flipped: " .. target.title)
				if was == "no" then pcall(C_QuestLog.RemoveQuestWatch, target.id) else pcall(C_QuestLog.AddQuestWatch, target.id) end
				r:Sleep(1.5)
				r:Verdict(Watched(target.id) == was, "P6 the watch is back as it was")
				-- P5
				pcall(C_SuperTrack.SetSuperTrackedQuestID, target.id)
				r:Sleep(1.5)
				MapShows(r, false)
				local gone5 = WaitMap(r, false, 20)
				local up5, by5 = Reveal()
				r:Log(("P5 %s super tracked, minimap off in CineMode: it went away %s; on screen %.2f; reveal up %s by %s"):format(
					target.title, tostring(gone5), Seen(), up5, by5))
				r:Shot("P5 minimap off, " .. target.title .. " super tracked")
			end
			pcall(C_SuperTrack.SetSuperTrackedQuestID, superWas or 0)
			r:Sleep(1)
			r:Verdict(SuperTracked() == superWas, ("super tracking back as it was (%s)"):format(tostring(superWas)))
		end },
		-- (Run q2ad2 and qe11a: with the minimap rows off and always-show off in CineMode,
		-- the minimap NEVER went away in 20 s, the Quest areas reveal saying nothing, and
		-- our sweep never looked ("last look never"). Something else holds it up. Here:
		-- try to fade it with every Reveal box as it is, then with all of them off, then
		-- each one alone, and log Inspect's status and reasons, the mouse, moving, the
		-- shrink state each time. Which one holds it, or none (then what Inspect names).
		-- Hands off, nothing to stand in; the mouse off the minimap.)
		{ key = "holder", title = "what holds the minimap up when it should fade", run = function(r)
			if ns.isRetail then return r:Skip("retail: not the report's client") end
			if not CineOn(r) then return end
			local BOXES = { "minimapRevealAreas", "minimapRevealTurnIns", "minimapRevealIcons", "minimapRevealNodes",
				"minimapRevealMapPin", "minimapQuestGivers" }
			local function Hold(label)
				local entry = EntryOf(Minimap)
				local up, by = false, nil
				if ns.MinimapRevealWhy then up, by = ns.MinimapRevealWhy(GetTime()) end
				r:Log(("%s: on screen %.2f; mouse on the minimap %s; moving %s; shrunk %s; kept full size %s; reveal up %s by %s"):format(
					label, Seen(), tostring(Minimap.IsMouseOver and Minimap:IsMouseOver()), tostring(ns.playerMoving),
					tostring(entry and entry.shrunk), tostring(ns.KeepMinimapFullSize and ns.KeepMinimapFullSize()),
					tostring(up), tostring(by)))
				WhyMinimap(r, label)
			end
			local db = ns.db
			local boxes = {}
			for _, key in ipairs(BOXES) do boxes[#boxes + 1] = key .. "=" .. tostring(db[key]) end
			r:Log(("start: handleMinimap %s, always show %s, rows %s, sweep by cursor %s; %s"):format(tostring(db.handleMinimap),
				tostring(db.alwaysShowMinimap), tostring((db.cineShow or {}).minimap), tostring(db.minimapNodesByCursor),
				table.concat(boxes, " ")))
			-- A: the boxes as you have them
			MapShows(r, false)
			local goneA = WaitMap(r, false, 15)
			Hold("A boxes as they are, rows off")
			r:Log("ANSWER A: the minimap went away " .. tostring(goneA))
			-- B: every box off
			for _, key in ipairs(BOXES) do r:Set(key, false) end
			ns.BumpSettings()
			local goneB = WaitMap(r, false, 20)
			Hold("B every Reveal box off")
			r:Log("ANSWER B: the minimap went away " .. tostring(goneB))
			r:Shot("B every Reveal box off")
			-- C: each box alone (only when B faded it, else there is nothing to compare)
			if not goneB then
				return r:Log("C skipped: the minimap stays up with every box off, so it is not a Reveal box; Inspect's reasons above name what")
			end
			for _, key in ipairs(BOXES) do
				r:Set(key, true)
				ns.BumpSettings()
				r:Sleep(8)
				local up = Seen() > 0.5
				Hold("C " .. key .. " alone")
				r:Log(("ANSWER C %s alone: the minimap is up %s"):format(key, tostring(up)))
				r:Set(key, false)
				ns.BumpSettings()
				WaitMap(r, false, 15)
			end
		end },
		-- (Run q55da: the map raised by always-show after it faded, nothing super tracked, the
		-- game saying inside Zanzil's Secret, our hide flags false: NO ring drawn. Run qe11a
		-- (Cinematic never fading it) drew both. Here, in one run, same spot: A map up, never
		-- faded in this step; B faded then raised; C the same 10 s later; then what brings the
		-- ring back: D the blob values put back by hand (hide then show), E a zoom nudge, F
		-- Cinematic off the minimap (Show in: Minimap off, the entry removed), G super tracking
		-- it then clearing it. A shot each; the ring is read from the shots, the game has no
		-- getter for what is drawn. Stand inside one unfinished quest's outline.)
		{ key = "raised", title = "raised map shows no quest area: what brings it back", run = function(r)
			if ns.isRetail then return r:Skip("retail: not the report's client") end
			local target
			for _, q in ipairs(select(2, Look(r, "before")) or {}) do
				if not C_QuestLog.IsComplete(q.id) then
					local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, q.id)
					if ok and isIn == true then target = target or q end
				end
			end
			if not target then return r:Skip("not inside any unfinished quest's blue outline: stand inside one") end
			MapShows(r, true) -- (before CineMode comes on, so the minimap is never faded before A)
			if not CineOn(r) then return end
			local superWas = SuperTracked()
			r:Keep("superTracked", superWas or "<nil>")
			local function InArea(label)
				local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, target.id)
				r:Log(("%s: on screen %.2f; areas hidden by us %s; %s inside its area %s %s; watched %s; super tracked %s"):format(
					label, Seen(), tostring(ns.minimapBlobsHidden == true), target.title, tostring(ok), tostring(isIn),
					Watched(target.id), tostring(SuperTracked())))
			end
			pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
			r:Sleep(1.5)
			-- A (run q44b5: the map was faded at the start, so A was not a baseline. Type /reload
			-- first and run this alone: then the map is up, never faded, when A is read.)
			local upAtStart = Seen() > 0.95
			r:Log(("A start: map up at start %s; areas hidden by us %s (a valid baseline needs both: true, false)"):format(
				tostring(upAtStart), tostring(ns.minimapBlobsHidden == true)))
			MapShows(r, true)
			r:Verdict(WaitMap(r, true, 20), "A the minimap is up")
			r:Sleep(1.5)
			InArea("A map up, never faded in this step")
			MinimapShot(r, "A map up, never faded")
			-- B, C
			MapShows(r, false)
			local gone = WaitMap(r, false, 20)
			r:Log("B the minimap went away " .. tostring(gone) .. "; areas hidden by us " .. tostring(ns.minimapBlobsHidden == true))
			MapShows(r, true)
			r:Verdict(WaitMap(r, true, 20), "B the minimap is up again")
			r:Sleep(1.5)
			InArea("B faded then raised")
			MinimapShot(r, "B faded then raised")
			r:Sleep(10)
			InArea("C ten seconds later")
			MinimapShot(r, "C ten seconds later")
			-- D
			ns.SetMinimapBlobsHidden(true)
			r:Sleep(0.5)
			ns.SetMinimapBlobsHidden(false)
			r:Sleep(1.5)
			InArea("D blob values hidden then put back by hand")
			MinimapShot(r, "D blobs hidden then put back")
			-- E
			local zoom = Minimap.GetZoom and Minimap:GetZoom()
			if type(zoom) == "number" and Minimap.SetZoom then
				pcall(Minimap.SetZoom, Minimap, zoom == 0 and 1 or zoom - 1)
				r:Sleep(1.5)
				InArea("E zoom nudged")
				MinimapShot(r, "E zoom nudged")
				pcall(Minimap.SetZoom, Minimap, zoom)
				r:Sleep(1)
			end
			-- F
			r:Set("showInMinimap", false)
			ns.BumpSettings()
			r:Sleep(3)
			InArea("F Cinematic off the minimap (entry " .. tostring(EntryOf(Minimap) ~= nil) .. ")")
			MinimapShot(r, "F Cinematic off the minimap")
			r:Set("showInMinimap", true)
			ns.BumpSettings()
			r:Sleep(2)
			-- (Run q44b5: no ring after B, C, D, E or F, only while super tracked (G); so D to F
			-- do not bring it back. H and I: the game's own refreshes that leave the super
			-- tracking alone.)
			-- H
			local mapID = Here()
			mapID = mapID and mapID.map
			if mapID and C_QuestLog.SetMapForQuestPOIs then
				pcall(C_QuestLog.SetMapForQuestPOIs, mapID)
				r:Sleep(1.5)
				InArea("H map for quest POIs set again")
				MinimapShot(r, "H map for quest POIs set again")
			end
			-- I: the watch off and on again
			local watchWas = Watched(target.id)
			r:Keep("watch:" .. target.id, watchWas)
			pcall(C_QuestLog.RemoveQuestWatch, target.id)
			r:Sleep(1)
			pcall(C_QuestLog.AddQuestWatch, target.id, watchWas == "auto" and 0 or 1)
			r:Sleep(1.5)
			InArea("I watch off and on")
			MinimapShot(r, "I watch off and on")
			-- G
			pcall(C_SuperTrack.SetSuperTrackedQuestID, target.id)
			r:Sleep(1.5)
			InArea("G super tracked")
			MinimapShot(r, "G super tracked")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
			r:Sleep(1.5)
			InArea("G cleared again")
			MinimapShot(r, "G cleared again")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, superWas or 0)
			r:Sleep(1)
			r:Verdict(SuperTracked() == superWas, ("super tracking back as it was (%s)"):format(tostring(superWas)))
		end },
		-- (The user, 2026-12-16: Cinematic turned off, nothing super tracked ("1 nil"), the rings ARE
		-- drawn. Runs q55da, q44b5, q174c with the minimap managed (Show in: Minimap on): none, even
		-- up and never faded. Run qe11a with it unmanaged (Show in: Minimap off): both rings. So
		-- Cinematic managing the minimap is what takes them, with the map up. Which part of it?
		-- X0 unmanaged, CineMode on, map up (expect rings); X1 managed, up; X2 unmanaged again;
		-- X3 managed with CineMode off. A shot each and the minimap's own numbers, nothing
		-- super tracked. Stand inside one unfinished quest's outline, hands off.)
		{ key = "managed", title = "rings with the minimap managed or not, map up", run = function(r)
			if ns.isRetail then return r:Skip("retail: not the report's client") end
			local target
			for _, q in ipairs(select(2, Look(r, "before")) or {}) do
				if not C_QuestLog.IsComplete(q.id) then
					local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, q.id)
					if ok and isIn == true then target = target or q end
				end
			end
			if not target then return r:Skip("not inside any unfinished quest's blue outline: stand inside one") end
			local superWas = SuperTracked()
			r:Keep("superTracked", superWas or "<nil>")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
			-- (The map up, never faded: rows up and always-show first, then CineMode.)
			local show = {}
			for key, value in pairs(ns.db.cineShow or {}) do show[key] = value end
			for _, key in ipairs(MAP_ROWS) do show[key] = true end
			r:Set("cineShow", show)
			r:Set("alwaysShowMinimap", true)
			local function Numbers(label)
				local entry = EntryOf(Minimap)
				local point, rel, relPoint, x, y = Minimap:GetPoint()
				local fields = {}
				for key, value in pairs(entry or {}) do
					local kind = type(value)
					if kind == "boolean" or kind == "number" or kind == "string" then fields[#fields + 1] = key .. "=" .. tostring(value) end
				end
				table.sort(fields)
				local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, target.id)
				r:Log(("%s: entry %s; CineMode %s; showInMinimap %s; on screen %.2f; alpha %s, effective %s, scale %s, shown %s, level %s, point %s/%s/%s %s %s; areas hidden by us %s; inside %s %s; super tracked %s"):format(
					label, tostring(entry ~= nil), tostring(ns.IsCineModeOn and ns.IsCineModeOn()), tostring(ns.db.showInMinimap),
					Seen(), tostring(Minimap:GetAlpha()), tostring(Minimap:GetEffectiveAlpha()), tostring(Minimap:GetScale()),
					tostring(Minimap:IsShown()), tostring(Minimap:GetFrameLevel()), tostring(point), tostring(rel and rel.GetName and rel:GetName()),
					tostring(relPoint), tostring(x), tostring(y), tostring(ns.minimapBlobsHidden == true), tostring(ok), tostring(isIn),
					tostring(SuperTracked())))
				r:Log("    entry: " .. (#fields > 0 and table.concat(fields, " ") or "none"))
			end
			-- X0
			r:Set("showInMinimap", false)
			ns.BumpSettings()
			if not CineOn(r) then return end
			r:Sleep(4)
			Numbers("X0 unmanaged, CineMode on, map up")
			MinimapShot(r, "X0 unmanaged, map up")
			-- X1
			r:Set("showInMinimap", true)
			ns.BumpSettings()
			r:Sleep(4)
			Numbers("X1 managed, map up")
			MinimapShot(r, "X1 managed, map up")
			-- X2
			r:Set("showInMinimap", false)
			ns.BumpSettings()
			r:Sleep(4)
			Numbers("X2 unmanaged again")
			MinimapShot(r, "X2 unmanaged again")
			-- X3
			r:Set("showInMinimap", true)
			Steps.Cine(r, false)
			ns.BumpSettings()
			r:Sleep(4)
			Numbers("X3 managed, CineMode off")
			MinimapShot(r, "X3 managed, CineMode off")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, superWas or 0)
			r:Sleep(1)
			r:Verdict(SuperTracked() == superWas, ("super tracking back as it was (%s)"):format(tostring(superWas)))
		end },
		-- (Runs q8774 and qbb92: rings in every state, where the entry was made while CineMode
		-- was ALREADY on. Runs q174c and q319a: no ring at once, where the entry was made while
		-- CineMode was OFF (MapShows before CineOn) and CineMode came on after it. A player's
		-- Minimap entry exists from login and CineMode comes on later: the second order. Here
		-- the orders on their own, nothing super tracked, the map up all the time (always-show):
		-- Y0 no entry, CineMode off; Y1 entry made, CineMode off; Y2 CineMode on; Y3 off again;
		-- Y4 on again; Y5 entry removed (CineMode on); Y6 entry made while CineMode on.
		-- A shot each. Stand inside one unfinished quest's outline, hands off.)
		{ key = "order", title = "rings: the minimap entry made before or after CineMode comes on", run = function(r)
			if ns.isRetail then return r:Skip("retail: not the report's client") end
			local target
			for _, q in ipairs(select(2, Look(r, "before")) or {}) do
				if not C_QuestLog.IsComplete(q.id) then
					local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, q.id)
					if ok and isIn == true then target = target or q end
				end
			end
			if not target then return r:Skip("not inside any unfinished quest's blue outline: stand inside one") end
			local superWas = SuperTracked()
			r:Keep("superTracked", superWas or "<nil>")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
			local show = {}
			for key, value in pairs(ns.db.cineShow or {}) do show[key] = value end
			for _, key in ipairs(MAP_ROWS) do show[key] = true end
			r:Set("cineShow", show)
			r:Set("alwaysShowMinimap", true)
			local function Line(label)
				local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, target.id)
				r:Log(("%s: entry %s; CineMode %s; showInMinimap %s; on screen %.2f; areas hidden by us %s; inside %s %s; super tracked %s"):format(
					label, tostring(EntryOf(Minimap) ~= nil), tostring(ns.IsCineModeOn and ns.IsCineModeOn()), tostring(ns.db.showInMinimap),
					Seen(), tostring(ns.minimapBlobsHidden == true), tostring(ok), tostring(isIn), tostring(SuperTracked())))
			end
			local function Mark(label)
				r:Sleep(3)
				Line(label)
				MinimapShot(r, label)
			end
			-- Y0
			r:Set("showInMinimap", false)
			ns.BumpSettings()
			if not Steps.Cine(r, false, { keep = "areaCine" }) then return end
			Mark("Y0 no entry, CineMode off")
			-- Y1
			r:Set("showInMinimap", true)
			ns.BumpSettings()
			Mark("Y1 entry made, CineMode off")
			-- Y2
			if not Steps.Cine(r, true) then return end
			Mark("Y2 CineMode on")
			-- Y3
			if not Steps.Cine(r, false) then return end
			Mark("Y3 CineMode off again")
			-- Y4
			if not Steps.Cine(r, true) then return end
			Mark("Y4 CineMode on again")
			-- Y5
			r:Set("showInMinimap", false)
			ns.BumpSettings()
			Mark("Y5 entry removed, CineMode on")
			-- Y6
			r:Set("showInMinimap", true)
			ns.BumpSettings()
			Mark("Y6 entry made while CineMode on")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, superWas or 0)
			r:Sleep(1)
			r:Verdict(SuperTracked() == superWas, ("super tracking back as it was (%s)"):format(tostring(superWas)))
		end },
		-- (Run qdbac: the rings are there with no entry or with the entry while CineMode is off
		-- (Y0, Y1) and GONE the moment CineMode comes on with the entry there (Y2); they stay
		-- gone with CineMode off again, the entry removed, the entry made again (Y3 to Y6). So
		-- the CineMode-on fade of the Minimap entry is what takes them, for good. Its path
		-- writes the blob alphas (0 then back to the saved values, which are 1 unless an addon
		-- set them: the game has no getter). Here: lose them that way, then try what brings
		-- them back with no super tracking: the setters given nil (default?), then every
		-- setter at one value, 0.1 to 0.8. A shot each. The saved values are put back after.
		-- Stand inside one unfinished quest's outline, hands off.)
		{ key = "values", title = "rings lost by the CineMode fade: which blob values bring them back", run = function(r)
			if ns.isRetail then return r:Skip("retail: not the report's client") end
			local target
			for _, q in ipairs(select(2, Look(r, "before")) or {}) do
				if not C_QuestLog.IsComplete(q.id) then
					local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, q.id)
					if ok and isIn == true then target = target or q end
				end
			end
			if not target then return r:Skip("not inside any unfinished quest's blue outline: stand inside one") end
			if not ns.BLOB_ALPHAS then return r:Skip("no blob setters here") end
			local superWas = SuperTracked()
			r:Keep("superTracked", superWas or "<nil>")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
			local methods, saved = {}, {}
			for method, value in pairs(ns.BLOB_ALPHAS) do methods[#methods + 1] = method saved[method] = value end
			table.sort(methods)
			local show = {}
			for key, value in pairs(ns.db.cineShow or {}) do show[key] = value end
			for _, key in ipairs(MAP_ROWS) do show[key] = true end
			r:Set("cineShow", show)
			r:Set("alwaysShowMinimap", true)
			local function Line(label)
				r:Log(("%s: entry %s; CineMode %s; on screen %.2f; areas hidden by us %s; saved values %s"):format(label,
					tostring(EntryOf(Minimap) ~= nil), tostring(ns.IsCineModeOn and ns.IsCineModeOn()), Seen(),
					tostring(ns.minimapBlobsHidden == true), tostring(ns.BLOB_ALPHAS[methods[1]])))
			end
			local function Mark(label)
				r:Sleep(2)
				Line(label)
				MinimapShot(r, label)
			end
			local function SetAll(value)
				for _, method in ipairs(methods) do pcall(Minimap[method], Minimap, value) end
			end
			-- V0: entry made with CineMode off, rings there; then CineMode on
			r:Set("showInMinimap", true)
			ns.BumpSettings()
			if not Steps.Cine(r, false, { keep = "areaCine" }) then return end
			Mark("V0 entry made, CineMode off (rings expected)")
			if not Steps.Cine(r, true) then return end
			Mark("V1 CineMode on (rings gone expected)")
			-- V2: nil
			local results = {}
			for _, method in ipairs(methods) do
				local ok, err = pcall(Minimap[method], Minimap, nil)
				results[#results + 1] = method:gsub("^Set", "") .. "=" .. (ok and "ok" or ("error " .. tostring(err):sub(1, 60)))
			end
			r:Log("V2 setters given nil: " .. table.concat(results, "; "))
			Mark("V2 every setter given nil")
			-- V3: one value for all
			for _, v in ipairs({ 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.8 }) do
				SetAll(v)
				Mark(("V3 every blob setter at %.1f"):format(v))
			end
			-- put the saved values back (the hooks recorded the test values as saved)
			for _, method in ipairs(methods) do pcall(Minimap[method], Minimap, saved[method]) end
			r:Log("values put back to the saved ones (" .. tostring(saved[methods[1]]) .. " ...)")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, superWas or 0)
			r:Sleep(1)
			r:Verdict(SuperTracked() == superWas, ("super tracking back as it was (%s)"):format(tostring(superWas)))
		end },
		-- (Run q4d74: no blob value brings the rings back (nil errors, 0.1 to 0.8 nothing), so it
		-- is not the blob alphas. Left in the CineMode-on path of the Minimap entry: the
		-- minimap redraw (Frames.lua RedrawMinimapWhenShown: a zoom step and back, on Forever
		-- every time the map comes up, so also when CineMode fades the entry in), the icons
		-- hide, the mask. Here the redraw alone: W0 no entry, CineMode off (rings); W1 the redraw
		-- HELD (ns.devHoldMinimapRedraw), entry made, CineMode on (rings stay if the redraw is
		-- it); W2 released, the redraw runs on the next tick (rings gone if it is). Logs the
		-- redraw counts. Stand inside one unfinished quest's outline, hands off.)
		{ key = "hold", title = "rings: is it the minimap redraw (zoom step) after CineMode comes on", run = function(r)
			if ns.isRetail then return r:Skip("retail: not the report's client") end
			local target
			for _, q in ipairs(select(2, Look(r, "before")) or {}) do
				if not C_QuestLog.IsComplete(q.id) then
					local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, q.id)
					if ok and isIn == true then target = target or q end
				end
			end
			if not target then return r:Skip("not inside any unfinished quest's blue outline: stand inside one") end
			local superWas = SuperTracked()
			r:Keep("superTracked", superWas or "<nil>")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
			local show = {}
			for key, value in pairs(ns.db.cineShow or {}) do show[key] = value end
			for _, key in ipairs(MAP_ROWS) do show[key] = true end
			r:Set("cineShow", show)
			r:Set("alwaysShowMinimap", true)
			local function Line(label)
				local stats = ns.minimapRedrawStats or {}
				r:Log(("%s: entry %s; CineMode %s; on screen %.2f; redraw held %s; redraws drawn %s, world %s; zoom %s"):format(label,
					tostring(EntryOf(Minimap) ~= nil), tostring(ns.IsCineModeOn and ns.IsCineModeOn()), Seen(),
					tostring(ns.devHoldMinimapRedraw == true), tostring(stats.drawn), tostring(stats.world), tostring(Minimap:GetZoom())))
			end
			local function Mark(label)
				r:Sleep(3)
				Line(label)
				MinimapShot(r, label)
			end
			-- W0
			r:Set("showInMinimap", false)
			ns.BumpSettings()
			if not Steps.Cine(r, false, { keep = "areaCine" }) then return end
			Mark("W0 no entry, CineMode off (rings expected)")
			-- W1
			r:Keep("redrawHold", "yes")
			ns.devHoldMinimapRedraw = true
			r:Set("showInMinimap", true)
			ns.BumpSettings()
			r:Sleep(2)
			if not Steps.Cine(r, true) then return end
			Mark("W1 redraw held, entry made, CineMode on")
			-- W2
			ns.devHoldMinimapRedraw = nil
			Mark("W2 redraw released")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, superWas or 0)
			r:Sleep(1)
			r:Verdict(SuperTracked() == superWas, ("super tracking back as it was (%s)"):format(tostring(superWas)))
		end },
		-- (Run q99b1: with the redraw HELD the rings still go when CineMode comes on with the entry,
		-- so it is not the redraw. Not the blob values either (q4d74). Here every write to the
		-- Minimap frame (all its Set*, Show, Hide, Clear*, Enable*, Disable*, Add*, Remove*
		-- methods, hooked once, recorded only while a stage runs) is listed for the two stages:
		-- S1 the entry made with CineMode off (rings stay, run qdbac Y1), S2 CineMode on (rings
		-- go, Y2). The calls only in S2 are the suspects. Stand inside one unfinished quest's
		-- outline, hands off.)
		{ key = "writes", title = "rings: every write to the minimap when CineMode comes on with the entry", run = function(r)
			if ns.isRetail then return r:Skip("retail: not the report's client") end
			local target
			for _, q in ipairs(select(2, Look(r, "before")) or {}) do
				if not C_QuestLog.IsComplete(q.id) then
					local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, q.id)
					if ok and isIn == true then target = target or q end
				end
			end
			if not target then return r:Skip("not inside any unfinished quest's blue outline: stand inside one") end
			local superWas = SuperTracked()
			r:Keep("superTracked", superWas or "<nil>")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
			local show = {}
			for key, value in pairs(ns.db.cineShow or {}) do show[key] = value end
			for _, key in ipairs(MAP_ROWS) do show[key] = true end
			r:Set("cineShow", show)
			r:Set("alwaysShowMinimap", true)
			-- the hooks, once per session
			local hooked = 0
			if not ns.questAreaWriteHooks then
				ns.questAreaWriteHooks = true
				local mt = getmetatable(Minimap)
				local idx = mt and type(mt.__index) == "table" and mt.__index or nil
				local PREFIX = { "Set", "Show", "Hide", "Clear", "Enable", "Disable", "Add", "Remove" }
				for name, fn in pairs(idx or {}) do
					if type(fn) == "function" then
						for _, p in ipairs(PREFIX) do
							if name:sub(1, #p) == p then
								hooked = hooked + 1
								hooksecurefunc(Minimap, name, function(_, a, b)
									local rec = ns.questAreaRec
									if not rec or rec.n > 600 then return end
									rec.n = rec.n + 1
									local function V(x)
										local t = type(x)
										if t == "number" then return ("%.3g"):format(x) end
										if t == "string" then return x:sub(1, 28) end
										return tostring(x):sub(1, 14)
									end
									local line = rec.by[name]
									if not line then
										line = { count = 0, first = V(a) .. (b ~= nil and ("," .. V(b)) or ""), at = GetTime() - rec.t0 }
										rec.by[name] = line
										rec.order[#rec.order + 1] = name
									end
									line.count = line.count + 1
									line.last = V(a)
								end)
								break
							end
						end
					end
				end
			end
			r:Log("write hooks: " .. (ns.questAreaWriteHooks and ("set " .. hooked .. " new this session") or "none"))
			local function Stage(label, action)
				ns.questAreaRec = { n = 0, by = {}, order = {}, t0 = GetTime() }
				action()
				r:Sleep(4)
				local rec = ns.questAreaRec
				ns.questAreaRec = nil
				r:Log(("%s: %d writes in 4 s, %d kinds; entry %s; CineMode %s; on screen %.2f; areas hidden by us %s"):format(label, rec.n,
					#rec.order, tostring(EntryOf(Minimap) ~= nil), tostring(ns.IsCineModeOn and ns.IsCineModeOn()), Seen(),
					tostring(ns.minimapBlobsHidden == true)))
				table.sort(rec.order, function(a, b) return rec.by[a].at < rec.by[b].at end)
				for _, name in ipairs(rec.order) do
					local line = rec.by[name]
					r:Log(("    %s x%d first (%s) last (%s) at +%.2fs"):format(name, line.count, line.first, tostring(line.last), line.at))
				end
				MinimapShot(r, label)
			end
			r:Set("showInMinimap", false)
			ns.BumpSettings()
			if not Steps.Cine(r, false, { keep = "areaCine" }) then return end
			r:Sleep(3)
			MinimapShot(r, "S0 no entry, CineMode off (rings expected)")
			Stage("S1 entry made, CineMode off", function()
				r:Set("showInMinimap", true)
				ns.BumpSettings()
			end)
			Stage("S2 CineMode on", function()
				Steps.Cine(r, true, { settle = 0.5 })
			end)
			pcall(C_SuperTrack.SetSuperTrackedQuestID, superWas or 0)
			r:Sleep(1)
			r:Verdict(SuperTracked() == superWas, ("super tracking back as it was (%s)"):format(tostring(superWas)))
		end },
		-- (Run qe6cf: the shots show it: S0, S1 rings, S2 (CineMode on, entry) none; the write list
		-- of S2 is our hide then show at +0.00 s (the entry starts at alpha 0): the icon scale
		-- 0 then 1, all 12 blob setters 0 then 1, the mask blank then the game's, and 38 alphas
		-- 0 to 1; the redraw's zoom step comes later. So every normal fade does it. Which of the
		-- three loses the rings? From a state with the rings, no entry, CineMode off, one at a
		-- time, a shot after each, the order mask, icon scale, blobs; the first one after which
		-- the rings are gone is it (the later ones then say nothing). Reload and rerun to
		-- bisect further. Stand inside one unfinished quest's outline, hands off.)
		-- (2026-12-16 audit: the first build did the three writes one after the other, but the loss
		-- lasts until a /reload, so after the first write that loses the rings the others say
		-- nothing. Now each write is its own step and ends with the Reload button, so every
		-- one starts from the rings; the last step does all three together as the control.)
		{ key = "cyclemask", title = "rings: the mask blank then back, alone", run = function(r)
			CycleProbe(r, "mask", function(blank, back)
				pcall(Minimap.SetMaskTexture, Minimap, blank)
				r:Sleep(0.5)
				pcall(Minimap.SetMaskTexture, Minimap, back)
			end)
		end },
		{ key = "cycleicon", title = "rings: the icon scale 0 then 1, alone", run = function(r)
			CycleProbe(r, "icon scale", function()
				pcall(Minimap.SetIconScale, Minimap, 0)
				r:Sleep(0.5)
				pcall(Minimap.SetIconScale, Minimap, 1)
			end)
		end },
		{ key = "cycleblob", title = "rings: the 12 blob alphas 0 then back, alone", run = function(r)
			CycleProbe(r, "blob alphas", BlobWrite(r, "^Set%a+Blob"))
		end },
		-- (Run q2ede: only the blob alphas lose the rings. Which of the 12? By kind of blob first,
		-- then the quest blob's four setters alone; each from the rings, a reload between.)
		{ key = "blobquest", title = "rings: the quest blob setters (4) 0 then back, alone", run = function(r)
			CycleProbe(r, "quest blob", BlobWrite(r, "^SetQuestBlob"))
		end },
		{ key = "blobtask", title = "rings: the task blob setters (4) 0 then back, alone", run = function(r)
			CycleProbe(r, "task blob", BlobWrite(r, "^SetTaskBlob"))
		end },
		{ key = "blobarch", title = "rings: the arch blob setters (4) 0 then back, alone", run = function(r)
			CycleProbe(r, "arch blob", BlobWrite(r, "^SetArchBlob"))
		end },
		{ key = "qinside", title = "rings: SetQuestBlobInsideAlpha 0 then back, alone", run = function(r)
			CycleProbe(r, "quest inside alpha", BlobWrite(r, "^SetQuestBlobInsideAlpha$"))
		end },
		{ key = "qoutside", title = "rings: SetQuestBlobOutsideAlpha 0 then back, alone", run = function(r)
			CycleProbe(r, "quest outside alpha", BlobWrite(r, "^SetQuestBlobOutsideAlpha$"))
		end },
		{ key = "qringalpha", title = "rings: SetQuestBlobRingAlpha 0 then back, alone", run = function(r)
			CycleProbe(r, "quest ring alpha", BlobWrite(r, "^SetQuestBlobRingAlpha$"))
		end },
		{ key = "qringscalar", title = "rings: SetQuestBlobRingScalar 0 then back, alone", run = function(r)
			CycleProbe(r, "quest ring scalar", BlobWrite(r, "^SetQuestBlobRingScalar$"), true)
		end },
		-- (Run qa1cc: SetQuestBlobOutsideAlpha 0 then 1, alone, loses the rings; the other 11 setters
		-- (task, arch, quest inside, ring alpha, ring scalar) do not. 1 is not what the game had.
		-- Next: the other 11 with a shot while they are 0 (do the outlines hide without it? then
		-- the fix is not to touch that one), 1 written to it directly, and a ladder of values
		-- written to it after 0 to see whether one draws the rings again.)
		{ key = "others11", title = "rings: the 11 blob setters but quest outside alpha, 0 then back, a shot while 0", run = function(r)
			local others = function(method) return method:find("^Set%a+Blob") ~= nil and method ~= "SetQuestBlobOutsideAlpha" end
			CycleProbe(r, "11 setters", function()
				BlobWrite(r, others, "the 11 at 0 (do the outlines hide?)")()
			end)
		end },
		{ key = "outsideone", title = "rings: quest outside alpha written 1 straight from the rings", run = function(r)
			CycleProbe(r, "outside alpha 1 directly", function()
				pcall(Minimap.SetQuestBlobOutsideAlpha, Minimap, 1)
			end)
		end },
		{ key = "outsideladder", title = "rings: quest outside alpha 0, then 0.1, 0.25, 0.5, 0.75: a shot each", run = function(r)
			CycleProbe(r, "outside alpha ladder", function()
				local saved = ns.BLOB_ALPHAS.SetQuestBlobOutsideAlpha
				pcall(Minimap.SetQuestBlobOutsideAlpha, Minimap, 0)
				r:Sleep(2)
				MinimapShot(r, "outside 0")
				for _, v in ipairs({ 0.1, 0.25, 0.5, 0.75 }) do
					pcall(Minimap.SetQuestBlobOutsideAlpha, Minimap, v)
					r:Sleep(2)
					MinimapShot(r, "outside " .. v)
				end
				ns.BLOB_ALPHAS.SetQuestBlobOutsideAlpha = saved
			end, true)
		end },
		-- (B75, runs q8438 to q821f: any write of the quest blob's outside alpha loses the areas of
		-- quests you have not super tracked, so the shipped fade hides the faded map by parking it off
		-- screen (Frames.lua) and writes none of the 12 blob setters. This is the check of that: from
		-- the rings, the real fade, the outline must be gone while faded (shot) and the rings back after
		-- (shot); the verdicts check the map was parked and the setters untouched. Stand inside one
		-- unfinished quest's outline, hands off.)
		{ key = "fadepark", title = "rings kept by the real fade: the map parked, no blob setter written", run = function(r)
			RealFade(r, "shipped fade", true)
		end },
		{ key = "cycleall", title = "rings: mask, icon scale and blob alphas together (the control)", run = function(r)
			CycleProbe(r, "all three", function(blank, back)
				pcall(Minimap.SetMaskTexture, Minimap, blank)
				pcall(Minimap.SetIconScale, Minimap, 0)
				BlobWrite(r, "^Set%a+Blob")()
				pcall(Minimap.SetMaskTexture, Minimap, back)
				pcall(Minimap.SetIconScale, Minimap, 1)
			end, true)
		end },
		-- (Run q8774: all four shots drew both rings, managed or not, with the super tracking
		-- already clear when the step began (the user had cleared it by hand). Runs q55da, q44b5 and
		-- q174c: managed, the test CLEARED a super tracked quest (621): no ring. Run qe11a:
		-- unmanaged, the test cleared 621: rings. So the ring may depend on how the selection
		-- went away together with the minimap being managed at that moment. Here, in one run,
		-- the four combinations: R1 unmanaged then clear 621; R2 switched to managed; R3 managed,
		-- 621 picked again then clear; R4 switched to unmanaged. A shot each, 4 s after.
		-- Stand inside one unfinished quest's outline, hands off.)
		{ key = "cleared", title = "rings after clearing the super tracked quest, minimap managed or not", run = function(r)
			if ns.isRetail then return r:Skip("retail: not the report's client") end
			local target
			for _, q in ipairs(select(2, Look(r, "before")) or {}) do
				if not C_QuestLog.IsComplete(q.id) then
					local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, q.id)
					if ok and isIn == true then target = target or q end
				end
			end
			if not target then return r:Skip("not inside any unfinished quest's blue outline: stand inside one") end
			local superWas = SuperTracked()
			r:Keep("superTracked", superWas or "<nil>")
			local show = {}
			for key, value in pairs(ns.db.cineShow or {}) do show[key] = value end
			for _, key in ipairs(MAP_ROWS) do show[key] = true end
			r:Set("cineShow", show)
			r:Set("alwaysShowMinimap", true)
			local function Line(label)
				local ok, isIn = pcall(C_Minimap.IsInsideQuestBlob, target.id)
				r:Log(("%s: entry %s; showInMinimap %s; on screen %.2f; areas hidden by us %s; %s inside %s %s; super tracked %s"):format(
					label, tostring(EntryOf(Minimap) ~= nil), tostring(ns.db.showInMinimap), Seen(), tostring(ns.minimapBlobsHidden == true),
					target.title, tostring(ok), tostring(isIn), tostring(SuperTracked())))
			end
			local function Pick(label)
				pcall(C_SuperTrack.SetSuperTrackedQuestID, target.id)
				r:Sleep(2)
				Line(label .. " picked")
			end
			local function Clear(label)
				pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
				r:Sleep(4)
				Line(label)
				MinimapShot(r, label)
			end
			if not CineOn(r) then return end
			-- R1
			r:Set("showInMinimap", false)
			ns.BumpSettings()
			r:Sleep(2)
			Pick("R1 unmanaged")
			Clear("R1 unmanaged, 621 cleared")
			-- R2
			r:Set("showInMinimap", true)
			ns.BumpSettings()
			r:Sleep(4)
			Line("R2 switched to managed")
			MinimapShot(r, "R2 switched to managed")
			-- R3
			Pick("R3 managed")
			Clear("R3 managed, 621 cleared")
			-- R4
			r:Set("showInMinimap", false)
			ns.BumpSettings()
			r:Sleep(4)
			Line("R4 switched to unmanaged")
			MinimapShot(r, "R4 switched to unmanaged")
			pcall(C_SuperTrack.SetSuperTrackedQuestID, superWas or 0)
			r:Sleep(1)
			r:Verdict(SuperTracked() == superWas, ("super tracking back as it was (%s)"):format(tostring(superWas)))
		end },
	},
})
